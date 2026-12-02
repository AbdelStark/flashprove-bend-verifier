#!/usr/bin/env python3
"""Compare chains' parameter bytes derived in Bend with the bundled files, byte for byte.

Reads lines "<fixture> <chain> <hex>" on stdin, a chain's bytes in consecutive lines (chain "refused": why sizing failed). On a difference it
names the first differing round or item."""
import argparse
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


def read(text, decode):
    chains = {}
    for line in text.split("\n"):
        if line.count(" ") < 2:
            if line.strip():
                chains[("?", "output")] = [line]
            continue
        label, chain, data = line.split(" ", 2)
        chains.setdefault((label, chain), []).append(data)
    return {k: (bytes.fromhex("".join(v)) if decode or k[1] != "refused" else " ".join(v).encode()) for k, v in chains.items()}


def against(reference):
    """Changed configurations: Bend's chains (all but proof.first) against the reference's."""
    mine = read(sys.stdin.read(), True)
    theirs = read(Path(reference).read_text(), False)
    if ("?", "output") in mine:
        sys.exit(f"plan-chains-diff: stray output: {mine[('?', 'output')]}")
    labels = sorted({l for l, _ in theirs})
    if not labels:
        sys.exit("plan-chains-diff: empty reference")
    extra_labels = sorted({l for l, _ in mine} - set(labels))
    if extra_labels:
        sys.exit(f"plan-chains-diff: unexpected labels in Bend output: {extra_labels}")
    bad = same = refused = 0
    for label in labels:
        if (label, "refused") in theirs:
            if mine.get((label, "refused")) != theirs[(label, "refused")]:
                print(f"{label}: the reference refuses ({theirs[(label, 'refused')].decode()}), Bend does not")
                bad += 1
            refused += 1
            continue
        if (label, "refused") in mine:
            print(f"{label}: Bend refuses, the reference derives the chains")
            bad += 1
            continue
        expected_chains = sorted(chain for (l, chain) in theirs if l == label and chain != "proof.first")
        actual_chains = sorted(chain for (l, chain) in mine if l == label and chain != "accounting")
        if not expected_chains or actual_chains != expected_chains:
            print(f"{label}: chain set differs: Bend {actual_chains} vs expected {expected_chains}")
            bad += 1
            continue
        for chain in expected_chains:
            if mine[(label, chain)] != theirs[(label, chain)]:
                print(f"{label} {chain}: differs from the reference")
                bad += 1
            else:
                same += 1
    if bad or same + refused == 0:
        sys.exit(1)
    print(f"plan-chains-diff: {len(labels)} changed configurations: {same} chains equal the reference's, {refused} refused under the same name")


def main(expect_chains=None, expect_accounting=None, expect_stages=None):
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
            stages = {l.split()[1] if l.startswith("bound ") else l.split()[0] for l in mine}
            if expect_stages is not None and stages != expect_stages:
                print(f"{fixture}: accounting stages differ: derived {sorted(stages)} vs expected {sorted(expect_stages)}")
                bad += 1
                accounted += 1
                continue
            target_stages = expect_stages if expect_stages is not None else stages
            theirs = [l for l in catalog(fixture) if l.split()[0] in target_stages or l.split()[1] in target_stages]
            if not mine or sorted(mine) != sorted(theirs):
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
    if seen == 0 or accounted == 0:
        print(f"plan-chains-check: incomplete input: seen={seen} chains, accounted={accounted}")
        bad += 1
    if expect_chains is not None and seen != expect_chains:
        print(f"plan-chains-check: expected {expect_chains} chains, saw {seen}")
        bad += 1
    if expect_accounting is not None and accounted != expect_accounting:
        print(f"plan-chains-check: expected {expect_accounting} accounting entries, saw {accounted}")
        bad += 1
    if bad:
        sys.exit(1)
    print(f"plan-chains-check: {seen} chains equal the bundled files byte for byte; the derived files' accounting equals the exported bounds for {accounted} configurations")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--against", help="compare against a cp_verify reference file")
    ap.add_argument("--expect-chains", type=int, help="require this exact count of compared chains")
    ap.add_argument("--expect-accounting", type=int, help="require this exact count of accounting entries")
    ap.add_argument("--expect-stages", help="comma-separated accounting stage names that must all be present")
    args = ap.parse_args()
    if args.against:
        against(args.against)
    else:
        expect_stages = set(args.expect_stages.split(",")) if args.expect_stages else None
        main(args.expect_chains, args.expect_accounting, expect_stages)
