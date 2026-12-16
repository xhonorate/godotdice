class_name DeepRules
extends RefCounted
## The rule language: how every skill, inclusion and creature move is written.
##
## A skill is a trigger (see `patterns.gd`) and a list of effects whose amounts are
## arithmetic over the hand. The vocabulary is fixed and small, integers only, no loops,
## nothing it did not define itself. Inclusions use the same effects for their riders and a
## fixed list of modifier kinds for everything else. Creature moves are skills without
## stones. The worst a malformed rule can do is fail validation.
##
## Amount expressions:
##   {"const": 4}   {"term": "value"}   {"rank": "carat"}   {"ladder": [1, 1, 2, 2, 3]}
##   {"op": "+", "args": [...]}   ops: + - * min max floor_div pct
##
## Terms read the trigger's result and the hand:
##   value    what the trigger matched: the pair value, the run's top, the total, the read sum
##   second   the second value of a two pair or full house
##   count    how many dice the trigger matched (run length, set size, parity count)
##   high low total max_total missing odd even distinct held rerolled dice
##   count_value / count_at_most / count_at_least  with "value": n; count_at_least may also take
##     "of": "even", "odd", "held" or "rerolled" to count only those dice (a Twin twice, a wild
##     as either parity, every die both after an Equinox): Tempo's 8s, Anchor's held 7s
##   rerolled_total (what the dice rerolled this turn show, added up: Fury)
##   run_high run_length set_value set_count   sum_low / sum_high with "value": n dice
##   block block_lost healed dealt hp max_hp hp_missing gold pot
##   resonance previous_amount carat cut clarity depth turn party
##   crowns (dice on their top face)  high_crown (1 when the highest roll is a crown)
##   crown_total (what the crowns add up to)
##   run_fires (how many times this stone has fired this run, before this time)
##   fight_resonance (every point of Resonance the rail has rung this fight, this turn's so far included)
##   low_dice (dice at or below half their top)
##   fizzles (gems that stayed dark this turn that this stone has not yet been paid for)
##   even_read (the even dice among those the trigger read)
##   pairs (how many pairs the hand holds whose value clears the trigger: a set of four or five
##     is two, a full house two, phantom dice counted like any other)
##   matched (dice that match another: every die in a set of two or more)
##   trophies (what a Renown has taken this run)  envenom (the owner's Envenomed stacks)
##   crown_steps / one_steps (the sizes over a d4 of the dice on their top face, or on a 1, added up)
##   fight_ones (the 1s a Bloodroot has counted this fight)  fresh_ones (the 1s its last count found new)
##   target_curse (Curse on whoever is aimed at)
##   colors (how many of the six colors have fired on this rail this turn)
##
## A skill may carry `numbers`: named amount expressions written into its `text` and its
## Flawless line wherever a `{token}` appears, so a Cut ladder never leaves the card lying.
##
## Effects (default target in brackets; * means the amount is scaled by the stone's magnitude,
## and everything else is a whole number that procs more often on a heavier stone instead):
##   A damage effect may carry `per_die: "straight"`: one hit for each die in the hand's longest
##   straight, each the number that die stands for in the run plus the amount, the stone's weight
##   on every hit (Barrage). `per_hit` holds them; whatever changes the amount later changes each in
##   proportion (`hit_amount`).
##   damage*(enemy) block*(self) heal*(self) gold*(self) poison*(enemy) remove_block*(enemy)
##   stun(enemy) cleanse(self) revive(downed_ally) curse(enemy: -10% dealt/+10% taken per stack, max 10)
##   ward(self, max 99) retain*(self) charged(self) regeneration*(self) spikes*(self)
##   clouded(enemy: one random move disabled) marked(enemy: next hit +25% per stack) dulled(enemy)
##   amplify_next(pct) cut_step_next raise_low raise_high set_match flip_high flip_low phantom_high
##   phantom_low(a phantom copying the lowest roll; `shows` sets the number it shows)
##   phantom_step(a phantom die showing one above the hand's highest value, phantoms included;
##     `dir: "down"` one below the lowest instead; a size up while the value will not fit)
##   phantom_roll(a phantom die of `shape` thrown into the hand, `amount` of them; `of: "largest"`
##     throws a copy of the owner's largest die instead, faces and all)  rethrow(the lowest die thrown
##     again; `best_of` throws it that many times and keeps the highest)
##   bonus_die(a die of `shape` and `pattern` joins the owner's next throw, for that turn only)
##   double_resonance_next(next turn the Birthstone reads twice the Resonance)
##   lose_pyrite(self: that much leaves the bank, as much of it as there is)
##   reflect_blows(self: the next blows a creature lands on its owner, until their next turn, are
##     split: `pct` percent goes back at whoever threw it and the rest lands; stacks add)
##   gild(the face the highest die shows turns Golden for good; `both_ends` the lowest as well)
##   soak(the smallest die takes a drop; at three it grows a size for the run, or shrinks with `shrink`)
##   each_after(for the rest of this turn every gem after it gives its owner `gift`: block, spikes or poison)
##   on_block(for the rest of this turn every time its owner gains block, a hit on the target)
##   envenom(self: every hit past block applies that much Poison, for the fight)  strength(self)
##   thorns(self: every hit a creature lands on its owner, blocked or not, gives that creature that much
##     Poison; `until` "next_turn" takes it down as its owner's next turn opens, a Bramble's)
##   gather_poison(enemy: every other enemy's Poison moves onto it)  poison_tick(enemy: its Poison ticks)
##   grow_poison(enemy: its Poison grows by amount%)
##   fire_birthstone(the Birthstone fires now as well, at amount% of the Resonance so far)
##   spectrum(one gift for every color that has fired this turn, at amount%; `every_gem` counts gems)
##   invert_previous(amount% of what the gem in the socket before it did on its last go, turned
##     around: damage to Block, Block and Retain to damage, healing and Regeneration to Poison,
##     Poison to healing, Spikes and Marked swapped, Strength and Curse swapped)
##   stone_chance(amount% a creature fallen this turn that a raw stone drops; `elite` rolls it richer)
##   double_resonance(every gem after it this turn rings twice as loud)  keep_phantoms(this turn's
##     phantoms stay in the hand into the next)
##   An effect may carry `hp_cost`: health its owner pays as the gem fires, never the last point
##   (the gem stays dark instead), soaked by no block, like a price never swollen by weight. An
##   inclusion's `hp_cost` (Bruise) is not asked first: it can take the last point and down its
##   owner (DeepBattle._bleed), and the blow it paid for does not land.
##   An effect may carry `of_status`: its amount is then that percent of the status its owner holds
##   when it lands (or of its Block, `block`), so a gem can read what the effects before it have
##   just done. An effect may
##   carry `of_target`: its amount is then that percent of what each target has as it lands
##   (`hp_missing`, the health that target is missing; `afflictions`, how many different
##   afflictions are on it, see `DeepBattle.afflictions`), worked out for every target on its
##   own: a Shelter's block is each ally's own missing health. A heal may carry
##   `overflow`: block (what would heal past full is gained as block) or damage (dealt to the target).
##   grant_reroll retrigger_previous(pct) dice_dread(enemy) die_steal(enemy)
##   quality_bonus(pct) sparkle coin_flip(win_mult, lose_mult) resonance
##   damage_curse(enemy: amount% of its Curse stacks as damage)
##   random_debuff(enemy: `amount` stacks of one debuff drawn at random from `from`, a fresh draw
##     every go, from the fight's own random numbers; from then on it is that debuff in every way)
##   lose_hp*(enemy: health lost, not a blow: no block soaks it, and nothing swells it, not a
##     Curse, a Mark or Strength, the way a round of Poison hurts)
##   appraise(stones: that many raw stones in the bag read, amount% of their worth as damage)
##   What Flawless lines add (see `DeepStone.apply_flawless`): regen_tick(self: its Regeneration ticks
##     now) strength_guard(self: its Strength adds to Block for the fight) poison_safe(self: its Poison
##     does not hurt this turn) envenom_thorns(self: its Spikes and reflections carry its Envenom)
##     gild_block(self: every blow its Block stops this turn pays that much Pyrite) carry_rerolls(self:
##     next turn's unused rerolls carry on) mortar(self: as the next turn opens, its retained Block
##     lands on its target) graft_pairs(the lower pair takes the higher pair's number, this hand)
##     restart_rail(with that many gems dark, the dice are thrown again and the rail starts over)
##     enrich_forever(its neighbours gain carats for good and it is destroyed)
##   Opal-only. Opals never copy or replay another opal (owner, November 13, 2026): a Doublet
##   wears the nearest gem behind it that is no opal, a Seam or Matrix leaves the opals before
##   it, an Echo never copies one (`DeepBattle.repeatable`, `opal_blocks` for the marks). A
##   replay still only reaches gems earlier on the rail than the gem replaying:
##     replay_color(color: every gem of that color earlier on the rail that has already fired plays again, opals left out)
##     replay_fizzled(every gem earlier on the rail that stayed dark this turn fires anyway, opals left out)
##     rank_buff(rank: carat or cut, added to every gem in the rail for the rest of the fight)
##     repeat_next(the next gem to resolve, the Birthstone included, fires that many times more)
##     void_copy(a Void copy of the last gem that fired, never an opal, joins the rail for the rest of the fight)
##     absorbed(a Black Opal: every skill it has absorbed this run fires from its socket)
##   Transcendent: fire_neighbours(that many goes for the gems beside it, before then after in turn)
##     force_after(every gem after it fires this turn whatever the dice show, that many times)
##     ratchet(step +1: every die in the high half of its size has the face it shows raised a point;
##       step -1: every die in the low half has it lowered a point, never below 1. For the fight,
##       or for the run with `permanent`. Zenith and Nadir)
##     mosaic(that many goes, each a random one of the `table`'s effects at its Cut's number,
##       the first 1x and each after `climb` more; all but Resonance grow with carat. Mosaic)
##     both_parities(for the rest of the turn every die counts as odd and as even, that many
##       times over, to every gem after it. Equinox)
##   An effect may carry `share`: an expression giving a percentage of its amount, worked out
##     after carat rather than before so a small share of a small number is never rounded to
##     nothing, and never below one when there was anything to share.
##   Elites only, and rare: mar_die(blank or lock a face) grind_die(a face loses a point)
##     lock_die(one die cannot be thrown again this fight) break_die(a die is destroyed and
##     grows back next turn) downgrade_die(a size smaller, never below a d4) break_gem(a gem
##     is destroyed and grows back next turn). Granite answers none of them.
##   Creature-only, what the deeper mines fight with (see docs/BESTIARY.md):
##     summon(creature, amount: that many join the fight, four creatures at most)
##     purge(amount: that percent of its own poison is shed)  burrow(it cannot be targeted until its next action)
##     festering(heals halved)  scorched(block gained halved)  burn(hurts at the end of the turn like
##       poison, but block soaks it)  strength(amount: a point more on every blow it deals, for the fight)
##     die_lock(pick: high or random: that die comes up as it is now and cannot be rerolled next turn)
##     steal_gold(amount, or pct: taken from each player's pyrite and held; least: the fewest it
##       takes while the purse holds that much; hurt deals each the amount taken from them)
##     empower_next(amount: percent more on its next attack)
##     rally(every creature deals amount more this turn)  grow_die(shape, cap: another die)
##     swell(amount: its burst grows)  hold_gem(pick: hardest, best or usable: a gem is taken
##       off a rail until it dies)  bury_socket(pick: heaviest)  exhibit(it fires every gem it holds)
##     charge(turns, release, and any of cancel_pct: broken by that share of its health lost,
##       guard_pct: takes that much less meanwhile, store: lets go the damage it was dealt meanwhile)
##     reflect(amount: that percent of what hits it goes back to every player until its next action)
##     mirror(amount: that many next blows on it hit their thrower instead)
##     absorb_color(color: random or most_used; add keeps the colors it had: gems of those colors
##       do it no damage, and what they would give their owner goes to it)
##     blank_face(the face one of your dice shows is blank for the rest of the fight)
##     roll_again(this die is thrown once more this action)  end_action(its action stops here)
##     copy_hand(amount: it throws copies of the highest dice of whoever rolled the most)
##     grip_die(one die of each player sits out every throw until it loses health)
##     lose_die(one die fewer, never the last)  hasten(amount: its countdowns come that much sooner)
##     swap_gems(two neighbouring gems on each rail change places for the fight)
##   A creature's block, heal, Regeneration, Retain and max_hp grow with its health
##   (`DeepCreatures.health_pct`) unless the amount reads its own health; `keep_all` on a
##   creature's retain keeps every point of its block.
##   A damage effect may carry `piercing` (ignores block), `split_party` (divided across the
##   party, rounded up) or, from a creature, `flat` (its amount and its Strength, nothing else:
##   no mine multiplier, no depth bonus). A creature's `spread` deals its hits round the party.
##   Birthstone-only: replay_rail  tick_poison(times: every poison on every creature ticks)
##   The variant Birthstones' own (November 12, 2026), Birthstone-only as well:
##     arpeggio(pct: each die in the scale adds its number to Resonance, then deals that share of
##       Resonance to every creature)  prize(times: every set the tier read pays its number's prize
##       from the stone's `prizes`, that many times)  quilt(every color that fired gives its gift,
##       worth the amount: Red damage, Blue Block, Green healing, Violet Poison, Gold pyrite, White
##       Charged)  second_act(every die is thrown again and the whole rail plays once more, the
##       Birthstone after it; once a turn)  grow_dice(every die a size bigger for the fight)
##       fight_count(adds to the 1s this fight has counted, see `fight_ones`)
##   A damage effect may carry `trophy` (a kill it makes is a Trophy, kept for the run). A max_hp
##   may carry `empty` (the health itself does not rise with it). A player's spikes may carry
##   `until`: "next_turn" (they come off as its owner's next turn opens), and a player's retain
##   `keep_all` (every point of Block stays, this once).
##   stone_drop(count: a raw stone, Exquisite or better, into the haul when the fight is won)
##     pot(pot_mode: what the Gambler has on the table. "ante" stakes the amount, "double"
##     matches what is already there, "all" pushes the whole bank in, "lose" leaves it on the
##     table. Everything staked leaves the bank at once and comes back only on a win, which
##     is why the bank is the ceiling on what the pot can ever be worth.)
## Targets: self ally_low allies enemy enemies spread enemy_behind downed_ally, and for
## creatures hero heroes allies_other (every other creature) and the single-player picks
## hero_least_block hero_most_hp hero_most_gold hero_top_damage (whoever hurt it most this
## turn) hero_top_dealt (whoever dealt the most last turn) hero_marked (every Marked player).

