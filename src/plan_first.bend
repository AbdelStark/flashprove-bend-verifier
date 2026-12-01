import Base
import ./plan_numbers.bend as N
import ./plan_codes.bend as C
import ./plan_plans.bend as P
import ./plan_blocks.bend as B
import ./plan_frames.bend as F
import ./plan_shapes.bend as S
import ./plan_chains.bend as K
import ./policy_frame.bend as Fr
import ./plan_segments.bend as Sg

# A proof file's first chain: a port of the pinned blocks/iop/req.h (req_groups with the kept
# messages' shapes, req_plan) and blocks/frame/files.h (file_proof's first chain), on the
# request's segments that src/plan_shapes.bend reads from layout.txt. Each def names the C++ it
# ports. The sub-proofs' own rounds come from `sub_rounds`.

# --- The sub-proofs' rounds after each commit point (ReqSubPlan)

# SubNone: no sub-proof rounds; the frame's own rounds alone. SubSegs: each segment's planner
# (src/plan_segments.bend), in the links' order.
type SubPlan is Data:
  SubNone{}
  SubSegs{segs: List<&2, Sg.Seg>}

def sub_seg(xs: List<&2, Sg.Seg>, +d: P.Draft, +link: Nat, +moment: U32) -> P.Draft:
  match xs:
    case []: d
    case +x <> rest:
      match link:
        case 0n: Sg.seg_rounds(x, d, moment)
        case 1n+j: sub_seg(rest, d, j, moment)

def sub_rounds(sub: SubPlan, +d: P.Draft, +link: U32, +moment: U32) -> P.Draft:
  match sub:
    case SubNone{}: d
    case SubSegs{xs}: sub_seg(xs, d, U32.to_nat(link), moment)

# --- req.h: req_groups, keeping each kept message whole

# A message that later segments still read, and for how many more.
type Live is Data:
  Live{m: S.Msg, left: U32}

# ReqGroup: k, h and the kept targets (the messages sent again in this group).
type FG is Data:
  FG{k: U32, h: U32, kept: List<&2, S.Msg>}

def fg_k(g: FG) -> U32:
  FG{k, _, _} = g
  k

def fg_h(g: FG) -> U32:
  FG{_, h, _} = g
  h

def fg_kept(g: FG) -> List<&2, S.Msg>:
  FG{_, _, x} = g
  x

def msg_main(m: S.Msg) -> N.Big:
  S.Msg{x, _, _, _, _} = m
  x

def msg_mask(m: S.Msg) -> N.Big:
  S.Msg{_, _, x, _, _} = m
  x

def msg_moment(m: S.Msg) -> U32:
  S.Msg{_, _, _, x, _} = m
  x

def msg_life(m: S.Msg) -> U32:
  S.Msg{_, _, _, _, x} = m
  x

# The alive messages entering a group: (still alive, main rows of those that end, kept targets).
type Enter is Data:
  Enter{still: List<&2, Live>, main: N.Big, kept: List<&2, S.Msg>}

def enter(xs: List<&2, Live>, +still: List<&2, Live>, +main: N.Big, +kept: List<&2, S.Msg>) -> Enter:
  match xs:
    case []: Enter{List.reverse(&2, Live, still), main, List.reverse(&2, S.Msg, kept)}
    case Live{+m, +left} <> rest:
      +again = U32.is_lt(1, left)
      enter(rest, Bool.pick(List<&2, Live>, again, Live{m, U32.sub(left, 1)} <> still, still),
        Bool.pick(N.Big, again, main, S.add(main, S.block(msg_main(m)))), m <> kept)

type Sent is Data:
  Sent{alive: List<&2, Live>, main: N.Big, mask: N.Big}

