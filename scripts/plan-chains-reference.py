#!/usr/bin/env python3
"""Reference side of `make plan-chains-diff`: the pinned cp_verify's chains on changed configurations.

Builds the pinned cp_verify as a unit with scripts/plan-chains-main.cpp, which prints every chain's
parameter bytes as tools/audit/pubtool.cpp writes them. Writes each changed configuration (one
number of one frame line, PERTURBATIONS of scripts/plan-shapes-reference.py) to
build/plan-chains/<base>-<n>/ for the Bend side to hash, and prints the reference's lines, labelled
"<base>-<n>". A rejected configuration prints "<label> refused <cp_verify's NO line>".
"""
import importlib.util
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UP = ROOT / ".upstream/FlashProve"
WORK = ROOT / "build/plan-chains"
spec = importlib.util.spec_from_file_location("shapes", ROOT / "scripts/plan-shapes-reference.py")
shapes = importlib.util.module_from_spec(spec)
spec.loader.exec_module(shapes)


def build():
    tool = WORK / "plan-chains"
    sources = [ROOT / "upstream.lock", *(ROOT / "scripts" / n for n in ("plan-chains-main.cpp", "plan-chains-reference.py"))]
    if tool.exists() and all(s.stat().st_mtime < tool.stat().st_mtime for s in sources):
        return tool
    if WORK.exists():
        shutil.rmtree(WORK)
    WORK.mkdir(parents=True)
    for d in ("verifier/src", "blocks", "prover"):
        shutil.copytree(UP / d, WORK / d, symlinks=True)
    flags = ["c++", "-std=c++17", "-O1", "-pthread", "-w", "-Iverifier/src", "-Iblocks", "-Iprover",
             "-DBLK_FIELD=2", "-DDIGEST_WORDS=8", "-DSERVING_BUILD=1"]
    subprocess.run([*flags, "-DCP_VERIFY_AS_A_UNIT", '-DVF_SOURCE_DIGEST="' + "0" * 64 + '"',
                    "-c", "verifier/src/cp_verify.cpp", "-o", "config.o"], cwd=WORK, check=True)
    subprocess.run([*flags, str(ROOT / "scripts/plan-chains-main.cpp"), "config.o", "-o", "plan-chains"], cwd=WORK, check=True)
    return tool


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else len(shapes.PERTURBATIONS)
    tool = build()
    for base in ("accepted-proof", "full-size"):
        for n, (line, index, change) in enumerate(shapes.PERTURBATIONS[:count]):
            label = f"{base}-{n}"
            folder = WORK / label
            if folder.exists():
                shutil.rmtree(folder)
            shutil.copytree(UP / "examples" / base / "config", folder)
            (folder / "policy.txt").write_text(shapes.perturb((folder / "policy.txt").read_text(), line, index, change))
            result = subprocess.run([tool, folder, label], capture_output=True, text=True)
            if result.returncode:
                no = [l for l in result.stdout.splitlines() if l.startswith("NO: ")]
                print(f"{label} refused {no[-1] if no else result.stdout.strip()[-200:]}")
            else:
                print(result.stdout, end="")


if __name__ == "__main__":
    main()
