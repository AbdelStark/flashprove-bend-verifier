# The committed matrix's placement (FORMAT 11.5), derived from the parameter file's model lines:
# L, d, dh, H, G, f, fe, NE, V, D and w of the line `table`. scripts/weight-profile.py exports the
# same placement from the pinned planner into src/weight_catalog.bend; tests/weight_layout.bend
# checks that both agree for the two bundled models.
import Base
import ./weight_types.bend as G
import ./policy.bend as P
import ./header.bend as Header

# z of M = o 2^z, for M above 0. Stops when the next halving would leave an odd part.
def twos(fuel: Nat, go: Bool, +m: Nat, +z: Nat) -> Nat:
  match fuel go:
    case 0n _: z
    case 1n+k False{}: z
    case 1n+k True{}:
      +h = Nat.div(m, 2n)
      twos(k, Nat.is_eq(Nat.mod(h, 2n), 0n) && Nat.is_gt(h, 0n), h, 1n+z)

# clog2(M): the least c with 2^c at least M.
def clog2(fuel: Nat, go: Bool, +m: Nat, +c: Nat, +p: Nat) -> Nat:
  match fuel go:
    case 0n _: c
    case 1n+k False{}: c
    case 1n+k True{}: clog2(k, Nat.is_lt(Nat.double(p), m), m, 1n+c, Nat.double(p))

# An index group as the table of units lists it: name, class, whether class high, extent M.
type Spec is Data:
  Spec{name: String, cls: G.Class, high: Bool, size: Nat}

def low(name: String, size: Nat) -> Spec:
  Spec{name, G.E{}, False{}, size}

def high(name: String, size: Nat) -> Spec:
  Spec{name, G.E{}, True{}, size}

def whole(name: String, size: Nat) -> Spec:
  Spec{name, G.A{}, False{}, size}

# Class A: the whole index goes to the columns if clog2(M) bits are left, else to the rows.
def group_a(name: String, +m: Nat, +left: Nat, +cb: Nat) -> G.Group:
  +c = clog2(64n, Nat.is_lt(1n, m), m, 0n, 1n)
  +t = Bool.pick(Nat, Nat.is_le(c, left), c, 0n)
  G.Group{name, G.A{}, False{}, m, 0n, 0n, t, cb, Bool.pick(Nat, Nat.is_eq(t, 0n), m, 1n)}

# Classes low and high: the group takes t = min(z, left) bits and leaves M / 2^t to the rows.
def group_e(name: String, high: Bool, +m: Nat, +left: Nat, +cb: Nat) -> G.Group:
  +z = twos(64n, Nat.is_eq(Nat.mod(m, 2n), 0n) && Nat.is_gt(m, 0n), m, 0n)
  +t = Nat.min(z, left)
  G.Group{name, G.E{}, high, m, Nat.div(m, Nat.pow(2n, z)), z, t, cb, Nat.div(m, Nat.pow(2n, t))}

def group_cls(cls: G.Class, name: String, high: Bool, +m: Nat, +left: Nat, +cb: Nat) -> G.Group:
  match cls:
    case G.A{}: group_a(name, m, left, cb)
    case G.E{}: group_e(name, high, m, left, cb)

def group_of(s: Spec, +left: Nat, +cb: Nat) -> G.Group:
  match s:
    case Spec{name, cls, high, size}: group_cls(cls, name, high, size, left, cb)

def taken(g: G.Group) -> Nat:
  match g:
    case G.Group{_, _, _, _, _, _, t, _, _}: t

def lam(g: G.Group) -> Nat:
  match g:
    case G.Group{_, _, _, _, _, _, _, _, l}: l

# W has at most 2^22 rows (WS_ROWS_MOST_LOG2 in vf_weights_layout.h).
def most_rows() -> Nat:
  4194304n

type Placed is Data:
  Placed{groups: List<&2, G.Group>, columns: Nat, rows: Nat}

