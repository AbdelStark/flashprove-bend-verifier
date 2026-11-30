import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C
import ../src/plan_plans.bend as P
import ../src/plan_blocks.bend as B
import ../src/plan_frames.bend as F
import ../src/plan_shapes.bend as S
import ../src/plan_chains.bend as K
import ../src/policy_frame.bend as Fr
import ../src/layout.bend as L
import ../src/weight_types.bend as G
import ../src/weight_catalog.bend as W
import ../src/hash_bytes.bend as H
import ../src/commitment.bend as Cm
import ../tests/plan_frames_random.bend as R
import ../tests/plan_shapes_random.bend as Q
import ../src/plan_account.bend as A
import ../src/accounting_catalog.bend as Ac
import ../src/plan_types.bend as Pt

# Derives the LIN chains' parameter bytes of the bundled configurations from their public files;
# scripts/plan-chains-check.py compares them with the bundled files byte for byte.

def wf_stages(x: S.WfSized) -> List<&2, B.Stage>:
  S.WfSized{_, _, _, _, t, _} = x
  F.sz_stages(t)

def block_log(f: Fr.Frame) -> U32:
  Fr.Frame{_, _, _, _, _, _, _, _, _, _, _, w} = f
  w

type Out is Data:
  Out{chain: String, bytes: H.Bytes}

def limbs(xs: List<&2, U32>) -> String:
  match xs:
    case []: ""
    case x <> rest: " " ++ U32.show(x) ++ limbs(rest)

# A count below 2^32 (a round count): its low limb; a high limb would show as "big".
def big_show(+x: N.Big) -> String:
  match x:
    case []: "0"
    case a <> rest: Bool.pick(String, List.is_empty(&2, U32, rest), U32.show(a), "big")

def maxima(ms: List<&2, A.Maximum>, +stage: String) -> String:
  match ms:
    case []: ""
    case A.Maximum{w, N.Real{m, e}} <> rest: "bound " ++ stage ++ " " ++ U32.show(w) ++ " " ++ U32.show(U32.sub(0, e)) ++ limbs(m) ++ "\n" ++ maxima(rest, stage)

# The lines of accounting-profile.inc, from Bend's accounting of one file.
def acc_line(+stage: String, a: A.Accounting) -> String:
  A.Accounting{_, _, _, _, _, target, _, rounds, _, _, _, by_work, third, johnson, _, ms} = a
  stage ++ " " ++ U32.show(target) ++ " " ++ big_show(rounds) ++ " " ++ big_show(by_work) ++ " " ++ big_show(third) ++ " " ++ big_show(johnson) ++ "\n" ++ maxima(ms, stage)

def out(+fixture: String, +chain: String, +bytes: H.Bytes) -> Out:
  Out{chain, bytes}

def chains(+fixture: String, +f: Fr.Frame, +y: G.Layout, z: S.Sized, +config: H.Bytes) -> List<&2, Out>:
  S.Sized{+d, +batch, +bm, +once, +om, +ranges, +link, +why} = z
  F.Derived{+s, _, +last, +T, _} = d
  +rows = S.layout_rows(y)
  +pc0 = K.staged_codes(K.iopp_stages(F.sz_stages(last), K.Codes{[], []}))
  +pb = K.lin_shape(s, f, T, False{}, rows, bm, batch, pc0)
  +kb = K.lin_shape(s, f, T, True{}, rows, om, once, K.Codes{[], []})
  +pc = K.lb_codes(pb)
  +kw = K.iopp_stages(wf_stages(ranges), K.lb_codes(kb))
  +kc = K.staged_codes(kw)
  +wst = K.staged_st(kw)
  +kcol = block_log(f)
  +ps = K.lb_S(pb)
  +ks = K.lb_S(kb)
  +lk = K.link_shape(s, f, T, link)
  +k1 = K.one_time_chain(s, T, kc, ks, once, ranges, wst, kcol)
  +k2 = K.shared_chain(s, f, T, kc, ks, once, True{})
  +k3 = K.second_chain(s, kc, ks, once, True{})
  +e1 = K.entry_chain(s, f, T, K.lk_codes(lk), K.lk_S(lk), link)
  +key = A.account(K.merged(s, "key", 2, [k1, k2, k3], True{}, 0), None{})
  +leaf = A.account(K.merged(s, "entry", 2, [e1], False{}, 0), None{})
  +holds = P.Planned.holds(k1) && P.Planned.holds(k2) && P.Planned.holds(k3) && P.Planned.holds(e1) &&
    P.Planned.holds(K.shared_chain(s, f, T, pc, ps, batch, False{})) && P.Planned.holds(K.second_chain(s, pc, ps, batch, False{}))
  Bool.pick(List<&2, Out>, String.is_empty(why) && holds, [Out{"accounting", K.text(acc_line("key", key) ++ acc_line("leaf", leaf))},
    out(fixture, "proof.shared", K.shared_bytes(K.shared_chain(s, f, T, pc, ps, batch, False{}), config, pc, ps)),
    out(fixture, "proof.second", K.second_bytes(K.second_chain(s, pc, ps, batch, False{}), config)),
    out(fixture, "key.one-time", K.one_time_bytes(k1, config, s, kc, ks, ranges, wst, kcol)),
    out(fixture, "key.shared", K.shared_bytes(k2, config, kc, ks)),
    out(fixture, "key.second", K.second_bytes(k3, config)),
    out(fixture, "entry", K.entry_bytes(e1, config, K.lk_codes(lk), K.lk_S(lk)))],
    [Out{"refused", K.text("NO: parameters-not-admitted")}])

