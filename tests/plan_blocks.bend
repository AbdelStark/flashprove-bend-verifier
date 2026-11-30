import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C
import ../src/plan_plans.bend as P
import ../src/plan_blocks.bend as B

# Known answers of the pinned blocks/numbers/tests/numbers_test.cpp for blocks.h (test_known,
# test_counts, test_stages, test_refusals), of holds_test.cpp, of plan_types_test.cpp's RNG refusal,
# and of FORMAT 8.5: the cells of the group `link` at record.f2.txt and target_small_f2/policy.txt
# and the table's m_once and m_later at both. Each is printed as 1 when it holds.

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def eq(a: N.Big, +x: U32) -> Bool:
  C.big_eq(a, big(x))

def m61() -> C.Setting:
  C.setting_m61()

def gold() -> C.Setting:
  C.setting_goldilocks()

def code(+log_n: U32, +ell: N.Big, +r: U32, +over_E: Bool) -> C.CodeSize:
  C.CodeSize{"c", log_n, ell, big(r), over_E}

def shape(+log_n: U32, +ell: N.Big, +r: U32, +mlog: U32, +mell: N.Big, +mr: U32, +k: U32, +h: U32) -> B.GroupSize:
  B.GroupSize.make("g", code(log_n, ell, r, False{}), code(mlog, mell, mr, True{}), k, h)

def plain(+log_n: U32, +ell: N.Big) -> B.GroupSize:
  B.GroupSize.make("g", code(log_n, ell, 0, False{}), B.cs_none(), 0, 0)

def req() -> C.Scope:
  C.ScopeRequest{}

def sized(+s: C.Setting, +g: B.GroupSize) -> B.GroupSize:
  B.size_group(s, req(), g, B.GroupLoad.none())

def holds(+s: C.Setting, +g: B.GroupSize) -> Bool:
  B.group_holds(s, req(), g, B.GroupLoad.none())

def agree(+s: C.Setting, +g: B.GroupSize) -> N.Bound:
  B.px_agree(B.a_at(B.analysis(s, g)))

def m_is(+s: C.Setting, +log_n: U32, +ell: N.Big, +m: U32) -> Bool:
  eq(B.g_m(sized(s, plain(log_n, ell))), m)

def worked(+s: C.Setting, +k: C.ErrorKind, +bits: U32) -> C.Setting:
  C.Setting.set_work(s, k, req(), bits)

def fresh(+s: C.Setting) -> P.Draft:
  P.Draft.new(s, "proof")

# --- test_known (setting_m61)

def k1() -> Bool:
  m_is(m61(), 23, N.Big.two_to(22), 73) && m_is(m61(), 19, N.Big.two_to(16), 84) && m_is(m61(), 20, N.Big.two_to(17), 73) &&
    m_is(m61(), 16, N.Big.two_to(12), 104) && m_is(m61(), 11, N.Big.two_to(7), 209)

def k2() -> Bool:
  +l = agree(m61(), sized(m61(), plain(23, N.Big.two_to(22))))
  +h = agree(m61(), sized(m61(), plain(19, N.Big.two_to(16))))
  eq(C.positions_of(l, 128), 267) && eq(C.positions_of(h, 128), 87) && eq(C.positions_of(l, 108), 225) && eq(C.positions_of(l, 139), 290)

def k3() -> Bool:
  +w = worked(m61(), C.ErrCloseness{}, 20)
  +lw = sized(w, plain(23, N.Big.two_to(22)))
  +hw = sized(w, plain(19, N.Big.two_to(16)))
  eq(B.g_m(lw), 1189) && eq(B.g_m(hw), 1366) && eq(C.positions_of(agree(w, lw), 108), 217) && eq(C.positions_of(agree(w, hw), 108), 73)

# The edge of the slack: m holds, m + 1 does not.
def edge(+s: C.Setting, +g: B.GroupSize) -> Bool:
  +m = B.g_m(sized(s, g))
  holds(s, B.group_of_m(g, m)) && Bool.not(holds(s, B.group_of_m(g, N.Big.add(m, [1]))))

