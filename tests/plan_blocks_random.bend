import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C
import ../src/plan_plans.bend as P
import ../src/plan_blocks.bend as B

# Differential test of src/plan_blocks.bend against the pinned blocks/numbers/blocks.h: the same
# pseudo-random groups, plans, proximity tests and tables as scripts/plan-blocks-reference.cpp, one
# checksum per kind. The expected lines are that program's output for 12 cases; `make
# plan-blocks-diff` compares more natively, with the frame lines of the bundled configurations and
# their perturbations (a second argument: how many perturbations).

def next(+s: U32) -> U32:
  +a = U32.xor(s, U32.shln(s, 13n))
  +b = U32.xor(a, U32.shrn(a, 17n))
  U32.xor(b, U32.shln(b, 5n))

def draw(k: Nat, +s: U32) -> List<&2, U32>:
  match k:
    case 0n:
      []
    case 1n+j:
      +t = next(s)
      t <> draw(j, t)

def after(k: Nat, +s: U32) -> U32:
  match k:
    case 0n:
      s
    case 1n+j:
      after(j, next(s))

def at(xs: List<&2, U32>, i: Nat) -> U32:
  match xs i:
    case Nil{} _:
      0
    case x <> _ 0n:
      x
    case _ <> rest 1n+j:
      at(rest, j)

def from(xs: List<&2, U32>, i: Nat) -> List<&2, U32>:
  List.drop(&2, U32, xs, i)

def mod(+x: U32, +m: U32) -> U32:
  U32.mod(x, m)

def bits(+x: U32, +k: Nat, +m: U32) -> U32:
  U32.mod(U32.shrn(x, k), m)

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

# --- checksums

def mix(+acc: U32, +x: U32) -> U32:
  U32.add(U32.mul(acc, 31), x)

def limbs(xs: N.Big, +acc: U32) -> U32:
  match xs:
    case []: acc
    case x <> rest: limbs(rest, mix(acc, x))

def num(+acc: U32, +x: N.Big) -> U32:
  mix(limbs(x, acc), U32.from_nat(List.length(&2, U32, x)))

def chars(s: String, +acc: U32) -> U32:
  match s:
    case SNil{}: acc
    case SCon{c, rest}: chars(rest, mix(acc, Char.to_u32(c)))

def str(+acc: U32, +s: String) -> U32:
  mix(chars(s, acc), U32.from_nat(String.length(s)))

def real(+acc: U32, x: N.Real) -> U32:
  N.Real{m, e} = x
  mix(num(acc, m), e)

def bit(b: Bool) -> U32:
  Bool.to_u32(b)

def code(+acc: U32, c: P.PricedCode) -> U32:
  P.PricedCode{l, e, r} = c
  num(num(mix(acc, l), e), r)

def group(+acc: U32, g: P.PricedGroup) -> U32:
  P.PricedGroup{main, mask, k, h, slots, said, rule, m} = g
  num(mix(mix(num(mix(mix(code(code(acc, main), mask), k), h), slots), bit(said)), rule), m)

def table(+acc: U32, t: P.PricedTable) -> U32:
  P.PricedTable{c, v, a, P.TableDistances{d1, d2, d3, d4}, said, test} = t
  mix(mix(num(num(num(num(mix(mix(code(acc, c), v), a), d1), d2), d3), d4), bit(said)), P.TableTest.index(test))

def round_sum(+acc: U32, r: P.PlanRound) -> U32:
  P.PlanRound{name, place, kind, why, scope, error, rests, work, count, part, mbytes, roots, answers, dE, dnz, dpos, log_n, dtrits, rows, first, g, t, comb, sharing, priced} = r
  +a1 = mix(mix(mix(str(str(acc, name), place), C.RoundKind.number(kind)), C.ErrorKind.index(why)), C.Scope.index(scope))
  +a2 = mix(real(a1, error), bit(C.Source.is_third(rests)))
  +a3 = num(mix(num(mix(a2, work), count), part), mbytes)
  +a4 = num(num(num(mix(mix(a3, roots), answers), dE), dnz), dpos)
  +a5 = num(num(num(mix(a4, log_n), dtrits), rows), first)
  mix(num(num(table(group(a5, g), t), comb), sharing), P.Priced.index(priced))

def message_sum(+acc: U32, m: P.PlanMessage) -> U32:
  P.PlanMessage{name, place, kind, bytes, count, part, in_chain, calls} = m
  num(mix(mix(num(num(mix(str(str(acc, name), place), P.MessageKind.index(kind)), bytes), count), part), bit(in_chain)), calls)

def rounds_sum(rs: List<&2, P.PlanRound>, +acc: U32) -> U32:
  match rs:
    case []: acc
    case r <> rest: rounds_sum(rest, round_sum(acc, r))

def messages_sum(ms: List<&2, P.PlanMessage>, +acc: U32) -> U32:
  match ms:
    case []: acc
    case m <> rest: messages_sum(rest, message_sum(acc, m))

