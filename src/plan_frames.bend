import Base
import ./plan_numbers.bend as N
import ./plan_codes.bend as C
import ./plan_plans.bend as P
import ./plan_blocks.bend as B
import ./policy_frame.bend as Fr

# The sizes a parameter file's frame lines give (FORMAT 8.4): a port of the pinned
# blocks/frame/derive.h and of the sizing in lin_frame.h, link_frame.h, wf_frame.h and files.h, on
# plan_blocks.bend. Each def names the C++ it ports. The frame lines come from policy_frame.bend's
# strict parser (`Fr.Frame`), which reads what parameters.h's read_parameters reads.
#
# Each sizing stops where the C++ turns the solved stages into codes (`iopp_stages`) and checks them
# against an oracle-message layout (`lin_fault`, `iopp_fault`, `link_fault`, `wf_fault`): those read
# blocks/iop/, which is not ported. The model-dependent inputs are parameters: `FrameShape` for
# derive (files.h's frame_shape_of reads req_load and req_groups of blocks/iop/req.h), and the group
# bits and batched rows of the ranges' test (wf_sized reads the look-ups' layout of blocks/iop/wf.h).

# --- small helpers

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def add(+a: N.Big, +b: N.Big) -> N.Big:
  N.Big.add(a, b)

def mul(+a: N.Big, +b: N.Big) -> N.Big:
  N.Big.mul(a, b)

def zero_bound() -> N.Bound:
  N.Bound.of_big([])

# ceil(a / b), b > 0
def ceil_div(+a: N.Big, +b: N.Big) -> N.Big:
  P.quot(N.Big.sub(add(a, b), [1]), b)

def nth_words(xs: List<&2, Fr.Words>, i: Nat) -> Fr.Words:
  match xs i:
    case Nil{} _: []
    case Con{x, _} 0n: x
    case Con{_, rest} 1n+j: nth_words(rest, j)

def word(xs: Fr.Words, i: Nat) -> U32:
  match xs i:
    case Nil{} _: 0
    case Con{x, _} 0n: x
    case Con{_, rest} 1n+j: word(rest, j)

def flat(xs: List<&2, Fr.Words>) -> Fr.Words:
  match xs:
    case []: []
    case x <> rest: List.append(&2, U32, x, flat(rest))

def mk_code(+name: String, +log_n: U32, +ell: N.Big, +r: N.Big, +over_E: Bool) -> C.CodeSize:
  C.CodeSize{name, log_n, ell, r, over_E}

def mk_table(+code: C.CodeSize, +v: U32, +answers: U32) -> B.TableSize:
  B.TableSize{code, v, answers, P.TableDistances{[], [], [], []}}

# --- parameters.h: GroupLine

type Line is Data:
  Line{log_n: U32, log_ell: U32, mask_log_n: U32, mask_log_ell: U32, stages: List<&2, B.StageChoice>}

def choices(xs: Fr.Words) -> List<&2, B.StageChoice>:
  match xs:
    case k <> h <> n <> nz <> rest: B.StageChoice{k, h, n, nz} <> choices(rest)
    case _: []

# read_group's GroupLine, from the values of `group <name>` and `stages <name>`.
def line_of(+code: Fr.Words, +st: Fr.Words) -> Line:
  Line{word(code, 1n), word(code, 2n), word(code, 3n), word(code, 4n), choices(st)}

# The groups in the file's order: link, folded, omega, own, once-folded, once-omega, once-own,
# once-ranges.
def group_line(+f: Fr.Frame, +i: Nat) -> Line:
  Fr.Frame{_, _, _, _, gs, ss, _, _, _, _, _, _} = f
  line_of(nth_words(gs, i), nth_words(ss, i))

def same_code(+a: Line, +b: Line) -> Bool:
  Line{n, l, _, _, _} = a
  Line{m, k, _, _, _} = b
  U32.is_eq(n, m) && U32.is_eq(l, k)

def same_mask(+a: Line, +b: Line) -> Bool:
  Line{_, _, n, l, _} = a
  Line{_, _, m, k, _} = b
  U32.is_eq(n, m) && U32.is_eq(l, k)

def line_stages(l: Line) -> List<&2, B.StageChoice>:
  Line{_, _, _, _, st} = l
  st

def line_log_ell(l: Line) -> U32:
  Line{_, e, _, _, _} = l
  e

def line_mask_log_ell(l: Line) -> U32:
  Line{_, _, _, e, _} = l
  e

# --- derive.h

# setting_of
def setting.with(base: C.Setting, +sec: U32, +salt: U32, +work: List<&2, U32>) -> C.Setting:
  C.Setting{a, b, c, d, e, g, h, _, i, j, l, m, n, o, _, u, _, x, _} = base
  C.Setting{a, b, c, d, e, g, h, salt, i, j, l, m, n, o, sec, u, 1, x, work}

def setting_of(+f: Fr.Frame) -> C.Setting:
  Fr.Frame{sec, _, salt, work, _, _, _, _, _, _, _, _} = f
  setting.with(C.setting_goldilocks(), sec, salt, List.append(&2, U32, flat(work), [0, 0, 0]))

