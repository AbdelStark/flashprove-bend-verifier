import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C
import ../src/plan_frames.bend as F
import ../src/plan_shapes.bend as S
import ../src/policy_frame.bend as Fr
import ../src/layout.bend as L
import ../src/weight_types.bend as G
import ../src/weight_layout.bend as W
import ./plan_frames_random.bend as R

# Differential test of src/plan_shapes.bend against cp_verify's own sizing
# (scripts/plan-shapes-reference.py): the four bundled configurations and perturbations of
# accepted-proof and full-size, each one changed number of a frame line. The frame lines are
# tests/plan_frames_random.bend's (the same as accepted-proof's and full-size's policy.txt); the
# segments are layout.txt's group lines, copied below from the pinned examples; the committed
# matrix's units are src/weight_layout.bend's, derived from the model lines. The expected lines are the reference's output for
# the bundled configurations; `make plan-shapes-diff` and `make plan-shapes-soak` add perturbations.

def small_groups_0() -> List<&2, L.Group>:
  [L.Group{1,1,1,1,61n,0}, L.Group{1,1,2,1,3n,1}, L.Group{1,1,3,1,1n,2}, L.Group{1,2,1,3,2n,0}, L.Group{1,3,1,1,129n,0}, L.Group{2,1,1,1,23n,0}, L.Group{2,2,1,3,1n,0}, L.Group{2,3,1,1,61n,0}, L.Group{3,1,1,1,60n,0}, L.Group{3,1,2,1,3n,1}]

def small_groups_1() -> List<&2, L.Group>:
  [L.Group{3,1,3,1,1n,2}, L.Group{3,2,1,3,2n,0}, L.Group{3,3,1,1,129n,0}, L.Group{4,1,1,1,23n,0}, L.Group{4,2,1,3,1n,0}, L.Group{4,3,1,1,61n,0}, L.Group{5,1,1,1,34n,0}, L.Group{5,2,1,3,1n,0}, L.Group{5,3,1,1,81n,0}]

def small_groups() -> List<&2, L.Group>:
  List.append(&2, L.Group, small_groups_0(), small_groups_1())

def full_groups_0() -> List<&2, L.Group>:
  [L.Group{1,1,1,1,106n,0}, L.Group{1,1,2,1,9n,1}, L.Group{1,1,3,1,3n,2}, L.Group{1,2,1,3,1n,0}, L.Group{1,3,1,1,31n,0}, L.Group{2,1,1,1,42n,0}, L.Group{2,2,1,3,1n,0}, L.Group{2,3,1,1,14n,0}, L.Group{3,1,1,1,104n,0}, L.Group{3,1,2,1,9n,1}]

def full_groups_1() -> List<&2, L.Group>:
  [L.Group{3,1,3,1,3n,2}, L.Group{3,2,1,3,1n,0}, L.Group{3,3,1,1,31n,0}, L.Group{4,1,1,1,42n,0}, L.Group{4,2,1,3,1n,0}, L.Group{4,3,1,1,14n,0}, L.Group{5,1,1,1,104n,0}, L.Group{5,1,2,1,9n,1}, L.Group{5,1,3,1,3n,2}, L.Group{5,2,1,3,1n,0}]

def full_groups_2() -> List<&2, L.Group>:
  [L.Group{5,3,1,1,31n,0}, L.Group{6,1,1,1,42n,0}, L.Group{6,2,1,3,1n,0}, L.Group{6,3,1,1,14n,0}, L.Group{7,1,1,1,104n,0}, L.Group{7,1,2,1,9n,1}, L.Group{7,1,3,1,3n,2}, L.Group{7,2,1,3,1n,0}, L.Group{7,3,1,1,31n,0}, L.Group{8,1,1,1,42n,0}]

def full_groups_3() -> List<&2, L.Group>:
  [L.Group{8,2,1,3,1n,0}, L.Group{8,3,1,1,14n,0}, L.Group{9,1,1,1,104n,0}, L.Group{9,1,2,1,9n,1}, L.Group{9,1,3,1,3n,2}, L.Group{9,2,1,3,1n,0}, L.Group{9,3,1,1,31n,0}, L.Group{10,1,1,1,42n,0}, L.Group{10,2,1,3,1n,0}, L.Group{10,3,1,1,14n,0}]

