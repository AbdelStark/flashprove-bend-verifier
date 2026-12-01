#!/usr/bin/env python3
"""Reference side of `make plan-first-diff`: the pinned cp_verify's first chain of a proof file.

Builds the pinned cp_verify as a unit with scripts/plan-first-hook.inc inserted right after its
`sized` call (the anchor of scripts/plan-shapes-reference.py), and runs it on the bundled
configurations. Each prints "<fixture>" and then the hook's lines: the frame's own rounds, each
segment's rounds after each commit point, and the whole first chain, as plan bytes in hex.
"""
import importlib.util
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UP = ROOT / ".upstream/FlashProve"
WORK = ROOT / "build/plan-first"
spec = importlib.util.spec_from_file_location("shapes", ROOT / "scripts/plan-shapes-reference.py")
shapes = importlib.util.module_from_spec(spec)
spec.loader.exec_module(shapes)


def build():
    tool = WORK / "plan-first"
    sources = [ROOT / "upstream.lock", *(ROOT / "scripts" / n for n in ("plan-first-hook.inc", "plan-first-inputs.inc", "plan-shapes-main.cpp", "plan-first-reference.py"))]
    if tool.exists() and all(s.stat().st_mtime < tool.stat().st_mtime for s in sources):
        return tool
    if WORK.exists():
        shutil.rmtree(WORK)
    WORK.mkdir(parents=True)
    for d in ("verifier/src", "blocks", "prover"):
        shutil.copytree(UP / d, WORK / d, symlinks=True)
    segment = WORK / "verifier/src/vf_segments.inc"
    text = segment.read_text()
    if text.count(shapes.ANCHOR) != 1:
        raise SystemExit("plan-first: the sizing anchor changed")
    hooks = (ROOT / "scripts/plan-first-inputs.inc").read_text() + (ROOT / "scripts/plan-first-hook.inc").read_text()
    segment.write_text(text.replace(shapes.ANCHOR, shapes.ANCHOR + hooks))
    # The layer planner's sizes live only in its closure; keep a copy for the inputs hook.
    layers = WORK / "verifier/src/vf_layers_plan.inc"
    t = layers.read_text()
    for old, new in (("vector<HPlan2> hidPlans2;\n", "vector<HPlan2> hidPlans2;\nvector<blk::LayerRounds> hookX;\n"),
                     ("x.first_group = g == 0, x.routed = p3;\n", "x.first_group = g == 0, x.routed = p3;\n      hookX.push_back(x);\n")):
        if t.count(old) != 1:
            raise SystemExit("plan-first: a layer-plan anchor changed")
        t = t.replace(old, new)
    layers.write_text(t)
    flags = ["c++", "-std=c++17", "-O1", "-pthread", "-w", "-Iverifier/src", "-Iblocks", "-Iprover",
             "-DBLK_FIELD=2", "-DDIGEST_WORDS=8", "-DSERVING_BUILD=1"]
    subprocess.run([*flags, "-DCP_VERIFY_AS_A_UNIT", '-DVF_SOURCE_DIGEST="' + "0" * 64 + '"',
                    "-c", "verifier/src/cp_verify.cpp", "-o", "config.o"], cwd=WORK, check=True)
    subprocess.run([*flags, str(ROOT / "scripts/plan-shapes-main.cpp"), "config.o", "-o", "plan-first"], cwd=WORK, check=True)
    return tool


def main():
    fixtures = sys.argv[1:] or shapes.FIXTURES
    tool = build()
    for f in fixtures:
        result = subprocess.run([tool, UP / "examples" / f / "config"], capture_output=True, text=True)
        print(f)
        print("\n".join(l for l in result.stdout.splitlines() if l.split(" ")[0] in ("frame", "segment", "first", "refused", "input")))


if __name__ == "__main__":
    main()
