  // plan-first-reference.py inserts this before plan-first-hook.inc: each segment's planner inputs,
  // "input <link> <kind> ...", so that the Bend planners can be checked apart from the model's sizes.
  {
    auto fo = [](const HForest &h) { printf(" %d %d %d", h.v(), h.d(), h.NC > 1 ? 1 : 0); };
    auto tail = [&](const HTailF2 &t) {
      u64 cols = 0;
      for (auto &M : t.mats) cols += M.k;
      printf(" %llu", (unsigned long long)cols);
      fo(t.f9);
    };
    for (size_t l = 0; l < linksH.size(); l++) {
      const LinkH &X = linksH[l];
      printf("input %zu %d", l, X.kind);
      if (X.kind == 0) {
        const blk::LayerRounds &x = hookX[X.g];
        fo(y.fo);
        printf(" %u %u %u %u %u %u %u %u %u %llu %llu %llu %llu %d %llu %llu %llu %d %d", x.lt, x.ls, x.lNI, x.lPd, x.ll, x.lPf, x.lfe, x.lamS, x.lkW,
               (unsigned long long)x.NI, (unsigned long long)x.NS, (unsigned long long)x.NP, (unsigned long long)x.NO, x.with_terms ? 1 : 0,
               (unsigned long long)x.shown_by_the_terms, (unsigned long long)x.never_sent, (unsigned long long)x.weight_claims, x.first_group ? 1 : 0,
               x.routed ? 1 : 0);
        tail(*X.tl);
        printf(" %llu\n", (unsigned long long)hidPlans2[X.g].nBatched);
      } else if (X.kind == 1) {
        const AttentionSubProof &A = AH2[X.g];
        const blk::AttentionRounds &o = A.own;
        fo(A.fs);
        printf(" %u %u %u %u %u %u %u %u %u %u %llu %zu", o.lt, o.lgk, o.pairs, o.Lam, o.plane_messages, o.e, o.value_m, o.value_d, o.attained, o.bits,
               (unsigned long long)o.rows, o.score.size());
        for (auto &s : o.score) printf(" %u %u", s.first, s.second);
        tail(*X.tl);
        printf("\n");
      } else {
        const blk::HeadRounds &o = PH2.own;
        fo(HLy.fs);
        printf(" %u %u %u %u %u %u %llu", o.lt, o.lPd, o.lkW, o.sums, o.products, o.row_values, (unsigned long long)o.rows);
        tail(*X.tl);
        printf("\n");
      }
    }
  }
