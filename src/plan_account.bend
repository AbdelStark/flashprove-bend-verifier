import Base
import ./plan_numbers.bend as N
import ./plan_codes.bend as C
import ./plan_plans.bend as P

# The soundness accounting of a plan: a port of the pinned blocks/numbers/accounting.h's `account`,
# its exact part. The fields that only feed printed figures (doubles: the groups' bits, `near`, the
# sums' bits, the smallness test's union bound, `lists`) are not ported; `maxima` adds what
# scripts/accounting-profile.inc exports for the bundled files: each work's largest round error.

# Accounting. closeness_third / closeness_johnson: `closeness[0]` and `closeness[1]`.
type Accounting is Data:
  Accounting{formed: Bool, holds: Bool, needs_work: Bool, refused: String, why_not: String, target: U32,
    digest_bits: U32, rounds: N.Big, queries: N.Big, planned_calls: N.Big, worst: String, by_work: N.Big,
    closeness_third: N.Big, closeness_johnson: N.Big, on_a_word: N.Big, maxima: List<&2, Maximum>}

# The largest whole error of the rounds with `work` bits of proof of work.
type Maximum is Data:
  Maximum{work: U32, error: N.Real}

# What the loop over the rounds carries; `worst` is the round with the largest error, work counted.
type Acc is Data:
  Acc{holds: Bool, needs_work: Bool, rounds: N.Big, queries: N.Big, calls: N.Big, by_work: N.Big,
    third: N.Big, johnson: N.Big, on_a_word: N.Big, formed: Bool, worst: Maybe<&2, P.PlanRound>,
    maxima: List<&2, Maximum>}

def name_of(+r: P.PlanRound) -> String:
  +place = P.PlanRound.place(r)
  Bool.pick(String, String.is_empty(place), P.PlanRound.name(r), P.PlanRound.name(r) ++ " (" ++ place ++ ")")

def ceil_div(+a: N.Big, +b: N.Big) -> N.Big:
  P.quot(P.add64(a, N.Big.sub(b, [1])), b)

# The round's compression-function calls (accounting.h, the comment above `planned_calls`).
def calls.words(over: Bool, +words: N.Big, +free: N.Big) -> N.Big:
  match over:
    case True{}: P.quot(P.add64(N.Big.sub(words, free), P.big(7)), P.big(8))
    case False{}: []

def calls_of(+s: C.Setting, +r: P.PlanRound) -> N.Big:
  C.Setting{_, _, +degree, _, _, _, _, _, _, _, +block, _, +extra, +free_words, _, _, _, _, _} = s
  +words = P.add64(P.add64(P.mul64(P.PlanRound.draw_E(r), P.big(degree)), P.PlanRound.draw_positions(r)),
    P.quot(P.add64(P.PlanRound.draw_trits(r), P.big(31)), P.big(32)))
  +free = Bool.pick(N.Big, U32.is_zero(P.PlanRound.work_bits(r)), P.big(free_words), [])
  +hashed = ceil_div(P.add64(P.PlanRound.message_bytes(r), P.big(extra)), P.big(block))
  P.mul64(P.PlanRound.count(r), P.add64(hashed, calls.words(C.big_lt(free, words), words, free)))

def maxima.put(xs: List<&2, Maximum>, +w: U32, +e: N.Real) -> List<&2, Maximum>:
  match xs:
    case []:
      [Maximum{w, e}]
    case +x <> +rest:
      Maximum{+xw, +xe} = x
      +deeper = maxima.put(rest, w, e)
      Bool.pick(List<&2, Maximum>, U32.is_lt(w, xw), Maximum{w, e} <> Maximum{xw, xe} <> rest,
        Bool.pick(List<&2, Maximum>, U32.is_eq(w, xw), Maximum{xw, Bool.pick(N.Real, N.Real.lt(xe, e), e, xe)} <> rest,
          Maximum{xw, xe} <> deeper))

def charged(+s: C.Setting, +r: P.PlanRound, +unit: N.Real) -> N.Real:
  N.Real.mul(P.whole_error(s, r, unit), N.Real{[1], U32.sub(0, P.PlanRound.work_bits(r))}, True{})

def worst.pick(w: Maybe<&2, P.PlanRound>, +s: C.Setting, +r: P.PlanRound, +unit: N.Real) -> Maybe<&2, P.PlanRound>:
  match w:
    case None{}: Some{r}
    case Some{+x}: Bool.pick(Maybe<&2, P.PlanRound>, N.Real.lt(charged(s, x, unit), charged(s, r, unit)), Some{r}, Some{x})

