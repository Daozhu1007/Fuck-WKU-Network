#!/usr/bin/env bash
# s02_sni_ip_matrix.sh -- Phase 1: separate "destination IP" from "requested hostname".
#
# Design: a 2 x 4 matrix of SNI x destination IP, forced with curl --resolve, so DNS
# plays no role in the request itself. If the slowdown follows the IP it is a path/
# endpoint property; if it follows the SNI it is policy keyed on the hostname; if it
# follows the particular IP:port pair only, it is endpoint-side.
#
# Read-only: plain HTTPS GETs capped at 18 s each, no more than one request in flight.
#
# Usage: ./s02_sni_ip_matrix.sh <outdir>
set -u

OUT="${1:-evidence/phase1}"
D="$OUT/02-sni-ip"
mkdir -p "$D"
F="$D/matrix.txt"
: > "$F"

IPS=(184.29.46.118 184.29.46.119 23.57.64.115 23.1.17.37)
SNIS=(store.steampowered.com cdn.akamai.steamstatic.com)

probe() {
  local sni="$1" ip="$2" rep="$3"
  {
    printf 'label=forced rep=%s ' "$rep"
    curl -sS -k --http1.1 --max-time 18 --resolve "$sni:443:$ip" -o /dev/null \
      -w 'sni=%{url.host} ip=%{remote_ip} http=%{http_code} conn=%{time_connect}s tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s size=%{size_download} exit=%{exitcode}\n' \
      "https://$sni/" 2>&1
  } >> "$F"
}

echo "########## forced SNI x IP matrix, 2 repetitions ##########" >> "$F"
for rep in 1 2; do
  for sni in "${SNIS[@]}"; do
    for ip in "${IPS[@]}"; do
      echo "--- rep=$rep sni=$sni ip=$ip  $(date '+%H:%M:%S') ---" >> "$F"
      probe "$sni" "$ip" "$rep"
    done
  done
done

echo "" >> "$F"
echo "########## baseline: system DNS, no --resolve, 3 attempts ##########" >> "$F"
for i in 1 2 3; do
  echo "--- attempt $i  $(date '+%H:%M:%S') ---" >> "$F"
  curl -sS --http1.1 --max-time 18 -o /dev/null \
    -w 'sni=%{url.host} ip=%{remote_ip} http=%{http_code} conn=%{time_connect}s tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s size=%{size_download} exit=%{exitcode}\n' \
    https://store.steampowered.com/ >> "$F" 2>&1
done

echo "" >> "$F"
echo "########## what each resolver returns right now ##########"
for srv in 8.8.8.8 223.5.5.5; do
  echo "--- nslookup via $srv ---" >> "$F"
  nslookup store.steampowered.com "$srv" 2>&1 | tail -4 >> "$F"
done
echo "--- system resolver ---" >> "$F"
nslookup store.steampowered.com 2>&1 | tail -4 >> "$F"

echo "wrote $F"
grep -c 'label=' "$F"
