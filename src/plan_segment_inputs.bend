import Base
import ./plan_segments.bend as Sg
import ./plan_types.bend as P
import ./ff_shape.bend as G
import ./ff_catalog.bend as FC
import ./head_types.bend as HT
import ./head_catalog.bend as HC
import ./segment_tables.bend as T
import ./segment_geometry.bend as SG
import ./smallness_geometry.bend as SM

# Each segment's planner inputs (src/plan_segments.bend), derived as cp_verify sizes them
# (verifier/src/vf_layers_plan.inc, vf_attention_check.h, vf_output_head_plan.inc) from what the
# verifier already reads: the statement lines of policy.txt (`St`), the frame's block_log, and the
# configuration-bound catalogs that the request stage checks with (ff, head, segment and
# smallness geometry). Segments run G_0, A_0, G_1, A_1, ..., H.

# The statement numbers that the attention's and the head's sizes read.
type St is Data:
  St{lt: Nat, lB: Nat, gk: Nat, heads: Nat, dh: Nat, la: Nat, lmh: Nat, lmo: Nat, lmq: Nat, NAs: Nat, NHf: Nat}

def bits.go(k: Nat, +x: Nat, +n: Nat) -> Nat:
  match k:
    case 0n: n
    case 1n+j: Bool.pick(Nat, Nat.is_eq(x, 0n), n, bits.go(j, Nat.div(x, 2n), 1n+n))

# ceil(log2 x), 0 for x <= 1: the bit length of x - 1.
def clog2(+x: Nat) -> Nat:
  bits.go(64n, Nat.sub(x, 1n), 0n)

def pow2(+n: Nat) -> Nat:
  Nat.pow(2n, n)

def u(+x: Nat) -> U32:
  U32.from_nat(x)

# The approximate range check's step: 2^ceil(log2 tau). shortcut: tau = 128 as src/smallness.bend
# assumes; read the statement's `tau` once the verifier admits another.
def step() -> Nat:
  128n

# --- the look-ups: each segment has its look-up, then its range check's digits (segment_geometry)

def forest(f: T.Forest) -> Sg.Forest:
  T.Forest{+key, +table, +tree, +call, +calls} = f
  Sg.Forest{u(Nat.add(key, tree)), u(Nat.add(table, call)), Nat.is_lt(1n, List.length(&2, T.Call, calls))}

def forests(xs: SG.Actions, +acc: List<&2, Sg.Forest>) -> List<&2, Sg.Forest>:
  match xs:
    case []: List.reverse(&2, Sg.Forest, acc)
    case x <> rest:
      match x:
        case SG.Forest{_, _, _, _, f}: forests(rest, forest(f) <> acc)
        case SG.TermsCoin{_}: forests(rest, acc)

# --- the range check (HTailF2): its matrices' columns, and its equations Σ 2^ceil(log2 ((m + 2) / 3))

def columns(ms: List<&2, SM.Matrix>, +n: Nat) -> Nat:
  match ms:
    case []: n
    case m <> rest:
      SM.Matrix{_, _, _, +c} = m
      columns(rest, Nat.add(n, c))

def equations(ms: List<&2, SM.Matrix>, +n: Nat) -> Nat:
  match ms:
    case []: n
    case m <> rest:
      SM.Matrix{_, _, +r, _} = m
      equations(rest, Nat.add(n, pow2(clog2(Nat.div(Nat.add(r, 2n), 3n)))))

def rows_of(m: SM.Matrix) -> Nat:
  SM.Matrix{_, _, r, _} = m
  r

def rows_at(ms: List<&2, SM.Matrix>, +i: Nat) -> Nat:
  Maybe.default(&2, Nat, Maybe.map(&2, SM.Matrix, Nat, rows_of, List.get(&2, SM.Matrix, ms, i)), 0n)

def tail(+g: SM.Segment, +digits: Sg.Forest) -> Sg.Tail:
  SM.Segment{_, _, _, +ms} = g
  Sg.Tail{u(columns(ms, 0n)), digits}

# What the last round batches: the claims (the geometry's `linear`) and the range check's
# equations, theta's powers for the matrices and `step` for each read (equationsF).
def batched(+g: SM.Segment, +reads: Nat) -> U32:
  SM.Segment{+linear, _, _, +ms} = g
  u(Nat.add(linear, Nat.mul(step(), Nat.add(equations(ms, 0n), reads))))

