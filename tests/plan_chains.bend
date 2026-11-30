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
import ./plan_frames_random.bend as R
import ./plan_shapes_random.bend as Q

# Derives the LIN chains' parameter bytes of the bundled configurations from their public files;
# scripts/plan-chains-check.py compares them with the bundled files byte for byte.

def wf_stages(x: S.WfSized) -> List<&2, B.Stage>:
  S.WfSized{_, _, _, _, t, _} = x
  F.sz_stages(t)

def out(+fixture: String, +chain: String, +bytes: H.Bytes) -> String:
  fixture ++ " " ++ chain ++ " " ++ H.hex(bytes) ++ "\n"

def chains(+fixture: String, +f: Fr.Frame, +y: G.Layout, z: S.Sized, +config: H.Bytes) -> String:
  S.Sized{+d, +batch, +bm, +once, +om, +ranges, +link, +why} = z
  F.Derived{+s, _, +last, +T, _} = d
  +rows = S.layout_rows(y)
  +pc0 = K.staged_codes(K.iopp_stages(F.sz_stages(last), K.Codes{[], []}))
  +pb = K.lin_shape(s, f, T, False{}, rows, bm, batch, pc0)
  +kb = K.lin_shape(s, f, T, True{}, rows, om, once, K.Codes{[], []})
  +pc = K.lb_codes(pb)
  +kc = K.staged_codes(K.iopp_stages(wf_stages(ranges), K.lb_codes(kb)))
  +ps = K.lb_S(pb)
  +ks = K.lb_S(kb)
  +lk = K.link_shape(s, f, T, link)
  Bool.pick(String, String.is_empty(why),
    out(fixture, "proof.shared", K.shared_bytes(K.shared_chain(s, f, T, pc, ps, batch, False{}), config, pc, ps)) ++
    out(fixture, "proof.second", K.second_bytes(K.second_chain(s, pc, ps, batch, False{}), config)) ++
    out(fixture, "key.shared", K.shared_bytes(K.shared_chain(s, f, T, kc, ks, once, True{}), config, kc, ks)) ++
    out(fixture, "key.second", K.second_bytes(K.second_chain(s, kc, ks, once, True{}), config)) ++
    out(fixture, "entry", K.entry_bytes(K.entry_chain(s, f, T, K.lk_codes(lk), K.lk_S(lk), link), config, K.lk_codes(lk), K.lk_S(lk))),
    fixture ++ " refused " ++ why ++ "\n")

def config(+fixture: String, +lines: List<&2, String>, +gs: List<&2, L.Group>, +y: G.Layout) -> IO(String):
  do IO<String>:
    +f : Fr.Frame <- Fr.parse(lines)
    c : H.Bytes <- Cm.configuration(".upstream/FlashProve/examples/" ++ fixture ++ "/config")
    return chains(fixture, f, y, S.sized(f, gs, y), c)

def main() -> IO(Unit):
  do IO<Unit>:
    a : String <- config("accepted-proof", R.small(), Q.small_groups(), W.small())
    b : String <- config("accepted-proof-clipped-gap", R.small(), Q.small_groups(), W.small())
    c : String <- config("full-size", R.record(), Q.full_groups(), W.full())
    e : String <- config("full-size-clipped-gap", R.record(), Q.full_groups(), W.full())
    IO.print(a ++ b ++ c ++ e)
