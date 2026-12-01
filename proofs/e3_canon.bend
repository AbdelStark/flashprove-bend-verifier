# Canonical output for e3_spec: every coefficient of the cubic extension product lies below p.
import Base
import ../LAWS.bend as Laws
import ../src/goldilocks.bend as Gl
import ../src/extension.bend as Ex
import ./wide.bend as Wd
import ./sum3.bend as S3

def pack_canon(k: Nat, +q: Nat, c0: Gl.Gl, c1: Gl.Gl, c2: Gl.Gl,
    h0: {Nat.is_le(Nat.add(Laws.value(q, c0), q), Nat.mul(q, q)) == True{} : Bool},
    h1: {Nat.is_le(Nat.add(Laws.value(q, c1), q), Nat.mul(q, q)) == True{} : Bool},
    h2: {Nat.is_le(Nat.add(Laws.value(q, c2), q), Nat.mul(q, q)) == True{} : Bool}) ->
    {Nat.is_le(Nat.add(Laws.coef(q, k, Ex.pack(c0, c1, c2)), q), Nat.mul(q, q)) == True{} : Bool}:
  match k c0 c1 c2:
    case 0n Gl.Gl{a, b} Gl.Gl{c, d} Gl.Gl{e, f}:
      h0
    case 1n Gl.Gl{a, b} Gl.Gl{c, d} Gl.Gl{e, f}:
      h1
    case 2n+j Gl.Gl{a, b} Gl.Gl{c, d} Gl.Gl{e, f}:
      h2

def sum3w_canon(+q: Nat, +e32: {Laws.pow2(32n) == q : Nat}, +r32: Nat, +hq: {Nat.add(4n, r32) == q : Nat},
    p: Gl.W, u: Gl.W, r: Gl.W) ->
    {Nat.is_le(Nat.add(Laws.value(q, Laws.sum3w(q, p, u, r)), q), Nat.mul(q, q)) == True{} : Bool}:
  match p u r:
    case Gl.W{p3, p2, p1, p0} Gl.W{u3, u2, u1, u0} Gl.W{r3, r2, r1, r0}:
      S3.sum3_canonical(q, e32, r32, hq, p3, p2, p1, p0, u3, u2, u1, u0, r3, r2, r1, r0)

def scale_canon(+k: Nat, +h: Nat, +r16: Nat, +hh: {Nat.add(4n, r16) == h : Nat}, +e16: {Laws.pow2(16n) == h : Nat},
    +q: Nat, +r32: Nat, +hq: {Nat.add(4n, r32) == q : Nat}, +e32: {Laws.pow2(32n) == q : Nat}, +eq: {Nat.mul(h, h) == q : Nat},
    +x0h: U32, +x0l: U32, +x1h: U32, +x1l: U32, +x2h: U32, +x2l: U32, +sh: U32, +sl: U32) ->
    {Nat.is_le(Nat.add(Laws.coef(q, k, Laws.scale_spec(h, q, x0h, x0l, x1h, x1l, x2h, x2l, sh, sl)), q), Nat.mul(q, q)) == True{} : Bool}:
  pack_canon(k, q, Laws.mul_spec(h, q, x0h, x0l, sh, sl), Laws.mul_spec(h, q, x1h, x1l, sh, sl), Laws.mul_spec(h, q, x2h, x2l, sh, sl),
    Wd.mul_canonical(x0h, x0l, sh, sl, h, r16, hh, e16, q, r32, hq, e32, eq),
    Wd.mul_canonical(x1h, x1l, sh, sl, h, r16, hh, e16, q, r32, hq, e32, eq),
    Wd.mul_canonical(x2h, x2l, sh, sl, h, r16, hh, e16, q, r32, hq, e32, eq))

