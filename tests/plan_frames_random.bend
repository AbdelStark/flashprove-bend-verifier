import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C
import ../src/plan_plans.bend as P
import ../src/plan_blocks.bend as B
import ../src/plan_frames.bend as F
import ../src/policy_frame.bend as Fr

# Differential test of src/plan_frames.bend against the pinned derive.h, lin_frame.h, link_frame.h,
# wf_frame.h and files.h: the frame lines of record.f2.txt and target_small_f2/policy.txt, and
# perturbations of them drawn from xorshift32, through derive, sized_table and the ranges' test,
# with the checksums of scripts/plan-frames-reference.cpp. The expected lines are that program's
# output with 2 perturbations; `make plan-frames-diff` compares more (an argument: how many).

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

def next(+s: U32) -> U32:
  +a = U32.xor(s, U32.shln(s, 13n))
  +b = U32.xor(a, U32.shrn(a, 17n))
  U32.xor(b, U32.shln(b, 5n))

def draw(k: Nat, +s: U32) -> List<&2, U32>:
  match k:
    case 0n: []
    case 1n+j:
      +t = next(s)
      t <> draw(j, t)

def after(k: Nat, +s: U32) -> U32:
  match k:
    case 0n: s
    case 1n+j: after(j, next(s))

def at(xs: List<&2, U32>, i: Nat) -> U32:
  match xs i:
    case Nil{} _: 0
    case x <> _ 0n: x
    case _ <> rest 1n+j: at(rest, j)

def odd(+x: U32) -> Bool:
  U32.is_eq(U32.and(x, 1), 1)

# --- checksums

def mix(+acc: U32, +x: U32) -> U32:
  U32.add(U32.mul(acc, 31), x)

def limbs(xs: N.Big, +acc: U32) -> U32:
  match xs:
    case []: acc
    case x <> rest: limbs(rest, mix(acc, x))

def num(+acc: U32, +x: N.Big) -> U32:
  mix(limbs(x, acc), U32.from_nat(List.length(&2, U32, x)))

def chars(s: String, +acc: U32) -> U32:
  match s:
    case SNil{}: acc
    case SCon{c, rest}: chars(rest, mix(acc, Char.to_u32(c)))

def str(+acc: U32, +s: String) -> U32:
  mix(chars(s, acc), U32.from_nat(String.length(s)))

def real(+acc: U32, x: N.Real) -> U32:
  N.Real{m, e} = x
  mix(num(acc, m), e)

def code(+acc: U32, c: C.CodeSize) -> U32:
  C.CodeSize{_, log_n, ell, r, _} = c
  num(num(mix(acc, log_n), ell), r)

def delta(+acc: U32, b: N.Bound) -> U32:
  N.Bound{lo, hi, _} = b
  real(real(acc, lo), hi)

def stage(+s: C.Setting, x: B.Stage, +acc: U32) -> U32:
  B.Stage{+g, t, _} = x
  B.GroupSize{_, main, mask, k, h, slots, _, m} = g
  +a = B.analysis(s, g)
  delta(num(num(num(num(mix(mix(code(code(acc, main), mask), k), h), slots), m), t), B.a_list(a)), B.px_delta(B.a_at(a)))

def stages.go(xs: List<&2, B.Stage>, +s: C.Setting, +acc: U32) -> U32:
  match xs:
    case []: acc
    case x <> rest: stages.go(rest, s, stage(s, x, acc))

def stages(+acc: U32, +s: C.Setting, +xs: List<&2, B.Stage>) -> U32:
  mix(stages.go(xs, s, acc), U32.from_nat(List.length(&2, B.Stage, xs)))

def sizes(+acc: U32, +s: C.Setting, x: F.Sizes) -> U32:
  F.Sizes{_, t, st} = x
  stages(num(acc, t), s, st)

def lin(+acc: U32, +s: C.Setting, x: F.LinSized) -> U32:
  F.LinSized{f, o, w, columns, batches, _} = x
  num(num(sizes(sizes(sizes(acc, s, f), s, o), s, w), columns), batches)

def link(+acc: U32, +s: C.Setting, x: F.LinkSized) -> U32:
  F.LinkSized{l, cf, cfu, _} = x
  num(num(sizes(acc, s, l), cf), cfu)

def derived(+acc: U32, d: F.Derived) -> U32:
  F.Derived{+s, +l, last, T, why} = d
  B.TableSize{_, _, _, P.TableDistances{a, b, c, e}} = T
  num(num(num(num(sizes(stages(num(str(acc, why), F.sz_t(l)), s, [B.Stage{F.sz_g(l), F.sz_t(l), []}]), s, last), a), b), c), e)

def sized(+acc: U32, z: F.Sized) -> U32:
  F.Sized{+s, _, batch, once, l, why} = z
  link(lin(lin(str(acc, why), s, batch), s, once), s, l)

def ranges(+acc: U32, +s: C.Setting, o: F.Out) -> U32:
  F.Out{x, why} = o
  str(sizes(acc, s, x), why)

# A configuration: its frame lines, the link's k, the ranges' k and h, the matrix rows.
type Config is Data:
  Config{f: Fr.Frame, link_k: U32, ranges_k: U32, ranges_h: U32, rows: N.Big}

