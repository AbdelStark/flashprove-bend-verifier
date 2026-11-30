import Base
import ./plan_numbers.bend as N
import ./plan_codes.bend as C

# The plan of one protocol run (FORMAT 8.4): a port of the pinned blocks/numbers/plan.h and
# blocks/numbers/round_names.h, on plan_numbers.bend and plan_codes.bend. Each def names the C++
# it ports. `Plan` is `Draft` here and `Planned::Data` is `Planned` (constructor names are global,
# and src/plan.bend has a `Plan`). A Draft is a value: every member that writes a C++ `Plan`
# returns a new Draft. Its rounds and messages are kept newest first and put in order by `finish`.
# A u64 of the C++ is a Big, wrapped to 64 bits where the C++ wraps. Results agree with the C++
# (tests/plan_plans_random.bend against scripts/plan-plans-reference.cpp).
#
# Not ported: the doubles `PlanMessage::expected` and `PartSize::expected`, which only prints read
# (Bend has no floating point); `text_of` and `does_not_hold`'s print; the C++ access control.
# shortcut: a BLK_REQUIRE that would end the C++ process instead marks the Draft (`ended`), and
# `finish` gives it the cause CauseEnded, which the C++ has not; nothing should rely on a plan after it.

# --- round_names.h

def R_SEND_SEED() -> String: "SEND seed"
def R_SEND_ANSWER() -> String: "SEND answer"
def R_BAT() -> String: "BAT"
def R_BAT_SIGMA() -> String: "BAT-sigma"
def R_SPLIT() -> String: "SPLIT"
def R_PSC_EPSILON() -> String: "PSC epsilon"
def R_PSC_ROUND() -> String: "PSC round"
def R_PSC_Y() -> String: "PSC Y"
def R_PSC_VALUES() -> String: "PSC values"
def R_ZERO() -> String: "ZERO"
def R_LINE() -> String: "LINE"
def R_LKP_SHIFT() -> String: "LKP shift"
def R_JOIN() -> String: "JOIN"
def R_LKP_PLANES() -> String: R_JOIN()
def R_FOREST_POINT() -> String: R_JOIN()
def R_LKP() -> String: "LKP"
def R_RNG() -> String: "RNG"
def R_FOLD_EPSILON() -> String: "FOLD epsilon"
def R_FOLD_ROUND() -> String: "FOLD round"
def R_LOC() -> String: "LOC"
def R_CS() -> String: "CS"
def R_BASE_LAMBDA() -> String: "BASE lambda"
def R_BASE() -> String: "BASE"
def R_SEAL() -> String: "SEAL"
def R_LAST() -> String: "LAST"
def R_REPLY() -> String: "REPLY"
def R_RECORD() -> String: "RECORD"
def R_LIN_POINT() -> String: "LIN point"
def R_LIN_ZETA() -> String: "LIN zeta"
def R_LINK_POINT() -> String: "LINK point"
def R_LINK() -> String: "LINK"
def R_LINK_PHI() -> String: "LINK phi"

# --- plan.h

# kind_of_round's table.
type KindName is Data:
  KindName{name: String, kind: C.RoundKind}

def round_kinds() -> List<&2, KindName>:
  [KindName{R_SEND_SEED(), C.KindSeed{}}, KindName{R_SEND_ANSWER(), C.KindEmpty{}}, KindName{R_BAT(), C.KindAlgebraic{}},
   KindName{R_BAT_SIGMA(), C.KindAlgebraic{}}, KindName{R_SPLIT(), C.KindEmpty{}}, KindName{R_PSC_EPSILON(), C.KindEpsilon{}},
   KindName{R_PSC_ROUND(), C.KindAlgebraic{}}, KindName{R_PSC_Y(), C.KindAlgebraic{}}, KindName{R_PSC_VALUES(), C.KindEmpty{}},
   KindName{R_ZERO(), C.KindAlgebraic{}}, KindName{R_LINE(), C.KindAlgebraic{}}, KindName{R_LKP_SHIFT(), C.KindAlgebraic{}},
   KindName{R_JOIN(), C.KindAlgebraic{}}, KindName{R_LKP(), C.KindAlgebraic{}}, KindName{R_RNG(), C.KindBits{}},
   KindName{R_FOLD_EPSILON(), C.KindEpsilon{}}, KindName{R_FOLD_ROUND(), C.KindAlgebraic{}}, KindName{R_LOC(), C.KindPositions{}},
   KindName{R_CS(), C.KindPositions{}}, KindName{R_BASE_LAMBDA(), C.KindAlgebraic{}}, KindName{R_BASE(), C.KindPositions{}},
   KindName{R_SEAL(), C.KindSeal{}}, KindName{R_LAST(), C.KindEmpty{}}, KindName{R_REPLY(), C.KindEmpty{}},
   KindName{R_RECORD(), C.KindRecord{}}, KindName{R_LIN_POINT(), C.KindAlgebraic{}}, KindName{R_LIN_ZETA(), C.KindAlgebraic{}},
   KindName{R_LINK_POINT(), C.KindAlgebraic{}}, KindName{R_LINK(), C.KindPositions{}}, KindName{R_LINK_PHI(), C.KindAlgebraic{}}]

def kind_of_round.go(xs: List<&2, KindName>, +name: String) -> Maybe<&2, C.RoundKind>:
  match xs:
    case []:
      None{}
    case KindName{n, k} <> rest:
      Bool.pick(Maybe<&2, C.RoundKind>, String.eq(n, name), Some{k}, kind_of_round.go(rest, name))

# kind_of_round: the kind of a name of the format, or None for a name outside it.
def kind_of_round(+name: String) -> Maybe<&2, C.RoundKind>:
  kind_of_round.go(round_kinds(), name)

def same_kind(a: C.RoundKind, b: C.RoundKind) -> Bool:
  U32.is_eq(C.RoundKind.number(a), C.RoundKind.number(b))

# PricedCode
type PricedCode is Data:
  PricedCode{log_n: U32, ell: N.Big, r: N.Big}

# PricedGroup; a group without mask rows has a mask code of three 0s.
type PricedGroup is Data:
  PricedGroup{main: PricedCode, mask: PricedCode, k: U32, h: U32, slots: N.Big, said: Bool, rule: U32, m: N.Big}

# TableDistances
type TableDistances is Data:
  TableDistances{radius: N.Big, later_radius: N.Big, m_once: N.Big, m_later: N.Big}

# TableTest: LATER, ONE_TIME, LINK.
type TableTest is Data:
  TestLater{}
  TestOnce{}
  TestLink{}

# PricedTable
type PricedTable is Data:
  PricedTable{code: PricedCode, v: U32, answers: U32, distances: TableDistances, said: Bool, test: TableTest}

# Priced: NOTHING, SETTING_ALONE, THE_ROUND_ITSELF, AS_SAID, ON_THE_CALLERS_WORD.
type Priced is Data:
  PricedNothing{}
  PricedSetting{}
  PricedItself{}
  PricedAsSaid{}
  PricedCallers{}

def Priced.index(p: Priced) -> U32:
  match p:
    case PricedNothing{}: 0
    case PricedSetting{}: 1
    case PricedItself{}: 2
    case PricedAsSaid{}: 3
    case PricedCallers{}: 4

