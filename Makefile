# Build, verification and measurement commands used in the documentation.
export BEND_NO_TELEMETRY := 1
# Every CI group starts from a fresh checkout; targets write into build/.
$(shell mkdir -p build)

.PHONY: help bootstrap upstream check test test-native laws kernel-check docs-check spikes ci ci-core ci-tests ci-standalone ci-stages ci-planner ci-chains smoke

help:  ## list the targets
	@awk '/^[a-z0-9-]+:.*## / {target = $$1; sub(/:$$/, "", target); sub(/^.*## /, ""); printf "%-24s %s\n", target, $$0}' $(MAKEFILE_LIST)

bootstrap:  ## install the pinned Bend toolchain into .toolchain/ (see toolchain.lock)
	@sh scripts/bootstrap.sh

upstream:  ## fetch the pinned FlashProve revision into .upstream/ (see upstream.lock)
	@sh scripts/fetch-upstream.sh

check: bootstrap generated-check  ## type-check and proof-check every Bend source file under src/
	@python3 scripts/bend-check.py src

test: bootstrap  ## run the expectation tests on the JS lane (fast)
	@python3 scripts/bend-test.py tests

test-native: bootstrap  ## run the expectation tests as native binaries (the lane that is benchmarked)
	@python3 scripts/bend-test.py --native tests

laws: bootstrap  ## prove the arithmetic laws stated in LAWS.bend (bend PROOF.bend)
	@.toolchain/bend/bin/bend PROOF.bend

kernel-check: bootstrap  ## recheck PROOF.bend and the standalone verifier with Bend's independent kernel (fetches Lean v4.34.0)
	@bash scripts/kernel-check.sh

docs-check:  ## mechanical anti-drift checks over the Markdown
	@python3 scripts/check-docs.py
	@python3 tests/test_docs_check.py

spikes: bootstrap upstream  ## time Bend kernels against C and Python references
	@sh research/spikes/run.sh

# CI runs these groups as parallel jobs; `make ci` runs them all locally.
ci: ci-core ci-tests ci-standalone ci-stages ci-planner ci-chains  ## run local conformance checks (Actions also runs seeded fuzz cases)
ci-core: docs-check benchmark-test check laws plans-reproduce plan-test  ## docs, type and proof checks, and the bundled plans
ci-tests: test test-native  ## expectation tests on both Bend lanes
ci-standalone: standalone-test standalone-rejections public-input-test request-claims-test  ## the native verifier against the published proofs and the C++ refusals
ci-stages: stages-test  ## stage evidence against the reference
ci-planner: plan-numbers-diff plan-codes-diff plan-plans-diff plan-account-diff plan-blocks-diff plan-frames-diff plan-first-diff plan-segments-diff  ## the planner's layers against the pinned C++
ci-chains: plan-shapes-diff plan-chains-check plan-chains-diff plan-first-derived  ## derived sizes and chain bytes against cp_verify and the bundled files

smoke: docs-check generated-check laws standalone upstream  ## a quick local check: proofs, then the native verifier on both small proofs and one altered bit
	@python3 -B scripts/smoke.py

.PHONY: oracle generated-check

oracle: build/cp_verify  ## build the unmodified pinned C++ verifier

build/cp_verify: scripts/oracle-build.sh upstream.lock | upstream
	@sh scripts/oracle-build.sh

