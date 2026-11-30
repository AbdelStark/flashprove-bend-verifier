"""Write proofs/wide.bend: the wide product's four words are the 128-bit product. Linear steps are
certificates from lin.py, rechecked by Bend."""
import sys; sys.path.insert(0, sys.path[0])
import lin
from lin import *

def comm(a, b): return Eq(Atom(f"Nat.mul({a}, {b})"), Atom(f"Nat.mul({b}, {a})"), f"Li.mul_comm({a}, {b})")
def mtrans(*steps):
    e = steps[0]
    for s in steps[1:]: e = e.trans(s)
    return e
def assoc(a, b, c):  # mul(mul(a,b),c) == mul(a, mul(b,c))
    return Eq(Atom(f"Nat.mul(Nat.mul({a}, {b}), {c})"), Atom(f"Nat.mul({a}, Nat.mul({b}, {c}))"), f"M32.mul_assoc({a}, {b}, {c})")
def congm(left, x, y, e):  # mul(left, x) == mul(left, y)
    return Eq(Atom(f"Nat.mul({left}, {x})"), Atom(f"Nat.mul({left}, {y})"), f"Equal.cong(Nat, Nat, z => Nat.mul({left}, z), {x}, {y}, {e.pf})")
def congr(x, y, right, e):  # mul(x, right) == mul(y, right)
    return Eq(Atom(f"Nat.mul({x}, {right})"), Atom(f"Nat.mul({y}, {right})"), f"Equal.cong(Nat, Nat, z => Nat.mul(z, {right}), {x}, {y}, {e.pf})")

def qleft(a, b):
    """{mul(a, mul(q, b)) == mul(q, mul(a, b))}"""
    return mtrans(assoc(a, "q", b).sym(), congr(f"Nat.mul({a}, q)", f"Nat.mul(q, {a})", b, comm(a, "q")), assoc("q", a, b))

def expand(l, r):
    """{mul(l, r) == sum of mul(li, rj)} for plain sums; Num(1) factors drop out."""
    l, r = A(l), A(r)
    if isinstance(l, Add):
        first = Eq(Atom(f"Nat.mul({l.text()}, {r.text()})"), Add(Atom(f"Nat.mul({l.a.text()}, {r.text()})"), Atom(f"Nat.mul({l.b.text()}, {r.text()})")),
                   f"Mu.mul_add_l({l.a.text()}, {l.b.text()}, {r.text()})")
        ea, eb = expand(l.a, r), expand(l.b, r)
        return first.trans(ea.plus(eb)) if (ea.pf != "{==}" or eb.pf != "{==}") else Eq(first.l, Add(ea.r, eb.r), first.pf)
    if isinstance(l, Num):
        assert l.k == 1
        return Eq(Atom(f"Nat.mul(1n, {r.text()})"), Add(r, Num(0)), "{==}")
    if isinstance(r, Add):
        first = Eq(Atom(f"Nat.mul({l.text()}, {r.text()})"), Add(Atom(f"Nat.mul({l.text()}, {r.a.text()})"), Atom(f"Nat.mul({l.text()}, {r.b.text()})")),
                   f"Li.mul_add_r({l.text()}, {r.a.text()}, {r.b.text()})")
        ea, eb = expand(l, r.a), expand(l, r.b)
        return first.trans(ea.plus(eb)) if (ea.pf != "{==}" or eb.pf != "{==}") else Eq(first.l, Add(ea.r, eb.r), first.pf)
    if isinstance(r, Num):
        assert r.k == 1
        return Eq(Atom(f"Nat.mul({l.text()}, 1n)"), Add(l, Num(0)),
                  f"Equal.trans(Nat, Nat.mul({l.text()}, 1n), Nat.add({l.text()}, Nat.mul({l.text()}, 0n)), Nat.add({l.text()}, 0n), "
                  f"Li.mul_succ_r({l.text()}, 0n), Equal.cong(Nat, Nat, z => Nat.add({l.text()}, z), Nat.mul({l.text()}, 0n), 0n, Li.mul_zero_r({l.text()})))")
    return Eq(Atom(f"Nat.mul({l.text()}, {r.text()})"), Atom(f"Nat.mul({l.text()}, {r.text()})"), "{==}")

