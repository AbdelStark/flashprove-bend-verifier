import Base
import ./src/goldilocks.bend as Gl
import ./src/extension.bend as Ex
import ./src/chain.bend as Ch
import ./src/hash_bytes.bend as H

# Laws for the verifier's arithmetic kernels (REQ-ASSURE-5). Each law is a claim about the code
# in src/, stated over naturals. PROOF.bend proves each one; `make laws` checks them.
#
# Bend checks proofs by computing, and it writes a natural in unary. So a law never asks it to
# compute 2^32: it names pow2(32n) and leaves it unexpanded.

def pow2(n: Nat) -> Nat:
  match n:
    case 0n:
      1n
    case 1n+p:
      Nat.double(pow2(p))

# Limb law 1. The 32-bit sum s = a + b wraps, and Gl.carry(a, s) is the bit that was lost:
# s + carry * 2^32 = a + b.
law carry_exact:
  for +a: U32
  for +b: U32
  {Nat.add(U32.to_nat(U32.add(a, b)), Nat.mul(U32.to_nat(Gl.carry(a, U32.add(a, b))), pow2(32n)))
    == Nat.add(U32.to_nat(a), U32.to_nat(b)) : Nat}

# Limb law 2. The 32-bit difference d = a - b wraps, and Gl.borrow(a, b) says by how much:
# d + b = a + borrow * 2^32.
law borrow_exact:
  for +a: U32
  for +b: U32
  {Nat.add(U32.to_nat(U32.sub(a, b)), U32.to_nat(b))
    == Nat.add(U32.to_nat(a), Nat.mul(U32.to_nat(Gl.borrow(a, b)), pow2(32n))) : Nat}

# The radix. Gl.reduce calls Gl.reduce_at with the radix written as (256 * 256) * (256 * 256), so
# that laws about the reduction can be proven for Gl.reduce_at at an abstract radix. Bend 2.0.40's checker expands a closed numeral in unary,
# even to compare two equal terms, so it cannot unfold Gl.reduce to that call: the link from
# Gl.reduce to Gl.reduce_at is its one-line definition, checked by reading it. This law fixes
# the radix that definition passes: (2^8)^4 = 2^32.
law radix:
  {Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)) == pow2(32n) : Nat}

# The value of a reduced element, hi * q + lo, and of the input limbs, read at radix q.
def value(+q: Nat, g: Gl.Gl) -> Nat:
  match g:
    case Gl.Gl{h, l}:
      Nat.add(Nat.mul(q, U32.to_nat(h)), U32.to_nat(l))

def input(+q: Nat, x3: U32, x2: U32, x1: U32, x0: U32) -> Nat:
  Nat.add(U32.to_nat(x0), Nat.mul(q, Nat.add(U32.to_nat(x1), Nat.mul(q, Nat.add(U32.to_nat(x2), Nat.mul(q, U32.to_nat(x3)))))))

# Reduction law 1. The reduction is canonical: its value is below p = q^2 - q + 1, stated without
# subtraction as value + q <= q^2.
law reduce_canonical:
  for +q: Nat
  for +e: {pow2(32n) == q : Nat}
  for +x3: U32
  for +x2: U32
  for +x1: U32
  for +x0: U32
  {Nat.is_le(Nat.add(value(q, Gl.Gl.reduce_at(q, x3, x2, x1, x0)), q), Nat.mul(q, q)) == True{} : Bool}

# Reduction law 2. The reduction is the input modulo p: input = value + k * p for some k, stated
# without subtraction as input + q * k = value + q * (q * k) + k.
law reduce_congruent:
  for +q: Nat
  for +e: {pow2(32n) == q : Nat}
  for +x3: U32
  for +x2: U32
  for +x1: U32
  for +x0: U32
  exs k: Nat
  {Nat.add(input(q, x3, x2, x1, x0), Nat.mul(q, k)) == Nat.add(value(q, Gl.Gl.reduce_at(q, x3, x2, x1, x0)), Nat.add(Nat.mul(q, Nat.mul(q, k)), k)) : Nat}

