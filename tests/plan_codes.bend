import Base
import ../src/plan_numbers.bend as N
import ../src/plan_codes.bend as C

# Known answers of the pinned blocks/numbers/tests/numbers_test.cpp for setting.h and codes.h
# (test_circle_dimension, test_known's table and positions, the THIRD boundary, Johnson's m,
# test_positions' exactness), each printed as 1 when it holds.

def same(a: N.Big, b: N.Big) -> Bool:
  Cmp.is_eq(N.Big.cmp(a, b))

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def eq(a: N.Big, +x: U32) -> Bool:
  same(a, big(x))

def code(+log_n: U32, +ell: U32, +r: U32) -> C.CodeSize:
  C.CodeSize{"c", log_n, big(ell), big(r), False{}}

def m61() -> C.Setting:
  C.setting_m61()

def gold() -> C.Setting:
  C.setting_goldilocks()

def third(x: C.Proximity) -> Bool:
  C.Proximity{_, _, _, _, _, src, _, _} = x
  C.Source.is_third(src)

def m_of(x: C.Proximity) -> N.Big:
  C.Proximity{_, _, _, m, _, _, _, _} = x
  m

def list_of(x: C.Proximity) -> N.Big:
  C.Proximity{_, _, _, _, _, _, _, l} = x
  l

def count_floor(x: C.Proximity) -> N.Big:
  C.Proximity{_, _, _, _, _, _, N.Bound{_, hi, _}, _} = x
  N.Real.floor(hi)

def count_ceil_lo(x: C.Proximity) -> N.Big:
  C.Proximity{_, _, _, _, _, _, N.Bound{lo, _, _}, _} = x
  N.Real.ceil(lo)

def agree_of(x: C.Proximity) -> N.Bound:
  C.Proximity{a, _, _, _, _, _, _, _} = x
  a

def one_minus(+a: U32, +n: U32) -> N.Bound:
  N.Bound.sub(C.exact(1), N.Bound.ratio(big(a), big(n)))

# The THIRD boundary at e = 100 of 1,024 positions and code distance d = n - k: only d = 301 has
# 3 e < d. ell gives that d: plain codes have k = ell - 1, circle codes k = ell.
def boundary(+s: C.Setting, +d: U32) -> Bool:
  +ell = Bool.pick(U32, C.Setting.circle(s), U32.sub(1024, d), U32.sub(1025, d))
  +c = code(10, ell, 0)
  +x = C.at_distance_of(s, c, one_minus(100, 1024))
  +k = U32.div(U32.sub(d, 1), 3)
  +most = C.at_distance_of(s, c, N.Bound.ratio(big(U32.sub(1024, k)), big(1024)))
  +ok301 = Bool.pick(Bool, U32.is_eq(d, 301),
    eq(count_floor(x), 101) && eq(count_ceil_lo(x), 101) && eq(list_of(x), 1), True{})
  eq(N.Big.sub(N.Big.two_to(10), C.CodeSize.k(s, c)), d) && Bool.not(C.Proximity.bad(x)) &&
    Bool.not(Bool.xor(third(x), U32.is_eq(d, 301))) && ok301 && third(most) && eq(count_floor(most), U32.add(k, 1))

# power_below of test_positions: A^t 2^bits <= B^t.
def power_below(+A: N.Big, +B: N.Big, +t: N.Big, +bits: U32) -> Bool:
  C.big_le(N.Big.shl(N.Big.pow(A, N.Big.head(t)), bits), N.Big.pow(B, N.Big.head(t)))

# positions(1 - delta = (n + k + 1) / 2n, bits) is the smallest t.
def exact_t(+s: C.Setting, +log_n: U32, +rate: U32, +bits: U32) -> Bool:
  +c = code(log_n, U32.shrn(U32.shln(1, U32.to_nat(log_n)), U32.to_nat(rate)), 0)
  +n = C.CodeSize.n(c)
  +A = N.Big.add(N.Big.add(n, C.CodeSize.k(s, c)), [1])
  +B = N.Big.mul([2], n)
  +t = C.positions_of(N.Bound.ratio(A, B), bits)
  power_below(A, B, t, bits) && Bool.not(power_below(A, B, N.Big.sub(t, [1]), bits))

