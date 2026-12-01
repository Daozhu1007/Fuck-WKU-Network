#!/usr/bin/env bash
# s06_retransmit_counters.sh -- Phase 1: segment retransmission ratio, measured from
# the Windows TCP stack counters around a fixed-duration transfer.
#
# This replaces Phase 0's inference of "20% SYN loss" from connection success rates.
# A retransmission ratio is a direct, session-level loss proxy: it counts segments
# the stack had to resend because no ACK came back. Counters are system-wide, so the
# window is kept short and no other bulk transfer is started during it.
#
# Usage: ./s06_retransmit_counters.sh <outdir>
set -u

OUT="${1:-evidence/phase1}"
D="$OUT/06-loss"
mkdir -p "$D"
F="$D/${OUTNAME:-retransmit}.txt"
: > "$F"

AKAMAI="https://cdn.akamai.steamstatic.com/steam/apps/730/library_600x900.jpg"
CACHEFLY="http://cachefly.cachefly.net/10mb.test"
AKAMAI_N="${AKAMAI_N:-10}"     # ~380 KB total
CACHEFLY_N="${CACHEFLY_N:-3}"  # 3 x 4 MB range

# Order of the eight IPv4/TCP counters as printed by netstat -s -p tcp:
# active opens, passive opens, failed attempts, resets, current, segments recv,
# segments sent, segments retransmitted.
# -n is required: without it netstat reverse-resolves every active connection and
# can block for minutes on unresolvable addresses.
snap() { netstat -s -p tcp -n | awk -F'=' '/=/{gsub(/[ \t]/,"",$2); print $2}' | head -8 | paste -sd' ' -; }

sustained() { # $1 url  $2 outfile  $3 count
  local url="$1" out="$2" n="$3" args=() i
  for ((i = 0; i < n; i++)); do args+=(-o /dev/null "$url"); done
  curl -sS --http1.1 "${args[@]}" -w '%{size_download}\n' 2>/dev/null |
    awk '{s+=$1} END {printf "%d\n", s+0}' > "$out"
}

measure() { # $1 label  $2 url  $3 count  $4 assumed seconds
  local label="$1" url="$2" n="$3" w="$4" tmp t0 t1
  tmp=$(mktemp)
  echo "===== $label  $(date '+%H:%M:%S') =====" >> "$F"
  local before after
  before=$(snap)
  echo "before: $before" >> "$F"
  t0=$(date +%s.%N)
  sustained "$url" "$tmp" "$n"
  t1=$(date +%s.%N)
  after=$(snap)
  local bytes wall
  bytes=$(cat "$tmp")
  wall=$(awk -v a="$t0" -v b="$t1" 'BEGIN{printf "%.2f", b-a}')
  rm -f "$tmp"
  echo "after : $after" >> "$F"
  echo "bytes=$bytes wall=${wall}s" >> "$F"
  awk -v b="$before" -v a="$after" -v n="$bytes" -v w="$wall" -v l="$label" 'BEGIN{
    split(b,x," "); split(a,y," ");
    dsent=y[7]-x[7]; dret=y[8]-x[8]; dfail=y[3]-x[3]; dreset=y[4]-x[4];
    printf "%s: segments_sent_delta=%d retransmitted_delta=%d ratio=%.3f%% failed_conn_delta=%d reset_delta=%d bytes=%d throughput=%.0fB/s\n",
      l, dsent, dret, (dsent>0? 100.0*dret/dsent:0), dfail, dreset, n, (w>0? n/w : 0);
  }' | tee -a "$F"
  echo "" >> "$F"
}

echo "########## captured $(date '+%Y-%m-%d %H:%M:%S %Z') ##########" >> "$F"
measure "akamai_steamstatic" "$AKAMAI" "$AKAMAI_N" 0
measure "cachefly_control" "$CACHEFLY" "$CACHEFLY_N" 0

echo "wrote $F"
