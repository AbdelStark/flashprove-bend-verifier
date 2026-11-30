# The final step of Gl.reduce_at tests hi against 4294967295 and lo against 0, then masks hi with
# U32.sub(ge, 1), which is all ones or zero. These lemmas say what those operations compute,
# for any width first and then at 32 bits.
import Base
import ../LAWS.bend as Laws
import ./words.bend as W
import ./wrap.bend as Wr

# The word with every bit set.
def full(n: Nat) -> Word(n):
  match n:
    case 0n:
      WNil{}
    case 1n+p:
      WCon{True{}, full(p)}

law and_full:
  for +n: Nat
  for +x: Word(n)
  {Word.and(n, x, full(n)) == x : Word(n)}

def and_full(n, x):
  match n:
    case 0n:
      match x:
        case WNil{}:
          {==}
    case 1n+p:
      match x:
        case WCon{False{}, t}:
          Equal.cong(Word(p), Word(1n+p), w => WCon{False{}, w}, Word.and(p, t, full(p)), t, and_full(p, t))
        case WCon{True{}, t}:
          Equal.cong(Word(p), Word(1n+p), w => WCon{True{}, w}, Word.and(p, t, full(p)), t, and_full(p, t))

law and_zero:
  for +n: Nat
  for +x: Word(n)
  {Word.and(n, x, Word.zero(n)) == Word.zero(n) : Word(n)}

def and_zero(n, x):
  match n:
    case 0n:
      match x:
        case WNil{}:
          {==}
    case 1n+p:
      match x:
        case WCon{False{}, t}:
          Equal.cong(Word(p), Word(1n+p), w => WCon{False{}, w}, Word.and(p, t, Word.zero(p)), Word.zero(p), and_zero(p, t))
        case WCon{True{}, t}:
          Equal.cong(Word(p), Word(1n+p), w => WCon{False{}, w}, Word.and(p, t, Word.zero(p)), Word.zero(p), and_zero(p, t))

def all_ones() -> {U32.sub(Bool.to_u32(False{}), 1) == U32{full(32n)} : U32}:
  {==}

def no_ones() -> {U32.sub(Bool.to_u32(True{}), 1) == U32{Word.zero(32n)} : U32}:
  {==}

# With ge = 0 the mask U32.sub(ge, 1) keeps hi; with ge = 1 it clears it.
law mask_keep:
  for +a: U32
  {U32.and(a, U32.sub(Bool.to_u32(False{}), 1)) == a : U32}

def mask_keep(a):
  match a:
    case U32{x}:
      %Equal.sym(U32, U32.sub(Bool.to_u32(False{}), 1), U32{full(32n)}, all_ones()) : {U32.and(U32{x}, _) == U32{x} : U32}
      Equal.cong(Word(32n), U32, w => U32{w}, Word.and(32n, x, full(32n)), x, and_full(32n, x))

law mask_clear:
  for +a: U32
  {U32.and(a, U32.sub(Bool.to_u32(True{}), 1)) == 0 : U32}

def mask_clear(a):
  match a:
    case U32{x}:
      %Equal.sym(U32, U32.sub(Bool.to_u32(True{}), 1), U32{Word.zero(32n)}, no_ones()) : {U32.and(U32{x}, _) == 0 : U32}
      Equal.cong(Word(32n), U32, w => U32{w}, Word.and(32n, x, Word.zero(32n)), Word.zero(32n), and_zero(32n, x))

# The low bit decides a comparison only when the higher bits tie.
law fin_low_false:
  for +t: Cmp
  {Cmp.is_eq(Word.cmp.fin(False{}, True{}, t)) == False{} : Bool}

def fin_low_false(t):
  match t:
    case LT{}:
      {==}
    case EQ{}:
      {==}
    case GT{}:
      {==}

law fin_high_false:
  for +t: Cmp
  {Cmp.is_eq(Word.cmp.fin(True{}, False{}, t)) == False{} : Bool}

def fin_high_false(t):
  match t:
    case LT{}:
      {==}
    case EQ{}:
      {==}
    case GT{}:
      {==}

law fin_same:
  for +b: Bool
  for +t: Cmp
  {Cmp.is_eq(Word.cmp.fin(b, b, t)) == Cmp.is_eq(t) : Bool}

def fin_same(b, t):
  match b t:
    case False{} LT{}:
      {==}
    case False{} EQ{}:
      {==}
    case False{} GT{}:
      {==}
    case True{} LT{}:
      {==}
    case True{} EQ{}:
      {==}
    case True{} GT{}:
      {==}

# A word equals the all-ones word exactly when every bit is set.
law eq_full:
  for +n: Nat
  for +x: Word(n)
  {Cmp.is_eq(Word.cmp(n, x, full(n))) == Wr.ones(n, x) : Bool}

def eq_full(n, x):
  match n:
    case 0n:
      match x:
        case WNil{}:
          {==}
    case 1n+p:
      match x:
        case WCon{False{}, t}:
          fin_low_false(Word.cmp(p, t, full(p)))
        case WCon{True{}, t}:
          Equal.trans(Bool, Cmp.is_eq(Word.cmp.fin(True{}, True{}, Word.cmp(p, t, full(p)))),
            Cmp.is_eq(Word.cmp(p, t, full(p))), Wr.ones(p, t),
            fin_same(True{}, Word.cmp(p, t, full(p))), eq_full(p, t))

