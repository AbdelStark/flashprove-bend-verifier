import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C
import ../src/plan_plans.bend as P

# Differential test of src/plan_plans.bend against the pinned blocks/numbers/plan.h: the same
# pseudo-random plans as scripts/plan-plans-reference.cpp (a setting and eight operations on a Plan,
# none of which ends the C++ process), one checksum per part of the finished plan. The expected
# lines are that program's output for 300 cases; `make plan-plans-diff` compares 10,000 cases
# natively. An optional argument sets the number of cases.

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

def parts_sum(xs: List<&2, String>, +acc: U32) -> U32:
  match xs:
    case []: acc
    case x <> rest: parts_sum(rest, str(acc, x))

def words_sum(rs: List<&2, P.PlanRound>, +q: P.Planned, +acc: U32) -> U32:
  match rs:
    case []: acc
    case +r <> rest: words_sum(rest, q, mix(str(num(acc, P.most_words(r, 3)), P.PlanRound.word_fault(r)), bit(P.Planned.holds_round(q, r))))

def maybe_u32(m: Maybe<&2, U32>) -> U32:
  match m:
    case None{}: 4294967295
    case Some{x}: x

# --- the generator

def kind_of_number(k: Nat) -> C.RoundKind:
  match k:
    case 1n: C.KindAlgebraic{}
    case 2n: C.KindEpsilon{}
    case 3n: C.KindSeed{}
    case 4n: C.KindPositions{}
    case 5n: C.KindBits{}
    case 6n: C.KindSeal{}
    case 7n: C.KindRecord{}
    case _: C.KindEmpty{}

def error_kind(k: Nat) -> C.ErrorKind:
  match k:
    case 0n: C.ErrField{}
    case 1n: C.ErrSample{}
    case 2n: C.ErrCloseness{}
    case 3n: C.ErrQuery{}
    case 4n: C.ErrSmall{}
    case _: C.ErrZero{}

def scope_of(k: Nat) -> C.Scope:
  match k:
    case 0n: C.ScopeRequest{}
    case 1n: C.ScopeShared{}
    case _: C.ScopeOnce{}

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

def priced_of_number(k: Nat) -> P.Priced:
  match k:
    case 0n: P.PricedNothing{}
    case 1n: P.PricedSetting{}
    case 2n: P.PricedItself{}
    case 3n: P.PricedAsSaid{}
    case _: P.PricedCallers{}

def test_of(k: Nat) -> P.TableTest:
  match k:
    case 0n: P.TestLater{}
    case 1n: P.TestOnce{}
    case _: P.TestLink{}

def nat(+x: U32) -> Nat:
  U32.to_nat(x)

def closing() -> List<&2, String>:
  [P.R_SEND_SEED(), P.R_BAT(), P.R_BAT_SIGMA(), P.R_PSC_EPSILON(), P.R_PSC_ROUND(), P.R_PSC_Y(), P.R_ZERO(),
   P.R_LINE(), P.R_LKP_SHIFT(), P.R_JOIN(), P.R_LKP(), P.R_RNG(), P.R_FOLD_EPSILON(), P.R_FOLD_ROUND(), P.R_LOC(),
   P.R_CS(), P.R_BASE_LAMBDA(), P.R_BASE(), P.R_SEAL(), P.R_RECORD(), P.R_LIN_POINT(), P.R_LIN_ZETA(),
   P.R_LINK_POINT(), P.R_LINK(), P.R_LINK_PHI(), "X"]

def empty_names() -> List<&2, String>:
  [P.R_SEND_ANSWER(), P.R_SPLIT(), P.R_PSC_VALUES(), P.R_LAST(), P.R_REPLY(), "custom"]

def part_names() -> List<&2, String>:
  ["proof", "key", "entry"]

def nth_string(xs: List<&2, String>, i: Nat) -> String:
  match xs i:
    case Nil{} _: ""
    case x <> _ 0n: x
    case _ <> rest 1n+j: nth_string(rest, j)

