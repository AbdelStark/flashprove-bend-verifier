import Base
import ./plan_numbers.bend as N
import ./plan_codes.bend as C
import ./plan_blocks.bend as B
import ./plan_frames.bend as F
import ./policy_frame.bend as Fr
import ./layout.bend as L
import ./weight_types.bend as G

# The sizes of a request's proof from the public files: the inputs that plan_frames.bend took as
# parameters, now derived. A port of the pinned blocks/frame/req_frame.h (the segments' oracle
# messages, from layout.txt's group lines), blocks/iop/req.h (req_groups, req_load),
# blocks/frame/files.h (frame_shape_of, sized), blocks/frame/wf_units.h (the ranges' look-ups, from
# the committed matrix's layout), blocks/frame/wf_frame.h and the counts of blocks/iop/wf.h, lkp.h,
# send.h and batt.h that sizing reads. Each def names the C++ it ports.
#
# Where cp_verify takes these from: the segments are layout.txt's group lines (`L.Group`, read by
# layout.bend); the request has one segment per group of layers and attention and one for the head,
# 2 G + 1, of which G + 1 leave a pending claim on the table; the ranges come from the committed
# matrix's units (`G.Layout`). Sizing stops, as plan_frames.bend's does, before the codes are
# numbered (`iopp_stages`) and checked against the oracle messages' layouts (`req_fault`,
# `wf_fault`).

# --- small helpers

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def nat(+x: Nat) -> N.Big:
  N.Big.of_u32(U32.from_nat(x))

def add(+a: N.Big, +b: N.Big) -> N.Big:
  N.Big.add(a, b)

def block(+rows: N.Big) -> N.Big:
  Bool.pick(N.Big, C.big_zero(rows), [], B.pow2_at_least(rows))

def big_max(+a: N.Big, +b: N.Big) -> N.Big:
  Bool.pick(N.Big, C.big_lt(a, b), b, a)

def bdiv.of(qr: N.Big & N.Big) -> N.Big:
  (q, _) = qr
  q

def bmod.of(qr: N.Big & N.Big) -> N.Big:
  (_, r) = qr
  r

def bdiv(+a: N.Big, +b: N.Big) -> N.Big:
  bdiv.of(N.Big.divmod(a, b))

def bmod(+a: N.Big, +b: N.Big) -> N.Big:
  bmod.of(N.Big.divmod(a, b))

# --- req_frame.h: the segments' oracle messages from layout.txt's group lines

# ReqMessage: its shape's main rows, their degree (1: over F, 3: over E), mask rows; its commit
# point (from 0) and life. Every message's answers are the request's; leaf classes are 0.
type Msg is Data:
  Msg{main: N.Big, deg: U32, mask: N.Big, moment: U32, life: U32}

def msg_of(+g: L.Group, +first: Bool) -> Msg:
  L.Group{_, moment, _, degree, rows, life} = g
  Msg{nat(rows), degree, Bool.pick(N.Big, first, [1], []), U32.sub(moment, 1), life}

def links.close(cur: List<&2, Msg>, acc: List<&2, List<&2, Msg>>) -> List<&2, List<&2, Msg>>:
  match cur:
    case []: acc
    case _ <> _: List.reverse(&2, Msg, cur) <> acc

# req_frame's loop over the group lines, in file order: a group of another link starts a segment;
# the first oracle message of each segment holds its mask row.
def links.go(gs: List<&2, L.Group>, +link: U32, +cur: List<&2, Msg>, +acc: List<&2, List<&2, Msg>>) -> List<&2, List<&2, Msg>>:
  match gs:
    case []:
      List.reverse(&2, List<&2, Msg>, links.close(cur, acc))
    case +g <> rest:
      L.Group{+l, _, _, _, _, _} = g
      +same = U32.is_eq(l, link)
      +acc1 = Bool.pick(List<&2, List<&2, Msg>>, same, acc, links.close(cur, acc))
      +cur1 = Bool.pick(List<&2, Msg>, same, cur, [])
      links.go(rest, l, msg_of(g, List.is_empty(&2, Msg, cur1)) <> cur1, acc1)

def req_links(+gs: List<&2, L.Group>) -> List<&2, List<&2, Msg>>:
  links.go(gs, 0, [], [])

# --- req.h: req_groups and req_load

# A kept oracle message: its main rows and the segments it is still kept for.
type Alive is Data:
  Alive{main: N.Big, deg: U32, left: U32}

# A kept target: its main rows and their degree.
type Kept is Data:
  Kept{main: N.Big, deg: U32}

def kept_rows(xs: List<&2, Kept>, +acc: N.Big) -> N.Big:
  match xs:
    case []: acc
    case Kept{m, _} <> rest: kept_rows(rest, add(acc, m))

# ReqGroup: k, h and the main rows of each kept target (all have the request's answers).
type RGroup is Data:
  RGroup{k: U32, h: U32, kept: List<&2, Kept>}

def rg_k(g: RGroup) -> U32:
  RGroup{k, _, _} = g
  k

def rg_h(g: RGroup) -> U32:
  RGroup{_, h, _} = g
  h

def rg_kept(g: RGroup) -> List<&2, Kept>:
  RGroup{_, _, x} = g
  x

# The alive messages that enter a group: those kept again, and the main rows of those that end.
type Entered is Data:
  Entered{still: List<&2, Alive>, main: N.Big, kept: List<&2, Kept>}

def enter.go(xs: List<&2, Alive>, +still: List<&2, Alive>, +main: N.Big, +kept: List<&2, Kept>) -> Entered:
  match xs:
    case []: Entered{List.reverse(&2, Alive, still), main, List.reverse(&2, Kept, kept)}
    case Alive{+m, +deg, +left} <> rest:
      +again = U32.is_lt(1, left)
      enter.go(rest, Bool.pick(List<&2, Alive>, again, Alive{m, deg, U32.sub(left, 1)} <> still, still),
        Bool.pick(N.Big, again, main, add(main, block(m))), Kept{m, deg} <> kept)

type Sent is Data:
  Sent{alive: List<&2, Alive>, main: N.Big, mask: N.Big}

def send.go(ms: List<&2, Msg>, +alive: List<&2, Alive>, +main: N.Big, +mask: N.Big) -> Sent:
  match ms:
    case []: Sent{List.reverse(&2, Alive, alive), main, mask}
    case Msg{+m, +deg, +z, _, +life} <> rest:
      +kept = U32.is_ne(life, 0)
      send.go(rest, Bool.pick(List<&2, Alive>, kept, Alive{m, deg, life} <> alive, alive),
        Bool.pick(N.Big, kept, main, add(main, block(m))), add(mask, block(z)))

def group.of(+s: Sent, +kept: List<&2, Kept>) -> RGroup:
  Sent{_, main, mask} = s
  +h = C.ceil_log2(mask)
  RGroup{B.u32_max(B.u32_max(C.ceil_log2(main), h), 1), h, kept}

def sent_alive(s: Sent) -> List<&2, Alive>:
  Sent{a, _, _} = s
  a

def groups.step(e: Entered, +msgs: List<&2, Msg>, +carried: Bool) -> Sent:
  Entered{still, main, _} = e
  send.go(msgs, List.reverse(&2, Alive, still), add(main, Bool.pick(N.Big, carried, [2], [])), [])

def entered_kept(e: Entered) -> List<&2, Kept>:
  Entered{_, _, k} = e
  k

# req_groups: one group per segment, then the last test's.
def groups.go(ls: List<&2, List<&2, Msg>>, +alive: List<&2, Alive>, +carried: Bool) -> List<&2, RGroup>:
  match ls:
    case []:
      +e = enter.go(alive, [], [], [])
      [group.of(groups.step(e, [], carried), entered_kept(e))]
    case +msgs <> rest:
      +e = enter.go(alive, [], [], [])
      +s = groups.step(e, msgs, carried)
      group.of(s, entered_kept(e)) <> groups.go(rest, sent_alive(s), True{})

def req_groups(+ls: List<&2, List<&2, Msg>>) -> List<&2, RGroup>:
  groups.go(ls, [], False{})

# req_load's `cube`: the variables of a sample's cube.
def cube(+main: N.Big, +mask: N.Big, +log_ell: U32, +log_zk: U32) -> U32:
  +a = Bool.pick(U32, C.big_zero(main), 0, U32.add(C.ceil_log2(main), log_ell))
  +z = Bool.pick(U32, C.big_zero(mask), 0, U32.add(C.ceil_log2(mask), log_zk))
  Bool.pick(U32, Bool.not(C.big_zero(main)) && Bool.not(C.big_zero(mask)), U32.add(B.u32_max(a, z), 1), U32.add(a, z))

