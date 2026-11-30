import Base
import ./plan_numbers.bend as N

# The planner's settings and code formulas (FORMAT 8.4): a port of the pinned
# blocks/numbers/setting.h and blocks/numbers/codes.h, on the number layer of plan_numbers.bend.
# Each def names the C++ function it ports. A u64 of the C++ is a Big here. Results agree with the
# C++ bit for bit (tests/plan_codes_random.bend against scripts/plan-codes-reference.cpp).

# --- setting.h

# RoundKind; `RoundKind.number` is the fixed number of each kind.
type RoundKind is Data:
  KindEmpty{}
  KindAlgebraic{}
  KindEpsilon{}
  KindSeed{}
  KindPositions{}
  KindBits{}
  KindSeal{}
  KindRecord{}

def RoundKind.number(k: RoundKind) -> U32:
  match k:
    case KindEmpty{}: 0
    case KindAlgebraic{}: 1
    case KindEpsilon{}: 2
    case KindSeed{}: 3
    case KindPositions{}: 4
    case KindBits{}: 5
    case KindSeal{}: 6
    case KindRecord{}: 7

# ErrorKind
type ErrorKind is Data:
  ErrField{}
  ErrSample{}
  ErrCloseness{}
  ErrQuery{}
  ErrSmall{}
  ErrZero{}

def ErrorKind.index(k: ErrorKind) -> U32:
  match k:
    case ErrField{}: 0
    case ErrSample{}: 1
    case ErrCloseness{}: 2
    case ErrQuery{}: 3
    case ErrSmall{}: 4
    case ErrZero{}: 5

# CountSource
type Source is Data:
  CountThird{}
  CountJohnson{}

def Source.is_third(s: Source) -> Bool:
  match s:
    case CountThird{}: True{}
    case CountJohnson{}: False{}

# Scope
type Scope is Data:
  ScopeRequest{}
  ScopeShared{}
  ScopeOnce{}

def Scope.index(s: Scope) -> U32:
  match s:
    case ScopeRequest{}: 0
    case ScopeShared{}: 1
    case ScopeOnce{}: 2

# Setting. `work` holds work[ErrorKind][Scope] row by row, 18 entries.
type Setting is Data:
  Setting{field_name: String, p: N.Big, degree: U32, circle: Bool, f_bytes: U32, e_bytes: U32,
    digest_bytes: U32, salt_bytes: U32, nonce_bytes: U32, position_bytes: U32, hash_block_bytes: U32,
    label_bytes: U32, chain_extra_bytes: U32, chain_free_words: U32, target: U32, instances: N.Big,
    samples: U32, saved_coefficient: Bool, work: List<&2, U32>}

def Setting.make(name: String, +p: N.Big, +circle: Bool) -> Setting:
  Setting{name, p, 3, circle, 8, 24, 32, 40, 8, 0, 128, 16, 32, 4, 128, [1], 1, True{},
    List.replicate(U32, 18n, 0)}

# setting_m61: p = 2^61 - 1, circle codes; only the tests use it.
def setting_m61() -> Setting:
  Setting.make("2^61 - 1", N.Big.sub(N.Big.two_to(61), [1]), True{})

# setting_goldilocks: p = 2^64 - 2^32 + 1, plain Reed-Solomon codes.
def setting_goldilocks() -> Setting:
  Setting.make("2^64 - 2^32 + 1", N.Big.add(N.Big.sub(N.Big.two_to(64), N.Big.two_to(32)), [1]), False{})

