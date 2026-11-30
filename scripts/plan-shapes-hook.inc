  // plan-shapes-reference.py inserts this right after cp_verify's own `sized` call, so it sees the
  // real Subproofs (the request's segments from layout.txt, the ranges from the weight layout) and
  // the sizes cp_verify derives from them. It prints checksums and ends the process.
  {
    auto mix = [](blk::u32 acc, blk::u32 x) { return acc * 31 + x; };
    auto big = [&](blk::u32 acc, const blk::Big &x) {
      for (blk::u32 w : x.w) acc = mix(acc, w);
      return mix(acc, (blk::u32)x.w.size());
    };
    auto num = [&](blk::u32 acc, blk::u64 x) { return big(acc, blk::Big(x)); };
    auto str = [&](blk::u32 acc, const std::string &t) {
      for (unsigned char ch : t) acc = mix(acc, ch);
      return mix(acc, (blk::u32)t.size());
    };
    auto real = [&](blk::u32 acc, const blk::Real &x) { return mix(big(acc, x.m), (blk::u32)x.e); };
    auto code = [&](blk::u32 acc, const blk::CodeSize &c) { return num(num(mix(acc, c.log_n), c.ell), c.r); };
    const blk::Setting &st = sizedH.d.set;
    auto stages = [&](blk::u32 acc, const std::vector<blk::Stage> &xs) {
      for (const blk::Stage &x : xs) {
        const blk::GroupSize &g = x.g;
        const blk::Analysis a = blk::analysis(st, g);
        acc = num(num(mix(mix(code(code(acc, g.main), g.mask), g.k), g.h), g.slots), g.m);
        acc = real(real(big(num(acc, x.t), a.list), a.at.delta.lo), a.at.delta.hi);
      }
      return mix(acc, (blk::u32)xs.size());
    };
    auto sizes = [&](blk::u32 acc, const blk::TestSizes &x) { return stages(num(acc, x.t), x.stages); };
    blk::u32 request = 0;
    for (const blk::ReqLink &l : subH.request.link) {
      for (const blk::ReqMessage &m : l.messages)
        request = num(num(num(num(num(request, m.shape.main_rows), m.shape.main_deg), m.shape.mask_rows), m.moment), m.life);
      request = mix(request, (blk::u32)l.messages.size());
    }
    request = num(num(request, subH.pending_rows), subH.request.link.size());
    const blk::FrameShape f = blk::frame_shape_of(PS.frame, subH);
    blk::u32 frame = num(num(num(num(num(num(num(0, f.link_rows_log), f.link_slots), f.link_cube_bits), f.link_batched_rows), f.last_rows_log), f.link_messages), f.index_rows);
    blk::u32 shape = num(0, subH.ranges.matrix_rows);
    for (const blk::WfShapeLookup &s : subH.ranges.lookups) {
      shape = num(num(num(shape, s.lookup.d), s.lookup.digit_weight.size()), s.log_rows_apart);
      for (const blk::WfRun &r : s.entries) shape = num(num(num(num(shape, r.first_place), r.first_row), r.places), r.stride);
      shape = num(shape, s.entries.size());
    }
    const blk::Sized &z = sizedH;
    blk::u32 sized = str(0, z.refused);
    if (!z.refused.empty()) fprintf(stderr, "refused: %s\n", z.refused.c_str());
    if (z.refused.empty()) {
      for (const blk::LinSized *x : {&z.batch, &z.once})
        sized = num(num(num(sizes(sizes(sizes(sized, x->folded), x->omega), x->own), x->S.fold.columns), x->batches), x->lines.input_mask_rows);
      sized = num(num(sizes(sized, z.link.linked), z.link.S.columns_first), z.link.S.columns_further);
      blk::u32 ranges = 0;
      for (const blk::WfLookup &l : z.ranges.lines.lookups) {
        ranges = num(num(num(ranges, l.d), l.mu), l.live);
        for (const blk::WfPart &p : l.parts) {
          ranges = num(ranges, p.log_places);
          for (const blk::WfRun &r : p.runs) ranges = num(num(num(num(ranges, r.first_place), r.first_row), r.places), r.stride);
          ranges = num(ranges, p.runs.size());
        }
        ranges = num(ranges, l.parts.size());
      }
      ranges = num(num(num(ranges, z.ranges.x.message.shape.main_rows), z.ranges.x.message.shape.mask_rows), z.ranges.pending);
      ranges = sizes(ranges, z.ranges.test);
      printf("ranges %u\n", ranges);
    }
    printf("request %u\nframe %u\nshape %u\nsized %u\n", request, frame, shape, sized);
    fflush(stdout);
    _exit(0);
  }
