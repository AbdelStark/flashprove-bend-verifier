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
import ../src/commitment.bend as Cm
import ../src/header.bend as Hd
import ../src/pow2.bend as P2
import ../src/policy_config.bend as PCf
import ../src/plan_types.bend as PT
import ../src/plan_blocks.bend as B
import ../src/plan_account.bend as A
import ../scripts/plan_chains.bend as PC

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

# --- the first chain's parameter bytes (blocks/frame/check.h, bind_request_parameters)

def lines_of(l: L.Lines) -> List<&2, L.Group>:
  L.Lines{gs, _} = l
  gs

def blocks_of(l: L.Lines) -> List<&2, L.Block>:
  L.Lines{_, bs} = l
  bs

def enc_layout(e: L.Encoded) -> H.Bytes:
  L.Encoded{x, _} = e
  x

def enc_shape(e: L.Encoded) -> H.Bytes:
  L.Encoded{_, x} = e
  x

def model_links(m: L.Model) -> U32:
  L.Model{x, _, _, _} = m
  x

def u64s(xs: List<&2, U32>) -> H.Bytes:
  match xs:
    case []: []
    case x <> rest: H.cat([K.u32b(x), u64s(rest)])

# G_g: 1 + g; A_g: 2 + NGr + g; H: 1 + NGr (vf_segments.inc, buildLinksH).
def identifiers(k: Nat, +ngr: U32, +g: U32, +acc: List<&2, U32>) -> List<&2, U32>:
  match k:
    case 0n: List.reverse(&2, U32, U32.add(1, ngr) <> acc)
    case 1n+j: identifiers(j, ngr, U32.add(g, 1), U32.add(U32.add(2, U32.add(ngr, g)), 0) <> (U32.add(1, g) <> acc))

def drop1(xs: List<&2, K.IoppStage>) -> List<&2, K.IoppStage>:
  match xs:
    case []: []
    case _ <> rest: rest

# The ReqShape's bytes: the segments' group's codes (the proof's first), the links (layout.bend
# writes them as it checks a plan), the index masks sent at the start (leaf class 1), the answers,
# the last test's stages but its first, and IoppChoice::masks_ride.
def shape_item(+links: U32, +ss: H.Bytes, +S: K.LinShape, +answers: U32, +last: List<&2, K.IoppStage>) -> H.Bytes:
  H.cat([K.u32b(0), K.u32b(0), H.word(links), ss, K.vec_bytes(1n, H.cat([K.shape_bytes(K.ls_input(S)), K.u32b(1)])), K.u32b(answers),
    K.stages_bytes(drop1(last)), K.boolb(True{})])

def first_bytes(+p: P.Planned, +config: H.Bytes, +pc: K.Codes, +S: K.LinShape, +answers: U32, +last: List<&2, K.IoppStage>,
    +e: L.Encoded, +links: U32, +slots: U32, +salt: U32) -> H.Bytes:
  +ngr = U32.div(U32.sub(links, 1), 2)
  +ids = identifiers(U32.to_nat(ngr), ngr, 0, [])
  H.cat([K.shared_bytes(p, config, pc, S), K.item("request's shape", shape_item(links, enc_shape(e), S, answers, last)),
    K.item("layout", H.cat([H.word(links), enc_layout(e)])), K.item("links' identifiers", H.cat([K.u32b(links), u64s(ids)])),
    K.item("pending rows", K.u32b(U32.add(ngr, 1))), K.item("binding tree", H.cat([K.u32b(C.ceil_log2(S.big(slots))), K.u32b(salt)]))])

# Pol.ascii, tail-recursive: layout.txt has up to 225 KB.
def ascii.go(rev: List<&2, U32>, +acc: String) -> String:
  match rev:
    case []: acc
    case x <> rest: ascii.go(rest, SCon{Char.from_u32(x), acc})

def ascii(+bytes: List<&2, U32>) -> String:
  ascii.go(List.reverse(&2, U32, bytes), "")

# String.lines(ascii(bytes)), tail-recursive: Base's String.lines overflows the JS lane's stack on
# full-size's layout.txt. Walks the bytes from the end; an empty line is kept (parse_lines skips it).
def text_lines.go(rev: List<&2, U32>, +line: String, +acc: List<&2, String>) -> List<&2, String>:
  match rev:
    case []: line <> acc
    case +x <> rest:
      +nl = U32.is_eq(x, 10)
      text_lines.go(rest, Bool.pick(String, nl, "", SCon{Char.from_u32(x), line}), Bool.pick(List<&2, String>, nl, line <> acc, acc))

def text_lines(+bytes: List<&2, U32>) -> List<&2, String>:
  text_lines.go(List.reverse(&2, U32, bytes), "", [])

type Two is Data:
  Two{plan: H.Bytes, params: H.Bytes, accounting: H.Bytes}

def frame_slots(f: Fr.Frame) -> U32:
  Fr.Frame{_, x, _, _, _, _, _, _, _, _, _, _} = f
  x

