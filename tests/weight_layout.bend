import Base
import ../src/weight_types.bend as G
import ../src/weight_catalog.bend as Catalog
import ../src/weight_layout.bend as WL

# The placement derived from the parameter files' model lines (FORMAT 11.5) equals the catalog that
# scripts/weight-profile.py exports from the pinned planner, unit by unit and group by group, for
# both bundled models. Each line: model, units, m0, derived from numbers = catalog, derived from
# the policy lines = catalog. FORMAT 11.5's worked numbers: 66 units and m0 59,392 (small), 386 and
# 3,076,096 (full-size).

def cls(c: G.Class) -> String:
  match c:
    case G.A{}: "A"
    case G.E{}: "E"

def flag(b: Bool) -> String:
  match b:
    case True{}: "1"
    case False{}: "0"

def nats(xs: List<&2, Nat>) -> String:
  match xs:
    case []: ""
    case x <> rest: Nat.show(x) ++ "," ++ nats(rest)

def group(g: G.Group) -> String:
  match g:
    case G.Group{name, c, h, m, o, z, t, cb, l}: name ++ ":" ++ cls(c) ++ flag(h) ++ ":" ++ nats([m, o, z, t, cb, l])

def groups(gs: List<&2, G.Group>) -> String:
  match gs:
    case []: ""
    case g <> rest: group(g) ++ ";" ++ groups(rest)

def unit(u: G.WeightUnit) -> String:
  match u:
    case G.WeightUnit{k, l, nd, c, off, r, gs}: nats([k, l, nd, c, off, r]) ++ groups(gs) ++ "|"

def units(us: List<&2, G.WeightUnit>) -> String:
  match us:
    case []: ""
    case u <> rest: unit(u) ++ units(rest)

def render(x: G.Layout) -> String:
  match x:
    case G.Layout{w, rows, us}: nats([w, rows]) ++ units(us)

def count(x: G.Layout) -> String:
  match x:
    case G.Layout{_, rows, us}: Nat.show(List.length(&2, G.WeightUnit, us)) ++ " " ++ Nat.show(rows)

def bit(b: Bool) -> String:
  flag(b)

def small_lines() -> List<&2, String>:
  ["table 8 23 524288 65535 0 11", "prof 20", "lt 6", "L 8", "ll 2", "d 512", "H 4", "G 2", "dh 128",
   "f 1024", "fe 512", "NE 4", "V 512", "la 8", "nmin 0", "D 2048"]

def full_lines() -> List<&2, String>:
  ["table 11 32 402653184 44040191 0 18", "prof 20", "lt 10", "L 48", "ll 6", "d 5120", "H 40", "G 8",
   "dh 128", "f 16384", "fe 8192", "NE 128", "V 202048", "la 8", "nmin 0", "D 2048"]

def line(name: String, +derived: G.Layout, +read: G.Layout, +catalog: G.Layout) -> String:
  +want = render(catalog)
  name ++ " " ++ count(derived) ++ " " ++ bit(String.eq(render(derived), want)) ++ " " ++ bit(String.eq(render(read), want))

# FORMAT 11.5's refusals, one changed small-model number each, which no other of these tests
# refuses; the names are cp_verify's (cp_verify.cpp's runStage and vf_weights_layout.h).
def refusals() -> String:
  WL.refusal(8n, 512n, 128n, 4n, 2n, 1024n, 512n, 4n, 1n, 2048n, 11n) ++ " " ++
  WL.refusal(8n, 512n, 128n, 4n, 2n, 1024n, 512n, 4n, 4096n, 2048n, 11n) ++ " " ++
  WL.refusal(8n, 512n, 128n, 4n, 2n, 1024n, 512n, 4n, 512n, 2048n, 21n) ++ " " ++
  WL.refusal(8n, 512n, 128n, 4n, 2n, 1024n, 512n, 4n, 512n, 1024n, 11n) ++ " " ++
  WL.refusal(8n, 0n, 128n, 4n, 2n, 1024n, 512n, 4n, 512n, 2048n, 11n) ++ " " ++
  WL.refusal(8n, 512n, 8388608n, 4n, 33554433n, 1024n, 512n, 4n, 512n, 2048n, 11n) ++ " " ++
  WL.refusal(1000000n, 512n, 128n, 4n, 2n, 1024n, 512n, 4n, 512n, 2048n, 11n) ++ " " ++
  WL.refusal(8n, 512n, 128n, 4n, 2n, 4194304n, 512n, 4n, 512n, 2048n, 11n) ++ " " ++
  WL.refusal(1n, 4194303n, 1n, 1n, 1n, 16777215n, 16777215n, 16777215n, 2n, 2048n, 1n) ++ " " ++
  WL.refusal(1n, 512n, 128n, 4n, 2n, 1024n, 512n, 4n, Nat.add(Nat.pow(2n, 47n), 1n), 2048n, 11n) ++ " [" ++
  WL.refusal(8n, 512n, 128n, 4n, 2n, 1024n, 512n, 4n, 512n, 2048n, 11n) ++ "] [" ++
  WL.refusal(48n, 5120n, 128n, 40n, 8n, 16384n, 8192n, 128n, 202048n, 2048n, 18n) ++ "]"

def main() -> IO(Unit):
  do IO<Unit>:
    small : G.Layout <- WL.from_policy(small_lines())
    full : G.Layout <- WL.from_policy(full_lines())
    IO.print(line("small", WL.layout(8n, 512n, 128n, 4n, 2n, 1024n, 512n, 4n, 512n, 2048n, 11n), small, Catalog.small()))
    IO.print(refusals())
    IO.print(line("full", WL.layout(48n, 5120n, 128n, 40n, 8n, 16384n, 8192n, 128n, 202048n, 2048n, 18n), full, Catalog.full()))

#|small 66 59392 1 1
#|shape-V hid-vocab-cols w-shape-lk shape-D shape-words shape-words shape-words w-shape-mW w-shape-mW shape-V [] []
#|full 386 3076096 1 1
