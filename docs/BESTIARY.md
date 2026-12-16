# The Bestiary: creatures for every mine, and the mechanics they fight with

October 2, 2026, revised October 5. Built from the owner's bestiary page (the claude.ai artifact
"Deep Cut Bestiary": 53 creature cards and 16 mechanic cards). The page saves a verdict and a
note on every card in its database (collection `verdicts`); the first build read the cards but
not those, so it was the page as first proposed. This revision applies all 69 verdicts: 28
approved (one, the Mycel Wraith, with new dice), 36 changed as the notes asked, and 5 turned
down and taken out. §7 lists
every one. Where a note left a rule open, §5 says what was chosen and why; each of those is a
question for the owner.

Everything here is data in `content/deep_cut.json` and rules in `sim/`. The browser at
`tools/data-browser` mirrors it (`node tools/data-browser/server.mjs`), and
`tests/test_bestiary.gd` exercises every mechanic through real battle steps.

## 1. What a creature is now

A creature entry gained five things:

- **`traits`**: a dictionary of what it is, as opposed to what it rolls for. The old single
  `gimmick` string is read as one of these, so the Quarry's creatures are unchanged. A phase
  may carry its own `traits`, which override the base ones while that phase holds (a value of
  `0` or `false` takes a trait away: the Drill stops rolling your dice for you once it is hurt).
  `DeepCreatures.traits_for(enemy)` is the one place that merges them. The full list is
  `DeepContent.TRAITS`.
- **`escorts`**: creatures that walk in beside it (the Prismarch's two Prisms, the Heartrot's
  two Tendrils). They are ordinary creatures with `summon_only: true`, never found in a band.
  A creature that summons one of its own escorts (the Heartrot growing a Tendril) adds it to
  them.
- **`echo`**: `{mines: [...]}`. The creature is a copy of a random ordinary creature from those
  mines' bands: health, dice, moves, phases and traits are the original's, scaled for the
  mine it is met in; only its name says what it is (the Void Echo).