generated-check:  ## compare the checked-in hash kernel and reduction proofs to their generators
	@mkdir -p build && python3 research/spikes/blake2b/gen.py kernel > build/hashlib.gen && cmp build/hashlib.gen src/hashlib.bend
	@python3 scripts/prove-reduce/order.py build/order.gen && cmp build/order.gen proofs/order.bend
	@python3 scripts/prove-reduce/reduce.py build/reduce.gen 2>/dev/null && cmp build/reduce.gen proofs/reduce.bend
	@python3 scripts/prove-reduce/mul.py build/mul.gen && cmp build/mul.gen proofs/mul.bend
	@python3 scripts/prove-reduce/bits.py build/bits.gen && cmp build/bits.gen proofs/bits.bend
	@python3 scripts/prove-reduce/mul32.py build/mul32.gen && cmp build/mul32.gen proofs/mul32.bend
	@python3 scripts/prove-reduce/wide.py build/wide.gen && cmp build/wide.gen proofs/wide.bend
	@python3 scripts/prove-reduce/lower.py build/lower.gen 2>/dev/null && cmp build/lower.gen proofs/lower.bend
	@python3 scripts/prove-reduce/sum3.py build/sum3.gen && cmp build/sum3.gen proofs/sum3.bend
	@python3 scripts/prove-reduce/dbl.py build/dbl.gen && cmp build/dbl.gen proofs/dbl.bend
	@python3 scripts/prove-reduce/e3.py build/e3.gen && cmp build/e3.gen proofs/e3.bend
	@python3 scripts/prove-reduce/canon.py build/canon.gen && cmp build/canon.gen proofs/canon.bend
	@python3 scripts/prove-reduce/bytes.py build/bytes.gen && cmp build/bytes.gen proofs/bytes.bend

.PHONY: lean-baseline benchmark-lean

lean-baseline: build/verify-on-bytes  ## build the optional pinned native Lean OnBytes comparator

build/verify-on-bytes: scripts/onbytes-build.sh upstream.lock | upstream
	@bash scripts/onbytes-build.sh

benchmark-lean: lean-baseline  ## time Lean OnBytes alone on both exact-match proofs
	@python3 scripts/onbytes-test.py --samples 3

.PHONY: plan-chains-check plan-chains-diff plan-chains-soak plan-first-diff plan-segments-diff plan-first-derived
.PHONY: plans plans-reproduce plan-test plan-numbers-diff plan-codes-diff plan-plans-diff plan-blocks-diff plan-frames-diff plan-account-diff plan-shapes-diff plan-shapes-soak

build/plan-numbers-reference: scripts/plan-numbers-reference.cpp | upstream
	@mkdir -p build
	@$(CXX) -std=c++17 -O2 -DBLK_FIELD=2 -I .upstream/FlashProve/blocks $< -o $@

build/plan-numbers-random: tests/plan_numbers_random.bend src/plan_numbers.bend src/goldilocks.bend toolchain.lock | bootstrap
	@.toolchain/bend/bin/bend tests/plan_numbers_random.bend -o $@

plan-numbers-diff: build/plan-numbers-reference build/plan-numbers-random  ## compare the plan number layer with real.h on 10,000 random cases
	@build/plan-numbers-reference 10000 > build/plan-numbers-reference.txt
	@build/plan-numbers-random 10000 > build/plan-numbers-random.txt
	@diff build/plan-numbers-reference.txt build/plan-numbers-random.txt && echo "plan-numbers-diff: 33 operations agree on 10000 cases"

build/plan-codes-reference: scripts/plan-codes-reference.cpp | upstream
	@mkdir -p build
	@$(CXX) -std=c++17 -O2 -DBLK_FIELD=2 -I .upstream/FlashProve/blocks $< -o $@

build/plan-codes-random: tests/plan_codes_random.bend src/plan_codes.bend src/plan_numbers.bend src/goldilocks.bend toolchain.lock | bootstrap
	@.toolchain/bend/bin/bend tests/plan_codes_random.bend -o $@

plan-codes-diff: build/plan-codes-reference build/plan-codes-random  ## compare the plan code formulas with codes.h on 10,000 random cases
	@build/plan-codes-reference 10000 > build/plan-codes-reference.txt
	@build/plan-codes-random 10000 > build/plan-codes-random.txt
	@diff build/plan-codes-reference.txt build/plan-codes-random.txt && echo "plan-codes-diff: 15 functions agree on 10000 cases"