def error_of.go(k: Nat, +b: U32, +c: U32) -> N.Bound:
  match k:
    case 0n: C.exact(0)
    case 1n: C.exact(0)
    case 2n: N.Bound.ratio(big(U32.add(mod(b, 1000), 1)), N.Big.two_to(mod(c, 250)))
    case 3n: N.Bound.ratio(big(U32.add(mod(b, 1000), 1)), N.Big.two_to(mod(c, 250)))
    case 4n: N.Bound.ratio(big(U32.add(mod(b, 1000), 1)), N.Big.two_to(mod(c, 250)))
    case 5n: N.Bound.failed()
    case _: N.Bound.ratio(big(1), N.Big.two_to(U32.add(100, mod(c, 300))))

def error_of(+a: U32, +b: U32, +c: U32) -> N.Bound:
  error_of.go(nat(mod(a, 8)), b, c)

def main_code(+u9: U32) -> P.PricedCode:
  P.PricedCode{10, big(U32.mul(bits(u9, 3n, 2), 5)), big(Bool.to_u32(U32.is_zero(bits(u9, 4n, 4))))}

def mask_code(+u9: U32) -> P.PricedCode:
  Bool.pick(P.PricedCode, U32.is_zero(bits(u9, 5n, 4)), P.PricedCode{3, [1], [1]}, P.PricedCode.none())

def group_of(+u9: U32) -> P.PricedGroup:
  P.PricedGroup{main_code(u9), mask_code(u9), bits(u9, 6n, 4), bits(u9, 8n, 4), big(bits(u9, 10n, 3)), U32.is_eq(mod(u9, 2), 1), bits(u9, 12n, 2), big(bits(u9, 13n, 3))}

def distances_of(+u10: U32) -> P.TableDistances:
  P.TableDistances{big(bits(u10, 9n, 3)), big(bits(u10, 11n, 3)), [], big(bits(u10, 13n, 2))}

def table_code(+u10: U32) -> P.PricedCode:
  P.PricedCode{bits(u10, 1n, 3), big(bits(u10, 3n, 4)), []}

def table_of(+u10: U32) -> P.PricedTable:
  P.PricedTable{table_code(u10), bits(u10, 5n, 4), bits(u10, 7n, 3), distances_of(u10), U32.is_eq(mod(u10, 2), 1), test_of(nat(bits(u10, 14n, 3)))}

def round_of(+u: List<&2, U32>) -> P.PlanRound:
  +u7 = at(u, 7n)
  +u8 = at(u, 8n)
  +u9 = at(u, 9n)
  +u10 = at(u, 10n)
  +dE = mod(u7, 4)
  +g = group_of(u9)
  +t = table_of(u10)
  +rests = Bool.pick(C.Source, U32.is_eq(bits(u8, 18n, 2), 1), C.CountThird{}, C.CountJohnson{})
  +place = Bool.pick(String, U32.is_eq(mod(at(u, 11n), 2), 1), "", "w")
  +dpos = Bool.pick(U32, U32.is_zero(bits(u7, 8n, 3)), 0, bits(u7, 10n, 50))
  +dtrits = Bool.pick(U32, U32.is_zero(mod(u8, 3)), 0, bits(u8, 2n, 200))
  P.PlanRound{"", place, C.KindEmpty{}, C.ErrZero{}, C.ScopeRequest{}, N.Real{[], 0}, rests, 0, [1], 0, [], 0, 0,
    big(dE), big(bits(u7, 4n, U32.add(dE, 1))), big(dpos), bits(u7, 16n, 20), big(dtrits), big(bits(u8, 10n, 3)),
    big(bits(u8, 12n, 2)), g, t, big(bits(u8, 14n, 3)), big(bits(u8, 16n, 2)), P.PricedNothing{}}

