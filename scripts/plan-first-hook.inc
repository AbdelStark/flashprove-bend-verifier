  // plan-first-reference.py inserts this right after cp_verify's own `sized` call. It prints the
  // request file's first chain as the Binder writes its plan ("first"), the same chain with every
  // sub-proof's rounds left out ("frame", the frame's own rounds: req_plan and file_proof), and
  // each segment's rounds after each commit point alone ("segment <link> <moment>"), then ends.
  {
    auto hex = [](const char *tag, const std::vector<blk::u8> &b) {
      printf("%s ", tag);
      for (blk::u8 x : b) printf("%02x", x);
      printf("\n");
    };
    auto chain = [&](const char *tag, const blk::Planned &p) {
      blk::Binder q(blk::LABEL_FIRST_CHAIN, p);
      hex(tag, q.parameter_bytes());
    };
    if (!sizedH.refused.empty()) printf("refused %s\n", sizedH.refused.c_str()), fflush(stdout), _exit(0);
    blk::Subproofs none = subH;
    none.plan = [](blk::Plan &, size_t, unsigned) {};
    chain("frame", blk::file_proof(sizedH, none, false).chains[0].plan);
    for (size_t l = 0; l < subH.request.link.size(); l++)
      for (unsigned m = 0; m < subH.request.link[l].moments(); m++) {
        blk::Plan p = blk::new_chain(sizedH.d.set, blk::Scope::REQUEST, false);
        subH.plan(p, l, m);
        char tag[64];
        snprintf(tag, sizeof tag, "segment %zu %u", l, m);
        chain(tag, p.finish());
      }
    chain("first", blk::file_proof(sizedH, subH, false).chains[0].plan);
    fflush(stdout);
    _exit(0);
  }
