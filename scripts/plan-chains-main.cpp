// The reference side of `make plan-chains-diff`: the pinned cp_verify's planning
// (cp_with_configured) on one configuration folder, printing each chain's parameter bytes as
// tools/audit/pubtool.cpp writes them: "<label> <chain> <hex>". A rejection prints cp_verify's own
// "NO: <name>" line and exit code 1.
#include <cstdio>
#include <fstream>
#include <iterator>
#include <string>
#include <vector>

#include "cp_configured.h"
#include "frame/check.h"
#include "frame/check_entry.h"
#include "frame/check_key.h"

static std::string rd(const std::string &path) {
  std::ifstream in(path, std::ios::binary);
  if (!in) fprintf(stderr, "plan-chains: cannot read %s\n", path.c_str()), exit(2);
  return std::string(std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>());
}
static std::string label;
static void wr(const char *chain, const std::vector<blk::u8> &b) {
  printf("%s %s ", label.c_str(), chain);
  for (blk::u8 x : b) printf("%02x", x);
  printf("\n");
}
int main(int argc, char **argv) {
  if (argc != 3) return fprintf(stderr, "usage: plan-chains <config folder> <label>\n"), 2;
  const std::string config = argv[1], kl = rd(config + "/KL.bin");
  label = argv[2];
  std::vector<uint32_t> words(kl.size() / 4);
  for (size_t i = 0; i < words.size(); i++)
    words[i] = (uint32_t)(unsigned char)kl[4 * i] | (uint32_t)(unsigned char)kl[4 * i + 1] << 8 | (uint32_t)(unsigned char)kl[4 * i + 2] << 16 | (uint32_t)(unsigned char)kl[4 * i + 3] << 24;
  return cp_with_configured(rd(config + "/policy.txt"), rd(config + "/layout.txt"), words, 0, true, [&](const blk::Configured &c) {
    const blk::IndexName none{std::vector<blk::u8>(blk::DIGEST_BYTES, 0), blk::IndexRecord()};
    {
      blk::Binder q(blk::LABEL_FIRST_CHAIN, c.proof().chains[0].plan);
      (void)blk::bind_request_parameters(q, c);
      wr("proof.first", q.parameter_bytes());
    }
    {
      blk::Binder q(blk::LABEL_PROOF_SHARED_CHAIN, c.proof().chains[1].plan);
      q.configuration(c.fixed().configuration);
      blk::LinPublic x;
      blk::lin_bind_parameters(q, c.fixed().codes, c.fixed().lin, x);
      wr("proof.shared", q.parameter_bytes());
    }
    {
      blk::Binder q(blk::LABEL_PROOF_SECOND_CHAIN, c.proof().chains[2].plan);
      q.configuration(c.fixed().configuration);
      wr("proof.second", q.parameter_bytes());
    }
    const blk::KeyFixed fixed = blk::key_fixed(c);
    {
      blk::Binder q(blk::LABEL_ONE_TIME_CHAIN, c.key().chains[0].plan);
      (void)blk::bind_one_time_chain(q, fixed, none);
      wr("key.one-time", q.parameter_bytes());
    }
    {
      blk::Binder q(blk::LIN_LABEL_SHARED, c.key().chains[1].plan);
      q.configuration(fixed.configuration);
      blk::LinPublic x;
      blk::lin_bind_parameters(q, fixed.codes, fixed.lin, x);
      wr("key.shared", q.parameter_bytes());
    }
    {
      blk::Binder q(blk::LIN_LABEL_SECOND, c.key().chains[2].plan);
      q.configuration(fixed.configuration);
      wr("key.second", q.parameter_bytes());
    }
    {
      blk::Binder q(blk::LINK_LABEL, c.entry().chains.at(0).plan);
      (void)blk::link_bind(q, c.configuration(), c.sized().entry_codes, c.sized().link.S, none, none);
      wr("entry", q.parameter_bytes());
    }
    return 0;
  });
}
