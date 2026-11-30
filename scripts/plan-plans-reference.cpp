// Differential reference for src/plan_plans.bend: draws the same pseudo-random plans as
// tests/plan_plans_random.bend from xorshift32, builds each with the pinned blocks/numbers/plan.h,
// and prints one checksum per part of the finished plan. `make plan-plans-diff` compares the two
// outputs. Each case is a setting and eight operations on a `Plan`; an operation that would end the
// process (a BLK_REQUIRE) is skipped on both sides, and a Cursor is made or stepped only where its
// guards pass (the reason is recorded instead).
#define BLK_PLANS_BY_HAND_FOR_A_TEST
#include <cstdio>
#include <cstdlib>
#include <string>

#include "numbers/plan.h"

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
static u32 num(u32 acc, u64 x) { return big(acc, Big(x)); }
static u32 str(u32 acc, const std::string &t) {
  for (unsigned char c : t) acc = mix(acc, c);
  return mix(acc, (u32)t.size());
}
static u32 real(u32 acc, const Real &x) { return mix(big(acc, x.m), (u32)x.e); }
static u32 code(u32 acc, const PricedCode &c) { return num(num(mix(acc, c.log_n), c.ell), c.r); }
static u32 round_sum(u32 acc, const PlanRound &r) {
  acc = str(str(acc, r.name), r.where);
  acc = mix(mix(mix(acc, (u32)r.kind), (u32)r.why), (u32)r.scope);
  acc = mix(real(acc, r.error), r.rests == CountSource::THIRD);
  acc = num(mix(num(mix(acc, r.work_bits), r.count), r.part), (u64)r.message_bytes);
  acc = num(num(num(mix(mix(acc, r.roots), r.answers), r.draw_E), r.draw_nonzero), r.draw_positions);
  acc = num(num(num(mix(acc, r.log_n), r.draw_trits), r.rows), r.first_list);
  const PricedGroup &g = r.group;
  acc = num(mix(mix(code(code(acc, g.main), g.mask), g.k), g.h), g.slots);
  acc = num(mix(mix(acc, g.said), g.rule), g.m);
  const PricedTable &t = r.table;
  acc = mix(mix(code(acc, t.code), t.v), t.answers);
  acc = num(num(num(num(acc, t.distances.radius), t.distances.later_radius), t.distances.m_once), t.distances.m_later);
  acc = mix(mix(acc, t.said), (u32)t.test);
  return mix(num(num(acc, r.combinations), r.sharing), (u32)r.priced);
}
static u32 message_sum(u32 acc, const PlanMessage &m) {
  acc = mix(str(str(acc, m.name), m.where), (u32)m.kind);
  return num(mix(mix(num(num(acc, m.bytes), m.count), m.part), m.in_chain), m.hash_calls);
}

// The format's names whose kind is not EMPTY, in kind_of_round's order, and a name outside it.
static const char *const closing[] = {R_SEND_SEED, R_BAT, R_BAT_SIGMA, R_PSC_EPSILON, R_PSC_ROUND, R_PSC_Y, R_ZERO,
                                      R_LINE, R_LKP_SHIFT, R_JOIN, R_LKP, R_RNG, R_FOLD_EPSILON, R_FOLD_ROUND, R_LOC,
                                      R_CS, R_BASE_LAMBDA, R_BASE, R_SEAL, R_RECORD, R_LIN_POINT, R_LIN_ZETA,
                                      R_LINK_POINT, R_LINK, R_LINK_PHI};
static const char *const empty_names[] = {R_SEND_ANSWER, R_SPLIT, R_PSC_VALUES, R_LAST, R_REPLY, "custom"};
static const char *const part_names[] = {"proof", "key", "entry"};

static Bound error_of(u32 a, u32 b, u32 c) {
  switch (a % 8) {
    case 0:
    case 1: return Bound((u64)0);
    case 2:
    case 3:
    case 4: return Bound::ratio(Big(b % 1000 + 1), Big::two_to(c % 250));
    case 5: return Bound::failed();
    default: return Bound::ratio(Big(1), Big::two_to(100 + c % 300));
  }
}