build/plan-plans-reference: scripts/plan-plans-reference.cpp | upstream
	@mkdir -p build
	@$(CXX) -std=c++17 -O2 -DBLK_FIELD=2 -I .upstream/FlashProve/blocks $< -o $@

build/plan-plans-random: tests/plan_plans_random.bend src/plan_plans.bend src/plan_codes.bend src/plan_numbers.bend src/goldilocks.bend toolchain.lock | bootstrap
	@.toolchain/bend/bin/bend tests/plan_plans_random.bend -o $@

plan-plans-diff: build/plan-plans-reference build/plan-plans-random  ## compare the plan types with plan.h on 10,000 random plans
	@build/plan-plans-reference 10000 > build/plan-plans-reference.txt
	@build/plan-plans-random 10000 > build/plan-plans-random.txt
	@diff build/plan-plans-reference.txt build/plan-plans-random.txt && echo "plan-plans-diff: 6 checksums agree on 10000 plans"

build/plan-blocks-reference: scripts/plan-blocks-reference.cpp | upstream
	@mkdir -p build
	@$(CXX) -std=c++17 -O2 -DBLK_FIELD=2 -I .upstream/FlashProve/blocks $< -o $@

build/plan-blocks-random: tests/plan_blocks_random.bend src/plan_blocks.bend src/plan_plans.bend src/plan_codes.bend src/plan_numbers.bend src/goldilocks.bend toolchain.lock | bootstrap
	@.toolchain/bend/bin/bend tests/plan_blocks_random.bend -o $@

plan-blocks-diff: build/plan-blocks-reference build/plan-blocks-random  ## compare the planners with blocks.h on 100 random cases and the bundled frame lines with 16 perturbations
	@build/plan-blocks-reference 100 16 > build/plan-blocks-reference.txt
	@build/plan-blocks-random 100 16 > build/plan-blocks-random.txt
	@diff build/plan-blocks-reference.txt build/plan-blocks-random.txt && echo "plan-blocks-diff: 6 checksums agree on 100 cases, the bundled frame lines and 16 perturbations"

build/plan-account-reference: scripts/plan-account-reference.cpp scripts/plan-plans-reference.cpp | upstream
	@mkdir -p build
	@$(CXX) -std=c++17 -O2 -Wno-return-type -DBLK_FIELD=2 -I .upstream/FlashProve/blocks -I scripts $< -o $@

build/plan-account-random: tests/plan_account_random.bend tests/plan_plans_random.bend src/plan_account.bend src/plan_plans.bend src/plan_codes.bend src/plan_numbers.bend src/goldilocks.bend toolchain.lock | bootstrap
	@.toolchain/bend/bin/bend tests/plan_account_random.bend -o $@

plan-account-diff: build/plan-account-reference build/plan-account-random  ## compare the accounting with accounting.h on 10,000 random plans, whole and by part
	@build/plan-account-reference 10000 > build/plan-account-reference.txt
	@build/plan-account-random 10000 > build/plan-account-random.txt
	@diff build/plan-account-reference.txt build/plan-account-random.txt && echo "plan-account-diff: the accounting agrees on 10000 plans, whole and by part"

build/plan-shapes-random: tests/plan_shapes_random.bend tests/plan_frames_random.bend src/plan_shapes.bend src/plan_frames.bend src/layout.bend src/weight_layout.bend src/weight_types.bend src/policy_frame.bend src/plan_blocks.bend src/plan_plans.bend src/plan_codes.bend src/plan_numbers.bend toolchain.lock | bootstrap
	@.toolchain/bend/bin/bend tests/plan_shapes_random.bend -o $@

plan-shapes-diff: build/plan-shapes-random | upstream  ## compare sizing from the public files with cp_verify's own on the bundled files and 4 perturbations
	@python3 scripts/plan-shapes-reference.py 2 > build/plan-shapes-reference.txt
	@build/plan-shapes-random 2 | grep -v '^$$' > build/plan-shapes-random.txt
	@diff build/plan-shapes-reference.txt build/plan-shapes-random.txt && echo "plan-shapes-diff: the four bundled configurations and 4 perturbations agree with cp_verify"

