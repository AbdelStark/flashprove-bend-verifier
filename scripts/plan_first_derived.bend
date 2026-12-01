import Base
import ../src/plan_plans.bend as P
import ../src/plan_codes.bend as C
import ../src/plan_frames.bend as F
import ../src/plan_shapes.bend as S
import ../src/plan_chains.bend as K
import ../src/plan_segments.bend as X
import ../src/plan_first.bend as Fi
import ../scripts/plan_first.bend as PF
import ../src/policy_frame.bend as Fr
import ../src/layout.bend as L
import ../src/weight_types.bend as G
import ../src/weight_catalog.bend as W
import ../src/hash_bytes.bend as H
import ../tests/plan_frames_random.bend as R
import ../tests/plan_shapes_random.bend as Q
import ../src/plan_segment_inputs.bend as D
import ../src/policy.bend as Pol
import ../src/plan_types.bend as PT

# Derives a proof file's first chain of two bundled configurations, sub-proofs included, from their
# public files: the frame lines, layout.txt, the statement lines of policy.txt and the catalogs that
# the request stage checks with. Prints each segment's rounds after each commit point and the whole
# chain as "<fixture> segment <link> <moment> <plan bytes>" and "<fixture> first <plan bytes>";
# `make plan-first-derived` compares them with cp_verify's own.

def setting(z: S.Sized) -> C.Setting:
  S.Sized{+d, _, _, _, _, _, _, _} = z
  F.Derived{+s, _, _, _, _} = d
  s

def moments(k: Nat, +x: X.Seg, +s: C.Setting, +fixture: String, +l: U32, +m: U32) -> IO(Unit):
  match k:
    case 0n: IO.pure(Unit, Unit{})
    case 1n+j:
      do IO<Unit>:
        +p : P.Planned = P.Draft.finish(X.seg_rounds(x, K.new_chain(s, C.ScopeRequest{}), m))
        IO.print(fixture ++ " segment " ++ U32.show(l) ++ " " ++ U32.show(m) ++ " " ++ K.hex(K.plan_bytes(p)))
        moments(j, x, s, fixture, l, U32.add(m, 1))

def segs(xs: List<&2, X.Seg>, +s: C.Setting, +fixture: String, +l: U32) -> IO(Unit):
  match xs:
    case []: IO.pure(Unit, Unit{})
    case +x <> rest:
      do IO<Unit>:
        moments(3n, x, s, fixture, l, 0)
        segs(rest, s, fixture, U32.add(l, 1))

# The whole first chain with these segments' rounds, as scripts/plan_first.bend derives its frame.
def first(+f: Fr.Frame, +gs: List<&2, L.Group>, +y: G.Layout, z: S.Sized, +xs: List<&2, X.Seg>) -> H.Bytes:
  S.Sized{+d, +batch, +bm, _, _, _, _, +why} = z
  F.Derived{+s, _, +last, +T, _} = d
  +rows = S.layout_rows(y)
  +pc0 = K.staged_codes(K.iopp_stages(F.sz_stages(last), K.Codes{[], []}))
  +pb = K.lin_shape(s, f, T, False{}, rows, bm, batch, pc0)
  +ls = S.req_links(gs)
  +pending = S.nat(Nat.div(Nat.add(List.length(&2, List<&2, S.Msg>, ls), 1n), 2n))
  Bool.pick(H.Bytes, String.is_empty(why), K.plan_bytes(Fi.first_chain(s, f, K.lb_codes(pb), K.lb_S(pb), batch, d, ls, pending, Fi.SubSegs{xs})), [])

def n(+lines: Pol.Lines, name: String) -> IO(Nat):
  do IO<Nat>:
    v : U32 <- Pol.field(lines, name)
    return U32.to_nat(v)

def statement(+lines: Pol.Lines) -> IO(D.St):
  do IO<D.St>:
    lt : Nat <- n(lines, "lt")
    lB : Nat <- n(lines, "lB")
    g : Nat <- n(lines, "G")
    h : Nat <- n(lines, "H")
    dh : Nat <- n(lines, "dh")
    la : Nat <- n(lines, "la")
    lmh : Nat <- n(lines, "lmh")
    lmo : Nat <- n(lines, "lmo")
    lmq : Nat <- n(lines, "lmq")
    nas : Nat <- n(lines, "NAs")
    nhf : Nat <- n(lines, "NHf")
    return D.St{lt, lB, g, h, dh, la, lmh, lmo, lmq, nas, nhf}

# The table line's block_log, its last word (cp_verify: PS.frame.block_log).
def block_log(f: Fr.Frame) -> U32:
  Fr.Frame{_, _, _, _, _, _, _, _, _, _, _, w} = f
  w

def config(+fixture: String, +p: PT.Profile, +lines: List<&2, String>, +gs: List<&2, L.Group>, +y: G.Layout) -> IO(Unit):
  do IO<Unit>:
    +f : Fr.Frame <- Fr.parse(lines)
    +doc : Pol.Lines <- Pol.document(".upstream/FlashProve/examples/" ++ fixture ++ "/config/policy.txt")
    +st : D.St <- statement(doc)
    +xs : List<&2, X.Seg> = D.segs(p, st, block_log(f))
    +z : S.Sized = S.sized(f, gs, y)
    segs(xs, setting(z), fixture, 0)
    +b : H.Bytes = first(f, gs, y, z, xs)
    PF.print_chunks(Nat.add(Nat.div(H.length(b), 4096n), 1n), fixture ++ " first ", b)

def main() -> IO(Unit):
  do IO<Unit>:
    config("accepted-proof", PT.SmallExact{}, R.small(), Q.small_groups(), W.small())
    config("full-size", PT.FullExact{}, R.record(), Q.full_groups(), W.full())
