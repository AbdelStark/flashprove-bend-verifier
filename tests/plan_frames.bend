import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C
import ../src/plan_blocks.bend as B
import ../src/plan_frames.bend as F
import ../src/policy_frame.bend as Fr

# Known answers of FORMAT 8.5 (docs/format/08-parameters.md at the pin), derived from the frame lines
# of record.f2.txt and target_small_f2/policy.txt: every cell of `link` (derive), the last test,
# `folded`, `omega`, `own`, the three `once-` groups and a leaf file's link (sized_table, with the
# models' 3,076,096 and 59,392 matrix rows), `once-ranges` (k, h as 8.5 gives them), and the
# table's columns and batches. Each line is 1 when all its cells hold. Deltas are compared
# exactly, against the C++, by `make plan-frames-diff`.

def common() -> List<&2, String>:
  ["version H821", "sec 128", "reading 1", "rowcost 1", "slots 64", "answers 1", "record 1",
   "work field 0 0 0", "work sample 0 0 0", "work closeness 0 0 0", "work positions 20 28 32", "work smallness 0 0 0",
   "salt 40", "listed 0"]

def record() -> List<&2, String>:
  List.append(&2, String, common(),
  ["group link 1 23 22 17 13", "stages link 4 3 22 17 3 3 19 16 3 3 16 15 4 4 13 13 0 0 15 15",
   "group folded 1 24 22 13 6", "stages folded 5 2 21 12 4 2 17 12 4 2 13 12 0 0 14 14",
   "group omega 1 22 18 13 6", "stages omega 4 3 18 14 4 3 14 13 0 0 15 15",
   "group own 1 22 18 13 8", "stages own 4 3 18 15 3 3 15 14 3 3 13 13 0 0 15 15",
   "group once-folded 1 24 22 13 6", "stages once-folded 5 2 21 12 4 2 17 12 4 2 13 12 0 0 14 14",
   "group once-omega 1 22 18 13 6", "stages once-omega 4 3 18 14 4 3 14 13 0 0 15 15",
   "group once-own 1 22 18 13 8", "stages once-own 4 3 18 15 3 3 15 14 3 3 13 13 0 0 15 15",
   "group once-ranges 1 22 18 16 12", "stages once-ranges 4 3 19 17 3 3 17 17 0 0 20 20",
   "ranges-part 18", "table 11 32 402653184 44040191 0 18"])

def small() -> List<&2, String>:
  List.append(&2, String, common(),
  ["group link 1 18 17 17 13", "stages link 4 3 17 17 3 3 16 16 3 3 15 15 0 0 15 15",
   "group folded 1 17 15 13 6", "stages folded 4 2 14 12 0 0 14 14",
   "group omega 1 18 14 13 6", "stages omega 4 3 14 13 0 0 15 15",
   "group own 1 18 14 13 8", "stages own 4 3 14 13 0 0 15 15",
   "group once-folded 1 17 15 13 6", "stages once-folded 4 2 14 12 0 0 14 14",
   "group once-omega 1 18 14 13 6", "stages once-omega 4 3 14 13 0 0 15 15",
   "group once-own 1 18 14 13 8", "stages once-own 4 3 14 13 0 0 15 15",
   "group once-ranges 1 22 18 16 10", "stages once-ranges 4 3 19 17 3 3 17 17 0 0 20 20",
   "ranges-part 14", "table 8 23 524288 65535 0 11"])

def eq(a: N.Big, +x: U32) -> Bool:
  C.big_eq(a, N.Big.of_u32(x))

# A cell: the two codes as (log n, ell, r), m, the list size and t.
type Cell is Data:
  Cell{log_n: U32, ell: U32, r: U32, mlog: U32, mell: U32, mr: U32, m: U32, list: U32, t: U32}

def show(xs: List<&2, Bool>) -> String:
  match xs:
    case []: ""
    case x <> rest: U32.show(Bool.to_u32(x)) ++ show(rest)

