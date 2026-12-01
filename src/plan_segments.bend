import Base
import ./plan_numbers.bend as N
import ./plan_plans.bend as P
import ./plan_blocks.bend as B

# The sub-proofs' own rounds after each commit point: a port of the pinned planners that cp_verify
# calls through `subH.plan` (verifier/src/vf_segments.inc): prover/prover/plan_rounds.h (layers),
# prover/attn/plan_rounds.h (attention), prover/head/plan_rounds.h and prover/hiding/token_plan.h
# (the head), forestPlan (verifier/src/vf_lookup_argument.h) and HTailF2::planRounds
# (verifier/src/vf_smallness_test_members.inc). Each def names the C++ it ports. Their inputs are
# the sizes in `Seg`.

# A look-up's sizes as forestPlan reads them: v = dT + rK, d = kT + cK, and whether NC > 1.
type Forest is Data:
  Forest{v: U32, d: U32, shifted: Bool}

# The approximate range check's: the matrices' columns, summed, and its digits' look-up (f9).
type Tail is Data:
  Tail{columns: U32, digits: Forest}

# blk::LayerRounds, with the look-up y.fo, the range check and the claims that its last round batches.
type Layer is Data:
  Layer{look: Forest, lt: U32, ls: U32, lNI: U32, lPd: U32, ll: U32, lPf: U32, lfe: U32, lamS: U32, lkW: U32,
    NI: U32, NS: U32, NP: U32, NO: U32, with_terms: Bool, shown: U32, never_sent: U32, weight_claims: U32,
    first_group: Bool, routed: Bool, tail: Tail, claims: U32}

# A score segment of the attention: (variables, pieces).
type Score is Data:
  Score{nv: U32, pieces: U32}

# blk::AttentionRounds, with its look-up and range check.
type Attention is Data:
  Attention{look: Forest, lt: U32, lgk: U32, pairs: U32, Lam: U32, plane_messages: U32, e: U32, value_m: U32,
    value_d: U32, attained: U32, bits: U32, rows: U32, score: List<&2, Score>, tail: Tail}

# blk::HeadRounds, with its look-up and range check.
type Head is Data:
  Head{look: Forest, lt: U32, lPd: U32, lkW: U32, sums: U32, products: U32, row_values: U32, rows: U32, tail: Tail}

# One segment (LinkH): kind 0 layers, 1 attention, 2 the head.
type Seg is Data:
  SegLayer{x: Layer}
  SegAttention{x: Attention}
  SegHead{x: Head}

def big(+x: U32) -> N.Big:
  B.big(x)

def psc(+degree: List<&2, U32>, +degree_Y: U32, +values: U32) -> B.PscSize:
  B.PscSize{degree, degree_Y, values, True{}}

def threes(+n: U32) -> List<&2, U32>:
  B.threes(U32.to_nat(n), 3)

