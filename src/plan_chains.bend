import Base
import ./plan_numbers.bend as N
import ./plan_codes.bend as C
import ./plan_plans.bend as P
import ./plan_blocks.bend as B
import ./plan_frames.bend as F
import ./plan_shapes.bend as S
import ./policy_frame.bend as Fr
import ./weight_types.bend as G
import ./hash_bytes.bend as H

# The chains' plans and their parameter bytes: a port of the pinned blocks/frame/files.h
# (add_table_chains, file_key, file_proof), blocks/frame/lin_frame.h (lin_size_of, the LIN chains),
# blocks/iop/context.h (lay_trees, tree_sizes), blocks/iop/iopp.h (iopp_stages), blocks/iop/lin.h
# (LinShape, its oracle messages) and blocks/chain/public.h (Binder: the parameter bytes). Each def
# names the C++ it ports. The bytes are compared with the bundled parameter files by
# `make plan-chains-check`.

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def none_id() -> U32:
  4294967295

# --- iopp.h: Codes and iopp_stages

type Code is Data:
  Code{log_n: U32, ell: N.Big, r: N.Big}

type Codes is Data:
  Codes{base: List<&2, Code>, mask: List<&2, Code>}

def code_of(c: C.CodeSize) -> Code:
  C.CodeSize{_, l, e, r, _} = c
  Code{l, e, r}

def code_eq(a: Code, b: Code) -> Bool:
  Code{al, ae, ar} = a
  Code{bl, be, br} = b
  U32.is_eq(al, bl) && C.big_eq(ae, be) && C.big_eq(ar, br)

def code_at(xs: List<&2, Code>, +i: U32) -> Code:
  match xs:
    case []: Code{0, [], []}
    case +x <> rest: Bool.pick(Code, U32.is_zero(i), x, code_at(rest, U32.sub(i, 1)))

def code_log_n(c: Code) -> U32:
  Code{l, _, _} = c
  l

def code_ell(c: Code) -> N.Big:
  Code{_, e, _} = c
  e

def codes_base(c: Codes) -> List<&2, Code>:
  Codes{b, _} = c
  b

def codes_mask(c: Codes) -> List<&2, Code>:
  Codes{_, m} = c
  m

def find_code(xs: List<&2, Code>, +c: Code, +i: U32) -> U32:
  match xs:
    case []: i
    case +x <> rest: Bool.pick(U32, code_eq(x, c), i, find_code(rest, c, U32.add(i, 1)))

type Placed is Data:
  Placed{list: List<&2, Code>, id: U32}

def placed_list(p: Placed) -> List<&2, Code>:
  Placed{l, _} = p
  l

def placed_id(p: Placed) -> U32:
  Placed{_, i} = p
  i

# `place` in iopp_stages: the code's number, added at the end if new.
def place(+xs: List<&2, Code>, +c: Code) -> Placed:
  +i = find_code(xs, c, 0)
  +n = U32.from_nat(List.length(&2, Code, xs))
  Placed{Bool.pick(List<&2, Code>, U32.is_eq(i, n), List.append(&2, Code, xs, [c]), xs), i}

type IoppStage is Data:
  IoppStage{code: U32, mask_code: U32, k: U32, h: U32}

type Staged is Data:
  Staged{st: List<&2, IoppStage>, codes: Codes}

def staged_st(x: Staged) -> List<&2, IoppStage>:
  Staged{s, _} = x
  s

def staged_codes(x: Staged) -> Codes:
  Staged{_, c} = x
  c

def mk_stage(+code: U32, +mask: U32, +k: U32, +h: U32) -> IoppStage:
  IoppStage{code, mask, k, h}

def iopp_stages.go(xs: List<&2, B.Stage>, +codes: Codes, +acc: List<&2, IoppStage>) -> Staged:
  match xs:
    case []: Staged{List.reverse(&2, IoppStage, acc), codes}
    case x <> rest:
      +g = B.st_g(x)
      +pb = place(codes_base(codes), code_of(B.g_main(g)))
      +pm = place(codes_mask(codes), code_of(B.g_mask(g)))
      iopp_stages.go(rest, Codes{placed_list(pb), placed_list(pm)}, mk_stage(placed_id(pb), placed_id(pm), B.g_k(g), B.g_h(g)) <> acc)

# iopp_stages
def iopp_stages(+xs: List<&2, B.Stage>, +codes: Codes) -> Staged:
  iopp_stages.go(xs, codes, [])

def st_first(xs: List<&2, IoppStage>) -> IoppStage:
  match xs:
    case []: IoppStage{none_id(), none_id(), 0, 0}
    case x <> _: x

def is_code(s: IoppStage) -> U32:
  IoppStage{c, _, _, _} = s
  c

def is_mask(s: IoppStage) -> U32:
  IoppStage{_, m, _, _} = s
  m

def is_h(s: IoppStage) -> U32:
  IoppStage{_, _, _, h} = s
  h

# --- relation.h, context.h: oracle messages and their trees

# OracleShape (main_deg, mask_code and answers default to 1, 0 and 1 in C++).
type OShape is Data:
  OShape{name: String, code: U32, mask_code: U32, main_rows: N.Big, main_deg: U32, mask_rows: N.Big, answers: U32}

type Notice is Data:
  Notice{shape: OShape, leaf: U32}

def mk_shape(+name: String, +code: U32, +mask_code: U32, +main_rows: N.Big, +main_deg: U32, +mask_rows: N.Big, +answers: U32) -> OShape:
  OShape{name, code, mask_code, main_rows, main_deg, mask_rows, answers}

def mk_notice(+o: OShape, +leaf: U32) -> Notice:
  Notice{o, leaf}

def no_shape() -> OShape:
  OShape{"", none_id(), 0, [], 1, [], 1}

def o_main(o: OShape) -> N.Big:
  OShape{_, _, _, m, _, _, _} = o
  m