- **`gems`**: skills it walks in holding as gems of its own (the Collector's Strike and Bulwark).
  They sit with any gems it takes, and nobody gets them back when it dies.
- Moves may carry **`once: true`** (it fires once a fight and is then shown SPENT) and a trigger
  may name **`die: n`**, the one die an ordinary move reads.

A creature may also start with **no dice** if a move that opens its action grows its first
one (the Infinite Void).

### Triggers read from the action

Six trigger kinds read the fight rather than a die, and each fires at most once an action:

| Kind                        | Fires                                                                                                                                                                 |
| --------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `each_turn`                 | on the first die of every action                                                                                                                                      |
| `every_nth_turn` (amount n) | on the first die of the n-th, 2n-th… action; the table and the chips show "in N actions"                                                                              |
| `emerge`                    | on the first die of the action after it burrowed                                                                                                                      |
| `action_begin`              | as its action opens, before any die is thrown (shown "As each action opens")                                                                                          |
| `on_death`                  | never during an action: when the creature dies, with the creature as the source (shown ON DEATH)                                                                      |
| `hp_below` (amount n)       | never during an action: once, the moment its health first falls to n% of its most, from a blow or from poison or burning (shown ON DEATH-style as latent, then SPENT) |

Creature moves on a die read that die alone, so `crowns`, `value`, `at_least`, `odd`, `even`
and `high_pct_at_least` (51 is "a high roll: over half its die") fire on every die that
qualifies. Combinations (`pair`, `triple`…) read the whole hand and fire once an action.

### Effects

New creature-only effect kinds (`DeepRules.CREATURE_KINDS`; a stone may not use them):
`summon`, `purge`, `burrow`, `festering`, `scorched`, `burn`, `strength`, `die_lock`,
`steal_gold`, `empower_next`, `rally`, `grow_die`, `swell`, `hold_gem`, `bury_socket`,
`exhibit`, `charge`, `reflect`, `mirror`, `absorb_color`, `blank_face`, `roll_again` and
`end_action`. Damage may carry `piercing` (ignores block), `split_party` (divided across the
living party, rounded up) or, from a creature, `flat` (its own number and its Strength,
without the mine's multiplier or the depth bonus); a creature's `spread` deals its hits round
the party one at a time. New targets pick one player: `hero_least_block`, `hero_most_hp`,
`hero_most_gold`, `hero_top_damage` (whoever hurt it most this turn), `hero_top_dealt`
(whoever dealt the most last turn), `hero_marked` (every Marked player), and `allies_other`
(every other creature). New terms: `party_richest` (the richest player's pyrite) and
`strength` (its own Strength).

The elites' dice spoils gained picks and a lifetime. `downgrade_die` may take `pick: "all"`;
`grind_die` may take `pick: "showing"` (the face every die lies on); `break_die` and
`break_gem` may be `permanent` (gone for the rest of the fight rather than until next turn);
`grind_die` that is `permanent` is for good. **Everything a creature does to a die for the
fight is undone when the fight is**: `DeepBattle.dice_after_fight` gives the bowl back as it
came in, and the descent settles a fight with it. Before this a shrunk or ground die stayed
that way for the run, whatever the card said.

`steal_gold` gained `hurt` (each player is hit for what was taken from them), `hold_gem`
gained `pick: "usable"`, `dice_upgrade` gained `cap` (a die shape it stops at), and `cleanse`
now clears Burn, Festering, Scorched and bound dice too.

A creature's hostile effect is still turned on the whole party, unless it names one player or
itself (a Croupier Crab stuns itself on a 1). A creature's own Ward never turns away what it
does to itself.

## 2. The mechanics, as built

| Mechanic             | Built as                                                                                                                                                                                                                                                                                                             | Where                                   |
| -------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------- |
| Festering            | status on players: healing received is halved; counts down 1 at the tick (a fresh enemy application survives the tick that follows it)                                                                                                                                                                               | `_heal`                                 |
| Scorched             | status: block gained is halved, rounded up; counts down 1 a turn                                                                                                                                                                                                                                                     | `_apply_one` "block"                    |
| Burn                 | status: at the tick, after poison, it hurts for its stacks like poison, but block soaks it first; then it loses one stack                                                                                                                                                                                            | `_burn_tick`                            |
| Strength             | status on a creature: a point more on every blow it deals, for the fight. A split twin does not inherit it                                                                                                                                                                                                           | `resolved_move`, `display_moves`        |
| Piercing             | `piercing: true` on a damage effect: block is not touched                                                                                                                                                                                                                                                            | `_damage`                               |
| Steadfast            | trait: Stun, Bound (die_steal), Clouded and Dread applications are halved (rounded up, at least 1); after an action lost to Stun the next Stun is resisted until it has acted                                                                                                                                        | `_apply_one`, `enemy_begin`             |
| Purge                | effect: sheds that percent of its own poison (100 for most, 50 for a boss)                                                                                                                                                                                                                                           | `_apply_one`                            |
| Summon               | effect: that many of the named creature join beside it, bred to the same depth, acting from the next turn; `max_creatures` (4) standing at most                                                                                                                                                                      | `DeepBattle.summon`                     |
| Burrow               | effect: it ends its action and cannot be targeted until its next action; gems aimed at it hit another creature, gems that hit every creature miss it; it emerges as it next acts                                                                                                                                     | `_targets`, `enemy_roll`, `enemy_begin` |
| Sturdy (was Bedrock) | trait: no single hit's HP loss exceeds that percent of its max HP (`capped` on the hit)                                                                                                                                                                                                                              | `_damage`                               |
| Backlash             | trait: while it lives, every gem that fires costs its owner 1 HP, wherever it sits on the rail, never the last                                                                                                                                                                                                       | `resolve_gem`                           |
| Flee                 | trait: after that many actions it leaves (`fled`, HP 0); what it stole goes with it. A countdown chip on its plate says how many actions it has left                                                                                                                                                                 | `enemy_roll`                            |
| Echo                 | `echo` on the creature, see §1                                                                                                                                                                                                                                                                                       | `DeepCreatures.make`                    |
| On death             | `on_death` moves, see §1                                                                                                                                                                                                                                                                                             | `_on_enemy_death`                       |
| Refract              | effect `reflect`: until its next action, that percent of every blow it takes goes back at every living player (Prism Golem, 50)                                                                                                                                                                                      | `_damage`                               |
| Mirror               | effect `mirror`: the next blow on it goes back whole at whoever threw it, and it takes nothing; it waits until a blow comes (Echo Sprite)                                                                                                                                                                            | `_damage`                               |
| Drinking a color     | effect `absorb_color`: until its next action, gems of that color do it no damage, and the block, healing, Retain, Regeneration, Ward, Spikes or most health they would give their owner goes to it instead (the Kaleidoscope; a pair drinks a second color, `add`)                                                   | `_damage`, `_apply`                     |
| Splits               | the Silt Slime's trait, now also a Remembered trait; a split never takes the room past four creatures                                                                                                                                                                                                                | `_damage`                               |
| Carat cap            | trait `carat_cap`: while it stands no gem counts for more than that many carats (the Assayer, 5)                                                                                                                                                                                                                     | `rail_context`, `DeepStone.effective`   |
| Dampened Resonance   | trait `resonance_damp`: gems ring for that percent less; the remainder carries, so two gems at half still make one (the Null Shade, 50)                                                                                                                                                                              | `resolve_gem`                           |
| Feeds on color       | trait `color_strength`: it gains 1 Strength the first time it sees each color of gem fire (the Refractor)                                                                                                                                                                                                            | `resolve_gem`                           |
| Charge               | effect: a blow wound up over actions and let go. `guard_pct` takes that much less meanwhile; `store` lets go exactly what it was dealt; `cancel_pct` breaks it when that share of its health is lost (no creature uses that now)                                                                                     | `_tick_charge`, `_damage`               |
| Exhibit              | effect: every gem it holds fires as its own move, read against its dice at the gem's Cut and one carat, through the mine's multiplier like any blow; what a gem does to "the enemy" lands on the party, what it does for its owner the creature keeps. Gems that only work the hand, rail or purse do nothing for it | `DeepCreatures.gem_effects`             |
| Grow and throw again | `dice_upgrade` with `cap` grows its dice a size; `roll_again` throws the die once more this action (three more at most); `end_action` stops its action                                                                                                                                                               | `enemy_roll`, `_apply_one`              |
| Fight-only dice      | see §1                                                                                                                                                                                                                                                                                                               | `_spoil`, `dice_after_fight`            |

**Taken out, as the owner asked:** Adapt (and the Remembered's adapting aura), Corroded,
Invert and Unmake. Their effect kinds, statuses, chips and words are gone from the rules, the
view and the browser.

## 3. The mines

Every mine has its own two Wardens and its own final boss; the Foreman, the Mirror Regent and
the Drill are the Quarry's. A variant never appears within one mine of the creature it is based
on, or of another variant of it (`tests/test_bestiary.gd` checks this against the bands).

| Mine        | New creatures                                                                        | Wardens                            | Boss                               |
| ----------- | ------------------------------------------------------------------------------------ | ---------------------------------- | ---------------------------------- |
| Quarry      | Rail Rat, Pit Mole                                                                   | the Foreman, the Mirror Regent     | the Drill, rebuilt                 |
| Seeps       | Seep Eel, Drowned Miner, Lamprey Knot, Cave Crayfish                                 | the Lock-Keeper, the Drowned Choir | the Undertow                       |
| Glass Veins | Prism Golem, Shard Wyrm, Glint Magpie, Will-o’-Wisp, Echo Sprite, Refractor          | the Glazier, the Kaleidoscope      | the Prismarch (with two Prisms)    |
| Warrens     | Spore Slime, Mycel Wraith, Cap Shambler, Mycel Weaver, Puffball, Root Horror         | the Gardener, the Spore Mother     | the Heartrot (with two Tendrils)   |
| Furnace     | Fire Tick, Cinder Moth, Salamander, Slag Hound, Forge Imp, Ember Crawler             | the Smelter, the Anvil Knight      | the Kiln Wyrm                      |
| Geode       | Gilded Magpie, Geode Golem, Amethyst Wyrm, Hoard Mimic, Croupier Crab, Crystal Hydra | the Assayer, the Collector         | the Hollow Crown                   |
| Rift        | Void Echo, Null Shade, Riftling Swarm, Entropy Eye, Rift Shifter, Collapsar          | the Remembered (see below)         | none: it does not end              |

The Lens Beetle's places in the bands went to the mine's own creatures: the Refractor and Echo
Sprite in the Glass Veins, the Echo Sprite and Mycel Weaver in the Warrens, the Forge Imp in the
Furnace.

**The Rift's Wardens.** Every eighth floor a boss from above comes back as _the Remembered_:
the Drill, the Undertow, the Prismarch, the Heartrot, then the Kiln Wyrm, and round again, each
with one trait more picked by the seed: Steadfast, Sturdy 25%, or Splits. Every fifth Rift
Warden (floors 40, 80, 120…) is the Infinite Void instead (its content key is still
`THE_UNMADE`). The Hollow Crown is left out because the Geode is next to the Rift.
`mines.RIFT.wardens` is the cycle, `unmade` and `unmade_every` the exception;
`DeepDescent.warden_key` does the counting.

## 4. Presentation

- **Chips.** Every status and creature state has a chip with its sentence: Festering,
  Scorched, Burn, Dread and locked dice on a player; Burrowed, Drinking (the colors),
  Refracting, Mirror, Strength, Charging (with what it has stored), Empowered, Swollen, Holding
  gems (its own and those it took), Leaving (the Flee countdown), Echo, Escort, Remembered, and
  a countdown chip for every move that fires every so many actions. Every trait is a chip too
  (`EffectChips.TRAITS`); a Flee shows as its countdown only.
- **The moves table** names every kind, marks ON DEATH and SPENT rows, says "in N actions"
  beside a periodic move, and reads the creature's traits out as a row of pills with their
  sentences on hover. A table with more than four moves, or more than six effects between
  them, is read densely so it still leaves the battle and the dock in view.
- **In the room**: a burrowing creature sinks under the floor and erupts back with rubble; a
  creature drinking a color wears a halo in that color, and one refracting or holding a
  mirror wears a pale one; a mirrored blow is beamed back at its thrower; a drunk blow says so;
  a charging creature pulses brighter; a summoned creature arrives in a flash and a ring; a
  fleeing one flies off in a shower of the pyrite it took; a dying Puffball bursts; held gems
  are torn off the rail and fly to the creature; a creature's health falling past a mark plays
  what it does there; Sturdy, piercing, Backlash, Burn (and what block soaked of it), a Strength
  gained, a die thrown again and a stumble all say so where they land. A Void Echo is drawn as
  the creature it copies, violet and half there.
- **Models.** Variants reuse their base scene in their own colors (`CrystalCreature.VARIANTS`),
  and may name a core color and a size: the Geode Golem is now a grey shell split open on an
  amethyst heart, a size bigger than the violet Prism Golem; the Will-o’-Wisp is pink, not the
  Lantern Moth's blue. Every new creature has a scene baked by `tools/creature_bake.gd` from a
  data recipe in `tools/creature_recipes/<mine>.gd`. The Glazier (a glass spider with a diamond
  saw for a mouth), the Gardener (a great beetle with a garden on its back) and the Assayer (a
  faceless, horned shadow holding its scale) were redesigned as the owner asked, none of them
  human-shaped. `tools/creature_sheet.gd` photographs any set of them to one contact sheet. See
  `docs/CREATURE_SCENES.md`.
- **The Bestiary tab** (October 15, 2026) is the player's own record of all this. A run notes
  every creature the party meets (`DeepBestiary.met` as a fight opens, `settled` as it ends:
  called-in creatures met, the fallen slain, a lost fight counted once against each kind still
  standing) in `state.bestiary`, and `DeepProfile.apply_result` adds it to the profile's
  `bestiary` (met, slain, fights lost, the mines it was met in and how deep, the day first
  met, and a "new" mark until it is looked at). The tab files every creature under the
  shallowest mine it turns up in (`DeepBestiary.in_mine`) and shows them all on one scrolling
  list banded like the map's strata (each mine's rock, its numeral, the shaft lit where it is
  open and locked where it is sealed), as baked portraits (unmet ones as shadows), with the
  picked one live on its plinth with its field notes (where it
  lives, read from the bands, Warden depths, bosses, escorts and summons) and its moves.
  Records start from the first run after it shipped; nothing was backfilled.

## 5. Readings where a note left a rule open

1. **Burn's decay.** "Similar to poison, but can be blocked by armour": it loses a stack a tick
   like poison, so Burn 12 left alone deals 12, 11, 10…; block soaks each round before health.
2. **Strength per blow.** "+damage on each attack" is read per damage effect, so a creature with
   several dice adds it on every die that hits. The Slag Hound's Howl gives every creature 1
   (the card's rally was 2 for one turn; 2 for the whole fight seemed too much); the Anvil
   Knight's Quench gives its odd roll, as written, which grows fast.
3. **Refract** sends back half of the health each blow took, at every player, until it acts
   again. **Mirror** sends a blow back at whoever threw it and waits for that blow, however
   long. The Echo Sprite's mirror throws back the whole blow at its thrower, not the party.
4. **The Kaleidoscope's drink** keeps the original rule that the color does it no damage, and
   adds that what a gem of that color gives its owner (block, healing, Retain, Regeneration,
   Ward, Spikes, most health) goes to it. Its Turn adds the party's most-used color it is not
   already drinking, until its next action.
5. **The Prismarch's charge** takes one action and comes every other action, so the party has a
   turn to hit it in full between charges. While it charges it takes half, and it throws back
   everything it was dealt (before the halving), through block. Its Lancet hits every player.
6. **The Gardener's Prune and the Glazier's Cut are for good** (the run): the notes say
   "permanently" and "PERMANENT". Everything else done to dice is for the fight: the Smelter's
   Melt, the Forge Imp's Heat Treat, the Entropy Eye's Unmake and the Infinite Void's dread.
7. **The Assayer's carat cap** caps the carat a gem counts as, inclusions and fight buffs
   included; its Tax hits each player for exactly what it took from them; Eat the Rich heals
   by the richest player's pyrite and grows its most health by as much.
8. **The Collector** takes one gem from the party per pair, the finest it can use (one whose
   effects hit the party or help it), or the finest of all if none can be used; never a rail's
   last gem. Its gems fire at one carat through the mine's multiplier, against its own dice:
   a stolen 20-carat gem would otherwise one-shot the party.
9. **The Hollow Crown.** "Stuns self (ends its turn and deals no damage)" is built as exactly
   that: a 1 ends its action, and it does not lose the next. A high roll is over half its die
   (4–6 on a d6); it grows the die a size, up to a d20, and throws again, three times more at
   most. Its magpies come the moment it falls to half, from any blow.
10. **The Infinite Void** keeps the Unmade's Sturdy 10% and Backlash; its Rising went with the
    old moveset, since a d20 more every action is its escalation. It grows five d20s at most and
    hits for each roll (Consume), which it needs to be a threat at all.
11. **The Null Shade's** gem-snuffing keeps the trigger its Adapt had (an even roll) and melts a
    gem for the fight. Its halved Resonance is gem-fire Resonance only (not Charged or Crystal
    dice).
12. **The Refractor's Split Light** is its roll in hits of 1 plus its Strength, spread round the
    party one hit at a time; Prism Wall is ten block for each point of Strength, so nothing at
    Strength 0.
13. **Will-o’-Wisp and Cinder Moth** were asked to read their roll and do "possibly some other
    effect": the Wisp's 6 locks one of your dice (Lure), the Cinder Moth's 6 burns the party for
    3 (Embers). Their reroll prices are unchanged.
14. **All Magpie variants flee**: the Glint and Gilded Magpies, after their fourth turn. The
    Quarry's Magpie is the original, not a variant, and does not.
15. **Summons** were already capped at four creatures standing; splitting now respects the same
    cap (it used to allow six entries).

## 6. Logical additions beyond the cards

- The Spore Mother and the Heartrot had no ordinary attack, which would leave a die with nothing
  to do: Writhe (the roll) and Rot (4) were added. The Entropy Eye's Gaze now hits for its roll,
  as the note asked.
- The Infinite Void's Consume (the roll), see §5.10.
- The Kiln Wyrm's basic attack is called Claw, so its crown move can be the Scorch the note asked
  for.
- The Spore Mother's Shed and the Hollow Crown's magpies fire at the moment health falls past
  half (a new trigger), rather than at the start of a phase.
- The Drill keeps its Spikes 3 and its escalation into its last phase.
- The Undertow's Bite and Drag Under stay on its moveset through every phase.
- `max_creatures` (4) and `punished_straight` (4) are constants in the pack; `backlash_after` is
  gone.

## 7. The owner's verdicts, card by card

Approved as written: Rail Rat, Pit Mole, the Drill, Seep Eel, Drowned Miner, Cave Crayfish, the
Drowned Choir, the Undertow, Shard Wyrm, Glint Magpie (but see the Gilded Magpie), Cap Shambler,
Fire Tick, Amethyst Wyrm, Hoard Mimic, Croupier Crab, Crystal Hydra, Void Echo, and the Burrow,
On death, Echo, Festering, Piercing, Purge, Scorched, Steadfast, Summon and Flee mechanics.

Turned down and taken out: **Lens Beetle**, **Adapt**, **Corroded**, **Invert**, **Unmake**.

Changed as the notes asked:

| Card                                       | Now                                                                                                                                                                                                                                                                                                                |
| ------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Lantern Moth (from the Cinder Moth's note) | Flutter hits for its roll.                                                                                                                                                                                                                                                                                         |
| Lamprey Knot                               | Latch bites for each die's roll; Drink heals 4 on every 4 rolled, and takes no pyrite.                                                                                                                                                                                                                             |
| The Lock-Keeper                            | Open the Sluice removes all block first, then hits.                                                                                                                                                                                                                                                                |
| Prism Golem                                | Refract (even roll): until its next action, half of every blow on it goes back at every player.                                                                                                                                                                                                                    |
| Will-o’-Wisp                               | Pink, not blue. Flicker hits for its roll; Lure (a 6) locks one of your dice.                                                                                                                                                                                                                                      |
| Echo Sprite                                | Twinkle hits for its roll; Mirror (5 or 6) sends the next blow on it back at its thrower.                                                                                                                                                                                                                          |
| Refractor                                  | Gains 1 Strength per new color it sees fire; Split Light is its roll in hits of 1 + Strength; Prism Wall is 10 block × Strength.                                                                                                                                                                                   |
| The Glazier                                | A glass spider, not a person. Cut is for good; Anneal is 10 block.                                                                                                                                                                                                                                                 |
| The Kaleidoscope                           | Absorb (each action): drinks a color: no damage from it, and its gems' gifts go to it. Turn (a pair) drinks another.                                                                                                                                                                                               |
| The Prismarch                              | Every attack hits every player. Near death it charges for one action, every other action, takes half meanwhile, and throws all it was dealt back at every player.                                                                                                                                                  |
| Spore Slime                                | Ooze poisons for 1 as well.                                                                                                                                                                                                                                                                                        |
| Mycel Wraith                               | 2d6.                                                                                                                                                                                                                                                                                                               |
| Mycel Weaver                               | 2d4; Bite hits and poisons for its roll.                                                                                                                                                                                                                                                                           |
| Puffball                                   | 30 health, a d6; it swells by its roll; a 6 gives it Regeneration 6.                                                                                                                                                                                                                                               |
| Root Horror                                | 3d4; Grow (a pair): a quarter more health and most health, and Strength equal to the pair.                                                                                                                                                                                                                         |
| The Gardener                               | A beetle with a garden on its back. One d20: Tend heals every creature, itself included, by the roll; an even roll plants a Puffball, an odd one a Root Horror; Prune (a 20) hits for 20 and takes a point off every face your dice show, for good.                                                                |
| The Spore Mother                           | 3d6; Brood on every 1; Choke on a 6; Shed (once, at half health) sheds every affliction.                                                                                                                                                                                                                           |
| The Heartrot                               | 3d10; no Slough, no regrowth by phase; every 10 grows a Tendril back.                                                                                                                                                                                                                                              |
| Cinder Moth                                | Flutter hits for its roll; Embers (a 6) burns the party for 3.                                                                                                                                                                                                                                                     |
| Salamander                                 | A d12. Scratch (odd): the roll; Ember (even): Burn equal to the roll. **Burn** is new: poison that block soaks.                                                                                                                                                                                                    |
| Slag Hound                                 | Howl gives every creature 1 Strength for the fight.                                                                                                                                                                                                                                                                |
| Forge Imp                                  | Cackle burns for the roll.                                                                                                                                                                                                                                                                                         |
| Ember Crawler                              | Bite burns for 4 as well; Spit removes block equal to the roll.                                                                                                                                                                                                                                                    |
| The Smelter                                | 2d8. Pour hits and burns for the roll; Melt (an 8) burns a showing face blank for the fight; Slag Armour (even) is block equal to the roll and Spikes 4.                                                                                                                                                           |
| The Anvil Knight                           | Bulwark is 20 block and Spikes 4; Quench is Ward 1 and Strength equal to the roll.                                                                                                                                                                                                                                 |
| The Kiln Wyrm                              | No Corroded aura. Claw hits for each roll; Firebreath burns for the pair; Lavafall is 20 damage and 20 Burn; Ember is now Scorch.                                                                                                                                                                                  |
| Gilded Magpie                              | Every Magpie variant flees, and its plate counts the actions down.                                                                                                                                                                                                                                                 |
| Geode Golem                                | A grey shell split open on amethyst, bigger than the Prism Golem. Harden is block and Retain equal to the roll.                                                                                                                                                                                                    |
| The Assayer                                | A faceless horned shadow. 2d10. No gem counts for more than 5 carats while it stands; Weigh (even): the roll and 1 Strength; Balance (odd): block equal to the roll and 1 Spikes; Tax (a pair): a tenth of each purse and a blow for as much; Eat the Rich (a 10): heals and grows by the richest player's pyrite. |
| The Collector                              | 3d6. Comes holding a Strike and a Bulwark. Acquire (a pair) takes a gem it can use; Exhibit (a 6) fires every gem it holds.                                                                                                                                                                                        |
| The Hollow Crown                           | One d6, Sturdy 15% all fight. A 1 stuns it; any other roll hits and shields for the roll; a high roll grows its die and throws again; a crown heals it by the roll and doubles its next attack; at half health two Gilded Magpies come at once.                                                                    |
| Null Shade                                 | Your Resonance is halved while it lives; Drain hits and heals for the roll; Snuff (even) melts a gem for the fight.                                                                                                                                                                                                |
| Riftling Swarm                             | 3d4; Nibble hits for each roll; a 4 adds a riftling (a d4); Backlash on every gem.                                                                                                                                                                                                                                 |
| Entropy Eye                                | Gaze hits for its roll; Unmake (a 1) breaks one of your dice for the fight.                                                                                                                                                                                                                                        |
| The Remembered                             | The third trait is Splits, not Adapt.                                                                                                                                                                                                                                                                              |
| The Unmade                                 | Now the Infinite Void: no dice, a d20 more as every action opens (five at most), and Existential Dread (a 20) shrinks every die you carry for the fight.                                                                                                                                                           |
| Backlash                                   | 1 health for every gem that fires, wherever it sits.                                                                                                                                                                                                                                                               |
| Bedrock                                    | Called Sturdy.                                                                                                                                                                                                                                                                                                     |

## 8. Open questions for the owner

- The readings in §5 are calls made where a note was open; the ones that most change how a
  fight feels are Burn's slow decay (§5.1), Strength per die (§5.2), the Prismarch charging
  every other action (§5.5) and the Collector firing gems at one carat (§5.8).
- The Anvil Knight's Quench grows Strength by its roll on every odd die, for the fight; two
  odd rolls can add 15 to every blow after. Is that the intended pace?
- Should the Collector take one gem from _each_ player in co-op, or one from the party as built?
- The paired units plan (the "Deep Cut Mine Progression Plan" doc) was not read in this pass;
  if it carries other verdicts on these creatures they are not reflected here.

The Glazier's and the Anvil Knight's Temper and the Drowned Choir's Crescendo were renamed Anneal, Quench and Requiem in October 2026, when those names went to the new Temper and Crescendo gems.

## 9. The identity pass (October 25, 2026)

Built from the owner's review page "Bestiary Identity Pass" (claude.ai artifact
46SkWdsXYBxEvhZUVH13gG; the marks are in its database, collection `verdicts`). The question
for every creature was what the player should think on meeting it ("watch out for X", "use X
to beat it"). 73 of 76 cards were approved; what was not:

- **G4, no starting block: rejected.** Creatures keep the block they walk in behind; under G1
  it now grows with their health like every other defence.
- **The Vein Wraith's straight weakness: rejected** ("remove the straight weakness"). The line
  is gone from its text and nothing was built.
- **The open question on the health curve: rejected.** Nothing was changed.
- **G2 was approved with a note, "same for poison"**: Poison on a player carries the creatures'
  weight as Burn does.

### Rules for every creature

| Rule | Built as | Where |
| ---- | -------- | ----- |
| G1 Defences grow with health | Block, heal, Regeneration, Retain and flat max-health gains are multiplied by the factor its health was bred with (mine, depth, party, the day's cards), `DeepCreatures.health_pct`. Amounts that read its own health (`max_hp`, `hp`) are left alone. Starting block, the Quartz Golem's passive and the Heartrot's and `regrow` heals carry it too. A creature's Retain has no cap of 20. The move table shows the weighed numbers. | `DeepCreatures.make`, `scale_effect`, `display_moves`; `battle.gd` `_tick`, `_begin_turn`, `_apply_one` retain |
| G2 Block-stripping, Burn and Poison grow with damage | A creature's `remove_block` amount carries `damage_pct`. Burn and Poison on a player keep their stacks and their one-a-turn decay, but each round hurts for stacks × the creatures' damage weight here (`state.creature_damage_pct`, from the fight's `scale.damage`). On a creature a round is its stacks. The player's chip shows what the next round hurts for. | `scale_effect`, `DeepBattle.tick_amount`, `EffectChips._status_entries` |
| G3 Strength before the multiplier | Strength, a Howl's rally and Escalate are points on the roll: they are added as `weighted(points)` = points × damage_pct, after the roll's own multiplier (the same sum, and the tally keeps showing them as adds). Escalate is kept apart from the depth bonus (`escalate_bonus`). The depth bonus is unchanged. | `resolved_move`, `refresh_bonuses`, `display_moves` |
| G5 Bleed-ins | Only natives of the mine directly above. Glass Veins: Cave Tick and Clouder out, Lamprey Knot and more Refractor in. Warrens: Clouder and Drowned Miner out, Prism Golem and more Mycel Weaver in. Furnace: Clouder out, Cap Shambler in. Hollow: Clouder out, Ember Crawler in. | `content/deep_cut.json` bands |
| G6 Two abilities, G7 one owner per mechanic | Applied card by card, below. | content |

### New mechanics

- **`copy_hand`** (the Mirror Regent): as its action opens it throws copies of the highest dice
  of the player who rolled the most (every face set to what that player rolled).
- **`waterlogged`** (Drowned Miner): the first time it dies it gets back up at half health.
- **`grip_die`** (Cave Crayfish): one die of each player (the one showing the most) sits out of
  every throw until the crayfish loses health, from a blow or a tick, or dies. Never the last die.
- **`countdown`** trigger with **`hasten`** and the **`countdown_reset`** trait: the move fires
  on the first die of the action its count reaches 0, then counts from the top again
  (`DeepCreatures.countdown_in`, `enemy.countdowns`). `hasten` brings it that many actions
  sooner (never sooner than the next). `countdown_reset` puts it back to the top on any party
  turn that takes that share of the creature's health (`hp_at_turn`, checked at
  `creatures_begin`). A stunned action does not count down.
- **`lose_die`** (the Drowned Choir's heads): one die fewer, never the last.
- **`hydra`** trait (Crystal Hydra): every share of its health lost since its last action cuts a
  head (a die) off, down to one; as it next acts each cut head grows back as two, six at most
  (`DeepBattle.HYDRA_HEADS`).
- **`hero_rerolled`** target (Will-o'-Wisp): every player who rerolled this turn.
- **`swap_gems`** (Rift Shifter): two neighbouring gems on each rail change places for the fight,
  and what a broken gem grows back as follows them.
- **`taunt`** trait (Collapsar): while it stands, a gem aimed at one creature hits it instead.
- A retain with **`keep_all`** keeps every point of a creature's block (the Quartz Golem's Harden).

### The creatures, as changed

| Creature | Now |
| -------- | --- |
| Silt Slime | Reknit gone. |
| Magpie | Snatch (a pair) takes 10 pyrite from the richest player; no die. |
| Quartz Golem | Harden (even): block equal to its roll, and it keeps all its block into its next turn. |
| Clouder | Abrasive Fog gone; Quarry and Seeps only. |
| Vein Wraith | Omen gone; Wail (8+) strips block equal to its roll. |
| Glass Wyrm | Coil gone. Its Resonance-0 reflect is now every wyrm's. |
| The Foreman | Shore Up is 12 block (weighed) and Ward 1. |
| The Mirror Regent | No dice of its own: Mirror Image copies three (four below 40%), Reflection hits for each, Splinter curses on a pair. |
| Drowned Miner | Waterlogged. |
| Lamprey Knot | Drink heals 2 (weighed). |
| Cave Crayfish | Claw; Grip (a pair) holds a die and shells up for twice the pair. |
| The Lock-Keeper | No fog. Open the Sluice counts down from 3 (all block washed away, then twice its roll); Wrench; Turn the Wheel (a pair) brings it a step sooner. |
| The Drowned Choir | At 66% and 33% a head falls silent: a die fewer and +2 Strength. |
| The Undertow | Drag Under stuns the player with the least block. |
| Shard Wyrm, Amethyst Wyrm | Carry the Resonance-0 reflect. |
| Will-o'-Wisp | Lure (a 6) marks every player who rerolled. |
| Refractor | Prism Wall is 2 block per Strength (weighed). |
| Spore Slime | Splits; no death burst. |
| Mycel Weaver | Web (a pair) ticks every player's poison once more. |
| Puffball | Regrow gone. |
| Root Horror | Drink gone; Grow gives 1 Strength. |
| The Gardener | Tend heals half the roll; Sow on a 1, 3 or 5; Prune grinds for the fight. |
| The Spore Mother | Brood gone. Bloom counts down from 3 (Poison 6, Festering 2 on everyone); a turn that takes a tenth of her health resets it. |
| The Heartrot | Rot hits for each die's roll. |
| The Anvil Knight | Quench gives 2 Strength. |
| The Kiln Wyrm | Lavafall burns 8; Firebreath burns half the pair (second pass). |
| Crystal Hydra | Grow a Head gone; heads are cut and regrow (above). |
| The Assayer | Eat the Rich heals and grows 1% of its health per 10 pyrite the richest player holds. |
| Null Shade | Snuff on an 8 only. |
| Entropy Eye | Stare gone; Unmake on a 1 or a 12. |
| Rift Shifter (new) | 30 health, a d10, threat 4. Lash; Shift (even) swaps gems. |
| Collapsar (new) | 44 health, 2d6, threat 5, Gravity (taunt). Pull; Collapse (a pair) twice the pair through block. |

Two readings where a card left a rule open: the Heartrot's "Rot hits for its highest die" is
built as every die rotting for its roll (a creature's move reads one die at a time, so "the
highest" has no single die to fire on), and the Collapsar has two d6 rather than one d8 so its
Collapse can be a pair, as the card asked.

### In the room

The battle screen dresses a creature for what it is doing (`_dress`): a see-through barrier in
front of it while it refracts (faceted glass), holds up a mirror (a round mirror) or drinks a
color (glass in that color), which breaks when its guard comes down or a mirrored blow goes
back; a ring of warning over its head when a countdown, an every-so-often move or a charge
lands on its next action; a Collapsar's pull on the floor; the dice a Crayfish holds turning in
front of it (`CrystalCreature.set_barrier`, `set_omen`, `set_well`, `set_gripping`). What
creatures do has effects of its own (`_creature_fx`, `BattleFx.flames`, `bubbles`, `splash`,
`reticle`, `spiral_in`, `claw`): fire where Burn lands and bites, bubbles for Poison, spores
for Festering, ash for Scorched, crosshairs for Marked, a red lance for a blow through block, a
flood for the sluice, the Regent's copies flying off the reader's dice, a claw snapping shut,
heads cut and grown back, a drowned miner rising, gems swapped on the rail.
`build/identity_fx_shot.gd` (gitignored) films them in a real fight.

### Second pass (the same day)

- **Only a creature's Poison and Burn carry its weight.** A player's own stacks (a Hemlock's
  cost, an Invert turning a heal into Poison) hurt for their stacks, as before. The creatures'
  share is kept apart (`creature_stacks` on the player, `DeepBattle.weighed_stacks`) and never
  outlasts the stacks themselves (a tick or a cleanse takes it down with them).
- **Numbers written big come down: Poison and Burn.** They were written for the Warrens and the
  Furnace when they did not carry the mine's weight; they now do, so they are halved (rounded
  up): the Mycel Weaver's bite poisons for half its roll, the Puffball bursts for half its
  swelling, the Forge Imp, Salamander and Smelter burn for half their roll, the Ember Crawler's
  bite burns 2 (was 4), the Kiln Wyrm's Firebreath half the pair. A Puffball swollen to 12 now
  bursts for 6 Poison, 13 a round in the Warrens (it was 12 a round before the weight).
- **The Will-o'-Wisp marks who actually rerolled** (`rerolled`, counted on the reroll command),
  so a turn with no rerolls handed out (the Drill's) is not read as a reroll.
- **The Spore Mother's hard turn counts poison.** Her health is noted as each of her actions
  closes (`hp_at_turn` in `DeepCreatures.finish`), so the party's poison biting her at the end
  of the turn counts toward the tenth that holds her bloom back.
- **Daily cards that change health after a creature is bred** (Lone Beasts, Swarms) change its
  health factor with it, so its defences follow.
- **What to remember about it.** Every creature has a `tip`, one plain line (the "player should
  think" line from the review). It is the first thing in the Bestiary's field notes, first on
  the close look's "This turn" page, and on the data browser's creature page.
- **The move table says when a Poison or Burn will hurt harder here** (a depth mark beside the
  number, and "every round hurts ×N here" in its words), and the depth mark on a block or a heal
  says it is the creature's health weighing it, not its damage.
- **Sounds** for fire, water, glass and a claw (`flame`, `splash`, `mirror`, `claw` in
  `DeepSoundBank`), played where Burn lands and bites, where the sluice opens and a drowned miner
  rises, where a mirror or refraction goes up, and where a die is gripped.

## 10. Creature Tells (October 27, 2026)

Built from the owner's review page "Creature Tells" (claude.ai artifact 4ivoANa2UdKqFcRVf8VvjT;
the picks are in its database, collection `tells`). The question for every card was how the
room and the dock show what a creature is doing and what it has done to the player. All 24
cards were decided; what was built:

### Worn on the creature (`view/creatures/creature_wear.gd`)

One `Wear` node under every creature, fed by `_dress` with the creature's statuses. A single
overlay material over the body's meshes carries the tint and the heat cracks (triplanar
masks, so no creature needs UVs); the rest are meshes and particles of its own, sized to the
body as it stands at rest.

| Status | Look | Beat |
| ------ | ---- | ---- |
| Poison | Body tinted Poison green, deeper per stack, breathing; drops fall off it | The tick flashes the whole body bright green (`tick_flash`) |
| Burn | Embers rise the whole time; an orange glow and light pulse under it | The tick's flames (unchanged) |
| Curse | Violet chain loops of torus links round the body, one more per stack, turning | |
| Marked | A red X scratched across the front, flickering, turned to the camera | |
| Stun | Grey and slumped (tilted, sunk a little); three stars circle its head, billboarded | |
| Strength | Red heat cracks in the body; it settles 3% bigger per stack and swells as it gains (`bulk_up`) | |
| Spikes | Grey thorns jut out of it | |
| Ward | A faint blue bubble with a rim ring; it pops with blue shards when it takes a debuff (`pop_ward`) | |
| Regeneration | Green motes rising | |
| Block | Nothing on the body (November 16, 2026: the grey stone crust read as the model fracturing, and the owner had it taken off). Block is the tag's blue chip and the hatch on the health bar; a soaked blow is the shield flash and blue shards | |

### Guards

- The refracting dome is half again as bright (0.5 of its colour), lights where a blow meets
  it (`barrier_hit`: a flash and a patch of lit hex cells), and the reflected blow streaks
  from the barrier to the reader's ring of health, which jolts; the screen edge flashes and
  the number lands as "−N reflected" (mirrors say "mirrored"). A wyrm's dome stands in its own
  light while the hand being planned would fire a damaging gem at it at Resonance 0 or 1.
- A held-up mirror shows the mark of the gem whose blow lands first, pulsing in the glass.
- A creature holding gems (a Mimic, the Collector) shows their marks glowing inside it.

### On the dock (`view/battle/dock_marks.gd`)

One language for everything a creature does to a die or a gem: a round badge at its corner
in the creature's colour with a glyph for what happened, a plate on hover saying who did it
and when it ends, and a thread back to the creature while the pointer rests on the badge.
The move's name lights the thing it took as the move lands (`Telegraph`), never before.

| Move | Room and flight | On the dock afterwards |
| ---- | --------------- | ---------------------- |
| Latch (die taken) | A tongue flicks from the tick to the die; a copy flies into its mouth; it turns a small die like a crayfish | The die dims with a badge ("sits out next turn"); next turn a dashed ghost seat with the badge |
| Shock, lock_die, the Prismarch | Lightning from the creature | Dimmed, crackling, lock badge |
| Grip | The claw (unchanged) | Dimmed with a badge; a ghost seat while it sits out |
| Unmake (break_die) | A violet beam to the seat, shards | A dark cracked seat for the fight (a cracked seat for a turn when it grows back) |
| Heat Treat, Dread (downgrade_die) | Orange flash, steam, a pop | "d8 → d6" over the die for the turn |
| Pull Under (dice_dread) | A splash | Water rises over the tray, a wave badge on every die, drained as the next turn opens |
| Cut, Prune (grind_die) | The face comes off as a tile and tumbles away | |
| Melt (blank_face) | The tile glows, burns and goes to smoke | |
| The Drill rolling | | Rust-tinted dice with a cog badge each; Reroll crossed out |
| Cloud | The Clouder breathes a puff that drifts down to the socket | Fog over the gem with a cloud badge; blown off in one gust when the Clouder is hit |
| Bury | Rocks fall onto the socket with dust | Rubble over the gem with dust drifting and a rampart badge |
| Gulp, Acquire (hold_gem) | A copy of the gem flies into the creature | A dashed ghost of the gem with a chest badge ("back when it dies") |
| Snuff, Melt (break_gem) | Shards in the gem's colour fall out of the ring | A dark ring with an X badge ("gone for the fight" or "back next turn") |
| Shift (swap_gems) | Copies of the two gems slide past each other on arcs | |
| Drink (absorb) | | Gems of the drunk colour wear a tinted gem badge and step back |
| Carat cap | | Gems over the cap wear a scales badge |
| Resonance damp | | The meter keeps half its colour |
| Backlash | A red sting at the socket that fired | |

The memories behind the plates (`_taken_by`, `_locked_by`, `_broken_by`, `_shrunk`,
`_snuffed`) are kept per fight in battle_screen.gd. Events play after the state is shown,
so every mark is drawn from the state and the event adds the beat (`_dock_tell`).
Pictures: build/tells_shot.gd films every effect; build/wear_look.gd one creature close up.

## 11. Action dice (October 28, 2026)

Every creature was rebuilt as **action dice**: each face of each die is one of its moves, with a
fixed number, drawn as a coloured face with an engraved mark. Phases, value and pair triggers,
gimmicks and most passives are gone; what a creature does is what its faces say. The owner
approved every card over four rounds of the "Creature Rework" page (artifact
WzmfgyGoPjqjYdw7TjTUaz, marks in its database collections `rework1`..`rework4`), and the
models over the same rounds (three options each, low poly and angular, made of crystals and
gems, no humanoids except the Anvil Knight and a semi-humanoid Prismarch). The rules, the
content shape, the new effects and the view are in **docs/CREATURE_DICE.md**.

What changed for the player, in short:
- A creature's die says what it can do and how often (pips: one dot a face). Its moves hit the
  whole party unless the face names someone (pyrite from the richest player).
- What used to be a passive is a face: a lantern's reroll, a Clouder's fog, the Drill rolling
  your dice, a Shade's damping, the Riftlings' static, the Collapsar's pull. What stays a trait
  is shown on the creature: splitting (Silt and Spore Slimes), Waterlogged, Sturdy, Steadfast,
  Acid Armour (Spore Slime), the Assayer's carat cap, the Prismarch's shield of prisms.
- Health thresholds are gone. Bosses grow instead: a Reinforce, Rev, Turn of the Wheel, Temper
  or Stir re-etches a face into something worse; the Choir raises new heads, the Hydra sprouts
  them, the Riftlings swarm, the Void expands; the Hollow Crown's Rise grows its die a size
  with a Topple and a Summon face.
- A Magpie's Snatch becomes Flee once it lands; Flee leaves with the pyrite.
- New creatures in the Rift: Hush (halves your Resonance for a turn), Star Leech (turns your
  finest gem against you), Timeglass (rewinds your dice, acts twice more), Paradox Moth (a free
  reroll that throws every die; Unravel blanks a die you rerolled).
- The Kiln Wyrm is now The Kiln Dragon.

The owner's animation and effect notes from the review (a magpie that carries the pyrite only
after it steals, a mole that digs down and erupts, a wyrm whose Lash flicks its tail and whose
Shatterbreath is a crystal breath, a wraith that turns see-through while it fades, the
Glazier's saw spinning faster when it attacks, the Smelter's volcano erupting, tendrils that
sway and unfurl, fire breath only when the dragon uses a fire skill, idles that suit each
creature) are built in the creature view; see docs/CREATURE_DICE.md.

`tests/test_creature_dice.gd` lands every face of every creature and checks it does what its
words say.

## 12. Playtest round 2 (November 5, 2026)

The owner's second round of playtest rulings, as built:

- **Combo Breaker breaks out.** The third action running a creature could not take (Stun, Bound
  or a mix) is no longer lost: it sheds every affliction a Cleanse clears, its Dread and bound
  dice too, and takes that action in the same enemy turn. Through the party's next turn Stun,
  Bound, Clouded and Dread cannot land on it (no Ward is spent turning them away; Poison and
  Curse land as ever); on their second turn a Stun lands again. The `skip` event still comes,
  with `combo_breaker: true` and `acts: true`, and the creature's `enemy_begin` follows it. See
  Buffs.md. `sim/battle.gd` (`enemy_begin`, `_combo_breaker`, written as 2 so the tick that
  closes its turn reads it to 1), mirrored in `tools/data-browser/js/sim/fight.js`.
- **The Assayer's ladder of rates.** Tax (a tenth) → Heavy Tax (a fifth) → **Ruinous Tax**
  (a third of your pyrite, a blow for what it took, and 1 Curse; mark `f_coin_taken__m_x3`,
  anim cast). Raise the Rate turns every Tax face on its ledger to Heavy Tax; with no Tax left,
  every Heavy Tax to Ruinous Tax; with neither, nothing, and the face then reads "The rate is as
  high as it goes" (a move's `spent_text`, read by `DeepCreatures.move_text` when every face a
  pure etching move would turn is gone, `etch_spent`). The ladder is two `etch` effects, the
  second marked `fallback`: it only runs when the etchings before it in the move found no face
  (`DeepBattle` `etch`, `reactions.result_etched`). Its card: "Every Tax face on its ledger
  becomes Heavy Tax; with no Tax left, every Heavy Tax becomes Ruinous Tax".
- **Creatures' Poison and Burn a stack stronger.** Every creature move that poisons or burns
  for a plain number does one more: Silt Slime Engulf 3, Spore Slime Spores 3, Spore Mother
  Spore 4, Cinder Moth Embers 3 a reroll, Fire Tick Ignite 3, Forge Imp Cackle 3, Salamander
  Ember 4, Ember Crawler Sear 3, Smelter Scald 4, Anvil Knight Forge-fire 5, Kiln Wyrm
  Firebreath 5. The Puffball's swelling Burst, Festering and the poison ticks are as they were.
  The tables above keep the earlier numbers as history.

## 13. Creatures a little stronger (November 10, 2026)

The owner asked for creatures a bit stronger across the board, and most of all their Poison and
Burn, their damage through block and the block they raise. Content numbers only (plus one
bookkeeping fix); every number changed is listed in build/nov10/balance/CHANGES.txt.

- **Every mine's weight** goes up a little: creature health ×1.05 and damage ×1.08 on each mine's
  `hp_mult` and `damage_mult` (the Quarry 1.05 / 1.08 … the Rift 35.7 / 5.18). Through G1 and G2
  the health weight also lifts every block, heal and Retain a creature gives itself, and the
  damage weight every Poison and Burn tick and block-stripping.
- **Poison and Burn: a stack more again.** Silt Slime Engulf 4, Spore Slime Spores 4, Cinder Moth
  Embers 4 a reroll, Fire Tick Ignite 4, Forge Imp Cackle 4, Salamander Ember 5, Ember Crawler
  Sear 4, Smelter Scald 5, Anvil Knight Forge-fire 6, Kiln Dragon Firebreath 6, and the Spore
  Mother's Spore 5 (the owner's pick); her health comes down 170 → 155 to pay for it.
- **Damage through block, about a fifth more:** Vein and Mycel Wraith Wail 7, the Drill's
  Overdrive 30, Sluice 12, Requiem Chorus 24, the Undertow's Slam 11, Shard Wyrm Shatterbreath 14,
  Lancet 12, Slag Hound Maul 4, Shatter 18, Lavafall 17, Collapse 7, Singularity 22.
  (December 1, 2026: all of these 30% lower again for the branching runs, review card R11: Wail 5,
  Overdrive 21, Sluice 8, Requiem Chorus 17, Slam 8, Shatterbreath 10, Lancet 8, Maul 3, Shatter 13,
  Lavafall 12, Collapse 5, Singularity 15. See docs/RUN_SHAPE.md.)
- **Block, about a quarter more:** every guard face (Gather 15, Fortify 13, Shore Up 15, Shell 10,
  Brace 15, Dam 8, Anneal 10, Thorns 10, Slag Armour 10, the Anvil Knight's Bulwark 14, Shut 10,
  Balance 10, Case 10, the Hollow Crown's Bulwark 13) and the block every creature walks in
  behind (the Quartz Golem 8, the Foreman 10, the Drill 15, the Anvil Knight 18, the Unmade 19…).
- **A slime's split half is met.** A Silt or Spore Slime's split was never counted as met, so a
  run that killed both halves wrote the slime slain more often than met. The half now carries
  `split_from` and `DeepBestiary.settled` meets it as it does a creature called in.

- **Two Wardens softened back a little** (the owner, the same day): they were the fights the
  buff hit hardest. The Anvil Knight's health 190 → 160 and its Quench 2 → 1 Strength (its own
  buffed numbers barely moved the fight); the Heartrot's health 280 → 270.

Measured with build/nov10/balance/fight_bench.gd (a two-player bot party per mine, 200 fights a
slot; results in build/nov10/balance/bench_before_after.txt): ordinary fights lose 0-10 more
points of the party's health and win as often; most Wardens lose 0-10 points of win rate; the
Geode's deep bands, already close, lose more (51 → 38-42% for the bot). The three Wardens tuned
afterwards, at 400 fights (bot win rate before → after): the Anvil Knight 61.5 → 55.5%, the
Heartrot 23.5 → 18%, the Spore Mother 75.5 → 62%.

## 14. Wardens push back (November 13, 2026)

The owner's playtest review (page TYY5iCgqbrNzKS8cqSv9qV, items W3 and W4) found one-trick
builds flattening the Wardens: Graft's Flawless rewrite feeding Ardor's Rally (the Foreman dead on
turn 2, the Drill taking 365 in one turn) and Vesper's Thousand Cuts with Riposte (the Seeps'
Lock-Keeper dead in 4 turns for 0 damage). The owner asked for nothing so direct as reading the
dice "as rolled", but for Wardens and bosses that lock or disable dice, and for strong creatures
that make many small hits pay. Built in lane `creatures` (build/pt_nov13/impl/creatures.md).

### Dice rules (W3)

Each is one face on a Warden's or boss's action die, a `pin_trait` move like the Hush or the
Roller: the rule is pinned on the creature until its next action opens, so it covers the party's
whole next turn, and it lifts the moment the creature falls (gems after the killing blow read
the dice whole again). Each replaced a face of about the same weight, so the creature keeps its
count of abilities and plain rails win about as often as before.

| Creature | Face | Replaced | Rule |
| -------- | ---- | -------- | ---- |
| The Foreman | Low Ceiling (lamp die) | Collapse | Your dice showing 6 or more count for nothing on your next turn. |
| The Mirror Regent | Hall of Mirrors (two faces) | Splinter | On your next turn every throw (the opening throw and each reroll) costs 1 health for each die that matches another (a pair 2, a full house 5). Health lost: no block stops it, never the last point. |
| The Drill | Jam (treads) | one of three Roller faces | Your smallest dice count for nothing on your next turn. A bowl all of one size keeps its last die. |
| The Lock-Keeper | High Water (wheel die) | one of two Brace faces | Your dice showing 2 or less count for nothing on your next turn. |

- A die that counts for nothing carries `numb` (low, high or small) and `numb_by` on its roll
  (`DeepBattle.numb_hand`, run after the throw, a reroll and a flip, at rail_begin, before every
  gem and the Birthstone, and on the forecast's copy). `DeepHand.analyze` reads it as a blank: no
  value, no set, not held, not counted in `dice_count`. A wild is no number, so only a size numbs
  it. A gem that changes a face (Graft, a Raise) is read again: a 1 raised to a 4 counts.
- The smallest dice are the smallest size thrown from the bowl (phantoms are not the bowl's).
- What it does to the builds: one numbed die is enough to stop five-of-a-kind and five
  different values for that turn (Rally's Legion, Thousand Cuts); a Jam on Vesper's four d4s or
  Ardor's three d6s leaves only the big dice; High Water takes Vesper's 1s and 2s; the Hall of
  Mirrors makes chasing a set cost health on every throw.
- Words: the move text; `DeepCreatures.effect_words` for pin_trait names each rule.

### The same rules deeper (November 16, 2026)

The owner approved W3 with a note: "Similar moves can be re-used on a few other bosses as well,
for some of the deeper mines." Three of the rules went to one Warden or boss past the Quarry
each, whose theme fits it (never two on a creature), each on one face where that creature's own
face of about the same weight was, so every creature keeps its count of moves. Same rules and
numbers; Low Ceiling's carries a new name on the Anvil Knight, whose theme called for one. Built
in lane `creatures`, round 3 (build/pt_nov13/impl/r3_creatures.md, with the bench).

| Creature | Face | Replaced | Rule |
| -------- | ---- | -------- | ---- |
| The Undertow (the Seeps' boss) | High Water (tail die, 1 of 12) | Drag Down (takes a die for a turn) | Your dice showing 2 or less count for nothing on your next turn. |
| The Kaleidoscope (Glass Veins Warden) | Hall of Mirrors (1 of 8 on each of its twin dice) | Blind (1 Dulled) | Each throw on your next turn costs 1 health for every die that matches another. |
| The Anvil Knight (Furnace Warden) | Flatten, Low Ceiling's rule (hammer die, 1 of 12) | Forge-fire (6 Burn) | Your dice showing 6 or more count for nothing on your next turn. |

- Why these three: the Undertow is the water boss; a kaleidoscope is a ring of mirrors
  repeating one picture, as matching dice repeat a face; the Anvil Knight's hammer flattens what
  stands tall. Plain rails win about as often as before against all three (Ardor, 3 and 4
  sockets: within ±3 points).
- Jam's rule stays on the Drill alone (which the Rift also remembers): no Warden or boss past the
  Quarry is a machine. It was built and benched on the Gardener as Thin Out (a gardener thinning
  its smallest seedlings, on its shell die where Thorns was), and held back: Ardor's rails lost
  2-4 points, but Vesper's four d4s are her smallest dice, so a Gardener fight (8-10 turns) left
  her one d12 on the turns it landed, and she lost about 16 points at mid carats (61% → 44%,
  96% → 80%) whichever of its faces it took (Thorns, Ram, Sow, Tend, Feed the Soil, Prune). On
  the Drill the same rule costs her 2-3 points: its fights are 5 turns and Jam took a Roller,
  which already cost her her rerolls. Its animation stays in the Gardener's rig, ready.
- The Kaleidoscope's two dice stay twins (its Deep Drink needs both on Drink), so its face is on
  both, where Blind was on both: about as often as the Regent's two faces on one die.
- Each keeps the move's face mark (low, pair with a drop, high), so a rule wears one picture
  wherever it is met.
- New animations: High Water (the Undertow draws itself up and slaps the water flat with its
  fluke, a swell rolling out at the party), Hall of Mirrors (the Kaleidoscope's wheel fans
  open and turns twice, each petal throwing back a glint, then one pale flash), Flatten (the
  Anvil Knight brings its hammer down flat, crouching into it, its fire squashed flat, a flat
  ring of heat and grit skidding along the floor).

### Jagged (W4)

A new visible trait, `jagged` n: every blow the creature takes costs whoever threw it n health.
Health lost, as Backlash is: no block stops it (so Riposte's block does not answer it), and it
never takes the last point. A rail of one big hit pays 1; a Thousand Cuts of 12 cuts pays 12.
On three strong ordinary creatures, 1 each: the Glass Wyrm (the Quarry from depth 13), the Cave
Crayfish (the Seeps from depth 7) and the Shard Wyrm (the Glass Veins from depth 17); and one of
the Rift Remembered's traits (`DeepContent.REMEMBERED_TRAITS`) and of the Champions'
(docs/HAZARDS.md, tier 5). It was tried on the Glazier too and taken off again: a Warden fight is
long enough that Vesper's many-hit rail fell from 64% to 21% against it, a wall; in an elite
fight the same rail pays about five times what a plain rail pays (Seeps elites: 11% of her health
against 2% without it, Ardor's plain rail 5% against 4%) and wins as often.

Not used: Acid Armour (Poison for every hit) stays on the Spore Slime alone, because a
creature's Poison carries its mine's damage weight (§9, G2) and a Thousand Cuts turn would lay
12-24 stacks in a long Warden fight; Burn for every hit was left out because block soaks Burn,
which Riposte would answer.

### On screen

- A numbed die is dimmed with a "×0" pill at its foot (the face it shows stays in sight, for the
  reroll) and a badge wearing the move's face mark; its plate names the move and says when the
  rule lifts (`_sync_die_marks`, `Marks.numb_pill`). Under a Hall of Mirrors the dice that match
  another wear its badge, and each throw's price floats off the health bar as the matched dice
  catch the light (`_toll_paid`).
- The player's chips name each rule in force (`EffectChips.dice_rules`); the creature wears the
  pinned rule as a trait chip ("High dice out ≥6", "Small dice out", "Low dice out ≤2",
  "Mirrored dice −1") and Jagged as one ("Jagged 1").
- A Jagged blow throws a glint of glass off the creature, and the gem's or Birthstone's total
  floats off the health bar once ("−12 Jagged", `_jagged_paid`).
- New animations: Low Ceiling (the hook drags the roof down), Hall of Mirrors (was Splinter's
  flick), Jam (the treads catch, smoke), High Water (the wheel turned back, water over the gate).

## 15. The tuning calls (November 17, 2026)

The balance runs (docs/BALANCE.md) flagged the creatures that end the most runs and the ones that
cost nothing. The owner marked every call on the review page
(https://claude.ai/artifact/XatLhfzHmBf1socNM5DiYU, db `tune1`); what was approved is built.
Content numbers, one new move and one new option.

- **The Mirror Regent.** (Replaced by Shard Volley on December 9, 2026: section 17.) Reflection throws back half the damage it took since its last action
  (`pct` of `taken_since`, 50), was all of it. It was beaten by 69% of the first stones that
  reached it, where every other Warden of the first five mines is beaten by 93 to 99%; played as
  a what-if, 90%. Its Hall of Mirrors is as the owner kept it on November 16.
- **The Kaleidoscope.** Glare 5 → 11. The fight cost 11% of a health bar; the Glazier, eight
  floors above it, costs 20%.
- **Salamander.** Ember 5 → 4 Burn: one Ember is 10 points before the mine's weight, was 15.
- **Slag Hound.** Its faces are Maul, Howl, Bite, Howl, Maul, Bite (were four Mauls and two
  Howls). Bite is a new move, 4 damage that block can stop; its rig has a snap for it
  (view/creatures/rigs/furnace.gd). Maul 4 → 3 was played too and changed nothing: at depth the
  bonus is most of the blow.
- **Mycel Weaver.** Fangs is 2 hits of 1 (was 2 of 2). The owner kept the rule under it: a
  creature's Poison is weighed by its mine when it ticks, so what Fangs lays is weighed twice.
- **Thieves take a share, with a floor.** A Magpie's and a Glint Magpie's Snatch takes 10% of the
  richest player's pyrite, at least 10; a Gilded Magpie's 20%, at least 30. `steal_gold` reads a
  new option, `least` (sim/battle.gd), said by `DeepCreatures.effect_words` and by the browser's
  rules.js; the action die writes the share with its % (`number` in view/battle/creature_look.gd).
- **Health.** Glint Magpie 16 → 24, Will-o'-Wisp 12 → 18, so each lives to act twice.

Left as they were by the owner's mark: the Assayer (the wall is the bot's unspent purse) and the
Collapsar.

## 16. Bosses that rise, and the named traits (November 18, 2026)

The owner asked for final bosses that a strong build cannot end in one turn, and for the traits
the Rift rolls to be met before the Rift. Every card was marked on the review page
(https://claude.ai/artifact/G6Wyv2zA3WvrkNraqs5GXS, db `phases1`); what follows is what was
approved and built. `tests/test_phases.gd` holds it.

### Phases

A mine's final boss has to be beaten more than once. Its content entry carries
`rising: {health_pct, fall, rises: [{name, text, traits, effects, roll}]}`. In code a phase's
health is a "bar" (`bar`, `bars`, `rises` on the creature); a player reads "phase".

- **Health.** Each phase is `health_pct` of the health written for it: two phases of 60% (1.2
  times what it had), three of 50% for the Hollow Crown and the Infinite Void.
- **The fall** (`DeepBattle._stand`). When its health runs out with a phase to come it stays on
  1 health and is `fallen`: nothing takes that point, by a blow, a tick or health lost outright.
  Every blow after it shows 0. Afflictions still land (and are shed). No kill is counted: Wager,
  Placer and the rest wait for its last phase, and so do its stone, its pyrite and the rout of
  its brood.
- **The rise** (`DeepBattle._rise`, event `enemy_rise`). As its next action opens it sheds every
  affliction (everything a Cleanse clears, Dread and Bound), its block goes back to what it
  walked in behind, its health is full, and it takes the next rise: its traits for the rest of
  the fight and whatever it does as it rises. Then it takes its action, in the same turn. It
  keeps its Strength, the faces it turned, the dice it grew, what it called and what it took.
  One that falls after its own action (a tick, a thorn, a mortar) rises as the turn closes, so
  nobody is handed a turn against a boss they cannot hurt; it does not act again.
- **The enrage clock** keeps running across phases (turn 7, as written).
- **Seen or not.** A boss nobody in the party has watched get up shows one bar and no pips.
  Once it has risen in front of them (`bars_shown`; the Bestiary's `risen` count, carried into a
  run as `seen_rise`), its tag shows a pip a phase, its ledger says which phase it is on and
  what the next gives, and its Bestiary page lists its phases.
- **Edges.** Sturdy caps each blow against the phase's own health. A Remembered boss that splits
  makes a twin with one phase. Soft Rock halves the first phase only. Warden's Pride and
  Warden's Wrath add health to every phase; the extra Ward is given once. The Crown's Court
  guest has one phase, at its whole health.

| Boss | Phases | What each rise gives |
| --- | --- | --- |
| The Drill | 2 | Redline: Molten; 2 Rail Rats join it |
| The Undertow | 2 | Riptide: Wrathful. It goes under as it falls and surfaces biting (its Surface blow) |
| The Prismarch | 2 | Fractured: Jagged; its Prisms come back, three of them |
| The Heartrot | 2 | Blight: Venomous; both Tendrils grow back |
| The Kiln Dragon | 2 | Inferno: Molten and Wrathful |
| The Hollow Crown | 3 | Risen: Jagged, its die a d12 at once. Last Reign: Wrathful, a second d12 that is a copy of the first. Sturdy is 25% (was 15%) |
| The Infinite Void | 3 | Each rise: another d12 and one trait rolled by the seed |

### The named traits

One set (`DeepContent.REMEMBERED_TRAITS`): what the Rift rolls for what it remembers, what the
Champions hazard gives an elite, and what a boss takes as it rises. Each is a chip on the tag as
well as the ledger and a look on the body (`creature_wear.gd`, `set_traits`), and a creature
rolled one is called after it ("The Jagged Drill", "Molten Slag Hound").

| Trait | Rule | Met before the Rift on |
| --- | --- | --- |
| Steadfast | Stun, Bound and Clouded last half as long; never stunned two actions running | The Undertow, the Anvil Knight, the Kiln Dragon |
| Sturdy | No blow takes more than its share of its health (25% rolled) | Geode Golem, the Hollow Crown |
| Splits | A blow of 40% of its health or more splits it in two | Silt Slime, Spore Slime, **the Spore Mother** |
| Jagged | Every blow it takes costs its thrower 1 health | Glass Wyrm, Cave Crayfish, Shard Wyrm, **the Glazier**, the Prismarch's second phase |
| Venomous | Its damaging faces also lay Poison | **The Gardener**, the Heartrot's second phase |
| Molten | Its damaging faces also lay Burn | **The Smelter**, the Drill's and the Kiln Dragon's second phase |
| Wrathful | Every blow it takes gives it 1 Strength for the fight | **The Crabman**, the Undertow's and the Kiln Dragon's second phase, the Hollow Crown's third |
| Leeching | It heals for the health its blows take | The Rift and Champions only |

- **Venomous and Molten** (`DeepCreatures.ride`, through `moves_for`): a face that deals damage
  also lays a quarter of its written damage as Poison or Burn, rounded up, 5 at most
  (`rider_most`), counted once a face however many hits it is; a face that already lays that
  status lays twice as much. The stacks come off the written number, so the mine weighs them
  once, at the tick, like any creature's. The face's words say it ("7 damage, and 2 Burn").
- **Wrathful** is a point of Strength for every blow thrown at it, blocked or not (the owner
  picked this over once a turn). Health lost outright is no blow.
- **Leeching** heals for the health a blow took, weighed the way the creature's own health is
  (the blow's weight off, its health's on). What block stops feeds it nothing.
- Spiked, Regenerating and Warded stay with the Champions hazard and are never rolled in the Rift.

### The Rift

- A boss the Rift remembers arrives with one rolled trait (never one it has or is written to
  take), has three phases whatever it had upstairs, takes its own rise second and one more rolled
  trait third.
- The ten smaller Wardens of the first five mines stand at the landings halfway between its
  bosses (`remembered_wardens`, `DeepDescent.stands_between`: floors 4, 12, 20 and so on), in
  order, each with one rolled trait and one phase. The Hollow's two stay out (a creature and its
  echo are two mines apart).

### Knobs and what the runs said

Constants: `rider_most` (5), `rift_bars` (3), `rise_then_acts` (1: it rises and acts; 0 makes
getting up its whole action) and `rise_restarts_enrage` (0: the clock runs on; 1 starts it again
at each rise). The last two are the owner's picks written as numbers, so the other choice can be
played as a what-if (`delve.mjs run --pack`).

Played November 18 by the balance bot (432 first-stone runs down the six mines, the same seeds
each time; `build/balance/delve/ph_*`). The bot does not plan around a fall, so a player will do
better than it; the order of the rows is what to read.

| Run | Boss beaten | Mines cleared |
| --- | --- | --- |
| Before (one bar) | 75% | 42% |
| As built | 43% | 24% |
| Getting up is its whole action (`rise_then_acts` 0) | 54% | 30% |
| The clock starts again at each rise | 48% | 27% |
| Both of those | 59% | 33% |
| Nothing given at the rise (no traits, no rats) | 58% | 32% |
| Phases of 50%, not 60% | 52% | 29% |
| No Wrathful on the bosses | 48% | 27% |

As built, by boss: the Drill 91% to 61%, the Undertow 68% to 32%, the Prismarch 64% to 30%, the
Heartrot 85% to 62%, the Kiln Dragon 63% to 32%. The five Wardens that took a trait barely moved
(the Crabman 96% to 93%, the Smelter 93% to 86%).

### How it looks and sounds

- **On the body** (`creature_wear.gd`, `set_traits(keys, fallen)`): Molten glows orange with lit
  seams, flames and a floor light; Venomous is acid green with drops and a pool of mist; Jagged
  grows pale glass blades (the Spikes status keeps its small steel thorns); Wrathful is red,
  steams and swells with its Strength; Splits wears a pale violet twin that slides out of the
  body and back; Sturdy is a crust of granite plates; Steadfast is two bolted steel bands;
  Leeching is dark crimson with motes drawn in. Two or three are worn as bands up the body.
  A swelling creature grows wider, not taller (`bulk_scale`), so a tall Warden's head stays
  under its tag.
- **Ward** is a thin ring of blue light over the head (the bubble is gone); it breaks when a
  Ward stops a blow.
- **The fall:** the body slumps and greys, the room dims by a third, the piece drops out and a
  heartbeat is heard (`_sync_fallen`, music `hush`); the tag says "Cannot die this turn" and its
  pip cracks; every blow after it knocks dully and shows 0.
- **The rise** (`_boss_rises`): what it sheds comes off the tag, a ring crosses the floor in the
  colour of what it took, the screen shakes, and a title card names the boss, the phase and
  which phase it is for 1.2 seconds (any press lets it go). The piece comes back a semitone up
  for each rise.
- Scratch tools: `build/phases/flow.gd` plays and shoots a fall and a rise on the real screen
  (desktop or phone), `build/phases/looks.gd` shoots every look.

## 16. The Poster look on the creatures (November 30, 2026)

Nothing a creature does changed; how it is shown did (docs/POSTER.md).
- **Colour.** A foe is coral everywhere on the interface (`DeepUi.CORAL*`, `HP_WELL`). In the room
  the creatures wear the flat cel bands of the wide light; ten were recoloured to read against it
  (`crystal_creature.gd` `RECOLORS`: among them the Fire Tick, Cinder Moth charcoal, Mycel Wraith
  lilac, Vein Wraith pale, the Null Shade indigo). In the Rift a creature against the Void gets a
  pale outline and patch from the look pass, not a rim (a rim greyed the Null Shade's and the
  Entropy Eye's black facets).
- **The tag** (`creature_tag.gd`): an ink plate leaning, a coral hard shadow, the coral "Your
  target" head with a pointer to the creature, its dice at the left end (one 55 px; a fan for
  more), its name as written, its health number on the name's line and the coral bar under it
  (block hatched at the end), its moves as kit chips (names while the row stays narrow, else
  numbers; a Warden's while under `NAMED_MOST`), block as a chip on its corner, statuses under it.
  It takes the keyboard's focus (Enter targets it); right-click or a hold opens its die window.
- **The ledger** (`enemy_panel.gd`): coral head (target), slate (looking) or gold (acting), the
  name in display capitals, its still die and dice words, the bar and number, one poster row a
  move with its faces as small dice. It stands on the side away from the creature it reads, and
  takes the near side when the far one would stand over another creature's tag and the near one
  over none (verify-b: with the chart open the far side buried a tag, which then took no press).
  With four creatures it may still stand over the outermost one; pointing at that creature sends
  it across (the owner, October 30).
- **The die window and the close look** (`creature_die_window.gd`, `inspector.gd`): kit plates
  with coral top bars, kit tabs a die. The close look on the busiest Warden (two dice) fits at
  1600x900, at the smallest window and on the phone (pictures in
  `build/poster_impl/lanes/verify-b/shots/foes/inspect_warden_*.png`).

## 17. The Mirror Regent's Shard Volley (December 9, 2026)

Reflection is gone (playtest, December 9, 2026: it "tends to oneshot players unexpectedly"). It hit
every delver with half of everything the whole party had dealt the Regent since its last action,
weighed again by the mine (`pct` of `taken_since`, 50, then the mine's damage weight and its depth's
bonus): a party that nearly killed it in one turn took up to 113 x 1.3 + 4 = 151 each before Block
from the 228-health Regent at depth 12 of the first mine, and thousands from the Rift's remembered Regent. The balance
runs' worst Regent blows before Block were 141 in the Quarry (p99 90) and 4,783 in the Rift (p99 1,801),
against a delver's 65 to 80 health.

- **Shard Volley** takes its three faces (of eight): 3 hits of 5 damage to every delver (`damage`,
  `heroes`, 5, `repeat` 3), weighed like any blow (the mine's damage weight, the depth's bonus,
  Strength, enrage): 10 a hit, 30 a volley before Block at the first mine's depth 12. Its
  mark is the prism with the x3 corner; the rig turns both mirrors on the party with a burst of glass
  off each for each hit (`view/creatures/rigs/quarry_wardens.gd`).
- **Mirror** (two faces), **Hall of Mirrors** (two) and **Mirror Image** (one) are as they were. The
  tip now points at the Mirror: "While its Mirror is up, half of every blow you land comes back at you."
- `taken_since` stays a term (`sim/creatures.gd` context, `DeepRules`); no creature reads it now.
- Tests: `tests/test_bestiary.gd` (three hits of 5 whatever it took, 7 each in a mine half as hard
  again), `tests/test_phases.gd` (a Venomous remembered Regent's volley lays 4 Poison, a quarter of 15).

## 18. The second tuning round (December 14, 2026)

From the balance review of December 13, 2026 (docs/BALANCE.md, "The second tuning round"; the page and the owner's marks are listed there). Built on the owner's marks:

| Creature | Change |
| --- | --- |
| Spore Slime | Its Acid Armour's Poison is plain stacks: it ticks for its number, never weighed by the place (`DeepBattle._damage`, `{"plain": true}`). A rail of many hits still pays a stack a hit. |
| Prism Golem, Refractor | Refract sends a quarter of every blow back at the party (was half). |
| The Prismarch | Gathered Light lets the light go as 4 hits of 6, weighed by the place like its other blows; it no longer stores and throws back what it was dealt. |
| The Assayer | Eat the Rich heals and grows at most 20% (1% for every 10 pyrite the richest player holds, as before, up to 200 pyrite). The Tax is unchanged. |
| Shard Wyrm | Shatterbreath 7 through Block (was 10). Sharpen stays +2. |
