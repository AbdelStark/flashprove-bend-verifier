// Differential reference for src/plan_numbers.bend: draws the same pseudo-random cases as
// tests/plan_numbers/random.bend from xorshift32 and prints one checksum per operation of the
// pinned blocks/numbers/real.h. `make plan-numbers-diff` compares the two outputs.
#include <cstdio>
#include <cstdlib>

#include "numbers/real.h"

using namespace blk;

static u32 s = 2463534242u;
static u32 rnd() {
  s ^= s << 13;
  s ^= s >> 17;
  s ^= s << 5;
  return s;
}

// Each case draws 37 words; the fields below read fixed slots of them, so that the Bend side
// can mirror the draws without threading a generator through every helper.
// rbig reads w[0] (length), w[1] (shape), w[2] (power) and w[3..3+limbs): zero, 2^k, 2^k - 1, or
// up to `limbs` random limbs, w[3] the top one.
static Big rbig(const u32 *w, u32 limbs) {
  const u32 l = 1 + w[0] % limbs, k = w[1] % 8, p = w[2] % (32 * limbs);
  if (k == 0) return Big();
  if (k == 1) return Big::two_to(p);
  if (k == 2) return Big::two_to(p) - Big(1);
  Big x;
  for (u32 i = 0; i < l; ++i) x = x.shl(32) + Big(w[3 + i]);
  return x;
}

static u32 mix(u32 acc, u32 x) { return acc * 31 + x; }
static u32 big(u32 acc, const Big &x) {
  for (u32 w : x.w) acc = mix(acc, w);
  return mix(acc, (u32)x.w.size());
}
static u32 real(u32 acc, const Real &x) { return mix(big(acc, x.m), (u32)x.e); }
static u32 bound(u32 acc, const Bound &x) { return mix(real(real(acc, x.lo), x.hi), x.bad); }

enum {
  ADD, SUB, MUL, DIVQ, DIVR, NEARQ, NEARR, SHL, SHR, BITS, CMP, ANY, ISQRT, POW,
  CUT, RCMP, RADD, RSUB, RMUL, RDIV, RSQRT, RPOW, FLOOR, CEIL,
  BADD, BSUB, BMUL, BDIV, BSQRT, BPOW, ERR, SLE, SLT, OPS
};
static const char *names[OPS] = {
  "add", "sub", "mul", "divq", "divr", "nearq", "nearr", "shl", "shr", "bits", "cmp", "any", "isqrt", "pow",
  "cut", "rcmp", "radd", "rsub", "rmul", "rdiv", "rsqrt", "rpow", "floor", "ceil",
  "badd", "bsub", "bmul", "bdiv", "bsqrt", "bpow", "err", "sle", "slt"};

int main(int argc, char **argv) {
  const u32 n = argc > 1 ? (u32)atoi(argv[1]) : 10000;
  u32 acc[OPS] = {};
  for (u32 i = 0; i < n; ++i) {
    u32 w[37];
    for (u32 &x : w) x = rnd();
    const Big a = rbig(w, 8), b = rbig(w + 11, 8), c = rbig(w + 22, 2);
    const u32 sh = w[27] % 300, pw = w[28] % 40;
    const long ea = (long)(w[29] % 801) - 400, eb = (long)(w[30] % 801) - 400;
    const long ep = (long)(w[31] % 17) - 8, ef = (long)(w[32] % 601) - 300;
    const Dir d = w[33] & 1 ? Dir::UP : Dir::DOWN;
    const Big lo = Big::cmp(a, b) < 0 ? a : b, hi = Big::cmp(a, b) < 0 ? b : a;
    acc[ADD] = big(acc[ADD], a + b);
    acc[SUB] = big(acc[SUB], hi - lo);
    acc[MUL] = big(acc[MUL], a * b);
    Big q, r;
    Big::divmod(a, b + Big(1), q, r);
    acc[DIVQ] = big(acc[DIVQ], q);
    acc[DIVR] = big(acc[DIVR], r);
    const Big v = Big::two_to(32 * (2 + w[34] % 4)) - Big(1 + w[35] % 3);
    Big::divmod(c * v + Big(w[36] % 5), v, q, r);
    acc[NEARQ] = big(acc[NEARQ], q);
    acc[NEARR] = big(acc[NEARR], r);
    acc[SHL] = big(acc[SHL], a.shl(sh));
    acc[SHR] = big(acc[SHR], a.shr(sh));
    acc[BITS] = mix(acc[BITS], (u32)a.bits());
    acc[CMP] = mix(acc[CMP], (u32)(Big::cmp(a, b) + 1));
    acc[ANY] = mix(acc[ANY], a.any_below(sh));
    acc[ISQRT] = big(acc[ISQRT], Big::isqrt(a));
    acc[POW] = big(acc[POW], Big::pow(c, pw));
    const Real ra(a, ea), rb(b, eb), rl(lo, ea), rh(hi, ea + (long)(sh % 3));
    acc[CUT] = real(acc[CUT], ra.cut(d));
    acc[RCMP] = mix(acc[RCMP], (u32)(Real::cmp(ra, rb) + 1));
    acc[RADD] = real(acc[RADD], Real::add(ra, rb, d));
    acc[RSUB] = real(acc[RSUB], Real::sub(rh, rl, d));
    acc[RMUL] = real(acc[RMUL], Real::mul(ra, rb, d));
    acc[RDIV] = real(acc[RDIV], Real::div(ra, rb.zero() ? Real(1) : rb, d));
    acc[RSQRT] = real(acc[RSQRT], Real::sqrt(ra, d));
    acc[RPOW] = real(acc[RPOW], Real::pow(Real(c, ep), pw, d));
    acc[FLOOR] = big(acc[FLOOR], Real(a, ef).floor());
    acc[CEIL] = big(acc[CEIL], Real(a, ef).ceil());
    const Bound x = Bound::ratio(a, b), y = Bound(Real(c, eb)), z = Bound(ra, Real(c, ea));
    acc[BADD] = bound(bound(acc[BADD], x + y), y + z);
    acc[BSUB] = bound(bound(acc[BSUB], x - y), y - z);
    acc[BMUL] = bound(bound(acc[BMUL], x * y), y * z);
    acc[BDIV] = bound(bound(acc[BDIV], x / y), y / z);
    acc[BSQRT] = bound(bound(acc[BSQRT], Bound::sqrt(x)), Bound::sqrt(z));
    acc[BPOW] = bound(bound(acc[BPOW], Bound::pow(x, pw)), Bound::pow(z, pw % 5));
    acc[ERR] = real(real(acc[ERR], x.error()), z.error());
    acc[SLE] = mix(mix(acc[SLE], surely_le(x, y)), surely_le(y, z));
    acc[SLT] = mix(mix(acc[SLT], surely_lt(x, y)), surely_lt(y, z));
  }
  for (int k = 0; k < OPS; ++k) printf("%s %u\n", names[k], acc[k]);
}