plan-chains-check: | bootstrap upstream  ## derive the bundled configurations' chains in Bend and compare their parameter bytes with the bundled files
	@.toolchain/bend/bin/bend scripts/plan_chains.bend > build/plan-chains.txt
	@python3 scripts/plan-chains-check.py < build/plan-chains.txt

plan-chains-diff: | bootstrap upstream  ## derive the chains of 6 changed configurations in Bend and compare them with the pinned cp_verify's
	@python3 scripts/plan-chains-reference.py 3 > build/plan-chains-reference.txt
	@.toolchain/bend/bin/bend scripts/plan_chains.bend 3 > build/plan-chains-changed.txt
	@python3 scripts/plan-chains-check.py --against build/plan-chains-reference.txt < build/plan-chains-changed.txt

plan-chains-soak: | bootstrap upstream  ## the same on all 16 changed configurations
	@python3 scripts/plan-chains-reference.py 8 > build/plan-chains-reference.txt
	@.toolchain/bend/bin/bend scripts/plan_chains.bend 8 > build/plan-chains-changed.txt
	@python3 scripts/plan-chains-check.py --against build/plan-chains-reference.txt < build/plan-chains-changed.txt

plan-first-diff: | bootstrap upstream  ## derive a proof file's first chain in Bend and compare its plan with cp_verify's on both sizes
	@python3 scripts/plan-first-reference.py accepted-proof full-size > build/plan-first-reference.txt
	@.toolchain/bend/bin/bend scripts/plan_first.bend > build/plan-first.txt
	@python3 scripts/plan-first-check.py build/plan-first-reference.txt < build/plan-first.txt

plan-segments-diff: | bootstrap upstream  ## plan each segment's own rounds and the whole first chain in Bend from cp_verify's planner inputs; compare with cp_verify
	@python3 scripts/plan-first-reference.py accepted-proof full-size > build/plan-first-reference.txt
	@python3 scripts/plan-segments-inputs.py build/plan-first-reference.txt build/plan_segments_inputs.bend
	@.toolchain/bend/bin/bend scripts/plan_segments.bend > build/plan-segments.txt
	@python3 scripts/plan-first-check.py build/plan-first-reference.txt < build/plan-segments.txt > build/plan-segments.cmp || { grep -v ' equal$$' build/plan-segments.cmp; exit 1; }
	@echo "plan-segments-diff: $$(grep -c ' segment .* equal$$' build/plan-segments.cmp) segment plans and $$(grep -c ' first: .* equal$$' build/plan-segments.cmp) first chains equal cp_verify's"

plan-first-derived: | bootstrap upstream  ## derive a proof file's first chain, sub-proofs included, from the public files: compare its plan with cp_verify's, and its parameter bytes and the proof file's accounting with the bundled files
	@python3 scripts/plan-first-reference.py accepted-proof full-size > build/plan-first-reference.txt
	@.toolchain/bend/bin/bend scripts/plan_first_derived.bend > build/plan-first-derived.txt
	@grep -E '^(accepted-proof|full-size) (segment|first) ' build/plan-first-derived.txt | python3 scripts/plan-first-check.py build/plan-first-reference.txt > build/plan-first-derived.cmp || { grep -v ' equal$$' build/plan-first-derived.cmp; exit 1; }
	@echo "plan-first-derived: $$(grep -c ' segment .* equal$$' build/plan-first-derived.cmp) segment plans and $$(grep -c ' first: .* equal$$' build/plan-first-derived.cmp) first chains derived from the public files equal cp_verify's"
	@grep -E ' (proof\.first|accounting) ' build/plan-first-derived.txt | python3 scripts/plan-chains-check.py

