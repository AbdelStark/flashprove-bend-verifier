import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C
import ../src/plan_plans.bend as P

# Known answers of the pinned blocks/numbers/tests/plan_types_test.cpp for plan.h (its run-time
# checks; a planner of blocks.h stands as `line`, `split` or `seal` below, which close the same
# rounds by hand), and of kind_of_round, word_fault, most_words, the verdict's causes and the
# Cursor's guards, each printed as 1 when it holds.

def gold() -> C.Setting:
  C.setting_goldilocks()

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def with_target(s: C.Setting, +t: U32) -> C.Setting:
  C.Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, _, u, v, x, w} = s
  C.Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, t, u, v, x, w}

def fresh(+s: C.Setting) -> P.Draft:
  P.Draft.new(s, "proof")

def first(p: P.Draft & U32) -> P.Draft:
  (d, _) = p
  d

# 1 / |E|, the bound of a round priced from the setting alone.
def field(+s: C.Setting) -> N.Bound:
  N.Bound.div(C.exact(1), N.Bound.of_big(C.Setting.card_E(s)))

def placed(+place: String) -> P.PlanRound:
  P.PlanRound.with_place(P.PlanRound.none(), place)

# plan_line's round: LINE, priced from the setting.
def line(+d: P.Draft, +place: String) -> P.Draft:
  first(P.Draft.close(d, P.R_LINE(), C.KindAlgebraic{}, C.ErrField{}, field(P.Draft.set(d)), P.PricedSetting{}, placed(place)))

def seal(+d: P.Draft, +place: String) -> P.Draft:
  first(P.Draft.close(d, P.R_SEAL(), C.KindSeal{}, C.ErrZero{}, C.exact(0), P.PricedNothing{}, placed(place)))

def split(+d: P.Draft) -> P.Draft:
  P.Draft.close_none(d, P.R_SPLIT(), "")

def cause(+q: P.Planned) -> U32:
  P.Cause.index(P.Planned.cause(q))

def has(+s: String, +p: String) -> Bool:
  String.contains(s, p)

def nrounds(q: P.Planned) -> Nat:
  List.length(&2, P.PlanRound, P.Planned.rounds(q))

def nmessages(q: P.Planned) -> Nat:
  List.length(&2, P.PlanMessage, P.Planned.messages(q))

def step_place(s: P.CursorStep) -> String:
  match s:
    case P.CursorOn{r, _}: P.PlanRound.place(r)
    case P.CursorEnd{why}: "ended: " ++ why

def step_end(s: P.CursorStep) -> String:
  match s:
    case P.CursorOn{_, _}: ""
    case P.CursorEnd{why}: why

def step_cursor(s: P.CursorStep) -> P.PlanCursor:
  match s:
    case P.CursorOn{_, c}: c
    case P.CursorEnd{_}: P.PlanCursor{[]}

# A handle that nobody planned refuses and names it; a plan of one round holds.
def k1() -> Bool:
  +none = P.Planned.nothing()
  +a = P.Draft.finish(line(fresh(gold()), "a line"))
  Bool.not(P.Planned.holds(none)) && P.Planned.refused(none) && String.eq(P.Planned.why_not(none), "nothing was planned") &&
    Nat.is_eq(nrounds(none), 0n) && P.Planned.holds(a) && U32.is_eq(cause(a), 0) && String.is_empty(P.Planned.why_not(a)) && Nat.is_eq(nrounds(a), 1n)

# A Cursor walks the plan it was made on; a finished Draft can be written on and finished again.
def k2() -> Bool:
  +one = line(fresh(gold()), "the first plan")
  +q = P.Draft.finish(one)
  +s = P.Cursor.next_round(step_cursor(P.Cursor.make(q)), P.R_LINE())
  +again = P.Draft.finish(line(one, "laid behind finish()"))
  String.eq(step_place(s), "the first plan") && P.Cursor.at_end(step_cursor(s)) && Nat.is_eq(nrounds(again), 2n) && Nat.is_eq(nrounds(q), 1n)

# finish refuses a plan with an open message or repeat, and keeps its messages.
def k3() -> Bool:
  +a = P.Draft.finish(P.Draft.send_scalars(fresh(gold()), "scalars", big(2)))
  +b = P.Draft.finish(split(P.Draft.push_repeat(fresh(gold()), big(3))))
  P.Planned.refused(a) && has(P.Planned.why_not(a), "in the middle of a prover's message") && Nat.is_eq(nmessages(a), 1n) &&
    P.Planned.refused(b) && has(P.Planned.why_not(b), "inside a repeat")

