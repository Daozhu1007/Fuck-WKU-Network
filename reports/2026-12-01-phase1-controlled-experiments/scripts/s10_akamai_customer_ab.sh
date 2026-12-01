#!/usr/bin/env bash
# s10_akamai_customer_ab.sh -- Phase 1: is the slow-down attached to Steam, or to
# Akamai as a whole?
#
# Everything measured so far that is fast (Cachefly 3.5 MB/s, Tsinghua 2.8 MB/s) is
# non-Akamai, and everything slow is Steam-on-Akamai or a Steam partner CDN. That is
# confounded: "Akamai" and "Steam" are the same thing in the current sample.
#
# This experiment separates them by fetching pages from other Akamai customers over
# the same client, same interface, same minute. If they are fast, the limiter is tied
# to the Steam properties (host/SNI/edge config); if they are equally slow, it is
# tied to the Akamai network path or AS.
#
# Read-only, at most one request in flight, 15 s cap each.
#
# Usage: ./s10_akamai_customer_ab.sh <outdir>
set -u

OUT="${1:-evidence/phase1}"
D="$OUT/10-akamai-customer"
mkdir -p "$D"
F="$D/customer_ab.txt"
: > "$F"

TARGETS=(
  "IBM|https://www.ibm.com/"
  "Adobe|https://www.adobe.com/"
  "Apple|https://www.apple.com/"
  "Microsoft|https://www.microsoft.com/"
  "NVIDIA|https://www.nvidia.com/"
  "Steam store|https://store.steampowered.com/"
)

echo "########## captured $(date '+%Y-%m-%d %H:%M:%S %Z') ##########" >> "$F"
echo "########## 2 passes, 15 s cap, redirects followed ##########" >> "$F"

for pass in 1 2; do
  echo "" >> "$F"
  echo "================ pass $pass ================" >> "$F"
  for t in "${TARGETS[@]}"; do
    name=${t%%|*}; url=${t#*|}
    printf '%-12s ' "$name" >> "$F"
    curl -sS -L --max-time 15 -o /dev/null \
      -w 'http=%{http_code} ip=%{remote_ip} tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s size=%{size_download} speed=%{speed_download}B/s\n' \
      "$url" >> "$F" 2>&1
  done
done

echo "" >> "$F"
echo "########## plain HTTP (no SNI) to the same customers ##########" >> "$F"
for t in "${TARGETS[@]}"; do
  name=${t%%|*}; url=${t#*|}
  case "$url" in https://*) url="http://${url#https://}";; esac
  printf '%-12s ' "$name" >> "$F"
  curl -sS -L --max-time 15 -o /dev/null \
    -w 'http=%{http_code} ip=%{remote_ip} ttfb=%{time_starttransfer}s total=%{time_total}s size=%{size_download} speed=%{speed_download}B/s\n' \
    "$url" >> "$F" 2>&1
done

echo "wrote $F"
cat "$F"
