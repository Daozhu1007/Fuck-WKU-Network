#!/usr/bin/env bash
# s07_steam_audit.sh -- Phase 1: audit the download that Phase 0 described as
# "46 minutes at ~0.9 Mbps, 0.2%".
#
# Two things are checked here and nothing is inferred:
#   1. Does content_log.txt actually cover the whole window, and what is the rate
#      series? (Phase 0 archived only 7 rate lines, 13:08-13:14, while the report
#      quoted a line at 13:54.)
#   2. Does the on-disk manifest agree with the integral of that rate series?
#      (BytesDownloaded is authoritative for how much actually moved.)
#
# Usage: ./s07_steam_audit.sh <outdir>
set -u

OUT="${1:-evidence/phase1}"
D="$OUT/07-steam-audit"
mkdir -p "$D"
F="$D/audit.txt"
LOG="/c/Program Files (x86)/Steam/logs/content_log.txt"
ACF="/e/SteamLibrary/steamapps/appmanifest_960170.acf"
: > "$F"

echo "########## captured $(date '+%Y-%m-%d %H:%M:%S %Z') ##########" >> "$F"
echo "log=$LOG" >> "$F"
echo "log_mtime=$(stat -c '%y' "$LOG" 2>/dev/null)" >> "$F"
echo "manifest_mtime=$(stat -c '%y' "$ACF" 2>/dev/null)" >> "$F"
echo "" >> "$F"

echo "########## rate series, 2026-12-01 ##########" >> "$F"
grep '^\[2026-12-01.*Current download rate' "$LOG" > "$D/rates_2026-12-01.txt"
wc -l < "$D/rates_2026-12-01.txt" | awk '{print "rate_lines="$1}' >> "$F"
head -3 "$D/rates_2026-12-01.txt" >> "$F"
echo "..." >> "$F"
tail -3 "$D/rates_2026-12-01.txt" >> "$F"
echo "" >> "$F"

echo "########## session events, 2026-12-01 ##########" >> "$F"
grep -E '^\[2026-12-01.*(Created download interface|Failed to download|preallocated|update started|AuthenticateDepotID|allowing redirects|Current download rate)' "$LOG" \
  | grep -vE 'Current download rate' > "$D/session_events.txt"
cat "$D/session_events.txt" >> "$F"
echo "" >> "$F"

echo "########## last log line of the day ##########" >> "$F"
grep '^\[2026-12-01' "$LOG" | tail -3 >> "$F"
echo "" >> "$F"

echo "########## manifest ##########" >> "$F"
grep -E '"(name|StateFlags|BytesToDownload|BytesDownloaded)"' "$ACF" >> "$F"
echo "" >> "$F"

echo "########## derived ##########" >> "$F"
python - "$D/rates_2026-12-01.txt" "$ACF" >> "$F" 2>&1 <<'PY'
import re, sys, datetime

path, acf = sys.argv[1], sys.argv[2]
rows = []
for line in open(path, encoding="utf-8", errors="replace"):
    m = re.match(r"\[(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d)\]\s+Current download rate:\s+([\d.]+)\s+Mbps", line.strip())
    if m:
        rows.append((datetime.datetime.strptime(m.group(1), "%Y-%m-%d %H:%M:%S"), float(m.group(2))))
if not rows:
    print("no rate lines parsed"); sys.exit(0)
t0, r0 = rows[0]; t1, r1 = rows[-1]
span = (t1 - t0).total_seconds()
mean = sum(r for _, r in rows) / len(rows)
print("rate_lines_parsed=%d" % len(rows))
print("first=%s  last=%s  span=%.0f s (%.1f min)" % (t0, t1, span, span / 60.0))
print("mean=%.3f Mbps  min=%.3f  max=%.3f" % (mean, min(r for _, r in rows), max(r for _, r in rows)))
implied = mean * 1e6 / 8 * span
print("implied_bytes_from_mean=%.0f (%.1f MB)" % (implied, implied / 1e6))
print("at_0.9Mbps_46min=%.1f MB" % (0.9e6 / 8 * 46 * 60 / 1e6))

txt = open(acf, encoding="utf-8", errors="replace").read()
def field(name):
    m = re.search(r'"%s"\s+"(\d+)"' % name, txt)
    return int(m.group(1)) if m else 0
bd, btd = field("BytesDownloaded"), field("BytesToDownload")
print("BytesDownloaded=%d  BytesToDownload=%d  progress=%.2f%%" % (bd, btd, 100.0 * bd / btd if btd else 0))
if span:
    print("observed_mean_from_manifest=%.3f Mbps" % (bd * 8 / span / 1e6))
print("46min_at_0.9Mbps_progress=%.2f%%" % (0.9e6 / 8 * 46 * 60 / btd * 100 if btd else 0))
PY

echo "" >> "$F"
echo "wrote $F"
cat "$F" | tail -30