def full_groups_4() -> List<&2, L.Group>:
  [L.Group{11,1,1,1,104n,0}, L.Group{11,1,2,1,9n,1}, L.Group{11,1,3,1,3n,2}, L.Group{11,2,1,3,1n,0}, L.Group{11,3,1,1,31n,0}, L.Group{12,1,1,1,42n,0}, L.Group{12,2,1,3,1n,0}, L.Group{12,3,1,1,14n,0}, L.Group{13,1,1,1,104n,0}, L.Group{13,1,2,1,9n,1}]

def full_groups_5() -> List<&2, L.Group>:
  [L.Group{13,1,3,1,3n,2}, L.Group{13,2,1,3,1n,0}, L.Group{13,3,1,1,31n,0}, L.Group{14,1,1,1,42n,0}, L.Group{14,2,1,3,1n,0}, L.Group{14,3,1,1,14n,0}, L.Group{15,1,1,1,104n,0}, L.Group{15,1,2,1,9n,1}, L.Group{15,1,3,1,3n,2}, L.Group{15,2,1,3,1n,0}]

def full_groups_6() -> List<&2, L.Group>:
  [L.Group{15,3,1,1,31n,0}, L.Group{16,1,1,1,42n,0}, L.Group{16,2,1,3,1n,0}, L.Group{16,3,1,1,14n,0}, L.Group{17,1,1,1,104n,0}, L.Group{17,1,2,1,9n,1}, L.Group{17,1,3,1,3n,2}, L.Group{17,2,1,3,1n,0}, L.Group{17,3,1,1,31n,0}, L.Group{18,1,1,1,42n,0}]

def full_groups_7() -> List<&2, L.Group>:
  [L.Group{18,2,1,3,1n,0}, L.Group{18,3,1,1,14n,0}, L.Group{19,1,1,1,104n,0}, L.Group{19,1,2,1,9n,1}, L.Group{19,1,3,1,3n,2}, L.Group{19,2,1,3,1n,0}, L.Group{19,3,1,1,31n,0}, L.Group{20,1,1,1,42n,0}, L.Group{20,2,1,3,1n,0}, L.Group{20,3,1,1,14n,0}]

def full_groups_8() -> List<&2, L.Group>:
  [L.Group{21,1,1,1,104n,0}, L.Group{21,1,2,1,9n,1}, L.Group{21,1,3,1,3n,2}, L.Group{21,2,1,3,1n,0}, L.Group{21,3,1,1,31n,0}, L.Group{22,1,1,1,42n,0}, L.Group{22,2,1,3,1n,0}, L.Group{22,3,1,1,14n,0}, L.Group{23,1,1,1,104n,0}, L.Group{23,1,2,1,9n,1}]

def full_groups_9() -> List<&2, L.Group>:
  [L.Group{23,1,3,1,3n,2}, L.Group{23,2,1,3,1n,0}, L.Group{23,3,1,1,31n,0}, L.Group{24,1,1,1,42n,0}, L.Group{24,2,1,3,1n,0}, L.Group{24,3,1,1,14n,0}, L.Group{25,1,1,1,103n,0}, L.Group{25,2,1,3,1n,0}, L.Group{25,3,1,1,24n,0}]

def full_groups() -> List<&2, L.Group>:
  List.append(&2, L.Group, List.append(&2, L.Group, List.append(&2, L.Group, List.append(&2, L.Group, List.append(&2, L.Group, List.append(&2, L.Group, List.append(&2, L.Group, List.append(&2, L.Group, List.append(&2, L.Group, full_groups_0(), full_groups_1()), full_groups_2()), full_groups_3()), full_groups_4()), full_groups_5()), full_groups_6()), full_groups_7()), full_groups_8()), full_groups_9())

# --- checksums, as scripts/plan-shapes-hook.inc computes them

def n(+x: U32) -> N.Big:
  S.big(x)

def msgs(ms: List<&2, S.Msg>, +acc: U32, +k: U32) -> U32:
  match ms:
    case []: R.mix(acc, k)
    case S.Msg{main, deg, mask, moment, life} <> rest:
      msgs(rest, R.num(R.num(R.num(R.num(R.num(acc, main), n(deg)), mask), n(moment)), n(life)), U32.add(k, 1))