# shape_of
def shape_of(+name: String, +l: Line, +k: U32, +over_E: Bool) -> B.GroupSize:
  Line{n, e, nz, ez, _} = l
  B.GroupSize.make(name, C.CodeSize{name, n, N.Big.two_to(e), [], over_E}, C.CodeSize{name ++ " mask", nz, N.Big.two_to(ez), [], True{}}, k, 0)

def with_h(g: B.GroupSize, +h: U32) -> B.GroupSize:
  B.GroupSize{a, b, c, k, _, sl, r, m} = g
  B.GroupSize{a, b, c, k, h, sl, r, m}

def with_slots(g: B.GroupSize, +slots: N.Big) -> B.GroupSize:
  B.GroupSize{a, b, c, k, h, _, r, m} = g
  B.GroupSize{a, b, c, k, h, slots, r, m}

# `derive`'s last group: the segments' codes, all over E, k = last_rows_log, one slot.
def as_last(g: B.GroupSize, +k: U32) -> B.GroupSize:
  B.GroupSize{_, C.CodeSize{n, l, e, r, _}, mask, _, h, _, rule, m} = g
  B.GroupSize{"last", C.CodeSize{n, l, e, r, True{}}, mask, k, h, [1], rule, m}

# TestSizes
type Sizes is Data:
  Sizes{g: B.GroupSize, t: N.Big, stages: List<&2, B.Stage>}

def sz_g(x: Sizes) -> B.GroupSize:
  Sizes{g, _, _} = x
  g

def sz_t(x: Sizes) -> N.Big:
  Sizes{_, t, _} = x
  t

def sz_stages(x: Sizes) -> List<&2, B.Stage>:
  Sizes{_, _, st} = x
  st

def no_sizes(+g: B.GroupSize) -> Sizes:
  Sizes{g, [], []}

# A sizing's sizes and why it failed ("": it holds).
type Out is Data:
  Out{x: Sizes, why: String}

def out_x(o: Out) -> Sizes:
  Out{x, _} = o
  x

def out_why(o: Out) -> String:
  Out{_, w} = o
  w

# solve_test
def solve_test(+s: C.Setting, +scope: C.Scope, +l: Line, +x: Sizes) -> Out:
  Sizes{g, t, _} = x
  +sol = B.solve_stages(P.Draft.begin_scope(P.Draft.new(s, "proof"), scope), g, t, line_stages(l))
  Out{Sizes{g, t, B.sol_st(sol)}, P.Draft.refused(B.sol_d(sol))}

def solve.test.if(ok: Bool, +s: C.Setting, +scope: C.Scope, +l: Line, +x: Sizes, +why: String) -> Out:
  match ok:
    case False{}: Out{x, why}
    case True{}: solve_test(s, scope, l, x)

# solve_group with draws(t) = t, the only draws its callers pass, then solve_test.
def solve.test(+s: C.Setting, +scope: C.Scope, +l: Line, sv: B.Solved) -> Out:
  B.Solved{g, t, +why} = sv
  solve.test.if(String.is_empty(why), s, scope, l, Sizes{g, t, []}, why)

def solve_both(+s: C.Setting, +scope: C.Scope, +l: Line, +load: B.GroupLoad, +shape: B.GroupSize) -> Out:
  solve.test(s, scope, l, B.solve_group(s, scope, load, shape))

# What derive needs from the sub-proofs' shapes (derive.h's FrameShape).
type FrameShape is Data:
  FrameShape{link_rows_log: U32, last_rows_log: U32, link_cube_bits: U32, link_slots: N.Big,
    link_messages: N.Big, link_batched_rows: N.Big, index_rows: N.Big}

# The committed table's sizes and why sizing failed.
type Table is Data:
  Table{T: B.TableSize, why: String}

def tb_T(x: Table) -> B.TableSize:
  Table{T, _} = x
  T

def tb_why(x: Table) -> String:
  Table{_, w} = x
  w

def table.sized(m: Maybe<&2, B.TableSize>, +T: B.TableSize) -> Table:
  match m:
    case None{}: Table{T, "table: no distance holds the fold point's round at the target"}
    case Some{T2}: Table{T2, ""}

def table.if(fits: Bool, +s: C.Setting, +T: B.TableSize, +slots: N.Big, +block_log: U32) -> Table:
  match fits:
    case False{}: Table{T, "table: data and random coordinates exceed the code's length"}
    case True{}: table.sized(B.size_recorded_table(s, T, slots, block_log), T)

# derive_table
def derive_table(+f: Fr.Frame, +s: C.Setting) -> Table:
  Fr.Frame{_, slots, _, _, _, _, _, b, n, i, m, w} = f
  +code = mk_code("table", n, big(i), big(m), False{})
  +T = mk_table(code, b, C.Setting.samples(s))
  table.if(C.big_le(C.CodeSize.dim(s, code), C.CodeSize.n(code)), s, T, big(slots), w)

type Derived is Data:
  Derived{set: C.Setting, link: Sizes, last: Sizes, table: B.TableSize, why: String}