# --- the expected cells

type Want is Data:
  Want{link: List<&2, Cell>, folded: List<&2, Cell>, omega: List<&2, Cell>, own: List<&2, Cell>,
    once_folded: List<&2, Cell>, once_omega: List<&2, Cell>, once_own: List<&2, Cell>, linked: List<&2, Cell>,
    ranges: List<&2, Cell>, batches: U32, columns: U32, once_columns: U32, link_first: U32, link_further: U32}

def record_want() -> Want:
  Want{
    [Cell{23, 4194304, 219, 17, 8192, 219, 258, 54, 219}, Cell{22, 262144, 55, 17, 4096, 55, 158, 238, 55},
     Cell{19, 32768, 55, 16, 2048, 55, 241, 362, 55}, Cell{16, 4096, 55, 15, 1024, 55, 367, 546, 55},
     Cell{13, 256, 46, 13, 256, 46, 378, 798, 46}, Cell{15, 256, 44, 15, 1024, 44, 345, 785, 44}],
    [Cell{24, 4194304, 101, 13, 64, 152, 182, 91, 101}, Cell{21, 131072, 54, 12, 256, 54, 168, 222, 54},
     Cell{17, 8192, 54, 12, 256, 54, 293, 388, 54}, Cell{13, 512, 54, 12, 256, 54, 510, 674, 54},
     Cell{14, 512, 51, 14, 1024, 51, 489, 711, 51}],
    [Cell{22, 262144, 3571, 13, 64, 152, 159, 237, 51}, Cell{18, 16384, 51, 14, 512, 51, 277, 415, 51},
     Cell{14, 1024, 51, 13, 256, 51, 489, 711, 51}, Cell{15, 1024, 41, 15, 1024, 41, 299, 681, 41}],
    [Cell{22, 262144, 3571, 13, 256, 55, 159, 237, 55}, Cell{18, 16384, 55, 15, 1024, 55, 277, 415, 55},
     Cell{15, 2048, 55, 14, 512, 55, 423, 624, 55}, Cell{13, 256, 46, 13, 256, 46, 378, 798, 46},
     Cell{15, 256, 44, 15, 1024, 44, 345, 785, 44}],
    [Cell{24, 4194304, 97, 13, 64, 146, 182, 91, 97}, Cell{21, 131072, 52, 12, 256, 52, 167, 222, 52},
     Cell{17, 8192, 52, 12, 256, 52, 292, 388, 52}, Cell{13, 512, 52, 12, 256, 52, 509, 676, 52},
     Cell{14, 512, 49, 14, 1024, 49, 489, 712, 49}],
    [Cell{22, 262144, 98, 13, 64, 146, 158, 238, 49}, Cell{18, 16384, 49, 14, 128, 49, 277, 415, 49},
     Cell{14, 1024, 49, 13, 64, 49, 489, 712, 49}, Cell{15, 1024, 39, 15, 512, 39, 345, 787, 39}],
    [Cell{22, 262144, 98, 13, 256, 49, 158, 238, 49}, Cell{18, 16384, 49, 15, 128, 49, 277, 415, 49},
     Cell{15, 2048, 49, 14, 64, 49, 423, 625, 49}, Cell{13, 256, 41, 13, 64, 41, 470, 1002, 41},
     Cell{15, 256, 29, 15, 256, 29, 201, 981, 29}],
    [Cell{24, 4194304, 97, 13, 64, 97, 182, 91, 97}, Cell{21, 131072, 49, 12, 128, 49, 182, 274, 49},
     Cell{17, 8192, 49, 12, 128, 49, 318, 476, 49}, Cell{13, 512, 50, 12, 128, 50, 570, 805, 50},
     Cell{14, 512, 40, 14, 512, 40, 348, 776, 40}],
    [Cell{22, 262144, 49, 16, 4096, 49, 138, 206, 49}, Cell{19, 16384, 39, 17, 2048, 39, 195, 455, 39},
     Cell{17, 2048, 33, 17, 1024, 33, 210, 730, 33}, Cell{20, 2048, 25, 20, 4096, 25, 91, 684, 25}],
    688127, 64, 62, 62, 62}

