#!/usr/bin/env python3
"""Compares the Bend side of `make plan-first-diff` (stdin) with the reference's lines (argument).

Each side gives chains' plan bytes, as the Binder writes them, labelled "<fixture> <tag>"; Bend may
split one chain over several lines. On a difference it names the first round that differs.
"""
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
    ref, fixture = {}, None
    for line in open(sys.argv[1]):
        words = line.split()
        if len(words) == 1:
            fixture = words[0]
        elif words:
            ref[(fixture, " ".join(words[:-1]))] = words[-1]
    got = {}
    for line in sys.stdin:
        words = line.split()
        if len(words) >= 3:
            key = (words[0], " ".join(words[1:-1]))
            got[key] = got.get(key, "") + words[-1]
    bad = False
    for key, value in got.items():
        if ref.get(key) == value:
            print(f"plan-first: {key[0]} {key[1]}: {len(rounds(value))} rounds equal")
            continue
        bad = True
        if key not in ref:
            print(f"plan-first: {key[0]} {key[1]}: no reference line")
            continue
        a, b = rounds(ref[key]), rounds(value)
        print(f"plan-first: {key[0]} {key[1]}: DIFFERS: {len(a)} rounds in the reference, {len(b)} in Bend")
        for i, (x, y) in enumerate(zip(a, b)):
            if x != y:
                print(f"  round {i}: reference {x}, Bend {y}")
                break
    if bad or not got:
        sys.exit(1)


if __name__ == "__main__":
    main()