def o_mask(o: OShape) -> N.Big:
  OShape{_, _, _, _, _, m, _} = o
  m

def o_code(o: OShape) -> U32:
  OShape{_, c, _, _, _, _, _} = o
  c

def o_mask_code(o: OShape) -> U32:
  OShape{_, _, c, _, _, _, _} = o
  c

def n_shape(n: Notice) -> OShape:
  Notice{o, _} = n
  o

def n_leaf(n: Notice) -> U32:
  Notice{_, l} = n
  l

def n_main(n: Notice) -> Bool:
  Bool.not(C.big_zero(o_main(n_shape(n))))

def n_log_n(+codes: Codes, n: Notice) -> U32:
  code_log_n(code_at(codes_base(codes), o_code(n_shape(n))))

# A tree of lay_trees: its leaf class, whether it has main rows, and their log_n.
type TKey is Data:
  TKey{leaf: U32, main: Bool, log_n: U32}

def key_fits(+k: TKey, +n: Notice, +codes: Codes) -> Bool:
  TKey{l, m, g} = k
  match m:
    case True{}: U32.is_eq(l, n_leaf(n)) && (Bool.not(n_main(n)) || U32.is_eq(g, n_log_n(codes, n)))
    case False{}: U32.is_eq(l, n_leaf(n)) && Bool.not(n_main(n))

def find_key(ks: List<&2, TKey>, +n: Notice, +codes: Codes, +i: U32) -> U32:
  match ks:
    case []: i
    case +k <> rest: Bool.pick(U32, key_fits(k, n, codes), i, find_key(rest, n, codes, U32.add(i, 1)))

def mk_key(+n: Notice, +codes: Codes) -> TKey:
  TKey{n_leaf(n), n_main(n), Bool.pick(U32, n_main(n), n_log_n(codes, n), 0)}

# One pass of lay_trees: the oracle messages with main rows (main) or without.
def keys.pass(ns: List<&2, Notice>, +main: Bool, +codes: Codes, +ks: List<&2, TKey>) -> List<&2, TKey>:
  match ns:
    case []: ks
    case +n <> rest:
      +new = Bool.not(Bool.xor(n_main(n), main)) && U32.is_eq(find_key(ks, n, codes, 0), U32.from_nat(List.length(&2, TKey, ks)))
      keys.pass(rest, main, codes, Bool.pick(List<&2, TKey>, new, List.append(&2, TKey, ks, [mk_key(n, codes)]), ks))

# One tree's sizes, from the oracle messages that lay_trees puts into it.
type TAcc is Data:
  TAcc{name: String, main_w: N.Big, mask_w: N.Big, zk: U32, has_main: Bool, log_n: U32, one: Bool}

def tacc.add_shape(+a: TAcc, o: OShape, +codes: Codes) -> TAcc:
  TAcc{+name, +mw, +kw, +zk, +hm, +ln, +one} = a
  OShape{+nm, _, +mc, +mr, +md, +kr, +ans} = o
  +zl = code_log_n(code_at(codes_mask(codes), mc))
  TAcc{Bool.pick(String, String.is_empty(name), "tree of " ++ nm, name ++ "; " ++ nm), N.Big.add(mw, N.Big.mul(mr, big(md))),
    N.Big.add(kw, N.Big.mul(kr, [3])), Bool.pick(U32, C.big_zero(kr), zk, zl), hm, ln, one || U32.is_zero(ans)}

def tacc.fold(ns: List<&2, Notice>, +ks: List<&2, TKey>, +i: U32, +codes: Codes, +a: TAcc) -> TAcc:
  match ns:
    case []: a
    case +n <> rest: tacc.fold(rest, ks, i, codes, Bool.pick(TAcc, U32.is_eq(find_key(ks, n, codes, 0), i), tacc.add_shape(a, n_shape(n), codes), a))

def tacc.tree(a: TAcc) -> B.TreeSize:
  TAcc{name, mw, kw, zk, hm, ln, one} = a
  B.TreeSize{name, Bool.pick(U32, hm, ln, zk), N.Big.mul(N.Big.add(mw, kw), [8]), one, [], False{}}

def trees.go(ks: List<&2, TKey>, +all: List<&2, TKey>, +ns: List<&2, Notice>, +codes: Codes, +i: U32) -> List<&2, B.TreeSize>:
  match ks:
    case []: []
    case TKey{_, m, l} <> rest:
      tacc.tree(tacc.fold(ns, all, i, codes, TAcc{"", [], [], 0, m, l, False{}})) <> trees.go(rest, all, ns, codes, U32.add(i, 1))

# tree_sizes (with lay_trees): one TreeSize per tree, those with main rows first.
def tree_sizes(+codes: Codes, +ns: List<&2, Notice>) -> List<&2, B.TreeSize>:
  +ks = keys.pass(ns, False{}, codes, keys.pass(ns, True{}, codes, []))
  trees.go(ks, ks, ns, codes, 0)

def tree_count(+codes: Codes, +ns: List<&2, Notice>) -> U32:
  U32.from_nat(List.length(&2, B.TreeSize, tree_sizes(codes, ns)))

# Send::cube(codes, shape).bits
def cube_bits(+codes: Codes, o: OShape) -> U32:
  OShape{_, +code, +mc, +mr, _, +kr, _} = o
  +me = code_ell(code_at(codes_base(codes), code))
  +ke = code_ell(code_at(codes_mask(codes), mc))
  +hm = Bool.not(C.big_zero(mr))
  +hk = Bool.not(C.big_zero(kr))
  +mb = Bool.pick(U32, hm, U32.add(C.ceil_log2(mr), C.ceil_log2(me)), 0)
  +kb = Bool.pick(U32, hk, U32.add(C.ceil_log2(kr), C.ceil_log2(ke)), 0)
  Bool.pick(U32, hm && hk, U32.add(U32.max(mb, kb), 1), U32.add(mb, kb))