def msgs.cube(ms: List<&2, Msg>, +log_ell: U32, +log_zk: U32, +acc: U32) -> U32:
  match ms:
    case []: acc
    case Msg{+m, _, +z, _, _} <> rest: msgs.cube(rest, log_ell, log_zk, B.u32_max(acc, cube(m, z, log_ell, log_zk)))

def sum(xs: List<&2, N.Big>, +acc: N.Big) -> N.Big:
  match xs:
    case []: acc
    case x <> rest: sum(rest, add(acc, x))

# ReqLoad
type Load is Data:
  Load{k: U32, slots: N.Big, cube: U32, rows: N.Big, rows_a_draw: N.Big}

def next_kept(gs: List<&2, RGroup>) -> List<&2, Kept>:
  match gs:
    case []: []
    case g <> _: rg_kept(g)

# One group of req_load's loop. `first`: l == 0; `ms`: the segment's messages (None for the last
# test's group).
def load.group(+g: RGroup, +after: List<&2, Kept>, +ms: Maybe<&2, List<&2, Msg>>, +first: Bool, +answers: U32, +log_ell: U32, +log_zk: U32, x: Load) -> Load:
  RGroup{gk, _, +kept} = g
  Load{+k, +slots, +cubes, +rows, +draw} = x
  +msgs = Maybe.default(&2, List<&2, Msg>, ms, [])
  +seg = Bool.not(Maybe.is_none(&2, List<&2, Msg>, ms))
  +nkept = U32.from_nat(List.length(&2, Kept, kept))
  +nmsgs = U32.from_nat(List.length(&2, Msg, msgs))
  +own = Bool.pick(N.Big, seg, [1], [])
  +carried = Bool.pick(N.Big, first, [], big(U32.add(1, answers)))
  +r = add(add(add(own, carried), N.Big.mul(big(nkept), big(U32.mul(2, answers)))), N.Big.mul(big(nmsgs), big(answers)))
  +c0 = Bool.pick(U32, first, cubes, B.u32_max(cubes, cube([2], [], log_ell, log_zk)))
  Load{B.u32_max(k, gk), big_max(slots, B.pow2_at_least(add([1], kept_rows(after, [])))), msgs.cube(msgs, log_ell, log_zk, c0),
    big_max(rows, r), Bool.pick(N.Big, first, draw, big_max(draw, add([3], kept_rows(kept, []))))}

def load.go(gs: List<&2, RGroup>, +ls: List<&2, List<&2, Msg>>, +first: Bool, +answers: U32, +log_ell: U32, +log_zk: U32, x: Load) -> Load:
  match gs:
    case []: x
    case +g <> +rest:
      +after = next_kept(rest)
      +ms = List.head(&2, List<&2, Msg>, ls)
      load.go(rest, List.tail(&2, List<&2, Msg>, ls), False{}, answers, log_ell, log_zk, load.group(g, after, ms, first, answers, log_ell, log_zk, x))

def req_load(+gs: List<&2, RGroup>, +ls: List<&2, List<&2, Msg>>, +answers: U32, +log_ell: U32, +log_zk: U32) -> Load:
  load.go(gs, ls, True{}, answers, log_ell, log_zk, Load{0, [1], 0, [], []})

def last_k(gs: List<&2, RGroup>, +acc: U32) -> U32:
  match gs:
    case []: acc
    case g <> rest: last_k(rest, rg_k(g))

def most_messages(ls: List<&2, List<&2, Msg>>, +acc: N.Big) -> N.Big:
  match ls:
    case []: acc
    case ms <> rest: most_messages(rest, big_max(acc, big(U32.add(U32.mul(2, U32.from_nat(List.length(&2, Msg, ms))), 2))))

def frame_shape.of(x: Load, +last: U32, +messages: N.Big, +index_rows: N.Big) -> F.FrameShape:
  Load{k, slots, cubes, rows, draw} = x
  F.FrameShape{k, last, cubes, slots, messages, add(rows, N.Big.mul(draw, [4096])), index_rows}

# files.h: frame_shape_of. index_rows: the committed matrix's rows.
def frame_shape_of(+f: Fr.Frame, +ls: List<&2, List<&2, Msg>>, +index_rows: N.Big) -> F.FrameShape:
  +link = F.group_line(f, 0n)
  +gs = req_groups(ls)
  frame_shape.of(req_load(gs, ls, 1, F.line_log_ell(link), F.line_mask_log_ell(link)), last_k(gs, 0), most_messages(ls, []), index_rows)

# --- wf_units.h: the ranges' look-ups from the committed matrix's units

# WfRun
type Run is Data:
  Run{first_place: N.Big, first_row: N.Big, places: N.Big, stride: N.Big}

# WfShapeLookup, with what sizing reads of its WfLookup: d and the number of digits.
type ShapeLookup is Data:
  ShapeLookup{d: U32, digits: U32, entries: List<&2, Run>, log_rows_apart: U32}

type WfShape is Data:
  WfShape{k_col: U32, matrix_rows: N.Big, lookups: List<&2, ShapeLookup>}

def u_first(u: G.WeightUnit) -> N.Big:
  G.WeightUnit{_, _, _, _, offset, _, _} = u
  nat(offset)

def u_rows(u: G.WeightUnit) -> N.Big:
  G.WeightUnit{_, _, _, _, _, rows, _} = u
  nat(rows)

def u_digits(u: G.WeightUnit) -> Nat:
  G.WeightUnit{_, _, digits, _, _, _, _} = u
  digits

def units.end(us: List<&2, G.WeightUnit>, +acc: N.Big) -> N.Big:
  match us:
    case []: acc
    case +u <> rest:
      units.end(rest, add(u_first(u), u_rows(u)))

# wf_units_fault: "" for null.
def units.fault(us: List<&2, G.WeightUnit>, +ranged: N.Big, +end: N.Big) -> String:
  match us:
    case []: ""
    case +u <> rest:
      +first = u_first(u)
      +rows = u_rows(u)
      +digits = u_digits(u)
      +two = Nat.is_eq(digits, 2n)
      +four = Nat.is_eq(digits, 4n)
      Bool.pick(String, (Bool.not(two) && Bool.not(four)) || C.big_zero(rows) || Bool.not(C.big_zero(bmod(rows, nat(digits)))),
        "a unit has not two or four digits, or not the same number of rows for each",
      Bool.pick(String, C.big_lt(first, end) || C.big_lt(ranged, rows) || C.big_lt(N.Big.sub(ranged, rows), first),
        "the units do not follow one another within the ranged rows",
      Bool.pick(String, Bool.not(C.big_eq(first, end)), "rows between two units belong to no entry",
        units.fault(rest, ranged, add(first, rows)))))

def wf_units_fault(+matrix_rows: N.Big, +ranged: N.Big, +us: List<&2, G.WeightUnit>) -> String:
  Bool.pick(String, List.is_empty(&2, G.WeightUnit, us) || C.big_lt(matrix_rows, ranged) || C.big_eq(bmod(ranged, [2]), [1]) ||
    Bool.not(C.big_zero(N.Big.shr(matrix_rows, 40))),
    "no unit, or the ranged rows are an odd number or more than the matrix has",
    units.fault(us, ranged, []))

def weight_runs(us: List<&2, G.WeightUnit>) -> List<&2, Run>:
  match us:
    case []: []
    case +u <> rest:
      +first = u_first(u)
      +rows = u_rows(u)
      +digits = u_digits(u)
      +h = N.Big.shr(rows, 1)
      +more = weight_runs(rest)
      Bool.pick(List<&2, Run>, Nat.is_eq(digits, 2n), Run{[], first, h, h} <> more, more)

def quarter_runs(us: List<&2, G.WeightUnit>) -> List<&2, Run>:
  match us:
    case []: []
    case +u <> rest:
      +first = u_first(u)
      +rows = u_rows(u)
      +digits = u_digits(u)
      +h = N.Big.shr(rows, 2)
      +more = quarter_runs(rest)
      Bool.pick(List<&2, Run>, Nat.is_eq(digits, 4n), Run{[], first, h, h} <> Run{[], add(first, add(h, h)), h, h} <> more, more)