A0, A1, B0, B1 = (f"U32.to_nat({v})" for v in ("a0", "a1", "b0", "b1"))
H = lambda i, j: f"U32.to_nat(Gl.mulhi_at(h, a{i}, b{j}))"
L = lambda i, j: f"U32.to_nat(U32.mul(a{i}, b{j}))"
AB = lambda i, j: f"Nat.mul({(A0, A1)[i]}, {(B0, B1)[j]})"
MIDE = Add(Add(Atom(H(0, 0)), Atom(L(0, 1))), Add(Atom(L(1, 0)), Num(0)))
MID = MIDE.text()
m1 = f"Nat.div({MID}, q)"
TOPE = Add(Add(Atom(H(0, 1)), Atom(H(1, 0))), Add(Atom(L(1, 1)), Atom(m1)))
TOP = TOPE.text()
t1 = f"Nat.div({TOP}, q)"
M0 = f"U32.to_nat(U32.from_nat({MID}))"
T0 = f"U32.to_nat(U32.from_nat({TOP}))"
T1v = f"U32.to_nat(U32.from_nat({t1}))"
X3U = f"U32.add(Gl.mulhi_at(h, a1, b1), U32.from_nat({t1}))"
X3 = f"U32.to_nat({X3U})"
PA = Add(Atom(A0), MulQ(Atom(A1))); PB = Add(Atom(B0), MulQ(Atom(B1)))
PROD = f"Nat.mul({PA.text()}, {PB.text()})"
M32A = "h, r16, hh, e16, q, r32, hq, e32, eq"

def m32(i, j):
    return Eq(Add(MulQ(Atom(H(i, j))), Atom(L(i, j))), Atom(AB(i, j)), f"M32.mul32_value(a{i}, b{j}, {M32A})")

hyps = [Eq(Add(Num(4), Atom("r32")), Atom("q"), "hq")]
for i in (0, 1):
    for j in (0, 1):
        e = m32(i, j)
        hyps.append(e)
        hyps.append(timesq(e))
        hyps.append(timesq(timesq(e)))
# product expansion into canonical q-products
pe = expand(PA, PB)
hyps.append(pe)
hyps.append(qleft(A0, B1))
hyps.append(Eq(Atom(f"Nat.mul(Nat.mul(q, {A1}), {B0})"), Atom(f"Nat.mul(q, {AB(1, 0)})"), assoc("q", A1, B0).pf))
c3 = mtrans(assoc("q", A1, f"Nat.mul(q, {B1})"), congm("q", f"Nat.mul({A1}, Nat.mul(q, {B1}))", f"Nat.mul(q, {AB(1, 1)})", qleft(A1, B1)))
hyps.append(c3)
# columns
for name, E_, tq in (("MID", MIDE, None), ("TOP", TOPE, None)):
    pass
dmm = Eq(Add(Atom(f"Nat.mul({m1}, q)"), Atom(f"Nat.mod({MID}, q)")), MIDE, f"O.divmod_q({MID}, q, r32, hq)")
dmt = Eq(Add(Atom(f"Nat.mul({t1}, q)"), Atom(f"Nat.mod({TOP}, q)")), TOPE, f"O.divmod_q({TOP}, q, r32, hq)")
dmm = derive([dmm, comm(m1, "q")], Add(MulQ(Atom(m1)), Atom(f"Nat.mod({MID}, q)")), MIDE)
dmt = derive([dmt, comm(t1, "q")], Add(MulQ(Atom(t1)), Atom(f"Nat.mod({TOP}, q)")), TOPE)
hyps += [dmm, timesq(dmm), timesq(timesq(dmm)), dmt, timesq(dmt), timesq(timesq(dmt)), timesq(timesq(timesq(dmt))),
         Eq(Atom(M0), Atom(f"Nat.mod({MID}, q)"), f"O.from_mod({MID}, q, r32, hq, e32)"),
         Eq(Atom(T0), Atom(f"Nat.mod({TOP}, q)"), f"O.from_mod({TOP}, q, r32, hq, e32)")]