# fold_mask_notice(lin_fold_shape(test, leaf))
def fold_mask_notice(+test: List<&2, IoppStage>, +leaf: U32) -> Notice:
  +f = st_first(test)
  Notice{OShape{"fold mask", none_id(), is_mask(f), [], 1, N.Big.two_to(is_h(f)), 0}, leaf}

# --- lin.h: LinShape, as lin_sized builds it

type LinShape is Data:
  LinShape{index: Code, v: U32, answers: U32, salt_bytes: U32, u: OShape, columns: N.Big, k_lo: U32, matrix_rows: N.Big,
    omega: OShape, w: OShape, shared_split: OShape, input: OShape, test_u: List<&2, IoppStage>, test_omega: List<&2, IoppStage>,
    test_own: List<&2, IoppStage>, shared_mask_code: U32, own_mask_code: U32}

def ls_u(x: LinShape) -> OShape:
  LinShape{_, _, _, _, u, _, _, _, _, _, _, _, _, _, _, _, _} = x
  u

def ls_omega(x: LinShape) -> OShape:
  LinShape{_, _, _, _, _, _, _, _, o, _, _, _, _, _, _, _, _} = x
  o

def ls_w(x: LinShape) -> OShape:
  LinShape{_, _, _, _, _, _, _, _, _, w, _, _, _, _, _, _, _} = x
  w

def ls_split(x: LinShape) -> OShape:
  LinShape{_, _, _, _, _, _, _, _, _, _, s, _, _, _, _, _, _} = x
  s

def ls_input(x: LinShape) -> OShape:
  LinShape{_, _, _, _, _, _, _, _, _, _, _, i, _, _, _, _, _} = x
  i

def ls_test_u(x: LinShape) -> List<&2, IoppStage>:
  LinShape{_, _, _, _, _, _, _, _, _, _, _, _, t, _, _, _, _} = x
  t

def ls_test_omega(x: LinShape) -> List<&2, IoppStage>:
  LinShape{_, _, _, _, _, _, _, _, _, _, _, _, _, t, _, _, _} = x
  t

def ls_test_own(x: LinShape) -> List<&2, IoppStage>:
  LinShape{_, _, _, _, _, _, _, _, _, _, _, _, _, _, t, _, _} = x
  t

def ls_k_row(x: LinShape) -> U32:
  LinShape{_, _, _, _, _, _, _, m, _, _, _, _, _, _, _, _, _} = x
  C.ceil_log2(m)

def ls_k_lo(x: LinShape) -> U32:
  LinShape{_, _, _, _, _, _, k, _, _, _, _, _, _, _, _, _, _} = x
  k

def ls_columns(x: LinShape) -> N.Big:
  LinShape{_, _, _, _, _, c, _, _, _, _, _, _, _, _, _, _, _} = x
  c

