import Base
import ./goldilocks.bend as Gl

# Exact integers and directed-rounding reals for deriving parameters (FORMAT 8.4 item 1): a port of
# the pinned blocks/numbers/real.h. Each def names the C++ function it ports. A Big is a list of
# U32 limbs, lowest first, whose top limb is not 0. Results agree with real.h bit for bit
# (tests/plan_numbers/random.bend against scripts/plan-numbers-reference.cpp).

def Big() -> Data:
  List<&2, U32>

# x <> rest, or nothing when x is 0 and rest is empty: keeps the top limb nonzero.
def Big.cons(z: Bool, rest: Big, +x: U32) -> Big:
  match z rest:
    case True{} Nil{}:
      []
    case _ r:
      x <> r

# Big::trim
def Big.norm(xs: Big) -> Big:
  match xs:
    case Nil{}:
      []
    case +x <> rest:
      Big.cons(U32.is_zero(x), Big.norm(rest), x)

def Big.of_u32(+x: U32) -> Big:
  Big.cons(U32.is_zero(x), [], x)

# Adds a carry of 0 or 1 into xs.
def Big.inc(xs: Big, +c: U32) -> Big:
  match xs:
    case Nil{}:
      Big.of_u32(c)
    case +y <> ys:
      +s = U32.add(y, c)
      s <> Big.inc(ys, Gl.carry(y, s))

def Big.add.go(a: Big, b: Big, +c: U32) -> Big:
  match a b:
    case Nil{} ys:
      Big.inc(ys, c)
    case xs Nil{}:
      Big.inc(xs, c)
    case +x <> xs +y <> ys:
      +s1 = U32.add(x, y)
      +s2 = U32.add(s1, c)
      s2 <> Big.add.go(xs, ys, U32.or(Gl.carry(x, s1), Gl.carry(s1, s2)))

# operator+
def Big.add(a: Big, b: Big) -> Big:
  Big.add.go(a, b, 0)

def Big.sub.go(a: Big, b: Big, +w: U32) -> Big:
  match a b:
    case Nil{} _:
      []
    case +x <> xs Nil{}:
      +d = U32.sub(x, w)
      d <> Big.sub.go(xs, [], Gl.borrow(x, w))
    case +x <> xs +y <> ys:
      +d1 = U32.sub(x, y)
      +d2 = U32.sub(d1, w)
      d2 <> Big.sub.go(xs, ys, U32.or(Gl.borrow(x, y), Gl.borrow(d1, w)))

# operator-, for a >= b.
def Big.sub(a: Big, b: Big) -> Big:
  Big.norm(Big.sub.go(a, b, 0))

# b * x + c, for a limb x and a carry c.
def Big.mul.limb(b: Big, +x: U32, +c: U32) -> Big:
  match b:
    case Nil{}:
      Big.of_u32(c)
    case +y <> ys:
      +l = U32.mul(x, y)
      +s = U32.add(l, c)
      s <> Big.mul.limb(ys, x, U32.add(Gl.mulhi(x, y), Gl.carry(l, s)))

# Times 2^32.
def Big.up(xs: Big) -> Big:
  match xs:
    case Nil{}:
      []
    case ys:
      0 <> ys

# operator*
def Big.mul(a: Big, +b: Big) -> Big:
  match a:
    case Nil{}:
      []
    case +x <> xs:
      Big.add(Big.norm(Big.mul.limb(b, x, 0)), Big.up(Big.mul(xs, b)))

def Big.cmp.limb(c: Cmp, acc: Cmp) -> Cmp:
  match c:
    case EQ{}:
      acc
    case LT{}:
      LT{}
    case GT{}:
      GT{}

def Big.cmp.go(a: Big, b: Big, acc: Cmp) -> Cmp:
  match a b:
    case Nil{} Nil{}:
      acc
    case Nil{} _:
      LT{}
    case _ Nil{}:
      GT{}
    case x <> xs y <> ys:
      Big.cmp.go(xs, ys, Big.cmp.limb(U32.cmp(x, y), acc))

# Big::cmp
def Big.cmp(a: Big, b: Big) -> Cmp:
  Big.cmp.go(a, b, EQ{})

