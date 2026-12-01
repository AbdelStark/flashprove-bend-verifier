import Base
import ./LAWS.bend as Laws
import ./proofs/words.bend as W
import ./proofs/radix.bend as R
import ./proofs/division.bend as D
import ./proofs/wrap.bend as Wr
import ./proofs/masks.bend as M
import ./proofs/sums.bend as S
import ./proofs/linear.bend as Li
import ./proofs/order.bend as O
import ./proofs/mul.bend as Mu
import ./proofs/bits.bend as Bi
import ./proofs/mul32.bend as M32
import ./proofs/wide.bend as Wd
import ./proofs/lower.bend as Lw
import ./proofs/sum3.bend as S3
import ./proofs/bitsor.bend as Bo
import ./proofs/dbl.bend as Db
import ./proofs/e3.bend as E3p
import ./proofs/e3_canon.bend as E3c
import ./proofs/canon.bend as Cn
import ./proofs/bytes.bend as By
import ./proofs/reduce.bend as Rd

def Laws.carry_exact(a, b):
  W.carry_exact(a, b)

def Laws.borrow_exact(a, b):
  W.borrow_exact(a, b)

def Laws.radix():
  R.radix()

def Laws.reduce_canonical(q, e, x3, x2, x1, x0):
  Rd.reduce_canonical(q, e, x3, x2, x1, x0)

def Laws.reduce_congruent(q, e, x3, x2, x1, x0):
  Rd.reduce_congruent(q, e, x3, x2, x1, x0)

def Laws.reduce_canonical_at_radix(x3, x2, x1, x0):
  Rd.reduce_canonical(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Equal.sym(Nat, Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Laws.pow2(32n), R.radix()), x3, x2, x1, x0)

def Laws.reduce_congruent_at_radix(x3, x2, x1, x0):
  Rd.reduce_congruent(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Equal.sym(Nat, Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Laws.pow2(32n), R.radix()), x3, x2, x1, x0)

def Laws.half_radix():
  R.half_radix()

def Laws.wide_exact(a1, a0, b1, b0, h, r16, hh, e16, q, r32, hq, e32, eq):
  Wd.wide_value(a1, a0, b1, b0, h, r16, hh, e16, q, r32, hq, e32, eq)

def Laws.mul_canonical(a1, a0, b1, b0, h, r16, hh, e16, q, r32, hq, e32, eq):
  Wd.mul_canonical(a1, a0, b1, b0, h, r16, hh, e16, q, r32, hq, e32, eq)

def Laws.mul_congruent(a1, a0, b1, b0, h, r16, hh, e16, q, r32, hq, e32, eq):
  Wd.mul_congruent(a1, a0, b1, b0, h, r16, hh, e16, q, r32, hq, e32, eq)

def Laws.wide_exact_at_radix(a1, a0, b1, b0):
  Laws.wide_exact(a1, a0, b1, b0, Nat.mul(256n, 256n), Nat.double(Nat.double(Li.pred(Laws.pow2(14n)))), Equal.trans(Nat, Nat.add(4n, Nat.double(Nat.double(Li.pred(Laws.pow2(14n))))), Laws.pow2(16n), Nat.mul(256n, 256n), Rd.four_gen(14n, Li.pred(Laws.pow2(14n)), Rd.pos(14n)), Equal.sym(Nat, Nat.mul(256n, 256n), Laws.pow2(16n), R.half_radix())), Equal.sym(Nat, Nat.mul(256n, 256n), Laws.pow2(16n), R.half_radix()), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Nat.double(Nat.double(Li.pred(Laws.pow2(30n)))), Rd.four(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Equal.sym(Nat, Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Laws.pow2(32n), R.radix())), Equal.sym(Nat, Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Laws.pow2(32n), R.radix()), {==})