# --- G_g (vf_layers_plan.inc)

# nX4: each table read except the bits' ("b"), a read per part and block of its matrix's rows,
# then the bits' 3.
def layer_reads(ts: List<&2, G.NamedTable>, +ms: List<&2, SM.Matrix>, +n: Nat) -> Nat:
  match ts:
    case []: Nat.add(n, 3n)
    case t <> rest:
      G.NamedTable{+mat, _, +tb} = t
      G.Table{+mi, +len, _, +parts} = tb
      +more = Nat.mul(List.length(&2, Nat, parts), Nat.div(rows_at(ms, mi), Nat.max(len, 1n)))
      layer_reads(rest, ms, Bool.pick(Nat, String.eq(mat, "b"), n, Nat.add(n, more)))

def fu(+s: G.Shape, name: String) -> U32:
  u(G.field(s, name))

def layer(+s: G.Shape, +first: Bool, +lkW: U32, +look: Sg.Forest, +digits: Sg.Forest, +g: SM.Segment) -> Sg.Layer:
  G.Shape{_, _, _, +ts, _} = s
  SM.Segment{_, _, _, +ms} = g
  +LamM = G.field(s, "LamM")
  +shown = Nat.add(Nat.mul(G.field(s, "NN"), G.field(s, "Lam")), Nat.mul(LamM, Nat.add(1n, G.field(s, "NE"))))
  +claims = Nat.sub(G.field(s, "NCL"), Bool.pick(Nat, first, 1n, 0n))
  Sg.Layer{look, fu(s, "lt"), fu(s, "ls"), fu(s, "lNI"), fu(s, "lPd"), fu(s, "ll"), fu(s, "lPf"), fu(s, "lfe"), fu(s, "lamS"), lkW,
    fu(s, "NI"), fu(s, "NS"), fu(s, "NPr"), fu(s, "NO"), Nat.is_lt(0n, shown), u(shown), u(Nat.add(1n, LamM)), u(claims),
    first, Nat.is_lt(0n, LamM), tail(g, digits), batched(g, layer_reads(ts, ms, 0n))}

# --- A_g (vf_attention_check.h; its sizes from vf_attention_shape.h and cp_verify's runStage)

def attention(+x: St, +Lam: Nat, +look: Sg.Forest, +digits: Sg.Forest, +g: SM.Segment) -> Sg.Attention:
  St{+lt, +lB, +G0, +H0, +dh, +la, +lmh, +lmo, +lmq, +NAs, _} = x
  +tokens = pow2(lt)
  +lgk = clog2(G0)
  +ldh = clog2(dh)
  +lnT = Nat.sub(lt, lB)
  +pairs = Nat.mul(Lam, Nat.div(H0, Nat.max(G0, 1n)))
  # wcH = 2^lmh / T, wcO = 2^lmo / T, wcQ = 2^lmq / T; the reads: 3 NAs + (nKFp + 6) segH + segO
  # + (2 nKFp + 5) segQ + 3, with nKFp = 2 (FM and FD).
  +segH = Nat.div(pow2(lmh), tokens)
  +segO = Nat.div(Nat.mul(Nat.div(pow2(lmo), tokens), tokens), pow2(la))
  +segQ = Nat.div(Nat.mul(Nat.div(pow2(lmq), tokens), tokens), pow2(la))
  +reads = Nat.add(Nat.add(Nat.mul(3n, NAs), Nat.mul(8n, segH)), Nat.add(segO, Nat.add(Nat.mul(9n, segQ), 3n)))
  +score : List<&2, Sg.Score> = [Sg.Score{u(Nat.sub(Nat.add(lgk, Nat.add(Nat.mul(2n, lnT), ldh)), 1n)), u(pairs)}, Sg.Score{u(Nat.add(lgk, Nat.add(lnT, ldh))), u(pairs)}]
  Sg.Attention{look, u(lt), u(lgk), u(pairs), u(Lam), 2, u(Nat.add(lgk, lt)), u(Nat.sub(Nat.add(lgk, Nat.add(Nat.mul(2n, lnT), lB)), 1n)),
    u(Nat.add(lgk, Nat.add(lnT, lB))), u(Nat.add(lt, Nat.add(lgk, ldh))), u(Nat.add(lt, Nat.add(lgk, 4n))), batched(g, reads), score, tail(g, digits)}

