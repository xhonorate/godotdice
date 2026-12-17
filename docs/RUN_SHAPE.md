# Run shape: branching mines

November 30, 2026; approved December 1, 2026 and being built. The owner's marks live on the review page (see the end of this file). This file says what was asked, what was decided, and what waits.

## Why

The owner's gripes, November 30:

- A run takes too long to get all the way through: every run chains all six mines (16 + 20 + 24 + 24 + 28 + 32 = 144 floors) before the Rift.
- A player can reach "perfect dice" (enough carver, smithy and spoils work that every throw is the hand they want) halfway through a run, and the rest of the run is repetitive. Reaching it is fine, but it should come around the Rift on a lucky run, or a while into the Rift on most.
- Fights are alike: do enough damage and one-shot everything. Mixed groups of three or more different creatures are too much reading.
- Gem unlocks by mine want a rework, and no gem should be found only in the Rift. (Done December 7, 2026: the gem map, docs/MINES.md "Skills: one batch per mine".)

## What is decided (owner's answers, November 30)

- **A run is three mines.** The Quarry, then two mines the player chooses, then the Rift. After each boss the player picks the next mine from two or three on offer, or rides the lift up.
- **Mines are tuned by position, not by name.** Any of the five middle mines can be a run's second or third. Its creatures, carats and length come from the slot it is played in (heat), not from which mine it is.
- **A run takes about 60 minutes** to the end of its third mine.
- **Normal fights hold at most two kinds of creature**, any number of copies. Some fights are one or two stronger creatures instead of a pack.
- **A mine's gems join the run when the party enters it** and stay for the rest of the run. Gems of mines not visited are not found (in the Rift, every gem can be).
- **The shop** draws from the run's whole pool, gems the player owns included; never two copies of one gem on a counter; restocks stay unlimited (price still climbs).
- **The bag stays unlimited.**
- **Deep starts go.** Every run starts at the Quarry.
- **Enemy health goes up**, and damage (at least what goes through block) may come down: numbers from the simulations.
- **Gems should reward big dice** more, so smithing dice small and low is not always the best play.

## The review's marks (December 1, 2026)

All five screens approved, desktop and phone. The rules, as marked:

| Card | Decision |
| --- | --- |
| R1 Offers at a fork | **Two at both forks** (option C) |
| R2 Tuning | By the mine's place in the run only (`run_slots`) |
| R3 Length | Let the simulations pick, aiming at about 60 minutes (option C) |
| R4 Creatures | Each mine keeps only its own creatures |
| R5 Fights | Packs (at most two kinds) and brutes, about one fight in three a brute; elites two kinds at most |
| R6 Gems | The eight Rift-only gems move as laid out: Thirst and Lifeline to the Seeps, Bloodletting and Birthright to the Glass Veins, Heartwood and Petrify to the Warrens, Fortify to the Furnace, Grudge to the Hollow |
| R7 Rift Wardens | The bosses of the mines passed by, then all of them, round again |
| R8 Delvers | Every different mine boss beaten brings the next delver in order. **Owner: rethink this unlocking later** (see below) |
| R9 Shop | Whole pool, owned gems included; never two of one gem on a counter; restocks unlimited |
| R10 Deep starts | Removed with their cards |
| R11 Creatures | Tune health up and damage through block down to the turn counts (normal fights 2-3 turns, brutes 3-4, Wardens 4+) |
| R12 Big dice | **A gem review only** (option B): rework gems so their effect grows with the number rolled, through the usual gem review before anything is built. No face ceiling |
| R13 Perfect dice | **Leave bench odds** (option B); rely on R12 |

## What was built (December 1, 2026)