def sent(ms: List<&2, S.Msg>, +alive: List<&2, Live>, +main: N.Big, +mask: N.Big) -> Sent:
  match ms:
    case []: Sent{alive, main, mask}
    case +m <> rest:
      +life = msg_life(m)
      +kept = U32.is_ne(life, 0)
      sent(rest, Bool.pick(List<&2, Live>, kept, List.append(&2, Live, alive, [Live{m, life}]), alive),
        Bool.pick(N.Big, kept, main, S.add(main, S.block(msg_main(m)))), S.add(mask, S.block(msg_mask(m))))

def group(+s: Sent, +kept: List<&2, S.Msg>) -> FG:
  Sent{_, main, mask} = s
  +h = C.ceil_log2(mask)
  FG{B.u32_max(B.u32_max(C.ceil_log2(main), h), 1), h, kept}

def sent_alive(s: Sent) -> List<&2, Live>:
  Sent{a, _, _} = s
  a

def enter_kept(e: Enter) -> List<&2, S.Msg>:
  Enter{_, _, k} = e
  k

def step(+e: Enter, +msgs: List<&2, S.Msg>, +carried: Bool) -> Sent:
  Enter{+still, +main, _} = e
  sent(msgs, still, S.add(main, Bool.pick(N.Big, carried, [2], [])), [])

def groups.go(ls: List<&2, List<&2, S.Msg>>, +alive: List<&2, Live>, +carried: Bool, +acc: List<&2, FG>) -> List<&2, FG>:
  match ls:
    case []:
      +e = enter(alive, [], [], [])
      List.reverse(&2, FG, group(step(e, [], carried), enter_kept(e)) <> acc)
    case +msgs <> rest:
      +e = enter(alive, [], [], [])
      +s = step(e, msgs, carried)
      groups.go(rest, sent_alive(s), True{}, group(s, enter_kept(e)) <> acc)

# req_groups: one group per segment, then the last test's.
def req_groups(+ls: List<&2, List<&2, S.Msg>>) -> List<&2, FG>:
  groups.go(ls, [], False{}, [])

# --- req.h: req_plan

# What req_plan reads besides the plan: the codes (the segments' two have number 0), the request's
# answers, the segments' group, the last test's stages, the group `at_start` is priced in, and the
# index-mask message (`at_start`, leaf class 1).
type Req is Data:
  Req{codes: K.Codes, answers: U32, group: B.GroupSize, last: List<&2, B.Stage>, at_start: B.GroupSize, masks: K.Notice, sub: SubPlan}

def mk_req(+codes: K.Codes, +answers: U32, +group: B.GroupSize, +last: List<&2, B.Stage>, +at_start: B.GroupSize, +masks: K.Notice, +sub: SubPlan) -> Req:
  Req{codes, answers, group, last, at_start, masks, sub}

def notice(+answers: U32, m: S.Msg) -> K.Notice:
  S.Msg{main, deg, mask, _, _} = m
  K.mk_notice(K.mk_shape("", 0, 0, main, deg, mask, answers), 0)

def notices(ms: List<&2, S.Msg>, +answers: U32) -> List<&2, K.Notice>:
  match ms:
    case []: []
    case m <> rest: notice(answers, m) <> notices(rest, answers)

def at_moment(ms: List<&2, S.Msg>, +moment: U32) -> List<&2, S.Msg>:
  match ms:
    case []: []
    case +m <> rest:
      +more = at_moment(rest, moment)
      Bool.pick(List<&2, S.Msg>, U32.is_eq(msg_moment(m), moment), m <> more, more)

def moments(ms: List<&2, S.Msg>, +acc: U32) -> U32:
  match ms:
    case []: acc
    case m <> rest: moments(rest, U32.add(msg_moment(m), 1))

def main_rows(ms: List<&2, S.Msg>, +acc: N.Big) -> N.Big:
  match ms:
    case []: acc
    case m <> rest: main_rows(rest, S.add(acc, msg_main(m)))

def o_answers(o: K.OShape) -> U32:
  K.OShape{_, _, _, _, _, _, a} = o
  a

def answers_of(ns: List<&2, K.Notice>, +acc: N.Big) -> N.Big:
  match ns:
    case []: acc
    case n <> rest: answers_of(rest, S.add(acc, S.big(o_answers(K.n_shape(n)))))

