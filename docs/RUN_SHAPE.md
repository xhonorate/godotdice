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

**Rules** (sim/descent.gd, section "the run's shape"): `branching(state)` (every new run sets `shape: "branch"`; a save from before keeps the old chain), `run_slot`, `slot_tuning` (content constant `run_slots`), `shaped_mine` (laid over `mine_of`: the slot's length, Warden depths, creature strength, carats, luck and purses; bands stretched to the length; the run's gem pool in `skills`; the Rift's Wardens), `fork_offers` (two unvisited middle mines drawn from the run's seed; the Rift alone after the third), `run_won`. In a boss's hall the way down names its mine (`choose` / `descend` / `via`); a party takes the majority, a tie is tossed (`_fork_choice`). The cage up from the third boss's hall is free. Fights (`DeepForge.encounter`, mirrored in tools/data-browser/js/sim/forge.js): at most `fight_kinds` (2) kinds, up to `pack_most` (3) creatures; a third of ordinary fights are brutes (`brute_pct`, `brute_hp` 2.2, `brute_damage` 1.2: one creature or two of a kind). The merchant: `_stall_pools(..., owned_too)` and no two of one gem on a counter. Deep starts: no longer set (the DeepBoons deep cards are left in place; since December 7, 2026 three of them are dealt in the Quarry's own hand, docs/DEEP_START.md §7). Profile: `grant_conquest(..., slot)` opens the Rift after the third mine; delvers by `bosses_beaten` / `bosses_to_meet`; run history keeps the `route`.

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

R8 was approved with a note: "rethink this unlocking process later on". For now each different mine boss beaten (on any tier) brings the next delver in unlock order (`DeepProfile.bosses_to_meet`, `bosses_beaten`). Before, each mine's boss brought the delver of the mine below it, which no longer means anything when the mine below is chosen.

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
- **Pictures**: `build/conquest_shot.gd -- first|later|rift|party|pick2|read out.png` (with `DEEPCUT_FORM=phone PHONE_SIZE=1440x664` for the phone), `build/runshape/fork_shots.sh`. Mockups and the review kit: `build/nextmine/` (the approved boards in `R4_V1/`).

## Review

The review page: https://claude.ai/artifact/5Jx1HJC9G17Nkd2i71FaQr (screens S1-S5 desktop and phone, rules R1-R13), owner marks in its db collection `runshape1`. Its source and the mockup renderer are in `build/runshape/page/` (`python shot.py` renders every screen at native size into `shots/`).

## R12 round 3 (December 1, 2026)

- **Prism** (approved, with the owner's activation): "Adds 1 Resonance for each different number your dice show." It now wakes like the other all-different gems, on at least 5 / 4 / 3 / 2 / 1 different values by Cut (`distinct`), and pays the `distinct` term. Its Flawless line is unchanged. It moves from Certainty's recipe (now 6 gems) to Mosaic's (now 8).
- **Birthright** stays as it is: it already only pays when the dice meet one of the Birthstone's own tiers, which was the proposal.
- **Bash, Hex, Gilding, Refract, Facet**: the ladder applies to just these five (owner's answer to "all 6").
- **Transcendent recipes in a branching run**: left as they are (owner). Only Gemini and Equinox can always be made from a run's own finds; the rest need the right route, the Vault or the Rift.