# Nested repeats do not wrap: 3 * 0xAAAAAAAAAAAAAAAB = 1 mod 2^64 is refused.
def k4() -> Bool:
  +b = N.Big.add(N.Big.mul(N.Big.of_u32(2863311530), N.Big.two_to(32)), N.Big.of_u32(2863311531))
  +p = P.Draft.pop_repeat(P.Draft.pop_repeat(P.Draft.push_repeat(P.Draft.push_repeat(fresh(gold()), big(3)), b)))
  C.big_eq(P.Draft.times(p), [1]) && P.Draft.is_refused(p)

# Nor when a chain with a repeat is appended in a repeat, with rounds or with messages only.
def k5() -> Bool:
  +chain = P.Draft.finish(P.Draft.pop_repeat(split(P.Draft.push_repeat(fresh(gold()), N.Big.two_to(32)))))
  +whole = P.Draft.finish(P.Draft.pop_repeat(P.Draft.append(P.Draft.push_repeat(fresh(gold()), N.Big.two_to(32)), chain)))
  +control = P.Draft.finish(P.Draft.pop_repeat(P.Draft.append(P.Draft.push_repeat(fresh(gold()), N.Big.two_to(31)), chain)))
  P.Planned.refused(whole) && P.Planned.holds(control) && C.big_eq(P.Planned.count(control), N.Big.two_to(63))

def k6() -> Bool:
  +items = P.Draft.finish(P.Draft.pop_repeat(P.Draft.file(P.Draft.push_repeat(fresh(gold()), N.Big.two_to(32)), "item", P.MsgHead{}, [1], [])))
  +many = P.Draft.finish(P.Draft.pop_repeat(P.Draft.append(P.Draft.push_repeat(fresh(gold()), N.Big.two_to(32)), items)))
  P.Planned.holds(items) && Nat.is_eq(nrounds(items), 0n) && P.Planned.refused(many)

# A chain priced under another setting is refused; under the same it holds; a refusal is carried.
def k7() -> Bool:
  +weaker = with_target(gold(), 64)
  +chain = P.Draft.finish(line(fresh(weaker), "priced at half the target"))
  +whole = P.Draft.finish(P.Draft.append(fresh(gold()), chain))
  +same = P.Draft.finish(P.Draft.append(fresh(weaker), chain))
  +carries = P.Draft.finish(P.Draft.append(fresh(gold()), P.Draft.finish(P.Draft.refuse(fresh(gold()), "made to fail"))))
  P.Planned.refused(whole) && has(P.Planned.why_not(whole), "another setting") && P.Planned.holds(same) &&
    String.eq(P.Planned.why_not(carries), "made to fail")

# why_not names the failing round by number and label.
def k8() -> Bool:
  +q = P.Draft.finish(line(seal(fresh(with_target(gold(), 400)), "a round that holds"), "too weak"))
  U32.is_eq(cause(q), 2) && String.starts_with(P.Planned.why_not(q), "round 2, ") && has(P.Planned.why_not(q), "too weak")

def dist(+a: U32, +b: U32, +c: U32, +d: U32) -> P.TableDistances:
  P.TableDistances{big(a), big(b), big(c), big(d)}

# refuse("") refuses too; TableDistances compares each of its four numbers.
def k9() -> Bool:
  +p = P.Draft.refuse(fresh(gold()), "")
  +d = dist(1, 2, 3, 4)
  P.Draft.is_refused(p) && U32.is_eq(cause(P.Draft.finish(p)), 1) && String.eq(P.Draft.refused(p), "refused, and the caller gave no reason") &&
    P.TableDistances.eq(d, dist(1, 2, 3, 4)) && Bool.not(P.TableDistances.eq(d, dist(9, 2, 3, 4))) &&
    Bool.not(P.TableDistances.eq(d, dist(1, 9, 3, 4))) && Bool.not(P.TableDistances.eq(d, dist(1, 2, 9, 4))) &&
    Bool.not(P.TableDistances.eq(d, dist(1, 2, 3, 9)))

def kind_is.of(m: Maybe<&2, C.RoundKind>, +k: U32) -> Bool:
  match m:
    case Some{x}: U32.is_eq(C.RoundKind.number(x), k)
    case None{}: False{}

def kind_is(+name: String, +k: U32) -> Bool:
  kind_is.of(P.kind_of_round(name), k)

