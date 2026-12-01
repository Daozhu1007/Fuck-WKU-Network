#!/usr/bin/env bash
OUT="{{ARCHIVE_ROOT}}/evidence/05-payload-size"
mkdir -p "$OUT"
F="$OUT/size_matrix.txt"
: > "$F"

echo "########## Small vs large payload from store.steampowered.com ##########" >> "$F"
echo "--- GET / (full page) ---" >> "$F"
curl -sS --max-time 30 -o "$OUT/store_root.html" -w 'http=%{http_code} size=%{size_download} speed=%{speed_download} total=%{time_total} exit=%{exitcode}\n' https://store.steampowered.com/ >> "$F" 2>&1
echo "--- GET /robots.txt (small) ---" >> "$F"
curl -sS --max-time 30 -o /dev/null -w 'http=%{http_code} size=%{size_download} total=%{time_total}\n' https://store.steampowered.com/robots.txt >> "$F" 2>&1
echo "--- GET /api/appdetails appids=730 (json) ---" >> "$F"
curl -sS --max-time 30 -o "$OUT/appdetails.json" -w 'http=%{http_code} size=%{size_download} total=%{time_total}\n' "https://store.steampowered.com/api/appdetails?appids=730" >> "$F" 2>&1

echo "" >> "$F"
echo "########## Same host, HTTP/1.0 (no keepalive, no chunked) ##########" >> "$F"
curl -sS --http1.0 --max-time 30 -o /dev/null -w 'http=%{http_code} size=%{size_download} total=%{time_total}\n' https://store.steampowered.com/ >> "$F" 2>&1

echo "" >> "$F"
echo "########## Range requests: does a fixed-size slice arrive? ##########" >> "$F"
for r in 0-1023 0-8191 0-16383 0-65535; do
  echo "--- Range bytes=$r ---" >> "$F"
  curl -sS --max-time 30 -r "$r" -o /dev/null -w 'http=%{http_code} size=%{size_download} total=%{time_total}\n' https://store.steampowered.com/ >> "$F" 2>&1
done

echo "" >> "$F"
echo "########## Control: large transfer from other Steam edges ##########" >> "$F"
for u in \
  "https://cdn.cloudflare.steamstatic.com/steam/apps/730/header.jpg" \
  "https://cdn.akamai.steamstatic.com/steam/apps/730/library_600x900.jpg" \
  "https://steamcommunity.com/" \
  "https://api.steampowered.com/ISteamWebAPIUtil/GetServerInfo/v1/"; do
  echo "--- $u ---" >> "$F"
  curl -sS --max-time 30 -o /dev/null -w 'http=%{http_code} size=%{size_download} speed=%{speed_download} total=%{time_total} ip=%{remote_ip}\n' "$u" >> "$F" 2>&1
done

echo "" >> "$F"
echo "########## store.steampowered.com HTTP (port 80) ##########" >> "$F"
curl -sS --max-time 30 -o /dev/null -w 'http=%{http_code} size=%{size_download} total=%{time_total} redirect=%{redirect_url}\n' http://store.steampowered.com/ >> "$F" 2>&1

echo "done"
cat "$F"