const OPS: Array = ["+", "-", "*", "min", "max", "floor_div", "pct", "if", "ge", "eq"]
const TERMS: Array = ["rolled", "value", "second", "count", "high", "low", "total", "max_total", "missing", "odd", "even",
	"distinct", "held", "rerolled", "dice", "count_value", "count_at_most", "count_at_least", "run_high", "run_length",
	"set_value", "set_count", "sum_low", "sum_high", "high_dice", "high_sum", "block", "block_lost", "healed", "dealt", "hp", "max_hp", "hp_missing", "gold",
	"resonance", "previous_amount", "carat", "cut", "clarity", "depth", "turn", "party", "crowns", "high_crown", "low_dice", "pyrite", "pot", "enemy_poison", "fizzles",
	"swell", "held_gems", "biggest_hit", "party_heaviest_carat", "party_best_turn", "party_richest", "party_high_die", "taken_since", "turns_acted", "living_players", "strength", "pairs", "even_read",
	"crown_total", "run_fires", "fight_resonance", "pair_count", "pairs_total", "rerolls_left", "run_kills", "run_breaks", "healed_all", "self_dots",
	"matched", "trophies", "envenom", "crown_steps", "one_steps", "fight_ones", "fresh_ones", "target_curse", "colors", "rerolled_total"]
