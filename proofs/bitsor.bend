# Bit facts for Gl.double: a word of value zero is the zero word, or with the zero word changes
# nothing, and or of a word whose low bit is clear with a word of value at most one adds them.
import Base
import ../LAWS.bend as Laws
import ./words.bend as W
import ./linear.bend as Li
import ./masks.bend as M
import ./reduce.bend as Rd

law dbl_zero:
  for +t: Nat
  for h: {Nat.double(t) == 0n : Nat}
  {t == 0n : Nat}

def dbl_zero(t, h):
  match t:
    case 0n:
      {==}
    case 1n+s:
      Empty.absurd({1n+s == 0n : Nat}, Rd.succ_zero(1n+Nat.double(s), h))

law zero_value:
  for +n: Nat
  for +x: Word(n)
  for h: {Word.to_nat(n, x) == 0n : Nat}
  {x == Word.zero(n) : Word(n)}

def zero_value(n, x, h):
  match n:
    case 0n:
      match x:
        case WNil{}:
          {==}
    case 1n+p:
      match x:
        case WCon{False{}, t}:
          Equal.cong(Word(p), Word(1n+p), w => WCon{False{}, w}, t, Word.zero(p),
            zero_value(p, t, dbl_zero(Word.to_nat(p, t), h)))
        case WCon{True{}, t}:
          Empty.absurd({WCon{True{}, t} == Word.zero(1n+p) : Word(1n+p)}, Rd.succ_zero(Nat.double(Word.to_nat(p, t)), h))

law or_zero:
  for +n: Nat
  for +x: Word(n)
  {Word.or(n, x, Word.zero(n)) == x : Word(n)}

def or_zero(n, x):
  match n:
    case 0n:
      match x:
        case WNil{}:
          {==}
    case 1n+p:
      match x:
        case WCon{False{}, t}:
          Equal.cong(Word(p), Word(1n+p), w => WCon{False{}, w}, Word.or(p, t, Word.zero(p)), t, or_zero(p, t))
        case WCon{True{}, t}:
          Equal.cong(Word(p), Word(1n+p), w => WCon{True{}, w}, Word.or(p, t, Word.zero(p)), t, or_zero(p, t))

law small:
  for +t: Nat
  for +d: Nat
  for h: {Nat.add(Nat.double(t), d) == 1n : Nat}
  {t == 0n : Nat}

def small(t, d, h):
  match t:
    case 0n:
      {==}
    case 1n+s:
      Empty.absurd({1n+s == 0n : Nat}, Rd.succ_zero(Nat.add(Nat.double(s), d), Equal.cong(Nat, Nat, z => Li.pred(z), 2n+Nat.add(Nat.double(s), d), 1n, h)))

law add_eq_zero:
  for +x: Nat
  for +d: Nat
  for h: {Nat.add(x, d) == 0n : Nat}
  {x == 0n : Nat}

def add_eq_zero(x, d, h):
  match x:
    case 0n:
      {==}
    case 1n+y:
      Empty.absurd({1n+y == 0n : Nat}, Rd.succ_zero(Nat.add(y, d), h))

law small1:
  for +t: Nat
  for +d: Nat
  for h: {Nat.add(1n+Nat.double(t), d) == 1n : Nat}
  {t == 0n : Nat}

def small1(t, d, h):
  dbl_zero(t, add_eq_zero(Nat.double(t), d, Equal.cong(Nat, Nat, z => Li.pred(z), 1n+Nat.add(Nat.double(t), d), 1n, h)))

# or of a word with a clear low bit and a word of value at most one is their sum.
law or_low:
  for +p: Nat
  for +a: Word(p)
  for +y: Word(1n+p)
  for +d: Nat
  for h: {Nat.add(Word.to_nat(1n+p, y), d) == 1n : Nat}
  {Word.to_nat(1n+p, Word.or(1n+p, WCon{False{}, a}, y)) == Nat.add(Word.to_nat(1n+p, WCon{False{}, a}), Word.to_nat(1n+p, y)) : Nat}

def or_low(p, a, y, d, h):
  match y:
    case WCon{False{}, t}:
      +A = Word.to_nat(p, a)
      +T = Word.to_nat(p, t)
      +hT = small(T, d, h)
      +eqo = Equal.trans(Word(p), Word.or(p, a, t), Word.or(p, a, Word.zero(p)), a,
        Equal.cong(Word(p), Word(p), w => Word.or(p, a, w), t, Word.zero(p), zero_value(p, t, hT)), or_zero(p, a))
      Equal.trans(Nat, Nat.double(Word.to_nat(p, Word.or(p, a, t))), Nat.double(A), Nat.add(Nat.double(A), Nat.double(T)),
        Equal.cong(Word(p), Nat, w => Nat.double(Word.to_nat(p, w)), Word.or(p, a, t), a, eqo),
        Equal.sym(Nat, Nat.add(Nat.double(A), Nat.double(T)), Nat.double(A),
          Equal.trans(Nat, Nat.add(Nat.double(A), Nat.double(T)), Nat.add(Nat.double(A), 0n), Nat.double(A),
            Equal.cong(Nat, Nat, z => Nat.add(Nat.double(A), Nat.double(z)), T, 0n, hT), W.add_zero_r(Nat.double(A)))))
    case WCon{True{}, t}:
      +A = Word.to_nat(p, a)
      +T = Word.to_nat(p, t)
      +hT = small1(T, d, h)
      +eqo = Equal.trans(Word(p), Word.or(p, a, t), Word.or(p, a, Word.zero(p)), a,
        Equal.cong(Word(p), Word(p), w => Word.or(p, a, w), t, Word.zero(p), zero_value(p, t, hT)), or_zero(p, a))
      Equal.trans(Nat, 1n+Nat.double(Word.to_nat(p, Word.or(p, a, t))), 1n+Nat.double(A), Nat.add(Nat.double(A), 1n+Nat.double(T)),
        Equal.cong(Word(p), Nat, w => 1n+Nat.double(Word.to_nat(p, w)), Word.or(p, a, t), a, eqo),
        Equal.sym(Nat, Nat.add(Nat.double(A), 1n+Nat.double(T)), 1n+Nat.double(A),
          Equal.trans(Nat, Nat.add(Nat.double(A), 1n+Nat.double(T)), Nat.add(Nat.double(A), 1n), 1n+Nat.double(A),
            Equal.cong(Nat, Nat, z => Nat.add(Nat.double(A), 1n+Nat.double(z)), T, 0n, hT), M.succ_one(Nat.double(A)))))
