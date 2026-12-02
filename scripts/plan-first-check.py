#!/usr/bin/env python3
"""Compares the Bend side of `make plan-first-diff` (stdin) with the reference's lines (argument).

Each side gives chains' plan bytes, as the Binder writes them, labelled "<fixture> <tag>"; Bend may
split one chain over several lines. On a difference it names the first round that differs.
"""
import argparse
import sys


def u64(b, i):
    return int.from_bytes(b[i:i + 8], "little"), i + 8


def rounds(hexed):
    b = bytes.fromhex(hexed)
    i = 0
    for _ in range(2):  # the version item: its name, then its bytes
        n, i = u64(b, i)
        i += n
    head = []
    for _ in range(8):
        x, i = u64(b, i)
        head.append(x)
    out = []
    for _ in range(head[-1]):
        n, i = u64(b, i)
        name = b[i:i + n].decode()
        i += n
        values = []
        for _ in range(11):
            x, i = u64(b, i)
            values.append(x)
        out.append((name, values))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("reference", help="reference file produced by scripts/plan-first-reference.py")
    ap.add_argument("--kinds", help="comma-separated tag prefixes that must all be present (e.g. frame or segment,first)")
    args = ap.parse_args()
    ref, fixture = {}, None
    for line in open(args.reference):
        words = line.split()
        if len(words) == 1:
            fixture = words[0]
        elif words:
            ref[(fixture, " ".join(words[:-1]))] = words[-1]
    got = {}
    bad = False
    for line in sys.stdin:
        words = line.split()
        if not words:
            continue
        if len(words) < 3:
            print(f"plan-first: stray output: {line.rstrip()}")
            bad = True
            continue
        key = (words[0], " ".join(words[1:-1]))
        got[key] = got.get(key, "") + words[-1]
    kinds = set(args.kinds.split(",")) if args.kinds else {tag.split()[0] for _, tag in got}
    expected = {k for k in ref if k[1].split()[0] in kinds}
    for key in sorted(expected - set(got)):
        print(f"plan-first: {key[0]} {key[1]}: MISSING from Bend output")
        bad = True
    for key in sorted(set(got) - expected):
        print(f"plan-first: {key[0]} {key[1]}: unexpected or missing from reference")
        bad = True
    for key in sorted(expected & set(got)):
        value = got[key]
        if ref[key] == value:
            print(f"plan-first: {key[0]} {key[1]}: {len(rounds(value))} rounds equal")
            continue
        bad = True
        a, b = rounds(ref[key]), rounds(value)
        print(f"plan-first: {key[0]} {key[1]}: DIFFERS: {len(a)} rounds in the reference, {len(b)} in Bend")
        for i, (x, y) in enumerate(zip(a, b)):
            if x != y:
                print(f"  round {i}: reference {x}, Bend {y}")
                break
    if bad or not expected:
        sys.exit(1)


if __name__ == "__main__":
    main()
