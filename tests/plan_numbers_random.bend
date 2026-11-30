import Base
import ../src/plan_numbers.bend as N

# Differential test of src/plan_numbers.bend against the pinned blocks/numbers/real.h: the same
# pseudo-random cases as scripts/plan-numbers-reference.cpp, one checksum per operation. The
# expected lines are that program's output for 300 cases; `make plan-numbers-diff` compares
# 10,000 cases natively. An optional argument sets the number of cases.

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

# rbig of the reference, reading w[k..].
def rbig(+w: List<&2, U32>, +k: Nat, +limbs: U32) -> N.Big:
  +l = U32.add(1, U32.mod(at(w, k), limbs))
  +shape = U32.mod(at(w, Nat.add(k, 1n)), 8)
  +p = U32.mod(at(w, Nat.add(k, 2n)), U32.mul(32, limbs))
  +words = List.take(&2, U32, List.drop(&2, U32, w, Nat.add(k, 3n)), U32.to_nat(l))
  Bool.pick(N.Big, U32.is_eq(shape, 0), [],
    Bool.pick(N.Big, U32.is_eq(shape, 1), N.Big.two_to(p),
      Bool.pick(N.Big, U32.is_eq(shape, 2), N.Big.sub(N.Big.two_to(p), [1]),
        N.Big.norm(List.reverse(&2, U32, words)))))

def signed(+x: U32, +m: U32, +off: U32) -> U32:
  U32.sub(U32.mod(x, m), off)

def vbig(+x: N.Big) -> List<&2, U32>:
  List.append(&2, U32, x, [U32.from_nat(List.length(&2, U32, x))])

def vreal(x: N.Real) -> List<&2, U32>:
  N.Real{m, e} = x
  List.append(&2, U32, vbig(m), [e])

def vbound(x: N.Bound) -> List<&2, U32>:
  N.Bound{lo, hi, bad} = x
  List.append(&2, U32, List.append(&2, U32, vreal(lo), vreal(hi)), [Bool.to_u32(bad)])

def vcmp(c: Cmp) -> U32:
  match c:
    case LT{}:
      0
    case EQ{}:
      1
    case GT{}:
      2

def cat(xs: List<&2, U32>, ys: List<&2, U32>) -> List<&2, U32>:
  List.append(&2, U32, xs, ys)

def vpair(p: N.Big & N.Big) -> List<&2, List<&2, U32>>:
  (q, r) = p
  [vbig(q), vbig(r)]

