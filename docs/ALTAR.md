# The Altar and the Transcendent gems

A rare chamber where a player gives up five gems for one better one, and the only place a **Transcendent** gem can come from. Designed and approved on the review page https://claude.ai/artifact/RUrLPLRdFtSK3u5KHBb4Tv (two rounds), built October 10, 2026.

Nothing in the game explains the recipes. The circle lights for a set it knows and stays cold for anything else.

## The room

| | |
| --- | --- |
| **Where** | Chamber kind `altar`, map weight 2 in every mine (about one stretch in eight). Never in a mine's first stretch, never two in one stretch (`DeepDescent._chart`). Its mouth glints "strange". |
| **What goes on it** | Appraised gems from the bag or the rail. Never a raw stone, a Birthstone, a temporary stone, a gem that can't leave its socket, or a Transcendent (`DeepAltar.refusal`). |
| **Vault copies** | A gem the rail brought from the Vault can be offered, and the Vault loses that stone for good. The run records it in `vault_spent`, and `DeepProfile.apply_result` removes it. |
| **Flow** | The five sockets are the screen's own until the crystal is pressed (`descent_screen._altar_slots`). The `altar` command takes five stone ids; `altar_leave` walks on. Each player makes one thing at most. The room closes only when everyone has walked on, so the ritual is never cut short. |
| **Party** | Everyone has their own circle. Everyone sees the circle take the five, and a Transcendent's reveal is shown to the whole party. |

## What the circle makes

Tried in order; the first rule that fits wins (`DeepAltar.recipe_for`).

1. **A Transcendent's own recipe**: five different skills that all wake on the trigger its `altar.trigger` names (any five different pair gems make Gemini), or, for the two opal Transcendents, five different skills from its `altar.from` list. Trigger recipes since November 18, 2026; before that each named five to seven gems. A Birthstone-only skill never counts (`DeepAltar.trigger_gems`).
2. **Five gems of one of the six colors**, repeats allowed: that color's Seam.
3. **Five gems of five different colors**, Opal counting as one: a random ordinary opal. Never a Transcendent.

A gem's color here is its skill's own; a Zoning inclusion doesn't change it.

