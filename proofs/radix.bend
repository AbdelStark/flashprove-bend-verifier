# Lemmas behind the radix law: products of powers of two, proven with the exponent abstract.
# Bend's checker expands a closed numeral in unary, so 2^32 is reached as (2^8)^4 from
# 256 = 2^8, which it can expand, and never computed.
import Base
import ../src/goldilocks.bend as Gl
import ../LAWS.bend as Laws
import ./words.bend as W

law add_assoc:
  for +a: Nat
  for +b: Nat
  for +c: Nat
  {Nat.add(Nat.add(a, b), c) == Nat.add(a, Nat.add(b, c)) : Nat}

def add_assoc(a, b, c):
  match a:
    case 0n:
      {==}
    case 1n+p:
      Equal.cong(Nat, Nat, z => 1n+z, Nat.add(Nat.add(p, b), c), Nat.add(p, Nat.add(b, c)), add_assoc(p, b, c))

# double(x) = x + x
law double_self:
  for +x: Nat
  {Nat.double(x) == Nat.add(x, x) : Nat}

def double_self(x):
  match x:
    case 0n:
      {==}
    case 1n+p:
      Equal.trans(Nat, 2n+Nat.double(p), 2n+Nat.add(p, p), 1n+Nat.add(p, 1n+p),
        Equal.cong(Nat, Nat, z => 2n+z, Nat.double(p), Nat.add(p, p), double_self(p)),
        Equal.cong(Nat, Nat, z => 1n+z, 1n+Nat.add(p, p), Nat.add(p, 1n+p),
          Equal.sym(Nat, Nat.add(p, 1n+p), 1n+Nat.add(p, p), W.add_succ_r(p, p))))

# mul(double a, b) = double(mul(a, b))
law mul_double:
  for +a: Nat
  for +b: Nat
  {Nat.mul(Nat.double(a), b) == Nat.double(Nat.mul(a, b)) : Nat}

def mul_double(a, b):
  match a:
    case 0n:
      {==}
    case 1n+p:
      # mul(2+2p, b) = b + (b + mul(2p, b)) = (b + b) + double(mul(p, b)) = double(b) + double(mul(p,b))
      Equal.trans(Nat, Nat.add(b, Nat.add(b, Nat.mul(Nat.double(p), b))),
        Nat.add(Nat.add(b, b), Nat.double(Nat.mul(p, b))),
        Nat.double(Nat.add(b, Nat.mul(p, b))),
        Equal.trans(Nat, Nat.add(b, Nat.add(b, Nat.mul(Nat.double(p), b))),
          Nat.add(b, Nat.add(b, Nat.double(Nat.mul(p, b)))),
          Nat.add(Nat.add(b, b), Nat.double(Nat.mul(p, b))),
          Equal.cong(Nat, Nat, z => Nat.add(b, Nat.add(b, z)), Nat.mul(Nat.double(p), b), Nat.double(Nat.mul(p, b)), mul_double(p, b)),
          Equal.sym(Nat, Nat.add(Nat.add(b, b), Nat.double(Nat.mul(p, b))), Nat.add(b, Nat.add(b, Nat.double(Nat.mul(p, b)))),
            add_assoc(b, b, Nat.double(Nat.mul(p, b))))),
        Equal.trans(Nat, Nat.add(Nat.add(b, b), Nat.double(Nat.mul(p, b))),
          Nat.add(Nat.double(b), Nat.double(Nat.mul(p, b))),
          Nat.double(Nat.add(b, Nat.mul(p, b))),
          Equal.cong(Nat, Nat, z => Nat.add(z, Nat.double(Nat.mul(p, b))), Nat.add(b, b), Nat.double(b),
            Equal.sym(Nat, Nat.double(b), Nat.add(b, b), double_self(b))),
          Equal.sym(Nat, Nat.double(Nat.add(b, Nat.mul(p, b))), Nat.add(Nat.double(b), Nat.double(Nat.mul(p, b))),
            W.double_add(b, Nat.mul(p, b)))))

# Laws.pow2(a + b) = Laws.pow2(a) * Laws.pow2(b)
law pow2_add:
  for +a: Nat
  for +b: Nat
  {Nat.mul(Laws.pow2(a), Laws.pow2(b)) == Laws.pow2(Nat.add(a, b)) : Nat}

