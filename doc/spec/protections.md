# Technical requirements: protection tiles

Status: agreed, 2026-12-10.
Component: the `prots` module of `retromud-gui`. See `doc/design.md`. The data comes from the `retromud-qol`
package, specified in `retromud-mudlet-qol/doc/prd/protections.md` (called "the qol spec" below).

## 1. Purpose

A player in a party of six can have more than ten protections on each person. A list of 60 lines cannot be
read in a fight. This module shows the protections as small tiles on each row of the party panel, so that
the player sees at a glance who is missing a protection, what is about to fail and who has a debuff.

## 2. Terms

- Protection: a buff or a debuff that the qol package tracks. It has an id (`stone_skin`), a label
  (`Stone Skin`) and a kind (`buff` or `debuff`).
- Record: what qol knows about one protection on one person: its state (`on`, `falling`, `overdue`,
  `off`) and, when known, the time it ends.
- Watch list: the protections the player chose with `prot watch` in qol, in their order (qol spec 55).
- Tile: one square on a party row that shows one protection for that person.
- Strip: the tiles of one party row.
- Grid: the expanded view, with one row per person and one column per protection.
- Contract: the version number of the qol interface, `rmqol.prots.contract`. This spec needs contract 1.

## 3. Scope

The first version includes:

1. Tiles on each row of the party panel.
2. The grid.
3. A setting that turns the tiles on and off.
4. Icons for the tracked protections, with a text fallback.

The first version does not include:

1. Tracking protections. qol does that. This module only shows what qol reports.
2. Casting a protection from a tile.
3. Sound or flashing alerts.

## 4. Requirements

### 4.1 Any combination of packages

PROT-001. The tiles are optional. The GUI, qol and the tiles setting can be in any combination, and each
combination must work without an error, a warning at start, or a leftover element:

| GUI | qol | Tiles setting | Result |
|---|---|---|---|
| installed | not installed | any | The party panel works as it does today. No tile, no space kept for tiles, no message about qol. |
| not installed | installed | - | qol works alone: `prot` commands and messages in the main window (qol spec). |
| installed | installed | off | The party panel works as it does today. qol works as it does alone. |
| installed | installed | on | Tiles on each party row. qol also works as it does alone. |

PROT-002. The tiles setting is on by default. When it is on and qol is not installed, the result is the same
as the first row of the table: the setting only has an effect when qol is there.

PROT-003. Install order must not matter. When qol is installed or started after the GUI, tiles appear
without a restart. When qol is uninstalled while the GUI runs, the tiles go and the party panel goes back to
its normal layout. qol raises `rmqol.onProtsReady` and `rmqol.onProtsGone` for this (qol spec 52, 53).

PROT-004. Turning the setting off removes every tile element and every handler this module registered, at
once and without a restart. Turning it on builds them again.

PROT-005. The GUI must not depend on qol. `retromud-qol` must not be listed in the GUI's dependencies, and no
GUI code outside this module may refer to `rmqol`.

PROT-006. qol must not depend on the GUI. Nothing in this spec may require a change to qol except the
additions in section 5.2, and qol must keep working when the GUI is not installed.

PROT-007. The module checks `rmqol.prots.contract == 1` before it reads anything. With another contract
number it shows no tiles and writes one line to the main window: "protection tiles need retromud-qol
contract 1".

### 4.2 Tiles

PROT-010. With tiles, the panel gets a header line on top, and each person gets one line about 22 px high
with, from left to right, the name, three thin HP, SP and EP bars (about 5 px high) and the strip of tiles.
The thin bars show no numbers; hovering a bar shows them. Six people fit in a 175 px panel at full size; a
bigger party, or a smaller panel, scales every line down so that everyone fits (all 8 people at most). With
the tiles off (or qol missing), the panel is as today: one line per person with full bars and numbers.

PROT-011. A tile shows the protection's icon (4.4) on a background whose colour gives the state:

| State | Background |
|---|---|
| on | the theme's `good` colour |
| falling | the theme's `warn` colour; the seconds left are drawn on the tile |
| overdue | the theme's `danger` colour, as an outline |
| debuff, any state but off | the theme's `debuff` colour |

Colours come from the GUI theme, so they follow theme changes. Every theme gets a new `debuff` colour (a
magenta or pink that does not look like `danger`), so that a debuff never looks like an overdue buff.

PROT-012. A strip shows at most 8 protection tiles, and only for protections that are on. A protection
that is not on has no tile, so there are no "missing" tiles. The player orders them with qol's watch list,
not with a GUI control: the watched protections that are on come first, in watch-list order. `prot watch
<name> <n>` moves a protection to number n and `prot unwatch <name>` removes it (qol spec 55). A watched
protection that is not on is skipped. The grid (PROT-020) still shows who lacks a protection.

PROT-013. After the watched ones, the strip shows the other protections that are on, debuffs first, then
the soonest to end first, up to 8 tiles in all. An empty watch list gives just this order.

PROT-014. After the 8 tiles, one count tile "+N" gives the number of other protections that are on, and
one count tile in the `debuff` colour gives the number of debuffs that are on and not shown (only when there
is one). The 8 and the count tiles always fit: the tile size
shrinks to fit the row, but is never narrower than 16 px; below that, the strip shows fewer tiles and the
rest go into the count. When the strip line itself is lower than 16 px (7 or 8 people on a small panel),
tiles are as tall as the line, down to 10 px, so that no tile covers the next person's row.

