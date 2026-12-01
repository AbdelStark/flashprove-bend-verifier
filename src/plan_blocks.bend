import Base
import ./plan_numbers.bend as N
import ./plan_codes.bend as C
import ./plan_plans.bend as P

# The planners (FORMAT 8.4): a port of the pinned blocks/numbers/blocks.h, on plan_numbers.bend,
# plan_codes.bend and plan_plans.bend. Each def names the C++ it ports. A planner takes a Draft and
# returns the new one; one that also returns numbers returns a `Laid`. A u64 of the C++ is a Big,
# wrapped to 64 bits where the C++ wraps. Results agree with the C++ (tests/plan_blocks_random.bend
# against scripts/plan-blocks-reference.cpp).
#
# Not ported: the doubles `expected_distinct` and `path_digests_expected`, which feed only the
# messages' `expected` (dropped by plan_plans.bend), and the C++ access control (`MayLay`'s friends).
# `largest_m` (codes.h) is here, over `MPred`, the two predicates its callers pass. Also here, for
# the known answers of FORMAT 8.5: derive.h's `solve_group` with the segments' draws (t = t).
# A planner's sizes are values, so the C++ "READ ONCE" copies have no counterpart.
# shortcut: a tree that may be opened at one list (`OneList`) takes its number from its Draft, not
# from a process-wide counter; numbers are unique within one Draft, which is all `plan_open` reads.

# --- small helpers

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def exact(+x: U32) -> N.Bound:
  C.exact(x)

def bound(+x: N.Big) -> N.Bound:
  N.Bound.of_big(x)

def two_to(+e: U32) -> N.Real:
  N.Real{[1], e}

def big_mod(+a: N.Big, +b: N.Big) -> N.Big:
  Pair.snd(N.Big, N.Big, N.Big.divmod(a, b))

def u32_max(+a: U32, +b: U32) -> U32:
  Bool.pick(U32, U32.is_lt(a, b), b, a)

def big_min(+a: N.Big, +b: N.Big) -> N.Big:
  Bool.pick(N.Big, C.big_lt(b, a), b, a)

def is_request(s: C.Scope) -> Bool:
  match s:
    case C.ScopeRequest{}: True{}
    case _: False{}

def is_third(s: C.Source) -> Bool:
  C.Source.is_third(s)

def source_rank(s: C.Source) -> U32:
  match s:
    case C.CountThird{}: 0
    case C.CountJohnson{}: 1

def set_p(s: C.Setting) -> N.Big:
  C.Setting{_, p, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = s
  p

def set_e_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, e, _, _, _, _, _, _, _, _, _, _, _, _, _} = s
  e

def set_digest_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, d, _, _, _, _, _, _, _, _, _, _, _, _} = s
  d

def set_salt_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _} = s
  x

def set_nonce_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _} = s
  x

def set_hash_block_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _} = s
  x

def set_label_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _} = s
  x

def set_target(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, _, _, _, _, _, _, _, _, t, _, _, _, _} = s
  t

def set_instances(s: C.Setting) -> N.Big:
  C.Setting{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, i, _, _, _} = s
  i

def set_saved(s: C.Setting) -> Bool:
  C.Setting{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _} = s
  x

# Proximity fields
def px_agree(x: C.Proximity) -> N.Bound:
  C.Proximity{a, _, _, _, _, _, _, _} = x
  a

def px_delta(x: C.Proximity) -> N.Bound:
  C.Proximity{_, d, _, _, _, _, _, _} = x
  d

def px_m(x: C.Proximity) -> N.Big:
  C.Proximity{_, _, _, m, _, _, _, _} = x
  m

def px_from_m(x: C.Proximity) -> Bool:
  C.Proximity{_, _, _, _, f, _, _, _} = x
  f

def px_source(x: C.Proximity) -> C.Source:
  C.Proximity{_, _, _, _, _, s, _, _} = x
  s

def px_count(x: C.Proximity) -> N.Bound:
  C.Proximity{_, _, _, _, _, _, c, _} = x
  c

def px_list(x: C.Proximity) -> N.Big:
  C.Proximity{_, _, _, _, _, _, _, l} = x
  l

def px_with_count(x: C.Proximity, +c: N.Bound) -> C.Proximity:
  C.Proximity{a, d, e, m, f, s, _, l} = x
  C.Proximity{a, d, e, m, f, s, c, l}

# CodeSize fields
def cs_name(c: C.CodeSize) -> String:
  C.CodeSize{n, _, _, _, _} = c
  n

def cs_log_n(c: C.CodeSize) -> U32:
  C.CodeSize{_, l, _, _, _} = c
  l

def cs_ell(c: C.CodeSize) -> N.Big:
  C.CodeSize{_, _, e, _, _} = c
  e

def cs_r(c: C.CodeSize) -> N.Big:
  C.CodeSize{_, _, _, r, _} = c
  r

def cs_with_r(c: C.CodeSize, +r: N.Big) -> C.CodeSize:
  C.CodeSize{n, l, e, _, o} = c
  C.CodeSize{n, l, e, r, o}

# CodeSize()
def cs_none() -> C.CodeSize:
  C.CodeSize{"", 0, [], [], False{}}

def bound_hi(b: N.Bound) -> N.Real:
  N.Bound{_, hi, _} = b
  hi

# --- Groups

# Radius (codes.h)
type Radius is Data:
  RadiusJohnson{}
  RadiusAt{}

def Radius.index(r: Radius) -> U32:
  match r:
    case RadiusJohnson{}: 0
    case RadiusAt{}: 1

# GroupSize
type GroupSize is Data:
  GroupSize{name: String, main: C.CodeSize, mask: C.CodeSize, k: U32, h: U32, slots: N.Big, rule: Radius, m: N.Big}

def GroupSize.make(+name: String, +main: C.CodeSize, +mask: C.CodeSize, +k: U32, +h: U32) -> GroupSize:
  GroupSize{name, main, mask, k, h, [1], RadiusJohnson{}, []}

def g_name(g: GroupSize) -> String:
  GroupSize{n, _, _, _, _, _, _, _} = g
  n

def g_main(g: GroupSize) -> C.CodeSize:
  GroupSize{_, x, _, _, _, _, _, _} = g
  x

def g_mask(g: GroupSize) -> C.CodeSize:
  GroupSize{_, _, x, _, _, _, _, _} = g
  x

def g_k(g: GroupSize) -> U32:
  GroupSize{_, _, _, k, _, _, _, _} = g
  k

def g_h(g: GroupSize) -> U32:
  GroupSize{_, _, _, _, h, _, _, _} = g
  h

def g_slots(g: GroupSize) -> N.Big:
  GroupSize{_, _, _, _, _, s, _, _} = g
  s

def g_rule(g: GroupSize) -> Radius:
  GroupSize{_, _, _, _, _, _, r, _} = g
  r

def g_m(g: GroupSize) -> N.Big:
  GroupSize{_, _, _, _, _, _, _, m} = g
  m

def g_with_codes(g: GroupSize, +main: C.CodeSize, +mask: C.CodeSize) -> GroupSize:
  GroupSize{n, _, _, k, h, s, r, m} = g
  GroupSize{n, main, mask, k, h, s, r, m}

# GroupSize::has_mask
def has_mask(+g: GroupSize) -> Bool:
  Bool.not(C.big_zero(cs_ell(g_mask(g))))

# Analysis; `fault` "" stands for a null reason.
type Analysis is Data:
  Analysis{at: C.Proximity, mask_at: C.Proximity, list: N.Big, fault: String, with_mask: Bool}

def a_at(a: Analysis) -> C.Proximity:
  Analysis{x, _, _, _, _} = a
  x

def a_mask_at(a: Analysis) -> C.Proximity:
  Analysis{_, x, _, _, _} = a
  x

def a_list(a: Analysis) -> N.Big:
  Analysis{_, _, x, _, _} = a
  x

def a_fault(a: Analysis) -> String:
  Analysis{_, _, _, x, _} = a
  x

def a_with(a: Analysis) -> Bool:
  Analysis{_, _, _, _, x} = a
  x

def a_with_mask_at(a: Analysis, +z: C.Proximity) -> Analysis:
  Analysis{at, _, list, fault, w} = a
  Analysis{at, z, list, fault, w}

# Analysis::bad
def Analysis.bad(a: Analysis) -> Bool:
  Analysis{at, +mask_at, _, _, w} = a
  C.Proximity.bad(at) || (w && C.Proximity.bad(mask_at))

# priced(CodeSize)
def priced_code(+c: C.CodeSize) -> P.PricedCode:
  P.PricedCode{cs_log_n(c), cs_ell(c), cs_r(c)}

# priced(GroupSize)
def priced(+g: GroupSize) -> P.PricedGroup:
  +mask = Bool.pick(P.PricedCode, has_mask(g), priced_code(g_mask(g)), P.PricedCode.none())
  P.PricedGroup{priced_code(g_main(g)), mask, g_k(g), g_h(g), g_slots(g), True{}, Radius.index(g_rule(g)), g_m(g)}

# priced_codes
def priced_codes(+g: GroupSize) -> P.PricedGroup:
  +mask = Bool.pick(P.PricedCode, has_mask(g), priced_code(g_mask(g)), P.PricedCode.none())
  P.PricedGroup{priced_code(g_main(g)), mask, 0, 0, [1], True{}, Radius.index(g_rule(g)), g_m(g)}

# mask_rules
def mask_rules(+s: C.Setting, +g: GroupSize) -> Bool:
  +main = g_main(g)
  +mask = g_mask(g)
  has_mask(g) && C.big_lt(N.Big.mul(C.CodeSize.k(s, main), C.CodeSize.n(mask)), N.Big.mul(C.CodeSize.k(s, mask), C.CodeSize.n(main)))

# shape_fault; "" for null.
def shape_fault.if(masked: Bool, +s: C.Setting, +g: GroupSize) -> String:
  match masked:
    case False{}:
      Bool.pick(String, U32.is_zero(g_h(g)), "", "mask rows without a mask code")
    case True{}:
      Bool.pick(String, U32.is_gt(cs_log_n(g_mask(g)), cs_log_n(g_main(g))), "the mask code is longer than the main code",
        Bool.pick(String, U32.is_gt(g_h(g), g_k(g)), "more row variables for the mask rows than for the main rows",
          Bool.pick(String, U32.is_ne(g_k(g), 0) && U32.is_zero(g_h(g)) && mask_rules(s, g),
            "a single mask row beside rows that are folded has a code of a larger rate than theirs: lengthen the mask code", "")))

def shape_fault(+s: C.Setting, +g: GroupSize) -> String:
  shape_fault.if(has_mask(g), s, g)

