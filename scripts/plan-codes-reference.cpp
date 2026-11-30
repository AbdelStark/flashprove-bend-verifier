// Differential reference for src/plan_codes.bend: draws the same pseudo-random cases as
// tests/plan_codes_random.bend from xorshift32 and prints one checksum per function of the pinned
// blocks/numbers/codes.h. `make plan-codes-diff` compares the two outputs.
#include <cstdio>
#include <cstdlib>

#include "numbers/codes.h"

using namespace blk;

static u32 s = 2463534242u;
static u32 rnd() {
  s ^= s << 13;
  s ^= s >> 17;
  s ^= s << 5;
  return s;
}

static u32 mix(u32 acc, u32 x) { return acc * 31 + x; }
static u32 big(u32 acc, const Big &x) {
  for (u32 w : x.w) acc = mix(acc, w);
  return mix(acc, (u32)x.w.size());
}
static u32 real(u32 acc, const Real &x) { return mix(big(acc, x.m), (u32)x.e); }
static u32 bound(u32 acc, const Bound &x) { return mix(real(real(acc, x.lo), x.hi), x.bad); }
static u32 prox(u32 acc, const Proximity &x) {
  acc = bound(bound(bound(acc, x.agree), x.delta), x.eta);
  acc = mix(mix(big(acc, Big(x.m)), x.from_m), x.source == CountSource::THIRD);
  return big(bound(acc, x.count), x.list);
}

enum { DIM, K, COORD, HIDDEN, TAIL, RHO, REP, JLIST, JCOUNT, JOHNSON, ATDIST, MCA, POS, POSJ, ERRS, OPS };
static const char *names[OPS] = {"dim", "k", "coord", "hidden", "tail", "rho", "rep", "jlist", "jcount",
                                 "johnson", "atdist", "mca", "pos", "posj", "errs"};

int main(int argc, char **argv) {
  const u32 cases = argc > 1 ? (u32)atoi(argv[1]) : 10000;
  u32 acc[OPS] = {};
  for (u32 i = 0; i < cases; ++i) {
    u32 w[21];
    for (u32 &x : w) x = rnd();
    const Setting st = w[0] & 1 ? setting_m61() : setting_goldilocks();
    CodeSize c;
    c.log_n = 1 + w[1] % 30;
    const u32 n = (u32)c.n();
    c.ell = w[2] % (n + n / 2 + 1);
    c.r = w[3] % 3 == 0 ? 0 : w[4] % (n / 4 + 2);
    const Bound agree = Bound::ratio(Big(w[5] % (n + 1)), Big(n));
    const Big m = w[8] % 4 == 0 ? Big(w[9]) : Big(w[9] % 200);
    const unsigned bits = w[10] % 160;
    const Bound extra = w[11] % 3 == 0   ? Bound((u64)0)
                        : w[11] % 3 == 1 ? Bound::ratio(Big(1), Big::two_to(100 + w[12] % 100))
                                         : Bound::ratio(Big(w[12]), Big::two_to(160));
    const u64 factor = w[13] % 4;
    const unsigned replog = c.log_n + w[14] % 4, cube = w[15] % 5, answers = 1 + w[16] % 3;
    const Big list(w[17] % 1000);
    const u64 rows = w[18] % 10, deg = w[19] % 100, tail = w[20] % 50;
    const Word word = word_of(st, c);
    const Bound rho = rho_of(word);
    acc[DIM] = big(acc[DIM], Big(c.dim(st)));
    acc[K] = big(acc[K], Big(c.k(st)));
    acc[COORD] = big(acc[COORD], Big(c.coordinates()));
    acc[HIDDEN] = big(acc[HIDDEN], Big(hidden_positions(st, c)));
    acc[TAIL] = big(acc[TAIL], Big(tail_for(st, tail)));
    acc[RHO] = bound(acc[RHO], rho);
    acc[REP] = big(mix(acc[REP], (u32)repeated(st, c, replog).n()), Big(repeated(st, c, replog).k()));
    bool bad = false;
    const Big jl = johnson_list(agree, rho, bad);
    acc[JLIST] = big(mix(acc[JLIST], bad), jl);
    acc[JCOUNT] = bound(acc[JCOUNT], johnson_count(word, rho, Bound(1) - agree, m.to_u64()));
    const Proximity j = johnson(word, m.to_u64()), a = at_distance(word, agree);
    acc[JOHNSON] = prox(acc[JOHNSON], j);
    acc[ATDIST] = prox(acc[ATDIST], a);
    acc[MCA] = bound(bound(acc[MCA], mca_error(st, a)), mca_error(st, j));
    acc[POS] = big(acc[POS], Big(positions(agree, bits, extra, factor)));
    acc[POSJ] = big(acc[POSJ], Big(positions(j.agree, bits)));
    acc[ERRS] = bound(bound(bound(bound(acc[ERRS], powers_error(st, rows)), field_error(st, deg)),
                            field_error_nonzero(st, deg)), sample_error(st, list, cube, answers));
  }
  for (int k = 0; k < OPS; ++k) printf("%s %u\n", names[k], acc[k]);
}