def k4() -> Bool:
  edge(m61(), plain(23, N.Big.two_to(22))) && edge(m61(), plain(19, N.Big.two_to(16))) &&
    edge(worked(m61(), C.ErrCloseness{}, 20), plain(23, N.Big.two_to(22)))

# A distance made from m gives back m or m + 1.
def k5() -> Bool:
  +l = sized(m61(), plain(23, N.Big.two_to(22)))
  +back = C.at_distance_of(m61(), B.g_main(l), agree(m61(), l))
  Bool.not(B.is_third(B.px_source(back))) && (eq(B.px_m(back), 73) || eq(B.px_m(back), 74))

# --- test_counts (setting_goldilocks): rounds, rounds with a verifier's message, scalars

def spoken(rs: List<&2, P.PlanRound>, +acc: N.Big) -> N.Big:
  match rs:
    case []: acc
    case +r <> rest:
      spoken(rest, Bool.pick(N.Big, P.same_kind(P.PlanRound.kind(r), C.KindEmpty{}), acc, N.Big.add(acc, P.PlanRound.count(r))))

def scalars(ms: List<&2, P.PlanMessage>, +acc: N.Big) -> N.Big:
  match ms:
    case []: acc
    case +m <> rest:
      +sc_kind = U32.is_zero(P.MessageKind.index(P.PlanMessage.kind(m)))
      scalars(rest, Bool.pick(N.Big, sc_kind, N.Big.add(acc, N.Big.mul(P.PlanMessage.bytes(m), P.PlanMessage.count(m))), acc))

def counted(+q: P.Planned, +all: N.Big, +said: N.Big, +sc: N.Big) -> Bool:
  +e = big(B.set_e_bytes(P.Planned.set(q)))
  C.big_eq(P.Planned.count(q), all) && C.big_eq(spoken(P.Planned.rounds(q), []), said) &&
    C.big_eq(scalars(P.Planned.messages(q), []), N.Big.mul(sc, e))

def counts_g() -> B.GroupSize:
  sized(gold(), shape(16, N.Big.two_to(12), 101, 12, [64], 101, 6, 2))

type Op is Data:
  OpSend{}
  OpBat{}
  OpSigma{}
  OpSplit{}
  OpZero{}
  OpPsc{k: U32}
  OpTree{v: U32}
  OpFold{}
  OpLoc{}
  OpCs{}
  OpShift{}
  OpJoin{}
  OpLookup{x: B.LookupSize}
  OpBase{}

def one(g: B.GroupSize) -> B.GroupSize:
  B.GroupSize{n, main, mask, _, _, slots, rule, m} = g
  B.GroupSize{n, main, mask, 0, 0, slots, rule, m}

def lay(op: Op, +d: P.Draft, +g: B.GroupSize) -> P.Draft:
  match op:
    case OpSend{}: B.plan_send(d, "", [B.SampleSize{20, [g]}], 1, True{})
    case OpBat{}: B.plan_bat(d, "", [g], [100])
    case OpSigma{}: B.plan_bat_sigma(d, "", [100])
    case OpSplit{}: B.plan_split(d, "")
    case OpZero{}: B.plan_zero(d, "", 20)
    case OpPsc{k}: B.plan_psc(d, "", B.PscSize{List.replicate(U32, U32.to_nat(k), 3), 2, 2, True{}})
    case OpTree{v}: B.plan_product_tree(d, "", v, 0)
    case OpFold{}: B.plan_fold(d, "", g, 1)
    case OpLoc{}: B.Laid.d(B.plan_loc(d, "", g, []))
    case OpCs{}: B.Laid.d(B.plan_cs(d, "", g, g, 20, [1], 3, [], 1))
    case OpShift{}: B.plan_shift(d, "", N.Big.two_to(20))
    case OpJoin{}: B.plan_join(d, "", 5)
    case OpLookup{x}: B.plan_lookup(d, "", x)
    case OpBase{}: B.Laid.d(B.plan_base(d, "", one(g), [], 1))

