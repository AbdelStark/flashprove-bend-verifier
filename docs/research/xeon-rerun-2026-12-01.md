# Xeon rerun on main, 2026-12-01

> Status: frozen

This run repeats the [2026-11-27 Xeon rerun](xeon-rerun-2026-11-27.md) on the current main branch. That branch now includes the changes behind [REQ-PERF-4](perf4-2026-11-28.md), the ported planner, and the derived weight placement. The revision is `43441ee`, and its Bend source digest is `7eb80fa0dfb2680c47b427eb0e4ac9c80981e9167db55d58e9bbcbbff4c105a1`. [Raw logs and identities](data/rerun-xeon-2026-12-01/conformance.json)

Everything ran in Slurm job 7905 on an Intel Xeon Platinum 8480CL node, under Linux 6.8 with Ubuntu clang 18.1.3 and g++ 13.3.0. The job held 16 physical cores. The steps ran one at a time, first the conformance runs and then the benchmarks. Each benchmark was pinned either to one logical CPU on each of the 16 cores, or to a single CPU.

## Conformance

All six runs passed. Because they ran one at a time, their times are not comparable with the earlier report, where five of them shared the cores.

| Run | Result | Time |
| --- | --- | ---: |
| `make ci` | All 161 files passed the type checker, and all 57 tests passed on each Bend lane. The proofs in `LAWS.bend` check, and the docs have no problems. The ported planner agrees with C++ at every layer, on up to 10,000 random cases each. 24 chains equal the bundled files byte for byte, and on 6 changed configurations 18 chains equal the reference's and 3 are refused under the same name. | 1867 s |
| `make standalone-full` | All four published proofs verified: `YES` for both exact-match fixtures, `WITHIN LIMITS` for both clipped-gap fixtures. These inputs were refused: an omitted or mismatched policy, malformed shapes, a truncated request, a trimmed `KL.bin` and a trimmed table. | 48 s |
| `make standalone-extended` | Bend and C++ both rejected all 122 altered sets: 23 record sets and a leaf from another commitment, 10 + 10 altered copies, and 79 changes covering every kind of item. | 237 s |
| `make stages-full` | Key, leaf and request intermediates match the reference at both model sizes, under both policies. The full-size requests reach EOF after 50 forest projections, 12 attention projections and 25 batch equations. | 681 s |
| `make worker-parity` | All 91 comparisons gave identical output and exit status at 1 and 16 workers: 6 fixtures, 20 table cases, 64 fuzz cases and 1 failure-ordering case. | 278 s |
| `make fuzz FUZZ_ARGS="-n 128 --seed xeon-rerun-43441ee…"` | 256 mutations across the two small fixtures. Bend and C++ rejected all of them. | 87 s |

## Latency

Each row is the median wall time of three fresh processes. Each program and fixture got one verified warmup first, and the launch order alternated. Every call matched the fixture's four closing lines. Bend ran the same executable throughout (SHA-256 `8b4a4241…`).

### Bend and Lean OnBytes, full-size proof

| Bend workers | Bend | Lean OnBytes | Bend vs. Lean | Bend peak RSS | Lean peak RSS | Evidence |
| ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | 34.463 s | 94.637 s | 2.75× faster | 1.88 GiB | 4.96 GiB | [Paired calls](data/rerun-xeon-2026-12-01/lean-j1.json) |
| 16 | 16.076 s | 92.851 s | 5.78× faster | 3.76 GiB | 4.96 GiB | [Paired calls](data/rerun-xeon-2026-12-01/lean-j16.json) |

Lean OnBytes is single-threaded. In the 16-worker pairing it had the same 16 cores as Bend.

### Bend and C++, one core each