// Half the rounds are priced as their fields say (no word fault), half at random.
static Priced priced_of(u32 u, const PlanRound &r, const Bound &e) {
  if (u % 2 == 0) return (Priced)((u >> 1) % 5);
  if (r.says()) return Priced::AS_SAID;
  if (!e.error().zero()) return Priced::SETTING_ALONE;
  return r.draw_positions || r.draw_trits ? Priced::ON_THE_CALLERS_WORD : Priced::NOTHING;
}

static PlanRound round_of(const u32 *u) {
  PlanRound r;
  r.draw_E = u[7] % 4;
  r.draw_nonzero = (u[7] >> 4) % (r.draw_E + 1);
  r.draw_positions = (u[7] >> 8) % 3 == 0 ? 0 : (u[7] >> 10) % 50;
  r.log_n = (u[7] >> 16) % 20;
  r.draw_trits = u[8] % 3 == 0 ? 0 : (u[8] >> 2) % 200;
  r.rows = (u[8] >> 10) % 3;
  r.first_list = (u[8] >> 12) % 2;
  r.combinations = (u[8] >> 14) % 3;
  r.sharing = (u[8] >> 16) % 2;
  r.rests = (u[8] >> 18) % 2 ? CountSource::THIRD : CountSource::JOHNSON;
  r.group.said = u[9] % 2;
  r.group.main = PricedCode{10, (u[9] >> 3) % 2 * 5, (u[9] >> 4) % 4 == 0};
  if ((u[9] >> 5) % 4 == 0) r.group.mask = PricedCode{3, 1, 1};
  r.group.k = (u[9] >> 6) % 4, r.group.h = (u[9] >> 8) % 4, r.group.slots = (u[9] >> 10) % 3;
  r.group.rule = (u[9] >> 12) % 2, r.group.m = (u[9] >> 13) % 3;
  r.table.said = u[10] % 2;
  r.table.code = PricedCode{(u[10] >> 1) % 3, (u[10] >> 3) % 4, 0};
  r.table.v = (u[10] >> 5) % 4, r.table.answers = (u[10] >> 7) % 3;
  r.table.distances = TableDistances{(u[10] >> 9) % 3, (u[10] >> 11) % 3, 0, (u[10] >> 13) % 2};
  r.table.test = (TableTest)((u[10] >> 14) % 3);
  r.where = u[11] % 2 ? "" : "w";
  return r;
}

static void step(Plan &p, const u32 *u, const Setting &st) {
  switch (u[0] % 14) {
    case 0: p.send_scalars("s", u[1] % 4); break;
    case 1: p.send_answers("a", u[1] % 4); break;
    case 2: p.send_root("root"); break;
    case 3: p.file("f", (MessageKind)(u[1] % 8), u[2] % 3 == 0 ? 0 : u[2] % 1000, 0, u[3] % 10); break;
    case 4:
      if (!p.messages_.empty()) p.last_message_at("here");
      break;
    case 5: p.close_none(empty_names[u[1] % 6], u[2] % 2 ? "" : "p"); break;
    case 6:
    case 7:
    case 8: {
      const u32 i = u[1] % 26;
      std::string name = i < 25 ? closing[i] : "X";
      RoundKind kind;
      if (!kind_of_round(name, kind)) kind = (RoundKind)(1 + (u[1] >> 8) % 7);
      const ErrorKind why = (ErrorKind)(u[2] % 6);
      if (kind == RoundKind::SEAL && p.set.work_of(why, p.scope())) break;  // a seal with work ends the process
      const Bound e = error_of(u[4], u[5], u[6]);
      const PlanRound r = round_of(u);
      p.close(name, kind, why, e, priced_of(u[3], r, e), r);
      break;
    }
    case 9: {
      PlanRound r;
      r.name = R_RECORD, r.kind = RoundKind::RECORD, r.where = "rec";
      if (u[1] % 3 == 0) r.count = u[2] % 3;
      p.enter(r);
      break;
    }
    case 10: p.begin_part(part_names[u[1] % 3]); break;
    case 11: p.begin_scope((Scope)(u[1] % 3)); break;
    case 12: {
      const u32 k = u[1] % 8;
      p.push_repeat(k == 0 ? 0 : k <= 3 ? 1 + u[2] % 4 : k == 4 ? (u64)1 << 32 : k == 5 ? (u64)1 << 62 : u[2] % 3 + 1);
      break;
    }
    default:
      if (!p.repeat_.empty()) {
        p.pop_repeat();
        break;
      }
      if (p.open_bytes_) break;  // an append there ends the process
      if (u[1] % 6 < 4) {
        if (p.rounds_.size() < 64) p.append(p.finish());
      } else if (u[1] % 6 == 4) {
        Setting other = setting_goldilocks();
        other.target = 64;
        Plan o(other);
        o.close_none(R_SPLIT);
        p.append(o.finish());
      } else {
        Plan o(st);
        o.refuse("made to fail");
        p.append(o.finish());
      }
  }
}