def Laws.mul_canonical_at_radix(a1, a0, b1, b0):
  Laws.mul_canonical(a1, a0, b1, b0, Nat.mul(256n, 256n), Nat.double(Nat.double(Li.pred(Laws.pow2(14n)))), Equal.trans(Nat, Nat.add(4n, Nat.double(Nat.double(Li.pred(Laws.pow2(14n))))), Laws.pow2(16n), Nat.mul(256n, 256n), Rd.four_gen(14n, Li.pred(Laws.pow2(14n)), Rd.pos(14n)), Equal.sym(Nat, Nat.mul(256n, 256n), Laws.pow2(16n), R.half_radix())), Equal.sym(Nat, Nat.mul(256n, 256n), Laws.pow2(16n), R.half_radix()), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Nat.double(Nat.double(Li.pred(Laws.pow2(30n)))), Rd.four(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Equal.sym(Nat, Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Laws.pow2(32n), R.radix())), Equal.sym(Nat, Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Laws.pow2(32n), R.radix()), {==})

def Laws.mul_congruent_at_radix(a1, a0, b1, b0):
  Laws.mul_congruent(a1, a0, b1, b0, Nat.mul(256n, 256n), Nat.double(Nat.double(Li.pred(Laws.pow2(14n)))), Equal.trans(Nat, Nat.add(4n, Nat.double(Nat.double(Li.pred(Laws.pow2(14n))))), Laws.pow2(16n), Nat.mul(256n, 256n), Rd.four_gen(14n, Li.pred(Laws.pow2(14n)), Rd.pos(14n)), Equal.sym(Nat, Nat.mul(256n, 256n), Laws.pow2(16n), R.half_radix())), Equal.sym(Nat, Nat.mul(256n, 256n), Laws.pow2(16n), R.half_radix()), Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Nat.double(Nat.double(Li.pred(Laws.pow2(30n)))), Rd.four(Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Equal.sym(Nat, Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Laws.pow2(32n), R.radix())), Equal.sym(Nat, Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)), Laws.pow2(32n), R.radix()), {==})

def Laws.sum3_congruent(q, e, r32, hq, p3, p2, p1, p0, u3, u2, u1, u0, r3, r2, r1, r0):
  (S3.sum3_wit(q, r32, p3, p2, p1, p0, u3, u2, u1, u0, r3, r2, r1, r0), S3.sum3_cong_eq(q, e, r32, hq, p3, p2, p1, p0, u3, u2, u1, u0, r3, r2, r1, r0))

def Laws.sum3_canonical(q, e, r32, hq, p3, p2, p1, p0, u3, u2, u1, u0, r3, r2, r1, r0):
  S3.sum3_canonical(q, e, r32, hq, p3, p2, p1, p0, u3, u2, u1, u0, r3, r2, r1, r0)

def Laws.double_value(h, l, q, r32, hq, h31, e31, e32, hc):
  Db.double_value(h, l, q, r32, hq, h31, e31, e32, hc)

def Laws.double_canonical(h, l, q, r32, hq, h31, e31, e32, hc):
  Db.double_canonical(h, l, q, r32, hq, h31, e31, e32, hc)

def Laws.e3_coef0(a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l, h, r16, hh, e16, q, r32, hq, e32, eq, h31, e31, hcb1, hcb2):
  E3p.coef0(a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l, h, r16, hh, e16, q, r32, hq, e32, eq, h31, e31, hcb1, hcb2)

def Laws.e3_coef1(a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l, h, r16, hh, e16, q, r32, hq, e32, eq, h31, e31, hcb1, hcb2):
  E3p.coef1(a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l, h, r16, hh, e16, q, r32, hq, e32, eq, h31, e31, hcb1, hcb2)

def Laws.e3_coef2(a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l, h, r16, hh, e16, q, r32, hq, e32, eq, h31, e31, hcb1, hcb2):
  E3p.coef2(a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l, h, r16, hh, e16, q, r32, hq, e32, eq, h31, e31, hcb1, hcb2)

def Laws.e3_canonical(k, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l, h, r16, hh, e16, q, r32, hq, e32, eq):
  E3c.e3_canonical(k, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l, h, r16, hh, e16, q, r32, hq, e32, eq)

def Laws.field_check(hi, lo, q, r32, hq, e):
  Cn.field_check(hi, lo, q, r32, hq, e)

def Laws.bytes_words(a, b, c, d):
  {==}

def Laws.bytes_roundtrip(a, b, c, d, q, e, ha, hb, hc, hd):
  By.roundtrip(a, b, c, d, q, e, ha, hb, hc, hd)