# req_plan's `send`: a sample of each oracle message with answers; the last `riders` are priced
# with the list size of z.at_start.
def sampled(ns: List<&2, K.Notice>, +codes: K.Codes, +g: B.GroupSize, +rider: B.GroupSize, +left: U32, +riders: U32) -> List<&2, B.SampleSize>:
  match ns:
    case []: []
    case +n <> rest:
      +o = K.n_shape(n)
      +more = sampled(rest, codes, g, rider, U32.sub(left, 1), riders)
      Bool.pick(List<&2, B.SampleSize>, U32.is_zero(o_answers(o)), more,
        K.mk_sample(K.cube_bits(codes, o), [Bool.pick(B.GroupSize, U32.is_lt(riders, left), g, rider)]) <> more)

def send(+d: P.Draft, +r: Req, +place: String, +ns: List<&2, K.Notice>, +g: B.GroupSize, +riders: U32, +own: Bool) -> P.Draft:
  Req{+codes, _, _, _, +at, _, _} = r
  B.plan_send(d, place, sampled(ns, codes, g, at, U32.from_nat(List.length(&2, K.Notice, ns)), riders), K.tree_count(codes, ns), own)

def r_codes(r: Req) -> K.Codes:
  Req{c, _, _, _, _, _, _} = r
  c

def r_answers(r: Req) -> U32:
  Req{_, a, _, _, _, _, _} = r
  a

def r_group(r: Req) -> B.GroupSize:
  Req{_, _, g, _, _, _, _} = r
  g

def r_last(r: Req) -> List<&2, B.Stage>:
  Req{_, _, _, l, _, _, _} = r
  l

def r_masks(r: Req) -> K.Notice:
  Req{_, _, _, _, _, m, _} = r
  m

def r_sub(r: Req) -> SubPlan:
  Req{_, _, _, _, _, _, s} = r
  s

# The plan's scope is restored after each sub-proof's rounds.
def sub_proof(+d: P.Draft, +r: Req, +link: U32, +moment: U32) -> P.Draft:
  P.Draft.begin_scope(sub_rounds(r_sub(r), d, link, moment), P.Draft.scope(d))

# The state between segments: the plan, the group closed last, the trees holding the present group's
# rows, where it was closed, and the rows that the last switch carries.
type St is Data:
  St{d: P.Draft, g: B.GroupSize, trees: List<&2, B.TreeSize>, before: String, carried: N.Big}

def link_name(+l: U32) -> String:
  "link " ++ Nat.show(Nat.add(U32.to_nat(l), 1n))

# What one group of req_plan leaves: the state for the next, if any, and the plan.
type Step is Data:
  Step{next: Maybe<&2, St>, d: P.Draft}

# The later commit points of a segment: send their messages, then the sub-proof's rounds.
type Later is Data:
  Later{d: P.Draft, trees: List<&2, B.TreeSize>, rows: N.Big}

def later(k: Nat, +r: Req, +ms: List<&2, S.Msg>, +l: U32, +moment: U32, +x: Later) -> Later:
  match k:
    case 0n: x
    case 1n+(+j):
      Later{+d, +trees, +rows} = x
      +place = link_name(l)
      +codes = r_codes(r)
      +ns = notices(at_moment(ms, moment), r_answers(r))
      +d1 = sub_proof(send(d, r, place, ns, r_group(r), 0, True{}), r, l, moment)
      later(j, r, ms, l, U32.add(moment, 1), Later{d1, List.append(&2, B.TreeSize, trees, K.tree_sizes(codes, ns)), answers_of(ns, rows)})

def kept_notices(+r: Req, +g: FG) -> List<&2, K.Notice>:
  notices(fg_kept(g), r_answers(r))

def carried_notice(+r: Req) -> K.Notice:
  K.mk_notice(K.mk_shape("carried", 0, 0, [2], 3, [], r_answers(r)), 0)

