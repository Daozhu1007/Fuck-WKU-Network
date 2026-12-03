param(
    [Parameter(Mandatory)] [string] $WlanIp,
    [switch] $Control
)

$ErrorActionPreference = 'Stop'
$origin = if ($Control) { 'h3.speed.cloudflare.com' } else { 'cdn.kernel.org' }
$path = if ($Control) { '/' } else { '/pub/linux/kernel/v6.x/linux-6.12.tar.xz' }
$payloadBytes = 16MB
$expectedRange = "bytes 0-$($payloadBytes - 1)/147906904"
$addresses = @([Net.Dns]::GetHostAddresses($origin, [Net.Sockets.AddressFamily]::InterNetwork) |
    ForEach-Object IPAddressToString | Sort-Object -Unique)
if (-not $addresses.Count) { throw 'The origin must publish an IPv4 address.' }
$peer = if ($addresses -contains '151.101.65.176') { '151.101.65.176' } else { $addresses[0] }
$source = @(Find-NetRoute -RemoteIPAddress $peer | Where-Object { $_.IPAddress -eq $WlanIp })
if ($source.Count -ne 1) { throw 'The destination must be routed from WLAN.' }
$versions = if ($Control) { '2.0','3.0' } else { '2.0','3.0','3.0','2.0','2.0','3.0' }

for ($index = 0; $index -lt $versions.Count; $index++) {
    $handler = [Net.Http.SocketsHttpHandler]::new()
    $handler.UseProxy = $false
    $handler.AllowAutoRedirect = $false
    $handler.ConnectTimeout = [TimeSpan]::FromSeconds(6)
    $client = [Net.Http.HttpClient]::new($handler)
    $cancellation = [Threading.CancellationTokenSource]::new(32000)
    $method = if ($Control) { [Net.Http.HttpMethod]::Head } else { [Net.Http.HttpMethod]::Get }
    $request = [Net.Http.HttpRequestMessage]::new($method, "https://$peer$path")
    $request.Headers.Host = $origin
    $request.Version = [Version]$versions[$index]
    $request.VersionPolicy = [Net.Http.HttpVersionPolicy]::RequestVersionExact
    if (-not $Control) {
        $request.Headers.Range = [Net.Http.Headers.RangeHeaderValue]::new(0, $payloadBytes - 1)
        $request.Headers.AcceptEncoding.ParseAdd('identity')
    }
    $digest = [Security.Cryptography.IncrementalHash]::CreateHash([Security.Cryptography.HashAlgorithmName]::SHA256)
    $row = [ordered]@{
        trial = $index + 1
        time = (Get-Date).ToUniversalTime().AddHours(8).ToString("yyyy-MM-ddTHH:mm:ss.fff'+08:00'")
        origin = $origin; peer = $peer; runtime = [Runtime.InteropServices.RuntimeInformation]::FrameworkDescription
        requested_version = $versions[$index]; method = $method.ToString()
        native_quic_supported = [Net.Quic.QuicConnection]::IsSupported
        bytes = 0; complete = $false
    }
    $response = $null
    $stream = $null
    $watch = [Diagnostics.Stopwatch]::StartNew()
    try {
        $response = $client.SendAsync($request, [Net.Http.HttpCompletionOption]::ResponseHeadersRead, $cancellation.Token).GetAwaiter().GetResult()
        $row['ttfb_s'] = $watch.Elapsed.TotalSeconds
        $row['status'] = [int]$response.StatusCode
        $row['http_version'] = $response.Version.ToString()
        $row['tls_verified'] = $true
        foreach ($header in @('x-cache','x-served-by','alt-svc')) {
            if ($response.Headers.Contains($header)) { $row[$header] = @($response.Headers.GetValues($header)) }
        }
        $range = $response.Content.Headers.ContentRange
        $row['content_range'] = if ($range) { $range.ToString() }
        $encodings = @($response.Content.Headers.ContentEncoding)
        $rangeMatches = -not $Control -and $row.status -eq 206 -and $row.content_range -eq $expectedRange -and
            ($encodings.Count -eq 0 -or ($encodings.Count -eq 1 -and $encodings[0] -eq 'identity'))
        if ($rangeMatches) {
            $stream = $response.Content.ReadAsStreamAsync($cancellation.Token).GetAwaiter().GetResult()
            $buffer = [byte[]]::new(65536)
            while (($count = $stream.ReadAsync($buffer, 0, $buffer.Length, $cancellation.Token).GetAwaiter().GetResult()) -gt 0) {
                $row.bytes += $count
                if ($row.bytes -gt $payloadBytes) { break }
                $digest.AppendData($buffer, 0, $count)
            }
            $row.complete = $row.bytes -eq $payloadBytes -and $row.http_version -eq $row.requested_version
            if ($row.complete) {
                $row['sha256'] = [Convert]::ToHexString($digest.GetHashAndReset()).ToLowerInvariant()
            }
        }
    } catch {
        $row['errors'] = @(
            for ($failure = $_.Exception; $failure; $failure = $failure.InnerException) {
                $failure.GetType().Name
                if ($failure -is [Net.Http.HttpRequestException]) { $failure.HttpRequestError.ToString() }
                if ($failure -is [Net.Quic.QuicException]) { $failure.QuicError.ToString() }
            }
        )
    } finally {
        $row['total_s'] = $watch.Elapsed.TotalSeconds
        if ($stream) { $stream.Dispose() }
        if ($response) { $response.Dispose() }
        $digest.Dispose()
        $cancellation.Dispose()
        $request.Dispose()
        $client.Dispose()
    }
    $row | ConvertTo-Json -Compress
    if ($row.status -eq 429) { break }
    Start-Sleep -Seconds 2
}