# The rows after the last unit, in adjacent pairs: for y = end; y + 1 < ranged; y += 2.
def tail_runs(k: Nat, +y: N.Big) -> List<&2, Run>:
  match k:
    case 0n: []
    case 1n+j: Run{[], y, [1], [1]} <> tail_runs(j, add(y, [2]))

# wf_shape_of_units; the caller has checked wf_units_fault.
def wf_shape_of_units(+k_col: U32, +matrix_rows: N.Big, +ranged: N.Big, +us: List<&2, G.WeightUnit>) -> WfShape:
  +weights = weight_runs(us)
  +end = units.end(us, [])
  +pairs = Bool.pick(N.Big, C.big_lt(end, ranged), N.Big.shr(N.Big.sub(ranged, end), 1), [])
  +bytes = List.append(&2, Run, List.append(&2, Run, weights, quarter_runs(us)), tail_runs(N.Big.small(pairs), end))
  WfShape{k_col, matrix_rows, [ShapeLookup{8, 1, bytes, 1}, ShapeLookup{13, 2, weights, 0}]}

# wf_shape_of_layout: all rows are ranged.
def wf_shape_of_layout(+y: G.Layout, +k_col: U32) -> WfShape:
  G.Layout{_, rows, units} = y
  wf_shape_of_units(k_col, nat(rows), nat(rows), units)

def wf_layout_fault(+y: G.Layout) -> String:
  G.Layout{_, rows, units} = y
  wf_units_fault(nat(rows), nat(rows), units)

# --- wf_frame.h: the parts and planes of each look-up

# WfPart
type Part is Data:
  Part{log_places: U32, runs: List<&2, Run>}

# WfLookup, as far as sizing reads it.
type Lookup is Data:
  Lookup{d: U32, mu: U32, live: U32, parts: List<&2, Part>, digits: U32}

def lk_parts(l: Lookup) -> List<&2, Part>:
  Lookup{_, _, _, p, _} = l
  p

# wf_parts_of: how many parts wf_cut would make.
def parts_of.go(rs: List<&2, Run>, +most: N.Big, +whole: N.Big, +left: N.Big) -> N.Big:
  match rs:
    case []: add(whole, Bool.pick(N.Big, C.big_zero(left), [], [1]))
    case Run{_, _, +places, _} <> rest:
      +r1 = bmod(places, most)
      +l2 = add(left, r1)
      parts_of.go(rest, most, add(add(whole, bdiv(places, most)), bdiv(l2, most)), bmod(l2, most))

def wf_parts_of(+rs: List<&2, Run>, +log_places: U32, +lra: U32) -> N.Big:
  parts_of.go(rs, N.Big.two_to(U32.sub(log_places, lra)), [], [])

# wf_cut, first pass: cut the runs into parts of `most` entries; each piece's first_place is its
# entry's number in the part. Parts and their pieces come out in order.
type Cut is Data:
  Cut{done: List<&2, List<&2, Run>>, cur: List<&2, Run>, room: N.Big}

def cut.close(+c: Cut) -> List<&2, List<&2, Run>>:
  Cut{done, cur, _} = c
  match cur:
    case []: done
    case _ <> _: List.reverse(&2, Run, cur) <> done

# One run, taking pieces while places are left (at most `k` pieces).
def cut.run(k: Nat, go: Bool, +most: N.Big, +first: N.Big, +places: N.Big, +stride: N.Big, c: Cut) -> Cut:
  match k go:
    case 0n _: c
    case _ False{}: c
    case 1n+j True{}:
      Cut{+done, +cur, +room} = c
      +open = C.big_zero(room)
      +done1 = Bool.pick(List<&2, List<&2, Run>>, open, cut.close(Cut{done, cur, room}), done)
      +cur1 = Bool.pick(List<&2, Run>, open, [], cur)
      +room1 = Bool.pick(N.Big, open, most, room)
      +take = Bool.pick(N.Big, C.big_lt(places, room1), places, room1)
      +left = N.Big.sub(places, take)
      cut.run(j, Bool.not(C.big_zero(left)), most, add(first, take), left, stride,
        Cut{done1, Run{N.Big.sub(most, room1), first, take, stride} <> cur1, N.Big.sub(room1, take)})

def cut.go(rs: List<&2, Run>, +most: N.Big, c: Cut) -> Cut:
  match rs:
    case []: c
    case Run{_, +first, +places, +stride} <> rest:
      +pieces = Nat.add(N.Big.small(bdiv(places, most)), 2n)
      cut.go(rest, most, cut.run(pieces, Bool.not(C.big_zero(places)), most, first, places, stride, c))

# wf_cut, second pass: row q of a part's entry i is at place q * most + i.
def part.rows(rs: List<&2, Run>, +q: N.Big, +most: N.Big, +lra: U32) -> List<&2, Run>:
  match rs:
    case []: []
    case Run{+fp, +fr, +pl, +st} <> rest:
      Run{add(N.Big.mul(q, most), fp), add(fr, N.Big.mul(q, st)), pl, Bool.pick(N.Big, U32.is_zero(lra), st, [])} <> part.rows(rest, q, most, lra)

def part.of(k: Nat, +q: U32, +one: List<&2, Run>, +most: N.Big, +lra: U32) -> List<&2, Run>:
  match k:
    case 0n: []
    case 1n+j: List.append(&2, Run, part.rows(one, big(q), most, lra), part.of(j, U32.add(q, 1), one, most, lra))

def parts.make(cs: List<&2, List<&2, Run>>, +lp: U32, +most: N.Big, +lra: U32) -> List<&2, Part>:
  match cs:
    case []: []
    case +one <> rest: Part{lp, part.of(N.Big.small(N.Big.two_to(lra)), 0, one, most, lra)} <> parts.make(rest, lp, most, lra)

def wf_cut(+rs: List<&2, Run>, +lp: U32, +lra: U32) -> List<&2, Part>:
  +most = N.Big.two_to(U32.sub(lp, lra))
  parts.make(List.reverse(&2, List<&2, Run>, cut.close(cut.go(rs, most, Cut{[], [], []}))), lp, most, lra)

# wf_planes_of
def planes.parts(ps: List<&2, Part>, +k_col: U32, +planes: U32, +keys: N.Big) -> U32 & N.Big:
  match ps:
    case []: (planes, keys)
    case Part{+lp, _} <> rest:
      +v = U32.add(lp, k_col)
      planes.parts(rest, k_col, B.u32_max(planes, U32.add(v, 1)), add(keys, N.Big.two_to(U32.min(v, 62))))

def planes.grow(k: Nat, +planes: U32, +keys: N.Big) -> U32:
  match k:
    case 0n: planes
    case 1n+j:
      +more = U32.is_lt(planes, 63) && Bool.not(C.big_zero(N.Big.shr(keys, planes)))
      Bool.pick(U32, more, planes.grow(j, U32.add(planes, 1), keys), planes)

def planes.of(pk: U32 & N.Big) -> U32:
  (+planes, +keys) = pk
  planes.grow(64n, planes, keys)

def wf_planes_of(+ps: List<&2, Part>, +k_col: U32) -> U32:
  planes.of(planes.parts(ps, k_col, 2, []))

# WfLines, as far as sizing reads it.
type Lines is Data:
  Lines{k_col: U32, matrix_rows: N.Big, lookups: List<&2, Lookup>, group: F.Line, fault: String}

def lines.planes(+ps: List<&2, Part>, +d: U32, +k_col: U32, +digits: U32) -> Lookup:
  +planes = wf_planes_of(ps, k_col)
  +mu = B.u32_max(1, C.ceil_log2(big(planes)))
  Lookup{d, mu, Bool.pick(U32, U32.is_eq(planes, U32.shln(1, U32.to_nat(mu))), 0, planes), ps, digits}

# One look-up of wf_lines: its parts (none if part_log is too small) and any new fault.
type LookupF is Data:
  LookupF{l: Lookup, fault: String}

def lines.lookup(+s: ShapeLookup, +part_log: U32, +k_col: U32, +fault: String) -> LookupF:
  ShapeLookup{+d, +digits, +entries, +lra} = s
  +dg = C.ceil_log2(big(B.u32_max(digits, 1)))
  +fits = String.is_empty(fault) && U32.is_le(dg, part_log) && U32.is_le(lra, U32.sub(part_log, dg)) && U32.is_lt(part_log, 63)
  +lp = U32.sub(part_log, dg)
  +many = fits && C.big_lt([256], wf_parts_of(entries, lp, lra))
  +ps = Bool.pick(List<&2, Part>, fits && Bool.not(many), wf_cut(entries, lp, lra), [])
  LookupF{lines.planes(ps, d, k_col, digits), Bool.pick(String, many, "a look-up would have more than 256 parts: the line ranges-part is too small for this matrix", fault)}