# The same two laws at the radix Gl.reduce passes to Gl.reduce_at, (256 * 256) * (256 * 256).
law reduce_canonical_at_radix:
  for +x3: U32
  for +x2: U32
  for +x1: U32
  for +x0: U32
  {Nat.is_le(Nat.add(value(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Gl.Gl.reduce_at(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), x3, x2, x1, x0)), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n))), Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)))) == True{} : Bool}

law reduce_congruent_at_radix:
  for +x3: U32
  for +x2: U32
  for +x1: U32
  for +x0: U32
  exs k: Nat
  {Nat.add(input(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), x3, x2, x1, x0), Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), k)) == Nat.add(value(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Gl.Gl.reduce_at(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), x3, x2, x1, x0)), Nat.add(Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), k)), k)) : Nat}

# The half radix. mulhi calls mulhi_at with 256 * 256, so that laws about the 32-bit product can be
# proven for an abstract half radix; this law fixes it: 2^8 * 2^8 = 2^16.
law half_radix:
  {Nat.mul(256n, 256n) == pow2(16n) : Nat}

# The 128-bit product as Gl.wide computes it, with its radices h = 2^16 and q = 2^32 as parameters:
# mul32 pairs mulhi_at(h, a, b) with U32.mul(a, b), and Gl.wide.join_at carries the columns at q.
# Gl.wide passes the literal radices through Gl.wide.join and mul32, so wide_spec at those radices is
# Gl.wide by reading their one-line definitions. The runtime path keeps the literal radices: threading
# them as parameters made the x86 build 60% slower.
def mul32_spec(+h: Nat, +a: U32, +b: U32) -> Gl.P:
  Gl.P{Gl.mulhi_at(h, a, b), U32.mul(a, b)}

def wide_spec(+h: Nat, +q: Nat, +a1: U32, +a0: U32, +b1: U32, +b0: U32) -> Gl.W:
  Gl.Gl.wide.join_at(q, mul32_spec(h, a0, b0), mul32_spec(h, a0, b1), mul32_spec(h, a1, b0), mul32_spec(h, a1, b1))

# The field product, as Gl.mul computes it: the four words of the 128-bit product, then the
# reduction. Gl.mul is Gl.reduce_wide(Gl.wide(...)) and Gl.reduce calls Gl.reduce_at with the
# literal radix, so mul_spec at the literal radices is Gl.mul by reading those definitions.
def spec_reduce(+q: Nat, w: Gl.W) -> Gl.Gl:
  match w:
    case Gl.W{x3, x2, x1, x0}:
      Gl.Gl.reduce_at(q, x3, x2, x1, x0)

def mul_spec(+h: Nat, +q: Nat, a1: U32, a0: U32, b1: U32, b0: U32) -> Gl.Gl:
  spec_reduce(q, wide_spec(h, q, a1, a0, b1, b0))

# The input of that reduction: the wide product's four words, read at radix q.
def spec_input(+q: Nat, w: Gl.W) -> Nat:
  match w:
    case Gl.W{x3, x2, x1, x0}:
      input(q, x3, x2, x1, x0)

def wide_input(+h: Nat, +q: Nat, a1: U32, a0: U32, b1: U32, b0: U32) -> Nat:
  spec_input(q, wide_spec(h, q, a1, a0, b1, b0))

# Product law 1. The 128-bit product is exact: its four words, read at radix q, are the product.
law wide_exact:
  for +a1: U32
  for +a0: U32
  for +b1: U32
  for +b0: U32
  for +h: Nat
  for +r16: Nat
  for +hh: {Nat.add(4n, r16) == h : Nat}
  for +e16: {pow2(16n) == h : Nat}
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +e32: {pow2(32n) == q : Nat}
  for +eq: {Nat.mul(h, h) == q : Nat}
  {wide_input(h, q, a1, a0, b1, b0) == Nat.mul(Nat.add(U32.to_nat(a0), Nat.mul(q, U32.to_nat(a1))), Nat.add(U32.to_nat(b0), Nat.mul(q, U32.to_nat(b1)))) : Nat}

