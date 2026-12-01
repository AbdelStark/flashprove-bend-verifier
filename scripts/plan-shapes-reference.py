#!/usr/bin/env python3
"""Differential reference for src/plan_shapes.bend: cp_verify's own sizing on the bundled files.

Builds the pinned cp_verify as a unit with scripts/plan-shapes-hook.inc inserted right after its
`sized` call, then runs it on the four bundled configurations and on PERTURBATIONS of two of them,
each one changed number of a frame line. The hook prints checksums of the request's segments (from
layout.txt), frame_shape_of, the ranges' shape (from the weight layout) and the sizes; the process
ends there, before any later check. tests/plan_shapes_random.bend prints the same lines.
"""
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UP = ROOT / ".upstream/FlashProve"
WORK = ROOT / "build/plan-shapes"
FIXTURES = ["accepted-proof", "accepted-proof-clipped-gap", "full-size", "full-size-clipped-gap"]
# (line, index of the number after the name, change); applied to accepted-proof and full-size.
# The first two reach req_fault's and wf_fault's checks after sizing.
PERTURBATIONS = [("group link", 4, -11), ("group once-ranges", 4, -7), ("ranges-part", 0, -1), ("ranges-part", 0, 1), ("group own", 4, -1),
                 ("group once-ranges", 2, -1), ("slots", 0, 64), ("group once-own", 4, -2)]
ANCHOR = "  sizedH = blk::sized(PS.frame, subH);\n"


def build():
    tool = WORK / "plan-shapes"
    sources = [ROOT / "upstream.lock", *(ROOT / "scripts" / n for n in ("plan-shapes-hook.inc", "plan-shapes-main.cpp", "plan-shapes-reference.py"))]
    if tool.exists() and all(s.stat().st_mtime < tool.stat().st_mtime for s in sources):
        return tool
    if WORK.exists():
        shutil.rmtree(WORK)
    WORK.mkdir(parents=True)
    for d in ("verifier/src", "blocks", "prover"):
        shutil.copytree(UP / d, WORK / d, symlinks=True)
    segment = WORK / "verifier/src/vf_segments.inc"
    text = segment.read_text()
    if text.count(ANCHOR) != 1:
        raise SystemExit("plan-shapes: the sizing anchor changed")
    segment.write_text(text.replace(ANCHOR, ANCHOR + (ROOT / "scripts/plan-shapes-hook.inc").read_text()))
    flags = ["c++", "-std=c++17", "-O1", "-pthread", "-w", "-Iverifier/src", "-Iblocks", "-Iprover",
             "-DBLK_FIELD=2", "-DDIGEST_WORDS=8", "-DSERVING_BUILD=1"]
    subprocess.run([*flags, "-DCP_VERIFY_AS_A_UNIT", '-DVF_SOURCE_DIGEST="' + "0" * 64 + '"',
                    "-c", "verifier/src/cp_verify.cpp", "-o", "config.o"], cwd=WORK, check=True)
    subprocess.run([*flags, str(ROOT / "scripts/plan-shapes-main.cpp"), "config.o", "-o", "plan-shapes"], cwd=WORK, check=True)
    return tool


def perturb(policy, line, index, change):
    out = []
    for row in policy.splitlines():
        if row.startswith(line + " "):
            words = row.split(" ")
            n = len(line.split(" "))
            words[n + index] = str(int(words[n + index]) + change)
            row = " ".join(words)
        out.append(row)
    return "\n".join(out) + "\n"


def run(tool, folder, label):
    result = subprocess.run([tool, folder], capture_output=True, text=True)
    lines = [l for l in result.stdout.splitlines() if l.split(" ")[0] in ("ranges", "request", "frame", "shape", "sized")]
    print(label)
    print("\n".join(lines) if lines else "refused before sizing: " + result.stdout.strip().splitlines()[-1])


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else len(PERTURBATIONS)
    tool = build()
    for f in FIXTURES:
        run(tool, UP / "examples" / f / "config", f)
    for base in ("accepted-proof", "full-size"):
        for line, index, change in PERTURBATIONS[:count]:
            folder = WORK / "perturbed"
            if folder.exists():
                shutil.rmtree(folder)
            shutil.copytree(UP / "examples" / base / "config", folder)
            (folder / "policy.txt").write_text(perturb((folder / "policy.txt").read_text(), line, index, change))
            run(tool, folder, f"{base}: {line} {index} {change:+d}")


if __name__ == "__main__":
    main()