def run(+compact: Bool, +op: Op, +g: B.GroupSize) -> P.Planned:
  P.Draft.finish(lay(op, P.Draft.with_compact(fresh(gold()), compact), g))

def counts(+op: Op, +all: U32, +said: U32, +sc: U32) -> Bool:
  +g = counts_g()
  counted(run(False{}, op, g), big(all), big(said), big(sc)) && counted(run(True{}, op, g), big(all), big(said), big(sc))

def psc_counts(+k: U32) -> Bool:
  counts(OpPsc{k}, U32.add(k, 3), U32.add(k, 2), U32.add(U32.mul(2, k), 5))

def tree_counts(+v: U32) -> Bool:
  +half = U32.div(U32.mul(v, U32.sub(v, 1)), 2)
  counts(OpTree{v}, U32.add(half, U32.mul(4, v)), U32.add(half, U32.mul(3, v)), U32.add(U32.mul(v, v), U32.mul(4, v)))

def k6() -> Bool:
  +g = counts_g()
  +k = B.g_k(g)
  Bool.not(B.Analysis.bad(B.analysis(gold(), g))) &&
    counts(OpSend{}, 2, 1, 0) && counts(OpBat{}, 1, 1, 0) && counts(OpSigma{}, 1, 1, 0) && counts(OpSplit{}, 1, 0, 1) &&
    counts(OpZero{}, 1, 1, 0) && psc_counts(0) && psc_counts(1) && psc_counts(7) &&
    tree_counts(1) && tree_counts(5) && tree_counts(28) &&
    counts(OpFold{}, U32.add(k, 1), U32.add(k, 1), U32.add(U32.mul(2, k), 1)) && counts(OpLoc{}, 1, 1, 0) && counts(OpCs{}, 2, 2, 0) &&
    counts(OpShift{}, 1, 1, 0) && counts(OpJoin{}, 1, 1, 0)

def base_counts() -> Bool:
  +g = counts_g()
  +coords = N.Big.add(C.CodeSize.coordinates(B.g_main(g)), C.CodeSize.coordinates(B.g_mask(g)))
  +q0 = run(False{}, OpBase{}, g)
  +q1 = run(True{}, OpBase{}, g)
  counted(q0, [2], [2], N.Big.add([1], coords)) && counted(q1, [2], [2], N.Big.add([1], coords))

# One lookup, v = 20, d = 12, mu = 5, w = 32, shifted.
def k7.go(+v: U32, +d: U32, +mu: U32, +w: U32) -> Bool:
  +tree_q = U32.add(U32.add(U32.div(U32.mul(v, U32.sub(v, 1)), 2), U32.mul(3, v)), U32.add(U32.div(U32.mul(d, U32.sub(d, 1)), 2), U32.mul(U32.add(3, mu), d)))
  +tree_s = U32.add(U32.add(U32.mul(v, v), U32.mul(4, v)), U32.add(U32.add(U32.mul(d, d), U32.mul(4, d)), U32.mul(U32.mul(2, mu), d)))
  +queries = U32.add(U32.add(U32.add(4, U32.mul(2, U32.sub(w, 1))), tree_q), U32.add(U32.add(1, U32.add(mu, d)), U32.add(2, U32.add(mu, d))))
  +empty = U32.add(U32.add(U32.sub(w, 1), v), U32.add(d, 1))
  +sc = U32.add(U32.add(U32.add(7, U32.mul(6, U32.sub(w, 2))), tree_s), U32.add(U32.add(1, U32.add(mu, U32.mul(2, d))), U32.add(U32.add(1, U32.mul(2, U32.add(mu, d))), 3)))
  counts(OpLookup{B.LookupSize{v, d, mu, True{}, 0, []}}, U32.add(queries, empty), queries, sc)

def k7() -> Bool:
  k7.go(20, 12, 5, 32)

def refused_lookup(+x: B.LookupSize) -> Bool:
  P.Draft.is_refused(B.plan_lookup(fresh(gold()), "", x))