PROT-015. Hovering a tile shows its label, state and time left. Hovering "+N" lists the protections it holds.

PROT-016. A time that comes only from the duration, without a warning line seen, is an estimate: the
party member's warnings go to the caster. The hover text marks an estimate with "~".

PROT-017. The player's own row shows the records qol keeps under `self`. The row is found by the player's
name (section 5.2). Until qol knows the name, the player's row shows no tiles.

### 4.3 Grid

PROT-020. Clicking the party panel's header opens the grid, and clicking it again closes it. The grid has one
row per protection that someone in the party has now, or that is watched (watched first), with its full
label, and one column per person in the party. Labels are never cut, so similar protections ("Minor physical
resistance", "Minor poison resistance") stay apart. Each cell shows the time left, "on" when there is no
time, or "-".

PROT-021. The grid is a GUI window in the layout. It is not printed to the main window.

### 4.4 Icons

PROT-030. Icons are from game-icons.net (CC BY 3.0). The README credits each artist whose icons the
package uses.

PROT-031. Icons are white on a transparent background, as PNG files in the package, one per protection
id, named `<id>.png`, at 32 px. The tile colour gives the state (PROT-011), so one image per icon is enough.
They ship in `src/resources/prots/` (Muddler copies resources into the package) and are read from the
package's folder, `getMudletHomeDir() .. "/retromud-gui/prots/"`.

PROT-032. A protection with no icon file shows a two- or three-letter code made from its label, so that a
new protection in qol shows up before it has an icon.

PROT-033. The table from protection id to icon file is data in this module (one entry per id). The icon
choices are kept in `tools/icons/picks.json` outside the repository and copied in by a script.

### 4.5 Updates

PROT-040. The module redraws a strip when `rmqol.onProt` reports a change for that person, and every
second while a tile shows seconds. It does not poll qol in any other case.

PROT-041. The module reads the party from the GUI's own `pssa` parser, as the party panel does today. A
person that qol has records for but that is not in the panel gets no strip.

### 4.6 Settings and commands

PROT-050. The setting is `prots = { tiles = true }` in `retromud-gui-settings.lua`, checked like the other
settings.

PROT-051. The GUI's settings command can turn the tiles on and off. qol's `prot watch` sets the watch list
and its order; this module only reads it and has no control to change it.

### 4.7 Non-functional

PROT-060. A redraw of one strip takes under 2 ms. With six people and every tile shown, the module costs less
than 1% of a frame on a normal machine.

PROT-061. Uninstalling the GUI removes every tile element and handler (the GUI's uninstall rules).

## 5. Interfaces

### 5.1 What this module uses from qol (contract 1)

- `rmqol.prots.contract`, `rmqol.prots.get(who)`, `rmqol.prots.defs()`, `rmqol.prots.watch()` (qol spec 50,
  51, 55).
- Events: `rmqol.onProt`, `rmqol.onParty`, `rmqol.onProtsReady`, `rmqol.onProtsGone`, `rmqol.onProtWatch`.

### 5.2 Additions needed in qol

1. The player's name, for the player's row (PROT-017): `rmqol.prots.me()` returns the name set with
   `prot name`, or nil. This is an addition to contract 1, so it does not change the contract number.

## 6. Constraints

- The packages share no code (`doc/design.md`). This module reads qol's versioned, read-only interface
  (5.1) and listens for its events. It never writes to `rmqol` and never calls a qol function that changes
  state. `doc/design.md` allows this for versioned read-only interfaces.
- Mudlet runs Lua 5.1.

## 7. Verification

- Unit tests with a fake `rmqol`: strip order (PROT-012, 013), "+N" (014), colours by state (011), the
  contract check (007), the text fallback (032).
- The combination test, in a real Mudlet profile, for each row of PROT-001: install, play a line that
  changes a protection, uninstall, and check that no element, handler or message is left. Also both install
  orders (PROT-003) and turning the setting off and on (PROT-004).

## 8. Decisions

1. The GUI reads qol's versioned read-only functions (`get`, `defs`, `watch`, `me`), checked by contract
   number, instead of events only (2026-12-10).
2. The strip goes under the gauges, one strip line per person (PROT-010).
3. Debuffs that are on and not among the 8 tiles are counted in a red tile after them (PROT-014).
4. Debuff tiles use a new `debuff` theme colour (PROT-011).
5. While qol does not know the player's name (`me()` returns nil, or a contract-1 qol has no `me()`), no
   row can be told apart as the player's. So a row with no records shows no tiles, not "missing" tiles,
   on every row: this keeps PROT-017 and gives up PROT-012's "missing" tiles on those rows until the name
   is set. The grid still has a column for every person, with "-" cells (PROT-020) (2026-12-10).
6. A strip shows only protections that are on. Before, a watched protection that was not on got a dim
   "missing" tile, which used up slots, so a protection that was on but not watched (Solidity, in a party
   test) was folded into "+N". The watch list now only sets the order. Tiles no longer line up in columns
   across rows (2026-12-19).

## 9. Later

1. An option to show tiles on the player's own row only, for small screens.
