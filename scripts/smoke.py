#!/usr/bin/env python3
"""Smoke test: the native verifier accepts both small published proofs and refuses one altered byte.

Runs in a few seconds once `make standalone` has built the binary. Use it to steer work;
`make ci` remains the conformance suite."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
EXAMPLES = ROOT / ".upstream/FlashProve/examples"
BINARY = ROOT / "build/verify-bend"
SMALL_ID = "79a5a2bc7a469b40df73dedf40abeb740671e8ae8077738bd3743897aeb22183"
GAP_POLICY = "clipped-gap,9244130,323343,1,16,8"


def verify(example: Path, proof: Path, ident: str, *extra: str) -> tuple[int, str, float]:
    args = [str(BINARY), str(example / "config"), str(example / "ivk"), str(example / "example.req"),
            str(example / "example.y"), str(proof), "-id", ident, *extra, "-data", str(ROOT / "build")]
    start = time.monotonic()
    result = subprocess.run(args, capture_output=True, text=True, timeout=600)
    lines = [line for line in (result.stdout + result.stderr).strip().splitlines()
             if not line.startswith("stage: ")]
    return result.returncode, lines[-1] if lines else "", time.monotonic() - start


def check(name: str, got: tuple[int, str, float], status_ok: bool, last: str) -> bool:
    status, line, seconds = got
    ok = (status == 0) == status_ok and line.startswith(last)
    print(f"smoke: {'ok  ' if ok else 'FAIL'} {name}: exit {status}, {line!r} in {seconds:.2f} s")
    return ok


def main() -> int:
    small = EXAMPLES / "accepted-proof"
    gap = EXAMPLES / "accepted-proof-clipped-gap"
    ok = check("accepted-proof", verify(small, small / "example.proof", SMALL_ID), True, "YES")
    gap_id = (gap / "ID.txt").read_text().strip()
    ok &= check("clipped-gap", verify(gap, gap / "example.proof", gap_id, "-policy", GAP_POLICY),
                True, "WITHIN LIMITS")
    with tempfile.TemporaryDirectory() as tmp:
        altered = Path(tmp) / "example.proof"
        shutil.copyfile(small / "example.proof", altered)
        data = bytearray(altered.read_bytes())
        data[len(data) // 2] ^= 1  # one bit in the middle of the proof
        altered.write_bytes(bytes(data))
        ok &= check("one altered bit", verify(small, altered, SMALL_ID), False, "NO")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