def Big.bits.go(xs: Big, +n: U32) -> U32:
  match xs:
    case Nil{}:
      0
    case [x]:
      U32.add(n, U32.add(U32.from_nat(U32.log2(x)), 1))
    case _ <> rest:
      Big.bits.go(rest, U32.add(n, 32))

# Big::bits
def Big.bits(xs: Big) -> U32:
  Big.bits.go(xs, 0)

def Big.zeros(k: Nat, xs: Big) -> Big:
  match k:
    case 0n:
      xs
    case 1n+j:
      0 <> Big.zeros(j, xs)

# s in 1..31 and t = 32 - s; c is the bits shifted out of the limb below.
def Big.shl.go(xs: Big, +s: Nat, +t: Nat, +c: U32) -> Big:
  match xs:
    case Nil{}:
      Big.of_u32(c)
    case +x <> rest:
      U32.or(U32.shln(x, s), c) <> Big.shl.go(rest, s, t, U32.shrn(x, t))

def Big.shl.bits(+s: Nat, xs: Big) -> Big:
  match s:
    case 0n:
      xs
    case 1n+_:
      Big.shl.go(xs, s, Nat.sub(32n, s), 0)

# Big::shl
def Big.shl(a: Big, +n: U32) -> Big:
  match a:
    case Nil{}:
      []
    case xs:
      Big.shl.bits(U32.to_nat(U32.and(n, 31)), Big.zeros(U32.to_nat(U32.shrn(n, 5n)), xs))

def Big.shr.go(rest: Big, +x: U32, +s: Nat, +t: Nat) -> Big:
  match rest:
    case Nil{}:
      [U32.shrn(x, s)]
    case +y <> ys:
      U32.or(U32.shrn(x, s), U32.shln(y, t)) <> Big.shr.go(ys, y, s, t)

def Big.shr.bits(+s: Nat, xs: Big) -> Big:
  match s xs:
    case 0n ys:
      ys
    case _ Nil{}:
      []
    case _ x <> rest:
      Big.norm(Big.shr.go(rest, x, s, Nat.sub(32n, s)))

# Big::shr
def Big.shr(a: Big, +n: U32) -> Big:
  Big.shr.bits(U32.to_nat(U32.and(n, 31)), List.drop(&2, U32, a, U32.to_nat(U32.shrn(n, 5n))))

# Big::any_below: is any of the lowest n bits set?
def Big.any_below(xs: Big, +n: U32) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case x <> rest:
      +mask = Bool.pick(U32, U32.is_ge(n, 32), 4294967295, U32.sub(U32.shln(1, U32.to_nat(U32.and(n, 31))), 1))
      U32.is_ne(U32.and(x, mask), 0) || Big.any_below(rest, U32.sub(n, U32.min(n, 32)))

# The value of a Big below 2^48, the pinned runtime's Nat range.
def Big.small(xs: Big) -> Nat:
  match xs:
    case Nil{}:
      0n
    case [x]:
      U32.to_nat(x)
    case x <> y <> _:
      Nat.add(U32.to_nat(x), Nat.mul(U32.to_nat(y), Gl.radix()))

def Big.head(xs: Big) -> U32:
  match xs:
    case Nil{}:
      0
    case x <> _:
      x

# The trial digit q with t = v * q is at most two too big: step it down while t > r. Then append
# the digit to the quotient qacc, and the remainder is r - t.
def Big.div.fix(n: Nat, +v: Big, +r: Big, +t: Big, +q: U32, qacc: Big) -> Big & Big:
  match n:
    case 0n:
      (Big.add(Big.shl(qacc, 16), Big.of_u32(q)), Big.sub(r, t))
    case 1n+k:
      +gt = Cmp.is_gt(Big.cmp(t, r))
      Big.div.fix(k, v, r, Bool.pick(Big, gt, Big.sub(t, v), t), U32.sub(q, Bool.to_u32(gt)), qacc)