def small_want() -> Want:
  Want{
    [Cell{18, 131072, 218, 17, 8192, 218, 517, 107, 218}, Cell{17, 8192, 55, 17, 4096, 55, 319, 477, 55},
     Cell{16, 1024, 44, 16, 2048, 44, 260, 599, 44}, Cell{15, 128, 44, 15, 1024, 44, 300, 682, 44},
     Cell{15, 128, 73, 15, 4096, 73, 520, 469, 73}],
    [Cell{17, 32768, 101, 13, 64, 156, 483, 241, 101}, Cell{14, 2048, 68, 12, 256, 68, 600, 535, 68},
     Cell{14, 2048, 68, 14, 1024, 68, 600, 535, 68}],
    [Cell{18, 16384, 3831, 13, 64, 156, 295, 384, 55}, Cell{14, 1024, 69, 13, 1024, 69, 527, 459, 69},
     Cell{15, 1024, 68, 15, 4096, 68, 520, 470, 68}],
    [Cell{18, 16384, 3831, 13, 256, 59, 295, 384, 59}, Cell{14, 1024, 75, 13, 1024, 75, 528, 458, 75},
     Cell{15, 1024, 73, 15, 4096, 73, 520, 469, 73}],
    [Cell{17, 32768, 97, 13, 64, 146, 483, 241, 97}, Cell{14, 2048, 66, 12, 256, 66, 600, 536, 66},
     Cell{14, 2048, 66, 14, 1024, 66, 600, 536, 66}],
    [Cell{18, 16384, 98, 13, 64, 146, 277, 415, 49}, Cell{14, 1024, 49, 13, 128, 49, 489, 712, 49},
     Cell{15, 1024, 39, 15, 512, 39, 345, 787, 39}],
    [Cell{18, 16384, 98, 13, 256, 49, 277, 415, 49}, Cell{14, 1024, 49, 13, 128, 49, 489, 712, 49},
     Cell{15, 1024, 39, 15, 512, 39, 345, 787, 39}],
    [Cell{17, 32768, 97, 13, 64, 97, 483, 241, 97}, Cell{14, 2048, 66, 12, 128, 66, 600, 536, 66},
     Cell{14, 2048, 66, 14, 512, 66, 600, 536, 66}],
    [Cell{22, 262144, 49, 16, 1024, 49, 158, 238, 49}, Cell{19, 16384, 39, 17, 512, 39, 195, 455, 39},
     Cell{17, 2048, 33, 17, 256, 33, 210, 730, 33}, Cell{20, 2048, 22, 20, 1024, 22, 74, 801, 22}],
    1235, 53, 51, 51, 51}

def cell_ok(+s: C.Setting, x: B.Stage, c: Cell) -> Bool:
  B.Stage{+g, +t, _} = x
  Cell{log_n, ell, r, mlog, mell, mr, m, list, ct} = c
  +mc = B.g_main(g)
  +mask = B.g_mask(g)
  U32.is_eq(B.cs_log_n(mc), log_n) && eq(B.cs_ell(mc), ell) && eq(B.cs_r(mc), r) &&
    U32.is_eq(B.cs_log_n(mask), mlog) && eq(B.cs_ell(mask), mell) && eq(B.cs_r(mask), mr) &&
    eq(B.g_m(g), m) && eq(B.a_list(B.analysis(s, g)), list) && eq(t, ct)

def cells_ok(xs: List<&2, B.Stage>, cs: List<&2, Cell>, +s: C.Setting) -> Bool:
  match xs cs:
    case Nil{} Nil{}: True{}
    case x <> rest c <> more: cell_ok(s, x, c) && cells_ok(rest, more, s)
    case _ _: False{}

