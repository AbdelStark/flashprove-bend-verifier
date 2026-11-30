"""Emit Bend proofs of linear facts over naturals, from certificates found in Python.

Expressions are sums of atoms (opaque Bend terms) and small numerals. An Eq carries its two sides
and a Bend proof term. Equalities come from Gaussian elimination over the hypotheses; refutations
from a phase-1 simplex. Every step is rechecked by Bend's checker, so the search is untrusted."""
from fractions import Fraction
from math import lcm

ONE = "1n"

class E:
    pass

class Atom(E):
    def __init__(s, t): s.t = t
    def text(s): return s.t
    def atoms(s, out): out.setdefault(s.t, 0)
    def lin(s): return {s.t: 1}

class Num(E):
    def __init__(s, k): s.k = k
    def text(s): return f"{s.k}n"
    def atoms(s, out):
        if s.k: out.setdefault(ONE, 0)
    def lin(s): return {ONE: s.k} if s.k else {}

class Add(E):
    def __init__(s, a, b): s.a, s.b = a, b
    def text(s): return f"Nat.add({s.a.text()}, {s.b.text()})"
    def atoms(s, out): s.a.atoms(out); s.b.atoms(out)
    def lin(s):
        d = dict(s.a.lin())
        for k, v in s.b.lin().items(): d[k] = d.get(k, 0) + v
        return d

def A(t): return Atom(t) if isinstance(t, str) else t
def add(*xs):
    xs = [A(x) for x in xs]
    if not xs: return Num(0)
    r = xs[-1]
    for x in reversed(xs[:-1]): r = Add(x, r)
    return r
def scale(k, x):
    return add(*([x] * k)) if k else Num(0)

def from_lin(d):
    """A canonical expression for a linear form with nonnegative coefficients."""
    xs = []
    for k in sorted(d):
        v = d[k]
        assert v >= 0, (k, v)
        if k == ONE:
            if v: xs.append(Num(v))
        else:
            xs += [Atom(k)] * v
    return add(*xs)

def tree(e, idx):
    if isinstance(e, Atom): return f"S.A{{{idx[e.t]}n}}"
    if not isinstance(e, (Num, Add)): return f"S.A{{{idx[e.text()]}n}}"
    if isinstance(e, Num):
        if e.k == 0: return "S.Z{}"
        r = f"S.A{{{idx[ONE]}n}}"
        for _ in range(e.k - 1): r = f"S.P{{S.A{{{idx[ONE]}n}}, {r}}}"
        return r
    return f"S.P{{{tree(e.a, idx)}, {tree(e.b, idx)}}}"

def same(a, b):
    la, lb = a.lin(), b.lin()
    keys = set(la) | set(lb)
    return all(la.get(k, 0) == lb.get(k, 0) for k in keys)

def rearr(a, b):
    """Proof of {a == b} when both sides hold the same atoms."""
    assert same(a, b), (a.text(), b.text())
    at = {}
    a.atoms(at); b.atoms(at)
    names = sorted(at)
    idx = {n: i for i, n in enumerate(names)}
    env = "[" + ", ".join(names) + "]"
    return f"S.eq({env}, {tree(a, idx)}, {tree(b, idx)}, {{==}})"

class Eq:
    def __init__(s, l, r, pf): s.l, s.r, s.pf = A(l), A(r), pf
    def sym(s): return Eq(s.r, s.l, f"Equal.sym(Nat, {s.l.text()}, {s.r.text()}, {s.pf})")
    def trans(s, o): return Eq(s.l, o.r, f"Equal.trans(Nat, {s.l.text()}, {s.r.text()}, {o.r.text()}, {s.pf}, {o.pf})")
    def plus(s, o):
        return Eq(Add(s.l, o.l), Add(s.r, o.r),
                  f"Li.plus({s.l.text()}, {s.r.text()}, {o.l.text()}, {o.r.text()}, {s.pf}, {o.pf})")
    def to(s, l, r):
        """Restate with both sides rearranged."""
        l, r = A(l), A(r)
        e = s
        if l.text() != s.l.text(): e = Eq(l, s.l, rearr(l, s.l)).trans(e)
        if r.text() != s.r.text(): e = e.trans(Eq(s.r, r, rearr(s.r, r)))
        return e
    def cancel(s, c):
        """From {a + c == b + c} (as written) to {a == b}."""
        assert isinstance(s.l, Add) and isinstance(s.r, Add) and s.l.b.text() == c.text() == s.r.b.text()
        return Eq(s.l.a, s.r.a, f"Li.cancel({s.l.a.text()}, {s.r.a.text()}, {c.text()}, {s.pf})")