| Transcendent | Made from | Cut | What it does |
| --- | --- | --- | --- |
| Rainbow Seam | any five different Seams | cabochon | Every gem that has already fired this turn fires again. |
| Procession | any five different straight gems | kite | By the top of the straight: damage, Block, healing, Poison and Pyrite, each a share of it. Flawless: a straight of five plays all of it twice. |
| Black Opal | Pinfire, Doublet, Matrix, Echo, Prelude (Pinfire took Fire Opal's place in October 2026) | cabochon | At the start of each fight absorbs a random read gem from the bag (destroyed); when it fires, every absorbed skill fires too, if the dice suit it. Reset when the run ends. Flawless: gains 1 carat for the run for each gem it absorbs. |
| Quintessence | any five different three-of-a-kind gems | pentagon | On five of a kind: 5 damage, 5 Block, 5 healing, 5 Pyrite, then +5 carats to itself for the fight. Flawless: +5 to every other gem too. |
| Gemini | any five different pair gems | hourglass | For each pair in the hand (four or five alike and a full house are two; phantom dice count), one gem beside it fires: before, then after, in turn. Never an opal or another Transcendent. Flawless: neighbours sharing a color fire one more time. |
| Certainty | any five different any-hand gems | keystone | Every gem after it fires this turn whatever the dice show (opals still need Resonance). Flawless: the gems it forces read the highest die for every number they ask for. |
| Zenith | any five different gems that want a high die (`"trigger": "at_least"`: Apex, Bash, Facet, Gilding, Hex, Refract, Temper, Thrive; was `high_pct_at_least` until R12, December 1, 2026, when the high-roll five moved to `at_least`) | crown | For each die in the high half of its size: the face it shows rises 1 for the fight (`ratchet`, step 1), then deals damage equal to it (`high_sum` + `high_dice`). Activation: high roll 95 / 90 / 85 / 80 / 70. Flawless: the faces stay raised for the run. |
| Nadir | any five different low-die gems | plumb | For each die in the low half: 5 Block, then the face sinks 1 for the fight (`ratchet`, step -1); a face already at 1 deals 10 damage instead. Activation: a die at 1 / 2 / 3 / 4 / 5 or less. Flawless: the faces stay lowered for the run. |
| Mosaic | any five different all-different gems | hexagram | For each different value, a random one of damage, Block, Poison, heal, Pyrite or Resonance (`mosaic`), 1x, 2x, 3x and on; the numbers by Cut are in its `table` (damage 6-10, Block 4-8, Poison 2-4, heal 3-5, Pyrite 2-4, Resonance 1-2), all but Resonance swelling with carat. Activation 5 / 4 / 4 / 3 / 3 different values. Flawless: 1x, 3x, 5x, 7x, 9x. |
| Syzygy | any five different two-pair gems | twin rhomb | Damage equal to the two pairs' values multiplied together. Activation: two pair, both at least 5 / 4 / 3 / 2 / 1. Flawless: that much Block too. |
| Equinox | any five different odd or even gems (`"trigger": ["even", "odd"]`) | leaf | For the rest of the turn every die counts as both odd and even to the gems after it (`both_parities`, `unit.parity_both`). Activation: a new trigger, `balanced`, odd and even dice no more than 1 / 2 / 3 / 4 / 5 apart. Flawless: those gems count every die twice. |

Every Transcendent's trigger recipe takes five or more gems; `tests/test_altar.gd` checks it for every one, so a gem's trigger change cannot quietly leave a recipe empty.

To make the recipes span five colors, two pairs of existing gems traded triggers: Bastion ↔ Lifeline (three of a kind / full house) and Mortar ↔ Miasma (even dice / any hand). Miasma now counts the even dice among the 1–5 highest it reads, by Cut, so its Cut still matters; at Perfect it plays exactly as before.

## The new gem

Carat, Cut and Clarity are each the average of the five, raised by a random 20–30% (`altar_raise_pct`) and nudged: Carat by up to 1 (`altar_carat_nudge`), Cut and Clarity a grade either way 17% of the time (`altar_nudge_pct`). Cut and Clarity are averaged as grades counted from one. Inclusion slots are filled from what the five carried first, skipping a Zoning of a color the new gem already is, then from the rock.

## Every color at once

Since November 18, 2026 (owner) every Transcendent that is not an opal counts as all six colors: Gemini, Certainty, Procession and Quintessence list `RED, BLUE, GREEN, VIOLET, GOLD, WHITE`, so each lights any colored socket and wears all six bands. `DeepRules` refuses a non-opal Transcendent that leaves a color out. Rainbow Seam and Black Opal stay opals.

## Keeping Transcendents secret

Rarity `TRANSCENDENT`, roll weight 0, value 16. No pool holds one (`DeepForge.skill_pool`, `opal_pool`), so no vein, hoard, well, merchant, commission or random opal can produce one. The Vault doesn't list or count a Transcendent until the player has made one (`DeepProfile.knows`, `profile.transcended`); then it gets a Transcendent filter and sits after every color.

**Out of every copy's reach (owner, November 17, 2026).** A Transcendent counts as an opal for the gems that copy or replay: no Seam, Matrix or Rainbow Seam replays one, no Echo copies one, no Doublet wears one and no Gemini fires one (`DeepStone.out_of_reach`, `DeepBattle.repeatable`). The rail and the loadout mark it the way they mark an opal (`DeepBattle.opal_blocks`). A Birthstone still reaches it.

**The second five (November 18, 2026).** Zenith, Nadir, Mosaic, Syzygy and Equinox were reviewed over three rounds on https://claude.ai/artifact/8vtE8r7o6YnqUDqCyVrcGz (marks in db `transcend1`..`transcend3`) and built the same day. Zenith and Nadir mirror each other; Mosaic is the owner's design. A recipe's `trigger` may be a list (Equinox's), since neither odd nor even has five gems of its own.

## Calls made while building, worth revisiting

- **Exact counts.** Gemini's fires, Certainty's forcing, Black Opal's absorbed skills and Quintessence's +5 carats don't scale with carat, as specified. The test that every effect answers to weight exempts these four (`tests/test_stones.gd`). Carat still scales everything else the gems do.
- **Certainty's Cut does nothing**, by design ("any hand", "every gem after it"). The test that every Cut step differs exempts it.
- **Black Opal's absorbed skills** need their own trigger met, reading the hand at the Black Opal's own carat, cut and clarity.
- **The two unspecified Flawless lines** (Black Opal; Quintessence: +5 carats to every other gem) were chosen during the build. Black Opal's first absorbed two gems; since November 6, 2026 it gains 1 carat for the run for each gem it absorbs.

## Where it lives

`sim/altar.gd` (recipes and rolls), `sim/descent.gd` (the room, Black Opal's absorbing), `sim/battle.gd` (the new effects), `view/battle/altar.gd` (the 3D altar and the ritual), `view/run/descent_screen.gd` (`_show_altar`), `view/gems/motes.gd` (the ring every Transcendent carries), `tests/test_altar.gd`. The balance browser's JS sim mirrors the battle side (`tools/data-browser/js/sim`).