def ls_answers(x: LinShape) -> U32:
  LinShape{_, _, a, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = x
  a

# LinShape::shared_split_needed
def ls_split_needed(+x: LinShape) -> Bool:
  U32.is_ne(o_code(ls_u(x)), o_code(ls_omega(x)))

# lin_rows_of(entries, 2^log_ell, rows_high = true)
def rows_of(+entries: N.Big, +log_ell: U32) -> N.Big:
  N.Big.shr(N.Big.add(entries, N.Big.sub(N.Big.two_to(log_ell), [1])), log_ell)

def line_log_ell(+L: F.Line) -> U32:
  F.line_log_ell(L)

def lin_line(+f: Fr.Frame, +one_time: Bool, +i: Nat) -> F.Line:
  F.group_line(f, Nat.add(Bool.pick(Nat, one_time, 4n, 1n), i))

type LinBuilt is Data:
  LinBuilt{S: LinShape, codes: Codes}

def lb_S(x: LinBuilt) -> LinShape:
  LinBuilt{s, _} = x
  s

def lb_codes(x: LinBuilt) -> Codes:
  LinBuilt{_, c} = x
  c

def lin_shape.mk(+s: C.Setting, +f: Fr.Frame, +T: B.TableSize, +one_time: Bool, +matrix_rows: N.Big, +input_rows: N.Big, +columns: N.Big,
    +tu: List<&2, IoppStage>, +tom: List<&2, IoppStage>, +to: List<&2, IoppStage>, +codes: Codes) -> LinBuilt:
  Fr.Frame{_, _, _, _, _, _, _, +b, _, _, _, +blk} = f
  +ic = B.t_code(T)
  +n = C.Setting.samples(s)
  +k_lo = U32.sub(blk, b)
  +lr = C.ceil_log2(B.cs_r(ic))
  +entries = N.Big.add(N.Big.shl(rows_of(B.cs_ell(ic), lr), lr), B.cs_r(ic))
  +lo = line_log_ell(lin_line(f, one_time, 1n))
  +cols = N.Big.two_to(U32.add(k_lo, B.t_v(T)))
  +w_main = rows_of(cols, lo)
  +w_mask = Bool.pick(N.Big, C.big_lt(N.Big.sub(N.Big.shl(w_main, lo), cols), big(n)), [1], [])
  +u = mk_shape("the folded row", is_code(st_first(tu)), 0, rows_of(N.Big.add(entries, big(n)), line_log_ell(lin_line(f, one_time, 0n))), 3, [], n)
  +om = mk_shape("Omega", is_code(st_first(to)), 0, rows_of(N.Big.add(matrix_rows, big(n)), lo), 3, [], n)
  +w = mk_shape("W", is_code(st_first(to)), is_mask(st_first(to)), w_main, 3, w_mask, n)
  +sp = mk_shape("the mask of the split between Omega and the folded row", none_id(), is_mask(st_first(tu)), [], 3, [1], n)
  +inp = mk_shape("a request's masks", none_id(), is_mask(st_first(to)), [], 3, input_rows, n)
  LinBuilt{LinShape{code_of(ic), B.t_v(T), n, B.set_salt_bytes(s), u, columns, k_lo, matrix_rows, om, w, sp, inp, tu, tom, to,
    is_mask(st_first(tu)), is_mask(st_first(to))}, codes}

# The shapes and codes of lin_sized's "shapes" and "codes and stages" steps, from its sizes.
# shortcut: rows_high, masks_ahead and masks_ride at their defaults (true), as lin_lines leaves them; a frame line for them would need them here.
def lin_shape(+s: C.Setting, +f: Fr.Frame, +T: B.TableSize, +one_time: Bool, +matrix_rows: N.Big, +input_rows: N.Big, +x: F.LinSized, +codes: Codes) -> LinBuilt:
  F.LinSized{+folded, +omega, +own, +columns, _, _} = x
  +a = iopp_stages(F.sz_stages(folded), codes)
  +split = Bool.not(List.is_empty(&2, B.Stage, F.sz_stages(omega)))
  +b2 = Bool.pick(Staged, split, iopp_stages(F.sz_stages(omega), staged_codes(a)), Staged{[], staged_codes(a)})
  +c = iopp_stages(F.sz_stages(own), staged_codes(b2))
  lin_shape.mk(s, f, T, one_time, matrix_rows, input_rows, columns, staged_st(a), staged_st(b2), staged_st(c), staged_codes(c))

# lin_message_w, lin_message_u, lin_message_omega (masks_ahead; a request's split never needed: W has Omega's code)
def lin_message_w(+S: LinShape) -> List<&2, Notice>:
  [mk_notice(ls_w(S), 0), fold_mask_notice(ls_test_own(S), 0)]

def lin_message_u(+S: LinShape) -> List<&2, Notice>:
  [mk_notice(ls_u(S), 0), fold_mask_notice(ls_test_u(S), 0)]

def lin_message_omega(+S: LinShape) -> List<&2, Notice>:
  Bool.pick(List<&2, Notice>, ls_split_needed(S), [mk_notice(ls_omega(S), 1), mk_notice(ls_split(S), 2)], [mk_notice(ls_omega(S), 1)])

# --- lin_frame.h: LIN's share of the chains

def stages_g0(xs: List<&2, B.Stage>) -> B.GroupSize:
  match xs:
    case []: B.GroupSize.make("", B.cs_none(), B.cs_none(), 0, 0)
    case x <> _: B.st_g(x)

def g0(+x: F.Sizes) -> B.GroupSize:
  stages_g0(F.sz_stages(x))

def mk_sample(+bits: U32, +gs: List<&2, B.GroupSize>) -> B.SampleSize:
  B.SampleSize{bits, gs}

# lin_size_of
def lin_size_of(+codes: Codes, +S: LinShape, +x: F.LinSized, +instances: N.Big, +one_time: Bool) -> B.LinSize:
  F.LinSized{+folded, +omega, +own, _, _, _} = x
  +split = ls_split_needed(S)
  +around = Bool.pick(B.GroupSize, split, g0(omega), g0(folded))
  +beside = Bool.pick(List<&2, B.SampleSize>, split, [mk_sample(cube_bits(codes, ls_split(S)), [g0(folded), g0(omega)])], [])
  B.LinSize{mk_sample(cube_bits(codes, ls_w(S)), [g0(own)]), mk_sample(cube_bits(codes, ls_u(S)), [g0(folded)]),
    mk_sample(cube_bits(codes, ls_omega(S)), [around, g0(own)]), instances, ls_k_lo(S), ls_k_row(S), [], beside, one_time,
    tree_count(codes, lin_message_w(S)), tree_count(codes, lin_message_u(S)), tree_count(codes, lin_message_omega(S))}

def nth_tree(xs: List<&2, B.TreeSize>, +i: U32) -> B.TreeSize:
  match xs:
    case []: B.TreeSize.make("", 0, [])
    case +x <> rest: Bool.pick(B.TreeSize, U32.is_zero(i), x, nth_tree(rest, U32.sub(i, 1)))

def from_another_chain(t: B.TreeSize) -> B.TreeSize:
  B.TreeSize{n, l, b, o, k, _} = t
  B.TreeSize{n, l, b, o, k, True{}}

def lin_plan_shared.tests(split: Bool, +d: P.Draft, +x: F.LinSized, +trees: List<&2, B.TreeSize>, +with_omega: List<&2, B.TreeSize>, +rows: N.Big, +n: N.Big) -> P.Draft:
  match split:
    case True{}:
      F.LinSized{+folded, +omega, _, _, _, _} = x
      +d2 = B.plan_iopp(B.plan_split(d, "Omega against the folded row"), "folded row", F.sz_stages(folded),
        List.append(&2, B.TreeSize, trees, [nth_tree(with_omega, 1)]), rows, 0, True{})
      B.plan_iopp(d2, "Omega", F.sz_stages(omega), with_omega, N.Big.add([1], N.Big.mul([2], n)), 1, True{})
    case False{}:
      F.LinSized{+folded, _, _, _, _, _} = x
      B.plan_iopp(d, "folded row and Omega", F.sz_stages(folded), List.append(&2, B.TreeSize, trees, [nth_tree(with_omega, 0)]), rows, 0, True{})

def lin_plan_shared.after(laid: B.Laid, +codes: Codes, +S: LinShape, +x: F.LinSized) -> P.Draft:
  B.Laid{+d, +nu, _} = laid
  +n = big(C.Setting.samples(P.Draft.set(d)))
  +rows = N.Big.add(N.Big.add(N.Big.add(big(ls_answers(S)), nu), [1]), N.Big.mul([2], n))
  lin_plan_shared.tests(ls_split_needed(S), d, x, tree_sizes(codes, lin_message_u(S)), tree_sizes(codes, lin_message_omega(S)), rows, n)

# lin_plan_shared
def lin_plan_shared(+d: P.Draft, +codes: Codes, +S: LinShape, +x: F.LinSized, +T: B.TableSize, +instances: N.Big, +one_time: Bool, +table_tree: B.TreeSize) -> P.Draft:
  lin_plan_shared.after(B.plan_lin_shared(d, "table", T, lin_size_of(codes, S, x, instances, one_time), table_tree), codes, S, x)

# lin_plan_second
def lin_plan_second(+d: P.Draft, +codes: Codes, +S: LinShape, +x: F.LinSized, +input_trees: List<&2, B.TreeSize>) -> P.Draft:
  F.LinSized{_, _, +own, _, _, _} = x
  +n = big(C.Setting.samples(P.Draft.set(d)))
  +omega = from_another_chain(nth_tree(tree_sizes(codes, lin_message_omega(S)), 0))
  +trees = List.append(&2, B.TreeSize, List.append(&2, B.TreeSize, input_trees, tree_sizes(codes, lin_message_w(S))), [omega])
  B.plan_iopp(d, "a request's own test", F.sz_stages(own), trees, N.Big.add([2], N.Big.mul([3], n)), 0, True{})

# --- files.h: new_chain, table_tree_of, add_table_chains

def set_f_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, f, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = s
  f

def set_position_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, _, _, _, p, _, _, _, _, _, _, _, _, _} = s
  p