def plan_sum(+acc: U32, +d: P.Draft) -> U32:
  +q = P.Draft.finish(d)
  +a1 = str(mix(acc, P.Cause.index(P.Planned.cause(q))), P.Planned.why_not(q))
  +rs = P.Planned.rounds(q)
  +ms = P.Planned.messages(q)
  +a2 = mix(rounds_sum(rs, a1), U32.from_nat(List.length(&2, P.PlanRound, rs)))
  mix(messages_sum(ms, a2), U32.from_nat(List.length(&2, P.PlanMessage, ms)))

def bound(+acc: U32, b: N.Bound) -> U32:
  N.Bound{lo, hi, bad} = b
  mix(real(real(acc, lo), hi), bit(bad))

def proximity(+acc: U32, x: C.Proximity) -> U32:
  C.Proximity{agree, delta, _, m, from_m, src, count, list} = x
  num(mix(mix(num(bound(bound(bound(acc, agree), delta), count), m), bit(from_m)), bit(C.Source.is_third(src))), list)

def analysis_sum(+acc: U32, +a: B.Analysis) -> U32:
  +a1 = proximity(acc, B.a_at(a))
  +a2 = Bool.pick(U32, B.a_with(a), proximity(a1, B.a_mask_at(a)), a1)
  mix(str(num(a2, B.a_list(a)), B.a_fault(a)), bit(B.Analysis.bad(a)))

def stages_sum(xs: List<&2, B.Stage>, +acc: U32, +n: U32) -> U32:
  match xs:
    case []: mix(acc, n)
    case B.Stage{g, t, r} <> rest: stages_sum(rest, num(num(group(acc, B.priced(g)), t), r), U32.add(n, 1))

# --- the generator

def scope_of(+x: U32) -> C.Scope:
  +k = U32.mod(x, 3)
  Bool.pick(C.Scope, U32.is_zero(k), C.ScopeRequest{}, Bool.pick(C.Scope, U32.is_eq(k, 1), C.ScopeShared{}, C.ScopeOnce{}))

def message_kind(k: Nat) -> P.MessageKind:
  match k:
    case 0n: P.MsgScalars{}
    case 1n: P.MsgAnswers{}
    case 2n: P.MsgRoot{}
    case 3n: P.MsgNonce{}
    case 4n: P.MsgColumns{}
    case 5n: P.MsgSalts{}
    case 6n: P.MsgPaths{}
    case _: P.MsgHead{}

def small_work(+x: U32) -> U32:
  Bool.pick(U32, U32.is_zero(mod(x, 3)), bits(x, 8n, 20), 0)

def with_ts(s0: C.Setting, +target: U32, +samples: U32) -> C.Setting:
  C.Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, _, u, _, x, w} = s0
  C.Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, target, u, samples, x, w}

def setting_of(+u: List<&2, U32>) -> C.Setting:
  +base = Bool.pick(C.Setting, U32.is_eq(mod(at(u, 0n), 2), 1), C.setting_goldilocks(), C.setting_m61())
  +s1 = with_ts(base, U32.add(80, mod(at(u, 1n), 60)), U32.add(1, mod(at(u, 2n), 2)))
  +s2 = C.Setting.set_work(C.Setting.set_work(s1, C.ErrQuery{}, C.ScopeRequest{}, small_work(at(u, 3n))), C.ErrCloseness{}, C.ScopeRequest{}, small_work(at(u, 4n)))
  C.Setting.set_work(C.Setting.set_work(s2, C.ErrSmall{}, C.ScopeRequest{}, small_work(at(u, 5n))), C.ErrQuery{}, C.ScopeShared{}, small_work(at(u, 6n)))

def sc(+k: U32, +h: U32, +l: U32, +m: U32) -> B.StageChoice:
  B.StageChoice{k, h, l, m}

def cs(+name: String, +log_n: U32, +ell: N.Big, +r: N.Big, +over: Bool) -> C.CodeSize:
  C.CodeSize{name, log_n, ell, r, over}

def mk_table(+code: C.CodeSize, +v: U32, +answers: U32, +d: P.TableDistances) -> B.TableSize:
  B.TableSize{code, v, answers, d}

def mk_group(+name: String, +main: C.CodeSize, +mask: C.CodeSize, +k: U32, +h: U32, +slots: N.Big) -> B.GroupSize:
  B.GroupSize{name, main, mask, k, h, slots, B.RadiusJohnson{}, []}