# Long division in base 2^16, top digit first. The remainder stays below v, so r * 2^16 + d is
# below v * 2^16 and its quotient digit is below 2^16. With vt the top 16 bits of v (at bit g)
# and rt = r >> g, rt / vt is at least the digit and at most two more (Knuth 4.3.1, Theorem B);
# when v has at most 32 bits, g = 0 and the trial digit is exact.
def Big.div.go(j: Nat, +a: Big, +v: Big, +g: U32, +vt: Nat, qr: Big & Big) -> Big & Big:
  match j:
    case 0n:
      qr
    case 1n+i:
      (q, r) = qr
      +i = i
      +d = U32.and(Big.head(Big.shr(a, U32.from_nat(Nat.mul(i, 16n)))), 65535)
      +r1 = Big.add(Big.shl(r, 16), Big.of_u32(d))
      +qh = U32.from_nat(Nat.min(Nat.div(Big.small(Big.shr(r1, g)), vt), 65535n))
      Big.div.go(i, a, v, g, vt, Big.div.fix(4n, v, r1, Big.norm(Big.mul.limb(v, qh, 0)), qh, q))

# Big::divmod: (floor(a / b), a mod b) for b > 0.
def Big.divmod(+a: Big, +b: Big) -> Big & Big:
  +k = Big.bits(b)
  +g = Bool.pick(U32, U32.is_gt(k, 32), U32.sub(k, 16), 0)
  +digits = U32.to_nat(U32.shrn(U32.add(Big.bits(a), 15), 4n))
  Big.div.go(digits, a, b, g, Big.small(Big.shr(b, g)), ([], []))

def Big.two_to(+n: U32) -> Big:
  Big.shl([1], n)

def Big.isqrt.step(done: Bool, +a: Big, +x: Big) -> Bool & Big:
  match done:
    case True{}:
      (True{}, x)
    case False{}:
      +y = Big.shr(Big.add(x, Pair.fst(Big, Big, Big.divmod(a, x))), 1)
      +stop = Bool.not(Cmp.is_lt(Big.cmp(y, x)))
      (stop, Bool.pick(Big, stop, x, y))

def Big.isqrt.go(n: Nat, +a: Big, st: Bool & Big) -> Big:
  match n:
    case 0n:
      Pair.snd(Bool, Big, st)
    case 1n+k:
      (d, x) = st
      Big.isqrt.go(k, a, Big.isqrt.step(d, a, x))

# Big::isqrt: Newton's iteration from above, stopping when it no longer decreases. From a start
# within a factor 2 of the root it converges in about log2(bits) steps; 64 is ample.
def Big.isqrt(+a: Big) -> Big:
  match a:
    case Nil{}:
      []
    case _:
      Big.isqrt.go(64n, a, (False{}, Big.two_to(U32.shrn(U32.add(Big.bits(a), 1), 1n))))

def Big.pow.go(k: Nat, +r: Big, +a: Big, +n: U32) -> Big:
  match k:
    case 0n:
      r
    case 1n+j:
      +odd = U32.is_ne(U32.and(n, 1), 0)
      Big.pow.go(j, Bool.pick(Big, odd, Big.mul(r, a), r), Big.mul(a, a), U32.shrn(n, 1n))

# Big::pow
def Big.pow(+a: Big, +n: U32) -> Big:
  +steps = Bool.pick(Nat, U32.is_zero(n), 0n, Nat.add(U32.log2(n), 1n))
  Big.pow.go(steps, [1], a, n)

# --- Real: m * 2^e. The exponent e is a signed 32-bit number in two's complement (real.h uses
# long); the planner's exponents stay within a few thousand. Dir::UP is True, Dir::DOWN False.

type Real is Data:
  Real{m: Big, e: U32}

def REAL_BITS() -> U32: 192

def Real.of_big(+x: Big) -> Real:
  Real{x, 0}

def Real.one() -> Real:
  Real{[1], 0}

# Signed comparisons of exponents.
def S.key(+x: U32) -> U32:
  U32.xor(x, 2147483648)

def S.cmp(+a: U32, +b: U32) -> Cmp:
  U32.cmp(S.key(a), S.key(b))

def S.lt(+a: U32, +b: U32) -> Bool:
  Cmp.is_lt(S.cmp(a, b))

def S.min(+a: U32, +b: U32) -> U32:
  Bool.pick(U32, S.lt(a, b), a, b)

def S.neg(+a: U32) -> U32:
  U32.sub(0, a)

# Arithmetic shift right by one: floor(a / 2).
def S.half(+a: U32) -> U32:
  U32.or(U32.shrn(a, 1n), U32.and(a, 2147483648))

