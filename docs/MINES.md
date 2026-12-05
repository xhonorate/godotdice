# The mines

> **November 30, 2026: a branching run is under review** (the Quarry, then two mines chosen at forks, then the Rift; mines tuned by their place in the run). See docs/RUN_SHAPE.md. Until it is built, this file describes the game as it is.

Seven mines lie one under another below the workshop, and each is harder, deeper and richer than the one above it. The Quarry is open from the start; every other mine is sealed until the party beats the final boss at the bottom of the mine above it. Below the Geode is the Rift, which has no bottom.

Everything here is data in `content/deep_cut.json` under `mines`, read by `sim/forge.gd` (stones), `sim/descent.gd` (the shaft, the bosses, pushing on), `sim/profile.gd` (unlocks) and `view/battle/biomes.gd` (how each stretch looks).

## The ladder

| #   | Mine                                                       | Depth   | Wardens | Final boss | Usual carats      | Cap                    | Luck | Creature health / damage                          | Lapidary met here      |
| --- | ---------------------------------------------------------- | ------- | ------- | ---------- | ----------------- | ---------------------- | ---- | ------------------------------------------------- | ---------------------- |
| I   | The Quarry                                                 | 16      | 8, 12   | 16         | ≤ 5               | 7                      | −1   | ×1 / ×1                                           | (Ardor is the starter) |
| II  | The Seeps                                                  | 20      | 8, 16   | 20         | ≤ 6               | 9                      | 0    | ×1.8 / ×1.3                                       | Vesper                 |
| III | The Glass Veins                                            | 24      | 8, 16   | 24         | ≤ 8               | 11                     | +1   | ×3.2 / ×1.7                                       | Cadence                |
| IV  | The Warrens                                                | 24      | 8, 16   | 24         | ≤ 9               | 13                     | +2   | ×5.8 / ×2.2                                       | Rue                    |
| V   | The Furnace                                                | 28      | 12, 20  | 28         | ≤ 11              | 15                     | +3   | ×10.5 / ×2.85                                     | Puck                   |
| VI  | The Hollow (key `GEODE`; the Geode until October 12, 2026) | 32      | 12, 24  | 32         | ≤ 12              | 17                     | +4   | ×19 / ×3.7                                        | Florin                 |
| ∞   | The Rift                                                   | endless | every 8 | —          | ≤ 13, +1 a Warden | 17, +1 a Warden, to 24 | +5   | ×34, doubling every 8 floors / ×4.8, +15% every 8 | —                      |

Landings still come every fourth floor and still wander a floor either way, Wardens with them; the bottom floor never moves. Every mine has its own two Wardens and its own final boss (see [the Bestiary](BESTIARY.md)); the Rift's are the bosses above it, remembered, with the Infinite Void every fifth. Since November 18, 2026 a mine's final boss has to be beaten more than once (two phases, three for the Hollow Crown and the Infinite Void), and the Rift also remembers the ten smaller Wardens of the first five mines, one at each landing halfway between two of its bosses (floors 4, 12, 20 and so on). See [the Bestiary](BESTIARY.md), section 16.

## Creatures: who lives where

| Mine        | Its own creatures                                                                                               | Bled in from above                          | Wardens                                                                                                                         | Final boss                    |
| ----------- | --------------------------------------------------------------------------------------------------------------- | ------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- | ----------------------------- |
| Quarry      | Cave Tick, Silt Slime, Magpie, Lantern Moth, Rail Rat, Quartz Golem, Clouder, Pit Mole, Vein Wraith, Glass Wyrm | —                                           | the Foreman, the Mirror Regent                                                                                                  | the Drill                     |
| Seeps       | Seep Eel, Drowned Miner, Lamprey Knot, Cave Crayfish                                                            | Cave Tick, Silt Slime, Clouder, Vein Wraith | the Lock-Keeper, the Drowned Choir                                                                                              | the Undertow                  |
| Glass Veins | Echo Sprite, Glint Magpie, Will-o’-Wisp, Prism Golem, Refractor, Shard Wyrm                                     | Seep Eel, Drowned Miner, Lamprey Knot       | the Glazier, the Kaleidoscope                                                                                                   | the Prismarch and its Prisms  |
| Warrens     | Spore Slime, Mycel Weaver, Puffball, Cap Shambler, Mycel Wraith, Root Horror                                    | Echo Sprite, Prism Golem                    | the Gardener, the Spore Mother                                                                                                  | the Heartrot and its Tendrils |
| Furnace     | Forge Imp, Salamander, Slag Hound, Fire Tick, Ember Crawler, Cinder Moth                                        | Mycel Weaver, Root Horror, Cap Shambler     | the Smelter, the Anvil Knight                                                                                                   | the Kiln Wyrm                 |
| Hollow      | Croupier Crab, Gilded Magpie, Geode Golem, Hoard Mimic, Amethyst Wyrm, Crystal Hydra                            | Salamander, Slag Hound, Forge Imp, Ember Crawler | the Assayer, the Collector                                                                                                      | the Hollow Crown              |
| Rift        | Void Echo (anything from the first four mines), Null Shade, Riftling Swarm, Entropy Eye, Rift Shifter, Collapsar                        | through the Void Echo                       | the Remembered: the Drill, the Undertow, the Prismarch, the Heartrot, the Kiln Wyrm, round again; every fifth the Infinite Void | —                             |