def priced_of(+u: U32, +r: P.PlanRound, +e: N.Bound) -> P.Priced:
  +draws = Bool.not(C.big_zero(P.PlanRound.draw_positions(r))) || Bool.not(C.big_zero(P.PlanRound.draw_trits(r)))
  +fitting = Bool.pick(P.Priced, P.PlanRound.says(r), P.PricedAsSaid{},
    Bool.pick(P.Priced, Bool.not(N.Real.zero(N.Bound.error(e))), P.PricedSetting{},
      Bool.pick(P.Priced, draws, P.PricedCallers{}, P.PricedNothing{})))
  Bool.pick(P.Priced, U32.is_zero(mod(u, 2)), priced_of_number(nat(bits(u, 1n, 5))), fitting)

def Setting.with_target(s: C.Setting, +t: U32) -> C.Setting:
  C.Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, _, u, v, x, w} = s
  C.Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, t, u, v, x, w}

def set_work(+s: C.Setting, +w: U32) -> C.Setting:
  +idx = mod(w, 18)
  C.Setting.set_work(s, error_kind(nat(U32.div(idx, 3))), scope_of(nat(mod(idx, 3))), bits(w, 5n, 30))

def close_draft(p: P.Draft & U32) -> P.Draft:
  (d, _) = p
  d

def close_step.if(skip: Bool, +d: P.Draft, +name: String, +kind: C.RoundKind, +why: C.ErrorKind, +u: List<&2, U32>) -> P.Draft:
  match skip:
    case True{}:
      d
    case False{}:
      +e = error_of(at(u, 4n), at(u, 5n), at(u, 6n))
      +r = round_of(u)
      close_draft(P.Draft.close(d, name, kind, why, e, priced_of(at(u, 3n), r, e), r))

def close_step(+d: P.Draft, +u: List<&2, U32>) -> P.Draft:
  +u1 = at(u, 1n)
  +name = nth_string(closing(), nat(mod(u1, 26)))
  +kind = Maybe.default(&2, C.RoundKind, P.kind_of_round(name), kind_of_number(nat(U32.add(1, bits(u1, 8n, 7)))))
  +why = error_kind(nat(mod(at(u, 2n), 6)))
  +seal = U32.is_eq(C.RoundKind.number(kind), 6) && U32.is_ne(C.Setting.work_of(P.Draft.set(d), why, P.Draft.scope(d)), 0)
  close_step.if(seal, d, name, kind, why, u)

def enter_step(+d: P.Draft, +u: List<&2, U32>) -> P.Draft:
  +r = P.PlanRound.with_place(P.PlanRound.with_kind(P.PlanRound.with_name(P.PlanRound.none(), P.R_RECORD()), C.KindRecord{}), "rec")
  P.Draft.enter(d, Bool.pick(P.PlanRound, U32.is_zero(mod(at(u, 1n), 3)), P.PlanRound.with_count(r, big(mod(at(u, 2n), 3))), r))

def push_step(+d: P.Draft, +u: List<&2, U32>) -> P.Draft:
  +k = mod(at(u, 1n), 8)
  +u2 = at(u, 2n)
  +n = Bool.pick(N.Big, U32.is_zero(k), [],
    Bool.pick(N.Big, U32.is_le(k, 3), big(U32.add(1, mod(u2, 4))),
    Bool.pick(N.Big, U32.is_eq(k, 4), N.Big.two_to(32),
    Bool.pick(N.Big, U32.is_eq(k, 5), N.Big.two_to(62), big(U32.add(mod(u2, 3), 1))))))
  P.Draft.push_repeat(d, n)

def other_plan() -> P.Planned:
  P.Draft.finish(P.Draft.close_none(P.Draft.new(Setting.with_target(C.setting_goldilocks(), 64), "proof"), P.R_SPLIT(), ""))

def append_step.of(k: Nat, +d: P.Draft, +st: C.Setting) -> P.Draft:
  match k:
    case 4n: P.Draft.append(d, other_plan())
    case 5n: P.Draft.append(d, P.Draft.finish(P.Draft.refuse(P.Draft.new(st, "proof"), "made to fail")))
    case _: Bool.pick(P.Draft, Nat.is_lt(List.length(&2, P.PlanRound, P.Draft.rounds(d)), 64n), P.Draft.append(d, P.Draft.finish(d)), d)