def Real.zero(x: Real) -> Bool:
  Real{m, _} = x
  List.is_empty(&2, U32, m)

# Real::top
def Real.top(x: Real) -> U32:
  Real{m, e} = x
  U32.add(Big.bits(m), e)

def Big.round(up: Bool, +m: Big, +s: U32) -> Big:
  match up:
    case True{}:
      Bool.pick(Big, Big.any_below(m, s), [1], [])
    case False{}:
      []

def Real.cut.if(small: Bool, up: Bool, +m: Big, +e: U32, +s: U32) -> Real:
  match small:
    case True{}:
      Real{m, e}
    case False{}:
      Real{Big.add(Big.shr(m, s), Big.round(up, m, s)), U32.add(e, s)}

# Real::cut: keep the top REAL_BITS bits, rounding toward `up`.
def Real.cut(x: Real, up: Bool) -> Real:
  Real{+m, +e} = x
  +b = Big.bits(m)
  Real.cut.if(U32.is_le(b, REAL_BITS()), up, m, e, U32.sub(b, REAL_BITS()))

def Real.cmp.align(lt: Bool, +am: Big, +ae: U32, +bm: Big, +be: U32) -> Cmp:
  match lt:
    case True{}:
      Big.cmp(am, Big.shl(bm, U32.sub(be, ae)))
    case False{}:
      Big.cmp(Big.shl(am, U32.sub(ae, be)), bm)

def Real.cmp.top(t: Cmp, +am: Big, +ae: U32, +bm: Big, +be: U32) -> Cmp:
  match t:
    case EQ{}:
      Real.cmp.align(S.lt(ae, be), am, ae, bm, be)
    case c:
      c

def Real.cmp.z(za: Bool, zb: Bool, +am: Big, +ae: U32, +bm: Big, +be: U32) -> Cmp:
  match za zb:
    case True{} True{}:
      EQ{}
    case True{} False{}:
      LT{}
    case False{} True{}:
      GT{}
    case False{} False{}:
      Real.cmp.top(S.cmp(U32.add(Big.bits(am), ae), U32.add(Big.bits(bm), be)), am, ae, bm, be)

# Real::cmp
def Real.cmp(+a: Real, +b: Real) -> Cmp:
  Real{+am, +ae} = a
  Real{+bm, +be} = b
  Real.cmp.z(List.is_empty(&2, U32, am), List.is_empty(&2, U32, bm), am, ae, bm, be)

def Real.lt(+a: Real, +b: Real) -> Bool:
  Cmp.is_lt(Real.cmp(a, b))

def Real.le(+a: Real, +b: Real) -> Bool:
  Cmp.is_le(Real.cmp(a, b))

def Real.combine(plus: Bool, x: Big, y: Big) -> Big:
  match plus:
    case True{}:
      Big.add(x, y)
    case False{}:
      Big.sub(x, y)

# Aligns both mantissas to the smaller exponent and combines them with add (True) or sub.
def Real.join(plus: Bool, +a: Real, +b: Real, up: Bool) -> Real:
  Real{+am, +ae} = a
  Real{+bm, +be} = b
  +e = S.min(ae, be)
  +x = Big.shl(am, U32.sub(ae, e))
  +y = Big.shl(bm, U32.sub(be, e))
  Real.cut(Real{Real.combine(plus, x, y), e}, up)

def Real.add.if(za: Bool, zb: Bool, +a: Real, +b: Real, up: Bool) -> Real:
  match za zb:
    case True{} _:
      b
    case False{} True{}:
      a
    case False{} False{}:
      Real.join(True{}, a, b, up)

# Real::add
def Real.add(+a: Real, +b: Real, up: Bool) -> Real:
  Real.add.if(Real.zero(a), Real.zero(b), a, b, up)

def Real.sub.if(zb: Bool, +a: Real, +b: Real, up: Bool) -> Real:
  match zb:
    case True{}:
      a
    case False{}:
      Real.join(False{}, a, b, up)

# Real::sub, for a >= b.
def Real.sub(+a: Real, +b: Real, up: Bool) -> Real:
  Real.sub.if(Real.zero(b), a, b, up)

# Real::mul
def Real.mul(a: Real, b: Real, up: Bool) -> Real:
  Real{am, ae} = a
  Real{bm, be} = b
  Real.cut(Real{Big.mul(am, bm), U32.add(ae, be)}, up)