enum { VERDICT, ROUNDS, MSGS, PARTS, WORDS, CURSOR, OPS };
static const char *names[OPS] = {"verdict", "rounds", "messages", "parts", "words", "cursor"};

int main(int argc, char **argv) {
  const u32 cases = argc > 1 ? (u32)atoi(argv[1]) : 10000;
  u32 acc[OPS] = {};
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
    // Mostly end outside repeats and messages, so that most plans reach the verdict's later causes.
    if (w[0] % 8 != 0)
      while (!p.repeat_.empty()) p.pop_repeat();
    if (w[0] % 4 != 0 && (p.open_bytes_ || p.open_roots_ || p.open_answers_))
      p.close(R_BAT, RoundKind::ALGEBRAIC, ErrorKind::FIELD, Bound((u64)0), Priced::NOTHING, PlanRound());
    const Planned q = p.finish();
    acc[VERDICT] = str(mix(acc[VERDICT], (u32)q->cause()), q->why_not());
    for (const PlanRound &r : q->rounds_) acc[ROUNDS] = round_sum(acc[ROUNDS], r);
    acc[ROUNDS] = mix(acc[ROUNDS], (u32)q->rounds_.size());
    for (const PlanMessage &m : q->messages_) acc[MSGS] = message_sum(acc[MSGS], m);
    acc[MSGS] = mix(acc[MSGS], (u32)q->messages_.size());
    for (const std::string &n : q->parts) acc[PARTS] = str(acc[PARTS], n);
    acc[PARTS] = num(num(num(num(acc[PARTS], q->rounds()), q->size_of(0).bytes), q->size_of(1).bytes), q->size_of(2).bytes);
    acc[PARTS] = mix(mix(acc[PARTS], (u32)q->part_index("key")), q->names_of_the_format());
    for (const PlanRound &r : q->rounds_) {
      const char *fault = r.word_fault();
      acc[WORDS] = mix(str(num(acc[WORDS], most_words(r)), fault ? fault : ""), q->holds(r));
    }
    // The Cursor: made only where its guards pass; stepped by the rounds' names, with one wrong
    // name at the step that w[1] % 16 names.
    u32 &k = acc[CURSOR];
    if (!q->holds()) {
      k = str(k, std::string("Cursor: the parameters are not admitted: ") + q->why_not());
    } else if (q->set.circle != setting_of_this_build().circle || Big::cmp(q->set.p, setting_of_this_build().p) != 0 || q->set.degree != setting_of_this_build().degree) {
      k = str(k, "Cursor: the plan's errors were reckoned over another field than this build's");
    } else {
      Cursor walk(q);
      u32 at = 0;
      bool ended = false;
      for (const PlanRound &r : q->rounds_) {
        if (r.kind == RoundKind::RECORD) continue;
        if (r.count != 1) {
          k = str(k, "Cursor: a plan with repeats cannot be run"), ended = true;
          break;
        }
        if (at++ == w[1] % 16) {
          k = str(k, "Cursor: the round that is run is not the next planned one"), ended = true;
          break;
        }
        k = str(k, walk.next_round(r.name.c_str()).where);
      }
      if (!ended) k = mix(k, walk.at_end());
    }
  }
  for (int i = 0; i < OPS; ++i) printf("%s %u\n", names[i], acc[i]);
}