type LinesF is Data:
  LinesF{ls: List<&2, Lookup>, fault: String}

def lines.add(lf: LookupF, +ls: List<&2, Lookup>) -> LinesF:
  LookupF{l, f} = lf
  LinesF{l <> ls, f}

def lines.step(st: LinesF, +x: ShapeLookup, +part_log: U32, +k_col: U32) -> LinesF:
  LinesF{+ls, +fault} = st
  lines.add(lines.lookup(x, part_log, k_col, fault), ls)

def lines.go(xs: List<&2, ShapeLookup>, +part_log: U32, +k_col: U32, st: LinesF) -> LinesF:
  match xs:
    case []: st
    case +x <> rest: lines.go(rest, part_log, k_col, lines.step(st, x, part_log, k_col))

def lines.of(st: LinesF, +k_col: U32, +rows: N.Big, +group: F.Line) -> Lines:
  LinesF{ls, fault} = st
  Lines{k_col, rows, List.reverse(&2, Lookup, ls), group, fault}

# wf_lines
def wf_lines(+shape: WfShape, +group: F.Line, +part_log: U32) -> Lines:
  WfShape{+k_col, +rows, +xs} = shape
  +big_part = U32.is_lt(C.ceil_log2(big_max(rows, [1])), part_log)
  +f0 = Bool.pick(String, big_part, "a part would read more rows than the matrix has: the line ranges-part is too large for this matrix", "")
  lines.of(lines.go(xs, part_log, k_col, LinesF{[], f0}), k_col, rows, group)

# --- the counts of lkp.h, wf.h, send.h and batt.h that sizing reads

def planes_of(+l: Lookup) -> U32:
  Lookup{_, mu, live, _, _} = l
  Bool.pick(U32, U32.is_zero(live), U32.shln(1, U32.to_nat(mu)), live)

def part_bits(ps: List<&2, Part>, +k_col: U32) -> List<&2, U32>:
  match ps:
    case []: []
    case Part{lp, _} <> rest: U32.add(lp, k_col) <> part_bits(rest, k_col)

def u32s.sum(xs: List<&2, U32>, +acc: N.Big) -> N.Big:
  match xs:
    case []: acc
    case x <> rest: u32s.sum(rest, add(acc, big(x)))

def u32s.levels(xs: List<&2, U32>, +acc: N.Big) -> N.Big:
  match xs:
    case []: acc
    case +v <> rest: u32s.levels(rest, add(acc, big(U32.add(U32.mul(v, v), U32.mul(4, v)))))

# lkp_masks - lkp_key_masks: the entries of WF's own mask rows that one look-up takes.
def own_masks(+l: Lookup, +k_col: U32) -> N.Big:
  Lookup{+d, +mu, _, +ps, _} = l
  +bits = part_bits(ps, k_col)
  +n = U32.from_nat(List.length(&2, Part, ps))
  +levels = u32s.levels(bits, [])
  +table = big(U32.add(U32.add(U32.mul(U32.mul(2, mu), d), U32.mul(d, U32.sub(d, 1))), U32.mul(5, d)))
  +rest = big(U32.add(U32.add(U32.add(7, U32.mul(6, U32.sub(planes_of(l), 2))), U32.mul(5, U32.sub(n, 1))),
    U32.add(U32.add(1, U32.add(mu, U32.mul(2, d))), U32.add(4, U32.mul(2, U32.add(mu, d))))))
  N.Big.sub(add(add(levels, table), rest), big(U32.mul(2, n)))

def lookups.own(ls: List<&2, Lookup>, +k_col: U32, +acc: N.Big) -> N.Big:
  match ls:
    case []: acc
    case +l <> rest: lookups.own(rest, k_col, add(acc, own_masks(l, k_col)))

# wf_rows_batched
def lookups.rows(ls: List<&2, Lookup>, +k_col: U32, +acc: N.Big) -> N.Big:
  match ls:
    case []: acc
    case +l <> rest:
      Lookup{+d, _, _, +ps, _} = l
      +n = U32.from_nat(List.length(&2, Part, ps))
      +r = add(big(U32.add(U32.add(U32.sub(planes_of(l), 1), U32.sub(n, 1)), U32.add(d, 4))), u32s.sum(part_bits(ps, k_col), []))
      lookups.rows(rest, k_col, add(acc, r))

def lookups.parts(ls: List<&2, Lookup>, +acc: N.Big) -> N.Big:
  match ls:
    case []: acc
    case l <> rest: lookups.parts(rest, add(acc, nat(List.length(&2, Part, lk_parts(l)))))

# batt_masks
def batt_masks(+k_col: U32) -> N.Big:
  big(U32.add(1, U32.mul(2, k_col)))

# wf_index_mask_entries: two for each part, and BATT's if there are several.
def wf_index_mask_entries(+ls: List<&2, Lookup>, +k_col: U32) -> N.Big:
  +parts = lookups.parts(ls, [])
  add(add(parts, parts), Bool.pick(N.Big, C.big_lt([1], parts), batt_masks(k_col), []))

# Send::mask_rows_for: the fewest mask rows (up to 4,096) whose free entries,
# rows * (ell_zk - answers) + rows - 1, hold `entries`; 0 if none do.
def mask_rows_for(+entries: N.Big, +ell_zk: N.Big, +answers: U32) -> N.Big:
  +short = C.big_lt(ell_zk, big(answers))
  +per = add(N.Big.sub(ell_zk, big(answers)), [1])
  +rows = big_max([1], bdiv(add(entries, N.Big.sub(per, [1])), per))
  +need = add(entries, [1])
  +rows1 = Bool.pick(N.Big, C.big_lt(N.Big.mul(rows, per), need), add(rows, [1]), rows)
  Bool.pick(N.Big, short, Bool.pick(N.Big, C.big_zero(entries), [1], []), Bool.pick(N.Big, C.big_lt([4096], rows1), [], rows1))

# lkp_live_blocks: the live planes as aligned blocks, the largest first: (first, log2 of the count).
def live.bits(k: Nat, +first: U32, +live: U32, +bits: U32) -> U32:
  match k:
    case 0n: bits
    case 1n+j:
      +two = U32.shln(2, U32.to_nat(bits))
      +more = U32.is_le(U32.add(first, two), live) && U32.is_zero(U32.and(first, U32.sub(two, 1)))
      Bool.pick(U32, more, live.bits(j, first, live, U32.add(bits, 1)), bits)

def live.go(k: Nat, +first: U32, +live: U32) -> List<&2, U32>:
  match k:
    case 0n: []
    case 1n+j:
      +b = live.bits(32n, first, live, 0)
      Bool.pick(List<&2, U32>, U32.is_lt(first, live), b <> live.go(j, U32.add(first, U32.shln(1, U32.to_nat(b))), live), [])

def plus_all(xs: List<&2, U32>, +d: U32) -> List<&2, U32>:
  match xs:
    case []: []
    case x <> rest: U32.add(x, d) <> plus_all(rest, d)

# wf_layout's blocks: the bits (log2 of the entries) of each block of each look-up, in order.
def blocks.go(ls: List<&2, Lookup>) -> List<&2, U32>:
  match ls:
    case []: []
    case +l <> rest:
      Lookup{+d, _, _, _, _} = l
      List.append(&2, U32, plus_all(live.go(64n, 0, planes_of(l)), d), blocks.go(rest))

