$ErrorActionPreference = 'SilentlyContinue'
$out = "evidence/06-loss-stats"
New-Item -ItemType Directory -Force -Path $out | Out-Null

function Connect-Stat {
    param([string]$Target, [int]$Port, [int]$Count = 20, [int]$TimeoutMs = 6000)
    $times = @(); $ok = 0; $fail = 0
    for ($i = 0; $i -lt $Count; $i++) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $c = New-Object Net.Sockets.TcpClient
        try {
            $t = $c.ConnectAsync($Target, $Port)
            if ($t.Wait($TimeoutMs) -and $c.Connected) {
                $sw.Stop(); $ok++; $times += $sw.ElapsedMilliseconds
            } else { $sw.Stop(); $fail++ }
        } catch { $sw.Stop(); $fail++ }
        finally { $c.Close() }
        Start-Sleep -Milliseconds 250
    }
    $avg = if ($times.Count -gt 0) { [math]::Round(($times | Measure-Object -Average).Average, 1) } else { 0 }
    $min = if ($times.Count -gt 0) { ($times | Measure-Object -Minimum).Minimum } else { 0 }
    $max = if ($times.Count -gt 0) { ($times | Measure-Object -Maximum).Maximum } else { 0 }
    return ("{0,-42} {1,-6} ok={2,2}/{3} fail={4,2} min={5,4}ms avg={6,7}ms max={7,4}ms" -f "$Target`:$Port", "", $ok, $Count, $fail, $min, $avg, $max)
}

$lines = @()
$lines += "===== TCP connect success rate, 20 attempts each, 6s timeout ====="
$lines += (Connect-Stat '184.29.46.118' 443)      # store.steampowered.com (Akamai US)
$lines += (Connect-Stat '184.29.46.118' 80)
$lines += (Connect-Stat '23.56.212.202' 443)      # steamcommunity.com (Akamai)
$lines += (Connect-Stat '23.219.170.50' 443)      # api.steampowered.com
$lines += (Connect-Stat '205.234.175.175' 443)    # cachefly (US control)
$lines += (Connect-Stat '39.156.66.10' 443)       # baidu (CN control)
$lines += (Connect-Stat '110.242.68.66' 443)      # baidu CN control 2
$lines += (Connect-Stat '{{CORE_GW}}' 53)            # campus gateway (local control)
$lines += ""
$lines += "===== UDP :443 (QUIC reachability, 5 probes) ====="
foreach ($t in @(@('184.29.46.118',443), @('23.56.212.202',443), @('223.5.5.5',53))) {
    $h = $t[0]; $p = [int]$t[1]
    $okc = 0
    for ($i=0; $i -lt 5; $i++) {
        try {
            $u = New-Object Net.Sockets.UdpClient
            $u.Client.ReceiveTimeout = 2000
            $ep = New-Object Net.IPEndPoint([Net.IPAddress]::Parse($h), $p)
            # minimal empty datagram; only checking whether ICMP port-unreachable comes back (=> filtered/open)
            $u.Connect($ep)
            [void]$u.Send([byte[]]::new(1), 1)
            try { [void]$u.Receive([ref]$ep); $okc++ } catch {}
            $u.Close()
        } catch {}
    }
    $lines += ("UDP {0}:{1} replies={2}/5" -f $h, $p, $okc)
}

$lines | Out-File -FilePath "$out\tcp_stats.txt" -Encoding utf8
$lines | Out-String