def Setting.circle(s: Setting) -> Bool:
  Setting{_, _, _, c, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = s
  c

def Setting.samples(s: Setting) -> U32:
  Setting{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, n, _, _} = s
  n

# Setting::card_E
def Setting.card_E(s: Setting) -> N.Big:
  Setting{_, p, d, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = s
  N.Big.pow(p, d)

def nth(xs: List<&2, U32>, i: Nat) -> U32:
  match xs i:
    case Nil{} _: 0
    case x <> _ 0n: x
    case _ <> rest 1n+j: nth(rest, j)

def put(xs: List<&2, U32>, i: Nat, +v: U32) -> List<&2, U32>:
  match xs i:
    case Nil{} _: []
    case _ <> rest 0n: v <> rest
    case x <> rest 1n+j: x <> put(rest, j, v)

def work_index(k: ErrorKind, s: Scope) -> Nat:
  U32.to_nat(U32.add(U32.mul(ErrorKind.index(k), 3), Scope.index(s)))

# Setting::work_of
def Setting.work_of(s: Setting, k: ErrorKind, sc: Scope) -> U32:
  Setting{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, w} = s
  nth(w, work_index(k, sc))

# Setting::set_work
def Setting.set_work(s: Setting, k: ErrorKind, sc: Scope, +bits: U32) -> Setting:
  Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, t, u, v, x, w} = s
  Setting{a, b, c, d, e, f, g, h, i, j, l, m, n, o, t, u, v, x, put(w, work_index(k, sc), bits)}

# --- codes.h

def big_eq(a: N.Big, b: N.Big) -> Bool:
  Cmp.is_eq(N.Big.cmp(a, b))

def big_lt(a: N.Big, b: N.Big) -> Bool:
  Cmp.is_lt(N.Big.cmp(a, b))

def big_le(a: N.Big, b: N.Big) -> Bool:
  Bool.not(Cmp.is_gt(N.Big.cmp(a, b)))

def big_zero(a: N.Big) -> Bool:
  List.is_empty(&2, U32, a)

def big_max(+a: N.Big, +b: N.Big) -> N.Big:
  Bool.pick(N.Big, big_lt(a, b), b, a)

# x - 1 for x > 0, and 0 at 0.
def dec.if(zero: Bool, +x: N.Big) -> N.Big:
  match zero:
    case True{}: []
    case False{}: N.Big.sub(x, [1])

def dec(+x: N.Big) -> N.Big:
  dec.if(big_zero(x), x)

# A u64 of the C++: the low 64 bits.
def u64(xs: N.Big) -> N.Big:
  N.Big.norm(List.take(&2, U32, xs, 2n))

# Bound(u64): exact, without the cut of Bound(Big).
def exact(+x: U32) -> N.Bound:
  N.Bound.of_real(N.Real{N.Big.of_u32(x), 0})

# ceil_log2 (base.h): the smallest a with 2^a >= v; 0 for v <= 1.
def ceil_log2(+v: N.Big) -> U32:
  N.Big.bits(dec(v))

type CodeSize is Data:
  CodeSize{name: String, log_n: U32, ell: N.Big, r: N.Big, over_E: Bool}

# CodeSize::n
def CodeSize.n(c: CodeSize) -> N.Big:
  CodeSize{_, l, _, _, _} = c
  N.Big.two_to(l)

# CodeSize::coordinates
def CodeSize.coordinates(c: CodeSize) -> N.Big:
  CodeSize{_, _, ell, r, _} = c
  N.Big.add(ell, r)

def circle_dim(+ell: N.Big, +r: N.Big) -> N.Big:
  +step = N.Big.two_to(ceil_log2(r))
  +up = N.Big.sub(N.Big.add(ell, step), [1])
  N.Big.add(N.Big.mul(Pair.fst(N.Big, N.Big, N.Big.divmod(up, step)), step), r)

# CodeSize::dim
def CodeSize.dim(s: Setting, c: CodeSize) -> N.Big:
  CodeSize{_, _, +ell, +r, _} = c
  Bool.pick(N.Big, Setting.circle(s) && Bool.not(big_zero(r)), circle_dim(ell, r), N.Big.add(ell, r))

# CodeSize::k; dim - 1 wraps to 2^64 - 1 at dim 0, as the C++ u64 does.
def CodeSize.k(+s: Setting, +c: CodeSize) -> N.Big:
  +d = CodeSize.dim(s, c)
  Bool.pick(N.Big, Setting.circle(s), d,
    Bool.pick(N.Big, big_zero(d), N.Big.sub(N.Big.two_to(64), [1]), dec(d)))

# hidden_positions
def hidden_positions(+s: Setting, c: CodeSize) -> N.Big:
  CodeSize{_, _, _, +r, _} = c
  Bool.pick(N.Big, Setting.circle(s) && Bool.not(big_zero(r)) && U32.is_zero(U32.and(N.Big.head(r), 1)),
    dec(r), r)

# tail_for
def tail_for(+s: Setting, +t: N.Big) -> N.Big:
  Bool.pick(N.Big, Setting.circle(s) && Bool.not(big_zero(t)) && U32.is_zero(U32.and(N.Big.head(t), 1)),
    N.Big.add(t, [1]), t)

# Code (Word in codes.h): a length 2^log_n and the k of the formulas.
type Code is Data:
  Code{log_n: U32, k: N.Big}

def Code.n(w: Code) -> N.Big:
  Code{l, _} = w
  N.Big.two_to(l)

def Code.k(w: Code) -> N.Big:
  Code{_, k} = w
  k

# word_of
def word_of(+s: Setting, +c: CodeSize) -> Code:
  CodeSize{_, l, _, _, _} = c
  Code{l, CodeSize.k(s, c)}

def repeated.if(short: Bool, +s: Setting, +c: CodeSize, +log_n: U32, +l: U32) -> Code:
  match short:
    case True{}: word_of(s, c)
    case False{}: Code{log_n, u64(N.Big.shl(CodeSize.k(s, c), U32.sub(log_n, l)))}

# repeated
def repeated(+s: Setting, +c: CodeSize, +log_n: U32) -> Code:
  CodeSize{_, +l, _, _, _} = c
  repeated.if(U32.is_le(log_n, l), s, c, log_n, l)

# rho_of
def rho_of(+w: Code) -> N.Bound:
  N.Bound.ratio(Code.k(w), Code.n(w))

# Proximity: agree = 1 - delta; eta and m for JOHNSON; count; list, an integer bound on the list size.
type Proximity is Data:
  Proximity{agree: N.Bound, delta: N.Bound, eta: N.Bound, m: N.Big, from_m: Bool, source: Source,
    count: N.Bound, list: N.Big}

# Proximity(): bad.
def Proximity.none() -> Proximity:
  Proximity{N.Bound.failed(), N.Bound.failed(), N.Bound.of_real(N.Real{[], 0}), [], False{}, CountJohnson{},
    N.Bound.failed(), [1]}

# Proximity::bad
def Proximity.bad(x: Proximity) -> Bool:
  Proximity{a, d, _, _, _, _, c, _} = x
  N.Bound.bad(a) || N.Bound.bad(d) || N.Bound.bad(c)

# johnson_list: the bad flag it sets, and the list size (1 when bad).
def johnson_list.of(l: N.Bound) -> Bool & N.Big:
  N.Bound{_, hi, +bad} = l
  (bad, Bool.pick(N.Big, bad, [1], N.Real.floor(hi)))

def johnson_list(+agree: N.Bound, +lambda: N.Bound) -> Bool & N.Big:
  johnson_list.of(N.Bound.div(N.Bound.sub(agree, lambda), N.Bound.sub(N.Bound.mul(agree, agree), lambda)))

# johnson_count; M is m + 1/2.
def johnson_count(+w: Code, +rho: N.Bound, +delta: N.Bound, +m: N.Big) -> N.Bound:
  +M = N.Bound.ratio(N.Big.add(N.Big.mul([2], m), [1]), [2])
  +root = N.Bound.sqrt(rho)
  +top = N.Bound.add(N.Bound.mul(exact(2), N.Bound.pow(M, 5)), N.Bound.mul(N.Bound.mul(N.Bound.mul(exact(3), M), delta), rho))
  +below = N.Bound.mul(N.Bound.mul(exact(3), rho), root)
  N.Bound.add(N.Bound.mul(N.Bound.div(top, below), N.Bound.of_big(Code.n(w))), N.Bound.div(M, root))

# johnson: the code at the distance that m gives, 1 - delta = sqrt(rho) (1 + 1/m).
def johnson.end(+agree: N.Bound, +delta: N.Bound, +eta: N.Bound, +m: N.Big, +early: Bool, +count: N.Bound, jl: Bool & N.Big) -> Proximity:
  (lbad, list) = jl
  Proximity{agree, delta, eta, m, True{}, CountJohnson{}, Bool.pick(N.Bound, early || lbad, N.Bound.failed(), count), list}

def johnson(+w: Code, +m: N.Big) -> Proximity:
  +rho = rho_of(w)
  +root = N.Bound.sqrt(rho)
  +eta = N.Bound.div(root, N.Bound.of_big(m))
  +agree = N.Bound.add(root, eta)
  +delta = N.Bound.sub(exact(1), agree)
  +early = big_lt(m, [3]) || big_le(Code.n(w), Code.k(w))
  johnson.end(agree, delta, eta, m, early, johnson_count(w, rho, delta, m), johnson_list(agree, rho))

def johnson_at(+s: Setting, +c: CodeSize, +m: N.Big) -> Proximity:
  johnson(word_of(s, c), m)

def fits_u64(x: N.Big) -> Bool:
  Nat.is_le(List.length(&2, U32, x), 2n)

def zero_bound() -> N.Bound:
  N.Bound.of_real(N.Real{[], 0})

def at_listed(+agree: N.Bound, +delta: N.Bound, +eta: N.Bound, +m: N.Big, +count: N.Bound, jl: Bool & N.Big) -> Proximity:
  (lbad, list) = jl
  Proximity{agree, delta, eta, m, False{}, CountJohnson{}, Bool.pick(N.Bound, lbad, N.Bound.failed(), count), list}

def at_list.if(near: Bool, +agree: N.Bound, +delta: N.Bound, +eta: N.Bound, +rho: N.Bound, +m: N.Big, +count: N.Bound) -> Proximity:
  match near:
    case True{}:
      Proximity{agree, delta, eta, m, False{}, CountJohnson{}, count, [1]}
    case False{}:
      at_listed(agree, delta, eta, m, count, johnson_list(agree, rho))

def at_johnson_q.if(fail: Bool, +w: Code, +agree: N.Bound, +delta: N.Bound, +eta: N.Bound, +rho: N.Bound, +up: N.Big) -> Proximity:
  match fail:
    case True{}:
      Proximity{agree, delta, eta, [], False{}, CountJohnson{}, N.Bound.failed(), [1]}
    case False{}:
      +m = big_max(up, [3])
      +n = N.Bound.of_big(Code.n(w))
      +d = N.Bound.of_big(N.Big.sub(Code.n(w), Code.k(w)))
      at_list.if(N.Bound.surely_lt(N.Bound.mul(N.Bound.mul(exact(2), delta), n), d), agree, delta, eta, rho, m,
        johnson_count(w, rho, delta, m))

# at_distance, the JOHNSON branch past the slack's quotient q = sqrt(rho) / eta.
def at_johnson_q(+w: Code, +agree: N.Bound, +delta: N.Bound, +eta: N.Bound, +rho: N.Bound, q: N.Bound) -> Proximity:
  N.Bound{_, qhi, qbad} = q
  +up = N.Real.ceil(qhi)
  at_johnson_q.if(qbad || Bool.not(fits_u64(up)), w, agree, delta, eta, rho, up)

def at_range.if(third: Bool, +w: Code, +agree: N.Bound, +delta: N.Bound, +errors: N.Big) -> Proximity:
  match third:
    case True{}:
      Proximity{agree, delta, zero_bound(), [], False{}, CountThird{}, N.Bound.of_big(N.Big.add(errors, [1])), [1]}
    case False{}:
      +rho = rho_of(w)
      +root = N.Bound.sqrt(rho)
      +eta = N.Bound.sub(agree, root)
      at_johnson_q(w, agree, delta, eta, rho, N.Bound.div(root, eta))

def at_range(+w: Code, +agree: N.Bound, +delta: N.Bound, dn: N.Bound) -> Proximity:
  N.Bound{_, dnhi, _} = dn
  +errors = N.Real.floor(dnhi)
  at_range.if(big_lt(N.Big.mul([3], errors), N.Big.sub(Code.n(w), Code.k(w))), w, agree, delta, errors)

def at_delta.if(bad: Bool, +w: Code, +agree: N.Bound, +delta: N.Bound) -> Proximity:
  match bad:
    case True{}:
      Proximity{agree, delta, zero_bound(), [], False{}, CountJohnson{}, N.Bound.failed(), [1]}
    case False{}:
      at_range(w, agree, delta, N.Bound.mul(delta, N.Bound.of_big(Code.n(w))))

def at_distance.if(bad: Bool, +w: Code, +agree: N.Bound) -> Proximity:
  match bad:
    case True{}:
      Proximity.none()
    case False{}:
      +delta = N.Bound.sub(exact(1), agree)
      at_delta.if(N.Bound.bad(delta), w, agree, delta)

# at_distance: the code at the distance 1 - agree, counted by THIRD, else JOHNSON.
def at_distance(+w: Code, +agree: N.Bound) -> Proximity:
  at_distance.if(N.Bound.bad(agree) || big_le(Code.n(w), Code.k(w)), w, agree)

def at_distance_of(+s: Setting, +c: CodeSize, +agree: N.Bound) -> Proximity:
  at_distance(word_of(s, c), agree)

# mca_error
def mca_error(+s: Setting, x: Proximity) -> N.Bound:
  Proximity{_, _, _, _, _, src, +count, list} = x
  +a = Bool.pick(N.Bound, Setting.circle(s) && Bool.not(Source.is_third(src)), N.Bound.add(count, N.Bound.of_big(list)), count)
  N.Bound.div(a, N.Bound.of_big(Setting.card_E(s)))

# agree^t, for t up to 2^32: Real::pow's squarings, with t = 2^32 written out since U32 stops below it.
def squares(k: Nat, +a: N.Real) -> N.Real:
  match k:
    case 0n: a
    case 1n+j: squares(j, N.Real.mul(a, a, True{}))

def pow_t.if(top: Bool, +a: N.Real, +t: N.Big) -> N.Real:
  match top:
    case True{}: N.Real.mul(N.Real.one(), squares(32n, a), True{})
    case False{}: N.Real.pow(a, N.Big.head(t), True{})

def positions.ok(+a: N.Real, +extra: N.Real, +goal: N.Real, +t: N.Big) -> Bool:
  N.Real.le(N.Real.add(pow_t.if(big_eq(t, N.Big.two_to(32)), a, t), extra, True{}), goal)

def mid(+lo: N.Big, +hi: N.Big) -> N.Big:
  N.Big.add(lo, N.Big.shr(N.Big.sub(hi, lo), 1))

def apart(+lo: N.Big, +hi: N.Big) -> Bool:
  big_lt([1], N.Big.sub(hi, lo))

# The bisection of `positions`: ok at hi, not at lo; `more` and `ok` are for lo, mid, hi.
def positions.search(k: Nat, more: Bool, ok: Bool, +a: N.Real, +extra: N.Real, +goal: N.Real, +lo: N.Big, +m: N.Big, +hi: N.Big) -> N.Big:
  match k more ok:
    case 0n _ _: hi
    case _ False{} _: hi
    case 1n+j True{} True{}:
      +m2 = mid(lo, m)
      positions.search(j, apart(lo, m), positions.ok(a, extra, goal, m2), a, extra, goal, lo, m2, m)
    case 1n+j True{} False{}:
      +m2 = mid(m, hi)
      positions.search(j, apart(m, hi), positions.ok(a, extra, goal, m2), a, extra, goal, m, m2, hi)

def positions.bisect(+a: N.Real, +extra: N.Real, +goal: N.Real, +lo: N.Big, +hi: N.Big) -> N.Big:
  +m = mid(lo, hi)
  positions.search(40n, apart(lo, hi), positions.ok(a, extra, goal, m), a, extra, goal, lo, m, hi)

# The doubling of `positions`: `over` says hi passed 2^32, `ok` is for hi.
def positions.grow(k: Nat, over: Bool, ok: Bool, +a: N.Real, +extra: N.Real, +goal: N.Real, +hi: N.Big) -> N.Big:
  match k over ok:
    case 0n _ _: []
    case _ True{} _: []
    case _ False{} True{}: positions.bisect(a, extra, goal, N.Big.shr(hi, 1), hi)
    case 1n+j False{} False{}:
      +h2 = N.Big.shl(hi, 1)
      positions.grow(j, big_lt(N.Big.two_to(32), h2), positions.ok(a, extra, goal, h2), a, extra, goal, h2)

def positions.if(none: Bool, +a: N.Real, +extra: N.Real, +goal: N.Real) -> N.Big:
  match none:
    case True{}: []
    case False{}: positions.grow(40n, False{}, positions.ok(a, extra, goal, [1]), a, extra, goal, [1])

def positions.go(agree: N.Bound, +bits: U32, extra: N.Bound, +factor: N.Big) -> N.Big:
  N.Bound{_, +ahi, abad} = agree
  N.Bound{_, +ehi, ebad} = extra
  +goal = N.Real.div(N.Real{[1], U32.sub(0, bits)}, N.Real{factor, 0}, False{})
  positions.if(abad || ebad || Bool.not(N.Real.lt(ahi, N.Real.one())) || Bool.not(N.Real.lt(ehi, goal)), ahi, ehi, goal)

def positions.factor(zero: Bool, agree: N.Bound, +bits: U32, extra: N.Bound, +factor: N.Big) -> N.Big:
  match zero:
    case True{}: []
    case False{}: positions.go(agree, bits, extra, factor)

# positions: the smallest t with factor (agree^t + extra) <= 2^-bits, or one more; 0 if none up to 2^32.
def positions(agree: N.Bound, +bits: U32, extra: N.Bound, +factor: N.Big) -> N.Big:
  positions.factor(big_zero(factor), agree, bits, extra, factor)

# positions(agree, bits): no other error, one instance.
def positions_of(+agree: N.Bound, +bits: U32) -> N.Big:
  positions(agree, bits, exact(0), [1])

# largest_m is ported with its callers in blocks.h: Bend's closures are affine and a template
# cannot be generic over the predicate's context, so each caller instantiates the search.

# powers_error
def powers_error(+s: Setting, +rows: N.Big) -> N.Bound:
  N.Bound.ratio(dec(rows), Setting.card_E(s))

# field_error
def field_error(+s: Setting, +degree: N.Big) -> N.Bound:
  N.Bound.ratio(degree, Setting.card_E(s))

# field_error_nonzero
def field_error_nonzero(+s: Setting, +degree: N.Big) -> N.Bound:
  N.Bound.ratio(degree, N.Big.sub(Setting.card_E(s), [1]))

# sample_error
def sample_error(+s: Setting, +list: N.Big, +cube_bits: U32, +answers: U32) -> N.Bound:
  +one = Bool.pick(N.Bound, U32.is_le(2, cube_bits), field_error(s, N.Big.of_u32(cube_bits)), field_error_nonzero(s, [1]))
  N.Bound.mul(N.Bound.div(N.Bound.of_big(N.Big.mul(list, list)), exact(2)), N.Bound.pow(one, answers))

# sample_error(s, list, cube_bits): s.samples answers.
def sample_error_of(+s: Setting, +list: N.Big, +cube_bits: U32) -> N.Bound:
  sample_error(s, list, cube_bits, Setting.samples(s))
