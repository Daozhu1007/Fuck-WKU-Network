#!/usr/bin/env bash
# s04_path_hops.sh -- Phase 1: ICMP path to the current store edges.
#
# Scope limit, stated up front: this is an ICMP path only. It cannot prove the TCP
# path, and Phase 0's mistake was to treat exactly this output as proof of the exit
# architecture. It is used here for one narrow purpose: check whether the edges the
# resolvers return right now sit on the same ICMP path as the ones Phase 0 traced,
# and where ICMP stops answering.
#
# Usage: ./s04_path_hops.sh <outdir>
set -u

OUT="${1:-evidence/phase1}"
D="$OUT/04-path"
mkdir -p "$D"
F="$D/icmp_path.txt"
: > "$F"

echo "########## captured $(date '+%Y-%m-%d %H:%M:%S %Z') ##########" >> "$F"
echo "" >> "$F"

for hop in 60.12.37.193 219.158.113.114 219.158.6.90 38.142.245.9; do
  echo "===== ping $hop (6x) =====" >> "$F"
  ping -n 6 -w 900 "$hop" >> "$F" 2>&1
  echo "" >> "$F"
done

for tgt in 184.29.46.118 23.57.64.115 23.1.17.37 23.55.179.24; do
  echo "===== tracert -d $tgt =====" >> "$F"
  tracert -d -w 900 -h 14 "$tgt" >> "$F" 2>&1
  echo "" >> "$F"
done

echo "===== ping the store VIP directly (ICMP expected filtered) =====" >> "$F"
ping -n 4 -w 900 184.29.46.118 >> "$F" 2>&1

echo "wrote $F"