# The same for Johnson's distance: (1 - delta)^2 = (k / n) ((m + 1) / m)^2.
def exact_j(+s: C.Setting, +log_n: U32, +rate: U32, +bits: U32, +m: U32) -> Bool:
  +c = code(log_n, U32.shrn(U32.shln(1, U32.to_nat(log_n)), U32.to_nat(rate)), 0)
  +n = C.CodeSize.n(c)
  +k = C.CodeSize.k(s, c)
  +u = C.positions_of(agree_of(C.johnson_at(s, c, big(m))), bits)
  +A = N.Big.mul(k, N.Big.mul(big(U32.add(m, 1)), big(U32.add(m, 1))))
  +B = N.Big.mul(n, N.Big.mul(big(m), big(m)))
  +b2 = U32.mul(2, bits)
  power_below(A, B, u, b2) && Bool.not(power_below(A, B, N.Big.sub(u, [1]), b2))

def table() -> C.CodeSize:
  C.CodeSize{"T", 33, big(402653184), big(44040191), False{}}

def k1() -> Bool:
  +x = code(10, 16, 100)
  eq(C.CodeSize.dim(m61(), x), 228) && eq(C.CodeSize.dim(gold(), x), 116) && eq(C.CodeSize.coordinates(x), 116)

def k2() -> Bool:
  +x = code(10, 4, 37)
  eq(C.CodeSize.dim(m61(), x), 101) && eq(C.CodeSize.k(m61(), x), 101) && eq(C.CodeSize.k(gold(), x), 40)

def k3() -> Bool:
  eq(C.hidden_positions(m61(), code(10, 4, 37)), 37) && eq(C.tail_for(m61(), big(36)), 37) && eq(C.tail_for(m61(), big(37)), 37) &&
    eq(C.tail_for(gold(), big(36)), 36) && eq(C.tail_for(m61(), []), 0)

def k4() -> Bool:
  +x = code(10, 4, 38)
  eq(C.hidden_positions(m61(), x), 37) && eq(C.hidden_positions(gold(), x), 38)

def k5() -> Bool:
  eq(C.CodeSize.dim(m61(), table()), 446693375)

def k6() -> Bool:
  +once = one_minus(1, 8)
  eq(C.positions_of(once, 132), 686) && eq(C.positions_of(once, 128), 665) && eq(C.positions_of(once, 96), 499) && eq(C.positions_of(once, 100), 520)

def k7() -> Bool:
  +x = C.at_distance_of(m61(), table(), one_minus(1, 8))
  third(x) && same(count_floor(x), N.Big.add(N.Big.two_to(30), [1]))

def k8() -> Bool:
  boundary(m61(), 301) && boundary(m61(), 300) && boundary(m61(), 299)

def k9() -> Bool:
  boundary(gold(), 301) && boundary(gold(), 300) && boundary(gold(), 299)

def k10() -> Bool:
  +j = code(20, 131072, 101)
  C.Proximity.bad(C.johnson_at(m61(), j, [])) && C.Proximity.bad(C.johnson_at(m61(), j, [1])) && C.Proximity.bad(C.johnson_at(m61(), j, [2])) &&
    Bool.not(C.Proximity.bad(C.johnson_at(m61(), j, [3])))

def k11() -> Bool:
  +j = code(20, 131072, 101)
  C.Proximity.bad(C.johnson_at(gold(), j, [2])) && Bool.not(C.Proximity.bad(C.johnson_at(gold(), j, [3])))

def k12() -> Bool:
  +far = C.at_distance_of(m61(), code(20, 1024, 0), N.Bound.ratio([1], [2]))
  +far_g = C.at_distance_of(gold(), code(20, 1024, 0), N.Bound.ratio([1], [2]))
  Bool.not(third(far)) && eq(m_of(far), 3) && Bool.not(third(far_g)) && eq(m_of(far_g), 3)

def k13() -> Bool:
  exact_t(gold(), 11, 1, 128) && exact_t(m61(), 16, 2, 100) && exact_t(gold(), 19, 4, 139)

def k14() -> Bool:
  exact_j(gold(), 11, 1, 96, 3) && exact_j(m61(), 16, 2, 108, 10) && exact_j(gold(), 23, 3, 128, 73)

def checks() -> List<&2, Bool>:
  [k1(), k2(), k3(), k4(), k5(), k6(), k7(), k8(), k9(), k10(), k11(), k12(), k13(), k14()]

def show(xs: List<&2, Bool>) -> String:
  match xs:
    case Nil{}:
      ""
    case x <> rest:
      U32.show(Bool.to_u32(x)) ++ show(rest)

def main() -> IO(Unit):
  IO.print(show(checks()))

#|11111111111111