plan-shapes-soak: build/plan-shapes-random | upstream  ## the same on all 16 perturbations (about 2 minutes)
	@python3 scripts/plan-shapes-reference.py 8 > build/plan-shapes-reference.txt
	@build/plan-shapes-random 8 | grep -v '^$$' > build/plan-shapes-random.txt
	@diff build/plan-shapes-reference.txt build/plan-shapes-random.txt && echo "plan-shapes-soak: the four bundled configurations and 16 perturbations agree with cp_verify"

FRAME_RECORD := .upstream/FlashProve/blocks/frame/examples/record.f2.txt
FRAME_SMALL := .upstream/FlashProve/prover/examples/target_small_f2/policy.txt

build/plan-frames-reference: scripts/plan-frames-reference.cpp | upstream
	@mkdir -p build
	@$(CXX) -std=c++17 -O2 -DBLK_FIELD=2 -I .upstream/FlashProve/blocks $< -o $@

build/plan-frames-random: tests/plan_frames_random.bend src/plan_frames.bend src/policy_frame.bend src/policy.bend src/header.bend src/pow2.bend src/plan_blocks.bend src/plan_plans.bend src/plan_codes.bend src/plan_numbers.bend toolchain.lock | bootstrap
	@.toolchain/bend/bin/bend tests/plan_frames_random.bend -o $@

plan-frames-diff: build/plan-frames-reference build/plan-frames-random  ## compare the frame sizing with derive.h, lin_frame.h, link_frame.h and files.h on the bundled frame lines and 6 perturbations
	@build/plan-frames-reference $(FRAME_RECORD) $(FRAME_SMALL) 6 > build/plan-frames-reference.txt
	@build/plan-frames-random 6 > build/plan-frames-random.txt
	@diff build/plan-frames-reference.txt build/plan-frames-random.txt && echo "plan-frames-diff: the bundled frame lines and 6 perturbations agree"


plans:  ## extract the four configuration-bound public plan bundles offline
	@python3 scripts/plan-profiles.py install

plans-reproduce: upstream  ## compare all bundled public plans with a fresh export from the pin
	@python3 scripts/plan-profiles.py check

build/inspect-plans: src/plan_cli.bend src/plan.bend src/plan_types.bend src/plan_catalog.bend src/wire_reader.bend src/header.bend src/commitment.bend src/hash_bytes.bend src/record_seeds.bend src/hashlib.bend toolchain.lock | bootstrap
	@mkdir -p build
	@.toolchain/bend/bin/bend src/plan_cli.bend -o $@

plan-test: build/inspect-plans plans upstream  ## authenticate the schedules in Bend and check changed input rejection
	@python3 scripts/test-plans.py

.PHONY: public-input-test

public-input-test: bootstrap plans upstream  ## reconstruct the public statement and layout on all four profiles
	@python3 scripts/public-input-test.py

.PHONY: stages-test stages-full