def shape_of(+u: List<&2, U32>) -> B.GroupSize:
  +log_n = U32.add(10, mod(at(u, 8n), 9))
  +main = cs("m", log_n, N.Big.two_to(U32.sub(U32.sub(log_n, 2), mod(at(u, 9n), 3))), big(mod(at(u, 10n), 100)), False{})
  +ml = U32.sub(log_n, mod(at(u, 12n), 4))
  +masked = U32.is_eq(mod(at(u, 11n), 2), 1)
  +mask = Bool.pick(C.CodeSize, masked, C.CodeSize{"z", ml, N.Big.two_to(U32.sub(U32.sub(ml, 3), mod(at(u, 13n), 3))), big(mod(at(u, 14n), 100)), True{}}, B.cs_none())
  +k = mod(at(u, 15n), 7)
  +h = Bool.pick(U32, masked, mod(at(u, 16n), U32.add(k, 1)), Bool.pick(U32, U32.is_zero(mod(at(u, 16n), 8)), 1, 0))
  mk_group("g", main, mask, k, h, big(U32.add(1, mod(at(u, 17n), 2))))

def load_of(+u: List<&2, U32>) -> B.GroupLoad:
  Bool.pick(B.GroupLoad, U32.is_eq(mod(at(u, 18n), 2), 1),
    B.mk_load(U32.add(10, mod(at(u, 19n), 30)), big(U32.add(1, mod(at(u, 20n), 8))), N.Big.two_to(mod(at(u, 21n), 24))), B.GroupLoad.none())

def degrees(k: Nat, +v: U32, +j: U32) -> List<&2, U32>:
  match k:
    case 0n: []
    case 1n+i: U32.add(1, mod(U32.shrn(v, U32.to_nat(U32.add(4, U32.mul(2, j)))), 3)) <> degrees(i, v, U32.add(j, 1))

def psc_of(+v: U32) -> B.PscSize:
  B.PscSize{degrees(U32.to_nat(mod(v, 5)), v, 0), U32.add(1, bits(v, 20n, 3)), bits(v, 22n, 4), U32.is_eq(bits(v, 24n, 2), 1)}

def parts_of(+v: U32) -> List<&2, U32>:
  +k = bits(v, 20n, 3)
  Bool.pick(List<&2, U32>, U32.is_zero(k), [], Bool.pick(List<&2, U32>, U32.is_eq(k, 1), [bits(v, 22n, 8)], [bits(v, 22n, 8), bits(v, 25n, 8)]))

def lookup_of(+v: U32) -> B.LookupSize:
  +live = Bool.pick(U32, U32.is_zero(bits(v, 12n, 3)), bits(v, 14n, 70), 0)
  B.LookupSize{mod(v, 12), U32.add(1, bits(v, 4n, 10)), bits(v, 8n, 8), U32.is_eq(bits(v, 11n, 2), 1), live, parts_of(v)}

def one(g: B.GroupSize) -> B.GroupSize:
  B.GroupSize{n, main, mask, _, _, slots, rule, m} = g
  B.GroupSize{n, main, mask, 0, 0, slots, rule, m}

def odd(+x: U32) -> Bool:
  U32.is_eq(mod(x, 2), 1)

def op.of(k: Nat, +v: U32, +d: P.Draft, +g: B.GroupSize, +gat: B.GroupSize, +tree: B.TreeSize) -> P.Draft:
  match k:
    case 0n: B.plan_send(d, "send", [B.SampleSize{U32.add(8, mod(v, 24)), [g]}], mod(v, 3), odd(U32.shrn(v, 8n)))
    case 1n: B.plan_bat(d, "bat", [g], big(U32.add(1, mod(v, 1000))))
    case 2n: B.plan_bat_sigma(d, "sigma", big(U32.add(1, mod(v, 1000))))
    case 3n: B.plan_split(d, "split")
    case 4n: B.plan_psc(d, "psc", psc_of(v))
    case 5n: B.plan_zero(d, "zero", mod(v, 30))
    case 6n: B.plan_line(d, "line")
    case 7n: B.plan_lookup(d, "lkp", lookup_of(v))
    case 8n: B.plan_rng(d, "rng", Bool.pick(N.Big, U32.is_zero(mod(v, 3)), N.Big.shl(big(v), 31), big(mod(v, 5000))))
    case 9n: B.plan_fold(d, "fold", g, mod(v, 2))
    case 10n: B.Laid.d(B.plan_loc(d, "loc", g, [tree]))
    case 11n: B.Laid.d(B.plan_cs(d, "cs", g, g, U32.add(8, mod(v, 20)), big(mod(v, 5)), U32.add(1, bits(v, 8n, 4)), [tree], mod(v, 2)))
    case 12n: B.Laid.d(B.plan_base(d, "base", one(g), [tree], mod(v, 2)))
    case 13n: B.plan_fold(d, "fold at", gat, 1)
    case 14n: B.Laid.d(B.plan_loc(d, "loc at", gat, []))
    case 15n: B.plan_product_tree(d, "tree", mod(v, 4), bits(v, 4n, 3))
    case 16n: B.plan_batt(d, "batt", big(U32.add(1, mod(v, 100))), bits(v, 8n, 4))
    case 17n: B.plan_seal(d, "seal")
    case 18n: B.plan_shift(d, "shift", big(U32.add(1, mod(v, 4096))))
    case 19n: B.plan_join(d, "join", mod(v, 10))
    case 20n: B.plan_lkp(d, "lkp1", mod(v, 20))
    case 21n: B.plan_chain_start(d, "start", odd(v))
    case 22n: B.plan_file_item(d, "item", "here", message_kind(U32.to_nat(mod(v, 8))), Bool.pick(N.Big, U32.is_zero(mod(v, 3)), [], big(mod(v, 500))), big(bits(v, 8n, 7)))
    case _: B.plan_open(d, "open", tree, big(U32.add(1, mod(v, 300))))