def sizes_ok(+s: C.Setting, x: F.Sizes, +cs: List<&2, Cell>) -> Bool:
  cells_ok(F.sz_stages(x), cs, s)

# --- the checks

# derive with the stage-1 k of 8.5 (link 8 or 9, last test 1) and any load: the link group's one
# stage, then the last test's stages, which repeat it as their first.
def derived_ok(d: F.Derived, +link: List<&2, Cell>) -> Bool:
  F.Derived{+s, +l, last, _, why} = d
  String.is_empty(why) && cells_ok([B.Stage{F.sz_g(l), F.sz_t(l), []}], List.take(&2, Cell, link, 1n), s) && sizes_ok(s, last, link)

def frame_shape(+k: U32) -> F.FrameShape:
  F.FrameShape{k, 1, 0, [1], [8], N.Big.two_to(16), []}

def derive_ok(+f: Fr.Frame, +k: U32, w: Want) -> Bool:
  Want{link, _, _, _, _, _, _, _, _, _, _, _, _, _} = w
  derived_ok(F.derive(f, frame_shape(k)), link)

def lin_ok(+s: C.Setting, x: F.LinSized, +f: List<&2, Cell>, +o: List<&2, Cell>, +w: List<&2, Cell>) -> Bool:
  F.LinSized{a, b, c, _, _, why} = x
  String.is_empty(why) && sizes_ok(s, a, f) && sizes_ok(s, b, o) && sizes_ok(s, c, w)

def lin_columns(x: F.LinSized) -> N.Big:
  F.LinSized{_, _, _, c, _, _} = x
  c

def lin_batches(x: F.LinSized) -> N.Big:
  F.LinSized{_, _, _, _, b, _} = x
  b

def link_ok(+s: C.Setting, x: F.LinkSized, +linked: List<&2, Cell>, +first: U32, +further: U32) -> Bool:
  F.LinkSized{l, cf, cfu, why} = x
  String.is_empty(why) && sizes_ok(s, l, linked) && eq(cf, first) && eq(cfu, further)

def sized_ok(z: F.Sized, w: Want) -> Bool:
  F.Sized{+s, _, +batch, +once, link, why} = z
  Want{_, folded, omega, own, once_folded, once_omega, once_own, linked, _, batches, columns, once_columns, first, further} = w
  String.is_empty(why) && lin_ok(s, batch, folded, omega, own) && lin_ok(s, once, once_folded, once_omega, once_own) &&
    link_ok(s, link, linked, first, further) && eq(lin_batches(batch), batches) && eq(lin_columns(batch), columns) &&
    eq(lin_columns(once), once_columns)

def table_ok(+f: Fr.Frame, +rows: U32, w: Want) -> Bool:
  sized_ok(F.sized_table(f, N.Big.of_u32(rows)), w)

def out_ok(+s: C.Setting, +o: F.Out, +ranges: List<&2, Cell>) -> Bool:
  String.is_empty(F.out_why(o)) && sizes_ok(s, F.out_x(o), ranges)

def ranges_ok(+f: Fr.Frame, +k: U32, +h: U32, w: Want) -> Bool:
  Want{_, _, _, _, _, _, _, _, ranges, _, _, _, _, _} = w
  out_ok(F.setting_of(f), F.wf_test(F.setting_of(f), f, k, h, N.Big.two_to(16)), ranges)

def checks(+r: Fr.Frame, +m: Fr.Frame) -> List<&2, Bool>:
  [derive_ok(r, 8, record_want()), table_ok(r, 3076096, record_want()), ranges_ok(r, 4, 4, record_want()),
   derive_ok(m, 9, small_want()), table_ok(m, 59392, small_want()), ranges_ok(m, 3, 3, small_want())]

def main() -> IO(Unit):
  do IO<Unit>:
    r : Fr.Frame <- Fr.parse(record())
    m : Fr.Frame <- Fr.parse(small())
    IO.print(show(checks(r, m)))
#|111111
