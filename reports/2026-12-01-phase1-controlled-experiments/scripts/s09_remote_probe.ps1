# s09_remote_probe.ps1 -- Phase 1 cross-device / cross-network A/B probe.
#
# This is the experiment Phase 0 and Phase 1 could NOT run on the acquisition host:
# the same measurements taken on a second device on the same SSID, or on this laptop
# on a different network (phone hotspot / home broadband / wired).
#
# Nothing here needs admin and nothing changes device state. Print the output and
# paste it back.
#
# Usage (any Windows machine, PowerShell, no admin):
#   powershell -NoProfile -ExecutionPolicy Bypass -File s09_remote_probe.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File s09_remote_probe.ps1 -Attempts 3 -TimeoutMs 8000
#
# Run once per (device, network) pair:
#   A: this laptop on WKU-VPN        (reference, already captured in Phase 1)
#   B: phone / other PC on WKU-VPN   (same network, different device)
#   C: this laptop on phone hotspot  (different network, same device)
#   D: this laptop on wired / home   (different network, same device)

param(
    [int]$Attempts = 10,
    [int]$TimeoutMs = 25000
)

$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'

Write-Output "########## s09_remote_probe ##########"
Write-Output ("captured_at=" + (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"))
Write-Output ("host=" + $env:COMPUTERNAME)
Write-Output ("os=" + (Get-CimInstance Win32_OperatingSystem).Caption)

$ssid = (netsh wlan show interfaces) | Select-String -Pattern '^\s*SSID\s*:' | Select-Object -First 1
Write-Output ("ssid=" + ($ssid -replace '.*:\s*', ''))
$wlan = Get-NetIPAddress -InterfaceAlias "WLAN" -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1
Write-Output ("wlan_ip=" + $wlan.IPAddress)
Write-Output ("default_gateway=" + (Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Select-Object -First 1).NextHop)

foreach ($srv in @("", "223.5.5.5", "8.8.8.8")) {
    $ips = @()
    if (Get-Command Resolve-DnsName -ErrorAction SilentlyContinue) {
        $q = if ($srv) { Resolve-DnsName store.steampowered.com -Server $srv -Type A -ErrorAction SilentlyContinue } else { Resolve-DnsName store.steampowered.com -Type A -ErrorAction SilentlyContinue }
        $ips = $q | Where-Object { $_.Type -eq 'A' } | ForEach-Object { $_.IPAddress }
    }
    if (-not $ips) {
        $out = if ($srv) { nslookup store.steampowered.com $srv 2>&1 } else { nslookup store.steampowered.com 2>&1 }
        $ips = ($out | Select-String -Pattern '^\s*(\d+\.\d+\.\d+\.\d+)\s*$' | ForEach-Object { $_.Matches[0].Groups[1].Value })
    }
    Write-Output ("dns[" + $(if ($srv) { $srv } else { "system" }) + "]=" + ($ips -join ","))
}

$targets = @(
    @{ n = "store_vip"; ip = "184.29.46.118" },
    @{ n = "store_119"; ip = "184.29.46.119" },
    @{ n = "store_alt"; ip = "23.57.64.115" },
    @{ n = "akamai_static"; ip = "23.55.179.24" },
    @{ n = "cachefly"; ip = "205.234.175.175" },
    @{ n = "tsinghua"; ip = "101.6.15.130" }
)

Write-Output ("########## tcp connect, $Attempts attempts each, $TimeoutMs ms timeout ##########")
foreach ($t in $targets) {
    $res = @()
    for ($i = 1; $i -le $Attempts; $i++) {
        $c = New-Object Net.Sockets.TcpClient
        $sw = [Diagnostics.Stopwatch]::StartNew()
        try {
            $task = $c.ConnectAsync($t.ip, 443)
            $ok = $task.Wait($TimeoutMs) -and $c.Connected
            $sw.Stop()
            $res += $(if ($ok) { [int]$sw.ElapsedMilliseconds } else { -1 })
        } catch { $sw.Stop(); $res += -1 }
        finally { $c.Close() }
        Start-Sleep -Milliseconds 300
    }
    $okVals = @($res | Where-Object { $_ -ge 0 })
    $med = if ($okVals.Count) { ($okVals | Sort-Object)[[int]($okVals.Count / 2)] } else { -1 }
    Write-Output ("tcp $($t.n) $($t.ip):443 ok=$($okVals.Count)/$Attempts median=${med}ms samples=" + ($res -join ","))
}

Write-Output "########## HTTPS timing, store, 3 attempts ##########"
for ($i = 1; $i -le 3; $i++) {
    curl.exe -sS --http1.1 --max-time 20 -o NUL -w "https store attempt=$i ip=%{remote_ip} http=%{http_code} conn=%{time_connect} tls=%{time_appconnect} ttfb=%{time_starttransfer} total=%{time_total} size=%{size_download} exit=%{exitcode}`n" https://store.steampowered.com/ 2>&1
}

Write-Output "########## throughput, 12 s cap ##########"
curl.exe -sS --http1.1 --max-time 12 -o NUL -w "akamai_static bytes=%{size_download} speed=%{speed_download}B/s ip=%{remote_ip} http=%{http_code}`n" https://cdn.akamai.steamstatic.com/steam/apps/730/library_600x900.jpg 2>&1
curl.exe -sS --http1.1 --max-time 12 -o NUL -w "cachefly bytes=%{size_download} speed=%{speed_download}B/s ip=%{remote_ip} http=%{http_code}`n" http://cachefly.cachefly.net/10mb.test 2>&1

Write-Output "########## end ##########"
