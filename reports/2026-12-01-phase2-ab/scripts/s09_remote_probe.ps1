#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('wku-vpn', 'hotspot', 'wku')]
    [string]$Network,

    [Parameter(Mandatory)]
    [ValidatePattern('^[a-zA-Z0-9_-]{1,24}$')]
    [string]$Device,

    [string]$HotspotSsid
)

$ErrorActionPreference = 'Stop'
# Nonzero curl exits are measurements, so let the remaining targets run.
$PSNativeCommandUseErrorActionPreference = $false

$expectedSsid = switch ($Network) {
    'wku-vpn' { 'WKU-VPN' }
    'wku' { 'WKU' }
    'hotspot' { $HotspotSsid }
}
if (-not $expectedSsid) { throw 'For hotspot, supply -HotspotSsid with the connected Wi-Fi name.' }

$rounds = 2
$port = 443
$connectTimeout = 12
$totalTimeout = 20
$maxBytes = 2097152
$targets = @(
    @{ Name = 'store_vip'; Ip = '184.29.46.118'; Hostname = 'store.steampowered.com'; Path = '/'; Status = 200 }
    @{ Name = 'store_alt'; Ip = '23.57.64.115'; Hostname = 'store.steampowered.com'; Path = '/'; Status = 200 }
    @{ Name = 'steam_static'; Ip = '23.55.179.24'; Hostname = 'cdn.akamai.steamstatic.com'; Path = '/steam/apps/730/library_600x900.jpg'; Status = 200 }
    @{ Name = 'tuna_control'; Ip = '101.6.15.130'; Hostname = 'mirrors.tuna.tsinghua.edu.cn'; Path = '/ubuntu-releases/22.04/ubuntu-22.04.5-desktop-amd64.iso'; Status = 206; Range = '0-262143' }
)

function Get-ProbeConnection {
    $wlan = & netsh.exe wlan show interfaces
    if ($LASTEXITCODE -ne 0) { throw 'Could not read the active Wi-Fi connection.' }

    $guid = $null
    $matchingGuids = @(foreach ($line in $wlan) {
        if ($line -match '^\s*GUID\s*:\s*([a-fA-F0-9-]+)\s*$') {
            $guid = [guid]$Matches[1]
        } elseif ($line -match '^\s*SSID\s*:\s*(.+?)\s*$' -and $Matches[1] -ceq $expectedSsid -and $guid) {
            $guid
        }
    })
    if ($matchingGuids.Count -ne 1) {
        throw 'Expected one connected Wi-Fi adapter on the requested SSID. Check Wi-Fi and Windows location access.'
    }
    $adapter = Get-NetAdapter | Where-Object { $_.InterfaceGuid -and [guid]$_.InterfaceGuid -eq $matchingGuids[0] }
    if (-not $adapter) { throw 'Could not identify the connected Wi-Fi adapter.' }

    $sourceIps = @{}
    foreach ($target in $targets) {
        $source = Find-NetRoute -RemoteIPAddress $target.Ip |
            Where-Object { $_.CimClass.CimClassName -eq 'MSFT_NetIPAddress' }
        if (-not $source -or $source.InterfaceIndex -ne $adapter.ifIndex) {
            throw "The selected route for $($target.Name) does not use the requested Wi-Fi adapter."
        }
        $sourceIps[$target.Name] = $source.IPAddress
    }
    $binding = Get-NetAdapterBinding -Name $adapter.Name -ComponentID 'nt_nnndisfilter' -ErrorAction SilentlyContinue
    $bindingState = if ($binding) { if ($binding.Enabled) { 'enabled' } else { 'disabled' } } else { 'not_reported' }
    return @{ AdapterGuid = $matchingGuids[0]; SourceIps = $sourceIps; Binding = $bindingState }
}

$curl = (Get-Command curl.exe -CommandType Application).Source | Select-Object -First 1
$curlVersion = (& $curl -q --version) | Select-Object -First 1
if ($curlVersion -notmatch '^curl (\d+\.\d+\.\d+)' -or [version]$Matches[1] -lt [version]'8.4.0') {
    throw 'curl.exe 8.4.0 or newer is required for the response size cap.'
}