def op(+which: U32, +v: U32, +d: P.Draft, +g: B.GroupSize, +gat: B.GroupSize, +tree: B.TreeSize) -> P.Draft:
  op.of(U32.to_nat(mod(which, 24)), v, d, g, gat, tree)

def ops(k: Nat, +i: Nat, +u: List<&2, U32>, +d: P.Draft, +g: B.GroupSize, +gat: B.GroupSize, +tree: B.TreeSize) -> P.Draft:
  match k:
    case 0n: d
    case 1n+j: ops(j, Nat.add(i, 1n), u, op(at(u, Nat.add(26n, i)), at(u, Nat.add(32n, i)), d, g, gat, tree), g, gat, tree)

def tree_of(+v: U32, +log_n: U32) -> B.TreeSize:
  +one_list = U32.is_zero(mod(v, 4))
  B.TreeSize{"t", log_n, big(U32.mul(8, U32.add(1, mod(v, 64)))), one_list, Bool.pick(N.Big, one_list, [7], []), U32.is_eq(bits(v, 8n, 8), 4)}

def draft(+s: C.Setting, +compact: Bool, +scope: C.Scope) -> P.Draft:
  P.Draft.begin_scope(P.Draft.with_compact(P.Draft.new(s, "proof"), compact), scope)

# --- the proximity tests

def choices(+u: List<&2, U32>, +log_n: U32, +ml: U32) -> List<&2, B.StageChoice>:
  +c1 = sc(U32.add(2, mod(at(u, 45n), 3)), mod(at(u, 46n), 3), U32.sub(U32.sub(log_n, 1), mod(at(u, 47n), 2)), U32.sub(ml, mod(at(u, 48n), 2)))
  +w = at(u, 50n)
  +c2 = sc(U32.add(2, bits(at(u, 49n), 4n, 2)), mod(w, 2), U32.sub(U32.sub(log_n, 3), mod(w, 2)), U32.sub(U32.sub(ml, 1), bits(w, 4n, 2)))
  +L = U32.add(10, mod(at(u, 51n), 4))
  +last = sc(0, 0, L, L)
  Bool.pick(List<&2, B.StageChoice>, odd(at(u, 49n)), [c1, c2, last], [c1, last])

def stages_case(+acc: U32, +u: List<&2, U32>, +st: C.Setting, +scope: C.Scope) -> U32:
  +log_n = U32.add(14, mod(at(u, 40n), 5))
  +ml = U32.sub(U32.sub(log_n, 4), mod(at(u, 42n), 2))
  +shape = mk_group("s", C.CodeSize{"sm", log_n, N.Big.two_to(U32.sub(U32.sub(log_n, 2), mod(at(u, 41n), 2))), [], False{}},
    C.CodeSize{"sz", ml, N.Big.two_to(U32.sub(ml, 5)), [], True{}}, U32.add(3, mod(at(u, 43n), 4)), mod(at(u, 44n), 2), [1])
  +g = B.size_group(st, scope, shape, B.GroupLoad.none())
  +p = draft(st, False{}, scope)
  +t1 = B.plan_positions(p, B.px_agree(B.a_at(B.analysis(st, g))), C.exact(0))
  +x = B.solve_stages(p, g, t1, choices(u, log_n, ml))
  +sts = B.sol_st(x)
  +p1 = B.sol_d(x)
  +a1 = str(stages_sum(sts, acc, 0), P.Draft.refused(p1))
  plan_sum(a1, B.plan_iopp(p1, "iopp", sts, [tree_of(at(u, 55n), log_n)], big(U32.add(1, mod(at(u, 52n), 200))), mod(at(u, 53n), 2), U32.is_zero(mod(at(u, 54n), 2))))

# --- the tables

def table_sum(+acc: U32, +st: C.Setting, +T: B.TableSize) -> U32:
  +a = B.table_analysis(st, T)
  mix(proximity(proximity(acc, B.ta_once(a)), B.ta_later(a)), bit(B.table_admitted(T, a)))

def distances_of(+u61: U32, +u62: U32, +log_n: U32) -> P.TableDistances:
  +radius = N.Big.shr(N.Big.two_to(log_n), U32.add(2, bits(u61, 1n, 3)))
  Bool.pick(P.TableDistances, odd(u61), P.TableDistances{radius, N.Big.sub(radius, big(bits(u61, 4n, 64))), [], []},
    P.TableDistances{[], [], big(U32.add(3, mod(u62, 60))), big(U32.add(3, bits(u62, 8n, 60)))})