# 40 of 64 bit positions in use, keys in two parts; the bad sizes; 2^32 (2^32 - 1) = p - 1.
def k8.go(+L: U32, +m6: U32, +v0: U32, +v1: U32, +d: U32) -> Bool:
  +keys_q = U32.add(U32.add(U32.div(U32.mul(v0, U32.sub(v0, 1)), 2), U32.mul(3, v0)), U32.add(U32.div(U32.mul(v1, U32.sub(v1, 1)), 2), U32.mul(3, v1)))
  +table_q = U32.add(U32.div(U32.mul(d, U32.sub(d, 1)), 2), U32.mul(U32.add(3, m6), d))
  +q = U32.add(U32.add(U32.add(3, U32.mul(2, U32.sub(L, 1))), U32.add(2, keys_q)), U32.add(table_q, U32.add(U32.add(1, U32.add(m6, d)), U32.add(2, U32.add(m6, d)))))
  +none = U32.add(U32.add(U32.sub(L, 1), 1), U32.add(U32.add(v0, v1), U32.add(d, 1)))
  +sq = U32.add(U32.add(U32.add(v0, U32.mul(v0, v0)), U32.mul(3, v0)), U32.add(U32.mul(v1, v1), U32.mul(4, v1)))
  +sc = U32.add(U32.add(U32.add(7, U32.mul(6, U32.sub(L, 2))), 5), U32.add(U32.add(sq, U32.add(U32.add(U32.mul(d, d), U32.mul(4, d)), U32.mul(U32.mul(2, m6), d))), U32.add(U32.add(1, U32.add(m6, U32.mul(2, d))), U32.add(U32.add(1, U32.mul(2, U32.add(m6, d))), 3))))
  counts(OpLookup{B.LookupSize{0, d, m6, False{}, L, [v0, v1]}}, U32.add(q, none), q, sc) &&
    refused_lookup(B.LookupSize{32, 12, 5, False{}, 0, []}) && refused_lookup(B.LookupSize{20, 33, 5, False{}, 0, []}) && refused_lookup(B.LookupSize{1, 1, 0, False{}, 0, []}) &&
    refused_lookup(B.LookupSize{20, 12, 5, False{}, 20, []}) && refused_lookup(B.LookupSize{20, 12, 5, False{}, 33, []}) &&
    refused_lookup(B.LookupSize{0, 12, 5, False{}, 21, [20, 20]}) && refused_lookup(B.LookupSize{20, 12, 6, False{}, 53, []}) &&
    Bool.not(refused_lookup(B.LookupSize{20, 32, 5, False{}, 0, []}))

def k8() -> Bool:
  k8.go(40, 6, 16, 18, 12)

# --- test_stages

def stage_choice() -> List<&2, B.StageChoice>:
  [B.StageChoice{5, 3, 20, 16}, B.StageChoice{5, 3, 16, 16}, B.StageChoice{5, 3, 13, 13}, B.StageChoice{0, 0, 15, 15}]

def stage_group(+s: C.Setting) -> B.GroupSize:
  sized(s, shape(23, N.Big.two_to(22), 341, 17, N.Big.two_to(13), 341, 8, 0))

def folds(xs: List<&2, B.Stage>, +acc: U32) -> U32:
  match xs:
    case []: acc
    case _ <> []: acc
    case +x <> rest: folds(rest, U32.add(acc, B.g_k(B.st_g(x))))

# Stage i's t one lower: plan_iopp refuses.
def less(xs: List<&2, B.Stage>, +i: Nat) -> List<&2, B.Stage>:
  match xs i:
    case Nil{} _: []
    case B.Stage{g, t, r} <> rest 0n: B.Stage{g, N.Big.sub(t, [1]), r} <> rest
    case x <> rest 1n+j: x <> less(rest, j)

def less_refused(+s: C.Setting, +st: List<&2, B.Stage>, +i: Nat) -> Bool:
  +q = B.plan_iopp(fresh(s), "test", less(st, i), [], [100], 1, False{})
  String.eq(P.Draft.refused(q), "test: a list is longer than the stage's random coordinates were sized for")

