param(
    [Parameter(Mandatory)] [ValidateSet('pulse', 'burst', 'scope', 'screen', 'aliases', 'protocol', 'full', 'segments', 'access', 'steam')]
    [string] $Plan,
    [Parameter(Mandatory)] [string] $OutputDir,
    [ValidateSet('WKU-VPN', 'WKU')] [string] $ExpectedSsid = 'WKU-VPN',
    [string[]] $ProbeArgs = @()
)

$ErrorActionPreference = 'Stop'

function Get-AccessState {
    $route = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0')
    $wlan = Get-NetAdapter -Name 'WLAN'
    $wlanText = netsh wlan show interfaces
    $ssidPattern = '^\s*SSID\s*:\s*' + [regex]::Escape($ExpectedSsid) + '\s*$'
    $valid = $route.Count -eq 1 -and $route[0].InterfaceIndex -eq $wlan.ifIndex -and
        ($wlanText -match $ssidPattern)
    $addresses = @(Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $wlan.ifIndex |
        Where-Object AddressState -eq 'Preferred')
    [pscustomobject]@{
        Valid = $valid -and $addresses.Count -eq 1
        Gateway = if ($valid) { $route[0].NextHop }
        Address = if ($addresses.Count -eq 1) { $addresses[0].IPAddress }
        Interface = $wlan.Name
        Summary = [ordered]@{
            ssid = if ($valid) { $ExpectedSsid }
            sole_ipv4_default_on_wlan = [bool]$valid
            ipv6_default_routes = @(Get-NetRoute -DestinationPrefix '::/0' -ErrorAction SilentlyContinue).Count
            ipv6_bound = [bool](Get-NetAdapterBinding -Name $wlan.Name -ComponentID ms_tcpip6).Enabled
            leigod_bound = [bool](Get-NetAdapterBinding -Name $wlan.Name -ComponentID nt_nnndisfilter -ErrorAction SilentlyContinue).Enabled
            wininet_proxy_enabled = [bool](Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings').ProxyEnable
            link = @($wlanText | Where-Object { $_ -match '^\s*(Channel|Signal|Radio type|Receive rate \(Mbps\)|Transmit rate \(Mbps\))\s*:' } |
                ForEach-Object { $_.Trim() -replace '\s+', ' ' })
        }
    }
}

$access = Get-AccessState
if (-not $access.Valid) { throw "Expected $ExpectedSsid with a single IPv4 default route on WLAN." }
if (Test-Path -LiteralPath $OutputDir) { throw 'Use a new output directory.' }
$folder = New-Item -ItemType Directory -Path $OutputDir
$start = Get-Date
$cancel = [System.Threading.CancellationTokenSource]::new()
$job = Start-ThreadJob -ArgumentList $cancel,$access.Gateway,$access.Interface -ScriptBlock {
    param($Cancellation, $Gateway, $Adapter)
    $localPing = [Net.NetworkInformation.Ping]::new()
    $publicPing = [Net.NetworkInformation.Ping]::new()
    try {
        while (-not $Cancellation.IsCancellationRequested) {
            $watch = [Diagnostics.Stopwatch]::StartNew()
            $stamp = (Get-Date).ToUniversalTime().AddHours(8).ToString("yyyy-MM-ddTHH:mm:ss.fff'+08:00'")
            $local = $localPing.SendPingAsync($Gateway, 750)
            $public = $publicPing.SendPingAsync('223.5.5.5', 750)
            $stats = Get-NetAdapterStatistics -Name $Adapter
            $a = $local.GetAwaiter().GetResult()
            $b = $public.GetAwaiter().GetResult()
            [pscustomobject]@{
                time = $stamp
                gateway_status = $a.Status.ToString()
                gateway_ms = if ($a.Status -eq 'Success') { $a.RoundtripTime }
                public_status = $b.Status.ToString()
                public_ms = if ($b.Status -eq 'Success') { $b.RoundtripTime }
                rx_bytes = $stats.ReceivedBytes
                tx_bytes = $stats.SentBytes
            }
            [void]$Cancellation.Token.WaitHandle.WaitOne([Math]::Max(0, 1000 - [int]$watch.ElapsedMilliseconds))
        }
    } finally {
        $localPing.Dispose()
        $publicPing.Dispose()
    }
}

try {
    Start-Sleep -Seconds 5
    if ($Plan -eq 'protocol') {
        & (Join-Path $PSScriptRoot 'protocol.ps1') -WlanIp $access.Address |
            Set-Content -Encoding utf8 (Join-Path $folder.FullName 'https.jsonl')
    } else {
        $probe = if ($Plan -eq 'steam') { 'steam.py' } else { 'probe.py' }
        $arguments = @()
        if ($Plan -ne 'steam') { $arguments += $Plan }
        python (Join-Path $PSScriptRoot $probe) @arguments --wlan-ip $access.Address @ProbeArgs |
            Set-Content -Encoding utf8 (Join-Path $folder.FullName 'https.jsonl')
        if ($LASTEXITCODE -ne 0) { throw "Probe exited with status $LASTEXITCODE." }
    }
    Start-Sleep -Seconds 5
} finally {
    $cancel.Cancel()
    Receive-Job -Job $job -Wait -AutoRemoveJob | Export-Csv -NoTypeInformation -Encoding utf8 (Join-Path $folder.FullName 'link.csv')
    $cancel.Dispose()
    $end = Get-Date
    $finalAccess = Get-AccessState
    $logName = 'Microsoft-Windows-WLAN-AutoConfig/Operational'
    $events = @(Get-WinEvent -FilterHashtable @{LogName=$logName; Id=8000,8001,8002,8003; StartTime=$start; EndTime=$end} -ErrorAction SilentlyContinue)
    [ordered]@{
        plan = $Plan
        start = $start.ToUniversalTime().AddHours(8).ToString("yyyy-MM-ddTHH:mm:ss.fff'+08:00'")
        end = $end.ToUniversalTime().AddHours(8).ToString("yyyy-MM-ddTHH:mm:ss.fff'+08:00'")
        first_access = $access.Summary
        last_access = $finalAccess.Summary
        same_wlan_source_and_gateway = $finalAccess.Valid -and $finalAccess.Address -eq $access.Address -and
            $finalAccess.Gateway -eq $access.Gateway
        wlan_event_log_enabled = (Get-WinEvent -ListLog $logName).IsEnabled
        wlan_events_8000_to_8003 = $events.Count
    } | ConvertTo-Json -Depth 4 | Set-Content -Encoding utf8 (Join-Path $folder.FullName 'conditions.json')
}