## What a count_at_least may count among (`of`).
const COUNT_OF: Array = ["even", "odd", "held", "rerolled"]
const RANKS: Array = ["carat", "cut", "clarity"]
const EFFECT_KINDS: Array = ["damage", "block", "heal", "gold", "poison", "stun", "remove_block", "cleanse", "revive",
	"curse", "amplify_next", "cut_step_next", "raise_low", "raise_high", "set_match", "flip_high", "flip_low",
	"phantom_high", "grant_reroll", "retrigger_previous", "dice_dread", "die_steal", "quality_bonus",
	"sparkle", "coin_flip", "resonance", "replay_color", "replay_fizzled", "rank_buff", "repeat_next", "void_copy",
	"replay_rail", "tick_poison", "stone_drop", "pot", "dice_upgrade", "ward", "retain", "charged", "marked",
	"regeneration", "spikes", "dulled", "clouded", "lifeline", "max_hp", "max_hp_loss", "damage_curse", "detonate", "wager", "stake", "upgrade_faces", "gem_rank", "appraise",
	"fire_neighbours", "force_after", "absorbed", "ratchet", "mosaic", "both_parities",
	"mar_die", "grind_die", "lock_die", "break_die", "downgrade_die", "break_gem",
	"summon", "purge", "burrow", "festering", "scorched", "burn", "strength", "die_lock", "steal_gold",
	"empower_next", "rally", "grow_die", "swell", "hold_gem", "bury_socket", "exhibit", "charge",
	"reflect", "mirror", "absorb_color", "blank_face", "roll_again", "end_action",
	"phantom_low", "phantom_step", "phantom_roll", "rethrow", "gild", "soak", "each_after", "on_block", "envenom", "gather_poison", "poison_tick",
	"grow_poison", "fire_birthstone", "spectrum", "stone_chance", "double_resonance", "keep_phantoms",
	"bonus_die", "double_resonance_next", "lose_pyrite", "reflect_blows", "invert_previous",
	"copy_hand", "grip_die", "lose_die", "hasten", "swap_gems",
	"etch", "grow_faces", "pin_trait", "fog", "flee", "morph", "cling", "blank_next", "random_debuff", "lose_hp",
	"regen_tick", "strength_guard", "poison_safe", "envenom_thorns", "gild_block", "carry_rerolls", "mortar", "graft_pairs", "restart_rail", "enrich_forever",
	"arpeggio", "prize", "quilt", "second_act", "grow_dice", "fight_count", "thorns"]
## What a random debuff (a Hex) may draw: each a debuff that lands a stack at a time by itself.
const RANDOM_DEBUFFS: Array = ["clouded", "die_steal", "dice_dread", "marked", "stun"]
## What an `of_target` amount may read off each target.
const OF_TARGET: Array = ["hp_missing", "afflictions", "block"]
## The creature-only kinds: a skill or an inclusion may not use them.
const CREATURE_KINDS: Array = ["summon", "purge", "burrow", "festering", "scorched", "burn", "die_lock", "steal_gold",
	"empower_next", "rally", "grow_die", "swell", "hold_gem", "bury_socket", "exhibit", "charge",
	"reflect", "mirror", "absorb_color", "blank_face", "roll_again", "end_action",
	"copy_hand", "grip_die", "lose_die", "hasten", "swap_gems",
	"etch", "grow_faces", "pin_trait", "fog", "flee", "morph", "cling", "blank_next"]
## What a Flawless line sets once and for all: a switch, with nothing in it to swell or to go again.
const ONE_SHOT_KINDS: Array = ["strength_guard", "mortar", "poison_safe", "envenom_thorns", "restart_rail", "enrich_forever", "carry_rerolls", "graft_pairs"]
const SCALED_BY_DEFAULT: Array = ["damage", "block", "heal", "gold", "poison", "remove_block", "retain", "regeneration", "spikes", "lifeline", "wager", "detonate", "lose_hp"]
const DEBUFFS: Array = ["poison", "stun", "curse", "dice_dread", "die_steal", "clouded", "dulled", "marked", "max_hp_loss", "gather_poison", "grow_poison",
	"mar_die", "grind_die", "lock_die", "break_die", "downgrade_die", "break_gem",
	"festering", "scorched", "burn", "die_lock", "blank_face", "hold_gem", "bury_socket", "grip_die", "swap_gems", "fog", "cling", "blank_next"]
const HOSTILE: Array = ["damage", "damage_curse", "detonate", "wager", "poison", "stun", "remove_block", "curse", "dice_dread", "die_steal", "clouded", "dulled", "marked", "max_hp_loss",
	"gather_poison", "poison_tick", "grow_poison",
	"mar_die", "grind_die", "lock_die", "break_die", "downgrade_die", "break_gem",
	"festering", "scorched", "burn", "die_lock", "blank_face", "steal_gold", "hold_gem", "bury_socket", "grip_die", "swap_gems", "fog", "cling", "blank_next",
	"random_debuff", "lose_hp"]
## What a creature's hostile effect means by "the enemy": these are turned on the party. A
## creature that names one player, or itself, keeps its aim.
const ENEMY_SIDE_TARGETS: Array = ["enemy", "enemies", "spread", "enemy_behind", "enemy_adjacent", "enemy_weakest", "enemy_random", "hero", "heroes"]
const HERO_PICKS: Array = ["hero_least_block", "hero_most_hp", "hero_most_gold", "hero_top_damage", "hero_top_dealt", "hero_marked", "hero_rerolled"]

const TARGETS: Array = ["self", "ally_low", "allies", "allies_other", "enemy", "enemies", "spread", "enemy_behind", "enemy_adjacent", "enemy_weakest", "enemy_random", "downed_ally", "hero", "heroes",
	"hero_least_block", "hero_most_hp", "hero_most_gold", "hero_top_damage", "hero_top_dealt", "hero_marked", "hero_rerolled", "escort_leader"]
const MODIFIER_KINDS: Array = ["rider", "per_die_damage", "magnitude", "fizzle_on_value", "hp_cost", "carat", "carat_mult",
	"cut_step", "cut_override", "locked", "slotless", "fragile", "lens", "color_also", "next_cut_step", "retrigger_if_previous_fired",
	"copy_previous_inclusion", "adjacent_carat", "always_fires", "fires_twice", "carat_per_depth", "alexandrite",
	"resonance_bonus"]
const LENSES: Array = ["low_as_high", "ones_wild", "held_twice"]
## A rail-wide rank_buff raises carat/cut. Per-stone gem_rank — what Fire Opal, Enrich,
## Polish and Facet use — also supports temporary Clarity, without changing stored
## inclusion slots.
const RANK_BUFFS: Array = ["carat", "cut"]
## What a Mosaic may draw: the six things the six colors do.
const MOSAIC_EFFECTS: Array = ["damage", "block", "poison", "heal", "gold", "resonance"]
## What a Chainmail or a Contagion hands its owner for every gem after it.
const EACH_AFTER_GIFTS: Array = ["block", "spikes", "poison"]
const EFFECT_OPTIONS: Array = ["chain_on_kill", "missing_hp_bonus", "from_result", "remove_all", "revive_block", "scope", "all_faces", "refund_mult", "poison_splash", "pot_mode",
	"piercing", "split_party", "pick", "creature", "pct", "permanent", "shape", "cap", "turns", "cancel_pct", "guard_pct", "store", "release",
	"hurt", "add", "flat", "stones", "of_status", "gift", "overflow", "resonance_cap", "shows", "every_gem", "elite", "best_of", "shrink", "both_ends",
	"of", "pattern", "keep_all", "least",
	## A phantom_step's way: "up" (the default) or "down".
	"dir",
	## A ratchet's direction, and a mosaic's effects by Cut and how fast its goes climb.
	"step", "table", "climb",
	## A creature's action dice (docs/CREATURE_DICE.md): `per_reroll` multiplies the amount by the
	## rerolls its target used this turn, `poison_through` poisons for what got past block,
	## `until` "next_action" takes a status off again as its next action opens, `back`
	## "thrower" sends a reflection at the one who threw the blow, `for_fight` keeps rubble for
	## the fight, `from`/`to`/`count`/`die` say which faces an etch turns into what, `faces`
	## are the moves a die grows, `trait`/`value` the trait a move pins until its next action,
	## `template` the die a new head copies as written (`copy`: one of its dice as it stands now),
	## `fallback` an etch that only runs when the etchings
	## before it in the move found no face (the Assayer's ladder of rates). `from` is also the
	## list a random debuff draws from; `of_target` (see the header) reads each target.
	"per_reroll", "poison_through", "until", "back", "for_fight", "from", "to", "count", "die", "faces", "trait", "value", "template", "copy", "fallback",
	"of_target",
	## A Flawless line (see `DeepStone.apply_flawless`): `flawless` marks an effect the line added,
	## so the screen plays it after the gem's own; `flawless_overflow` a heal whose overflow is the
	## line's; the rest are the small rule changes the lines ask for.
	"flawless", "flawless_overflow", "ring_past_block", "min_procs", "gain_pct", "keeps", "grow", "count_phantoms", "let_ride", "twin_bonus",
	"best_read", "overflow_carat", "lit_double", "every", "all_in", "each", "stolen_phantoms", "grow_self", "plague",
	## The variant Birthstones' (see the header): a kill that is a Trophy, max health that comes empty.
	"trophy", "empty",
	## Barrage's: a hit for each die in the straight (see the header).
	"per_die"]
