import Base
import ./LAWS.bend as Laws
import ./proofs/words.bend as W
import ./proofs/radix.bend as R
import ./proofs/division.bend as D
import ./proofs/wrap.bend as Wr
import ./proofs/masks.bend as M

def Laws.carry_exact(a, b):
  W.carry_exact(a, b)

def Laws.borrow_exact(a, b):
  W.borrow_exact(a, b)

def Laws.radix():
  R.radix()