def stages_ok(+s: C.Setting) -> Bool:
  +g = stage_group(s)
  +t1 = B.plan_positions(fresh(s), agree(s, g), C.exact(0))
  +x = B.solve_stages(fresh(s), g, t1, stage_choice())
  +st = B.sol_st(x)
  +q = P.Draft.finish(B.plan_iopp(B.sol_d(x), "test", st, [], [100], 1, False{}))
  +n = U32.from_nat(List.length(&2, B.Stage, st))
  +said = U32.add(U32.add(1, folds(st, 0)), U32.add(U32.mul(U32.sub(n, 1), 3), 2))
  Bool.not(P.Draft.is_refused(B.sol_d(x))) && U32.is_eq(n, 5) && P.Planned.holds(q) &&
    eq(spoken(P.Planned.rounds(q), []), said) && eq(P.Planned.count(q), said) &&
    less_refused(s, st, 0n) && less_refused(s, st, 2n) && less_refused(s, st, 4n)

def k9() -> Bool:
  stages_ok(m61()) && stages_ok(gold())

# --- test_refusals (setting_goldilocks)

def bad_holds(+g: B.GroupSize) -> Bool:
  Bool.not(holds(gold(), sized(gold(), g)))

def with_target(s0: C.Setting, +t: U32) -> C.Setting:
  C.Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, _, u, v, x, w} = s0
  C.Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, t, u, v, x, w}

def k10() -> Bool:
  +p = B.Laid.d(B.plan_loc(fresh(gold()), "", B.GroupSize.make("", B.cs_none(), B.cs_none(), 0, 0), []))
  P.Draft.is_refused(p) && Bool.not(P.Planned.holds(P.Draft.finish(p)))

def k11() -> Bool:
  +tight = with_target(gold(), 190)
  +g = sized(tight, plain(47, N.Big.two_to(46)))
  C.big_zero(B.g_m(g)) && B.Analysis.bad(B.analysis(tight, g)) && P.Draft.is_refused(B.Laid.d(B.plan_loc(fresh(tight), "", g, []))) &&
    bad_holds(shape(12, [256], 50, 14, [8192], 50, 2, 1)) && bad_holds(shape(16, [4096], 50, 12, [64], 50, 1, 2)) &&
    bad_holds(shape(16, [4096], 50, 12, [1024], 50, 4, 0)) &&
    Bool.not(bad_holds(shape(16, [4096], 50, 12, [64], 50, 4, 0))) && Bool.not(bad_holds(shape(16, [4096], 50, 12, [1024], 50, 4, 2)))

def list_of_pair(p: Bool & N.Big) -> N.Big:
  (_, l) = p
  l

def bad_of_pair(p: Bool & N.Big) -> Bool:
  (b, _) = p
  b

# A last stage whose mask code has the larger rate.
def k12() -> Bool:
  +last = shape(15, [256], 44, 15, [1024], 44, 0, 0)
  +g = B.group_of_m(last, [100])
  +a = B.analysis(gold(), g)
  +ag = B.px_agree(B.a_at(a))
  +s = gold()
  +at_mask = list_of_pair(C.johnson_list(ag, C.rho_of(C.word_of(s, B.g_mask(last)))))
  +at_main = list_of_pair(C.johnson_list(ag, C.rho_of(C.word_of(s, B.g_main(last)))))
  +bad_mask = bad_of_pair(C.johnson_list(ag, C.rho_of(C.word_of(s, B.g_mask(last)))))
  +beyond = B.analysis_at(s, last, C.johnson_at(s, B.g_main(last), [100]))
  B.mask_rules(s, last) && Bool.not(B.Analysis.bad(a)) && Bool.not(bad_mask) && C.big_eq(B.a_list(a), at_mask) &&
    C.big_lt(at_main, at_mask) &&
    B.Analysis.bad(beyond) && Bool.not(C.Proximity.bad(B.a_at(beyond))) && C.Proximity.bad(B.a_mask_at(beyond)) &&
    N.Bound.surely_lt(N.Bound.sub(C.exact(1), N.Bound.sqrt(C.rho_of(C.word_of(s, B.g_mask(last))))), B.px_delta(B.a_at(beyond)))

