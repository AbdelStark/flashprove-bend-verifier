# Division by a nonzero divisor b = 1 + bp, from Base's Nat.divmod loop: n = div * b + mod with
# mod < b. The loop keeps r + m + 1 = b, where r is the running remainder and m the room left
# before it reaches b. Every lemma holds for an abstract divisor, so no large number is expanded.
import Base
import ./words.bend as W

law add_comm:
  for +x: Nat
  for +y: Nat
  {Nat.add(x, y) == Nat.add(y, x) : Nat}

def add_comm(x, y):
  match x:
    case 0n:
      Equal.sym(Nat, Nat.add(y, 0n), y, W.add_zero_r(y))
    case 1n+p:
      Equal.trans(Nat, 1n+Nat.add(p, y), 1n+Nat.add(y, p), Nat.add(y, 1n+p),
        Equal.cong(Nat, Nat, z => 1n+z, Nat.add(p, y), Nat.add(y, p), add_comm(p, y)),
        Equal.sym(Nat, Nat.add(y, 1n+p), 1n+Nat.add(y, p), W.add_succ_r(y, p)))

def quot(n: Nat, m: Nat, d: Nat, r: Nat) -> Nat: Pair.fst(Nat, Nat, Nat.divmod.go(n, m, d, r))
def rest(n: Nat, m: Nat, d: Nat, r: Nat) -> Nat: Pair.snd(Nat, Nat, Nat.divmod.go(n, m, d, r))

# Each step of the loop keeps quotient * b + remainder + the input still to read.
law go_value:
  for +n: Nat
  for +m: Nat
  for +d: Nat
  for +r: Nat
  for +b: Nat
  for +e: {1n+Nat.add(m, r) == b : Nat}
  {Nat.add(Nat.mul(quot(n, m, d, r), b), rest(n, m, d, r)) == Nat.add(Nat.add(Nat.mul(d, b), r), n) : Nat}

def go_value(n, m, d, r, b, e):
  match n:
    case 0n:
      Equal.sym(Nat, Nat.add(Nat.add(Nat.mul(d, b), r), 0n), Nat.add(Nat.mul(d, b), r),
        W.add_zero_r(Nat.add(Nat.mul(d, b), r)))
    case 1n+np:
      match m:
        case 0n:
          +M = Nat.mul(d, b)
          Equal.trans(Nat, Nat.add(Nat.mul(quot(np, r, 1n+d, 0n), b), rest(np, r, 1n+d, 0n)),
            Nat.add(Nat.add(Nat.add(b, M), 0n), np), Nat.add(Nat.add(M, r), 1n+np),
            go_value(np, r, 1n+d, 0n, b,
              Equal.trans(Nat, 1n+Nat.add(r, 0n), 1n+r, b,
                Equal.cong(Nat, Nat, z => 1n+z, Nat.add(r, 0n), r, W.add_zero_r(r)), e)),
          Equal.trans(Nat, Nat.add(Nat.add(Nat.add(b, M), 0n), np), Nat.add(Nat.add(b, M), np),
            Nat.add(Nat.add(M, r), 1n+np),
            Equal.cong(Nat, Nat, z => Nat.add(z, np), Nat.add(Nat.add(b, M), 0n), Nat.add(b, M),
              W.add_zero_r(Nat.add(b, M))),
          Equal.trans(Nat, Nat.add(Nat.add(b, M), np), Nat.add(Nat.add(1n+r, M), np),
            Nat.add(Nat.add(M, r), 1n+np),
            Equal.cong(Nat, Nat, z => Nat.add(Nat.add(z, M), np), b, 1n+r, Equal.sym(Nat, 1n+r, b, e)),
          Equal.trans(Nat, 1n+Nat.add(Nat.add(r, M), np), 1n+Nat.add(Nat.add(M, r), np),
            Nat.add(Nat.add(M, r), 1n+np),
            Equal.cong(Nat, Nat, z => 1n+Nat.add(z, np), Nat.add(r, M), Nat.add(M, r), add_comm(r, M)),
            Equal.sym(Nat, Nat.add(Nat.add(M, r), 1n+np), 1n+Nat.add(Nat.add(M, r), np),
              W.add_succ_r(Nat.add(M, r), np))))))
        case 1n+mp:
          +M = Nat.mul(d, b)
          Equal.trans(Nat, Nat.add(Nat.mul(quot(np, mp, d, 1n+r), b), rest(np, mp, d, 1n+r)),
            Nat.add(Nat.add(M, 1n+r), np), Nat.add(Nat.add(M, r), 1n+np),
            go_value(np, mp, d, 1n+r, b,
              Equal.trans(Nat, 1n+Nat.add(mp, 1n+r), 2n+Nat.add(mp, r), b,
                Equal.cong(Nat, Nat, z => 1n+z, Nat.add(mp, 1n+r), 1n+Nat.add(mp, r), W.add_succ_r(mp, r)), e)),
          Equal.trans(Nat, Nat.add(Nat.add(M, 1n+r), np), 1n+Nat.add(Nat.add(M, r), np),
            Nat.add(Nat.add(M, r), 1n+np),
            Equal.cong(Nat, Nat, z => Nat.add(z, np), Nat.add(M, 1n+r), 1n+Nat.add(M, r), W.add_succ_r(M, r)),
            Equal.sym(Nat, Nat.add(Nat.add(M, r), 1n+np), 1n+Nat.add(Nat.add(M, r), np),
              W.add_succ_r(Nat.add(M, r), np))))

