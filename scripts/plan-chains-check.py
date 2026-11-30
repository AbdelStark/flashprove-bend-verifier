#!/usr/bin/env python3
"""Compare chains' parameter bytes derived in Bend with the bundled files, byte for byte.

Reads lines "<fixture> <chain> <hex>" on stdin, a chain's bytes in consecutive lines (chain "refused": why sizing failed). On a difference it
names the first differing round or item."""
import re
import struct
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ("accepted-proof", "accepted-proof-clipped-gap", "full-size", "full-size-clipped-gap")


def parts(blob):
    off = 8 + 20 + 8 + 8 + 64
    count = struct.unpack_from("<Q", blob, off - 8)[0]
    out = [("header", blob[:off])]
    for _ in range(count):
        n, = struct.unpack_from("<Q", blob, off)
        start = off
        off += 8 + n + 88
        out.append(("round " + blob[start + 8:start + 8 + n].decode(), blob[start:off]))
    while off < len(blob):
        n, = struct.unpack_from("<Q", blob, off)
        name = blob[off + 8:off + 8 + n].decode()
        m, = struct.unpack_from("<Q", blob, off + 8 + n)
        out.append(("item " + name, blob[off:off + 16 + n + m]))
        off += 16 + n + m
    return out


PROFILES = {"accepted-proof": "smallexact", "accepted-proof-clipped-gap": "smallclipped",
            "full-size": "fullexact", "full-size-clipped-gap": "fullclipped"}


def catalog(fixture):
    """The exported accounting of src/accounting_catalog.bend for one fixture, as Bend prints it."""
    text = (ROOT / "src/accounting_catalog.bend").read_text()
    body = text.split(f"def {PROFILES[fixture]}()", 1)[1].split("\ndef ", 1)[0]
    lines = []
    for name, m in zip(("key", "leaf", "request"), re.finditer(r"Stage\{(\d+)n,(\d+)n,(\d+)n,(\d+)n,(\d+)n,\[((?:Bound\{[^}]*\},?)*)\]\}", body)):
        lines.append(" ".join([name, *m.groups()[:5]]))
        for b in re.finditer(r"Bound\{(\d+)n,(\d+)n,\[(.*?)\]\}", m.group(6)):
            lines.append(" ".join(["bound", name, b.group(1), b.group(2), *b.group(3).replace(",", " ").split()]))
    return lines


def main():
    bad = seen = accounted = 0
    chains = {}
    for line in sys.stdin.read().split("\n"):
        if not line.strip():
            continue
        if line.split(" ", 1)[0] not in FIXTURES or line.count(" ") < 2:
            print(line)
            bad += 1
            continue
        fixture, chain, data = line.split(" ", 2)
        chains.setdefault((fixture, chain), []).append(data)
    for (fixture, chain), pieces in chains.items():
        data = "".join(pieces)
        if chain == "accounting":
            mine = bytes.fromhex(data).decode().split("\n")
            mine = [l for l in mine if l]
            theirs = [l for l in catalog(fixture) if l.split()[0] in ("key", "leaf") or l.split()[1] in ("key", "leaf")]
            if sorted(mine) != sorted(theirs):
                print(f"{fixture}: accounting differs:\n  derived {mine}\n  catalog {theirs}")
                bad += 1
            accounted += 1
            continue
        if chain == "refused":
            print(f"{fixture}: refused: {bytes.fromhex(data).decode()}")
            bad += 1
            continue
        seen += 1
        mine = bytes.fromhex(data)
        with zipfile.ZipFile(ROOT / "profiles" / (fixture + ".zip")) as z:
            theirs = z.read(chain + ".parameters")
        if mine == theirs:
            continue
        bad += 1
        a, b = parts(mine), parts(theirs)
        for i, (x, y) in enumerate(zip(a, b)):
            if x != y:
                print(f"{fixture} {chain}: part {i} differs: derived {x[0]} {x[1][-88:].hex()} | bundled {y[0]} {y[1][-88:].hex()}")
                break
        else:
            print(f"{fixture} {chain}: {len(a)} parts derived, {len(b)} bundled")
    if bad:
        sys.exit(1)
    print(f"plan-chains-check: {seen} chains equal the bundled files byte for byte; the key and leaf files' accounting equals the exported bounds for {accounted} configurations")


main()