# kind_of_round's table, its aliases and a name outside it; names_of_the_format.
def k10() -> Bool:
  kind_is(P.R_LKP_PLANES(), 1) && kind_is(P.R_FOREST_POINT(), 1) && kind_is("SEAL", 6) && kind_is("RECORD", 7) &&
    kind_is("SEND seed", 3) && kind_is("RNG", 5) && kind_is("LINK", 4) && kind_is("PSC epsilon", 2) && kind_is("REPLY", 0) &&
    Maybe.is_none(&2, C.RoundKind, P.kind_of_round("nope")) &&
    P.Planned.names_of_the_format(P.Draft.finish(line(fresh(gold()), ""))) &&
    Bool.not(P.Planned.names_of_the_format(P.Draft.finish(P.Draft.close_none(fresh(gold()), "custom", ""))))

def priced(+p: P.Priced, +e: N.Real) -> P.PlanRound:
  P.PlanRound.with_error(P.PlanRound.with_priced(P.PlanRound.none(), p), e)

# word_fault's four faults, and none.
def k11() -> Bool:
  +one = N.Real.one()
  +zero = N.Real.of_big([])
  +draws = P.PlanRound.with_draw_positions(priced(P.PricedSetting{}, zero), [3])
  +said = P.PlanRound.with_rows(priced(P.PricedSetting{}, one), [2])
  String.starts_with(P.PlanRound.word_fault(draws), "a round that draws positions") &&
    String.is_empty(P.PlanRound.word_fault(P.PlanRound.with_priced(draws, P.PricedCallers{}))) &&
    String.starts_with(P.PlanRound.word_fault(priced(P.PricedNothing{}, one)), "a round with an error is said to be priced from nothing") &&
    String.starts_with(P.PlanRound.word_fault(said), "a round that is priced from the setting") &&
    String.starts_with(P.PlanRound.word_fault(priced(P.PricedAsSaid{}, one)), "a round that is priced from what the plan says") &&
    String.is_empty(P.PlanRound.word_fault(P.PlanRound.with_priced(said, P.PricedAsSaid{}))) &&
    String.is_empty(P.PlanRound.word_fault(P.PlanRound.none()))

# most_words: 6 * 3 * (2 + 1) + 5 + ceil(33 / 32) + 4 for a seal.
def k12() -> Bool:
  +r = P.PlanRound.with_draw_trits(P.PlanRound.with_draw_positions(P.PlanRound.with_draw_nonzero(P.PlanRound.with_draw_E(P.PlanRound.with_kind(P.PlanRound.none(), C.KindSeal{}), [2]), [1]), [5]), [33])
  C.big_eq(P.most_words(r, 3), big(65)) && C.big_eq(P.most_words(P.PlanRound.with_kind(r, C.KindBits{}), 3), big(61))

# A BLK_REQUIRE ends the C++ process; here it gives CauseEnded with its text.
def k13() -> Bool:
  +empty = P.Draft.finish(first(P.Draft.close(fresh(gold()), "X", C.KindEmpty{}, C.ErrField{}, C.exact(0), P.PricedNothing{}, P.PlanRound.none())))
  +pop = P.Draft.finish(P.Draft.pop_repeat(fresh(gold())))
  +kind = P.Draft.finish(P.Draft.close_none(fresh(gold()), P.R_LINE(), ""))
  U32.is_eq(cause(empty), 5) && String.eq(P.Planned.why_not(empty), "Plan: close() is for a verifier's message that is not empty") &&
    String.eq(P.Planned.why_not(pop), "Plan: pop_repeat without push_repeat") &&
    String.eq(P.Planned.why_not(kind), "Plan: a round of the format is planned with another kind than its name's")

# The Cursor's guards: a plan that does not hold, another field, a repeat, a wrong name, the end; a
# RECORD round is skipped.
def k14() -> Bool:
  +bad = P.Draft.finish(P.Draft.refuse(fresh(gold()), "no"))
  +m61 = P.Draft.finish(line(fresh(C.setting_m61()), ""))
  +rep = P.Draft.finish(P.Draft.pop_repeat(line(P.Draft.push_repeat(fresh(gold()), big(2)), "")))
  +rec = P.PlanRound.with_kind(P.PlanRound.with_name(P.PlanRound.none(), P.R_RECORD()), C.KindRecord{})
  +two = P.Draft.finish(line(P.Draft.enter(line(fresh(gold()), "1"), rec), "2"))
  +c = step_cursor(P.Cursor.make(two))
  +s1 = P.Cursor.next_round(c, P.R_LINE())
  +s2 = P.Cursor.next_round(step_cursor(s1), P.R_LINE())
  String.starts_with(step_end(P.Cursor.make(bad)), "Cursor: the parameters are not admitted") &&
    String.eq(step_end(P.Cursor.make(m61)), "Cursor: the plan's errors were reckoned over another field than this build's") &&
    String.eq(step_end(P.Cursor.next_round(step_cursor(P.Cursor.make(rep)), P.R_LINE())), "Cursor: a plan with repeats cannot be run") &&
    String.eq(step_end(P.Cursor.next_round(c, P.R_SEAL())), "Cursor: the round that is run is not the next planned one") &&
    String.eq(step_place(s1), "1") && String.eq(step_place(s2), "2") && P.Cursor.at_end(step_cursor(s2)) &&
    String.eq(step_end(P.Cursor.next_round(step_cursor(s2), P.R_LINE())), "Cursor: a round is run after the last planned one")

