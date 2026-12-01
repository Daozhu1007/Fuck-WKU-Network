#!/usr/bin/env bash
OUT="{{ARCHIVE_ROOT}}/evidence/04-store-isolation"
mkdir -p "$OUT"
F="$OUT/store_repeat.txt"
: > "$F"

echo "########## 10x https://store.steampowered.com/ (sequential) ##########" >> "$F"
for i in $(seq 1 10); do
  echo "--- attempt $i ---" >> "$F"
  curl -sS -o /dev/null --max-time 35 \
    -w 'http=%{http_code} dns=%{time_namelookup}s conn=%{time_connect}s tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s ip=%{remote_ip} size=%{size_download}\n' \
    "https://store.steampowered.com/" >> "$F" 2>&1
done

echo "" >> "$F"
echo "########## 5x https://store.steampowered.com/ with HTTP/1.1 ##########" >> "$F"
for i in $(seq 1 5); do
  echo "--- attempt $i ---" >> "$F"
  curl -sS --http1.1 -o /dev/null --max-time 35 \
    -w 'http=%{http_code} conn=%{time_connect}s tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s ip=%{remote_ip} size=%{size_download}\n' \
    "https://store.steampowered.com/" >> "$F" 2>&1
done

echo "" >> "$F"
echo "########## TLS handshake detail (verbose, 1 attempt) ##########" >> "$F"
curl -sv --max-time 30 -o /dev/null "https://store.steampowered.com/" >> "$F" 2>&1

echo "" >> "$F"
echo "########## store API endpoint 3x ##########" >> "$F"
for i in 1 2 3; do
  echo "--- attempt $i ---" >> "$F"
  curl -sS -o /dev/null --max-time 35 \
    -w 'http=%{http_code} conn=%{time_connect}s tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s ip=%{remote_ip}\n' \
    "https://store.steampowered.com/api/appdetails?appids=730&l=schinese" >> "$F" 2>&1
done

echo "done"
cat "$F"
