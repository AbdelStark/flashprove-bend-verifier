# Proof by reflection for sums of naturals. A sum is written as a tree over numbered atoms;
# sort(flat(s)) lists its atoms in order, and its value does not depend on the order. Two sums
# with the same atoms are then equal by computation: eq(env, sa, sb, {==}).
import Base
import ./words.bend as W
import ./radix.bend as R
import ./division.bend as D

type Sum is Data:
  Z{}
  A{i: Nat}
  P{a: Sum, b: Sum}

def get(env: List<&2, Nat>, i: Nat) -> Nat:
  match env i:
    case Nil{} _:
      0n
    case Con{x, _} 0n:
      x
    case Con{_, t} 1n+j:
      get(t, j)

def ev(+env: List<&2, Nat>, s: Sum) -> Nat:
  match s:
    case Z{}:
      0n
    case A{i}:
      get(env, i)
    case P{a, b}:
      Nat.add(ev(env, a), ev(env, b))

def evl(+env: List<&2, Nat>, xs: List<&2, Nat>) -> Nat:
  match xs:
    case Nil{}:
      0n
    case Con{i, t}:
      Nat.add(get(env, i), evl(env, t))

def flat(s: Sum, acc: List<&2, Nat>) -> List<&2, Nat>:
  match s:
    case Z{}:
      acc
    case A{i}:
      i <> acc
    case P{a, b}:
      flat(a, flat(b, acc))

def choose(b: Bool, i: Nat, j: Nat, t: List<&2, Nat>, r: List<&2, Nat>) -> List<&2, Nat>:
  match b:
    case True{}:
      i <> j <> t
    case False{}:
      j <> r

def ins(+i: Nat, xs: List<&2, Nat>) -> List<&2, Nat>:
  match xs:
    case Nil{}:
      [i]
    case Con{+j, +t}:
      choose(Nat.is_le(i, j), i, j, t, ins(i, t))

def sort(xs: List<&2, Nat>) -> List<&2, Nat>:
  match xs:
    case Nil{}:
      []
    case Con{i, t}:
      ins(i, sort(t))

def norm(s: Sum) -> List<&2, Nat>:
  sort(flat(s, []))

law swap:
  for +a: Nat
  for +b: Nat
  for +c: Nat
  {Nat.add(a, Nat.add(b, c)) == Nat.add(b, Nat.add(a, c)) : Nat}

def swap(a, b, c):
  Equal.trans(Nat, Nat.add(a, Nat.add(b, c)), Nat.add(Nat.add(a, b), c), Nat.add(b, Nat.add(a, c)),
    Equal.sym(Nat, Nat.add(Nat.add(a, b), c), Nat.add(a, Nat.add(b, c)), R.add_assoc(a, b, c)),
    Equal.trans(Nat, Nat.add(Nat.add(a, b), c), Nat.add(Nat.add(b, a), c), Nat.add(b, Nat.add(a, c)),
      Equal.cong(Nat, Nat, z => Nat.add(z, c), Nat.add(a, b), Nat.add(b, a), D.add_comm(a, b)),
      R.add_assoc(b, a, c)))

law choose_ok:
  for +env: List<&2, Nat>
  for +b: Bool
  for +i: Nat
  for +j: Nat
  for +t: List<&2, Nat>
  for +r: List<&2, Nat>
  for h: {evl(env, r) == Nat.add(get(env, i), evl(env, t)) : Nat}
  {evl(env, choose(b, i, j, t, r)) == Nat.add(get(env, i), Nat.add(get(env, j), evl(env, t))) : Nat}

def choose_ok(env, b, i, j, t, r, h):
  match b:
    case True{}:
      {==}
    case False{}:
      Equal.trans(Nat, Nat.add(get(env, j), evl(env, r)), Nat.add(get(env, j), Nat.add(get(env, i), evl(env, t))),
        Nat.add(get(env, i), Nat.add(get(env, j), evl(env, t))),
        Equal.cong(Nat, Nat, z => Nat.add(get(env, j), z), evl(env, r), Nat.add(get(env, i), evl(env, t)), h),
        swap(get(env, j), get(env, i), evl(env, t)))

law ins_ok:
  for +env: List<&2, Nat>
  for +i: Nat
  for +xs: List<&2, Nat>
  {evl(env, ins(i, xs)) == Nat.add(get(env, i), evl(env, xs)) : Nat}

