#!/usr/bin/env bash
OUT="{{ARCHIVE_ROOT}}/evidence/03-connectivity"
mkdir -p "$OUT"
RESULT="$OUT/https_probe.txt"
: > "$RESULT"

probe() {
  local url="$1"
  echo "===== $url =====" >> "$RESULT"
  curl -sS -o /dev/null \
    --max-time 25 \
    -w 'http_code=%{http_code} dns=%{time_namelookup}s connect=%{time_connect}s tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s ip=%{remote_ip} port=%{remote_port} size=%{size_download}\n' \
    "$url" >> "$RESULT" 2>&1
}

echo "########## HTTP(S) reachability ##########" >> "$RESULT"
probe "https://store.steampowered.com/"
probe "https://store.steampowered.com/api/appdetails?appids=730"
probe "https://steamcommunity.com/"
probe "https://api.steampowered.com/ISteamWebAPIUtil/GetServerInfo/v1/"
probe "https://login.steampowered.com/jwt/refresh"
probe "https://help.steampowered.com/"
probe "https://store.akamai.steamstatic.com/"
probe "https://cdn.akamai.steamstatic.com/steam/apps/730/header.jpg"
probe "https://cdn.cloudflare.steamstatic.com/steam/apps/730/header.jpg"
probe "https://media.steampowered.com/"
probe "https://client-update.akamai.steamstatic.com/"
probe "https://st.dl.eccdnx.com/"
probe "https://www.steamstatic.com/"

echo "" >> "$RESULT"
echo "########## Plain HTTP (captive portal check) ##########" >> "$RESULT"
for u in http://connectivitycheck.gstatic.com/generate_204 http://www.msftconnecttest.com/connecttest.txt http://captive.apple.com/hotspot-detect.html; do
  echo "--- $u ---" >> "$RESULT"
  curl -sS -o /dev/null --max-time 15 -w 'http_code=%{http_code} redirect=%{redirect_url} ip=%{remote_ip} total=%{time_total}s\n' "$u" >> "$RESULT" 2>&1
done

echo "########## MTU / MSS probe (DF packets) ##########" >> "$RESULT"
probe_mtu() {
  local host="$1"
  for sz in 1472 1460 1400 1380 1300 1200; do
    if ping -n 1 -f -l $sz -w 3000 "$host" >/dev/null 2>&1; then
      echo "$host payload=$sz -> OK" >> "$RESULT"
    else
      echo "$host payload=$sz -> FAIL" >> "$RESULT"
    fi
  done
}
echo "--- ping DF to store.steampowered.com ---" >> "$RESULT"
probe_mtu store.steampowered.com
echo "--- ping DF to 8.8.8.8 ---" >> "$RESULT"
probe_mtu 8.8.8.8
echo "--- ping DF to {{GW}} (gateway) ---" >> "$RESULT"
probe_mtu {{GW}}

echo "probe done"
cat "$RESULT"