hyps += [timesq(hyps[-2]), timesq(hyps[-1]), timesq(timesq(hyps[-1]))]
# the value with x3 = H11 + t1, before the U32.add
X3S = Add(Atom(H(1, 1)), Atom(t1))
pre = derive_any(hyps, Add(Atom(L(0, 0)), MulQ(Add(Atom(M0), MulQ(Add(Atom(T0), MulQ(X3S)))))), Atom(PROD))
hyps.append(normalize(pre))
# product < q^4: slacks of the two operands, expanded
def sl(x, s, pf): return Eq(Add(Add(Atom(x), Num(1)), Atom(s)), Atom("q"), pf)
s = {v: sl(f"U32.to_nat({v})", f"O.usl({v})", f"O.u32_slack({v}, q, e32)") for v in ("a0", "a1", "b0", "b1")}
Q2 = Atom("Nat.mul(q, q)")
SA = Add(Atom("O.usl(a0)"), MulQ(Atom("O.usl(a1)")))
SB = Add(Atom("O.usl(b0)"), MulQ(Atom("O.usl(b1)")))
ea = derive_any([s["a0"], s["a1"], timesq(s["a1"])], Add(Add(PA, Num(1)), SA), Q2)
eb = derive_any([s["b0"], s["b1"], timesq(s["b1"])], Add(Add(PB, Num(1)), SB), Q2)
PAs, PBs = Atom(PA.text()), Atom(PB.text())
SAn, _ = norm(SA); SBn, _ = norm(SB)
lhsA = Add(Add(PAs, Num(1)), SAn); lhsB = Add(Add(PBs, Num(1)), SBn)
eaN = Eq(lhsA, Q2, Eq(lhsA, Add(Add(PA, Num(1)), SA), "{==}").pf if False else ea.pf)
qq = mtrans(congr(lhsA.text(), "Nat.mul(q, q)", lhsB.text(), ea), congm("Nat.mul(q, q)", lhsB.text(), "Nat.mul(q, q)", eb))
big = expand(lhsA, lhsB)
q4 = mtrans(assoc("q", "q", "Nat.mul(q, q)"))  # mul(mul(q,q), mul(q,q)) == mul(q, mul(q, mul(q,q)))
hyps += [big, qq, q4]
Q3 = "Nat.mul(q, Nat.mul(q, q))"
# mul(X3S, Q3) in canonical q-products
def q3of(x):
    return mtrans(comm(x, Q3), assoc("q", "Nat.mul(q, q)", x), congm("q", f"Nat.mul(Nat.mul(q, q), {x})", f"Nat.mul(q, Nat.mul(q, {x}))", assoc("q", "q", x)))
x3q = Eq(Atom(f"Nat.mul({X3S.text()}, {Q3})"), Add(Atom(f"Nat.mul({H(1, 1)}, {Q3})"), Atom(f"Nat.mul({t1}, {Q3})")),
         f"Mu.mul_add_l({H(1, 1)}, {t1}, {Q3})")
hyps += [x3q, q3of(H(1, 1)), q3of(t1)]
d = find_slack(hyps, Add(Atom(f"Nat.mul({X3S.text()}, {Q3})"), Num(1)), Atom(f"Nat.mul(q, {Q3})"))
assert d is not None, "no slack for x3"
hx = derive(hyps, Add(Add(Atom(f"Nat.mul({X3S.text()}, {Q3})"), Num(1)), d), Atom(f"Nat.mul(q, {Q3})"))
lt3 = f"M32.mul_lt({X3S.text()}, q, {Q3}, {d.text()}, {hx.pf})"
s3 = Eq(Add(Add(X3S, Num(1)), Atom(f"Nat.sub(q, Nat.add({X3S.text()}, 1n))")), Atom("q"), f"O.lt_slack({X3S.text()}, q, {lt3})")
hyps.append(s3)
# t1 < q, so from_nat keeps it
st = find_slack(hyps, Add(Atom(t1), Num(1)), Atom("q"))
bt = derive(hyps, Add(Add(Atom(t1), Num(1)), st), Atom("q"))
dmt1 = f"Nat.add(Nat.mul(Nat.div({t1}, q), q), Nat.mod({t1}, q))"
h1u = (f"Equal.trans(Nat, Nat.add({t1}, Nat.mul(0n, q)), {t1}, {dmt1}, W.add_zero_r({t1}), "
       f"Equal.sym(Nat, {dmt1}, {t1}, O.divmod_q({t1}, q, r32, hq)))")