# Product law 2. The field product is canonical: below p, stated as value + q <= q^2.
law mul_canonical:
  for +a1: U32
  for +a0: U32
  for +b1: U32
  for +b0: U32
  for +h: Nat
  for +r16: Nat
  for +hh: {Nat.add(4n, r16) == h : Nat}
  for +e16: {pow2(16n) == h : Nat}
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +e32: {pow2(32n) == q : Nat}
  for +eq: {Nat.mul(h, h) == q : Nat}
  {Nat.is_le(Nat.add(value(q, mul_spec(h, q, a1, a0, b1, b0)), q), Nat.mul(q, q)) == True{} : Bool}

# Product law 3. The field product is the wide product modulo p.
law mul_congruent:
  for +a1: U32
  for +a0: U32
  for +b1: U32
  for +b0: U32
  for +h: Nat
  for +r16: Nat
  for +hh: {Nat.add(4n, r16) == h : Nat}
  for +e16: {pow2(16n) == h : Nat}
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +e32: {pow2(32n) == q : Nat}
  for +eq: {Nat.mul(h, h) == q : Nat}
  exs k: Nat
  {Nat.add(wide_input(h, q, a1, a0, b1, b0), Nat.mul(q, k)) == Nat.add(value(q, mul_spec(h, q, a1, a0, b1, b0)), Nat.add(Nat.mul(q, Nat.mul(q, k)), k)) : Nat}

# The three product laws at the radices Gl.mul passes: h = 256 * 256 and q = h * h.
law wide_exact_at_radix:
  for +a1: U32
  for +a0: U32
  for +b1: U32
  for +b0: U32
  {wide_input(Nat.mul(256n, 256n), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), a1, a0, b1, b0) == Nat.mul(Nat.add(U32.to_nat(a0), Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), U32.to_nat(a1))), Nat.add(U32.to_nat(b0), Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), U32.to_nat(b1)))) : Nat}

law mul_canonical_at_radix:
  for +a1: U32
  for +a0: U32
  for +b1: U32
  for +b0: U32
  {Nat.is_le(Nat.add(value(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), mul_spec(Nat.mul(256n, 256n), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), a1, a0, b1, b0)), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n))), Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)))) == True{} : Bool}

law mul_congruent_at_radix:
  for +a1: U32
  for +a0: U32
  for +b1: U32
  for +b0: U32
  exs k: Nat
  {Nat.add(wide_input(Nat.mul(256n, 256n), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), a1, a0, b1, b0), Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), k)) == Nat.add(value(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), mul_spec(Nat.mul(256n, 256n), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), a1, a0, b1, b0)), Nat.add(Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Nat.mul(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), k)), k)) : Nat}

# sum3 as the extension product computes it, on the words of three 128-bit values, at radix q:
# add the columns with their carries, reduce the low four words, fold the fifth limb back with
# Gl.lower. sum3 is sum3_spec at the literal radix by reading Field.high_word and Field.Gl.reduce.
def sum3_spec(+q: Nat, p3: U32, p2: U32, p1: U32, p0: U32, u3: U32, u2: U32, u1: U32, u0: U32, r3: U32, r2: U32, r1: U32, r0: U32) -> Gl.Gl:
  +s0 = Gl.column(p0, u0, r0, 0n)
  +s1 = Gl.column(p1, u1, r1, Nat.div(s0, q))
  +s2 = Gl.column(p2, u2, r2, Nat.div(s1, q))
  +s3 = Gl.column(p3, u3, r3, Nat.div(s2, q))
  value = Gl.Gl.reduce_at(q, U32.from_nat(s3), U32.from_nat(s2), U32.from_nat(s1), U32.from_nat(s0))
  Gl.Gl.lower(value, U32.from_nat(Nat.div(s3, q)))

# Sum law 1. sum3's result is the sum of its three 128-bit inputs modulo p.
law sum3_congruent:
  for +q: Nat
  for +e: {pow2(32n) == q : Nat}
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +p3: U32
  for +p2: U32
  for +p1: U32
  for +p0: U32
  for +u3: U32
  for +u2: U32
  for +u1: U32
  for +u0: U32
  for +r3: U32
  for +r2: U32
  for +r1: U32
  for +r0: U32
  exs k: Nat
  {Nat.add(Nat.add(Nat.add(input(q, p3, p2, p1, p0), input(q, u3, u2, u1, u0)), input(q, r3, r2, r1, r0)), Nat.mul(q, k)) == Nat.add(value(q, sum3_spec(q, p3, p2, p1, p0, u3, u2, u1, u0, r3, r2, r1, r0)), Nat.add(Nat.mul(q, Nat.mul(q, k)), k)) : Nat}

