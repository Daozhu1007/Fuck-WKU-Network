#!/usr/bin/env bash
OUT="{{ARCHIVE_ROOT}}/evidence/08-store-edges"
mkdir -p "$OUT"
F="$OUT/edge_compare.txt"
: > "$F"

test_ip() {
  local ip="$1" src="$2"
  echo "===== store.steampowered.com @ $ip  ($src) =====" >> "$F"
  # TCP connect
  powershell -NoProfile -Command "\$c=New-Object Net.Sockets.TcpClient; \$r=\$c.ConnectAsync('$ip',443).Wait(5000); Write-Output ('tcp443=' + \$r); \$c.Close()" >> "$F" 2>&1
  # TLS + full GET
  curl -sS -o "$OUT/body_$ip.html" --max-time 30 --resolve "store.steampowered.com:443:$ip" \
    -w 'http=%{http_code} conn=%{time_connect}s tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s size=%{size_download} speed=%{speed_download}B/s\n' \
    https://store.steampowered.com/ >> "$F" 2>&1
  echo "" >> "$F"
}

test_ip 184.29.46.118 "campus DNS (US edge)"
test_ip 23.57.64.115  "Cloudflare DoH"
test_ip 23.62.134.98  "Google DoH"
test_ip 23.48.187.203 "AliDNS"

echo "########## repeat 3x on best candidates ##########" >> "$F"
for ip in 184.29.46.118 23.57.64.115 23.62.134.98 23.48.187.203; do
  for i in 1 2 3; do
    echo -n "$ip attempt$i: " >> "$F"
    curl -sS -o /dev/null --max-time 25 --resolve "store.steampowered.com:443:$ip" \
      -w 'http=%{http_code} total=%{time_total}s size=%{size_download}\n' https://store.steampowered.com/ >> "$F" 2>&1
  done
done

echo "done"
cat "$F"
