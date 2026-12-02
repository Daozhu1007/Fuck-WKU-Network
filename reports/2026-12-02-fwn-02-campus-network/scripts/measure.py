"""Measure bounded direct HTTPS ranges on the Windows WLAN under study."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
import hashlib
from ipaddress import IPv4Address
import json
import os
import subprocess
import tempfile
from threading import Barrier
import time


KERNEL = "linux-6.12.tar.xz"
MIRROR_PATH = f"kernel.org/linux/kernel/v6.x/{KERNEL}"
NVIDIA_PATH = "XFree86/Linux-x86_64/570.144/NVIDIA-Linux-x86_64-570.144.run"
TARGETS = {
    "fastly": (f"https://cdn.kernel.org/pub/linux/kernel/v6.x/{KERNEL}", 147906904, 8),
    "ustc": (f"https://mirrors.ustc.edu.cn/{MIRROR_PATH}", 147906904, 8),
    "ustc-unicom": (f"https://unicom.mirrors.ustc.edu.cn/{MIRROR_PATH}", 147906904, 8),
    "nvidia-akamai": (f"https://download.nvidia.com/{NVIDIA_PATH}", 375742470, 4),
}
PLANS = {
    "matrix": [
        ("fastly",), ("ustc",), ("fastly", "fastly"), ("fastly", "ustc"),
        ("ustc", "ustc"), ("ustc",), ("fastly",),
    ],
    "repeat": [("ustc",), ("fastly",), ("fastly", "ustc"), ("ustc-unicom",)],
    "akamai": [("nvidia-akamai",), ("ustc",), ("nvidia-akamai",)],
}


def measure(target, wlan_ip, barrier, epoch):
    url, total_size, mib = TARGETS[target]
    size = mib * 2**20
    span = f"0-{size - 1}"
    cmd = [
        "curl.exe", "--disable", "--ipv4", "--noproxy", "*", "--http1.1",
        "--silent", "--no-buffer", "--header", "Accept-Encoding: identity",
        "--range", span, "--max-filesize", str(size), "--connect-timeout", "8",
        "--max-time", "24", "--output", "-", "--write-out",
        "%{stderr}%{json}\n%{header_json}", url,
    ]
    digest = hashlib.sha256()
    buckets = {}
    first_ms = last_ms = None
    barrier.wait()
    started_ms = round((time.monotonic() - epoch()) * 1000)
    with tempfile.TemporaryFile() as meta, subprocess.Popen(
        cmd, stdout=subprocess.PIPE, stderr=meta
    ) as proc:
        while chunk := proc.stdout.read1(65536):
            last_ms = round((time.monotonic() - epoch()) * 1000)
            if first_ms is None:
                first_ms = last_ms
            second = last_ms // 1000
            buckets[second] = buckets.get(second, 0) + len(chunk)
            digest.update(chunk)
        code = proc.wait()
        meta.seek(0)
        transfer, _, raw_headers = meta.read().decode("utf-8", errors="replace").partition("\n")
    timing = json.loads(transfer)
    headers = json.loads(raw_headers)
    body_size = sum(buckets.values())
    range_ok = headers.get("content-range") == [f"bytes {span}/{total_size}"]
    range_ok &= headers.get("content-encoding", ["identity"]) == ["identity"]
    complete = code == 0 and timing["response_code"] == 206 and range_ok and body_size == size
    peer = timing["remote_ip"]
    if peer and not IPv4Address(peer).is_global:
        peer = "[NON_PUBLIC]"
    return {
        "target": target, "url": url, "range": span, "max_bytes": size,
        "public_peer": peer or None, "on_wlan": timing["local_ip"] == wlan_ip if timing["local_ip"] else None,
        "curl_exit": code, "http_status": timing["response_code"], "http_version": timing["http_version"],
        "content_range": headers.get("content-range"), "content_encoding": headers.get("content-encoding"),
        "x_cache": headers.get("x-cache"), "range_ok": range_ok, "complete": complete,
        "body_bytes": body_size, "curl_body_bytes": timing["size_download"],
        "sha256": digest.hexdigest() if complete else None,
        "dns_s": timing["time_namelookup"], "tcp_s": timing["time_connect"],
        "tls_s": timing["time_appconnect"], "ttfb_s": timing["time_starttransfer"],
        "total_s": timing["time_total"], "start_ms": started_ms,
        "first_body_ms": first_ms, "last_body_ms": last_ms, "bytes_per_second_bin": buckets,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("plan", choices=PLANS)
    plan = parser.parse_args().plan
    wlan_ip = str(IPv4Address(os.environ["FWN02_WLAN_IPV4"]))
    with ThreadPoolExecutor(max_workers=2) as pool:
        for trial, targets in enumerate(PLANS[plan], start=1):
            clock = {}

            def start_trial():
                clock["wall"] = datetime.now().astimezone().isoformat(timespec="milliseconds")
                clock["monotonic"] = time.monotonic()

            barrier = Barrier(len(targets), action=start_trial)
            jobs = [pool.submit(measure, target, wlan_ip, barrier, lambda: clock["monotonic"]) for target in targets]
            for flow, job in enumerate(jobs, start=1):
                row = job.result()
                print(json.dumps({"plan": plan, "trial": trial, "flow": flow, "trial_time": clock["wall"], **row}), flush=True)
            time.sleep(2)


if __name__ == "__main__":
    main()