def new_chain(+s: C.Setting, +scope: C.Scope) -> P.Draft:
  P.Draft.begin_scope(P.Draft.new(s, "proof"), scope)

def table_tree_of(+s: C.Setting, +f: Fr.Frame) -> B.TreeSize:
  Fr.Frame{_, _, _, _, _, _, _, +b, +n, _, _, _} = f
  B.TreeSize.make("table", n, N.Big.shl(big(set_f_bytes(s)), b))

# add_table_chains: the shared chain and the second chain.
def shared_chain(+s: C.Setting, +f: Fr.Frame, +T: B.TableSize, +codes: Codes, +S: LinShape, +x: F.LinSized, +one_time: Bool) -> P.Planned:
  Fr.Frame{_, +slots, _, _, _, _, _, _, _, _, _, _} = f
  +scope = Bool.pick(C.Scope, one_time, C.ScopeOnce{}, C.ScopeShared{})
  +instances = Bool.pick(N.Big, one_time, [1], big(slots))
  +d = B.plan_chain_start(new_chain(s, scope), "shared chain", False{})
  P.Draft.finish(B.plan_seal(lin_plan_shared(d, codes, S, x, T, instances, one_time, table_tree_of(s, f)), "shared chain"))

def second_chain(+s: C.Setting, +codes: Codes, +S: LinShape, +x: F.LinSized, +one_time: Bool) -> P.Planned:
  +scope = Bool.pick(C.Scope, one_time, C.ScopeOnce{}, C.ScopeRequest{})
  +d = B.plan_chain_start(new_chain(s, scope), "second chain", True{})
  P.Draft.finish(lin_plan_second(d, codes, S, x, tree_sizes(codes, [mk_notice(ls_input(S), 0)])))

# --- public.h: the Binder's parameter bytes

def u64b(+x: N.Big) -> H.Bytes:
  match x:
    case []: H.word(0)
    case +a <> rest:
      match rest:
        case []: H.word(a)
        case +b <> _: H.cat([H.le(a), H.le(b)])

def u32b(+x: U32) -> H.Bytes:
  H.word(x)

def boolb(+x: Bool) -> H.Bytes:
  H.word(Bool.to_u32(x))

def text(s: String) -> H.Bytes:
  match s:
    case SNil{}: []
    case SCon{c, tail}: Char.to_u32(c) <> text(tail)

def len64(+b: H.Bytes) -> H.Bytes:
  u64b(S.nat(H.length(b)))

def strb(+s: String) -> H.Bytes:
  +t = text(s)
  H.cat([len64(t), t])

def item(+name: String, +body: H.Bytes) -> H.Bytes:
  H.cat([strb(name), len64(body), body])

def code_bytes(c: Code) -> H.Bytes:
  Code{l, e, r} = c
  H.cat([u32b(l), u64b(e), u64b(r)])

def codes_list_bytes(xs: List<&2, Code>) -> H.Bytes:
  match xs:
    case []: []
    case x <> rest: H.cat([code_bytes(x), codes_list_bytes(rest)])

def vec_bytes(+n: Nat, +body: H.Bytes) -> H.Bytes:
  H.cat([u64b(S.nat(n)), body])

def codes_bytes(c: Codes) -> H.Bytes:
  Codes{+b, +m} = c
  H.cat([vec_bytes(List.length(&2, Code, b), codes_list_bytes(b)), vec_bytes(List.length(&2, Code, m), codes_list_bytes(m))])

def shape_bytes(o: OShape) -> H.Bytes:
  OShape{_, c, mc, +mr, d, +kr, a} = o
  +hm = Bool.not(C.big_zero(mr))
  +hk = Bool.not(C.big_zero(kr))
  H.cat([u32b(Bool.pick(U32, hm, c, none_id())), u32b(Bool.pick(U32, hk, mc, none_id())), u64b(mr), u32b(Bool.pick(U32, hm, d, 1)), u64b(kr), u32b(a)])

def stage_bytes(s: IoppStage) -> H.Bytes:
  IoppStage{c, m, k, h} = s
  H.cat([u32b(c), u32b(m), u32b(k), u32b(h)])

def stages_list_bytes(xs: List<&2, IoppStage>) -> H.Bytes:
  match xs:
    case []: []
    case x <> rest: H.cat([stage_bytes(x), stages_list_bytes(rest)])

def stages_bytes(+xs: List<&2, IoppStage>) -> H.Bytes:
  vec_bytes(List.length(&2, IoppStage, xs), stages_list_bytes(xs))

