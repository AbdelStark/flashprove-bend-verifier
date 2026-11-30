import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C

# Differential test of src/plan_codes.bend against the pinned blocks/numbers/codes.h: the same
# pseudo-random cases as scripts/plan-codes-reference.cpp, one checksum per function. The expected
# lines are that program's output for 300 cases; `make plan-codes-diff` compares 10,000 cases
# natively. An optional argument sets the number of cases.

def next(+s: U32) -> U32:
  +a = U32.xor(s, U32.shln(s, 13n))
  +b = U32.xor(a, U32.shrn(a, 17n))
  U32.xor(b, U32.shln(b, 5n))

def draw(k: Nat, +s: U32) -> List<&2, U32>:
  match k:
    case 0n:
      []
    case 1n+j:
      +t = next(s)
      t <> draw(j, t)

def after(k: Nat, +s: U32) -> U32:
  match k:
    case 0n:
      s
    case 1n+j:
      after(j, next(s))

def at(xs: List<&2, U32>, i: Nat) -> U32:
  match xs i:
    case Nil{} _:
      0
    case x <> _ 0n:
      x
    case _ <> rest 1n+j:
      at(rest, j)

def vbig(+x: N.Big) -> List<&2, U32>:
  List.append(&2, U32, x, [U32.from_nat(List.length(&2, U32, x))])

def vreal(x: N.Real) -> List<&2, U32>:
  N.Real{m, e} = x
  List.append(&2, U32, vbig(m), [e])

def vbound(x: N.Bound) -> List<&2, U32>:
  N.Bound{lo, hi, bad} = x
  List.append(&2, U32, List.append(&2, U32, vreal(lo), vreal(hi)), [Bool.to_u32(bad)])

def cat(xs: List<&2, U32>, ys: List<&2, U32>) -> List<&2, U32>:
  List.append(&2, U32, xs, ys)

def vprox(x: C.Proximity) -> List<&2, U32>:
  C.Proximity{a, d, e, m, f, src, c, l} = x
  cat(cat(cat(vbound(a), vbound(d)), cat(vbound(e), vbig(m))),
    cat([Bool.to_u32(f), Bool.to_u32(C.Source.is_third(src))], cat(vbound(c), vbig(l))))

def vlist(p: Bool & N.Big) -> List<&2, U32>:
  (bad, l) = p
  Bool.to_u32(bad) <> vbig(l)

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def agree_of(x: C.Proximity) -> N.Bound:
  C.Proximity{a, _, _, _, _, _, _, _} = x
  a

def extra(+a: U32, +b: U32) -> N.Bound:
  +k = U32.mod(a, 3)
  Bool.pick(N.Bound, U32.is_eq(k, 0), C.exact(0),
    Bool.pick(N.Bound, U32.is_eq(k, 1), N.Bound.ratio([1], N.Big.two_to(U32.add(100, U32.mod(b, 100)))),
      N.Bound.ratio(big(b), N.Big.two_to(160))))