def refl(e): e = A(e); return Eq(e, e, "{==}")

def vec(eq):
    """L - R as a linear form."""
    d = dict(eq.l.lin())
    for k, v in eq.r.lin().items(): d[k] = d.get(k, 0) - v
    return {k: v for k, v in d.items() if v}

def combo(hyps, coefs):
    """Sum of c * hyp (a negative c uses the hypothesis reversed), as one Eq."""
    total = None
    for c, h in zip(coefs, hyps):
        if c == 0: continue
        e = h if c > 0 else h.sym()
        for _ in range(abs(c)):
            total = e if total is None else total.plus(e)
    return total

def solve_eq(hyps, target):
    """Integer c with vec(target) = sum c_j vec(hyp_j). Pivots on unit entries first, which
    keeps the certificate integral when an integral one exists along that path."""
    vs = [vec(h) for h in hyps]
    tv = vec(target)
    keys = sorted(set(tv).union(*[set(v) for v in vs]))
    n = len(hyps)
    rows = [[Fraction(v.get(k, 0)) for v in vs] + [Fraction(tv.get(k, 0))] for k in keys]
    used_r, piv = set(), {}
    while True:
        best = None
        for i, row in enumerate(rows):
            if i in used_r: continue
            for j in range(n):
                if j in piv or row[j] == 0: continue
                score = 0 if abs(row[j]) == 1 else 1
                if best is None or score < best[0]: best = (score, i, j)
                if score == 0: break
            if best and best[0] == 0: break
        if best is None: break
        _, i, j = best
        pv = rows[i][j]
        rows[i] = [x / pv for x in rows[i]]
        for k in range(len(rows)):
            if k != i and rows[k][j] != 0:
                f = rows[k][j]
                rows[k] = [a - f * b for a, b in zip(rows[k], rows[i])]
        used_r.add(i); piv[j] = i
    for i, row in enumerate(rows):
        if i not in used_r and row[-1] != 0: return None
    c = [Fraction(0)] * n
    for j, i in piv.items(): c[j] = rows[i][-1]
    if any(x.denominator != 1 for x in c): return None
    return [int(x) for x in c]

def derive(hyps, l, r):
    """Proof of {l == r} from the hypotheses, if it follows linearly."""
    l, r = A(l), A(r)
    target = Eq(l, r, None)
    c = solve_eq(hyps, target)
    if c is None: raise ValueError("no linear derivation of " + l.text() + " == " + r.text())
    if all(x == 0 for x in c): return Eq(l, r, rearr(l, r))
    H = combo(hyps, c)  # H.l == H.r with vec(H) = vec(target): l + H.r == r + H.l formally
    e = Eq(Add(l, H.r), Add(r, H.l), rearr(Add(l, H.r), Add(r, H.l)))
    e = e.trans(Eq(Add(r, H.l), Add(r, H.r), f"Equal.cong(Nat, Nat, z => Nat.add({r.text()}, z), {H.l.text()}, {H.r.text()}, {H.pf})"))
    return e.cancel(H.r)

def simplex_feasible(A_, b):
    """Find x >= 0 with A_ x >= b (rows), or None. Phase 1 with Bland's rule, exact."""
    m, n = len(A_), len(A_[0]) if A_ else 0
    # A x - s + a = b, with rows negated so that b >= 0.
    T = []
    basis = []
    ncol = n + m + m
    for i in range(m):
        row = [Fraction(x) for x in A_[i]] + [Fraction(0)] * (2 * m) + [Fraction(b[i])]
        row[n + i] = Fraction(-1)
        if row[-1] < 0: row = [-x for x in row]
        row[n + m + i] = Fraction(1)
        T.append(row); basis.append(n + m + i)
    cost = [Fraction(0)] * (n + m) + [Fraction(1)] * m + [Fraction(0)]
    for i in range(m):
        cost = [c - t for c, t in zip(cost, T[i])]
    while True:
        col = next((j for j in range(ncol) if cost[j] < 0), None)
        if col is None: break
        rr = None
        for i in range(m):
            if T[i][col] > 0:
                ratio = T[i][-1] / T[i][col]
                if rr is None or ratio < rr[0] or (ratio == rr[0] and basis[i] < basis[rr[1]]): rr = (ratio, i)
        if rr is None: return None
        i = rr[1]
        pv = T[i][col]
        T[i] = [x / pv for x in T[i]]
        for k in range(m):
            if k != i and T[k][col] != 0:
                f = T[k][col]; T[k] = [a - f * bb for a, bb in zip(T[k], T[i])]
        f = cost[col]; cost = [a - f * bb for a, bb in zip(cost, T[i])]
        basis[i] = col
    if -cost[-1] != 0: return None
    x = [Fraction(0)] * ncol
    for i, bi in enumerate(basis): x[bi] = T[i][-1]
    return x[:n]