def fold_notice(+g: FG) -> K.Notice:
  K.fold_mask_notice([K.mk_stage(0, 0, fg_k(g), fg_h(g))], 0)

def next_kept(gs: List<&2, FG>) -> List<&2, S.Msg>:
  match gs:
    case []: []
    case g <> _: fg_kept(g)

def with_kh(+g: B.GroupSize, +name: String, +k: U32, +h: U32, +slots: N.Big) -> B.GroupSize:
  B.GroupSize{_, +main, +mask, _, _, _, +rule, +m} = g
  B.GroupSize{name, main, mask, k, h, slots, rule, m}

# The switch into group l > 0: the code switch's positions on the previous group (LOC).
def switch(first: Bool, +x: St, +g: FG, +r: Req) -> St:
  match first:
    case True{}: x
    case False{}:
      St{+d, +gp, +trees, +before, _} = x
      +laid = B.plan_loc(d, before, gp, trees)
      +t = B.Laid.x(laid)
      +kept = fg_kept(g)
      +old = N.Big.mul(S.big(r_answers(r)), S.nat(List.length(&2, S.Msg, kept)))
      St{B.Laid.d(laid), gp, trees, before, S.add(S.add([1], old), N.Big.mul(t, S.add([3], main_rows(kept, []))))}

# A segment's close: BAT on its rows, then FOLD in its group.
def req.close(x: Later, +r: Req, +g: FG, +rest: List<&2, FG>, +carried: N.Big, +open: N.Big, +place: String) -> Step:
  Later{+d2, +trees2, +rows2} = x
  +slots = B.pow2_at_least(S.add([1], main_rows(next_kept(rest), [])))
  +g1 = with_kh(r_group(r), place, fg_k(g), fg_h(g), slots)
  +d3 = B.plan_fold(B.plan_bat(d2, place, [g1], S.add(S.add(open, carried), rows2)), place, g1, 0)
  Step{Some{St{d3, g1, trees2, place, carried}}, d3}

# After the switch: the last group's proximity test, or a segment's sub-proof and later commit points.
def req.segment(is_link: Bool, +d: P.Draft, +r: Req, +g: FG, +rest: List<&2, FG>, +msgs: List<&2, S.Msg>, +l: U32, +trees: List<&2, B.TreeSize>, +carried: N.Big, +sample_rows: N.Big, +open: N.Big, +place: String) -> Step:
  match is_link:
    case False{}:
      Step{None{}, B.plan_iopp(d, place, r_last(r), trees, S.add(carried, sample_rows), 0, True{})}
    case True{}:
      +d1 = sub_proof(d, r, l, 0)
      +n = moments(msgs, 0)
      req.close(later(U32.to_nat(U32.sub(n, 1)), r, msgs, l, 1, Later{d1, trees, sample_rows}), r, g, rest, carried, open, place)

def req.switched(x: St, +is_link: Bool, +r: Req, +g: FG, +rest: List<&2, FG>, +msgs: List<&2, S.Msg>, +l: U32, +trees: List<&2, B.TreeSize>, +sample_rows: N.Big, +open: N.Big, +place: String) -> Step:
  St{+d, _, _, _, +carried} = x
  req.segment(is_link, d, r, g, rest, msgs, l, trees, carried, sample_rows, open, place)