def append_step.if(open: Bool, +d: P.Draft, +u: List<&2, U32>, +st: C.Setting) -> P.Draft:
  match open:
    case True{}: d
    case False{}: append_step.of(nat(mod(at(u, 1n), 6)), d, st)

def last_step.of(rep: List<&2, N.Big>, +d: P.Draft, +u: List<&2, U32>, +st: C.Setting) -> P.Draft:
  match rep:
    case []: append_step.if(Bool.not(C.big_zero(P.Draft.open_bytes(d))), d, u, st)
    case _ <> _: P.Draft.pop_repeat(d)

def step.op(k: Nat, +d: P.Draft, +u: List<&2, U32>, +st: C.Setting) -> P.Draft:
  match k:
    case 0n: P.Draft.send_scalars(d, "s", big(mod(at(u, 1n), 4)))
    case 1n: P.Draft.send_answers(d, "a", big(mod(at(u, 1n), 4)))
    case 2n: P.Draft.send_root(d, "root")
    case 3n: P.Draft.file(d, "f", message_kind(nat(mod(at(u, 1n), 8))), Bool.pick(N.Big, U32.is_zero(mod(at(u, 2n), 3)), [], big(mod(at(u, 2n), 1000))), big(mod(at(u, 3n), 10)))
    case 4n: P.Draft.last_message_at(d, "here")
    case 5n: P.Draft.close_none(d, nth_string(empty_names(), nat(mod(at(u, 1n), 6))), Bool.pick(String, U32.is_eq(mod(at(u, 2n), 2), 1), "", "p"))
    case 6n: close_step(d, u)
    case 7n: close_step(d, u)
    case 8n: close_step(d, u)
    case 9n: enter_step(d, u)
    case 10n: P.Draft.begin_part(d, nth_string(part_names(), nat(mod(at(u, 1n), 3))))
    case 11n: P.Draft.begin_scope(d, scope_of(nat(mod(at(u, 1n), 3))))
    case 12n: push_step(d, u)
    case _: last_step.of(P.Draft.repeat(d), d, u, st)

def steps(k: Nat, +d: P.Draft, +u: List<&2, U32>, +st: C.Setting) -> P.Draft:
  match k:
    case 0n: d
    case 1n+j: steps(j, step.op(nat(mod(at(u, 0n), 14)), d, u, st), from(u, 12n), st)

def pop_all(k: Nat, +d: P.Draft) -> P.Draft:
  match k:
    case 0n: d
    case 1n+j: pop_all(j, P.Draft.pop_repeat(d))

def finish_off.if(close: Bool, +d: P.Draft) -> P.Draft:
  match close:
    case False{}: d
    case True{}: close_draft(P.Draft.close(d, P.R_BAT(), C.KindAlgebraic{}, C.ErrField{}, C.exact(0), P.PricedNothing{}, P.PlanRound.none()))

def finish_off(+d: P.Draft, +w0: U32) -> P.Draft:
  +d1 = Bool.pick(P.Draft, U32.is_zero(mod(w0, 8)), d, pop_all(List.length(&2, N.Big, P.Draft.repeat(d)), d))
  +open = Bool.not(C.big_zero(P.Draft.open_bytes(d1))) || U32.is_ne(P.Draft.open_roots(d1), 0) || U32.is_ne(P.Draft.open_answers(d1), 0)
  finish_off.if(Bool.not(U32.is_zero(mod(w0, 4))) && open, d1)

def nth_u32(xs: List<&2, U32>, i: Nat) -> U32:
  at(xs, i)