def said_group(+m: U32) -> P.PricedGroup:
  P.PricedGroup{P.PricedCode.none(), P.PricedCode.none(), 0, 0, [1], True{}, 0, big(m)}

def said_round(+m: U32) -> P.PlanRound:
  P.PlanRound.with_group(P.PlanRound.none(), said_group(m))

def fold(+d: P.Draft, +m: U32) -> P.Draft:
  first(P.Draft.close(d, P.R_FOLD_ROUND(), C.KindAlgebraic{}, C.ErrField{}, C.exact(0), P.PricedAsSaid{}, said_round(m)))

# Two rounds on the same two codes priced at two distances: TWO_DISTANCES; at one, the plan holds.
def k15() -> Bool:
  +two = P.Draft.finish(fold(fold(fresh(gold()), 3), 4))
  +one = P.Draft.finish(fold(fold(fresh(gold()), 3), 3))
  U32.is_eq(cause(two), 4) && String.starts_with(P.Planned.why_not(two), "round 2, FOLD round: priced at another distance") && P.Planned.holds(one)

def worked_out(p: P.Draft & U32) -> Bool:
  (wd, bits) = p
  U32.is_eq(bits, 20) && String.eq(P.Draft.refused(wd), "round LINE: more work bits than the target or the nonce has room for")

# A repeat of 0 times, a formula outside its range, more work bits than the target.
def k16() -> Bool:
  +zero = P.Draft.push_repeat(fresh(gold()), [])
  +bad = first(P.Draft.close(fresh(gold()), P.R_LINE(), C.KindAlgebraic{}, C.ErrField{}, N.Bound.failed(), P.PricedSetting{}, P.PlanRound.none()))
  +worked = C.Setting.set_work(with_target(gold(), 20), C.ErrField{}, C.ScopeRequest{}, 20)
  String.eq(P.Draft.refused(zero), "a repeat of 0 times") && String.eq(P.Draft.refused(bad), "round LINE: a formula was asked outside its range") &&
    worked_out(P.Draft.close(fresh(worked), P.R_LINE(), C.KindAlgebraic{}, C.ErrField{}, C.exact(0), P.PricedNothing{}, P.PlanRound.none()))

# Parts, sizes and the nonce: file sizes by part and repeat; a round with work files its nonce.
def k17() -> Bool:
  +worked = C.Setting.set_work(gold(), C.ErrField{}, C.ScopeRequest{}, 10)
  +d = P.Draft.file(P.Draft.push_repeat(P.Draft.begin_part(P.Draft.file(fresh(worked), "a", P.MsgHead{}, big(100), []), "key"), big(3)), "b", P.MsgHead{}, big(7), [])
  +q = P.Draft.finish(first(P.Draft.close(P.Draft.pop_repeat(d), P.R_LINE(), C.KindAlgebraic{}, C.ErrField{}, C.exact(0), P.PricedNothing{}, P.PlanRound.none())))
  C.big_eq(P.Planned.size_of(q, 0), big(100)) && C.big_eq(P.Planned.size_of(q, 1), big(29)) &&
    Maybe.is_some(&2, U32, P.Planned.part_index(q, "key")) && Maybe.is_none(&2, U32, P.Planned.part_index(q, "entry")) &&
    Nat.is_eq(nmessages(q), 3n)

def checks() -> List<&2, Bool>:
  [k1(), k2(), k3(), k4(), k5(), k6(), k7(), k8(), k9(), k10(), k11(), k12(), k13(), k14(), k15(), k16(), k17()]

def show(xs: List<&2, Bool>) -> String:
  match xs:
    case Nil{}:
      ""
    case x <> rest:
      U32.show(Bool.to_u32(x)) ++ show(rest)

def main() -> IO(Unit):
  IO.print(show(checks()))
#|11111111111111111