def links(ls: List<&2, List<&2, S.Msg>>, +acc: U32) -> U32:
  match ls:
    case []: acc
    case ms <> rest: links(rest, msgs(ms, acc, 0))

def request(+gs: List<&2, L.Group>) -> U32:
  +ls = S.req_links(gs)
  +k = List.length(&2, List<&2, S.Msg>, ls)
  R.num(R.num(links(ls, 0), S.nat(Nat.div(Nat.add(k, 1n), 2n))), S.nat(k))

def frame(fs: F.FrameShape) -> U32:
  F.FrameShape{k, last, cube, slots, messages, rows, index} = fs
  R.num(R.num(R.num(R.num(R.num(R.num(R.num(0, n(k)), slots), n(cube)), rows), n(last)), messages), index)

def runs(rs: List<&2, S.Run>, +acc: U32, +k: U32) -> U32:
  match rs:
    case []: R.num(acc, n(k))
    case S.Run{a, b, c, d} <> rest: runs(rest, R.num(R.num(R.num(R.num(acc, a), b), c), d), U32.add(k, 1))

def shape_lookups(xs: List<&2, S.ShapeLookup>, +acc: U32) -> U32:
  match xs:
    case []: acc
    case S.ShapeLookup{d, digits, entries, lra} <> rest:
      shape_lookups(rest, runs(entries, R.num(R.num(R.num(acc, n(d)), n(digits)), n(lra)), 0))

def shape.of(x: S.WfShape) -> U32:
  S.WfShape{_, rows, xs} = x
  shape_lookups(xs, R.num(0, rows))

def parts(ps: List<&2, S.Part>, +acc: U32, +k: U32) -> U32:
  match ps:
    case []: R.num(acc, n(k))
    case S.Part{lp, rs} <> rest: parts(rest, runs(rs, R.num(acc, n(lp)), 0), U32.add(k, 1))

def lookups(xs: List<&2, S.Lookup>, +acc: U32) -> U32:
  match xs:
    case []: acc
    case S.Lookup{d, mu, live, ps, _} <> rest:
      lookups(rest, parts(ps, R.num(R.num(R.num(acc, n(d)), n(mu)), n(live)), 0))

def lines_lookups(L: S.Lines) -> List<&2, S.Lookup>:
  S.Lines{_, _, ls, _, _} = L
  ls

def ranges(+s: C.Setting, x: S.WfSized) -> U32:
  S.WfSized{L, main, mask, pending, test, _} = x
  R.sizes(R.num(R.num(R.num(lookups(lines_lookups(L), 0), main), mask), pending), s, test)

def sized.sum(z: S.Sized) -> U32:
  S.Sized{+d, batch, bm, once, om, _, link, +why} = z
  +s = S.d_set(d)
  Bool.pick(U32, String.is_empty(why), R.link(R.num(R.lin(R.num(R.lin(R.str(0, why), s, batch), bm), s, once), om), s, link), R.str(0, why))

def ranges.line(z: S.Sized) -> String:
  S.Sized{+d, _, _, _, _, wf, _, +why} = z
  Bool.pick(String, String.is_empty(why), "ranges " ++ U32.show(ranges(S.d_set(d), wf)) ++ "\n", "")

def head.lines(+f: Fr.Frame, +gs: List<&2, L.Group>, +y: G.Layout) -> String:
  +fs = S.frame_shape_of(f, S.req_links(gs), S.layout_rows(y))
  "request " ++ U32.show(request(gs)) ++ "\nframe " ++ U32.show(frame(fs)) ++ "\nshape " ++ U32.show(shape.of(S.wf_shape_of_layout(y, 0)))

def report.of(+label: String, +z: S.Sized, +head: String) -> String:
  label ++ "\n" ++ ranges.line(z) ++ head ++ "\nsized " ++ U32.show(sized.sum(z))

# --- the configurations and the perturbations of scripts/plan-shapes-reference.py