modt = f"O.uniq({t1}, 0n, Nat.div({t1}, q), Nat.mod({t1}, q), q, {st.text()}, O.msl({t1}, q), {h1u}, {bt.pf}, O.mod_slack({t1}, q, r32, hq))"
hyps += [Eq(Atom(t1), Atom(f"Nat.mod({t1}, q)"), modt),
         Eq(Atom(T1v), Atom(f"Nat.mod({t1}, q)"), f"O.from_mod({t1}, q, r32, hq, e32)")]
# the top word: its carry is refuted
X3sl = sl(X3, f"O.usl({X3U})", f"O.u32_slack({X3U}, q, e32)")
GOAL_L = Add(Atom(L(0, 0)), MulQ(Add(Atom(M0), MulQ(Add(Atom(T0), MulQ(Atom(X3)))))))
def carry_case(cb):
    hc = Eq(Add(Atom(X3), Add(Atom("q"), Num(0)) if cb else Num(0)), Add(Atom(H(1, 1)), Atom(T1v)), "hc")
    hs = hyps + [hc, X3sl]
    goal = f"{{Nat.add({L(0, 0)}, Nat.mul(q, Nat.add({M0}, Nat.mul(q, Nat.add({T0}, Nat.mul(q, {X3})))))) == {PROD} : Nat}}"
    if cb:
        return refute(hs, goal)
    x3e = derive(hs, Atom(X3), X3S)
    hs = hs + [x3e, timesq(x3e), timesq(timesq(x3e)), timesq(timesq(timesq(x3e)))]
    return derive_any(hs, GOAL_L, Atom(PROD)).pf

out = ['''# the wide product's words are the 128-bit product of two 64-bit values, read at radix q = 2^32 with the
# half radix h = 2^16, both abstract. Generated by scripts/prove-reduce/wide.py; each linear step
# is rechecked here.
import Base
import ../LAWS.bend as Laws
import ../src/goldilocks.bend as Gl
import ./words.bend as W
import ./radix.bend as R
import ./sums.bend as S
import ./linear.bend as Li
import ./order.bend as O
import ./mul.bend as Mu
import ./bits.bend as Bi
import ./mul32.bend as M32
import ./reduce.bend as Rd

# The value of four limbs, x0 lowest, at radix q.
def value4(+q: Nat, w: Gl.W) -> Nat:
  match w:
    case Gl.W{x3, x2, x1, x0}:
      Nat.add(U32.to_nat(x0), Nat.mul(q, Nat.add(U32.to_nat(x1), Nat.mul(q, Nat.add(U32.to_nat(x2), Nat.mul(q, U32.to_nat(x3)))))))
''']
PARAMS = "+a1: U32, +a0: U32, +b1: U32, +b0: U32, +h: Nat, +r16: Nat, +hh: {Nat.add(4n, r16) == h : Nat}, +e16: {Laws.pow2(16n) == h : Nat}, +q: Nat, +r32: Nat, +hq: {Nat.add(4n, r32) == q : Nat}, +e32: {Laws.pow2(32n) == q : Nat}, +eq: {Nat.mul(h, h) == q : Nat}"
GOALT = f"{{Nat.add({L(0, 0)}, Nat.mul(q, Nat.add({M0}, Nat.mul(q, Nat.add({T0}, Nat.mul(q, {X3})))))) == {PROD} : Nat}}"
out.append(f'''def top(+cb: Bool, {PARAMS},
    +hc: {{Nat.add({X3}, Nat.mul(U32.to_nat(Bool.to_u32(cb)), q)) == Nat.add({H(1, 1)}, {T1v}) : Nat}}) -> {GOALT}:
  match cb:
    case False{{}}:
      {carry_case(False)}
    case True{{}}:
      {carry_case(True)}
''')
P32 = "Laws.pow2(32n)"
A_, B_ = f"Gl.mulhi_at(h, a1, b1)", f"U32.from_nat({t1})"
CC = f"U32.to_nat(Gl.carry({A_}, {X3U}))"
HC = (f"Equal.trans(Nat, Nat.add({X3}, Nat.mul({CC}, q)), Nat.add({X3}, Nat.mul({CC}, {P32})), Nat.add(U32.to_nat({A_}), U32.to_nat({B_})), "
      f"Equal.cong(Nat, Nat, z => Nat.add({X3}, Nat.mul({CC}, z)), q, {P32}, Equal.sym(Nat, {P32}, q, e32)), W.carry_exact({A_}, {B_}))")