def derive.table.if(ok: Bool, +s: C.Setting, +f: Fr.Frame, +link: Sizes, +last: Sizes, +why: String) -> Derived:
  match ok:
    case False{}:
      Derived{s, link, last, mk_table(B.cs_none(), 0, 0), why}
    case True{}:
      +T = derive_table(f, s)
      Derived{s, link, last, tb_T(T), tb_why(T)}

def derive.last.if(ok: Bool, +s: C.Setting, +f: Fr.Frame, +link: Sizes, +last: Sizes, +why: String) -> Derived:
  match ok:
    case False{}:
      Derived{s, link, Sizes{sz_g(last), [], []}, mk_table(B.cs_none(), 0, 0), why}
    case True{}:
      +o = solve_test(s, C.ScopeRequest{}, group_line(f, 0n), last)
      derive.table.if(String.is_empty(out_why(o)), s, f, link, out_x(o), out_why(o))

def derive.last(o: Out, +s: C.Setting, +f: Fr.Frame, +fs: FrameShape) -> Derived:
  Out{+x, +why} = o
  FrameShape{_, k, _, _, _, _, _} = fs
  derive.last.if(String.is_empty(why), s, f, x, Sizes{as_last(sz_g(x), k), sz_t(x), []}, why)

# derive
def derive(+f: Fr.Frame, +fs: FrameShape) -> Derived:
  FrameShape{+k, _, cube, slots, messages, rows, _} = fs
  +s = setting_of(f)
  +g = with_slots(shape_of("link", group_line(f, 0n), k, False{}), slots)
  +load = B.mk_load(B.u32_max(B.stage_cube_bits(g), cube), messages, rows)
  +sv = B.solve_group(s, C.ScopeRequest{}, load, g)
  derive.last(Out{Sizes{B.sv_g(sv), B.sv_t(sv), []}, B.sv_why(sv)}, s, f, fs)

# --- iop/foldeq.h: the table's shape

# code_ok (blocks/code/code.h), for a field-2 table: log n from 1 to 60, a dimension within one coset.
def code_ok(+c: C.CodeSize) -> Bool:
  C.CodeSize{_, +log_n, +ell, +r, _} = c
  +n = N.Big.two_to(log_n)
  +dim = add(ell, r)
  U32.is_ge(log_n, 1) && U32.is_le(log_n, 60) && Bool.not(C.big_zero(ell)) && C.big_le(ell, n) && C.big_le(r, n) &&
    C.big_le(dim, n) && C.big_le(dim, N.Big.two_to(Bool.pick(U32, U32.is_lt(log_n, 32), log_n, 32)))

# index_fault on the IndexShape that lin_sized and link_sized make: pads are E_DEGREE (3) entries
# for each answer.
def index_fault(+s: C.Setting, +T: B.TableSize) -> String:
  B.TableSize{+code, v, +answers, _} = T
  +salt = B.set_salt_bytes(s)
  Bool.pick(String, Bool.not(code_ok(code)), "the table's numbers are not a code",
    Bool.pick(String, U32.is_gt(v, 40), "the table has too many rows",
      Bool.pick(String, C.big_le(B.cs_ell(code), big(U32.mul(3, answers))), "a row has no room beside its pads",
        Bool.pick(String, U32.is_lt(salt, 40) || U32.is_gt(salt, 64) || U32.is_ne(U32.and(salt, 7), 0), "the leaves of the table's tree have no admitted salt",
          Bool.pick(String, U32.is_zero(answers), "the table's number of answers is below 1", "")))))

# FoldeqShape::entries: the table row's message rounded up to a multiple of 2^log_r, then its tail.
def entries(+code: C.CodeSize) -> N.Big:
  +step = N.Big.two_to(C.ceil_log2(B.cs_r(code)))
  add(mul(ceil_div(B.cs_ell(code), step), step), B.cs_r(code))

# --- lin_frame.h

# lin_rows_of
def lin_rows_of(+entries: N.Big, +ell: N.Big, +rows_high: Bool) -> N.Big:
  +rows = ceil_div(entries, ell)
  Bool.pick(N.Big, rows_high, rows, B.pow2_at_least(rows))

# An oracle message's main and mask rows.
type Rows is Data:
  Rows{main: N.Big, mask: N.Big}

def mk_rows(+main: N.Big, +mask: N.Big) -> Rows:
  Rows{main, mask}

def bits.sum(xs: List<&2, Rows>, +main: N.Big, +mask: N.Big) -> Rows:
  match xs:
    case []: Rows{main, mask}
    case Rows{+a, +z} <> rest:
      bits.sum(rest, add(main, Bool.pick(N.Big, C.big_zero(a), [], B.pow2_at_least(a))),
        add(mask, Bool.pick(N.Big, C.big_zero(z), [], B.pow2_at_least(z))))

# lin_group_bits: (k, h)
def lin_group_bits.of(r: Rows) -> U32 & U32:
  Rows{main, mask} = r
  +h = C.ceil_log2(mask)
  (B.u32_max(B.u32_max(C.ceil_log2(main), h), 1), h)