# public_bytes(LinShape), with FoldeqShape and IndexShape (rows_high, masks_ahead, masks_ride true;
# the leaf classes at their defaults; a request's split never needed).
def lin_shape_bytes(S: LinShape) -> H.Bytes:
  LinShape{ic, v, a, salt, u, cols, k_lo, rows, om, w, sp, _, tu, to, town, smc, omc} = S
  H.cat([code_bytes(ic), u32b(v), u32b(a), u32b(salt), shape_bytes(u), boolb(True{}), u32b(0), u64b(cols),
    u32b(k_lo), u64b(rows), shape_bytes(om), shape_bytes(w), boolb(True{}), boolb(True{}), shape_bytes(sp), shape_bytes(no_shape()),
    u32b(1), u32b(2), u32b(0), u32b(3), u32b(smc), u32b(omc), boolb(True{}),
    stages_bytes(tu), stages_bytes(to), stages_bytes(town), stages_bytes([]), boolb(True{})])

def round_bytes(r: P.PlanRound) -> H.Bytes:
  P.PlanRound{name, _, _, _, _, _, _, wb, count, _, mb, roots, answers, de, dn, dp, ln, dt, rows, _, _, _, _, _, _} = r
  H.cat([strb(name), u64b(count), u32b(wb), u64b(mb), u32b(roots), u32b(answers), u64b(de), u64b(dn), u64b(dp), u32b(ln), u64b(dt), u64b(rows)])

# Tail-recursive: a chain has up to tens of thousands of rounds.
def rounds_bytes.go(rs: List<&2, P.PlanRound>, +acc: H.Bytes) -> H.Bytes:
  match rs:
    case []: List.reverse(&2, U32, acc)
    case r <> rest: rounds_bytes.go(rest, List.reverse.go(&2, U32, round_bytes(r), acc))

def rounds_bytes(+rs: List<&2, P.PlanRound>) -> H.Bytes:
  rounds_bytes.go(rs, [])

def hex_digit(+x: U32) -> String:
  String.take(String.drop("0123456789abcdef", U32.to_nat(x)), 1n)

def hex.go(rev: H.Bytes, +acc: String) -> String:
  match rev:
    case []: acc
    case +x <> rest: hex.go(rest, hex_digit(U32.shrn(x, 4n)) ++ hex_digit(U32.and(x, 15)) ++ acc)

# H.hex, tail-recursive.
def hex(+xs: H.Bytes) -> String:
  hex.go(List.reverse(&2, U32, xs), "")

# Binder(label, plan): the version item, then write_plan.
def plan_bytes(p: P.Planned) -> H.Bytes:
  P.Planned{+s, +rs, _, _, _, _} = p
  H.cat([item("the format's version", [72, 56, 50, 49, 0, 0, 0, 0]), u32b(2), u32b(1), u32b(B.set_salt_bytes(s)), u32b(B.set_nonce_bytes(s)),
    u32b(set_position_bytes(s)), u32b(C.Setting.samples(s)), boolb(B.set_saved(s)), u64b(S.nat(List.length(&2, P.PlanRound, rs))), rounds_bytes(rs)])

# A shared chain's parameter bytes: the plan, the configuration, lin_bind_parameters.
def shared_bytes(+p: P.Planned, +config: H.Bytes, +codes: Codes, +S: LinShape) -> H.Bytes:
  H.cat([plan_bytes(p), item("configuration", config), item("codes", codes_bytes(codes)), item("the test on the table", lin_shape_bytes(S))])

# A second chain's: the plan and the configuration.
def second_bytes(+p: P.Planned, +config: H.Bytes) -> H.Bytes:
  H.cat([plan_bytes(p), item("configuration", config)])

# --- link.h, link_frame.h: the LINK proof on a leaf file

def link_tail(xs: List<&2, IoppStage>) -> List<&2, IoppStage>:
  match xs:
    case []: []
    case _ <> rest: rest

# entries() of the table's index shape: tail_first() + r.
def index_entries(+ic: C.CodeSize) -> N.Big:
  +lr = C.ceil_log2(B.cs_r(ic))
  N.Big.add(N.Big.shl(rows_of(B.cs_ell(ic), lr), lr), B.cs_r(ic))

# LinkShape, as link_sized builds it; its first stage is test()[0].
type LinkShape is Data:
  LinkShape{table: Code, v: U32, answers: U32, salt: U32, first: N.Big, further: N.Big, code: U32, mask_code: U32, rows: N.Big,
    later: List<&2, IoppStage>, test: List<&2, IoppStage>}

def link_shape(+s: C.Setting, +f: Fr.Frame, +T: B.TableSize, +x: F.LinkSized) -> LinBuilt.Link:
  F.LinkSized{+linked, +cf, +cfu, _} = x
  +a = iopp_stages(F.sz_stages(linked), Codes{[], []})
  +t = staged_st(a)
  +n = C.Setting.samples(s)
  +rows = rows_of(N.Big.add(index_entries(B.t_code(T)), big(n)), line_log_ell(F.group_line(f, 4n)))
  LinBuilt.Link{LinkShape{code_of(B.t_code(T)), B.t_v(T), n, B.set_salt_bytes(s), cf, cfu, is_code(st_first(t)), is_mask(st_first(t)), rows,
    link_tail(t), t}, staged_codes(a)}

type LinBuilt.Link is Data:
  LinBuilt.Link{S: LinkShape, codes: Codes}

def lk_S(x: LinBuilt.Link) -> LinkShape:
  LinBuilt.Link{s, _} = x
  s

def lk_codes(x: LinBuilt.Link) -> Codes:
  LinBuilt.Link{_, c} = x
  c

# link_message (masks_ahead): the two folded rows and the first fold's mask, of leaf class 0.
def link_message(S: LinkShape) -> List<&2, Notice>:
  LinkShape{_, _, +n, _, _, _, +code, +mc, +rows, _, _} = S
  [mk_notice(mk_shape("the first table's folded row", code, 0, rows, 3, [], n), 0),
   mk_notice(mk_shape("the further table's folded row", code, 0, rows, 3, [], n), 0),
   mk_notice(mk_shape("fold mask", none_id(), mc, [], 1, [1], 0), 0)]