def prepend(g: G.Group, p: Placed) -> Placed:
  match p:
    case Placed{gs, c, r}: Placed{g <> gs, c, r}

# Give out the column bits in the groups' order; rows is the product of the groups' lambda.
def place(specs: List<&2, Spec>, +left: Nat, +cb: Nat, +rows: Nat) -> Placed:
  match specs:
    case []: Placed{[], cb, rows}
    case s <> rest:
      +g = group_of(s, left, cb)
      +t = taken(g)
      # shortcut: once above 2^22 rows the unit is refused (w-shape-mW), so clamp to 2^22 + 1.
      # Before clamping, rows <= 2^22 + 1 and lam(g) <= 2^24, so rows * lam(g) < 2^48.
      +next = Nat.min(Nat.mul(rows, lam(g)), Nat.add(most_rows(), 1n))
      prepend(g, place(rest, Nat.sub(left, t), Nat.add(cb, t), next))

def unit_of(+kind: Nat, +layer: Nat, +nd: Nat, +off: Nat, p: Placed) -> G.WeightUnit:
  match p:
    case Placed{gs, cols, rows}: G.WeightUnit{kind, layer, nd, cols, off, Nat.mul(nd, rows), gs}

def unit_rows(u: G.WeightUnit) -> Nat:
  match u:
    case G.WeightUnit{_, _, _, _, _, r, _}: r

# A unit before placement: its kind X, its number of digits and its index groups.
type UnitKind is Data:
  UnitKind{kind: Nat, digits: Nat, specs: List<&2, Spec>}

type Acc is Data:
  Acc{units: List<&2, G.WeightUnit>, offset: Nat}

def push(k: UnitKind, +layer: Nat, +lk: Nat, a: Acc) -> Acc:
  match k a:
    case UnitKind{kind, nd, specs} Acc{us, +off}:
      +u = unit_of(kind, layer, nd, off, place(specs, lk, 0n, 1n))
      Acc{u <> us, Nat.min(Nat.add(off, unit_rows(u)), Nat.add(most_rows(), 1n))}

def add_units(ks: List<&2, UnitKind>, +layer: Nat, +lk: Nat, a: Acc) -> Acc:
  match ks:
    case []: a
    case k <> rest: add_units(rest, layer, lk, push(k, layer, lk, a))

# Kinds 0, 1 and 2, in every layer.
def attention(+d: Nat, +dh: Nat, +h: Nat, +g: Nat) -> List<&2, UnitKind>:
  [UnitKind{0n, 2n, [whole("hd", 64n), whole("cd", dh), low("kk", d)]},
   UnitKind{1n, 2n, [low("kk", d), high("x", Nat.mul(g, dh))]},
   UnitKind{2n, 2n, [low("kk", Nat.mul(h, dh)), high("x", d)]}]

# Kinds 3, 4 and 9, in a layer without experts.
def dense(+d: Nat, +f: Nat) -> List<&2, UnitKind>:
  [UnitKind{3n, 2n, [low("kk", d), high("x", f)]},
   UnitKind{4n, 2n, [low("kk", d), high("x", f)]},
   UnitKind{9n, 2n, [low("kk", f), high("x", d)]}]

# Kinds 5 to 11, in a layer with experts.
def experts(+d: Nat, +fe: Nat, +ne: Nat) -> List<&2, UnitKind>:
  [UnitKind{5n, 2n, [low("kk", d), high("x", fe)]},
   UnitKind{6n, 2n, [low("kk", d), high("x", fe)]},
   UnitKind{7n, 2n, [low("kk", d), low("e", ne), high("x", fe)]},
   UnitKind{8n, 2n, [low("kk", d), low("e", ne), high("x", fe)]},
   UnitKind{9n, 2n, [low("kk", fe), high("x", d)]},
   UnitKind{10n, 2n, [low("kk", fe), low("e", ne), high("x", d)]},
   UnitKind{11n, 2n, [low("kk", d), high("x", ne)]}]