def analysis_at.mask(wm: Bool, +s: C.Setting, +g: GroupSize, +at: C.Proximity, +list: N.Big, +fault: String, +at1: C.Proximity) -> Analysis:
  match wm:
    case False{}:
      Analysis{at1, C.Proximity.none(), list, fault, False{}}
    case True{}:
      +z = C.at_distance(C.repeated(s, g_mask(g), cs_log_n(g_main(g))), px_agree(at))
      +zl = px_list(z)
      +list1 = Bool.pick(N.Big, C.big_lt(list, zl), zl, list)
      +z1 = Bool.pick(C.Proximity, is_third(px_source(z)), z, px_with_count(z, N.Bound.add(px_count(z), bound(zl))))
      Analysis{at1, z1, list1, fault, True{}}

# analysis_at
def analysis_at(+s: C.Setting, +g: GroupSize, +at: C.Proximity) -> Analysis:
  +fault = shape_fault(s, g)
  +at1 = Bool.pick(C.Proximity, String.is_empty(fault), at, px_with_count(at, N.Bound.failed()))
  analysis_at.mask(has_mask(g), s, g, at, px_list(at), fault, at1)

# fold_round_error
def fold_round_error(+s: C.Setting, +g: GroupSize, +a: Analysis, +j: U32) -> N.Bound:
  +e = N.Bound.add(C.mca_error(s, a_at(a)), N.Bound.mul(bound(a_list(a)), C.field_error(s, [2])))
  Bool.pick(N.Bound, has_mask(g) && U32.is_le(j, g_h(g)), N.Bound.add(e, N.Bound.mul(exact(2), C.mca_error(s, a_mask_at(a)))), e)

# base_error
def base_error(+s: C.Setting, +g: GroupSize, +a: Analysis) -> N.Bound:
  +e = N.Bound.add(C.mca_error(s, a_at(a)), N.Bound.mul(bound(a_list(a)), C.field_error(s, [1])))
  Bool.pick(N.Bound, has_mask(g), N.Bound.add(e, C.mca_error(s, a_mask_at(a))), e)

# GroupLoad
type GroupLoad is Data:
  GroupLoad{cube_bits: U32, messages: N.Big, batched_rows: N.Big}

def mk_load(+cube: U32, +messages: N.Big, +rows: N.Big) -> GroupLoad:
  GroupLoad{cube, messages, rows}

# GroupLoad()
def GroupLoad.none() -> GroupLoad:
  GroupLoad{40, [4], N.Big.two_to(20)}

# goal_of
def goal_of(+s: C.Setting, +why: C.ErrorKind, +scope: C.Scope) -> N.Real:
  +g = two_to(U32.sub(C.Setting.work_of(s, why, scope), set_target(s)))
  Bool.pick(N.Real, is_request(scope), N.Real.div(g, N.Real{set_instances(s), 0}, False{}), g)

def group_holds.ok(+s: C.Setting, +scope: C.Scope, +g: GroupSize, +load: GroupLoad, +a: Analysis) -> Bool:
  GroupLoad{+cube, +messages, +rows} = load
  +worst = Bool.pick(N.Bound, U32.is_zero(g_k(g)), base_error(s, g, a), fold_round_error(s, g, a, 1))
  +closeness = N.Real.le(N.Bound.error(worst), goal_of(s, C.ErrCloseness{}, scope))
  +sample = N.Real.le(N.Bound.error(N.Bound.mul(bound(messages), C.sample_error_of(s, a_list(a), cube))), goal_of(s, C.ErrSample{}, scope))
  +field = N.Real.le(N.Bound.error(N.Bound.mul(bound(a_list(a)), N.Bound.add(C.powers_error(s, rows), C.field_error(s, [1])))), goal_of(s, C.ErrField{}, scope))
  closeness && sample && field

def group_holds.if(bad: Bool, +s: C.Setting, +scope: C.Scope, +g: GroupSize, +load: GroupLoad, +a: Analysis) -> Bool:
  match bad:
    case True{}: False{}
    case False{}: group_holds.ok(s, scope, g, load, a)

# group_of_m
def group_of_m(+shape: GroupSize, +m: N.Big) -> GroupSize:
  GroupSize{n, main, mask, k, h, slots, _, _} = shape
  GroupSize{n, main, mask, k, h, slots, RadiusJohnson{}, m}

# group_at
def group_at(+shape: GroupSize, +positions: N.Big) -> GroupSize:
  GroupSize{n, main, mask, k, h, slots, _, _} = shape
  GroupSize{n, main, mask, k, h, slots, RadiusAt{}, positions}

def analysis_of_m.if(rules: Bool, +s: C.Setting, +g: GroupSize) -> Analysis:
  match rules:
    case False{}:
      analysis_at(s, g, C.johnson_at(s, g_main(g), g_m(g)))
    case True{}:
      +z = C.johnson(C.repeated(s, g_mask(g), cs_log_n(g_main(g))), g_m(g))
      a_with_mask_at(analysis_at(s, g, C.at_distance_of(s, g_main(g), px_agree(z))), px_with_count(z, N.Bound.add(px_count(z), bound(px_list(z)))))

# analysis_of_m
def analysis_of_m(+s: C.Setting, +g: GroupSize) -> Analysis:
  analysis_of_m.if(mask_rules(s, g), s, g)

# analysis(Setting, GroupSize)
def analysis.rule(rule: Radius, +s: C.Setting, +g: GroupSize) -> Analysis:
  match rule:
    case RadiusJohnson{}:
      analysis_of_m(s, g)
    case RadiusAt{}:
      +main = g_main(g)
      analysis_at(s, g, C.at_distance_of(s, main, N.Bound.sub(exact(1), N.Bound.ratio(g_m(g), C.CodeSize.n(main)))))

def analysis(+s: C.Setting, +g: GroupSize) -> Analysis:
  analysis.rule(g_rule(g), s, g)

# group_holds
def group_holds(+s: C.Setting, +scope: C.Scope, +g: GroupSize, +load: GroupLoad) -> Bool:
  +a = analysis(s, g)
  group_holds.if(Analysis.bad(a), s, scope, g, load, a)

# --- largest_m (codes.h), over the two predicates its callers pass

# TableSize: 2^v rows under one code.
type TableSize is Data:
  TableSize{code: C.CodeSize, v: U32, answers: U32, distances: P.TableDistances}

def t_code(t: TableSize) -> C.CodeSize:
  TableSize{c, _, _, _} = t
  c

def t_v(t: TableSize) -> U32:
  TableSize{_, v, _, _} = t
  v

def t_answers(t: TableSize) -> U32:
  TableSize{_, _, a, _} = t
  a

def t_distances(t: TableSize) -> P.TableDistances:
  TableSize{_, _, _, d} = t
  d

# table_fold_error
def table_fold_error.sum(j: Nat, +e: N.Bound, +term: N.Bound) -> N.Bound:
  match j:
    case 0n: e
    case 1n+i: table_fold_error.sum(i, N.Bound.add(e, term), term)

def table_fold_error(+s: C.Setting, +T: TableSize, +at: C.Proximity) -> N.Bound:
  +e = table_fold_error.sum(U32.to_nat(t_v(T)), exact(0), C.mca_error(s, at))
  N.Bound.add(e, N.Bound.mul(bound(px_list(at)), C.field_error(s, big(t_v(T)))))

# The predicate of `size_group` and that of `size_recorded_table`'s `sized`.
type MPred is Data:
  GroupPred{s: C.Setting, scope: C.Scope, shape: GroupSize, load: GroupLoad}
  TablePred{s: C.Setting, T: TableSize, scope: C.Scope, sharing: N.Big, with_record: Bool, point_variables: U32}

def table_good.if(bad: Bool, +s: C.Setting, +T: TableSize, +scope: C.Scope, +sharing: N.Big, +with_record: Bool, +pv: U32, +x: C.Proximity) -> Bool:
  match bad:
    case True{}: False{}
    case False{}:
      +point = N.Bound.add(N.Bound.mul(bound(sharing), C.field_error(s, big(pv))), N.Bound.mul(exact(2), table_fold_error(s, T, x)))
      +near = N.Real.le(N.Bound.error(point), goal_of(s, C.ErrCloseness{}, scope))
      +rec = Bool.not(with_record) || N.Real.le(N.Bound.error(C.sample_error(s, px_list(x), C.ceil_log2(cs_ell(t_code(T))), t_answers(T))), two_to(U32.sub(0, set_target(s))))
      near && rec

def good(+p: MPred, +m: N.Big) -> Bool:
  match p:
    case GroupPred{+s, +scope, +shape, +load}:
      group_holds(s, scope, group_of_m(shape, m), load)
    case TablePred{+s, +T, +scope, +sharing, +with_record, +pv}:
      +x = C.johnson_at(s, t_code(T), m)
      table_good.if(C.Proximity.bad(x), s, T, scope, sharing, with_record, pv, x)

def largest_m.first(k: Nat, ok: Bool, +p: MPred, +lo: N.Big) -> N.Big:
  match k ok:
    case 0n _: []
    case _ True{}: lo
    case 1n+j False{}:
      +next = N.Big.add(lo, [1])
      largest_m.first(j, C.big_lt(next, [67]) && good(p, next), p, next)

def largest_m.bisect(k: Nat, apart: Bool, ok: Bool, +p: MPred, +lo: N.Big, +mid: N.Big, +hi: N.Big) -> N.Big:
  match k apart ok:
    case 0n _ _: lo
    case _ False{} _: lo
    case 1n+j True{} True{}:
      +m2 = N.Big.add(mid, N.Big.shr(N.Big.sub(hi, mid), 1))
      largest_m.bisect(j, C.big_lt([1], N.Big.sub(hi, mid)), good(p, m2), p, mid, m2, hi)
    case 1n+j True{} False{}:
      +m2 = N.Big.add(lo, N.Big.shr(N.Big.sub(mid, lo), 1))
      largest_m.bisect(j, C.big_lt([1], N.Big.sub(mid, lo)), good(p, m2), p, lo, m2, mid)

def largest_m.halve(+p: MPred, +lo: N.Big, +hi: N.Big) -> N.Big:
  +mid = N.Big.add(lo, N.Big.shr(N.Big.sub(hi, lo), 1))
  largest_m.bisect(64n, C.big_lt([1], N.Big.sub(hi, lo)), good(p, mid), p, lo, mid, hi)

def largest_m.limit(ok: Bool, +p: MPred, +lo: N.Big, +limit: N.Big) -> N.Big:
  match ok:
    case True{}: limit
    case False{}: largest_m.halve(p, lo, limit)

# `below`: hi < limit; `ok`: good(hi), asked only when below.
def largest_m.ok(below: Bool, +p: MPred, +hi: N.Big) -> Bool:
  match below:
    case True{}: good(p, hi)
    case False{}: False{}