## How an effect that works on one die or one gem chooses it: `showing` is the face every die
## lies on, `all` every die, `usable` the finest gem a creature could fire itself.
const PICKS: Array = ["high", "low", "random", "heaviest", "hardest", "best", "usable", "showing", "all"]
## How an absorb_color effect chooses the color it drinks.
const ABSORB_PICKS: Array = ["random", "most_used"]
## How a `pot` effect moves money. Everything but "lose" takes what it stakes out of the bank.
const POT_MODES: Array = ["ante", "double", "all", "lose"]
const MODIFY_FIELDS: Array = EFFECT_OPTIONS + ["amount", "repeat", "effect", "target", "mult", "add", "repeat_add", "splash", "kind", "scale"]
const MAX_EFFECTS: int = 6
const MAX_DEPTH: int = 6
const MAX_NODES: int = 60
## Thousand Cuts asks for one hit per point on the highest die, and a face has no ceiling, so
## this is only a guard against a runaway rule: far past any face a run can grow.
const MAX_REPEAT: int = 1000
## The most any count in a fight may hold: a blow, a heal, block, a status's stacks, health,
## pyrite, Resonance. A number that would pass it stays here, and the view writes it as
## Infinite. A whole number wraps round to a huge negative one when it overflows, and a float
## too big for a whole number turns into the same, so without this a big enough combo would
## suddenly do nothing at all. It is far under the 64-bit edge, so two of them added never
## wrap, and every whole number up to it is exact as a float (the browser's port reads it so).
const CEILING: int = 1000000000000000
## An effect whose amount cannot be a fraction — a reroll, a phantom die, a stun — grows by
## happening more often instead. No stone happens more than this many times.
const MAX_PROCS: int = 10
## A coin flip reads its own proc count (a heavier stone stakes more on one toss) instead of
## being tossed again, because a second toss could only lose what the first one won.
const PROC_IN_PLACE: Array = ["coin_flip"]
const CURSE_MAX_STACKS: int = 10
const CURSE_PERCENT: int = 10
const SPARKLE_MAX_STACKS: int = 100
## What one stored Sparkle is worth as generation luck when a stone is found. A full hundred
## stacks is eight points of luck — a real nudge, not the ten-fold guarantee a point each was,
## and inside a mine's carat band it can only lean a stone toward the band's top.
const SPARKLE_LUCK: float = 0.08

# --- amounts -------------------------------------------------------------------------

static func pyrite(unit: Dictionary) -> int:
	return maxi(0, int(unit.get("ore", 0)) + int(unit.get("gold", 0)) + int(unit.get("pyrite_delta", 0)))

static func outgoing_damage(amount: int, statuses: Dictionary) -> int:
	var stacks: int = clampi(int(statuses.get("curse", 0)), 0, CURSE_MAX_STACKS)
	return sat_muldiv(maxi(0, amount), 100 - CURSE_PERCENT * stacks, 100)

static func amount(expr: Variant, c: Dictionary) -> int:
	if expr is int or expr is float:
		return int(expr)
	if not expr is Dictionary:
		return 0
	if expr.has("const"):
		return int(expr.const )
	if expr.has("term"):
		return term(str(expr.term), expr, c)
	if expr.has("rank"):
		return int(c.get(str(expr.rank), 0))
	if expr.has("ladder"):
		var ladder: Array = expr.ladder
		if ladder.is_empty():
			return 0
		return int(ladder[clampi(int(c.get("cut", 0)), 0, ladder.size() - 1)])
	var op: String = str(expr.get("op", "+"))
	var values: Array = []
	for argument in expr.get("args", []):
		values.append(amount(argument, c))
	if values.is_empty():
		return 0
	match op:
		"if": return int(values[1]) if int(values[0]) != 0 else int(values[2])
		"ge": return 1 if int(values[0]) >= int(values[1]) else 0
		"eq": return 1 if int(values[0]) == int(values[1]) else 0
		"+":
			var sum: int = 0
			for v in values:
				sum = sat_add(sum, int(v))
			return sum
		"-":
			var left: int = int(values[0])
			for index in range(1, values.size()):
				left = sat_add(left, -int(values[index]))
			return left
		"*":
			var product: int = 1
			for v in values:
				product = sat_mul(product, int(v))
			return product
		"min":
			var lowest: int = int(values[0])
			for v in values:
				lowest = mini(lowest, int(v))
			return lowest
		"max":
			var highest: int = int(values[0])
			for v in values:
				highest = maxi(highest, int(v))
			return highest
		"floor_div":
			return int(values[0]) / maxi(1, int(values[1])) if values.size() > 1 else int(values[0])
		"pct":
			return sat_floor(float(values[0]) * float(values[1]) / 100.0) if values.size() > 1 else int(values[0])
	return 0

static func count_at_least(a: Dictionary, floor_value: int, of: String = "") -> int:
	## The dice showing `floor_value` or more, a Twin twice and every wild among them; `of` keeps
	## only the even or odd ones (a wild is both), or the held or rerolled ones. After an Equinox
	## (`both_parities`) every die is of either parity, that many times over.
	var parity: bool = of == "even" or of == "odd"
	var dice: Array
	if parity and int(a.get("both_parities", 0)) > 0:
		return DeepHand.weigh(a, DeepHand.matching(a, func(v: int) -> bool: return v >= floor_value)) * int(a.both_parities)
	if parity:
		var odd: bool = of == "odd"
		dice = DeepHand.matching(a, func(v: int) -> bool: return v >= floor_value and (v % 2 == 1) == odd)
	else:
		dice = DeepHand.matching(a, func(v: int) -> bool: return v >= floor_value)
		if of == "held" or of == "rerolled":
			var among: Array = a.get(of + "_ids", [])
			dice = dice.filter(func(id: Variant) -> bool: return among.has(id))
	return DeepHand.weigh(a, dice)

