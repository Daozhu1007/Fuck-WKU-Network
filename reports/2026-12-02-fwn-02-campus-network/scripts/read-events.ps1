param([ValidateRange(1, 14)] [int] $Days = 7)

$ErrorActionPreference = 'Stop'
$until = Get-Date
$since = $until.AddDays(-$Days)
$adapter = Get-NetAdapter -Name 'WLAN'
$wlanGuid = [guid]$adapter.InterfaceGuid
$wlanMac = $adapter.MacAddress -replace '[:-]', ''
$wlanLog = 'Microsoft-Windows-WLAN-AutoConfig/Operational'
$ncsiLog = 'Microsoft-Windows-NCSI/Operational'
$dhcpLog = 'Microsoft-Windows-Dhcp-Client/Admin'

function Read-Events($Log, $Ids) {
    Get-WinEvent -FilterHashtable @{LogName=$Log; Id=$Ids; StartTime=$since; EndTime=$until} -ErrorAction SilentlyContinue |
        ForEach-Object {
            $data = @{}
            foreach ($field in ([xml]$_.ToXml()).Event.EventData.Data) { $data[[string]$field.Name] = [string]$field.InnerText }
            [pscustomobject]@{id=$_.Id; time=$_.TimeCreated; fields=$data}
        }
}

$wireless = @(Read-Events $wlanLog @(8000, 8001, 8002, 8003, 11004, 11005, 11006, 11010) | Where-Object {
    $_.fields.InterfaceGuid -eq $wlanGuid.ToString('B') -or $_.fields.DeviceGuid -eq $wlanGuid.ToString('B')
})
$wku = @($wireless | Where-Object { $_.fields.SSID -eq 'WKU-VPN' })
$dhcp = @(Read-Events $dhcpLog @(50065, 50067) | Where-Object { $_.fields.HWAddress -eq $wlanMac })
$resets = @(Read-Events $ncsiLog @(4042) | Where-Object {
    $_.fields.InterfaceGuid -eq $wlanGuid.ToString('B') -and $_.fields.PreviousCapability -eq '2' -and $_.fields.Capability -eq '0'
} | Sort-Object time)
$switches = @($wireless | Where-Object { $_.id -eq 8003 -and $_.fields.ReasonCode -eq '3' } | Sort-Object time)
$shutdowns = @(Get-WinEvent -FilterHashtable @{
    LogName='System'; ProviderName='Microsoft-Windows-Kernel-General'; Id=13; StartTime=$since; EndTime=$until
} -ErrorAction SilentlyContinue)

$security = @($wku | Where-Object id -eq 11004 | Sort-Object time)
$starts = @($wku | Where-Object id -eq 11010)
$succeeded = @($wku | Where-Object id -eq 11005)
$disconnects = @($wku | Where-Object id -eq 8003)
$clusters = for ($i = 0; $i -lt $security.Count; $i++) {
    $t = $security[$i].time
    $gap = if ($i -gt 0) { ($t - $security[$i - 1].time).TotalSeconds }
    $end = $t.AddSeconds(2)
    $s = $starts | Where-Object { $_.time -ge $t -and $_.time -le $end } | Sort-Object time | Select-Object -First 1
    $ok = $succeeded | Where-Object { $_.time -ge $t -and $_.time -le $end } | Sort-Object time | Select-Object -First 1
    $hints = @($dhcp | Where-Object { $_.time -ge $t -and $_.time -le $end })
    [pscustomobject]@{
        time_11004=$t.ToString('o')
        time_11010=if ($s) { $s.time.ToString('o') }
        time_11005=if ($ok) { $ok.time.ToString('o') }
        dhcp_ids=@($hints.id | Sort-Object -Unique)
        previous_11004_gap_s=$gap
        disconnect_nearby=[bool]($disconnects | Where-Object { [math]::Abs(($_.time - $t).TotalSeconds) -le 2 })
        ncsi_reset_nearby=[bool]($resets | Where-Object { [math]::Abs(($_.time - $t).TotalSeconds) -le 2 })
    }
}
$halfHours = @($clusters | Where-Object { $_.previous_11004_gap_s -ge 1797 -and $_.previous_11004_gap_s -le 1803 })

[ordered]@{
    since=$since.ToString('o'); until=$until.ToString('o')
    channel_coverage=@(foreach ($log in @($wlanLog, $ncsiLog, $dhcpLog, 'System', 'Microsoft-Windows-Dhcp-Client/Operational', 'Microsoft-Windows-DNS-Client/Operational', 'Microsoft-Windows-NDIS/Operational')) {
        $enabled = (Get-WinEvent -ListLog $log).IsEnabled
        $oldest = Get-WinEvent -LogName $log -Oldest -MaxEvents 1 -ErrorAction SilentlyContinue
        @{log=$log; enabled=$enabled; oldest=if ($oldest) { $oldest.TimeCreated.ToString('o') }}
    })
    wku_vpn_event_counts=@($wku | Group-Object id | Sort-Object Name | ForEach-Object { @{id=[int]$_.Name; count=$_.Count} })
    switches=@(foreach ($e in $switches) { @{time=$e.time.ToString('o'); wlan=if ($e.fields.SSID -eq 'WKU-VPN') {'WKU-VPN'} else {'other'}; id=$e.id; reason=$e.fields.ReasonCode} })
    security_11004=$security.Count; security_gaps_comparable=[math]::Max(0, $security.Count - 1); security_gaps_1797_to_1803_s=$halfHours.Count
    security_with_11010_and_11005_within_2s=@($clusters | Where-Object { $_.time_11010 -and $_.time_11005 }).Count
    security_with_both_dhcp_hints_within_2s=@($clusters | Where-Object { 50065 -in $_.dhcp_ids -and 50067 -in $_.dhcp_ids }).Count
    security_near_wku_vpn_8003=@($clusters | Where-Object disconnect_nearby).Count
    security_near_wlan_ncsi_reset=@($clusters | Where-Object ncsi_reset_nearby).Count
    half_hour_security_near_wku_vpn_8003=@($halfHours | Where-Object disconnect_nearby).Count
    half_hour_security_near_wlan_ncsi_reset=@($halfHours | Where-Object ncsi_reset_nearby).Count
    security_examples=@($clusters | Select-Object -Last 3)
    wlan_ncsi_drops=@(foreach ($e in $resets) {
        $t = $e.time
        $shutdown = $shutdowns | Where-Object { [math]::Abs(($_.TimeCreated - $t).TotalSeconds) -le 15 } | Select-Object -First 1
        $switched = $switches | Where-Object { [math]::Abs(($_.time - $t).TotalSeconds) -le 2 } | Select-Object -First 1
        @{ time=$t.ToString('o'); before=$e.fields.PreviousCapability; after=$e.fields.Capability; reason=$e.fields.CapabilityChangeReason
           nearby_kernel_shutdown_13=if ($shutdown) { $shutdown.TimeCreated.ToString('o') }; nearby_wlan_switch_8003=if ($switched) { $switched.time.ToString('o') } }
    })
} | ConvertTo-Json -Depth 6
