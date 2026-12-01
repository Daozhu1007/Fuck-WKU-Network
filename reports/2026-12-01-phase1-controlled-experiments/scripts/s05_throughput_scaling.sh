#!/usr/bin/env bash
# s05_throughput_scaling.sh -- Phase 1: does throughput scale with connection count?
#
# Phase 0 claimed a 6-connection test to an Akamai image and reported ~35 KB/s
# aggregate, but no script and no raw output for that run exist in the archive
# (evidence/07-throughput only contains aliyun/cachefly/eccdnx). That claim is
# retracted in the erratum and re-measured here with a real, archived harness.
#
# Method: each stream is ONE curl process fetching a fixed number of objects on a
# keep-alive connection, so per-request handshake cost is paid once and does not
# contaminate the aggregate. The stream stops by itself (no kill), so every byte
# count and the wall time are trustworthy. Aggregate = total bytes / measured wall.
#
# If aggregate grows ~linearly with C -> per-flow rate limit.
# If aggregate saturates -> policer on the destination, or a shared bottleneck.
#
# Usage: ./s05_throughput_scaling.sh <outdir>
set -u

OUT="${1:-evidence/phase1}"
D="$OUT/05-throughput"
mkdir -p "$D"
F="$D/scaling.txt"
CSV="$D/scaling.csv"
: > "$F"
echo "target,concurrency,window_s,bytes,aggregate_Bps" > "$CSV"

AKAMAI="https://cdn.akamai.steamstatic.com/steam/apps/730/library_600x900.jpg"
CACHEFLY="http://cachefly.cachefly.net/10mb.test"
AKAMAI_N="${AKAMAI_N:-6}"     # ~228 KB per stream
CACHEFLY_N="${CACHEFLY_N:-3}" # 3 x 4 MB range per stream

stream_akamai() { # $1 outfile
  local out="$1" args=() i
  for ((i = 0; i < AKAMAI_N; i++)); do args+=(-o /dev/null "$AKAMAI"); done
  curl -sS --http1.1 "${args[@]}" -w '%{size_download}\n' 2>/dev/null |
    awk '{s+=$1} END {printf "%d\n", s+0}' > "$out"
}

stream_cachefly() { # $1 outfile
  local out="$1" args=() i
  for ((i = 0; i < CACHEFLY_N; i++)); do args+=(-r 0-3999999 -o /dev/null "$CACHEFLY"); done
  curl -sS --http1.1 "${args[@]}" -w '%{size_download}\n' 2>/dev/null |
    awk '{s+=$1} END {printf "%d\n", s+0}' > "$out"
}

run_case() { # $1 label  $2 concurrency
  local label="$1" c="$2" tmp t0 t1 i total=0 v
  tmp=$(mktemp -d)
  t0=$(date +%s.%N)
  for ((i = 1; i <= c; i++)); do
    if [ "$label" = "akamai_steamstatic" ]; then
      stream_akamai "$tmp/s$i" &
    else
      stream_cachefly "$tmp/s$i" &
    fi
  done
  wait
  t1=$(date +%s.%N)
  for ((i = 1; i <= c; i++)); do
    v=$(cat "$tmp/s$i" 2>/dev/null); v=${v:-0}
    total=$((total + v))
    echo "  stream $i: ${v} B" >> "$F"
  done
  rm -rf "$tmp"
  local wall agg
  wall=$(awk -v a="$t0" -v b="$t1" 'BEGIN{printf "%.2f", b-a}')
  agg=$(awk -v b="$total" -v w="$wall" 'BEGIN{printf "%.0f", (w>0? b/w : 0)}')
  echo "$label C=$c bytes=$total wall=${wall}s aggregate=${agg}B/s" | tee -a "$F"
  echo "$label,$c,$wall,$total,$agg" >> "$CSV"
}

echo "########## captured $(date '+%Y-%m-%d %H:%M:%S %Z') ##########" >> "$F"
echo "########## preflight HEAD ##########" >> "$F"
for u in "$AKAMAI" "$CACHEFLY"; do
  echo "-- $u" >> "$F"
  curl -sSI --max-time 15 "$u" 2>&1 | head -8 >> "$F"
done
echo "" >> "$F"

echo "########## Akamai asset x${AKAMAI_N}, concurrency 1 / 2 / 4 ##########" | tee -a "$F"
run_case "akamai_steamstatic" 1
run_case "akamai_steamstatic" 2
run_case "akamai_steamstatic" 4

echo "" >> "$F"
echo "########## Cachefly control (3 x 4 MB/stream), concurrency 1 / 4 ##########" | tee -a "$F"
run_case "cachefly" 1
run_case "cachefly" 4

echo "" >> "$F"
echo "wrote $F and $CSV"
cat "$CSV"