STAGE_MODULES := $(wildcard src/*.bend)

build/key-stage: $(STAGE_MODULES) scripts/probes/key-stage.bend toolchain.lock | bootstrap
	@mkdir -p build
	@.toolchain/bend/bin/bend scripts/probes/key-stage.bend -o $@

build/leaf-checked: $(STAGE_MODULES) scripts/probes/leaf-stage.bend toolchain.lock | bootstrap
	@mkdir -p build
	@.toolchain/bend/bin/bend scripts/probes/leaf-stage.bend -o $@

stages-test: build/key-stage build/leaf-checked plans upstream  ## compare standalone stage evidence and test the final LINK equation
	@python3 scripts/test-key-stage.py
	@python3 scripts/test-leaf-stage.py
	@python3 scripts/test-request-stage.py

stages-full: build/key-stage build/leaf-checked plans upstream  ## run the independent stage checks at both model sizes
	@python3 scripts/test-key-stage.py --full
	@python3 scripts/test-leaf-stage.py --full-size
	@python3 scripts/test-request-stage.py --full-size

.PHONY: standalone standalone-test standalone-full public-tables

public-tables:  ## materialize the public tables that Bend authenticates
	@python3 scripts/generate-tables.py --output build/tables

build/verify-bend: $(STAGE_MODULES) src/native/verify_main.c scripts/build-standalone.py scripts/compile_bend.py toolchain.lock | bootstrap
	@python3 scripts/build-standalone.py

build/verify-bend.digest: | build/verify-bend
	@test -s $@ || python3 scripts/build-standalone.py

standalone: build/verify-bend build/verify-bend.digest plans public-tables  ## build the native Bend verifier and its public data

standalone-test: standalone upstream  ## exercise the native command without external verifier executables
	@python3 scripts/standalone-test.py

standalone-full: standalone upstream  ## exercise the native command on all four published proofs
	@python3 scripts/standalone-test.py --full-size

.PHONY: standalone-rejections standalone-extended
standalone-rejections: standalone oracle  ## compare standalone and reference refusals on both small examples
	@python3 -B scripts/standalone-rejections.py

standalone-extended: standalone oracle  ## compare 122 altered sets and a cross-commitment leaf
	@python3 -B scripts/standalone-rejections.py --extended

.PHONY: worker-parity
worker-parity: standalone oracle  ## compare worker counts on the four fixtures, refusals, seeded fuzz and failure ordering
	@python3 -B scripts/worker_parity.py

.PHONY: request-claims-test
request-claims-test: bootstrap upstream plans public-tables  ## check local, carried and deferred equations at a fixed genuine transcript
	@python3 -B scripts/test-request-claims.py

.PHONY: profile
profile: standalone upstream  ## sample one call's stacks and print where its time goes: make profile FIXTURE=accepted-proof
	@python3 -B scripts/profile.py $(FIXTURE)

.PHONY: mutation-test
mutation-test: standalone oracle  ## disable each refusal in turn and report the ones no test notices (MUTATE_ARGS="-j 4 --sites 0-40")
	@python3 -B scripts/mutate-refusals.py $(MUTATE_ARGS)

.PHONY: fuzz
fuzz: standalone oracle  ## alter random bytes of both small proof sets; Bend must never accept where C++ refuses (FUZZ_ARGS="-n N --seed S")
	@python3 -B scripts/fuzz-differential.py $(FUZZ_ARGS)

.PHONY: benchmark-standalone benchmark-onbytes benchmark-revisions benchmark-workers benchmark-test
benchmark-standalone: standalone oracle  ## compare standalone Bend with C++ on both exact-match proofs
	@python3 -B scripts/benchmark-standalone.py $(BENCH_ARGS)

benchmark-onbytes: standalone lean-baseline  ## compare standalone Bend with native Lean OnBytes on the full-size CPU workload
	@python3 -B scripts/benchmark-standalone.py --compare lean --fixture full-size $(BENCH_ARGS)

benchmark-revisions: standalone upstream  ## compare two standalone Bend builds on the full-size proof (BENCH_ARGS="--before PATH --workers N")
	@python3 -B scripts/benchmark-standalone.py --compare bend --fixture full-size $(BENCH_ARGS)

benchmark-workers: standalone upstream  ## select a worker count on the full-size proof (BENCH_ARGS="--worker-counts 1 2 4 8 16")
	@python3 -B scripts/benchmark-standalone.py --compare workers $(BENCH_ARGS)

.PHONY: perf-gate
perf-gate: standalone oracle  ## fail if small exact-match CPU time relative to C++ exceeds scripts/perf-budget.json
	@python3 -B scripts/perf-gate.py

benchmark-test:  ## check worker counts and launch order in the paired benchmark
	@python3 -B tests/test_benchmark_standalone.py

.PHONY: fresh-proof

fresh-proof: standalone upstream  ## generate a fresh small next-token proof on an H100 and verify it with C++ and Bend
	@python3 scripts/fresh-proof.py
