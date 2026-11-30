// Differential reference for src/plan_blocks.bend: draws the same pseudo-random groups, plans,
// proximity tests and tables as tests/plan_blocks_random.bend from xorshift32, runs them through the
// pinned blocks/numbers/blocks.h, and prints one checksum per kind. With a second argument it also
// runs the frame lines of the bundled configurations (record.f2.txt, which full-size and
// full-size-clipped-gap use, and target_small_f2, which accepted-proof and its clipped-gap copy use)
// and that many perturbations of them: derive.h's solve_group, solve_stages and plan_iopp on each
// group line, and size_recorded_table on each table line. `make plan-blocks-diff` compares the two.
// No case reaches a BLK_REQUIRE: the planners only refuse.
#define BLK_PLANS_BY_HAND_FOR_A_TEST
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>

#include "numbers/blocks.h"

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
static u32 group(u32 acc, const PricedGroup &g) {
  acc = num(mix(mix(code(code(acc, g.main), g.mask), g.k), g.h), g.slots);
  return num(mix(mix(acc, g.said), g.rule), g.m);
}
static u32 round_sum(u32 acc, const PlanRound &r) {
  acc = str(str(acc, r.name), r.where);
  acc = mix(mix(mix(acc, (u32)r.kind), (u32)r.why), (u32)r.scope);
  acc = mix(real(acc, r.error), r.rests == CountSource::THIRD);
  acc = num(mix(num(mix(acc, r.work_bits), r.count), r.part), (u64)r.message_bytes);
  acc = num(num(num(mix(mix(acc, r.roots), r.answers), r.draw_E), r.draw_nonzero), r.draw_positions);
  acc = num(num(num(mix(acc, r.log_n), r.draw_trits), r.rows), r.first_list);
  acc = group(acc, r.group);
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
static u32 plan_sum(u32 acc, Plan &p) {
  const Planned q = p.finish();
  acc = str(mix(acc, (u32)q->cause()), q->why_not());
  for (const PlanRound &r : q->rounds_) acc = round_sum(acc, r);
  acc = mix(acc, (u32)q->rounds_.size());
  for (const PlanMessage &m : q->messages_) acc = message_sum(acc, m);
  return mix(acc, (u32)q->messages_.size());
}
static u32 bound(u32 acc, const Bound &b) { return mix(real(real(acc, b.lo), b.hi), b.bad); }
static u32 proximity(u32 acc, const Proximity &x) {
  acc = bound(bound(bound(acc, x.agree), x.delta), x.count);
  return big(mix(mix(num(acc, x.m), x.from_m), x.source == CountSource::THIRD), x.list);
}
static u32 analysis_sum(u32 acc, const Analysis &a) {
  acc = proximity(acc, a.at);
  if (a.with_mask) acc = proximity(acc, a.mask_at);
  return mix(str(big(acc, a.list), a.fault ? a.fault : ""), a.bad());
}
static u32 stages_sum(u32 acc, const std::vector<Stage> &st) {
  for (const Stage &x : st) acc = num(num(group(acc, priced(x.g)), x.t), x.r_ood);
  return mix(acc, (u32)st.size());
}

static Scope scope_of(u32 x) { return x % 3 == 0 ? Scope::REQUEST : x % 3 == 1 ? Scope::SHARED : Scope::ONCE; }
static u32 small_work(u32 x) { return x % 3 == 0 ? (x >> 8) % 20 : 0; }

static Setting setting_of(const u32 *u) {
  Setting st = u[0] % 2 ? setting_goldilocks() : setting_m61();
  st.target = 80 + u[1] % 60;
  st.samples = 1 + u[2] % 2;
  st.set_work(ErrorKind::QUERY, Scope::REQUEST, small_work(u[3]));
  st.set_work(ErrorKind::CLOSENESS, Scope::REQUEST, small_work(u[4]));
  st.set_work(ErrorKind::SMALL, Scope::REQUEST, small_work(u[5]));
  st.set_work(ErrorKind::QUERY, Scope::SHARED, small_work(u[6]));
  return st;
}

static GroupSize shape_of(const u32 *u) {
  GroupSize g;
  g.name = "g";
  const unsigned log_n = 10 + u[8] % 9;
  g.main.name = "m", g.main.log_n = log_n, g.main.ell = (u64)1 << (log_n - 2 - u[9] % 3), g.main.r = u[10] % 100;
  if (u[11] % 2) {
    const unsigned ml = log_n - u[12] % 4;
    g.mask.name = "z", g.mask.log_n = ml, g.mask.ell = (u64)1 << (ml - 3 - u[13] % 3), g.mask.r = u[14] % 100, g.mask.over_E = true;
  }
  g.k = u[15] % 7;
  g.h = g.has_mask() ? u[16] % (g.k + 1) : (u[16] % 8 == 0 ? 1 : 0);
  g.slots = 1 + u[17] % 2;
  return g;
}

static GroupLoad load_of(const u32 *u) {
  GroupLoad l;
  if (u[18] % 2) l.cube_bits = 10 + u[19] % 30, l.messages = 1 + u[20] % 8, l.batched_rows = (u64)1 << (u[21] % 24);
  return l;
}

static PscSize psc_of(u32 v) {
  PscSize x;
  for (u32 j = 0; j < v % 5; ++j) x.degree.push_back(1 + (v >> (4 + 2 * j)) % 3);
  x.degree_Y = 1 + (v >> 20) % 3, x.values = (v >> 22) % 4, x.with_Y = (v >> 24) % 2;
  return x;
}

static LookupSize lookup_of(u32 v) {
  std::vector<unsigned> parts;
  if ((v >> 20) % 3 >= 1) parts.push_back((v >> 22) % 8);
  if ((v >> 20) % 3 == 2) parts.push_back((v >> 25) % 8);
  return LookupSize(v % 12, 1 + (v >> 4) % 10, (v >> 8) % 8, (v >> 11) % 2, (v >> 12) % 3 == 0 ? (v >> 14) % 70 : 0, parts);
}

static void op(Plan &p, u32 which, u32 v, const GroupSize &g, const GroupSize &gat, const TreeSize &tree) {
  GroupSize one = g;
  one.k = one.h = 0;
  switch (which % 24) {
    case 0: plan_send(p, "send", {SampleSize{8 + v % 24, {g}}}, v % 3, (v >> 8) % 2); break;
    case 1: plan_bat(p, "bat", {g}, 1 + v % 1000); break;
    case 2: plan_bat_sigma(p, "sigma", 1 + v % 1000); break;
    case 3: plan_split(p, "split"); break;
    case 4: plan_psc(p, "psc", psc_of(v)); break;
    case 5: plan_zero(p, "zero", v % 30); break;
    case 6: plan_line(p, "line"); break;
    case 7: plan_lookup(p, "lkp", lookup_of(v)); break;
    case 8: plan_rng(p, "rng", v % 3 == 0 ? (u64)v << 31 : v % 5000); break;
    case 9: plan_fold(p, "fold", g, v % 2); break;
    case 10: plan_loc(p, "loc", g, {tree}); break;
    case 11: plan_cs(p, "cs", g, g, 8 + v % 20, v % 5, 1 + (v >> 8) % 4, {tree}, v % 2); break;
    case 12: plan_base(p, "base", one, {tree}, v % 2); break;
    case 13: plan_fold(p, "fold at", gat, 1); break;
    case 14: plan_loc(p, "loc at", gat, {}); break;
    case 15: plan_product_tree(p, "tree", v % 4, (v >> 4) % 3); break;
    case 16: plan_batt(p, "batt", 1 + v % 100, (v >> 8) % 4); break;
    case 17: plan_seal(p, "seal"); break;
    case 18: plan_shift(p, "shift", 1 + v % 4096); break;
    case 19: plan_join(p, "join", v % 10); break;
    case 20: plan_lkp(p, "lkp1", v % 20); break;
    case 21: plan_chain_start(p, "start", v % 2); break;
    case 22: plan_file_item(p, "item", "here", (MessageKind)(v % 8), v % 3 ? v % 500 : 0, 0, (v >> 8) % 7); break;
    default: plan_open(p, "open", tree, 1 + v % 300); break;
  }
}

static TreeSize tree_of(u32 v, unsigned log_n) {
  TreeSize t;
  t.name = "t", t.log_n = log_n, t.leaf_bytes = 8 * (1 + v % 64);
  if (v % 4 == 0) t.one_list = true;
  t.from_another_chain = (v >> 8) % 8 == 4;
  return t;
}

enum { GROUPS, PLANS, STAGES, TABLES, KINDS };
static const char *names[KINDS] = {"groups", "plans", "stages", "tables"};

static void stages_case(const u32 *u, const Setting &st, Scope scope, u32 *acc) {
  GroupSize g;
  g.name = "s";
  const unsigned log_n = 14 + u[40] % 5, ml = log_n - 4 - u[42] % 2;
  g.main.name = "sm", g.main.log_n = log_n, g.main.ell = (u64)1 << (log_n - 2 - u[41] % 2);
  g.mask.name = "sz", g.mask.log_n = ml, g.mask.ell = (u64)1 << (ml - 5), g.mask.over_E = true;
  g.k = 3 + u[43] % 4, g.h = u[44] % 2;
  g = size_group(st, scope, g, GroupLoad());
  Plan p(st);
  p.begin_scope(scope);
  const u64 t1 = plan_positions(p, analysis(st, g).at.agree);
  std::vector<StageChoice> c;
  c.push_back(StageChoice{2 + u[45] % 3, u[46] % 3, log_n - 1 - u[47] % 2, ml - u[48] % 2});
  if (u[49] % 2) c.push_back(StageChoice{2 + (u[49] >> 4) % 2, u[50] % 2, log_n - 3 - u[50] % 2, ml - 1 - (u[50] >> 4) % 2});
  const unsigned L = 10 + u[51] % 4;
  c.push_back(StageChoice{0, 0, L, L});
  const std::vector<Stage> sts = solve_stages(p, g, t1, c);
  acc[STAGES] = str(stages_sum(acc[STAGES], sts), p.why());
  plan_iopp(p, "iopp", sts, {tree_of(u[55], log_n)}, 1 + u[52] % 200, u[53] % 2, u[54] % 2 == 0);
  acc[STAGES] = plan_sum(acc[STAGES], p);
}

static u32 table_sum(u32 acc, const Setting &st, const TableSize &T) {
  const TableAnalysis a = analysis(st, T);
  return mix(proximity(proximity(acc, a.once), a.later), table_admitted(T, a));
}

static void table_case(const u32 *u, const Setting &st, Scope scope, const GroupSize &g, u32 *acc) {
  TableSize T;
  const unsigned log_n = 12 + u[56] % 6;
  T.code.name = "T", T.code.log_n = log_n, T.code.ell = (u64)(1 + u[57] % 7) << (log_n - 4 - (u[57] >> 4) % 2), T.code.r = u[58] % 3000;
  T.v = 3 + u[59] % 6, T.answers = u[60] % 5 == 0 ? 0 : 1;
  if (u[61] % 2) {
    T.distances.radius = ((u64)1 << log_n) >> (2 + (u[61] >> 1) % 3);
    T.distances.later_radius = T.distances.radius - (u[61] >> 4) % 64;
  } else {
    T.distances.m_once = 3 + u[62] % 60, T.distances.m_later = 3 + (u[62] >> 8) % 60;
  }
  acc[TABLES] = table_sum(acc[TABLES], st, T);
  Plan p(st);
  p.compact = u[63] % 2;
  p.begin_scope(scope);
  plan_record(p, "record", T);
  LinSize x{SampleSize{8 + u[60] % 20, {g}}, SampleSize{9, {g}}, SampleSize{10, {g}}};
  x.instances = 1 + (u[60] >> 8) % 4, x.k_lo = (u[60] >> 12) % 5, x.rows_log = (u[60] >> 16) % 9, x.one_time = (u[60] >> 20) % 2;
  x.roots_u = (u[60] >> 21) % 2;
  const TreeSize tree = tree_of(u[59] >> 8, log_n);
  plan_lin_first(p, "lin", x);
  plan_seal(p, "lin");
  const u64 nu = plan_lin_shared(p, "lin", T, x, tree);
  u64 a = 0, b = 0;
  plan_link(p, "link", T, SampleSize{12, {g}}, tree, a, b);
  acc[TABLES] = num(num(num(plan_sum(acc[TABLES], p), nu), a), b);
  if (u[63] % 8 == 0) {
    TableSize S = T;
    S.distances = TableDistances();
    const bool ok = size_recorded_table(st, S, 1 + u[62] % 64, S.v + u[59] % 12);
    acc[TABLES] = num(num(mix(acc[TABLES], ok), S.distances.m_once), S.distances.m_later);
  }
}

// --- the frame lines of the bundled configurations

struct GroupLine {
  const char *name;
  unsigned log_n, log_ell, mlog, mlog_ell, k, h;
  std::vector<StageChoice> stages;
};
struct Frame {
  std::vector<GroupLine> groups;
  unsigned v, table_log_n;
  u64 ell, r;
  unsigned block_log;
};
static std::vector<StageChoice> sc(std::vector<unsigned> w) {
  std::vector<StageChoice> c;
  for (size_t i = 0; i + 3 < w.size(); i += 4) c.push_back(StageChoice{w[i], w[i + 1], w[i + 2], w[i + 3]});
  return c;
}
static Frame record_frame() {
  return Frame{{{"link", 23, 22, 17, 13, 8, 0, sc({4, 3, 22, 17, 3, 3, 19, 16, 3, 3, 16, 15, 4, 4, 13, 13, 0, 0, 15, 15})},
                {"folded", 24, 22, 13, 6, 7, 0, sc({5, 2, 21, 12, 4, 2, 17, 12, 4, 2, 13, 12, 0, 0, 14, 14})},
                {"omega", 22, 18, 13, 6, 4, 0, sc({4, 3, 18, 14, 4, 3, 14, 13, 0, 0, 15, 15})},
                {"own", 22, 18, 13, 8, 5, 1, sc({4, 3, 18, 15, 3, 3, 15, 14, 3, 3, 13, 13, 0, 0, 15, 15})},
                {"once-folded", 24, 22, 13, 6, 7, 0, sc({5, 2, 21, 12, 4, 2, 17, 12, 4, 2, 13, 12, 0, 0, 14, 14})},
                {"once-omega", 22, 18, 13, 6, 4, 0, sc({4, 3, 18, 14, 4, 3, 14, 13, 0, 0, 15, 15})},
                {"once-own", 22, 18, 13, 8, 5, 1, sc({4, 3, 18, 15, 3, 3, 15, 14, 3, 3, 13, 13, 0, 0, 15, 15})},
                {"once-ranges", 22, 18, 16, 12, 4, 4, sc({4, 3, 19, 17, 3, 3, 17, 17, 0, 0, 20, 20})}},
               11, 32, 402653184, 44040191, 18};
}
static Frame small_frame() {
  return Frame{{{"link", 18, 17, 17, 13, 9, 0, sc({4, 3, 17, 17, 3, 3, 16, 16, 3, 3, 15, 15, 0, 0, 15, 15})},
                {"folded", 17, 15, 13, 6, 5, 0, sc({4, 2, 14, 12, 0, 0, 14, 14})},
                {"omega", 18, 14, 13, 6, 2, 0, sc({4, 3, 14, 13, 0, 0, 15, 15})},
                {"own", 18, 14, 13, 8, 3, 1, sc({4, 3, 14, 13, 0, 0, 15, 15})},
                {"once-folded", 17, 15, 13, 6, 5, 0, sc({4, 2, 14, 12, 0, 0, 14, 14})},
                {"once-omega", 18, 14, 13, 6, 2, 0, sc({4, 3, 14, 13, 0, 0, 15, 15})},
                {"once-own", 18, 14, 13, 8, 3, 1, sc({4, 3, 14, 13, 0, 0, 15, 15})},
                {"once-ranges", 22, 18, 16, 10, 3, 3, sc({4, 3, 19, 17, 3, 3, 17, 17, 0, 0, 20, 20})}},
               8, 23, 524288, 65535, 11};
}

// setting_of (derive.h) at the bundled lines: sec 128, answers 1, salt 40, work positions 20 28 32.
static Setting frame_setting(unsigned target, unsigned positions) {
  Setting s = setting_goldilocks();
  s.target = target, s.samples = 1, s.salt_bytes = 40;
  s.set_work(ErrorKind::QUERY, Scope::REQUEST, positions);
  s.set_work(ErrorKind::QUERY, Scope::SHARED, 28);
  s.set_work(ErrorKind::QUERY, Scope::ONCE, 32);
  return s;
}

// derive.h's solve_group, with draws(t) = t.
static bool solve_group(const Setting &s, Scope scope, const GroupLoad &load, GroupSize &group, u64 &t0, std::string &why) {
  const GroupSize shape = group;
  for (int turn = 0; turn < 32; ++turn) {
    GroupSize g = shape;
    g.main.r = tail_for(s, t0), g.mask.r = tail_for(s, t0);
    if (g.main.dim(s) > g.main.n() || g.mask.dim(s) > g.mask.n()) return why = shape.name + ": message and random coordinates exceed the code's length", false;
    const Bound margin(Real::two_to(-(long)s.target - 30));
    group = size_group(s, scope, g, load);
    const bool serves = group_holds(s, scope, group, load);
    const Analysis a = analysis(s, group);
    const u64 t = serves ? scope_positions(s, scope, a.at.agree, margin) : a.fault ? positions_from_below(s, scope, g, load, margin) : 0;
    if (!serves && t <= t0) return why = shape.name + ": " + (a.fault ? a.fault : "no distance under its rule holds the group's rounds at the target"), false;
    if (!t) return why = shape.name + ": no number of positions reaches the target", false;
    if (t <= t0) return true;
    t0 = t;
  }
  return why = shape.name + ": positions and random coordinates do not settle", false;
}

static u32 frame_group(u32 acc, const Setting &s, const GroupLine &l) {
  const std::string name = l.name;
  const Scope scope = name == "link" ? Scope::REQUEST : name.rfind("once", 0) == 0 ? Scope::ONCE : Scope::SHARED;
  GroupSize g;
  g.name = name, g.k = l.k, g.h = l.h;
  g.main.name = name, g.main.log_n = l.log_n, g.main.ell = (u64)1 << l.log_ell;
  g.mask.name = name + " mask", g.mask.log_n = l.mlog, g.mask.ell = (u64)1 << l.mlog_ell, g.mask.over_E = true;
  GroupLoad load;
  load.cube_bits = stage_cube_bits(g), load.messages = 8, load.batched_rows = (u64)1 << 16;
  u64 t = 0;
  std::string why;
  solve_group(s, scope, load, g, t, why);
  acc = str(num(group(acc, priced(g)), t), why);
  if (name == "link") g.name = "last", g.k = 1, g.slots = 1, g.main.over_E = true;
  Plan p(s);
  p.begin_scope(scope);
  const std::vector<Stage> st = solve_stages(p, g, t, l.stages);
  acc = str(stages_sum(acc, st), p.why());
  TreeSize tree;
  tree.name = "rows", tree.log_n = g.main.log_n, tree.leaf_bytes = (u64)8 << g.k;
  plan_iopp(p, name, st, {tree}, 100, 1);
  return plan_sum(acc, p);
}

static u32 frame_table(u32 acc, const Setting &s, unsigned v, unsigned log_n, u64 ell, u64 r, unsigned block_log) {
  TableSize T;
  T.code.name = "table", T.code.log_n = log_n, T.code.ell = ell, T.code.r = r, T.v = v, T.answers = 1;
  const bool ok = size_recorded_table(s, T, 64, block_log);
  return table_sum(num(num(mix(acc, ok), T.distances.m_once), T.distances.m_later), s, T);
}

static unsigned nudge(unsigned x, bool up) { return up ? x + 1 : x ? x - 1 : 1; }

int main(int argc, char **argv) {
  const u32 cases = argc > 1 ? (u32)atoi(argv[1]) : 10000;
  u32 acc[KINDS] = {};
  for (u32 c = 0; c < cases; ++c) {
    u32 u[64];
    for (u32 &x : u) x = rnd();
    const Setting st = setting_of(u);
    const Scope scope = scope_of(u[7]);
    const GroupSize shape = shape_of(u);
    const GroupLoad load = load_of(u);
    const GroupSize g = size_group(st, scope, shape, load);
    const Analysis a = analysis(st, g);
    acc[GROUPS] = num(analysis_sum(num(acc[GROUPS], g.m), a), scope_positions(st, scope, a.at.agree));
    acc[GROUPS] = mix(acc[GROUPS], group_holds(st, scope, g, load));
    const GroupSize gat = group_at(shape, ((u64)1 << shape.main.log_n) >> (2 + u[23] % 3));
    acc[GROUPS] = analysis_sum(acc[GROUPS], analysis(st, gat));
    Plan p(st);
    p.compact = u[22] % 2;
    p.begin_scope(scope);
    const TreeSize tree = tree_of(u[24], shape.main.log_n);
    for (int i = 0; i < 6; ++i) op(p, u[26 + i], u[32 + i], g, gat, tree);
    acc[PLANS] = plan_sum(acc[PLANS], p);
    if (c % 4 == 0) stages_case(u, st, scope, acc);
    if (c % 4 == 2) table_case(u, st, scope, g, acc);
  }
  for (int i = 0; i < KINDS; ++i) printf("%s %u\n", names[i], acc[i]);
  if (argc > 2) {
    const u32 perturbations = (u32)atoi(argv[2]);
    u32 bundled = 0, perturbed = 0;
    const Frame frames[2] = {record_frame(), small_frame()};
    const Setting s = frame_setting(128, 20);
    for (const Frame &f : frames) {
      for (const GroupLine &l : f.groups) bundled = frame_group(bundled, s, l);
      bundled = frame_table(bundled, s, f.v, f.table_log_n, f.ell, f.r, f.block_log);
    }
    for (u32 c = 0; c < perturbations; ++c) {
      u32 u[8];
      for (u32 &x : u) x = rnd();
      const Frame &f = frames[u[0] % 2];
      GroupLine l = f.groups[u[1] % 8];
      const bool up = u[3] % 2;
      unsigned target = 128, positions = 20;
      switch (u[2] % 10) {
        case 0: l.log_n = nudge(l.log_n, up); break;
        case 1: l.log_ell = nudge(l.log_ell, up); break;
        case 2: l.mlog = nudge(l.mlog, up); break;
        case 3: l.mlog_ell = nudge(l.mlog_ell, up); break;
        case 4: l.k = nudge(l.k, up); break;
        case 5: {
          StageChoice &x = l.stages[u[4] % l.stages.size()];
          unsigned *field[4] = {&x.k, &x.h, &x.log_n, &x.mask_log_n};
          *field[u[5] % 4] = nudge(*field[u[5] % 4], up);
          break;
        }
        case 6: target = up ? 136 : 120; break;
        case 7: positions = up ? 24 : 16; break;
        case 8: l.h = nudge(l.h, up); break;
        default: break;
      }
      const Setting ps = frame_setting(target, positions);
      if (u[2] % 10 == 9)
        perturbed = frame_table(perturbed, ps, nudge(f.v, up), f.table_log_n, f.ell, f.r + (up ? 1000 : 0), nudge(f.block_log, u[6] % 2));
      else
        perturbed = frame_group(perturbed, ps, l);
    }
    printf("bundled %u\nperturbed %u\n", bundled, perturbed);
  }
}