# Layer l has experts if NE is not 0 and l is odd (12.3).
def layers(n: Nat, +l: Nat, +d: Nat, +dh: Nat, +h: Nat, +g: Nat, +f: Nat, +fe: Nat, +ne: Nat, +lk: Nat, a: Acc) -> Acc:
  match n:
    case 0n: a
    case 1n+k:
      +moe = Nat.is_ne(ne, 0n) && Nat.is_eq(Nat.mod(l, 2n), 1n)
      +ks = List.append(&2, UnitKind, attention(d, dh, h, g), Bool.pick(List<&2, UnitKind>, moe, experts(d, fe, ne), dense(d, f)))
      layers(k, 1n+l, d, dh, h, g, f, fe, ne, lk, add_units(ks, l, lk, a))

def finish(+w: Nat, +dd: Nat, a: Acc) -> G.Layout:
  match a:
    case Acc{us, off}: G.Layout{w, Nat.mul(Nat.div(Nat.add(off, Nat.sub(dd, 1n)), dd), dd), List.reverse(&2, G.WeightUnit, us)}

# The placement of every unit, and m0: the units' rows rounded up to a multiple of D.
def layout(+nl: Nat, +d: Nat, +dh: Nat, +h: Nat, +g: Nat, +f: Nat, +fe: Nat, +ne: Nat, +v: Nat, +dd: Nat, +w: Nat) -> G.Layout:
  finish(w, dd, add_units([UnitKind{12n, 4n, [whole("v", v), high("x", d)]}, UnitKind{13n, 2n, [whole("x", v), low("kk", d)]}],
    nl, w, layers(nl, 0n, d, dh, h, g, f, fe, ne, w, Acc{[], 0n})))

# The refusals of FORMAT 11.5 ("What a verifier rejects"), in cp_verify's order: shape-V, then
# hid-vocab-cols, then WsLay::build (vf_weights_layout.h): w-shape-lk, shape-D, shape-words and
# w-shape-mW. "" when the numbers are admitted. cp_verify's other tests on these lines run
# elsewhere in its runStage and are not here.
def outside(+x: Nat) -> Bool:
  Nat.is_eq(x, 0n) || Nat.is_gt(x, 16777216n)

# Some unit, or the running sum of rows, above 2^22. Tail-recursive: L may be 4096 layers.
def too_many(us: List<&2, G.WeightUnit>, stop: Bool, +sum: Nat) -> Bool:
  match us stop:
    case _ True{}: True{}
    case [] False{}: False{}
    case u <> rest False{}:
      +r = unit_rows(u)
      +next = Nat.add(sum, r)
      too_many(rest, Nat.is_gt(r, most_rows()) || Nat.is_gt(next, most_rows()), next)

def rows_refused(x: G.Layout) -> Bool:
  match x:
    case G.Layout{_, m0, us}: too_many(us, False{}, 0n) || Nat.is_gt(m0, most_rows())

def pre_refusal(+nl: Nat, +d: Nat, +dh: Nat, +h: Nat, +g: Nat, +f: Nat, +fe: Nat, +ne: Nat, +v: Nat, +dd: Nat, +w: Nat) -> String:
  +moe = Nat.is_ne(ne, 0n) && Nat.is_gt(nl, 1n)
  +words = Nat.is_eq(nl, 0n) || Nat.is_gt(nl, 4096n) || outside(d) || outside(dh) || outside(g) || outside(h)
    || Nat.is_gt(g, Nat.div(16777216n, dh)) || Nat.is_gt(h, Nat.div(16777216n, dh))
    || outside(f) || (moe && (outside(fe) || outside(ne)))
  +vc = Nat.min(v, 16777216n)
  Bool.pick(String, Nat.is_lt(v, 2n) || Nat.is_gt(v, 16777216n), "shape-V",
  Bool.pick(String, Nat.is_gt(clog2(64n, Nat.is_lt(1n, vc), vc, 0n, 1n), w), "hid-vocab-cols",
  Bool.pick(String, Nat.is_eq(w, 0n) || Nat.is_gt(w, 20n), "w-shape-lk",
  Bool.pick(String, Nat.is_ne(dd, 2048n) && Nat.is_ne(dd, 32n), "shape-D",
  Bool.pick(String, words, "shape-words", "")))))

