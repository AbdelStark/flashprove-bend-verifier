import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C
import ../src/plan_plans.bend as P
import ../src/plan_frames.bend as F
import ../src/plan_shapes.bend as S
import ../src/plan_chains.bend as K
import ../src/plan_first.bend as X
import ../src/policy_frame.bend as Fr
import ../src/layout.bend as L
import ../src/weight_types.bend as G
import ../src/weight_catalog.bend as W
import ../src/hash_bytes.bend as H
import ../tests/plan_frames_random.bend as R
import ../tests/plan_shapes_random.bend as Q

# Derives a proof file's first chain of the bundled configurations from their public files and
# prints it as the Binder writes its plan; `make plan-first-diff` compares it with cp_verify's.

def frame(+f: Fr.Frame, +gs: List<&2, L.Group>, +y: G.Layout, z: S.Sized) -> H.Bytes:
  S.Sized{+d, +batch, +bm, _, _, _, _, +why} = z
  F.Derived{+s, _, +last, +T, _} = d
  +rows = S.layout_rows(y)
  +pc0 = K.staged_codes(K.iopp_stages(F.sz_stages(last), K.Codes{[], []}))
  +pb = K.lin_shape(s, f, T, False{}, rows, bm, batch, pc0)
  +ls = S.req_links(gs)
  +pending = S.nat(Nat.div(Nat.add(List.length(&2, List<&2, S.Msg>, ls), 1n), 2n))
  Bool.pick(H.Bytes, String.is_empty(why), K.plan_bytes(X.first_chain(s, f, K.lb_codes(pb), K.lb_S(pb), batch, d, ls, pending, X.SubNone{})), [])

def print_chunks(k: Nat, +label: String, +bytes: H.Bytes) -> IO(Unit):
  match k:
    case 0n: IO.pure(Unit, Unit{})
    case 1n+(+j):
      do IO<Unit>:
        IO.print(label ++ K.hex(H.take(bytes, 4096n)))
        print_chunks(j, label, List.drop(&2, U32, bytes, 4096n))

def config(+fixture: String, +lines: List<&2, String>, +gs: List<&2, L.Group>, +y: G.Layout) -> IO(Unit):
  do IO<Unit>:
    +f : Fr.Frame <- Fr.parse(lines)
    +b : H.Bytes = frame(f, gs, y, S.sized(f, gs, y))
    print_chunks(Nat.add(Nat.div(H.length(b), 4096n), 1n), fixture ++ " frame ", b)

def main() -> IO(Unit):
  do IO<Unit>:
    config("accepted-proof", R.small(), Q.small_groups(), W.small())
    config("full-size", R.record(), Q.full_groups(), W.full())
