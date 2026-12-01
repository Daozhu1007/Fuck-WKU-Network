#!/usr/bin/env bash
# s08b_wsl_throughput.sh -- Phase 1: same throughput measurement from the Linux stack.
#
# Run inside WSL:
#   wsl -d Ubuntu bash /mnt/d/.../s08b_wsl_throughput.sh /mnt/d/.../evidence/phase1
set -u
OUT="${1:-/mnt/d/Code/Fuck-WKU-Network/evidence/phase1}"
D="$OUT/08-wsl-stack"
mkdir -p "$D"
F="$D/wsl_throughput.txt"
: > "$F"

A="https://cdn.akamai.steamstatic.com/steam/apps/730/library_600x900.jpg"
args=()
for _ in $(seq 1 20); do args+=(-o /dev/null "$A"); done

t0=$(date +%s%N)
bytes=$(curl -sS --http1.1 "${args[@]}" -w '%{size_download}\n' 2>/dev/null |
        awk '{s+=$1} END {printf "%d", s+0}')
t1=$(date +%s%N)
ms=$(( (t1 - t0) / 1000000 ))
[ "$ms" -eq 0 ] && ms=1

{
  echo "captured=$(date '+%Y-%m-%d %H:%M:%S %Z')"
  echo "akamai_static bytes=$bytes wall_ms=$ms throughput_Bps=$(( bytes * 1000 / ms ))"
  curl -sS --http1.1 -r 0-4194303 -o /dev/null \
    -w 'cachefly4MB bytes=%{size_download} speed=%{speed_download}B/s\n' \
    http://cachefly.cachefly.net/10mb.test 2>&1
} | tee -a "$F"
