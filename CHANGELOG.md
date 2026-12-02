# Changelog

All notable changes to `flashprove-bend-verifier` are recorded in this file.

## [Unreleased]

## [0.1.1] - 2026-12-02

### Fixed & Hardened

- Added a bit-48 binding-slot negative test in `scripts/test-request-stage.py` and expanded the `extended` workflow's `--strict --names` mutation gate to 7 critical checks (`noncanonical-element`, `public-table-length`, `KL-length`, `plan-length`, `request-binding-slot`, `lin_run:reason`, `policy_tables:error`) after identifying a 48-bit `Nat` truncation guard misclassified as shadowed in the frozen 2026-11-28 survey.
- Guarded `src/weight_layout.bend` against 48-bit `Nat` multiplication and accumulation overflow (`place`, `push`, and `clog2` in `pre_refusal`) and eager evaluation on oversized `L` inputs, avoided double layout construction in `checked`, and added regression tests (including a multi-unit `L = 1` overflow case and `v > 2^47`) in `tests/weight_layout.bend` (standalone source digest `b47502ec`, rechecked by `make kernel-check`).
- Tightened planner differential checkers (`scripts/plan-chains-check.py`, `scripts/plan-first-check.py`, `Makefile`) to require exact key-set equality, non-empty counts, explicit expected accounting stages (`--expect-stages`), and rejection of stray short lines on stdin; gave `build/plan-first-reference.txt` an atomic Make target; and added `upstream.lock` to C++ reference cache checks.
- Unified `Commitment.canonical` (`src/commitment.bend`) and `record_seeds.base` (`src/record_seeds.bend`) onto the proven `Ch.field_candidate`, aligned `Gl.radix()` spelling in `src/goldilocks.bend`, and added Law 25 (`e3_canonical` in `LAWS.bend` / `PROOF.bend` / `proofs/e3_canon.bend`), rechecked by `make kernel-check` (standalone source digest `d1f53309`).
- Extended `scripts/mutate-refusals.py` to dynamic-message `Header.require` sites with shell-safe names (`lin_run:reason`, `policy_tables:error`, `weight_layout:refusal`; 185 mutated sites covering 190 of 412 `"NO: "` occurrences in `src/`), fixed parallel `scripts/bootstrap.sh` symlink races, added Python 3.14+ `compression.zstd` fallback to `scripts/kernel-check.sh`, hardened `.github/workflows/verify.yml` (`persist-credentials: false`, `conformance` timeout), added `.github/dependabot.yml`, and updated `actions/upload-artifact` to `v7.0.2` (#96).
- Replaced the verbatim upstream `NOTICE` with an accurate Apache-2.0 §4(d) attribution notice, added `CITATION.cff`, `CHANGELOG.md`, and `.github/ISSUE_TEMPLATE/config.yml`, and updated `README.md`, `CONTRIBUTING.md`, `docs/spec/assurance.md`, `docs/spec/performance.md`, `docs/agents/BEND_NOTES.md`, and `docs/adr/configuration-admission.md` to match verified proof boundaries and paired measurements.
- Fixed `scripts/cluster/fresh-proof.sh` to pre-warm partial-clone promisor blobs on the writable host before binding `.upstream/FlashProve` read-only into Apptainer, so `git archive` succeeds on `--filter=blob:none` checkouts.
- Added unified `d1f53309` verification and benchmark records across Apple M4 Max (`docs/research/rerun-m4-2026-12-01-d1f53309.md`), Intel Xeon Platinum 8480CL (`docs/research/xeon-rerun-2026-12-01-d1f53309.md`, including Linux `BendTT`, 7/7 CI strict and 10-site delta mutation sweeps) and NVIDIA H100 fresh-proof verification (`docs/research/fresh-proof-2026-12-01-d1f53309.md`, Slurm job 7958), and unified `README.md`, `docs/spec/verifier.md`, `docs/spec/performance.md`, `docs/spec/assurance.md` and `docs/research/protocol.md` onto the matched `d1f53309` benchmark record and current `b47502ec` build digest (switching the `README.md` release badge to a dynamic GitHub Releases badge).

Configuration admission outside the four bundled H821 profiles remains tracked under `#31`, `#88`, and `#32`.

## [0.1.0] - 2026-12-01

First public release of the standalone FlashProve H821 verifier in Bend 2, pinned to Bend 2.0.40 (`toolchain.lock`) and FlashProve `0.16.0-rc.26` (`9e2bdd8ff5bf9c62f18263d7dac189b0400b260c`, `upstream.lock`).

### Added

- Standalone Bend 2 verifier (`src/standalone.bend`, 151 transitive Bend modules, and the 45-line C driver `src/native/verify_main.c`) checking the key, leaf, and request stages across all four bundled H821 configurations (small and full Llama-4-Maverick-shaped synthetic models, each under exact-match and clipped-gap policies) without invoking an external verifier executable.
- Machine-checked arithmetic and decoding laws in `LAWS.bend`, `PROOF.bend`, and `proofs/` (24 laws checked on every commit by `make laws` and rechecked by Bend's independent `BendTT` kernel under `make kernel-check` with Lean v4.34.0), covering 32-bit carry/borrow, Goldilocks reduction and wide multiplication, cubic extension multiplication, `Ch.field_candidate`, and 4-byte little-endian word round-trips.
- Multi-worker native execution (`-j N`, 1 to 128 workers) with byte-for-byte output parity across 1 and 16 workers (`make worker-parity`, 91/91 cases) and full-size optimization passes meeting `REQ-PERF-3`, `REQ-PERF-4`, `REQ-PERF-5`, and `REQ-PERF-6` on Apple M4 Max and Intel Xeon Platinum 8480CL (standalone source digest `7eb80fa0`).
- In-Bend planner derivation modules (`src/plan_*.bend`, `src/weight_layout.bend`) deriving weight placement and all 28 bundled chain schedules byte for byte from the public configuration files, checked differentially against the pinned C++ planner (`make plan-chains-check`, `make plan-first-derived`; not yet wired into `src/standalone.bend`).
- Parallel six-group GitHub Actions conformance suite (`make ci`), local `make smoke` workflow, seeded differential fuzzing against `cp_verify` (`make fuzz`, plus a frozen 40,000-case campaign on `fabcb2b`), refusal mutation testing (`make mutation-test`), CPU performance regression gate (`make perf-gate`), and mechanical Markdown anti-drift checks (`make docs-check`).

[Unreleased]: https://github.com/AbdelStark/flashprove-bend-verifier/compare/v0.1.1...HEAD
[0.1.1]: https://github.com/AbdelStark/flashprove-bend-verifier/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/AbdelStark/flashprove-bend-verifier/releases/tag/v0.1.0
