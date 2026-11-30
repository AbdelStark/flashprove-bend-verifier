// Runs cp_verify's planning, built with plan-shapes-hook.inc, on one configuration folder.
#include <cstdio>
#include <fstream>
#include <iterator>
#include <string>
#include <vector>

#include "cp_configured.h"

static std::string rd(const std::string &path) {
  std::ifstream in(path, std::ios::binary);
  if (!in) fprintf(stderr, "plan-shapes: cannot read %s\n", path.c_str()), exit(2);
  return std::string(std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>());
}
int main(int argc, char **argv) {
  if (argc != 2) return fprintf(stderr, "usage: plan-shapes <config folder>\n"), 2;
  const std::string config = argv[1], kl = rd(config + "/KL.bin");
  std::vector<uint32_t> words(kl.size() / 4);
  for (size_t i = 0; i < words.size(); i++)
    words[i] = (uint32_t)(unsigned char)kl[4 * i] | (uint32_t)(unsigned char)kl[4 * i + 1] << 8 | (uint32_t)(unsigned char)kl[4 * i + 2] << 16 | (uint32_t)(unsigned char)kl[4 * i + 3] << 24;
  return cp_with_configured(rd(config + "/policy.txt"), rd(config + "/layout.txt"), words, 0, true, [](const blk::Configured &) { return 3; });
}