def ms_sum(+acc: U32, x: Maybe<&2, B.TableSize>) -> U32:
  match x:
    case None{}: num(num(mix(acc, 0), []), [])
    case Some{B.TableSize{_, _, _, P.TableDistances{_, _, once, later}}}: num(num(mix(acc, 1), once), later)

def no_distances(T: B.TableSize) -> B.TableSize:
  B.TableSize{c, v, a, _} = T
  B.TableSize{c, v, a, P.TableDistances{[], [], [], []}}

def lin_of(+u60: U32, +g: B.GroupSize) -> B.LinSize:
  B.LinSize{B.SampleSize{U32.add(8, mod(u60, 20)), [g]}, B.SampleSize{9, [g]}, B.SampleSize{10, [g]}, big(U32.add(1, bits(u60, 8n, 4))),
    bits(u60, 12n, 5), bits(u60, 16n, 9), [], [], odd(U32.shrn(u60, 20n)), 1, bits(u60, 21n, 2), 1}

def table.sized(yes: Bool, +acc: U32, +st: C.Setting, +T: B.TableSize, +requests: N.Big, +pv: U32) -> U32:
  match yes:
    case True{}: ms_sum(acc, B.size_recorded_table(st, no_distances(T), requests, pv))
    case False{}: acc

def table_case(+acc: U32, +u: List<&2, U32>, +st: C.Setting, +scope: C.Scope, +g: B.GroupSize) -> U32:
  +log_n = U32.add(12, mod(at(u, 56n), 6))
  +u57 = at(u, 57n)
  +ell = N.Big.shl(big(U32.add(1, mod(u57, 7))), U32.sub(U32.sub(log_n, 4), bits(u57, 4n, 2)))
  +u60 = at(u, 60n)
  +T = mk_table(cs("T", log_n, ell, big(mod(at(u, 58n), 3000)), False{}), U32.add(3, mod(at(u, 59n), 6)),
    Bool.pick(U32, U32.is_zero(mod(u60, 5)), 0, 1), distances_of(at(u, 61n), at(u, 62n), log_n))
  +a1 = table_sum(acc, st, T)
  +x = lin_of(u60, g)
  +tree = tree_of(U32.shrn(at(u, 59n), 8n), log_n)
  +p0 = B.plan_seal(B.plan_lin_first(B.plan_record(draft(st, odd(at(u, 63n)), scope), "record", T), "lin", x), "lin")
  +lin = B.plan_lin_shared(p0, "lin", T, x, tree)
  +link = B.plan_link(B.Laid.d(lin), "link", T, B.SampleSize{12, [g]}, tree)
  +a2 = num(num(num(plan_sum(a1, B.Laid.d(link)), B.Laid.x(lin)), B.Laid.x(link)), B.Laid.y(link))
  table.sized(U32.is_zero(mod(at(u, 63n), 8)), a2, st, T, big(U32.add(1, mod(at(u, 62n), 64))), U32.add(B.t_v(T), mod(at(u, 59n), 12)))

# --- the cases

type Accs is Data:
  Accs{groups: U32, plans: U32, stages: U32, tables: U32}

def case.stages(yes: Bool, +acc: U32, +u: List<&2, U32>, +st: C.Setting, +scope: C.Scope) -> U32:
  match yes:
    case True{}: stages_case(acc, u, st, scope)
    case False{}: acc

def case.tables(yes: Bool, +acc: U32, +u: List<&2, U32>, +st: C.Setting, +scope: C.Scope, +g: B.GroupSize) -> U32:
  match yes:
    case True{}: table_case(acc, u, st, scope, g)
    case False{}: acc

def case.of(+c: U32, +u: List<&2, U32>, +accs: Accs) -> Accs:
  Accs{+ag, +ap, +ast, +atb} = accs
  +st = setting_of(u)
  +scope = scope_of(at(u, 7n))
  +shape = shape_of(u)
  +load = load_of(u)
  +g = B.size_group(st, scope, shape, load)
  +a = B.analysis(st, g)
  +g1 = num(analysis_sum(num(ag, B.g_m(g)), a), B.scope_positions(st, scope, B.px_agree(B.a_at(a)), C.exact(0)))
  +g2 = mix(g1, bit(B.group_holds(st, scope, g, load)))
  +gat = B.group_at(shape, N.Big.shr(N.Big.two_to(B.cs_log_n(B.g_main(shape))), U32.add(2, mod(at(u, 23n), 3))))
  +g3 = analysis_sum(g2, B.analysis(st, gat))
  +tree = tree_of(at(u, 24n), B.cs_log_n(B.g_main(shape)))
  +p = ops(6n, 0n, u, draft(st, odd(at(u, 22n)), scope), g, gat, tree)
  +k = mod(c, 4)
  Accs{g3, plan_sum(ap, p), case.stages(U32.is_zero(k), ast, u, st, scope), case.tables(U32.is_eq(k, 2), atb, u, st, scope, g)}