def refute(hyps, goal_type):
    """A proof of goal_type from contradictory hypotheses: a combination L == R where L - R is
    a positive constant plus a nonnegative sum of atoms."""
    vs = [vec(h) for h in hyps]
    keys = sorted(set().union(*[set(v) for v in vs]))
    n = len(hyps)
    for sign in (1, -1):
        rows, b = [], []
        for k in keys:
            rows.append([sign * v.get(k, 0) for v in vs] + [-sign * v.get(k, 0) for v in vs])
            b.append(1 if k == ONE else 0)
        if ONE not in keys: continue
        x = simplex_feasible(rows, b)
        if x is None: continue
        c = [x[j] - x[n + j] for j in range(n)]
        den = lcm(*[f.denominator for f in c]) if c else 1
        c = [sign * int(f * den) for f in c]
        H = combo(hyps, c)  # vec(H) = const >= 1 plus nonneg atoms, with sign
        d = vec(H)
        if d.get(ONE, 0) < 0: H = H.sym(); d = vec(H)
        rest = dict(d); rest[ONE] -= 1
        rest = {k: v for k, v in rest.items() if v}
        assert all(v >= 0 for v in rest.values())
        R_ = from_lin(rest)
        # H.l == add(add(1n, R_), H.r) formally
        e = Eq(Add(Add(Num(1), R_), H.r), H.l, rearr(Add(Add(Num(1), R_), H.r), H.l)).trans(H)
        return f"Empty.absurd({goal_type}, Li.no_cycle({R_.text()}, {H.r.text()}, {e.pf}))"
    raise ValueError("no refutation")

# ---- multiplication by the radix q, from the left ----
QN = "q"

class MulQ(E):
    """q * e, written Nat.mul(q, e)."""
    def __init__(s, e): s.e = A(e)
    def text(s): return f"Nat.mul({QN}, {s.e.text()})"
    def atoms(s, out): out.setdefault(s.text(), 0)
    def lin(s): return {s.text(): 1}

def is_plain(e):
    if isinstance(e, Add): return is_plain(e.a) and is_plain(e.b)
    return isinstance(e, (Atom, Num))

def spread(e):
    """For a plain sum e: (sum of q-products, proof {mul(q, e) == it})."""
    if isinstance(e, Atom):
        r = Atom(f"Nat.mul({QN}, {e.t})")
        return r, "{==}"
    if isinstance(e, Num):
        if e.k == 0: return Num(0), f"Li.mul_zero_r({QN})"
        rest, prest = spread(Num(e.k - 1))
        # mul(q, k) == add(q, mul(q, k-1)) == add(q, rest)
        step = Eq(Atom(f"Nat.mul({QN}, {e.k}n)"), Add(Atom(QN), Atom(f"Nat.mul({QN}, {e.k-1}n)")),
                  f"Li.mul_succ_r({QN}, {e.k-1}n)")
        tail = Eq(Atom(f"Nat.mul({QN}, {e.k-1}n)"), rest, prest)
        cong = Eq(Add(Atom(QN), Atom(f"Nat.mul({QN}, {e.k-1}n)")), Add(Atom(QN), rest),
                  f"Equal.cong(Nat, Nat, z => Nat.add({QN}, z), Nat.mul({QN}, {e.k-1}n), {rest.text()}, {prest})")
        return Add(Atom(QN), rest), step.trans(cong).pf
    ra, pa = spread(e.a); rb, pb = spread(e.b)
    first = Eq(Atom(f"Nat.mul({QN}, {e.text()})"), Add(Atom(f"Nat.mul({QN}, {e.a.text()})"), Atom(f"Nat.mul({QN}, {e.b.text()})")),
               f"Li.mul_add_r({QN}, {e.a.text()}, {e.b.text()})")
    second = Eq(Atom(f"Nat.mul({QN}, {e.a.text()})"), ra, pa).plus(Eq(Atom(f"Nat.mul({QN}, {e.b.text()})"), rb, pb))
    return Add(ra, rb), first.trans(second).pf

