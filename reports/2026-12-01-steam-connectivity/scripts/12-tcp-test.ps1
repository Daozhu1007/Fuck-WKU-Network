$ErrorActionPreference = 'SilentlyContinue'
$out = "evidence/04-store-isolation"
New-Item -ItemType Directory -Force -Path $out | Out-Null

function Test-Tcp {
    param([string]$Host_, [int]$Port, [int]$TimeoutMs = 8000)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $c = New-Object Net.Sockets.TcpClient
    try {
        $task = $c.ConnectAsync($Host_, $Port)
        $ok = $task.Wait($TimeoutMs)
        $sw.Stop()
        if ($ok -and $c.Connected) { return "OPEN  $Host_`:$Port   ($($sw.ElapsedMilliseconds) ms)" }
        else { return "TIMEOUT $Host_`:$Port ($($sw.ElapsedMilliseconds) ms)" }
    } catch {
        $sw.Stop()
        return "FAIL  $Host_`:$Port   ($($sw.ElapsedMilliseconds) ms) $($_.Exception.InnerException.Message)"
    } finally { $c.Close() }
}

$log = @()
$log += "===== TCP reachability to store.steampowered.com IPs ====="
$storeIps = @('184.29.46.118','184.29.46.119','184.29.46.120','184.29.46.117')
foreach ($ip in $storeIps) {
    $log += (Test-Tcp $ip 443)
    $log += (Test-Tcp $ip 80)
}

$log += ""
$log += "===== TCP reachability: other Steam Akamai edges ====="
foreach ($ip in @('23.219.170.10','23.219.170.12','23.44.208.226','23.197.44.247','23.55.179.16','23.1.188.211','23.220.68.154','23.214.168.104')) {
    $log += (Test-Tcp $ip 443)
}

$log += ""
$log += "===== TCP reachability: control targets ====="
$log += (Test-Tcp 'www.baidu.com' 443)
$log += (Test-Tcp 'www.qq.com' 443)
$log += (Test-Tcp 'www.microsoft.com' 443)
$log += (Test-Tcp 'github.com' 443)

$log | Out-File -FilePath "$out\tcp_tests.txt" -Encoding utf8
$log | Out-String