def largest_m.grow(k: Nat, below: Bool, ok: Bool, +p: MPred, +lo: N.Big, +hi: N.Big, +limit: N.Big) -> N.Big:
  match k below ok:
    case 0n _ _: largest_m.halve(p, lo, hi)
    case _ False{} _: largest_m.limit(good(p, limit), p, lo, limit)
    case _ True{} False{}: largest_m.halve(p, lo, hi)
    case 1n+j True{} True{}:
      +h2 = N.Big.shl(hi, 1)
      +b2 = C.big_lt(h2, limit)
      largest_m.grow(j, b2, largest_m.ok(b2, p, h2), p, hi, h2, limit)

def largest_m.from(none: Bool, +p: MPred, +lo: N.Big) -> N.Big:
  match none:
    case True{}: []
    case False{}:
      +hi = N.Big.add(lo, [1])
      +limit = N.Big.two_to(40)
      +b = C.big_lt(hi, limit)
      largest_m.grow(64n, b, largest_m.ok(b, p, hi), p, lo, hi, limit)

# largest_m, with limit 2^40.
def largest_m(+p: MPred) -> N.Big:
  +lo = largest_m.first(65n, good(p, [3]), p, [3])
  largest_m.from(C.big_zero(lo), p, lo)

# size_group
def size_group(+s: C.Setting, +scope: C.Scope, +shape: GroupSize, +load: GroupLoad) -> GroupSize:
  group_of_m(shape, largest_m(GroupPred{s, scope, shape, load}))

# scope_positions
def scope_positions(+s: C.Setting, +scope: C.Scope, +agree: N.Bound, +extra: N.Bound) -> N.Big:
  +w = C.Setting.work_of(s, C.ErrQuery{}, scope)
  +t = set_target(s)
  C.positions(agree, Bool.pick(U32, U32.is_gt(t, w), U32.sub(t, w), 0), extra, Bool.pick(N.Big, is_request(scope), set_instances(s), [1]))

def positions_from_below.if(holds: Bool, +s: C.Setting, +scope: C.Scope, +g: GroupSize, +extra: N.Bound) -> N.Big:
  match holds:
    case True{}: scope_positions(s, scope, px_agree(a_at(analysis(s, g))), extra)
    case False{}: []

# positions_from_below
def positions_from_below(+s: C.Setting, +scope: C.Scope, +shape: GroupSize, +load: GroupLoad, +extra: N.Bound) -> N.Big:
  GroupSize{n, main, _, k, _, slots, r, m} = shape
  +g = size_group(s, scope, GroupSize{n, main, cs_none(), k, 0, slots, r, m}, load)
  positions_from_below.if(group_holds(s, scope, g, load), s, scope, g, extra)

# weakest_source
def weakest_source(+a: Analysis) -> C.Source:
  Analysis{at, mask_at, _, _, w} = a
  +sa = px_source(at)
  +sm = px_source(mask_at)
  Bool.pick(C.Source, w && U32.is_gt(source_rank(sm), source_rank(sa)), sm, sa)

# --- Trees and openings

# TreeSize; `number` is OneList's (0: none given).
type TreeSize is Data:
  TreeSize{name: String, log_n: U32, leaf_bytes: N.Big, one_list: Bool, number: N.Big, from_another_chain: Bool}

def mk_tree(+name: String, +log_n: U32, +leaf_bytes: N.Big, +one: Bool, +number: N.Big) -> TreeSize:
  TreeSize{name, log_n, leaf_bytes, one, number, False{}}

def TreeSize.make(+name: String, +log_n: U32, +leaf_bytes: N.Big) -> TreeSize:
  TreeSize{name, log_n, leaf_bytes, False{}, [], False{}}

# path_digests_most
def path_digests_most.go(+log_n: U32, +t: N.Big) -> N.Big:
  +a = U32.sub(N.Big.bits(t), 1)
  N.Big.sub(N.Big.add(N.Big.mul(t, big(U32.sub(U32.sub(log_n, a), 1))), N.Big.two_to(U32.add(a, 1))), t)

def path_digests_most.if(none: Bool, +log_n: U32, +t: N.Big) -> N.Big:
  match none:
    case True{}: []
    case False{}: path_digests_most.go(log_n, big_min(t, N.Big.two_to(U32.sub(log_n, 1))))

def path_digests_most(+log_n: U32, +t: N.Big) -> N.Big:
  path_digests_most.if(C.big_zero(t) || U32.is_zero(log_n), log_n, t)

# A result: the Draft and up to two numbers.
type Laid is Data:
  Laid{d: P.Draft, x: N.Big, y: N.Big}

def Laid.d(l: Laid) -> P.Draft:
  Laid{d, _, _} = l
  d

def Laid.x(l: Laid) -> N.Big:
  Laid{_, x, _} = l
  x

def Laid.y(l: Laid) -> N.Big:
  Laid{_, _, y} = l
  y

# --- MayLay

def lay.nonce(+d: P.Draft, +work: U32, +place: String) -> P.Draft:
  Bool.pick(P.Draft, U32.is_ne(work, 0) && U32.is_ne(set_nonce_bytes(P.Draft.set(d)), 0), P.Draft.last_message_at(d, place), d)

def lay.after(pair: P.Draft & U32, +place: String) -> P.Draft:
  (d, work) = pair
  lay.nonce(d, work, place)

# MayLay::close
def lay(+d: P.Draft, +name: String, +place: String, +kind: C.RoundKind, +why: C.ErrorKind, +error: N.Bound, +priced: P.Priced, +r: P.PlanRound) -> P.Draft:
  +s = P.Draft.set(d)
  +inst = set_instances(s)
  +e = Bool.pick(N.Bound, is_request(P.Draft.scope(d)) && C.big_lt([1], inst), N.Bound.mul(error, bound(inst)), error)
  lay.after(P.Draft.close(d, name, kind, why, e, priced, P.PlanRound.with_place(r, place)), place)

def at_if(+d: P.Draft, +n: N.Big, +place: String) -> P.Draft:
  Bool.pick(P.Draft, C.big_zero(n), d, P.Draft.last_message_at(d, place))

# MayLay::scalars, plan_scalars
def plan_scalars(+d: P.Draft, +what: String, +place: String, +n: N.Big) -> P.Draft:
  at_if(P.Draft.send_scalars(d, what, n), n, place)

# MayLay::answers
def lay_answers(+d: P.Draft, +place: String, +n: N.Big) -> P.Draft:
  at_if(P.Draft.send_answers(d, "sample answers", n), n, place)

# MayLay::roots, plan_roots
def plan_roots(k: Nat, +d: P.Draft, +place: String) -> P.Draft:
  match k:
    case 0n: d
    case 1n+j: plan_roots(j, P.Draft.last_message_at(P.Draft.send_root(d, "root"), place), place)

def roots(+d: P.Draft, +place: String, +n: U32) -> P.Draft:
  plan_roots(U32.to_nat(n), d, place)

# MayLay::file, plan_file_item (without `expected`)
def plan_file_item(+d: P.Draft, +what: String, +place: String, kind: P.MessageKind, +bytes: N.Big, +hash_calls: N.Big) -> P.Draft:
  at_if(P.Draft.file(d, what, kind, bytes, hash_calls), bytes, place)

# plan_none
def plan_none(+d: P.Draft, +name: String, +place: String) -> P.Draft:
  P.Draft.close_none(d, name, place)

# plan_chain
def plan_chain(+d: P.Draft, +o: P.Planned) -> P.Draft:
  P.Draft.append(d, o)

def contains(xs: List<&2, N.Big>, +x: N.Big) -> Bool:
  match xs:
    case []: False{}
    case y <> rest: C.big_eq(y, x) || contains(rest, x)

# MayLay::first_opening: (the Draft with the number entered, whether it was new)
def opened_before(+d: P.Draft, +number: N.Big) -> Bool:
  contains(P.Draft.opened(d), number)

def calls.of(+before: N.Big, +block: N.Big, +salt: N.Big) -> N.Big:
  +up = N.Big.sub(block, [1])
  Bool.pick(N.Big, C.big_le(N.Big.add(big_mod(before, block), salt), block), P.quot(N.Big.add(N.Big.add(before, salt), up), block),
    N.Big.add(P.quot(N.Big.add(before, up), block), P.quot(N.Big.add(salt, up), block)))

# plan_open's `calls`
def leaf_calls(+s: C.Setting, +bytes: N.Big) -> N.Big:
  calls.of(N.Big.add(big(set_label_bytes(s)), bytes), big(set_hash_block_bytes(s)), big(set_salt_bytes(s)))

def plan_open.marks(one: Bool, +d: P.Draft, +place: String, +tr: TreeSize) -> P.Draft:
  match one:
    case False{}: d
    case True{}:
      TreeSize{+name, _, _, _, +number, +other} = tr
      +d1 = Bool.pick(P.Draft, other, P.Draft.refuse(d, place ++ ": the tree " ++ name ++ " holds the mask of one step and is read in another chain"), d)
      Bool.pick(P.Draft, opened_before(d1, number), P.Draft.refuse(d1, place ++ ": the tree " ++ name ++ " holds the mask of one step and is opened at a second list"),
        P.Draft.with_opened(d1, number <> P.Draft.opened(d1)))

# plan_open
def plan_open(+d: P.Draft, +place: String, +tr: TreeSize, +t: N.Big) -> P.Draft:
  TreeSize{+name, +log_n, +leaf, +one, _, _} = tr
  +d1 = plan_open.marks(one, d, place, tr)
  +s = P.Draft.set(d1)
  +w = place ++ ", " ++ name
  +d2 = plan_file_item(d1, "opened symbols", w, P.MsgColumns{}, P.mul64(t, leaf), P.mul64(t, leaf_calls(s, leaf)))
  +d3 = plan_file_item(d2, "salts", w, P.MsgSalts{}, P.mul64(t, big(set_salt_bytes(s))), [])
  plan_file_item(d3, "paths", w, P.MsgPaths{}, P.mul64(path_digests_most(log_n, t), big(set_digest_bytes(s))), P.mul64(t, big(log_n)))

def plan_open_all(trees: List<&2, TreeSize>, +d: P.Draft, +place: String, +t: N.Big) -> P.Draft:
  match trees:
    case []: d
    case tr <> rest: plan_open_all(rest, plan_open(d, place, tr, t), place, t)

# plan_positions
def plan_positions(+d: P.Draft, +agree: N.Bound, +extra: N.Bound) -> N.Big:
  scope_positions(P.Draft.set(d), P.Draft.scope(d), agree, extra)