def Real.div.q(up: Bool, +q: Big, +r: Big) -> Big:
  match up:
    case True{}:
      Bool.pick(Big, List.is_empty(&2, U32, r), q, Big.add(q, [1]))
    case False{}:
      q

def Real.div.fin(+up: Bool, qr: Big & Big, +e: U32) -> Real:
  (q, r) = qr
  Real.cut(Real{Real.div.q(up, q, r), e}, up)

def Real.div.if(za: Bool, +a: Real, b: Real, up: Bool) -> Real:
  match za:
    case True{}:
      a
    case False{}:
      Real{am, ae} = a
      Real{+bm, be} = b
      +s = U32.add(U32.add(REAL_BITS(), 2), Big.bits(bm))
      Real.div.fin(up, Big.divmod(Big.shl(am, s), bm), U32.sub(U32.sub(ae, s), be))

# Real::div, for b > 0.
def Real.div(+a: Real, b: Real, up: Bool) -> Real:
  Real.div.if(Real.zero(a), a, b, up)

def Real.sqrt.root(up: Bool, +root: Big, +whole: Big, +fraction: Bool) -> Big:
  match up:
    case True{}:
      Bool.pick(Big, fraction || Bool.not(Cmp.is_eq(Big.cmp(Big.mul(root, root), whole))), Big.add(root, [1]), root)
    case False{}:
      root

# m * 2^e rounded down (up = False) or up, for e < 0 (neg) or e >= 0.
def Real.whole(neg: Bool, up: Bool, +m: Big, +e: U32) -> Big:
  match neg up:
    case False{} _:
      Big.shl(m, e)
    case True{} False{}:
      Big.shr(m, S.neg(e))
    case True{} True{}:
      Big.add(Big.shr(m, S.neg(e)), Big.round(True{}, m, S.neg(e)))

def Real.fraction(neg: Bool, +m: Big, +shift: U32) -> Bool:
  match neg:
    case True{}:
      Big.any_below(m, S.neg(shift))
    case False{}:
      False{}

def Real.sqrt.if(za: Bool, +a: Real, up: Bool) -> Real:
  match za:
    case True{}:
      a
    case False{}:
      Real{+m, +e} = a
      +unit = U32.sub(S.half(U32.add(U32.add(Big.bits(m), e), 1)), REAL_BITS())
      +shift = U32.sub(e, U32.add(unit, unit))
      +neg = S.lt(shift, 0)
      +whole = Real.whole(neg, False{}, m, shift)
      +fraction = Real.fraction(neg, m, shift)
      Real{Real.sqrt.root(up, Big.isqrt(whole), whole, fraction), unit}

# Real::sqrt: the root rounded toward `up`, its m exactly REAL_BITS bits (or 2^REAL_BITS).
def Real.sqrt(+a: Real, up: Bool) -> Real:
  Real.sqrt.if(Real.zero(a), a, up)

def Real.pow.go(k: Nat, +r: Real, +a: Real, +n: U32, +up: Bool) -> Real:
  match k:
    case 0n:
      r
    case 1n+j:
      +r1 = Bool.pick(Real, U32.is_ne(U32.and(n, 1), 0), Real.mul(r, a, up), r)
      +a1 = Bool.pick(Real, U32.is_gt(n, 1), Real.mul(a, a, up), a)
      Real.pow.go(j, r1, a1, U32.shrn(n, 1n), up)

# Real::pow
def Real.pow(+a: Real, +n: U32, up: Bool) -> Real:
  +steps = Bool.pick(Nat, U32.is_zero(n), 0n, Nat.add(U32.log2(n), 1n))
  Real.pow.go(steps, Real.one(), a, n, up)

# Real::floor
def Real.floor(x: Real) -> Big:
  Real{+m, +e} = x
  Real.whole(S.lt(e, 0), False{}, m, e)

# Real::ceil
def Real.ceil(x: Real) -> Big:
  Real{+m, +e} = x
  Real.whole(S.lt(e, 0), True{}, m, e)

# --- Bound: lo <= true value <= hi. `bad` marks a formula used outside its range; a bad Bound's
# ends mean nothing and its error is 1.

type Bound is Data:
  Bound{lo: Real, hi: Real, bad: Bool}

