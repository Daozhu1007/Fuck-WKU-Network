#!/usr/bin/env bash
# s11_path_extra.sh -- Phase 1: extend the ICMP path map to the destinations that
# separate "path" from "vhost".
#
# 184.29.46.118 (store, broken) and 23.1.17.37 (store, also broken) both trace to
# 111.87.3.x after Cogent. 23.57.64.115 (store, works, ~117 KB/s) exits via a
# different campus gateway and Telia/GTT. To tell "this path is bad" apart from
# "this vhost is bad", the remaining edges need their egress identified too.
#
# ICMP only. Treated in the report as a coarse egress indicator, never as proof of
# the TCP path.
#
# Usage: ./s11_path_extra.sh <outdir>
set -u

OUT="${1:-evidence/phase1}"
D="$OUT/04-path"
mkdir -p "$D"
F="$D/icmp_path_extra.txt"
: > "$F"

echo "########## captured $(date '+%Y-%m-%d %H:%M:%S %Z') ##########" >> "$F"
for tgt in 184.29.46.119 23.62.105.36 111.1.166.69 112.90.90.90 23.55.210.102; do
  echo "" >> "$F"
  echo "===== tracert -d $tgt =====" >> "$F"
  tracert -d -w 900 -h 14 "$tgt" >> "$F" 2>&1
done

echo "wrote $F"
grep -E '=====|^ +[0-9]+' "$F" | head -100