# Sum law 2. sum3's result is canonical.
law sum3_canonical:
  for +q: Nat
  for +e: {pow2(32n) == q : Nat}
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +p3: U32
  for +p2: U32
  for +p1: U32
  for +p0: U32
  for +u3: U32
  for +u2: U32
  for +u1: U32
  for +u0: U32
  for +r3: U32
  for +r2: U32
  for +r1: U32
  for +r0: U32
  {Nat.is_le(Nat.add(value(q, sum3_spec(q, p3, p2, p1, p0, u3, u2, u1, u0, r3, r2, r1, r0)), q), Nat.mul(q, q)) == True{} : Bool}

# Doubling law 1. Gl.double(h, l) is 2x minus g * p for a canonical x = q * h + l, where g is the
# bit Gl.double subtracts.
law double_value:
  for +h: U32
  for +l: U32
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +h31: Nat
  for +e31: {pow2(31n) == h31 : Nat}
  for +e32: {pow2(32n) == q : Nat}
  for +hc: {Nat.is_le(Nat.add(Nat.add(Nat.mul(q, U32.to_nat(h)), U32.to_nat(l)), q), Nat.mul(q, q)) == True{} : Bool}
  {Nat.add(Nat.double(Nat.add(Nat.mul(q, U32.to_nat(h)), U32.to_nat(l))), Nat.mul(q, U32.to_nat(U32.or(U32.shrn(h, 31n), Bool.to_u32(Bool.and(U32.is_eq(U32.or(U32.shln(h, 1n), U32.shrn(l, 31n)), 4294967295), U32.is_ne(U32.shln(l, 1n), 0))))))) == Nat.add(value(q, Gl.Gl.double(h, l)), Nat.add(Nat.mul(q, Nat.mul(q, U32.to_nat(U32.or(U32.shrn(h, 31n), Bool.to_u32(Bool.and(U32.is_eq(U32.or(U32.shln(h, 1n), U32.shrn(l, 31n)), 4294967295), U32.is_ne(U32.shln(l, 1n), 0))))))), U32.to_nat(U32.or(U32.shrn(h, 31n), Bool.to_u32(Bool.and(U32.is_eq(U32.or(U32.shln(h, 1n), U32.shrn(l, 31n)), 4294967295), U32.is_ne(U32.shln(l, 1n), 0))))))) : Nat}

# Doubling law 2. Gl.double keeps an element canonical.
law double_canonical:
  for +h: U32
  for +l: U32
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +h31: Nat
  for +e31: {pow2(31n) == h31 : Nat}
  for +e32: {pow2(32n) == q : Nat}
  for +hc: {Nat.is_le(Nat.add(Nat.add(Nat.mul(q, U32.to_nat(h)), U32.to_nat(l)), q), Nat.mul(q, q)) == True{} : Bool}
  {Nat.is_le(Nat.add(value(q, Gl.Gl.double(h, l)), q), Nat.mul(q, q)) == True{} : Bool}

# The extension product as E3.mul computes it, at radices h = 2^16 and q = 2^32: an operand whose X
# and X^2 coefficients are zero is a base element and scales the other; otherwise each coefficient
# sums three wide products, with b1 and b2 doubled for X^3 = 2. E3.mul is e3_spec at the literal
# radices by reading Gl.mul (mul_spec), Gl.wide (wide_spec) and sum3 (sum3_spec).
def sum3w(+q: Nat, p: Gl.W, u: Gl.W, r: Gl.W) -> Gl.Gl:
  match p u r:
    case Gl.W{p3, p2, p1, p0} Gl.W{u3, u2, u1, u0} Gl.W{r3, r2, r1, r0}:
      sum3_spec(q, p3, p2, p1, p0, u3, u2, u1, u0, r3, r2, r1, r0)