# PlanRound (`where` is `place`: a keyword); `PlanRound.none` is PlanRound().
type PlanRound is Data:
  PlanRound{name: String, place: String, kind: C.RoundKind, why: C.ErrorKind, scope: C.Scope, error: N.Real,
    rests: C.Source, work_bits: U32, count: N.Big, part: U32, message_bytes: N.Big, roots: U32, answers: U32,
    draw_E: N.Big, draw_nonzero: N.Big, draw_positions: N.Big, log_n: U32, draw_trits: N.Big, rows: N.Big,
    first_list: N.Big, group: PricedGroup, table: PricedTable, combinations: N.Big, sharing: N.Big, priced: Priced}

def PricedCode.none() -> PricedCode:
  PricedCode{0, [], []}

def PricedGroup.none() -> PricedGroup:
  PricedGroup{PricedCode.none(), PricedCode.none(), 0, 0, [1], False{}, 0, []}

def PricedTable.none() -> PricedTable:
  PricedTable{PricedCode.none(), 0, 0, TableDistances{[], [], [], []}, False{}, TestLater{}}

def PlanRound.none() -> PlanRound:
  PlanRound{"", "", C.KindEmpty{}, C.ErrZero{}, C.ScopeRequest{}, N.Real{[], 0}, C.CountJohnson{}, 0, [1], 0,
    [], 0, 0, [], [], [], 0, [], [], [], PricedGroup.none(), PricedTable.none(), [], [], PricedNothing{}}

# MessageKind
type MessageKind is Data:
  MsgScalars{}
  MsgAnswers{}
  MsgRoot{}
  MsgNonce{}
  MsgColumns{}
  MsgSalts{}
  MsgPaths{}
  MsgHead{}

def MessageKind.index(k: MessageKind) -> U32:
  match k:
    case MsgScalars{}: 0
    case MsgAnswers{}: 1
    case MsgRoot{}: 2
    case MsgNonce{}: 3
    case MsgColumns{}: 4
    case MsgSalts{}: 5
    case MsgPaths{}: 6
    case MsgHead{}: 7

# PlanMessage, without `expected`.
type PlanMessage is Data:
  PlanMessage{name: String, place: String, kind: MessageKind, bytes: N.Big, count: N.Big, part: U32, in_chain: Bool, hash_calls: N.Big}

# Cause; CauseEnded stands for a BLK_REQUIRE that ends the C++ process.
type Cause is Data:
  CauseNone{}
  CauseRefused{}
  CauseAbove{}
  CauseWord{}
  CauseTwo{}
  CauseEnded{}

# A verdict: the first cause and its words.
type Verdict is Data:
  Verdict{cause: Cause, why: String}

def Cause.index(c: Cause) -> U32:
  match c:
    case CauseNone{}: 0
    case CauseRefused{}: 1
    case CauseAbove{}: 2
    case CauseWord{}: 3
    case CauseTwo{}: 4
    case CauseEnded{}: 5

# Planned::Data: a finished plan and its verdict.
type Planned is Data:
  Planned{set: C.Setting, rounds: List<&2, PlanRound>, messages: List<&2, PlanMessage>, parts: List<&2, String>,
    cause: Cause, why_not: String}

# Plan: what the planners write. rounds and messages newest first; repeat innermost first.
type Draft is Data:
  Draft{set: C.Setting, compact: Bool, rounds: List<&2, PlanRound>, messages: List<&2, PlanMessage>,
    parts: List<&2, String>, opened: List<&2, N.Big>, refused: String, ended: String, repeat: List<&2, N.Big>,
    times: N.Big, part: U32, scope: C.Scope, open_bytes: N.Big, open_roots: U32, open_answers: U32}