A variant (a Fire Tick for the Cave Tick) never stands within one mine of the creature it is based on, or of another variant of it; `tests/test_bestiary.gd` holds the bands to that. Since October 25, 2026 a mine's bleed-ins are natives of the mine directly above it only (the Clouder used to turn up in six mines); see [the Bestiary](BESTIARY.md), section 9.

## Stones: the carat band

Every mine writes a band, `carat: {soft, cap}`. Luck still raises the average carat (mine, depth, elites, Sparkle, hoards, wells), but the average levels off just under `soft` however much luck is piled on; past `soft` each further carat holds only 35% of the time, and nothing comes out over `cap` (`DeepForge.carat_band`, `roll_carat`). In the Quarry an ordinary find near the bottom is over five carats about one time in a hundred, an elite drop on a full stack of Sparkle about one in twenty, and nothing ever weighs eight. The Rift's band climbs a carat with each Warden (`carat_per_warden`), up to 24.

Only the Crucible, the Prospector and the Grubstake move carat past a band, because each of them pays for it with something else.

A player's loadout moves the luck of every stone the mine gives them (October 29, 2026): +2 for every stone fewer than three on the rail at the shaft head, -2 for every stone more (`DeepDescent.loadout_luck`). The band still holds: travelling light in the Quarry reaches the band's top more often, and never past the cap.

Luck sources were trimmed alongside: an elite's stone is +3 luck (was +4, `elite_stone_luck`), a Sparkle stack is 0.08 a point (was 0.1), a Warden's hoard +5 (was +6).

## Skills: one batch per mine

Each mine's `batch` is the skills first found in its rock. A mine's pool is its own batch plus every batch above it, and its own batch comes up twice as often (`DeepForge.skill_pool`, `HOME_BATCH_WEIGHT`). A skill in no batch is in every pool, so a new skill is never unfindable while it waits to be placed; `tests/test_descent.gd` fails until every skill outside the opals has a home.

| Mine             | Style                                                | Batch                                                                                                                                                                                                                                                                      |
| ---------------- | ---------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Quarry (33)      | the basics of every lapidary's style, all six colors | Strike, Cleave, Crush, Spall, Ember, Crosscut · Guard, Shelter, Anchor, Tempo, Bulwark · Mend, Graft, Bloom · Venom, Hex, Mist · Tithe, Prospect · Glimmer, Mirror, Refract · Cascade, Lucky Seven, Tailings · Bash, Hardening, Tumble, Sediment, Placer, Gilding, Caltrop, Terrace |
| Seeps (10)       | one big die, hits, marks, holding your dice (Vesper) | Apex, Etch, Shatter, Facet · Lichen, Dividend, Flurry, Temper, Arsenic, Invert                                                                                                                                                                                             |
| Glass Veins (10) | straights, rerolls and Resonance (Cadence)           | Barrage, Fury, Aegis, Renewal, Dread, Gilded Armor, Prism · Lodestone, Crescendo, Spectrum                                                                                                                                                                                 |
| Warrens (10)     | low dice and poison (Rue)                            | Detonate, Siphon, Sap, Miasma, Curse, Polish · Confluence, Ferment, Contagion, Rattle                                                                                                                                                                                      |
| Furnace (10)     | Block and the forge (Puck)                           | Bind, Mortar, Thrive, Bastion, Enrich, Riposte · Bezel, Chainmail, Rebound, Hone                                                                                                                                                                                           |
| Hollow (10)      | pyrite, crowns and big totals (Florin)               | Jackpot, Double Down, Stake, Appraise, Overkill, Wager · Crest, Overturn, Wellspring, Hemlock                                                                                                                                                                              |
| Rift (8)         | blood, the Birthstone and rare hands                 | Lifeline · Grudge, Petrify, Birthright, Thirst, Bloodletting, Heartwood, Fortify                                                                                                                                                                                           |

The October 2026 regrouping (the 38 gems after the `·` in each row, Invert placed in the Seeps on October 24) keeps two rules: no mine's batch holds more than 10 skills, and every mine but the Quarry unlocks at least five colors. The Quarry takes what does not fit, so it grows instead. Pinfire, Contra Luz and Hydrophane are opals, found only in Warden hoards like every other opal. Terrace (November 19, 2026) went to the Quarry, since the Glass Veins batch was full.