$connection = Get-ProbeConnection
[ordered]@{
    event = 'start'; timestamp = [DateTimeOffset]::Now.ToString('o'); network = $Network; device = $Device
    filter_binding = $connection.Binding; os_build = [Environment]::OSVersion.Version.ToString()
    curl_version = $curlVersion; script_sha256 = (Get-FileHash -LiteralPath $PSCommandPath).Hash.ToLowerInvariant()
    method = 'GET'; protocol = 'IPv4/TCP/TLS/HTTP/1.1'; port = $port; rounds = $rounds
    connect_timeout_s = $connectTimeout; total_timeout_s = $totalTimeout; max_body_bytes = $maxBytes
} | ConvertTo-Json -Compress

$firstCurlFailure = 0
$valid = $true
for ($round = 1; $round -le $rounds; $round++) {
    foreach ($target in $targets) {
        $url = "https://$($target.Hostname):$port$($target.Path)"
        $curlArgs = @(
            '-q', '--silent', '--noproxy', '*', '--ipv4', '--proto', '=https', '--http1.1',
            '--connect-timeout', $connectTimeout, '--max-time', $totalTimeout, '--max-filesize', $maxBytes,
            '--user-agent', 'WKU-Phase2-Probe/1.0', '--header', 'Accept-Encoding: identity',
            '--resolve', "$($target.Hostname):${port}:$($target.Ip)", '--output', 'NUL',
            '--write-out', '%{json}\n%header{content-range}\n'
        )
        if ($target.Range) { $curlArgs += @('--range', $target.Range) }
        $timestamp = [DateTimeOffset]::Now.ToString('o')
        $output = @(& $curl @curlArgs $url)
        $curlExit = $LASTEXITCODE
        if ($curlExit -ne 0 -and $firstCurlFailure -eq 0) { $firstCurlFailure = $curlExit }

        $metrics = $null
        if ($output.Count -gt 0) { $metrics = $output[0] | ConvertFrom-Json -ErrorAction SilentlyContinue }
        $contentRange = if ($output.Count -gt 1) { $output[1] } else { $null }
        $correctPeer = $metrics.remote_ip -eq $target.Ip -and $metrics.remote_port -eq $port
        $correctSource = if ($metrics.local_ip) { $metrics.local_ip -eq $connection.SourceIps[$target.Name] } else { $null }
        if (-not $metrics -or ($metrics.remote_ip -and -not $correctPeer) -or ($metrics.local_ip -and -not $correctSource)) {
            $valid = $false
        }
        $responseComplete = $curlExit -eq 0 -and $metrics.response_code -gt 0
        $resourceOk = $responseComplete -and $correctPeer -and $correctSource -and
            $metrics.response_code -eq $target.Status -and $metrics.size_download -gt 0
        if ($target.Range) {
            $resourceOk = $resourceOk -and $metrics.size_download -eq 262144 -and $contentRange -match '^bytes 0-262143/[0-9]+$'
        }

        [ordered]@{
            event = 'probe'; timestamp = $timestamp; round = $round; target = $target.Name
            ip = $target.Ip; url = $url; range = $target.Range; expected_http = $target.Status
            remote_ip = $metrics.remote_ip; remote_port = $metrics.remote_port; source_matches = $correctSource
            http_status = $metrics.response_code; http_version = $metrics.http_version; tls_verify_result = $metrics.ssl_verify_result
            tcp_s = $metrics.time_connect; tls_s = $metrics.time_appconnect; ttfb_s = $metrics.time_starttransfer
            total_s = $metrics.time_total; bytes = $metrics.size_download; speed_Bps = $metrics.speed_download
            content_range = $contentRange; curl_exit = $curlExit
            response_complete = $responseComplete; resource_ok = $resourceOk
        } | ConvertTo-Json -Compress
    }
}

$after = Get-ProbeConnection
$valid = $valid -and $after.AdapterGuid -eq $connection.AdapterGuid -and $after.Binding -eq $connection.Binding
foreach ($target in $targets) {
    $valid = $valid -and $after.SourceIps[$target.Name] -eq $connection.SourceIps[$target.Name]
}
[ordered]@{
    event = 'end'; timestamp = [DateTimeOffset]::Now.ToString('o')
    run_valid = $valid; first_curl_failure = $firstCurlFailure
} | ConvertTo-Json -Compress
if (-not $valid) { exit 1 }
exit $firstCurlFailure