# From a third of the distance up, the theorem on codes; below a third at the very edge, THIRD.
def k13() -> Bool:
  +s = gold()
  +plain16 = shape(16, [4096], 50, 12, [64], 50, 4, 2)
  +n = C.CodeSize.n(B.g_main(plain16))
  +half = N.Big.shr(N.Big.sub(N.Big.sub(n, C.CodeSize.k(s, B.g_main(plain16))), [1]), 1)
  +j = sized(s, shape(16, [24576], 50, 12, [64], 50, 4, 2))
  +ja = B.analysis(s, j)
  +edge = shape(16, [4096], 50, 12, [64], 50, 4, 0)
  +dd = N.Big.sub(n, C.CodeSize.k(s, B.g_main(edge)))
  +e = P.quot(N.Big.sub(dd, [1]), [3])
  +ga = B.analysis(s, B.group_at(edge, e))
  Bool.not(B.is_third(B.px_source(C.at_distance_of(s, B.g_main(plain16), N.Bound.ratio(N.Big.sub(n, half), n))))) &&
    Bool.not(B.is_third(B.px_source(B.a_at(B.analysis(s, B.group_at(plain16, half)))))) &&
    Bool.not(B.Analysis.bad(ja)) && Bool.not(B.is_third(B.px_source(B.a_at(ja)))) && Bool.not(B.is_third(B.px_source(B.a_mask_at(ja)))) &&
    B.is_third(B.weakest_source(ga)) && eq(B.a_list(ga), 1) &&
    B.is_third(B.px_source(C.at_distance_of(s, B.g_main(edge), N.Bound.ratio(N.Big.sub(n, e), n)))) &&
    Bool.not(B.is_third(B.px_source(C.at_distance_of(s, B.g_main(edge), N.Bound.ratio(N.Big.sub(N.Big.sub(n, e), [1]), n)))))

# solve_stages refuses h > k, a middle stage with k = 0, a last stage with k > 0, no stage; 59 bits
# of work are more than the nonce has room for; a repeat of 0.
def stages_refused(+g: B.GroupSize, +c: List<&2, B.StageChoice>) -> Bool:
  P.Draft.is_refused(B.sol_d(B.solve_stages(fresh(gold()), g, [100], c)))

def k14() -> Bool:
  +g = sized(gold(), shape(20, N.Big.two_to(17), 101, 14, [256], 101, 4, 0))
  +w = C.Setting.set_work(gold(), C.ErrField{}, req(), 59)
  stages_refused(g, [B.StageChoice{1, 2, 18, 16}, B.StageChoice{0, 0, 14, 14}]) && stages_refused(g, [B.StageChoice{0, 0, 18, 16}, B.StageChoice{0, 0, 14, 14}]) &&
    stages_refused(g, [B.StageChoice{3, 1, 18, 16}]) && stages_refused(g, []) &&
    P.Draft.is_refused(B.plan_line(fresh(w), "")) && P.Draft.is_refused(P.Draft.pop_repeat(P.Draft.push_repeat(fresh(gold()), [])))

# --- holds_test.cpp: an honest plan from derived parameters holds, with and without work.

def honest(+s0: C.Setting, +work: U32) -> Bool:
  +s = C.Setting.set_work(C.Setting.set_work(C.Setting.set_work(s0, C.ErrQuery{}, req(), work), C.ErrCloseness{}, req(), work), C.ErrSmall{}, req(), work)
  +g = sized(s, B.GroupSize.make("group", C.CodeSize{"main", 23, N.Big.two_to(22), [301], False{}}, C.CodeSize{"mask", 17, N.Big.two_to(13), [301], True{}}, 8, 0))
  +tree = B.TreeSize.make("tree", 23, [1048])
  +d1 = B.plan_send(fresh(s), "cells", [B.SampleSize{31, [g]}], 1, True{})
  +d2 = B.plan_fold(B.plan_bat(B.plan_rng(d1, "cells", N.Big.two_to(10)), "closing", [g], [1000]), "closing", g, 0)
  +d3 = B.plan_send(d2, "carried", [B.SampleSize{24, [g]}], 1, True{})
  +loc = B.plan_loc(d3, "closing", g, [tree])
  +x = B.solve_stages(B.Laid.d(loc), g, B.Laid.x(loc), stage_choice())
  P.Planned.holds(P.Draft.finish(B.plan_iopp(B.sol_d(x), "test", B.sol_st(x), [tree], [100], 1, False{})))