def scale_spec(+h: Nat, +q: Nat, +x0h: U32, +x0l: U32, +x1h: U32, +x1l: U32, +x2h: U32, +x2l: U32, +sh: U32, +sl: U32) -> Ex.E3:
  Ex.pack(mul_spec(h, q, x0h, x0l, sh, sl), mul_spec(h, q, x1h, x1l, sh, sl), mul_spec(h, q, x2h, x2l, sh, sl))

def go_spec(+h: Nat, +q: Nat, d1: Gl.Gl, d2: Gl.Gl, +a0h: U32, +a0l: U32, +a1h: U32, +a1l: U32, +a2h: U32, +a2l: U32, +b0h: U32, +b0l: U32, +b1h: U32, +b1l: U32, +b2h: U32, +b2l: U32) -> Ex.E3:
  match d1 d2:
    case Gl.Gl{+d1h, +d1l} Gl.Gl{+d2h, +d2l}:
      Ex.pack(sum3w(q, wide_spec(h, q, a0h, a0l, b0h, b0l), wide_spec(h, q, a1h, a1l, d2h, d2l), wide_spec(h, q, a2h, a2l, d1h, d1l)),
        sum3w(q, wide_spec(h, q, a0h, a0l, b1h, b1l), wide_spec(h, q, a1h, a1l, b0h, b0l), wide_spec(h, q, a2h, a2l, d2h, d2l)),
        sum3w(q, wide_spec(h, q, a0h, a0l, b2h, b2l), wide_spec(h, q, a1h, a1l, b1h, b1l), wide_spec(h, q, a2h, a2l, b0h, b0l)))

def pick_spec(+h: Nat, +q: Nat, pb: Bool, pa: Bool, +a0h: U32, +a0l: U32, +a1h: U32, +a1l: U32, +a2h: U32, +a2l: U32, +b0h: U32, +b0l: U32, +b1h: U32, +b1l: U32, +b2h: U32, +b2l: U32) -> Ex.E3:
  match pb pa:
    case True{} _:
      scale_spec(h, q, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l)
    case False{} True{}:
      scale_spec(h, q, b0h, b0l, b1h, b1l, b2h, b2l, a0h, a0l)
    case False{} False{}:
      go_spec(h, q, Gl.Gl.double(b1h, b1l), Gl.Gl.double(b2h, b2l), a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)

def e3_spec(+h: Nat, +q: Nat, +a0h: U32, +a0l: U32, +a1h: U32, +a1l: U32, +a2h: U32, +a2l: U32, +b0h: U32, +b0l: U32, +b1h: U32, +b1l: U32, +b2h: U32, +b2l: U32) -> Ex.E3:
  pick_spec(h, q, U32.is_zero(U32.or(U32.or(b1h, b1l), U32.or(b2h, b2l))), U32.is_zero(U32.or(U32.or(a1h, a1l), U32.or(a2h, a2l))),
    a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)

# The value of each coefficient of an extension element.
def coef(+q: Nat, k: Nat, e: Ex.E3) -> Nat:
  match k e:
    case 0n Ex.E3{c0h, c0l, c1h, c1l, c2h, c2l}:
      value(q, Gl.Gl{c0h, c0l})
    case 1n Ex.E3{c0h, c0l, c1h, c1l, c2h, c2l}:
      value(q, Gl.Gl{c1h, c1l})
    case 2n+j Ex.E3{c0h, c0l, c1h, c1l, c2h, c2l}:
      value(q, Gl.Gl{c2h, c2l})

