#!/usr/bin/env python3
"""99_redact.py -- deterministic redaction of the Phase 1 evidence tree.

Reads the raw capture directory (kept local, gitignored) and writes a redacted
mirror into the report directory (tracked). Only values that identify the
machine, the user, the account or the campus intranet are replaced; every
measurement, timestamp, status code and byte count is left untouched.

Rules (same intent as Phase 0's REDACTION.md):
  * private IPv4 (RFC1918 / link-local / CGNAT)  -> {{CLIENT_IP}}, {{GW}}, ...
  * MAC addresses (any separator)                -> {{MAC}}
  * hostname / user name                         -> {{HOST}} / {{USER}}
  * Steam account id                             -> {{U1_ID}}
  * CDN signed token                             -> {{CDN_TOKEN}}
  * public IPs, ASNs, CDN host names             -> kept verbatim

Usage:
  python -I 99_redact.py --src evidence/phase1 --dst reports/<phase1>/evidence \
      --map evidence/phase1/00-environment/redact-map.json
"""
import argparse
import json
import os
import re
import sys

SEMANTIC = {
    "client_ip": "{{CLIENT_IP}}",
    "gateway": "{{GW}}",
    "campus_dns": "{{CAMPUS_DNS}}",
    "wsl_ip": "{{WSL_GW}}",
}

PRIVATE_PREFIXES = ("10.", "192.168.", "169.254.", "127.")


def is_private(ip):
    if ip.startswith(PRIVATE_PREFIXES):
        return True
    m = re.match(r"^172\.(\d+)\.", ip)
    if m and 16 <= int(m.group(1)) <= 31:
        return True
    m = re.match(r"^100\.(\d+)\.", ip)
    if m and 64 <= int(m.group(1)) <= 127:
        return True
    return False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--dst", required=True)
    ap.add_argument("--map", required=True)
    args = ap.parse_args()

    with open(args.map, encoding="utf-8-sig") as fh:
        cfg = json.load(fh)

    fixed = {}
    for key, ph in SEMANTIC.items():
        v = (cfg.get(key) or "").strip()
        if v:
            fixed[v] = ph
    for key, ph in (("hostname", "{{HOST}}"), ("username", "{{USER}}"),
                    ("u1_id", "{{U1_ID}}")):
        v = (cfg.get(key) or "").strip()
        if v:
            fixed[v] = ph
    if cfg.get("ap_bssid"):
        fixed[cfg["ap_bssid"]] = "{{AP_BSSID}}"
    if cfg.get("wlan_mac"):
        fixed[cfg["wlan_mac"]] = "{{MAC}}"

    counters = {"fixed": {}, "private": {}, "mac": 0, "token": 0}
    ip_re = re.compile(r"\b(?:\d{1,3}\.){3}\d{1,3}\b")
    mac_re = re.compile(r"\b(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}\b")
    # PowerShell's Format-Table truncates columns, leaving prefixes like
    # "E8-BF-B8-37-E..." which still identify the adapter.
    mac_trunc_re = re.compile(r"\b(?:[0-9A-Fa-f]{2}[:-]){3,5}[0-9A-Fa-f]{1,2}\.\.\.")
    token_re = re.compile(r"(token=)[0-9a-fA-F]{16,}")

    def redact_ip(m):
        ip = m.group(0)
        if ip in fixed:
            counters["fixed"][ip] = counters["fixed"].get(ip, 0) + 1
            return fixed[ip]
        if not is_private(ip):
            return ip
        if ip not in counters["private"]:
            counters["private"][ip] = "{{PRIVATE_IP_%d}}" % (len(counters["private"]) + 1)
        return counters["private"][ip]

    per_file = {}
    for root, _dirs, files in os.walk(args.src):
        for name in sorted(files):
            if name == "redact-map.json":
                continue
            src_path = os.path.join(root, name)
            rel = os.path.relpath(src_path, args.src)
            dst_path = os.path.join(args.dst, rel)
            os.makedirs(os.path.dirname(dst_path), exist_ok=True)
            raw = open(src_path, "rb").read()
            try:
                text = raw.decode("utf-8")
            except UnicodeDecodeError:
                text = raw.decode("gbk", errors="replace")
            original = text

            for value, ph in sorted(fixed.items(), key=lambda kv: -len(kv[0])):
                if value and value in text:
                    text = text.replace(value, ph)

            text, mac_trunc_n = mac_trunc_re.subn("{{MAC}}", text)
            text, mac_n = mac_re.subn("{{MAC}}", text)
            mac_n += mac_trunc_n
            text, tok_n = token_re.subn(r"\1{{CDN_TOKEN}}", text)
            text = ip_re.sub(redact_ip, text)

            changed = sum(text.count(ph) for ph in set(fixed.values())) if text != original else 0
            per_file[rel] = {"bytes_in": len(raw), "bytes_out": len(text.encode("utf-8")),
                             "changed": text != original, "mac": mac_n, "token": tok_n}
            with open(dst_path, "w", encoding="utf-8", newline="") as fh:
                fh.write(text)
            counters["mac"] += mac_n
            counters["token"] += tok_n

    print(json.dumps({"files": len(per_file), "counters": counters,
                      "detail": per_file}, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