**Rules** (sim/descent.gd, section "the run's shape"): `branching(state)` (every new run sets `shape: "branch"`; a save from before keeps the old chain), `run_slot`, `slot_tuning` (content constant `run_slots`), `shaped_mine` (laid over `mine_of`: the slot's length, Warden depths, creature strength, carats, luck and purses; bands stretched to the length; the run's gem pool in `skills`; the Rift's Wardens), `fork_offers` (two unvisited middle mines drawn from the run's seed; the Rift alone after the third), `run_won`. In a boss's hall the way down names its mine (`choose` / `descend` / `via`); a party takes the majority, a tie is tossed (`_fork_choice`). The cage up from the third boss's hall is free. Fights (`DeepForge.encounter`, mirrored in tools/data-browser/js/sim/forge.js): at most `fight_kinds` (2) kinds, up to `pack_most` (3) creatures; a third of ordinary fights are brutes (`brute_pct`, `brute_hp` 2.2, `brute_damage` 1.2: one creature or two of a kind). The merchant: `_stall_pools(..., owned_too)` and no two of one gem on a counter. Deep starts: no longer set (the DeepBoons deep cards are left in place; since December 7, 2026 three of them are dealt in the Quarry's own hand, docs/DEEP_START.md §7). Profile: `grant_conquest(..., slot)` opens the Rift after the third mine; delvers by Birthstone shards since December 17, 2026 (docs/SHARDS.md); run history keeps the `route`.

**Content:** the middle mines are all 22 floors with Wardens at 8 and 16 (bands rescaled to match), each with only its own creatures; the eight Rift gems moved (R6); the Rift's Warden lists gained the Hollow's boss and Wardens; every creature blow that ignores block is 30% lower (Wail 5, Overdrive 21, Sluice 8, Requiem Chorus 17, Slam 8, Shatterbreath 10, Lancet 8, Mycel Wail 5, Maul 3, Shatter 13, Lavafall 12, Collapse 5, Singularity 15).

**The places in a run** (`run_slots`, set by the balance runs below):

| Place | Floors | Wardens | Creature health / damage | Wardens' damage | Final boss health / damage | Carats (soft / cap) |
| --- | --- | --- | --- | --- | --- | --- |
| I (the Quarry) | 16 | 8, 12 | ×1.05 / ×1.4 | ×0.93 | ×1 / ×1 | 5 / 7 |
| II | 22 | 8, 16 | ×3.6 / ×2.3 | ×0.45 | ×0.45 / ×0.8 | 6 / 10 |
| III | 22 | 8, 16 | ×6.5 / ×3.6 | ×0.45 | ×0.5 / ×0.75 | 8 / 12 |
| The Rift | endless | every 8 | ×10 / ×4.6, growing | ×0.35 | its bosses ×0.15 / ×0.55 | 10 / 14, +1 a Warden |

The carats were lowered on December 7, 2026 (see "Stones by place" below; they were 7 / 11, 10 / 15 and 13 / 17). The damage column was raised and the Wardens' and bosses' factors lowered to match in the difficulty pass of December 4-5, 2026 (below): ordinary fights hit harder, Wardens and bosses about as before (the Quarry's ×1.3, was ×1.08).

Each boss was made for one depth of the old chain, which is why the final bosses need their own scale now that any of them can stand second or third.

**What the balance runs measured** (`build/runshape/eval.sh`, `slots.py`; the bot with a veteran's kit: 11-carat Perfect Pristine stones in 5 sockets; 120-180 whole runs, forks taken at random):

- Normal fights: 1.4 turns in the Quarry (a veteran's kit walks it; a new player's kit takes 2.3), 2.3 in mine II, 2.4-2.5 in mine III; one-turn kills 69% / 39% / 29%. Brutes 2.6-2.8 turns. Wardens 4.5-5.4 turns, bosses 5.6-6.6.
- No fight holds three kinds (was 36% of normal fights).
- A run that beats its third boss: 60 floors, about 80 turns of fighting, about 57 minutes on the rough clock (0.52 minutes a floor, 0.33 a turn).
- The bot clears mine II's boss about 60-66% of the time and mine III's about 71-82%; the full three mines about one run in eight. By the standard the balance runs have used since November (a boss the bot beats about 40% of the time is neither a walk nor a wall) that is fair; the bot is a weaker planner than a player.
- Outliers to look at: The Assayer (beaten 41% in a later place: the bot hoards pyrite, the known artifact) and The Prismarch (54%).
- Dice: the bot did not lock its dice in any run (it does not know the pattern-and-file trick); the gem review (R12) is still to come.

**Left open:** `chain_heat` still adds threat on each push on top of the slot tuning (the numbers above were tuned with it in). Crown's Court now pairs whichever boss stands third with a remembered boss. The screenshot tool's scripted landing run can die before it reaches a landing now.

## R12 built (December 1, 2026)

The big-dice gem review (R12, round 2): the owner's wording, built in content, the rules (sim/hand.gd, sim/rules.gd, sim/battle.gd) and the browser sim alike.

| Gem | Activation | Card text |
| --- | --- | --- |
| Barrage | straight 5 / 4 / 4 / 3 / 3 (unchanged) | Each die in the straight deals damage equal to the value it shows, plus 0 / 0 / 1 / 1 / 2 (by Cut). |
| Fury | rerolled 5 / 4 / 3 / 2 / 1 (unchanged) | Deal damage equal to the total of the dice you rerolled this turn. |
| Tempo | even 5 / 4 / 3 / 2 / 1 (unchanged) | 2 Block for every even die, 4 for one showing 8 or more. |
| Anchor | held 5 / 4 / 3 / 2 / 1 (unchanged) | 2 Block for every die you did not reroll, 4 for one showing 7 or more. |
| Bloom | odd 5 / 4 / 3 / 2 / 1 (unchanged) | Heal every ally 1 for each odd die, 2 for one showing 7 or more. |
| Caltrop | odd 5 / 4 / 3 / 2 / 1 (unchanged) | Gain 1 Spikes for every odd die, 2 for one showing 7 or more. |
| Bash, Hex, Gilding, Refract, Facet | **A die showing at least 10 / 9 / 8 / 7 / 6** (`at_least`; was a die at 95-70% of its size, Facet 90-0%) | unchanged |

Every Flawless line is as it was. How it works:

- **Barrage**: `"per_die": "straight"` on its damage. `DeepRules.resolve_effect` makes one hit for each die of the hand's longest straight, the number that die stands for in the run plus the amount (the Cut bonus), the carat curve on each hit (`per_hit`). The effect's `amount` is their average, so the count, an Echo and the forecast read about what they add up to; `DeepRules.hit_amount` lands each hit, in proportion to whatever has changed the amount since (an Echo's share, an inclusion's bonus), and `effect_total` adds them up. The count shows the hits added up, once. Flawless still rings 1 for every hit past Block.
- **Fury**: the term `rerolled_total` (`DeepHand.analyze`: the rerolled dice added up, a Twin twice, a wild its top).
- **Tempo, Anchor, Bloom, Caltrop**: `count_at_least` takes `"of": "even" | "odd" | "held" | "rerolled"`; the hand now lists `held_ids` and `rerolled_ids`. A Twin counts twice, a wild is either parity, and after an Equinox every die is both.
- **The trigger words**: `at_least` now reads "A die showing at least N." (Apex, Temper and Thrive say it the same way).
- **Zenith's recipe** moved with them: `altar.trigger` is `at_least`, eight gems (Apex, Bash, Facet, Gilding, Hex, Refract, Temper, Thrive). Zenith's own activation is unchanged. Every Transcendent's trigger recipe has five or more gems, and `tests/test_altar.gd` checks it.

Left as they were: the pair family, Terrace, Prospect, Enrich, Prism and Birthright (Prism and Birthright come back in a later round).

## The difficulty pass (December 4-5, 2026)

The owner's brief, after playtests where ordinary fights never cost health and then one blow went through block: a fresh start with 3-carat stones mostly loses in the Quarry; 5-10 carats mostly beat the Quarry and fall near the end of mine II; mine III is hard without high-level stones or a strong build; the Rift's first Warden is about as hard as mine III's boss, or a little harder; the Rift then ramps like Balatro's endless antes until every build loses. About 7,500 bot runs (whole runs, the Quarry to death in the Rift, seven starting kits from 3 to 24 carats) were read into seven calls on the review page https://claude.ai/artifact/C932ghi7C8oXDzgSr2iTPa (marks in its db collection `rebal1`). Sources, packs and tools: `build/balance/rebal/` (`page/`, `tools/`, `knobs.patch`); `docs/BALANCE.md` has the findings.

| Call | Mark | Built |
| --- | --- | --- |
| R1 Delvers Sturdy (no blow over 45% of health) | rejected | nothing |
| R2 Ordinary fights hit harder, Wardens and bosses as before | approved A | `run_slots` damage 1.4 / 2.3 / 3.6 / 4.6, Warden and boss factors lowered to match (table above) |
| R3 A share of every blow gets past Block in mines II and III | approved C (none) | nothing upstairs |
| R4 Flat damage a point every 3 floors | approved A | `depth_damage_every` 4 → 3 |
| R5 The Quarry's Wardens and the Drill ×1.3 | approved B | `run_slots[0].warden_damage` 0.93 on `damage_mult` 1.4 |
| R6 The Rift's first boss near mine III's | approved A | the Rift's bosses (every eighth floor, not the smaller Wardens between) take its place's `boss_hp` 0.15 and `boss_damage` 0.55 (`DeepDescent._start_fight`) |
| R7 The Rift climbs faster every boss | approved A | `growth`: health ×2.2 and damage ×1.4 every eight floors, each span 10% steeper than the last (`hp_accel`, `damage_accel` 1.1, `DeepDescent.creature_scale`); 5% more of every creature blow gets past Block every eight floors (`growth.chip`, `DeepDescent.chip_pct`, the fight's `chip_pct`, `DeepBattle._damage`), shown as a "N% past Block" pill in the fight's title row |

R7's share past Block starts from R3's (none), so it is 0% on the Rift's first floor, 5% on floor 9, 50% on floor 81 and all of it from floor 161; it is a run's end for any build that only ever blocks. The Sturdy loosening that R7 carried went with R1. Mirrored in `tools/data-browser/js/sim/forge.js` (`creatureScale`, `chipPct`) and `fight.js` (`damage`).

## Stones by place (December 7, 2026)

The owner: the luck and carats that grew mine by mine made sense on the old seven-mine chain; with three mines they grew too much by mine III. Part of that growth moved to the Hazard tier and to the Rift's depth.

| Place | Band (usual top / cap) | Luck | Hazard 20 lifts the band by |
| --- | --- | --- | --- |
| I (the Quarry) | 5 / 7 (unchanged) | -1 (unchanged) | 1 (was 1) |
| II | 6 / 10 (was 7 / 11) | 0 (was +1) | 5 (was 2-7 by the mine) |
| III | 8 / 12 (was 10 / 15) | +1 (was +3) | 8 (was 2-7 by the mine) |
| The Rift | 10 / 14 (was 13 / 17), +1 a Warden (unchanged) | +1, and +1 a Warden (was +5) | 8 (was 7) |

- **Hazard by place** (`run_slots[].hazard_carats`, `DeepForge.hazard_carats`): the tier lifts a place's band by its own number at Hazard 20, in proportion below it, whichever mine stands there. Before, the lift went by the mine's own tier from the old chain, which a branching run made arbitrary. A mine read outside a run keeps the old rule (`hazard_carats` 7 by tier).
- **Hazard luck** 0.25 → 0.4 a tier (+8 at Hazard 20).
- **The Rift counts Wardens, not floors** (`run_slots[3].luck_per_warden`, `DeepForge.luck`, `wardens_above`): its first floor rolls with the whole of depth's share (10, what a mine's bottom has), so going into the Rift is never a step down from mine III's bottom, and each Warden above adds a point of luck and a carat to the band (`carat_per_warden`; two were tried and the owner kept one). The Rift read outside a run (the home's rolls, old saves) keeps its written band and the floor-by-floor luck.
- **The conquest sheet's "up from N ct"** now lifts the earlier place's cap by the run's tier too, so on a Hazard run it compares like with like.
- Mirrored in `tools/data-browser/js/sim/forge.js` (`luck`, `wardensAbove`, `hazardCarats`). Tests: `tests/test_run_shape.gd` `_test_stones_by_place`; `test_descent` holds Hazard 20 at eight more luck.

Average carat of an ordinary find (bonus 0, every floor of the mine alike; a copy of `roll_carat`, the middle mines at their average old tier):

| Place | Hazard 0, before → after | Hazard 10 | Hazard 20 |
| --- | --- | --- | --- |
| I | 2.6 → 2.6 | 3.5 → 3.9 | 4.2 → 4.7 |
| II | 4.2 → 3.5 | 6.2 → 6.3 | 9.1 → 8.9 |
| III | 6.6 → 4.8 | 8.9 → 8.7 | 12.1 → 13.2 |
| Rift, floor 1 | 7.0 → 7.5 | 11.0 → 11.7 | 14.7 → 16.2 |
| Rift, floor 17 | 12.1 → 9.5 | 16.2 → 13.9 | 19.6 → 18.4 |
| Rift, floor 33 | 14.2 → 11.7 | 18.4 → 16.1 | 21.7 → 20.6 |
| Rift, floor 49 | 15.9 → 13.8 | 20.2 → 18.3 | 21.7 → 22.5 |

Played with two carats a Warden in the Rift (Hazard 0, whole runs to death in the Rift, 180 runs a kit, paired by seed; packs and the reader in `build/balance/luck/`, runs `lk_old_k*` and `lk_new_k*`): mine II beaten 8 / 19 / 43% before and 8 / 17 / 44% after at the 3, 10 and 18 ct kits; mine III 3 / 5 / 5% and 2 / 2 / 8%. Too few runs reach mine III for those to mean more than "no large change": the bot mostly falls in mine II, before the lighter finds matter. Rails that fell in mine III were 0.4-0.5 ct lighter.

## Later: rethink how delvers are unlocked

R8 was approved with a note: "rethink this unlocking process later on". Until December 17, 2026 each different mine boss beaten (on any tier) brought the next delver in unlock order. Since then a delver is woken by the three pieces of their Birthstone, found in their own hall (docs/SHARDS.md); a boss kill brings nobody.

## Later: Rift keys (revisit)

Not for this pass (owner, November 30: "everything but the keys idea"); kept here to come back to.

The idea, after Slay the Spire's three keys: the Rift is not simply the next stage. At the bottom of the third mine the party needs three things to get through the bedrock; without them the run ends as a win and they ride the lift up. The owner preferred a mining theme and liked **rebuilding the old drill** best (the Quarry's boss is The Drill, so the first boss of every run is the machine being rebuilt), but asked how each piece is harvested. The proposal he had not yet answered:

| Piece | Where | What it costs |
| --- | --- | --- |
| Drill bit | Beat a marked elite (one a mine carries the bit lodged in its hide; it is tougher) | risk, health |
| Gearbox | At a landing's rest: "Salvage the wrecked cart" instead of resting | the healing |
| Boiler | Dig it out of a rusted seam in a vein (about 3 swings; that seam gives no stones) | health, the stones |

At the bedrock with all three, the drill bores down into the Rift. Other themes offered and not picked: a blasting charge (powder, fuse, cap) and a deep cage winch (cable, counterweight, lamp).

**When the keys are built (owner, December 3, 2026):** the Rift's plate at the foot of the route map on the conquest screen (`ConquestSheet._plate_desk` / `_plate_phone`, the `endless` branch) gets "sockets", one a key, showing which keys the party has collected so far: empty sockets before, filled as each piece is found. The plate already marks the spot in a comment.

## The planned route (December 3, 2026)

The owner picked D3 from the next-mine review (page https://claude.ai/artifact/5r5HJwDJ823ZDSTSzme9JP, four rounds; marks in its db collections `nextmine1` to `nextmine4`): the whole run's map is drawn when the run starts, so the first fork already shows where each choice leads.

- **The rule** (`DeepDescent.route_map`, `on_route`, `fork_offers`): the five middle mines are shuffled by the run's seed (`hash("route:<seed>")`, so a day's dig gives everyone the same map). Mine II offers two (shallowest first). Mine III offers three: the middle one reached from either mine II, the left one only through the first mine II, the right one only through the second. The first fork offers the two mine II; the second fork offers the two mine III the mine II taken reaches; after the third mine, the Rift. A run still digs three of the five, and the Rift's Wardens are still the bosses of the three passed by. A run set down deeper for a test (`slot_from`), a run saved before the route was drawn that went another way, or a pack without five middle mines or a three-mine run, draws its forks as before. `tests/test_run_shape.gd` `_test_planned_route`.
- **The screen** (`view/inspect/conquest_sheet.gd`, laid out by `Inspector._frame_route`): the route as a map down the left (desk 760 wide; phone 44% of the safe width), plates joined by rails; on the right the title ("THE QUARRY" plain, only CONQUERED cut), one quiet line of what the kill opened, the page of the mine picked (its tag line and sentence, its numbers said once, the twelve gems found there as stones laid out Red to White under "Found here · 12 gems" and what the mine is known for (both desk and phone; December 7, 2026), with a plate on hover or hold, its creatures with the Wardens and the boss last), a line of what the pick passes by and the bag warning, then Return home and Dig. A plate is cleared (solid gold, a check, its boss in color with DEFEATED under the picture), your pick (its own color in a gold frame), on offer, kept open by the pick (teal, KEPT OPEN), given up (grey, a lock, GIVEN UP), passed by (grey, PASSED BY stamp), or still to come. Every place past the choice in hand (the mine III and the Rift, while mine II is chosen) stands back greyed and darkened (`FUTURE_FADE`). A boss's pill stands centred under its picture. Pointing at a mine further down reads it on the page as a preview (the phone: a tap, a second tap puts the pick back); Dig still names the pick. Unmet creatures are shadows lit from behind in the mine's color.
- **The chart's All mines** (December 9, 2026; the owner: "the All mines view on the chart needs to be updated for the new paradigm of branching mine selection"): zoomed out, a branching run's chart (`view/run/shaft_map.gd` `_route_plan`, `_paint_route`, `_draw_route_live`) draws the same route as this screen, a row a place (I, II, III, ∞): the mines beaten in gold with a check and their depth track walked, the one underfoot framed in the accent with its track and the party's lantern, the next fork's mines "NEXT FORK", the mines further on "VIA ..." (or "LATER" where a row is too narrow), the other mine of a row passed "PASSED BY", a mine III out of reach greyed under a lock, the Rift "AHEAD" (or "SEALED" once `rift_lost`). Rails are this screen's curves: a gold track the way walked, violet into the Rift, dashed for ways still open (sparks run down them from the mine underfoot), faint for shut ones. A run off the route draws the mines it went through and its next fork; a run from before forks keeps the old shaft of every mine. Desk and phone (the phone's plates are a name and one line). `tests/test_run_shape.gd` `_test_chart_route`; pictures `build/dec9/D/flow.gd -- chart_q|chart_m2|chart_m3|chart_rift <dir>`.
- **Pictures**: `build/conquest_shot.gd -- first|later|rift|party|pick2|read out.png` (with `DEEPCUT_FORM=phone PHONE_SIZE=1440x664` for the phone), `build/runshape/fork_shots.sh`. Mockups and the review kit: `build/nextmine/` (the approved boards in `R4_V1/`).

