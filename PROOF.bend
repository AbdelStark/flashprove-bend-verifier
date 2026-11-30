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
