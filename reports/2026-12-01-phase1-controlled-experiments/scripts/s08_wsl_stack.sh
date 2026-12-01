#!/usr/bin/env bash
# s08_wsl_stack.sh -- Phase 1: same device, same WLAN, second IP stack.
#
# Phase 0 used WSL2 as a cross-check and concluded the Windows TCP stack was
# excluded. That conclusion is only partly right: WSL2 egress still crosses the
# WLAN miniport and therefore any NDIS lightweight filter bound to it, so the
# filter hypothesis is NOT excluded by this. What WSL2 does exclude is any
# Windows-only user-mode proxy, Schannel, WFP callout or TCP tuning.
#
# Run this inside WSL (Ubuntu), not in Git Bash:
#   wsl -d Ubuntu bash /mnt/d/.../s08_wsl_stack.sh /mnt/d/.../evidence/phase1
#
# Usage: ./s08_wsl_stack.sh <absolute-outdir-in-wsl>
set -u

OUT="${1:-/mnt/d/Code/Fuck-WKU-Network/evidence/phase1}"
D="$OUT/08-wsl-stack"
mkdir -p "$D"
F="$D/wsl_connect.txt"
: > "$F"

{
  echo "########## captured $(date '+%Y-%m-%d %H:%M:%S %Z') ##########"
  echo "kernel=$(uname -r)"
  echo "ip=$(ip -4 -o addr show eth0 | awk '{print $4}')"
  echo "resolv.conf:"
  grep nameserver /etc/resolv.conf 2>/dev/null
  echo ""
} >> "$F"

TARGETS=(
  "store_vip 184.29.46.118 443"
  "store_vip_80 184.29.46.118 80"
  "store_vip_8443 184.29.46.118 8443"
  "store_119 184.29.46.119 443"
  "akamai_static 23.55.179.24 443"
  "steam_api 23.219.170.50 443"
  "cachefly 205.234.175.175 443"
  "tuna 101.6.15.130 443"
)

echo "########## /dev/tcp connect latency, 8 rounds, 6 s timeout ##########" >> "$F"
for round in 1 2 3 4 5 6 7 8; do
  line="round $round"
  for t in "${TARGETS[@]}"; do
    set -- $t
    name=$1; host=$2; port=$3
    t0=$(date +%s%N)
    if timeout 6 bash -c "exec 3<>/dev/tcp/$host/$port" 2>/dev/null; then ok=OK; else ok=FAIL; fi
    t1=$(date +%s%N)
    ms=$(( (t1 - t0) / 1000000 ))
    line="$line  $name=$ok(${ms}ms)"
    echo "round=$round target=$name host=$host port=$port result=$ok elapsed_ms=$ms" >> "$F"
    sleep 0.2
  done
  echo "$line"
done

echo "" >> "$F"
echo "########## TLS timing from the Linux stack ##########" >> "$F"
for ip in 184.29.46.118 184.29.46.119 23.57.64.115; do
  for rep in 1 2; do
    echo "-- rep=$rep ip=$ip $(date '+%H:%M:%S')" >> "$F"
    curl -sS -k --http1.1 --max-time 20 --resolve "store.steampowered.com:443:$ip" \
      -o /dev/null \
      -w 'ip=%{remote_ip} http=%{http_code} conn=%{time_connect}s tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s size=%{size_download} exit=%{exitcode}\n' \
      https://store.steampowered.com/ >> "$F" 2>&1
  done
done

echo "" >> "$F"
echo "########## throughput control ##########" >> "$F"
curl -sS -o /dev/null --max-time 15 -r 0-20000000 \
  -w 'tuna http=%{http_code} bytes=%{size_download} speed=%{speed_download}B/s\n' \
  https://mirrors.tuna.tsinghua.edu.cn/ubuntu-releases/22.04/ubuntu-22.04.5-desktop-amd64.iso >> "$F" 2>&1

echo "wrote $F"
cat "$F"