static func term(name: String, node: Dictionary, c: Dictionary) -> int:
	var a: Dictionary = c.get("a", {})
	var trig: Dictionary = c.get("trig", {})
	var unit: Dictionary = c.get("unit", {})
	match name:
		"rolled": return int(c.get("rolled", 0))
		"value": return int(trig.get("value", 0))
		"second": return int(trig.get("second", 0))
		"count": return int(trig.get("count", 0))
		"high", "low", "total", "max_total", "odd", "even", "distinct", "held", "rerolled", "crowns", "high_crown", "low_dice", "high_dice", "high_sum":
			return int(a.get(name, 0))
		"missing": return maxi(0, int(a.get("max_total", 0)) - int(a.get("total", 0)))
		"even_read":
			## The even dice among the ones the trigger read: a Miasma counts only the evens in the
			## handful of highest dice its Cut lets it see.
			var evens: Array = DeepHand.matching(a, func(v: int) -> bool: return v % 2 == 0)
			return DeepHand.weigh(a, trig.get("dice", []).filter(func(id: Variant) -> bool: return evens.has(id)))
		"pairs":
			## Every pair the hand holds whose value clears the trigger's rung. Four or five alike
			## are two pairs, so is a full house; a gem forced to fire matched no rung at all.
			var floor_pair: int = 0 if bool(trig.get("forced", false)) else int(trig.get("need", 0))
			var pairs: int = 0
			for group in a.get("groups", []):
				if int(group.get("value", 0)) >= floor_pair:
					pairs += int(group.get("count", 0)) / 2
			return pairs
		"pair_count":
			## Every pair in the hand, rung or no rung: four or five alike are two, a full house two.
			var found: int = 0
			for group in a.get("groups", []):
				found += int(group.get("count", 0)) / 2
			return found
		"pairs_total":
			## Those pairs' values added up: 4,4,2,2 is 6, and 3,3,3,3 is 6.
			var added: int = 0
			for group in a.get("groups", []):
				added = sat_add(added, sat_mul(int(group.get("value", 0)), int(group.get("count", 0)) / 2))
			return added
		"rerolls_left": return int(unit.get("rerolls", 0))
		"run_kills": return int(c.get("run_kills", 0))
		"run_breaks": return int(c.get("run_breaks", 0))
		"healed_all": return sat_add(int(unit.get("healed", 0)), int(unit.get("overhealed", 0)))
		"self_dots": return int(unit.get("statuses", {}).get("poison", 0)) + int(unit.get("statuses", {}).get("burn", 0))
		"matched":
			## Every die in a set of two or more: the dice that match another.
			var matched: int = 0
			for group in a.get("groups", []):
				if int(group.get("count", 0)) >= 2:
					matched += DeepHand.weigh(a, group.get("dice", []))
			return matched
		"trophies": return int(unit.get("run_counts", {}).get("birthstone:trophies", 0))
		"envenom": return int(unit.get("statuses", {}).get("envenom", 0))
		"crown_steps": return DeepHand.size_steps(a, a.get("crown_ids", []))
		"one_steps": return DeepHand.size_steps(a, a.get("one_ids", []))
		"fight_ones": return int(unit.get("fight_ones", 0))
		"fresh_ones": return int(unit.get("fresh_ones", 0))
		"target_curse": return int(c.get("target_unit", {}).get("statuses", {}).get("curse", 0))
		"colors": return int(c.get("colors", 0))
		"dice": return int(a.get("dice_count", 0))
		"count_value":
			var wanted: int = int(node.get("value", 0))
			return DeepHand.weigh(a, DeepHand.matching(a, func(v: int) -> bool: return v == wanted))
		"count_at_most":
			var ceiling: int = int(node.get("value", 0))
			return DeepHand.weigh(a, DeepHand.matching(a, func(v: int) -> bool: return v <= ceiling))
		"count_at_least":
			var floor_value: int = int(node.get("value", 0))
			return count_at_least(a, floor_value, str(node.get("of", "")))
		"rerolled_total": return int(a.get("rerolled_total", 0))
		"run_high": return int(a.get("straight", {}).get("high", 0))
		"run_length": return int(a.get("straight", {}).get("length", 0))
		"set_value": return int(a.get("best_set", {}).get("value", 0))
		"set_count": return int(a.get("best_set", {}).get("count", 0))
		"sum_low": return int(DeepHand.read(a, maxi(1, int(node.get("value", 1))), false).sum)
		"sum_high": return int(DeepHand.read(a, maxi(1, int(node.get("value", 1))), true).sum)
		"block": return int(unit.get("block", 0))
		"block_lost": return int(unit.get("block_lost", 0))
		"healed": return int(unit.get("healed", 0))
		"dealt": return int(unit.get("dealt", 0))
		"hp": return int(unit.get("hp", 0))
		"max_hp": return int(unit.get("max_hp", 0))
		"hp_missing": return maxi(0, int(unit.get("max_hp", 0)) - int(unit.get("hp", 0)))
		"gold": return int(unit.get("gold", 0))
		"pyrite": return pyrite(unit)
		"pot": return int(unit.get("pot", 0))
		"enemy_poison": return int(c.get("enemy_poison", 0))
		"fizzles": return int(c.get("fizzles", 0))
		## What a creature reads off itself and off the fight (see creatures.gd `context`).
		"swell": return int(unit.get("swell", 0))
		"held_gems": return unit.get("held_gems", []).size()
		"biggest_hit": return int(unit.get("biggest_hit", 0))
		"turns_acted": return int(unit.get("turns_acted", 0))
		"party_heaviest_carat": return int(c.get("party_heaviest_carat", 0))
		"party_best_turn": return int(c.get("party_best_turn", 0))
		"party_richest": return int(c.get("party_richest", 0))
		"party_high_die": return int(c.get("party_high_die", 0))
		"taken_since": return int(c.get("taken_since", 0))
		"strength": return int(unit.get("statuses", {}).get("strength", 0))
		"crown_total": return int(a.get("crown_total", 0))
		## How often this stone has fired this run, and what the rail has rung this fight.
		"run_fires": return int(c.get("run_fires", 0))
		"fight_resonance": return int(unit.get("fight_resonance", 0)) + int(c.get("resonance", 0))
		"living_players": return maxi(1, int(c.get("living_players", c.get("party", 1))))
		"resonance": return int(c.get("resonance", 0))
		"previous_amount": return int(c.get("previous_amount", 0))
		"carat", "cut", "clarity", "depth", "turn", "party":
			return int(c.get(name, 0))
	return 0

static func fill(text: String, numbers: Dictionary, cut_step: int, magnitude: float = 1.0) -> String:
	## A skill's card text with its Cut-dependent numbers written in. `{token}` in the text
	## names an entry in the skill's `numbers`, so a ladder reads the same on the card as it
	## does in the fight and no line of rules text can quietly go stale. A number written
	## `"scale": "steps"` grows with the stone's weight as its effect does (`carat_steps`).
	if numbers.is_empty() or not text.contains("{"):
		return text
	var c: Dictionary = {"cut": cut_step}
	for key in numbers:
		var n: int = amount(numbers[key], c)
		if numbers[key] is Dictionary and str(numbers[key].get("scale", "")) == "steps":
			n = sat_floor(float(n) * (1.0 + carat_steps(magnitude)))
		## `{key#noun}` writes the number and its noun, so a ladder that reads 1 at one Cut
		## and 3 at another never says "1 afflictions".
		var marker: String = "{%s#" % str(key)
		while text.contains(marker):
			var start: int = text.find(marker)
			var stop: int = text.find("}", start)
			if stop < 0:
				break
			var noun: String = text.substr(start + marker.length(), stop - start - marker.length())
			text = text.substr(0, start) + ("%d %s" % [n, noun if n == 1 else noun + "s"]) + text.substr(stop + 1)
		text = text.replace("{%s}" % str(key), str(n))
	return text

static func tokens(text: String) -> Array:
	## Every `{token}` a piece of rules text asks for, with any `#noun` tail dropped.
	var out: Array = []
	var rest: String = text
	while true:
		var open: int = rest.find("{")
		var close: int = rest.find("}", open + 1)
		if open < 0 or close < 0:
			break
		var key: String = rest.substr(open + 1, close - open - 1).split("#")[0]
		if not key.is_empty() and not out.has(key):
			out.append(key)
		rest = rest.substr(close + 1)
	return out

# --- effects -------------------------------------------------------------------------

# --- numbers that stop at the ceiling ---------------------------------------------------------
## Every count that can grow without end goes through these, so it stops at CEILING instead
## of wrapping. Each one is mirrored, to the digit, in the browser's js/sim/rules.js.

static func sat(v: int) -> int:
	return clampi(v, -CEILING, CEILING)

static func sat_add(a: int, b: int) -> int:
	return sat(sat(a) + sat(b))

static func sat_mul(a: int, b: int) -> int:
	## a × b, exact whenever the answer is under the ceiling.
	var f: float = float(a) * float(b)
	if f >= float(CEILING):
		return CEILING
	if f <= -float(CEILING):
		return -CEILING
	return a * b

static func sat_floor(f: float) -> int:
	## A float as a whole number, rounded down. Nothing (NaN) is nought.
	if is_nan(f):
		return 0
	if f >= float(CEILING):
		return CEILING
	if f <= -float(CEILING):
		return -CEILING
	return floori(f)

static func sat_muldiv(x: int, mul: int, div: int) -> int:
	## x × mul ÷ div, cut toward nought the way whole numbers divide.
	return sat_scale(x, mul, 1, div)

static func sat_scale(x: int, a: int, b: int, div: int) -> int:
	## x × a × b ÷ div, cut toward nought, in whole numbers while the product fits in them.
	if div == 0:
		return 0
	var f: float = float(x) * float(a) * float(b) / float(div)
	if f >= float(CEILING):
		return CEILING
	if f <= -float(CEILING):
		return -CEILING
	if absf(float(x) * float(a) * float(b)) < 9.0e18:
		return x * a * b / div
	return int(f)