def go_canon(+k: Nat, +h: Nat, +q: Nat, +r32: Nat, +hq: {Nat.add(4n, r32) == q : Nat}, +e32: {Laws.pow2(32n) == q : Nat},
    d1: Gl.Gl, d2: Gl.Gl,
    +a0h: U32, +a0l: U32, +a1h: U32, +a1l: U32, +a2h: U32, +a2l: U32,
    +b0h: U32, +b0l: U32, +b1h: U32, +b1l: U32, +b2h: U32, +b2l: U32) ->
    {Nat.is_le(Nat.add(Laws.coef(q, k, Laws.go_spec(h, q, d1, d2, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)), q), Nat.mul(q, q)) == True{} : Bool}:
  match d1 d2:
    case Gl.Gl{+d1h, +d1l} Gl.Gl{+d2h, +d2l}:
      pack_canon(k, q,
        Laws.sum3w(q, Laws.wide_spec(h, q, a0h, a0l, b0h, b0l), Laws.wide_spec(h, q, a1h, a1l, d2h, d2l), Laws.wide_spec(h, q, a2h, a2l, d1h, d1l)),
        Laws.sum3w(q, Laws.wide_spec(h, q, a0h, a0l, b1h, b1l), Laws.wide_spec(h, q, a1h, a1l, b0h, b0l), Laws.wide_spec(h, q, a2h, a2l, d2h, d2l)),
        Laws.sum3w(q, Laws.wide_spec(h, q, a0h, a0l, b2h, b2l), Laws.wide_spec(h, q, a1h, a1l, b1h, b1l), Laws.wide_spec(h, q, a2h, a2l, b0h, b0l)),
        sum3w_canon(q, e32, r32, hq, Laws.wide_spec(h, q, a0h, a0l, b0h, b0l), Laws.wide_spec(h, q, a1h, a1l, d2h, d2l), Laws.wide_spec(h, q, a2h, a2l, d1h, d1l)),
        sum3w_canon(q, e32, r32, hq, Laws.wide_spec(h, q, a0h, a0l, b1h, b1l), Laws.wide_spec(h, q, a1h, a1l, b0h, b0l), Laws.wide_spec(h, q, a2h, a2l, d2h, d2l)),
        sum3w_canon(q, e32, r32, hq, Laws.wide_spec(h, q, a0h, a0l, b2h, b2l), Laws.wide_spec(h, q, a1h, a1l, b1h, b1l), Laws.wide_spec(h, q, a2h, a2l, b0h, b0l)))

def pick_canon(+k: Nat, pb: Bool, pa: Bool,
    +a0h: U32, +a0l: U32, +a1h: U32, +a1l: U32, +a2h: U32, +a2l: U32,
    +b0h: U32, +b0l: U32, +b1h: U32, +b1l: U32, +b2h: U32, +b2l: U32,
    +h: Nat, +r16: Nat, +hh: {Nat.add(4n, r16) == h : Nat}, +e16: {Laws.pow2(16n) == h : Nat},
    +q: Nat, +r32: Nat, +hq: {Nat.add(4n, r32) == q : Nat}, +e32: {Laws.pow2(32n) == q : Nat}, +eq: {Nat.mul(h, h) == q : Nat}) ->
    {Nat.is_le(Nat.add(Laws.coef(q, k, Laws.pick_spec(h, q, pb, pa, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)), q), Nat.mul(q, q)) == True{} : Bool}:
  match pb pa:
    case True{} _:
      scale_canon(k, h, r16, hh, e16, q, r32, hq, e32, eq, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l)
    case False{} True{}:
      scale_canon(k, h, r16, hh, e16, q, r32, hq, e32, eq, b0h, b0l, b1h, b1l, b2h, b2l, a0h, a0l)
    case False{} False{}:
      go_canon(k, h, q, r32, hq, e32, Gl.Gl.double(b1h, b1l), Gl.Gl.double(b2h, b2l), a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)

def e3_canonical(+k: Nat,
    +a0h: U32, +a0l: U32, +a1h: U32, +a1l: U32, +a2h: U32, +a2l: U32,
    +b0h: U32, +b0l: U32, +b1h: U32, +b1l: U32, +b2h: U32, +b2l: U32,
    +h: Nat, +r16: Nat, +hh: {Nat.add(4n, r16) == h : Nat}, +e16: {Laws.pow2(16n) == h : Nat},
    +q: Nat, +r32: Nat, +hq: {Nat.add(4n, r32) == q : Nat}, +e32: {Laws.pow2(32n) == q : Nat}, +eq: {Nat.mul(h, h) == q : Nat}) ->
    {Nat.is_le(Nat.add(Laws.coef(q, k, Laws.e3_spec(h, q, a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l)), q), Nat.mul(q, q)) == True{} : Bool}:
  pick_canon(k, U32.is_zero(U32.or(U32.or(b1h, b1l), U32.or(b2h, b2l))), U32.is_zero(U32.or(U32.or(a1h, a1l), U32.or(a2h, a2l))),
    a0h, a0l, a1h, a1l, a2h, a2l, b0h, b0l, b1h, b1l, b2h, b2l, h, r16, hh, e16, q, r32, hq, e32, eq)