## Lapidaries

A lapidary belongs to a mine (`lapidary`) and joins the workshop when the final boss of the mine above it falls, which is also what unseals their mine; unlocking them brings their five dice into the bowl, as before. The boss counts whether or not the party gets out alive. (Until October 2026 they were met at their own mine’s first Warden; a profile that beat a boss under the old rule is given the lapidary on load.) Ardor is the starter and the Quarry has no lapidary of its own.

## Pushing on, or starting deeper

The final boss's hall is the one hall with a cage in it. After its hoard the party either rides up (the run ends conquered) or pushes on into the top of the next mine with everything it carries (`DeepDescent._push_on`):

- the rail, the haul, the purse and the wounds all come along, and nothing is banked: a fall loses both mines' finds;
- the new mine's depth starts again at 1, but its creatures are bred `chain_heat` (2) floors deeper for every mine pushed through (`heat`, read as the battle's `threat`);
- the winch counts every floor since the workshop (`carried`), so the lift home from the second mine costs the first mine's floors too;
- the run writes a record for every mine it went through (`results.mines`), and each one's boss unlocks the mine below and its lapidary as usual.

~~A party that starts in a deeper mine instead gets what the way down would have given it: every socket filled from the vault (`loadout_sockets`, 3 in the Quarry, all of them below) and a purse (`start_pyrite`).~~ Revised (October 7, 2026, [GOLD.md](GOLD.md)): in every mine a lapidary goes down with the sockets they have opened filled from the vault: the first three, and any bought since with gold (`socket_unlock_gold`). A party that starts below the Quarry pays a fare (`fare_gold`, half the purse) and is handed a purse (`start_pyrite`) and, at the shaft head, a pick of three temporary stones for every socket still shut. Temporary stones are fragile: they cannot be kept, sold, turned in or thrown down a well, and they are gone when the run ends. A Quarry run, and a party pushing on into the next mine, gets none.

## Harder, mine by mine

Each mine multiplies its creatures' health and damage (`hp_mult`, `damage_mult`) on top of the old per-depth scaling, and fights and elites take up more of every stretch (`chambers`): from 48 fights and 12 elites in the Quarry to 62 and 22 in the Geode, 65 and 25 in the Rift. The Rift keeps compounding (`growth`): since the difficulty pass of December 2026 (docs/RUN_SHAPE.md), health ×2.2 and damage ×1.4 for every eight floors, each span 10% steeper than the last, and 5% more of every creature blow gets past Block every eight floors.

The numbers are a first guess at "a party that just beat one mine dies at the first or second Warden of the next until it gears up". They need a balance pass with the bot over real loadouts.

## How each mine looks

Each mine lists three biomes in `biomes`, one per stretch: the base biome to its first Warden, then a deeper variant past each Warden (`view/battle/biomes.gd` `VARIANTS`, a base biome with only its differences written). Every room builds by its `family`, the base biome it deepens.

| Mine        | First stretch                                                                      | Past the first Warden | Past the second     |
| ----------- | ---------------------------------------------------------------------------------- | --------------------- | ------------------- |
| Quarry      | The Upper Galleries                                                                | The Lower Workings    | The Quartz Cut      |
| Seeps       | The Seeps                                                                          | The Flooded Drifts    | The Black Sump      |
| Glass Veins | The Crystal Veins                                                                  | The Prism Halls       | The Black Glass     |
| Warrens     | The Mycelium                                                                       | The Bloom             | The Rot             |
| Furnace     | The Magma Seam                                                                     | The Ember Crystals    | The Lavafalls       |
| Hollow      | The Hollow Heart                                                                   | The Gilded Vault      | The Amethyst Throat |
| Rift        | The Rift, The Shattered Deep and The Echoing Deep, turning over every eight floors |

`tools/biome_gallery.gd` shoots every stretch of every mine.

## The map

The workshop's map is a cross-section of the earth with one stratum per mine, shallowest first. One shaft runs down through every stratum the player has opened and stops at rubble and a lock. An open stratum shows its depth track (a crown at each Warden and at the boss, gold once beaten), its carats and its lapidary; the expedition panel beside it adds the skills first found there and, for a deeper mine, what a run started there brings down.

## Past the Rift

Reaching the Rift unlocks the Hazard ladder: twenty cumulative tiers, each with its own map from the Quarry down and heavier stones. See [HAZARDS.md](HAZARDS.md).

## Not done yet

- A balance pass with the bot on the health and damage multipliers, the start purses, `chain_heat`, and the new creatures' health and threat (the Bestiary's numbers are the page's, untested against real loadouts).
- Opals by mine: every hoard still draws from all of them.