# plan_chain_start
def plan_chain_start(+d: P.Draft, +place: String, +salted: Bool) -> P.Draft:
  match salted:
    case False{}: d
    case True{}:
      +b = big(set_digest_bytes(P.Draft.set(d)))
      plan_file_item(d, "chain salt", place, P.MsgSalts{}, b, [])

# --- SEND, BAT, SPLIT

# analysis(Plan &, where, GroupSize): the refusal; the analysis itself is `analysis`.
def refuse_bad(+d: P.Draft, +place: String, +a: Analysis) -> P.Draft:
  +f = a_fault(a)
  Bool.pick(P.Draft, Analysis.bad(a), P.Draft.refuse(d, place ++ ": " ++ Bool.pick(String, String.is_empty(f), "the group's codes have no admissible distance under its rule", f)), d)

def refuse_group(+d: P.Draft, +place: String, +g: GroupSize) -> P.Draft:
  refuse_bad(d, place, analysis(P.Draft.set(d), g))

# SampleSize; TestedIn is its list of groups ([] is `no_sized_group`).
type SampleSize is Data:
  SampleSize{cube_bits: U32, groups: List<&2, GroupSize>}

# draws
def draws(+n: N.Big) -> P.PlanRound:
  P.PlanRound.with_draw_E(P.PlanRound.none(), n)

# list_of: (refusals, list)
def list_of.refuse(gs: List<&2, GroupSize>, +d: P.Draft, +place: String) -> P.Draft:
  match gs:
    case []: d
    case g <> rest: list_of.refuse(rest, refuse_group(d, place, g), place)

def list_of(gs: List<&2, GroupSize>, +s: C.Setting, +acc: N.Big) -> N.Big:
  match gs:
    case []: acc
    case g <> rest: list_of(rest, s, C.big_max(acc, a_list(analysis(s, g))))

def send.refuse(o: List<&2, SampleSize>, +d: P.Draft, +place: String) -> P.Draft:
  match o:
    case []: d
    case SampleSize{_, gs} <> rest: send.refuse(rest, list_of.refuse(gs, d, place), place)

def send.error(o: List<&2, SampleSize>, +s: C.Setting, +e: N.Bound) -> N.Bound:
  match o:
    case []: e
    case SampleSize{cube, gs} <> rest: send.error(rest, s, N.Bound.add(e, C.sample_error_of(s, list_of(gs, s, [1]), cube)))

def send.cube(o: List<&2, SampleSize>, +c: U32) -> U32:
  match o:
    case []: c
    case SampleSize{cube, _} <> rest: send.cube(rest, u32_max(c, cube))

# plan_send
def plan_send(+d: P.Draft, +place: String, +o: List<&2, SampleSize>, +nroots: U32, +answer_round: Bool) -> P.Draft:
  +d1 = roots(d, place, nroots)
  +s = P.Draft.set(d1)
  +d2 = send.refuse(o, d1, place)
  +e = send.error(o, s, exact(0))
  +cube = send.cube(o, 0)
  +samples = big(C.Setting.samples(s))
  +r = P.PlanRound.with_draw_nonzero(P.PlanRound.with_draw_E(P.PlanRound.none(), P.mul64(samples, big(U32.add(cube, 1)))), samples)
  +d3 = lay(d2, P.R_SEND_SEED(), place, C.KindSeed{}, C.ErrSample{}, e, P.PricedCallers{}, r)
  +d4 = lay_answers(d3, place, P.mul64(samples, big(U32.from_nat(List.length(&2, SampleSize, o)))))
  Bool.pick(P.Draft, answer_round, plan_none(d4, P.R_SEND_ANSWER(), place), d4)

# plan_bat
def plan_bat(+d: P.Draft, +place: String, +groups: List<&2, GroupSize>, +rows: N.Big) -> P.Draft:
  +d1 = list_of.refuse(groups, d, place)
  +s = P.Draft.set(d1)
  +r = P.PlanRound.with_rows(draws([1]), rows)
  lay(d1, P.R_BAT(), place, C.KindAlgebraic{}, C.ErrField{}, N.Bound.mul(bound(list_of(groups, s, [1])), C.powers_error(s, rows)), P.PricedCallers{}, r)

# plan_bat_sigma
def plan_bat_sigma(+d: P.Draft, +place: String, +rows: N.Big) -> P.Draft:
  +r = P.PlanRound.with_rows(draws([1]), rows)
  lay(d, P.R_BAT_SIGMA(), place, C.KindAlgebraic{}, C.ErrField{}, C.powers_error(P.Draft.set(d), rows), P.PricedAsSaid{}, r)

# plan_split
def plan_split(+d: P.Draft, +place: String) -> P.Draft:
  plan_none(plan_scalars(d, "split target", place, [1]), P.R_SPLIT(), place)

# --- PSC, ZERO, LINE, product trees, RNG

# PscSize
type PscSize is Data:
  PscSize{degree: List<&2, U32>, degree_Y: U32, values: U32, with_Y: Bool}

# PscSize()
def PscSize.none() -> PscSize:
  PscSize{[], 2, 2, True{}}

def count_eq(xs: List<&2, U32>, +x: U32) -> U32:
  match xs:
    case []: 0
    case y <> rest: Bool.pick(U32, U32.is_eq(y, x), U32.add(1, count_eq(rest, x)), 0)

def psc.round(+d: P.Draft, +place: String, +saved: U32, +x: U32, +run: U32) -> P.Draft:
  +s = P.Draft.set(d)
  +many = U32.is_gt(run, 1)
  +d1 = Bool.pick(P.Draft, many, P.Draft.push_repeat(d, big(run)), d)
  +d2 = plan_scalars(d1, "round polynomial", place, big(U32.sub(x, saved)))
  +d3 = lay(d2, P.R_PSC_ROUND(), place, C.KindAlgebraic{}, C.ErrField{}, C.field_error(s, big(U32.sub(x, 1))), P.PricedItself{}, draws([1]))
  Bool.pick(P.Draft, many, P.Draft.pop_repeat(d3), d3)

def psc.round.if(skip: Bool, +d: P.Draft, +place: String, +saved: U32, +x: U32, +run: U32) -> P.Draft:
  match skip:
    case True{}: d
    case False{}: psc.round(d, place, saved, x, run)

# The rounds of the variables; with `compact`, a run of equal degrees is entered once.
def psc.rounds(xs: List<&2, U32>, +d: P.Draft, +place: String, +saved: U32, +started: Bool, +prev: U32) -> P.Draft:
  match xs:
    case []: d
    case +x <> +rest:
      +compact = P.Draft.compact(d)
      +skip = compact && started && U32.is_eq(x, prev)
      +run = Bool.pick(U32, compact, U32.add(1, count_eq(rest, x)), 1)
      psc.rounds(rest, psc.round.if(skip, d, place, saved, x, run), place, saved, True{}, x)

def psc.y(wy: Bool, +d: P.Draft, +place: String, +saved: U32, +degree_Y: U32, +values: U32) -> P.Draft:
  match wy:
    case False{}: d
    case True{}:
      +s = P.Draft.set(d)
      +d1 = plan_scalars(d, "round polynomial in Y", place, big(U32.sub(U32.add(degree_Y, 1), saved)))
      +r = P.PlanRound.with_draw_nonzero(draws([1]), [1])
      +d2 = lay(d1, P.R_PSC_Y(), place, C.KindAlgebraic{}, C.ErrField{}, C.field_error_nonzero(s, big(degree_Y)), P.PricedItself{}, r)
      plan_none(plan_scalars(d2, "values at the last point", place, big(values)), P.R_PSC_VALUES(), place)

# plan_psc
def plan_psc(+d: P.Draft, +place: String, +x: PscSize) -> P.Draft:
  PscSize{+degree, +degree_Y, +values, +with_Y} = x
  +s = P.Draft.set(d)
  +saved = Bool.pick(U32, set_saved(s), 1, 0)
  +d1 = plan_scalars(d, "hiding sum", place, [1])
  +d2 = lay(d1, P.R_PSC_EPSILON(), place, C.KindEpsilon{}, C.ErrField{}, C.field_error(s, [1]), P.PricedSetting{}, draws([1]))
  psc.y(with_Y, psc.rounds(degree, d2, place, saved, False{}, 0), place, saved, degree_Y, values)

# plan_zero
def plan_zero(+d: P.Draft, +place: String, +variables: U32) -> P.Draft:
  lay(d, P.R_ZERO(), place, C.KindAlgebraic{}, C.ErrField{}, C.field_error(P.Draft.set(d), big(variables)), P.PricedItself{}, draws(big(variables)))

# plan_line
def plan_line(+d: P.Draft, +place: String) -> P.Draft:
  lay(d, P.R_LINE(), place, C.KindAlgebraic{}, C.ErrField{}, C.field_error(P.Draft.set(d), [1]), P.PricedSetting{}, draws([1]))

# plan_shift
def plan_shift(+d: P.Draft, +place: String, +union_entries: N.Big) -> P.Draft:
  lay(d, P.R_LKP_SHIFT(), place, C.KindAlgebraic{}, C.ErrField{}, C.field_error(P.Draft.set(d), union_entries), P.PricedCallers{}, draws([1]))

# plan_join
def plan_join(+d: P.Draft, +place: String, +variables: U32) -> P.Draft:
  lay(d, P.R_JOIN(), place, C.KindAlgebraic{}, C.ErrField{}, C.field_error(P.Draft.set(d), big(variables)), P.PricedItself{}, draws(big(variables)))

# plan_lkp
def plan_lkp(+d: P.Draft, +place: String, +keys_log: U32) -> P.Draft:
  +e = N.Bound.ratio(N.Big.sub(N.Big.two_to(keys_log), [1]), C.Setting.card_E(P.Draft.set(d)))
  lay(d, P.R_LKP(), place, C.KindAlgebraic{}, C.ErrField{}, e, P.PricedCallers{}, draws([1]))

def threes(k: Nat, +x: U32) -> List<&2, U32>:
  List.replicate(U32, k, x)

# plan_product_tree
def plan_product_tree.go(k: Nat, +d: P.Draft, +place: String, +l: U32, +more: U32) -> P.Draft:
  match k:
    case 0n: d
    case 1n+j:
      plan_product_tree.go(j, plan_line(plan_psc(d, place, PscSize{threes(U32.to_nat(U32.add(l, more)), 3), 2, 2, True{}}), place), place, U32.add(l, 1), more)

def plan_product_tree(+d: P.Draft, +place: String, +levels: U32, +more: U32) -> P.Draft:
  plan_product_tree.go(U32.to_nat(levels), d, place, 0, more)