## Review

The review page: https://claude.ai/artifact/5Jx1HJC9G17Nkd2i71FaQr (screens S1-S5 desktop and phone, rules R1-R13), owner marks in its db collection `runshape1`. Its source and the mockup renderer are in `build/runshape/page/` (`python shot.py` renders every screen at native size into `shots/`).

## R12 round 3 (December 1, 2026)

- **Prism** (approved, with the owner's activation): "Adds 1 Resonance for each different number your dice show." It now wakes like the other all-different gems, on at least 5 / 4 / 3 / 2 / 1 different values by Cut (`distinct`), and pays the `distinct` term. Its Flawless line is unchanged. It moves from Certainty's recipe (now 6 gems) to Mosaic's (now 8).
- **Birthright** stays as it is: it already only pays when the dice meet one of the Birthstone's own tiers, which was the proposal.
- **Bash, Hex, Gilding, Refract, Facet**: the ladder applies to just these five (owner's answer to "all 6").
- **Transcendent recipes in a branching run**: left as they are (owner). Only Gemini and Equinox can always be made from a run's own finds; the rest need the right route, the Vault or the Rift.

## Keystones and laws (December 8, 2026)

The "Later: Rift keys" idea above, as the owner settled it over nine review rounds (page https://claude.ai/artifact/8mVDKcqxajHZ9BLikvy7mh, marks in its db collections `dec7mocks2` to `dec7mocks9`). **The rules and their screens are built and the switch is on** (`constants.keystones_on: true`, since the view lane of December 8, 2026: "On screen" below). The effects when a law acts are still to come.

**What a run with keystones is.** Three keystones open the Rift: the Quarry's and the two middle mines'. Each mine above the Rift keeps one (`mines.<KEY>.keystone`: `{name, law}`): the Drill (Quarry), Tide (Seeps), Prism (Glass Veins), Root (Warrens), Flame (Furnace), and Crown (the Hollow) Keystones. A run has keystones only if it sets out with them: `new_run` writes `state.keystones = {}` when the pack's `keystones_on` is true or its config says `keystones: true`. A run saved before, or set out with the switch off, has no `keystones` in its state and plays exactly as runs did. With the switch off no extra random number is drawn anywhere.

**Where a keystone lies.** While a mine's keystone is neither taken nor left, every plain vein dug in that mine has one of its six rocks as the key rock (`_dig_vein`: `kind: "keystone"`, `glint: "key"`; never a motherlode). The chart sees to it that there is a vein to walk to (`_chart_vein`): every stretch that has room shows a plain vein in the light (a fight is turned, else an oddity or an elite; never on a mine's first floor, never where a way down from the top would lose its second fight). A short stretch can be all stall, bench, and first fights and goes without; if the mine has shown none by its last stretch (`state.key_veins`), that stretch makes room whatever it has to turn. Over 40 seeded Quarries every mine charts one and more than three stretches in four do (`tests/test_descent.gd`).

**Freeing it.** The first swing at the key rock cracks it and shows the keystone. It then takes 3 more swings (45 in 100), 4 (35), 5 (15), or 6 (5) (`constants.keystone_swings`). Each swing costs the striker's own next-swing price at that vein, which keeps climbing and is never reset. `keystone_bill(state, player)` says the rest of it the moment the rock cracks: swings left, each one's price, the total, what it would really take (`pays`), and whether that leaves them on 1 health (`floor`). A swing at the key rock is never refused: it takes what it can and leaves the striker on 1 health. The key rock gives nothing else. Walked away from, cracked or not, it is gone with the room, and the next plain vein in the mine holds a fresh one.

**Take it or leave it.** The last swing frees it and the room waits on the party (`keystone_pending`): no more swings, and putting the picks down does not close the room. Everyone standing sends `{kind: "keystone", choice: "take" | "leave"}`; a word can be changed until the last has spoken. Most words win and a tie is a coin toss (the event's `decided.toss`). The fallen are not asked; someone who leaves is not waited for (`settle_absent`); with nobody left standing the words given decide, and with none given it is taken. Taken, it is the whole party's. Left, the mine shows no more key rocks and the Rift stays shut for the run.

**The Rift's door.** `fork_offers` gives the Rift from the last mine's boss hall only when every mine the run has been in has its keystone taken (`rift_open`, `keystones_missing`). One short, there is no way down: going down is refused by name ("the Rift is sealed: the party is short of The Tide Keystone"), the run is already won (`run_won`), the cage up is free, and riding it ends the run conquered, as docs above have a won run. `keystone_slots(state)` is the door as the view will draw it: an entry for every mine above the Rift in the order the run meets them, `{mine, name, law, state, by, depth}`, with an empty `mine` for a place not chosen yet. `rift_lost` says when the Rift can no longer be opened. `results(state).keystones` carries the door home.

**State.** `state.keystones` is `{mine: {state, by, depth}}`, `state` one of `cracked` (seen in a rock), `freed` (out, waiting on the party's word), `taken`, `left`; a mine not in it has its keystone unseen. A freed keystone's vote is `state.chamber.vein.keystone = {mine, spot, by, votes}`. A `vein_strike` event at the key rock carries `keystone: {mine, cracked, left}` or `{mine, freed: true}`; the vote's event is `keystone` with `decided: {mine, name, law, taken, votes, toss}` once it closes.

**Laws.** Every keystone is a law: one rule that does to a creature exactly what it does to a player, from the moment the keystone is taken, in every fight, for the whole party. The pack's `laws` section writes each (`name`, `text`, its numbers; `DeepContent.law_text` fills the numbers in). `_start_fight` hands the party's laws (`party_laws`) to the fight (`state.laws` in the battle), and `sim/battle.gd` writes each law once, in the one path both sides go through (`_damage` for blows, `_tick` for the end of the turn), never asking which side anyone is on. `tools/data-browser/js/sim/fight.js` mirrors them; `parity.mjs` plays 290 of its fixtures again under each law alone, under the first four, and under all six; 223 of them come out differently from the fixtures they were made from, the other 67 being rails a law had nothing to act on.

| Keystone | Law | The rule as built |
| --- | --- | --- |
| Drill | Momentum | A hit that takes health gives whoever landed it 1 Strength, for the fight (to 99). A blow that lands on several gives it for each. |
| Tide | Seep | At the end of every turn everyone loses a quarter of the health they have (`laws.SEEP.pct`: 25; it was 20 until round 9), rounded down, so never the last point. It is taken first, before Poison and Burn tick. |
| Root | Rot | A fifth of every hit (`laws.ROT.share` 5; a third until the balance review of December 14, 2026), rounded down, is laid on as Poison instead of landing; Block meets only the rest. A hit for 15 lands 12 and leaves 3 Poison. |
| Flame | Cinders (`HOT_IRON`; the id stayed when the name changed from Brand) | A hit Block stops, in whole or in part, Burns whoever threw it for a fifth of what was stopped (`laws.HOT_IRON.share` 5; a third until December 14, 2026), rounded down. |
| Prism | Shatter (`SHATTER`, the owner's own idea; not the gem of that name, which is a skill) | A hit that breaks Block, taking it from something to nothing, lands double what gets past it (`laws.SHATTER.times`). |
| Crown | Finale (`FINALE`) | The biggest hit each side lands in its turn lands again: one echo for the party once every rail has run, one for the creatures once they have all acted. |

Rulings made while building (each is one line to change):

- **A law reads hits.** Spikes, a mirror's return, and health lost outright (`reactive`, `pure`) are answers and costs, not hits: no Strength is earned by them, no share of them rots, they burn nobody, break no Block for Shatter, and are never the biggest hit of a turn.
- **Rot** takes its share from the blow as it would have landed (after Enrage, Curse, and a Mark), so nothing is counted twice. A Ward turns its Poison away as it would any Poison, and that share is lost. Nothing is held back from a target Poison cannot touch.
- **A law's Poison and Burn are plain stacks** on either side (`plain` in `_apply_one`): they never carry the weight a creature's own stacks do deep down, because the blow they came off already did.
- **Momentum** counts a hit as past Block when it took health. A creature's Strength is worth what its Strength always is (weighted by the place, like all its numbers) and reaches its blows from its next move; a player's reaches the next hit.
- **Cinders** rounds down, so 2 Block struck burns nobody.
- **Seep** runs through the same aftermath a Poison tick does: a claw lets go, heads come off, a boss crosses its marks.
- **Shatter, a ruling the owner can flip (round 9).** "Any hit that breaks Block deals double damage" is built as: a hit that takes its target's Block from above zero to zero lands double the part that gets past the Block. A hit into no Block is not doubled. A hit the Block stops or only chips is unchanged. A hit exactly the Block's size breaks it and doubles nothing. The other reading, doubling the whole hit, is one line in `_damage`.
- **The order inside one hit (round 9).** Rot sets its share aside first; the rest meets Block; if that breaks the Block, what gets through is doubled; Cinders burns for its share of what the Block stopped; Momentum if health was lost. With the fifths of December 14, 2026, 15 into 6 Block under all four: 3 held back as Poison, 12 meet the 6, the 6 that get through land as 12, the attacker takes 1 Burn and gains 1 Strength.
- **Finale, a ruling the owner can flip (round 9).** It is an echo, so nothing about a turn is given away early: the party's comes after its last rail and before the creatures' Block falls away (`start_resolution` queues a `finale` step before `creatures_begin`), the creatures' after their last action and before the tick. One echo a side, not one a unit. "Biggest" is by what a hit did, the Block it struck and the health it took, as the rest of the fight counts a hit (`_note_result`); the first of two alike. The echo throws what was thrown the first time (the amount before Block), by the same attacker: it meets Block anew, takes Enrage, Curse, and a Mark as they stand, carries Rot, Shatter, Cinders, and Momentum like any hit, and Spikes may answer it; it is never itself counted for a Finale. A player's echo is its gem's (its colors, its tally, its kills).
- **Where a Finale's echo goes.** At whoever the hit landed on, if they still stand. Otherwise a delver's goes where a replayed gem would (the creature they aim at, else the row's own first choice, a Warden before the rest), and a creature's at the first delver standing. With nobody to hit, or the attacker down, there is no echo. A hit from the turn before is never echoed (a Mortar's, landing after both echoes, is nobody's).
- **Forecasts.** The forecast runs the same blows on a copy, so it shows Rot's, Shatter's, and every other law's numbers; under Finale it also lands this rail's biggest hit again and counts it (`forecast().finale`, and in `totals.damage`). In a party that is the party's echo only if nobody else lands a bigger hit.
- Every time a law acts it leaves a note on the blow or tick it acted on: `laws: [{law, unit, amount, ...}]` (`unit` is who it touched), a Seep is a tick of `kind: "seep"`, and a Finale is an event of its own, `finale`: `{law, side, unit, target, amount, echoes, stone_id, hit}` (`unit` the attacker, `amount` what is thrown again, `echoes` the size of the hit it echoes, `hit` the blow as it landed, with a `FINALE` note of its own). The view hangs its effects there.

**On screen (December 8, 2026, the view lane).** Desk and phone together; the switch is on (`constants.keystones_on: true`), so every new run sets out with keystones.

- **The drawings** are `view/run/keystone_marks.gd`: the six keystones and the blank (a place whose mine is not chosen), one key body with a bow and a bit per mine, three tones lit from the top left and an ink outline, baked into textures the way the gem marks are. States: `held`, `socket` (a recess cut to the silhouette, rimmed), `lost` (the socket rimmed in coral: left in its rock), `flat` (one color).
- **The Rift's door on the strip** (`descent_screen._lay_strip`, `KeystonePlate`): the Rift's mark, a socket for each place of the run in order, "N of 3". Hover it, or hold it on the phone, for each keystone, where it stands, and its law (`Keystones.tracker_tip`). `view/run/parts/keystones.gd` holds the words and the builders; what needs no screen there is static, so the fight and the conquest sheet use it too.
- **The key rock** (`view/battle/vein_face.gd`, glint `key`): dull rock that breathes a violet glow, a swell and a fade `KEY_SWELL` long with `KEY_REST` seconds of plain rock between, a few pale glints at its height. The gold and blue glows breathe too, slower and never out (`BREATH`, `BREATH_LOW`). Before its first swing its plate says "Dark rock" and nothing of a keystone. Cracked (`crack`), the keystone stands in the rock under a crust of the boulders' own rock, a glimpse of it through a crack at first; every swing after knocks a share of the crust off and brings it up out of the dark a little (`expose`, `MineStage.key_shown`: swings so far less one over its swings less one), and the last frees it whole, out toward the party, before its card rises a second later (December 9, 2026: "it should become progressively more exposed as each hit lands"; a pick still on its way down holds all of this back until it lands, `hold`/`strike`); the room's line says it is stuck fast and how many swings free it; the legend gains a line; the rock's plate (pinned over the room on the phone, `KeystoneTag`) says the swings left, each price, the total, and that a swing there is never refused. A cracked key rock stays open to a swing however little health is left.
- **The freed keystone's card** (`Keystones.build_card`, shown by `sync_card` while `keystone_pending` is not empty): the keystone, "FREED FROM THE QUARRY'S ROCK · 1 OF 3", its name, the law's name, the law's sentence from the pack, "Applies to players as well as enemies." (`HELPER`), then Take the keystone and Leave it in the rock with "The Rift stays shut" small under it (`LEAVE_NOTE`; empty removes it). No other words. In a party each seat's word stands under the answers. It sends `{kind: "keystone", choice}`; the party's word is said once on a toast.
- **The door on the conquest sheet** (`view/inspect/conquest_sheet.gd`: the view's `keystones`, `missing`, `sealed`): the Rift's plate holds the sockets and "N of 3 keystones"; sealed, it reads Sealed and how many keystones short, the page beside it shows the door and names what is missing, the footnote says so, and Return home is the only key. Beside a sealed door the sheet's quiet line does not say "The Rift is open" (`opened_line`), though the profile's own record of the Rift is opened by the third boss's kill whatever the door did (`DeepProfile.grant_conquest`: that kill marks the Rift unlocked for the profile and raises the Hazard ladder the first time, keystones or none; "Hazard 1 is open" is still said).
- **A fight** (`battle_screen._sync_law_pills`): a pill for each law in `battle.laws` beside the turn, its keystone and its name read from the pack; hover or hold says the law in full with the helper line (`Keystones.law_plate`). No keystone-marked tags: Strength, Poison, and Burn show as they always do. When a law acts its pill pulses once in its keystone's color, at the moment its effect lands (below).
- **The laws' effects** (`view/battle/law_fx.gd`, a layer on the fight's screen; December 8, 2026). One effect a law, the same on a delver and on a creature, in its keystone's color, played when the thing happens and never when its event opens. The screen hands the layer each blow as it lands (`_impact` for a rail's blow on a creature, off the blow's own number; `_enemy_effect` for a creature's on a delver), the round's Seep ticks as one moment, and a `finale` event; the layer plays every `laws` note once (`LawFx.hit`, `seep`, `finale`), pulses the pill with it, and keeps count (`fired`, `pulsed`). A note that no landing showed (a sheet over the fight) still pulses its pill once the next event is under way (`expect`, `missed`).
  - **Momentum:** a streak from the wound back to whoever landed the hit, the Drill's hex once round them, "+N Strength" (counted up in one word while hits keep landing; a creature swells as it does for any Strength).
  - **Seep:** one waterline rises across the room (drawn over the room and under the tags and the dock), every bar drains at its crest with the loss in the Tide's teal, and each bar drips. It takes the first beats of the tick round the sim already counts; Poison, Burn, and what mends follow it.
  - **Rot:** spores burst off the hit's number and sink into the target, then "+N Poison" under the number. A Ward that turns it away is said in place of the number.
  - **Cinders:** a spiked orange burst on the Block that stopped the blow, cinders flying back onto the attacker, a ring and "+N Burn" where they land.
  - **Shatter:** the Block bursts into glass in the Prism's violet, the half the hit would have been flies off each side of its number, and "Shatter ×2" (the law's name and `times` from the pack) is said over it.
  - **Finale:** the Crown keystone flashes over whoever landed the side's biggest hit, a streak crosses to the target, and after a beat of `FINALE_BEAT` (inside the sim's 0.8 s `finale` step) the echo lands as that hit's own kind does, harder (`battle_screen._finale`), under the law's name. The other laws on the echo show as on any hit.
  - **Care.** The layer draws everything itself in one control (the water in one more): no particles of its own, so nothing to keep or warm but the Crown's texture, made with the pills (`warm`). What it throws into the room goes through `BattleFx` (sparks, shards, bubbles, flames, splash), whose materials are kept and warmed already. No effect adds time to the fight. Fewer flashes (`ScreenFx.calm`) halves the motes, leaves the water a line, and drops the kick; a sheet over the fight or a turn hurried past `_flourish_ok` draws nothing, though the pill still pulses. `clear` (on `leave` and a new fight) drops every piece and any beat still on its way. `tests/test_render.gd` plays each law for a delver and a creature and a real turn with all six; `build/keystones/film.sh <LAW> desk|phone` films one in the first fight.
- **The run's end page** (`run_end._over_door`): a run won over a sealed Rift shows the door's sockets, the missing one in coral, and "Rift sealed · one keystone short" last on the strip of what the run was.
- **Walkers** (`DeepDescent.keystone_move(state, unit, keep)`): the balance bot, `tools/solo_audit.gd`, `tools/playtest_enet.gd`, `tools/screenshot.gd`, `build/playtest_bot.gd`, and the suites' own walkers say "take" to a freed keystone and work the key rock while the rest of its bill would leave them `keep` health (two fifths for the bot, half for most). A run that still comes up short ends at the third boss, won.

**The Rift's door (December 9, 2026, round 11: the owner's KD_A, KD_WHEN b, KD_SKIP a, KD_PARTY).** The last mine's final boss hall, in a run with keystones, has the Rift's door in place of its way into the Rift.
- **The door** (`view/battle/rift_door.gd`, built once with the hall: MineStage `_build_door`, from `_place_of`'s `door`). Two pillars on stepped plinths, a lintel with dentils and a cornice, a crest over it; two leaves of dark stone meeting at a jagged seam, the Rift's violet showing through it; the Rift's mark as an angular ∞ on an eight-sided medallion in the lintel; three bevelled recesses on raised plaques, each cut to its keystone's silhouette (KeystoneMarks), in route order (the first in the left pillar, the second in the crest, the third in the right pillar), each floor glowing faintly in its mine's color; a carved channel from each to the medallion (the crest's own runs from its pocket's foot down across the crest, in front of it, since round 12: the owner's DOOR_OPEN); the hall's own crystals at its feet. Poster look: the room's cel rock and palette, unshaded glow, the post pass's ink; its own lamp lights it in the room's lamp color. It stands 5 m in front of the far wall, 1.12 times its own measure, set in a wall of the hall's rock that closes the hall off behind it (the owner's "closer, and a larger door"); the mouth it stands for steps out (`mouth.visible = false`, skipped by `_mouth_at`) and the walk into the Rift still goes down that mouth's tunnel.
- **The keystones in the round** (`RiftDoor.keystone_mesh`): the drawing's pieces cut out of a slab, its face in the drawing's tones (the right half darker), a bevel round every edge lit from the top left, its sides in ink, its marks raised. One mesh a mine, kept.
- **Its tag**: a way on's tag under the door, pointing up at it (beside it on the phone): "The Rift" (round 12), "3 of 3 keystones" or "Sealed · 2 of 3". A click or a tap on the door or its tag (pick `door`) is `_rift_door_pressed`.
- **The hall** (round 12, DOOR_HALL): a boss's hall at the bottom of a mine stands its head in the middle (every other landing keeps it at the top right, `_set_head_right`, where it leaves the middle to the camp's signposts; a boss's hall has no camp), and with no bench under them its ways' tags may step down below the head when nothing else clears them (`MineStage.ways_may_drop`). The door's hall rests nearer the door and looks a little higher (`MineStage.rest_by_door`, `DOOR_HALL_EYE`/`DOOR_HALL_LOOK`, a touch higher still on the phone), so the door and the cage stand larger and lower and less floor is seen; its line stays, fitting under the head clear of the door, the cage and their tags.
- **Open**: the press is the party's word to go in, as the conquest sheet's Descend is (`_dig_into`). When the party goes, every screen in it plays the opening (`_sync_stage`, before the walk down; `view/run/rift_scene.gd`): the dock goes and the bars come in, the camera comes up the hall to frame the door centred at 70% of the room's height, each keystone leaves its socket on the strip as its drawing, flies to its recess (`unproject_position`), speeding up all the way, upright, and slams home already seated (round 12, K_NOTE12): driven into the stone and back, the kit's heavy `hit_slam` with the rock cracking under it, a camera kick and a held beat of 0.04 s (both left out with fewer flashes), dust and chips knocked from the recess (thinned with fewer flashes), a shockwave and a flash in its mine's color; then its channel's light runs to the medallion; the medallion lights, the leaves grind apart with dust and the Rift's light and motes, a flash, THE RIFT IS OPEN over a band with the three keystones, and the camera pushes into the light as the walk begins. About 6.3 s. The strip and the "On into" toast keep to the hall until the party is through (`_rift_held`).
- **Sealed**: the press plays the refusal for whoever pressed it alone; nothing is sent and the run does not change (the parent's ruling, December 9, 2026). The keystones carried slam home the same way; each recess whose keystone the party lacks flashes coral and stays empty; the channels stall short of the medallion and flicker out; the door shudders and drops dust; SEALED is stamped over it with a line under it ("One keystone short: the Prism Keystone stayed in its rock. The run is won all the same. Ride the lift home."); the keystones fly home and the camera comes back down the hall. About 6.3 s. The hall's line says "The run is won. The Rift's door is sealed, one keystone short: ride the lift home." (`rooms.sealed_line`), no longer that there is nowhere further down.
- **Skip**: a click, a tap or Space lands on the last frame at once (every frame is a function of the scene's clock, `seek`; its sounds and bursts are beats that a skip never plays), as the lift ride's `skip_end` does. Each player skips on their own screen. Fewer flashes keeps the white flashes and the shake small; a hurried clock leaves the room's bursts out.
- **Care**: no particles of its own (the fight's kit fires its bursts, materials already kept); its glow materials are the mouth's own kind; the keystones' material is the kind the medallion's mark already draws with; the overlay frees itself as it ends; a sealed door is put back at rest, an open one goes with the room.
- `tests/test_render.gd` builds the door and plays both scenes over a camera of its own; `tests/test_fit.gd` and `tests/test_fit_phone.gd` press it (sealed: nothing sent, the run unchanged; open: the party's word) and fit the scene's words; `build/riftdoor/shoot.sh` takes the stills and the films.

**Still open.** Whether a sealed win should still open the Rift and raise the Hazard ladder in the profile (it does today; see the conquest sheet above). Finale's entry in the forecast (`DeepBattle.forecast` returns one; nothing shows it yet). Balance with the laws on, and with the key rock's price in every mine, is untested: the balance runs have not been played since the switch went on. Profile or ledger records of keystones.