# One segment's or the last group's part of req_plan: plain scalars, the first SEND (with the
# carried message, the kept ones and the fold mask; at l = 0 also `at_start`), the switch's LOC.
def req.group(+x: St, +r: Req, +g: FG, +rest: List<&2, FG>, +ms: Maybe<&2, List<&2, S.Msg>>, +l: U32, +plain: Bool, +open: N.Big) -> Step:
  St{+d0, +gp, +tp, +bp, +cp} = x
  +is_link = Bool.not(Maybe.is_none(&2, List<&2, S.Msg>, ms))
  +msgs = Maybe.default(&2, List<&2, S.Msg>, ms, [])
  +first = U32.is_zero(l)
  +codes = r_codes(r)
  +place = Bool.pick(String, is_link, link_name(l), "last group")
  +head = List.append(&2, K.Notice, Bool.pick(List<&2, K.Notice>, first, [], [carried_notice(r)]), kept_notices(r, g))
  +own = List.append(&2, K.Notice, List.append(&2, K.Notice, head, notices(at_moment(msgs, 0), r_answers(r))), [fold_notice(g)])
  +first_trees = K.tree_sizes(codes, own)
  +sample_rows = answers_of(own, [])
  +all = List.append(&2, K.Notice, own, Bool.pick(List<&2, K.Notice>, first, [r_masks(r)], []))
  +d1 = Bool.pick(P.Draft, is_link && plain, B.plan_none(B.plan_scalars(d0, "plain scalars", place, [1]), P.R_REPLY(), place), d0)
  +g_send = Bool.pick(B.GroupSize, is_link, r_group(r), K.stages_g0(r_last(r)))
  +d2 = send(d1, r, place, all, g_send, Bool.pick(U32, first, 1, 0), first)
  req.switched(switch(first, St{d2, gp, tp, bp, cp}, g, r), is_link, r, g, rest, msgs, l, first_trees, sample_rows, open, place)

# req_plan's loop over the groups; it stops after the last test's group.
def req.go(gs: List<&2, FG>, +ls: List<&2, List<&2, S.Msg>>, +r: Req, +p: Step, +l: U32, +n: U32) -> P.Draft:
  match gs:
    case []:
      Step{_, d} = p
      d
    case +g <> +rest:
      Step{next, d} = p
      match next:
        case None{}: d
        case Some{x}:
          +ms = List.head(&2, List<&2, S.Msg>, ls)
          +plain = U32.is_eq(U32.add(l, 1), n)
          req.go(rest, List.tail(&2, List<&2, S.Msg>, ls), r, req.group(x, r, g, rest, ms, l, plain, [1]), U32.add(l, 1), n)

# req_plan: the frame's rounds, segment by segment, then the last test. One open row per segment
# (cp_verify: a sub-proof ends in one equation); the last segment has the one plain scalar.
def req_plan(+d: P.Draft, +r: Req, +ls: List<&2, List<&2, S.Msg>>) -> P.Draft:
  +g = r_group(r)
  req.go(req_groups(ls), ls, r, Step{Some{St{d, g, [], "", []}}, d}, 0, U32.from_nat(List.length(&2, List<&2, S.Msg>, ls)))

# --- files.h: file_proof's first chain

def k_col(S: K.LinShape) -> U32:
  K.LinShape{_, v, _, _, _, _, k_lo, _, _, _, _, _, _, _, _, _, _} = S
  U32.add(k_lo, v)

# file_proof's first chain: req_plan, BATT on the pending claims if several, LIN's first message, the seal.
def first_chain(+s: C.Setting, +f: Fr.Frame, +codes: K.Codes, +S: K.LinShape, +x: F.LinSized, +d: F.Derived, +ls: List<&2, List<&2, S.Msg>>, +pending: N.Big, +sub: SubPlan) -> P.Planned:
  Fr.Frame{_, +slots, _, _, _, _, _, _, _, _, _, _} = f
  F.LinSized{_, _, +own, _, _, _} = x
  F.Derived{_, +link, +last, _, _} = d
  +r = mk_req(codes, C.Setting.samples(s), F.sz_g(link), F.sz_stages(last), K.g0(own), K.mk_notice(K.ls_input(S), 1), sub)
  +d0 = B.plan_chain_start(K.new_chain(s, C.ScopeRequest{}), "first chain", True{})
  +d1 = req_plan(d0, r, ls)
  +d2 = Bool.pick(P.Draft, C.big_lt([1], pending), B.plan_batt(d1, "rows on the table", pending, k_col(S)), d1)
  P.Draft.finish(B.plan_seal(B.plan_lin_first(d2, "table", K.lin_size_of(codes, S, x, S.big(slots), False{})), "first chain"))