# --- accessors
def PlanRound.name(r: PlanRound) -> String:
  PlanRound{x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_name(r: PlanRound, v: String) -> PlanRound:
  PlanRound{_, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{v, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.place(r: PlanRound) -> String:
  PlanRound{_, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_place(r: PlanRound, v: String) -> PlanRound:
  PlanRound{a0, _, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, v, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.kind(r: PlanRound) -> C.RoundKind:
  PlanRound{_, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_kind(r: PlanRound, v: C.RoundKind) -> PlanRound:
  PlanRound{a0, a1, _, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, v, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.why(r: PlanRound) -> C.ErrorKind:
  PlanRound{_, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_why(r: PlanRound, v: C.ErrorKind) -> PlanRound:
  PlanRound{a0, a1, a2, _, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, v, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.scope(r: PlanRound) -> C.Scope:
  PlanRound{_, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_scope(r: PlanRound, v: C.Scope) -> PlanRound:
  PlanRound{a0, a1, a2, a3, _, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, v, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.error(r: PlanRound) -> N.Real:
  PlanRound{_, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_error(r: PlanRound, v: N.Real) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, _, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, v, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.rests(r: PlanRound) -> C.Source:
  PlanRound{_, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_rests(r: PlanRound, v: C.Source) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, _, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, v, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.work_bits(r: PlanRound) -> U32:
  PlanRound{_, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_work_bits(r: PlanRound, v: U32) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, _, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, v, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.count(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_count(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, _, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, v, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.part(r: PlanRound) -> U32:
  PlanRound{_, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_part(r: PlanRound, v: U32) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, _, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, v, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.message_bytes(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_message_bytes(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, _, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, v, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.roots(r: PlanRound) -> U32:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_roots(r: PlanRound, v: U32) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, _, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, v, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.answers(r: PlanRound) -> U32:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_answers(r: PlanRound, v: U32) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, _, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, v, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.draw_E(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_draw_E(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, _, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, v, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.draw_nonzero(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_draw_nonzero(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, _, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, v, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.draw_positions(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_draw_positions(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, _, a16, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, v, a16, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.log_n(r: PlanRound) -> U32:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_log_n(r: PlanRound, v: U32) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, _, a17, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, v, a17, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.draw_trits(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _} = r
  x

def PlanRound.with_draw_trits(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, _, a18, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, v, a18, a19, a20, a21, a22, a23, a24}

def PlanRound.rows(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _, _} = r
  x

def PlanRound.with_rows(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, _, a19, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, v, a19, a20, a21, a22, a23, a24}

def PlanRound.first_list(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _, _} = r
  x

def PlanRound.with_first_list(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, _, a20, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, v, a20, a21, a22, a23, a24}

def PlanRound.group(r: PlanRound) -> PricedGroup:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _, _} = r
  x

def PlanRound.with_group(r: PlanRound, v: PricedGroup) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, _, a21, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, v, a21, a22, a23, a24}

def PlanRound.table(r: PlanRound) -> PricedTable:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _, _} = r
  x

def PlanRound.with_table(r: PlanRound, v: PricedTable) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, _, a22, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, v, a22, a23, a24}

def PlanRound.combinations(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _, _} = r
  x

def PlanRound.with_combinations(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, _, a23, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, v, a23, a24}

def PlanRound.sharing(r: PlanRound) -> N.Big:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _} = r
  x

def PlanRound.with_sharing(r: PlanRound, v: N.Big) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, _, a24} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, v, a24}

def PlanRound.priced(r: PlanRound) -> Priced:
  PlanRound{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x} = r
  x

def PlanRound.with_priced(r: PlanRound, v: Priced) -> PlanRound:
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, _} = r
  PlanRound{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, v}

def PlanMessage.name(r: PlanMessage) -> String:
  PlanMessage{x, _, _, _, _, _, _, _} = r
  x

def PlanMessage.with_name(r: PlanMessage, v: String) -> PlanMessage:
  PlanMessage{_, a1, a2, a3, a4, a5, a6, a7} = r
  PlanMessage{v, a1, a2, a3, a4, a5, a6, a7}

def PlanMessage.place(r: PlanMessage) -> String:
  PlanMessage{_, x, _, _, _, _, _, _} = r
  x

def PlanMessage.with_place(r: PlanMessage, v: String) -> PlanMessage:
  PlanMessage{a0, _, a2, a3, a4, a5, a6, a7} = r
  PlanMessage{a0, v, a2, a3, a4, a5, a6, a7}

def PlanMessage.kind(r: PlanMessage) -> MessageKind:
  PlanMessage{_, _, x, _, _, _, _, _} = r
  x

def PlanMessage.with_kind(r: PlanMessage, v: MessageKind) -> PlanMessage:
  PlanMessage{a0, a1, _, a3, a4, a5, a6, a7} = r
  PlanMessage{a0, a1, v, a3, a4, a5, a6, a7}

def PlanMessage.bytes(r: PlanMessage) -> N.Big:
  PlanMessage{_, _, _, x, _, _, _, _} = r
  x

def PlanMessage.with_bytes(r: PlanMessage, v: N.Big) -> PlanMessage:
  PlanMessage{a0, a1, a2, _, a4, a5, a6, a7} = r
  PlanMessage{a0, a1, a2, v, a4, a5, a6, a7}

def PlanMessage.count(r: PlanMessage) -> N.Big:
  PlanMessage{_, _, _, _, x, _, _, _} = r
  x

def PlanMessage.with_count(r: PlanMessage, v: N.Big) -> PlanMessage:
  PlanMessage{a0, a1, a2, a3, _, a5, a6, a7} = r
  PlanMessage{a0, a1, a2, a3, v, a5, a6, a7}

def PlanMessage.part(r: PlanMessage) -> U32:
  PlanMessage{_, _, _, _, _, x, _, _} = r
  x

def PlanMessage.with_part(r: PlanMessage, v: U32) -> PlanMessage:
  PlanMessage{a0, a1, a2, a3, a4, _, a6, a7} = r
  PlanMessage{a0, a1, a2, a3, a4, v, a6, a7}

def PlanMessage.in_chain(r: PlanMessage) -> Bool:
  PlanMessage{_, _, _, _, _, _, x, _} = r
  x

def PlanMessage.with_in_chain(r: PlanMessage, v: Bool) -> PlanMessage:
  PlanMessage{a0, a1, a2, a3, a4, a5, _, a7} = r
  PlanMessage{a0, a1, a2, a3, a4, a5, v, a7}

def PlanMessage.hash_calls(r: PlanMessage) -> N.Big:
  PlanMessage{_, _, _, _, _, _, _, x} = r
  x

def PlanMessage.with_hash_calls(r: PlanMessage, v: N.Big) -> PlanMessage:
  PlanMessage{a0, a1, a2, a3, a4, a5, a6, _} = r
  PlanMessage{a0, a1, a2, a3, a4, a5, a6, v}

def Draft.set(r: Draft) -> C.Setting:
  Draft{x, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def Draft.with_set(r: Draft, v: C.Setting) -> Draft:
  Draft{_, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14} = r
  Draft{v, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14}

def Draft.compact(r: Draft) -> Bool:
  Draft{_, x, _, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def Draft.with_compact(r: Draft, v: Bool) -> Draft:
  Draft{a0, _, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14} = r
  Draft{a0, v, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14}

def Draft.rounds(r: Draft) -> List<&2, PlanRound>:
  Draft{_, _, x, _, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def Draft.with_rounds(r: Draft, v: List<&2, PlanRound>) -> Draft:
  Draft{a0, a1, _, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14} = r
  Draft{a0, a1, v, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14}

def Draft.messages(r: Draft) -> List<&2, PlanMessage>:
  Draft{_, _, _, x, _, _, _, _, _, _, _, _, _, _, _} = r
  x

def Draft.with_messages(r: Draft, v: List<&2, PlanMessage>) -> Draft:
  Draft{a0, a1, a2, _, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14} = r
  Draft{a0, a1, a2, v, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14}

def Draft.parts(r: Draft) -> List<&2, String>:
  Draft{_, _, _, _, x, _, _, _, _, _, _, _, _, _, _} = r
  x

def Draft.with_parts(r: Draft, v: List<&2, String>) -> Draft:
  Draft{a0, a1, a2, a3, _, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14} = r
  Draft{a0, a1, a2, a3, v, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14}

def Draft.opened(r: Draft) -> List<&2, N.Big>:
  Draft{_, _, _, _, _, x, _, _, _, _, _, _, _, _, _} = r
  x

def Draft.with_opened(r: Draft, v: List<&2, N.Big>) -> Draft:
  Draft{a0, a1, a2, a3, a4, _, a6, a7, a8, a9, a10, a11, a12, a13, a14} = r
  Draft{a0, a1, a2, a3, a4, v, a6, a7, a8, a9, a10, a11, a12, a13, a14}

def Draft.refused(r: Draft) -> String:
  Draft{_, _, _, _, _, _, x, _, _, _, _, _, _, _, _} = r
  x

def Draft.with_refused(r: Draft, v: String) -> Draft:
  Draft{a0, a1, a2, a3, a4, a5, _, a7, a8, a9, a10, a11, a12, a13, a14} = r
  Draft{a0, a1, a2, a3, a4, a5, v, a7, a8, a9, a10, a11, a12, a13, a14}

def Draft.ended(r: Draft) -> String:
  Draft{_, _, _, _, _, _, _, x, _, _, _, _, _, _, _} = r
  x

def Draft.with_ended(r: Draft, v: String) -> Draft:
  Draft{a0, a1, a2, a3, a4, a5, a6, _, a8, a9, a10, a11, a12, a13, a14} = r
  Draft{a0, a1, a2, a3, a4, a5, a6, v, a8, a9, a10, a11, a12, a13, a14}

def Draft.repeat(r: Draft) -> List<&2, N.Big>:
  Draft{_, _, _, _, _, _, _, _, x, _, _, _, _, _, _} = r
  x

def Draft.with_repeat(r: Draft, v: List<&2, N.Big>) -> Draft:
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, _, a9, a10, a11, a12, a13, a14} = r
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, v, a9, a10, a11, a12, a13, a14}

def Draft.times(r: Draft) -> N.Big:
  Draft{_, _, _, _, _, _, _, _, _, x, _, _, _, _, _} = r
  x

def Draft.with_times(r: Draft, v: N.Big) -> Draft:
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, _, a10, a11, a12, a13, a14} = r
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, v, a10, a11, a12, a13, a14}

def Draft.part(r: Draft) -> U32:
  Draft{_, _, _, _, _, _, _, _, _, _, x, _, _, _, _} = r
  x

def Draft.with_part(r: Draft, v: U32) -> Draft:
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, _, a11, a12, a13, a14} = r
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, v, a11, a12, a13, a14}

def Draft.scope(r: Draft) -> C.Scope:
  Draft{_, _, _, _, _, _, _, _, _, _, _, x, _, _, _} = r
  x

def Draft.with_scope(r: Draft, v: C.Scope) -> Draft:
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, _, a12, a13, a14} = r
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, v, a12, a13, a14}

def Draft.open_bytes(r: Draft) -> N.Big:
  Draft{_, _, _, _, _, _, _, _, _, _, _, _, x, _, _} = r
  x

def Draft.with_open_bytes(r: Draft, v: N.Big) -> Draft:
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, _, a13, a14} = r
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, v, a13, a14}

def Draft.open_roots(r: Draft) -> U32:
  Draft{_, _, _, _, _, _, _, _, _, _, _, _, _, x, _} = r
  x

def Draft.with_open_roots(r: Draft, v: U32) -> Draft:
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, _, a14} = r
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, v, a14}

def Draft.open_answers(r: Draft) -> U32:
  Draft{_, _, _, _, _, _, _, _, _, _, _, _, _, _, x} = r
  x

def Draft.with_open_answers(r: Draft, v: U32) -> Draft:
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, _} = r
  Draft{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, v}

def Planned.set(r: Planned) -> C.Setting:
  Planned{x, _, _, _, _, _} = r
  x

def Planned.rounds(r: Planned) -> List<&2, PlanRound>:
  Planned{_, x, _, _, _, _} = r
  x

def Planned.messages(r: Planned) -> List<&2, PlanMessage>:
  Planned{_, _, x, _, _, _} = r
  x

def Planned.parts(r: Planned) -> List<&2, String>:
  Planned{_, _, _, x, _, _} = r
  x

def Planned.cause(r: Planned) -> Cause:
  Planned{_, _, _, _, x, _} = r
  x

def Planned.why_not(r: Planned) -> String:
  Planned{_, _, _, _, _, x} = r
  x

# --- helpers

def nz(x: N.Big) -> Bool:
  Bool.not(C.big_zero(x))

def big(+x: U32) -> N.Big:
  N.Big.of_u32(x)

def max64() -> N.Big:
  N.Big.sub(N.Big.two_to(64), [1])

def fst(p: N.Big & N.Big) -> N.Big:
  (q, _) = p
  q

def quot(+a: N.Big, +b: N.Big) -> N.Big:
  fst(N.Big.divmod(a, b))

def add64(+a: N.Big, +b: N.Big) -> N.Big:
  C.u64(N.Big.add(a, b))

def mul64(+a: N.Big, +b: N.Big) -> N.Big:
  C.u64(N.Big.mul(a, b))

# PricedCode::operator==
def PricedCode.eq(a: PricedCode, b: PricedCode) -> Bool:
  PricedCode{al, ae, ar} = a
  PricedCode{bl, be, br} = b
  U32.is_eq(al, bl) && C.big_eq(ae, be) && C.big_eq(ar, br)

# PricedGroup::operator==: all but said, rule and m.
def PricedGroup.eq(a: PricedGroup, b: PricedGroup) -> Bool:
  PricedGroup{am, ak, +a1, +a2, as, _, _, _} = a
  PricedGroup{bm, bk, +b1, +b2, bs, _, _, _} = b
  PricedCode.eq(am, bm) && PricedCode.eq(ak, bk) && U32.is_eq(a1, b1) && U32.is_eq(a2, b2) && C.big_eq(as, bs)

# TableDistances::operator==
def TableDistances.eq(a: TableDistances, b: TableDistances) -> Bool:
  TableDistances{a1, a2, a3, a4} = a
  TableDistances{b1, b2, b3, b4} = b
  C.big_eq(a1, b1) && C.big_eq(a2, b2) && C.big_eq(a3, b3) && C.big_eq(a4, b4)

def TableTest.index(t: TableTest) -> U32:
  match t:
    case TestLater{}: 0
    case TestOnce{}: 1
    case TestLink{}: 2

# PricedTable::operator==: all but said.
def PricedTable.eq(a: PricedTable, b: PricedTable) -> Bool:
  PricedTable{ac, +av, +aa, ad, _, at} = a
  PricedTable{bc, +bv, +ba, bd, _, bt} = b
  PricedCode.eq(ac, bc) && U32.is_eq(av, bv) && U32.is_eq(aa, ba) && TableDistances.eq(ad, bd) &&
    U32.is_eq(TableTest.index(at), TableTest.index(bt))

# PlanRound::says
def PricedGroup.said(g: PricedGroup) -> Bool:
  PricedGroup{_, _, _, _, _, x, _, _} = g
  x

def PricedTable.said(t: PricedTable) -> Bool:
  PricedTable{_, _, _, _, x, _} = t
  x

def PlanRound.says(+r: PlanRound) -> Bool:
  nz(PlanRound.rows(r)) || nz(PlanRound.first_list(r)) || PricedGroup.said(PlanRound.group(r)) || PricedTable.said(PlanRound.table(r)) || nz(PlanRound.combinations(r)) || nz(PlanRound.sharing(r))

# PlanRound::word_fault: "" for null.
def PlanRound.word_fault(+r: PlanRound) -> String:
  +p = Priced.index(PlanRound.priced(r))
  +zero = N.Real.zero(PlanRound.error(r))
  +says = PlanRound.says(r)
  Bool.pick(String, (nz(PlanRound.draw_positions(r)) || nz(PlanRound.draw_trits(r))) && zero && U32.is_ne(p, 4),
    "a round that draws positions or a matrix is priced at 0, which only a round marked ON_THE_CALLERS_WORD may be",
  Bool.pick(String, U32.is_eq(p, 0) && Bool.not(zero),
    "a round with an error is said to be priced from nothing",
  Bool.pick(String, (U32.is_eq(p, 1) || U32.is_eq(p, 2)) && says,
    "a round that is priced from the setting or from its own fields says something beside them",
  Bool.pick(String, U32.is_eq(p, 3) && Bool.not(says),
    "a round that is priced from what the plan says beside it says nothing", ""))))

def DRAW_TRIES() -> U32: 6
def NONZERO_TRIES() -> U32: 2

# most_words, the u64 sum wrapped as in the C++.
def most_words(+r: PlanRound, +degree: U32) -> N.Big:
  +draws = mul64(big(U32.mul(DRAW_TRIES(), degree)), add64(PlanRound.draw_E(r), mul64(big(U32.sub(NONZERO_TRIES(), 1)), PlanRound.draw_nonzero(r))))
  +trits = quot(add64(PlanRound.draw_trits(r), big(31)), big(32))
  +seal = Bool.pick(U32, U32.is_eq(C.RoundKind.number(PlanRound.kind(r)), 6), 4, 0)
  add64(add64(add64(draws, PlanRound.draw_positions(r)), trits), big(seal))

# --- Planned::Data

# Data::names_of_the_format
def Planned.names_of_the_format.go(rs: List<&2, PlanRound>) -> Bool:
  match rs:
    case []:
      True{}
    case +r <> rest:
      Maybe.is_some(&2, C.RoundKind, kind_of_round(PlanRound.name(r))) && Planned.names_of_the_format.go(rest)

def Planned.names_of_the_format(p: Planned) -> Bool:
  Planned.names_of_the_format.go(Planned.rounds(p))

def count_rounds(rs: List<&2, PlanRound>, +acc: N.Big) -> N.Big:
  match rs:
    case []:
      acc
    case +r <> rest:
      count_rounds(rest, add64(acc, PlanRound.count(r)))

# Data::rounds; Data::queries is the same.
def Planned.count(p: Planned) -> N.Big:
  count_rounds(Planned.rounds(p), [])

def size_of.go(ms: List<&2, PlanMessage>, +part: U32, +acc: N.Big) -> N.Big:
  match ms:
    case []:
      acc
    case +m <> rest:
      +here = U32.is_eq(PlanMessage.part(m), part)
      size_of.go(rest, part, Bool.pick(N.Big, here, add64(acc, mul64(PlanMessage.bytes(m), PlanMessage.count(m))), acc))

# Data::size_of: PartSize::bytes (the double `expected` is not ported).
def Planned.size_of(p: Planned, +part: U32) -> N.Big:
  size_of.go(Planned.messages(p), part, [])

def part_index.go(xs: List<&2, String>, +name: String, +i: U32) -> Maybe<&2, U32>:
  match xs:
    case []:
      None{}
    case x <> rest:
      Bool.pick(Maybe<&2, U32>, String.eq(x, name), Some{i}, part_index.go(rest, name, U32.add(i, 1)))

# Data::part_index: None for -1.
def Planned.part_index(p: Planned, +name: String) -> Maybe<&2, U32>:
  part_index.go(Planned.parts(p), name, 0)

def capped.if(zero: Bool, +p: N.Big, +b: U32) -> U32:
  match zero:
    case True{}: 0
    case False{}: Bool.pick(U32, C.big_eq(N.Big.two_to(U32.sub(b, 1)), p), U32.sub(b, 1), b)

def capped.bits(+p: N.Big) -> U32:
  +b = N.Big.bits(p)
  capped.if(U32.is_zero(b), p, b)

# Data::capped: the least bits with 2^bits >= p, then degree * ((2^bits - p) / 2^bits)^DRAW_TRIES.
def capped(s: C.Setting) -> N.Real:
  C.Setting{_, +p, +degree, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = s
  +t = N.Big.two_to(capped.bits(p))
  N.Bound.error(N.Bound.mul(C.exact(degree), N.Bound.pow(N.Bound.ratio(N.Big.sub(t, p), t), DRAW_TRIES())))

def whole_error.nz(zero: Bool, +s: C.Setting, +e: N.Real, +nonzero: N.Big) -> N.Real:
  match zero:
    case True{}:
      e
    case False{}:
      +one = N.Bound.error(N.Bound.div(C.exact(1), N.Bound.pow(N.Bound.of_big(C.Setting.card_E(s)), NONZERO_TRIES())))
      N.Real.add(e, N.Real.mul(one, N.Real{nonzero, 0}, True{}), True{})

def whole_error.nonzero(+s: C.Setting, +e: N.Real, +nonzero: N.Big) -> N.Real:
  whole_error.nz(C.big_zero(nonzero), s, e, nonzero)

def whole_error.if(none: Bool, +s: C.Setting, +r: PlanRound, +unit: N.Real) -> N.Real:
  match none:
    case True{}:
      PlanRound.error(r)
    case False{}:
      +draws = add64(PlanRound.draw_E(r), mul64(big(U32.sub(NONZERO_TRIES(), 1)), PlanRound.draw_nonzero(r)))
      +e = N.Real.add(PlanRound.error(r), N.Real.mul(unit, N.Real{draws, 0}, True{}), True{})
      whole_error.nonzero(s, e, PlanRound.draw_nonzero(r))

# Data::whole_error
def whole_error(+s: C.Setting, +r: PlanRound, +unit: N.Real) -> N.Real:
  whole_error.if(C.big_zero(PlanRound.draw_E(r)), s, r, unit)

def Setting.target(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, _, _, _, _, _, _, _, _, t, _, _, _, _} = s
  t

def Setting.nonce_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, _, _, n, _, _, _, _, _, _, _, _, _, _} = s
  n

def Setting.e_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, e, _, _, _, _, _, _, _, _, _, _, _, _, _} = s
  e

def Setting.digest_bytes(s: C.Setting) -> U32:
  C.Setting{_, _, _, _, _, _, d, _, _, _, _, _, _, _, _, _, _, _, _} = s
  d

# Data::holds(r, unit): whole_error <= 2^(work_bits - target), exactly.
def holds(+s: C.Setting, +r: PlanRound, +unit: N.Real) -> Bool:
  N.Real.le(whole_error(s, r, unit), N.Real{[1], U32.sub(PlanRound.work_bits(r), Setting.target(s))})

# Data::at
def at(+i: Nat, +r: PlanRound) -> String:
  +place = PlanRound.place(r)
  "round " ++ Nat.show(1n+i) ++ ", " ++ PlanRound.name(r) ++ Bool.pick(String, String.is_empty(place), "", ", " ++ place) ++ ": "

# The first of two causes.
def first_of(here: Maybe<&2, Verdict>, later: Maybe<&2, Verdict>) -> Maybe<&2, Verdict>:
  match here:
    case None{}: later
    case Some{v}: Some{v}

def judged.round(+s: C.Setting, +unit: N.Real, +i: Nat, +r: PlanRound) -> Maybe<&2, Verdict>:
  +fault = PlanRound.word_fault(r)
  Bool.pick(Maybe<&2, Verdict>, holds(s, r, unit),
    Bool.pick(Maybe<&2, Verdict>, String.is_empty(fault), None{}, Some{Verdict{CauseWord{}, at(i, r) ++ fault}}),
    Some{Verdict{CauseAbove{}, at(i, r) ++ "the error is above the target, work counted"}})

# Tail-recursive, keeping the first fault found: a full-size chain has tens of thousands of rounds.
def judged.rounds.go(rs: List<&2, PlanRound>, +s: C.Setting, +unit: N.Real, +i: Nat, +found: Maybe<&2, Verdict>) -> Maybe<&2, Verdict>:
  match rs:
    case []:
      found
    case +r <> rest:
      judged.rounds.go(rest, s, unit, 1n+i, first_of(found, judged.round(s, unit, i, r)))

def judged.rounds(+rs: List<&2, PlanRound>, +s: C.Setting, +unit: N.Real, +i: Nat) -> Maybe<&2, Verdict>:
  judged.rounds.go(rs, s, unit, i, None{})

def code_key(c: PricedCode) -> List<&2, N.Big>:
  PricedCode{l, e, r} = c
  [big(l), e, r]

def keys_eq(a: List<&2, N.Big>, b: List<&2, N.Big>) -> Bool:
  match a b:
    case Nil{} Nil{}:
      True{}
    case x <> xs y <> ys:
      C.big_eq(x, y) && keys_eq(xs, ys)
    case _ _:
      False{}

# A key of six numbers (the two codes) and the first (rule, m) stored for it, as std::map::emplace keeps it.
type Choice is Data:
  Choice{key: List<&2, N.Big>, rule: U32, m: N.Big}

def chosen.find(cs: List<&2, Choice>, +key: List<&2, N.Big>) -> Maybe<&2, Choice>:
  match cs:
    case []:
      None{}
    case +c <> rest:
      Choice{k, _, _} = c
      Bool.pick(Maybe<&2, Choice>, keys_eq(k, key), Some{c}, chosen.find(rest, key))

def group_key(+g: PricedGroup) -> List<&2, N.Big>:
  PricedGroup{main, mask, _, _, _, _, _, _} = g
  List.append(&2, N.Big, code_key(main), code_key(mask))

def group_choice(+g: PricedGroup) -> Choice:
  PricedGroup{_, _, _, _, _, _, rule, m} = g
  Choice{group_key(g), rule, m}

def same_choice(a: Choice, b: Choice) -> Bool:
  Choice{_, ar, am} = a
  Choice{_, br, bm} = b
  U32.is_eq(ar, br) && C.big_eq(am, bm)

# Whether an earlier round chose another (rule, m) on the same two codes.
def clashes(f: Maybe<&2, Choice>, +c: Choice) -> Bool:
  match f:
    case None{}: False{}
    case Some{x}: Bool.not(same_choice(x, c))

# Tail-recursive like judged.rounds: the first clash is kept.
def judged.distances.go(rs: List<&2, PlanRound>, +i: Nat, +cs: List<&2, Choice>, +out: Maybe<&2, Verdict>) -> Maybe<&2, Verdict>:
  match rs:
    case []:
      out
    case +r <> rest:
      +g = PlanRound.group(r)
      +said = PricedGroup.said(g)
      +c = group_choice(g)
      +found = chosen.find(cs, group_key(g))
      +fresh = said && Maybe.is_none(&2, Choice, found)
      +clash = said && clashes(found, c)
      +here = Bool.pick(Maybe<&2, Verdict>, clash,
        Some{Verdict{CauseTwo{}, at(i, r) ++ "priced at another distance than an earlier round on the same two codes"}}, None{})
      judged.distances.go(rest, 1n+i, Bool.pick(List<&2, Choice>, fresh, c <> cs, cs), first_of(out, here))

def judged.distances(+rs: List<&2, PlanRound>, +i: Nat, +cs: List<&2, Choice>) -> Maybe<&2, Verdict>:
  judged.distances.go(rs, i, cs, None{})

def judged.first(f: Maybe<&2, Verdict>, +rs: List<&2, PlanRound>) -> Verdict:
  match f:
    case Some{c}:
      c
    case None{}:
      Maybe.default(&2, Verdict, judged.distances(rs, 0n, []), Verdict{CauseNone{}, ""})

def judged.refused(fine: Bool, +s: C.Setting, +rs: List<&2, PlanRound>, +refused: String) -> Verdict:
  match fine:
    case False{}:
      Verdict{CauseRefused{}, refused}
    case True{}:
      judged.first(judged.rounds(rs, s, capped(s), 0n), rs)

def judged.ended(fine: Bool, +s: C.Setting, +rs: List<&2, PlanRound>, +refused: String, +ended: String) -> Verdict:
  match fine:
    case False{}:
      Verdict{CauseEnded{}, ended}
    case True{}:
      judged.refused(String.is_empty(refused), s, rs, refused)

# Data::judged; `ended` (a BLK_REQUIRE) comes first.
def judged(+s: C.Setting, +rs: List<&2, PlanRound>, +refused: String, +ended: String) -> Verdict:
  judged.ended(String.is_empty(ended), s, rs, refused, ended)

def Planned.of(+s: C.Setting, +rs: List<&2, PlanRound>, ms: List<&2, PlanMessage>, parts: List<&2, String>, v: Verdict) -> Planned:
  Verdict{c, w} = v
  Planned{s, rs, ms, parts, c, w}

def Planned.make(+s: C.Setting, +rs: List<&2, PlanRound>, ms: List<&2, PlanMessage>, parts: List<&2, String>, +refused: String, +ended: String) -> Planned:
  Planned.of(s, rs, ms, parts, judged(s, rs, refused, ended))

# Data::holds(), refused()
def Planned.holds(p: Planned) -> Bool:
  U32.is_eq(Cause.index(Planned.cause(p)), 0)

def Planned.refused(p: Planned) -> Bool:
  U32.is_eq(Cause.index(Planned.cause(p)), 1)

# Data::holds(r): one round at the plan's setting.
def Planned.holds_round(+p: Planned, +r: PlanRound) -> Bool:
  holds(Planned.set(p), r, capped(Planned.set(p)))

# Planned(): the fixed refused plan without rounds, under Setting().
def Planned.nothing() -> Planned:
  Planned.make(C.Setting.make("", [], False{}), [], [], [], "nothing was planned", "")

# --- Plan

# Plan(s, first_part)
def Draft.new(+s: C.Setting, +first_part: String) -> Draft:
  Draft{s, False{}, [], [], [first_part], [], "", "", [], [1], 0, C.ScopeRequest{}, [], 0, 0}

# A BLK_REQUIRE: the first failure is kept.
def Draft.require(+d: Draft, ok: Bool, +why: String) -> Draft:
  match ok:
    case True{}: d
    case False{}: Bool.pick(Draft, String.is_empty(Draft.ended(d)), Draft.with_ended(d, why), d)

# Plan::refuse
def Draft.refuse(+d: Draft, +why: String) -> Draft:
  Bool.pick(Draft, String.is_empty(Draft.refused(d)),
    Draft.with_refused(d, Bool.pick(String, String.is_empty(why), "refused, and the caller gave no reason", why)), d)

# Plan::refused, Plan::why
def Draft.is_refused(d: Draft) -> Bool:
  Bool.not(String.is_empty(Draft.refused(d)))

# Plan::finish
def Draft.finish(+d: Draft) -> Planned:
  +open = nz(Draft.open_bytes(d)) || U32.is_ne(Draft.open_roots(d), 0) || U32.is_ne(Draft.open_answers(d), 0)
  +r0 = Draft.refused(d)
  +r1 = Bool.pick(String, String.is_empty(r0) && open, "the plan ends in the middle of a prover's message: no round takes it in", r0)
  +r2 = Bool.pick(String, String.is_empty(r1) && Bool.not(List.is_empty(&2, N.Big, Draft.repeat(d))), "the plan ends inside a repeat", r1)
  Planned.make(Draft.set(d), List.reverse(&2, PlanRound, Draft.rounds(d)), List.reverse(&2, PlanMessage, Draft.messages(d)), Draft.parts(d), r2, Draft.ended(d))

def begin_part.go(xs: List<&2, String>, +name: String, +i: U32) -> U32:
  match xs:
    case []:
      i
    case x <> rest:
      Bool.pick(U32, String.eq(x, name), i, begin_part.go(rest, name, U32.add(i, 1)))

# Plan::begin_part
def Draft.begin_part(+d: Draft, +name: String) -> Draft:
  +parts = Draft.parts(d)
  +i = begin_part.go(parts, name, 0)
  +found = Nat.is_lt(U32.to_nat(i), List.length(&2, String, parts))
  Draft.with_part(Bool.pick(Draft, found, d, Draft.with_parts(d, List.append(&2, String, parts, [name]))), i)

# Plan::begin_scope
def Draft.begin_scope(+d: Draft, s: C.Scope) -> Draft:
  Draft.with_scope(d, s)

# Plan::push_repeat
def Draft.push_repeat(+d: Draft, +n: N.Big) -> Draft:
  +zero = C.big_zero(n)
  +d1 = Bool.pick(Draft, zero, Draft.refuse(d, "a repeat of 0 times"), d)
  +n1 = Bool.pick(N.Big, zero, [1], n)
  +over = C.big_lt(quot(max64(), n1), Draft.times(d1))
  +d2 = Bool.pick(Draft, over, Draft.refuse(d1, "repeats of 2^64 times or more"), d1)
  +n2 = Bool.pick(N.Big, over, [1], n1)
  Draft.with_times(Draft.with_repeat(d2, n2 <> Draft.repeat(d2)), N.Big.mul(Draft.times(d2), n2))

def Draft.pop_repeat.of(+d: Draft, xs: List<&2, N.Big>) -> Draft:
  match xs:
    case []:
      Draft.require(d, False{}, "Plan: pop_repeat without push_repeat")
    case n <> rest:
      Draft.with_times(Draft.with_repeat(d, rest), quot(Draft.times(d), n))

# Plan::pop_repeat
def Draft.pop_repeat(+d: Draft) -> Draft:
  Draft.pop_repeat.of(d, Draft.repeat(d))

def bool_eq(a: Bool, b: Bool) -> Bool:
  match a:
    case True{}: b
    case False{}: Bool.not(b)

def words_eq(a: List<&2, U32>, b: List<&2, U32>) -> Bool:
  match a b:
    case Nil{} Nil{}:
      True{}
    case x <> xs y <> ys:
      U32.is_eq(x, y) && words_eq(xs, ys)
    case _ _:
      False{}

# Plan::same_setting
def same_setting(a: C.Setting, b: C.Setting) -> Bool:
  C.Setting{an, ap, +a1, ac, +a2, +a3, +a4, +a5, +a6, +a7, +a8, +a9, +a10, +a11, +a12, ai, +a13, asv, aw} = a
  C.Setting{bn, bp, +b1, bc, +b2, +b3, +b4, +b5, +b6, +b7, +b8, +b9, +b10, +b11, +b12, bi, +b13, bsv, bw} = b
  String.eq(an, bn) && C.big_eq(ap, bp) && U32.is_eq(a1, b1) && bool_eq(ac, bc) && U32.is_eq(a2, b2) &&
    U32.is_eq(a3, b3) && U32.is_eq(a4, b4) && U32.is_eq(a5, b5) && U32.is_eq(a6, b6) && U32.is_eq(a7, b7) &&
    U32.is_eq(a8, b8) && U32.is_eq(a9, b9) && U32.is_eq(a10, b10) && U32.is_eq(a11, b11) && U32.is_eq(a12, b12) &&
    C.big_eq(ai, bi) && U32.is_eq(a13, b13) && bool_eq(asv, bsv) && words_eq(aw, bw)

def Draft.push_message(+d: Draft, m: PlanMessage) -> Draft:
  Draft.with_messages(d, m <> Draft.messages(d))

# Plan::chain_message
def Draft.chain_message(+d: Draft, +name: String, kind: MessageKind, +bytes: N.Big) -> Draft:
  Draft.with_open_bytes(Draft.push_message(d, PlanMessage{name, "", kind, bytes, Draft.times(d), Draft.part(d), True{}, []}), add64(Draft.open_bytes(d), bytes))

# Plan::send_scalars
def Draft.send_scalars(+d: Draft, +name: String, +n: N.Big) -> Draft:
  Bool.pick(Draft, C.big_zero(n), d, Draft.chain_message(d, name, MsgScalars{}, mul64(n, big(Setting.e_bytes(Draft.set(d))))))

def Draft.send_answers.if(zero: Bool, +d: Draft, +name: String, +n: N.Big) -> Draft:
  match zero:
    case True{}:
      d
    case False{}:
      +d1 = Draft.chain_message(d, name, MsgAnswers{}, mul64(n, big(Setting.e_bytes(Draft.set(d)))))
      Draft.with_open_answers(d1, U32.add(Draft.open_answers(d1), N.Big.head(n)))

# Plan::send_answers; open_answers_ += (unsigned)n.
def Draft.send_answers(+d: Draft, +name: String, +n: N.Big) -> Draft:
  Draft.send_answers.if(C.big_zero(n), d, name, n)

# Plan::send_root
def Draft.send_root(+d: Draft, +name: String) -> Draft:
  +d1 = Draft.chain_message(d, name, MsgRoot{}, big(Setting.digest_bytes(Draft.set(d))))
  Draft.with_open_roots(d1, U32.add(Draft.open_roots(d1), 1))

# Plan::file (without `expected`)
def Draft.file(+d: Draft, +name: String, kind: MessageKind, +bytes: N.Big, +hash_calls: N.Big) -> Draft:
  Bool.pick(Draft, C.big_zero(bytes), d,
    Draft.push_message(d, PlanMessage{name, "", kind, bytes, Draft.times(d), Draft.part(d), False{}, hash_calls}))

def Draft.last_message_at.of(+d: Draft, ms: List<&2, PlanMessage>, +place: String) -> Draft:
  match ms:
    case []: d
    case m <> rest: Draft.with_messages(d, PlanMessage.with_place(m, place) <> rest)

# Plan::last_message_at
def Draft.last_message_at(+d: Draft, +place: String) -> Draft:
  Draft.last_message_at.of(d, Draft.messages(d), place)

def Draft.require_kind.of(+d: Draft, k: Maybe<&2, C.RoundKind>, +r: PlanRound) -> Draft:
  match k:
    case None{}: d
    case Some{k}: Draft.require(d, same_kind(k, PlanRound.kind(r)), "Plan: a round of the format is planned with another kind than its name's")

# Plan::require_kind
def Draft.require_kind(+d: Draft, +r: PlanRound) -> Draft:
  Draft.require_kind.of(d, kind_of_round(PlanRound.name(r)), r)

def Draft.push_round(+d: Draft, r: PlanRound) -> Draft:
  Draft.with_rounds(d, r <> Draft.rounds(d))

def head_round(rs: List<&2, PlanRound>) -> PlanRound:
  match rs:
    case []: PlanRound.none()
    case r <> _: r

# The round a planner's close_none returned, to fill in; and its replacement.
def Draft.last_round(d: Draft) -> PlanRound:
  head_round(Draft.rounds(d))

def Draft.set_last_round.of(+d: Draft, rs: List<&2, PlanRound>, r: PlanRound) -> Draft:
  match rs:
    case []: d
    case _ <> rest: Draft.with_rounds(d, r <> rest)

def Draft.set_last_round(+d: Draft, r: PlanRound) -> Draft:
  Draft.set_last_round.of(d, Draft.rounds(d), r)

# Plan::close_none
def Draft.close_none(+d: Draft, +name: String, +place: String) -> Draft:
  +r0 = PlanRound.with_part(PlanRound.with_count(PlanRound.with_scope(PlanRound.with_place(PlanRound.with_name(PlanRound.none(), name), place), Draft.scope(d)), Draft.times(d)), Draft.part(d))
  +d1 = Bool.pick(Draft, U32.is_ne(Draft.open_roots(d), 0), Draft.refuse(d, "round " ++ name ++ ": a root stands in the query of the next verifier's message that is not empty"), d)
  +r1 = PlanRound.with_answers(PlanRound.with_message_bytes(r0, Draft.open_bytes(d1)), Draft.open_answers(d1))
  +d2 = Draft.with_open_answers(Draft.with_open_bytes(d1, []), 0)
  Draft.push_round(Draft.require_kind(d2, r1), r1)

# Plan::close: returns the plan and work_bits.
def Draft.close(+d: Draft, +name: String, +kind: C.RoundKind, +why: C.ErrorKind, +error: N.Bound, +priced: Priced, +r: PlanRound) -> Draft & U32:
  +d0 = Draft.require(d, Bool.not(same_kind(kind, C.KindEmpty{})), "Plan: close() is for a verifier's message that is not empty")
  +d1 = Bool.pick(Draft, N.Bound.bad(error), Draft.refuse(d0, "round " ++ name ++ ": a formula was asked outside its range"), d0)
  +s = Draft.set(d1)
  +work = C.Setting.work_of(s, why, Draft.scope(d1))
  +r1 = PlanRound.with_part(PlanRound.with_count(PlanRound.with_scope(PlanRound.with_why(PlanRound.with_kind(PlanRound.with_name(r, name), kind), why), Draft.scope(d1)), Draft.times(d1)), Draft.part(d1))
  +r2 = PlanRound.with_work_bits(PlanRound.with_priced(PlanRound.with_error(r1, N.Bound.error(error)), priced), work)
  +d2 = Draft.require(d1, Bool.not(same_kind(kind, C.KindSeal{})) || U32.is_zero(work), "Plan: a seal bears no proof of work")
  +nonce = Setting.nonce_bytes(s)
  +over = U32.is_ge(work, Setting.target(s)) || (U32.is_ne(work, 0) && Nat.is_gt(Nat.add(U32.to_nat(work), 6n), Nat.mul(8n, U32.to_nat(nonce))))
  +d3 = Bool.pick(Draft, over, Draft.refuse(d2, "round " ++ name ++ ": more work bits than the target or the nonce has room for"), d2)
  +r3 = PlanRound.with_answers(PlanRound.with_roots(PlanRound.with_message_bytes(r2, Draft.open_bytes(d3)), Draft.open_roots(d3)), Draft.open_answers(d3))
  +d4 = Draft.with_open_answers(Draft.with_open_roots(Draft.with_open_bytes(d3, []), 0), 0)
  +d5 = Bool.pick(Draft, U32.is_ne(work, 0), Draft.file(d4, "nonce", MsgNonce{}, big(nonce), []), d4)
  (Draft.push_round(Draft.require_kind(d5, r3), r3), work)

# Plan::enter
def Draft.enter(+d: Draft, +r: PlanRound) -> Draft:
  +r1 = PlanRound.with_part(r, Draft.part(d))
  Draft.push_round(Draft.require_kind(d, r1), r1)

# Tail-recursive with the answer so far: an appended full-size chain has tens of thousands of rounds.
def any_over.rounds(rs: List<&2, PlanRound>, +limit: N.Big, +acc: Bool) -> Bool:
  match rs:
    case []: acc
    case +r <> rest: any_over.rounds(rest, limit, acc || C.big_lt(limit, PlanRound.count(r)))

def any_over.messages(ms: List<&2, PlanMessage>, +limit: N.Big, +acc: Bool) -> Bool:
  match ms:
    case []: acc
    case m <> rest: any_over.messages(rest, limit, acc || C.big_lt(limit, PlanMessage.count(m)))

# The appended rounds and messages, newest first ahead of acc, under part and times.
def append.rounds(rs: List<&2, PlanRound>, +part: U32, +times: N.Big, acc: List<&2, PlanRound>) -> List<&2, PlanRound>:
  match rs:
    case []: acc
    case +r <> rest: append.rounds(rest, part, times, PlanRound.with_count(PlanRound.with_part(r, part), mul64(PlanRound.count(r), times)) <> acc)

def append.messages(ms: List<&2, PlanMessage>, +part: U32, +times: N.Big, acc: List<&2, PlanMessage>) -> List<&2, PlanMessage>:
  match ms:
    case []: acc
    case +m <> rest: append.messages(rest, part, times, PlanMessage.with_count(PlanMessage.with_part(m, part), mul64(PlanMessage.count(m), times)) <> acc)

# Plan::append
def Draft.append(+d: Draft, +o: Planned) -> Draft:
  +d0 = Draft.require(d, C.big_zero(Draft.open_bytes(d)), "Plan: append in the middle of a prover's message")
  +d1 = Bool.pick(Draft, U32.is_eq(Cause.index(Planned.cause(o)), 1), Draft.refuse(d0, Planned.why_not(o)), d0)
  +d2 = Bool.pick(Draft, same_setting(Draft.set(d1), Planned.set(o)), d1, Draft.refuse(d1, "rounds that were priced under another setting are appended"))
  +limit = quot(max64(), Draft.times(d2))
  +over = any_over.rounds(Planned.rounds(o), limit, False{}) || any_over.messages(Planned.messages(o), limit, False{})
  +d3 = Bool.pick(Draft, over, Draft.refuse(d2, "repeats of 2^64 times or more"), d2)
  +part = Draft.part(d3)
  +times = Draft.times(d3)
  Draft.with_messages(Draft.with_rounds(d3, append.rounds(Planned.rounds(o), part, times, Draft.rounds(d3))),
    append.messages(Planned.messages(o), part, times, Draft.messages(d3)))

# --- Cursor

type PlanCursor is Data:
  PlanCursor{rest: List<&2, PlanRound>}

# What a Cursor's constructor or next_round gives: a cursor (with the round), or why the process ends.
type CursorStep is Data:
  CursorOn{round: PlanRound, cursor: PlanCursor}
  CursorEnd{why: String}

# Cursor::skip drops the RECORD rounds that are next (their query is on a separate chain). Every
# step skips them first, so the cursor drops them all when it is made: the walk is the same.
def Cursor.skip(rs: List<&2, PlanRound>) -> List<&2, PlanRound>:
  match rs:
    case []: []
    case +r <> rest:
      +t = Cursor.skip(rest)
      Bool.pick(List<&2, PlanRound>, U32.is_eq(C.RoundKind.number(PlanRound.kind(r)), 7), t, r <> t)

# Cursor(p): the plan must hold and be over this build's field (setting_of_this_build: Goldilocks).
# The round of the CursorOn is PlanRound.none().
def same_field(a: C.Setting, b: C.Setting) -> Bool:
  C.Setting{_, fp, deg, circ, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = a
  C.Setting{_, bp, bdeg, bcirc, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = b
  bool_eq(circ, bcirc) && C.big_eq(fp, bp) && U32.is_eq(deg, bdeg)

def Cursor.make.if(ok: Bool, +p: Planned) -> CursorStep:
  match ok:
    case False{}:
      CursorEnd{"Cursor: the parameters are not admitted: " ++ Planned.why_not(p)}
    case True{}:
      Bool.pick(CursorStep, same_field(Planned.set(p), C.setting_goldilocks()), CursorOn{PlanRound.none(), PlanCursor{Cursor.skip(Planned.rounds(p))}},
        CursorEnd{"Cursor: the plan's errors were reckoned over another field than this build's"})

def Cursor.make(+p: Planned) -> CursorStep:
  Cursor.make.if(Planned.holds(p), p)

def Cursor.next.if(single: Bool, +r: PlanRound, rest: List<&2, PlanRound>, +name: String) -> CursorStep:
      match single:
        case False{}:
          CursorEnd{"Cursor: a plan with repeats cannot be run"}
        case True{}:
          Bool.pick(CursorStep, String.eq(PlanRound.name(r), name), CursorOn{r, PlanCursor{rest}}, CursorEnd{"Cursor: the round that is run is not the next planned one"})

def Cursor.next.of(rs: List<&2, PlanRound>, +name: String) -> CursorStep:
  match rs:
    case []:
      CursorEnd{"Cursor: a round is run after the last planned one"}
    case +r <> rest:
      Cursor.next.if(C.big_eq(PlanRound.count(r), [1]), r, rest, name)

# Cursor::next_round
def Cursor.next_round(c: PlanCursor, +name: String) -> CursorStep:
  PlanCursor{rs} = c
  Cursor.next.of(rs, name)

# Cursor::at_end
def Cursor.at_end(c: PlanCursor) -> Bool:
  PlanCursor{rs} = c
  List.is_empty(&2, PlanRound, rs)