def refusal_with(+err: String, +nl: Nat, +d: Nat, +dh: Nat, +h: Nat, +g: Nat, +f: Nat, +fe: Nat, +ne: Nat, +v: Nat, +dd: Nat, +w: Nat) -> String:
  match err:
    case "": Bool.pick(String, rows_refused(layout(nl, d, dh, h, g, f, fe, ne, v, dd, w)), "w-shape-mW", "")
    case _: err

def refusal(+nl: Nat, +d: Nat, +dh: Nat, +h: Nat, +g: Nat, +f: Nat, +fe: Nat, +ne: Nat, +v: Nat, +dd: Nat, +w: Nat) -> String:
  refusal_with(pre_refusal(nl, d, dh, h, g, f, fe, ne, v, dd, w), nl, d, dh, h, g, f, fe, ne, v, dd, w)

def last_word(ws: List<&2, String>, acc: String) -> String:
  match ws:
    case []: acc
    case w <> rest: last_word(rest, w)

# w is the last number of the line `table b n i m e w`.
def table_w(lines: P.Lines) -> IO(U32):
  match lines:
    case []: IO.die(U32, 1, "NO: policy-line-form")
    case +line <> tail:
      action = Bool.pick(Unit -> IO(U32), String.starts_with(line, "table "),
        _ => P.number(last_word(String.split(line, ' '), "")), _ => table_w(tail))
      action(Unit{})

def admit(+r: String) -> IO(Unit):
  Header.require(String.eq(r, ""), "NO: " ++ r)

def nat(lines: P.Lines, name: String) -> IO(Nat):
  do IO<Nat>:
    x : U32 <- P.field(lines, name)
    return U32.to_nat(x)

def checked(+nl: Nat, +d: Nat, +dh: Nat, +h: Nat, +g: Nat, +f: Nat, +fe: Nat, +ne: Nat, +v: Nat, +dd: Nat, +w: Nat) -> IO(G.Layout):
  do IO<G.Layout>:
    ok : Unit <- admit(pre_refusal(nl, d, dh, h, g, f, fe, ne, v, dd, w))
    +built : G.Layout = layout(nl, d, dh, h, g, f, fe, ne, v, dd, w)
    rows_ok : Unit <- admit(Bool.pick(String, rows_refused(built), "w-shape-mW", ""))
    return built

def table_nat(lines: P.Lines) -> IO(Nat):
  do IO<Nat>:
    x : U32 <- table_w(lines)
    return U32.to_nat(x)

# The placement for a parameter file's lines, or the refusal of its model lines.
def from_policy(+lines: P.Lines) -> IO(G.Layout):
  do IO<G.Layout>:
    nl : Nat <- nat(lines, "L")
    d : Nat <- nat(lines, "d")
    dh : Nat <- nat(lines, "dh")
    h : Nat <- nat(lines, "H")
    g : Nat <- nat(lines, "G")
    f : Nat <- nat(lines, "f")
    fe : Nat <- nat(lines, "fe")
    ne : Nat <- nat(lines, "NE")
    v : Nat <- nat(lines, "V")
    dd : Nat <- nat(lines, "D")
    w : Nat <- table_nat(lines)
    checked(nl, d, dh, h, g, f, fe, ne, v, dd, w)

# The two bundled models: the model lines of target_small_f2/policy.txt and of record.f2.txt.
def small() -> G.Layout:
  layout(8n, 512n, 128n, 4n, 2n, 1024n, 512n, 4n, 512n, 2048n, 11n)

def full() -> G.Layout:
  layout(48n, 5120n, 128n, 40n, 8n, 16384n, 8192n, 128n, 202048n, 2048n, 18n)