# Bound(lo, hi): two ends that have crossed are no interval.
def Bound.make(+lo: Real, +hi: Real) -> Bound:
  Bound{lo, hi, Real.lt(hi, lo)}

# Bound(const Big &)
def Bound.of_big(+x: Big) -> Bound:
  Bound{Real.cut(Real{x, 0}, False{}), Real.cut(Real{x, 0}, True{}), False{}}

# Bound(const Real &)
def Bound.of_real(+x: Real) -> Bound:
  Bound{x, x, False{}}

# Bound::failed
def Bound.failed() -> Bound:
  Bound{Real.one(), Real.one(), True{}}

def Bound.bad(x: Bound) -> Bool:
  Bound{_, _, b} = x
  b

# Bound::inherit
def Bound.inherit(r: Bound, +a: Bound, +b: Bound) -> Bound:
  Bound{lo, hi, bad} = r
  Bound{lo, hi, bad || Bound.bad(a) || Bound.bad(b)}

# operator+
def Bound.add(+a: Bound, +b: Bound) -> Bound:
  Bound{al, ah, _} = a
  Bound{bl, bh, _} = b
  Bound.inherit(Bound.make(Real.add(al, bl, False{}), Real.add(ah, bh, True{})), a, b)

def Bound.sub.if(ok: Bool, a: Bound, b: Bound) -> Bound:
  match ok:
    case False{}:
      Bound.failed()
    case True{}:
      Bound{al, ah, _} = a
      Bound{bl, bh, _} = b
      Bound.make(Real.sub(al, bh, False{}), Real.sub(ah, bl, True{}))

# operator-: bad unless the difference is provably positive, so a - a is bad.
def Bound.sub(+a: Bound, +b: Bound) -> Bound:
  Bound{al, _, abad} = a
  Bound{_, bh, bbad} = b
  Bound.sub.if(Bool.not(abad || bbad) && Real.lt(bh, al), a, b)

# operator*
def Bound.mul(+a: Bound, +b: Bound) -> Bound:
  Bound{al, ah, _} = a
  Bound{bl, bh, _} = b
  Bound.inherit(Bound.make(Real.mul(al, bl, False{}), Real.mul(ah, bh, True{})), a, b)

def Bound.div.if(ok: Bool, a: Bound, b: Bound) -> Bound:
  match ok:
    case False{}:
      Bound.failed()
    case True{}:
      Bound{al, ah, _} = a
      Bound{bl, bh, _} = b
      Bound.make(Real.div(al, bh, False{}), Real.div(ah, bl, True{}))

# operator/
def Bound.div(+a: Bound, +b: Bound) -> Bound:
  Bound{_, _, abad} = a
  Bound{bl, _, bbad} = b
  Bound.div.if(Bool.not(abad || bbad || Real.zero(bl)), a, b)

# Bound::sqrt
def Bound.sqrt(+a: Bound) -> Bound:
  Bound{lo, hi, _} = a
  Bound.inherit(Bound.make(Real.sqrt(lo, False{}), Real.sqrt(hi, True{})), a, a)

# Bound::pow
def Bound.pow(+a: Bound, +n: U32) -> Bound:
  Bound{lo, hi, _} = a
  Bound.inherit(Bound.make(Real.pow(lo, n, False{}), Real.pow(hi, n, True{})), a, a)

# Bound::ratio
def Bound.ratio(a: Big, b: Big) -> Bound:
  Bound.div(Bound.of_big(a), Bound.of_big(b))

# Bound::error: an upper bound on the value as an error probability; a bad Bound counts as 1.
def Bound.error(x: Bound) -> Real:
  Bound{_, hi, bad} = x
  Bool.pick(Real, bad, Real.one(), hi)

# surely_le, surely_lt: certainly a <= b, certainly a < b.
def Bound.surely_le(a: Bound, b: Bound) -> Bool:
  Bound{_, ah, abad} = a
  Bound{bl, _, bbad} = b
  Bool.not(abad || bbad) && Real.le(ah, bl)

def Bound.surely_lt(a: Bound, b: Bound) -> Bool:
  Bound{_, ah, abad} = a
  Bound{bl, _, bbad} = b
  Bool.not(abad || bbad) && Real.lt(ah, bl)