def run(k: Nat, +c: U32, +s: U32, +accs: Accs) -> Accs:
  match k:
    case 0n: accs
    case 1n+j: run(j, U32.add(c, 1), after(64n, s), case.of(c, draw(64n, s), accs))

# --- the frame lines of the bundled configurations

type GroupLine is Data:
  GroupLine{name: String, log_n: U32, log_ell: U32, mlog: U32, mlog_ell: U32, k: U32, h: U32, stages: List<&2, B.StageChoice>}

type Frame is Data:
  Frame{groups: List<&2, GroupLine>, v: U32, table_log_n: U32, ell: U32, r: U32, block_log: U32}

def record_frame() -> Frame:
  Frame{[GroupLine{"link", 23, 22, 17, 13, 8, 0, [sc(4, 3, 22, 17), sc(3, 3, 19, 16), sc(3, 3, 16, 15), sc(4, 4, 13, 13), sc(0, 0, 15, 15)]},
         GroupLine{"folded", 24, 22, 13, 6, 7, 0, [sc(5, 2, 21, 12), sc(4, 2, 17, 12), sc(4, 2, 13, 12), sc(0, 0, 14, 14)]},
         GroupLine{"omega", 22, 18, 13, 6, 4, 0, [sc(4, 3, 18, 14), sc(4, 3, 14, 13), sc(0, 0, 15, 15)]},
         GroupLine{"own", 22, 18, 13, 8, 5, 1, [sc(4, 3, 18, 15), sc(3, 3, 15, 14), sc(3, 3, 13, 13), sc(0, 0, 15, 15)]},
         GroupLine{"once-folded", 24, 22, 13, 6, 7, 0, [sc(5, 2, 21, 12), sc(4, 2, 17, 12), sc(4, 2, 13, 12), sc(0, 0, 14, 14)]},
         GroupLine{"once-omega", 22, 18, 13, 6, 4, 0, [sc(4, 3, 18, 14), sc(4, 3, 14, 13), sc(0, 0, 15, 15)]},
         GroupLine{"once-own", 22, 18, 13, 8, 5, 1, [sc(4, 3, 18, 15), sc(3, 3, 15, 14), sc(3, 3, 13, 13), sc(0, 0, 15, 15)]},
         GroupLine{"once-ranges", 22, 18, 16, 12, 4, 4, [sc(4, 3, 19, 17), sc(3, 3, 17, 17), sc(0, 0, 20, 20)]}],
    11, 32, 402653184, 44040191, 18}

def small_frame() -> Frame:
  Frame{[GroupLine{"link", 18, 17, 17, 13, 9, 0, [sc(4, 3, 17, 17), sc(3, 3, 16, 16), sc(3, 3, 15, 15), sc(0, 0, 15, 15)]},
         GroupLine{"folded", 17, 15, 13, 6, 5, 0, [sc(4, 2, 14, 12), sc(0, 0, 14, 14)]},
         GroupLine{"omega", 18, 14, 13, 6, 2, 0, [sc(4, 3, 14, 13), sc(0, 0, 15, 15)]},
         GroupLine{"own", 18, 14, 13, 8, 3, 1, [sc(4, 3, 14, 13), sc(0, 0, 15, 15)]},
         GroupLine{"once-folded", 17, 15, 13, 6, 5, 0, [sc(4, 2, 14, 12), sc(0, 0, 14, 14)]},
         GroupLine{"once-omega", 18, 14, 13, 6, 2, 0, [sc(4, 3, 14, 13), sc(0, 0, 15, 15)]},
         GroupLine{"once-own", 18, 14, 13, 8, 3, 1, [sc(4, 3, 14, 13), sc(0, 0, 15, 15)]},
         GroupLine{"once-ranges", 22, 18, 16, 10, 3, 3, [sc(4, 3, 19, 17), sc(3, 3, 17, 17), sc(0, 0, 20, 20)]}],
    8, 23, 524288, 65535, 11}

# setting_of (derive.h) at the bundled lines: answers 1, salt 40, work positions `positions` 28 32.
def with_salt(s0: C.Setting, +target: U32) -> C.Setting:
  C.Setting{a, b, c, d, e, f, g, _, i, j, l, m, n, o, _, u, _, x, w} = s0
  C.Setting{a, b, c, d, e, f, g, 40, i, j, l, m, n, o, target, u, 1, x, w}

def frame_setting(+target: U32, +positions: U32) -> C.Setting:
  +s = with_salt(C.setting_goldilocks(), target)
  C.Setting.set_work(C.Setting.set_work(C.Setting.set_work(s, C.ErrQuery{}, C.ScopeRequest{}, positions), C.ErrQuery{}, C.ScopeShared{}, 28), C.ErrQuery{}, C.ScopeOnce{}, 32)