def frame_shape(+k: U32, +rows: N.Big) -> F.FrameShape:
  F.FrameShape{k, 1, 0, [1], [8], N.Big.two_to(16), rows}

def run(+acc: U32, c: Config) -> U32:
  Config{+f, k, rk, rh, +rows} = c
  +s = F.setting_of(f)
  ranges(sized(derived(acc, F.derive(f, frame_shape(k, rows))), F.sized_table(f, rows)), s, F.wf_test(s, f, rk, rh, N.Big.two_to(16)))

# --- perturbations

def nudge(+x: U32, +up: Bool) -> U32:
  Bool.pick(U32, up, U32.add(x, 1), Bool.pick(U32, U32.is_zero(x), 1, U32.sub(x, 1)))

def nudge_at(xs: Fr.Words, i: Nat, +up: Bool) -> Fr.Words:
  match xs i:
    case Nil{} _: []
    case x <> rest 0n: nudge(x, up) <> rest
    case x <> rest 1n+j: x <> nudge_at(rest, j, up)

def set_at(xs: Fr.Words, i: Nat, +v: U32) -> Fr.Words:
  match xs i:
    case Nil{} _: []
    case _ <> rest 0n: v <> rest
    case x <> rest 1n+j: x <> set_at(rest, j, v)

def nudge_line(xs: List<&2, Fr.Words>, g: Nat, +i: Nat, +up: Bool) -> List<&2, Fr.Words>:
  match xs g:
    case Nil{} _: []
    case x <> rest 0n: nudge_at(x, i, up) <> rest
    case x <> rest 1n+j: x <> nudge_line(rest, j, i, up)

def set_line(xs: List<&2, Fr.Words>, g: Nat, +i: Nat, +v: U32) -> List<&2, Fr.Words>:
  match xs g:
    case Nil{} _: []
    case x <> rest 0n: set_at(x, i, v) <> rest
    case x <> rest 1n+j: x <> set_line(rest, j, i, v)

def nth_len(xs: List<&2, Fr.Words>, g: Nat) -> U32:
  match xs g:
    case Nil{} _: 1
    case x <> _ 0n: U32.from_nat(List.length(&2, U32, x))
    case _ <> rest 1n+j: nth_len(rest, j)

def perturb(c: Config, +u: List<&2, U32>) -> Config:
  Config{f, lk, rk, rh, +rows} = c
  Fr.Frame{+sec, +slots, salt, +work, +gs, +ss, ranges, b, n, i, +m, +w} = f
  +g = U32.to_nat(U32.mod(at(u, 1n), 8))
  +kind = U32.mod(at(u, 2n), 10)
  +up = odd(at(u, 3n))
  +st = U32.mod(at(u, 4n), U32.div(nth_len(ss, g), 4))
  +field = U32.to_nat(U32.add(U32.mul(4, st), U32.mod(at(u, 5n), 4)))
  +gs1 = Bool.pick(List<&2, Fr.Words>, U32.is_lt(kind, 4), nudge_line(gs, g, Nat.add(U32.to_nat(kind), 1n), up), gs)
  +ss1 = Bool.pick(List<&2, Fr.Words>, U32.is_eq(kind, 4), nudge_line(ss, g, field, up), ss)
  +sec1 = Bool.pick(U32, U32.is_eq(kind, 5), Bool.pick(U32, up, 136, 120), sec)
  +work1 = Bool.pick(List<&2, Fr.Words>, U32.is_eq(kind, 6), set_line(work, 3n, 0n, Bool.pick(U32, up, 24, 16)), work)
  +m1 = Bool.pick(U32, U32.is_eq(kind, 7), Bool.pick(U32, up, U32.add(m, 1000), U32.sub(m, 1000)), m)
  +w1 = Bool.pick(U32, U32.is_eq(kind, 8), nudge(w, up), w)
  +last = U32.is_eq(kind, 9)
  +rows1 = Bool.pick(N.Big, last, Bool.pick(N.Big, up, N.Big.add(rows, rows), N.Big.shr(rows, 1)), rows)
  +slots1 = Bool.pick(U32, last, Bool.pick(U32, up, 128, 32), slots)
  Config{Fr.Frame{sec1, slots1, salt, work1, gs1, ss1, ranges, b, n, i, m1, w1}, lk, rk, rh, rows1}

def perturbed(k: Nat, +s: U32, +r: Config, +m: Config, +acc: U32) -> U32:
  match k:
    case 0n: acc
    case 1n+j:
      +u = draw(8n, s)
      perturbed(j, after(8n, s), r, m, run(acc, perturb(Bool.pick(Config, odd(at(u, 0n)), m, r), u)))

def report(+r: Config, +m: Config, +n: Nat) -> String:
  "bundled " ++ U32.show(run(run(0, r), m)) ++ "\nperturbed " ++ U32.show(perturbed(n, 2463534242, r, m, 0))

def count(args: List<String>) -> Nat:
  match args:
    case [_, n]: Maybe.default(&2, Nat, Nat.read(n), 2n)
    case _: 2n

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    r : Fr.Frame <- Fr.parse(record())
    m : Fr.Frame <- Fr.parse(small())
    IO.print(report(Config{r, 8, 4, 4, N.Big.of_u32(3076096)}, Config{m, 9, 3, 3, N.Big.of_u32(59392)}, count(args)))
#|bundled 2075281520
#|perturbed 567137752