# plan_batt
def plan_batt(+d: P.Draft, +place: String, +rows: N.Big, +k_col: U32) -> P.Draft:
  plan_psc(plan_bat_sigma(d, place, rows), place, PscSize{threes(U32.to_nat(k_col), 3), 2, 2, False{}})

# LookupSize
type LookupSize is Data:
  LookupSize{v: U32, d: U32, mu: U32, shifted: Bool, live: U32, parts: List<&2, U32>}

def keys_of(xs: List<&2, U32>, +acc: N.Big) -> N.Big:
  match xs:
    case []: acc
    case v <> rest: keys_of(rest, N.Big.add(acc, N.Big.two_to(v)))

def lookup.ties(k: Nat, +d: P.Draft, +place: String) -> P.Draft:
  match k:
    case 0n: d
    case 1n+j: lookup.ties(j, plan_psc(d, place, PscSize{[], 3, 2, True{}}), place)

def lookup.parts(xs: List<&2, U32>, +d: P.Draft, +place: String) -> P.Draft:
  match xs:
    case []: d
    case _ <> rest:
      match rest:
        case []: d
        case _: lookup.parts(rest, plan_psc(d, place, PscSize.none()), place)

def lookup.keys(xs: List<&2, U32>, +d: P.Draft, +place: String) -> P.Draft:
  match xs:
    case []: d
    case v <> rest: lookup.keys(rest, plan_product_tree(d, place, v, 0), place)

def lookup.body(+d: P.Draft, +place: String, +dd: U32, +mu: U32, +shifted: Bool, +w: U32, +parts: List<&2, U32>, +keys: N.Big) -> P.Draft:
  +s = P.Draft.set(d)
  +d1 = Bool.pick(P.Draft, shifted, plan_shift(d, place, N.Big.two_to(dd)), d)
  +d2 = lay(d1, P.R_LKP(), place, C.KindAlgebraic{}, C.ErrField{}, N.Bound.ratio(N.Big.sub(keys, [1]), C.Setting.card_E(s)), P.PricedCallers{}, draws([1]))
  +tie = place ++ ", tie"
  +d3 = plan_psc(d2, tie, PscSize{[], 3, 3, True{}})
  +rest = U32.sub(w, 2)
  +d4 = Bool.pick(P.Draft, P.Draft.compact(d3) && U32.is_gt(rest, 1),
    P.Draft.pop_repeat(plan_psc(P.Draft.push_repeat(d3, big(rest)), tie, PscSize{[], 3, 2, True{}})),
    lookup.ties(Bool.pick(Nat, P.Draft.compact(d3), Bool.pick(Nat, U32.is_zero(rest), 0n, 1n), U32.to_nat(rest)), d3, tie))
  +d5 = lookup.parts(parts, d4, place ++ ", parts")
  +d6 = lookup.keys(parts, plan_join(d5, place, mu), place ++ ", keys")
  +d7 = plan_product_tree(d6, place ++ ", table", dd, mu)
  +d8 = plan_zero(plan_psc(d7, place ++ ", leaves", PscSize{List.append(&2, U32, threes(U32.to_nat(dd), 3), threes(U32.to_nat(mu), 2)), 2, 2, False{}}), place ++ ", bits", U32.add(mu, dd))
  plan_psc(d8, place ++ ", bits", PscSize{threes(U32.to_nat(U32.add(mu, dd)), 3), 2, 1, True{}})

def lookup.if(bad: Bool, +d: P.Draft, +place: String, +dd: U32, +mu: U32, +shifted: Bool, +w: U32, +parts: List<&2, U32>, +keys: N.Big) -> P.Draft:
  match bad:
    case True{}: P.Draft.refuse(d, place ++ ": the look-up's sizes are not admitted")
    case False{}: lookup.body(d, place, dd, mu, shifted, w, parts, keys)

# plan_lookup
def plan_lookup(+d: P.Draft, +place: String, +x: LookupSize) -> P.Draft:
  LookupSize{+v, +dd, +mu, +shifted, +live, +parts0} = x
  +slots = U32.shln(1, U32.to_nat(Bool.pick(U32, U32.is_lt(mu, 6), mu, 6)))
  +w = Bool.pick(U32, U32.is_zero(live), slots, live)
  +parts = Bool.pick(List<&2, U32>, List.is_empty(&2, U32, parts0), [v], parts0)
  +keys = keys_of(parts, [])
  +bad = U32.is_lt(mu, 1) || U32.is_gt(mu, 6) || U32.is_lt(w, 2) || U32.is_gt(w, slots) ||
    Bool.not(C.big_lt(keys, N.Big.two_to(w))) ||
    Bool.not(C.big_lt(N.Big.mul(N.Big.two_to(dd), N.Big.sub(N.Big.two_to(w), [1])), set_p(P.Draft.set(d))))
  lookup.if(bad, d, place, dd, mu, shifted, w, parts, keys)

# rng_combinations
def rng_combinations(+s: C.Setting, +scope: C.Scope) -> U32:
  +w = C.Setting.work_of(s, C.ErrSmall{}, scope)
  +t = set_target(s)
  U32.add(Bool.pick(U32, U32.is_gt(t, w), U32.sub(t, w), 0), Bool.pick(U32, is_request(scope), C.ceil_log2(set_instances(s)), 0))

# plan_rng
def plan_rng(+d: P.Draft, +place: String, +columns: N.Big) -> P.Draft:
  +n = rng_combinations(P.Draft.set(d), P.Draft.scope(d))
  +nb = big(n)
  +over = U32.is_ne(n, 0) && C.big_lt(P.quot(N.Big.sub(P.max64(), [31]), nb), columns)
  +r = P.PlanRound.with_combinations(P.PlanRound.with_draw_trits(P.PlanRound.none(), N.Big.mul(columns, nb)), nb)
  Bool.pick(P.Draft, over, P.Draft.refuse(d, place ++ ": so many columns that the number of drawn entries does not fit 64 bits"),
    lay(d, P.R_RNG(), place, C.KindBits{}, C.ErrSmall{}, N.Bound.of_real(two_to(U32.sub(0, n))), P.PricedAsSaid{}, r))

# --- FOLD, LOC, CS and BASE; IOPP

def fold.rounds(k: Nat, more: Bool, +d: P.Draft, +place: String, +g: GroupSize, +a: Analysis, +j: U32) -> P.Draft:
  match k more:
    case 0n _: d
    case _ False{}: d
    case 1n+i True{}:
          +s = P.Draft.set(d)
          +masked = has_mask(g) && U32.is_le(j, g_h(g))
          +run = Bool.pick(U32, P.Draft.compact(d) && Bool.not(masked), U32.add(U32.sub(g_k(g), j), 1), 1)
          +many = U32.is_gt(run, 1)
          +d1 = Bool.pick(P.Draft, many, P.Draft.push_repeat(d, big(run)), d)
          +d2 = plan_scalars(d1, "round polynomial", place, Bool.pick(N.Big, set_saved(s), [2], [3]))
          +rests = Bool.pick(C.Source, masked, weakest_source(a), px_source(a_at(a)))
          +r = P.PlanRound.with_group(P.PlanRound.with_rests(draws([1]), rests), priced(g))
          +d3 = lay(d2, P.R_FOLD_ROUND(), place, C.KindAlgebraic{}, C.ErrCloseness{}, fold_round_error(s, g, a, j), P.PricedAsSaid{}, r)
          +j2 = U32.add(j, run)
          fold.rounds(i, U32.is_le(j2, g_k(g)), Bool.pick(P.Draft, many, P.Draft.pop_repeat(d3), d3), place, g, a, j2)

# plan_fold_rounds
def plan_fold_rounds(+d: P.Draft, +place: String, +g: GroupSize) -> P.Draft:
  +a = analysis(P.Draft.set(d), g)
  fold.rounds(U32.to_nat(g_k(g)), U32.is_le(1, g_k(g)), refuse_bad(d, place, a), place, g, a, 1)

# plan_fold
def plan_fold(+d: P.Draft, +place: String, +g: GroupSize, +nroots: U32) -> P.Draft:
  +s = P.Draft.set(d)
  +a = analysis(s, g)
  +d1 = plan_scalars(roots(refuse_bad(d, place, a), place, nroots), "hiding sum", place, [1])
  +r = P.PlanRound.with_group(draws([1]), priced(g))
  +d2 = lay(d1, P.R_FOLD_EPSILON(), place, C.KindEpsilon{}, C.ErrField{}, N.Bound.mul(bound(a_list(a)), C.field_error(s, [1])), P.PricedAsSaid{}, r)
  plan_fold_rounds(d2, place, g)

def no_positions(+d: P.Draft, +place: String, +t: N.Big) -> P.Draft:
  Bool.pick(P.Draft, C.big_zero(t), P.Draft.refuse(d, place ++ ": no number of positions reaches the target"), d)

# Bound::pow(agree, t); shortcut: t is taken below 2^32, as Bound::pow's U32 exponent is; positions() returns 2^32 only when no t reaches the target.
def pow_t(+a: N.Bound, +t: N.Big) -> N.Bound:
  N.Bound.pow(a, N.Big.head(t))

def positions_round(+g: GroupSize, +t: N.Big, +pg: P.PricedGroup) -> P.PlanRound:
  P.PlanRound.with_group(P.PlanRound.with_log_n(P.PlanRound.with_draw_positions(P.PlanRound.none(), t), cs_log_n(g_main(g))), pg)

# plan_loc: x is t.
def plan_loc(+d: P.Draft, +place: String, +g: GroupSize, +trees: List<&2, TreeSize>) -> Laid:
  +a = analysis(P.Draft.set(d), g)
  +d1 = refuse_bad(d, place, a)
  +agree = px_agree(a_at(a))
  +t = plan_positions(d1, agree, exact(0))
  +d2 = lay(no_positions(d1, place, t), P.R_LOC(), place, C.KindPositions{}, C.ErrQuery{}, pow_t(agree, t), P.PricedAsSaid{}, positions_round(g, t, priced_codes(g)))
  Laid{plan_open_all(trees, d2, place, t), t, []}

def cs.rows(+s: C.Setting, +old_rows: N.Big, +symbols: U32, +t: N.Big) -> N.Big:
  P.add64(P.add64(old_rows, big(C.Setting.samples(s))), P.mul64(big(symbols), t))

def cs.extra(+s: C.Setting, +list: N.Big, +old_rows: N.Big, +symbols: U32, +t: N.Big) -> N.Bound:
  N.Bound.mul(bound(list), C.powers_error(s, cs.rows(s, old_rows, symbols, t)))

def cs.next(+d: P.Draft, +agree: N.Bound, +list: N.Big, +old_rows: N.Big, +symbols: U32, +t: N.Big) -> N.Big:
  plan_positions(d, agree, cs.extra(P.Draft.set(d), list, old_rows, symbols, t))

