import Base
import ../src/plan_numbers.bend as N

# Known answers of the pinned blocks/numbers/tests/numbers_test.cpp (the Big, Real and Bound
# checks), each printed as 1 when it holds.

def same(a: N.Big, b: N.Big) -> Bool:
  Cmp.is_eq(N.Big.cmp(a, b))

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def real(+x: U32) -> N.Real:
  N.Real.of_big(big(x))

def lo(x: N.Bound) -> N.Real:
  N.Bound{l, _, _} = x
  l

def hi(x: N.Bound) -> N.Real:
  N.Bound{_, h, _} = x
  h

def bound(+x: U32) -> N.Bound:
  N.Bound.of_big(big(x))

def mersenne61() -> N.Big:
  N.Big.sub(N.Big.two_to(61), [1])

def checks() -> List<&2, Bool>:
  +root = N.Bound.sqrt(bound(2))
  +third = N.Bound.ratio([1], [3])
  +half = N.Bound.ratio([7], [2])
  [same(N.Big.pow([10], 30), [1073741824, 1182068202, 2670501072, 12]),
   same(mersenne61(), [4294967295, 536870911]),
   U32.is_eq(N.Big.bits(N.Big.pow(mersenne61(), 3)), 183),
   N.Real.le(N.Real.mul(lo(root), lo(root), True{}), real(2)) && N.Real.le(real(2), N.Real.mul(hi(root), hi(root), False{})),
   N.Real.le(N.Real.sub(hi(root), lo(root), True{}), N.Real{[1], U32.sub(0, 180)}),
   N.Real.lt(lo(third), hi(third)),
   N.Real.le(N.Real.mul(lo(third), real(3), True{}), real(1)) && N.Real.le(real(1), N.Real.mul(hi(third), real(3), False{})),
   Cmp.is_eq(N.Real.cmp(N.Real.pow(N.Real{[1], U32.sub(0, 1)}, 128, True{}), N.Real{[1], U32.sub(0, 128)})),
   N.Bound.bad(N.Bound.sub(bound(1), bound(2))),
   N.Bound.bad(N.Bound.div(bound(1), bound(0))),
   N.Bound.bad(N.Bound.add(bound(3), N.Bound.sub(bound(1), bound(2)))),
   same(N.Real.ceil(hi(half)), [4]) && same(N.Real.floor(lo(half)), [3]),
   same(N.Big.isqrt([4294967295, 4294967295]), [4294967295]),
   same(Pair.snd(N.Big, N.Big, N.Big.divmod([5, 0, 1], [0, 1])), [5])]

def show(xs: List<&2, Bool>) -> String:
  match xs:
    case Nil{}:
      ""
    case x <> rest:
      U32.show(Bool.to_u32(x)) ++ show(rest)

def main() -> IO(Unit):
  IO.print(show(checks()))

#|11111111111111