| Fixture | Bend | C++ `cp_verify` | Bend vs. C++ | Bend peak RSS | C++ peak RSS | Evidence |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| accepted-proof | 3.343 s | 1.844 s | 1.81× slower | 0.18 GiB | 0.15 GiB | [Paired calls](data/rerun-xeon-2026-12-01/cpp-1core.json) |
| full-size | 34.385 s | 21.007 s | 1.64× slower | 1.88 GiB | 3.29 GiB | [Paired calls](data/rerun-xeon-2026-12-01/cpp-1core.json) |

### Bend with 16 workers and C++ on the same 16 cores

| Fixture | Bend, 16 workers | C++ `cp_verify -j 1` | Bend vs. C++ | Evidence |
| --- | ---: | ---: | ---: | --- |
| accepted-proof | 3.579 s | 1.131 s | 3.16× slower | [Paired calls](data/rerun-xeon-2026-12-01/cpp-16core.json) |
| full-size | 16.242 s | 18.372 s | 0.88×, 12% less time | [Paired calls](data/rerun-xeon-2026-12-01/cpp-16core.json) |

`cp_verify -j 1` still uses more than one core: it spent 20.9 s of CPU time in 18.4 s of wall time. That is why it is faster here than when pinned to one core. On the small proof, starting the workers costs Bend more than it saves.

### Worker screen

| Workers | 1 | 2 | 4 | 8 | 12 | 16 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Median full-size wall time | 34.710 s | 26.269 s | 18.495 s | 14.891 s | 15.051 s | 15.711 s |

The screen selected 8 workers. Above 8, adding workers stopped helping: 8, 12 and 16 workers finished within 0.82 s of each other. [Screen](data/rerun-xeon-2026-12-01/workers.json)

## Against `d42bb69` on the same host

The two builds were measured in different jobs on the same node, so this comparison is less strict than a paired one. The reference programs held steady between the jobs: Lean OnBytes took 94.6 s here and 93.1 s before, and single-core C++ took 21.0 s here and 20.8 s before.

| Full-size, Bend | `d42bb69` (2026-11-27) | `43441ee` (this run) | Change |
| --- | ---: | ---: | ---: |
| 1 worker, against Lean | 38.773 s | 34.463 s | 11.1% less time |
| 1 worker, against C++ | 38.806 s | 34.385 s | 11.4% less time |
| Best in the worker screen | 20.650 s (8 workers) | 14.891 s (8 workers) | 27.9% less time |

Most of the multi-worker gain comes from the changes that met REQ-PERF-4. [Report](perf4-2026-11-28.md)

## Requirements

- **REQ-PERF-3 is met.** With one core each, Bend takes 1.64× as long as C++ on the full-size proof (the budget is 8×), with a peak RSS of 1.88 GiB (the budget is 7 GB).
- **REQ-PERF-4 is met at this revision.** With 16 workers Bend takes 16.24 s. Single-thread C++ takes 21.01 s pinned to one core, and 18.37 s when `cp_verify -j 1` gets the same 16 cores.
- **REQ-PERF-6 is met.** Bend beats Lean OnBytes both at one worker (2.75×) and at 16 workers (5.78×).

[Performance contract](../spec/performance.md)

## Reproduce

```sh
make bootstrap upstream standalone oracle lean-baseline
make ci standalone-full standalone-extended stages-full worker-parity
make fuzz FUZZ_ARGS="-n 128 --seed xeon-rerun-43441ee2f81b5e8f10a7756f7a19443a08b813a9"
taskset -c "$CORES" make benchmark-workers BENCH_ARGS="--worker-counts 1 2 4 8 12 16"
taskset -c "$CORES" make benchmark-standalone BENCH_ARGS="--workers 16"
taskset -c "$ONE" make benchmark-standalone
taskset -c "$ONE" make benchmark-onbytes BENCH_ARGS="--workers 1"
taskset -c "$CORES" make benchmark-onbytes BENCH_ARGS="--workers 16"
```

`$CORES` lists one logical CPU on each of the job's 16 physical cores, and `$ONE` is the first of them. The kernel check was not repeated here. It covers the source, not the host.