def swap(xs: List<&2, String>, +prefix: String, +line: String) -> List<&2, String>:
  match xs:
    case []: []
    case +x <> rest: Bool.pick(String, String.starts_with(x, prefix ++ " "), line, x) <> swap(rest, prefix, line)

def config(+label: String, +lines: List<&2, String>, +gs: List<&2, L.Group>, +y: G.Layout) -> IO(String):
  do IO<String>:
    +f : Fr.Frame <- Fr.parse(lines)
    h : String <- IO.pure(String, head.lines(f, gs, y))
    z : S.Sized <- IO.pure(S.Sized, S.sized(f, gs, y))
    return report.of(label, z, h)

type Change is Data:
  Change{prefix: String, line: String, label: String}

def perturbed(+base: String, +lines: List<&2, String>, +gs: List<&2, L.Group>, +y: G.Layout, ps: List<&2, Change>) -> IO(String):
  match ps:
    case []: IO.pure(String, "")
    case Change{prefix, line, label} <> rest:
      do IO<String>:
        a : String <- config(base ++ ": " ++ label, swap(lines, prefix, line), gs, y)
        b : String <- perturbed(base, lines, gs, y, rest)
        return "\n" ++ a ++ b

def small_perturbations() -> List<&2, Change>:
  [Change{"group link", "group link 1 18 17 17 2", "group link 4 -11"}, Change{"group once-ranges", "group once-ranges 1 22 18 16 3", "group once-ranges 4 -7"},
   Change{"ranges-part", "ranges-part 13", "ranges-part 0 -1"}, Change{"ranges-part", "ranges-part 15", "ranges-part 0 +1"},
   Change{"group own", "group own 1 18 14 13 7", "group own 4 -1"}, Change{"group once-ranges", "group once-ranges 1 22 17 16 10", "group once-ranges 2 -1"},
   Change{"slots", "slots 128", "slots 0 +64"}, Change{"group once-own", "group once-own 1 18 14 13 6", "group once-own 4 -2"}]

def full_perturbations() -> List<&2, Change>:
  [Change{"group link", "group link 1 23 22 17 2", "group link 4 -11"}, Change{"group once-ranges", "group once-ranges 1 22 18 16 5", "group once-ranges 4 -7"},
   Change{"ranges-part", "ranges-part 17", "ranges-part 0 -1"}, Change{"ranges-part", "ranges-part 19", "ranges-part 0 +1"},
   Change{"group own", "group own 1 22 18 13 7", "group own 4 -1"}, Change{"group once-ranges", "group once-ranges 1 22 17 16 12", "group once-ranges 2 -1"},
   Change{"slots", "slots 128", "slots 0 +64"}, Change{"group once-own", "group once-own 1 22 18 13 6", "group once-own 4 -2"}]

def count(args: List<String>) -> Nat:
  match args:
    case [_, n]: Maybe.default(&2, Nat, Nat.read(n), 0n)
    case _: 0n

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    +k : Nat = count(args)
    a : String <- config("accepted-proof", R.small(), small_groups(), W.small())
    b : String <- config("accepted-proof-clipped-gap", R.small(), small_groups(), W.small())
    c : String <- config("full-size", R.record(), full_groups(), W.full())
    d : String <- config("full-size-clipped-gap", R.record(), full_groups(), W.full())
    e : String <- perturbed("accepted-proof", R.small(), small_groups(), W.small(), List.take(&2, Change, small_perturbations(), k))
    g : String <- perturbed("full-size", R.record(), full_groups(), W.full(), List.take(&2, Change, full_perturbations(), k))
    IO.print(a ++ "\n" ++ b ++ "\n" ++ c ++ "\n" ++ d ++ e ++ g)
#|accepted-proof
#|ranges 2491608110
#|request 793290190
#|frame 3932783142
#|shape 2638178989
#|sized 2306217032
#|accepted-proof-clipped-gap
#|ranges 2491608110
#|request 793290190
#|frame 3932783142
#|shape 2638178989
#|sized 2306217032
#|full-size
#|ranges 1461901597
#|request 427743535
#|frame 2810876186
#|shape 2009590661
#|sized 2893934036
#|full-size-clipped-gap
#|ranges 1461901597
#|request 427743535
#|frame 2810876186
#|shape 2009590661
#|sized 2893934036