# --- H (vf_output_head_plan.inc)

# readsH = 2 NHf (m >> la) + 2 (mD >> lt) + 6 (mR >> lt) + 3 + 2 (mxb >> la), with the range
# check's matrices in order: NHf of hf, then mD, mR, ..., and xb last.
def head(+x: St, +s: HT.Shape, +lkW: U32, +ff: G.Shape, +look: Sg.Forest, +digits: Sg.Forest, +g: SM.Segment) -> Sg.Head:
  St{_, _, _, _, _, +la, _, _, _, _, +NHf} = x
  SM.Segment{_, _, _, +ms} = g
  +lt = HC.lt(s)
  +last = Nat.sub(List.length(&2, SM.Matrix, ms), 1n)
  +reads = Nat.add(Nat.add(Nat.mul(Nat.mul(2n, NHf), Nat.div(rows_at(ms, 0n), pow2(la))), Nat.mul(2n, Nat.div(rows_at(ms, NHf), pow2(lt)))),
    Nat.add(Nat.mul(6n, Nat.div(rows_at(ms, Nat.add(NHf, 1n)), pow2(lt))), Nat.add(3n, Nat.mul(2n, Nat.div(rows_at(ms, last), pow2(la))))))
  Sg.Head{look, u(lt), u(HC.log_channels(s)), lkW, u(G.field(ff, "NS")), u(G.field(ff, "NPr")), u(G.field(ff, "NO")), batched(g, reads), tail(g, digits)}

# --- all segments, in the links' order

def segs.go(gs: List<&2, SM.Segment>, +fs: List<&2, Sg.Forest>, +x: St, +first: G.Shape, +later: G.Shape, +hs: HT.Shape, +lkW: U32, +l: Nat, +acc: List<&2, Sg.Seg>) -> List<&2, Sg.Seg>:
  match gs:
    case []: List.reverse(&2, Sg.Seg, acc)
    case +g <> +rest:
      +look = Maybe.default(&2, Sg.Forest, List.get(&2, Sg.Forest, fs, Nat.mul(2n, l)), Sg.Forest{0, 0, False{}})
      +digits = Maybe.default(&2, Sg.Forest, List.get(&2, Sg.Forest, fs, Nat.add(Nat.mul(2n, l), 1n)), Sg.Forest{0, 0, False{}})
      +is_head = List.is_empty(&2, SM.Segment, rest)
      +is_layer = Nat.is_eq(Nat.mod(l, 2n), 0n)
      +s = Bool.pick(Sg.Seg, is_head, Sg.SegHead{head(x, hs, lkW, first, look, digits, g)},
        Bool.pick(Sg.Seg, is_layer, Sg.SegLayer{layer(Bool.pick(G.Shape, Nat.is_eq(l, 0n), first, later), Nat.is_eq(l, 0n), lkW, look, digits, g)},
          Sg.SegAttention{attention(x, G.field(first, "Lam"), look, digits, g)}))
      segs.go(rest, fs, x, first, later, hs, lkW, 1n+l, s <> acc)

# The segments of a bundled configuration: its profile, its statement numbers and block_log.
def segs(+p: P.Profile, +x: St, +lkW: U32) -> List<&2, Sg.Seg>:
  match p:
    case P.SmallExact{}: segs.go(SM.small(), forests(SG.select(P.SmallExact{}), []), x, FC.small_first(), FC.small_later(), HC.select(P.SmallExact{}), lkW, 0n, [])
    case P.SmallClipped{}: segs.go(SM.small(), forests(SG.select(P.SmallClipped{}), []), x, FC.small_first(), FC.small_later(), HC.select(P.SmallClipped{}), lkW, 0n, [])
    case P.FullExact{}: segs.go(SM.full(), forests(SG.select(P.FullExact{}), []), x, FC.full_first(), FC.full_later(), HC.select(P.FullExact{}), lkW, 0n, [])
    case P.FullClipped{}: segs.go(SM.full(), forests(SG.select(P.FullClipped{}), []), x, FC.full_first(), FC.full_later(), HC.select(P.FullClipped{}), lkW, 0n, [])