# Extension law 1. The coefficient of 1 in E3.mul's product is the schoolbook product in
# F_p[X]/(X^3 - 2) modulo p, for canonical coefficients of b at X and X^2.
law e3_coef0:
  for +a0h: U32
  for +a0l: U32
  for +a1h: U32
  for +a1l: U32
  for +a2h: U32
  for +a2l: U32
  for +b0h: U32
  for +b0l: U32
  for +b1h: U32
  for +b1l: U32
  for +b2h: U32
  for +b2l: U32
  for +h: Nat
  for +r16: Nat
  for +hh: {Nat.add(4n, r16) == h : Nat}
  for +e16: {pow2(16n) == h : Nat}
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +e32: {pow2(32n) == q : Nat}
  for +eq: {Nat.mul(h, h) == q : Nat}
  for +h31: Nat
  for +e31: {pow2(31n) == h31 : Nat}
  for +hcb1: {Nat.is_le(Nat.add(Nat.add(Nat.mul(q, U32.to_nat(b1h)), U32.to_nat(b1l)), q), Nat.mul(q, q)) == True{} : Bool}
  for +hcb2: {Nat.is_le(Nat.add(Nat.add(Nat.mul(q, U32.to_nat(b2h)), U32.to_nat(b2l)), q), Nat.mul(q, q)) == True{} : Bool}
  exs K: Nat
  {Nat.add(Nat.add(Nat.mul(value(q, Gl.Gl{a0h, a0l}), value(q, Gl.Gl{b0h, b0l})), Nat.double(Nat.add(Nat.mul(value(q, Gl.Gl{a1h, a1l}), value(q, Gl.Gl{b2h, b2l})), Nat.mul(value(q, Gl.Gl{a2h, a2l}), value(q, Gl.Gl{b1h, b1l}))))), Nat.mul(q, K)) == Nat.add(coef(q, 0n, e3_spec(h, q, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)), Nat.add(Nat.mul(q, Nat.mul(q, K)), K)) : Nat}

# Extension law 2. The coefficient of X in E3.mul's product is the schoolbook product in
# F_p[X]/(X^3 - 2) modulo p, for canonical coefficients of b at X and X^2.
law e3_coef1:
  for +a0h: U32
  for +a0l: U32
  for +a1h: U32
  for +a1l: U32
  for +a2h: U32
  for +a2l: U32
  for +b0h: U32
  for +b0l: U32
  for +b1h: U32
  for +b1l: U32
  for +b2h: U32
  for +b2l: U32
  for +h: Nat
  for +r16: Nat
  for +hh: {Nat.add(4n, r16) == h : Nat}
  for +e16: {pow2(16n) == h : Nat}
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +e32: {pow2(32n) == q : Nat}
  for +eq: {Nat.mul(h, h) == q : Nat}
  for +h31: Nat
  for +e31: {pow2(31n) == h31 : Nat}
  for +hcb1: {Nat.is_le(Nat.add(Nat.add(Nat.mul(q, U32.to_nat(b1h)), U32.to_nat(b1l)), q), Nat.mul(q, q)) == True{} : Bool}
  for +hcb2: {Nat.is_le(Nat.add(Nat.add(Nat.mul(q, U32.to_nat(b2h)), U32.to_nat(b2l)), q), Nat.mul(q, q)) == True{} : Bool}
  exs K: Nat
  {Nat.add(Nat.add(Nat.add(Nat.mul(value(q, Gl.Gl{a0h, a0l}), value(q, Gl.Gl{b1h, b1l})), Nat.mul(value(q, Gl.Gl{a1h, a1l}), value(q, Gl.Gl{b0h, b0l}))), Nat.double(Nat.mul(value(q, Gl.Gl{a2h, a2l}), value(q, Gl.Gl{b2h, b2l})))), Nat.mul(q, K)) == Nat.add(coef(q, 1n, e3_spec(h, q, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)), Nat.add(Nat.mul(q, Nat.mul(q, K)), K)) : Nat}

