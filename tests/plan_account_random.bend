import Base
import ../src/plan_numbers.bend as N
import ../src/plan_plans.bend as P
import ../src/plan_account.bend as A
import ./plan_plans_random.bend as R

# Differential test of src/plan_account.bend against the pinned accounting.h: the random plans of
# tests/plan_plans_random.bend, each accounted for the whole plan and for parts 0, 1 and 2, with the
# checksum of scripts/plan-account-reference.cpp. The expected line is that program's output for
# 300 plans; `make plan-account-diff` compares more.

def maxima(xs: List<&2, A.Maximum>, +acc: U32, +n: U32) -> U32:
  match xs:
    case []: R.mix(acc, n)
    case x <> rest:
      A.Maximum{w, e} = x
      maxima(rest, R.real(R.mix(acc, w), e), U32.add(n, 1))

def sum(a: A.Accounting, +acc: U32) -> U32:
  A.Accounting{formed, holds, needs, refused, why, target, digest, rounds, queries, calls, worst, by_work, third, johnson, words, most} = a
  +a1 = R.str(R.str(R.mix(R.mix(R.mix(acc, R.bit(formed)), R.bit(holds)), R.bit(needs)), refused), why)
  +a2 = R.num(R.num(R.num(R.mix(R.mix(a1, target), digest), rounds), queries), calls)
  +a3 = R.num(R.num(R.num(R.num(R.str(a2, worst), by_work), third), johnson), words)
  maxima(most, a3, 0)

def results(+w: List<&2, U32>, +acc: U32) -> U32:
  +st = R.setting_of(w)
  +q = P.Draft.finish(R.finish_off(R.steps(8n, P.Draft.new(st, "proof"), R.from(w, 4n), st), R.at(w, 0n)))
  sum(A.account(q, Some{2}), sum(A.account(q, Some{1}), sum(A.account(q, Some{0}), sum(A.account(q, None{}), acc))))

def run(k: Nat, +s: U32, +acc: U32) -> U32:
  match k:
    case 0n: acc
    case 1n+j: run(j, R.after(100n, s), results(R.draw(100n, s), acc))

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    IO.print("accounting " ++ U32.show(run(R.cases(args), 2463534242, 0)))
#|accounting 2582888211