def norm(e):
    """(plain sum, proof {e == it}) for an expression with q-products."""
    e = A(e)
    if isinstance(e, (Atom, Num)): return e, "{==}"
    if isinstance(e, Add):
        ra, pa = norm(e.a); rb, pb = norm(e.b)
        if pa == "{==}" and pb == "{==}": return Add(ra, rb), "{==}"
        return Add(ra, rb), Eq(e.a, ra, pa).plus(Eq(e.b, rb, pb)).pf
    # MulQ
    ri, pi = norm(e.e)
    r, pr = spread(ri)
    if pi == "{==}": return r, pr
    c = Eq(e, MulQ(ri), f"Equal.cong(Nat, Nat, z => Nat.mul({QN}, z), {e.e.text()}, {ri.text()}, {pi})")
    return r, c.trans(Eq(MulQ(ri), r, pr)).pf

def normalize(eq):
    """The same equation with both sides as plain sums."""
    l, pl = norm(eq.l); r, pr = norm(eq.r)
    out = eq
    if pl != "{==}": out = Eq(eq.l, l, pl).sym().trans(out)
    if pr != "{==}": out = out.trans(Eq(eq.r, r, pr))
    return Eq(l, r, out.pf) if (pl != "{==}" or pr != "{==}") else Eq(l, r, eq.pf)

def timesq(eq):
    """{q * L == q * R} with both sides spread into q-products."""
    m = Eq(MulQ(eq.l), MulQ(eq.r), f"Equal.cong(Nat, Nat, z => Nat.mul({QN}, z), {eq.l.text()}, {eq.r.text()}, {eq.pf})")
    return normalize(m)

def derive_any(hyps, l, r):
    """{l == r} where either side may hold q-products."""
    l, r = A(l), A(r)
    nl, pl = norm(l); nr, pr = norm(r)
    core = derive(hyps, nl, nr)
    out = core
    if pl != "{==}": out = Eq(l, nl, pl).trans(out)
    if pr != "{==}": out = out.trans(Eq(r, nr, pr).sym())
    return Eq(l, r, out.pf)

def find_slack(hyps, small, big, depth=8):
    """A nonnegative integral N with {small + N == big} following linearly from hyps, or None."""
    small, big = A(small), A(big)
    vs = [vec(h) for h in hyps]
    t = dict(big.lin())
    for k, v in small.lin().items(): t[k] = t.get(k, 0) - v
    keys = sorted(set(t).union(*[set(v) for v in vs]))
    n = len(hyps); m = len(keys)
    base_rows, base_b = [], []
    for i, k in enumerate(keys):
        row = [-v.get(k, 0) for v in vs] + [v.get(k, 0) for v in vs] + [1 if j == i else 0 for j in range(m)]
        base_rows.append(row); base_b.append(t.get(k, 0))
        base_rows.append([-x for x in row]); base_b.append(-t.get(k, 0))
    def solve(extra):
        rows = base_rows + [r for r, _ in extra]
        b = base_b + [bb for _, bb in extra]
        x = simplex_feasible(rows, b)
        if x is None: return None
        N = {k: x[2 * n + i] for i, k in enumerate(keys)}
        frac = [(i, k) for i, k in enumerate(keys) if N[k].denominator != 1]
        if not frac:
            Ne = from_lin({k: int(v) for k, v in N.items() if v})
            try:
                derive(hyps, Add(small, Ne), big)
                return Ne
            except ValueError:
                return None
        if len(extra) >= depth: return None
        i, k = frac[0]
        col = 2 * n + i
        lo = int(N[k])  # floor for nonnegative values
        unit = [0] * (2 * n + m); unit[col] = 1
        for branch in ([([-x for x in unit], -lo)], [(unit, lo + 1)]):
            r = solve(extra + branch)
            if r is not None: return r
        return None
    return solve([])