static func infinite(v: int) -> bool:
	## A count that reached the ceiling: the view writes it as Infinite.
	return absi(v) >= CEILING

static func carat_steps(magnitude: float) -> float:
	## The carat curve less its first step, divided by three: nought at one carat, one at
	## thirteen, three at twenty-four. A whole-number effect reads it as procs (`carat_procs`);
	## a multiplier written `scale: "steps"` grows by it instead, by that many times its own
	## size again (a Bloodletting's 50% is 100% at thirteen carats and 200% at twenty-four),
	## so a heavy stone is worth more without its multiplier running away with the carat curve.
	return maxf(0.0, (magnitude - 1.0) / 3.0)

static func carat_procs(magnitude: float) -> Dictionary:
	## How a whole-number effect answers to weight. It cannot swell by a fraction, so it
	## happens more often instead: the carat curve less its first step, divided by three.
	## The whole part is how many times over it is certain to happen; what is left is the
	## chance of one more. A one-carat stone gets exactly one go, as it always did.
	var steps: float = minf(carat_steps(magnitude), float(MAX_PROCS))
	var whole: int = int(floor(steps))
	var chance: int = int(round((steps - float(whole)) * 100.0))
	if chance >= 100:
		whole += 1
		chance = 0
	var procs: int = clampi(1 + whole, 1, MAX_PROCS)
	return {"procs": procs, "chance": 0 if procs >= MAX_PROCS else chance}

static func default_target(kind: String, hostile_side: String = "enemy") -> String:
	if kind in HOSTILE:
		return hostile_side
	if kind == "revive":
		return "downed_ally"
	return "self"

static func resolve_effect(def: Dictionary, c: Dictionary, magnitude: float, hostile_side: String = "enemy") -> Dictionary:
	## One effect with its numbers filled in. `magnitude` is the stone's multiplier (1.0 for
	## a creature). The amount is floored exactly once, here.
	var kind: String = str(def.get("kind", "damage"))
	var raw: int = amount(def.get("amount", {"const": 0}), c)
	var scale: String = str(def.get("scale", "carat" if kind in SCALED_BY_DEFAULT else "none"))
	## How much the stone's weight multiplies the amount: the whole carat curve, or for a
	## multiplier (`steps`) only a share of it, see `carat_steps`.
	var weight: float = magnitude if scale == "carat" else (1.0 + carat_steps(magnitude) if scale == "steps" else 1.0)
	var final: int = sat_floor(float(raw) * weight) if scale in ["carat", "steps"] else raw
	if def.has("share"):
		## A share of the amount, taken after carat so the weight of the stone is counted
		## before anything is rounded away: 10% of a 6 on a heavy stone is still worth having.
		var share: int = maxi(0, amount(def.share, c))
		var whole: float = float(raw) * weight * float(share) / 100.0
		final = sat_floor(whole)
		if raw > 0 and share > 0:
			final = maxi(1, final)
		raw = sat_floor(float(raw) * float(share) / 100.0)
	var repeat: int = clampi(amount(def.get("repeat", {"const": 1}), c), 0, MAX_REPEAT)
	## Barrage: a hit for each die in the straight, that die's number in the run plus the
	## amount, weighed one hit at a time. The amount is their average, so the count and an Echo
	## read about what they add up to; each hit is told apart by `per_hit` (`hit_amount`),
	## and `per_hit_raw` is what they add up to before the stone's weight (the count's figure).
	var hits: Array = []
	var hits_raw: int = 0
	if str(def.get("per_die", "")) == "straight":
		var run: Dictionary = c.get("a", {}).get("straight", {})
		var added: int = 0
		for index in range(mini(run.get("dice", []).size(), MAX_REPEAT)):
			var each: int = sat_add(int(run.get("low", 0)) + index, raw)
			var landed: int = sat_floor(float(each) * weight) if scale in ["carat", "steps"] else each
			hits.append(landed)
			added = sat_add(added, landed)
			hits_raw = sat_add(hits_raw, each)
		repeat = hits.size()
		final = added / maxi(1, hits.size())
		raw = hits_raw / maxi(1, hits.size())
	## An effect that cannot take a multiplier takes procs instead, unless its author wrote
	## `scale: "none"` on it, which is how an inclusion's rider asks to stay flat.
	var proc: Dictionary = {"procs": 1, "chance": 0} if scale == "carat" or def.has("scale") else carat_procs(magnitude)
	## No cap short of the ceiling (a 9999 one held every blow at 10000 and block at 9999).
	var out: Dictionary = {"kind": kind, "target": str(def.get("target", default_target(kind, hostile_side))),
		"amount": sat(final), "raw": raw, "repeat": repeat, "scaled": scale == "carat",
		"procs": int(proc.procs), "proc_chance": int(proc.chance)}
	out.dice = trig_dice(c)
	if str(def.get("per_die", "")) == "straight":
		out.per_hit = hits
		out.per_hit_ref = out.amount
		out.per_hit_raw = hits_raw
	## A Mosaic works out each go itself: it needs the stone's weight and Cut to do it.
	if kind == "mosaic":
		out.weight = magnitude
		out.cut_step = int(c.get("cut", 0))
	## A face raised by one proc is judged again by the next, against the line the gem's
	## trigger drew: Glimmer under "below 6" lifts a 5 once and then moves on.
	if kind == "upgrade_faces":
		var trig: Dictionary = c.get("trig", {})
		## A gem forced to fire (a Matrix, Always Fires) matched no line, so none is drawn.
		if str(trig.get("kind", "")) in ["below", "at_most"] and not bool(trig.get("forced", false)):
			out.line = {"kind": str(trig.kind), "need": int(trig.get("need", 0))}
	if def.has("cost"):
		out.cost = maxi(0, amount(def.cost, c))
	if def.has("hp_cost"):
		out.hp_cost = maxi(0, amount(def.hp_cost, c))
	for field in EFFECT_OPTIONS + ["splash", "once", "win_mult", "lose_mult", "text", "color", "rank"]:
		if def.has(field):
			out[field] = def[field]
	return out

static func hit_amount(effect: Dictionary, count: int) -> int:
	## What one go of an effect lands. A Barrage (`per_die`) hits with each die of its straight in
	## turn (`per_hit`, see `resolve_effect`), and whatever has changed the amount since it was
	## worked out (an Echo's share, a Flawless line's x, an inclusion's bonus) changes every hit
	## in proportion. Anything else lands its amount every time.
	var hits: Array = effect.get("per_hit", [])
	if hits.is_empty():
		return int(effect.get("amount", 0))
	var each: int = int(hits[count % hits.size()])
	var ref: int = int(effect.get("per_hit_ref", 0))
	if ref <= 0 or int(effect.get("amount", 0)) == ref:
		return each
	return sat_floor(float(each) * float(int(effect.get("amount", 0))) / float(ref))

static func effect_total(effect: Dictionary) -> int:
	## Every go of an effect added up: its amount times its repeats, or a Barrage's hits each.
	var times: int = maxi(1, int(effect.get("repeat", 1)))
	if effect.get("per_hit", []).is_empty():
		return int(effect.get("amount", 0)) * times
	var total: int = 0
	for index in range(times):
		total = sat_add(total, hit_amount(effect, index))
	return total

static func trig_dice(c: Dictionary) -> Array:
	return c.get("trig", {}).get("dice", []).duplicate()

# --- validation ----------------------------------------------------------------------