def results(+w: List<&2, U32>) -> List<&2, List<&2, U32>>:
  +a = rbig(w, 0n, 8)
  +b = rbig(w, 11n, 8)
  +c = rbig(w, 22n, 2)
  +sh = U32.mod(at(w, 27n), 300)
  +pw = U32.mod(at(w, 28n), 40)
  +ea = signed(at(w, 29n), 801, 400)
  +eb = signed(at(w, 30n), 801, 400)
  +ep = signed(at(w, 31n), 17, 8)
  +ef = signed(at(w, 32n), 601, 300)
  +d = U32.is_ne(U32.and(at(w, 33n), 1), 0)
  +less = Cmp.is_lt(N.Big.cmp(a, b))
  +lo = Bool.pick(N.Big, less, a, b)
  +hi = Bool.pick(N.Big, less, b, a)
  +v = N.Big.sub(N.Big.two_to(U32.mul(32, U32.add(2, U32.mod(at(w, 34n), 4)))), N.Big.of_u32(U32.add(1, U32.mod(at(w, 35n), 3))))
  +num = N.Big.add(N.Big.mul(c, v), N.Big.of_u32(U32.mod(at(w, 36n), 5)))
  +ra = {N.Real{a, ea} : N.Real}
  +rb = {N.Real{b, eb} : N.Real}
  +rl = {N.Real{lo, ea} : N.Real}
  +rh = {N.Real{hi, U32.add(ea, U32.mod(sh, 3))} : N.Real}
  +x = N.Bound.ratio(a, b)
  +y = N.Bound.of_real(N.Real{c, eb})
  +z = N.Bound.make(ra, N.Real{c, ea})
  List.append(&2, List<&2, U32>, [vbig(N.Big.add(a, b)), vbig(N.Big.sub(hi, lo)), vbig(N.Big.mul(a, b))],
   List.append(&2, List<&2, U32>, vpair(N.Big.divmod(a, N.Big.add(b, [1]))), List.append(&2, List<&2, U32>, vpair(N.Big.divmod(num, v)),
  [vbig(N.Big.shl(a, sh)),
   vbig(N.Big.shr(a, sh)),
   [N.Big.bits(a)],
   [vcmp(N.Big.cmp(a, b))],
   [Bool.to_u32(N.Big.any_below(a, sh))],
   vbig(N.Big.isqrt(a)),
   vbig(N.Big.pow(c, pw)),
   vreal(N.Real.cut(ra, d)),
   [vcmp(N.Real.cmp(ra, rb))],
   vreal(N.Real.add(ra, rb, d)),
   vreal(N.Real.sub(rh, rl, d)),
   vreal(N.Real.mul(ra, rb, d)),
   vreal(N.Real.div(ra, Bool.pick(N.Real, N.Real.zero(rb), N.Real.one(), rb), d)),
   vreal(N.Real.sqrt(ra, d)),
   vreal(N.Real.pow(N.Real{c, ep}, pw, d)),
   vbig(N.Real.floor(N.Real{a, ef})),
   vbig(N.Real.ceil(N.Real{a, ef})),
   cat(vbound(N.Bound.add(x, y)), vbound(N.Bound.add(y, z))),
   cat(vbound(N.Bound.sub(x, y)), vbound(N.Bound.sub(y, z))),
   cat(vbound(N.Bound.mul(x, y)), vbound(N.Bound.mul(y, z))),
   cat(vbound(N.Bound.div(x, y)), vbound(N.Bound.div(y, z))),
   cat(vbound(N.Bound.sqrt(x)), vbound(N.Bound.sqrt(z))),
   cat(vbound(N.Bound.pow(x, pw)), vbound(N.Bound.pow(z, U32.mod(pw, 5)))),
   cat(vreal(N.Bound.error(x)), vreal(N.Bound.error(z))),
   [Bool.to_u32(N.Bound.surely_le(x, y)), Bool.to_u32(N.Bound.surely_le(y, z))],
   [Bool.to_u32(N.Bound.surely_lt(x, y)), Bool.to_u32(N.Bound.surely_lt(y, z))]])))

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
      run(k, after(37n, s), update(accs, results(draw(37n, s))))

def names() -> List<&2, String>:
  ["add", "sub", "mul", "divq", "divr", "nearq", "nearr", "shl", "shr", "bits", "cmp", "any", "isqrt", "pow",
   "cut", "rcmp", "radd", "rsub", "rmul", "rdiv", "rsqrt", "rpow", "floor", "ceil",
   "badd", "bsub", "bmul", "bdiv", "bsqrt", "bpow", "err", "sle", "slt"]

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
    show(names(), run(cases(args), 2463534242, List.replicate(U32, 33n, 0)))

#|add 542641010
#|sub 2131559504
#|mul 388832582
#|divq 245952747
#|divr 3766019486
#|nearq 945752072
#|nearr 982414490
#|shl 2430467183
#|shr 2337331298
#|bits 2846562723
#|cmp 3709543285
#|any 279104537
#|isqrt 1217099685
#|pow 1409788796
#|cut 2915694577
#|rcmp 2351266571
#|radd 3067452130
#|rsub 69463726
#|rmul 2812552865
#|rdiv 3681074382
#|rsqrt 811088176
#|rpow 2902475547
#|floor 4035807802
#|ceil 1496941502
#|badd 1526750234
#|bsub 1552201928
#|bmul 4007049489
#|bdiv 1374245900
#|bsqrt 3231219471
#|bpow 3675349478
#|err 1684151909
#|sle 4138705772
#|slt 978254604
