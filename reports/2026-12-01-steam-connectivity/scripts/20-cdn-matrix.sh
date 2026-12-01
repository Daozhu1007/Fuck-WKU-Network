#!/usr/bin/env bash
OUT="{{ARCHIVE_ROOT}}/evidence/11-cdn-matrix"
mkdir -p "$OUT"
F="$OUT/matrix.txt"
: > "$F"

m() {
  local url="$1" label="$2"
  printf '%-34s ' "$label" >> "$F"
  curl -sS -o /dev/null --max-time 15 -w 'http=%{http_code} bytes=%{size_download} speed=%{speed_download}B/s ttfb=%{time_starttransfer}s ip=%{remote_ip}\n' "$url" >> "$F" 2>&1
}

echo "########## CDN throughput matrix (15s cap each) ##########" >> "$F"
m "https://mirrors.tuna.tsinghua.edu.cn/ubuntu-releases/22.04/ubuntu-22.04.5-desktop-amd64.iso" "Tsinghua CN (control)"
m "http://cachefly.cachefly.net/10mb.test" "Cachefly US (control)"
m "https://speed.cloudflare.com/__down?bytes=20000000" "Cloudflare (control)"
m "https://cdn.jsdelivr.net/npm/pdfjs-dist@3.11.174/build/pdf.worker.min.js" "jsDelivr/Fastly"
m "https://raw.githubusercontent.com/microsoft/vscode/main/README.md" "raw.githubusercontent"
m "https://cdn.akamai.steamstatic.com/steam/apps/730/header.jpg" "Akamai (steamstatic)"
m "https://store.akamai.steamstatic.com/steam/apps/730/header.jpg" "Akamai store static"
m "https://www.ea.com/" "EA/Akamai 184.29"
m "https://www.gog.com/" "GOG/Fastly 151.101"
m "https://launcher-public-service-prod06.ol.epicgames.com/launcher/api/public/assets/Windows?label=Live" "Epic/Tencent HK"
m "https://www.ubisoft.com/" "Ubisoft/AWS"

echo "" >> "$F"
echo "########## 3 identical runs of Steam store static asset ##########" >> "$F"
for i in 1 2 3; do
  printf 'run%s ' "$i" >> "$F"
  curl -sS -o /dev/null --max-time 15 -w 'http=%{http_code} bytes=%{size_download} speed=%{speed_download}B/s ip=%{remote_ip}\n' "https://cdn.akamai.steamstatic.com/steam/apps/730/header.jpg" >> "$F" 2>&1
done

echo "done"
cat "$F"
