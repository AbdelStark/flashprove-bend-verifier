# U32.from_nat(n) counts up from zero with U32.inc, so it keeps n modulo 2^32: the word's value
# plus 2^32 for every wrap equals n. Proven for any width first, then applied at 32 bits.
import Base
import ../LAWS.bend as Laws
import ./words.bend as W
import ./radix.bend as R

# Every bit of the word is set, so incrementing it wraps to zero.
def ones(n: Nat, w: Word(n)) -> Bool:
  match n:
    case 0n:
      True{}
    case 1n+p:
      match w:
        case WCon{False{}, t}:
          False{}
        case WCon{True{}, t}:
          ones(p, t)

# Incrementing adds one, less 2^n when the word wraps.
law inc_value:
  for +n: Nat
  for +w: Word(n)
  {Nat.add(Word.to_nat(n, Word.inc(n, w)), W.scale(ones(n, w), Laws.pow2(n))) == 1n+Word.to_nat(n, w) : Nat}

def inc_value(n, w):
  match n:
    case 0n:
      match w:
        case WNil{}:
          {==}
    case 1n+p:
      match w:
        case WCon{False{}, t}:
          W.add_zero_r(1n+Nat.double(Word.to_nat(p, t)))
        case WCon{True{}, t}:
          +I = Word.to_nat(p, Word.inc(p, t))
          +o = ones(p, t)
          Equal.trans(Nat, Nat.add(Nat.double(I), W.scale(o, Nat.double(Laws.pow2(p)))),
            Nat.add(Nat.double(I), Nat.double(W.scale(o, Laws.pow2(p)))), 2n+Nat.double(Word.to_nat(p, t)),
            Equal.cong(Nat, Nat, z => Nat.add(Nat.double(I), z), W.scale(o, Nat.double(Laws.pow2(p))),
              Nat.double(W.scale(o, Laws.pow2(p))), W.scale_double(o, Laws.pow2(p))),
          Equal.trans(Nat, Nat.add(Nat.double(I), Nat.double(W.scale(o, Laws.pow2(p)))),
            Nat.double(Nat.add(I, W.scale(o, Laws.pow2(p)))), 2n+Nat.double(Word.to_nat(p, t)),
            Equal.sym(Nat, Nat.double(Nat.add(I, W.scale(o, Laws.pow2(p)))),
              Nat.add(Nat.double(I), Nat.double(W.scale(o, Laws.pow2(p)))), W.double_add(I, W.scale(o, Laws.pow2(p)))),
            Equal.cong(Nat, Nat, z => Nat.double(z), Nat.add(I, W.scale(o, Laws.pow2(p))),
              1n+Word.to_nat(p, t), inc_value(p, t))))

def ones32(a: U32) -> Bool:
  match a:
    case U32{x}:
      ones(32n, x)

# Bridges between the U32 and Word spellings, with no large number for the checker to expand.
def inc_word(x: Word(32n)) -> {Word.to_nat(32n, Word.inc(32n, x)) == U32.to_nat(U32.inc(U32{x})) : Nat}:
  {==}

def ones_word(x: Word(32n)) -> {ones(32n, x) == ones32(U32{x}) : Bool}:
  {==}

def value_word(x: Word(32n)) -> {Word.to_nat(32n, x) == U32.to_nat(U32{x}) : Nat}:
  {==}

law inc32:
  for +a: U32
  {Nat.add(U32.to_nat(U32.inc(a)), W.scale(ones32(a), Laws.pow2(32n))) == 1n+U32.to_nat(a) : Nat}

def inc32(a):
  match a:
    case U32{x}:
      %inc_word(x) : {Nat.add(_, W.scale(ones32(U32{x}), Laws.pow2(32n))) == 1n+U32.to_nat(U32{x}) : Nat}
      %ones_word(x) : {Nat.add(Word.to_nat(32n, Word.inc(32n, x)), W.scale(_, Laws.pow2(32n))) == 1n+U32.to_nat(U32{x}) : Nat}
      %value_word(x) : {Nat.add(Word.to_nat(32n, Word.inc(32n, x)), W.scale(ones(32n, x), Laws.pow2(32n))) == 1n+_ : Nat}
      inc_value(32n, x)