def ins_ok(env, i, xs):
  match xs:
    case Nil{}:
      {==}
    case Con{j, t}:
      choose_ok(env, Nat.is_le(i, j), i, j, t, ins(i, t), ins_ok(env, i, t))

law sort_ok:
  for +env: List<&2, Nat>
  for +xs: List<&2, Nat>
  {evl(env, sort(xs)) == evl(env, xs) : Nat}

def sort_ok(env, xs):
  match xs:
    case Nil{}:
      {==}
    case Con{i, t}:
      Equal.trans(Nat, evl(env, ins(i, sort(t))), Nat.add(get(env, i), evl(env, sort(t))),
        Nat.add(get(env, i), evl(env, t)),
        ins_ok(env, i, sort(t)),
        Equal.cong(Nat, Nat, z => Nat.add(get(env, i), z), evl(env, sort(t)), evl(env, t), sort_ok(env, t)))

law flat_ok:
  for +env: List<&2, Nat>
  for +s: Sum
  for +acc: List<&2, Nat>
  {evl(env, flat(s, acc)) == Nat.add(ev(env, s), evl(env, acc)) : Nat}

def flat_ok(env, s, acc):
  match s:
    case Z{}:
      {==}
    case A{i}:
      {==}
    case P{a, b}:
      Equal.trans(Nat, evl(env, flat(a, flat(b, acc))), Nat.add(ev(env, a), evl(env, flat(b, acc))),
        Nat.add(Nat.add(ev(env, a), ev(env, b)), evl(env, acc)),
        flat_ok(env, a, flat(b, acc)),
        Equal.trans(Nat, Nat.add(ev(env, a), evl(env, flat(b, acc))),
          Nat.add(ev(env, a), Nat.add(ev(env, b), evl(env, acc))),
          Nat.add(Nat.add(ev(env, a), ev(env, b)), evl(env, acc)),
          Equal.cong(Nat, Nat, z => Nat.add(ev(env, a), z), evl(env, flat(b, acc)),
            Nat.add(ev(env, b), evl(env, acc)), flat_ok(env, b, acc)),
          Equal.sym(Nat, Nat.add(Nat.add(ev(env, a), ev(env, b)), evl(env, acc)),
            Nat.add(ev(env, a), Nat.add(ev(env, b), evl(env, acc))),
            R.add_assoc(ev(env, a), ev(env, b), evl(env, acc)))))

law norm_ok:
  for +env: List<&2, Nat>
  for +s: Sum
  {evl(env, norm(s)) == ev(env, s) : Nat}

def norm_ok(env, s):
  Equal.trans(Nat, evl(env, sort(flat(s, []))), evl(env, flat(s, [])), ev(env, s),
    sort_ok(env, flat(s, [])),
    Equal.trans(Nat, evl(env, flat(s, [])), Nat.add(ev(env, s), 0n), ev(env, s),
      flat_ok(env, s, []), W.add_zero_r(ev(env, s))))

# Two sums with the same atoms are equal.
law eq:
  for +env: List<&2, Nat>
  for +sa: Sum
  for +sb: Sum
  for h: {norm(sa) == norm(sb) : List<&2, Nat>}
  {ev(env, sa) == ev(env, sb) : Nat}

def eq(env, sa, sb, h):
  Equal.trans(Nat, ev(env, sa), evl(env, norm(sa)), ev(env, sb),
    Equal.sym(Nat, evl(env, norm(sa)), ev(env, sa), norm_ok(env, sa)),
    Equal.trans(Nat, evl(env, norm(sa)), evl(env, norm(sb)), ev(env, sb),
      Equal.cong(List<&2, Nat>, Nat, xs => evl(env, xs), norm(sa), norm(sb), h),
      norm_ok(env, sb)))

def demo(+x: Nat, +y: Nat, +z: Nat) -> {Nat.add(Nat.add(x, y), Nat.add(z, x)) == Nat.add(x, Nat.add(Nat.add(x, z), y)) : Nat}:
  eq([x, y, z], P{P{A{0n}, A{1n}}, P{A{2n}, A{0n}}}, P{A{0n}, P{P{A{0n}, A{2n}}, A{1n}}}, {==})