out.append(f'''# The 128-bit product: value4(q, Laws.wide_spec(h, q, a1, a0, b1, b0)) = (a0 + q a1) * (b0 + q b1).
law wide_value:
  for +a1: U32
  for +a0: U32
  for +b1: U32
  for +b0: U32
  for +h: Nat
  for +r16: Nat
  for +hh: {{Nat.add(4n, r16) == h : Nat}}
  for +e16: {{Laws.pow2(16n) == h : Nat}}
  for +q: Nat
  for +r32: Nat
  for +hq: {{Nat.add(4n, r32) == q : Nat}}
  for +e32: {{Laws.pow2(32n) == q : Nat}}
  for +eq: {{Nat.mul(h, h) == q : Nat}}
  {{value4(q, Laws.wide_spec(h, q, a1, a0, b1, b0)) == {PROD} : Nat}}

def wide_value(a1, a0, b1, b0, h, r16, hh, e16, q, r32, hq, e32, eq):
  top(U32.is_lt({X3U}, {A_}), a1, a0, b1, b0, h, r16, hh, e16, q, r32, hq, e32, eq, {HC})
''')
open(sys.argv[1], 'w').write('\n'.join(out))

# ---------- the field product: reduce the wide product ----------
X2T, X1T, X0T = f"U32.from_nat({TOP})", f"U32.from_nat({MID})", "U32.mul(a0, b0)"
XS = f"{X3U}, {X2T}, {X1T}, {X0T}"
VAL = f"Laws.value(q, Gl.Gl.reduce_at(q, {XS}))"
INP = f"Laws.input(q, {XS})"
WV = f"wide_value(a1, a0, b1, b0, h, r16, hh, e16, q, r32, hq, e32, eq)"
CT = lambda K: f"{{Nat.add({PROD}, Nat.mul(q, {K})) == Nat.add(Laws.value(q, Laws.mul_spec(h, q, a1, a0, b1, b0)), Nat.add(Nat.mul(q, Nat.mul(q, {K})), {K})) : Nat}}"
RT = f"&k: Nat -> {{Nat.add({INP}, Nat.mul(q, k)) == Nat.add({VAL}, Nat.add(Nat.mul(q, Nat.mul(q, k)), k)) : Nat}}"
out.append(f'''# The reduced value is the wide value modulo p: wide_input + q*k = value + q*(q*k) + k.
def mul_congruent({PARAMS}) ->
    &k: Nat -> {{Nat.add(Laws.wide_input(h, q, a1, a0, b1, b0), Nat.mul(q, k)) == Nat.add(Laws.value(q, Laws.mul_spec(h, q, a1, a0, b1, b0)), Nat.add(Nat.mul(q, Nat.mul(q, k)), k)) : Nat}}:
  Rd.reduce_congruent(q, e32, {XS})

def mul_canonical({PARAMS}) ->
    {{Nat.is_le(Nat.add(Laws.value(q, Laws.mul_spec(h, q, a1, a0, b1, b0)), q), Nat.mul(q, q)) == True{{}} : Bool}}:
  Rd.reduce_canonical(q, e32, {XS})
''')

# The field product with an explicit multiple of p: the reduction's witness.
out.append(f'''def mulwit(+h: Nat, +q: Nat, +r32: Nat, +a1: U32, +a0: U32, +b1: U32, +b0: U32) -> Nat:
  Rd.rwit(q, r32, {XS})

def mul_cong_eq({PARAMS}) ->
    {{Nat.add(Laws.wide_input(h, q, a1, a0, b1, b0), Nat.mul(q, mulwit(h, q, r32, a1, a0, b1, b0))) == Nat.add(Laws.value(q, Laws.mul_spec(h, q, a1, a0, b1, b0)), Nat.add(Nat.mul(q, Nat.mul(q, mulwit(h, q, r32, a1, a0, b1, b0))), mulwit(h, q, r32, a1, a0, b1, b0))) : Nat}}:
  Rd.reduce_cong_eq(q, e32, r32, hq, {XS})
''')
open(sys.argv[1], 'w').write('\n'.join(out))