static func validate_expression(expr: Variant, where: String, depth: int = 1) -> Array:
	if depth > MAX_DEPTH:
		return [where + ": expression nests too deep"]
	if expr is int or expr is float:
		if int(expr) != float(expr):
			return [where + ": whole numbers only"]
		return []
	if not expr is Dictionary:
		return [where + ": must be a number or an object"]
	if expr.has("const"):
		if not (expr.const is int or expr.const is float) or int(expr.const ) != float(expr.const ):
			return [where + ": const must be a whole number"]
		return []
	if expr.has("term"):
		if not str(expr.term) in TERMS:
			return [where + ": unknown term " + str(expr.term)]
		if (str(expr.term).begins_with("count_") or str(expr.term).begins_with("sum_")) and not expr.has("value"):
			return [where + ": " + str(expr.term) + " needs a value"]
		if expr.has("of") and (str(expr.term) != "count_at_least" or not str(expr.of) in COUNT_OF):
			return [where + ": only count_at_least counts among " + ", ".join(COUNT_OF)]
		return []
	if expr.has("rank"):
		return [] if str(expr.rank) in RANKS else [where + ": unknown rank " + str(expr.rank)]
	if expr.has("ladder"):
		if not expr.ladder is Array or expr.ladder.size() != DeepPatterns.STEPS:
			return [where + ": a ladder lists exactly %d values" % DeepPatterns.STEPS]
		return []
	if not str(expr.get("op", "")) in OPS:
		return [where + ": unknown op " + str(expr.get("op", "(none)"))]
	var args: Variant = expr.get("args", null)
	if not args is Array or args.is_empty():
		return [where + ": op needs args"]
	var errors: Array = []
	if str(expr.op) in ["if", "ge", "eq"] and args.size() != (3 if str(expr.op) == "if" else 2):
		errors.append(where + ": wrong conditional argument count")
	for argument in args:
		errors.append_array(validate_expression(argument, where, depth + 1))
	return errors

static func validate_effect(effect: Variant, where: String, hostile_side: String = "enemy") -> Array:
	if not effect is Dictionary:
		return [where + ": must be an object"]
	var errors: Array = []
	for field in effect:
		if not str(field) in EFFECT_OPTIONS + ["kind", "target", "amount", "scale", "repeat", "splash", "once", "win_mult", "lose_mult", "text", "color", "rank", "cost", "share", "hp_cost"]:
			errors.append(where + ": unknown field " + str(field))
	var kind: String = str(effect.get("kind", ""))
	if not kind in EFFECT_KINDS:
		errors.append(where + ": unknown effect kind " + (kind if not kind.is_empty() else "(none)"))
	var target: String = str(effect.get("target", default_target(kind, hostile_side)))
	if not target in TARGETS:
		errors.append(where + ": unknown target " + target)
	if effect.has("scale") and not str(effect.scale) in ["carat", "steps", "none"]:
		errors.append(where + ": scale must be carat or none")
	if kind == "replay_color" and not str(effect.get("color", "")) in DeepContent.color_KEYS + ["ANY"]:
		errors.append(where + ": replay_color names one of the six colors, or ANY")
	if kind == "rank_buff" and not str(effect.get("rank", "")) in RANK_BUFFS:
		errors.append(where + ": rank_buff raises " + " or ".join(RANK_BUFFS))
	if effect.has("cost"):
		errors.append_array(validate_expression(effect.cost, where + " cost"))
	if kind == "gem_rank" and not str(effect.get("rank", "")) in ["carat", "cut", "clarity"]:
		errors.append(where + ": gem_rank needs carat, cut or clarity")
	if effect.has("share"):
		errors.append_array(validate_expression(effect.share, where + " share"))
	if effect.has("scope") and not str(effect.scope) in ["adjacent", "all", "others", "self"]:
		errors.append(where + ": unknown gem scope")
	if effect.has("from_result") and not str(effect.from_result) in ["damage", "gold", "block", "removed", "stolen", "resonance", "healed"]:
		errors.append(where + ": unknown previous result")
	if kind in CREATURE_KINDS and hostile_side != "hero":
		errors.append(where + ": " + kind + " is a creature's move, not a stone's")
	if kind == "ratchet" and not int(effect.get("step", 0)) in [1, -1]:
		errors.append(where + ": a ratchet steps 1 or -1")
	if kind == "mosaic":
		var table: Variant = effect.get("table", null)
		if not table is Dictionary or table.is_empty():
			errors.append(where + ": a mosaic lists its effects in a table")
		else:
			for key in table:
				if not str(key) in MOSAIC_EFFECTS:
					errors.append(where + ": a mosaic draws from " + ", ".join(MOSAIC_EFFECTS))
				elif not table[key] is Array or table[key].size() != DeepPatterns.STEPS:
					errors.append(where + ": a mosaic gives each effect a number for every Cut")
	if kind == "summon" and str(effect.get("creature", "")).is_empty():
		errors.append(where + ": a summon names the creature it brings in")
	if effect.has("pick") and not str(effect.pick) in PICKS:
		errors.append(where + ": unknown pick " + str(effect.pick))
	if kind == "each_after" and not str(effect.get("gift", "")) in EACH_AFTER_GIFTS:
		errors.append(where + ": each_after gives one of " + ", ".join(EACH_AFTER_GIFTS))
	if effect.has("overflow") and not str(effect.overflow) in ["block", "damage", "regeneration", "poison", "charged"]:
		errors.append(where + ": overflow is block, damage, regeneration, poison or charged")
	if effect.has("of_status") and not str(effect.of_status) in ["spikes", "poison", "ward", "block"]:
		errors.append(where + ": of_status reads spikes, poison, ward or block")
	if effect.has("of_target") and not str(effect.of_target) in OF_TARGET:
		errors.append(where + ": of_target reads " + " or ".join(OF_TARGET))
	if kind == "random_debuff":
		var pool: Variant = effect.get("from", null)
		if not pool is Array or pool.is_empty() or pool.any(func(k: Variant) -> bool: return not str(k) in RANDOM_DEBUFFS):
			errors.append(where + ": a random_debuff draws `from` a list of " + ", ".join(RANDOM_DEBUFFS))
	if kind in ["phantom_roll", "bonus_die"] and not str(effect.get("shape", "D6")) in DeepDice.TIERS:
		errors.append(where + ": " + kind + " needs a die shape")
	if effect.has("of") and str(effect.of) != "largest":
		errors.append(where + ": a phantom_roll can only copy the largest die")
	if effect.has("pattern") and not str(effect.pattern) in DeepDice.PATTERNS:
		errors.append(where + ": unknown die pattern " + str(effect.pattern))
	if kind == "absorb_color" and not str(effect.get("color", "random")) in ABSORB_PICKS:
		errors.append(where + ": absorb_color picks one of " + ", ".join(ABSORB_PICKS))
	if kind == "dice_upgrade" and effect.has("cap") and not str(effect.cap) in DeepDice.TIERS:
		errors.append(where + ": dice_upgrade caps at a die shape")
	if kind == "grow_die" and not str(effect.get("shape", "D6")) in DeepDice.TIERS:
		errors.append(where + ": grow_die needs a die shape")
	if kind == "charge":
		if int(effect.get("turns", 0)) < 1:
			errors.append(where + ": a charge takes at least one turn")
		var release: Variant = effect.get("release", null)
		if not release is Array or release.is_empty():
			errors.append(where + ": a charge names what it releases")
		else:
			for r in range(release.size()):
				errors.append_array(validate_effect(release[r], where + " release %d" % (r + 1), hostile_side))
	if kind == "pot" and not str(effect.get("pot_mode", "")) in POT_MODES:
		errors.append(where + ": a pot effect names one of " + ", ".join(POT_MODES))
	if effect.has("amount"):
		errors.append_array(validate_expression(effect.amount, where + " amount"))
	if effect.has("repeat"):
		errors.append_array(validate_expression(effect.repeat, where + " repeat"))
	return errors

