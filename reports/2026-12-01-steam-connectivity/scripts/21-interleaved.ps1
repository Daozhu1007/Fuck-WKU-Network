$ErrorActionPreference = 'SilentlyContinue'
$out = "evidence/12-interleaved"
New-Item -ItemType Directory -Force -Path $out | Out-Null

function Try-Connect {
    param([string]$h, [int]$p, [int]$timeoutMs = 5000)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $c = New-Object Net.Sockets.TcpClient
    try {
        $t = $c.ConnectAsync($h, $p)
        if ($t.Wait($timeoutMs) -and $c.Connected) { $sw.Stop(); return @($true, $sw.ElapsedMilliseconds) }
        $sw.Stop(); return @($false, $sw.ElapsedMilliseconds)
    } catch { $sw.Stop(); return @($false, $sw.ElapsedMilliseconds) }
    finally { $c.Close() }
}

$targets = @(
    @{n='store';     h='184.29.46.118';   p=443},
    @{n='community'; h='23.195.100.229';  p=443},
    @{n='cachefly';  h='205.234.175.175'; p=443},
    @{n='tsinghua';  h='101.6.15.130';    p=443}
)

$rows = @()
for ($round = 1; $round -le 15; $round++) {
    $line = "round {0,2}  " -f $round
    foreach ($t in $targets) {
        $r = Try-Connect $t.h $t.p
        $mark = if ($r[0]) { "OK  " } else { "FAIL" }
        $line += ("{0}={1}({2,4}ms)  " -f $t.n, $mark, $r[1])
    }
    $rows += $line
    Start-Sleep -Milliseconds 400
}
$rows | Out-File -FilePath "$out\interleaved.txt" -Encoding utf8
$rows | Out-String