def setting_of(+w: List<&2, U32>) -> C.Setting:
  +w0 = at(w, 0n)
  +base = Bool.pick(C.Setting, U32.is_eq(mod(w0, 2), 1), C.setting_m61(), C.setting_goldilocks())
  +t = nth_u32([128, 100, 20, 400], nat(mod(at(w, 1n), 4)))
  set_work(set_work(Setting.with_target(base, t), at(w, 2n)), at(w, 3n))

# The Cursor stepped by the rounds' names (RECORD rounds dropped first), with one wrong name at call
# `wrong`. s is the result of the last call (`i` calls made); the first comes from Cursor.make.
def walk(rs: List<&2, P.PlanRound>, s: P.CursorStep, +i: U32, +wrong: U32, +acc: U32) -> U32:
  match rs s:
    case _ P.CursorEnd{why}:
      str(acc, why)
    case [] P.CursorOn{r, c}:
      mix(Bool.pick(U32, U32.is_zero(i), acc, str(acc, P.PlanRound.place(r))), bit(P.Cursor.at_end(c)))
    case +x <> rest P.CursorOn{r, c}:
      +acc1 = Bool.pick(U32, U32.is_zero(i), acc, str(acc, P.PlanRound.place(r)))
      walk(rest, P.Cursor.next_round(c, Bool.pick(String, U32.is_eq(i, wrong), "nope", P.PlanRound.name(x))), U32.add(i, 1), wrong, acc1)

def cursor_sum(+q: P.Planned, +wrong: U32, +acc: U32) -> U32:
  walk(P.Cursor.skip(P.Planned.rounds(q)), P.Cursor.make(q), 0, wrong, acc)

def results(+w: List<&2, U32>, +a: List<&2, U32>) -> List<&2, U32>:
  +st = setting_of(w)
  +d = finish_off(steps(8n, P.Draft.new(st, "proof"), from(w, 4n), st), at(w, 0n))
  +q = P.Draft.finish(d)
  +rs = P.Planned.rounds(q)
  +verdict = str(mix(at(a, 0n), P.Cause.index(P.Planned.cause(q))), P.Planned.why_not(q))
  +rounds = mix(rounds_sum(rs, at(a, 1n)), U32.from_nat(List.length(&2, P.PlanRound, rs)))
  +ms = P.Planned.messages(q)
  +msgs = mix(messages_sum(ms, at(a, 2n)), U32.from_nat(List.length(&2, P.PlanMessage, ms)))
  +p1 = num(num(num(num(parts_sum(P.Planned.parts(q), at(a, 3n)), P.Planned.count(q)), P.Planned.size_of(q, 0)), P.Planned.size_of(q, 1)), P.Planned.size_of(q, 2))
  +parts = mix(mix(p1, maybe_u32(P.Planned.part_index(q, "key"))), bit(P.Planned.names_of_the_format(q)))
  +words = words_sum(rs, q, at(a, 4n))
  +cursor = cursor_sum(q, mod(at(w, 1n), 16), at(a, 5n))
  [verdict, rounds, msgs, parts, words, cursor]

def run(k: Nat, +s: U32, +accs: List<&2, U32>) -> List<&2, U32>:
  match k:
    case 0n:
      accs
    case 1n+j:
      run(j, after(100n, s), results(draw(100n, s), accs))

def names() -> List<&2, String>:
  ["verdict", "rounds", "messages", "parts", "words", "cursor"]

def show(ns: List<&2, String>, accs: List<&2, U32>) -> IO(Unit):
  match ns accs:
    case n <> rest a <> more:
      do IO<Unit>:
        printed : Unit <- IO.print(n ++ " " ++ U32.show(a))
        show(rest, more)
    case _ _:
      IO.pure(Unit, Unit{})

def cases(args: List<String>) -> Nat:
  match args:
    case [_, n]:
      Maybe.default(&2, Nat, Nat.read(n), 300n)
    case _:
      300n

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    show(names(), run(cases(args), 2463534242, List.replicate(U32, 6n, 0)))
#|verdict 411019753
#|rounds 561703334
#|messages 1219443478
#|parts 1557610169
#|words 3184608894
#|cursor 4017215378