def k15() -> Bool:
  honest(m61(), 0) && honest(gold(), 0) && honest(m61(), 20) && honest(gold(), 20)

# plan_types_test.cpp: RNG with 2^63 - 1 columns is refused, with 3 it is not.
def k16() -> Bool:
  P.Draft.is_refused(B.plan_rng(fresh(gold()), "too many", N.Big.sub(N.Big.two_to(63), [1]))) &&
    Bool.not(P.Draft.is_refused(B.plan_rng(fresh(gold()), "few", [3])))

# --- FORMAT 8.5

def with_salt(s0: C.Setting, +target: U32, +salt: U32) -> C.Setting:
  C.Setting{a, b, c, d, e, f, g, _, i, j, l, m, n, o, _, u, _, x, w} = s0
  C.Setting{a, b, c, d, e, f, g, salt, i, j, l, m, n, o, target, u, 1, x, w}

def frame(+target: U32, +salt: U32) -> C.Setting:
  +s = with_salt(gold(), target, salt)
  C.Setting.set_work(C.Setting.set_work(C.Setting.set_work(s, C.ErrQuery{}, req(), 20), C.ErrQuery{}, C.ScopeShared{}, 28), C.ErrQuery{}, C.ScopeOnce{}, 32)

def frame_shape(+log_n: U32, +log_ell: U32, +mlog: U32, +mlog_ell: U32, +k: U32) -> B.GroupSize:
  B.GroupSize.make("link", C.CodeSize{"link", log_n, N.Big.two_to(log_ell), [], False{}}, C.CodeSize{"link mask", mlog, N.Big.two_to(mlog_ell), [], True{}}, k, 0)

def as_last(g: B.GroupSize) -> B.GroupSize:
  B.GroupSize{_, C.CodeSize{n, l, e, r, _}, mask, _, h, _, rule, m} = g
  B.GroupSize{"last", C.CodeSize{n, l, e, r, True{}}, mask, 1, h, [1], rule, m}

# A cell: the two codes as (log n, ell, r), m, the list size and t.
type Cell is Data:
  Cell{log_n: U32, ell: U32, r: U32, mlog: U32, mell: U32, mr: U32, m: U32, list: U32, t: U32}

def cell_ok(+s: C.Setting, x: B.Stage, c: Cell) -> Bool:
  B.Stage{+g, +t, _} = x
  Cell{log_n, ell, r, mlog, mell, mr, m, list, ct} = c
  +main = B.g_main(g)
  +mask = B.g_mask(g)
  U32.is_eq(B.cs_log_n(main), log_n) && eq(B.cs_ell(main), ell) && eq(B.cs_r(main), r) &&
    U32.is_eq(B.cs_log_n(mask), mlog) && eq(B.cs_ell(mask), mell) && eq(B.cs_r(mask), mr) &&
    eq(B.g_m(g), m) && eq(B.a_list(B.analysis(s, g)), list) && eq(t, ct)

def cells_ok(xs: List<&2, B.Stage>, cs: List<&2, Cell>, +s: C.Setting) -> Bool:
  match xs cs:
    case Nil{} Nil{}: True{}
    case x <> rest c <> more: cell_ok(s, x, c) && cells_ok(rest, more, s)
    case _ _: False{}

def link_cells(+s: C.Setting, +g: B.GroupSize, +choice: List<&2, B.StageChoice>, +cs: List<&2, Cell>) -> Bool:
  +load = B.mk_load(B.stage_cube_bits(g), [8], N.Big.two_to(16))
  +x = B.solve_group(s, req(), load, g)
  +st = B.solve_stages(fresh(s), as_last(B.sv_g(x)), B.sv_t(x), choice)
  String.is_empty(B.sv_why(x)) && Bool.not(P.Draft.is_refused(B.sol_d(st))) && cells_ok(B.sol_st(st), cs, s)