# Extension law 3. The coefficient of X^2 in E3.mul's product is the schoolbook product in
# F_p[X]/(X^3 - 2) modulo p, for canonical coefficients of b at X and X^2.
law e3_coef2:
  for +a0h: U32
  for +a0l: U32
  for +a1h: U32
  for +a1l: U32
  for +a2h: U32
  for +a2l: U32
  for +b0h: U32
  for +b0l: U32
  for +b1h: U32
  for +b1l: U32
  for +b2h: U32
  for +b2l: U32
  for +h: Nat
  for +r16: Nat
  for +hh: {Nat.add(4n, r16) == h : Nat}
  for +e16: {pow2(16n) == h : Nat}
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +e32: {pow2(32n) == q : Nat}
  for +eq: {Nat.mul(h, h) == q : Nat}
  for +h31: Nat
  for +e31: {pow2(31n) == h31 : Nat}
  for +hcb1: {Nat.is_le(Nat.add(Nat.add(Nat.mul(q, U32.to_nat(b1h)), U32.to_nat(b1l)), q), Nat.mul(q, q)) == True{} : Bool}
  for +hcb2: {Nat.is_le(Nat.add(Nat.add(Nat.mul(q, U32.to_nat(b2h)), U32.to_nat(b2l)), q), Nat.mul(q, q)) == True{} : Bool}
  exs K: Nat
  {Nat.add(Nat.add(Nat.add(Nat.mul(value(q, Gl.Gl{a0h, a0l}), value(q, Gl.Gl{b2h, b2l})), Nat.mul(value(q, Gl.Gl{a1h, a1l}), value(q, Gl.Gl{b1h, b1l}))), Nat.mul(value(q, Gl.Gl{a2h, a2l}), value(q, Gl.Gl{b0h, b0l}))), Nat.mul(q, K)) == Nat.add(coef(q, 2n, e3_spec(h, q, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)), Nat.add(Nat.mul(q, Nat.mul(q, K)), K)) : Nat}

# Extension law 4. Every coefficient of E3.mul's product is canonical: below p, stated as value + q <= q^2.
law e3_canonical:
  for +k: Nat
  for +a0h: U32
  for +a0l: U32
  for +a1h: U32
  for +a1l: U32
  for +a2h: U32
  for +a2l: U32
  for +b0h: U32
  for +b0l: U32
  for +b1h: U32
  for +b1l: U32
  for +b2h: U32
  for +b2l: U32
  for +h: Nat
  for +r16: Nat
  for +hh: {Nat.add(4n, r16) == h : Nat}
  for +e16: {pow2(16n) == h : Nat}
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +e32: {pow2(32n) == q : Nat}
  for +eq: {Nat.mul(h, h) == q : Nat}
  {Nat.is_le(Nat.add(coef(q, k, e3_spec(h, q, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)), q), Nat.mul(q, q)) == True{} : Bool}

# Decoding law. The decoders accept a 64-bit word as a field element only when
# Ch.field_candidate(hi, lo) is nonzero; that happens exactly when hi * q + lo is canonical.
law field_check:
  for +hi: U32
  for +lo: U32
  for +q: Nat
  for +r32: Nat
  for +hq: {Nat.add(4n, r32) == q : Nat}
  for +e: {pow2(32n) == q : Nat}
  {U32.is_ne(Ch.field_candidate(hi, lo), 0) == Nat.is_le(Nat.add(value(q, Gl.Gl{hi, lo}), q), Nat.mul(q, q)) : Bool}

# The decoders read four bytes as one little-endian word, as H.u32s writes it.
def word4(a: U32, b: U32, c: U32, d: U32) -> U32:
  (a + U32.shln(b, 8n) + U32.shln(c, 16n) + U32.shln(d, 24n) : U32)

# Byte law 1. H.u32s reads four bytes as word4.
law bytes_words:
  for +a: U32
  for +b: U32
  for +c: U32
  for +d: U32
  {H.u32s([a, b, c, d]) == [word4(a, b, c, d)] : List<&2, U32>}

# Byte law 2. For bytes, each at most 255, H.le gives back the four bytes word4 read.
law bytes_roundtrip:
  for +a: U32
  for +b: U32
  for +c: U32
  for +d: U32
  for +q: Nat
  for +e: {pow2(32n) == q : Nat}
  for +ha: {Nat.is_le(U32.to_nat(a), 255n) == True{} : Bool}
  for +hb: {Nat.is_le(U32.to_nat(b), 255n) == True{} : Bool}
  for +hc: {Nat.is_le(U32.to_nat(c), 255n) == True{} : Bool}
  for +hd: {Nat.is_le(U32.to_nat(d), 255n) == True{} : Bool}
  {H.le(word4(a, b, c, d)) == [a, b, c, d] : List<&2, U32>}