def first_row(S: LinkShape) -> OShape:
  LinkShape{_, _, n, _, _, _, code, _, rows, _, _} = S
  mk_shape("the first table's folded row", code, 0, rows, 3, [], n)

def link_plan.after(laid: B.Laid, +codes: Codes, +S: LinkShape, +x: F.LinkSized) -> P.Draft:
  B.Laid{+d, +first, +further} = laid
  F.LinkSized{+linked, _, _, _} = x
  +n = big(C.Setting.samples(P.Draft.set(d)))
  +rows = N.Big.add(N.Big.add(N.Big.add(N.Big.mul([2], n), N.Big.add(first, further)), [1]), N.Big.mul([2], n))
  B.plan_iopp(d, "the two folded rows", F.sz_stages(linked), tree_sizes(codes, link_message(S)), rows, 0, True{})

# link_plan
def link_plan(+d: P.Draft, +codes: Codes, +S: LinkShape, +x: F.LinkSized, +T: B.TableSize, +table_tree: B.TreeSize) -> P.Draft:
  F.LinkSized{+linked, _, _, _} = x
  link_plan.after(B.plan_link(d, "link", T, mk_sample(cube_bits(codes, first_row(S)), [g0(linked)]), table_tree), codes, S, x)

# file_entry's one chain, with plan_table_name.
def entry_chain(+s: C.Setting, +f: Fr.Frame, +T: B.TableSize, +codes: Codes, +S: LinkShape, +x: F.LinkSized) -> P.Planned:
  +db = big(B.set_digest_bytes(s))
  +d = B.plan_record(B.plan_file_item(new_chain(s, C.ScopeOnce{}), "root", "further table", P.MsgRoot{}, db, []), "further table", T)
  P.Draft.finish(link_plan(B.plan_chain_start(d, "link's chain", True{}), codes, S, x, T, table_tree_of(s, f)))

def link_shape_bytes(S: LinkShape) -> H.Bytes:
  LinkShape{ic, v, a, salt, cf, cfu, code, mc, rows, later, _} = S
  H.cat([code_bytes(ic), u32b(v), u32b(a), u32b(salt), u64b(cf), u64b(cfu), u32b(code), u32b(mc), u64b(rows), boolb(True{}), u32b(0), boolb(True{}),
    stages_bytes(later), boolb(True{})])

# link_bind's parameters.
def entry_bytes(+p: P.Planned, +config: H.Bytes, +codes: Codes, +S: LinkShape) -> H.Bytes:
  H.cat([plan_bytes(p), item("configuration", config), item("codes", codes_bytes(codes)), item("the link", link_shape_bytes(S))])

# --- wf.h, wf_frame.h: the ranges on the key file's one-time chain

def wf_parts_bits(ps: List<&2, S.Part>, +k_col: U32) -> List<&2, U32>:
  match ps:
    case []: []
    case S.Part{lp, _} <> rest: U32.add(lp, k_col) <> wf_parts_bits(rest, k_col)

def wf_name(+i: U32) -> String:
  Bool.pick(String, U32.is_zero(i), "bytes", "weights")

# plan_lookup for each look-up of wf_lookups, named as wf_shape_of_units names them.
def wf_plan.lookups(ls: List<&2, S.Lookup>, +d: P.Draft, +k_col: U32, +i: U32) -> P.Draft:
  match ls:
    case []: d
    case S.Lookup{dd, mu, live, ps, _} <> rest:
      wf_plan.lookups(rest, B.plan_lookup(d, "ranges: " ++ wf_name(i), B.LookupSize{0, dd, mu, False{}, live, wf_parts_bits(ps, k_col)}), k_col, U32.add(i, 1))

def wf_lines_lookups(L: S.Lines) -> List<&2, S.Lookup>:
  S.Lines{_, _, ls, _, _} = L
  ls

# x.message, the multiplicities and masks.
def wf_msg(+s: C.Setting, z: S.WfSized, +st: List<&2, IoppStage>) -> OShape:
  S.WfSized{_, main, mask, _, _, _} = z
  mk_shape("multiplicities of the ranges' look-ups", is_code(st_first(st)), is_mask(st_first(st)), main, 1, mask, C.Setting.samples(s))

def wf_message(+s: C.Setting, +z: S.WfSized, +st: List<&2, IoppStage>) -> List<&2, Notice>:
  [mk_notice(wf_msg(s, z, st), 0), fold_mask_notice(st, 0)]

# wf_plan, with plan_member_rows.
def wf_L(z: S.WfSized) -> S.Lines:
  S.WfSized{L, _, _, _, _, _} = z
  L

def wf_pending(z: S.WfSized) -> N.Big:
  S.WfSized{_, _, _, p, _, _} = z
  p

def wf_test(z: S.WfSized) -> F.Sizes:
  S.WfSized{_, _, _, _, t, _} = z
  t

def wf_plan(+d: P.Draft, +codes: Codes, +zz: S.WfSized, +st: List<&2, IoppStage>, +k_col: U32) -> P.Draft:
  +L = wf_L(zz)
  +pending = wf_pending(zz)
  +test = wf_test(zz)
  +s = P.Draft.set(d)
  +n = C.Setting.samples(s)
  +trees = tree_sizes(codes, wf_message(s, zz, st))
  +ls = wf_lines_lookups(L)
  +d1 = B.plan_send(d, "ranges: multiplicities", [mk_sample(cube_bits(codes, wf_msg(s, zz, st)), [g0(test)])], U32.from_nat(List.length(&2, B.TreeSize, trees)), True{})
  +d2 = B.plan_iopp(wf_plan.lookups(ls, d1, k_col, 0), "ranges", F.sz_stages(test), trees, S.lookups.rows(ls, k_col, big(n)), 0, True{})
  Bool.pick(P.Draft, C.big_lt([1], pending), B.plan_batt(d2, "ranges: rows on the table", pending, k_col), d2)

