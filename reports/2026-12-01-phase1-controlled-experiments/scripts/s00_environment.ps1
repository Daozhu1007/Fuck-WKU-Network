# s00_environment.ps1 -- Phase 1 environment snapshot (read-only)
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File s00_environment.ps1 -OutDir <dir>
# Writes <OutDir>/00-environment/{environment.txt,redact-map.json}
# Read-only: no adapter, route, driver, proxy or firewall state is modified.

param([string]$OutDir = "evidence/phase1")

$ErrorActionPreference = 'SilentlyContinue'
# netsh reports in the console code page (GBK on this host); decode explicitly
# so the archive copy is valid UTF-8 instead of mojibake.
[Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding(936)

$dir = Join-Path $OutDir "00-environment"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$f = Join-Path $dir "environment.txt"
": > $f" | Out-Null
Set-Content -Path $f -Value "" -Encoding utf8

function W([string]$s) { Add-Content -Path $f -Value $s -Encoding utf8 }

W "########## captured_at ##########"
W ((Get-Date).ToString("yyyy-MM-dd HH:mm:ss K"))
W ("epoch=" + [DateTimeOffset]::Now.ToUnixTimeSeconds())
W ""

W "########## os ##########"
W ((Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber | Format-List | Out-String).Trim())
W ""

W "########## adapters ##########"
W ((Get-NetAdapter -IncludeHidden | Select-Object Name,InterfaceDescription,Status,LinkSpeed,MacAddress,ifIndex | Format-Table -AutoSize | Out-String).Trim())
W ""

W "########## ipv4 config ##########"
W ((Get-NetIPAddress -AddressFamily IPv4 | Select-Object InterfaceAlias,IPAddress,PrefixLength,PrefixOrigin | Format-Table -AutoSize | Out-String).Trim())
W ""

W "########## default routes ##########"
W ((Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Select-Object DestinationPrefix,NextHop,InterfaceAlias,RouteMetric,ifMetric | Format-Table -AutoSize | Out-String).Trim())
W ""

W "########## dns servers ##########"
W ((Get-DnsClientServerAddress -AddressFamily IPv4 | Select-Object InterfaceAlias,ServerAddresses | Format-Table -AutoSize | Out-String).Trim())
W ""

W "########## mtu ##########"
W ((Get-NetIPInterface -AddressFamily IPv4 | Select-Object InterfaceAlias,NlMtu,ConnectionState | Format-Table -AutoSize | Out-String).Trim())
W ""

W "########## wlan ##########"
W ((netsh wlan show interfaces) | Out-String).Trim()
W ""

W "########## wlan profiles ##########"
W ((netsh wlan show profiles) | Out-String).Trim()
W ""

W "########## adapter bindings (WLAN) ##########"
W ((Get-NetAdapterBinding -Name "WLAN" | Select-Object ComponentID,DisplayName,Enabled | Format-Table -AutoSize | Out-String).Trim())
W ""

W "########## filter drivers bound to the WLAN miniport ##########"
W ((Get-NetAdapterBinding -Name "WLAN" | Where-Object { $_.ComponentID -like "*filter*" } | Format-List ComponentID,DisplayName,Enabled | Out-String).Trim())

W ""
W "########## leigod driver service state ##########"
W ((sc.exe query nnndisfilter) | Out-String).Trim()
W ""
W ((sc.exe qc nnndisfilter) | Out-String).Trim()

W ""
W "########## proxy / hosts (read-only) ##########"
W ("WinHTTP: " + ((netsh winhttp show proxy) | Out-String).Trim())
W ("WinINET ProxyEnable: " + (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -Name ProxyEnable).ProxyEnable)
W ("WinINET ProxyServer: " + (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -Name ProxyServer).ProxyServer)
W "hosts non-comment lines:"
W ((Get-Content "$env:SystemRoot\System32\drivers\etc\hosts" | Where-Object { $_ -notmatch '^\s*#' -and $_.Trim() -ne '' }) | Out-String).Trim()
W ""

W "########## vpn / proxy processes ##########"
W ((Get-Process | Where-Object { $_.ProcessName -match 'clash|mihomo|v2ray|xray|wireguard|openvpn|tap|tun|leigod|nn|steam' } | Select-Object Id,ProcessName,Path | Format-Table -AutoSize | Out-String).Trim())
W ""

W "########## steam download state ##########"
W ((Get-Process -Name steam,steamwebhelper -ErrorAction SilentlyContinue | Select-Object Id,ProcessName,StartTime | Format-Table -AutoSize | Out-String).Trim())
$acf = "E:\SteamLibrary\steamapps\appmanifest_960170.acf"
if (Test-Path $acf) {
    W ("manifest_mtime=" + (Get-Item $acf).LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss"))
    W ((Select-String -Path $acf -Pattern '"(BytesDownloaded|BytesToDownload|StateFlags|name)"' | ForEach-Object { $_.Line.Trim() }) -join "`n")
} else {
    W "manifest not found: $acf"
}
W ""

# ---------- redaction map ----------
$wlan = (Get-NetIPAddress -InterfaceAlias "WLAN" -AddressFamily IPv4 | Select-Object -First 1).IPAddress
$gw = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Select-Object -First 1).NextHop
$dns = @((Get-DnsClientServerAddress -InterfaceAlias "WLAN" -AddressFamily IPv4).ServerAddresses)[0]
$mac = (Get-NetAdapter -Name "WLAN").MacAddress
$wlantext = (netsh wlan show interfaces) | Out-String
$bssid = ([regex]::Match($wlantext, '([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}')).Value
if ($bssid -eq $mac) { $bssid = "" }

$u1 = ""
$connlog = "C:\Program Files (x86)\Steam\logs\connection_log.txt"
if (Test-Path $connlog) {
    $m = Select-String -Path $connlog -Pattern '\[U:1:(\d+)\]' | Select-Object -Last 1
    if ($m) { $u1 = $m.Matches[0].Groups[1].Value }
}

$map = [ordered]@{
    client_ip  = $wlan
    gateway    = $gw
    campus_dns = $dns
    wlan_mac   = $mac
    ap_bssid   = $bssid
    hostname   = $env:COMPUTERNAME
    username   = $env:USERNAME
    u1_id      = $u1
    wsl_ip     = ((Get-NetIPAddress -InterfaceAlias "vEthernet (WSL (Hyper-V firewall))" -AddressFamily IPv4 | Select-Object -First 1).IPAddress)
}
$map | ConvertTo-Json | Set-Content -Path (Join-Path $dir "redact-map.json") -Encoding utf8

Write-Output "environment written to $f"
Get-Content $f | Select-Object -First 40
