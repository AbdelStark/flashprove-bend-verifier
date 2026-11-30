// Differential reference for src/plan_account.bend: the random plans of plan-plans-reference.cpp
// (same xorshift32 draws, same eight operations), each accounted with the pinned
// blocks/numbers/accounting.h's `account` for the whole plan and for parts 0, 1 and 2. One checksum
// covers the exact fields (not the doubles, which only print) and each work's largest round error,
// as scripts/accounting-profile.inc exports it. tests/plan_account_random.bend prints the same.
#define main plans_main
#include "plan-plans-reference.cpp"
#undef main
#include <map>

#include "numbers/accounting.h"

static u32 accounting(u32 acc, const Planned &q, int part) {
  const Accounting a = account(q, part);
  acc = mix(mix(mix(acc, a.formed), a.holds), a.needs_work);
  acc = str(str(acc, a.refused), a.why_not);
  acc = mix(mix(acc, a.target), a.digest_bits);
  acc = num(num(num(acc, a.rounds), a.queries), a.planned_calls);
  acc = str(acc, a.formed ? a.worst : std::string());
  acc = num(num(num(num(acc, a.by_work), a.closeness[0]), a.closeness[1]), a.on_a_word);
  std::map<unsigned, Real> most;
  const Real unit = q->capped();
  for (const PlanRound &r : q->rounds_) {
    if (part >= 0 && (int)r.part != part) continue;
    const Real e = q->whole_error(r, unit);
    if (e.zero()) continue;
    if (!most.count(r.work_bits) || most[r.work_bits] < e) most[r.work_bits] = e;
  }
  for (const auto &m : most) acc = real(mix(acc, m.first), m.second);
  return mix(acc, (u32)most.size());
}

int main(int argc, char **argv) {
  const u32 cases = argc > 1 ? (u32)atoi(argv[1]) : 10000;
  u32 acc = 0;
  for (u32 c = 0; c < cases; ++c) {
    u32 w[100];
    for (u32 &x : w) x = rnd();
    Setting st = w[0] & 1 ? setting_m61() : setting_goldilocks();
    const unsigned targets[4] = {128, 100, 20, 400};
    st.target = targets[w[1] % 4];
    st.set_work((ErrorKind)((w[2] % 18) / 3), (Scope)(w[2] % 18 % 3), (w[2] >> 5) % 30);
    st.set_work((ErrorKind)((w[3] % 18) / 3), (Scope)(w[3] % 18 % 3), (w[3] >> 5) % 30);
    Plan p(st);
    for (int j = 0; j < 8; ++j) step(p, w + 4 + 12 * j, st);
    if (w[0] % 8 != 0)
      while (!p.repeat_.empty()) p.pop_repeat();
    if (w[0] % 4 != 0 && (p.open_bytes_ || p.open_roots_ || p.open_answers_))
      p.close(R_BAT, RoundKind::ALGEBRAIC, ErrorKind::FIELD, Bound((u64)0), Priced::NOTHING, PlanRound());
    const Planned q = p.finish();
    for (int part = -1; part < 3; ++part) acc = accounting(acc, q, part);
  }
  printf("accounting %u\n", acc);
}
