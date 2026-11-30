# Linear arithmetic over naturals, the steps a generated proof is built from: add two equations,
# cancel a common term, refute 1 + a + c = c, and distribute a factor over a sum.
import Base
import ./words.bend as W
import ./radix.bend as R
import ./division.bend as D
import ./sums.bend as S

def plus(+a: Nat, +b: Nat, +c: Nat, +d: Nat, e1: {a == b : Nat}, e2: {c == d : Nat}) ->
    {Nat.add(a, c) == Nat.add(b, d) : Nat}:
  Equal.trans(Nat, Nat.add(a, c), Nat.add(b, c), Nat.add(b, d),
    Equal.cong(Nat, Nat, z => Nat.add(z, c), a, b, e1),
    Equal.cong(Nat, Nat, z => Nat.add(b, z), c, d, e2))

def pred(n: Nat) -> Nat:
  match n:
    case 0n:
      0n
    case 1n+p:
      p

law cancel:
  for +a: Nat
  for +b: Nat
  for +c: Nat
  for h: {Nat.add(a, c) == Nat.add(b, c) : Nat}
  {a == b : Nat}

def cancel(a, b, c, h):
  match c:
    case 0n:
      Equal.trans(Nat, a, Nat.add(a, 0n), b, Equal.sym(Nat, Nat.add(a, 0n), a, W.add_zero_r(a)),
        Equal.trans(Nat, Nat.add(a, 0n), Nat.add(b, 0n), b, h, W.add_zero_r(b)))
    case 1n+k:
      cancel(a, b, k,
        Equal.cong(Nat, Nat, z => pred(z), 1n+Nat.add(a, k), 1n+Nat.add(b, k),
          Equal.trans(Nat, 1n+Nat.add(a, k), Nat.add(a, 1n+k), 1n+Nat.add(b, k),
            Equal.sym(Nat, Nat.add(a, 1n+k), 1n+Nat.add(a, k), W.add_succ_r(a, k)),
            Equal.trans(Nat, Nat.add(a, 1n+k), Nat.add(b, 1n+k), 1n+Nat.add(b, k), h, W.add_succ_r(b, k)))))

def zero_disc(n: Nat) -> Type:
  match n:
    case 0n:
      Unit
    case 1n+p:
      Empty

law no_cycle:
  for +a: Nat
  for +c: Nat
  for h: {Nat.add(1n+a, c) == c : Nat}
  Empty

def no_cycle(a, c, h):
  match c:
    case 0n:
      %Equal.sym(Nat, 1n+Nat.add(a, 0n), 0n, h) : zero_disc(_)
      Unit{}
    case 1n+k:
      no_cycle(a, k,
        Equal.trans(Nat, 1n+Nat.add(a, k), Nat.add(a, 1n+k), k,
          Equal.sym(Nat, Nat.add(a, 1n+k), 1n+Nat.add(a, k), W.add_succ_r(a, k)),
          Equal.cong(Nat, Nat, z => pred(z), 1n+Nat.add(a, 1n+k), 1n+k, h)))

law mul_zero_r:
  for +q: Nat
  {Nat.mul(q, 0n) == 0n : Nat}

def mul_zero_r(q):
  match q:
    case 0n:
      {==}
    case 1n+p:
      mul_zero_r(p)

law mul_succ_r:
  for +q: Nat
  for +k: Nat
  {Nat.mul(q, 1n+k) == Nat.add(q, Nat.mul(q, k)) : Nat}

def mul_succ_r(q, k):
  match q:
    case 0n:
      {==}
    case 1n+p:
      Equal.cong(Nat, Nat, z => 1n+z, Nat.add(k, Nat.mul(p, 1n+k)), Nat.add(p, Nat.add(k, Nat.mul(p, k))),
        Equal.trans(Nat, Nat.add(k, Nat.mul(p, 1n+k)), Nat.add(k, Nat.add(p, Nat.mul(p, k))),
          Nat.add(p, Nat.add(k, Nat.mul(p, k))),
          Equal.cong(Nat, Nat, z => Nat.add(k, z), Nat.mul(p, 1n+k), Nat.add(p, Nat.mul(p, k)), mul_succ_r(p, k)),
          S.swap(k, p, Nat.mul(p, k))))

law mul_add_r:
  for +q: Nat
  for +a: Nat
  for +b: Nat
  {Nat.mul(q, Nat.add(a, b)) == Nat.add(Nat.mul(q, a), Nat.mul(q, b)) : Nat}

def mul_add_r(q, a, b):
  match q:
    case 0n:
      {==}
    case 1n+p:
      Equal.trans(Nat, Nat.add(Nat.add(a, b), Nat.mul(p, Nat.add(a, b))),
        Nat.add(Nat.add(a, b), Nat.add(Nat.mul(p, a), Nat.mul(p, b))),
        Nat.add(Nat.add(a, Nat.mul(p, a)), Nat.add(b, Nat.mul(p, b))),
        Equal.cong(Nat, Nat, z => Nat.add(Nat.add(a, b), z), Nat.mul(p, Nat.add(a, b)),
          Nat.add(Nat.mul(p, a), Nat.mul(p, b)), mul_add_r(p, a, b)),
        S.eq([a, b, Nat.mul(p, a), Nat.mul(p, b)],
          S.P{S.P{S.A{0n}, S.A{1n}}, S.P{S.A{2n}, S.A{3n}}},
          S.P{S.P{S.A{0n}, S.A{2n}}, S.P{S.A{1n}, S.A{3n}}}, {==}))

law mul_comm:
  for +a: Nat
  for +b: Nat
  {Nat.mul(a, b) == Nat.mul(b, a) : Nat}

def mul_comm(a, b):
  match a:
    case 0n:
      Equal.sym(Nat, Nat.mul(b, 0n), 0n, mul_zero_r(b))
    case 1n+p:
      Equal.trans(Nat, Nat.add(b, Nat.mul(p, b)), Nat.add(b, Nat.mul(b, p)), Nat.mul(b, 1n+p),
        Equal.cong(Nat, Nat, z => Nat.add(b, z), Nat.mul(p, b), Nat.mul(b, p), mul_comm(p, b)),
        Equal.sym(Nat, Nat.mul(b, 1n+p), Nat.add(b, Nat.mul(b, p)), mul_succ_r(b, p)))