# The iteration on t: `next` is the step from t.
def cs.solve(k: Nat, done: Bool, +d: P.Draft, +agree: N.Bound, +list: N.Big, +old_rows: N.Big, +symbols: U32, +next: N.Big) -> N.Big:
  match k done:
    case 0n _: next
    case _ True{}: next
    case 1n+j False{}:
      +n2 = cs.next(d, agree, list, old_rows, symbols, next)
      cs.solve(j, C.big_eq(n2, next) || C.big_zero(n2), d, agree, list, old_rows, symbols, n2)

# plan_cs: x is t.
def plan_cs(+d: P.Draft, +place: String, +from: GroupSize, +to: GroupSize, +cube_bits: U32, +old_rows: N.Big, +symbols: U32, +trees: List<&2, TreeSize>, +nroots: U32) -> Laid:
  +s = P.Draft.set(d)
  +a = analysis(s, from)
  +next_stage = analysis(s, to)
  +d1 = refuse_bad(refuse_bad(d, place, a), place ++ ": the stage that follows", next_stage)
  +d2 = plan_send(d1, place, [SampleSize{cube_bits, [to]}], nroots, False{})
  +agree = px_agree(a_at(a))
  +list = a_list(next_stage)
  +n0 = cs.next(d2, agree, list, old_rows, symbols, [])
  +t = cs.solve(200n, C.big_zero(n0), d2, agree, list, old_rows, symbols, n0)
  +d3 = no_positions(d2, place, t)
  +rows = cs.rows(s, old_rows, symbols, t)
  +r = P.PlanRound.with_rows(P.PlanRound.with_draw_E(positions_round(from, t, priced_codes(from)), [1]), rows)
  +e = N.Bound.add(pow_t(agree, t), cs.extra(s, list, old_rows, symbols, t))
  +d4 = lay(d3, P.R_CS(), place, C.KindPositions{}, C.ErrQuery{}, e, P.PricedCallers{}, r)
  Laid{plan_open_all(trees, d4, place, t), t, []}

# plan_base: x is t.
def plan_base(+d: P.Draft, +place: String, +g: GroupSize, +trees: List<&2, TreeSize>, +nroots: U32) -> Laid:
  +s = P.Draft.set(d)
  +a = analysis(s, g)
  +d1 = plan_scalars(roots(refuse_bad(d, place, a), place, nroots), "masked target", place, [1])
  +r = P.PlanRound.with_group(P.PlanRound.with_rests(draws([1]), weakest_source(a)), priced(g))
  +d2 = lay(d1, P.R_BASE_LAMBDA(), place, C.KindAlgebraic{}, C.ErrCloseness{}, base_error(s, g, a), P.PricedAsSaid{}, r)
  +mask_coords = Bool.pick(N.Big, has_mask(g), C.CodeSize.coordinates(g_mask(g)), [])
  +d3 = plan_scalars(d2, "masked message and randomness", place, P.add64(P.mul64(C.CodeSize.coordinates(g_main(g)), g_slots(g)), mask_coords))
  +agree = px_agree(a_at(a))
  +t = plan_positions(d3, agree, exact(0))
  +d4 = lay(no_positions(d3, place, t), P.R_BASE(), place, C.KindPositions{}, C.ErrQuery{}, pow_t(agree, t), P.PricedAsSaid{}, positions_round(g, t, priced_codes(g)))
  Laid{plan_open_all(trees, d4, place, t), t, []}

# StageChoice
type StageChoice is Data:
  StageChoice{k: U32, h: U32, log_n: U32, mask_log_n: U32}

# Stage
type Stage is Data:
  Stage{g: GroupSize, t: N.Big, r_ood: N.Big}

def st_g(x: Stage) -> GroupSize:
  Stage{g, _, _} = x
  g

def st_t(x: Stage) -> N.Big:
  Stage{_, t, _} = x
  t

# pow2_at_least
def pow2_at_least(+x: N.Big) -> N.Big:
  N.Big.two_to(C.ceil_log2(x))

# stage_cube_bits
def stage_cube_bits(+g: GroupSize) -> U32:
  +a = U32.add(g_k(g), C.ceil_log2(cs_ell(g_main(g))))
  +b = U32.add(g_h(g), C.ceil_log2(cs_ell(g_mask(g))))
  Bool.pick(U32, has_mask(g), U32.add(u32_max(a, b), 1), a)

# The state of solve_stages: the Draft, the stages so far (newest first), and whether it stopped.
type Solving is Data:
  Solving{d: P.Draft, st: List<&2, Stage>, stop: Bool}

def turn.state(+s: C.Setting, +g: GroupSize, +t: N.Big) -> GroupSize:
  +r = C.tail_for(s, t)
  g_with_codes(g, cs_with_r(g_main(g), r), cs_with_r(g_mask(g), r))

# One turn of the iteration on t, from n.g; returns (Draft, n.g, t) as a Stage with the Draft beside.
type Turn is Data:
  Turn{d: P.Draft, g: GroupSize, t: N.Big}

def turn.fits(+s: C.Setting, +g: GroupSize) -> Bool:
  +main = g_main(g)
  +mask = g_mask(g)
  Bool.not(C.big_lt(C.CodeSize.n(main), C.CodeSize.dim(s, main)) || C.big_lt(C.CodeSize.n(mask), C.CodeSize.dim(s, mask)))

def turns.stop(+d: P.Draft, +name: String, +g2: GroupSize, +t: N.Big, +serves: Bool, +fault: String) -> Turn:
  +why = Bool.pick(String, String.is_empty(fault), "no distance under its rule holds the stage's rounds at the target", fault)
  Turn{Bool.pick(P.Draft, serves, d, P.Draft.refuse(d, name ++ ": " ++ why)), g2, t}

# The turns of solve_stages' iteration. `go`: the turn before asks for another (t grew); `fits`:
# g at t has room for message and randomness; `stop`: the result if the turn before was the last.
def turns(k: Nat, go: Bool, fits: Bool, +d: P.Draft, +name: String, +g: GroupSize, +t: N.Big, +old_r: N.Big, +stop: Turn) -> Turn:
  match k go fits:
    case _ False{} _:
      stop
    case 0n True{} _:
      Turn{P.Draft.refuse(d, name ++ ": positions and random coordinates do not settle"), g, t}
    case _ True{} False{}:
      Turn{P.Draft.refuse(d, name ++ ": message and randomness do not fit the code's length"), turn.state(P.Draft.set(d), g, t), t}
    case 1n+j True{} True{}:
      +s = P.Draft.set(d)
      +scope = P.Draft.scope(d)
      +g1 = turn.state(s, g, t)
      +load = mk_load(stage_cube_bits(g1), [1], P.add64([4], P.mul64([3], C.big_max(old_r, [1024]))))
      +margin = N.Bound.of_real(two_to(U32.sub(U32.sub(0, set_target(s)), 30)))
      +g2 = size_group(s, scope, g1, load)
      +serves = group_holds(s, scope, g2, load)
      +a = analysis(s, g2)
      +fault = a_fault(a)
      +t2 = Bool.pick(N.Big, serves, plan_positions(d, px_agree(a_at(a)), margin),
        Bool.pick(N.Big, String.is_empty(fault), [], positions_from_below(s, scope, g1, load, margin)))
      turns(j, C.big_lt(t, t2), turn.fits(s, turn.state(s, g2, t2)), d, name, g2, t2, old_r, turns.stop(d, name, g2, t, serves, fault))

def sol_d(x: Solving) -> P.Draft:
  Solving{d, _, _} = x
  d

def sol_st(x: Solving) -> List<&2, Stage>:
  Solving{_, st, _} = x
  st

def sol_stop(x: Solving) -> Bool:
  Solving{_, _, b} = x
  b

def first_stage(xs: List<&2, Stage>, +x: Stage) -> Stage:
  match xs:
    case []: x
    case y <> _: y

def stage.of(x: Turn, +r_ood: N.Big) -> Solving:
  Turn{d, g, t} = x
  Solving{d, [Stage{g, t, r_ood}], False{}}

def stage.if(wrong: Bool, +d: P.Draft, +s: C.Setting, +name: String, +o: GroupSize, +k: U32, +h: U32, +log_n: U32, +mask_log_n: U32) -> Solving:
  match wrong:
    case True{}:
      Solving{P.Draft.refuse(d, name ++ ": a middle stage has 1 <= k and h <= k, the last stage k = h = 0"), [], True{}}
    case False{}:
      +folded = P.mul64(cs_ell(g_main(o)), g_slots(o))
      +d1 = Bool.pick(P.Draft, C.big_zero(big_mod(folded, N.Big.two_to(k))), d, P.Draft.refuse(d, name ++ ": the folded row cannot be cut into 2^k rows"))
      +ell = N.Big.shr(folded, k)
      +om = g_mask(o)
      +carried = P.add64(P.add64(P.mul64([2], cs_ell(om)), P.mul64(cs_r(g_main(o)), g_slots(o))), P.mul64([2], cs_r(om)))
      +own_fold = Bool.pick(N.Big, U32.is_zero(k), [1], big(U32.sub(U32.add(U32.mul(2, k), 1), h)))
      +need = N.Big.shr(P.add64(P.add64(carried, big(C.Setting.samples(s))), N.Big.sub(N.Big.two_to(h), [1])), h)
      +mask_ell = C.big_max(pow2_at_least(need), pow2_at_least(own_fold))
      +r_ood = N.Big.sub(N.Big.shl(mask_ell, h), carried)
      +g = GroupSize.make(name, C.CodeSize{name, log_n, ell, [], True{}}, C.CodeSize{name ++ " mask", mask_log_n, mask_ell, [], True{}}, k, h)
      +fits = turn.fits(s, turn.state(s, g, []))
      stage.of(turns(32n, True{}, fits, d1, name, g, [], cs_r(g_main(o)), Turn{d1, g, []}), r_ood)

def stage.next(+d: P.Draft, +first: GroupSize, +o: GroupSize, +c: StageChoice, +i: U32, +last: Bool) -> Solving:
  StageChoice{+k, +h, +log_n, +mask_log_n} = c
  +name = g_name(first) ++ ", stage " ++ U32.show(U32.add(i, 2))
  +wrong = U32.is_gt(h, k) || U32.is_gt(k, 32) || Bool.pick(Bool, last, U32.is_ne(k, 0), U32.is_zero(k))
  stage.if(wrong, d, P.Draft.set(d), name, o, k, h, log_n, mask_log_n)