# file_key's one-time chain.
def one_time_chain(+s: C.Setting, +T: B.TableSize, +codes: Codes, +S: LinShape, +x: F.LinSized, +wf: S.WfSized, +st: List<&2, IoppStage>, +k_col: U32) -> P.Planned:
  F.LinSized{_, _, +own, _, _, _} = x
  +db = big(B.set_digest_bytes(s))
  +d = B.plan_chain_start(B.plan_record(B.plan_file_item(new_chain(s, C.ScopeOnce{}), "root", "table", P.MsgRoot{}, db, []), "table", T), "one-time chain", True{})
  +d1 = B.plan_send(d, "masks of the committer's rows on the table", [mk_sample(cube_bits(codes, ls_input(S)), [g0(own)])], 1, True{})
  +d2 = wf_plan(d1, codes, wf, st, k_col)
  P.Draft.finish(B.plan_seal(B.plan_lin_first(d2, "table", lin_size_of(codes, S, x, [1], True{})), "one-time chain"))

# public_bytes(WfPublic) and the key file's other parameters. message_id is WfLines's 1: after the index-mask message.
def f_bytes(+x: N.Big) -> H.Bytes:
  u64b(x)

# Tail-recursive: at full size a look-up's part has thousands of runs.
def runs_bytes.go(rs: List<&2, S.Run>, +acc: H.Bytes) -> H.Bytes:
  match rs:
    case []: List.reverse(&2, U32, acc)
    case S.Run{a, b, c, e} <> rest: runs_bytes.go(rest, List.reverse.go(&2, U32, H.cat([u64b(a), u64b(b), u64b(c), u64b(e)]), acc))

def runs_bytes(+rs: List<&2, S.Run>) -> H.Bytes:
  runs_bytes.go(rs, [])

def parts_bytes(ps: List<&2, S.Part>) -> H.Bytes:
  match ps:
    case []: []
    case S.Part{lp, +rs} <> rest: H.cat([u32b(lp), vec_bytes(List.length(&2, S.Run, rs), runs_bytes(rs)), parts_bytes(rest)])

def u32s_bytes(xs: List<&2, U32>) -> H.Bytes:
  match xs:
    case []: []
    case x <> rest: H.cat([u32b(x), u32s_bytes(rest)])

def first_bound(+k_col: U32) -> List<&2, U32>:
  Bool.pick(List<&2, U32>, U32.is_lt(k_col, 9), [], [2, 1, 0, 5, 4, 3, 8, 7, 6])

def lookups_bytes(ls: List<&2, S.Lookup>, +k_col: U32) -> H.Bytes:
  match ls:
    case []: []
    case S.Lookup{+d, mu, live, +ps, digits} <> rest:
      +w = Bool.pick(List<&2, U32>, U32.is_lt(digits, 2), [1], [1, 256])
      H.cat([u32b(d), u32b(mu), u32b(live), vec_bytes(List.length(&2, U32, w), u32s_bytes(w)), f_bytes(N.Big.two_to(U32.sub(d, 1))), f_bytes([]),
        vec_bytes(List.length(&2, S.Part, ps), parts_bytes(ps)), vec_bytes(List.length(&2, U32, first_bound(k_col)), u32s_bytes(first_bound(k_col))),
        lookups_bytes(rest, k_col)])

def notice_bytes(+o: OShape) -> H.Bytes:
  H.cat([shape_bytes(o), u32b(0)])

def ranges_bytes(+s: C.Setting, +z: S.WfSized, +st: List<&2, IoppStage>, +k_col: U32) -> H.Bytes:
  +ls = wf_lines_lookups(wf_L(z))
  H.cat([vec_bytes(List.length(&2, S.Lookup, ls), lookups_bytes(ls, k_col)), notice_bytes(wf_msg(s, z, st)), u32b(1), stages_bytes(st), boolb(True{})])

# bind_one_time_chain's parameters (key_fixed).
def one_time_bytes(+p: P.Planned, +config: H.Bytes, +s: C.Setting, +codes: Codes, +S: LinShape, +z: S.WfSized, +st: List<&2, IoppStage>, +k_col: U32) -> H.Bytes:
  H.cat([plan_bytes(p), item("configuration", config), item("index-mask message", notice_bytes(ls_input(S))), item("ranges", ranges_bytes(s, z, st, k_col)),
    item("binding tree", H.cat([u32b(0), u32b(B.set_salt_bytes(s))])), item("codes", codes_bytes(codes)), item("the test on the table", lin_shape_bytes(S))])

# --- files.h: merged, for the error accounting of one file

def merged.place(+d: P.Draft, +depth: U32) -> P.Draft:
  +s = P.Draft.set(d)
  +d1 = B.plan_file_item(d, "place in the batch", "", P.MsgHead{}, [8], [])
  +d2 = B.plan_file_item(d1, "salt of the place's leaf", "", P.MsgSalts{}, big(B.set_salt_bytes(s)), [1])
  B.plan_file_item(d2, "path in the batch", "", P.MsgPaths{}, N.Big.mul(big(depth), big(B.set_digest_bytes(s))), big(depth))

def merged.chains(cs: List<&2, P.Planned>, +d: P.Draft, +place: Bool, +depth: U32) -> P.Draft:
  match cs:
    case []: d
    case c <> rest:
      +d1 = B.plan_chain(d, c)
      merged.chains(rest, Bool.pick(P.Draft, place, merged.place(d1, depth), d1), False{}, depth)

# merged(s, {f}): f's head, its chains, and after the first chain its place in the batch.
def merged(+s: C.Setting, +name: String, +head_words: U32, +cs: List<&2, P.Planned>, +place: Bool, +depth: U32) -> P.Planned:
  +d = B.plan_file_item(P.Draft.begin_part(P.Draft.new(s, name), name), "head", "", P.MsgHead{}, big(U32.mul(4, head_words)), [])
  P.Draft.finish(merged.chains(cs, d, place, depth))
