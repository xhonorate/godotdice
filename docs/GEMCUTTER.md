# The Gemcutter, and max HP that lasts the run

Built December 7, 2026, from the owner's review (marks in the artifact dbs `gemcutter1` and
`gemcutter2`; every card approved). Two
gaps it closes: a run often met neither of the two oddity cards that reworked a gem, and nothing
but a boon raised max HP.

## 1. The Gemcutter

A card room, like the smithy and the carver: chamber kind `gemcutter`, card `GEMCUTTER`
(`content/deep_cut.json`, `room: "gemcutter"`). It took the Cutter's Wheel's and the Annealing
Oven's work, and both cards left the oddity deck (13 drawn cards now).

| choice | plain work | better work (a Smith's Voucher, or a lucky room) |
|---|---|---|
| `recut` | Rerolls the Cut, never the rung it went in on. 4% it shatters. | Draws only from the rungs above the stone's own, and cannot shatter (`DeepForge.recut_better`). A stone already Perfect is turned away. |
| `fire` | Rerolls the Clarity and what is frozen inside. 4% it cracks. | Push the heat: one step further from Clear (Clear and Pristine toward Flawless, Etched toward Intricate), and cannot crack. |
| `appraise` | Reads one raw stone, free. | Reads up to three (`stone_ids`), one ceremony after another. |
| `pass` | Leave it. | |

- The better work is the smithy's mechanism: `DeepDescent.BENCH_ROOMS`, `bench_lucky`
  (`bench_upgrade_chance`, 0.05), `bench_upgrade`, `room_choices`. A voucher is spent on
  walking in, as at a smithy. See docs/DEEP_START.md §5.
- `recut_better` is the one place a Cut is raised on purpose. `DeepForge.reroll_cut` still says
  why nothing else may; the owner made this exception for work only a voucher or luck gives.
- A day of Midas keeps the room (it shuts the rooms that work dice).

### On the chart

- Each mine's `chambers` table has `"gemcutter": 3` (a smithy is 5 or 6). At most one a floor.
- A mine that has charted none for `DeepDescent.GEMCUTTER_GAP` floors (16; the top of a mine
  counts as 8 already gone) trades a fight or a vein on its next stretch for one, on the last
  floor of the stretch where it can. `state.gemcutters` remembers the last one charted.
- Measured over 1,000 runs (`build/gemcutter/chart_sim.gd`): 4.3 on the charts before the Rift,
  at least one in every mine in 99 runs of 100, and about 3.4 passed by a player who goes to one
  whenever the lantern shows it. In the Rift, about one every 14 floors.
- The weight and the guarantee are the owner's pick from round 2 (option C).

### In the room

- `view/battle/card_props.gd` builds the set: the wheel, the oven with its wood and cooling
  stand, and the loupe's bench. Each is a station (`parts`, `reach`): pointed at and clicked
  like a landing's fire and bench, it does what a press on its card does
  (`rooms.gd` `_stations`, `press_station`; picks named `work:<choice id>`).
- A station with nothing for the player is grey and says why when clicked.
- The phone hangs no signposts over the stations: its three cards are its keys. A tap on the
  wheel, the oven or the bench still counts.
- Colour `ffa64d` (Tangerine, the owner's pick from four), mark `gem_saw`
  (`DeepUi.CHAMBER_colorS`, `CHAMBER_GLYPHS`).

## 2. Max HP until the run ends

Every source raises `max_hp` and heals the same amount, as Hardy and Iron Constitution do.

| source | gain | where |
|---|---|---|
| An elite's spoils | 4, 6, 8, and 10 in the Rift, by the mine's place in the run (`elite_max_hp`) | The "More health" card stands where "More pyrite" stood (`_offer_spoils`, card kind `max_hp`). |
| The well: Warm water | 5, with every wound closed | The rung that was "A full heal". Drawn at full health too. |
| The well: Deep water | 10, with every wound closed | A new rung between "A good gem" and "Two hundred and fifty pyrite". |
| A Rest Stop's meal | 5 | "Cook a meal" (action `max_hp`), in the place of "Polish a gem". |

- The well room and a landing's well share the ladder (`DeepOddities.WELL_PRIZES`).
- The mark for all of them is `heart_plus`.
- The cloth's work (`polish`) is still in the rules, for a run saved with a polished stone. No
  card offers it.

## 3. Also changed

- The Dead Man's Kit's "Strip the brass" pays 25 pyrite and 2 a floor (it paid 6 and 1).
- The balance bot (`tools/balance/bot.gd`) takes the sure things: a read, a Poor gem back on the
  wheel, a voucher's sure recut, the meal at three quarters health or better, and More health
  when an elite's stone does not earn its socket.
