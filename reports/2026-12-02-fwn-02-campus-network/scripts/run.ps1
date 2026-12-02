param(
    [Parameter(Mandatory)] [ValidateSet('matrix', 'repeat', 'akamai')] [string] $Plan,
    [Parameter(Mandatory)] [string] $OutputDir
)

$ErrorActionPreference = 'Stop'
$route = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0')
$wlan = Get-NetAdapter -Name 'WLAN'
$route6 = @(Get-NetRoute -DestinationPrefix '::/0' -ErrorAction SilentlyContinue)
$addresses = @(Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $wlan.ifIndex | Where-Object AddressState -eq 'Preferred')
$wlanText = netsh wlan show interfaces
if ($route.Count -ne 1 -or $route[0].InterfaceIndex -ne $wlan.ifIndex -or $addresses.Count -ne 1 -or
    -not ($wlanText -match '^\s*SSID\s*:\s*WKU-VPN\s*$')) {
    throw 'The WKU-VPN WLAN with a single default IPv4 route and preferred address is required.'
}

$folder = New-Item -ItemType Directory -Force -Path $OutputDir
$start = Get-Date
$cancel = [System.Threading.CancellationTokenSource]::new()
$monitor = Start-ThreadJob -ArgumentList $cancel, $route[0].NextHop, $wlan.Name -ScriptBlock {
    param($Cancellation, $Gateway, $Adapter)
    $pings = @([Net.NetworkInformation.Ping]::new(), [Net.NetworkInformation.Ping]::new())
    try {
        while (-not $Cancellation.IsCancellationRequested) {
            $watch = [System.Diagnostics.Stopwatch]::StartNew()
            $stamp = Get-Date -Format o
            $a = $pings[0].SendPingAsync($Gateway, 800)
            $b = $pings[1].SendPingAsync('223.5.5.5', 800)
            $stats = Get-NetAdapterStatistics -Name $Adapter
            $first = $a.GetAwaiter().GetResult()
            $second = $b.GetAwaiter().GetResult()
            [pscustomobject]@{
                time = $stamp
                gateway_status = $first.Status.ToString()
                gateway_ms = if ($first.Status -eq 'Success') { $first.RoundtripTime }
                public_status = $second.Status.ToString()
                public_ms = if ($second.Status -eq 'Success') { $second.RoundtripTime }
                wlan_rx_bytes = $stats.ReceivedBytes
                wlan_tx_bytes = $stats.SentBytes
            }
            [void]$Cancellation.Token.WaitHandle.WaitOne([math]::Max(0, 1000 - [int]$watch.ElapsedMilliseconds))
        }
    } finally {
        $pings.Dispose()
    }
}

$previous = $env:FWN02_WLAN_IPV4
try {
    $env:FWN02_WLAN_IPV4 = $addresses[0].IPAddress
    Start-Sleep -Seconds 7
    python (Join-Path $PSScriptRoot 'measure.py') $Plan | Set-Content -Encoding utf8 (Join-Path $folder.FullName "$Plan-https.jsonl")
    if ($LASTEXITCODE -ne 0) { throw "HTTPS measurement exited with status $LASTEXITCODE." }
    Start-Sleep -Seconds 6
} finally {
    $env:FWN02_WLAN_IPV4 = $previous
    $cancel.Cancel()
    Receive-Job -Job $monitor -Wait -AutoRemoveJob | ConvertTo-Csv -NoTypeInformation |
        Set-Content -Encoding utf8 (Join-Path $folder.FullName "$Plan-link.csv")
    $cancel.Dispose()
    $end = Get-Date
    $events = @(Get-WinEvent -FilterHashtable @{
        LogName = 'Microsoft-Windows-WLAN-AutoConfig/Operational'; Id = 8000, 8001, 8002, 8003
        StartTime = $start; EndTime = $end
    } -ErrorAction SilentlyContinue)
    $finalRoute = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0')
    [ordered]@{
        plan = $Plan; start = $start.ToString('o'); end = $end.ToString('o')
        wlan = 'WKU-VPN'; sole_ipv4_default_on_wlan = $true; ipv6_default_routes = $route6.Count
        same_ipv4_default = ($finalRoute.Count -eq 1 -and $finalRoute[0].InterfaceIndex -eq $wlan.ifIndex -and
            $finalRoute[0].NextHop -eq $route[0].NextHop)
        wku_vpn_at_end = [bool]((netsh wlan show interfaces) -match '^\s*SSID\s*:\s*WKU-VPN\s*$')
        wlan_event_log_enabled = (Get-WinEvent -ListLog 'Microsoft-Windows-WLAN-AutoConfig/Operational').IsEnabled
        wlan_events_8000_to_8003 = $events.Count
        wininet_proxy_enabled = [bool](Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue).ProxyEnable
        ipv6_bound_on_wlan = (Get-NetAdapterBinding -Name $wlan.Name -ComponentID 'ms_tcpip6').Enabled
        leigod_bound_on_wlan = [bool](Get-NetAdapterBinding -Name $wlan.Name -ComponentID 'nt_nnndisfilter' -ErrorAction SilentlyContinue).Enabled
        curl = (curl.exe --version | Select-Object -First 1)
    } | ConvertTo-Json | Set-Content -Encoding utf8 (Join-Path $folder.FullName "$Plan-conditions.json")
}