def lin_group_bits(+xs: List<&2, Rows>) -> U32 & U32:
  lin_group_bits.of(bits.sum(xs, [], []))

def group_shape.of(kh: U32 & U32, +name: String, +l: Line) -> B.GroupSize:
  (k, h) = kh
  with_h(shape_of(name, l, k, True{}), h)

def group_shape(+name: String, +l: Line, +xs: List<&2, Rows>) -> B.GroupSize:
  group_shape.of(lin_group_bits(xs), name, l)

# LinLines (rows_high, masks_ahead, masks_ride at their defaults, true: only rows_high is read here).
type LinLines is Data:
  LinLines{k_lo: U32, matrix_rows: N.Big, folded: Line, omega: Line, own: Line, requests: N.Big,
    input_mask_rows: N.Big, one_time: Bool, columns_elsewhere: N.Big}

# lin_lines
def lin_lines(+f: Fr.Frame, +index_rows: N.Big, +one_time: Bool) -> LinLines:
  Fr.Frame{_, slots, _, _, _, _, _, b, _, _, _, w} = f
  +o = Bool.pick(Nat, one_time, 4n, 1n)
  LinLines{U32.sub(w, b), index_rows, group_line(f, o), group_line(f, Nat.add(o, 1n)), group_line(f, Nat.add(o, 2n)),
    Bool.pick(N.Big, one_time, [1], big(slots)), [1], one_time, []}

def with_input_mask_rows(L: LinLines, +n: N.Big) -> LinLines:
  LinLines{a, b, c, d, e, f, _, h, i} = L
  LinLines{a, b, c, d, e, f, n, h, i}

# LinSized, as far as sizing goes: the three groups' sizes, the columns a batch draws, the batches
# a table allows.
type LinSized is Data:
  LinSized{folded: Sizes, omega: Sizes, own: Sizes, columns: N.Big, batches: N.Big, why: String}

def lin.refused(+why: String) -> LinSized:
  +g = B.GroupSize.make("", B.cs_none(), B.cs_none(), 0, 0)
  LinSized{no_sizes(g), no_sizes(g), no_sizes(g), [], [], why}

# One sizing of the joint iteration: `size` in lin_sized.
type Sized1 is Data:
  Sized1{x: Sizes, serves: Bool, why: String}

def size.more(serves: Bool, +s: C.Setting, +scope: C.Scope, +g: B.GroupSize, +tg: B.GroupSize, +load: B.GroupLoad, +margin: N.Bound) -> N.Big:
  match serves:
    case False{}: B.positions_from_below(s, scope, g, load, margin)
    case True{}: B.scope_positions(s, scope, B.px_agree(B.a_at(B.analysis(s, tg))), margin)

def size.if(fits: Bool, +s: C.Setting, +scope: C.Scope, +shape: B.GroupSize, +g: B.GroupSize, +rows: N.Big, +prev: Sizes, +margin: N.Bound) -> Sized1:
  match fits:
    case False{}:
      Sized1{prev, False{}, B.g_name(shape) ++ ": message and random coordinates exceed the code's length"}
    case True{}:
      +load = B.mk_load(B.stage_cube_bits(g), [2], rows)
      +tg = B.size_group(s, scope, g, load)
      +serves = B.group_holds(s, scope, tg, load)
      +more = size.more(serves, s, scope, g, tg, load, margin)
      +t = C.big_max(sz_t(prev), more)
      Sized1{Sizes{tg, t, []}, serves, Bool.pick(String, C.big_zero(more),
        B.g_name(shape) ++ ": no distance under its rule, or no number of positions, holds the group's rounds at the target", "")}

def size(+s: C.Setting, +scope: C.Scope, +shape: B.GroupSize, +main_draws: N.Big, +mask_draws: N.Big, +rows: N.Big, +prev: Sizes) -> Sized1:
  +r_main = C.tail_for(s, main_draws)
  +r_mask = C.tail_for(s, mask_draws)
  +g = B.g_with_codes(shape, B.cs_with_r(B.g_main(shape), r_main), B.cs_with_r(B.g_mask(shape), r_mask))
  +margin = N.Bound.of_real(B.two_to(U32.sub(U32.sub(0, B.set_target(s)), 30)))
  size.if(B.turn.fits(s, g), s, scope, shape, g, rows, prev, margin)

# The joint iteration's state: each group's sizes and `group_holds` result, and why it stopped.
type LState is Data:
  LState{f: Sized1, o: Sized1, w: Sized1, why: String}

def ls_why(x: LState) -> String:
  LState{_, _, _, w} = x
  w

def s1_x(a: Sized1) -> Sizes:
  Sized1{x, _, _} = a
  x

def s1_serves(x: Sized1) -> Bool:
  Sized1{_, s, _} = x
  s

def s1_why(x: Sized1) -> String:
  Sized1{_, _, w} = x
  w

# The shapes and numbers that stay fixed through the iteration.
type LFixed is Data:
  LFixed{s: C.Setting, shared: C.Scope, request: C.Scope, split: Bool, requests: N.Big, columns: N.Big,
    fs: B.GroupSize, os: B.GroupSize, ws: B.GroupSize, fault: String}