def pow2_add(a, b):
  match a:
    case 0n:
      W.add_zero_r(Laws.pow2(b))
    case 1n+p:
      Equal.trans(Nat, Nat.mul(Nat.double(Laws.pow2(p)), Laws.pow2(b)), Nat.double(Nat.mul(Laws.pow2(p), Laws.pow2(b))),
        Nat.double(Laws.pow2(Nat.add(p, b))),
        mul_double(Laws.pow2(p), Laws.pow2(b)),
        Equal.cong(Nat, Nat, z => Nat.double(z), Nat.mul(Laws.pow2(p), Laws.pow2(b)), Laws.pow2(Nat.add(p, b)), pow2_add(p, b)))

law b256:
  {256n == Laws.pow2(8n) : Nat}

def b256():
  {==}

# For a = 2^k, (a * a) * (a * a) = 2^(4k), with a and k abstract.
law quad:
  for +a: Nat
  for +k: Nat
  for e: {a == Laws.pow2(k) : Nat}
  {Nat.mul(Nat.mul(a, a), Nat.mul(a, a)) == Laws.pow2(Nat.add(Nat.add(k, k), Nat.add(k, k))) : Nat}

def quad(a, k, e):
  %Equal.sym(Nat, a, Laws.pow2(k), e) : {Nat.mul(Nat.mul(_, _), Nat.mul(_, _)) == Laws.pow2(Nat.add(Nat.add(k, k), Nat.add(k, k))) : Nat}
  Equal.trans(Nat, Nat.mul(Nat.mul(Laws.pow2(k), Laws.pow2(k)), Nat.mul(Laws.pow2(k), Laws.pow2(k))),
    Nat.mul(Laws.pow2(Nat.add(k, k)), Laws.pow2(Nat.add(k, k))), Laws.pow2(Nat.add(Nat.add(k, k), Nat.add(k, k))),
    Equal.trans(Nat, Nat.mul(Nat.mul(Laws.pow2(k), Laws.pow2(k)), Nat.mul(Laws.pow2(k), Laws.pow2(k))),
      Nat.mul(Laws.pow2(Nat.add(k, k)), Nat.mul(Laws.pow2(k), Laws.pow2(k))), Nat.mul(Laws.pow2(Nat.add(k, k)), Laws.pow2(Nat.add(k, k))),
      Equal.cong(Nat, Nat, z => Nat.mul(z, Nat.mul(Laws.pow2(k), Laws.pow2(k))), Nat.mul(Laws.pow2(k), Laws.pow2(k)), Laws.pow2(Nat.add(k, k)), pow2_add(k, k)),
      Equal.cong(Nat, Nat, z => Nat.mul(Laws.pow2(Nat.add(k, k)), z), Nat.mul(Laws.pow2(k), Laws.pow2(k)), Laws.pow2(Nat.add(k, k)), pow2_add(k, k))),
    pow2_add(Nat.add(k, k), Nat.add(k, k)))

# The radix Gl.reduce passes to Gl.reduce_at is 2^32.
def radix() -> {Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)) == Laws.pow2(32n) : Nat}:
  Equal.trans(Nat, Nat.mul(Nat.mul(256n, 256n), Nat.mul(256n, 256n)),
    Laws.pow2(Nat.add(Nat.add(8n, 8n), Nat.add(8n, 8n))), Laws.pow2(32n), quad(256n, 8n, b256()),
    Equal.cong(Nat, Nat, z => Laws.pow2(z), Nat.add(Nat.add(8n, 8n), Nat.add(8n, 8n)), 32n, {==}))

# For a = 2^k, a * a = 2^(2k), with a and k abstract.
law pair:
  for +a: Nat
  for +k: Nat
  for e: {a == Laws.pow2(k) : Nat}
  {Nat.mul(a, a) == Laws.pow2(Nat.add(k, k)) : Nat}

def pair(a, k, e):
  %Equal.sym(Nat, a, Laws.pow2(k), e) : {Nat.mul(_, _) == Laws.pow2(Nat.add(k, k)) : Nat}
  pow2_add(k, k)

# The half radix mulhi passes to mulhi_at is 2^16.
def half_radix() -> {Nat.mul(256n, 256n) == Laws.pow2(16n) : Nat}:
  Equal.trans(Nat, Nat.mul(256n, 256n), Laws.pow2(Nat.add(8n, 8n)), Laws.pow2(16n), pair(256n, 8n, b256()),
    Equal.cong(Nat, Nat, z => Laws.pow2(z), Nat.add(8n, 8n), 16n, {==}))