# The part of the loop for a round with an error above 0.
def round.error(zero: Bool, +s: C.Setting, +unit: N.Real, +r: P.PlanRound, +e: N.Real, a: Acc) -> Acc:
  match zero:
    case True{}:
      a
    case False{}:
      Acc{+holds, +needs, rounds, queries, calls, +by_work, +third, +johnson, words, _, +worst, +maxima} = a
      +count = P.PlanRound.count(r)
      +held = P.holds(s, r, unit)
      +above = Bool.not(N.Real.le(e, N.Real{[1], U32.sub(0, P.Setting.target(s))}))
      +close = U32.is_eq(C.ErrorKind.index(P.PlanRound.why(r)), 2)
      +johnsonish = Bool.not(C.Source.is_third(P.PlanRound.rests(r)))
      Acc{holds && held, needs || above, rounds, queries, calls,
        Bool.pick(N.Big, above, P.add64(by_work, count), by_work),
        Bool.pick(N.Big, close && Bool.not(johnsonish), P.add64(third, count), third),
        Bool.pick(N.Big, close && johnsonish, P.add64(johnson, count), johnson),
        words, True{}, worst.pick(worst, s, r, unit), maxima.put(maxima, P.PlanRound.work_bits(r), e)}

def round.add(+s: C.Setting, +unit: N.Real, +r: P.PlanRound, a: Acc) -> Acc:
  Acc{+holds, needs, +rounds, +queries, +calls, by_work, third, johnson, +words, formed, worst, maxima} = a
  +count = P.PlanRound.count(r)
  +callers = U32.is_eq(P.Priced.index(P.PlanRound.priced(r)), 4)
  +empty = U32.is_zero(C.RoundKind.number(P.PlanRound.kind(r)))
  +e = P.whole_error(s, r, unit)
  round.error(N.Real.zero(e), s, unit, r, e,
    Acc{holds && String.is_empty(P.PlanRound.word_fault(r)), needs, P.add64(rounds, count),
      Bool.pick(N.Big, empty, queries, P.add64(queries, count)), P.add64(calls, calls_of(s, r)), by_work, third, johnson,
      Bool.pick(N.Big, callers, P.add64(words, count), words), formed, worst, maxima})

def round.in(mine: Bool, +s: C.Setting, +unit: N.Real, +r: P.PlanRound, a: Acc) -> Acc:
  match mine:
    case True{}: round.add(s, unit, r, a)
    case False{}: a

def mine(part: Maybe<&2, U32>, +at: U32) -> Bool:
  match part:
    case None{}: True{}
    case Some{p}: U32.is_eq(p, at)

def rounds.go(rs: List<&2, P.PlanRound>, +s: C.Setting, +unit: N.Real, +part: Maybe<&2, U32>, a: Acc) -> Acc:
  match rs:
    case []: a
    case +r <> rest: rounds.go(rest, s, unit, part, round.in(mine(part, P.PlanRound.part(r)), s, unit, r, a))

def messages.go(ms: List<&2, P.PlanMessage>, +part: Maybe<&2, U32>, +acc: N.Big) -> N.Big:
  match ms:
    case []: acc
    case +m <> rest:
      +more = P.mul64(P.PlanMessage.hash_calls(m), P.PlanMessage.count(m))
      messages.go(rest, part, Bool.pick(N.Big, mine(part, P.PlanMessage.part(m)), P.add64(acc, more), acc))

def worst.name(w: Maybe<&2, P.PlanRound>) -> String:
  match w:
    case None{}: ""
    case Some{r}: name_of(r)

def account.of(a: Acc, +p: P.Planned, +s: C.Setting, +refused: Bool, +part: Maybe<&2, U32>) -> Accounting:
  Acc{+holds, needs, rounds, queries, calls, by_work, third, johnson, words, formed, worst, maxima} = a
  Accounting{formed, holds, needs, Bool.pick(String, refused, P.Planned.why_not(p), ""),
    Bool.pick(String, holds, "", P.Planned.why_not(p)), P.Setting.target(s), U32.mul(8, P.Setting.digest_bytes(s)),
    rounds, queries, messages.go(P.Planned.messages(p), part, calls), worst.name(worst), by_work, third, johnson, words, maxima}

# account(p, part): `part` None is the whole plan (part < 0 in the C++).
def account(+p: P.Planned, +part: Maybe<&2, U32>) -> Accounting:
  +s = P.Planned.set(p)
  +refused = U32.is_eq(P.Cause.index(P.Planned.cause(p)), 1)
  +unit = P.capped(s)
  account.of(rounds.go(P.Planned.rounds(p), s, unit, part, Acc{Bool.not(refused), False{}, [], [], [], [], [], [], [], False{}, None{}, []}), p, s, refused, part)