def layer_look(x: Layer) -> Forest:
  Layer{v, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = x
  v

def layer_tail(x: Layer) -> Tail:
  Layer{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, v, _} = x
  v

def layer_claims(x: Layer) -> U32:
  Layer{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, v} = x
  v

def attention_look(x: Attention) -> Forest:
  Attention{v, _, _, _, _, _, _, _, _, _, _, _, _, _} = x
  v

def attention_rows(x: Attention) -> U32:
  Attention{_, _, _, _, _, _, _, _, _, _, _, v, _, _} = x
  v

def attention_tail(x: Attention) -> Tail:
  Attention{_, _, _, _, _, _, _, _, _, _, _, _, _, v} = x
  v

def head_look(x: Head) -> Forest:
  Head{v, _, _, _, _, _, _, _, _} = x
  v

def head_tail(x: Head) -> Tail:
  Head{_, _, _, _, _, _, _, _, v} = x
  v

# forestPlan
def forest_plan(+d: P.Draft, +place: String, +h: Forest) -> P.Draft:
  Forest{+v, +dd, +shifted} = h
  B.plan_lookup(d, place, B.LookupSize{v, dd, 5, shifted, 0, []})

# HTailF2::planRounds; which = 0: the matrix (plan_rng), 1: the digits' look-up.
def tail_columns(t: Tail) -> U32:
  Tail{x, _} = t
  x

def tail_digits(t: Tail) -> Forest:
  Tail{_, x} = t
  x

def tail_plan(first: Bool, +d: P.Draft, +place: String, +t: Tail) -> P.Draft:
  match first:
    case True{}: B.plan_rng(d, place, big(tail_columns(t)))
    case False{}: forest_plan(d, place ++ ", digits", tail_digits(t))

# plan_product_layer
def product_layer(+d: P.Draft, +place: String, +variables: U32) -> P.Draft:
  B.plan_line(B.plan_psc(d, place, psc(threes(variables), 2, 2)), place)

# plan_token_sumcheck (layers)
def token_sumcheck(+d: P.Draft, +place: String, +lt: U32, +degree_Y: U32, +shown: U32) -> P.Draft:
  +d1 = B.plan_scalars(d, "claimed sum", place, [1])
  B.plan_psc(d1, place, psc(threes(lt), degree_Y, shown))

# plan_token_sum (prover/hiding/token_plan.h)
def token_sum(+d: P.Draft, +place: String, +lt: U32, +shown: U32, +degree_in_y: U32, +more: U32) -> P.Draft:
  +d1 = B.plan_scalars(d, "token sum", place, [1])
  B.plan_psc(d1, place, B.PscSize{threes(U32.add(lt, more)), degree_in_y, shown, U32.is_gt(shown, 0)})

def mul(+a: U32, +b: U32) -> N.Big:
  N.Big.mul(big(a), big(b))

def if_d(c: Bool, +d: P.Draft, +then: P.Draft) -> P.Draft:
  match c:
    case True{}: then
    case False{}: d

# plan_layer_own, in parts so that each step reads as the C++.
def layer_first(first: Bool, +d: P.Draft, +w: String, +ls: U32, +lt: U32, +lPd: U32) -> P.Draft:
  match first:
    case True{}: B.plan_zero(B.plan_zero(d, w ++ ", the embedding's point", U32.add(ls, lt)), w ++ ", the embedding's feature point", U32.sub(lPd, ls))
    case False{}: d

def layer_join(+d: P.Draft, +w: String, +lNI: U32) -> P.Draft:
  Bool.pick(P.Draft, U32.is_zero(lNI), d, B.plan_join(d, w ++ ", norm instances", lNI))

def layer_terms(with: Bool, +d: P.Draft, +w: String, +lt: U32, +shown: U32) -> P.Draft:
  match with:
    case True{}: B.plan_bat_sigma(token_sumcheck(d, w ++ ", terms", lt, 1, shown), w ++ ", start of the inner products", [2])
    case False{}: d

def layer_routed(routed: Bool, +d: P.Draft, +w: String, +ll: U32, +lfe: U32, +lt: U32) -> P.Draft:
  match routed:
    case True{}:
      +d1 = Bool.pick(P.Draft, U32.is_gt(ll, 1), B.plan_join(d, w ++ ", layers with routed experts", U32.sub(ll, 1)), d)
      product_layer(d1, w ++ ", routed gated products", U32.add(U32.sub(ll, 1), U32.add(lfe, lt)))
    case False{}: d

def layer_value(first: Bool, +d: P.Draft, +w: String) -> P.Draft:
  match first:
    case True{}: B.plan_scalars(d, "the embedding's value", w, [1])
    case False{}: d

def plan_layer_own(+d: P.Draft, +w: String, +x: Layer) -> P.Draft:
  Layer{_, +lt, +ls, +lNI, +lPd, +ll, +lPf, +lfe, +lamS, +lkW, +NI, +NS, +NP, +NO, +with_terms, +shown, +never_sent, +weight_claims, +first, +routed, _, _} = x
  +d1 = layer_first(first, B.plan_zero(d, w ++ ", the norms' token point", lt), w, ls, lt, lPd)
  +d2 = B.plan_bat_sigma(B.plan_scalars(d1, "sums of limb products", w, mul(NS, NI)), w ++ ", limbs", big(NS))
  +d3 = product_layer(layer_join(d2, w, lNI), w ++ ", sums of squares", U32.add(lNI, U32.add(lPd, lt)))
  +d4 = B.plan_bat_sigma(B.plan_scalars(d3, "row products", w, mul(NP, NI)), w ++ ", row products", mul(NP, NI))
  +d5 = layer_terms(with_terms, token_sumcheck(d4, w ++ ", row products", lt, 2, U32.mul(NO, NI)), w, lt, shown)
  +d6 = B.plan_psc(d5, w ++ ", inner products", psc(threes(lamS), 2, U32.add(2, U32.add(never_sent, weight_claims))))
  +d7 = layer_routed(routed, product_layer(d6, w ++ ", gated products", U32.add(ll, U32.add(lPf, lt))), w, ll, lfe, lt)
  +d8 = layer_value(first, d7, w)
  +d9 = B.plan_bat_sigma(d8, w ++ ", weight claims", big(U32.add(weight_claims, Bool.pick(U32, first, 1, 0))))
  B.plan_psc(d9, w ++ ", weight claims", psc(threes(lkW), 1, 1))

# HPlan2::rounds (verifier/src/vf_layers_plan.inc)
def layer_at(zero: Bool, +d: P.Draft, +w: String, +x: Layer, +moment: U32) -> P.Draft:
  match zero:
    case True{}: plan_layer_own(forest_plan(d, w ++ ", look-up", layer_look(x)), w, x)
    case False{}:
      +d1 = tail_plan(U32.is_eq(moment, 1), d, w ++ ", smallness test", layer_tail(x))
      if_d(U32.is_eq(moment, 2), d1, B.plan_bat_sigma(d1, w ++ ", claims", big(layer_claims(x))))

def layer_rounds(+d: P.Draft, +w: String, +x: Layer, +moment: U32) -> P.Draft:
  layer_at(U32.is_zero(moment), d, w, x, moment)

# attention_sc3
def sc3(+nv: U32, +pairs: U32) -> B.PscSize:
  psc(B.threes(U32.to_nat(nv), 4), 2, U32.mul(2, pairs))

# attention_scd
def scd(+lt: U32, +lgk: U32, +pairs: U32, +Lam: U32) -> B.PscSize:
  +deg = List.append(&2, U32, threes(lt), List.append(&2, U32, B.threes(U32.to_nat(lgk), U32.add(lt, 3)), B.threes(U32.to_nat(lt), U32.add(lt, 2))))
  psc(deg, U32.add(lt, 1), U32.add(Lam, U32.mul(pairs, lt)))

def scores(xs: List<&2, Score>, +d: P.Draft, +w: String) -> P.Draft:
  match xs:
    case []: d
    case s <> rest:
      Score{+nv, +pieces} = s
      scores(rest, B.plan_psc(B.plan_scalars(d, "plane values and the scores' sum", w, [7]), w ++ ", scores", sc3(nv, pieces)), w)

# plan_attention_own
def plan_attention_own(+d: P.Draft, +w: String, +x: Attention) -> P.Draft:
  Attention{_, +lt, +lgk, +pairs, +Lam, +pm, +e, +value_m, +value_d, +attained, +bits, _, +score, _} = x
  +d1 = Bool.pick(P.Draft, U32.is_zero(pm), d, B.plan_scalars(d, "plane values", w, mul(3, pm)))
  +d2 = B.plan_scalars(scores(score, d1, w), "sums, index bits, remainders", w, big(U32.add(7, lt)))
  +d3 = B.plan_bat_sigma(B.plan_psc(d2, w ++ ", Z o", sc3(e, pairs)), w ++ ", numerator and denominator", [2])
  +d4 = B.plan_scalars(d3, "the value product's two sums", w, [2])
  +d5 = B.plan_psc(B.plan_psc(d4, w ++ ", value product, off the diagonal", sc3(value_m, pairs)), w ++ ", value product, diagonal", sc3(value_d, pairs))
  +d6 = B.plan_zero(d5, w ++ ", the maximum is attained; the index bits are bits", U32.add(U32.mul(2, lgk), U32.add(U32.mul(2, lt), 4)))
  +d7 = B.plan_bat_sigma(B.plan_scalars(d6, "the maxima at the point", w, big(pairs)), w ++ ", maxima", big(pairs))
  +d8 = B.plan_bat_sigma(B.plan_psc(d7, w ++ ", q k at the index", sc3(attained, pairs)), w ++ ", keys at the index", big(pairs))
  +d9 = B.plan_bat_sigma(B.plan_psc(d8, w ++ ", the key at the index", scd(lt, lgk, pairs, Lam)), w ++ ", index bits", big(pairs))
  B.plan_psc(d9, w ++ ", index bits", sc3(bits, pairs))

# AttentionSubProof::rounds (verifier/src/vf_attention_check.h)
def attention_at(zero: Bool, +d: P.Draft, +w: String, +x: Attention, +moment: U32) -> P.Draft:
  match zero:
    case True{}: plan_attention_own(forest_plan(d, w ++ ", look-up", attention_look(x)), w, x)
    case False{}:
      +d1 = tail_plan(U32.is_eq(moment, 1), d, w ++ ", smallness test", attention_tail(x))
      if_d(U32.is_eq(moment, 2), d1, B.plan_bat_sigma(d1, w ++ ", all rows", big(attention_rows(x))))

def attention_rounds(+d: P.Draft, +w: String, +x: Attention, +moment: U32) -> P.Draft:
  attention_at(U32.is_zero(moment), d, w, x, moment)

# plan_head_own
def plan_head_own(+d: P.Draft, +w: String, +x: Head) -> P.Draft:
  Head{_, +lt, +lPd, _, +sums, +products, +row_values, _, _} = x
  +d1 = B.plan_bat_sigma(B.plan_scalars(B.plan_zero(d, w ++ ", the norm's point", lt), "sums of limb products", w, big(sums)), w ++ ", limbs", big(sums))
  +d2 = B.plan_line(B.plan_psc(d1, w ++ ", sum of squares", psc(threes(U32.add(lPd, lt)), 2, 2)), w ++ ", sum of squares")
  +d3 = B.plan_bat_sigma(B.plan_scalars(d2, "row products", w, big(products)), w ++ ", row products", big(products))
  +d4 = token_sum(d3, w ++ ", row products", lt, row_values, 2, 0)
  token_sum(token_sum(d4, w ++ ", stream times reciprocal", lt, 2, 2, 0), w ++ ", activations times head", lt, 2, 2, lPd)

# plan_head_end
def plan_head_end(+d: P.Draft, +w: String, +x: Head) -> P.Draft:
  Head{_, _, _, +lkW, _, _, _, +rows, _} = x
  +d1 = B.plan_psc(B.plan_bat_sigma(d, w ++ ", merge", [1]), w ++ ", merge", psc(threes(lkW), 1, 1))
  B.plan_bat_sigma(d1, w ++ ", all rows", big(rows))

# HPlanH2::rounds (verifier/src/vf_output_head_plan.inc)
def head_at(zero: Bool, +d: P.Draft, +w: String, +x: Head, +moment: U32) -> P.Draft:
  match zero:
    case True{}: plan_head_own(forest_plan(d, w ++ ", look-up", head_look(x)), w, x)
    case False{}:
      +d1 = tail_plan(U32.is_eq(moment, 1), d, w ++ ", smallness test", head_tail(x))
      if_d(U32.is_eq(moment, 2), d1, plan_head_end(d1, w, x))

def head_rounds(+d: P.Draft, +w: String, +x: Head, +moment: U32) -> P.Draft:
  head_at(U32.is_zero(moment), d, w, x, moment)

# One segment's rounds after commit point `moment`: subH.plan(p, link, moment).
def seg_rounds(s: Seg, +d: P.Draft, +moment: U32) -> P.Draft:
  match s:
    case SegLayer{x}: layer_rounds(d, "G", x, moment)
    case SegAttention{x}: attention_rounds(d, "attention", x, moment)
    case SegHead{x}: head_rounds(d, "head", x, moment)