# How many times counting up to n wraps past 2^32 - 1.
def wraps(+n: Nat) -> Nat:
  match n:
    case 0n:
      0n
    case 1n+p:
      Nat.add(W.bit(ones32(U32.from_nat(p))), wraps(p))

# One count: a wrap moves 2^32 from the word into the wrap count.
law count:
  for +o: Bool
  for +I: Nat
  for +T: Nat
  for +w: Nat
  for +q: Nat
  for +p: Nat
  for h1: {Nat.add(I, W.scale(o, q)) == 1n+T : Nat}
  for h2: {Nat.add(T, Nat.mul(w, q)) == p : Nat}
  {Nat.add(I, Nat.mul(Nat.add(W.bit(o), w), q)) == 1n+p : Nat}

def count(o, I, T, w, q, p, h1, h2):
  match o:
    case False{}:
      Equal.trans(Nat, Nat.add(I, Nat.mul(w, q)), Nat.add(1n+T, Nat.mul(w, q)), 1n+p,
        Equal.cong(Nat, Nat, z => Nat.add(z, Nat.mul(w, q)), I, 1n+T,
          Equal.trans(Nat, I, Nat.add(I, 0n), 1n+T, Equal.sym(Nat, Nat.add(I, 0n), I, W.add_zero_r(I)), h1)),
        Equal.cong(Nat, Nat, z => 1n+z, Nat.add(T, Nat.mul(w, q)), p, h2))
    case True{}:
      Equal.trans(Nat, Nat.add(I, Nat.add(q, Nat.mul(w, q))), Nat.add(Nat.add(I, q), Nat.mul(w, q)), 1n+p,
        Equal.sym(Nat, Nat.add(Nat.add(I, q), Nat.mul(w, q)), Nat.add(I, Nat.add(q, Nat.mul(w, q))),
          R.add_assoc(I, q, Nat.mul(w, q))),
      Equal.trans(Nat, Nat.add(Nat.add(I, q), Nat.mul(w, q)), Nat.add(1n+T, Nat.mul(w, q)), 1n+p,
        Equal.cong(Nat, Nat, z => Nat.add(z, Nat.mul(w, q)), Nat.add(I, q), 1n+T, h1),
        Equal.cong(Nat, Nat, z => 1n+z, Nat.add(T, Nat.mul(w, q)), p, h2)))

# U32.from_nat(n) plus q per wrap is n, for q = 2^32. The radix stays abstract (q, with
# e : 2^32 = q) because unfolding from_nat next to a closed 2^32 overflows the checker.
law from_value:
  for +n: Nat
  for +q: Nat
  for +e: {Laws.pow2(32n) == q : Nat}
  {Nat.add(U32.to_nat(U32.from_nat(n)), Nat.mul(wraps(n), q)) == n : Nat}

def from_value(n, q, e):
  match n:
    case 0n:
      {==}
    case 1n+p:
      +F = U32.from_nat(p)
      +I = U32.to_nat(U32.inc(F))
      +o = ones32(F)
      count(o, I, U32.to_nat(F), wraps(p), q, p,
        Equal.trans(Nat, Nat.add(I, W.scale(o, q)), Nat.add(I, W.scale(o, Laws.pow2(32n))), 1n+U32.to_nat(F),
          Equal.sym(Nat, Nat.add(I, W.scale(o, Laws.pow2(32n))), Nat.add(I, W.scale(o, q)),
            Equal.cong(Nat, Nat, z => Nat.add(I, W.scale(o, z)), Laws.pow2(32n), q, e)),
          inc32(F)),
        from_value(p, q, e))