def stages.go(cs: List<&2, StageChoice>, stop: Bool, +d: P.Draft, +first: GroupSize, +o: GroupSize, +i: U32, +acc: List<&2, Stage>) -> Solving:
  match cs stop:
    case _ True{}: Solving{d, acc, True{}}
    case [] False{}: Solving{d, acc, False{}}
    case +c <> +rest False{}:
      +x = stage.next(d, first, o, c, i, List.is_empty(&2, StageChoice, rest))
      +stopped = sol_stop(x)
      +n = first_stage(sol_st(x), Stage{o, [], []})
      stages.go(rest, stopped, sol_d(x), first, st_g(n), U32.add(i, 1), Bool.pick(List<&2, Stage>, stopped, acc, n <> acc))

# solve_stages: the Draft (refusals only) and the stages, in order.
def solve_stages(+d: P.Draft, +first: GroupSize, +first_t: N.Big, +choice: List<&2, StageChoice>) -> Solving:
  +bad = List.is_empty(&2, StageChoice, choice) || U32.is_zero(g_k(first))
  +d1 = Bool.pick(P.Draft, bad, P.Draft.refuse(d, g_name(first) ++ ": a proximity test folds at its first stage and has a last stage"), d)
  +x = stages.go(choice, False{}, d1, first, first, 0, [Stage{first, first_t, []}])
  Solving{sol_d(x), List.reverse(&2, Stage, sol_st(x)), False{}}

# Tail-recursive: a first chain has tens of thousands of rounds.
def rounds_length(xs: List<&2, P.PlanRound>, +n: U32) -> U32:
  match xs:
    case []: n
    case _ <> rest: rounds_length(rest, U32.add(n, 1))

# A fresh number for a tree marked OneList (see the shortcut above).
def fresh_number(+d: P.Draft, +tag: U32) -> N.Big:
  N.Big.add(N.Big.two_to(48), N.Big.add(N.Big.mul(big(rounds_length(P.Draft.rounds(d), 0)), [4]), big(tag)))

def within(+d: P.Draft, +place: String, +t: N.Big, +x: Stage) -> P.Draft:
  Bool.pick(P.Draft, C.big_lt(st_t(x), t), P.Draft.refuse(d, place ++ ": a list is longer than the stage's random coordinates were sized for"), d)

def iopp.stages(sts: List<&2, Stage>, +d: P.Draft, +place: String, +trees: List<&2, TreeSize>, +first_mask_roots: U32, +ride: Bool, +i: U32) -> Laid & List<&2, TreeSize>:
  match sts:
    case []: (Laid{d, [], []}, trees)
    case +x <> +rest:
      match rest:
        case []: (Laid{d, [], []}, trees)
        case +y <> +more:
          +s = P.Draft.set(d)
          +e = big(set_e_bytes(s))
          +g = st_g(x)
          +n = st_g(y)
          +w = place ++ ", stage " ++ U32.show(U32.add(i, 1))
          +first = U32.is_zero(i)
          +d1 = plan_fold(d, w, g, Bool.pick(U32, first, first_mask_roots, Bool.pick(U32, ride, 0, 1)))
          +fresh = has_mask(g) && Bool.pick(Bool, first, U32.is_ne(first_mask_roots, 0), Bool.not(ride))
          +m = mk_tree("fresh mask", cs_log_n(g_mask(g)), N.Big.shl(e, g_h(g)), True{}, fresh_number(d1, 1))
          +trees1 = Bool.pick(List<&2, TreeSize>, fresh, List.append(&2, TreeSize, trees, [m]), trees)
          +symbols = U32.add(N.Big.head(g_slots(g)), Bool.pick(U32, has_mask(g), 2, 0))
          +cs = plan_cs(d1, w, g, n, stage_cube_bits(n), [1], symbols, trees1, 1)
          +d2 = within(Laid.d(cs), place, Laid.x(cs), x)
          +leaf0 = N.Big.add(N.Big.shl(e, g_k(n)), N.Big.mul(N.Big.shl(e, g_h(n)), Bool.pick(N.Big, ride, [2], [1])))
          +leaf = Bool.pick(N.Big, ride && List.is_empty(&2, Stage, more), N.Big.add(leaf0, e), leaf0)
          +sw = mk_tree("switch oracle", cs_log_n(g_main(n)), leaf, ride, Bool.pick(N.Big, ride, fresh_number(d2, 2), []))
          iopp.stages(rest, d2, place, [sw], first_mask_roots, ride, U32.add(i, 1))

def iopp.close(+l: Laid, +trees: List<&2, TreeSize>, +place: String, +b: Stage, +ride: Bool) -> P.Draft:
  +d = Laid.d(l)
  +e = big(set_e_bytes(P.Draft.set(d)))
  +bg = st_g(b)
  +m = mk_tree("masking codeword", cs_log_n(g_main(bg)), N.Big.mul([2], e), True{}, fresh_number(d, 3))
  +trees1 = Bool.pick(List<&2, TreeSize>, ride, trees, List.append(&2, TreeSize, trees, [m]))
  +base = plan_base(d, place ++ ", last stage", bg, trees1, Bool.pick(U32, ride, 0, 1))
  within(Laid.d(base), place, Laid.x(base), b)

def iopp.end(pair: Laid & List<&2, TreeSize>, +place: String, +b: Stage, +ride: Bool) -> P.Draft:
  (l, trees) = pair
  iopp.close(l, trees, place, b, ride)

def last_stage(xs: List<&2, Stage>, +x: Stage) -> Stage:
  match xs:
    case []: x
    case y <> rest: last_stage(rest, y)

def iopp.if(few: Bool, +d: P.Draft, +place: String, +st: List<&2, Stage>, +first_trees: List<&2, TreeSize>, +rows: N.Big, +first_mask_roots: U32, +ride: Bool) -> P.Draft:
  match few:
    case True{}: P.Draft.refuse(d, place ++ ": a proximity test has at least two stages")
    case False{}:
      +s0 = first_stage(st, Stage{GroupSize.make("", cs_none(), cs_none(), 0, 0), [], []})
      +d1 = plan_bat(d, place, [st_g(s0)], rows)
      iopp.end(iopp.stages(st, d1, place, first_trees, first_mask_roots, ride, 0), place, last_stage(st, s0), ride)

# plan_iopp
def plan_iopp(+d: P.Draft, +place: String, +st: List<&2, Stage>, +first_trees: List<&2, TreeSize>, +rows: N.Big, +first_mask_roots: U32, +ride: Bool) -> P.Draft:
  iopp.if(Nat.is_lt(List.length(&2, Stage, st), 2n), d, place, st, first_trees, rows, first_mask_roots, ride)

# --- The committed table: RECORD, LIN, LINK

# TableAnalysis
type TableAnalysis is Data:
  TableAnalysis{once: C.Proximity, later: C.Proximity}

def ta_once(a: TableAnalysis) -> C.Proximity:
  TableAnalysis{x, _} = a
  x

def ta_later(a: TableAnalysis) -> C.Proximity:
  TableAnalysis{_, x} = a
  x

# analysis(Setting, TableSize)
def table_analysis.if(radii: Bool, +s: C.Setting, +code: C.CodeSize, +radius: N.Big, +later_radius: N.Big, +m_once: N.Big, +m_later: N.Big) -> TableAnalysis:
  match radii:
    case False{}:
      TableAnalysis{C.johnson_at(s, code, m_once), C.johnson_at(s, code, m_later)}
    case True{}:
      +n = C.CodeSize.n(code)
      TableAnalysis{C.at_distance_of(s, code, N.Bound.sub(exact(1), N.Bound.ratio(radius, n))),
        C.at_distance_of(s, code, N.Bound.sub(exact(1), N.Bound.ratio(later_radius, n)))}

def table_analysis.of(+s: C.Setting, +code: C.CodeSize, dist: P.TableDistances) -> TableAnalysis:
  P.TableDistances{+radius, +later_radius, +m_once, +m_later} = dist
  table_analysis.if(C.big_zero(m_once), s, code, radius, later_radius, m_once, m_later)

def table_analysis(+s: C.Setting, +T: TableSize) -> TableAnalysis:
  table_analysis.of(s, t_code(T), t_distances(T))

# priced(TableSize, TableTest)
def priced_table(+T: TableSize, +test: P.TableTest) -> P.PricedTable:
  P.PricedTable{priced_code(t_code(T)), t_v(T), t_answers(T), t_distances(T), True{}, test}

# table_admitted
def table_admitted(+T: TableSize, +a: TableAnalysis) -> Bool:
  +once = ta_once(a)
  +later = ta_later(a)
  +fine = Bool.pick(Bool, px_from_m(once) && px_from_m(later), C.big_le(px_m(later), px_m(once)), N.Bound.surely_le(px_delta(later), px_delta(once)))
  Bool.not(C.Proximity.bad(once) || C.Proximity.bad(later) || U32.is_zero(t_answers(T))) && fine

def table_admitted_of(+s: C.Setting, +T: TableSize) -> Bool:
  table_admitted(T, table_analysis(s, T))

# analysis(Plan &, where, TableSize): the refusal.
def refuse_table(+d: P.Draft, +place: String, +T: TableSize, +a: TableAnalysis) -> P.Draft:
  Bool.pick(P.Draft, table_admitted(T, a), d, P.Draft.refuse(d, place ++ ": the table's distances are not admitted"))

def with_ms(T: TableSize, dist: P.TableDistances, +m_once: N.Big, +m_later: N.Big) -> TableSize:
  TableSize{code, v, answers, _} = T
  P.TableDistances{radius, later_radius, _, _} = dist
  TableSize{code, v, answers, P.TableDistances{radius, later_radius, m_once, m_later}}

# size_recorded_table: the table with its two distances, or none.
def size_recorded_table(+s: C.Setting, +T: TableSize, +requests: N.Big, +point_variables: U32) -> Maybe<&2, TableSize>:
  +m_once = largest_m(TablePred{s, T, C.ScopeOnce{}, [1], True{}, point_variables})
  +m_later = big_min(m_once, largest_m(TablePred{s, T, C.ScopeShared{}, requests, False{}, point_variables}))
  Bool.pick(Maybe<&2, TableSize>, C.big_zero(m_later), None{}, Some{with_ms(T, t_distances(T), m_once, m_later)})