def lin.omega(split: Bool, +x: LFixed, +omega_draws: N.Big, +ab: N.Big, +prev: Sized1) -> Sized1:
  match split:
    case False{}: prev
    case True{}:
      LFixed{s, shared, _, _, _, _, _, os, _, _} = x
      +n = big(C.Setting.samples(s))
      size(s, shared, os, omega_draws, ab, add([1], mul([2], n)), s1_x(prev))

def lin.own(ok: Bool, +x: LFixed, +omega_draws: N.Big, +c: N.Big, +f: Sized1, +o: Sized1, +w: Sized1) -> LState:
  match ok:
    case False{}: LState{f, o, w, s1_why(f) ++ s1_why(o)}
    case True{}:
      LFixed{s, _, request, _, _, _, _, _, ws, _} = x
      +n = big(C.Setting.samples(s))
      +w2 = size(s, request, ws, omega_draws, c, add([2], mul([3], n)), s1_x(w))
      LState{f, o, w2, s1_why(w2)}

def lin.after_folded(ok: Bool, +x: LFixed, +omega_draws: N.Big, +ab: N.Big, +c: N.Big, +f: Sized1, +o: Sized1, +w: Sized1) -> LState:
  match ok:
    case False{}: LState{f, o, w, s1_why(f)}
    case True{}:
      LFixed{_, _, _, split, _, _, _, _, _, _} = x
      +o2 = lin.omega(split, x, omega_draws, ab, o)
      lin.own(String.is_empty(s1_why(o2)), x, omega_draws, c, f, o2, w)

# One turn: folded, then omega if split, then own, from the t's of the turn before.
def lin.turn(+x: LFixed, +st: LState) -> LState:
  LFixed{s, shared, _, split, requests, columns, fs, _, _, _} = x
  LState{f, o, w, _} = st
  +a = sz_t(s1_x(f))
  +b = sz_t(s1_x(o))
  +c = sz_t(s1_x(w))
  +n = big(C.Setting.samples(s))
  +omega_draws = add(Bool.pick(N.Big, split, b, a), mul(requests, c))
  +ab = add(a, b)
  +f2 = size(s, shared, fs, Bool.pick(N.Big, split, a, omega_draws), Bool.pick(N.Big, split, ab, a),
    add(add(add(n, columns), [1]), mul([2], n)), s1_x(f))
  lin.after_folded(String.is_empty(s1_why(f2)), x, omega_draws, ab, c, f2, o, w)

def lin.same(+a: LState, +b: LState) -> Bool:
  LState{f, o, w, _} = a
  LState{f2, o2, w2, _} = b
  C.big_eq(sz_t(s1_x(f)), sz_t(s1_x(f2))) && C.big_eq(sz_t(s1_x(o)), sz_t(s1_x(o2))) && C.big_eq(sz_t(s1_x(w)), sz_t(s1_x(w2)))

# The turns: `go` is false once a turn failed or changed nothing; 33 turns at most.
def lin.loop(k: Nat, go: Bool, +x: LFixed, +st: LState) -> LState:
  match k go:
    case _ False{}: st
    case 0n True{}:
      LState{f, o, w, _} = st
      LState{f, o, w, "positions and random coordinates do not settle"}
    case 1n+j True{}:
      +next = lin.turn(x, st)
      +stop = Bool.not(String.is_empty(ls_why(next))) || lin.same(st, next)
      lin.loop(j, Bool.not(stop), x, next)

def lin.serves(+split: Bool, +st: LState) -> String:
  LState{f, o, w, _} = st
  +msg : String = ": no distance under its rule holds the group's rounds at the target"
  Bool.pick(String, Bool.not(s1_serves(f)), B.g_name(sz_g(s1_x(f))) ++ msg,
    Bool.pick(String, split && Bool.not(s1_serves(o)), B.g_name(sz_g(s1_x(o))) ++ msg,
      Bool.pick(String, Bool.not(s1_serves(w)), B.g_name(sz_g(s1_x(w))) ++ msg, "")))

def lin.test_omega(split: Bool, +s: C.Setting, +shared: C.Scope, +l: Line, +x: Sizes) -> Out:
  match split:
    case False{}: Out{x, ""}
    case True{}: solve_test(s, shared, l, x)

def lin.tests.own(ok: Bool, +x: LFixed, +L: LinLines, +f: Out, +o: Out, +w: Sizes, +columns: N.Big, +batches: N.Big) -> LinSized:
  match ok:
    case False{}: LinSized{out_x(f), out_x(o), w, columns, batches, out_why(f) ++ out_why(o)}
    case True{}:
      LFixed{s, _, request, _, _, _, _, _, _, +fault} = x
      LinLines{_, _, _, _, own, _, _, _, _} = L
      +r = solve_test(s, request, own, w)
      +why = out_why(r)
      LinSized{out_x(f), out_x(o), out_x(r), columns, batches, Bool.pick(String, String.is_empty(why), fault, why)}