def starts_once(s: String) -> Bool:
  match s:
    case SCon{'o', SCon{'n', SCon{'c', SCon{'e', _}}}}: True{}
    case _: False{}

def as_last(g: B.GroupSize) -> B.GroupSize:
  B.GroupSize{_, C.CodeSize{n, l, e, r, _}, mask, _, h, _, rule, m} = g
  B.GroupSize{"last", C.CodeSize{n, l, e, r, True{}}, mask, 1, h, [1], rule, m}

def frame_group(+acc: U32, +s: C.Setting, l: GroupLine) -> U32:
  GroupLine{+name, +log_n, +log_ell, +mlog, +mlog_ell, +k, +h, +stages} = l
  +link = String.eq(name, "link")
  +scope = Bool.pick(C.Scope, link, C.ScopeRequest{}, Bool.pick(C.Scope, starts_once(name), C.ScopeOnce{}, C.ScopeShared{}))
  +g0 = B.GroupSize.make(name, C.CodeSize{name, log_n, N.Big.two_to(log_ell), [], False{}}, C.CodeSize{name ++ " mask", mlog, N.Big.two_to(mlog_ell), [], True{}}, k, h)
  +load = B.mk_load(B.stage_cube_bits(g0), [8], N.Big.two_to(16))
  +x = B.solve_group(s, scope, load, g0)
  +a1 = str(num(group(acc, B.priced(B.sv_g(x))), B.sv_t(x)), B.sv_why(x))
  +g = Bool.pick(B.GroupSize, link, as_last(B.sv_g(x)), B.sv_g(x))
  +y = B.solve_stages(draft(s, False{}, scope), g, B.sv_t(x), stages)
  +sts = B.sol_st(y)
  +a2 = str(stages_sum(sts, a1, 0), P.Draft.refused(B.sol_d(y)))
  +tree = B.TreeSize.make("rows", B.cs_log_n(B.g_main(g)), N.Big.shl([8], B.g_k(g)))
  plan_sum(a2, B.plan_iopp(B.sol_d(y), name, sts, [tree], [100], 1, False{}))

def frame_table.of(+acc: U32, +s: C.Setting, +T: B.TableSize, x: Maybe<&2, B.TableSize>) -> U32:
  match x:
    case None{}: table_sum(num(num(mix(acc, 0), []), []), s, T)
    case Some{+S}: table_sum(ms_sum(acc, Some{S}), s, S)

def frame_table(+acc: U32, +s: C.Setting, +v: U32, +log_n: U32, +ell: N.Big, +r: N.Big, +block_log: U32) -> U32:
  +T = mk_table(cs("table", log_n, ell, r, False{}), v, 1, P.TableDistances{[], [], [], []})
  frame_table.of(acc, s, T, B.size_recorded_table(s, T, [64], block_log))

def frame_groups(gs: List<&2, GroupLine>, +acc: U32, +s: C.Setting) -> U32:
  match gs:
    case []: acc
    case l <> rest: frame_groups(rest, frame_group(acc, s, l), s)

def frame_all(f: Frame, +acc: U32, +s: C.Setting) -> U32:
  Frame{gs, v, log_n, ell, r, bl} = f
  frame_table(frame_groups(gs, acc, s), s, v, log_n, big(ell), big(r), bl)

def nudge(+x: U32, +up: Bool) -> U32:
  Bool.pick(U32, up, U32.add(x, 1), Bool.pick(U32, U32.is_zero(x), 1, U32.sub(x, 1)))

def nth_line(xs: List<&2, GroupLine>, i: Nat) -> GroupLine:
  match xs i:
    case Nil{} _: GroupLine{"", 0, 0, 0, 0, 0, 0, []}
    case x <> _ 0n: x
    case _ <> rest 1n+j: nth_line(rest, j)

def nudge_choice(c: B.StageChoice, +f: U32, +up: Bool) -> B.StageChoice:
  B.StageChoice{+k, +h, +l, +m} = c
  Bool.pick(B.StageChoice, U32.is_zero(f), B.StageChoice{nudge(k, up), h, l, m},
    Bool.pick(B.StageChoice, U32.is_eq(f, 1), B.StageChoice{k, nudge(h, up), l, m},
      Bool.pick(B.StageChoice, U32.is_eq(f, 2), B.StageChoice{k, h, nudge(l, up), m}, B.StageChoice{k, h, l, nudge(m, up)})))

def nudge_stages(xs: List<&2, B.StageChoice>, i: Nat, +f: U32, +up: Bool) -> List<&2, B.StageChoice>:
  match xs i:
    case Nil{} _: []
    case x <> rest 0n: nudge_choice(x, f, up) <> rest
    case x <> rest 1n+j: x <> nudge_stages(rest, j, f, up)