def top_bits() -> {4294967295 == U32{full(32n)} : U32}:
  {==}

# Gl.reduce_at's test hi == 4294967295 is the all-ones test.
law eq_top:
  for +a: U32
  {U32.is_eq(a, 4294967295) == Wr.ones32(a) : Bool}

def eq_top(a):
  match a:
    case U32{x}:
      %Equal.sym(U32, 4294967295, U32{full(32n)}, top_bits()) : {U32.is_eq(U32{x}, _) == Wr.ones32(U32{x}) : Bool}
      eq_full(32n, x)

law double_zero:
  for +t: Nat
  {Nat.is_eq(Nat.double(t), 0n) == Nat.is_eq(t, 0n) : Bool}

def double_zero(t):
  match t:
    case 0n:
      {==}
    case 1n+s:
      {==}

# A word equals zero exactly when its value is zero.
law eq_zero:
  for +n: Nat
  for +x: Word(n)
  {Cmp.is_eq(Word.cmp(n, x, Word.zero(n))) == Nat.is_eq(Word.to_nat(n, x), 0n) : Bool}

def eq_zero(n, x):
  match n:
    case 0n:
      match x:
        case WNil{}:
          {==}
    case 1n+p:
      match x:
        case WCon{False{}, t}:
          Equal.trans(Bool, Cmp.is_eq(Word.cmp.fin(False{}, False{}, Word.cmp(p, t, Word.zero(p)))),
            Cmp.is_eq(Word.cmp(p, t, Word.zero(p))), Nat.is_eq(Nat.double(Word.to_nat(p, t)), 0n),
            fin_same(False{}, Word.cmp(p, t, Word.zero(p))),
            Equal.trans(Bool, Cmp.is_eq(Word.cmp(p, t, Word.zero(p))), Nat.is_eq(Word.to_nat(p, t), 0n),
              Nat.is_eq(Nat.double(Word.to_nat(p, t)), 0n), eq_zero(p, t),
              Equal.sym(Bool, Nat.is_eq(Nat.double(Word.to_nat(p, t)), 0n), Nat.is_eq(Word.to_nat(p, t), 0n),
                double_zero(Word.to_nat(p, t)))))
        case WCon{True{}, t}:
          fin_high_false(Word.cmp(p, t, Word.zero(p)))

def zero_bits() -> {0 == U32{Word.zero(32n)} : U32}:
  {==}

# Gl.reduce_at's test lo != 0 is a test of lo's value.
law ne_zero:
  for +a: U32
  {U32.is_ne(a, 0) == Bool.not(Nat.is_eq(U32.to_nat(a), 0n)) : Bool}

def ne_zero(a):
  match a:
    case U32{x}:
      %Equal.sym(U32, 0, U32{Word.zero(32n)}, zero_bits()) : {U32.is_ne(U32{x}, _) == Bool.not(Nat.is_eq(U32.to_nat(U32{x}), 0n)) : Bool}
      Equal.cong(Bool, Bool, b => Bool.not(b), Cmp.is_eq(Word.cmp(32n, x, Word.zero(32n))),
        Nat.is_eq(Word.to_nat(32n, x), 0n), eq_zero(32n, x))

def disc(b: Bool) -> Type:
  match b:
    case False{}:
      Empty
    case True{}:
      Unit

def clash(e: {False{} == True{} : Bool}) -> Empty:
  %Equal.sym(Bool, False{}, True{}, e) : disc(_)
  Unit{}

law succ_one:
  for +x: Nat
  {Nat.add(x, 1n) == 1n+x : Nat}

def succ_one(x):
  Equal.trans(Nat, Nat.add(x, 1n), 1n+Nat.add(x, 0n), 1n+x,
    W.add_succ_r(x, 0n), Equal.cong(Nat, Nat, z => 1n+z, Nat.add(x, 0n), x, W.add_zero_r(x)))

# A word with every bit set is 2^n - 1.
law ones_value:
  for +n: Nat
  for +x: Word(n)
  for e: {Wr.ones(n, x) == True{} : Bool}
  {Nat.add(Word.to_nat(n, x), 1n) == Laws.pow2(n) : Nat}

def ones_value(n, x, e):
  match n:
    case 0n:
      match x:
        case WNil{}:
          {==}
    case 1n+p:
      match x:
        case WCon{False{}, t}:
          Empty.absurd({Nat.add(Nat.double(Word.to_nat(p, t)), 1n) == Nat.double(Laws.pow2(p)) : Nat}, clash(e))
        case WCon{True{}, t}:
          +T = Word.to_nat(p, t)
          Equal.trans(Nat, Nat.add(1n+Nat.double(T), 1n), 2n+Nat.double(T), Nat.double(Laws.pow2(p)),
            succ_one(1n+Nat.double(T)),
            Equal.cong(Nat, Nat, z => Nat.double(z), 1n+T, Laws.pow2(p),
              Equal.trans(Nat, 1n+T, Nat.add(T, 1n), Laws.pow2(p),
                Equal.sym(Nat, Nat.add(T, 1n), 1n+T, succ_one(T)), ones_value(p, t, e))))