def lin.tests.omega(ok: Bool, +x: LFixed, +L: LinLines, +f: Out, +o: Sizes, +w: Sizes, +columns: N.Big, +batches: N.Big) -> LinSized:
  match ok:
    case False{}: LinSized{out_x(f), o, w, columns, batches, out_why(f)}
    case True{}:
      LFixed{s, shared, _, split, _, _, _, _, _, _} = x
      LinLines{_, _, _, omega, _, _, _, _, _} = L
      +r = lin.test_omega(split, s, shared, omega, o)
      lin.tests.own(String.is_empty(out_why(r)), x, L, f, r, w, columns, batches)

def lin.tests(ok: Bool, +x: LFixed, +L: LinLines, +st: LState, +why: String, +columns: N.Big, +batches: N.Big) -> LinSized:
  match ok:
    case False{}:
      LState{f, o, w, _} = st
      LinSized{s1_x(f), s1_x(o), s1_x(w), columns, batches, why}
    case True{}:
      LFixed{s, shared, _, _, _, _, _, _, _, _} = x
      LinLines{_, _, folded, _, _, _, _, _, _} = L
      LState{f, o, w, _} = st
      +r = solve_test(s, shared, folded, s1_x(f))
      lin.tests.omega(String.is_empty(out_why(r)), x, L, r, s1_x(o), s1_x(w), columns, batches)

def mk_state(+fs: B.GroupSize, +os: B.GroupSize, +ws: B.GroupSize) -> LState:
  LState{Sized1{no_sizes(fs), False{}, ""}, Sized1{no_sizes(os), False{}, ""}, Sized1{no_sizes(ws), False{}, ""}, ""}

def lin.solve(+x: LFixed, +L: LinLines, +columns: N.Big, +batches: N.Big) -> LinSized:
  LFixed{_, _, _, split, _, _, fs, os, ws, _} = x
  +start = mk_state(fs, os, ws)
  +st = lin.loop(33n, True{}, x, start)
  +why = Bool.pick(String, String.is_empty(ls_why(st)), lin.serves(split, st), ls_why(st))
  lin.tests(String.is_empty(why), x, L, st, why, columns, batches)

# The part of LIN's public_fault (blocks/iop/lin.h) that the file's numbers decide: the matrix's
# size, and whether its rows fit the table's rows beside their pads. Its other checks hold by how
# the shapes are made here, or read the codes' layouts (`vector_room`), which are not ported.
def lin.fault(+matrix_rows: N.Big, +k_lo: U32, +v: U32, +ell: N.Big, +answers: U32) -> String:
  +k_row = C.ceil_log2(matrix_rows)
  +plain = N.Big.sub(ell, N.Big.of_u32(U32.mul(3, answers)))
  Bool.pick(String, C.big_zero(matrix_rows) || U32.is_gt(k_lo, 30) || U32.is_gt(k_row, 30) || U32.is_gt(U32.add(k_lo, v), 60),
    "LIN: the matrix has no rows, or too many rows or columns",
    Bool.pick(String, C.big_lt(plain, N.Big.shl(matrix_rows, k_lo)), "LIN: the matrix does not fit the table's rows beside their pads", ""))

def line_name(+one_time: Bool, +g: String) -> String:
  Bool.pick(String, one_time, "once-" ++ g, g)

# The shapes, then the iteration: from `---- shapes ----` on.
def lin.shapes(+s: C.Setting, +L: LinLines, +T: B.TableSize, +split: Bool, +columns: N.Big, +batches: N.Big) -> LinSized:
  LinLines{k_lo, +matrix_rows, +folded, +omega, +own, +requests, +input_mask_rows, +one_time, _} = L
  B.TableSize{+code, v, _, _} = T
  +shared = Bool.pick(C.Scope, one_time, C.ScopeOnce{}, C.ScopeShared{})
  +request = Bool.pick(C.Scope, one_time, C.ScopeOnce{}, C.ScopeRequest{})
  +n = big(C.Setting.samples(s))
  +ell_u = N.Big.two_to(line_log_ell(folded))
  +ell_o = N.Big.two_to(line_log_ell(omega))
  +k_col = U32.add(k_lo, v)
  +cols = N.Big.two_to(k_col)
  +u_rows = lin_rows_of(add(entries(code), n), ell_u, True{})
  +o_rows = lin_rows_of(add(matrix_rows, n), ell_o, True{})
  +w_rows = lin_rows_of(cols, ell_o, True{})
  +w_mask = Bool.pick(N.Big, C.big_lt(N.Big.sub(mul(w_rows, ell_o), cols), n), [1], [])
  +u = mk_rows(u_rows, [])
  +om = mk_rows(o_rows, [])
  +split_mask = mk_rows([], [1])
  +fs = group_shape(line_name(one_time, "folded"), folded, Bool.pick(List<&2, Rows>, split, [u, split_mask], [u, om]))
  +os = group_shape(line_name(one_time, "omega"), omega, [om, split_mask])
  +ws = group_shape(line_name(one_time, "own"), own, [Rows{[], input_mask_rows}, Rows{w_rows, w_mask}, om])
  lin.solve(LFixed{s, shared, request, split, requests, columns, fs, os, ws, lin.fault(matrix_rows, k_lo, v, B.cs_ell(code), C.Setting.samples(s))}, L, columns, batches)