def results(+w: List<&2, U32>) -> List<&2, List<&2, U32>>:
  +st = Bool.pick(C.Setting, U32.is_ne(U32.and(at(w, 0n), 1), 0), C.setting_m61(), C.setting_goldilocks())
  +log_n = U32.add(1, U32.mod(at(w, 1n), 30))
  +n = U32.shln(1, U32.to_nat(log_n))
  +ell = U32.mod(at(w, 2n), U32.add(U32.add(n, U32.shrn(n, 1n)), 1))
  +r = Bool.pick(U32, U32.is_eq(U32.mod(at(w, 3n), 3), 0), 0, U32.mod(at(w, 4n), U32.add(U32.shrn(n, 2n), 2)))
  +c = {C.CodeSize{"c", log_n, big(ell), big(r), False{}} : C.CodeSize}
  +agree = N.Bound.ratio(big(U32.mod(at(w, 5n), U32.add(n, 1))), big(n))
  +m = Bool.pick(N.Big, U32.is_eq(U32.mod(at(w, 8n), 4), 0), big(at(w, 9n)), big(U32.mod(at(w, 9n), 200)))
  +bits = U32.mod(at(w, 10n), 160)
  +ex = extra(at(w, 11n), at(w, 12n))
  +factor = big(U32.mod(at(w, 13n), 4))
  +replog = U32.add(log_n, U32.mod(at(w, 14n), 4))
  +cube = U32.mod(at(w, 15n), 5)
  +answers = U32.add(1, U32.mod(at(w, 16n), 3))
  +list = big(U32.mod(at(w, 17n), 1000))
  +rows = big(U32.mod(at(w, 18n), 10))
  +deg = big(U32.mod(at(w, 19n), 100))
  +tail = big(U32.mod(at(w, 20n), 50))
  +word = C.word_of(st, c)
  +rho = C.rho_of(word)
  +rep = C.repeated(st, c, replog)
  +j = C.johnson(word, m)
  +a = C.at_distance(word, agree)
  [vbig(C.CodeSize.dim(st, c)),
   vbig(C.CodeSize.k(st, c)),
   vbig(C.CodeSize.coordinates(c)),
   vbig(C.hidden_positions(st, c)),
   vbig(C.tail_for(st, tail)),
   vbound(rho),
   N.Big.head(C.Code.n(rep)) <> vbig(C.Code.k(rep)),
   vlist(C.johnson_list(agree, rho)),
   vbound(C.johnson_count(word, rho, N.Bound.sub(C.exact(1), agree), m)),
   vprox(j),
   vprox(a),
   cat(vbound(C.mca_error(st, a)), vbound(C.mca_error(st, j))),
   vbig(C.positions(agree, bits, ex, factor)),
   vbig(C.positions_of(agree_of(j), bits)),
   cat(cat(vbound(C.powers_error(st, rows)), vbound(C.field_error(st, deg))),
     cat(vbound(C.field_error_nonzero(st, deg)), vbound(C.sample_error(st, list, cube, answers))))]

def fold(xs: List<&2, U32>, acc: U32) -> U32:
  match xs:
    case Nil{}:
      acc
    case x <> rest:
      fold(rest, U32.add(U32.mul(acc, 31), x))

def update(accs: List<&2, U32>, vals: List<&2, List<&2, U32>>) -> List<&2, U32>:
  match accs vals:
    case a <> as v <> vs:
      fold(v, a) <> update(as, vs)
    case _ _:
      []

def run(n: Nat, +s: U32, accs: List<&2, U32>) -> List<&2, U32>:
  match n:
    case 0n:
      accs
    case 1n+k:
      run(k, after(21n, s), update(accs, results(draw(21n, s))))

def names() -> List<&2, String>:
  ["dim", "k", "coord", "hidden", "tail", "rho", "rep", "jlist", "jcount", "johnson", "atdist", "mca", "pos", "posj", "errs"]

def show(ns: List<&2, String>, accs: List<&2, U32>) -> IO(Unit):
  match ns accs:
    case n <> rest a <> more:
      do IO<Unit>:
        printed : Unit <- IO.print(n ++ " " ++ U32.show(a))
        show(rest, more)
    case _ _:
      IO.pure(Unit, Unit{})

def cases(args: List<String>) -> Nat:
  match args:
    case [_, n]:
      Maybe.default(&2, Nat, Nat.read(n), 300n)
    case _:
      300n

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    show(names(), run(cases(args), 2463534242, List.replicate(U32, 15n, 0)))
#|dim 872874628
#|k 295093186
#|coord 516276947
#|hidden 3964357560
#|tail 4064466765
#|rho 4197720412
#|rep 694796090
#|jlist 3264750214
#|jcount 1900344695
#|johnson 2853858407
#|atdist 1275699016
#|mca 94399165
#|pos 1111902089
#|posj 3394471250
#|errs 514381011