# A stable sort by bits, the largest first.
def insert(+x: U32, xs: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case []: [x]
    case +y <> +rest: Bool.pick(List<&2, U32>, U32.is_lt(y, x), x <> y <> rest, y <> insert(x, rest))

def sort(xs: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case []: []
    case x <> rest: insert(x, sort(rest))

# wf_layout: the main row of the last block; `long` if a block is longer than a row.
type End is Data:
  End{row: N.Big, long: Bool}

def layout.rows(bs: List<&2, U32>, +ell: N.Big, +row: N.Big, +place: N.Big, +long: Bool) -> End:
  match bs:
    case []: End{row, long}
    case +b <> rest:
      +size = N.Big.two_to(b)
      +next = C.big_lt(ell, add(place, size))
      layout.rows(rest, ell, Bool.pick(N.Big, next, add(row, [1]), row), add(Bool.pick(N.Big, next, [], place), size),
        long || C.big_lt(ell, size))

def wf_layout(+ls: List<&2, Lookup>, +ell: N.Big) -> End:
  layout.rows(List.reverse(&2, U32, sort(List.reverse(&2, U32, blocks.go(ls)))), ell, [], [], False{})

# --- iopp.h, req.h: the checks after sizing that need no oracle message's layout

def code_ell(c: C.CodeSize) -> N.Big:
  C.CodeSize{_, _, ell, _, _} = c
  ell

def code_r(c: C.CodeSize) -> N.Big:
  C.CodeSize{_, _, _, r, _} = c
  r

def code_log_n(c: C.CodeSize) -> U32:
  C.CodeSize{_, n, _, _, _} = c
  n

def power_of_two(+x: N.Big) -> Bool:
  Bool.not(C.big_zero(x)) && C.big_eq(N.Big.two_to(C.ceil_log2(x)), x)

def first_of(xs: List<&2, String>) -> String:
  match xs:
    case []: ""
    case +x <> rest: Bool.pick(String, String.is_empty(x), first_of(rest), x)

def iopp.after(prev: Maybe<&2, B.Stage>, +own: String, +c: C.CodeSize, +zk: C.CodeSize, +k: U32, +h: U32, +answers: U32) -> String:
  match prev:
    case None{}: own
    case Some{+p}:
      +pc = B.g_main(B.st_g(p))
      +pzk = B.g_mask(B.st_g(p))
      +room = C.u64(N.Big.shl(code_ell(zk), h))
      +carried = add(add(add(code_ell(pzk), code_ell(pzk)), code_r(pc)), add(code_r(pzk), code_r(pzk)))
      first_of([own,
        Bool.pick(String, Bool.not(C.big_eq(C.u64(N.Big.shl(code_ell(c), k)), code_ell(pc))), "the folded main message does not fill the main rows exactly", ""),
        Bool.pick(String, C.big_lt(room, add(carried, big(answers))), "the mask rows have no room for masks, randomness and pad", ""),
        Bool.pick(String, C.big_lt(code_ell(zk), big(answers)), "a mask row is shorter than the pad", "")])

# One stage of iopp_fault; `prev` the stage before it, if any.
def iopp.stage(+x: B.Stage, prev: Maybe<&2, B.Stage>, +last: Bool, +answers: U32) -> String:
  +g = B.st_g(x)
  +c = B.g_main(g)
  +zk = B.g_mask(g)
  +k = B.g_k(g)
  +h = B.g_h(g)
  +own = first_of([
    Bool.pick(String, Bool.not(F.code_ok(c)) || Bool.not(F.code_ok(zk)), "the stage's numbers are not a code", ""),
    Bool.pick(String, Bool.not(power_of_two(code_ell(c))) || Bool.not(power_of_two(code_ell(zk))), "a message length is no power of two", ""),
    Bool.pick(String, U32.is_lt(code_log_n(c), code_log_n(zk)), "the mask code is longer than the main code", ""),
    Bool.pick(String, U32.is_lt(60, k) || U32.is_lt(k, h), "too many row variables, or more mask rows than main rows", ""),
    Bool.pick(String, Bool.not(last) && U32.is_lt(k, 1), "a stage but the last has no row variable", ""),
    Bool.pick(String, Bool.not(last) && C.big_lt(code_ell(zk), big(U32.sub(U32.add(U32.mul(2, k), 1), h))), "the mask rows are too short for the hiding polynomial of the fold", ""),
    Bool.pick(String, last && U32.is_ne(k, 0), "the last stage has more than one main row", "")])
  iopp.after(prev, own, c, zk, k, h, answers)

def iopp.go(xs: List<&2, B.Stage>, prev: Maybe<&2, B.Stage>, +answers: U32) -> String:
  match xs:
    case []: ""
    case +x <> +rest:
      +here = iopp.stage(x, prev, List.is_empty(&2, B.Stage, rest), answers)
      Bool.pick(String, String.is_empty(here), iopp.go(rest, Some{x}, answers), here)

# iopp_fault: "" for null. The stages carry their codes, which iopp_stages would number.
def iopp_fault(+xs: List<&2, B.Stage>, +answers: U32) -> String:
  Bool.pick(String, Nat.is_lt(List.length(&2, B.Stage, xs), 2n), "a proximity test has fewer than two stages",
    Bool.pick(String, U32.is_lt(answers, 1), "the oracle message of a switch has no answer to its sample", iopp.go(xs, None{}, answers)))

# public_fault(ReqMessage) and the checks of req_shape_fault on each message. l: the segment's
# number; nl: the number of segments.
def req.msg(+m: Msg, +l: Nat, +nl: Nat) -> String:
  Msg{+main, _, +mask, +moment, +life} = m
  +most = N.Big.two_to(20)
  first_of([
    Bool.pick(String, C.big_zero(main) && C.big_zero(mask), "an oracle message of the link has no rows", ""),
    Bool.pick(String, C.big_lt(most, main) || C.big_lt(most, mask), "an oracle message of the link has more than 2^20 rows", ""),
    Bool.pick(String, U32.is_ne(life, 0) && (C.big_zero(main) || Bool.not(C.big_zero(mask))), "a kept oracle message has no main rows, or has mask rows", ""),
    Bool.pick(String, U32.is_ne(life, 0) && U32.is_ne(moment, 0), "a kept oracle message does not go in its link's first prover message", ""),
    Bool.pick(String, Nat.is_le(nl, Nat.add(l, U32.to_nat(life))), "an oracle message is kept beyond the last link", "")])

# public_fault(ReqLink) and the per-message checks, message by message.
def req.msgs(ms: List<&2, Msg>, +moment: U32, +l: Nat, +nl: Nat) -> String:
  match ms:
    case []: ""
    case +m <> rest:
      Msg{_, _, _, +mm, _} = m
      +next = U32.add(moment, 1)
      +order = Bool.pick(String, U32.is_ne(mm, moment) && U32.is_ne(mm, next), "the link's oracle messages do not come by moment, or a moment is empty", "")
      +here = first_of([order, req.msg(m, l, nl)])
      Bool.pick(String, String.is_empty(here), req.msgs(rest, Bool.pick(U32, U32.is_eq(mm, moment), moment, next), l, nl), here)

def first_moment(ms: List<&2, Msg>) -> U32:
  match ms:
    case []: 1
    case Msg{_, _, _, m, _} <> _: m

def folds(ms: List<&2, Msg>) -> Bool:
  match ms:
    case []: False{}
    case Msg{+main, _, _, _, +life} <> rest: (Bool.not(C.big_zero(main)) && U32.is_zero(life)) || folds(rest)

def req.links(ls: List<&2, List<&2, Msg>>, +l: Nat, +nl: Nat) -> String:
  match ls:
    case []: ""
    case +ms <> rest:
      +here = first_of([
        Bool.pick(String, U32.is_ne(first_moment(ms), 0), "the link has no oracle message at its first moment", ""),
        req.msgs(ms, 0, l, nl),
        Bool.pick(String, Nat.is_eq(l, 0n) && Bool.not(folds(ms)), "the first link has no main row that its closing could fold", "")])
      Bool.pick(String, String.is_empty(here), req.links(rest, Nat.add(l, 1n), nl), here)

def groups.big(gs: List<&2, RGroup>) -> Bool:
  match gs:
    case []: False{}
    case [_]: False{}
    case RGroup{k, _, _} <> rest: U32.is_lt(60, k) || groups.big(rest)

def stages.public(xs: List<&2, B.Stage>) -> Bool:
  match xs:
    case []: False{}
    case +x <> rest:
      +g = B.st_g(x)
      U32.is_lt(60, B.g_k(g)) || U32.is_lt(B.g_k(g), B.g_h(g)) || stages.public(rest)

def last_group(gs: List<&2, RGroup>, +acc: RGroup) -> RGroup:
  match gs:
    case []: acc
    case +g <> rest: last_group(rest, g)

def first_stage_g(xs: List<&2, B.Stage>) -> B.GroupSize:
  match xs:
    case []: B.GroupSize.make("", B.cs_none(), B.cs_none(), 0, 0)
    case x <> _: B.st_g(x)

# req_shape_fault, without the at_start message's checks (it is LIN's index-mask message: mask rows
# alone, sampled with the request's answers, in the next leaf class, by construction).
def req_shape_fault(+ls: List<&2, List<&2, Msg>>, +gs: List<&2, RGroup>, +last: List<&2, B.Stage>) -> String:
  +nl = List.length(&2, List<&2, Msg>, ls)
  +lg = last_group(gs, RGroup{0, 0, []})
  +lk = rg_k(lg)
  +lh = rg_h(lg)
  +g0 = first_stage_g(last)
  first_of([
    Bool.pick(String, Nat.is_eq(nl, 0n), "the request has no link", ""),
    req.links(ls, 0n, nl),
    Bool.pick(String, groups.big(gs), "the link's group has too many rows", ""),
    Bool.pick(String, Nat.is_lt(List.length(&2, B.Stage, last), 2n), "a proximity test has fewer than two stages", ""),
    Bool.pick(String, stages.public(last), "too many row variables, or more mask rows than main rows", ""),
    Bool.pick(String, U32.is_ne(B.g_k(g0), lk) || U32.is_ne(B.g_h(g0), lh), "the last test's first stage is not the group of the last carrying oracle message", "")])

def carried.kept(xs: List<&2, Kept>, +r: N.Big, +answers: U32, +acc: N.Big) -> N.Big:
  match xs:
    case []: acc
    case Kept{+m, +deg} <> rest: carried.kept(rest, r, answers, add(add(acc, N.Big.mul(m, r)), big(U32.mul(answers, Bool.pick(U32, U32.is_eq(deg, 1), 3, 1)))))

# req_fault's checks on each segment's group against the codes.
def req.closings(gs: List<&2, RGroup>, +c: C.CodeSize, +zk: C.CodeSize, +answers: U32) -> String:
  match gs:
    case []: ""
    case [_]: ""
    case RGroup{+k, +h, _} <> +rest:
      +base = add(add(add(code_ell(zk), code_ell(zk)), code_r(c)), add(add(code_r(zk), code_r(zk)), big(answers)))
      +carried = carried.kept(rg_kept(Maybe.default(&2, RGroup, List.head(&2, RGroup, rest), RGroup{0, 0, []})), code_r(c), answers, base)
      +here = first_of([
        Bool.pick(String, C.big_lt(code_ell(zk), big(U32.sub(U32.add(U32.mul(2, k), 1), h))), "the mask rows are too short for the hiding polynomial of the link's closing", ""),
        Bool.pick(String, C.big_lt(code_ell(c), carried), "what the link's closing carries on does not fit one row", "")])
      Bool.pick(String, String.is_empty(here), req.closings(rest, c, zk, answers), here)

# req_fault: "" for null. The segments' codes are the last test's first stage's (iopp_stages gives
# them the number 0, and the request names that number).
def req_fault(+ls: List<&2, List<&2, Msg>>, +last: List<&2, B.Stage>, +answers: U32) -> String:
  +gs = req_groups(ls)
  +g0 = first_stage_g(last)
  +c = B.g_main(g0)
  +zk = B.g_mask(g0)
  first_of([req_shape_fault(ls, gs, last),
    Bool.pick(String, C.big_le(code_ell(c), big(answers)) || C.big_le(code_ell(zk), big(answers)), "more answers to a sample than a row has places", ""),
    req.closings(gs, c, zk, answers), iopp_fault(last, answers)])

# --- wf.h: wf_fault, on the sized look-ups and the solved stages

def runs.public(rs: List<&2, Run>, +size: N.Big, +upto: N.Big, +one: Bool) -> String:
  match rs:
    case []: Bool.pick(String, C.big_zero(upto), "a part covers no place", "")
    case Run{+fp, _, +pl, +st} <> rest:
      +here = first_of([
        Bool.pick(String, C.big_zero(pl), "a run covers no place", ""),
        Bool.pick(String, C.big_lt(fp, upto) || C.big_le(size, fp), "a part's runs overlap, are not in rising order, or begin beyond the part", ""),
        Bool.pick(String, C.big_lt(N.Big.sub(size, fp), pl), "a run reaches beyond its part", "")])
      Bool.pick(String, String.is_empty(here), runs.public(rest, size, add(fp, pl), one), here)

def runs.strides(rs: List<&2, Run>, +one: Bool) -> String:
  match rs:
    case []: ""
    case Run{_, _, _, +st} <> rest:
      +here = Bool.pick(String, one && Bool.not(C.big_zero(st)), "a run has a stride where a key has one digit",
        Bool.pick(String, Bool.not(one) && C.big_zero(st), "the digits of a key lie in one row", ""))
      Bool.pick(String, String.is_empty(here), runs.strides(rest, one), here)

def parts.public(ps: List<&2, Part>, +one: Bool) -> String:
  match ps:
    case []: ""
    case Part{+lp, +rs} <> rest:
      +here = Bool.pick(String, U32.is_lt(40, lp), "a part has too many places",
        first_of([runs.public(rs, N.Big.two_to(lp), [], one), runs.strides(rs, one)]))
      Bool.pick(String, String.is_empty(here), parts.public(rest, one), here)

def lookups.public(ls: List<&2, Lookup>) -> String:
  match ls:
    case []: ""
    case +l <> rest:
      Lookup{+d, +mu, +live, +ps, +digits} = l
      +planes = Bool.pick(U32, U32.is_zero(live), U32.shln(1, U32.to_nat(U32.min(mu, 6))), live)
      +here = first_of([
        Bool.pick(String, U32.is_lt(mu, 1) || U32.is_lt(6, mu) || U32.is_le(U32.shln(1, U32.to_nat(U32.min(mu, 31))), live) || U32.is_lt(planes, 2) ||
          U32.is_lt(62, planes) || U32.is_lt(d, 1) || U32.is_le(64, U32.add(d, planes)), "a look-up's table or planes are not admitted", ""),
        Bool.pick(String, U32.is_zero(digits) || List.is_empty(&2, Part, ps), "a look-up without a digit or without a part", ""),
        parts.public(ps, U32.is_eq(digits, 1))])
      Bool.pick(String, String.is_empty(here), lookups.public(rest), here)

def runs.matrix(rs: List<&2, Run>, +rows: N.Big, +digits: U32) -> Bool:
  match rs:
    case []: False{}
    case Run{_, +fr, +pl, +st} <> rest:
      +beyond = C.big_lt(rows, st) || C.big_le(rows, fr) || C.big_lt(N.Big.sub(rows, fr), pl) ||
        C.big_lt(N.Big.sub(N.Big.sub(rows, fr), pl), N.Big.mul(big(U32.sub(digits, 1)), st))
      beyond || runs.matrix(rest, rows, digits)

def parts.keys(ps: List<&2, Part>, +k_col: U32, +rows: N.Big, +digits: U32, +planes: U32, +keys: N.Big) -> String:
  match ps:
    case []: ""
    case Part{+lp, +rs} <> rest:
      +v = U32.add(lp, k_col)
      +keys1 = add(keys, N.Big.two_to(v))
      +here = first_of([
        Bool.pick(String, U32.is_lt(v, 1) || U32.is_le(planes, v), "a part has no key, or more keys than a multiplicity can count", ""),
        Bool.pick(String, U32.is_le(9, k_col) && U32.is_le(v, 9), "the order of the last key level names a variable that a part has not", ""),
        Bool.pick(String, runs.matrix(rs, rows, digits), "a run's places reach beyond the matrix", ""),
        Bool.pick(String, Bool.not(C.big_zero(N.Big.shr(keys1, planes))), "a look-up has more keys than a multiplicity can count", "")])
      Bool.pick(String, String.is_empty(here), parts.keys(rest, k_col, rows, digits, planes, keys1), here)

def lookups.keys(ls: List<&2, Lookup>, +k_col: U32, +rows: N.Big) -> String:
  match ls:
    case []: ""
    case +l <> rest:
      Lookup{_, _, _, +ps, +digits} = l
      +here = parts.keys(ps, k_col, rows, digits, planes_of(l), [])
      Bool.pick(String, String.is_empty(here), lookups.keys(rest, k_col, rows), here)

# wf_covers_all_rows: the stretches [first_row, first_row + places) of a one-digit look-up's runs,
# sorted, cover rows 0 .. rows - 1.
def run_row(r: Run) -> N.Big:
  Run{_, x, _, _} = r
  x

def run_places(r: Run) -> N.Big:
  Run{_, _, x, _} = r
  x

def stretch.insert(+x: Run, xs: List<&2, Run>) -> List<&2, Run>:
  match xs:
    case []: [x]
    case +y <> +rest:
      +a = run_row(x)
      +b = run_places(x)
      +c = run_row(y)
      +e = run_places(y)
      +before = C.big_lt(a, c) || (C.big_eq(a, c) && C.big_le(add(a, b), add(c, e)))
      Bool.pick(List<&2, Run>, before, x <> y <> rest, y <> stretch.insert(x, rest))

def stretch.sort(xs: List<&2, Run>) -> List<&2, Run>:
  match xs:
    case []: []
    case x <> rest: stretch.insert(x, stretch.sort(rest))

def stretch.sweep(xs: List<&2, Run>, +upto: N.Big, +rows: N.Big) -> Bool:
  match xs:
    case []: C.big_le(rows, upto)
    case Run{_, +a, +b, _} <> rest: Bool.not(C.big_lt(upto, a)) && stretch.sweep(rest, big_max(upto, add(a, b)), rows)

def all_runs(ps: List<&2, Part>) -> List<&2, Run>:
  match ps:
    case []: []
    case Part{_, rs} <> rest: List.append(&2, Run, rs, all_runs(rest))

def lookups.cover(ls: List<&2, Lookup>, +rows: N.Big) -> Bool:
  match ls:
    case []: False{}
    case +l <> rest:
      Lookup{_, _, _, +ps, +digits} = l
      (U32.is_eq(digits, 1) && stretch.sweep(stretch.sort(all_runs(ps)), [], rows)) || lookups.cover(rest, rows)

# Send::free_mask_entries
def free_mask_entries(+rows: N.Big, +ell_zk: N.Big, +answers: U32) -> N.Big:
  Bool.pick(N.Big, C.big_zero(rows) || C.big_lt(ell_zk, big(answers)), [],
    N.Big.sub(N.Big.mul(rows, add(N.Big.sub(ell_zk, big(answers)), [1])), [1]))

def end_row(e: End) -> N.Big:
  End{r, _} = e
  r

def end_long(e: End) -> Bool:
  End{_, l} = e
  l

# wf_fault: "" for null. The message's codes are its test's first stage's (iopp_stages).
def wf_fault(+L: Lines, +main: N.Big, +mask: N.Big, +stages: List<&2, B.Stage>, +answers: U32) -> String:
  Lines{+k_col, +rows, +ls, _, _} = L
  +g0 = first_stage_g(stages)
  +ell = code_ell(B.g_main(g0))
  +zk = code_ell(B.g_mask(g0))
  +end = wf_layout(ls, ell)
  +last = end_row(end)
  +long = end_long(end)
  first_of([
    Bool.pick(String, List.is_empty(&2, Lookup, ls), "no look-up", ""),
    Bool.pick(String, C.big_zero(main) || C.big_zero(mask) || U32.is_lt(answers, 1), "the oracle message has not main rows over F and mask rows, or is not sampled", ""),
    lookups.public(ls),
    Bool.pick(String, C.big_zero(rows) || U32.is_lt(40, C.ceil_log2(rows)) || U32.is_lt(40, k_col), "a matrix without rows, or with too many rows or columns", ""),
    lookups.keys(ls, k_col, rows),
    Bool.pick(String, Bool.not(lookups.cover(ls, rows)), "no look-up of the ranges covers every row of the matrix", ""),
    Bool.pick(String, long, "a block of planes is longer than a main row", ""),
    Bool.pick(String, Bool.not(C.big_eq(add(last, [1]), main)), "the oracle message has not the main rows that the multiplicities fill", ""),
    Bool.pick(String, C.big_lt(free_mask_entries(mask, zk, answers), lookups.own(ls, k_col, [])), "the mask rows have no room for the look-ups' masks and the pad", ""),
    iopp_fault(stages, answers)])

# --- wf_frame.h: wf_sized, up to its proximity test's solved stages

# WfSized, as far as sizing goes: the look-ups, the multiplicities message's rows, the pending
# claims, the test's sizes.
type WfSized is Data:
  WfSized{lines: Lines, main_rows: N.Big, mask_rows: N.Big, pending: N.Big, test: F.Sizes, why: String}

def wf.refused(+L: Lines, +why: String) -> WfSized:
  WfSized{L, [], [], [], F.no_sizes(B.GroupSize.make("", B.cs_none(), B.cs_none(), 0, 0)), why}

def lookups.bad(ls: List<&2, Lookup>) -> Bool:
  match ls:
    case []: False{}
    case +l <> rest:
      Lookup{+d, +mu, +live, +ps, _} = l
      U32.is_lt(mu, 1) || U32.is_lt(6, mu) || U32.is_lt(U32.shln(1, U32.to_nat(U32.min(mu, 31))), live) || U32.is_lt(d, 1) || U32.is_lt(40, d) ||
        List.is_empty(&2, Part, ps) || lookups.bad(rest)

def wf.tested(o: F.Out, +L: Lines, +main: N.Big, +mask: N.Big, +pending: N.Big, +answers: U32) -> WfSized:
  F.Out{+x, +why} = o
  +fault = Bool.pick(String, String.is_empty(why), wf_fault(L, main, mask, F.sz_stages(x), answers), "")
  WfSized{L, main, mask, pending, x, Bool.pick(String, String.is_empty(fault), why, "ranges: " ++ fault)}

def wf.kh(kh: U32 & U32, +s: C.Setting, +f: Fr.Frame, +L: Lines, +main: N.Big, +mask: N.Big, +pending: N.Big, +rows: N.Big) -> WfSized:
  (k, h) = kh
  wf.tested(F.wf_test(s, f, k, h, rows), L, main, mask, pending, C.Setting.samples(s))

def wf.test(+s: C.Setting, +f: Fr.Frame, +L: Lines, +main: N.Big, +mask: N.Big, +pending: N.Big, +rows: N.Big) -> WfSized:
  wf.kh(F.lin_group_bits([F.mk_rows(main, mask)]), s, f, L, main, mask, pending, rows)

def wf.mask_rows(none: Bool, +s: C.Setting, +f: Fr.Frame, +L: Lines, +main: N.Big, +mask: N.Big, +pending: N.Big, +rows: N.Big) -> WfSized:
  match none:
    case True{}: wf.refused(L, "once-ranges: no number of mask rows has room for the look-ups' masks")
    case False{}: wf.test(s, f, L, main, mask, pending, rows)

def wf.pad(short: Bool, +s: C.Setting, +f: Fr.Frame, +L: Lines, +main: N.Big, +pending: N.Big) -> WfSized:
  match short:
    case True{}:
      wf.refused(L, "once-ranges: a mask row is shorter than the pad")
    case False{}:
      Lines{+k_col, _, +ls, +g, _} = L
      +samples = C.Setting.samples(s)
      +mask = mask_rows_for(lookups.own(ls, k_col, []), N.Big.two_to(F.line_mask_log_ell(g)), samples)
      wf.mask_rows(C.big_zero(mask), s, f, L, main, mask, pending, lookups.rows(ls, k_col, big(samples)))

def wf.long(long: Bool, +s: C.Setting, +f: Fr.Frame, +L: Lines, +main: N.Big) -> WfSized:
  match long:
    case True{}:
      wf.refused(L, "once-ranges: a block of planes is longer than a main row")
    case False{}:
      Lines{_, _, +ls, +g, _} = L
      wf.pad(C.big_le(N.Big.two_to(F.line_mask_log_ell(g)), big(C.Setting.samples(s))), s, f, L, main, lookups.parts(ls, []))

def wf.end(e: End, +s: C.Setting, +f: Fr.Frame, +L: Lines) -> WfSized:
  End{row, long} = e
  wf.long(long, s, f, L, add(row, [1]))

def wf.layout(+s: C.Setting, +f: Fr.Frame, +L: Lines) -> WfSized:
  Lines{_, _, +ls, +g, _} = L
  wf.end(wf_layout(ls, N.Big.two_to(F.line_log_ell(g))), s, f, L)

# The first refusal of wf_sized's checks before its layout: 0 none, 1 a fault, 2 no look-up,
# 3 a look-up not admitted.
def wf.check(c: U32, +s: C.Setting, +f: Fr.Frame, +L: Lines) -> WfSized:
  match c:
    case 0: wf.layout(s, f, L)
    case 1:
      Lines{_, _, _, _, fault} = L
      wf.refused(L, "ranges: " ++ fault)
    case 2: wf.refused(L, "ranges: no look-up")
    case _: wf.refused(L, "ranges: a look-up's table, planes or parts are not admitted")

def wf_sized(+s: C.Setting, +f: Fr.Frame, +L: Lines) -> WfSized:
  Lines{_, _, +ls, _, +fault} = L
  wf.check(Bool.pick(U32, Bool.not(String.is_empty(fault)), 1, Bool.pick(U32, List.is_empty(&2, Lookup, ls), 2,
    Bool.pick(U32, lookups.bad(ls), 3, 0))), s, f, L)

# --- files.h: sized

# Sized: the derived groups, LIN for a batch and as the one-time test with their index-mask
# messages' mask rows, the ranges, the LINK proof, and why sizing failed.
type Sized is Data:
  Sized{d: F.Derived, batch: F.LinSized, batch_masks: N.Big, once: F.LinSized, once_masks: N.Big,
    ranges: WfSized, link: F.LinkSized, why: String}

def no_lin() -> F.LinSized:
  F.lin.refused("")

def no_link() -> F.LinkSized:
  F.link.refused("")

def no_wf() -> WfSized:
  wf.refused(Lines{0, [], [], F.line_of([], []), ""}, "")

def d_why(d: F.Derived) -> String:
  F.Derived{_, _, _, _, w} = d
  w

def d_set(d: F.Derived) -> C.Setting:
  F.Derived{s, _, _, _, _} = d
  s

def d_table(d: F.Derived) -> B.TableSize:
  F.Derived{_, _, _, T, _} = d
  T

def wf_why(x: WfSized) -> String:
  WfSized{_, _, _, _, _, w} = x
  w

def link_why(x: F.LinkSized) -> String:
  F.LinkSized{_, _, _, w} = x
  w

def sized.link(+d: F.Derived, +f: Fr.Frame, +batch: F.LinSized, +bm: N.Big, +once: F.LinSized, +om: N.Big, +ranges: WfSized) -> Sized:
  +l = F.link_sized(d_set(d), f, d_table(d))
  Sized{d, batch, bm, once, om, ranges, l, link_why(l)}

def sized.ranges.if(ok: Bool, +d: F.Derived, +f: Fr.Frame, +batch: F.LinSized, +bm: N.Big, +once: F.LinSized, +om: N.Big, +r: WfSized) -> Sized:
  match ok:
    case True{}: sized.link(d, f, batch, bm, once, om, r)
    case False{}: Sized{d, batch, bm, once, om, r, no_link(), wf_why(r)}

def sized.ranges(+d: F.Derived, +f: Fr.Frame, +batch: F.LinSized, +bm: N.Big, +once: F.LinSized, +om: N.Big, +L: Lines) -> Sized:
  +r = wf_sized(d_set(d), f, L)
  sized.ranges.if(String.is_empty(wf_why(r)), d, f, batch, bm, once, om, r)

def sized.once.if(ok: Bool, +d: F.Derived, +f: Fr.Frame, +batch: F.LinSized, +bm: N.Big, +once: F.LinSized, +om: N.Big, +L: Lines) -> Sized:
  match ok:
    case True{}: sized.ranges(d, f, batch, bm, once, om, L)
    case False{}: Sized{d, batch, bm, once, om, no_wf(), no_link(), F.lin_why(once)}

def L_lookups(L: Lines) -> List<&2, Lookup>:
  Lines{_, _, ls, _, _} = L
  ls

def sized.once.masks(none: Bool, +d: F.Derived, +f: Fr.Frame, +index_rows: N.Big, +batch: F.LinSized, +bm: N.Big, +om: N.Big, +L: Lines) -> Sized:
  match none:
    case True{}:
      Sized{d, batch, bm, no_lin(), [], no_wf(), no_link(), "once-own: no number of mask rows holds the entries that the ranges and the joining take"}
    case False{}:
      +once = F.lin_sized(d_set(d), F.with_input_mask_rows(F.lin_lines(f, index_rows, True{}), om), d_table(d))
      sized.once.if(String.is_empty(F.lin_why(once)), d, f, batch, bm, once, om, L)

def sized.once(+d: F.Derived, +f: Fr.Frame, +index_rows: N.Big, +batch: F.LinSized, +bm: N.Big, +shape: WfShape) -> Sized:
  Fr.Frame{_, _, _, _, _, _, +part, _, _, _, _, +w} = f
  WfShape{_, +rows, +xs} = shape
  +L = wf_lines(WfShape{w, rows, xs}, F.group_line(f, 7n), part)
  +om = mask_rows_for(wf_index_mask_entries(L_lookups(L), w), N.Big.two_to(F.line_mask_log_ell(F.group_line(f, 6n))), 1)
  sized.once.masks(C.big_zero(om), d, f, index_rows, batch, bm, om, L)

def d_last(d: F.Derived) -> List<&2, B.Stage>:
  F.Derived{_, _, last, _, _} = d
  F.sz_stages(last)

def sized.request(fault: String, +d: F.Derived, +f: Fr.Frame, +index_rows: N.Big, +batch: F.LinSized, +bm: N.Big, +shape: WfShape) -> Sized:
  match fault:
    case SNil{}: sized.once(d, f, index_rows, batch, bm, shape)
    case SCon{_, _}: Sized{d, batch, bm, no_lin(), [], no_wf(), no_link(), fault}

def sized.batch.if(ok: Bool, +d: F.Derived, +f: Fr.Frame, +ls: List<&2, List<&2, Msg>>, +index_rows: N.Big, +batch: F.LinSized, +bm: N.Big, +shape: WfShape) -> Sized:
  match ok:
    case True{}: sized.request(req_fault(ls, d_last(d), 1), d, f, index_rows, batch, bm, shape)
    case False{}: Sized{d, batch, bm, no_lin(), [], no_wf(), no_link(), F.lin_why(batch)}

def sized.batch.masks(none: Bool, +d: F.Derived, +f: Fr.Frame, +ls: List<&2, List<&2, Msg>>, +index_rows: N.Big, +bm: N.Big, +shape: WfShape) -> Sized:
  match none:
    case True{}:
      Sized{d, no_lin(), [], no_lin(), [], no_wf(), no_link(), "own: no number of mask rows holds the entries that a request's rows on the table take"}
    case False{}:
      +batch = F.lin_sized(d_set(d), F.with_input_mask_rows(F.lin_lines(f, index_rows, False{}), bm), d_table(d))
      sized.batch.if(String.is_empty(F.lin_why(batch)), d, f, ls, index_rows, batch, bm, shape)

def sized.batch(+d: F.Derived, +f: Fr.Frame, +ls: List<&2, List<&2, Msg>>, +index_rows: N.Big, +pending: N.Big, +shape: WfShape) -> Sized:
  Fr.Frame{_, _, _, _, _, _, _, _, _, _, _, +w} = f
  +entries = add(pending, Bool.pick(N.Big, C.big_lt([1], pending), batt_masks(w), []))
  +bm = mask_rows_for(entries, N.Big.two_to(F.line_mask_log_ell(F.group_line(f, 3n))), 1)
  sized.batch.masks(C.big_zero(bm), d, f, ls, index_rows, bm, shape)

def sized.derived(ok: Bool, +d: F.Derived, +f: Fr.Frame, +ls: List<&2, List<&2, Msg>>, +index_rows: N.Big, +pending: N.Big, +y: G.Layout) -> Sized:
  match ok:
    case True{}: sized.batch(d, f, ls, index_rows, pending, wf_shape_of_layout(y, 0))
    case False{}: Sized{d, no_lin(), [], no_lin(), [], no_wf(), no_link(), d_why(d)}

def layout_rows(y: G.Layout) -> N.Big:
  G.Layout{_, rows, _} = y
  nat(rows)

# sized(par, sub) from the public files: the frame lines, layout.txt's group lines and the
# committed matrix's layout. The request leaves one pending claim per group of layers and one for
# the head: (segments + 1) / 2.
def sized(+f: Fr.Frame, +gs: List<&2, L.Group>, +y: G.Layout) -> Sized:
  +ls = req_links(gs)
  +index_rows = layout_rows(y)
  +d = F.derive(f, frame_shape_of(f, ls, index_rows))
  +pending = nat(Nat.div(Nat.add(List.length(&2, List<&2, Msg>, ls), 1n), 2n))
  sized.derived(String.is_empty(d_why(d)), d, f, ls, index_rows, pending, y)
