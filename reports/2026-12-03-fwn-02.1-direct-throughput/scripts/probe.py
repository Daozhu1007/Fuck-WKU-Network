"""Measure direct, bounded HTTPS transfers with fixed trial timing."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
import hashlib
from ipaddress import IPv4Address
import json
from pathlib import Path
import runpy
import socket
import subprocess
import tempfile
from threading import Event
import time
from urllib.parse import urlsplit


REPORTS = Path(__file__).resolve().parents[2]
FWN02 = runpy.run_path(str(REPORTS / "2026-12-02-fwn-02-campus-network/scripts/measure.py"))
TARGETS = {key: (url, size) for key, (url, size, _) in FWN02["TARGETS"].items()}
KERNEL = FWN02["KERNEL"]
KERNEL_SIZE = TARGETS["fastly"][1]
TARGETS.update({
    "tuna": (f"https://mirrors.tuna.tsinghua.edu.cn/kernel/v6.x/{KERNEL}", KERNEL_SIZE),
    "kernel-edge": (f"https://mirrors.edge.kernel.org/pub/linux/kernel/v6.x/{KERNEL}", KERNEL_SIZE),
    "kernel-www": (f"https://www.kernel.org/pub/linux/kernel/v6.x/{KERNEL}", KERNEL_SIZE),
})
BEIJING = timezone(timedelta(hours=8))
BLOCK_SIZE = 4 * 2**20


@dataclass(frozen=True)
class Transfer:
    target: str
    mib: int | None
    seconds: int
    delay: int = 0
    offset: int = 0


def public_ipv4(host):
    records = socket.getaddrinfo(host, 443, socket.AF_INET, socket.SOCK_STREAM)
    return sorted({record[4][0] for record in records if IPv4Address(record[4][0]).is_global})


def run_transfer(spec, args, dns, peer, epoch, signal=None, wait_for_signal=None):
    url, total_bytes = TARGETS[spec.target]
    if wait_for_signal is not None and not wait_for_signal.wait(timeout=12):
        return {"target": spec.target, "url": url, "pinned_peer": peer,
                "complete": False, "skipped": "No three full seconds at or above 29 Mb/s."}
    size = spec.mib * 2**20 if spec.mib else total_bytes
    span = f"{spec.offset}-{spec.offset + size - 1}" if spec.mib else None
    cmd = [
        "curl.exe", "--disable", "--ipv4", "--interface", args.wlan_ip, "--noproxy", "*",
        "--http1.1", "--silent", "--no-buffer", "--header", "Accept-Encoding: identity",
        "--max-filesize", str(size), "--connect-timeout", "6",
        "--max-time", str(spec.seconds), "--output", "-", "--write-out",
        "%{stderr}%{json}\n%{header_json}",
    ]
    if span:
        cmd += ["--range", span]
    if peer:
        cmd += ["--resolve", f"{urlsplit(url).hostname}:443:{peer}"]
    cmd.append(url)
    wait = epoch + spec.delay - time.monotonic()
    if wait > 0:
        time.sleep(wait)

    bins = {}
    digest = hashlib.sha256()
    block_hashes = {}
    block_digest = hashlib.sha256()
    received = 0
    previous_second = None
    first_ms = last_ms = None
    start_ms = round((time.monotonic() - epoch) * 1000)
    with tempfile.TemporaryFile() as meta, subprocess.Popen(
        cmd, stdout=subprocess.PIPE, stderr=meta
    ) as proc:
        while True:
            read_size = min(65536, BLOCK_SIZE - received % BLOCK_SIZE)
            chunk = proc.stdout.read1(read_size)
            if not chunk:
                break
            last_ms = round((time.monotonic() - epoch) * 1000)
            if first_ms is None:
                first_ms = last_ms
            second = last_ms // 1000
            if signal is not None and second != previous_second and not signal.is_set():
                if second >= 3 and all(bins.get(i, 0) * 8 >= 29_000_000 for i in range(second - 3, second)):
                    signal.set()
            previous_second = second
            bins[second] = bins.get(second, 0) + len(chunk)
            digest.update(chunk)
            if args.plan == "segments":
                block_digest.update(chunk)
                if (received + len(chunk)) % BLOCK_SIZE == 0:
                    block_hashes[spec.offset + received // BLOCK_SIZE * BLOCK_SIZE] = block_digest.hexdigest()
                    block_digest = hashlib.sha256()
            received += len(chunk)
        code = proc.wait()
        meta.seek(0)
        raw, _, headers_raw = meta.read().decode("utf-8", errors="replace").partition("\n")

    timing = json.loads(raw) if raw else {}
    headers = json.loads(headers_raw) if headers_raw else {}
    status = timing.get("response_code")
    address = timing.get("remote_ip")
    remote = address if address and IPv4Address(address).is_global else None
    on_wlan = timing.get("local_ip") == args.wlan_ip if timing.get("local_ip") else None
    matching_route = on_wlan and remote and remote in dns and (peer is None or peer == remote)
    if span:
        exact_response = status == 206 and headers.get("content-range") == [f"bytes {span}/{total_bytes}"]
    else:
        exact_response = status == 200 and headers.get("content-length") == [str(total_bytes)]
    identity = headers.get("content-encoding", ["identity"]) == ["identity"]
    valid_response = bool(
        exact_response and identity and matching_route
        and timing.get("ssl_verify_result") == 0 and timing.get("http_version") == "1.1"
        and timing.get("size_download") == received and received <= size
    )
    complete = valid_response and code == 0 and received == size
    result = {
        "target": spec.target, "url": url, "requested_version": "1.1",
        "http_version": timing.get("http_version"), "peer": remote, "pinned_peer": peer,
        "dns_ipv4": dns, "on_wlan": on_wlan, "status": status, "curl_exit": code,
        "range": span, "content_range": headers.get("content-range"),
        "cache": headers.get("x-cache"), "served_by": headers.get("x-served-by"),
        "alt_svc": headers.get("alt-svc"), "tls_verify": timing.get("ssl_verify_result"),
        "tcp_s": timing.get("time_connect"), "ttfb_s": timing.get("time_starttransfer"),
        "total_s": timing.get("time_total"), "bytes": received, "valid_response": valid_response,
        "complete": complete, "sha256": digest.hexdigest() if complete else None,
        "start_ms": start_ms, "first_ms": first_ms, "last_ms": last_ms, "bins_bytes": bins,
    }
    if args.plan == "segments" and complete:
        result["sha256_by_4mib_offset"] = block_hashes
    return result


def trials(args):
    if args.plan == "pulse":
        primary = Transfer("fastly", 128, 25)
        same = Transfer("fastly", 64, 9, delay=7)
        cross = Transfer(args.companion, 64, 9, delay=7)
        return [(label, 3, specs) for label, specs in (
            ("solo", [primary]), ("same", [primary, same]), ("cross", [primary, cross]),
            ("cross", [primary, cross]), ("same", [primary, same]), ("solo", [primary]),
        )]
    if args.plan == "burst":
        spec = Transfer("fastly", 96, 16)
        return [(label, quiet, [spec]) for label, quiet in (
            ("condition", 3), ("short", 2), ("long", 25), ("long", 25), ("short", 2),
        )]
    if args.plan == "scope":
        primary = Transfer("fastly", 140, 32)
        alternate_peer = Transfer("fastly", 140, 10)
        separate_origin = Transfer("tuna", 64, 10)
        return [(label, 3, [primary, alternate_peer if label == "other-fastly-ip" else separate_origin])
                for label in ("tuna", "other-fastly-ip", "other-fastly-ip", "tuna")]
    if args.plan == "screen":
        return [(name, 2, [Transfer(name, 2, 12)]) for name in TARGETS]
    if args.plan == "access":
        return [(name, 1, [Transfer(name, 4, 12)]) for name in ("tuna", "fastly")]
    if args.plan == "aliases":
        order = ("ustc", "ustc-unicom", "ustc-unicom", "ustc", "ustc", "ustc-unicom")
        return [(name, 3, [Transfer(name, 8, 24)]) for name in order]
    if args.plan == "full":
        return [(name, 3, [Transfer(name, None, 220)]) for name in (args.primary, args.alternate)]
    single = [Transfer(args.primary, 32, 90)]
    split = [Transfer(args.primary, args.split_mib, 90),
             Transfer(args.alternate, 32 - args.split_mib, 90, offset=args.split_mib * 2**20)]
    return [(label, 3, single if label == "single" else split)
            for label in ("single", "split", "split", "single", "single", "split")]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("plan", choices=("pulse", "burst", "scope", "screen", "aliases", "full", "segments", "access"))
    parser.add_argument("--wlan-ip", required=True, type=IPv4Address)
    kernel_sources = [name for name, (_, size) in TARGETS.items() if size == KERNEL_SIZE]
    parser.add_argument("--primary", choices=kernel_sources, default="fastly")
    parser.add_argument("--alternate", choices=kernel_sources, default="tuna")
    parser.add_argument("--companion", choices=[name for name in TARGETS if name != "fastly"],
                        default="nvidia-akamai")
    parser.add_argument("--split-mib", choices=(20, 24), type=int, default=20)
    parser.add_argument("--natural-dns", action="store_true")
    args = parser.parse_args()
    if args.plan in ("access", "aliases", "scope") and args.natural_dns:
        parser.error(f"{args.plan} requires the specified peers.")
    args.wlan_ip = str(args.wlan_ip)
    plan = trials(args)
    targets = {spec.target for _, _, specs in plan for spec in specs}
    if args.plan == "access":
        # Reuse the same DNS-published peers measured on WKU-VPN for both SSIDs.
        dns = {"fastly": ["151.101.65.176"], "tuna": ["101.6.15.130"]}
    else:
        dns = {name: public_ipv4(urlsplit(TARGETS[name][0]).hostname) for name in targets}
    if not all(dns.values()):
        raise SystemExit("A target did not resolve to a public IPv4 address.")

    pins = {name: addresses[0] for name, addresses in dns.items()}
    if "151.101.65.176" in dns.get("fastly", []):
        pins["fastly"] = "151.101.65.176"
    if args.plan == "aliases":
        overlap = sorted(set(dns["ustc"]) & set(dns["ustc-unicom"]))
        if not overlap:
            raise SystemExit("The alias comparison requires a shared DNS-published IPv4 address.")
        pins.update({"ustc": overlap[0], "ustc-unicom": overlap[0]})
    if args.natural_dns:
        pins = dict.fromkeys(targets)
    if args.plan == "scope":
        other_fastly_peers = [address for address in dns["fastly"] if address != pins["fastly"]]
        if not other_fastly_peers:
            parser.error("scope needs two DNS-published Fastly IPv4 addresses.")
        other_fastly = other_fastly_peers[-1]

    with ThreadPoolExecutor(max_workers=2) as pool:
        for trial, (label, quiet, specs) in enumerate(plan, 1):
            time.sleep(quiet)
            wall = datetime.now(BEIJING).isoformat(timespec="milliseconds")
            epoch = time.monotonic()
            if args.plan == "scope":
                primary, companion = specs
                signal = Event()
                companion_peer = other_fastly if label == "other-fastly-ip" else pins[companion.target]
                jobs = [
                    pool.submit(run_transfer, primary, args, dns[primary.target], pins[primary.target], epoch, signal=signal),
                    pool.submit(run_transfer, companion, args, dns[companion.target], companion_peer, epoch, wait_for_signal=signal),
                ]
            else:
                jobs = [pool.submit(run_transfer, spec, args, dns[spec.target], pins[spec.target], epoch)
                        for spec in specs]
            rows = [job.result() for job in jobs]
            for flow, row in enumerate(rows, 1):
                print(json.dumps({
                    "plan": args.plan, "trial": trial, "label": label, "flow": flow,
                    "time": wall, "requested_quiet_s": quiet, **row,
                }), flush=True)
            if any(row.get("status") == 429 for row in rows):
                break


if __name__ == "__main__":
    main()
