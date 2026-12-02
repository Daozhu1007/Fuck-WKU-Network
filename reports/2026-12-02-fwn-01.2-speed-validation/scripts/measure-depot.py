"""Measure HTTP throughput of actual Steam depot chunks from a local manifest."""

import argparse
import asyncio
from collections import Counter
from datetime import datetime, timedelta, timezone
import json
from pathlib import Path
import random
import struct
import time

import httpx


def read_varint(data, offset):
    value = 0
    for shift in range(0, 70, 7):
        byte = data[offset]
        offset += 1
        value |= (byte & 0x7F) << shift
        if byte < 0x80:
            return value, offset
    raise ValueError("Invalid protobuf varint")


def fields(data):
    offset = 0
    while offset < len(data):
        tag, offset = read_varint(data, offset)
        wire_type = tag & 7
        if wire_type == 0:
            value, offset = read_varint(data, offset)
        else:
            if wire_type == 2:
                size, offset = read_varint(data, offset)
            elif wire_type in (1, 5):
                size = 8 if wire_type == 1 else 4
            else:
                raise ValueError("Unsupported protobuf wire type")
            end = offset + size
            if end > len(data):
                raise ValueError("Truncated protobuf field")
            value = data[offset:end]
            offset = end
        yield tag >> 3, value


def load_chunks(path):
    data = path.read_bytes()
    magic, payload_bytes = struct.unpack_from("<II", data)
    if magic != 0x71F617D0 or 8 + payload_bytes > len(data):
        raise ValueError("Invalid Steam manifest payload")
    chunks = {}
    for field, mapping in fields(memoryview(data)[8:8 + payload_bytes]):
        if field != 1:
            continue
        for subfield, item in fields(mapping):
            if subfield != 6:
                continue
            chunk = dict(fields(item))
            size = chunk[5]
            if len(chunk[1]) == 20 and 512_000 <= size <= 1_500_000:
                chunks[chunk[1].hex()] = size
    ordered = sorted(chunks.items())
    random.Random(960170).shuffle(ordered)
    return ordered


async def fetch_chunk(client, base_url, chunk):
    chunk_id, expected = chunk
    async with client.stream("GET", f"{base_url}/{chunk_id}") as response:
        if response.status_code != 200:
            return f"http_{response.status_code}", 0
        count = 0
        async for data in response.aiter_raw():
            count += len(data)
            if count > expected:
                return "size_mismatch", 0
    if count != expected:
        return "size_mismatch", 0
    return "ok", count


async def measure(args):
    chunks = iter(load_chunks(args.manifest)[args.offset:])
    base_url = f"{args.origin.rstrip('/')}/depot/{args.depot}/chunk"
    widths = [min(10, args.seconds - offset) for offset in range(0, args.seconds, 10)]
    received = [0] * len(widths)
    statuses = Counter()
    async with httpx.AsyncClient(
        proxy=args.proxy,
        trust_env=False,
        headers={"User-Agent": "Valve/Steam HTTP Client 1.0", "Accept-Encoding": "identity"},
        timeout=httpx.Timeout(7, connect=6),
        limits=httpx.Limits(max_connections=args.connections, max_keepalive_connections=args.connections),
    ) as client:
        wall_time = datetime.now(timezone(timedelta(hours=8))).isoformat(timespec="seconds")
        measured_at = time.monotonic() + args.warmup
        deadline = measured_at + args.seconds

        async def worker():
            while (remaining := deadline - time.monotonic()) > 0:
                chunk = next(chunks, None)
                if chunk is None:
                    break
                began = time.monotonic()
                try:
                    status, size = await asyncio.wait_for(
                        fetch_chunk(client, base_url, chunk), timeout=min(10, remaining)
                    )
                except httpx.HTTPError as error:
                    status, size = type(error).__name__, 0
                except asyncio.TimeoutError:
                    status, size = ("cutoff" if remaining < 10 else "timeout"), 0
                finished = time.monotonic()
                if began >= measured_at and finished < deadline and status != "cutoff":
                    statuses[status] += 1
                    received[int((finished - measured_at) // 10)] += size

        await asyncio.gather(*(worker() for _ in range(args.connections)))

    return {
        "time_beijing": wall_time,
        "path": args.label,
        "origin": args.origin,
        "depot": args.depot,
        "connections": args.connections,
        "chunk_offset": args.offset,
        "warmup_s": args.warmup,
        "measured_s": args.seconds,
        "window_s": widths,
        "bytes": sum(received),
        "window_bytes": received,
        "MB_s": round(sum(received) / args.seconds / 1_000_000, 3),
        "window_MB_s": [round(size / seconds / 1_000_000, 3) for size, seconds in zip(received, widths)],
        "completed": dict(statuses),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--depot", type=int, required=True)
    parser.add_argument("--origin", required=True)
    parser.add_argument("--proxy", help="Explicit local HTTP proxy URL")
    parser.add_argument("--label", default="direct")
    parser.add_argument("--connections", type=int, default=12)
    parser.add_argument("--warmup", type=int, default=15)
    parser.add_argument("--seconds", type=int, default=60)
    parser.add_argument("--offset", type=int, default=0)
    args = parser.parse_args()
    if args.seconds < 10 or args.warmup < 0 or args.offset < 0 or not 1 <= args.connections <= 16:
        parser.error("Use a window of at least 10 seconds, nonnegative offsets, and 1–16 connections.")
    print(json.dumps(asyncio.run(measure(args))))


if __name__ == "__main__":
    main()