# The whole first chain with these segments' rounds, as scripts/plan_first.bend derives its frame,
# and its parameter bytes.
def first(+f: Fr.Frame, +gs: List<&2, L.Group>, +y: G.Layout, z: S.Sized, +xs: List<&2, X.Seg>, +config: H.Bytes, +e: L.Encoded, +links: U32) -> Two:
  S.Sized{+d, +batch, +bm, _, _, _, _, +why} = z
  F.Derived{+s, _, +last, +T, _} = d
  +slots = frame_slots(f)
  +rows = S.layout_rows(y)
  +st = K.iopp_stages(F.sz_stages(last), K.Codes{[], []})
  +pc0 = K.staged_codes(st)
  +pb = K.lin_shape(s, f, T, False{}, rows, bm, batch, pc0)
  +ls = S.req_links(gs)
  +pending = S.nat(Nat.div(Nat.add(List.length(&2, List<&2, S.Msg>, ls), 1n), 2n))
  +p = Fi.first_chain(s, f, K.lb_codes(pb), K.lb_S(pb), batch, d, ls, pending, Fi.SubSegs{xs})
  +ok = String.is_empty(why)
  Two{Bool.pick(H.Bytes, ok, K.plan_bytes(p), []),
   Bool.pick(H.Bytes, ok, first_bytes(p, config, K.lb_codes(pb), K.lb_S(pb), C.Setting.samples(s), K.staged_st(st), e, links, slots, B.set_salt_bytes(s)), []),
   Bool.pick(H.Bytes, ok, K.text(PC.acc_line("request", A.account(K.merged(s, "proof", 3, [p, K.shared_chain(s, f, T, K.lb_codes(pb), K.lb_S(pb), batch, False{}),
     K.second_chain(s, K.lb_codes(pb), K.lb_S(pb), batch, False{})], True{}, C.ceil_log2(S.big(slots))), None{}))), [])}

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

def groups_of(f: Fr.Frame) -> List<&2, Fr.Words>:
  Fr.Frame{_, _, _, _, gs, _, _, _, _, _, _, _} = f
  gs

def model(+lines: Pol.Lines) -> IO(L.Model):
  do IO<L.Model>:
    l : U32 <- Pol.field(lines, "L")
    ll : U32 <- Pol.field(lines, "ll")
    af : U32 <- Pol.field(lines, "NAf")
    ad : U32 <- Pol.field(lines, "NAd")
    sa : U32 <- Pol.field(lines, "NAs")
    hf : U32 <- Pol.field(lines, "NHf")
    return L.Model{U32.add(1, U32.mul(2, U32.shrn(l, U32.to_nat(ll)))), U32.add(2, U32.add(af, ad)), U32.add(sa, 3), U32.add(hf, 3)}

def chunks(+label: String, +b: H.Bytes) -> IO(Unit):
  PF.print_chunks(Nat.add(Nat.div(H.length(b), 4096n), 1n), label, b)

def pfst(x: Two) -> H.Bytes:
  Two{a, _, _} = x
  a

def psnd(x: Two) -> H.Bytes:
  Two{_, b, _} = x
  b

def pacc(x: Two) -> H.Bytes:
  Two{_, _, c} = x
  c

def when_segments(go: Bool, +xs: List<&2, X.Seg>, +s: C.Setting, +fixture: String) -> IO(Unit):
  match go:
    case True{}: segs(xs, s, fixture, 0)
    case False{}: IO.pure(Unit, Unit{})

def config(+fixture: String, +p: PT.Profile, +lines: List<&2, String>, +gs: List<&2, L.Group>, +y: G.Layout, +segments: Bool) -> IO(Unit):
  do IO<Unit>:
    +f : Fr.Frame <- Fr.parse(lines)
    +dir : String = ".upstream/FlashProve/examples/" ++ fixture ++ "/config"
    +doc : Pol.Lines <- Pol.document(dir ++ "/policy.txt")
    +st : D.St <- statement(doc)
    +xs : List<&2, X.Seg> = D.segs(p, st, block_log(f))
    +z : S.Sized = S.sized(f, gs, y)
    +m : L.Model <- model(doc)
    width : Nat <- PCf.width(groups_of(f))
    +raw : H.Bytes <- Hd.bytes(dir ++ "/layout.txt", 4194304)
    +ln : L.Lines <- L.parse_lines(text_lines(raw), L.Lines{[], []}, m)
    +e : L.Encoded <- L.segments(U32.to_nat(model_links(m)), 1, lines_of(ln), blocks_of(ln), width, m)
    c : H.Bytes <- Cm.configuration(dir)
    +out : Two = first(f, gs, y, z, xs, c, e, model_links(m))
    when_segments(segments, xs, setting(z), fixture)
    chunks(fixture ++ " first ", pfst(out))
    chunks(fixture ++ " proof.first ", psnd(out))
    chunks(fixture ++ " accounting ", pacc(out))

def main() -> IO(Unit):
  do IO<Unit>:
    config("accepted-proof", PT.SmallExact{}, R.small(), Q.small_groups(), W.small(), True{})
    config("accepted-proof-clipped-gap", PT.SmallClipped{}, R.small(), Q.small_groups(), W.small(), False{})
    config("full-size", PT.FullExact{}, R.record(), Q.full_groups(), W.full(), True{})
    config("full-size-clipped-gap", PT.FullClipped{}, R.record(), Q.full_groups(), W.full(), False{})
