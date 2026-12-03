"""Compare the same Steam depot chunks across direct content origins."""

import argparse
from datetime import datetime
import hashlib
from ipaddress import IPv4Address
import json
from pathlib import Path
import runpy
import time

import httpx

from probe import BEIJING, REPORTS


SOURCES = {
    "clngaa": "http://dl.steam.clngaa.com",
    "eccdnx": "http://st.dl.eccdnx.com",
    "akamai": "https://steampipe.akamaized.net",
    "tokyo": "https://cache2-tyo3.steamcontent.com",
}


def measure(source, depot, chunk, wlan_ip):
    chunk_id, expected = chunk
    origin = SOURCES[source]
    received = 0
    digest = hashlib.sha256()
    row = {"source": source, "origin": origin, "expected_bytes": expected}
    with httpx.Client(
        transport=httpx.HTTPTransport(local_address=wlan_ip, trust_env=False),
        trust_env=False, follow_redirects=False, timeout=httpx.Timeout(6),
        headers={"Accept-Encoding": "identity", "User-Agent": "Valve/Steam HTTP Client 1.0"},
    ) as client:
        start = time.monotonic()
        try:
            with client.stream("GET", f"{origin}/depot/{depot}/chunk/{chunk_id}") as response:
                row["headers_s"] = round(time.monotonic() - start, 4)
                row["status"] = response.status_code
                stream = response.extensions["network_stream"]
                remote = stream.get_extra_info("server_addr")
                local = stream.get_extra_info("client_addr")
                row["peer"] = remote[0] if remote and IPv4Address(remote[0]).is_global else None
                row["on_wlan"] = bool(local and local[0] == wlan_ip)
                row["http_version"] = response.http_version
                if response.status_code == 200 and response.headers.get("Content-Encoding", "identity") == "identity":
                    for block in response.iter_raw(chunk_size=16384):
                        received += len(block)
                        if received > expected or time.monotonic() - start > 12:
                            row["error"] = "body limit"
                            break
                        digest.update(block)
        except (httpx.HTTPError, OSError) as error:
            row["error"] = type(error).__name__
        row["total_s"] = round(time.monotonic() - start, 4)
    row["bytes"] = received
    row["complete"] = (
        row.get("status") == 200 and "error" not in row and received == expected
        and bool(row.get("on_wlan") and row.get("peer"))
    )
    row["sha256"] = digest.hexdigest() if row["complete"] else None
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wlan-ip", type=IPv4Address, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--depot", type=int, default=960171)
    parser.add_argument("--offset", type=int, default=0)
    args = parser.parse_args()
    earlier = REPORTS / "2026-12-02-fwn-01.2-speed-validation/scripts/measure-depot.py"
    load_chunks = runpy.run_path(str(earlier))["load_chunks"]
    chunks = load_chunks(args.manifest)[args.offset:args.offset + 3]
    if len(chunks) != 3 or args.offset < 0:
        parser.error("Manifest must contain three chunks at the selected offset.")

    skip = set()
    sources = tuple(SOURCES)
    for index, chunk in enumerate(chunks):
        for source in sources[index:] + sources[:index]:
            if source in skip:
                continue
            wall = datetime.now(BEIJING).isoformat(timespec="milliseconds")
            row = measure(source, args.depot, chunk, str(args.wlan_ip))
            print(json.dumps({"time": wall, "depot": args.depot, "chunk_ordinal": args.offset + index, **row}),
                  flush=True)
            if row.get("status") in (401, 403, 429):
                skip.add(source)
            time.sleep(1)


if __name__ == "__main__":
    main()
