#!/usr/bin/env python3
"""Writes build/plan_segments_inputs.bend from the reference's "input" lines (plan-first-reference.py):
each segment's planner inputs as cp_verify computed them, for checking the Bend planners alone."""
import sys

def forest(w):
    return f"X.Forest{{{w[0]}, {w[1]}, {'True{}' if w[2] == '1' else 'False{}'}}}", w[3:]

def tail(w):
    f, rest = forest(w[1:])
    return f"X.Tail{{{w[0]}, {f}}}", rest

def b(x):
    return "True{}" if x == "1" else "False{}"

def seg(w):
    kind, w = w[0], w[1:]
    look, w = forest(w)
    if kind == "0":
        n = w[:19]
        t, w = tail(w[19:])
        f = n[:13] + [b(n[13])] + n[14:17] + [b(n[17]), b(n[18])]
        return f"X.SegLayer{{X.Layer{{{look}, {', '.join(f)}, {t}, {w[0]}}}}}"
    if kind == "1":
        n, k = w[:11], int(w[11])
        sc = ", ".join(f"X.Score{{{w[12 + 2 * i]}, {w[13 + 2 * i]}}}" for i in range(k))
        t, w = tail(w[12 + 2 * k:])
        return f"X.SegAttention{{X.Attention{{{look}, {', '.join(n)}, [{sc}], {t}}}}}"
    n = w[:7]
    t, w = tail(w[7:])
    return f"X.SegHead{{X.Head{{{look}, {', '.join(n)}, {t}}}}}"

segs, fixture = {}, None
for line in open(sys.argv[1]):
    w = line.split()
    if len(w) == 1:
        fixture = w[0]
    elif w and w[0] == "input":
        segs.setdefault(fixture, []).append(seg(w[2:]))
out = ["import Base", "import ../src/plan_segments.bend as X", ""]
for name, fx in (("small", "accepted-proof"), ("full", "full-size")):
    out.append(f"def {name}() -> List<&2, X.Seg>:")
    out.append("  [" + ",\n   ".join(segs[fx]) + "]")
    out.append("")
open(sys.argv[2], "w").write("\n".join(out))