def record_cells() -> List<&2, Cell>:
  [Cell{23, 4194304, 219, 17, 8192, 219, 258, 54, 219}, Cell{22, 262144, 55, 17, 4096, 55, 158, 238, 55},
   Cell{19, 32768, 55, 16, 2048, 55, 241, 362, 55}, Cell{16, 4096, 55, 15, 1024, 55, 367, 546, 55},
   Cell{13, 256, 46, 13, 256, 46, 378, 798, 46}, Cell{15, 256, 44, 15, 1024, 44, 345, 785, 44}]

def small_cells() -> List<&2, Cell>:
  [Cell{18, 131072, 218, 17, 8192, 218, 517, 107, 218}, Cell{17, 8192, 55, 17, 4096, 55, 319, 477, 55},
   Cell{16, 1024, 44, 16, 2048, 44, 260, 599, 44}, Cell{15, 128, 44, 15, 1024, 44, 300, 682, 44},
   Cell{15, 128, 73, 15, 4096, 73, 520, 469, 73}]

# record.f2.txt: group link 1 23 22 17 13, stages 4 3 22 17 3 3 19 16 3 3 16 15 4 4 13 13 0 0 15 15; k 8.
def k17() -> Bool:
  link_cells(frame(128, 40), frame_shape(23, 22, 17, 13, 8),
    [B.StageChoice{4, 3, 22, 17}, B.StageChoice{3, 3, 19, 16}, B.StageChoice{3, 3, 16, 15}, B.StageChoice{4, 4, 13, 13}, B.StageChoice{0, 0, 15, 15}], record_cells())

# target_small_f2/policy.txt: group link 1 18 17 17 13, stages 4 3 17 17 3 3 16 16 3 3 15 15 0 0 15 15; k 9.
def k18() -> Bool:
  link_cells(frame(128, 40), frame_shape(18, 17, 17, 13, 9),
    [B.StageChoice{4, 3, 17, 17}, B.StageChoice{3, 3, 16, 16}, B.StageChoice{3, 3, 15, 15}, B.StageChoice{0, 0, 15, 15}], small_cells())

# The table's m_once and m_later: record.f2.txt (table 11 32 402653184 44040191 0 18, slots 64) and
# target_small_f2 (table 8 23 524288 65535 0 11).
def ms_are(x: Maybe<&2, B.TableSize>, +m: U32) -> Bool:
  match x:
    case None{}: False{}
    case Some{B.TableSize{_, _, _, P.TableDistances{_, _, once, later}}}: eq(once, m) && eq(later, m)

def table_of(+v: U32, +log_n: U32, +ell: U32, +r: U32) -> B.TableSize:
  B.TableSize{C.CodeSize{"table", log_n, big(ell), big(r), False{}}, v, 1, P.TableDistances{[], [], [], []}}

def table_ms(+v: U32, +log_n: U32, +ell: U32, +r: U32, +block_log: U32, +m: U32) -> Bool:
  ms_are(B.size_recorded_table(frame(128, 40), table_of(v, log_n, ell, r), [64], block_log), m)

def k19() -> Bool:
  table_ms(11, 32, 402653184, 44040191, 18, 24) && table_ms(8, 23, 524288, 65535, 11, 82)

def checks() -> List<&2, Bool>:
  [k1(), k2(), k3(), k4(), k5(), k6(), base_counts(), k7(), k8(), k9(), k10(), k11(), k12(), k13(), k14(), k15(), k16(), k17(), k18(), k19()]

def show(xs: List<&2, Bool>) -> String:
  match xs:
    case Nil{}:
      ""
    case x <> rest:
      U32.show(Bool.to_u32(x)) ++ show(rest)

def main() -> IO(Unit):
  IO.print(show(checks()))
#|11111111111111111111
