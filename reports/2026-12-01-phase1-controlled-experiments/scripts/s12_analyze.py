#!/usr/bin/env python3
"""s12_analyze.py -- aggregate the Phase 1 evidence into one summary table.

This does no measurement. It only re-reads the raw files produced by s01/s05/s06/s07
so the numbers quoted in the report can be regenerated from the archive.

Usage: python -I s12_analyze.py <evidencedir>
"""
import collections
import csv
import os
import re
import statistics
import sys


def section(title):
    print()
    print("=" * 78)
    print(title)
    print("=" * 78)


def band(ms, ok, timeout_ms):
    if not ok:
        return "timeout"
    if ms < 50:
        return "<50ms"
    if ms < 500:
        return "50-500ms"
    if ms < 1500:
        return "0.5-1.5s"
    if ms < 4000:
        return "1.5-4s"
    return "4s+"


def main():
    d = sys.argv[1] if len(sys.argv) > 1 else "evidence/phase1"

    section("E1  TCP establishment, Windows stack (s01, 6 s timeout, 8 interleaved rounds)")
    path = os.path.join(d, "01-handshake", "bands_short.csv")
    rows = list(csv.DictReader(open(path, encoding="utf-8")))
    g = collections.defaultdict(list)
    for r in rows:
        g[r["target"]].append((r["result"] == "OK", float(r["elapsed_ms"])))
    print("%-24s %3s %5s %8s %8s %s" % ("target", "n", "ok", "min", "median", "bands"))
    for t, v in g.items():
        ok = [m for s, m in v if s]
        med = statistics.median(ok) if ok else float("nan")
        bands = collections.Counter(band(m, s, 6000) for s, m in v)
        print("%-24s %3d %5d %8.0f %8.0f %s"
              % (t, len(v), len(ok), min(ok) if ok else -1, med, dict(bands)))

    section("E1b store VIP, 25 s timeout (s01 long run)")
    rows = list(csv.DictReader(open(os.path.join(d, "01-handshake", "bands_long.csv"), encoding="utf-8")))
    ok = [float(r["elapsed_ms"]) for r in rows if r["result"] == "OK"]
    fa = [float(r["elapsed_ms"]) for r in rows if r["result"] != "OK"]
    print("attempts=%d ok=%d fail=%d" % (len(rows), len(ok), len(fa)))
    print("ok_ms   =", [round(x) for x in ok])
    print("fail_ms =", [round(x) for x in fa])

    section("E2  Throughput vs concurrency (s05)")
    path = os.path.join(d, "05-throughput", "scaling.csv")
    for r in csv.DictReader(open(path, encoding="utf-8")):
        print("%-20s C=%s window=%ss bytes=%s aggregate=%s B/s"
              % (r["target"], r["concurrency"], r["window_s"], r["bytes"], r["aggregate_Bps"]))

    section("E3  TCP counters around fixed transfers (s06)")
    txt = open(os.path.join(d, "06-loss", "retransmit.txt"), encoding="utf-8", errors="replace").read()
    for line in txt.splitlines():
        if "retransmitted_delta" in line or "bytes=" in line:
            print(line)

    section("E4  Steam download audit (s07)")
    txt = open(os.path.join(d, "07-steam-audit", "audit.txt"), encoding="utf-8", errors="replace").read()
    started = False
    for line in txt.splitlines():
        if "derived" in line:
            started = True
        elif started and line.strip():
            print(line)

    section("E5  WSL2 stack connect latency (s08)")
    path = os.path.join(d, "08-wsl-stack", "wsl_connect.txt")
    g = collections.defaultdict(list)
    for line in open(path, encoding="utf-8", errors="replace"):
        m = re.match(r"round=\d+ target=(\S+) host=(\S+) port=(\d+) result=(\w+) elapsed_ms=(\d+)", line.strip())
        if m:
            g[m.group(1)].append((m.group(4) == "OK", int(m.group(5))))
    for t, v in g.items():
        ok = [m for s, m in v if s]
        print("%-16s n=%d ok=%d samples=%s" % (t, len(v), len(ok), [m for s, m in v]))


if __name__ == "__main__":
    main()