static func validate_skill(def: Variant, p: Dictionary) -> Array:
	if not def is Dictionary:
		return ["must be an object"]
	var errors: Array = []
	if str(def.get("name", "")).is_empty():
		errors.append("needs a name")
	if not str(def.get("color", "")) in DeepContent.SKILL_COLORS:
		errors.append("unknown color " + str(def.get("color", "")))
	## A Doublet wears no skill of its own: it takes the previous gem's. Nothing else may.
	if not str(def.get("wears", "")) in ["", "prev"]:
		errors.append("wears must be prev, or be left out")
	if not str(def.get("rarity", "")) in DeepContent.RARITIES:
		errors.append("unknown rarity " + str(def.get("rarity", "")))
	## A gem may count as several of the six: it lists them all, its own color first.
	if def.has("colors"):
		var listed: Variant = def.colors
		if not listed is Array or listed.is_empty() or str(listed[0]) != str(def.get("color", "")):
			errors.append("colors lists every color the gem counts as, its own first")
		else:
			for c in listed:
				if not str(c) in DeepContent.color_KEYS:
					errors.append("colors: unknown color " + str(c))
	if def.has("cut") and not str(def.cut) in DeepContent.TRANSCENDENT_CUTS:
		errors.append("unknown cut " + str(def.cut))
	## A Transcendent is made, never found, so it names the five gems that make it: by the
	## trigger they all wake on, or as a list.
	var transcendent: bool = str(def.get("rarity", "")) == DeepContent.TRANSCENDENT
	if def.has("altar") and def.altar is Dictionary and def.altar.has("trigger"):
		## One trigger, or a list of them when no one of them has five gems (Equinox's odd and even).
		var wakes: Array = def.altar.trigger if def.altar.trigger is Array else [def.altar.trigger]
		var takers: int = 0
		for key in p.get("skills", {}):
			var other: Dictionary = p.skills[key]
			if wakes.has(str(other.get("trigger", {}).get("kind", ""))) and str(other.get("rarity", "")) != DeepContent.TRANSCENDENT and not other.get("tags", []).has("birthstone"):
				takers += 1
		if def.altar.has("from"):
			errors.append("altar: a recipe names a trigger or a list, not both")
		if takers < 5:
			errors.append("altar: fewer than five gems wake on %s" % " or ".join(wakes.map(func(w: Variant) -> String: return str(w))))
	elif def.has("altar"):
		var from: Variant = def.altar.get("from", null) if def.altar is Dictionary else null
		if not from is Array or from.size() < 5:
			errors.append("altar: a recipe lists at least five gems to choose five from")
		else:
			var seen: Array = []
			for key in from:
				if seen.has(str(key)):
					errors.append("altar: %s is listed twice" % str(key))
				seen.append(str(key))
				if not p.get("skills", {}).has(str(key)):
					errors.append("altar: unknown skill " + str(key))
				elif str(p.skills[str(key)].get("rarity", "")) == DeepContent.TRANSCENDENT:
					errors.append("altar: a Transcendent is never offered up")
	elif transcendent:
		errors.append("a Transcendent needs an altar recipe")
	## Every Transcendent that is not an opal counts as all six colors (owner, November 18, 2026).
	if transcendent and str(def.get("color", "")) != DeepContent.OPAL:
		var counted: Array = def.get("colors", []) if def.get("colors", []) is Array else []
		if not DeepContent.color_KEYS.all(func(c: String) -> bool: return counted.has(c)):
			errors.append("a Transcendent counts as all six colors")
	if def.has("absorbs") and (int(def.absorbs) < 1 or int(def.absorbs) != float(def.absorbs)):
		errors.append("absorbs is a whole number of gems, one or more")
	errors.append_array(DeepPatterns.validate(def.get("trigger", null)))
	var effects: Variant = def.get("effects", null)
	if not effects is Array or effects.is_empty():
		errors.append("needs at least one effect")
	else:
		if effects.size() > MAX_EFFECTS:
			errors.append("at most %d effects" % MAX_EFFECTS)
		for index in range(effects.size()):
			errors.append_array(validate_effect(effects[index], "effect %d" % (index + 1)))
	var numbers: Variant = def.get("numbers", {})
	if not numbers is Dictionary:
		errors.append("numbers must be an object")
		numbers = {}
	else:
		for key in numbers:
			errors.append_array(validate_expression(numbers[key], "number " + str(key)))
	var texts: Array = [str(def.get("text", ""))]
	if def.get("flawless", null) is Dictionary:
		texts.append(str(def.flawless.get("text", "")))
	for text in texts:
		for key in tokens(text):
			if not numbers.has(key):
				errors.append("text asks for {%s} but no number of that name is given" % key)
	var flawless: Variant = def.get("flawless", null)
	if flawless != null:
		if not flawless is Dictionary:
			errors.append("flawless must be an object")
		else:
			if flawless.has("when"):
				errors.append_array(validate_expression(flawless.when, "flawless when"))
			if flawless.has("x") and int(flawless.x) < 2:
				errors.append("flawless x multiplies by two or more")
			for index in range(flawless.get("effects", []).size()):
				errors.append_array(validate_effect(flawless.effects[index], "flawless effect %d" % (index + 1)))
			for change in flawless.get("modify", []):
				if not change is Dictionary:
					errors.append("flawless modify entries must be objects")
					continue
				for field in change:
					if not str(field) in MODIFY_FIELDS:
						errors.append("flawless modify: unknown field " + str(field))
				if effects is Array and (int(change.get("effect", 0)) < 0 or int(change.get("effect", 0)) >= effects.size()):
					errors.append("flawless modify points past the effects list")
				for expression in ["amount", "repeat"]:
					if change.has(expression):
						errors.append_array(validate_expression(change[expression], "flawless " + expression))
				if change.has("target") and not str(change.target) in TARGETS:
					errors.append("flawless modify: unknown target " + str(change.target))
				if change.has("kind") and not str(change.kind) in EFFECT_KINDS:
					errors.append("flawless modify: unknown kind " + str(change.kind))
	return errors

static func validate_inclusion(def: Variant, p: Dictionary) -> Array:
	if not def is Dictionary:
		return ["must be an object"]
	var errors: Array = []
	if str(def.get("name", "")).is_empty():
		errors.append("needs a name")
	if not str(def.get("class", "")) in DeepContent.INCLUSION_CLASSES:
		errors.append("unknown class " + str(def.get("class", "")))
	if not str(def.get("rarity", "COMMON")) in DeepContent.RARITIES:
		errors.append("unknown rarity " + str(def.get("rarity", "")))
	var modifiers: Variant = def.get("modifiers", null)
	if not modifiers is Array or modifiers.is_empty():
		errors.append("needs at least one modifier")
		return errors
	for index in range(modifiers.size()):
		var m: Variant = modifiers[index]
		var where: String = "modifier %d" % (index + 1)
		if not m is Dictionary:
			errors.append(where + ": must be an object")
			continue
		var kind: String = str(m.get("kind", ""))
		if not kind in MODIFIER_KINDS:
			errors.append(where + ": unknown modifier " + (kind if not kind.is_empty() else "(none)"))
			continue
		match kind:
			"rider":
				var effects: Variant = m.get("effects", null)
				if not effects is Array or effects.is_empty():
					errors.append(where + ": a rider needs effects")
				else:
					for e in range(effects.size()):
						errors.append_array(validate_effect(effects[e], where + " effect %d" % (e + 1)))
			"lens":
				if not str(m.get("mode", "")) in LENSES:
					errors.append(where + ": unknown lens " + str(m.get("mode", "")))
			"color_also":
				if not str(m.get("color", "")) in DeepContent.color_KEYS:
					errors.append(where + ": unknown color " + str(m.get("color", "")))
			"per_die_damage", "magnitude", "hp_cost", "carat", "carat_mult", "cut_step", "next_cut_step", "adjacent_carat", "resonance_bonus":
				if not (m.get("amount", null) is int or m.get("amount", null) is float):
					errors.append(where + ": needs an amount")
			"fizzle_on_value", "cut_override":
				if not (m.get("value", null) is int or m.get("value", null) is float):
					errors.append(where + ": needs a value")
			"carat_per_depth":
				if not (m.get("below", null) is int or m.get("below", null) is float) or not (m.get("amount", null) is int or m.get("amount", null) is float):
					errors.append(where + ": needs below and amount")
	return errors

static func validate_move(def: Variant, p: Dictionary) -> Array:
	if not def is Dictionary:
		return ["must be an object"]
	var errors: Array = []
	if str(def.get("name", "")).is_empty():
		errors.append("needs a name")
	errors.append_array(DeepPatterns.validate(def.get("trigger", {"kind": "always"})))
	var effects: Variant = def.get("effects", null)
	## A creature's dud face (a stumble, a Still) does nothing at all.
	if str(def.get("kind", "")) == "dud" and effects is Array and effects.is_empty():
		pass
	elif not effects is Array or effects.is_empty():
		errors.append("needs at least one effect")
	else:
		for index in range(effects.size()):
			errors.append_array(validate_effect(effects[index], "effect %d" % (index + 1), "hero"))
	return errors
