# Splitting the two giant scripts

Card T4 of the December pass review, option A, approved December 6, 2026: "Plan a pass to split the two giant scripts
along their seams (rooms, sheets, summary, dock) so each part compiles when first needed. A few days of careful
work; nothing a player sees changes." Begun December 7, 2026 (lane D). This file holds what was measured, the
seams, the steps (done and to do) and how each is made and checked. Every number and tool is in
`build/dec5/build/D/` (`NOTES.md` has each measurement as it was taken).

## 1. What the cost is (measured December 7, 2026, before any step)

Desk, Godot 4.7.2 editor binary, the owner's editor open. "Peak" is the static memory's peak while a load runs,
polled every 2 ms; static memory is what a phone runs out of.

- **The start to the workshop is not the giants.** From engine up to the workshop's first frame is about 6.2 s, all
  of it `view/app.gd` compiling its 90 scripts (83,800 lines), and neither giant is among them. The run screen
  (`view/run/descent_screen.gd` and the 58 scripts it adds, 66,300 lines, both giants among them) loads on a
  worker after the workshop is up (`view/app.gd` `_start_run_load`) and takes another 6.5 s.
- The start on the desk (`build/dec5/build/D/boot.gd`, three runs): engine up 2.8-3.0 s, the workshop's first frame
  9.2 s, the run screen made 15.7-15.8 s, static memory peak 683-687 MB (about 270 MB once settled).
- The run screen's load after the workshop's scripts: 5.7-6.0 s and **+486 MB** at its peak (+38 MB kept).
- **Every compile parses the source of every script it names again**, even ones compiled long before. A ten-line
  script that only preloads `battle_screen.gd` costs 95-117 ms and +35 MB; one that names the 40 scripts
  `descent_screen.gd` names (65,000 lines) costs 0.7 s and +190 MB. Per dependency: BattleScreen 35 MB,
  DeepBattle 22, DeepDescent 15, DeepUi 13, MineStage 10, GemIcons 9, Inspector 8, the rest 1-6 each.
- So `descent_screen.gd` compiled alone (its dependencies already compiled) is 2.4 s and +330 MB: about 190 MB its
  dependencies parsed again, about 140 MB its own 14,000 lines. `battle_screen.gd` alone: 1.7 s and +259 MB.
- **A line moved out of a giant saves about 8-10 KB of peak and 0.2 ms.** A copy of `descent_screen.gd` with
  1,422 lines more compiled 0.29 s slower and +16 MB higher; with 2,000 more, 0.14 s and +19 MB. The two steps
  bore it out: 1,222 lines out, -0.28 s and -10 MB; 2,615 more, -0.48 s and -19 MB.
- **Nesting.** `descent_screen.gd` preloads `battle_screen.gd`, so the fight's screen compiles inside the run
  screen's compile, both trees and both sets of parsed dependencies alive at once. Loading `battle_screen.gd` and
  then `descent_screen.gd`, one after the other on the worker, peaks at 453 and 475 MB against 594 MB for the one
  load: **-119 MB**, for 0.85 s more on the worker. The largest single saving found, and it is not a split.
- A part moved out pays its own compile and its dependencies parsed again the first time it loads: the run's end
  0.45 s and +78 MB, the rooms 0.57 s and +111 MB. That is why a part is asked for on a worker a moment before it
  is needed (section 3), never compiled in the frame it is wanted.

What it means for the plan: splitting saves about 8 MB and 0.2 s of the run screen's load per 1,000 lines moved,
and only where the part is not needed in every run's first minute. The fight's screen is needed in every
fight, so splitting it would move its compile to the first fight's entry; its saving is un-nesting (step U).

## 2. The seams

Line counts of December 7, 2026. "Only theirs" is what nothing else in the screen uses (`cluster.py`), so it can
move without anything else waking the part.

