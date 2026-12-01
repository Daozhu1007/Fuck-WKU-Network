#!/usr/bin/env bash
OUT="{{ARCHIVE_ROOT}}/evidence/10-exit-map"
mkdir -p "$OUT"

t() {
  echo "########## $2  ($1) ##########"
  tracert -d -h 12 -w 1000 "$1" 2>&1 | sed -n '3,20p'
  echo ""
}

{
t 184.29.46.118    "store.steampowered.com (Akamai US)"
t 205.234.175.175  "cachefly (Highwinds US)"
t 172.66.0.218     "cloudflare speed"
t 151.101.193.241  "GOG (Fastly)"
t 3.168.102.114    "Ubisoft (AWS)"
t 43.159.5.170     "Epic (Tencent HK)"
t 101.6.15.130     "Tsinghua mirror (CN)"
t 23.56.212.202    "steamcommunity (Akamai)"
} > "$OUT/traces.txt" 2>&1

echo done
cat "$OUT/traces.txt"