# Prints a chain's bytes in lines of at most 4096 bytes: the JS lane cannot print one string of megabytes.
def print_chunks(k: Nat, +label: String, +bytes: H.Bytes) -> IO(Unit):
  match k:
    case 0n: IO.pure(Unit, Unit{})
    case 1n+(+j):
      do IO<Unit>:
        IO.print(label ++ K.hex(H.take(bytes, 4096n)))
        print_chunks(j, label, List.drop(&2, U32, bytes, 4096n))

def print_all(+fixture: String, xs: List<&2, Out>) -> IO(Unit):
  match xs:
    case []: IO.pure(Unit, Unit{})
    case Out{+chain, +bytes} <> rest:
      do IO<Unit>:
        print_chunks(Nat.add(Nat.div(H.length(bytes), 4096n), 1n), fixture ++ " " ++ chain ++ " ", bytes)
        print_all(fixture, rest)

def config(+fixture: String, +lines: List<&2, String>, +gs: List<&2, L.Group>, +y: G.Layout) -> IO(Unit):
  do IO<Unit>:
    +f : Fr.Frame <- Fr.parse(lines)
    c : H.Bytes <- Cm.configuration(".upstream/FlashProve/examples/" ++ fixture ++ "/config")
    print_all(fixture, chains(fixture, f, y, S.sized(f, gs, y), c))

def changed(+base: String, +lines: List<&2, String>, +gs: List<&2, L.Group>, +y: G.Layout, ps: List<&2, Q.Change>, +n: Nat) -> IO(Unit):
  match ps:
    case []: IO.pure(Unit, Unit{})
    case Q.Change{prefix, line, _} <> rest:
      do IO<Unit>:
        +label : String = base ++ "-" ++ Nat.show(n)
        +f : Fr.Frame <- Fr.parse(Q.swap(lines, prefix, line))
        c : H.Bytes <- Cm.configuration("build/plan-chains/" ++ label)
        print_all(label, chains(label, f, y, S.sized(f, gs, y), c))
        changed(base, lines, gs, y, rest, 1n+n)

# With an argument k: the first k changed configurations of scripts/plan-chains-reference.py,
# written by it to build/plan-chains/; without: the four bundled configurations.
def run(k: Nat) -> IO(Unit):
  match k:
    case 0n:
      do IO<Unit>:
        config("accepted-proof", R.small(), Q.small_groups(), W.small())
        config("accepted-proof-clipped-gap", R.small(), Q.small_groups(), W.small())
        config("full-size", R.record(), Q.full_groups(), W.full())
        config("full-size-clipped-gap", R.record(), Q.full_groups(), W.full())
    case 1n+(+j):
      do IO<Unit>:
        changed("accepted-proof", R.small(), Q.small_groups(), W.small(), List.take(&2, Q.Change, Q.small_perturbations(), 1n+j), 0n)
        changed("full-size", R.record(), Q.full_groups(), W.full(), List.take(&2, Q.Change, Q.full_perturbations(), 1n+j), 0n)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(Q.count(args))
