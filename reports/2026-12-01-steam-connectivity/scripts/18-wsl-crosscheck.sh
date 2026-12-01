#!/usr/bin/env bash
# Cross-check from inside WSL2 (different network stack path, same physical WLAN)
F={{ARCHIVE_ROOT}}/evidence/09-wsl-crosscheck.txt
{
echo "===== WSL2 cross-check  $(date -u) UTC ====="
echo "--- ip addr ---"
ip -4 addr show | grep -E "inet |^[0-9]" | head -10
echo "--- default route ---"
ip route | head -5
echo ""
echo "--- store.steampowered.com (default DNS) ---"
curl -sS -o /dev/null --max-time 30 -w 'http=%{http_code} conn=%{time_connect} tls=%{time_appconnect} ttfb=%{time_starttransfer} total=%{time_total} size=%{size_download} ip=%{remote_ip}\n' https://store.steampowered.com/ 2>&1
echo ""
echo "--- store forced to 184.29.46.118 ---"
curl -sS -o /dev/null --max-time 30 --resolve store.steampowered.com:443:184.29.46.118 -w 'http=%{http_code} conn=%{time_connect} tls=%{time_appconnect} ttfb=%{time_starttransfer} total=%{time_total} size=%{size_download}\n' https://store.steampowered.com/ 2>&1
echo ""
echo "--- store forced to 23.57.64.115 ---"
curl -sS -o /dev/null --max-time 30 --resolve store.steampowered.com:443:23.57.64.115 -w 'http=%{http_code} conn=%{time_connect} tls=%{time_appconnect} ttfb=%{time_starttransfer} total=%{time_total} size=%{size_download}\n' https://store.steampowered.com/ 2>&1
echo ""
echo "--- steamcommunity.com ---"
curl -sS -o /dev/null --max-time 30 -w 'http=%{http_code} total=%{time_total} size=%{size_download} ip=%{remote_ip}\n' https://steamcommunity.com/ 2>&1
echo ""
echo "--- throughput: Tsinghua mirror (20MB range) ---"
curl -sSL -o /dev/null --max-time 20 -r 0-20000000 -w 'http=%{http_code} bytes=%{size_download} speed=%{speed_download}B/s ip=%{remote_ip}\n' https://mirrors.tuna.tsinghua.edu.cn/ubuntu-releases/22.04/ubuntu-22.04.5-desktop-amd64.iso 2>&1
echo ""
echo "--- throughput: cachefly ---"
curl -sS -o /dev/null --max-time 20 -w 'http=%{http_code} bytes=%{size_download} speed=%{speed_download}B/s ip=%{remote_ip}\n' http://cachefly.cachefly.net/10mb.test 2>&1
echo ""
echo "--- TCP connect latency samples to 184.29.46.118:443 (5x) ---"
for i in 1 2 3 4 5; do
  curl -sS -o /dev/null --max-time 8 --resolve store.steampowered.com:443:184.29.46.118 -w "tcp_connect=%{time_connect}s\n" https://store.steampowered.com/robots.txt 2>&1 | tail -1
done
} >> "$F" 2>&1
cat "$F"