def perturb(l: GroupLine, +field: U32, +up: Bool, +u4: U32, +u5: U32) -> GroupLine:
  GroupLine{+name, +log_n, +log_ell, +mlog, +mlog_ell, +k, +h, +stages} = l
  +i = U32.to_nat(mod(u4, U32.from_nat(List.length(&2, B.StageChoice, stages))))
  +stages1 = nudge_stages(stages, i, mod(u5, 4), up)
  Bool.pick(GroupLine, U32.is_eq(field, 0), GroupLine{name, nudge(log_n, up), log_ell, mlog, mlog_ell, k, h, stages},
  Bool.pick(GroupLine, U32.is_eq(field, 1), GroupLine{name, log_n, nudge(log_ell, up), mlog, mlog_ell, k, h, stages},
  Bool.pick(GroupLine, U32.is_eq(field, 2), GroupLine{name, log_n, log_ell, nudge(mlog, up), mlog_ell, k, h, stages},
  Bool.pick(GroupLine, U32.is_eq(field, 3), GroupLine{name, log_n, log_ell, mlog, nudge(mlog_ell, up), k, h, stages},
  Bool.pick(GroupLine, U32.is_eq(field, 4), GroupLine{name, log_n, log_ell, mlog, mlog_ell, nudge(k, up), h, stages},
  Bool.pick(GroupLine, U32.is_eq(field, 5), GroupLine{name, log_n, log_ell, mlog, mlog_ell, k, h, stages1},
  Bool.pick(GroupLine, U32.is_eq(field, 8), GroupLine{name, log_n, log_ell, mlog, mlog_ell, k, nudge(h, up), stages},
    GroupLine{name, log_n, log_ell, mlog, mlog_ell, k, h, stages})))))))

def perturbed.table(f: Frame, +acc: U32, +s: C.Setting, +up: Bool, +u6: U32) -> U32:
  Frame{_, v, log_n, ell, r, bl} = f
  frame_table(acc, s, nudge(v, up), log_n, big(ell), N.Big.add(big(r), Bool.pick(N.Big, up, big(1000), [])), nudge(bl, odd(u6)))

def pset(+u: List<&2, U32>) -> C.Setting:
  +field = mod(at(u, 2n), 10)
  +up = odd(at(u, 3n))
  +target = Bool.pick(U32, U32.is_eq(field, 6), Bool.pick(U32, up, 136, 120), 128)
  +positions = Bool.pick(U32, U32.is_eq(field, 7), Bool.pick(U32, up, 24, 16), 20)
  frame_setting(target, positions)

def perturbed.one(is_table: Bool, f: Frame, +acc: U32, +u: List<&2, U32>) -> U32:
  match is_table:
    case True{}: perturbed.table(f, acc, pset(u), odd(at(u, 3n)), at(u, 6n))
    case False{}:
      Frame{gs, _, _, _, _, _} = f
      frame_group(acc, pset(u), perturb(nth_line(gs, U32.to_nat(mod(at(u, 1n), 8))), mod(at(u, 2n), 10), odd(at(u, 3n)), at(u, 4n), at(u, 5n)))

def perturbed(k: Nat, +s: U32, +acc: U32) -> U32:
  match k:
    case 0n: acc
    case 1n+j:
      +u = draw(8n, s)
      +f = Bool.pick(Frame, odd(at(u, 0n)), small_frame(), record_frame())
      perturbed(j, after(8n, s), perturbed.one(U32.is_eq(mod(at(u, 2n), 10), 9), f, acc, u))

# --- output

def show(+name: String, +x: U32) -> String:
  name ++ " " ++ U32.show(x)

def tail(m: Maybe<&2, Nat>, +s: U32) -> IO(Unit):
  match m:
    case None{}: IO.pure(Unit, Unit{})
    case Some{p}:
      +b = frame_all(small_frame(), frame_all(record_frame(), 0, frame_setting(128, 20)), frame_setting(128, 20))
      do IO<Unit>:
        x : Unit <- IO.print(show("bundled", b))
        IO.print(show("perturbed", perturbed(p, s, 0)))

def report.of(accs: Accs, m: Maybe<&2, Nat>, +s: U32) -> IO(Unit):
  Accs{g, p, st, tb} = accs
  do IO<Unit>:
    x1 : Unit <- IO.print(show("groups", g))
    x2 : Unit <- IO.print(show("plans", p))
    x3 : Unit <- IO.print(show("stages", st))
    x4 : Unit <- IO.print(show("tables", tb))
    tail(m, s)

def report.go(+n: Nat, m: Maybe<&2, Nat>) -> IO(Unit):
  report.of(run(n, 0, 2463534242, Accs{0, 0, 0, 0}), m, after(Nat.mul(64n, n), 2463534242))

def report(args: List<String>) -> IO(Unit):
  match args:
    case [_, n]: report.go(Maybe.default(&2, Nat, Nat.read(n), 12n), None{})
    case [_, n, p]: report.go(Maybe.default(&2, Nat, Nat.read(n), 12n), Nat.read(p))
    case _: report.go(12n, None{})

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    report(args)
#|groups 6800310
#|plans 1756838528
#|stages 3591666090
#|tables 855012289
