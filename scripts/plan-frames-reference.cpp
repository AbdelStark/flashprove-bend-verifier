// Differential reference for src/plan_frames.bend: reads the frame lines of the bundled
// configurations (record.f2.txt, which full-size and full-size-clipped-gap use, and
// target_small_f2/policy.txt, which accepted-proof and its clipped-gap copy use) with the pinned
// read_parameters, then runs derive, sized_table and the ranges' test (derive.h, files.h,
// wf_frame.h's solve_group and solve_test) on them and on that many perturbations, each one changed
// number. tests/plan_frames_random.bend draws the same perturbations from xorshift32 and prints the
// same checksums; `make plan-frames-diff` compares the two. Checksums cover each test's t and solved
// stages (codes, k, h, slots, m, t, list size and the exact delta), the derived columns, batches and
// table distances, and every refusal's text.
#define BLK_PLANS_BY_HAND_FOR_A_TEST
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>

#include "frame/files.h"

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
static u32 code(u32 acc, const CodeSize &c) { return num(num(mix(acc, c.log_n), c.ell), c.r); }
static u32 stages(u32 acc, const Setting &st, const std::vector<Stage> &xs) {
  for (const Stage &x : xs) {
    const GroupSize &g = x.g;
    const Analysis a = analysis(st, g);
    acc = num(num(mix(mix(code(code(acc, g.main), g.mask), g.k), g.h), g.slots), g.m);
    acc = real(real(big(num(acc, x.t), a.list), a.at.delta.lo), a.at.delta.hi);
  }
  return mix(acc, (u32)xs.size());
}
static u32 sizes(u32 acc, const Setting &st, const TestSizes &x) { return stages(num(acc, x.t), st, x.stages); }

static Parameters read(const char *path) {
  std::ifstream f(path);
  std::stringstream b;
  b << f.rdbuf();
  Parameters p;
  std::string why;
  if (!read_parameters(b.str(), p, why)) fprintf(stderr, "%s: %s\n", path, why.c_str()), exit(1);
  return p;
}

static unsigned nudge(unsigned x, bool up) { return up ? x + 1 : x ? x - 1 : 1; }

struct Config {
  Parameters p;
  unsigned link_k, ranges_k, ranges_h;
  u64 index_rows;
};

static u32 run(u32 acc, const Config &c) {
  FrameShape f;
  f.link_rows_log = c.link_k, f.last_rows_log = 1, f.link_cube_bits = 0, f.link_slots = 1, f.link_messages = 8;
  f.link_batched_rows = (u64)1 << 16, f.index_rows = c.index_rows;
  const Derived d = derive(c.p, f);
  const Setting &st = d.set;
  acc = str(acc, d.refused);
  acc = stages(num(acc, d.link.t), st, {Stage{d.link.group, d.link.t}});
  acc = sizes(acc, st, d.last);
  acc = num(num(num(num(acc, d.table.distances.radius), d.table.distances.later_radius), d.table.distances.m_once), d.table.distances.m_later);

  const Sized z = sized_table(c.p, c.index_rows);
  acc = str(acc, z.refused);
  for (const LinSized *x : {&z.batch, &z.once})
    acc = num(num(sizes(sizes(sizes(acc, st, x->folded), st, x->omega), st, x->own), x->S.fold.columns), x->batches);
  acc = num(num(sizes(acc, st, z.link.linked), z.link.S.columns_first), z.link.S.columns_further);

  TestSizes r;
  r.group = shape_of("once-ranges", c.p.once_ranges, c.ranges_k, false), r.group.h = c.ranges_h;
  GroupLoad load;
  load.cube_bits = stage_cube_bits(r.group), load.messages = 1, load.batched_rows = (u64)1 << 16;
  std::string why;
  if (solve_group(st, Scope::ONCE, load, [](u64 t) { return t; }, r, why)) solve_test(st, Scope::ONCE, c.p.once_ranges, r, why);
  return str(sizes(acc, st, r), why);
}

static GroupLine &group_at(Parameters &p, unsigned i) {
  GroupLine *g[8] = {&p.link, &p.folded, &p.omega, &p.own, &p.once_folded, &p.once_omega, &p.once_own, &p.once_ranges};
  return *g[i % 8];
}

int main(int argc, char **argv) {
  if (argc < 4) return fprintf(stderr, "usage: %s record.f2.txt target_small_f2/policy.txt perturbations\n", argv[0]), 2;
  const Config configs[2] = {{read(argv[1]), 8, 4, 4, 3076096}, {read(argv[2]), 9, 3, 3, 59392}};
  u32 bundled = 0, perturbed = 0;
  for (const Config &c : configs) bundled = run(bundled, c);
  const u32 n = (u32)atoi(argv[3]);
  for (u32 i = 0; i < n; ++i) {
    u32 u[8];
    for (u32 &x : u) x = rnd();
    Config c = configs[u[0] % 2];
    GroupLine &l = group_at(c.p, u[1]);
    const bool up = u[3] % 2;
    switch (u[2] % 10) {
      case 0: l.log_n = nudge(l.log_n, up); break;
      case 1: l.log_ell = nudge(l.log_ell, up); break;
      case 2: l.mask_log_n = nudge(l.mask_log_n, up); break;
      case 3: l.mask_log_ell = nudge(l.mask_log_ell, up); break;
      case 4: {
        StageChoice &x = l.stages[u[4] % l.stages.size()];
        unsigned *field[4] = {&x.k, &x.h, &x.log_n, &x.mask_log_n};
        *field[u[5] % 4] = nudge(*field[u[5] % 4], up);
        break;
      }
      case 5: c.p.sec = up ? 136 : 120; break;
      case 6: c.p.work[3][0] = up ? 24 : 16; break;
      case 7: c.p.table_random = up ? c.p.table_random + 1000 : c.p.table_random - 1000; break;
      case 8: c.p.block_log = nudge(c.p.block_log, up); break;
      default: c.index_rows = up ? 2 * c.index_rows : c.index_rows / 2, c.p.slots = up ? 128 : 32; break;
    }
    perturbed = run(perturbed, c);
  }
  printf("bundled %u\nperturbed %u\n", bundled, perturbed);
}