def lin.with_columns(x: LinSized, +columns: N.Big) -> LinSized:
  LinSized{a, b, c, _, _, why} = x
  LinSized{a, b, c, columns, [], why}

def lin.columns.if(none: Bool, clean: Bool, +s: C.Setting, +L: LinLines, +T: B.TableSize, +split: Bool, +columns: N.Big, +batches: N.Big, +fault: String) -> LinSized:
  match none clean:
    case True{} _: lin.refused("table: no number of columns reaches the target")
    case False{} False{}: lin.with_columns(lin.refused("table: " ++ fault), columns)
    case False{} True{}: lin.shapes(s, L, T, split, columns, batches)

def lin.columns(ok: Bool, +s: C.Setting, +L: LinLines, +T: B.TableSize, +split: Bool, +A: B.TableAnalysis) -> LinSized:
  match ok:
    case False{}: lin.refused("table: the distances are not admitted")
    case True{}:
      LinLines{_, _, _, _, _, _, _, +one_time, +elsewhere} = L
      +shared = Bool.pick(C.Scope, one_time, C.ScopeOnce{}, C.ScopeShared{})
      +agree = B.px_agree(Bool.pick(C.Proximity, one_time, B.ta_once(A), B.ta_later(A)))
      +columns = B.scope_positions(s, shared, agree, zero_bound())
      +fault = index_fault(s, T)
      +spent = add(B.scope_positions(s, C.ScopeOnce{}, B.px_agree(B.ta_once(A)), zero_bound()), elsewhere)
      +hp = B.cs_r(B.t_code(T))
      +batches = Bool.pick(N.Big, C.big_lt(spent, hp) && Bool.not(C.big_zero(columns)), P.quot(N.Big.sub(hp, spent), columns), [])
      lin.columns.if(C.big_zero(columns), String.is_empty(fault), s, L, T, split, columns, batches, fault)

def lin.table(fits: Bool, +s: C.Setting, +L: LinLines, +T: B.TableSize, +split: Bool) -> LinSized:
  match fits:
    case False{}: lin.refused("table: data and random coordinates exceed the code's length")
    case True{}:
      +A = B.table_analysis(s, T)
      lin.columns(B.table_admitted(T, A), s, L, T, split, A)

def lin.codes(own_ok: Bool, mask_ok: Bool, +s: C.Setting, +L: LinLines, +T: B.TableSize, +split: Bool) -> LinSized:
  match own_ok mask_ok:
    case False{} _: lin.refused("own: a request's group has Omega's main code")
    case True{} False{}: lin.refused("omega: a split's mask message joins the folded row's group and Omega's: they have one mask code")
    case True{} True{}:
      +code = B.t_code(T)
      lin.table(C.big_le(C.CodeSize.dim(s, code), C.CodeSize.n(code)), s, L, T, split)

# lin_sized, up to the solved stages.
def lin_sized(+s: C.Setting, +L: LinLines, +T: B.TableSize) -> LinSized:
  LinLines{_, _, +folded, +omega, +own, _, _, _, _} = L
  +split = Bool.not(same_code(folded, omega))
  lin.codes(same_code(own, omega), Bool.not(split) || same_mask(folded, omega), s, L, T, split)

# --- link_frame.h

type LinkSized is Data:
  LinkSized{linked: Sizes, columns_first: N.Big, columns_further: N.Big, why: String}

def link.refused(+why: String) -> LinkSized:
  LinkSized{no_sizes(B.GroupSize.make("", B.cs_none(), B.cs_none(), 0, 0)), [], [], why}

def link.with_columns(x: LinkSized, +cf: N.Big, +cfu: N.Big) -> LinkSized:
  LinkSized{l, _, _, why} = x
  LinkSized{l, cf, cfu, why}

def link.solve(+s: C.Setting, +folded: Line, +T: B.TableSize, +cf: N.Big, +cfu: N.Big) -> LinkSized:
  +n = big(C.Setting.samples(s))
  +rows = lin_rows_of(add(entries(B.t_code(T)), n), N.Big.two_to(line_log_ell(folded)), True{})
  +g = shape_of("linked", folded, U32.add(1, C.ceil_log2(rows)), True{})
  +load = B.mk_load(B.stage_cube_bits(g), [2], add(add(add(add(mul([2], n), cf), cfu), [1]), mul([2], n)))
  +o = solve_both(s, C.ScopeOnce{}, folded, load, g)
  LinkSized{out_x(o), cf, cfu, out_why(o)}

def link.columns.if(none: Bool, clean: Bool, +s: C.Setting, +folded: Line, +T: B.TableSize, +cf: N.Big, +cfu: N.Big, +fault: String) -> LinkSized:
  match none clean:
    case True{} _: link.with_columns(link.refused("table: no number of columns reaches the target"), cf, cfu)
    case False{} False{}: link.with_columns(link.refused("table: " ++ fault), cf, cfu)
    case False{} True{}: link.solve(s, folded, T, cf, cfu)