law lt_succ_add:
  for +r: Nat
  for +m: Nat
  {Nat.cmp(r, 1n+Nat.add(m, r)) == LT{} : Cmp}

def lt_succ_add(r, m):
  match r:
    case 0n:
      {==}
    case 1n+s:
      %Equal.sym(Nat, Nat.add(m, 1n+s), 1n+Nat.add(m, s), W.add_succ_r(m, s)) : {Nat.cmp(s, _) == LT{} : Cmp}
      lt_succ_add(s, m)

# The remainder stays below b.
law go_below:
  for +n: Nat
  for +m: Nat
  for +d: Nat
  for +r: Nat
  for +b: Nat
  for e: {1n+Nat.add(m, r) == b : Nat}
  {Nat.cmp(rest(n, m, d, r), b) == LT{} : Cmp}

def go_below(n, m, d, r, b, e):
  match n:
    case 0n:
      %e : {Nat.cmp(r, _) == LT{} : Cmp}
      lt_succ_add(r, m)
    case 1n+np:
      match m:
        case 0n:
          go_below(np, r, 1n+d, 0n, b,
            Equal.trans(Nat, 1n+Nat.add(r, 0n), 1n+r, b,
              Equal.cong(Nat, Nat, z => 1n+z, Nat.add(r, 0n), r, W.add_zero_r(r)), e))
        case 1n+mp:
          go_below(np, mp, d, 1n+r, b,
            Equal.trans(Nat, 1n+Nat.add(mp, 1n+r), 2n+Nat.add(mp, r), b,
              Equal.cong(Nat, Nat, z => 1n+z, Nat.add(mp, 1n+r), 1n+Nat.add(mp, r), W.add_succ_r(mp, r)), e))

# Base's division: n = div(n, b) * b + mod(n, b), and mod(n, b) < b, for every b = 1 + bp.
law div_mod:
  for +n: Nat
  for +bp: Nat
  {Nat.add(Nat.mul(Nat.div(n, 1n+bp), 1n+bp), Nat.mod(n, 1n+bp)) == n : Nat}

def div_mod(n, bp):
  go_value(n, bp, 0n, 0n, 1n+bp,
    Equal.cong(Nat, Nat, z => 1n+z, Nat.add(bp, 0n), bp, W.add_zero_r(bp)))

law mod_below:
  for +n: Nat
  for +bp: Nat
  {Nat.cmp(Nat.mod(n, 1n+bp), 1n+bp) == LT{} : Cmp}

def mod_below(n, bp):
  go_below(n, bp, 0n, 0n, 1n+bp,
    Equal.cong(Nat, Nat, z => 1n+z, Nat.add(bp, 0n), bp, W.add_zero_r(bp)))