def record.if(none: Bool, +d1: P.Draft, +place: String, +T: TableSize, +A: TableAnalysis) -> P.Draft:
  match none:
    case True{}: d1
    case False{}:
      +s = P.Draft.set(d1)
      +answers = t_answers(T)
      +cube = C.ceil_log2(cs_ell(t_code(T)))
      +ans = big(answers)
      +r0 = P.PlanRound.with_kind(P.PlanRound.with_place(P.PlanRound.with_name(P.PlanRound.none(), P.R_RECORD()), place), C.KindRecord{})
      +r1 = P.PlanRound.with_count(P.PlanRound.with_scope(P.PlanRound.with_why(r0, C.ErrSample{}), P.Draft.scope(d1)), P.Draft.times(d1))
      +r2 = P.PlanRound.with_priced(P.PlanRound.with_error(r1, N.Bound.error(C.sample_error(s, px_list(ta_once(A)), cube, answers))), P.PricedCallers{})
      +r3 = P.PlanRound.with_draw_nonzero(P.PlanRound.with_draw_E(r2, P.mul64(ans, big(U32.add(cube, 1)))), ans)
      +bytes = P.mul64(N.Big.shl(ans, t_v(T)), big(set_e_bytes(s)))
      plan_file_item(P.Draft.enter(d1, r3), "record", place, P.MsgAnswers{}, bytes, [])

# plan_record
def plan_record(+d: P.Draft, +place: String, +T: TableSize) -> P.Draft:
  +s = P.Draft.set(d)
  +A = table_analysis(s, T)
  +d1 = refuse_table(d, place, T, A)
  record.if(U32.is_zero(t_answers(T)), d1, place, T, A)

# plan_seal
def plan_seal(+d: P.Draft, +place: String) -> P.Draft:
  lay(d, P.R_SEAL(), place, C.KindSeal{}, C.ErrZero{}, exact(0), P.PricedNothing{}, P.PlanRound.none())

# LinSize
type LinSize is Data:
  LinSize{w: SampleSize, u: SampleSize, omega: SampleSize, instances: N.Big, k_lo: U32, rows_log: U32,
    beside_w: List<&2, SampleSize>, beside_omega: List<&2, SampleSize>, one_time: Bool, roots_w: U32, roots_u: U32, roots_omega: U32}

# with_riders
def with_riders(+first: SampleSize, +beside: List<&2, SampleSize>) -> List<&2, SampleSize>:
  first <> beside

# plan_lin_first
def plan_lin_first(+d: P.Draft, +place: String, +x: LinSize) -> P.Draft:
  LinSize{+w, _, _, _, _, _, +beside_w, _, _, +roots_w, _, _} = x
  plan_send(d, place ++ ", W", with_riders(w, beside_w), roots_w, True{})

# plan_lin_shared: x is the number of columns.
def plan_lin_shared(+d: P.Draft, +place: String, +T: TableSize, +x: LinSize, +tree: TreeSize) -> Laid:
  LinSize{_, +u, +omega, +instances, +k_lo, +rows_log, _, +beside_omega, +one_time, _, +roots_u, +roots_omega} = x
  +s = P.Draft.set(d)
  +A = table_analysis(s, T)
  +d1 = refuse_table(d, place, T, A)
  +at = Bool.pick(C.Proximity, one_time, ta_once(A), ta_later(A))
  +test = Bool.pick(P.TableTest, one_time, P.TestOnce{}, P.TestLater{})
  +point = N.Bound.add(N.Bound.mul(bound(instances), C.field_error(s, big(U32.add(t_v(T), k_lo)))), table_fold_error(s, T, at))
  +r = P.PlanRound.with_sharing(P.PlanRound.with_table(P.PlanRound.with_rests(draws(big(U32.add(t_v(T), k_lo))), px_source(at)), priced_table(T, test)), instances)
  +d2 = lay(d1, P.R_LIN_POINT(), place, C.KindAlgebraic{}, C.ErrCloseness{}, point, P.PricedCallers{}, r)
  +d3 = plan_send(d2, place ++ ", folded row", [u], roots_u, True{})
  +agree = px_agree(at)
  +nu = plan_positions(d3, agree, exact(0))
  +d4 = Bool.pick(P.Draft, C.big_zero(nu), P.Draft.refuse(d3, place ++ ": no number of columns reaches the target"), d3)
  +r2 = P.PlanRound.with_table(P.PlanRound.with_log_n(P.PlanRound.with_draw_positions(P.PlanRound.none(), nu), cs_log_n(t_code(T))), priced_table(T, test))
  +d5 = lay(d4, P.R_LOC(), place ++ ", columns", C.KindPositions{}, C.ErrQuery{}, pow_t(agree, nu), P.PricedCallers{}, r2)
  +d6 = plan_send(plan_open(d5, place, tree, nu), place ++ ", Omega", with_riders(omega, beside_omega), roots_omega, True{})
  +d7 = lay(d6, P.R_LIN_ZETA(), place, C.KindAlgebraic{}, C.ErrField{}, C.field_error(s, big(rows_log)), P.PricedItself{}, draws(big(rows_log)))
  Laid{d7, nu, []}

# plan_link: x and y are nu_first and nu_further.
def plan_link(+d: P.Draft, +place: String, +T: TableSize, +u: SampleSize, +tree: TreeSize) -> Laid:
  SampleSize{+cube, +groups} = u
  +s = P.Draft.set(d)
  +A = table_analysis(s, T)
  +d1 = refuse_table(d, place, T, A)
  +once = ta_once(A)
  +first = ta_later(A)
  +e = N.Bound.add(N.Bound.add(C.field_error(s, big(t_v(T))), table_fold_error(s, T, once)), table_fold_error(s, T, first))
  +rests = Bool.pick(C.Source, U32.is_gt(source_rank(px_source(first)), source_rank(px_source(once))), px_source(first), px_source(once))
  +r = P.PlanRound.with_table(P.PlanRound.with_rests(draws(big(t_v(T))), rests), priced_table(T, P.TestLink{}))
  +d2 = roots(lay(d1, P.R_LINK_POINT(), place, C.KindAlgebraic{}, C.ErrCloseness{}, e, P.PricedCallers{}, r), place, 1)
  +samples = big(C.Setting.samples(s))
  +rs = P.PlanRound.with_draw_nonzero(P.PlanRound.with_draw_E(P.PlanRound.none(), P.mul64(samples, big(U32.add(cube, 1)))), samples)
  +d3 = list_of.refuse(groups, d2, place)
  +es = N.Bound.mul(exact(2), C.sample_error_of(s, list_of(groups, s, [1]), cube))
  +d4 = plan_none(lay_answers(lay(d3, P.R_SEND_SEED(), place, C.KindSeed{}, C.ErrSample{}, es, P.PricedCallers{}, rs), place, P.mul64([2], samples)), P.R_SEND_ANSWER(), place)
  +a0 = px_agree(first)
  +aj = px_agree(once)
  +nu_first = plan_positions(d4, a0, exact(0))
  +nu_further = plan_positions(d4, aj, exact(0))
  +d5 = Bool.pick(P.Draft, C.big_zero(nu_first) || C.big_zero(nu_further), P.Draft.refuse(d4, place ++ ": no number of columns reaches the target"), d4)
  +e0 = pow_t(a0, nu_first)
  +ej = pow_t(aj, nu_further)
  +r2 = P.PlanRound.with_first_list(P.PlanRound.with_table(P.PlanRound.with_log_n(P.PlanRound.with_draw_positions(P.PlanRound.none(), N.Big.add(nu_first, nu_further)), cs_log_n(t_code(T))), priced_table(T, P.TestLink{})), nu_first)
  +d6 = lay(d5, P.R_LINK(), place, C.KindPositions{}, C.ErrQuery{}, Bool.pick(N.Bound, N.Real.lt(bound_hi(e0), bound_hi(ej)), ej, e0), P.PricedCallers{}, r2)
  +d7 = plan_open(plan_open(d6, place ++ ", first table", tree, nu_first), place ++ ", further table", tree, nu_further)
  +cl = C.ceil_log2(cs_ell(t_code(T)))
  +d8 = lay(d7, P.R_LINK_PHI(), place, C.KindAlgebraic{}, C.ErrField{}, C.field_error(s, big(cl)), P.PricedItself{}, draws(big(cl)))
  Laid{d8, nu_first, nu_further}

# --- derive.h's solve_group, for the known answers of FORMAT 8.5 (the rest of derive.h is not here)

# TestSizes' group and t, and the reason sizing failed ("": it holds).
type Solved is Data:
  Solved{g: GroupSize, t: N.Big, why: String}

def sv_g(x: Solved) -> GroupSize:
  Solved{g, _, _} = x
  g

def sv_t(x: Solved) -> N.Big:
  Solved{_, t, _} = x
  t

def sv_why(x: Solved) -> String:
  Solved{_, _, w} = x
  w

def solve.stop(+name: String, +g2: GroupSize, +t: N.Big, +t2: N.Big, +serves: Bool, +fault: String) -> Solved:
  +why = Bool.pick(String, String.is_empty(fault), "no distance under its rule holds the group's rounds at the target", fault)
  Bool.pick(Solved, Bool.not(serves) && C.big_le(t2, t), Solved{g2, t, name ++ ": " ++ why},
    Bool.pick(Solved, C.big_zero(t2), Solved{g2, t, name ++ ": no number of positions reaches the target"}, Solved{g2, t, ""}))

# solve_group with draws(t) = t: `go`, `fits` and `stop` as in `turns`.
def solve.turns(k: Nat, go: Bool, fits: Bool, +s: C.Setting, +scope: C.Scope, +load: GroupLoad, +shape: GroupSize, +xg: GroupSize, +t: N.Big, +stop: Solved) -> Solved:
  match k go fits:
    case _ False{} _:
      stop
    case 0n True{} _:
      Solved{xg, t, g_name(shape) ++ ": positions and random coordinates do not settle"}
    case _ True{} False{}:
      Solved{xg, t, g_name(shape) ++ ": message and random coordinates exceed the code's length"}
    case 1n+j True{} True{}:
      +g = turn.state(s, shape, t)
      +margin = N.Bound.of_real(two_to(U32.sub(U32.sub(0, set_target(s)), 30)))
      +g2 = size_group(s, scope, g, load)
      +serves = group_holds(s, scope, g2, load)
      +a = analysis(s, g2)
      +fault = a_fault(a)
      +t2 = Bool.pick(N.Big, serves, scope_positions(s, scope, px_agree(a_at(a)), margin),
        Bool.pick(N.Big, String.is_empty(fault), [], positions_from_below(s, scope, g, load, margin)))
      solve.turns(j, C.big_lt(t, t2), turn.fits(s, turn.state(s, shape, t2)), s, scope, load, shape, g2, t2, solve.stop(g_name(shape), g2, t, t2, serves, fault))

# solve_group (derive.h), with the draws of `derive`'s segments: draws(t) = t.
def solve_group(+s: C.Setting, +scope: C.Scope, +load: GroupLoad, +shape: GroupSize) -> Solved:
  solve.turns(32n, True{}, turn.fits(s, turn.state(s, shape, [])), s, scope, load, shape, shape, [], Solved{shape, [], ""})