def link.columns(ok: Bool, +s: C.Setting, +folded: Line, +T: B.TableSize, +A: B.TableAnalysis) -> LinkSized:
  match ok:
    case False{}: link.refused("table: the distances are not admitted")
    case True{}:
      +cf = B.scope_positions(s, C.ScopeOnce{}, B.px_agree(B.ta_later(A)), zero_bound())
      +cfu = B.scope_positions(s, C.ScopeOnce{}, B.px_agree(B.ta_once(A)), zero_bound())
      +fault = index_fault(s, T)
      link.columns.if(C.big_zero(cf) || C.big_zero(cfu), String.is_empty(fault), s, folded, T, cf, cfu, fault)

def link.table(fits: Bool, +s: C.Setting, +folded: Line, +T: B.TableSize) -> LinkSized:
  match fits:
    case False{}: link.refused("table: data and random coordinates exceed the code's length")
    case True{}:
      +A = B.table_analysis(s, T)
      link.columns(B.table_admitted(T, A), s, folded, T, A)

def link.same(ok: Bool, +s: C.Setting, +folded: Line, +T: B.TableSize) -> LinkSized:
  match ok:
    case False{}: link.refused("table: the distances belong to another table")
    case True{}:
      +code = B.t_code(T)
      link.table(C.big_le(C.CodeSize.dim(s, code), C.CodeSize.n(code)), s, folded, T)

# link_sized, up to the solved stages, with link_lines: the table's lines and `once-folded`.
def link_sized(+s: C.Setting, +f: Fr.Frame, +T: B.TableSize) -> LinkSized:
  Fr.Frame{_, _, _, _, _, _, _, b, n, i, m, _} = f
  B.TableSize{C.CodeSize{_, tn, ti, tm, _}, tv, _, _} = T
  link.same(U32.is_eq(tn, n) && C.big_eq(ti, big(i)) && C.big_eq(tm, big(m)) && U32.is_eq(tv, b), s, group_line(f, 4n), T)

# --- wf_frame.h

# wf_sized's test on `once-ranges`, from its group bits k, h and batched rows (`wf_rows_batched`).
def wf_test(+s: C.Setting, +f: Fr.Frame, +k: U32, +h: U32, +rows: N.Big) -> Out:
  +l = group_line(f, 7n)
  +g = with_h(shape_of("once-ranges", l, k, False{}), h)
  solve_both(s, C.ScopeOnce{}, l, B.mk_load(B.stage_cube_bits(g), [1], rows), g)

# --- files.h: sized_table

type Sized is Data:
  Sized{set: C.Setting, table: B.TableSize, batch: LinSized, once: LinSized, link: LinkSized, why: String}

def lin_why(x: LinSized) -> String:
  LinSized{_, _, _, _, _, why} = x
  why

def sized.end(+l: LinkSized, +s: C.Setting, +T: B.TableSize, +batch: LinSized, +once: LinSized) -> Sized:
  LinkSized{_, _, _, why} = l
  Sized{s, T, batch, once, l, why}

def sized.link(ok: Bool, +s: C.Setting, +f: Fr.Frame, +T: B.TableSize, +batch: LinSized, +once: LinSized) -> Sized:
  match ok:
    case False{}:
      Sized{s, T, batch, once, link.refused(""), lin_why(once)}
    case True{}:
      sized.end(link_sized(s, f, T), s, T, batch, once)

def sized.after_once(+once: LinSized, +s: C.Setting, +f: Fr.Frame, +T: B.TableSize, +batch: LinSized) -> Sized:
  sized.link(String.is_empty(lin_why(once)), s, f, T, batch, once)

def sized.once(ok: Bool, +s: C.Setting, +f: Fr.Frame, +index_rows: N.Big, +T: B.TableSize, +batch: LinSized) -> Sized:
  match ok:
    case False{}:
      Sized{s, T, batch, lin.refused(""), link.refused(""), lin_why(batch)}
    case True{}:
      sized.after_once(lin_sized(s, lin_lines(f, index_rows, True{}), T), s, f, T, batch)

def sized.after_batch(+batch: LinSized, +s: C.Setting, +f: Fr.Frame, +index_rows: N.Big, +T: B.TableSize) -> Sized:
  sized.once(String.is_empty(lin_why(batch)), s, f, index_rows, T, batch)

def sized.batch(ok: Bool, +s: C.Setting, +f: Fr.Frame, +index_rows: N.Big, +T: Table) -> Sized:
  match ok:
    case False{}: Sized{s, tb_T(T), lin.refused(""), lin.refused(""), link.refused(""), tb_why(T)}
    case True{}:
      sized.after_batch(lin_sized(s, lin_lines(f, index_rows, False{}), tb_T(T)), s, f, index_rows, tb_T(T))

# sized_table: LIN for a batch and as the one-time test, and the LINK proof, for a matrix of
# index_rows rows; each index-mask message has one mask row.
def sized_table(+f: Fr.Frame, +index_rows: N.Big) -> Sized:
  +s = setting_of(f)
  +T = derive_table(f, s)
  sized.batch(String.is_empty(tb_why(T)), s, f, index_rows, T)