### view/run/descent_screen.gd (14,135 lines before, 10,286 after steps 1 and 2)
| seam | entry points | first needed | only theirs | step |
|---|---|---|---|---|
| the end of the run and its tabs, the party chart | `_page_over`, `_over_root`, `_show_over_tab` | once a run, after its closing shot | 1,222 | 1, done |
| the rooms: oddity and card rooms (smithy, carver, shrine, well, rest stop), landing, stall, altar, hoard | `_show_oddity`, `_page_oddity_result`, `_page_well`, `_show_landing`, `_show_stall`, `_show_altar`, `_show_hoard` | the first such room of a run | 2,615 | 2, done |
| the grubstake and its stake pages (the deep cards' pages with it) | `_page_grubstake`, `_page_stake_result` | the start of every run | 1,468 | 3, to do |
| spoils | `_page_spoils` | after every fight | 34 (the rest is shared) | not worth it |
| the vein, the crossroads, the strip, waiting on the party, holding a moment, the bag | every run's first minute | - | - | stay |

The run's bookkeeping stays on the screen though it sits in the end's sections: the app calls `note_progress`,
`records_before` and `progress_parts` the moment a run ends (`app._on_run_ended`, before the closing shot), and the
haul table calls `points_of` at home. In the part they would compile in that frame.

Shared helpers stay on the screen even inside a seam's section: `_slate`, `_pan`, `_pan_head`, `_page_head`,
`_bottom_page`, `_offer_card`, `_card_head`, `_way_out`, `_note`, `_main`, `_enter` and their like.

### view/battle/battle_screen.gd (11,560 lines; not split)
Its sections (the dock's look, the chamber, the HUD, the speed key, the party's pages and tabs, the Void's marks, the
riders' popout, space, the throw, input, events, passives, the Gambler's purse, the Creature Tells, the rail spent
and Infinite) are almost all used in every fight's first turn. What a fight can go without is small: the riders'
popout's own code (114 lines), `InfinityMark` (55). Split, it would only move its compile from behind the workshop
to the first fight's entry, where a player would see it. Its saving is step U.

### Code no longer reached
- Deleted in step 1: `_ink_row` (descent_screen; no caller anywhere, none at HEAD either).
- Found by name and not yet deleted (`dead.py`): descent_screen `_centre_page`, `SHAFT_MEDAL`, `Sliver`, `_offer_pick`,
  `PARTY_TONES` (now in run_end.gd); battle_screen `VOID_GHOST`, `FIGURE_PX`, `FIGURE_ALONE_PX`, `MOVE_WORDS`,
  `TILE_RAINBOW`, `_status_glyph`, `_status_color`, `_size_figure` (about 60 lines in all).
- **The deep start's cards are not dead.** Deep starts went in the run-shape rework (RUN_SHAPE.md R10), but their Bag
  of Gems, Bag of Dice and One Material cards are still dealt at the Quarry as kit and reward cards (`sim/boons.gd`
  `quarry_pool`, `_deep_fill`), so their pages stay with the grubstake's seam. What is unreachable is
  `DeepBoons.deep_offer` (a deep start's own hand, k > 0, in `sim/`) and the grubstake's `deep_k > 0` branches.

## 3. How a part is made

- A part is a script of its own under `view/run/parts/`, `extends RefCounted`, holding the screen as an untyped
  `_screen`. Untyped, because a typed reference, a preload or a class_name would compile the screen again with the
  part (+45 MB). Named `_screen`, because the screens name hundreds of locals and lambda parameters `s`, and any one
  of them would hide a host called `s`. The screen makes it once, in its accessor (`_run_end()`, `_rooms()`),
  with `_load_part(PATH)`: never `preload`, a `const` or a type, any of which would compile it with the screen.
- The code moves **verbatim**; only how it reaches the screen changes. Every name the part's own `--check-only`
  reports as undeclared is a screen member (the part has none of its own) and gets `_screen.` in front; `self` in a
  moved function becomes `_screen`; `var x := _screen.f()` gets `f`'s declared type; a declared type that is one of
  the screen's inner classes widens to its base. An `as`/`is` test against one of the screen's classes is done by
  hand with `is_instance_of(v, _screen.Class)`: widened, it would answer yes for any panel. Inner classes used only
  by the part move with it. The screen's vars stay on the screen; a const moves only when nothing else names it.
- What the app, the suites, the tools or the rest of the screen call keeps its name on the screen as a one-line
  forwarder, so node names, signals, words and every caller stay as they were.
- **Asked ahead.** A part compiled on the main thread when it is wanted would hold that frame (0.45-0.6 s). So the
  screen asks for it on a worker a moment before (`_ask_part`): the run's end as the closing shot begins, the rooms
  as a walk toward a room (or a Warden's hall) begins. When wanted, `_load_part` takes it from the worker, waiting
  only for what is left. One part at a time, never while the app has the creatures' stage compiling on its worker
  (two compiles at once raced in an export, December 2), and a part wanted before it was asked for is compiled on
  the spot after any part still on the worker is finished.
- **Tools** (`build/dec5/build/D/`): `split.py <plan.json>` moves and fixes; `hand_edits.py <step>` makes the few hand
  edits; `rebuild.sh` lays every done step again from the screen as it was before (`orig/`), so the result is
  exactly what the tools and plans say; `verify_part.py <screen> <part> <screen before>` proves every `_screen.NAME`
  is a real member, nothing is defined twice, no local is named `_screen`, and traces every line of the part back
  to a line of the screen before (only the header, the `: Type =` lines and the hand edits are new);
  `cluster.py` finds a seam's members; `parts.gd` measures; `shots.sh` + `compare.py` picture and compare.

## 4. The steps

Each step: parse-check the touched scripts; `verify_part.py`; the suites `test_fit test_fit_phone test_screens
test_run_ui` and the part's own; the run screen's load and peak again (`parts.gd one res://view/run/descent_screen.gd`,
and `ab.sh` against the screen before the step kept as a copy under `build/dec5/build/D/probe/`); the part's own
pictures desk and phone before and after (`shots.sh`, `compare.py`). A step that saves nothing measurable is undone.

| step | what | lines out of the run screen | run screen's load: time, peak | status |
|---|---|---|---|---|
| 1 | the end of the run -> `view/run/parts/run_end.gd`; `_ink_row` deleted | 1,222 + 18 | 5.80 -> 5.52 s, +486 -> +476 MB | done |
| 1b | the run's end asked for on a worker as the closing shot begins (`_ask_part`, `_load_part`) | - | - | done |
| 2 | the rooms -> `view/run/parts/rooms.gd`, asked for as a walk to a room (or a Warden's hall) begins | 2,615 | 5.52 -> 5.04 s, +476 -> +457 MB | done |

After steps 1 and 2 all 39 suites passed and parity held (2012 of 2012); every moved room was pictured on the desk
and the phone before and after (the same page, only the 3D room's flicker differing), the altar with a copy of
the shot tools that reaches one. The whole start on the desk (`boot.gd`, the real `view/main.tscn`): the workshop's first frame is
where it was (8.8-9.3 s; none of this is in it), the run screen is made 0.6 s sooner after it (5.83-5.98 s after
the workshop, was 6.47-6.64), and the static memory's peak ever is 653 MB (was 683-687). The parts' own first loads
come later, on a worker: the run's end 0.45 s and +78 MB during the closing shot, the rooms 0.57 s and +111 MB
during the walk to the first room.
| U | **for the owner:** the app loads `battle_screen.gd` on its worker before `descent_screen.gd` (`view/app.gd` `_start_run_load`, `_await_descent`, `_ensure_descent` take two loads in turn) | - | about -119 MB peak, +0.85 s on the worker | to do |
| 3 | the grubstake -> `view/run/parts/grubstake.gd`, asked for as Descend is pressed (the lift's cage covers the change) | 1,468 | about -12 MB, -0.3 s | to do |
| 4 | the dead names in section 2 | about 60 | - | to do |
| 5 | the run's bookkeeping statics (`points_of`, `records_before`, `progress_parts`, ...) to a small static script of their own (`view/run/run_records.gd`), so the haul table and the app stop loading the whole run screen to count points | about 150 | small; the haul table no longer compiles the run screen at home | to do |

Why U is not built here: it is not a split, and it changes `view/app.gd`'s load order (the run screen's own
loading, the phone's behind the lift cage, the headless path the suites take), which the approved card did not
name. It is the biggest saving measured, so it is first in line if the owner wants it.
