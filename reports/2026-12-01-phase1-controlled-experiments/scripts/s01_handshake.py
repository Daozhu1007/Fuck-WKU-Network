#!/usr/bin/env python3
"""s01_handshake.py -- Phase 1 TCP handshake band measurement.

Why this exists
---------------
Phase 0 reported "20% SYN loss" for 184.29.46.118:443 from two probes that are
not comparable: 4/20 successes with a 6 s timeout (evidence/06-loss-stats) and
12/15 successes with a 5 s timeout (evidence/12-interleaved). A 6 s timeout
truncates Windows' own SYN retry schedule (SYN at t=0, +3 s, +9 s, +21 s), so
"failed at 6 s" is not "SYN lost", it is "not established within 6 s".

This script measures the *distribution of establishment latency* instead, with
fixed, matched timeouts, round-robin across targets so that any time-varying
path condition hits every target equally.

Outputs (CSV, one row per attempt):
  <out>/01-handshake/bands_short.csv   8 rounds, 6 s timeout, 10 targets
  <out>/01-handshake/bands_long.csv    12 attempts, 25 s timeout, store VIP only

Usage:
  python -I s01_handshake.py <outdir>
"""
import csv
import os
import socket
import sys
import time

SHORT_TIMEOUT = 6.0
LONG_TIMEOUT = 25.0

# name, host, port, role
SHORT_TARGETS = [
    ("store_vip_443",    "184.29.46.118",   443,  "anomaly"),
    ("store_vip_80",     "184.29.46.118",   80,   "same-ip other-port"),
    ("store_vip_8443",   "184.29.46.118",   8443, "same-ip closed-port"),
    ("store_119_443",    "184.29.46.119",   443,  "same-/24 control"),
    ("store_120_443",    "184.29.46.120",   443,  "same-/24 control"),
    ("store_alt_443",    "23.57.64.115",    443,  "alt store edge (DoH)"),
    ("store_new_443",    "23.1.17.37",      443,  "alt store edge (AliDNS, new)"),
    ("akamai_static",    "23.55.179.24",    443,  "Akamai static, slow but opens"),
    ("steam_api",        "23.219.170.50",   443,  "Steam API, healthy control"),
    ("cachefly",         "205.234.175.175", 443,  "US server control"),
]
SHORT_ROUNDS = 8
ROUND_GAP = 0.30

LONG_TARGET = ("store_vip_443_long", "184.29.46.118", 443)
LONG_ATTEMPTS = 12


def tcp_probe(host, port, timeout):
    """Non-blocking connect; returns (ok, elapsed_ms, errname)."""
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setblocking(False)
    t0 = time.perf_counter()
    try:
        s.connect((host, port))
        ok, err = True, ""
    except BlockingIOError:
        ok, err = False, ""
    except OSError as e:
        s.close()
        return False, (time.perf_counter() - t0) * 1000.0, type(e).__name__
    if not ok:
        try:
            import select
            _, w, x = select.select([], [s], [s], timeout)
        except OSError:
            s.close()
            return False, (time.perf_counter() - t0) * 1000.0, "select"
        if not w and not x:
            s.close()
            return False, (time.perf_counter() - t0) * 1000.0, "timeout"
        soerr = s.getsockopt(socket.SOL_SOCKET, socket.SO_ERROR)
        elapsed = (time.perf_counter() - t0) * 1000.0
        s.close()
        if soerr == 0:
            return True, elapsed, ""
        return False, elapsed, "soerr=%d" % soerr
    elapsed = (time.perf_counter() - t0) * 1000.0
    s.close()
    return True, elapsed, ""


def band(ms, ok, timeout_ms):
    if not ok:
        return "timeout>%.0fs" % (timeout_ms / 1000.0)
    if ms < 50:
        return "<50ms"
    if ms < 500:
        return "50-500ms"
    if ms < 3000:
        return "0.5-3s"
    if ms < 10000:
        return "3-10s"
    return "10s+"


def main():
    outdir = sys.argv[1] if len(sys.argv) > 1 else "evidence/phase1"
    d = os.path.join(outdir, "01-handshake")
    os.makedirs(d, exist_ok=True)

    short_csv = os.path.join(d, "bands_short.csv")
    rows = []
    t_start = time.time()
    print("short run: %d rounds x %d targets, timeout %.0fs" % (SHORT_ROUNDS, len(SHORT_TARGETS), SHORT_TIMEOUT))
    for rnd in range(1, SHORT_ROUNDS + 1):
        line = "round %2d " % rnd
        for name, host, port, role in SHORT_TARGETS:
            ok, ms, err = tcp_probe(host, port, SHORT_TIMEOUT)
            ts = time.strftime("%Y-%m-%d %H:%M:%S")
            rows.append([ts, rnd, name, host, port, role, "OK" if ok else "FAIL",
                         "%.1f" % ms, err, band(ms, ok, SHORT_TIMEOUT * 1000)])
            line += "%s=%s(%.0fms) " % (name.replace("_443", "").replace("store_vip", "vip"),
                                        "OK" if ok else "TO", ms)
        print(line)
        time.sleep(ROUND_GAP)

    with open(short_csv, "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow(["timestamp", "round", "target", "host", "port", "role",
                    "result", "elapsed_ms", "error", "band"])
        w.writerows(rows)
    print("elapsed %.1fs -> %s" % (time.time() - t_start, short_csv))

    # ---------- long timeout on the anomaly only ----------
    long_csv = os.path.join(d, "bands_long.csv")
    name, host, port = LONG_TARGET
    lrows = []
    print("\nlong run: %d attempts to %s:%d, timeout %.0fs" % (LONG_ATTEMPTS, host, port, LONG_TIMEOUT))
    for i in range(1, LONG_ATTEMPTS + 1):
        ok, ms, err = tcp_probe(host, port, LONG_TIMEOUT)
        lrows.append([time.strftime("%Y-%m-%d %H:%M:%S"), i, host, port,
                      "OK" if ok else "FAIL", "%.1f" % ms, err,
                      band(ms, ok, LONG_TIMEOUT * 1000)])
        print("attempt %2d %s %.1fms %s" % (i, "OK" if ok else "FAIL", ms, err))
        time.sleep(0.5)
    with open(long_csv, "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow(["timestamp", "attempt", "host", "port", "result", "elapsed_ms", "error", "band"])
        w.writerows(lrows)
    print("-> %s" % long_csv)


if __name__ == "__main__":
    main()
