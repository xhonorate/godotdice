class_name DeepBattle
extends RefCounted
## A fight, one step at a time.
##
## The host owns a battle state and drives it with three calls: `command()` while players
## plan, `start_resolution()` once every living player has locked, then `step()` until the
## turn ends. Every step resolves exactly one thing (one gem, one creature move, one round of
## poison) and returns the event that describes it, so a screen animates what just happened
## against the state as it now is. Nothing here touches the scene tree and nothing here
## reads content by name: skills, inclusions and creatures come through their data.
##
## Player units carry their rail (stones by socket), their dice and hand, and the rail
## context that gems pass to each other: Resonance, what the previous gem did, a pending
## Cut step or amplifier. After the last socket the character's Birthstone resolves: a fixed
## stone with tiers, every satisfied tier firing on the Resonance the rail built. Enemy
## units carry visible movesets and sequential roll progress. Both sides share one damage pipeline.

## How long each event holds the clock at 1×. A fizzle, or a Birthstone that stays dark, only
## needs long enough to be seen; a gem that fires waits for its bolts to land.
## A creature's beats (its roll, its windup, its blow) were cut by a third on Oct 26 2026: they
## come round every turn and a turn spent watching them ran past the time spent planning it.
## The player's own rail kept its pace. A tick holds for its first round of Poison or Burn
## and TICK_GAP more for every round after it, since the view plays them one at a time; so
## does a gem or a Birthstone that ticks Poison early (`ticks_span`).
const BASE_DURATION: Dictionary = {"turn_begin": 0.8, "resolution_begin": 0.4, "rail_begin": 0.3, "gem_fire": 0.4,
	"gem_fizzle": 0.2, "birthstone": 0.9, "rail_end": 0.3, "skip": 0.6, "enemy_begin": 0.25, "enemy_roll": 0.75, "enemy_ability": 0.47, "enemy_move": 0.35, "enemy_end": 0.2, "tick": 0.6, "battle_over": 1.2,
	## A Finale's echo (`_finale`): the biggest hit of a side's turn, landing again.
	"finale": 0.8,
	## A boss getting back up (`_rise`): the shock, the bar sweeping full and the title card.
	"enemy_rise": 2.8}
## The beat the rounds of a tick are played on, one after another.
const TICK_GAP: float = 0.35
## A combo's windup holds a breath longer than a plain one, and a roll that could decide the
## turn (its rising clacks) holds longer still.
const COMBO_HOLD: float = 0.2
const SUSPENSE_ROLL: float = 2.0
## The beat a run of blows is played on: one bolt every BOLT_GAP, a breath after each effect,
## and the whole run squeezed into HIT_SPAN once there are enough of them to run past it. A
## gem that lands twenty times over (Thousand Cuts) played every blow at a single blow's pace,
## which outlasted the step it belonged to and left the turn moving on underneath it. The
## battle screen paces itself by exactly these, so what is reserved here is what is drawn.
const BOLT_GAP: float = 0.085
const HIT_BREATH: float = 0.16
const HIT_STEP: float = BOLT_GAP + HIT_BREATH
const HIT_SPAN: float = 1.2
## The beat a gem's own arithmetic is counted out on before what it does leaves the socket
## (see `tally_of`): each die it read hops and sends its number to the gem, TALLY_FLIGHT after
## it the number lands; each step that makes the sum into the gem's number (a ×2 its skill
## puts on it, the stone's weight, a Ruby die) is laid on one after another; then the two
## are fused into what flies. Like the blows, the dice and the steps close up as they pile on,
## so five dice and five multipliers still fit. The battle screen plays exactly this beat.
## At 1x every figure stays up long enough to be read: each die's number, each multiplier
## and the box it lands in, the fused figure before it flies. The weight in carats is held
## longest (TALLY_CARAT), since it is the step a stone is chosen for. Quick (a count pace of
## a half) plays all of it in half the time; the fight speed shortens it again.
const TALLY_DIE: float = 0.14
const TALLY_DICE: float = 0.6
const TALLY_FLIGHT: float = 0.2
const TALLY_STEP: float = 0.26
const TALLY_STEPS: float = 1.1
const TALLY_CARAT: float = 1.5
const TALLY_FUSE: float = 0.36
## With the counts off, how long the figure alone is shown before it flies.
const TALLY_GLANCE: float = 0.2
## A Flawless line's own multiplier gets the carat's longer beat in the count.
const TALLY_FLAWLESS: float = 1.5
## The breath between what a gem does and what its Flawless line adds: its sparkle, then the extra.
## Scaled by the count's pace like the rest of the count, and gone at Off.
const FLAWLESS_BEAT: float = 0.32
## What a Flawless line sets up with nothing to show until it happens: it sparkles as it fires.
const FLAWLESS_SETUPS: Array = ["strength_guard", "mortar", "poison_safe", "envenom_thorns", "gild_block", "carry_rerolls", "restart_rail", "enrich_forever"]
## A blow on a lapidary that block takes part of: what came in, the block flying off it, what
## was left to bleed, counted at the health bar before the next thing happens.
const SOAK_SPAN: float = 0.6
## A Birthstone's lit tiers, and Second Wind, are counted out one after another the way a gem
## is (see `birth_count`): the tier's name called out large and standing alone for BIRTH_CALL,
## the number Resonance multiplies, then Resonance itself streaming out of its counter into a
## box of its own for BIRTH_FLOW, then the figure fused and flown; what it does lands before
## the next tier is called (BIRTH_LAND at the least). With the counts off a tier shows its name
## and figure together for BIRTH_GLANCE. The stone lights for BIRTH_LEAD before the first.
const BIRTH_CALL: float = 0.5
const BIRTH_FLOW: float = 0.7
const BIRTH_GLANCE: float = 0.45
const BIRTH_LAND: float = 0.3
const BIRTH_LEAD: float = 0.25
## The effects whose number a tally counts out: one that swells with weight and lands as a
## figure. The first of them a gem fires is its headline.
const TALLY_KINDS: Array = ["damage", "block", "heal", "poison", "gold", "spikes", "regeneration", "retain"]
const HAND_KINDS: Array = ["raise_low", "raise_high", "set_match", "flip_low", "flip_high", "phantom_high", "phantom_low", "graft_pairs", "phantom_step"]
const SELF_KINDS: Array = ["amplify_next", "cut_step_next", "grant_reroll", "retrigger_previous", "quality_bonus", "sparkle",
	"coin_flip", "resonance", "replay_color", "replay_fizzled", "rank_buff", "repeat_next", "void_copy", "gem_rank", "upgrade_faces", "stake", "appraise", "ratchet", "both_parities",
	"fire_neighbours", "force_after", "absorbed",
	"phantom_roll", "rethrow", "gild", "soak", "each_after", "on_block", "fire_birthstone", "spectrum", "stone_chance",
	"double_resonance", "keep_phantoms", "bonus_die", "double_resonance_next", "lose_pyrite", "reflect_blows", "invert_previous",
	"strength_guard", "poison_safe", "envenom_thorns", "gild_block", "carry_rerolls", "mortar", "restart_rail", "enrich_forever"]
## What an Invert gives back for what the gem before it did, in the order it gives it, as
## [effect kind, what it reads, target]. Retain is Block that stays; Regeneration is healing to come.
const INVERTED: Array = [["block", ["damage"], "self"], ["damage", ["block", "retain"], "enemy"],
	["poison", ["heal", "regeneration"], "enemy"], ["heal", ["poison"], "self"], ["marked", ["spikes"], "enemy"],
	["spikes", ["marked"], "self"], ["curse", ["strength"], "enemy"], ["strength", ["curse"], "self"]]
## What a gem does to the other side, as an Invert reads it; everything else it reads is given to its own.
const INVERTED_HOSTILE: Array = ["damage", "poison", "marked", "curse"]
## The six colors and what a Spectrum gives for each of them, as [effect kind, amount, target].
const SPECTRUM_GIFTS: Dictionary = {"RED": ["damage", 3, "enemy"], "BLUE": ["block", 3, "self"], "GREEN": ["heal", 3, "self"],
	"VIOLET": ["poison", 2, "enemy"], "GOLD": ["gold", 2, "self"], "WHITE": ["resonance", 1, "self"]}
## A Hydrophane's drops to a size.
const DROPS_PER_SIZE: int = 3
## How long a rail may grow mid-fight. An Echo adds a gem a turn and nothing else does, so
## this is only there to keep a very long fight from laying out a rail no screen can hold.
const MAX_RAIL: int = 24
## The most gems (and Birthstone firings) one player's rail may play in a turn. Replays,
## Preludes, Geminis and Echoes can set a rail firing on and on; a few rails would never stop
## at all. Past this the rail is spent: what is still queued for it is dropped, its close still
## plays, and the turn goes on. The strongest rails a search can find play about 150.
const RAIL_CAP: int = 200
## The most heads a Crystal Hydra grows back to.
const HYDRA_HEADS: int = 6
## A rail that keeps firing plays out faster and faster (see `rush`): not at all for its first
## RUSH_FROM plays, then RUSH_STEP faster for every play past them, with no ceiling short of
## RUSH_MOST. Fifty plays run at about 10×, the cap at about 48×.
const RUSH_FROM: int = 12
const RUSH_STEP: float = 0.25
const RUSH_MOST: float = 64.0
## What the party's half of a turn is made of. Once the last creature falls these still play
## out, the rail that was firing and every rail queued after it, so a heal, a shield or a
## purse on a later rail is not lost because an ally's gem got there first; nothing else does.
const RUNG_STEPS: Array = ["rail_begin", "gem", "birthstone", "rail_end", "skip"]
const BIRTHSTONE_KINDS: Array = ["replay_rail", "tick_poison", "stone_drop", "pot",
	"arpeggio", "prize", "quilt", "second_act", "grow_dice", "fight_count"]
## What each of the six colors gives when a Patchwork's Quilt pays, as [effect kind, target],
## in the order they are paid.
const QUILT_GIFTS: Dictionary = {"RED": ["damage", "enemy"], "BLUE": ["block", "self"], "GREEN": ["heal", "self"],
	"VIOLET": ["poison", "enemy"], "GOLD": ["gold", "self"], "WHITE": ["charged", "self"]}
## Where a Renown keeps its Trophies: with the run's other counts, so they come out of every
## fight with the fighter (see `DeepDescent._settle_fight`).
const TROPHIES: String = "birthstone:trophies"
## The max health a Birthstone has grown its wearer this run (`run_counts`).
const GROWN: String = "birthstone:grown"
## What a Cleanse clears, a stack at a time in this order (then Dread, then bound dice), and
## what a Combo Breaker sheds whole.
const CLEANSED: Array = ["poison", "burn", "stun", "curse", "marked", "dulled", "clouded", "festering", "scorched"]
## What stops a creature acting: Steadfast halves these, and a Combo Breaker turns them away.
const STOPPERS: Array = ["stun", "die_steal", "clouded", "dice_dread"]

# --- setup -------------------------------------------------------------------------------

static func make_player(id: String, name: String, character_key: String, rail: Array, dice: Array, hp: int = -1, riders: Array = [], worn: String = "") -> Dictionary:
	## A player unit for a fight. `rail` is stones by socket (null for empty), `riders` the
	## Void gems riding each socket, `dice` five die instances. HP, sockets, passive and
	## Birthstone come from the character: `worn` is the key of the variant Birthstone they
	## wear, "" for their first. The rail is kept by socket here; `begin` lays it flat for the fight.
	var character: Dictionary = DeepContent.character(character_key)
	var sockets: Array = character.get("sockets", [DeepContent.SOCKET_RAINBOW]).duplicate()
	var max_hp: int = int(character.get("hp", 60))
	var unit: Dictionary = {"id": id, "name": name, "side": "player", "character": character_key, "sockets": sockets, "rail": rail.duplicate(true), "riders": riders.duplicate(true),
		"birthstone": DeepContent.birthstone_def(character_key, worn).duplicate(true), "birthstone_key": DeepContent.birthstone_key(character_key, worn),
		"flips": 0, "fired_sockets": [], "fizzled_sockets": [], "tailings_paid": {},
		"rank_buff": {"carat": 0, "cut": 0}, "gem_buffs": {}, "buff_sources": {}, "pyrite_delta": 0, "repeat_next": 0, "replaying": false, "stone_drops": 0, "pot": 0,
		"hp": hp if hp >= 0 else max_hp, "max_hp": max_hp, "block": 0, "statuses": {}, "dice": dice.duplicate(true), "hand": [],
		"rerolls": 0, "rerolls_max": 0, "locked": false, "target": "", "passive": character.get("passive", {"kind": "none"}),
		"resonance": 0, "initial_resonance": 0, "previous_fired": false, "previous_amount": 0, "previous_colors": [], "previous_socket": - 1,
		"amplify": 1.0, "cut_step_bonus": 0, "nullify_next": false, "block_lost": 0, "block_lost_accum": 0,
		"healed": 0, "dealt": 0, "dealt_last_turn": 0, "gold": 0, "once": {}, "downed": false, "connected": true,
		"eligible_turn": 1, "buried": [], "clouded": [], "stolen_dice": 0, "granted_rerolls": 0, "sparkle": 0,
		"quality_bonus": 0, "run_mods": {}, "skipped_turn": - 1, "fired_count": 0, "raw_drops": 0, "damp_carry": 0,
		"bonus_dice_next": [], "double_resonance_next": false, "resonance_doubled": false, "streak": 0, "streak_next": 0,
		"last_face": "", "face_shown": "", "change": 0, "change_now": 0, "stats": fresh_stats()}
	DeepStone.normalize_rail(unit)
	return unit

# --- the run's tally -----------------------------------------------------------------------
##
## What a player did, kept on the unit through every fight of the run and read out at the
## lift (the stats screen): running totals and bests, never a log of blows. `gems` keeps the
## same by stone id, for the Crown Jewel. A creature's `stacked_by` names whoever put the last
## Poison or Burn on it, so a tick's damage and its kill are theirs. The fighter carries the
## run's tally into a fight and the run takes it back when the fight settles.

static func fresh_stats() -> Dictionary:
	return {"damage": 0, "overkill": 0, "block": 0, "blocked": 0, "healed": 0, "overheal": 0, "ore": 0, "spent": 0,
		"slain": 0, "slain_wardens": 0, "taken": 0, "downs": 0, "revives": 0, "debuffs": {}, "buffs": {},
		"best_hit": {}, "best_turn": {}, "hands": {}, "rerolls": 0, "rerolls_given": 0, "birthstone": 0, "resonance": 0,
		"turns": 0, "fights": 0, "elites": 0, "wardens": 0, "stones": 0, "gems": {}}

static func stats_of(unit: Dictionary) -> Dictionary:
	## A unit's tally, made whole: a run begun before the tally was kept has only part of it.
	if unit.get("stats", null) is Dictionary and unit.stats.has("gems"):
		return unit.stats
	var whole: Dictionary = fresh_stats()
	if unit.get("stats", null) is Dictionary:
		whole.merge(unit.stats, true)
	unit.stats = whole
	return whole

static func tally_add(unit: Dictionary, key: String, amount: int) -> void:
	## One of the tally's running numbers. Creatures keep no tally.
	if amount == 0 or str(unit.get("side", "")) != "player":
		return
	var tally: Dictionary = stats_of(unit)
	tally[key] = DeepRules.sat_add(int(tally.get(key, 0)), amount)

static func tally_kind(unit: Dictionary, key: String, kind: String, amount: int) -> void:
	## One of the tally's dictionaries (debuffs, buffs, hands), by kind.
	if amount == 0 or kind.is_empty() or str(unit.get("side", "")) != "player":
		return
	var tally: Dictionary = stats_of(unit)
	if not tally.get(key, null) is Dictionary:
		tally[key] = {}
	tally[key][kind] = DeepRules.sat_add(int(tally[key].get(kind, 0)), amount)

static func gem_tally(unit: Dictionary, key: String, amount: int) -> void:
	## The same for the gem firing now, by stone id (see `firing_stone`, which is taken off
	## the unit when the gem is done, so nothing a creature does afterwards is the gem's).
	var id: String = str(unit.get("firing_stone", {}).get("stone_id", ""))
	if amount == 0 or id.is_empty() or str(unit.get("side", "")) != "player":
		return
	var gems: Dictionary = stats_of(unit).gems
	if not gems.has(id):
		gems[id] = {"damage": 0, "block": 0, "healed": 0, "debuffs": 0, "ore": 0, "fires": 0, "best": 0}
	gems[id][key] = DeepRules.sat_add(int(gems[id].get(key, 0)), amount)

static func _note_turn(state: Dictionary, unit: Dictionary, turn: int = -1) -> void:
	## The turn just played against the tally's bests: the most damage in one turn, and the
	## highest Resonance so far. `turn` is the turn it was, when the count has already moved on.
	if str(unit.get("side", "")) != "player":
		return
	var tally: Dictionary = stats_of(unit)
	var dealt: int = int(unit.get("dealt", 0))
	if dealt > int(tally.get("best_turn", {}).get("amount", 0)):
		tally.best_turn = {"amount": dealt, "creature": headline(state), "depth": int(state.get("depth", 0)), "turn": turn if turn >= 0 else int(state.get("turn", 0))}
	tally.resonance = maxi(int(tally.get("resonance", 0)), int(unit.get("resonance", 0)))

static func _note_outcome(state: Dictionary) -> void:
	for unit in state.get("players", []):
		_note_turn(state, unit)

static func headline(state: Dictionary) -> String:
	## The creature a fight is remembered by: its Warden, else the biggest thing in it.
	var best: Dictionary = {}
	for foe in state.get("enemies", []):
		if bool(foe.get("warden", false)):
			return str(foe.get("name", ""))
		if best.is_empty() or int(foe.get("max_hp", 0)) > int(best.get("max_hp", 0)):
			best = foe
	return str(best.get("name", ""))

static func hand_name(a: Dictionary) -> String:
	## The best thing a hand shows, for the tally: five of a kind down to a pair, a straight
	## of five between four of a kind and a full house, all different, or nothing.
	var groups: Array = a.get("groups", [])
	var top: int = int(groups[0].get("count", 0)) if not groups.is_empty() else 0
	var second: int = int(groups[1].get("count", 0)) if groups.size() > 1 else 0
	if top >= 5:
		return "quint"
	if top >= 4:
		return "quad"
	if int(a.get("straight", {}).get("length", 0)) >= 5:
		return "straight"
	if top >= 3 and second >= 2:
		return "full_house"
	if top >= 3:
		return "triple"
	if top >= 2 and second >= 2:
		return "two_pair"
	if top >= 2:
		return "pair"
	if int(a.get("distinct", 0)) >= 5:
		return "distinct"
	return "nothing"

static func begin(players: Array, creature_keys: Array, context: Dictionary, rng_dice: RandomNumberGenerator, rng_creatures: RandomNumberGenerator) -> Dictionary:
	## `threat` is the depth the creatures are bred for, which a run that has pushed on from
	## one mine into the next finds a little deeper than the floor it stands on.
	var state: Dictionary = {"turn": 0, "phase": "planning", "outcome": "", "depth": int(context.get("depth", 1)),
		"threat": int(context.get("threat", context.get("depth", 1))),
		"party": players.size(), "elite": bool(context.get("elite", false)), "warden": bool(context.get("warden", false)),
		"players": players.duplicate(true), "enemies": [], "queue": [], "seq": 0,
		## The weight on the creatures' blows here, which their Poison and Burn carry too.
		"creature_damage_pct": maxi(1, int(round(float(context.get("scale", {}).get("damage", 1.0)) * 100.0))),
		## The share of a creature's blow that gets past Block here (the deep Rift's, `DeepDescent.chip_pct`).
		"chip_pct": clampi(int(context.get("chip_pct", 0)), 0, 100)}
	## Early Enrage: a Hazard tier's creatures enrage sooner and harder.
	if context.has("enrage_turn"):
		state.enrage_turn = int(context.enrage_turn)
		state.enrage_damage = int(context.get("enrage_damage", DeepContent.constant("enrage_damage", 2)))
	## The laws of the keystones the party carries (`DeepDescent.party_laws`): each binds this
	## fight's players and creatures alike (see `law`).
	var laws: Variant = context.get("laws", [])
	if laws is Array and not laws.is_empty():
		state.laws = laws.duplicate()
	## Each rail is laid flat for the fight: a socket's gem, then the Void gems riding it.
	for unit in state.players:
		DeepStone.flatten_rail(unit)
		## What a broken gem grows back as: the rail this hero walked in with.
		unit.initial_rail = unit.rail.duplicate(true)
		## House Money: the Gambler never sits down at an empty table. A share of what he
		## owns is on it before the first die falls, and like everything else staked it has
		## left the bank already — it comes back only if he wins.
		if str(unit.get("passive", {}).get("kind", "")) == "pot_share":
			stake(unit, DeepRules.pyrite(unit) * int(unit.passive.get("amount", 10)) / 100)
	## A Rift Warden is one of the earlier bosses or Wardens remembered with one named trait
	## more, picked by the seed before the fight so every guest sees the same creature. A
	## boss comes back with `bars` bars (three), whatever it had upstairs.
	var extra: Dictionary = {}
	if bool(context.get("remembered", false)) and not creature_keys.is_empty():
		extra = _remembered(str(creature_keys[0]), str(context.get("extra_trait", "")), rng_creatures, int(context.get("bars", 0)))
	## Crown's Court: the boss at this place in the row is one the Rift remembers, with its one
	## trait and a single bar.
	var court: int = int(context.get("court", -1))
	## The bosses someone in the party has already watched get back up: their bars are shown.
	var seen_rise: Array = context.get("seen_rise", [])
	state.next_enemy = 0
	for index in range(creature_keys.size()):
		var key: String = str(creature_keys[index])
		var own: Dictionary = extra if index == 0 else {}
		if index == court:
			own = _remembered(key, "", rng_creatures, -1)
		var foe: Dictionary = DeepCreatures.make(key, _enemy_id(state), state.threat, players.size(), context.get("scale", {}), rng_creatures, own)
		if not own.is_empty():
			foe.remembered = str(own.get("remembered", ""))
		foe.bars_shown = int(foe.get("bars", 1)) > 1 and seen_rise.has(key)
		state.enemies.append(foe)
		_bring_escorts(state, foe, rng_creatures)
	_begin_turn(state, rng_dice, rng_creatures)
	return state

static func _remembered(key: String, chosen: String, rng: RandomNumberGenerator, bars: int = 0) -> Dictionary:
	## What a creature the Rift remembers comes back with: one named trait more, never one it
	## has or is written to take as it rises, picked by the seed before the fight so every
	## guest sees the same creature. It is called after it: "The Jagged Drill". `bars` above
	## nothing asks for that many bars (`DeepCreatures.rises_for`); below, for one only.
	var def: Dictionary = DeepContent.creature(key)
	var has: Array = def.get("traits", {}).keys()
	for written in def.get("rising", {}).get("rises", []):
		has.append_array(written.get("traits", {}).keys())
	var remembered: String = chosen
	if remembered.is_empty():
		remembered = DeepContent.roll_trait(rng, has)
	var extra: Dictionary = {}
	if not remembered.is_empty():
		extra = {"named": remembered, "traits": {remembered: DeepContent.REMEMBERED_VALUES.get(remembered, true)}, "remembered": remembered}
	if bars > 0:
		extra.bars = bars
	elif bars < 0:
		extra.one_bar = true
	return extra

static func enrage_turn(state: Dictionary) -> int:
	## The turn a fight's creatures enrage on: the pack's, or sooner under Early Enrage.
	return int(state.get("enrage_turn", DeepContent.constant("enrage_turn", 7)))

static func enrage_step(state: Dictionary) -> int:
	## How much harder every blow lands for each turn of enrage.
	return int(state.get("enrage_damage", DeepContent.constant("enrage_damage", 2)))

static func _enemy_id(state: Dictionary) -> String:
	var id: String = "e%d" % int(state.get("next_enemy", 0))
	state.next_enemy = int(state.get("next_enemy", 0)) + 1
	return id

static func _bring_escorts(state: Dictionary, leader: Dictionary, rng: RandomNumberGenerator) -> void:
	## The creatures written in beside it: a Prismarch's prisms, a Heartrot's tendrils. They
	## stand either side of it in turn, the first on its right (as a summons does), so the
	## leader holds the middle of the row; they are bred to the same depth, and the leader
	## knows them by id.
	var right: Array = []
	var left: Array = []
	for key in DeepCreatures.definition(leader).get("escorts", []):
		var escort: Dictionary = DeepCreatures.make(str(key), _enemy_id(state), int(leader.get("depth", state.threat)), state.players.size(), leader.get("scale", {}), rng)
		escort.escort_of = str(leader.id)
		escort.summoned = true
		(right if right.size() <= left.size() else left).append(escort)
		leader.escorts.append(str(escort.id))
	if right.is_empty():
		return
	## The first on the left stands nearest the leader.
	left.reverse()
	var at: int = state.enemies.find(leader)
	state.enemies = state.enemies.slice(0, at) + left + [leader] + right + state.enemies.slice(at + 1)

static func default_target(foes: Array) -> Dictionary:
	## Who a hero's blows go at when they have not chosen: the Warden when one stands, since
	## its escorts stand either side of it, else the first creature in the row.
	for foe in foes:
		if bool(foe.get("warden", false)):
			return foe
	return foes[0] if not foes.is_empty() else {}

static func targetable(units: Array) -> Array:
	## The creatures a gem can reach: alive, and not under the floor.
	return living(units).filter(func(u: Dictionary) -> bool: return not bool(u.get("burrowed", false)))

static func max_creatures() -> int:
	return int(DeepContent.constant("max_creatures", 4))

static func summon(state: Dictionary, source: Dictionary, key: String, count: int, rng: RandomNumberGenerator) -> Array:
	## Creatures called into the fight beside the caller, as many as there is room for: a
	## fight never holds more than `max_creatures` standing. They act from the next turn.
	var made: Array = []
	for _each in range(maxi(0, count)):
		if living(state.enemies).size() >= max_creatures():
			break
		var foe: Dictionary = DeepCreatures.make(key, _enemy_id(state), int(source.get("depth", state.get("threat", 1))), state.players.size(), source.get("scale", {}), rng)
		foe.summoned = true
		foe.summoned_by = str(source.id)
		## A Heartrot growing a tendril: what it grows is one of its escorts, and feeds it.
		if DeepCreatures.definition(source).get("escorts", []).has(key):
			foe.escort_of = str(source.id)
			source.escorts.append(str(foe.id))
		DeepCreatures.prepare(foe)
		DeepCreatures.refresh_bonuses(foe, state)
		## Either side of the caller in turn, the first on its right, so a boss that calls two
		## rats stands between them instead of at the end of a line.
		var at: int = state.enemies.find(source)
		if at < 0:
			state.enemies.append(foe)
		else:
			var left: int = 0
			var right: int = 0
			for index in range(state.enemies.size()):
				if str(state.enemies[index].get("summoned_by", "")) == str(source.id) and int(state.enemies[index].get("hp", 0)) > 0:
					if index < at:
						left += 1
					elif index > at:
						right += 1
			state.enemies.insert(at + 1 if right <= left else at, foe)
		made.append(str(foe.id))
	return made

# --- planning ----------------------------------------------------------------------------

static func player(state: Dictionary, id: String) -> Dictionary:
	for unit in state.get("players", []):
		if str(unit.id) == id:
			return unit
	return {}

static func enemy(state: Dictionary, id: String) -> Dictionary:
	for unit in state.get("enemies", []):
		if str(unit.id) == id:
			return unit
	return {}

static func living(units: Array) -> Array:
	return units.filter(func(u: Dictionary) -> bool: return int(u.get("hp", 0)) > 0 and not bool(u.get("downed", false)))

static func aim(unit: Dictionary) -> String:
	## Who this player's gems are firing at. Through a resolution that is the creature they
	## were locked in against, whatever has been clicked since: a turn already thrown cannot
	## be redirected halfway.
	return str(unit.get("firing_target", unit.get("target", "")))

static func command(state: Dictionary, player_id: String, cmd: Dictionary, rng_dice: RandomNumberGenerator) -> Dictionary:
	## Rerolls, locking and targeting. Returns {ok, error, event}.
	## Targeting is the one thing that answers while a turn resolves: it names who the NEXT
	## turn goes at, which is worth choosing while watching this one land, and it cannot
	## reach the blows already in the air.
	if str(state.get("phase", "")) != "planning" and str(cmd.get("kind", "")) != "target":
		return _refuse("the turn is already resolving")
	var unit: Dictionary = player(state, player_id)
	if unit.is_empty():
		return _refuse("no such player")
	if bool(unit.get("downed", false)):
		return _refuse("a downed player cannot act")
	var kind: String = str(cmd.get("kind", ""))
	match kind:
		"reroll":
			if bool(unit.get("locked", false)):
				return _refuse("you have locked in")
			if int(unit.get("rerolls", 0)) <= 0:
				return _refuse("no rerolls left")
			_test_vow(unit, "no_rerolls")
			var wanted: Array = cmd.get("dice", []).map(func(d: Variant) -> String: return str(d))
			var allowed: Array = DeepDice.rerollable(unit.hand)
			var chosen: Array = wanted.filter(func(d: String) -> bool: return allowed.has(d))
			## All or Nothing: the Gambler throws the whole bowl again or none of it; under a
			## Paradox Moth's lantern so does everyone.
			var paradox: bool = living(state.enemies).any(func(f: Dictionary) -> bool: return DeepCreatures.has_trait(f, "reroll_all"))
			if all_or_nothing(unit) or paradox:
				chosen = allowed.duplicate()
			if chosen.is_empty():
				return _refuse("choose dice to reroll")
			unit.hand = DeepDice.reroll(unit.hand, unit.dice, chosen, rng_dice)
			unit.rerolls = int(unit.rerolls) - 1
			unit.rerolled = int(unit.get("rerolled", 0)) + 1
			## Which dice went again this turn: a Paradox Moth's Unravel picks one of them.
			var again: Array = unit.get("rerolled_dice", []).duplicate()
			for id in chosen:
				if not again.has(id):
					again.append(id)
			unit.rerolled_dice = again
			tally_add(unit, "rerolls", 1)
			var loaded: Array = _loaded(unit, chosen, rng_dice)
			## The new faces against a Warden's rules (W3): what counts for nothing, and what a
			## Hall of Mirrors takes for every die that now matches another.
			numb_hand(state, unit)
			var toll: Dictionary = set_toll(state, unit)
			var dues: Dictionary = _pay_dues(state, unit, chosen)
			var crowned: Array = _crowns_rolled(unit, unit.hand.filter(func(r: Dictionary) -> bool: return chosen.has(str(r.get("die_id", "")))), true)
			## A lantern's price: every creature that gifts rerolls takes blood for each one
			## spent (a Will-o'-Wisp twice as much), and a Cinder Moth scorches instead.
			var drain: int = 0
			var scorch: int = 0
			for foe in living(state.enemies):
				## Only a creature written with a price takes one: the action-dice lanterns are free.
				if DeepCreatures.has_trait(foe, "gift_rerolls"):
					drain += DeepCreatures.trait_value(foe, "reroll_drain", 0)
					scorch += DeepCreatures.trait_value(foe, "reroll_scorch", 0)
			if drain > 0:
				for victim in living(state.players):
					victim.hp = maxi(1, int(victim.hp) - drain)
			if scorch > 0:
				for victim in living(state.players):
					victim.statuses.scorched = int(victim.statuses.get("scorched", 0)) + scorch
			return {"ok": true, "event": _event(state, "reroll", {"unit": player_id, "dice": chosen, "hand": unit.hand.duplicate(true),
				"rerolls": unit.rerolls, "drain": drain, "scorch": scorch, "loaded": loaded, "dues": dues, "resonance": int(unit.resonance), "crowned": crowned, "toll": toll})}
		"flip":
			## Sleight turns a die over onto a face of the opposite parity. See `shift_face`.
			if bool(unit.get("locked", false)):
				return _refuse("you have locked in")
			if int(unit.get("flips", 0)) <= 0:
				return _refuse("no parity shift left this turn")
			var wanted_id: String = str(cmd.get("die", ""))
			for roll in unit.hand:
				if str(roll.get("die_id", "")) != wanted_id or bool(roll.get("phantom", false)):
					continue
				var refusal: String = shift_refusal(unit, roll)
				if not refusal.is_empty():
					return _refuse(refusal)
				var face: int = shift_face(unit, roll)
				var die: Dictionary = _die_of(unit, wanted_id)
				roll.value = DeepDice.face_value(die.faces[face])
				roll.face = face
				roll.erase("shown")
				roll.erase("counted")
				roll.flipped = true
				unit.flips = int(unit.flips) - 1
				numb_hand(state, unit)
				return {"ok": true, "event": _event(state, "flip", {"unit": player_id, "die": wanted_id, "value": int(roll.value),
					"hand": unit.hand.duplicate(true), "flips": int(unit.flips)})}
			return _refuse("no such die")
		"lock":
			unit.locked = true
			return {"ok": true, "event": _event(state, "lock", {"unit": player_id})}
		"unlock":
			## Locking in can be taken back only while there is still something to do with the
			## hand: a reroll or a shift left to spend. With neither, the dice are as they will be.
			if int(unit.get("rerolls", 0)) <= 0 and int(unit.get("flips", 0)) <= 0:
				return _refuse("nothing left to change: no rerolls or shifts")
			unit.locked = false
			return {"ok": true, "event": _event(state, "unlock", {"unit": player_id})}
		"target":
			var foe: Dictionary = enemy(state, str(cmd.get("enemy", "")))
			if foe.is_empty() or int(foe.hp) <= 0:
				return _refuse("no such creature")
			unit.target = str(foe.id)
			return {"ok": true, "event": _event(state, "target", {"unit": player_id, "enemy": unit.target})}
		"ping":
			## A party ping (X4, December 15, 2026): a mark on a creature for the rest of the
			## party, in this player's seat color, until the turn ends. Again on the same
			## creature with the same word takes it off.
			var marked: Dictionary = enemy(state, str(cmd.get("enemy", "")))
			var word: String = str(cmd.get("mark", ""))
			if marked.is_empty() or int(marked.hp) <= 0:
				return _refuse("no such creature")
			if not word in PING_MARKS:
				return _refuse("mark it Mine, Focus or Stun it")
			if not state.has("pings"):
				state.pings = {}
			var had: Dictionary = state.pings.get(player_id, {})
			if str(had.get("enemy", "")) == str(marked.id) and str(had.get("mark", "")) == word:
				state.pings.erase(player_id)
				return {"ok": true, "event": _event(state, "ping", {"unit": player_id, "enemy": str(marked.id), "mark": "", "off": true})}
			state.pings[player_id] = {"enemy": str(marked.id), "mark": word}
			return {"ok": true, "event": _event(state, "ping", {"unit": player_id, "enemy": str(marked.id), "mark": word})}
	return _refuse("unknown battle command " + kind)

## A party ping's words (X4): this one is mine, everyone hit this one, stun this one.
const PING_MARKS: Array = ["mine", "focus", "stun"]

## Sleight (Puck's shift) turns one die over onto a face of the other parity: the face whose
## number mirrors the one it shows (a 2 on a d6 to its 5, as a real die's opposite sides add
## up) when the die has that face, else the nearest number of the other parity it does have.
## It only ever lands on a plain face the die really carries, so the die is shown turned over
## rather than reading a number it has no face for, and a die whose faces are all odd or all
## even (an Even or Odd pattern, a Stretched die) cannot be shifted at all.

static func _die_of(unit: Dictionary, die_id: String) -> Dictionary:
	for die in unit.get("dice", []):
		if str(die.get("id", "")) == die_id:
			return die
	return {}

static func shift_face(unit: Dictionary, roll: Dictionary) -> int:
	## The face Sleight would turn this roll onto, or -1 when there is none.
	var die: Dictionary = _die_of(unit, str(roll.get("die_id", "")))
	var faces: Array = die.get("faces", [])
	var previous: int = int(roll.get("value", 1))
	var mirror: int = maxi(1, int(roll.get("top", DeepDice.top(die)))) + 1 - previous
	var best: int = -1
	for index in range(faces.size()):
		if str(faces[index].get("kind", "plain")) != "plain":
			continue
		var value: int = DeepDice.face_value(faces[index])
		if value <= 0 or value % 2 == previous % 2:
			continue
		var distance: int = absi(value - mirror)
		var best_distance: int = absi(DeepDice.face_value(faces[best]) - mirror) if best >= 0 else 0
		## Nearest the mirror; between two as near, the one nearer what it showed.
		if best < 0 or distance < best_distance or (distance == best_distance and absi(value - previous) < absi(DeepDice.face_value(faces[best]) - previous)):
			best = index
	return best

static func shift_refusal(unit: Dictionary, roll: Dictionary) -> String:
	## Why Sleight cannot shift this roll, or "".
	if bool(roll.get("phantom", false)):
		return "a phantom die cannot be shifted"
	if str(roll.get("kind", "plain")) != "plain":
		return "only a plain face can be shifted"
	if _die_of(unit, str(roll.get("die_id", ""))).is_empty():
		return "no such die"
	if shift_face(unit, roll) < 0:
		return "that die has no face of the other parity to turn to"
	return ""

static func ready_to_resolve(state: Dictionary) -> bool:
	if str(state.get("phase", "")) != "planning":
		return false
	for unit in state.get("players", []):
		if bool(unit.get("downed", false)) or not bool(unit.get("connected", true)):
			continue
		if not bool(unit.get("locked", false)):
			return false
	return true

static func force_lock(state: Dictionary) -> void:
	## A disconnected or slow player's hand is locked as it stands.
	for unit in state.get("players", []):
		unit.locked = true

# --- resolution --------------------------------------------------------------------------

static func start_resolution(state: Dictionary) -> Dictionary:
	if str(state.get("phase", "")) != "planning":
		return {}
	state.phase = "resolving"
	## A party's pings are for the turn they were made in.
	state.erase("pings")
	var queue: Array = []
	for unit in state.players:
		## Whoever each player is pointed at as the turn begins is who their gems fire at,
		## and nothing clicked between here and the end of it moves that.
		unit.firing_target = str(unit.get("target", ""))
		if bool(unit.get("downed", false)):
			continue
		if int(unit.get("eligible_turn", 1)) > int(state.turn):
			queue.append({"kind": "skip", "unit": unit.id, "why": "revived"})
			continue
		queue.append({"kind": "rail_begin", "unit": unit.id})
		for socket in range(unit.rail.size()):
			if unit.rail[socket] is Dictionary:
				queue.append({"kind": "gem", "unit": unit.id, "socket": socket})
		if not unit.get("birthstone", {}).is_empty():
			queue.append({"kind": "birthstone", "unit": unit.id})
		queue.append({"kind": "rail_end", "unit": unit.id})
		## Their pet throws its own die once their rail has run (docs/ODDITIES_DEC14.md R3).
		var pal: Dictionary = pet_of(state, str(unit.id))
		if not pal.is_empty() and int(pal.get("hp", 0)) > 0:
			queue.append({"kind": "pet", "unit": str(pal.id)})
	## Finale (the Crown Keystone's law): one echo for the party once every rail has run, while
	## the creatures' Block still stands as the rails left it, and one for the creatures once
	## they have all acted, before the tick (`_finale`).
	var finale: bool = law(state, "FINALE")
	if finale:
		state.erase("finale")
		queue.append({"kind": "finale", "side": "player"})
	queue.append({"kind": "creatures_begin"})
	for foe in state.enemies:
		if int(foe.hp) <= 0:
			continue
		queue.append({"kind": "enemy_begin", "unit": foe.id})
	if finale:
		queue.append({"kind": "finale", "side": "enemy"})
	queue.append({"kind": "tick"})
	queue.append({"kind": "mortar"})
	queue.append({"kind": "turn_end"})
	state.queue = queue
	return _event(state, "resolution_begin", {})

static func done(state: Dictionary) -> bool:
	return str(state.get("phase", "")) == "over"

static func has_steps(state: Dictionary) -> bool:
	## True while `step()` still has something to say: the turn is resolving, or the fight
	## just ended and its closing event has not been sent.
	var phase: String = str(state.get("phase", ""))
	return phase == "resolving" or (phase == "over" and not bool(state.get("announced", false)))

static func step(state: Dictionary, rng_dice: RandomNumberGenerator, rng_creatures: RandomNumberGenerator) -> Dictionary:
	## Resolve one thing and describe it. Returns an empty dictionary when there is nothing
	## to resolve (planning, or the fight is over).
	if str(state.get("phase", "")) == "over":
		## The blow that ended the fight carried a battle_over flag; this is the event that
		## closes the fight on its own, sent exactly once.
		if bool(state.get("announced", false)):
			return {}
		state.announced = true
		state.queue = []
		return _event(state, "battle_over", {"outcome": str(state.outcome), "turns": int(state.turn)})
	if str(state.get("phase", "")) != "resolving":
		return {}
	while not state.queue.is_empty():
		var s: Dictionary = state.queue.pop_front()
		if bool(state.get("cleared", false)) and not str(s.get("kind", "")) in RUNG_STEPS:
			## The last creature fell while a rail was firing and that rail has run out:
			## nothing else in the turn is played, and the fight ends here.
			_close_cleared(state)
			return step(state, rng_dice, rng_creatures)
		var event: Dictionary = _perform(state, s, rng_dice, rng_creatures)
		if not event.is_empty():
			return event
	if bool(state.get("cleared", false)):
		_close_cleared(state)
		return step(state, rng_dice, rng_creatures)
	## The queue ran dry without a turn_end: close the turn anyway.
	return _perform(state, {"kind": "turn_end"}, rng_dice, rng_creatures)

static func _perform(state: Dictionary, s: Dictionary, rng_dice: RandomNumberGenerator, rng_creatures: RandomNumberGenerator) -> Dictionary:
	match str(s.kind):
		"skip":
			return _event(state, "skip", {"unit": s.unit, "why": str(s.get("why", "stun"))})
		"rail_begin":
			var unit: Dictionary = player(state, str(s.unit))
			if unit.is_empty() or bool(unit.get("downed", false)):
				_drop_steps(state, str(s.unit))
				return {}
			if int(unit.statuses.get("stun", 0)) > 0:
				unit.statuses.stun = int(unit.statuses.stun) - 1
				_drop_steps(state, str(s.unit))
				return _event(state, "skip", {"unit": unit.id, "why": "stun"})
			unit.resonance = int(unit.get("initial_resonance", 0))
			unit.previous_fired = false
			unit.previous_amount = 0
			unit.previous_colors = []
			unit.previous_socket = -1
			unit.amplify = 1.0
			unit.nullify_next = false
			unit.cut_step_bonus = 0
			unit.fired_sockets = []
			unit.fizzled_sockets = []
			unit.tailings_paid = {}
			unit.repeat_next = 0
			unit.replaying = false
			unit.fired_count = 0
			unit.rail_plays = 0
			unit.damp_carry = 0
			unit.force_after = {}
			unit.fired_colors = []
			## An Equinox's word holds for the turn it fired in.
			unit.parity_both = 0
			unit.gem_results = {}
			unit.resonance_mult = 1
			unit.second_act = false
			## A Flawless Lodestone: a turn begun Charged, the first gem to fire goes twice.
			if int(unit.initial_resonance) > 0:
				for stone in _flawless_gems(unit, "charged_first"):
					unit.repeat_next = 1
					_flawless_note(state, unit, str(stone.get("id", "")), "charged_first")
					break
			if str(unit.get("passive", {}).get("kind", "")) == "first_gem_cut_step":
				unit.cut_step_bonus = int(unit.passive.get("amount", 1))
			## Second Wind is paid at rail_end, on the Resonance the rail built; the rerolls it
			## banks are already counted here, because planning is over.
			numb_hand(state, unit)
			tally_kind(unit, "hands", hand_name(DeepHand.analyze(unit.hand)), 1)
			## A hand on which nothing of this rail fires plays as one quick beat (P3, November 13,
			## 2026): its steps are marked quiet, and its fizzles are not paced one by one.
			var quiet: bool = _rail_quiet(state, unit)
			if quiet:
				for q in state.queue:
					if str(q.get("unit", "")) == str(unit.id) and str(q.get("kind", "")) in ["gem", "birthstone"]:
						q.quiet = true
			return _event(state, "rail_begin", {"unit": unit.id, "unused_rerolls": int(unit.get("rerolls", 0)), "healed": 0, "resonance": int(unit.resonance), "nothing_fires": quiet})
		"gem":
			var unit: Dictionary = player(state, str(s.unit))
			if unit.is_empty() or bool(unit.get("downed", false)) or done(state):
				return {}
			if _spent(unit):
				return _spend_rail(state, unit)
			var fired: Dictionary = resolve_gem(state, unit, int(s.socket), {"retrigger": bool(s.get("retrigger", false)), "scale": int(s.get("scale", 100)),
				"replay": bool(s.get("replay", false)), "force": bool(s.get("force", false)), "as_skill": str(s.get("as_skill", "")), "each": s.get("each", {}),
				"quiet": bool(s.get("quiet", false))}, rng_dice)
			if str(fired.get("kind", "")) == "gem_fire":
				unit.last_fire = _fire_sum(fired.get("effects", []))
			return fired
		"pet":
			return _pet_act(state, s, rng_dice)
		"mortar":
			return _fire_mortars(state, rng_dice)
		"birthstone":
			var unit: Dictionary = player(state, str(s.unit))
			if unit.is_empty() or bool(unit.get("downed", false)) or done(state):
				return {}
			if _spent(unit):
				return _spend_rail(state, unit)
			var stone_step: Dictionary = resolve_birthstone(state, unit, {"replay": bool(s.get("replay", false)), "share": int(s.get("share", 100))}, rng_dice)
			return _quiet_step(stone_step, bool(s.get("quiet", false)) and not bool(stone_step.get("fired", true)))
		"rail_end":
			var unit: Dictionary = player(state, str(s.unit))
			if unit.is_empty():
				return {}
			## Second Wind: the Knight banks the rerolls he did not spend, each one worth the
			## Resonance his rail just built. It is paid here because at rail_begin there is
			## no Resonance yet to pay it with.
			var resonance: int = int(unit.get("resonance", 0))
			## The rail has closed: its plays are no longer hurrying anything (see `rush`).
			unit.rail_plays = 0
			## Everything this rail rang goes on the fight's tally, which a Crescendo reads.
			unit.fight_resonance = DeepRules.sat_add(int(unit.get("fight_resonance", 0)), resonance)
			var unused: int = int(unit.get("rerolls", 0))
			var healed: int = 0
			## Counted out like a Birthstone's tier: the rerolls left, times the Resonance.
			var count: Dictionary = {}
			if str(unit.get("passive", {}).get("kind", "")) == "heal_resonance_per_unused_reroll" and unused > 0 and resonance > 0:
				healed = _heal(unit, DeepRules.sat_mul(resonance, unused))
				count = {"name": str(unit.passive.get("name", "Second Wind")), "line": "%d unspent %s" % [unused, "reroll" if unused == 1 else "rerolls"],
					"pace": count_pace(state), "kind": "heal", "target": str(unit.id), "repeat": 1, "res": resonance, "coef": unused,
					"coef_what": "rerolls", "amount": DeepRules.sat_mul(resonance, unused), "healed": healed, "adds": [], "also": []}
				## At full health it heals nothing: a grey pill, not a count (F1, November 13, 2026).
				if healed <= 0:
					count.nothing = "nothing to heal"
			## The last rail of the turn has had its say since the last creature fell: now the
			## fight is won. An ally's rail still queued after this one fires first.
			if bool(state.get("cleared", false)) and not _rail_firing(state):
				_close_cleared(state)
			return _event(state, "rail_end", {"unit": unit.id, "resonance": resonance, "unused_rerolls": unused, "healed": healed, "count": count,
				"duration": BASE_DURATION.rail_end + (birth_span(count) + BIRTH_LAND if not count.is_empty() else 0.0)})
		"creatures_begin":
			## A creature's block has stood through one volley of gems; whatever is left of it
			## falls away as the creatures take their turn.
			for foe in state.enemies:
				_reset_defenses(foe)
				foe.rally_bonus = 0
				## The Spore Mother: a turn that hurt her hard enough puts her countdown back. What
				## counts is everything she has lost since she last acted: the rails, and the
				## poison that bit her at the end of the turn before.
				var held: int = DeepCreatures.trait_value(foe, "countdown_reset", 0)
				if held > 0 and int(foe.hp) > 0 and (int(foe.get("hp_at_turn", foe.hp)) - int(foe.hp)) * 100 >= int(foe.max_hp) * held:
					var reset: bool = false
					for move in DeepCreatures.moves_for(foe):
						if str(move.get("trigger", {}).get("kind", "")) == "countdown":
							if not foe.get("countdowns", null) is Dictionary:
								foe.countdowns = {}
							if DeepCreatures.countdown_in(foe, move) < int(move.trigger.get("amount", 1)):
								reset = true
							foe.countdowns[str(move.get("name", ""))] = int(move.trigger.get("amount", 1))
					if reset:
						foe.countdown_held = true
			return {}
		"enemy_begin":
			var foe: Dictionary = enemy(state, str(s.unit))
			if foe.is_empty() or int(foe.hp) <= 0 or done(state):
				return {}
			## Down on its last point since the party's turn: it gets back up, and then acts
			## (the owner's pick; `rise_then_acts` 0 makes getting up its whole action).
			if bool(foe.get("fallen", false)):
				var goes_on: bool = int(DeepContent.constant("rise_then_acts", 1)) > 0
				if goes_on:
					state.queue.push_front({"kind": "enemy_begin", "unit": foe.id})
				var risen: Dictionary = _rise(state, foe, rng_creatures, goes_on)
				if not goes_on:
					DeepCreatures.finish(foe)
				return risen
			DeepCreatures.prepare(foe)
			DeepCreatures.refresh_bonuses(foe, state)
			foe.acting = true
			foe.beat = "begin"
			foe.suppressed = mini(foe.dice.size(), int(foe.get("stolen_dice", 0)))
			foe.stolen_dice = 0
			## Back for its action after a Combo Breaker (below): the opening already ran once and
			## finds nothing left to do a second time; what it found then is carried in (`resume`).
			var fields: Dictionary = s.get("resume", {"unit": foe.id}).duplicate()
			## Up out of the floor: it can be hit again, and its first die may bring it up biting.
			if bool(foe.get("burrowed", false)):
				foe.burrowed = false
				foe.emerging = true
				fields.emerged = true
			## What it did to itself last turn wears off as it acts again: the blows it was
			## sending back, the colors it was drinking.
			if int(foe.get("reflect", 0)) > 0 or not foe.get("absorb", []).is_empty():
				foe.reflect = 0
				foe.reflect_thrower = false
				foe.absorb = []
				fields.guard_ended = true
			## What its last action pinned on it for the party's turn wears off now: a lantern's
			## gift, a static, a hush, a pull; and thorns it held up until this action.
			var pinned: Array = foe.get("pinned", {}).keys()
			for name in pinned:
				foe.traits.erase(name)
			foe.pinned = {}
			if not pinned.is_empty():
				fields.unpinned = pinned
			var timed: Dictionary = foe.get("timed", {})
			for status in timed:
				foe.statuses[status] = maxi(0, int(foe.statuses.get(status, 0)) - int(timed[status]))
				if int(foe.statuses[status]) <= 0:
					foe.statuses.erase(status)
			foe.timed = {}
			## A Warden that answers every blow with a Spikes aura has them up again for the next rail.
			var spikes: int = DeepCreatures.trait_value(foe, "spikes", 0)
			if spikes > 0:
				foe.statuses.spikes = maxi(int(foe.statuses.get("spikes", 0)), spikes)
			## Tendrils grow back for a Heartrot that has not been pruned all at once.
			var regrown: Array = _regrow_escorts(state, foe, rng_creatures)
			if not regrown.is_empty():
				fields.regrown = regrown
			## A creature with no dice of its own yet (the Infinite Void) is not bound: it grows one first.
			if int(foe.statuses.get("stun", 0)) > 0 or (not foe.dice.is_empty() and int(foe.suppressed) >= foe.dice.size()):
				var why: String = "bound"
				if int(foe.statuses.get("stun", 0)) > 0:
					why = "stun"
					foe.statuses.stun = int(foe.statuses.stun) - 1
					## Steadfast: a stun never lands two actions running.
					if DeepCreatures.has_trait(foe, "steadfast"):
						foe.stun_guard = true
				## Combo Breaker: the third action running it could not take, for whatever reason
				## (Stun, Bound, the two mixed), and it breaks free (`_combo_breaker`): everything on
				## it is shed and it takes this action after all. The skip is still told (`acts`
				## says it goes on), and its opening is run again from the queue with what this
				## one found; with no Stun and no bound dice left that run goes straight to its dice.
				foe.skip_streak = int(foe.get("skip_streak", 0)) + 1
				if int(foe.skip_streak) >= 3:
					_combo_breaker(foe)
					state.queue.push_front({"kind": "enemy_begin", "unit": foe.id, "resume": fields})
					return _event(state, "skip", {"unit": foe.id, "why": why, "combo_breaker": true, "acts": true})
				DeepCreatures.finish(foe)
				_tick_charge(state, foe, true)
				return _event(state, "skip", {"unit": foe.id, "why": why, "combo_breaker": false})
			foe.skip_streak = 0
			foe.stun_guard = false
			## What it counts down to comes an action closer, and fires on this action's first die.
			var due: Array = []
			var counting: Dictionary = {}
			for move in DeepCreatures.moves_for(foe):
				if str(move.get("trigger", {}).get("kind", "")) != "countdown":
					continue
				if not foe.get("countdowns", null) is Dictionary:
					foe.countdowns = {}
				var name: String = str(move.get("name", ""))
				var left: int = DeepCreatures.countdown_in(foe, move) - 1
				if left <= 0:
					due.append(name)
					left = maxi(1, int(move.trigger.get("amount", 1)))
				foe.countdowns[name] = left
				counting[name] = left
			foe.countdown_due = due
			if not counting.is_empty():
				fields.countdowns = counting
				fields.due = due
			if bool(foe.get("countdown_held", false)):
				fields.held_back = true
				foe.countdown_held = false
			## A Crystal Hydra grows back two heads for every one it lost since it last acted.
			var cut: int = int(foe.get("heads_cut", 0))
			if cut > 0:
				var grown: int = 0
				var shape: String = str(foe.dice[0].get("shape", "D6")) if not foe.dice.is_empty() else "D6"
				for _head in range(cut * 2):
					if foe.dice.size() >= HYDRA_HEADS:
						break
					foe.dice.append(DeepDice.make(shape, "%s_h%d_%d" % [str(foe.id), int(state.turn), grown]))
					grown += 1
				fields.heads_grown = grown
				fields.heads = foe.dice.size()
			foe.heads_cut = 0
			foe.hydra_taken = 0
			## A blow it has been winding up: another action closer, or let go now.
			var charge: Dictionary = _tick_charge(state, foe)
			if not charge.is_empty():
				fields.charge = charge
				if charge.has("release"):
					var release: Dictionary = {"move": str(charge.get("name", "Release")), "index": - 1, "effects": charge.release, "dice": [],
						"combo": true, "trigger": {"kind": "each_turn"}, "roll_index": - 1, "release": true}
					state.queue.push_front({"kind": "enemy_move", "unit": foe.id, "move": release})
					state.queue.push_front({"kind": "enemy_ability", "unit": foe.id, "move": release})
			state.queue.push_front({"kind": "enemy_roll", "unit": foe.id})
			## What it does as its action opens, before any die: the Infinite Void's Expansion.
			var opening: Array = []
			var begin_ctx: Dictionary = DeepCreatures.context(foe, state, -1)
			begin_ctx.action_begin = true
			for called in DeepCreatures.moves_called(foe, "action_begin"):
				var index: int = int(called.index)
				if DeepCreatures.move_clouded(foe, index):
					continue
				var trig: Dictionary = DeepPatterns.evaluate(called.move.get("trigger", {}), 0, DeepHand.analyze([]), begin_ctx)
				if not bool(trig.get("active", false)):
					continue
				foe.used_combos.append(index)
				foe.move_states[index] = "activated"
				opening.append(DeepCreatures.resolved_move(foe, state, called.move, index, trig, true, -1))
			for move_index in range(opening.size() - 1, -1, -1):
				state.queue.push_front({"kind": "enemy_move", "unit": foe.id, "move": opening[move_index]})
				state.queue.push_front({"kind": "enemy_ability", "unit": foe.id, "move": opening[move_index]})
			## A countdown it shows: the Flee it is leaving on, the lavafall it is bringing down.
			var flee: int = DeepCreatures.trait_value(foe, "flee", 0)
			if flee > 0:
				fields.flee_in = maxi(0, flee - int(foe.get("turns_acted", 0)))
			return _event(state, "enemy_begin", fields)
		"enemy_roll":
			var foe: Dictionary = enemy(state, str(s.unit))
			if foe.is_empty() or int(foe.hp) <= 0 or done(state):
				return {}
			var dice: Array = DeepCreatures.effective_dice(foe)
			var available: int = maxi(0, dice.size() - int(foe.suppressed))
			var index: int = int(foe.next_die)
			if index >= available or bool(foe.get("burrowed", false)) or bool(foe.get("stopped", false)):
				## Its dice are spent, or it has gone under the floor or stumbled, and left the rest unrolled.
				DeepCreatures.finish(foe)
				var closing: Dictionary = {"unit": foe.id, "burrowed": bool(foe.get("burrowed", false))}
				var flee: int = DeepCreatures.trait_value(foe, "flee", 0)
				if flee > 0 and int(foe.get("turns_acted", 0)) >= flee and int(foe.hp) > 0:
					## It has what it came for: off into the dark with everything it took.
					foe.fled = true
					foe.hp = 0
					closing.fled = true
					closing.stolen = int(foe.get("stolen_gold", 0))
					_return_gems(state, foe)
					_check_outcome(state)
				return _event(state, "enemy_end", closing)
			var tense: bool = DeepCreatures.suspense(foe, dice.slice(index, available))
			## (`forced_faces` only ever stands on a copy `deadly_faces` plays, never on the fight.)
			var roll: Dictionary = _forced_roll(foe, dice[index], index) if foe.has("forced_faces") else DeepDice.roll_one(dice[index], rng_creatures)
			roll.turn_tag = int(state.turn)
			## An action die: the face it landed on is a move (`DeepCreatures.face_die`).
			var landed: Dictionary = dice[index].get("faces", [])[int(roll.get("face", 0))] if int(roll.get("face", 0)) < dice[index].get("faces", []).size() else {}
			if landed.has("move"):
				roll.move = str(landed.move)
				roll.mark = str(landed.get("mark", ""))
				roll.move_kind = str(landed.get("move_kind", ""))
			foe.rolled_die = dice[index].duplicate(true)
			foe.hand.append(roll)
			foe.next_die = index + 1
			foe.beat = "roll"
			foe.active_move = -1
			var moves: Array = DeepCreatures.resolve_roll(foe, state)
			state.queue.push_front({"kind": "enemy_roll", "unit": foe.id})
			for move_index in range(moves.size() - 1, -1, -1):
				state.queue.push_front({"kind": "enemy_move", "unit": foe.id, "move": moves[move_index]})
				state.queue.push_front({"kind": "enemy_ability", "unit": foe.id, "move": moves[move_index]})
			return _event(state, "enemy_roll", {"unit": foe.id, "die": dice[index].duplicate(true), "roll": roll.duplicate(true),
				"roll_index": index, "states": foe.move_states.duplicate(), "suspense": tense, "duration": SUSPENSE_ROLL if tense else BASE_DURATION.enemy_roll})
		"enemy_ability":
			var foe: Dictionary = enemy(state, str(s.unit))
			if foe.is_empty() or int(foe.hp) <= 0 or done(state):
				return {}
			var move: Dictionary = s.move
			foe.beat = "ability"
			foe.active_move = int(move.index)
			if int(move.index) >= 0 and int(move.index) < foe.move_states.size():
				foe.move_states[int(move.index)] = "resolving"
			var shown: Array = move.effects.duplicate(true)
			for effect in shown:
				if str(effect.kind) == "damage" and int(state.turn) >= enrage_turn(state):
					effect.amount += enrage_step(state) * (int(state.turn) - enrage_turn(state) + 1)
				if str(effect.kind) == "damage":
					effect.amount = DeepRules.outgoing_damage(int(effect.amount), foe.statuses)
			var counted: Dictionary = creature_tally(state, foe, move, shown)
			## A heavy blow (DeepCreatures.heavy_moves) is reeled up for: its step holds the wind-up
			## longer, the same on every client.
			var heavy: bool = DeepCreatures.is_heavy(foe, str(move.move))
			return _event(state, "enemy_ability", {"unit": foe.id, "move": move.move, "index": move.index,
				"dice": move.dice, "combo": move.combo, "trigger": move.trigger, "effects": shown, "tally": counted,
				"anim": str(move.get("anim", "")), "mark": str(move.get("mark", "")), "move_kind": str(move.get("move_kind", "")),
				"heavy": heavy, "heavy_hold": DeepCreatures.HEAVY_HOLD if heavy else 0.0,
				"duration": BASE_DURATION.enemy_ability + (COMBO_HOLD if bool(move.combo) else 0.0) + tally_span(counted) + (DeepCreatures.HEAVY_HOLD if heavy else 0.0)})
		"enemy_move":
			var foe: Dictionary = enemy(state, str(s.unit))
			if foe.is_empty() or int(foe.hp) <= 0 or done(state):
				return {}
			return _enemy_act(state, foe, s.move, rng_dice)
		"finale":
			var echoing_side: String = str(s.get("side", ""))
			return _finale(state, echoing_side, rng_dice if echoing_side == "player" else rng_creatures)
		"tick":
			return _tick(state, rng_creatures)
		"turn_end":
			## One that fell after its own action (a tick, a thorn, a mortar) gets back up
			## before the next turn opens: nobody is handed a turn against a boss they cannot hurt.
			if not done(state):
				for foe in state.enemies:
					if bool(foe.get("fallen", false)) and int(foe.hp) > 0:
						state.queue.push_front({"kind": "turn_end"})
						return _rise(state, foe, rng_creatures, false)
			return _end_turn(state, rng_dice, rng_creatures)
	return {}

static func _drop_steps(state: Dictionary, unit_id: String) -> void:
	state.queue = state.queue.filter(func(q: Dictionary) -> bool: return str(q.get("unit", "")) != unit_id)

static func rush(plays: int) -> float:
	## How many times faster a rail plays out once it has played `plays` gems this turn. An
	## ordinary rail never notices; one that keeps firing is played faster with every gem, and
	## the faster it has gone, the faster it may go, up to RUSH_MOST.
	return minf(1.0 + RUSH_STEP * float(maxi(0, plays - RUSH_FROM)), RUSH_MOST)

static func rail_plays(state: Dictionary) -> int:
	## How many gems the rail firing now has played this turn (0 while none is).
	var most: int = 0
	for unit in state.get("players", []):
		most = maxi(most, int(unit.get("rail_plays", 0)))
	return most

static func _spent(unit: Dictionary) -> bool:
	## Counts one more play of this rail, and says whether it is past RAIL_CAP.
	unit.rail_plays = int(unit.get("rail_plays", 0)) + 1
	return int(unit.rail_plays) > RAIL_CAP

static func _spend_rail(state: Dictionary, unit: Dictionary) -> Dictionary:
	## The rail has played all it may this turn: every gem and Birthstone still queued for it
	## is dropped. Its close stays, so what the rail rang is still counted.
	var dropped: int = 1
	var kept: Array = []
	for q in state.queue:
		if str(q.get("unit", "")) == str(unit.id) and str(q.get("kind", "")) in ["gem", "birthstone"]:
			dropped += 1
		else:
			kept.append(q)
	state.queue = kept
	## It fires no more, so it hurries nothing: the turn slows back down to be read.
	unit.rail_plays = 0
	return _event(state, "rail_spent", {"unit": unit.id, "plays": RAIL_CAP, "dropped": dropped, "duration": 1.2})

# --- gems --------------------------------------------------------------------------------

static func _under_line(roll: Dictionary, line: Dictionary, raised: Array) -> bool:
	## Whether a die the trigger matched is still one an upgrade may raise. A die judged by a
	## line ("below 6") is judged by the face it shows now, so a raise that carried it past
	## the line ends its turn; a wild matched every line and is raised once a firing.
	if str(roll.get("kind", "plain")) == "wild":
		return not raised.has(str(roll.get("die_id", "")))
	if line.is_empty():
		return true
	var face: int = int(roll.get("base", roll.get("value", 0)))
	var need: int = int(line.get("need", 0))
	return face < need if str(line.get("kind", "")) == "below" else face <= need

static func rail_context(state: Dictionary, unit: Dictionary, socket: int, opts: Dictionary = {}) -> Dictionary:
	## What the rail hands a gem at this socket: the bonuses its neighbours and the run give
	## it, and what the previous gem did.
	var stone: Dictionary = DeepStone.fingerprinted(unit.rail, socket, unit.rail[socket])
	var socket_color: String = str(unit.sockets[socket]) if socket < unit.sockets.size() else DeepContent.SOCKET_RAINBOW
	var carat_bonus: int = 0
	for neighbour in [socket - 1, socket + 1]:
		if neighbour < 0 or neighbour >= unit.rail.size() or not unit.rail[neighbour] is Dictionary:
			continue
		var other: Dictionary = DeepStone.fingerprinted(unit.rail, neighbour, unit.rail[neighbour])
		for m in DeepStone.modifiers(other):
			if str(m.get("kind", "")) != "adjacent_carat":
				continue
			var shared: bool = true
			if bool(m.get("same_color", false)):
				shared = false
				for color in DeepStone.colors(other, str(unit.sockets[neighbour])):
					if DeepStone.colors(stone, socket_color).has(color):
						shared = true
			if shared:
				carat_bonus += int(m.get("amount", 1))
	var shrine: String = str(unit.get("run_mods", {}).get("shrine", ""))
	if not shrine.is_empty() and str(DeepStone.skill_of(stone).get("trigger", {}).get("kind", "")) == shrine:
		carat_bonus += 1
	## What a Fire Opal has put on the whole rail this fight rides on top of all of it.
	var buff: Dictionary = unit.get("rank_buff", {})
	var gem_buff: Dictionary = unit.get("gem_buffs", {}).get(str(stone.get("id", "")), {})
	carat_bonus += int(buff.get("carat", 0)) + int(gem_buff.get("carat", 0))
	## What a Tailings here has still to be paid for: every gem that stayed dark this turn
	## since this stone last collected, never counting its own socket. Keyed by the stone, so
	## a replay finds the fizzles it already took and a Doublet wearing it collects its own.
	var dark: Array = unit.get("fizzled_sockets", [])
	var unpaid: int = 0
	for index in range(int(unit.get("tailings_paid", {}).get(str(stone.get("id", "")), 0)), dark.size()):
		if int(dark[index]) != socket:
			unpaid += 1
	var enemy_poison: int = 0
	var carat_cap: int = 0
	for foe in living(state.enemies):
		enemy_poison += int(foe.statuses.get("poison", 0))
		## An Assayer in the room weighs every gem at no more than its limit.
		var limit: int = DeepCreatures.trait_value(foe, "carat_cap", 0)
		if limit > 0:
			carat_cap = limit if carat_cap <= 0 else mini(carat_cap, limit)
	return {"unit": unit, "resonance": int(unit.get("resonance", 0)), "previous_fired": bool(unit.get("previous_fired", false)),
		"previous_amount": int(unit.get("previous_amount", 0)), "amplify": float(unit.get("amplify", 1.0)),
		"cut_step_bonus": int(unit.get("cut_step_bonus", 0)) + int(buff.get("cut", 0)) + int(gem_buff.get("cut", 0)), "carat_bonus": carat_bonus,
		"clarity_bonus": int(gem_buff.get("clarity", 0)), "enemy_poison": enemy_poison, "carat_cap": carat_cap, "fizzles": unpaid,
		## Only what was won mid-fight, apart from everything else folded into the bonuses
		## above, so the close look can name the ranks that were raised and what raised them.
		"fight_buffs": {"carat": int(buff.get("carat", 0)) + int(gem_buff.get("carat", 0)),
			"cut": int(buff.get("cut", 0)) + int(gem_buff.get("cut", 0)), "clarity": int(gem_buff.get("clarity", 0))},
		"buff_sources": unit.get("buff_sources", {}),
		## Dull Vault: a Hazard tier judges every stone that came down from the vault a Cut lower.
		"dulled": int(unit.get("statuses", {}).get("dulled", 0)) + (int(unit.get("run_mods", {}).get("dull_vault", 0)) if bool(stone.get("lent", false)) and not bool(stone.get("temporary", false)) else 0),
		## What a Fingerprint here is carrying, for the close look to name.
		"fingerprint": DeepStone.fingerprint_words(unit.rail, socket),
		"depth": int(state.get("depth", 1)),
		"turn": int(state.get("turn", 1)), "party": int(state.get("party", 1)), "socket": socket_color,
		## Creatures fallen this turn (a Placer's trigger) and this stone's fires this run (a Hone's count).
		"kills": int(state.get("turn_kills", 0)), "run_fires": int(unit.get("run_counts", {}).get(str(stone.get("id", "")), 0)),
		"retrigger": bool(opts.get("retrigger", false)), "force_fire": bool(opts.get("force", false)),
		## What a Flawless Hone has killed and how often a Flawless Hardening's owner's Block has broken.
		"run_kills": int(unit.get("run_counts", {}).get(str(stone.get("id", "")) + ":kills", 0)),
		"run_breaks": int(unit.get("run_counts", {}).get(str(stone.get("id", "")) + ":breaks", 0))}

static func worn_socket(unit: Dictionary, socket: int) -> int:
	## What a Doublet at this socket wears: the nearest gem behind it that is not itself an
	## opal, nor a Transcendent, which counts as one (owner, November 13 and 17, 2026: opals
	## never copy opals; DeepStone.out_of_reach). Skipping opals is what makes a
	## Doublet terminate (it can never end up wearing a skill that would send it looking
	## again), and it lets two Doublets share one gem. It looks as far back along the rail as
	## it must, past empty sockets and past other opals; with nothing behind it to wear it is
	## a thin slice and only rings.
	if not unit.rail[socket] is Dictionary or str(DeepStone.skill_of(unit.rail[socket]).get("wears", "")) != "prev":
		return -1
	for behind in range(socket - 1, -1, -1):
		if unit.rail[behind] is Dictionary and not DeepStone.out_of_reach(unit.rail[behind]):
			return behind
	return -1

static func stone_at(unit: Dictionary, socket: int) -> Dictionary:
	## The stone this socket fires as. Everything but a Doublet is simply itself.
	if socket < 0 or socket >= unit.rail.size() or not unit.rail[socket] is Dictionary:
		return {}
	var worn: int = worn_socket(unit, socket)
	var stone: Dictionary = unit.rail[socket] if worn < 0 else DeepStone.wearing(unit.rail[socket], unit.rail[worn])
	## A Fingerprint carries an inclusion of the gem before it for as long as it fights there.
	return DeepStone.fingerprinted(unit.rail, socket, stone)

static func repeatable(unit: Dictionary, socket: int, by_opal: bool = true) -> bool:
	## Whether a replay may touch this socket: a gem stands there, and it is no opal when the
	## gem replaying is one (owner, November 13, 2026: a Seam, Matrix or Echo never touches
	## another opal). A Doublet wearing a gem is no longer opal work, so it plays again like
	## anything else. A Transcendent counts as an opal here (owner, November 17, 2026;
	## DeepStone.out_of_reach). The Birthstone is no opal (`by_opal` false) and reaches every gem.
	## Replays still only reach gems earlier on the rail than the gem replaying
	## (`replay_color`, `replay_fizzled`), so no two can point at each other.
	if socket < 0 or socket >= unit.rail.size() or not unit.rail[socket] is Dictionary:
		return false
	if not by_opal or not DeepStone.out_of_reach(unit.rail[socket]):
		return true
	return worn_socket(unit, socket) >= 0

static func opal_at(unit: Dictionary, socket: int) -> bool:
	## Whether the gem in this socket is an opal (the Birthstone, socket -1, is not).
	return socket >= 0 and socket < unit.rail.size() and unit.rail[socket] is Dictionary and DeepStone.is_opal(unit.rail[socket])

static func opal_blocks(rail: Array) -> Dictionary:
	## Where a gem that copies, replays or wakes its neighbours sits next to or behind an opal
	## it cannot touch (opals never copy opals): socket -> [{"at", "skill", "verb"}], for the
	## rail and the loadout to mark the way Balatro marks a Blueprint that can't copy. A
	## Doublet passes over the opals behind it to the gem it wears; an Echo cannot copy an
	## opal right behind it; a Seam or Matrix leaves the earlier opals it would have played;
	## a Gemini never fires an opal beside it. Read from the rail as it stands, not a turn.
	var unit: Dictionary = {"rail": rail}
	var out: Dictionary = {}
	for socket in range(rail.size()):
		if not rail[socket] is Dictionary:
			continue
		var skill: Dictionary = DeepStone.skill_of(rail[socket])
		var kinds: Array = []
		for effect in skill.get("effects", []):
			if effect is Dictionary:
				kinds.append(str(effect.get("kind", "")))
		var marks: Array = []
		var opal: bool = DeepStone.is_opal(rail[socket])
		if str(skill.get("wears", "")) == "prev" or (opal and kinds.has("void_copy")):
			## The opals between it and the first gem it can wear or copy.
			for behind in range(socket - 1, -1, -1):
				if not rail[behind] is Dictionary:
					continue
				if not DeepStone.out_of_reach(rail[behind]) or (kinds.has("void_copy") and repeatable(unit, behind)):
					break
				marks.append({"at": behind, "skill": str(rail[behind].get("skill", "")), "verb": "copy"})
				if kinds.has("void_copy"):
					break
		elif opal and (kinds.has("replay_color") or kinds.has("replay_fizzled")):
			var want: String = ""
			for effect in skill.get("effects", []):
				if effect is Dictionary and str(effect.get("kind", "")) == "replay_color":
					want = str(effect.get("color", ""))
			for at in range(socket):
				if not rail[at] is Dictionary or repeatable(unit, at):
					continue
				if not want.is_empty() and want != "ANY" and not DeepStone.colors(rail[at]).has(want):
					continue
				marks.append({"at": at, "skill": str(rail[at].get("skill", "")), "verb": "replay" if kinds.has("replay_color") else "wake"})
		elif kinds.has("fire_neighbours"):
			for at in [socket - 1, socket + 1]:
				if at >= 0 and at < rail.size() and rail[at] is Dictionary and DeepStone.out_of_reach(rail[at]):
					marks.append({"at": at, "skill": str(rail[at].get("skill", "")), "verb": "fire"})
		if not marks.is_empty():
			out[socket] = marks
	return out

static func opal_block_line(stone: Dictionary, mark: Dictionary) -> String:
	## The plate's one line for a mark from `opal_blocks`: "Can't copy Blue Seam: opals never
	## copy opals."
	var name: String = str(DeepContent.skill(str(mark.get("skill", ""))).get("name", mark.get("skill", "")))
	var verb: String = str(mark.get("verb", "copy"))
	## A Transcendent counts as an opal here (owner, November 17, 2026).
	var transcendent: bool = DeepContent.is_transcendent(str(mark.get("skill", ""))) and str(DeepContent.skill(str(mark.get("skill", ""))).get("color", "")) != DeepContent.OPAL
	if verb == "fire":
		return "Can't fire %s: %s never fires an opal%s." % [name, str(DeepStone.skill_of(stone).get("name", "it")), " or a Transcendent" if transcendent else ""]
	if transcendent:
		return "Can't %s %s: a Transcendent is never copied or replayed." % [verb, name]
	return "Can't %s %s: opals never %s opals." % [verb, name, verb]

static func is_echo(stone: Dictionary) -> bool:
	## A gem whose skill lays Void copies (an Echo, or a Doublet wearing one): the one gem
	## an Echo never copies, because copies fire as rail gems every turn and two Echoes
	## would double each other every turn.
	for effect in DeepStone.skill_of(stone).get("effects", []):
		if effect is Dictionary and str(effect.get("kind", "")) == "void_copy":
			return true
	return false

static func certain_times(unit: Dictionary, socket: int, retrigger: bool) -> int:
	## How many times a Certainty earlier on the rail has this socket fire this turn, whatever
	## the dice say: 0 when none stands before it. A replay is not the gem's own turn and an
	## opal still answers only to Resonance, so neither is touched.
	var certainty: Dictionary = unit.get("force_after", {})
	if retrigger or certainty.is_empty() or socket <= int(certainty.get("from", 0)):
		return 0
	if socket < 0 or socket >= unit.rail.size() or not unit.rail[socket] is Dictionary or DeepStone.is_opal(unit.rail[socket]):
		return 0
	return maxi(0, int(certainty.get("times", 0)))

static func resolve_gem(state: Dictionary, unit: Dictionary, socket: int, opts: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## One gem fires or fizzles. `opts.retrigger` marks a repeat, `opts.scale` a percentage
	## an Echo repeats at, `opts.force` a Matrix waking a gem the hand never asked for, and
	## `opts.dry` a forecast that must not roll coins or queue repeats.
	var dry: bool = bool(opts.get("dry", false))
	if socket < 0 or socket >= unit.rail.size() or not unit.rail[socket] is Dictionary:
		return {}
	## Every creature already down as this gem comes up: it still resolves (its Resonance, its
	## heal, its pyrite are the player's), but one that only attacks is not played (P3, Nov 13).
	var unopposed: bool = bool(state.get("cleared", false))
	## A Doublet fires as the gem it wears; everything else is simply itself. The id, the
	## four C's and the inclusions stay the socket's own either way. A Black Opal fires each
	## skill it has absorbed the same way, as a stone wearing it (`opts.as_skill`).
	var stone: Dictionary = stone_at(unit, socket)
	if not str(opts.get("as_skill", "")).is_empty():
		stone = DeepStone.wearing(unit.rail[socket], {"skill": str(opts.as_skill)})
	## A Certainty earlier on the rail: this gem fires whatever the dice say, and as often as
	## it was told to. Only its own turn on the rail counts, never a replay of it.
	var certain: int = certain_times(unit, socket, bool(opts.get("retrigger", false)))
	if certain > 0 and not bool(opts.get("force", false)):
		opts = opts.duplicate()
		opts.force = true
	if unit.buried.has(socket) or unit.clouded.has(socket):
		## What the gem before handed this one is spent here, as on any gem that stays dark.
		unit.amplify = 1.0
		unit.cut_step_bonus = 0
		unit.nullify_next = false
		unit.repeat_next = 0
		unit.previous_fired = false
		return _event(state, "gem_fizzle", {"unit": unit.id, "socket": socket, "stone_id": str(stone.id), "skill": str(stone.skill),
			"reason": "The socket is buried." if unit.buried.has(socket) else "The socket is clouded.", "resonance": unit.resonance, "blocked": true})
	## What a Warden has numbed is read as it stands now (W3): a gem before this one may have
	## changed a face, or killed the creature that numbed it.
	numb_hand(state, unit)
	var context: Dictionary = rail_context(state, unit, socket, opts)
	## A Flawless Certainty: the gems it forces read the highest die for every number they ask for.
	var reading: Array = _best_read(unit.hand) if certain > 0 and bool(unit.get("force_after", {}).get("best_read", false)) else unit.hand
	var ev: Dictionary = DeepStone.evaluate(stone, reading, context)
	for effect in ev.get("effects", []):
		if int(effect.get("cost", 0)) > DeepRules.pyrite(unit):
			ev.active = false
			ev.reason = "Not enough Pyrite."
		## A gem that costs blood never takes the last of it: it stays dark instead.
		if int(effect.get("hp_cost", 0)) > 0 and ev.active and int(effect.hp_cost) >= int(unit.hp):
			ev.active = false
			ev.reason = "Not enough health."
		## An Invert with nothing beside it to turn around stays dark, however it was woken.
		if str(effect.get("kind", "")) == "invert_previous" and ev.active and _left_results(unit, socket).is_empty():
			ev.active = false
			ev.reason = "The gem before it did nothing to turn around."
	var nullified: bool = bool(unit.get("nullify_next", false))
	## A Prelude hands the next gem to resolve its extra goes, and is spent doing it.
	var promised: int = int(unit.get("repeat_next", 0))
	unit.amplify = 1.0
	unit.cut_step_bonus = 0
	unit.nullify_next = false
	unit.repeat_next = 0
	var retrigger: bool = bool(opts.get("retrigger", false))
	if nullified and not retrigger:
		ev.active = false
		ev.reason = "Double Down came up empty."
	if not ev.active:
		## A gem that stays dark costs the rail its turn, not its Resonance: the count keeps
		## whatever the gems before it built and the gems after it carry on from there.
		var healed: int = 0
		if str(unit.get("passive", {}).get("kind", "")) == "heal_on_fizzle" and not bool(unit.get("downed", false)):
			healed = _heal(unit, int(unit.passive.get("amount", 2)))
		unit.previous_fired = false
		unit.previous_amount = 0
		unit.previous_colors = []
		## A gem that stayed dark is one a Matrix can still wake. Its own second try is not
		## a fresh disappointment, so a retrigger never lists it twice.
		if not retrigger and not unit.get("fizzled_sockets", []).has(socket):
			unit.fizzled_sockets.append(socket)
		return _quiet_step(_event(state, "gem_fizzle", {"unit": unit.id, "socket": socket, "stone_id": str(stone.id), "skill": str(stone.skill),
			"reason": str(ev.get("reason", "")), "resonance": unit.resonance, "dice": ev.get("dice", []), "healed": healed,
			"cut_step": int(ev.get("cut_step", 0)), "worn": str(stone.get("worn_from", ""))}), bool(opts.get("quiet", false)) and healed <= 0)
	## It fires.
	var scale: int = int(opts.get("scale", 100))
	var hp_cost: int = int(ev.get("hp_cost", 0))
	## Blood a gem asks for itself (Bloodletting), paid as it fires: block does not soak it.
	for effect in ev.get("effects", []):
		hp_cost += maxi(0, int(effect.get("hp_cost", 0)))
	## A Bruise's price can take the last of it: then its owner is down, and the gem's blow,
	## paid for with the last of them, does not land (`fell`).
	var fell: bool = _bleed(unit, hp_cost)
	if hp_cost > 0:
		_note_price(state, unit, stone, hp_cost)
	## A gem rings only from a socket that shows its color (a Rainbow shows every gem, an opal
	## is shown by nothing else): its Resonance, and a point more for Harmony. In any other
	## socket it rings for nothing, takes no Harmony and gives none to the gem after it (the
	## owner's rule of November 18, 2026; before it a lit socket added a point and an unlit
	## gem still rang). A rider sits in no socket, so it can sit in no wrong one: it rings.
	var socket_kind: String = str(unit.sockets[socket]) if socket < unit.sockets.size() else DeepContent.SOCKET_RAINBOW
	var lit: bool = DeepStone.shown_by(ev.get("colors", []), socket_kind)
	var rings: bool = lit or socket_kind == DeepContent.SOCKET_NONE
	## Harmony: the gem that fired just before this one rang too, and shares a color with it.
	var harmony: bool = false
	if rings and bool(unit.get("previous_fired", false)) and bool(unit.get("previous_rang", true)):
		for color in unit.get("previous_colors", []):
			if ev.get("colors", []).has(color):
				harmony = true
	unit.previous_rang = rings
	var gain: int = DeepRules.sat_mul(int(ev.get("resonance_gain", 1)) + (1 if harmony else 0), maxi(1, int(unit.get("resonance_mult", 1)))) if rings else 0
	## A Null Shade in the room: the rail rings for only part of what it should. What is lost
	## is carried in hundredths, so two gems at half each still make one.
	var damp: int = 0
	for foe in living(state.enemies):
		damp = maxi(damp, DeepCreatures.trait_value(foe, "resonance_damp", 0))
	if damp > 0:
		var pooled: int = DeepRules.sat_add(DeepRules.sat_mul(gain, 100 - clampi(damp, 0, 100)), int(unit.get("damp_carry", 0)))
		gain = pooled / 100
		unit.damp_carry = pooled % 100
	## What the rail stood at as this gem read it, before its own ring (a Flawless Afterglow's cap).
	var opened_on: int = int(unit.get("resonance", 0))
	unit.resonance = DeepRules.sat_add(int(unit.get("resonance", 0)), gain)
	## The Strength every blow of this gem will carry, as it fires, for the count to show.
	var strength: int = maxi(0, int(unit.get("statuses", {}).get("strength", 0)))
	var results: Array = []
	var previous_socket: int = int(unit.get("previous_socket", -1))
	var reactions: Dictionary = {}
	## Who is throwing, and in what color: a creature that drinks a color, holds the
	## gem that hit it hardest or answers whoever hurt it most reads these off every blow.
	unit.firing_colors = ev.get("colors", []).duplicate()
	unit.firing_stone = {"stone_id": str(stone.get("id", "")), "socket": socket, "note_kills": bool(ev.get("flawless", {}).get("note_kills", false)), "reads": opened_on}
	unit.firing_hit = 0
	## What a Chainmail or a Contagion earlier this turn hands over for this gem: taken now,
	## so the one that sets it up is not paid for itself.
	var answers: Array = _fire_answers(unit)
	unit.fired_count = int(unit.get("fired_count", 0)) + 1
	## What this go does, kept for an Invert in the socket after it (see `_note_result`).
	var outer_results: Variant = unit.get("firing_results", null)
	unit.firing_results = {}
	## Backlash: with a Riftling Swarm in the room, every gem that fires costs its owner a point
	## of blood, wherever it sits on the rail. Never the last point.
	var backlash: int = 0
	if not dry and not fell:
		for foe in living(state.enemies):
			if DeepCreatures.has_trait(foe, "backlash"):
				backlash = 1
		if backlash > 0:
			unit.hp = maxi(1, int(unit.hp) - backlash)
	var crowns_before: Dictionary = _crown_ids(unit.hand) if all_or_nothing(unit) else {}
	for effect in ([] if fell else ev.get("effects", [])):
		var applied: Dictionary = effect.duplicate(true)
		if scale != 100 and bool(effect.get("scaled", false)):
			applied.amount = DeepRules.sat_floor(float(int(effect.amount)) * float(scale) / 100.0)
		if bool(effect.get("once", false)):
			if unit.once.has(str(stone.id)):
				## Lifeline's second try: the party is healed half of it instead.
				applied.kind = "heal"
				applied.target = "allies"
				applied.amount = int(applied.amount) / 2
			else:
				unit.once[str(stone.id)] = true
		var kind: String = str(applied.kind)
		## Weight on a whole-number effect buys procs, not a bigger number: so many for
		## certain, and a roll for one more. A forecast takes only what is certain.
		var procs: int = int(applied.get("procs", 1))
		if not dry and int(applied.get("proc_chance", 0)) > 0 and DeepRng.chance(rng, float(applied.get("proc_chance", 0))):
			procs += 1
		if applied.has("cost"):
			procs = 1
		## At least this many goes, whatever the weight: a Flawless Spall's two dice.
		procs = maxi(procs, int(applied.get("min_procs", 0)))
		applied.procs = procs
		var first_result: int = results.size()
		## A forecast does not know which debuff a Hex will draw, so it draws none (`_apply_one`).
		if dry and kind == "random_debuff":
			applied.dry = true
		if kind == "mosaic":
			## Each go is its own blow, guard or gift, drawn as it lands (`_mosaic`).
			results.append_array(_mosaic(state, unit, applied, rng, dry, reactions, socket, previous_socket))
		elif kind in HAND_KINDS or kind in SELF_KINDS:
			applied.reactions = reactions
			## A skill this socket only wears (a Doublet's, a Black Opal's) is not this stone's to spend.
			applied.borrowed = not str(opts.get("as_skill", "")).is_empty() or not str(stone.get("worn_from", "")).is_empty()
			for _proc in range(1 if kind in DeepRules.PROC_IN_PLACE else procs):
				results.append(_mutate_hand(unit, applied) if kind in HAND_KINDS else _self_effect(state, unit, applied, socket, previous_socket, dry, rng))
				if done(state):
					break
		else:
			applied.repeat = clampi(int(applied.get("repeat", 1)) * procs, 0, DeepRules.MAX_REPEAT)
			results.append_array(_apply(state, unit, applied, rng, "", reactions))
		## What a Flawless line added, for the screen to play after everything else the gem did.
		if bool(applied.get("flawless", false)) and not kind in FLAWLESS_SETUPS:
			for index in range(first_result, results.size()):
				var did: Dictionary = results[index]
				var empty: bool = bool(did.get("nothing", false)) or (kind in TALLY_KINDS and int(did.get("amount", 0)) == 0) or (kind in HAND_KINDS and did.get("dice", []).is_empty())
				if not empty:
					did.flawless = true
		if done(state):
			break
	## A Flawless Seam's second instance: what the replayed gem adds, read off the Resonance now.
	var seam_each: Dictionary = opts.get("each", {})
	if not seam_each.is_empty() and not dry and not done(state) and not fell:
		results.append_array(_seam_each(state, unit, seam_each, rng))
	var crowned: Array = _crowns_changed(unit, crowns_before) if all_or_nothing(unit) else []
	if not done(state) and not fell:
		results.append_array(_answer_fire(state, unit, answers, rng))
	## Only its most recent go is kept: a replay of it overwrites what the first go did.
	if not unit.has("gem_results"):
		unit.gem_results = {}
	unit.gem_results[str(stone.get("id", ""))] = unit.firing_results
	if outer_results is Dictionary:
		unit.firing_results = outer_results
	else:
		unit.erase("firing_results")
	if not dry:
		## The tally: one more fire for the stone, and what this one did against its best and
		## the run's biggest hit.
		gem_tally(unit, "fires", 1)
		## And the skill it fired as: a stone can change skill later in the run (a Restless Rock, a
		## recut), and the run's end credits the work to the skill that did it, not the one it ends as.
		var fired_entry: Dictionary = stats_of(unit).gems.get(str(unit.get("firing_stone", {}).get("stone_id", "")), {})
		if not fired_entry.is_empty() and str(unit.get("side", "")) == "player":
			var as_skill: Dictionary = fired_entry.get("as", {})
			var fired_as: String = str(stone.get("skill", ""))
			as_skill[fired_as] = int(as_skill.get(fired_as, 0)) + 1
			fired_entry["as"] = as_skill
		var hit: int = int(unit.get("firing_hit", 0))
		if hit > 0:
			var id: String = str(stone.get("id", ""))
			var kept: Dictionary = stats_of(unit).gems.get(id, {})
			kept.best = maxi(int(kept.get("best", 0)), hit)
			if hit > int(stats_of(unit).get("best_hit", {}).get("amount", 0)):
				var struck: Dictionary = enemy(state, str(unit.get("firing_target", "")))
				stats_of(unit).best_hit = {"amount": hit, "stone_id": id, "skill": str(stone.get("skill", "")), "socket": socket,
					"creature": str(struck.get("name", "")) if not struck.is_empty() else headline(state), "depth": int(state.get("depth", 0))}
	unit.erase("firing_hit")
	unit.erase("firing_colors")
	unit.erase("firing_stone")
	## A gem that grows over the run (Hone, Hardening) counts every fire, replays included.
	if not dry:
		var counts: Dictionary = unit.get("run_counts", {})
		counts[str(stone.get("id", ""))] = int(counts.get(str(stone.get("id", "")), 0)) + 1
		unit.run_counts = counts
	## The colors that have fired this turn, fire by fire, for a Spectrum to read.
	if not unit.has("fired_colors"):
		unit.fired_colors = []
	unit.fired_colors.append(ev.get("colors", []).duplicate())
	## A Refractor grows a point stronger for every color of gem it sees fired, once a color.
	var fed: Array = []
	if not dry:
		for foe in living(state.enemies):
			if not DeepCreatures.has_trait(foe, "color_strength"):
				continue
			for color in ev.get("colors", []):
				if not foe.get("seen_colors", []).has(color):
					foe.seen_colors.append(color)
					foe.statuses.strength = int(foe.statuses.get("strength", 0)) + 1
					fed.append({"unit": str(foe.id), "color": str(color), "strength": int(foe.statuses.strength)})
	if int(ev.get("next_cut_step", 0)) > 0:
		unit.cut_step_bonus = int(unit.cut_step_bonus) + int(ev.next_cut_step)
	unit.previous_fired = true
	unit.previous_amount = DeepStone.total_amount(ev)
	unit.previous_colors = ev.get("colors", [])
	unit.previous_socket = socket
	if not unit.get("fired_sockets", []).has(socket):
		unit.fired_sockets.append(socket)
	## A Tailings collects on every fizzle it read, and none of them pays it again this turn.
	if str(DeepStone.skill_of(stone).get("trigger", {}).get("kind", "")) == "fizzles":
		if not unit.has("tailings_paid"):
			unit.tailings_paid = {}
		unit.tailings_paid[str(stone.id)] = unit.get("fizzled_sockets", []).size()
	if not dry and not retrigger and int(ev.get("fires", 1)) > 1:
		for _extra in range(int(ev.fires) - 1):
			state.queue.push_front({"kind": "gem", "unit": unit.id, "socket": socket, "retrigger": true})
	if not dry and not retrigger and promised > 0:
		for _more in range(promised):
			state.queue.push_front({"kind": "gem", "unit": unit.id, "socket": socket, "retrigger": true})
	if not dry and certain > 1:
		for _more in range(certain - 1):
			state.queue.push_front({"kind": "gem", "unit": unit.id, "socket": socket, "retrigger": true, "force": true})
	_settle_marks(state)
	_check_outcome(state)
	var tally: Dictionary = tally_of(ev, scale, strength)
	if not tally.is_empty():
		tally.pace = count_pace(state)
	var line: Dictionary = ev.get("flawless", {})
	var bonus: Dictionary = {"on": bool(line.get("on", false)), "quiet": bool(line.get("quiet", false)), "x": int(line.get("x", 1)), "counted": false, "pace": count_pace(state)}
	for entry in tally.get("mults", []):
		if str(entry.get("what", "")) == "flawless":
			bonus.counted = true
	## Nothing left to hit and nothing else to do: resolved, but not played (P3).
	if unopposed and not dry and hp_cost <= 0 and backlash <= 0 and results.all(func(r: Variant) -> bool: return r is Dictionary and str(r.get("kind", "")) in DeepRules.HOSTILE):
		return _quiet_step(_event(state, "gem_fire", {"unit": unit.id, "socket": socket, "stone_id": str(stone.id), "skill": str(stone.skill),
			"dice": ev.get("dice", []), "effects": results, "resonance": unit.resonance, "gain": gain, "harmony": harmony, "lit": lit, "rang": rings, "tally": {},
			"magnitude": float(ev.get("magnitude", 1.0)), "carat": int(ev.get("carat", 1)), "cut_step": int(ev.get("cut_step", 0)),
			"retrigger": retrigger, "replay": bool(opts.get("replay", false)), "scale": scale, "hp_cost": hp_cost, "fires": int(ev.get("fires", 1)),
			"forced": bool(opts.get("force", false)), "promised": promised if not retrigger else 0, "worn": str(stone.get("worn_from", "")),
			"absorbed": str(opts.get("as_skill", "")), "certain": certain, "flawless": bonus, "rung": _rung(results),
			"backlash": backlash, "fired_count": int(unit.get("fired_count", 0)), "damped": damp > 0, "fed": fed, "crowned": crowned, "unopposed": true}), true)
	return _event(state, "gem_fire", {"unit": unit.id, "socket": socket, "stone_id": str(stone.id), "skill": str(stone.skill),
		"dice": ev.get("dice", []), "effects": results, "resonance": unit.resonance, "gain": gain, "harmony": harmony, "lit": lit, "rang": rings, "tally": tally,
		"magnitude": float(ev.get("magnitude", 1.0)), "carat": int(ev.get("carat", 1)), "cut_step": int(ev.get("cut_step", 0)),
		"die_boost": float(ev.get("die_boost", 1.0)), "materials": DeepDice.matching_materials(DeepStone.rolls_of(unit.hand, ev.get("dice", [])), ev.get("colors", [])),
		"retrigger": retrigger, "replay": bool(opts.get("replay", false)), "scale": scale, "hp_cost": hp_cost, "fires": int(ev.get("fires", 1)),
		"forced": bool(opts.get("force", false)), "promised": promised if not retrigger else 0, "worn": str(stone.get("worn_from", "")),
		"absorbed": str(opts.get("as_skill", "")), "certain": certain, "flawless": bonus, "rung": _rung(results),
		"backlash": backlash, "fired_count": int(unit.get("fired_count", 0)), "damped": damp > 0, "fed": fed, "crowned": crowned,
		"downed": fell, "hp_after": int(unit.hp),
		"duration": BASE_DURATION.gem_fire + tally_span(tally) + effects_span(results, count_pace(state)) + ticks_span(results)})

# --- the Birthstone ----------------------------------------------------------------------

static func resolve_birthstone(state: Dictionary, unit: Dictionary, opts: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## The character's own stone, last in the rail. Every tier the final hand satisfies fires
	## on the Resonance the rail delivered, unless a tier marked exclusive fires and takes the
	## others' place. Tiers do not add Resonance themselves. `opts.replay` is Encore's second
	## pass, on which the tier that asked for the replay stays dark. `opts.dry` is a forecast.
	##
	## A Prelude in the last socket has nothing after it but this, so this is what goes
	## again: the second pass is marked a replay, which is what keeps an Encore tier from
	## sending the whole rail round twice.
	var def: Dictionary = unit.get("birthstone", {})
	if def.is_empty():
		return {}
	var dry: bool = bool(opts.get("dry", false))
	var replay: bool = bool(opts.get("replay", false))
	## Every creature already down: a tier that only attacks is resolved but not played (P3).
	var unopposed: bool = bool(state.get("cleared", false)) and not dry
	## What the rail had dealt before it, so its own blow can be weighed for the run's biggest hit.
	var dealt_before: int = int(unit.get("dealt", 0))
	var promised: int = int(unit.get("repeat_next", 0))
	unit.repeat_next = 0
	## What a Warden has numbed is read as it stands now (W3): a gem may have changed a face,
	## or killed the creature, since the throw.
	numb_hand(state, unit)
	var a: Dictionary = DeepHand.analyze(unit.hand)
	DeepHand.both_parities(a, int(unit.get("parity_both", 0)))
	## A Birthright fires it mid-rail at a share of the Resonance so far.
	var resonance: int = DeepRules.sat_muldiv(int(unit.get("resonance", 0)), maxi(0, int(opts.get("share", 100))), 100)
	## On Fire: last turn's High Roller doubled the whole total it reads this turn.
	var doubled: bool = bool(unit.get("resonance_doubled", false))
	if doubled:
		resonance = DeepRules.sat_mul(resonance, 2)
	## The Changing Face (Motley): a face different from last turn's pays double, and every
	## turn the faces keep changing pays one more, ×2, ×3, ×4. The same face twice running, or
	## a hand that shows none, starts it over. The face is the hand's parity, every die.
	var face: String = face_of(a) if bool(def.get("changing_face", false)) else ""
	var change: int = 0
	if not face.is_empty() and not str(unit.get("last_face", "")).is_empty() and face != str(unit.get("last_face", "")):
		change = int(unit.get("change", 0)) + 1
	if bool(def.get("changing_face", false)) and not dry:
		unit.face_shown = face
		unit.change_now = change
	var defs: Array = def.get("tiers", [])
	var evaluated: Array = []
	var exclusive_hit: int = -1
	## The Resonance the stone opened on: an Arpeggio raises what it reads as its notes play.
	var opened: int = resonance
	## How many of the six colors this rail has fired this turn, for a Patchwork.
	var colors: int = colors_fired(unit)
	for index in range(defs.size()):
		var tier: Dictionary = defs[index]
		var trig: Dictionary = DeepPatterns.evaluate(tier.get("trigger", {"kind": "always"}), 0, a, {"resonance": resonance, "colors": colors})
		if replay and trig.active and (_has_effect(tier, "replay_rail") or _has_effect(tier, "second_act")):
			trig.active = false
			trig.reason = "Once a turn."
		if trig.active and bool(tier.get("exclusive", false)) and exclusive_hit < 0:
			exclusive_hit = index
		evaluated.append(trig)
	## A tier may take the place of the ones it names (`eclipses`): a Jinx curses every creature
	## instead of Omen's one, a Flourish throws the Fan's knives its own way. Only a tier that
	## fires does, and one an exclusive tier has eclipsed fires nothing.
	var eclipsed_by: Dictionary = {}
	for index in range(defs.size()):
		if not bool(evaluated[index].active) or (exclusive_hit >= 0 and index != exclusive_hit):
			continue
		for name in defs[index].get("eclipses", []):
			eclipsed_by[str(name)] = str(defs[index].get("name", ""))
	var tiers: Array = []
	var fired: bool = false
	var all_dice: Array = []
	## The Strength every blow carries, for the counts to show on top.
	var strength: int = maxi(0, int(unit.get("statuses", {}).get("strength", 0)))
	for index in range(defs.size()):
		var tier: Dictionary = defs[index]
		var trig: Dictionary = evaluated[index]
		## `counted` is what the trigger counted (the colors fired, the dice showing 1), for the
		## screens: the dice a tier lights say only which, and colors are no dice at all.
		var entry: Dictionary = {"name": str(tier.get("name", "")), "active": bool(trig.active), "dice": trig.get("dice", []), "counted": int(trig.get("count", 0)),
			"reason": str(trig.get("reason", "")), "effects": [], "trigger": DeepPatterns.describe(tier.get("trigger", {"kind": "always"}), 0)}
		if exclusive_hit >= 0 and index != exclusive_hit and entry.active:
			entry.active = false
			entry.eclipsed = true
			entry.reason = "%s takes its place." % str(defs[exclusive_hit].get("name", ""))
		if entry.active and eclipsed_by.has(str(entry.name)):
			entry.active = false
			entry.eclipsed = true
			entry.reason = "%s takes its place." % str(eclipsed_by[str(entry.name)])
		if entry.active:
			fired = true
			for id in entry.dice:
				if not all_dice.has(id):
					all_dice.append(id)
			## Whoever the stone is aimed at as this tier fires, for a term that reads them
			## (`target_curse`): looked up tier by tier, since the tier before may have killed them.
			var aimed: Array = _targets(state, unit, "enemy")
			var tc: Dictionary = {"a": a, "trig": trig, "unit": unit, "resonance": resonance, "previous_amount": int(unit.get("previous_amount", 0)),
				"depth": int(state.get("depth", 0)), "turn": int(state.get("turn", 0)), "party": int(state.get("party", 1)),
				"colors": colors, "target_unit": aimed[0] if not aimed.is_empty() else {}}
			## Each tier reads its own results and no one else's, the way a gem does: All In
			## is paid for the blow All In landed, not for what Raise took off them first.
			var reactions: Dictionary = {}
			var results: Array = []
			## Each effect as it was resolved, by the def it came from, and what it did: the
			## count reads these, since a pot term means something else once the pot has moved.
			var resolved: Array = []
			for effect_def in tier.get("effects", []):
				if not effect_def is Dictionary:
					continue
				var applied: Dictionary = DeepRules.resolve_effect(effect_def, tc, 1.0)
				var kind: String = str(applied.kind)
				## The Changing Face multiplies what the faces land: the blow, the guard.
				if change > 0 and kind in TALLY_KINDS and kind != "gold":
					applied.amount = DeepRules.sat_mul(int(applied.get("amount", 0)), 1 + change)
				var did: Array = []
				if kind in HAND_KINDS:
					did = [_mutate_hand(unit, applied)]
				elif kind in SELF_KINDS:
					## A Motif plays the gem before the Birthstone again: the last one that fired.
					did = [_self_effect(state, unit, applied, -1, int(unit.get("previous_socket", -1)), dry, rng)]
				elif kind in BIRTHSTONE_KINDS:
					## What the stone reads as this effect lands, and the sets its tier found: an
					## Arpeggio climbs from the one, a Bandit pays the other.
					applied.reads = resonance
					applied.sets = trig.get("sets", [])
					applied.dice = trig.get("dice", [])
					did = [_birthstone_effect(state, unit, applied, dry, replay, rng)]
					## An Arpeggio's notes have raised the Resonance, for what is left of this firing too.
					var climbed: int = int(did[0].get("gained", 0))
					if climbed > 0:
						resonance = DeepRules.sat_add(resonance, climbed)
						tc.resonance = resonance
				else:
					did = _apply(state, unit, applied, rng, "", reactions)
					## What the stone has added to its wearer's max health for the run (a Bloodroot's
					## Tap), kept for the screens: the ring says how far it has grown.
					if kind == "max_hp" and not dry and not bool(applied.get("for_fight", false)) and not did.is_empty():
						if not unit.get("run_counts", null) is Dictionary:
							unit.run_counts = {}
						unit.run_counts[GROWN] = DeepRules.sat_add(int(unit.run_counts.get(GROWN, 0)), maxi(0, int(applied.get("amount", 0))))
				results.append_array(did)
				resolved.append([effect_def, applied, did])
				if done(state):
					break
			entry.effects = results
			entry.count = birth_count(str(entry.name), entry.trigger, resolved, resonance, a, strength, count_pace(state))
			if unopposed and results.all(func(r: Variant) -> bool: return r is Dictionary and str(r.get("kind", "")) in DeepRules.HOSTILE):
				entry.unopposed = true
			if change > 0 and entry.count.has("amount"):
				## The count shows the multiplied figure: the tier's own three, twice.
				entry.count.change = 1 + change
				if entry.count.has("coef"):
					entry.count.coef = int(entry.count.coef) * (1 + change)
				elif entry.count.has("base"):
					entry.count.base = int(entry.count.base) * (1 + change)
		tiers.append(entry)
		if done(state):
			break
	if not dry and not replay and promised > 0:
		for _more in range(promised):
			state.queue.push_front({"kind": "birthstone", "unit": unit.id, "replay": true})
	## How hot a streak next turn rides on, for the screens to wear: a reroll earned (1), a die
	## (2), doubled Resonance (3). The highest any firing this turn reached.
	if not dry:
		var streak: int = 0
		for entry in tiers:
			if not bool(entry.get("active", false)):
				continue
			for effect in entry.get("effects", []):
				match str(effect.get("kind", "")):
					"grant_reroll": streak = maxi(streak, 1)
					"bonus_die": streak = maxi(streak, 2)
					"double_resonance_next": streak = maxi(streak, 3)
		unit.streak_next = maxi(int(unit.get("streak_next", 0)), streak)
	## The Birthstone is a gem that fired, as far as a Chainmail is concerned.
	var answered: Array = []
	if fired and not dry:
		tally_add(unit, "birthstone", 1)
		## A Birthstone's blow counts for the run's biggest hit as much as a gem's does.
		var hit: int = int(unit.get("dealt", 0)) - dealt_before
		if str(unit.get("side", "")) == "player" and hit > int(stats_of(unit).get("best_hit", {}).get("amount", 0)):
			stats_of(unit).best_hit = {"amount": hit, "stone_id": "birthstone", "skill": str(def.get("name", "Birthstone")), "socket": -1,
				"creature": headline(state), "depth": int(state.get("depth", 0))}
	if fired and not done(state):
		answered = _answer_fire(state, unit, _fire_answers(unit), rng)
	_settle_marks(state)
	_check_outcome(state)
	## The lit tiers are counted and land one after another, so the step holds all of them:
	## a Thousand Cuts is one tier throwing twenty bolts, a Rally three tiers in a row.
	var played: float = 0.0
	for entry in tiers:
		if bool(entry.active):
			played += tier_span(entry)
	return _event(state, "birthstone", {"unit": unit.id, "name": str(def.get("name", "Birthstone")), "style": str(def.get("style", "")),
		"tiers": tiers, "fired": fired, "dice": all_dice, "resonance": opened, "climbed": resonance - opened, "replay": replay, "promised": promised, "answers": answered, "doubled": doubled,
		"face": face, "change": change,
		"duration": (BASE_DURATION.birthstone + played) if fired else BASE_DURATION.gem_fizzle})

static func colors_fired(unit: Dictionary) -> int:
	## How many of the six colors have fired on this rail this turn (an opal is none of them).
	var seen: Dictionary = {}
	for colors in unit.get("fired_colors", []):
		for color in colors:
			if DeepContent.color_KEYS.has(str(color)):
				seen[str(color)] = true
	return seen.size()

static func wear(unit: Dictionary, character_key: String, worn: String = "") -> void:
	## Puts another Birthstone on a unit: one of its own delver's, or another delver's lent for
	## the day. The fight fires the stone it is handed; the screens draw the one it names
	## (`DeepStone.birthstone_for`).
	if character_key != str(unit.get("character", "")):
		unit.birthstone_of = character_key
	else:
		unit.erase("birthstone_of")
	unit.birthstone = DeepContent.birthstone_def(character_key, worn).duplicate(true)
	unit.birthstone_key = DeepContent.birthstone_key(character_key, worn)

static func trophies(unit: Dictionary) -> int:
	## The Trophies a Renown has taken this run.
	return int(unit.get("run_counts", {}).get(TROPHIES, 0))

static func face_of(a: Dictionary) -> String:
	## The face a hand wears for Motley: "odd" when every die is odd, "even" when every die is
	## even, "" when it is mixed. A hand with no dice wears none.
	var count: int = int(a.get("dice_count", 0))
	if count <= 0:
		return ""
	if int(a.get("odd", 0)) == count:
		return "odd"
	if int(a.get("even", 0)) == count:
		return "even"
	return ""

static func next_face_pays(unit: Dictionary) -> int:
	## What the Changing Face would multiply a face by this turn, if it is the other face from
	## last turn's: 2 the first time the faces change, 3 the next, and so on. 1 with no run on.
	if str(unit.get("last_face", "")).is_empty():
		return 1
	return 2 + int(unit.get("change", 0))

static func tier_span(entry: Dictionary) -> float:
	## One lit tier on screen: its count, then what it does landing (at the least BIRTH_LAND,
	## for a guard, a heal or a stun to be seen). A tier with nothing left to hit takes none (P3).
	if bool(entry.get("unopposed", false)):
		return 0.0
	return birth_span(entry.get("count", {})) + maxf(BIRTH_LAND, hits_span(entry.get("effects", []))) + ticks_span(entry.get("effects", []))

static func birth_count(name: String, trigger: Dictionary, resolved: Array, resonance: int, a: Dictionary, strength: int, pace: float) -> Dictionary:
	## What one lit tier is seen to add up to, for the screen to count out before it lands:
	## its name, called out; the number Resonance multiplies (the tier's own three, or the
	## crowns showing, which hop); Resonance itself; what the pot held and what the bank put
	## in; the Strength every blow carries; and the figure each blow lands with, so many times.
	## `resolved` is [def, applied, results] for each effect the tier fired. A tier with no
	## figure (a cleanse, an Encore, the poison ticking) is only called out. Nothing reads this
	## back: it says what the rules already did. `trigger` is the tier's, as described.
	var count: Dictionary = {"name": name, "line": str(trigger.get("words", "")), "pace": pace,
		"trigger": {"kind": str(trigger.get("kind", "")), "need": int(trigger.get("need", 0))}}
	var headline: int = -1
	for index in range(resolved.size()):
		var applied: Dictionary = resolved[index][1]
		if str(applied.get("kind", "")) in TALLY_KINDS and str(applied.get("kind", "")) != "gold":
			headline = index
			break
	for entry in resolved:
		var applied: Dictionary = entry[1]
		if str(applied.get("kind", "")) == "pot" and not entry[2].is_empty():
			var moved: Dictionary = entry[2][0]
			count.pot = {"mode": str(moved.get("mode", "")), "was": int(moved.get("was", 0)), "moved": int(moved.get("moved", 0)), "total": int(moved.get("total", 0))}
		elif str(applied.get("kind", "")) == "gold" and headline >= 0:
			## All In pays him what the pot took off them.
			var paid: int = 0
			for result in entry[2]:
				paid += int(result.get("amount", 0)) if result is Dictionary else 0
			count.payout = paid
	if headline < 0:
		return count
	var def: Dictionary = resolved[headline][0]
	var headline_applied: Dictionary = resolved[headline][1]
	var kind: String = str(headline_applied.kind)
	var amount: int = int(headline_applied.get("amount", 0))
	count.kind = kind
	count.target = str(headline_applied.get("target", ""))
	count.repeat = maxi(1, int(headline_applied.get("repeat", 1)))
	var expr: Variant = def.get("amount", null)
	var other: Array = _resonance_factor(expr)
	if not other.is_empty():
		## Resonance times something: the something is the base, Resonance its multiplier.
		count.res = resonance
		var by: Variant = other[0]
		if by == null:
			count.coef = 1
		else:
			count.coef = DeepRules.amount(by, {"a": a})
			if by is Dictionary and str(by.get("term", "")) == "crowns":
				count.coef_what = "crowns"
				count.coef_dice = a.get("crown_ids", []).duplicate()
	elif _reads_pot(expr):
		## The pot is the figure: what it held, then what the bank matched (a Raise, All In),
		## or half of it (a Bust).
		count.half = _halves(expr)
		count.base = int(count.get("pot", {}).get("was", amount * (2 if bool(count.half) else 1)))
	else:
		count.base = amount
	## A blow thrown once for every point on the highest die: that die says how many.
	var times: Variant = def.get("repeat", null)
	if times is Dictionary and str(times.get("term", "")) == "high":
		var showing: Array = a.get("ids_by_value", {}).get(int(a.get("high", 0)), [])
		if showing.is_empty():
			showing = a.get("wilds", [])
		count.repeat_die = str(showing[0]) if not showing.is_empty() else ""
	var adds: Array = []
	if kind == "damage" and amount > 0 and strength > 0 and count.target != "self":
		adds.append({"what": "strength", "by": strength})
		amount += strength
	count.adds = adds
	count.amount = amount
	## Anything else the tier lands with its figure (Full Motley's guard beside its blow).
	var also: Array = []
	for index in range(resolved.size()):
		var applied: Dictionary = resolved[index][1]
		if index == headline or not str(applied.get("kind", "")) in TALLY_KINDS or str(applied.get("kind", "")) == "gold":
			continue
		## An effect whose figure is read off another's (Transfusion deals what it healed: its
		## `amount` is a percent, not a number) shows what it landed, never its raw amount.
		var shown: int = _landed_amount(resolved[index]) if _derived(applied) else int(applied.get("amount", 0))
		if shown > 0:
			also.append({"kind": str(applied.kind), "amount": shown})
	count.also = also
	## A tier that came to nothing (no Resonance to multiply, a heal at full health) is not
	## counted out: the screen shows a small grey pill for a moment instead (F1, November 13).
	var why: String = _paid_nothing(resolved, resonance)
	if not why.is_empty():
		count.nothing = why
	return count

static func _paid_nothing(resolved: Array, resonance: int) -> String:
	## Why a lit tier landed nothing at all, in a few words, or "" when it landed something.
	## Only a tier made of plain figures counts: anything else it does is worth seeing.
	if resolved.is_empty():
		return ""
	var healing: bool = false
	for entry in resolved:
		var applied: Dictionary = entry[1]
		var kind: String = str(applied.get("kind", ""))
		## A Keep (Rampart) holds every point of Block: it lands no number, but it is worth seeing.
		if not kind in TALLY_KINDS or bool(applied.get("keep_all", false)):
			return ""
		for result in entry[2]:
			if not result is Dictionary:
				continue
			if result.has("overflow") or result.has("overflow_hits") or not result.get("rebound", []).is_empty():
				return ""
			if kind == "heal":
				healing = true
				if int(result.get("healed", 0)) > 0:
					return ""
			elif int(result.get("amount", 0)) > 0 or int(result.get("hp_loss", 0)) > 0 or int(result.get("absorbed", 0)) > 0:
				return ""
		if kind != "heal" and int(applied.get("amount", 0)) > 0 and not _derived(applied):
			return ""
	if healing and resonance > 0:
		return "nothing to heal"
	return "no Resonance" if resonance <= 0 else "nothing to land"

static func _derived(applied: Dictionary) -> bool:
	## An effect whose figure is read off something else as it lands (a share, what an earlier
	## effect did, a status, the target's own): its `amount` is a percent or a coefficient, not
	## the number it lands with.
	return applied.has("share") or applied.has("from_result") or applied.has("of_status") or applied.has("of_target") \
		or bool(applied.get("missing_hp_bonus", false)) or bool(applied.get("split_party", false))

static func _landed_amount(entry: Array) -> int:
	## The figure one resolved effect landed with: the largest of its results' amounts (each
	## blow of a Transfusion is what the heal restored; the count says the figure, not the sum).
	var most: int = 0
	for result in entry[2]:
		if result is Dictionary:
			most = maxi(most, int(result.get("amount", 0)))
	return most

static func _resonance_factor(expr: Variant) -> Array:
	## [the other factor] when an amount is Resonance times something ([null] when it is
	## Resonance alone); [] when it is not written on Resonance.
	if not expr is Dictionary:
		return []
	if str(expr.get("term", "")) == "resonance":
		return [null]
	if str(expr.get("op", "")) != "*" or expr.get("args", []).size() != 2:
		return []
	for index in range(2):
		var arg: Variant = expr.args[index]
		if arg is Dictionary and str(arg.get("term", "")) == "resonance":
			return [expr.args[1 - index]]
	return []

static func _reads_pot(expr: Variant) -> bool:
	if not expr is Dictionary:
		return false
	if str(expr.get("term", "")) == "pot":
		return true
	for arg in expr.get("args", []):
		if _reads_pot(arg):
			return true
	return false

static func _halves(expr: Variant) -> bool:
	## Half of something, floored: a Bust's half of the pot.
	if not expr is Dictionary or str(expr.get("op", "")) != "floor_div":
		return false
	var args: Array = expr.get("args", [])
	return args.size() == 2 and (args[1] is int or args[1] is float) and int(args[1]) == 2

static func birth_span(count: Dictionary) -> float:
	## How long a tier's count takes on screen, from its name being called to its figure
	## leaving, at the pace the host chose: all of it at Full, half at Quick, and at Off the
	## name and the figure together, for a moment.
	if count.is_empty():
		return 0.0
	var pace: float = clampf(float(count.get("pace", 1.0)), 0.0, 1.0)
	## A tier that came to nothing is only a glance: its grey pill (F1, November 13, 2026).
	if pace <= 0.0 or count.has("nothing"):
		return BIRTH_GLANCE
	var span: float = BIRTH_CALL
	if count.has("amount"):
		var dice: int = count.get("coef_dice", []).size()
		if dice > 0:
			span += tally_die_gap(dice) * float(dice - 1) + TALLY_FLIGHT
		elif int(count.get("coef", 1)) != 1 or count.has("base"):
			span += TALLY_STEP
		if count.has("res"):
			span += BIRTH_FLOW
		if str(count.get("pot", {}).get("mode", "")) in ["double", "all"] and count.has("base"):
			span += TALLY_STEP
		if bool(count.get("half", false)):
			span += TALLY_STEP
		span += TALLY_FUSE
		if not str(count.get("repeat_die", "")).is_empty():
			span += TALLY_STEP
		span += TALLY_STEP * float(count.get("adds", []).size())
	return span * pace

static func _has_effect(tier: Dictionary, kind: String) -> bool:
	for effect in tier.get("effects", []):
		if effect is Dictionary and str(effect.get("kind", "")) == kind:
			return true
	return false

static func _fire_answers(unit: Dictionary) -> Array:
	## What a Chainmail or a Contagion hands over for a gem or Birthstone firing now: this turn's,
	## and what a Flawless Contagion left standing for the fight.
	var answers: Array = unit.get("after_fire", []).duplicate(true)
	answers.append_array(unit.get("after_fire_fight", {}).values().duplicate(true))
	return answers

static func _answer_fire(state: Dictionary, unit: Dictionary, answers: Array, rng: RandomNumberGenerator) -> Array:
	## What a Chainmail or a Contagion earlier this turn gives for one more gem fired: its
	## block, spikes or poison, through the same pipeline as anything else, so a Rebound
	## answers the block and Ward turns the poison away.
	var out: Array = []
	for answer in answers:
		var hits: Array = _apply(state, unit, {"kind": str(answer.kind), "amount": int(answer.amount), "target": str(answer.target), "repeat": 1}, rng)
		for hit in hits:
			hit.answer = true
		out.append_array(hits)
		if done(state):
			break
	return out

static func _birthstone_effect(state: Dictionary, unit: Dictionary, effect: Dictionary, dry: bool, replay: bool, rng: RandomNumberGenerator = null) -> Dictionary:
	var kind: String = str(effect.kind)
	var amount: int = int(effect.amount)
	var out: Dictionary = {"kind": kind, "amount": amount, "target": unit.id}
	match kind:
		"replay_rail":
			## Encore: every gem that fired plays again, in order, then the Birthstone once more.
			var sockets: Array = unit.get("fired_sockets", []).duplicate()
			sockets.sort()
			out.sockets = sockets
			if dry or replay or bool(unit.get("replaying", false)) or sockets.is_empty():
				out.nothing = true
			else:
				unit.replaying = true
				var again: Array = []
				for socket in sockets:
					again.append({"kind": "gem", "unit": unit.id, "socket": int(socket), "retrigger": true, "replay": true})
				again.append({"kind": "birthstone", "unit": unit.id, "replay": true})
				state.queue = again + state.queue
		"tick_poison":
			var ticks: Array = []
			for foe in living(state.enemies):
				for _time in range(maxi(0, amount)):
					if int(foe.statuses.get("poison", 0)) <= 0 or int(foe.hp) <= 0:
						break
					var tick: Dictionary = _poison_tick(state, foe, rng)
					if not tick.is_empty():
						ticks.append(tick)
			out.ticks = ticks
			_check_outcome(state)
		"stone_drop":
			if not dry:
				unit.stone_drops = int(unit.get("stone_drops", 0)) + amount
			out.stone_drops = int(unit.get("stone_drops", 0))
		"arpeggio":
			## An Arpeggio: the scale is played a note at a time. Each die in it adds the number
			## it shows to the Resonance, and then that share of the Resonance lands on every
			## creature. What it adds stays on the rail, so a second pass climbs from the first.
			var reads: int = int(effect.get("reads", unit.get("resonance", 0)))
			var climb: Dictionary = DeepHand.analyze(unit.hand).get("scale", {})
			var notes: Array = []
			var landed: Array = []
			var gained: int = 0
			for index in range(climb.get("dice", []).size()):
				var by: int = maxi(0, int(climb.values[index]))
				gained = DeepRules.sat_add(gained, by)
				unit.resonance = DeepRules.sat_add(int(unit.get("resonance", 0)), by)
				var blow: int = DeepRules.sat_muldiv(DeepRules.sat_add(reads, gained), maxi(0, amount), 100)
				var hits: Array = _apply(state, unit, {"kind": "damage", "amount": blow, "target": "enemies", "repeat": 1}, rng) if blow > 0 else []
				notes.append({"die": str(climb.dice[index]), "value": by, "resonance": DeepRules.sat_add(reads, gained), "amount": blow, "hits": hits})
				landed.append_array(hits)
				if done(state):
					break
			out.notes = notes
			out.hits = landed
			out.gained = gained
			out.resonance_after = DeepRules.sat_add(reads, gained)
			if notes.is_empty():
				out.nothing = true
		"prize":
			## A One-Armed Bandit: every set its tier read pays the prize its number names in the
			## stone's `prizes`, worth so many times the Resonance, `amount` times over. A number
			## with no prize of its own takes the `other` one, worth a point more for every point
			## the number is over `value_less`.
			var reads: int = int(effect.get("reads", unit.get("resonance", 0)))
			var table: Dictionary = unit.get("birthstone", {}).get("prizes", {})
			var paid: Array = []
			var landed: Array = []
			for group in effect.get("sets", []):
				var number: int = int(group.get("value", 0))
				var prize: Dictionary = table.get(str(number), table.get("other", {}))
				if prize.is_empty():
					continue
				var mult: int = int(prize.get("mult", 1))
				if prize.has("value_less"):
					mult = maxi(1, number - int(prize.value_less))
				var worth: int = DeepRules.sat_mul(reads, mult)
				var hits: Array = _apply(state, unit, {"kind": str(prize.get("kind", "damage")), "amount": worth, "target": str(prize.get("target", "enemy")), "repeat": maxi(1, amount)}, rng) if worth > 0 else []
				paid.append({"value": number, "count": int(group.get("count", 0)), "dice": group.get("dice", []).duplicate(), "prize": str(prize.get("kind", "damage")),
					"amount": worth, "times": maxi(1, amount), "hits": hits})
				landed.append_array(hits)
				if done(state):
					break
			out.paid = paid
			out.hits = landed
			if paid.is_empty():
				out.nothing = true
		"quilt":
			## A Patchwork's Quilt: every color that has fired this turn gives its own gift, each
			## worth the amount, in the six colors' order.
			var seen: Dictionary = {}
			for colors in unit.get("fired_colors", []):
				for color in colors:
					seen[str(color)] = true
			var given: Array = []
			var gifts: Array = []
			var sewn: int = 0
			for color in QUILT_GIFTS:
				if seen.has(color):
					sewn += 1
			for color in QUILT_GIFTS:
				if not seen.has(color) or amount <= 0:
					continue
				var gift: Array = QUILT_GIFTS[color]
				## White's gift opens the next rail, so it is worth a point for each color sewn
				## and not the Resonance: worth the Resonance, every Quilt paid for a bigger one
				## the turn after (341, 804, 1,459, 2,582 a turn on the balance bench).
				var worth: int = sewn if str(gift[0]) == "charged" else amount
				for hit in _apply(state, unit, {"kind": str(gift[0]), "amount": worth, "target": str(gift[1]), "repeat": 1}, rng):
					hit.color = color
					given.append(hit)
				gifts.append(color)
				if done(state):
					break
			out.colors = gifts
			out.hits = given
			if given.is_empty():
				out.nothing = true
		"second_act":
			## A Patchwork's Whole Cloth: every die is thrown again and the whole rail plays once
			## more on the new hand, the Birthstone after it. Once a turn: the Birthstone's second
			## go is a replay, on which this tier stays dark.
			if dry or replay or bool(unit.get("second_act", false)):
				out.nothing = true
			else:
				unit.second_act = true
				out.thrown = _restart_rail(state, unit, rng)
				var after: int = 0
				while after < state.queue.size() and str(state.queue[after].get("kind", "")) == "gem" and str(state.queue[after].get("unit", "")) == str(unit.id):
					after += 1
				state.queue.insert(after, {"kind": "birthstone", "unit": unit.id, "replay": true})
		"grow_dice":
			## A Standing Ovation: every die in the bowl a size bigger for the rest of the fight
			## (the fight gives them back as they were, see `dice_after_fight`).
			var grown: Array = []
			for die in unit.get("dice", []):
				if bool(die.get("bonus", false)) or not DeepOddities.resize_refusal(die, maxi(1, amount)).is_empty():
					continue
				if not dry:
					## Counted, not copied: the fight files each die back down by as many sizes
					## (`dice_after_fight`), so a face raised for good after the Ovation stays raised.
					if not unit.has("fight_grown"):
						unit.fight_grown = {}
					DeepOddities.resize(die, maxi(1, amount))
					unit.fight_grown[str(die.get("id", ""))] = int(unit.fight_grown.get(str(die.get("id", "")), 0)) + maxi(1, amount)
				grown.append(str(die.get("id", "")))
			if not dry:
				_retop(unit)
			out.dice = grown
			if grown.is_empty():
				out.nothing = true
		"fight_count":
			## A Bloodroot counts the 1s it has been shown this fight. Each die is counted once a
			## turn: a replay (an Encore, a Birthright) shows it the same 1s again, and they are
			## not new ones rolled. What was new this firing is `fresh_ones`, for the growth.
			var ids: Array = effect.get("dice", [])
			var counted: Dictionary = unit.get("fight_counted", {}) if unit.get("fight_counted", null) is Dictionary else {}
			if int(counted.get("turn", -1)) != int(state.get("turn", 0)):
				counted = {"turn": int(state.get("turn", 0)), "ids": []}
			var fresh: int = 0
			if ids.is_empty():
				fresh = maxi(0, amount)
			else:
				for id in ids:
					if not counted.ids.has(id):
						counted.ids.append(id)
						fresh += 1
			if not dry:
				unit.fight_counted = counted
			unit.fight_ones = DeepRules.sat_add(int(unit.get("fight_ones", 0)), fresh)
			unit.fresh_ones = fresh
			out.total = int(unit.fight_ones)
			out.fresh = fresh
		"pot":
			## What is on the table. Staking moves Pyrite out of the bank in the same breath,
			## so what the Gambler owns is the ceiling on what he can ever have riding, and a
			## Bust leaves the lot behind.
			var mode: String = str(effect.get("pot_mode", "ante"))
			var before: int = int(unit.get("pot", 0))
			var moved: int = 0
			if mode == "lose":
				if not dry:
					unit.pot = 0
			else:
				var wanted: int = amount if mode == "ante" else (before if mode == "double" else DeepRules.pyrite(unit))
				moved = stake(unit, wanted) if not dry else mini(maxi(0, wanted), DeepRules.pyrite(unit))
			out.mode = mode
			out.was = before
			out.moved = moved
			out.total = int(unit.get("pot", 0)) if not dry else before + moved
	return out

static func stake(unit: Dictionary, wanted: int) -> int:
	## Move Pyrite from the bank onto the table, as much of `wanted` as there is to move.
	## Returns what actually went in. Spending rides on `pyrite_delta` the way Wager and
	## Stake do, so the bank reads right for everything else that asks it mid-fight.
	var moved: int = clampi(wanted, 0, DeepRules.pyrite(unit))
	if moved <= 0:
		return 0
	unit.pot = int(unit.get("pot", 0)) + moved
	unit.pyrite_delta = int(unit.get("pyrite_delta", 0)) - moved
	return moved

static func all_or_nothing(unit: Dictionary) -> bool:
	## Florin's All or Nothing: he throws the whole bowl or none of it.
	return str(unit.get("passive", {}).get("kind", "")) == "all_or_nothing"

static func _rank_full(unit: Dictionary, stone: Dictionary, rank: String) -> bool:
	## Whether a stone's Cut or Clarity has no higher to go, counting what this fight has raised.
	var raised: int = int(unit.get("gem_buffs", {}).get(str(stone.get("id", "")), {}).get(rank, 0))
	if rank == "clarity":
		return int(stone.get("clarity", 0)) + raised >= DeepContent.clarity_index("FLAWLESS")
	if rank == "cut":
		return int(stone.get("cut", 0)) + raised + int(unit.get("rank_buff", {}).get("cut", 0)) >= DeepPatterns.STEPS - 1
	return false

static func _largest_die(unit: Dictionary, count_phantoms: bool = false) -> Dictionary:
	## The die in the hand with the most faces; between two as large, the one showing more. A
	## Flawless Refract counts the phantoms it has thrown this turn as well.
	if count_phantoms:
		var biggest: Dictionary = _largest_die(unit)
		for made in unit.get("refracted", []):
			if biggest.is_empty() or made.get("faces", []).size() > biggest.get("faces", []).size():
				biggest = made
		return biggest
	var best: Dictionary = {}
	var best_roll: Dictionary = {}
	for roll in unit.get("hand", []):
		if bool(roll.get("phantom", false)):
			continue
		var die: Dictionary = _die_of(unit, str(roll.get("die_id", "")))
		if die.is_empty():
			continue
		var faces: int = die.get("faces", []).size()
		var best_faces: int = best.get("faces", []).size() if not best.is_empty() else -1
		if best.is_empty() or faces > best_faces or (faces == best_faces and int(roll.get("value", 0)) > int(best_roll.get("value", 0))):
			best = die
			best_roll = roll
	return best

static func is_crown(roll: Dictionary) -> bool:
	## A die showing the highest face it has, read the way DeepHand counts crowns: a wild
	## always is (`DeepDice.crowned`).
	return DeepDice.crowned(roll)

static func _retop(unit: Dictionary) -> void:
	## Every roll in the hand read against its die as it is now, after a die grew or shrank
	## mid-turn: a d6's 6 on a die an Ovation made a d8 is no longer its top face.
	for roll in unit.get("hand", []):
		if bool(roll.get("phantom", false)):
			continue
		var die: Dictionary = _die_of(unit, str(roll.get("die_id", "")))
		if not die.is_empty():
			roll.top = DeepDice.top(die)

static func _crown_ids(hand: Array) -> Dictionary:
	var out: Dictionary = {}
	for roll in hand:
		if is_crown(roll):
			out[str(roll.get("die_id", ""))] = true
	return out

static func _crowns_rolled(unit: Dictionary, rolls: Array, planning: bool) -> Array:
	## All or Nothing: every crown that comes up rings the rail once. In planning it is banked
	## the way a Crystal die's Resonance is, so the rail starts from it. Returns the die ids.
	if not all_or_nothing(unit):
		return []
	var crowned: Array = []
	for roll in rolls:
		if bool(roll.get("carried", false)) or bool(roll.get("kept", false)):
			continue
		if is_crown(roll):
			crowned.append(str(roll.get("die_id", "")))
	if not crowned.is_empty():
		if planning:
			unit.initial_resonance = DeepRules.sat_add(int(unit.get("initial_resonance", 0)), crowned.size())
		unit.resonance = DeepRules.sat_add(int(unit.get("resonance", 0)), crowned.size())
	return crowned

static func _crowns_changed(unit: Dictionary, before: Dictionary) -> Array:
	## The crowns a gem's turn on the hand brought up: a phantom thrown or copied onto a top
	## face, a die turned or raised onto one. All or Nothing counts each of them too.
	if not all_or_nothing(unit):
		return []
	var fresh: Array = []
	for roll in unit.hand:
		var id: String = str(roll.get("die_id", ""))
		if is_crown(roll) and not before.has(id):
			fresh.append(id)
	if not fresh.is_empty():
		unit.resonance = DeepRules.sat_add(int(unit.get("resonance", 0)), fresh.size())
	return fresh

static func _loaded(unit: Dictionary, ids: Array, rng: RandomNumberGenerator) -> Array:
	## The Gambler's Loaded dice: any die that lands on a 1 is thrown once more, free. `ids`
	## limits it to the dice just thrown; empty means the whole hand. Returns the dice re-thrown.
	if str(unit.get("passive", {}).get("kind", "")) != "free_reroll_value":
		return []
	var unlucky: int = int(unit.passive.get("amount", 1))
	var by_id: Dictionary = {}
	for die in unit.dice:
		by_id[str(die.get("id", ""))] = die
	var thrown: Array = []
	for index in range(unit.hand.size()):
		var roll: Dictionary = unit.hand[index]
		var id: String = str(roll.get("die_id", ""))
		if bool(roll.get("phantom", false)) or (not ids.is_empty() and not ids.has(id)) or not by_id.has(id):
			continue
		if str(roll.get("kind", "plain")) != "plain" or int(roll.get("value", 0)) != unlucky:
			continue
		var again: Dictionary = DeepDice.roll_one(by_id[id], rng, int(roll.get("rerolls", 0)))
		again.held = bool(roll.get("held", false))
		again.loaded = true
		unit.hand[index] = again
		thrown.append(id)
	return thrown

static func _pay_dues(state: Dictionary, unit: Dictionary, ids: Array = []) -> Dictionary:
	## What a throw owed the table, paid out: Crystal rings, Copper and a Golden face
	## pay pyrite, Blood takes its price for being thrown again, and the Glass that broke is
	## gone. `ids` limits it to the dice just thrown; empty means the whole hand.
	var thrown: Array = []
	for roll in unit.get("hand", []):
		if ids.is_empty() or ids.has(str(roll.get("die_id", ""))):
			thrown.append(roll)
	var dues: Dictionary = DeepDice.throw_dues(thrown)
	if int(dues.resonance) > 0:
		## Planning is before the rail begins, and the rail begins from what was banked, so
		## a Crystal die has to put its Resonance in both hands or the throw is forgotten.
		unit.initial_resonance = DeepRules.sat_add(int(unit.get("initial_resonance", 0)), int(dues.resonance))
		unit.resonance = DeepRules.sat_add(int(unit.get("resonance", 0)), int(dues.resonance))
	if int(dues.pyrite) > 0:
		unit.pyrite_delta = int(unit.get("pyrite_delta", 0)) + int(dues.pyrite)
	if int(dues.hp) > 0 and not bool(unit.get("downed", false)):
		unit.hp = maxi(1, int(unit.hp) - int(dues.hp))
	for id in dues.shattered:
		break_die(state, unit, str(id), "shattered")
	dues.hp_after = int(unit.hp)
	return dues

static func break_die(_state: Dictionary, unit: Dictionary, die_id: String, reason: String = "broken") -> bool:
	## A die is gone: out of the bowl and out of the hand at once. The slot it held is
	## remembered, and at the start of the next turn the hero has that die back the way they
	## came down with it — no pattern they cut into it, no etching, no material.
	var at: int = -1
	for index in range(unit.get("dice", []).size()):
		if str(unit.dice[index].get("id", "")) == die_id:
			at = index
			break
	if at < 0:
		return false
	if str(unit.dice[at].get("material", "")) == "granite":
		return false
	if not unit.has("broken_dice"):
		unit.broken_dice = []
	unit.broken_dice.append({"at": at, "id": die_id, "reason": reason})
	unit.dice.remove_at(at)
	for index in range(unit.get("hand", []).size() - 1, -1, -1):
		if str(unit.hand[index].get("die_id", "")) == die_id:
			unit.hand.remove_at(index)
	return true

static func break_gem(_state: Dictionary, unit: Dictionary, socket: int) -> bool:
	## A gem is destroyed. The socket stands empty for a turn, and then the stone this hero
	## walked in with is in it again.
	if socket < 0 or socket >= unit.get("rail", []).size() or not unit.rail[socket] is Dictionary:
		return false
	if not unit.has("broken_gems"):
		unit.broken_gems = []
	unit.broken_gems.append({"at": socket, "stone_id": str(unit.rail[socket].get("id", ""))})
	unit.rail[socket] = null
	return true

static func _regrow(unit: Dictionary) -> Dictionary:
	## The start of a turn: what was broken last turn comes back. A die returns as the one
	## its hero went down with; a gem returns as the one that was in that socket.
	var out: Dictionary = {"dice": [], "sockets": []}
	for entry in unit.get("broken_dice", []):
		var die: Dictionary = _regrown_die(unit, entry)
		unit.dice.insert(clampi(int(entry.get("at", 0)), 0, unit.get("dice", []).size()), die)
		out.dice.append(die.duplicate(true))
	unit.broken_dice = []
	for entry in unit.get("broken_gems", []):
		var socket: int = int(entry.get("at", -1))
		var was: Array = unit.get("initial_rail", [])
		if socket >= 0 and socket < unit.get("rail", []).size() and socket < was.size() and was[socket] is Dictionary:
			unit.rail[socket] = was[socket].duplicate(true)
			out.sockets.append(socket)
	unit.broken_gems = []
	return out

static func _regrown_die(unit: Dictionary, entry: Dictionary) -> Dictionary:
	## What a broken die grows back as: the hero's starting die for that slot, plain.
	var refs: Array = DeepContent.character(str(unit.get("character", ""))).get("dice", [])
	var slot: int = int(entry.get("at", 0))
	return DeepForge.die_from(refs[slot] if slot >= 0 and slot < refs.size() else "D6", str(entry.get("id", "")))

static func _blood_feeds(state: Dictionary, dead: Dictionary) -> void:
	## Something died where a Blood die could see it. The face it is showing climbs by one,
	## on the die itself, for the rest of the run.
	if str(dead.get("side", "")) != "enemy":
		return
	for unit in state.get("players", []):
		for roll in unit.get("hand", []):
			if str(roll.get("material", "")) != "blood" or bool(roll.get("phantom", false)):
				continue
			for die in unit.get("dice", []):
				if str(die.get("id", "")) != str(roll.get("die_id", "")):
					continue
				var index: int = int(roll.get("face", -1))
				if index < 0 or index >= die.get("faces", []).size():
					continue
				die.faces[index].value = int(die.faces[index].get("value", 0)) + 1
				roll.value = DeepDice.face_value(die.faces[index])
				roll.top = DeepDice.top(die)
				roll.fed = true

static func _mutate_hand(unit: Dictionary, effect: Dictionary) -> Dictionary:
	## White gems change the hand every gem after them reads.
	var hand: Array = unit.hand
	var amount: int = int(effect.amount)
	var kind: String = str(effect.kind)
	var changed: Array = []
	var real: Array = hand.filter(func(r: Dictionary) -> bool: return not str(r.get("kind", "plain")) in ["wild", "blank"] and not bool(r.get("phantom", false)))
	var high: int = 0
	for roll in real:
		high = maxi(high, int(roll.value))
	match kind:
		"raise_low":
			var lowest: Dictionary = _extreme(real, true)
			if not lowest.is_empty():
				## An amount of 99 or more means "up to the top": as high as the hand goes, or the die can.
				lowest.value = mini(int(lowest.value) + amount, maxi(high, int(lowest.get("top", high)))) if amount >= 99 else int(lowest.value) + amount
				changed.append(str(lowest.die_id))
		"raise_high":
			var highest: Dictionary = _extreme(real, false)
			if not highest.is_empty():
				highest.value = int(highest.value) + amount
				changed.append(str(highest.die_id))
		"set_match":
			for _i in range(amount):
				var a: Dictionary = DeepHand.analyze(hand)
				var best: Dictionary = a.get("best_set", {})
				var target_value: int = int(best.get("value", high))
				var candidate: Dictionary = {}
				for roll in real:
					if best.get("dice", []).has(str(roll.die_id)) or changed.has(str(roll.die_id)):
						continue
					if candidate.is_empty() or int(roll.value) < int(candidate.value):
						candidate = roll
				if candidate.is_empty():
					break
				candidate.value = target_value
				changed.append(str(candidate.die_id))
		"graft_pairs":
			changed = _graft_pairs(hand, real)
		"flip_low", "flip_high":
			var sorted: Array = real.duplicate()
			sorted.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.value) < int(y.value) if kind == "flip_low" else int(x.value) > int(y.value))
			for index in range(mini(amount, sorted.size())):
				var roll: Dictionary = sorted[index]
				roll.value = maxi(1, int(roll.get("top", 6)) + 1 - int(roll.value))
				changed.append(str(roll.die_id))
		"phantom_high", "phantom_low":
			var picked: Dictionary = _extreme(real, kind == "phantom_low")
			if not picked.is_empty():
				for index in range(amount):
					var ghost: Dictionary = DeepDice.phantom(picked, "%s_ph%d_%d" % [str(picked.die_id), hand.size(), index])
					## A Flawless Sediment's phantom shows a number of its own: a 1.
					if effect.has("shows"):
						ghost.value = int(effect.shows)
						ghost.kind = "plain"
						ghost.erase("shown")
						ghost.erase("counted")
						ghost.erase("base")
					hand.append(ghost)
					changed.append(str(ghost.die_id))
		"phantom_step":
			## A Terrace: a phantom one above the highest value showing (`dir: down`, one below
			## the lowest). One a go, so a heavy stone's goes climb a stair.
			for _i in range(amount):
				var ghost: Dictionary = step_phantom(hand, str(effect.get("dir", "up")) == "down", "%s_step%d" % [str(unit.get("id", "p")), hand.size()])
				if ghost.is_empty():
					break
				hand.append(ghost)
				changed.append(str(ghost.die_id))
	## No copy of the hand rides along: the screens read the unit's own, and a copy per proc
	## was the whole hand again for every phantom.
	var did: Dictionary = {"kind": kind, "amount": amount, "dice": changed}
	if kind == "phantom_step":
		did.dir = str(effect.get("dir", "up"))
	return did

static func step_phantom(hand: Array, down: bool, id: String) -> Dictionary:
	## A Terrace's phantom: a die of its own showing one above the highest value in the hand,
	## phantoms included (a wild reads as its top), or one below the lowest (wilds left out,
	## nothing under 1). It is the size of the die it steps from, a size up while the value
	## will not fit. Empty when there is nothing to step from.
	var from: Dictionary = {}
	var at: int = 0
	for roll in hand:
		var face_kind: String = str(roll.get("kind", "plain"))
		if face_kind == "blank" or (down and face_kind == "wild"):
			continue
		var value: int = int(roll.get("top", roll.get("value", 0))) if face_kind == "wild" else int(roll.get("value", 0))
		if from.is_empty() or (value < at if down else value > at):
			from = roll
			at = value
	if from.is_empty():
		return {}
	var value: int = at - 1 if down else at + 1
	if value < 1:
		return {}
	var shape: String = str(from.get("shape", "D6"))
	if value > int(from.get("top", DeepDice.size_of(shape))):
		var tier: int = maxi(0, DeepDice.TIERS.find(shape))
		while DeepDice.size_of(str(DeepDice.TIERS[tier])) < value and tier < DeepDice.TIERS.size() - 1:
			tier += 1
		shape = str(DeepDice.TIERS[tier])
	var die: Dictionary = DeepDice.make(shape, id)
	var face: int = -1
	var faces: Array = die.get("faces", [])
	for index in faces.size():
		if DeepDice.face_value(faces[index]) == value:
			face = index
			break
	return {"die_id": id, "shape": shape, "material": "", "value": value, "face": face, "kind": "plain",
		"top": maxi(DeepDice.top(die), value), "held": false, "rerolls": 0, "locked": false, "explosions": 0,
		"climbed": false, "shattered": false, "phantom": true, "source_id": ""}

static func _extreme(rolls: Array, lowest: bool) -> Dictionary:
	var found: Dictionary = {}
	for roll in rolls:
		if found.is_empty() or (int(roll.value) < int(found.value) if lowest else int(roll.value) > int(found.value)):
			found = roll
	return found

static func blows(effects: Array) -> int:
	## How many bolts these effects throw: one a hit, one more for every repeat and every
	## creature the blow splashes onto.
	var count: int = 0
	for effect in effects:
		if str(effect.get("kind", "")) == "damage":
			count += maxi(1, int(effect.get("repeat", 1))) * (1 + effect.get("splash", []).size())
		elif str(effect.get("kind", "")) in ["invert_previous", "arpeggio", "prize", "quilt"]:
			count += blows(effect.get("hits", []))
	return count

static func hit_pace(effects: Array) -> float:
	## How much of one blow's screen time each blow in this batch gets: all of it up to a
	## handful, then less and less, so the run of them always fits HIT_SPAN.
	var span: float = HIT_STEP * float(blows(effects))
	return 1.0 if span <= HIT_SPAN else HIT_SPAN / span

static func hits_span(effects: Array) -> float:
	## How long these effects take to play, once they have closed up.
	return minf(HIT_STEP * float(blows(effects)), HIT_SPAN)

static func flawless_parts(effects: Array) -> Array:
	## What a gem did, split for the screen: [its own, what its Flawless line added after].
	var own: Array = []
	var added: Array = []
	for effect in effects:
		if bool(effect.get("flawless", false)):
			added.append(effect)
		else:
			own.append(effect)
	return [own, added]

static func own_span(effects: Array) -> float:
	## How long a gem's own effects are given, with a tenth of a second at least for each.
	return maxf(0.1 * float(effects.size()), hits_span(effects))

static func follow_after(effects: Array, pace: float) -> float:
	## When a Flawless line's added effects start, from when the gem's own did: its own run,
	## then the sparkle's breath, at the count's pace. At Off they all go together.
	if pace <= 0.0:
		return 0.0
	return own_span(flawless_parts(effects)[0]) + FLAWLESS_BEAT * pace

static func effects_span(effects: Array, pace: float) -> float:
	## How long everything a gem did takes to play: its own, then a Flawless line's beat and its extra.
	var parts: Array = flawless_parts(effects)
	if parts[1].is_empty() or pace <= 0.0:
		return own_span(effects)
	return own_span(parts[0]) + FLAWLESS_BEAT * pace + own_span(parts[1])

static func _rung(effects: Array) -> int:
	## The Resonance a gem's blows rang as they landed (a Flawless Barrage's), counted apart so the
	## screen can tick it up hit by hit rather than all at once as the gem fires.
	var rung: int = 0
	for effect in effects:
		rung += int(effect.get("rang", 0))
	return rung

static func _best_read(hand: Array) -> Array:
	## The hand as a Flawless Certainty's forced gems read it: every die showing the highest.
	var high: int = 0
	for roll in hand:
		if str(roll.get("kind", "plain")) != "blank":
			high = maxi(high, int(roll.get("value", 0)))
	var out: Array = hand.duplicate(true)
	for roll in out:
		if str(roll.get("kind", "plain")) != "blank":
			roll.value = high
	return out

static func _seam_each(state: Dictionary, unit: Dictionary, each: Dictionary, rng: RandomNumberGenerator) -> Array:
	## A Flawless Seam: what every gem it replays adds, as an instance of its own: a share of the
	## Resonance as that gem fires, never swollen by weight.
	var kind: String = str(each.get("kind", "damage"))
	var worth: int = int(unit.get("resonance", 0)) / maxi(1, int(each.get("div", 1)))
	worth = maxi(worth, int(each.get("min", 0)))
	if each.has("flat"):
		worth = int(each.flat)
	if worth <= 0:
		return []
	var out: Array = []
	if kind == "resonance":
		unit.resonance = DeepRules.sat_add(int(unit.get("resonance", 0)), worth)
		out = [{"kind": "resonance", "amount": worth, "target": unit.id, "rang": worth}]
	else:
		out = _apply(state, unit, {"kind": kind, "amount": worth, "target": str(each.get("target", "self")), "repeat": 1, "for_fight": bool(each.get("for_fight", false))}, rng)
	for hit in out:
		hit.flawless = true
	return out

static func _flawless_note(state: Dictionary, unit: Dictionary, stone_id: String, what: String) -> void:
	## A Flawless line just did something away from its gem's own firing: the screen sparkles that
	## gem. Noted on the fight and carried out on the next event, whichever that is.
	if str(unit.get("side", "player")) != "player" or stone_id.is_empty():
		return
	if not state.has("flawless_notes"):
		state.flawless_notes = []
	state.flawless_notes.append({"unit": str(unit.get("id", "")), "stone_id": stone_id, "what": what})

static func _flawless_gems(unit: Dictionary, flag: String) -> Array:
	## The stones on this rail whose Flawless line has this standing rule, and are Flawless now.
	var out: Array = []
	var rail: Array = unit.get("rail", [])
	for at in range(rail.size()):
		var stone: Dictionary = stone_at(unit, at)
		if stone.is_empty() or not DeepStone.flawless_now(unit, stone):
			continue
		if bool(DeepStone.skill_of(stone).get("flawless", {}).get(flag, false)):
			out.append(stone)
	return out

static func _block_broken(state: Dictionary, unit: Dictionary) -> void:
	## A unit's Block has just gone to nothing under something hostile: a Flawless Hardening grows.
	if str(unit.get("side", "")) != "player":
		return
	for stone in _flawless_gems(unit, "on_break"):
		var key: String = str(stone.get("id", "")) + ":breaks"
		var counts: Dictionary = unit.get("run_counts", {})
		counts[key] = int(counts.get(key, 0)) + 1
		unit.run_counts = counts
		_flawless_note(state, unit, str(stone.get("id", "")), "block_broken")

static func _fire_mortars(state: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## A Flawless Mortar: as the new turn opens, what its owner's Retain will keep of their Block
	## lands on their target. Read after the creatures have had their turn, so it is only what is left.
	for unit in state.players:
		if not unit.has("mortar"):
			continue
		var stone_id: String = str(unit.get("mortar", ""))
		unit.erase("mortar")
		var worth: int = mini(int(unit.get("block", 0)), int(unit.get("statuses", {}).get("retain", 0)))
		if worth <= 0 or bool(unit.get("downed", false)) or int(unit.get("hp", 0)) <= 0:
			continue
		state.queue.push_front({"kind": "mortar"})
		var socket: int = -1
		for at in range(unit.rail.size()):
			if unit.rail[at] is Dictionary and str(unit.rail[at].get("id", "")) == stone_id:
				socket = at
		var hits: Array = _apply(state, unit, {"kind": "damage", "amount": worth, "target": "enemy", "repeat": 1}, rng)
		_check_outcome(state)
		return _event(state, "mortar", {"unit": unit.id, "socket": socket, "stone_id": stone_id, "amount": worth, "effects": hits,
			"duration": FLAWLESS_BEAT * count_pace(state) + BASE_DURATION.gem_fire + hits_span(hits)})
	return {}

static func _graft_pairs(hand: Array, real: Array) -> Array:
	## A Flawless Graft: the lower of the hand's two best pairs takes the higher's number.
	var counts: Dictionary = {}
	for roll in real:
		counts[int(roll.value)] = int(counts.get(int(roll.value), 0)) + 1
	var pairs: Array = counts.keys().filter(func(v: Variant) -> bool: return int(counts[v]) >= 2)
	if pairs.size() < 2:
		return []
	pairs.sort()
	var higher: int = int(pairs[-1])
	var lower: int = int(pairs[-2])
	var changed: Array = []
	for roll in hand:
		if roll in real and int(roll.value) == lower:
			roll.value = higher
			changed.append(str(roll.die_id))
	return changed

static func _restart_rail(state: Dictionary, unit: Dictionary, rng: RandomNumberGenerator) -> Array:
	## A Flawless Tailings: every die is thrown again and the rail starts over from its first gem,
	## its count of what stayed dark back at nothing. The Resonance built so far stays. A rail that
	## keeps coming back here is stopped like any other, by `RAIL_CAP`.
	var thrown: Array = []
	for index in range(unit.hand.size()):
		var roll: Dictionary = unit.hand[index]
		if bool(roll.get("phantom", false)) or bool(roll.get("locked", false)) or str(roll.get("kind", "plain")) == "blank":
			continue
		var die: Dictionary = _die_of(unit, str(roll.get("die_id", "")))
		if die.is_empty():
			continue
		var again: Dictionary = DeepDice.roll_one(die, rng, int(roll.get("rerolls", 0)))
		again.held = false
		again.rethrown = true
		unit.hand[index] = again
		thrown.append(str(die.id))
	_pay_dues(state, unit, thrown)
	unit.fizzled_sockets = []
	unit.fired_sockets = []
	unit.tailings_paid = {}
	unit.previous_fired = false
	unit.previous_amount = 0
	unit.previous_colors = []
	unit.previous_socket = -1
	unit.force_after = {}
	var again_rail: Array = []
	for at in range(unit.rail.size()):
		if unit.rail[at] is Dictionary:
			again_rail.append({"kind": "gem", "unit": unit.id, "socket": at})
	state.queue = again_rail + state.queue.filter(func(step: Dictionary) -> bool: return not (str(step.get("kind", "")) == "gem" and str(step.get("unit", "")) == str(unit.id)))
	return thrown

static func tick_gaps(count: int) -> float:
	## How long so many rounds of a tick take beyond the first: TICK_GAP each, one at a time.
	return TICK_GAP * float(maxi(0, count - 1))

static func ticks_span(effects: Array) -> float:
	## The rounds of Poison these effects tick early (a Draught, a Dregs), counted across all
	## of them, and the time they take beyond the first.
	var count: int = 0
	for effect in effects:
		count += effect.get("ticks", []).size()
	return tick_gaps(count)

static func tally_of(ev: Dictionary, scale: int = 100, strength: int = 0) -> Dictionary:
	## What a gem that fires is seen to add up, for the screen to count out before anything
	## leaves the socket: the dice it read and what each showed; how their sum became the
	## skill's own number; every multiplier laid on that number, each from where it comes (a
	## die of the gem's own color, the stone's weight, a Flawless clarity, an inclusion, a
	## Double Down, an Echo's share); whatever is added after; and what it all came to.
	## Only a gem with a figure to land (its first effect that swells with weight) has the
	## number half; one that rerolls a die or calls a phantom shows only the dice that woke
	## it. Nothing reads this back: it says what the rules already did, in an order a player
	## can follow. `strength` is the thrower's Strength as the gem fired, which every blow
	## carries on top.
	var colors: Array = ev.get("colors", [])
	var dice: Array = []
	var sum: int = 0
	for read in ev.get("read", []):
		var material: String = str(read.get("material", ""))
		dice.append({"id": str(read.get("id", "")), "value": int(read.get("value", 0)),
			"material": material if DeepDice.material_matches(material, colors) else ""})
		sum += int(read.get("value", 0))
	var out: Dictionary = {"dice": dice}
	var headline: Dictionary = {}
	for effect in ev.get("effects", []):
		if not effect is Dictionary or not str(effect.get("kind", "")) in TALLY_KINDS or not bool(effect.get("scaled", false)) or int(effect.get("raw", 0)) <= 0:
			continue
		## A figure the rules reshape as it lands (a share of something, what an earlier blow
		## did, the health its thrower is missing) is not one the count could honestly finish.
		if not (effect.has("share") or effect.has("from_result") or effect.has("of_status") or effect.has("of_target") \
				or bool(effect.get("missing_hp_bonus", false)) or bool(effect.get("split_party", false))):
			headline = effect
		break
	if headline.is_empty():
		return out
	var base: int = int(headline.raw)
	## A Barrage's hits each land their own number: the count shows them added up, once.
	var per_hit: Array = headline.get("per_hit", [])
	if not per_hit.is_empty():
		base = int(headline.get("per_hit_raw", base))
	## How the dice became the skill's number, said only as far as it is known: the dice
	## added up as they are (a Strike's, a Cleave's pair); the face of a set taken so many
	## times over, as its card says (a Crush is five times the matched value); or a number
	## of the skill's own the dice only woke (a Block of 3 on any pair, a Guard's pair
	## value), and then they carry no figure and the number is simply shown.
	var link: Dictionary = {}
	var face: int = int(ev.get("trigger", {}).get("value", 0))
	var times: int = _times_value(_headline_amount(ev, headline))
	if not dice.is_empty() and base == sum:
		link = {}
	elif face > 0 and times > 1 and face * times == base:
		link = {"op": "x", "by": times, "from": face}
	else:
		link = {"op": "=", "from": base}
	var mults: Array = []
	for die in dice:
		if not str(die.material).is_empty():
			mults.append({"what": "material", "x": DeepDice.STRENGTH_STEP, "die": str(die.id), "material": str(die.material)})
	var parts: Dictionary = ev.get("parts", {})
	for part in ["carat", "clarity", "inclusions", "amplify", "flawless"]:
		var x: float = float(parts.get(part, 1.0))
		if absf(x - 1.0) > 0.001:
			var entry: Dictionary = {"what": part, "x": x}
			if part == "carat":
				entry.weight = float(parts.get("weight", ev.get("carat", 1)))
			mults.append(entry)
	var magnitude: float = float(ev.get("magnitude", 1.0))
	var amount: int = int(headline.get("amount", 0))
	var expected: int = DeepRules.sat_floor(float(base) * magnitude * float(maxi(1, int(parts.get("flawless", 1)))))
	if not per_hit.is_empty():
		amount = 0
		for index in range(per_hit.size()):
			amount = DeepRules.sat_add(amount, DeepRules.hit_amount(headline, index))
		## Each hit is floored on its own, so the figure is what they land, nothing added.
		expected = amount
	if scale != 100:
		mults.append({"what": "echo", "x": float(scale) / 100.0})
		amount = DeepRules.sat_floor(float(amount) * float(scale) / 100.0)
		expected = DeepRules.sat_floor(float(expected) * float(scale) / 100.0)
	var adds: Array = []
	if amount != expected:
		## Something the stone adds once its weight is counted (an inclusion's damage a die).
		adds.append({"what": "bonus", "by": amount - expected})
	if str(headline.kind) == "damage" and amount > 0 and strength > 0:
		## Every blow carries it: a Barrage's figure is all its hits, so it carries it once a hit.
		var carried: int = strength * maxi(1, per_hit.size())
		adds.append({"what": "strength", "by": carried})
		amount += carried
	out.merge({"kind": str(headline.kind), "target": str(headline.get("target", "")), "base": base, "sum": sum, "link": link,
		"mults": mults, "adds": adds, "amount": amount, "repeat": 1 if not per_hit.is_empty() else maxi(1, int(headline.get("repeat", 1)))})
	return out

static func tally_die_gap(dice: int) -> float:
	## How far apart the dice of one count hop.
	return minf(TALLY_DIE, TALLY_DICE / float(maxi(1, dice)))

static func _headline_amount(ev: Dictionary, headline: Dictionary) -> Variant:
	## The amount a gem's headline effect is written with on its card: the first effect of
	## that kind in the skill (the Flawless line can only add to these, never reorder them).
	var skill: Dictionary = DeepContent.skill(str(ev.get("skill", "")))
	for def in skill.get("effects", []):
		if def is Dictionary and str(def.get("kind", "damage")) == str(headline.get("kind", "")):
			return def.get("amount", null)
	return null

static func _times_value(expr: Variant) -> int:
	## k, when an amount is written as the trigger's value times k (or k times it); else 0.
	if not expr is Dictionary or str(expr.get("op", "")) != "*" or expr.get("args", []).size() != 2:
		return 0
	var args: Array = expr.args
	for index in range(2):
		var other: Variant = args[1 - index]
		if args[index] is Dictionary and str(args[index].get("term", "")) == "value" and (other is int or other is float):
			return int(other)
	return 0

static func tally_weight(entry: Dictionary) -> float:
	## How many beats a step between the dice and the fuse is given: the carat step more.
	match str(entry.get("what", "")):
		"carat":
			return TALLY_CARAT
		"flawless":
			return TALLY_FLAWLESS
	return 1.0

static func tally_weights(tally: Dictionary) -> float:
	## Every step's beats added up: the skill's own, each multiplier, each addition.
	if not tally.has("amount"):
		return 0.0
	var total: float = 1.0 if str(tally.get("link", {}).get("op", "")) == "x" else 0.0
	for entry in tally.get("mults", []):
		total += tally_weight(entry)
	return total + float(tally.get("adds", []).size())

static func tally_step_gap(weights: float) -> float:
	## One beat of the steps: TALLY_STEP, closing up once there are enough to pass TALLY_STEPS.
	return minf(TALLY_STEP, TALLY_STEPS / maxf(1.0, weights))

static func tally_span(tally: Dictionary) -> float:
	## How long the count takes on screen, from the gem lighting to the fused number leaving,
	## at the pace the host chose: all of it at Full, half at Quick, and at Off only the fused
	## figure, shown for a moment before it flies.
	if tally.is_empty():
		return 0.0
	var pace: float = clampf(float(tally.get("pace", 1.0)), 0.0, 1.0)
	if pace <= 0.0:
		return TALLY_GLANCE if tally.has("amount") else 0.0
	var dice: int = tally.get("dice", []).size()
	var span: float = 0.0
	if dice > 0:
		span += tally_die_gap(dice) * float(dice - 1) + TALLY_FLIGHT
	if tally.has("amount"):
		var weights: float = tally_weights(tally)
		span += tally_step_gap(weights) * weights + TALLY_FUSE
	return span * pace

static func count_pace(state: Dictionary) -> float:
	## How fully the counts are played: 1 is all of it, 0.5 twice as fast, 0 only the figure.
	## The host's choice, written on the fight, so every screen and the host's clock agree.
	return clampf(float(state.get("count_pace", 1.0)), 0.0, 1.0)

static func creature_tally(state: Dictionary, foe: Dictionary, move: Dictionary, shown: Array) -> Dictionary:
	## What a creature's blow is seen to add up to before it lands, counted the way a gem's is:
	## the dice it rolled for it, the mine's weight on it (and an Empowered creature's), then
	## what every blow of its carries on top: the depth's bonus, a Howl's rallying, Strength,
	## the turn's enrage, and a Curse taking its share back off. Only a blow whose pieces were
	## written down when it was rolled (see `DeepCreatures.resolved_move`) is counted.
	var effect: Dictionary = {}
	for candidate in shown:
		if candidate is Dictionary and str(candidate.get("kind", "")) == "damage" and candidate.has("scaled"):
			effect = candidate
			break
	if effect.is_empty():
		return {}
	var dice: Array = []
	var sum: int = 0
	for id in move.get("dice", []):
		for roll in foe.get("hand", []):
			if str(roll.get("die_id", "")) == str(id):
				dice.append({"id": str(id), "value": int(roll.get("value", 0)), "material": ""})
				sum += int(roll.get("value", 0))
				break
	var base: int = int(effect.get("raw", effect.get("scaled", 0)))
	var scaled: int = int(effect.scaled)
	var link: Dictionary = {}
	if dice.is_empty() or base != sum:
		link = {"op": "=", "from": base}
	var mults: Array = []
	var depth_pct: int = int(effect.get("depth_pct", 100))
	if effect.has("depth_pct") and depth_pct != 100:
		mults.append({"what": "depth", "x": float(depth_pct) / 100.0})
	if int(effect.get("empowered", 0)) > 0:
		mults.append({"what": "empowered", "x": float(100 + int(effect.empowered)) / 100.0})
	var adds: Array = []
	var running: int = scaled
	for entry in effect.get("adds", []):
		if int(entry[1]) != 0:
			adds.append({"what": str(entry[0]), "by": int(entry[1])})
			running += int(entry[1])
	if int(state.get("turn", 0)) >= enrage_turn(state):
		var enraged: int = enrage_step(state) * (int(state.turn) - enrage_turn(state) + 1)
		adds.append({"what": "enrage", "by": enraged})
		running += enraged
	if int(effect.amount) != running:
		adds.append({"what": "curse", "by": int(effect.amount) - running})
	return {"dice": dice, "kind": "damage", "target": str(effect.get("target", "")), "base": base, "sum": sum, "link": link,
		"mults": mults, "adds": adds, "amount": int(effect.amount), "repeat": maxi(1, int(effect.get("repeat", 1))), "pace": count_pace(state)}

static func _credit_buff(unit: Dictionary, rank: String, socket: int) -> void:
	## Which skill raised this rank on the rail this fight. The rail carries the numbers; this
	## carries the reason, so the close look can say where a gem's extra weight came from
	## rather than leaving the player to guess which of five gems did it.
	var skill: String = "BIRTHSTONE" if socket < 0 else str(unit.rail[socket].get("skill", "")) if unit.rail[socket] is Dictionary else ""
	if skill.is_empty():
		return
	var sources: Dictionary = unit.get("buff_sources", {})
	var named: Array = sources.get(rank, [])
	if not named.has(skill):
		named.append(skill)
	sources[rank] = named
	unit.buff_sources = sources

static func _void_copy(unit: Dictionary, source: Dictionary) -> Dictionary:
	## An Echo's copy of a gem: the same skill at the same four C's, with Void worked into
	## it so it rides a socket rather than taking one. It is made inside a fight and never
	## leaves it — nothing a fight settles carries the rail home — so it is no stone anybody
	## owns, and its id is its own so the buffs and once-a-fights of the gem it copies are
	## not also its.
	var copy: Dictionary = source.duplicate(true)
	unit.void_copies = int(unit.get("void_copies", 0)) + 1
	copy.id = "%s-void%d" % [str(source.get("id", "gem")), int(unit.void_copies)]
	var inclusions: Array = copy.get("inclusions", []).duplicate()
	if not inclusions.has("VOID"):
		inclusions.append("VOID")
	copy.inclusions = inclusions
	copy.appraised = true
	copy.inclusions_revealed = true
	copy.temporary = true
	## How long it lasts is the Echo's that made it, not whatever it was copied from.
	copy.erase("echo_turn")
	return copy

static func _join_rail(state: Dictionary, unit: Dictionary, at: int, stone: Dictionary) -> void:
	## A gem joins a rail already laid flat, in the middle of a fight. Every number that
	## names a place on that rail — what is still queued, what has fired, what stayed dark,
	## what is buried or clouded — is counted on past the new one, so nothing afterwards
	## lights or wakes the wrong gem.
	DeepStone.ride_rail(unit, at, stone)
	for entry in state.get("queue", []):
		if str(entry.get("unit", "")) == str(unit.id) and int(entry.get("socket", -1)) >= at:
			entry.socket = int(entry.socket) + 1
	for field in ["fired_sockets", "fizzled_sockets", "buried", "clouded"]:
		var places: Array = unit.get(field, [])
		for index in range(places.size()):
			if int(places[index]) >= at:
				places[index] = int(places[index]) + 1
	_shift_holds(unit, at, 1, false)
	if int(unit.get("previous_socket", -1)) >= at:
		unit.previous_socket = int(unit.previous_socket) + 1
	var certainty: Dictionary = unit.get("force_after", {})
	if not certainty.is_empty() and int(certainty.get("from", -1)) >= at:
		certainty.from = int(certainty.from) + 1
	if int(unit.get("firing_stone", {}).get("socket", -1)) >= at:
		unit.firing_stone.socket = int(unit.firing_stone.socket) + 1
	## The rail it walked in with moves along too, with nothing in the new place: a broken
	## gem grows back as its own stone, and the newcomer, which is the fight's, does not.
	var was: Array = unit.get("initial_rail", [])
	if at <= was.size():
		was.insert(at, null)
	for entry in unit.get("broken_gems", []):
		if int(entry.get("at", -1)) >= at:
			entry.at = int(entry.at) + 1
	for foe in state.get("enemies", []):
		for held in foe.get("held_gems", []):
			if str(held.get("unit", "")) == str(unit.id) and int(held.get("socket", -1)) >= at:
				held.socket = int(held.socket) + 1
		var hardest: Dictionary = foe.get("hardest_gem", {})
		if str(hardest.get("unit", "")) == str(unit.id) and int(hardest.get("socket", -1)) >= at:
			hardest.socket = int(hardest.socket) + 1

static func _self_effect(state: Dictionary, unit: Dictionary, effect: Dictionary, socket: int, previous_socket: int, dry: bool, rng: RandomNumberGenerator) -> Dictionary:
	var kind: String = str(effect.kind)
	var amount: int = int(effect.amount)
	var out: Dictionary = {"kind": kind, "amount": amount, "target": unit.id}
	match kind:
		"gem_rank":
			var scope: String = str(effect.get("scope", "adjacent"))
			var rank: String = str(effect.get("rank", "carat"))
			if not unit.has("gem_buffs"):
				unit.gem_buffs = {}
			var changed: Array = []
			for at in range(unit.rail.size()):
				if not unit.rail[at] is Dictionary or (scope == "adjacent" and absi(at - socket) != 1) or (scope == "others" and at == socket) or (scope == "self" and at != socket):
					continue
				var id: String = str(unit.rail[at].id)
				if not unit.gem_buffs.has(id):
					unit.gem_buffs[id] = {}
				var worth: int = amount
				var into: String = rank
				## A Flawless Polish or Facet: a neighbour with no higher to go gains a carat instead.
				if bool(effect.get("overflow_carat", false)) and _rank_full(unit, unit.rail[at], rank):
					into = "carat"
					_flawless_note(state, unit, str(unit.get("firing_stone", {}).get("stone_id", "")), "overflow_carat")
				## A Flawless Fire Opal: a gem in a socket that shows it gains double.
				if bool(effect.get("lit_double", false)) and DeepStone.shown_by(DeepStone.colors(stone_at(unit, at), str(unit.sockets[at])), str(unit.sockets[at])):
					worth = DeepRules.sat_mul(worth, 2)
				unit.gem_buffs[id][into] = DeepRules.sat_add(int(unit.gem_buffs[id].get(into, 0)), worth)
				changed.append(at)
			out.sockets = changed
			out.rank = rank
			_credit_buff(unit, rank, socket)
		"ratchet":
			## Zenith (step 1): every die in the high half of its size has the face it shows raised a
			## point. Nadir (step -1): every die in the low half has it lowered one, never below 1.
			## For the fight (the fight gives the die back, `_remember_die`), or for the run.
			var step: int = 1 if int(effect.get("step", 1)) >= 0 else -1
			var permanent: bool = bool(effect.get("permanent", false))
			var turned: Array = []
			for roll in unit.hand:
				if bool(roll.get("phantom", false)) or roll.has("numb") or str(roll.get("kind", "plain")) in ["wild", "blank"]:
					continue
				var size: int = DeepDice.size_of(str(roll.shape)) if roll.has("shape") else maxi(1, int(roll.get("top", roll.value)))
				var low: bool = int(roll.value) * 2 <= size
				if (step > 0 and low) or (step < 0 and (not low or int(roll.value) <= 1)):
					continue
				for die in unit.dice:
					if str(die.id) != str(roll.die_id):
						continue
					var at: int = int(roll.get("face", -1))
					if at < 0 or at >= die.faces.size():
						break
					if not permanent:
						_remember_die(unit, die)
					_ratchet_face(die, at, step)
					## For the run: a copy the fight is keeping to give back takes the change too.
					if permanent:
						var kept: Dictionary = unit.get("fight_dice", {}).get(str(die.id), {})
						if not kept.is_empty():
							_ratchet_face(kept.was, at, step)
					DeepDice.refaced(roll, die, step)
					turned.append(str(die.id))
					break
			out.dice = turned
			out.step = step
			out.permanent = permanent
			if turned.is_empty():
				out.nothing = true
		"both_parities":
			## Equinox: for the rest of the turn every die is odd and even to every gem after it
			## (DeepHand.both_parities), twice over for a Flawless one.
			unit.parity_both = maxi(int(unit.get("parity_both", 0)), maxi(1, amount))
			out.times = int(unit.parity_both)
		"upgrade_faces":
			## Only the first die it matches, in the order they sit in the hand, that still meets
			## the gem's line: a proc after the first finds the face it raised past the line and
			## raises the next one instead, or nothing when none is left (see `_under_line`).
			var changed: Array = []
			var raised: Array = effect.get("raised", [])
			for roll in unit.hand:
				if not changed.is_empty():
					break
				if bool(roll.get("phantom", false)) or not effect.get("dice", []).has(str(roll.die_id)):
					continue
				if not _under_line(roll, effect.get("line", {}), raised):
					continue
				for die in unit.dice:
					if str(die.id) != str(roll.die_id):
						continue
					for face_index in range(die.faces.size()):
						if bool(effect.get("all_faces", false)) or face_index == int(roll.get("face", -1)):
							die.faces[face_index].value = int(die.faces[face_index].value) + amount
					## The top follows the faces (`DeepDice.top`), a Phial's floor and all.
					DeepDice.refaced(roll, die, amount)
					changed.append(str(die.id))
			raised.append_array(changed)
			effect.raised = raised
			out.dice = changed
		"stake":
			var cost: int = int(effect.get("cost", 0))
			if DeepRules.pyrite(unit) >= cost:
				## A Flawless Stake puts the whole bank on it, as much as its weight lets it, a percent a Pyrite.
				if int(effect.get("all_in", 0)) > 0:
					cost = mini(DeepRules.pyrite(unit), maxi(cost, int(effect.get("stake_cap", effect.all_in))))
					amount = DeepRules.sat_mul(amount, cost)
					out.amount = amount
				unit.pyrite_delta = int(unit.get("pyrite_delta", 0)) - cost
				unit.amplify = float(unit.amplify) * (1.0 + float(amount) / 100.0)
				out.spent = cost
				out.pyrite_after = DeepRules.pyrite(unit)
		"appraise":
			## How many stones it reads is exact; what they are thrown for swells with weight.
			var appraised: Array = []
			var worth: int = 0
			for stone in unit.get("haul", []):
				if appraised.size() >= int(effect.get("stones", 1)):
					break
				## A Geode stays sealed until the workshop cracks it.
				if bool(stone.get("appraised", false)) or DeepStone.is_geode(stone):
					continue
				stone.appraised = true
				stone.inclusions_revealed = true
				appraised.append(str(stone.id))
				worth += DeepStone.value(stone)
			out.appraised = appraised
			out.value = worth
			out.hits = _apply(state, unit, {"kind": "damage", "target": "enemy", "amount": worth * amount / 100}, rng) if worth > 0 else []

		"replay_color":
			## A Seam: every gem of one color that has already fired this turn plays again,
			## in rail order. Only gems earlier on the rail than the Seam, and never another
			## opal (see `repeatable()`): a replayed Seam then plays exactly what it played the
			## first time, and nothing a replay reaches can reach back.
			var want: String = str(effect.get("color", ""))
			var encore: Array = []
			var touched: Array = []
			var played: Array = unit.get("fired_sockets", []).duplicate()
			played.sort()
			for other in played:
				var at: int = int(other)
				if at >= socket or not repeatable(unit, at, opal_at(unit, socket)):
					continue
				## A Rainbow Seam asks for no color at all: everything that fired plays again.
				if want != "ANY" and not DeepStone.colors(stone_at(unit, at), str(unit.sockets[at])).has(want):
					continue
				touched.append(at)
				for _time in range(maxi(1, amount)):
					## A Flawless Seam's second instance rides on the replay (`_seam_each`).
					encore.append({"kind": "gem", "unit": unit.id, "socket": at, "retrigger": true, "each": effect.get("each", {})})
			out.color = want
			out.sockets = touched
			if dry or encore.is_empty():
				out.nothing = true
			else:
				state.queue = encore + state.queue
		"replay_fizzled":
			## A Matrix: gems that stayed dark this turn fire anyway, whatever the hand
			## shows. The amount is how many of them it can wake, earliest first — two, or
			## all of them when it is Flawless. Only gems earlier on the rail than the Matrix,
			## and never another opal (see `repeatable()`). A Birthstone tier is no opal and
			## wakes opals too.
			var woken: Array = []
			var dark_sockets: Array = []
			var dark: Array = unit.get("fizzled_sockets", []).duplicate()
			dark.sort()
			## The Birthstone (socket -1) comes after the whole rail, so it reaches every socket; a
			## Small Hours wakes each of them `repeat` times over.
			for other in dark:
				var at: int = int(other)
				if dark_sockets.size() >= maxi(1, amount):
					break
				if (socket >= 0 and at >= socket) or not repeatable(unit, at, opal_at(unit, socket)):
					continue
				dark_sockets.append(at)
				for _again in range(maxi(1, int(effect.get("repeat", 1)))):
					woken.append({"kind": "gem", "unit": unit.id, "socket": at, "retrigger": true, "force": true})
			out.sockets = dark_sockets
			if dry or woken.is_empty():
				out.nothing = true
			else:
				state.queue = woken + state.queue
		"rank_buff":
			## A Fire Opal: the whole rail grows, and stays grown until the fight is over.
			var rank: String = str(effect.get("rank", "carat"))
			var buff: Dictionary = unit.get("rank_buff", {"carat": 0, "cut": 0}).duplicate()
			if not dry:
				buff[rank] = DeepRules.sat_add(int(buff.get(rank, 0)), amount)
				unit.rank_buff = buff
				_credit_buff(unit, rank, socket)
			out.rank = rank
			out.total = int(buff.get(rank, 0))
		"repeat_next":
			## A Prelude: the next thing to resolve goes again, the Birthstone included.
			if not dry:
				unit.repeat_next = int(unit.get("repeat_next", 0)) + maxi(0, amount)
			out.total = int(unit.get("repeat_next", 0))
		"void_copy":
			## An Echo: a Void copy of the last gem that fired joins the rail riding this
			## socket, and fires right after it for the rest of the fight. Never an opal nor a
			## Transcendent (a Doublet wearing a gem is that gem): copies fire as rail gems every turn, and
			## two Echoes would fill a rail with each other. The copy is the fight's own:
			## nothing carries it out, so it is gone the moment the fight is.
			var source_socket: int = previous_socket
			var copyable: bool = socket >= 0 and source_socket >= 0 and source_socket < unit.rail.size() \
				and unit.rail[source_socket] is Dictionary and repeatable(unit, source_socket) \
				and not is_echo(stone_at(unit, source_socket))
			if dry or not copyable:
				out.nothing = true
			else:
				var source: Dictionary = unit.rail[source_socket]
				out.stone_id = str(source.get("id", ""))
				var made: Array = []
				for _copy in range(maxi(1, amount)):
					if unit.rail.size() >= MAX_RAIL:
						break
					made.append(socket + 1 + made.size())
					var copy: Dictionary = _void_copy(unit, source)
					## It lasts the turn; a Flawless Echo's lasts the fight.
					if not bool(effect.get("for_fight", false)):
						copy.echo_turn = true
					_join_rail(state, unit, int(made[-1]), copy)
				out.sockets = made
				if made.is_empty():
					out.nothing = true
				else:
					## They stand after the gem that made them and the rail has not reached
					## them yet, so they play this turn as well as every turn after it.
					var fresh: Array = []
					for at in made:
						fresh.append({"kind": "gem", "unit": unit.id, "socket": int(at)})
					state.queue = fresh + state.queue
		"fire_neighbours":
			## A Gemini: for every pair in the hand one gem beside it fires, the one before it and
			## then the one after in turn (ten alike are five pairs: before, after, before, after,
			## before). With only one beside it to fire, that one takes every go. Never an opal,
			## which answers only to its Resonance: not even a Doublet wearing a gem, which beside a
			## Gemini would wear it and wake it back for ever. Nor a Transcendent, which counts as
			## an opal here (owner, November 17, 2026): two Geminis no longer wake each other.
			var twins: Array = []
			var woken: Array = []
			for at in [socket - 1, socket + 1]:
				if at == socket or not repeatable(unit, at) or DeepStone.out_of_reach(unit.rail[at]):
					continue
				twins.append(at)
			var goes: int = maxi(0, amount)
			if not twins.is_empty():
				for time in range(goes):
					woken.append({"kind": "gem", "unit": unit.id, "socket": int(twins[time % twins.size()]), "retrigger": true, "force": true})
			## A Flawless Gemini: two neighbours of one color go once more, each.
			if bool(effect.get("twin_bonus", false)) and twins.size() == 2:
				for color in DeepStone.colors(stone_at(unit, int(twins[0])), str(unit.sockets[int(twins[0])])):
					if DeepStone.colors(stone_at(unit, int(twins[1])), str(unit.sockets[int(twins[1])])).has(color):
						for at in twins:
							woken.append({"kind": "gem", "unit": unit.id, "socket": int(at), "retrigger": true, "force": true})
						out.twinned = true
						break
			out.sockets = twins
			if dry or woken.is_empty():
				out.nothing = true
			else:
				state.queue = woken + state.queue
		"force_after":
			## A Certainty: every gem after it this turn fires whatever the dice show, and that
			## many times over. Set on a forecast too: the forecast plays on a copy of the fight,
			## and the gems after it should read as firing there as they will in earnest.
			var standing: Dictionary = unit.get("force_after", {})
			var from: int = socket if standing.is_empty() else mini(socket, int(standing.get("from", socket)))
			unit.force_after = {"from": from, "times": maxi(maxi(1, amount), int(standing.get("times", 0))), "best_read": bool(effect.get("best_read", false)) or bool(standing.get("best_read", false))}
			out.total = int(unit.force_after.times)
		"absorbed":
			## A Black Opal: every skill it has taken in this run fires from its socket, each as
			## a stone wearing that skill at the Black Opal's own four C's, in the order it took
			## them. Each one reads the hand the way the gem it came from would have.
			var taken: Array = unit.rail[socket].get("absorbed", []) if socket >= 0 and socket < unit.rail.size() and unit.rail[socket] is Dictionary else []
			out.skills = taken.duplicate()
			if dry or taken.is_empty():
				out.nothing = true
			else:
				var fired: Array = []
				for key in taken:
					fired.append({"kind": "gem", "unit": unit.id, "socket": socket, "retrigger": true, "as_skill": str(key)})
				state.queue = fired + state.queue
		"phantom_roll":
			## A Tumble or a Contra Luz: a fresh phantom die of its own size, thrown into the hand.
			## A Refract (`of: largest`) throws a copy of the owner's largest die, its faces and
			## all: the most faces, and between two as large the one showing more.
			var source: Dictionary = _largest_die(unit, bool(effect.get("count_phantoms", false))) if str(effect.get("of", "")) == "largest" else {}
			if dry or (str(effect.get("of", "")) == "largest" and source.is_empty()):
				out.nothing = true
			else:
				var thrown_ids: Array = []
				var values: Array = []
				for _each in range(maxi(1, amount)):
					var made: Dictionary
					if source.is_empty():
						made = DeepDice.make(str(effect.get("shape", "D6")), "%s_roll%d_%d" % [str(unit.id), int(state.get("turn", 0)), unit.hand.size()])
					else:
						made = source.duplicate(true)
						made.id = "%s_ph%d_%d" % [str(source.id), int(state.get("turn", 0)), unit.hand.size()]
						made.erase("bonus")
						## A Flawless Refract: a size bigger, and remembered, so the next one starts from it.
						if int(effect.get("grow", 0)) > 0:
							DeepOddities.resize(made, int(effect.grow))
						if bool(effect.get("count_phantoms", false)):
							if not unit.has("refracted"):
								unit.refracted = []
							unit.refracted.append(made.duplicate(true))
							source = made.duplicate(true)
					var ghost: Dictionary = DeepDice.roll_one(made, rng)
					ghost.phantom = true
					ghost.source_id = str(source.get("id", ""))
					ghost.erase("bonus")
					unit.hand.append(ghost)
					thrown_ids.append(str(ghost.die_id))
					values.append(int(ghost.value))
				out.dice = thrown_ids
				out.value = int(values[0])
				out.values = values
		"bonus_die":
			## A Hot Streak: a die of its own joins the next throw, for that turn only.
			var owed: Array = unit.get("bonus_dice_next", [])
			for _each in range(maxi(1, amount)):
				owed.append({"shape": str(effect.get("shape", "D6")), "pattern": str(effect.get("pattern", ""))})
			unit.bonus_dice_next = owed
			out.count = unit.get("bonus_dice_next", []).size()
		"double_resonance_next":
			## On Fire: next turn the Birthstone reads twice the whole total.
			unit.double_resonance_next = true
		"lose_pyrite":
			## A Bust: the bank pays, as much of it as there is.
			var lost: int = mini(maxi(0, amount), DeepRules.pyrite(unit))
			if lost > 0:
				unit.pyrite_delta = int(unit.get("pyrite_delta", 0)) - lost
			out.lost = lost
		"reflect_blows":
			## A Mirror: the next blows a creature lands on its owner, until their next turn,
			## are split, `pct` percent sent back at whoever threw them. Every firing adds blows.
			unit.statuses.reflect = mini(99, int(unit.statuses.get("reflect", 0)) + maxi(1, amount))
			unit.statuses.reflect_pct = clampi(maxi(int(unit.statuses.get("reflect_pct", 0)), int(effect.get("pct", 50))), 0, 100)
			out.blows = int(unit.statuses.get("reflect", 0))
			out.pct = int(unit.statuses.get("reflect_pct", effect.get("pct", 50)))
		"rethrow":
			## A Rattle: the lowest real die it has not yet thrown this firing goes again. It is
			## a throw, so it pays what a throw pays, but never a reroll: Fury and Anchor are blind to it.
			var thrown: Array = effect.get("thrown", [])
			var lowest: int = -1
			for index in range(unit.hand.size()):
				var roll: Dictionary = unit.hand[index]
				if bool(roll.get("phantom", false)) or str(roll.get("kind", "plain")) in ["wild", "blank"] or bool(roll.get("locked", false)) or thrown.has(str(roll.get("die_id", ""))):
					continue
				if lowest < 0 or int(roll.value) < int(unit.hand[lowest].value):
					lowest = index
			var die: Dictionary = _die_of(unit, str(unit.hand[lowest].get("die_id", ""))) if lowest >= 0 else {}
			if dry or die.is_empty():
				out.nothing = true
			else:
				var was: Dictionary = unit.hand[lowest]
				var best: Dictionary = {}
				var dues: Array = []
				for _throw in range(maxi(1, int(effect.get("best_of", 1)))):
					var again: Dictionary = DeepDice.roll_one(die, rng, int(was.get("rerolls", 0)))
					again.held = bool(was.get("held", false))
					again.rethrown = true
					unit.hand[lowest] = again
					dues.append(_pay_dues(state, unit, [str(die.id)]))
					if lowest >= unit.hand.size() or str(unit.hand[lowest].get("die_id", "")) != str(die.id):
						## The throw broke it (Glass): there is nothing left to keep.
						best = {}
						break
					if best.is_empty() or int(again.value) > int(best.value):
						best = again
				if not best.is_empty():
					unit.hand[lowest] = best
				thrown.append(str(die.id))
				effect.thrown = thrown
				out.dice = [str(die.id)]
				out.was = int(was.get("value", 0))
				out.value = int(best.get("value", 0))
				out.dues = dues
		"gild":
			## A Gilding: the face the highest die shows turns Golden for the rest of the run,
			## whatever was etched on it. A face already Golden is passed over for the next die.
			var gilded: Array = effect.get("gilded", [])
			var sides: Array = [false, true] if bool(effect.get("both_ends", false)) else [false]
			var changed: Array = []
			for lowest in sides:
				var pick: Dictionary = {}
				for roll in unit.hand:
					if bool(roll.get("phantom", false)) or str(roll.get("kind", "plain")) == "blank" or gilded.has(str(roll.get("die_id", ""))):
						continue
					var owner: Dictionary = _die_of(unit, str(roll.get("die_id", "")))
					var at: int = int(roll.get("face", -1))
					if owner.is_empty() or at < 0 or at >= owner.get("faces", []).size() or str(owner.faces[at].get("kind", "plain")) == "golden":
						continue
					if pick.is_empty() or (int(roll.value) < int(pick.value) if lowest else int(roll.value) > int(pick.value)):
						pick = roll
				if pick.is_empty() or dry:
					continue
				var owner: Dictionary = _die_of(unit, str(pick.die_id))
				DeepDice.etch(owner, int(pick.face), "golden")
				gilded.append(str(pick.die_id))
				changed.append({"die": str(pick.die_id), "face": int(pick.face), "value": int(pick.value)})
			effect.gilded = gilded
			out.faces = changed
			if changed.is_empty():
				out.nothing = true
		"soak":
			## A Hydrophane: the smallest die drinks a drop, and at three it is a size bigger for
			## the rest of the run (smaller, on a Flawless stone, down to a d2). The drops are
			## kept on the die, so they carry from fight to fight.
			var smallest: Dictionary = {}
			for die in unit.dice:
				if smallest.is_empty() or DeepDice.top(die) < DeepDice.top(smallest):
					smallest = die
			if dry or smallest.is_empty():
				out.nothing = true
			else:
				var steps: int = -1 if bool(effect.get("shrink", false)) else 1
				var drops: int = int(smallest.get("drops", 0)) + 1
				out.die = str(smallest.id)
				if drops >= DROPS_PER_SIZE:
					var refusal: String = DeepOddities.resize(smallest, steps)
					if refusal.is_empty():
						drops = 0
						out.resized = str(smallest.get("shape", ""))
						_retop(unit)
					else:
						drops = DROPS_PER_SIZE
				smallest.drops = drops
				out.drops = drops
		"each_after":
			## A Chainmail or a Contagion: for the rest of the turn every gem after it gives this.
			if not unit.has("after_fire"):
				unit.after_fire = []
			var given: Dictionary = {"kind": str(effect.get("gift", "block")), "amount": amount, "target": str(effect.get("target", "self"))}
			## A Flawless Contagion lasts the fight: one standing gift a stone, at its best firing.
			if bool(effect.get("for_fight", false)):
				if not unit.has("after_fire_fight"):
					unit.after_fire_fight = {}
				var from_stone: String = str(unit.get("firing_stone", {}).get("stone_id", ""))
				if int(unit.after_fire_fight.get(from_stone, {}).get("amount", 0)) < amount:
					unit.after_fire_fight[from_stone] = given
			else:
				unit.after_fire.append(given)
			out.gift = str(effect.get("gift", "block"))
		"on_block":
			## A Rebound: for the rest of the turn, every time its owner gains block, a hit.
			if not unit.has("on_block"):
				unit.on_block = []
			unit.on_block.append({"amount": amount, "target": str(effect.get("target", "enemy")), "gain_pct": int(effect.get("gain_pct", 0))})
		"fire_birthstone":
			## A Birthright: the Birthstone fires now as well, at a share of the Resonance so far.
			## It goes as a replay, so an Encore tier on it stays dark and the rail is not sent round.
			if dry or unit.get("birthstone", {}).is_empty():
				out.nothing = true
			else:
				state.queue.push_front({"kind": "birthstone", "unit": unit.id, "replay": true, "share": amount})
		"spectrum":
			## A Spectrum: one gift for every color that has fired this turn (every gem, Flawless).
			var tally: Dictionary = {}
			for colors in unit.get("fired_colors", []):
				for color in colors:
					if not SPECTRUM_GIFTS.has(str(color)):
						continue
					tally[str(color)] = int(tally.get(str(color), 0)) + 1 if bool(effect.get("every_gem", false)) else 1
			var given: Array = []
			for color in SPECTRUM_GIFTS:
				if not tally.has(color):
					continue
				var gift: Array = SPECTRUM_GIFTS[color]
				var worth: int = DeepRules.sat_scale(int(gift[1]), int(tally[color]), amount, 100)
				if worth <= 0:
					continue
				if str(gift[0]) == "resonance":
					unit.resonance = DeepRules.sat_add(int(unit.resonance), worth)
					given.append({"kind": "resonance", "amount": worth, "target": str(unit.id), "color": color})
				else:
					for hit in _apply(state, unit, {"kind": str(gift[0]), "amount": worth, "target": str(gift[2]), "repeat": 1}, rng):
						hit.color = color
						given.append(hit)
				if done(state):
					break
			out.colors = tally
			out.hits = given
			if given.is_empty():
				out.nothing = true
		"invert_previous":
			## An Invert: a share of what the gem before it did on its last go, each part turned around.
			var did: Dictionary = _left_results(unit, socket)
			var given: Array = []
			for turn in INVERTED:
				var read: int = 0
				for key in turn[1]:
					read = DeepRules.sat_add(read, int(did.get(key, 0)))
				var worth: int = DeepRules.sat_muldiv(read, maxi(0, amount), 100)
				if worth <= 0:
					continue
				given.append_array(_apply(state, unit, {"kind": str(turn[0]), "amount": worth, "target": str(turn[2]), "repeat": 1}, rng))
				if done(state):
					break
			out.read = did
			out.hits = given
			if given.is_empty():
				out.nothing = true
		"stone_chance":
			## A Placer: every creature fallen this turn may leave a raw stone. Past a sure
			## stone, what is left is the chance of a second.
			var kills: int = int(state.get("turn_kills", 0))
			var found: int = 0
			if not dry:
				for _kill in range(kills):
					found += maxi(0, amount) / 100
					if DeepRng.chance(rng, float(maxi(0, amount) % 100)):
						found += 1
				var field: String = "placer_elite_drops" if bool(effect.get("elite", false)) else "placer_drops"
				unit[field] = int(unit.get(field, 0)) + found
			out.kills = kills
			out.stones = found
		"double_resonance":
			## A Flawless Pinfire: every gem after it this turn rings twice as loud.
			unit.resonance_mult = maxi(2, int(unit.get("resonance_mult", 1)))
		"keep_phantoms":
			## A Contra Luz: this turn's phantoms stay in the hand into the next.
			unit.keep_phantoms = true
		"amplify_next":
			unit.amplify = float(unit.amplify) * (1.0 + float(amount) / 100.0)
		"cut_step_next":
			unit.cut_step_bonus = int(unit.cut_step_bonus) + amount
		"grant_reroll":
			unit.granted_rerolls = int(unit.get("granted_rerolls", 0)) + amount
		"quality_bonus":
			unit.quality_bonus = int(unit.get("quality_bonus", 0)) + amount
		"sparkle":
			unit.sparkle = clampi(int(unit.get("sparkle", 0)) + maxi(0, amount), 0, DeepRules.SPARKLE_MAX_STACKS)
			out.total = int(unit.sparkle)
		"resonance":
			unit.resonance = DeepRules.sat_add(int(unit.resonance), amount)
			## What a Flawless Prism's Charged reads (`from_result`).
			var told: Dictionary = effect.get("reactions", {})
			told.result_resonance = DeepRules.sat_add(int(told.get("result_resonance", 0)), amount)
		"coin_flip":
			## One toss, however heavy the stone: a second could only lose what the first
			## won. Weight raises the stake instead, doubling again for every proc.
			var won: bool = true if dry else DeepRng.chance(rng, float(amount))
			out.won = won
			out.procs = maxi(1, int(effect.get("procs", 1)))
			var mult: float = pow(float(effect.get("win_mult", 2)), float(out.procs)) if won else float(effect.get("lose_mult", 0))
			## A Flawless Double Down lets it ride: a second toss for twice that, or the next gem as it was.
			if won and bool(effect.get("let_ride", false)):
				var again: bool = true if dry else DeepRng.chance(rng, float(amount))
				out.won_again = again
				mult = mult * float(effect.get("win_mult", 2)) if again else 1.0
			if mult <= 0.0:
				unit.nullify_next = true
			else:
				unit.amplify = float(unit.amplify) * mult
		"strength_guard":
			unit.strength_guard = true
		"poison_safe":
			unit.poison_safe = true
		"envenom_thorns":
			unit.envenom_thorns = str(unit.get("firing_stone", {}).get("stone_id", ""))
		"gild_block":
			unit.gilded_pay = DeepRules.sat_add(int(unit.get("gilded_pay", 0)), amount)
			unit.gilded_stone = str(unit.get("firing_stone", {}).get("stone_id", ""))
		"carry_rerolls":
			unit.carry_rerolls_next = true
			unit.carry_stone = str(unit.get("firing_stone", {}).get("stone_id", ""))
		"mortar":
			unit.mortar = str(unit.get("firing_stone", {}).get("stone_id", ""))
		"restart_rail":
			## Only the gems that stayed dark since the rail last started count.
			if dry or unit.get("fizzled_sockets", []).size() < amount:
				out.nothing = true
			else:
				out.thrown = _restart_rail(state, unit, rng)
				out.restarted = true
				_flawless_note(state, unit, str(unit.get("firing_stone", {}).get("stone_id", "")), "restart_rail")
		"enrich_forever":
			## A Flawless Enrich: its neighbours are a carat heavier for good and it is gone. A Void copy
			## or a skill worn by another stone has nothing to give for good: only the fight's carat.
			## The copy goes as it gives it; the stone wearing the skill stays.
			var kin: Array = []
			if not dry:
				for at in [socket - 1, socket + 1]:
					if at >= 0 and at < unit.rail.size() and unit.rail[at] is Dictionary:
						kin.append(at)
			if kin.is_empty():
				out.nothing = true
			else:
				var own: Dictionary = unit.rail[socket]
				var borrowed: bool = bool(effect.get("borrowed", false))
				var fleeting: bool = borrowed or bool(own.get("temporary", false))
				if not unit.has("gem_buffs"):
					unit.gem_buffs = {}
				for at in kin:
					var neighbour: Dictionary = unit.rail[at]
					var id: String = str(neighbour.get("id", ""))
					if fleeting or bool(neighbour.get("temporary", false)):
						if not unit.gem_buffs.has(id):
							unit.gem_buffs[id] = {}
						unit.gem_buffs[id].carat = int(unit.gem_buffs[id].get("carat", 0)) + 1
					else:
						neighbour.carat = int(neighbour.get("carat", 1)) + 1
						if not unit.has("enriched"):
							unit.enriched = {}
						unit.enriched[id] = int(unit.enriched.get(id, 0)) + 1
				if not fleeting:
					if not unit.has("shattered"):
						unit.shattered = []
					unit.shattered.append(str(own.get("id", "")))
				if not borrowed:
					unit.rail[socket] = null
					out.destroyed = true
				out.sockets = kin
		"retrigger_previous":
			if previous_socket >= 0 and not dry:
				state.queue.push_front({"kind": "gem", "unit": unit.id, "socket": previous_socket, "retrigger": true, "scale": amount})
				out.socket = previous_socket
			elif previous_socket < 0:
				out.nothing = true
	return out

static func _left_results(unit: Dictionary, socket: int) -> Dictionary:
	## What the gem in the socket before this one did on its last go this turn, as an Invert
	## reads it: only what came to anything. Empty if that socket is empty or never fired.
	if socket <= 0 or socket - 1 >= unit.rail.size() or not unit.rail[socket - 1] is Dictionary:
		return {}
	var did: Dictionary = unit.get("gem_results", {}).get(str(unit.rail[socket - 1].get("id", "")), {})
	var out: Dictionary = {}
	for key in did:
		if int(did[key]) > 0:
			out[key] = int(did[key])
	return out

static func _note_result(source: Dictionary, target: Dictionary, key: String, amount: int) -> void:
	## What the gem firing now has really done, for an Invert after it: damage that landed
	## (Block knocked off included) and the debuffs that stuck on the other side; the Block,
	## healing and buffs it gave its own side.
	if amount <= 0 or not source.get("firing_results", null) is Dictionary:
		return
	if (key in INVERTED_HOSTILE) == (str(source.get("side", "")) == str(target.get("side", ""))):
		return
	source.firing_results[key] = DeepRules.sat_add(int(source.firing_results.get(key, 0)), amount)

# --- the shared effect pipeline -------------------------------------------------------------

static func _targets(state: Dictionary, source: Dictionary, target: String, intent_target: String = "") -> Array:
	var is_player: bool = str(source.get("side", "player")) == "player"
	var friends: Array = living(state.players) if is_player else living(state.enemies)
	## A burrowed creature is under the floor: a gem finds another, or waits.
	var foes: Array = targetable(state.enemies) if is_player else living(state.players)
	match target:
		"self":
			return [source]
		"allies":
			return friends
		"allies_other":
			return friends.filter(func(u: Dictionary) -> bool: return str(u.id) != str(source.id))
		"pet_owner":
			## A pet's Guard, Lick or Hackles: its own delver.
			var keeper: Dictionary = player(state, str(source.get("owner", "")))
			return [keeper] if not keeper.is_empty() and int(keeper.get("hp", 0)) > 0 and not bool(keeper.get("downed", false)) else []
		"heroes":
			return foes if not is_player else friends
		"hero_least_block", "hero_most_hp", "hero_most_gold", "hero_top_damage", "hero_top_dealt":
			## One player, picked by what the creature is after.
			var party: Array = living(state.players) if not is_player else friends
			if party.is_empty():
				return []
			var pick: Dictionary = party[0]
			for unit in party:
				var better: bool = false
				match target:
					"hero_least_block": better = int(unit.block) < int(pick.block)
					"hero_most_hp": better = int(unit.hp) > int(pick.hp)
					"hero_most_gold": better = DeepRules.pyrite(unit) > DeepRules.pyrite(pick)
					"hero_top_damage": better = int(source.get("hurt_by", {}).get(str(unit.id), 0)) > int(source.get("hurt_by", {}).get(str(pick.id), 0))
					"hero_top_dealt": better = int(unit.get("dealt_last_turn", 0)) > int(pick.get("dealt_last_turn", 0))
				if better:
					pick = unit
			return [pick]
		"hero_marked":
			var party: Array = living(state.players) if not is_player else friends
			return party.filter(func(u: Dictionary) -> bool: return int(u.get("statuses", {}).get("marked", 0)) > 0)
		"hero_rerolled":
			## Every player who threw a die again this turn (the Will-o'-Wisp's Lure).
			var party: Array = living(state.players) if not is_player else friends
			return party.filter(func(u: Dictionary) -> bool: return int(u.get("rerolled", 0)) > 0)
		"ally_low":
			var lowest: Dictionary = source
			for unit in friends:
				if float(unit.hp) / float(maxi(1, int(unit.max_hp))) < float(lowest.hp) / float(maxi(1, int(lowest.max_hp))):
					lowest = unit
			return [lowest]
		"enemy", "hero":
			var chosen: Dictionary = enemy(state, aim(source)) if is_player else player(state, intent_target)
			## A Collapsar: while it stands, a blow aimed at one creature bends into it.
			if is_player:
				for foe in foes:
					if DeepCreatures.has_trait(foe, "taunt"):
						chosen = foe
						break
			if chosen.is_empty() or int(chosen.hp) <= 0 or bool(chosen.get("downed", false)) or (is_player and bool(chosen.get("burrowed", false))):
				chosen = default_target(foes)
			return [chosen] if not chosen.is_empty() else []
		"enemies":
			return foes
		"enemy_weakest":
			## The creature with the least health left (a Renown's Tourney); the first of them on a tie.
			## A Collapsar bends it as it bends any blow aimed at one creature.
			var weakest: Dictionary = {}
			for foe in foes:
				if DeepCreatures.has_trait(foe, "taunt"):
					return [foe]
				if weakest.is_empty() or int(foe.hp) < int(weakest.hp):
					weakest = foe
			return [weakest] if not weakest.is_empty() else []
		"enemy_adjacent":
			var chosen: Dictionary = enemy(state, aim(source))
			if (chosen.is_empty() or bool(chosen.get("burrowed", false))) and not foes.is_empty():
				chosen = default_target(foes)
			return _adjacent_enemies(state, chosen).slice(0, 1)

		"enemy_behind":
			var chosen: Dictionary = enemy(state, aim(source))
			if chosen.is_empty() or int(chosen.hp) <= 0 or bool(chosen.get("burrowed", false)):
				chosen = default_target(foes)
			var index: int = foes.find(chosen)
			return [foes[index + 1]] if index >= 0 and index + 1 < foes.size() else []
		"downed_ally":
			for unit in state.players:
				if bool(unit.get("downed", false)):
					return [unit]
			return []
		"escort_leader":
			## A Tendril knitting its Heartrot: the creature it was brought in beside.
			var leader: Dictionary = enemy(state, str(source.get("escort_of", "")))
			return [leader] if not leader.is_empty() and int(leader.hp) > 0 else []
	return []

static func _adjacent_enemies(state: Dictionary, target: Dictionary) -> Array:
	var out: Array = []
	var index: int = state.enemies.find(target)
	if index < 0:
		return out
	for direction in [1, -1]:
		var at: int = index + direction
		while at >= 0 and at < state.enemies.size():
			if int(state.enemies[at].hp) > 0:
				out.append(state.enemies[at])
				break
			at += direction
	return out

static func _apply(state: Dictionary, source: Dictionary, effect: Dictionary, rng: RandomNumberGenerator, intent_target: String = "", reactions: Dictionary = {}) -> Array:
	var kind: String = str(effect.kind)
	var repeat: int = maxi(0, int(effect.get("repeat", 1)))
	var results: Array = []
	var target_kind: String = str(effect.target)
	## A creature's hostile effect is turned on the party, unless it names one player (or
	## itself: a Croupier Crab stuns itself on a 1).
	## A creature's `spread` keeps its meaning: its hits go round the party one at a time.
	if str(source.get("side", "")) == "enemy" and kind in DeepRules.HOSTILE and target_kind in DeepRules.ENEMY_SIDE_TARGETS and target_kind != "spread":
		target_kind = "heroes"
	## A Star Leech clinging to the gem that fires: what it would do to a creature it does to
	## its owner instead, until the owner hits the leech (`_cling`).
	if str(source.get("side", "")) == "player" and kind in DeepRules.HOSTILE and target_kind in DeepRules.ENEMY_SIDE_TARGETS and _clung(state, source):
		target_kind = "self"
	## Split Light: the roll divided across the party, rounded up.
	if bool(effect.get("split_party", false)):
		var party: int = maxi(1, _targets(state, source, target_kind, intent_target).size())
		effect = effect.duplicate()
		effect.amount = int(ceil(float(int(effect.amount)) / float(party)))
	## A Kaleidoscope drinking this gem's color takes what the gem would give its owner.
	var drinker: Dictionary = _color_drinker(state, source) if kind in ABSORBED_GIFTS and target_kind in ["self", "allies", "ally_low"] else {}
	if not drinker.is_empty():
		var taken: Array = []
		for _count in range(repeat):
			var gift: Dictionary = _apply_one(state, drinker, drinker, kind, int(effect.amount), effect, rng, reactions)
			gift.drunk_by = str(drinker.id)
			taken.append(gift)
		return taken
	if kind == "revive":
		var downed: Array = _targets(state, source, "downed_ally")
		if downed.is_empty():
			## Nobody to raise: the party is healed half of it instead.
			var fallback: Dictionary = effect.duplicate(true)
			fallback.kind = "heal"
			fallback.target = "allies"
			fallback.amount = int(effect.amount) / 2
			return _apply(state, source, fallback, rng, intent_target)
	for count in range(repeat):
		var targets: Array = []
		if target_kind == "spread":
			var foes: Array = _targets(state, source, "enemies")
			if not foes.is_empty():
				targets = [foes[count % foes.size()]]
		elif target_kind == "enemy_random":
			targets = _random_foe(state, source, rng)
		else:
			targets = _targets(state, source, target_kind, intent_target)
		## A Barrage's hits each land their own die's number (`hit_amount`).
		var worth: int = DeepRules.hit_amount(effect, count)
		## A blow on every delver lands on their pets too, at a share, and a gem's Block or
		## healing for every ally reaches them (docs/ODDITIES_DEC14.md R3).
		var pets_too: Array = []
		if str(source.get("side", "")) == "enemy" and target_kind == "heroes" and kind in ["damage", "lose_hp"]:
			pets_too = _pets_in_reach(state)
		elif str(source.get("side", "")) == "player" and not bool(source.get("is_pet", false)) and target_kind in ["allies", "allies_other"] and kind in ["block", "heal"]:
			pets_too = living_pets(state)
		## A vow sworn at the Oath Stone: a gem's Block or healing on its delver breaks it.
		if kind in ["block", "heal"] and str(source.get("side", "")) == "player" and not bool(source.get("is_pet", false)) and worth > 0:
			for target in targets:
				if not bool(target.get("is_pet", false)):
					_test_vow(target, "no_block" if kind == "block" else "no_healing")
		for pal in pets_too:
			if done(state):
				break
			results.append(_apply_one(state, source, pal, kind, pet_share(worth) if str(source.get("side", "")) == "enemy" else worth, effect, rng, reactions))
		for target in targets:
			var hit: Dictionary = _apply_one(state, source, target, kind, worth, effect, rng, reactions)
			results.append(hit)
			while bool(effect.get("chain_on_kill", false)) and bool(hit.get("killed", false)) and int(source.get("hp", 0)) > 0:
				var survivors: Array = targetable(state.enemies)
				if survivors.is_empty():
					break
				## A knife thrown at a creature picked at random is thrown again at another picked the same way.
				var next: Dictionary = _random_foe(state, source, rng)[0] if target_kind == "enemy_random" else survivors[0]
				hit = _apply_one(state, source, next, kind, worth, effect, rng, reactions)
				hit.chained = true
				results.append(hit)
		## A party-wide hit reaches all victims before retaliation can settle the fight.
		_check_outcome(state)
		if done(state):
			return results
	return results

static func _random_foe(state: Dictionary, source: Dictionary, rng: RandomNumberGenerator) -> Array:
	## One creature that can be hit, picked at random with the fight's own numbers (a Fan of
	## Knives, a Heartsblood). With one standing nothing is drawn, and a Collapsar takes it.
	var foes: Array = _targets(state, source, "enemies")
	for foe in foes:
		if DeepCreatures.has_trait(foe, "taunt"):
			return [foe]
	if foes.size() <= 1 or rng == null:
		return foes.slice(0, 1)
	return [foes[rng.randi_range(0, foes.size() - 1)]]

## What a gem gives its owner that a creature drinking its color takes instead.
const ABSORBED_GIFTS: Array = ["block", "heal", "retain", "regeneration", "ward", "spikes", "max_hp"]

static func _color_drinker(state: Dictionary, source: Dictionary) -> Dictionary:
	## The creature drinking a color this gem is thrown in, if there is one.
	if str(source.get("side", "")) != "player":
		return {}
	var colors: Array = source.get("firing_colors", [])
	if colors.is_empty():
		return {}
	for foe in living(state.enemies):
		for color in foe.get("absorb", []):
			if colors.has(color):
				return foe
	return {}

static func owner_measure(source: Dictionary, measure: String) -> int:
	## What an `of_status` amount reads off its owner: a status it holds, or its Block.
	if measure == "block":
		return int(source.get("block", 0))
	return int(source.get("statuses", {}).get(measure, 0))

static func target_measure(target: Dictionary, measure: String) -> int:
	## What an `of_target` amount reads off one target (DeepRules.OF_TARGET).
	match measure:
		"hp_missing":
			return maxi(0, int(target.get("max_hp", 0)) - int(target.get("hp", 0)))
		"afflictions":
			return afflictions(target)
		"block":
			return int(target.get("block", 0))
	return 0

static func afflictions(unit: Dictionary) -> int:
	## How many different afflictions are on a unit, each counted once however many stacks it
	## has: Poison, Burn, Stun, Curse, Marked, Dulled, Clouded (a clouded move on a creature, a
	## clouded socket on a player), Festering, Scorched, Dread and Bound (dice it will not throw).
	var statuses: Dictionary = unit.get("statuses", {})
	var count: int = 0
	for status in ["poison", "burn", "stun", "curse", "marked", "dulled", "festering", "scorched"]:
		if int(statuses.get(status, 0)) > 0:
			count += 1
	if int(statuses.get("clouded", 0)) > 0 or (unit.get("clouded", null) is Array and not unit.clouded.is_empty()):
		count += 1
	if int(unit.get("dread_turns", 0)) > 0 or int(statuses.get("dread", 0)) > 0:
		count += 1
	if int(unit.get("stolen_dice", 0)) > 0:
		count += 1
	return count

static func _ward_blocks(target: Dictionary) -> bool:
	var ward: int = int(target.get("statuses", {}).get("ward", 0))
	if ward <= 0:
		return false
	target.statuses.ward = ward - 1
	return true

static func _reset_defenses(unit: Dictionary) -> void:
	## Spikes are no longer cleared here: they last the fight, for players and creatures alike.
	unit.block = mini(int(unit.get("block", 0)), maxi(0, int(unit.statuses.get("retain", 0))))
	unit.statuses.erase("retain")

static func _combo_breaker(foe: Dictionary) -> void:
	## Three actions running a creature could not take, to Stun, Bound or the two mixed: it
	## sheds every affliction a Cleanse clears (its Dread and bound dice too), takes that third
	## action after all (`enemy_begin`), and through the party's next turn nothing that would
	## stop it acting (STOPPERS) lands on it. Poison and Curse may land again straight after:
	## they are shed once, here. Written as 2 so the tick that closes this turn reads it down to
	## 1, which stands through the party's next turn; the tick that closes that turn ends it,
	## so a Stun lands again on their second turn (November 5, 2026; it stood two turns and
	## the third action was lost before).
	for status in CLEANSED:
		foe.statuses.erase(status)
	foe.dread_turns = 0
	foe.stolen_dice = 0
	foe.clouded_move = -1
	foe.statuses.combo_breaker = 2
	foe.skip_streak = 0
	if not bool(foe.get("acting", false)):
		DeepCreatures.prepare(foe)

static func _apply_one(state: Dictionary, source: Dictionary, target: Dictionary, kind: String, amount: int, effect: Dictionary, rng: RandomNumberGenerator, reactions: Dictionary = {}) -> Dictionary:
	## A Hex: one debuff drawn for this go alone from its list, with the fight's own random
	## numbers, and from here on it is that debuff in every way (a Combo Breaker or Steadfast
	## turns it away as such, a Ward is spent on it, the screen shows it). A forecast (`dry`)
	## draws nothing: what lands is not known until it fires.
	var drawn: bool = false
	if kind == "random_debuff":
		var pool: Array = effect.get("from", [])
		if pool.is_empty() or bool(effect.get("dry", false)):
			return {"kind": kind, "target": str(target.id), "amount": amount, "nothing": true, "reason": "A debuff drawn at random as it fires."}
		kind = str(pool[rng.randi_range(0, pool.size() - 1)])
		drawn = true
	if effect.has("from_result"):
		amount = DeepRules.sat_muldiv(int(reactions.get("result_" + str(effect.from_result), 0)), amount, 100)
	## A share of what its owner carries as it lands: a Caltrop's Spikes, a Hemlock's Poison, a
	## Bash's Block (its own just gained included; balance review G4, December 14, 2026).
	if effect.has("of_status"):
		amount = DeepRules.sat_muldiv(owner_measure(source, str(effect.of_status)), amount, 100)
	## A share of what this target has as it lands, worked out for each one: a Shelter's block
	## is the health each ally is missing, a Flawless Hex's loss so much an affliction on it.
	if effect.has("of_target"):
		amount = DeepRules.sat_muldiv(target_measure(target, str(effect.of_target)), amount, 100)
	var out: Dictionary = {"kind": kind, "target": str(target.id), "amount": amount}
	if drawn:
		out.drawn = true
	## A creature's lantern price: so much for every reroll its target used this turn.
	if bool(effect.get("per_reroll", false)):
		amount = DeepRules.sat_mul(amount, maxi(0, int(target.get("rerolled", 0))))
		out.amount = amount
		out.rerolls = int(target.get("rerolled", 0))
		if amount <= 0:
			out.nothing = true
			out.reason = "No rerolls this turn."
			return out
	if kind == "poison" and str(target.get("gimmick", "")) == "poison_immune":
		out.immune = true
		return out
	## Combo Breaker: through the party's turn after it broke free, nothing that would stop it acting lands.
	if kind in STOPPERS and int(target.statuses.get("combo_breaker", 0)) > 0:
		out.resisted = true
		return out
	if kind in ["poison", "gather_poison", "grow_poison"] and str(target.get("side", "")) == "enemy" and DeepCreatures.has_trait(target, "poison_immune"):
		out.immune = true
		return out
	## Steadfast: it shrugs off half of any stun, binding or clouding, and a stun never
	## lands two actions running.
	if str(target.get("side", "")) == "enemy" and DeepCreatures.has_trait(target, "steadfast") and kind in STOPPERS:
		if kind == "stun" and bool(target.get("stun_guard", false)):
			out.resisted = true
			out.steadfast = true
			return out
		amount = maxi(1, int(ceil(float(amount) / 2.0)))
		out.amount = amount
		out.steadfast = true
	## Ward turns away what others do to it, never what it does to itself.
	if kind in DeepRules.DEBUFFS and amount > 0 and str(source.get("id", "")) != str(target.get("id", "")) and _ward_blocks(target):
		out.warded = true
		out.ward_after = int(target.statuses.ward)
		return out
	match kind:
		"damage", "damage_curse", "detonate", "wager":
			var adjacent: Array = _adjacent_enemies(state, target)
			var spent: int = 0
			var consumed: int = 0
			if kind == "damage_curse":
				amount = DeepRules.sat_muldiv(amount, int(target.statuses.get("curse", 0)), 100)
			elif kind == "detonate":
				consumed = int(target.statuses.get("poison", 0))
				target.statuses.poison = 0
				amount = DeepRules.sat_mul(amount, consumed)
				out.poison_consumed = consumed
			elif kind == "wager":
				spent = int(effect.get("cost", 0))
				if DeepRules.pyrite(source) < spent:
					out.unaffordable = true
					return out
				source.pyrite_delta = int(source.get("pyrite_delta", 0)) - spent
				out.spent = spent
			if bool(effect.get("missing_hp_bonus", false)):
				amount = DeepRules.sat_muldiv(amount, 2 * int(source.max_hp) - int(source.hp), maxi(1, int(source.max_hp)))
			## A player's Strength (Temper) puts a point more on every blow, as a creature's does.
			if kind == "damage" and amount > 0 and str(source.get("side", "")) == "player":
				amount = DeepRules.sat_add(amount, maxi(0, int(source.get("statuses", {}).get("strength", 0))))
			out.kind = "damage"
			out.amount = amount
			out.merge(_damage(state, source, target, amount, rng, false, reactions, false, bool(effect.get("piercing", false))), true)
			reactions.result_damage = DeepRules.sat_add(int(reactions.get("result_damage", 0)), int(out.hp_loss))
			## A Renown's Lance: a kill it makes is a Trophy, kept for the run.
			if bool(effect.get("trophy", false)) and bool(out.get("killed", false)) and str(source.get("side", "")) == "player":
				var counts: Dictionary = source.get("run_counts", {})
				counts[TROPHIES] = DeepRules.sat_add(int(counts.get(TROPHIES, 0)), 1)
				source.run_counts = counts
				out.trophy = int(counts[TROPHIES])
			## A Flawless Barrage: a hit that got past Block rings, and the screen ticks it up as it lands.
			if int(effect.get("ring_past_block", 0)) > 0 and int(out.get("hp_loss", 0)) > 0:
				out.rang = int(effect.ring_past_block)
				source.resonance = DeepRules.sat_add(int(source.get("resonance", 0)), int(out.rang))
			## Fangs: Poison for what got past the block.
			if bool(effect.get("poison_through", false)) and int(out.get("hp_loss", 0)) > 0 and int(target.get("hp", 0)) > 0:
				out.envenomed = _apply_one(state, source, target, "poison", int(out.hp_loss), {}, rng, reactions)
			if spent > 0 and bool(out.get("killed", false)):
				out.refund = spent * int(effect.get("refund_mult", 2))
				source.pyrite_delta = int(source.pyrite_delta) + int(out.refund)
			if kind == "wager":
				out.pyrite_after = DeepRules.pyrite(source)
			var splash: int = int(effect.get("splash", 0))
			if splash > 0:
				var splashed: Array = []
				for neighbour in adjacent:
					var hit: Dictionary = _damage(state, source, neighbour, DeepRules.sat_muldiv(amount, splash, 100), rng, false, reactions)
					hit.target = str(neighbour.id)
					splashed.append(hit)
				out.splash = splashed
			if consumed > 0 and int(effect.get("poison_splash", 0)) > 0:
				var spread: Array = []
				for neighbour in adjacent:
					spread.append(_apply_one(state, source, neighbour, "poison", DeepRules.sat_muldiv(consumed, int(effect.poison_splash), 100), {}, rng, reactions))
				out.poison_spread = spread
		"lose_hp":
			## Health lost, not a blow (a Flawless Hex): no block soaks it and nothing swells it,
			## not a Curse, a Mark or Strength, as a round of Poison hurts. It is still the gem's own
			## harm in every other way (who hurt it, a kill, the tally), so `_damage` takes it, `pure`.
			out.kind = "damage"
			out.lost_hp = true
			out.merge(_damage(state, source, target, amount, rng, false, reactions, false, true, true), true)
			reactions.result_damage = DeepRules.sat_add(int(reactions.get("result_damage", 0)), int(out.get("hp_loss", 0)))
		"block":
			## Scorched: block gained is halved, rounded up.
			## A Flawless Temper: its owner's Strength goes on every Block they gain.
			if bool(target.get("strength_guard", false)) and amount > 0:
				amount = DeepRules.sat_add(amount, maxi(0, int(target.statuses.get("strength", 0))))
				out.amount = amount
			if int(target.statuses.get("scorched", 0)) > 0 and amount > 0:
				amount = int(ceil(float(amount) / 2.0))
				out.scorched = true
				out.amount = amount
			target.block = DeepRules.sat_add(int(target.block), amount)
			out.block_after = target.block
			tally_add(target, "block", amount)
			_note_result(source, target, "block", amount)
			if str(source.get("side", "")) == "player":
				gem_tally(source, "block", amount)
			reactions.result_block = DeepRules.sat_add(int(reactions.get("result_block", 0)), amount)
			## A Rebound: every time its owner gains block this turn, the target takes a hit.
			if amount > 0 and str(target.get("side", "")) == "player" and not target.get("on_block", []).is_empty() and int(target.get("hp", 0)) > 0:
				var rebounds: Array = []
				for answer in target.on_block:
					## A Flawless Rebound's hit is a share of the Block just gained, not its own number.
					var worth: int = DeepRules.sat_muldiv(amount, int(answer.gain_pct), 100) if int(answer.get("gain_pct", 0)) > 0 else int(answer.amount)
					if worth <= 0:
						continue
					rebounds.append_array(_apply(state, target, {"kind": "damage", "amount": worth, "target": str(answer.target), "repeat": 1}, rng))
					if done(state):
						break
				out.rebound = rebounds
		"heal":
			out.healed = _heal(target, amount)
			out.hp_after = target.hp
			reactions.result_healed = DeepRules.sat_add(int(reactions.get("result_healed", 0)), int(out.healed))
			_note_result(source, target, "heal", int(out.healed))
			if str(source.get("side", "")) == "player":
				source.healed = DeepRules.sat_add(int(source.get("healed", 0)), int(out.healed))
			## What would heal past full: block for a Wellspring, a blow for a Flawless Thirst.
			var spill: int = _heal_received(target, amount) - int(out.healed)
			if str(source.get("side", "")) == "player":
				tally_add(source, "healed", int(out.healed))
				tally_add(source, "overheal", maxi(0, spill))
				gem_tally(source, "healed", int(out.healed))
				## What a Flawless Sap reads besides the healing that took.
				source.overhealed = DeepRules.sat_add(int(source.get("overhealed", 0)), maxi(0, spill))
			if effect.has("overflow") and spill > 0 and int(target.get("hp", 0)) > 0:
				match str(effect.overflow):
					"block":
						out.overflow = _apply_one(state, source, target, "block", spill, {}, rng, reactions)
					"regeneration":
						out.overflow = _apply_one(state, source, target, "regeneration", spill, {}, rng, reactions)
					"poison":
						out.overflow_hits = _apply(state, source, {"kind": "poison", "amount": spill, "target": "enemy", "repeat": 1}, rng, "", reactions)
					"charged":
						## A Flawless Afterglow: healing nobody needed starts the next rail higher,
						## though never by more than the Resonance its gem read.
						var kept: int = mini(spill, maxi(0, int(source.get("firing_stone", {}).get("reads", source.get("resonance", 0)))))
						if kept > 0:
							out.overflow = _apply_one(state, source, target, "charged", kept, {}, rng, reactions)
					_:
						out.overflow_hits = _apply(state, source, {"kind": "damage", "amount": spill, "target": "enemy", "repeat": 1}, rng, "", reactions)
				if bool(effect.get("flawless_overflow", false)):
					_flawless_note(state, source, str(source.get("firing_stone", {}).get("stone_id", "")), "overflow")
		"gold":
			if str(source.get("side", "")) == "player":
				## Pyrite a gem sends to the party lands in each ally's own purse; anything
				## else a player's gem makes is theirs.
				var purse: Dictionary = target if str(target.get("side", "")) == "player" else source
				purse.gold = DeepRules.sat_add(int(purse.get("gold", 0)), amount)
				gem_tally(source, "ore", amount)
				out.gold_after = purse.gold
				reactions.result_gold = DeepRules.sat_add(int(reactions.get("result_gold", 0)), amount)
			elif str(target.get("side", "")) == "player":
				## A creature dropping pyrite: it lands in the player's fight earnings.
				target.gold = DeepRules.sat_add(int(target.get("gold", 0)), amount)
				out.gold_after = target.gold
		"poison", "stun", "curse", "charged", "marked", "regeneration", "spikes", "dulled", "lifeline", "festering", "scorched", "burn", "strength", "envenom", "thorns":
			## Lodestone stores no more than the Resonance there is to store.
			if kind == "charged" and bool(effect.get("resonance_cap", false)):
				amount = mini(amount, maxi(0, int(source.get("resonance", 0))))
				out.amount = amount
			if str(source.get("side", "")) == "player" and amount > 0:
				## The tally: what a player puts on creatures, and on the party.
				if str(target.get("side", "")) == "enemy" and kind in DeepRules.DEBUFFS:
					tally_kind(source, "debuffs", kind, amount)
					gem_tally(source, "debuffs", amount)
					if kind in ["poison", "burn"]:
						if not target.get("stacked_by", null) is Dictionary:
							target.stacked_by = {}
						target.stacked_by[kind] = str(source.get("id", ""))
				elif str(target.get("side", "")) == "player" and not kind in DeepRules.DEBUFFS:
					tally_kind(source, "buffs", kind, amount)
			# A new late enemy debuff must reach the player's next rail before decaying.
			# Reapplying an existing stack does not postpone its ordinary decay.
			if kind in DEFERRED_DECAY and amount > 0 and int(target.statuses.get(kind, 0)) == 0 and str(target.get("side", "")) == "player" and bool(source.get("acting", false)):
				if not target.has("deferred_decay"):
					target.deferred_decay = {}
				target.deferred_decay[kind] = true
			var had: int = int(target.statuses.get(kind, 0))
			target.statuses[kind] = DeepRules.sat_add(had, maxi(0, amount))
			## Thorns a creature holds up until its next action (`until`: "next_action").
			if str(effect.get("until", "")) == "next_action" and str(target.get("side", "")) == "enemy":
				if not target.get("timed", null) is Dictionary:
					target.timed = {}
				target.timed[kind] = int(target.timed.get(kind, 0)) + maxi(0, amount)
			## A Rampart's Thornwork: Spikes a delver holds up until their own next turn opens.
			if str(effect.get("until", "")) == "next_turn" and str(target.get("side", "")) == "player":
				if not target.get("timed", null) is Dictionary:
					target.timed = {}
				target.timed[kind] = DeepRules.sat_add(int(target.timed.get(kind, 0)), maxi(0, amount))
				out.timed = int(target.timed[kind])
			## Poison and Burn a creature puts on a player are kept apart from the rest, so only
			## its stacks carry the weight its blows carry (`tick_amount`).
			if kind in ["poison", "burn"] and str(target.get("side", "")) == "player":
				if not target.get("creature_stacks", null) is Dictionary:
					target.creature_stacks = {}
				var heavy: int = mini(int(target.creature_stacks.get(kind, 0)), had)
				## A law's stacks (`plain`) are nobody's own: they hurt for what they are on either side.
				if str(source.get("side", "")) == "enemy" and not bool(effect.get("plain", false)):
					heavy = DeepRules.sat_add(heavy, maxi(0, amount))
				target.creature_stacks[kind] = heavy
			if kind == "curse":
				target.statuses[kind] = mini(DeepRules.CURSE_MAX_STACKS, int(target.statuses[kind]))
			_note_result(source, target, kind, int(target.statuses[kind]) - had)
			## A Flawless Etch: these Marks are never spent (see `_settle_marks`).
			if kind == "marked" and bool(effect.get("keeps", false)):
				target.marks_kept = DeepRules.sat_add(int(target.get("marks_kept", 0)), maxi(0, amount))
			if kind == "lifeline" and bool(effect.get("revive_block", false)):
				target.statuses.lifeline_block = DeepRules.sat_add(int(target.statuses.get("lifeline_block", 0)), amount)
			out[kind + "_after"] = target.statuses[kind]
		"gather_poison":
			## A Confluence: every other creature's Poison moves onto this one.
			var gathered: int = 0
			for other in living(state.enemies):
				if str(other.id) == str(target.id):
					continue
				gathered = DeepRules.sat_add(gathered, int(other.statuses.get("poison", 0)))
				other.statuses.poison = 0
			target.statuses.poison = DeepRules.sat_add(int(target.statuses.get("poison", 0)), gathered)
			out.gathered = gathered
			## A Flawless Confluence: when this creature dies, every other gains the Poison on it.
			if bool(effect.get("plague", false)):
				target.plague = str(source.get("id", ""))
				target.plague_stone = str(source.get("firing_stone", {}).get("stone_id", ""))
			out.poison_after = int(target.statuses.poison)
		"poison_tick":
			## Its Poison ticks now, as it would at the end of the turn, that many times.
			var ticks: Array = []
			for _time in range(maxi(0, amount)):
				if int(target.statuses.get("poison", 0)) <= 0 or int(target.hp) <= 0:
					break
				var tick: Dictionary = _poison_tick(state, target, rng)
				if not tick.is_empty():
					ticks.append(tick)
			out.ticks = ticks
			if ticks.is_empty():
				out.nothing = true
		"grow_poison":
			## A Ferment: the Poison already on it grows by a share of itself.
			var had: int = int(target.statuses.get("poison", 0))
			target.statuses.poison = DeepRules.sat_add(had, DeepRules.sat_muldiv(had, maxi(0, amount), 100))
			out.poison_after = int(target.statuses.poison)
			_note_result(source, target, "poison", int(target.statuses.poison) - had)
			## A Flawless Ferment grows every other affliction too, by a stack at least. Nothing that
			## takes an action away: Combo Breaker's count is not to be fed by a multiplier.
			if bool(effect.get("every", false)):
				for status in ["burn", "curse", "marked", "dulled", "clouded", "festering", "scorched"]:
					var stacks: int = int(target.statuses.get(status, 0))
					if stacks > 0:
						target.statuses[status] = DeepRules.sat_add(stacks, maxi(1, DeepRules.sat_muldiv(stacks, maxi(0, amount), 100)))
				if int(target.statuses.get("curse", 0)) > DeepRules.CURSE_MAX_STACKS:
					target.statuses.curse = DeepRules.CURSE_MAX_STACKS
				if int(target.get("dread_turns", 0)) > 0:
					target.dread_turns = DeepRules.sat_add(int(target.dread_turns), maxi(1, DeepRules.sat_muldiv(int(target.dread_turns), maxi(0, amount), 100)))
		"regen_tick":
			## A Flawless Lichen: its Regeneration heals now, as at the end of the turn, and loses a stack.
			var regen: int = int(target.statuses.get("regeneration", 0))
			out.amount = regen
			if regen <= 0:
				out.nothing = true
			else:
				out.healed = _heal(target, regen)
				target.statuses.regeneration = regen - 1
				out.hp_after = int(target.hp)
				out.kind = "heal"
				if str(source.get("side", "")) == "player":
					source.healed = DeepRules.sat_add(int(source.get("healed", 0)), int(out.healed))
		"max_hp":
			target.max_hp = DeepRules.sat_add(int(target.max_hp), maxi(0, amount))
			## A Bloodroot's Take Root raises the ceiling and leaves the health where it was (`empty`).
			if not bool(effect.get("empty", false)):
				target.hp = DeepRules.sat_add(int(target.hp), maxi(0, amount))
			## A Flawless Green Seam's: the fight gives it back (see `DeepDescent._settle_fight`).
			if bool(effect.get("for_fight", false)):
				target.fight_max_hp = DeepRules.sat_add(int(target.get("fight_max_hp", 0)), maxi(0, amount))
			out.max_hp_after = int(target.max_hp)
			out.hp_after = int(target.hp)
		"max_hp_loss":
			target.max_hp = maxi(1, int(target.max_hp) - maxi(0, amount))
			target.hp = mini(int(target.hp), int(target.max_hp))
			out.max_hp_after = int(target.max_hp)
			out.hp_after = int(target.hp)

		"ward":
			target.statuses.ward = mini(99, int(target.statuses.get("ward", 0)) + maxi(0, amount))
			out.ward_after = target.statuses.ward
		"retain":
			var kept: int = int(target.statuses.get("retain", 0))
			## No cap on either side (a player's stopped at 20 until Nov 5 2026); a creature told
			## to keep it all keeps every point.
			if bool(effect.get("keep_all", false)):
				target.statuses.retain = DeepRules.CEILING
			else:
				target.statuses.retain = DeepRules.sat_add(kept, maxi(0, amount))
			out.retain_after = target.statuses.retain
			_note_result(source, target, "retain", int(target.statuses.retain) - kept)
		"clouded":
			if str(target.get("side", "")) == "enemy":
				var moves: Array = DeepCreatures.moves_for(target)
				if not moves.is_empty() and amount > 0:
					if int(target.statuses.get("clouded", 0)) <= 0:
						target.clouded_move = rng.randi_range(0, moves.size() - 1)
					target.statuses.clouded = int(target.statuses.get("clouded", 0)) + amount
					## The tally counts a clouding like any other debuff a player puts on a creature
					## (a run of Mist read "Debuffs applied 0" on its summary; December 5, 2026).
					if str(source.get("side", "")) == "player":
						tally_kind(source, "debuffs", "clouded", amount)
						gem_tally(source, "debuffs", amount)
					out.clouded_move = int(target.clouded_move)
					out.clouded_after = int(target.statuses.clouded)
					if not bool(target.get("acting", false)):
						DeepCreatures.prepare(target)
			else:
				var available: Array = []
				for socket in range(target.rail.size()):
					if target.rail[socket] is Dictionary and not target.buried.has(socket) and not target.clouded.has(socket):
						available.append(socket)
				if available.size() >= 2:
					target.clouded.append(DeepRng.pick(rng, available))
		"remove_block":
			var removed: int = int(target.block) if bool(effect.get("remove_all", false)) else mini(int(target.block), amount)
			target.block = int(target.block) - removed
			out.removed = removed
			reactions.result_removed = int(reactions.get("result_removed", 0)) + removed
			out.block_after = target.block
			if removed > 0 and int(target.block) <= 0:
				_block_broken(state, target)
		"cleanse":
			var cleared: int = 0
			for status in CLEANSED:
				while cleared < amount and int(target.statuses.get(status, 0)) > 0:
					target.statuses[status] = int(target.statuses[status]) - 1
					cleared += 1
			if cleared < amount:
				var dread: int = mini(amount - cleared, int(target.get("dread_turns", 0)))
				target.dread_turns = int(target.get("dread_turns", 0)) - dread
				cleared += dread
			if cleared < amount:
				var bound: int = mini(amount - cleared, int(target.get("stolen_dice", 0)))
				target.stolen_dice = int(target.get("stolen_dice", 0)) - bound
				cleared += bound
			if str(target.get("side", "")) == "enemy" and not bool(target.get("acting", false)):
				DeepCreatures.prepare(target)
			out.cleared = cleared
		"revive":
			if str(source.get("side", "")) == "player" and str(source.get("id", "")) != str(target.get("id", "")):
				tally_add(source, "revives", 1)
			target.downed = false
			target.hp = clampi(amount, 1, int(target.max_hp))
			target.block = 0
			target.statuses = {}
			target.erase("deferred_decay")
			target.eligible_turn = int(state.turn) + 1
			out.hp_after = target.hp
		"dice_dread":
			if str(target.get("side", "")) == "player":
				## Dread on a player: next turn the whole bowl rolls a size smaller a stack.
				target.statuses.dread = int(target.statuses.get("dread", 0)) + maxi(0, amount)
				out.dread_after = int(target.statuses.dread)
			else:
				target.dread_turns = int(target.get("dread_turns", 0)) + maxi(0, amount)
				## A Flawless Dread: for every stack that landed, its owner's smallest die grows next turn.
				if bool(effect.get("grow_self", false)):
					source.grow_next = int(source.get("grow_next", 0)) + maxi(0, amount)
		"dice_upgrade":
			var most: int = DeepCreatures.TIERS.size() - 1
			if effect.has("cap") and not target.get("dice", []).is_empty():
				## No bigger than the cap: a d6 told to stop at a d20 climbs five sizes at most.
				most = maxi(0, DeepCreatures.TIERS.find(str(effect.cap)) - DeepCreatures.TIERS.find(str(target.dice[0].get("shape", "D6"))))
			var was: int = int(target.get("dice_upgrade", 0))
			target.dice_upgrade = maxi(was, mini(most, was + amount))
			out.upgraded = int(target.dice_upgrade) > was
			if not bool(out.upgraded):
				out.nothing = true
		"die_steal":
			var bound_before: int = int(target.get("stolen_dice", 0))
			target.stolen_dice = bound_before + amount
			## A Flawless Bind: each die it takes joins its owner's next throw, as a phantom that size.
			if bool(effect.get("stolen_phantoms", false)) and not target.get("dice", []).is_empty():
				var owed: Array = source.get("bound_next", [])
				for index in range(bound_before, mini(bound_before + maxi(0, amount), target.dice.size())):
					owed.append(str(target.dice[target.dice.size() - 1 - index].get("shape", "D6")))
				source.bound_next = owed
		"mar_die", "grind_die", "lock_die", "break_die", "downgrade_die", "break_gem", "blank_face":
			out.merge(_spoil(state, target, kind, effect, rng), true)
		"summon":
			## No more of them standing than the move allows (`cap`): a Prismarch's four prisms.
			var room: int = amount
			if effect.has("cap"):
				var standing: int = living(state.enemies).filter(func(f: Dictionary) -> bool: return str(f.get("key", "")) == str(effect.get("creature", ""))).size()
				room = mini(amount, maxi(0, int(effect.cap) - standing))
			out.summoned = summon(state, source, str(effect.get("creature", "")), room, rng)
			if out.summoned.is_empty():
				out.nothing = true
				out.reason = "No room in the chamber."
		"purge":
			var had: int = int(target.statuses.get("poison", 0))
			var shed: int = had if amount >= 100 else had * clampi(amount, 0, 100) / 100
			target.statuses.poison = had - shed
			out.purged = shed
			out.poison_after = int(target.statuses.poison)
		"burrow":
			target.burrowed = true
			out.burrowed = true
		"reflect":
			target.reflect = clampi(maxi(int(target.get("reflect", 0)), amount), 0, 100)
			## Sent back at whoever threw the blow, or (the default) at every player.
			target.reflect_thrower = str(effect.get("back", "")) == "thrower"
			out.reflect = int(target.reflect)
			out.back = "thrower" if bool(target.reflect_thrower) else "party"
		"mirror":
			target.mirror = maxi(int(target.get("mirror", 0)), maxi(1, amount))
			out.mirror = int(target.mirror)
		"absorb_color":
			out.merge(_absorb_color(state, target, effect, rng), true)
		"roll_again":
			## The die it just threw goes again this action, on whatever size it now is. Three
			## goes more at most, so a lucky chain cannot run on for ever.
			var extra: Array = target.get("extra_dice", [])
			var at: int = clampi(int(effect.get("die", 0)), 0, maxi(0, target.get("dice", []).size() - 1))
			if extra.size() >= 3 or target.get("dice", []).is_empty():
				out.nothing = true
			else:
				var again: Dictionary = target.dice[at].duplicate(true)
				again.id = "%s_x%d" % [str(target.id), extra.size()]
				extra.append(again)
				target.extra_dice = extra
				out.again = extra.size()
		"end_action":
			target.stopped = true
			out.stopped = true
		"die_lock":
			out.merge(_lock_dice(target, str(effect.get("pick", "random")), amount, rng), true)
		"steal_gold":
			var purse: int = DeepRules.pyrite(target)
			var share: int = purse * clampi(amount, 0, 100) / 100 if bool(effect.get("pct", false)) else amount
			## A thief's share has a floor (`least`): a tenth of a thin purse is still a snatch.
			var taken: int = mini(purse, maxi(share, int(effect.get("least", 0))))
			taken = maxi(0, taken)
			target.pyrite_delta = int(target.get("pyrite_delta", 0)) - taken
			source.stolen_gold = int(source.get("stolen_gold", 0)) + taken
			out.stolen = taken
			out.pyrite_after = DeepRules.pyrite(target)
			reactions.result_stolen = int(reactions.get("result_stolen", 0)) + taken
			## The Assayer's tax: each player is hit for what was taken from them.
			if bool(effect.get("hurt", false)) and taken > 0:
				var hurt: Dictionary = _damage(state, source, target, taken, rng, false, reactions)
				hurt.kind = "damage"
				hurt.target = str(target.id)
				out.hurt = hurt
		"empower_next":
			target.empowered = int(target.get("empowered", 0)) + maxi(0, amount)
			out.empowered_after = int(target.empowered)
		"rally":
			var rallied: Array = []
			for foe in living(state.enemies):
				foe.rally_bonus = int(foe.get("rally_bonus", 0)) + amount
				rallied.append(str(foe.id))
			out.rallied = rallied
		"grow_die":
			var cap: int = int(effect.get("cap", 5))
			## An action die grows another like one it was written with (`template`).
			var written: Array = DeepCreatures.definition(target).get("dice", [])
			var model: Variant = written[clampi(int(effect.get("template", 0)), 0, written.size() - 1)] if not written.is_empty() else null
			if target.get("dice", []).size() < cap and effect.has("copy") and int(effect.copy) >= 0 and int(effect.copy) < target.get("dice", []).size():
				## One of its dice over again as it stands now, grown faces and all (the Hollow Crown's last bar).
				var twin_die: Dictionary = target.dice[int(effect.copy)].duplicate(true)
				twin_die.id = "%s_d%d" % [str(target.id), target.dice.size()]
				twin_die.erase("top")
				target.dice.append(twin_die)
				if bool(target.get("acting", false)):
					target.suppressed = int(target.get("suppressed", 0)) + 1
				out.die = twin_die.duplicate(true)
			elif target.get("dice", []).size() < cap and model is Dictionary and not model.get("faces", []).is_empty():
				var head: Dictionary = DeepCreatures.face_die(model, "%s_d%d" % [str(target.id), target.dice.size()], DeepCreatures.moves_for(target))
				target.dice.append(head)
				## A head grown mid-action first throws at its next action.
				if bool(target.get("acting", false)):
					target.suppressed = int(target.get("suppressed", 0)) + 1
				out.die = head.duplicate(true)
			elif target.get("dice", []).size() < cap:
				var grown: Dictionary = DeepDice.make(str(effect.get("shape", "D6")), "%s_d%d" % [str(target.id), target.dice.size()])
				target.dice.append(grown)
				out.die = grown.duplicate(true)
			else:
				out.nothing = true
			out.heads = target.get("dice", []).size()
		"swell":
			target.swell = int(target.get("swell", 0)) + maxi(0, amount)
			out.swell_after = int(target.swell)
		"hold_gem":
			out.merge(_hold_gem(state, source, str(effect.get("pick", "hardest"))), true)
		"exhibit":
			## Expanded into the gems' own effects when the move was read; nothing is left to do.
			out.nothing = true
		"bury_socket":
			out.merge(_bury_heaviest(target), true)
			## Rubble that stays: for `turns` turns after this one (the Foreman's, 3 since
			## November 13, 2026), or for the fight with `for_fight` and no turns. The socket
			## digs itself out after (`_begin_turn`, `hold_left`).
			var lasting: int = int(effect.get("turns", 0))
			if (lasting > 0 or bool(effect.get("for_fight", false))) and out.has("socket"):
				if not target.get("rubble", null) is Array:
					target.rubble = []
				target.rubble.append({"socket": int(out.socket), "laid": int(state.get("turn", 0)), "turns": maxi(0, lasting)})
				out.turns = maxi(0, lasting)
		"copy_hand":
			out.merge(_copy_hand(state, target, amount), true)
		"grip_die":
			out.merge(_grip_die(source, target), true)
		"lose_die":
			## A head falls silent: one die fewer, never the last.
			if target.get("dice", []).size() > 1:
				target.dice.pop_back()
				out.lost = true
			else:
				out.nothing = true
			out.heads = target.get("dice", []).size()
		"hasten":
			## Whatever it is counting down to comes that many actions sooner, never sooner than
			## its next action.
			var hastened: Array = []
			for move in DeepCreatures.moves_for(target):
				if str(move.get("trigger", {}).get("kind", "")) != "countdown":
					continue
				var name: String = str(move.get("name", ""))
				var left: int = DeepCreatures.countdown_in(target, move)
				if not target.get("countdowns", null) is Dictionary:
					target.countdowns = {}
				target.countdowns[name] = maxi(1, left - maxi(0, amount))
				hastened.append({"move": name, "in": int(target.countdowns[name])})
			out.hastened = hastened
			if hastened.is_empty():
				out.nothing = true
		"swap_gems":
			out.merge(_swap_gems(target, rng), true)
		"etch":
			## Faces re-etched to another move for the fight: some of one move's faces, or the
			## face it just threw (`from`: "self_face", the Magpie's Snatch turning to Flee). A
			## `fallback` etching is the next rung of a ladder: it only runs when every etching
			## before it in the move found no face to turn (the Assayer's Raise the Rate turns
			## Tax to Heavy Tax while any Tax is left, and only then Heavy Tax to Ruinous Tax).
			var changed: Array = []
			if bool(effect.get("fallback", false)) and int(reactions.get("result_etched", 0)) > 0:
				out.etched = changed
				out.nothing = true
				out.reason = "An earlier etching found its faces."
				return out
			if str(effect.get("from", "")) == "self_face":
				var thrown: Dictionary = target.get("hand", []).back() if not target.get("hand", []).is_empty() else {}
				var at_die: int = _die_index(target, str(thrown.get("die_id", "")))
				if at_die >= 0:
					changed = DeepCreatures.etch(target, str(thrown.get("move", "")), str(effect.get("to", "")), 1, at_die, int(thrown.get("face", -1)))
			else:
				changed = DeepCreatures.etch(target, str(effect.get("from", "")), str(effect.get("to", "")), int(effect.get("count", 1)), int(effect.get("die", -1)))
			out.etched = changed
			reactions.result_etched = int(reactions.get("result_etched", 0)) + changed.size()
			if changed.is_empty():
				out.nothing = true
		"grow_faces":
			## The Hollow Crown's Rise: the die it threw grows a size, with new faces.
			var thrown: Dictionary = target.get("hand", []).back() if not target.get("hand", []).is_empty() else {}
			out.merge(DeepCreatures.grow_faces(target, maxi(0, _die_index(target, str(thrown.get("die_id", "")))), effect.get("faces", []), str(effect.get("cap", "D12"))), true)
		"pin_trait":
			## A trait it holds until its next action opens: a lantern, a static, a hush.
			var name: String = str(effect.get("trait", ""))
			if not name.is_empty() and not target.get("traits", {}).has(name):
				target.traits[name] = effect.get("value", true)
				if not target.get("pinned", null) is Dictionary:
					target.pinned = {}
				target.pinned[name] = true
			out.pinned = name
		"fog":
			out.merge(_fog(target, source, rng, int(effect.get("turns", 0)), int(state.get("turn", 0))), true)
		"flee":
			## Off into the dark with everything it took.
			target.fled = true
			target.hp = 0
			target.statuses = {}
			out.fled = true
			out.stolen = int(target.get("stolen_gold", 0))
			out.returned = _return_gems(state, target)
			_check_outcome(state)
		"morph":
			out.merge(_morph(state, target, rng), true)
		"cling":
			out.merge(_cling(target, source), true)
		"blank_next":
			out.merge(_blank_next(target, rng), true)
		"charge":
			## Already winding up: the charge keeps its count rather than starting over.
			if not target.get("charging", {}).is_empty():
				out.nothing = true
				out.turns = int(target.charging.get("turns", 0))
			else:
				var turns: int = maxi(1, int(effect.get("turns", 2)))
				target.charging = {"turns": turns, "cancel_pct": int(effect.get("cancel_pct", 0)), "guard_pct": int(effect.get("guard_pct", 0)),
					"store": bool(effect.get("store", false)), "stored": 0, "release": effect.get("release", []).duplicate(true),
					"hp_at": int(target.hp), "name": str(effect.get("text", "Release"))}
				out.turns = turns
	return out

## Statuses an enemy puts on a player late in the turn, which must survive the tick that
## follows so they reach the player's next rail.
const DEFERRED_DECAY: Array = ["curse", "dulled", "festering", "scorched"]

static func _absorb_color(state: Dictionary, target: Dictionary, effect: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## It drinks a color until its next action: one at random, or the one the party has set
	## most that it is not drinking already. With `add` it keeps the ones it had.
	var had: Array = target.get("absorb", []).duplicate() if bool(effect.get("add", false)) else []
	var color: String = ""
	if str(effect.get("color", "random")) == "most_used":
		var counts: Dictionary = {}
		for unit in living(state.players):
			for socket in range(unit.get("rail", []).size()):
				if not unit.rail[socket] is Dictionary:
					continue
				for c in DeepStone.colors(unit.rail[socket], str(unit.sockets[socket]) if socket < unit.sockets.size() else DeepContent.SOCKET_RAINBOW):
					counts[str(c)] = int(counts.get(str(c), 0)) + 1
		var best: int = 0
		var keys: Array = counts.keys()
		keys.sort()
		for key in keys:
			if int(counts[key]) > best and not had.has(str(key)) and str(key) in DeepContent.color_KEYS:
				best = int(counts[key])
				color = str(key)
	if color.is_empty():
		var left: Array = DeepContent.color_KEYS.filter(func(c: String) -> bool: return not had.has(c))
		if left.is_empty():
			return {"nothing": true, "reason": "It drinks every color already."}
		color = str(DeepRng.pick(rng, left))
	had.append(color)
	target.absorb = had
	return {"color": color, "colors": had.duplicate()}

static func _lock_dice(target: Dictionary, pick: String, count: int, rng: RandomNumberGenerator) -> Dictionary:
	## A creature's lock: the die comes up next turn showing what it shows now, and refuses
	## to be thrown again. The highest, the lowest, or whichever.
	var out: Dictionary = {"dice": []}
	if str(target.get("side", "")) != "player":
		return out
	var real: Array = target.get("hand", []).filter(func(r: Dictionary) -> bool: return not bool(r.get("phantom", false)) and not bool(r.get("lock_next", false)))
	if real.is_empty():
		out.nothing = true
		return out
	match pick:
		"high": real.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.value) > int(y.value))
		"low": real.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.value) < int(y.value))
		_: real = DeepRng.shuffled(rng, real)
	for roll in real.slice(0, maxi(1, count)):
		roll.lock_next = true
		out.dice.append(str(roll.die_id))
	return out

static func _hold_gem(state: Dictionary, holder: Dictionary, pick: String) -> Dictionary:
	## A gem comes off a rail and into the creature's keeping until it dies: the one that
	## hit it hardest this turn, or the finest on any rail. Never a rail's last gem.
	var chosen_unit: Dictionary = {}
	var chosen_socket: int = -1
	if pick == "hardest":
		var hardest: Dictionary = holder.get("hardest_gem", {})
		var unit: Dictionary = player(state, str(hardest.get("unit", "")))
		var socket: int = int(hardest.get("socket", -1))
		if not unit.is_empty() and socket >= 0 and socket < unit.get("rail", []).size() and unit.rail[socket] is Dictionary and str(unit.rail[socket].get("id", "")) == str(hardest.get("stone_id", "")):
			chosen_unit = unit
			chosen_socket = socket
	else:
		## The finest gem on any rail; asked for one it can use, the finest of those that
		## would hurt the party or help it, and only the finest of all if there are none.
		var best: int = -1
		for wanted_usable in ([true, false] if pick == "usable" else [false]):
			for unit in living(state.players):
				for socket in range(unit.get("rail", []).size()):
					if not unit.rail[socket] is Dictionary or (wanted_usable and not DeepCreatures.gem_usable(unit.rail[socket])):
						continue
					if DeepStone.value(unit.rail[socket]) > best and unit.rail.filter(func(x: Variant) -> bool: return x is Dictionary).size() >= 2:
						best = DeepStone.value(unit.rail[socket])
						chosen_unit = unit
						chosen_socket = socket
			if chosen_socket >= 0:
				break
	if chosen_unit.is_empty() or chosen_socket < 0:
		return {"nothing": true, "reason": "Nothing to take."}
	var filled: int = chosen_unit.rail.filter(func(x: Variant) -> bool: return x is Dictionary).size()
	if filled < 2:
		return {"nothing": true, "reason": "It will not take a rail's last gem."}
	var stone: Dictionary = chosen_unit.rail[chosen_socket]
	chosen_unit.rail[chosen_socket] = null
	holder.held_gems.append({"unit": str(chosen_unit.id), "socket": chosen_socket, "stone": stone})
	return {"held": {"unit": str(chosen_unit.id), "socket": chosen_socket, "stone_id": str(stone.get("id", "")), "skill": str(stone.get("skill", ""))}, "held_count": holder.held_gems.size()}

static func _return_gems(state: Dictionary, holder: Dictionary) -> Array:
	## Everything it was holding goes back where it was taken from.
	var returned: Array = []
	for held in holder.get("held_gems", []):
		var unit: Dictionary = player(state, str(held.get("unit", "")))
		var socket: int = int(held.get("socket", -1))
		if unit.is_empty() or socket < 0 or socket >= unit.get("rail", []).size():
			continue
		if unit.rail[socket] == null:
			unit.rail[socket] = held.stone
		else:
			## The socket was filled meanwhile (a regrown gem): the stone rides it instead.
			_join_rail(state, unit, socket + 1, held.stone)
		returned.append({"unit": str(unit.id), "socket": socket, "stone_id": str(held.stone.get("id", ""))})
	holder.held_gems = []
	return returned

static func _bury_heaviest(target: Dictionary) -> Dictionary:
	## The socket under the heaviest gem goes under rubble for the turn. Never the last open one.
	if str(target.get("side", "")) != "player":
		return {}
	var open: Array = []
	for socket in range(target.get("rail", []).size()):
		if target.rail[socket] is Dictionary and not target.buried.has(socket) and not target.clouded.has(socket):
			open.append(socket)
	if open.size() < 2:
		return {"nothing": true}
	var heaviest: int = int(open[0])
	for socket in open:
		if int(target.rail[socket].get("carat", 1)) > int(target.rail[heaviest].get("carat", 1)):
			heaviest = int(socket)
	target.buried.append(heaviest)
	return {"socket": heaviest}

static func _copy_hand(state: Dictionary, copier: Dictionary, count: int) -> Dictionary:
	## The Mirror Regent: it takes up the highest dice of whoever rolled the most, faces and
	## all, and throws them as its own this action. Each copy shows that face on every side,
	## so what it rolls is what that player rolled.
	var best: Dictionary = {}
	var best_total: int = -1
	for unit in living(state.players):
		var total: int = 0
		for roll in unit.get("hand", []):
			if not bool(roll.get("phantom", false)):
				total += int(roll.get("value", 0))
		if total > best_total:
			best_total = total
			best = unit
	if best.is_empty():
		return {"nothing": true, "reason": "Nobody to copy."}
	var rolls: Array = best.get("hand", []).filter(func(r: Dictionary) -> bool: return not bool(r.get("phantom", false)))
	rolls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("value", 0)) > int(b.get("value", 0)))
	var copies: Array = []
	var faces: Array = []
	for index in range(mini(maxi(1, count), rolls.size())):
		var roll: Dictionary = rolls[index]
		var shape: String = str(_die_of(best, str(roll.get("die_id", ""))).get("shape", "D6"))
		var value: int = maxi(1, int(roll.get("value", 1)))
		var copy: Dictionary = DeepDice.make(shape if shape in DeepDice.TIERS else "D6", "%s_m%d" % [str(copier.id), index])
		for face in copy.get("faces", []):
			face.value = value
			face.kind = "plain"
		copies.append(copy)
		faces.append(value)
	if copies.is_empty():
		return {"nothing": true, "reason": "Nothing to copy."}
	copier.dice = copies
	copier.dice_upgrade = 0
	return {"copied": str(best.id), "faces": faces, "dice": copies.duplicate(true)}

static func _grip_die(source: Dictionary, target: Dictionary) -> Dictionary:
	## The Cave Crayfish: one of this player's dice is held in its claw. It sits out of every
	## throw until the crayfish loses health; never the last die in the bowl.
	if str(target.get("side", "")) != "player":
		return {"nothing": true}
	if not target.get("gripped", null) is Dictionary:
		target.gripped = {}
	var held: Dictionary = target.gripped
	var free: Array = target.get("dice", []).filter(func(d: Dictionary) -> bool: return not held.has(str(d.get("id", ""))))
	if free.size() < 2:
		return {"nothing": true, "reason": "It will not take a bowl's last die."}
	## The highest it can see: the face showing, else the biggest die.
	var pick: Dictionary = free[0]
	var pick_value: int = -1
	for die in free:
		var showing: int = 0
		for roll in target.get("hand", []):
			if str(roll.get("die_id", "")) == str(die.get("id", "")):
				showing = int(roll.get("value", 0))
		var weight: int = showing * 100 + DeepDice.top(die)
		if weight > pick_value:
			pick_value = weight
			pick = die
	held[str(pick.id)] = str(source.get("id", ""))
	return {"gripped": str(pick.id), "die": pick.duplicate(true)}

static func _release_grip(state: Dictionary, holder: Dictionary) -> Array:
	## Everything this creature had in its claw goes back to its owners for their next throw.
	var freed: Array = []
	for unit in state.get("players", []):
		if not unit.get("gripped", null) is Dictionary:
			continue
		var held: Dictionary = unit.gripped
		for die_id in held.keys():
			if str(held[die_id]) == str(holder.get("id", "")):
				held.erase(die_id)
				freed.append({"unit": str(unit.id), "die": str(die_id)})
	return freed

static func _swap_gems(target: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## The Rift Shifter: two neighbouring gems on this rail change places for the fight.
	if str(target.get("side", "")) != "player":
		return {"nothing": true}
	var rail: Array = target.get("rail", [])
	var limit: int = mini(rail.size(), target.get("sockets", []).size())
	var pairs: Array = []
	for index in range(limit - 1):
		if rail[index] is Dictionary and rail[index + 1] is Dictionary:
			pairs.append(index)
	if pairs.is_empty():
		return {"nothing": true, "reason": "Nothing to swap."}
	var at: int = int(DeepRng.pick(rng, pairs))
	var moved: Variant = rail[at]
	rail[at] = rail[at + 1]
	rail[at + 1] = moved
	## What a broken gem grows back as follows it, so a swap never breeds a copy.
	var was: Array = target.get("initial_rail", [])
	if at + 1 < was.size():
		var before: Variant = was[at]
		was[at] = was[at + 1]
		was[at + 1] = before
	return {"swapped": [at, at + 1]}

static func _die_index(unit: Dictionary, die_id: String) -> int:
	var dice: Array = unit.get("dice", [])
	for at in range(dice.size()):
		if str(dice[at].get("id", "")) == die_id:
			return at
	return -1

static func _fog(target: Dictionary, source: Dictionary, rng: RandomNumberGenerator, turns: int = 0, laid: int = 0) -> Dictionary:
	## A Clouder's fog: a socket on the rail clouded until someone hits the Clouder (or it
	## dies), and with `turns` (3 since November 13, 2026) no longer than that many turns after
	## this one (`hold_left`). Never the last open socket: a rail that cannot fire at all is a
	## stalemate.
	if str(target.get("side", "")) != "player":
		return {"nothing": true}
	var open: Array = []
	for socket in range(target.get("rail", []).size()):
		if target.rail[socket] is Dictionary and not target.buried.has(socket) and not target.clouded.has(socket):
			open.append(socket)
	if open.size() < 2:
		return {"nothing": true, "reason": "No socket it can cloud."}
	var socket: int = int(DeepRng.pick(rng, open))
	target.clouded.append(socket)
	if not target.get("fog", null) is Array:
		target.fog = []
	target.fog.append({"socket": socket, "by": str(source.get("id", "")), "laid": laid, "turns": maxi(0, turns)})
	return {"socket": socket, "fogged": true, "turns": maxi(0, turns)}

static func hold_left(entry: Variant, turn: int) -> int:
	## How many turns a timed rubble or fog entry still holds its socket, this one included
	## (0: it lasts the fight, or until its Clouder is hit). Laid as a creature acts on turn N
	## with `turns` 3, it holds turns N+1 to N+3 and reads 3, 3, 2, 1 from N on.
	if not entry is Dictionary or int(entry.get("turns", 0)) <= 0:
		return 0
	return maxi(0, int(entry.turns) - maxi(0, turn - int(entry.get("laid", 0)) - 1))

static func hold_at(unit: Dictionary, field: String, socket: int) -> Dictionary:
	## The rubble or fog entry over this socket (`field` "rubble" or "fog"), or empty.
	for entry in unit.get(field, []):
		if entry is Dictionary and int(entry.get("socket", -1)) == socket:
			return entry
		if not entry is Dictionary and int(entry) == socket:
			return {"socket": int(entry), "turns": 0}
	return {}

static func _shift_holds(unit: Dictionary, at: int, by: int, drop: bool) -> void:
	## Rubble and fog entries name a place on the rail: a gem joining at `at` moves the ones at
	## or past it on by one (`by` 1), a copy fading at `at` takes its own off (`drop`) and moves
	## the ones past it back (`by` -1).
	for field in ["rubble", "fog"]:
		if not unit.get(field, null) is Array:
			continue
		var kept: Array = []
		for entry in unit[field]:
			var place: int = int(entry.get("socket", -1)) if entry is Dictionary else int(entry)
			if drop and place == at:
				continue
			if (by > 0 and place >= at) or (by < 0 and place > at):
				place += by
			if entry is Dictionary:
				entry.socket = place
				kept.append(entry)
			else:
				kept.append({"socket": place, "turns": 0})
		unit[field] = kept

static func _clung(state: Dictionary, unit: Dictionary) -> bool:
	## Whether the gem firing now is one a living Star Leech clings to.
	var clung: Variant = unit.get("clung", null)
	if not clung is Dictionary or clung.is_empty() or not unit.has("firing_stone"):
		return false
	if str(unit.firing_stone.get("stone_id", "")) != str(clung.get("stone_id", "")):
		return false
	return int(enemy(state, str(clung.get("by", ""))).get("hp", 0)) > 0

static func _cling(target: Dictionary, source: Dictionary) -> Dictionary:
	## A Star Leech clings to the finest gem on the rail: until its owner hits the leech, that
	## gem's blows land on its owner.
	if str(target.get("side", "")) != "player":
		return {"nothing": true}
	var best: int = -1
	var at: int = -1
	for socket in range(target.get("rail", []).size()):
		if target.rail[socket] is Dictionary and DeepStone.value(target.rail[socket]) > best:
			best = DeepStone.value(target.rail[socket])
			at = socket
	if at < 0:
		return {"nothing": true, "reason": "No gem to cling to."}
	target.clung = {"stone_id": str(target.rail[at].get("id", "")), "socket": at, "by": str(source.get("id", ""))}
	return {"socket": at, "stone_id": str(target.clung.stone_id), "clung": true}

static func _blank_next(target: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## The Paradox Moth's Unravel: a die its owner rerolled this turn comes up blank next turn.
	if str(target.get("side", "")) != "player":
		return {"nothing": true}
	var pool: Array = target.get("rerolled_dice", []).filter(func(id: Variant) -> bool: return not target.get("blank_next", []).has(str(id)))
	if pool.is_empty():
		return {"nothing": true, "reason": "No die was rerolled this turn."}
	var die_id: String = str(DeepRng.pick(rng, pool))
	var blank: Array = target.get("blank_next", []).duplicate()
	blank.append(die_id)
	target.blank_next = blank
	return {"die": die_id}

# --- dice a Warden denies (W3, November 13, 2026) -----------------------------------------
##
## Four Warden and boss faces pin a rule on the creature until its next action (`pin_trait`),
## so it holds through the party's next turn and lifts at once if the creature falls:
##   numb_low n    dice showing n or less count for nothing (the Lock-Keeper's and the
##                 Undertow's High Water)
##   numb_high n   dice showing n or more count for nothing (the Foreman's Low Ceiling, the
##                 Anvil Knight's Flatten)
##   numb_small    each player's smallest dice count for nothing (the Drill's Jam)
##   set_toll n    every throw costs n health for each die that matches another (the Mirror
##                 Regent's and the Kaleidoscope's Hall of Mirrors)
## A die that counts for nothing is marked on the roll (`numb`) and DeepHand reads it as it
## reads a blank: no gem and no Birthstone sees it.

static func numbing(state: Dictionary) -> Dictionary:
	## The dice rules the creatures standing now hold: {low, low_by, high, high_by, small}.
	var out: Dictionary = {}
	for foe in living(state.get("enemies", [])):
		var low: int = DeepCreatures.trait_value(foe, "numb_low", 0)
		if low > int(out.get("low", 0)):
			out.low = low
			out.low_by = str(foe.id)
		var high: int = DeepCreatures.trait_value(foe, "numb_high", 0)
		if high > 0 and (not out.has("high") or high < int(out.high)):
			out.high = high
			out.high_by = str(foe.id)
		if DeepCreatures.has_trait(foe, "numb_small") and not out.has("small"):
			out.small = str(foe.id)
	return out

static func numb_hand(state: Dictionary, unit: Dictionary) -> void:
	## Marks every roll of a player's hand that counts for nothing now (`numb`: "low", "high" or
	## "small", and `numb_by`, the creature) and clears the rest. Run whenever the hand or the
	## room changes: the throw, a reroll, a flip, and before each gem reads the hand. A wild
	## is no number, so only a size numbs it. The smallest dice are the smallest size among the
	## dice thrown from the bowl (phantoms are not the bowl's); when that is every one of them,
	## the last of them still counts, so a hand is never numbed whole by its size.
	var hand: Array = unit.get("hand", [])
	if hand.is_empty():
		return
	var rule: Dictionary = numbing(state) if str(unit.get("side", "")) == "player" else {}
	var small: int = 0
	var spared: String = ""
	if rule.has("small"):
		var bowl: Array = hand.filter(func(r: Dictionary) -> bool: return not bool(r.get("phantom", false)) and r.has("shape"))
		for roll in bowl:
			var size: int = DeepDice.size_of(str(roll.shape))
			small = size if small == 0 else mini(small, size)
		if not bowl.is_empty() and bowl.all(func(r: Dictionary) -> bool: return DeepDice.size_of(str(r.shape)) == small):
			spared = str(bowl.back().get("die_id", ""))
	for roll in hand:
		var why: String = ""
		var by: String = ""
		var kind: String = str(roll.get("kind", "plain"))
		var value: int = int(roll.get("value", 0))
		if kind != "blank":
			if small > 0 and not bool(roll.get("phantom", false)) and roll.has("shape") and DeepDice.size_of(str(roll.shape)) == small and str(roll.get("die_id", "")) != spared:
				why = "small"
				by = str(rule.small)
			elif kind != "wild" and rule.has("low") and value <= int(rule.low):
				why = "low"
				by = str(rule.low_by)
			elif kind != "wild" and rule.has("high") and value >= int(rule.high):
				why = "high"
				by = str(rule.high_by)
		if why.is_empty():
			roll.erase("numb")
			roll.erase("numb_by")
		else:
			roll.numb = why
			roll.numb_by = by

static func set_toll(state: Dictionary, unit: Dictionary) -> Dictionary:
	## A Hall of Mirrors: while one holds, every throw costs the thrower health for each die
	## that matches another (a pair is 2, a full house 5). Health lost, as Backlash is: no
	## block stops it and it never takes the last point. {} when nothing is owed.
	var per: int = 0
	var by: String = ""
	for foe in living(state.get("enemies", [])):
		var toll: int = DeepCreatures.trait_value(foe, "set_toll", 0)
		if toll > 0:
			per += toll
			if by.is_empty():
				by = str(foe.id)
	if per <= 0 or bool(unit.get("downed", false)) or int(unit.get("hp", 0)) <= 1:
		return {}
	var dice: Array = []
	for group in DeepHand.analyze(unit.get("hand", [])).get("groups", []):
		if int(group.get("count", 0)) >= 2:
			dice.append_array(group.get("dice", []))
	if dice.is_empty():
		return {}
	var loss: int = mini(int(unit.hp) - 1, DeepRules.sat_mul(per, dice.size()))
	unit.hp = int(unit.hp) - loss
	tally_add(unit, "taken", loss)
	return {"unit": str(unit.id), "amount": loss, "dice": dice, "per": per, "by": by, "hp_after": int(unit.hp)}

static func _morph(state: Dictionary, foe: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## A Void Echo's Echo Anew: it becomes another creature from the mines it remembers, at that
	## creature's full health.
	var own: Dictionary = DeepContent.creature(str(foe.get("key", "")))
	if not own.has("echo"):
		return {"nothing": true}
	var was: String = str(foe.get("echo_of", ""))
	var choice: String = ""
	for _try in range(12):
		choice = DeepCreatures._echo_source(own.echo, rng)
		if choice != was:
			break
	if choice.is_empty() or choice == was:
		return {"nothing": true}
	DeepCreatures.become_echo(foe, choice)
	foe.stopped = true
	return {"became": choice, "name": str(foe.name), "hp_after": int(foe.hp), "max_hp": int(foe.max_hp), "was": was}

static func _rise_again(unit: Dictionary) -> bool:
	## Waterlogged: the first time it dies it gets back up at half its health, once a fight.
	if str(unit.get("side", "")) != "enemy" or int(unit.get("hp", 0)) > 0 or bool(unit.get("risen", false)) or bool(unit.get("fled", false)):
		return false
	if not DeepCreatures.has_trait(unit, "waterlogged"):
		return false
	unit.risen = true
	unit.hp = maxi(1, int(unit.max_hp) / 2)
	return true

static func _stand(state: Dictionary, unit: Dictionary) -> bool:
	## A boss with a bar still to come (`DeepCreatures.rises_for`) whose health has just run
	## out: it stays on 1 health, and until it gets back up (`_rise`) nothing takes that. No
	## kill is counted and nothing it left behind is paid: that waits for its last bar.
	if str(unit.get("side", "")) != "enemy" or int(unit.get("hp", 0)) > 0 or bool(unit.get("fallen", false)) or bool(unit.get("fled", false)):
		return false
	if unit.get("rises", []).is_empty():
		return false
	unit.hp = 1
	unit.fallen = true
	unit.fell_turn = int(state.get("turn", 0))
	## The Undertow goes under the water as it falls, and comes up biting.
	if str(DeepCreatures.definition(unit).get("rising", {}).get("fall", "")) == "dive":
		unit.burrowed = true
	return true

static func _rise(state: Dictionary, foe: Dictionary, rng: RandomNumberGenerator, acts: bool) -> Dictionary:
	## A fallen boss gets back up (owner, November 18, 2026): every affliction is shed, its
	## block is what it walked in behind, its health is a full bar, and it takes what its next
	## rise gives it (traits for the rest of the fight, and whatever it does as it rises). It
	## keeps its Strength, the faces it turned, the dice it grew, what it called and what it
	## took. `acts`: it rises as its action opens and goes on to take it; otherwise it fell
	## after acting and rises as the turn closes.
	var rise: Dictionary = foe.rises.pop_front() if not foe.get("rises", []).is_empty() else {}
	foe.fallen = false
	foe.erase("fell_turn")
	foe.bar = int(foe.get("bar", 1)) + 1
	foe.bar_name = str(rise.get("name", ""))
	foe.bars_shown = true
	var shed: Array = []
	for status in CLEANSED:
		if int(foe.statuses.get(status, 0)) > 0:
			shed.append(status)
		foe.statuses.erase(status)
	if int(foe.get("dread_turns", 0)) > 0:
		shed.append("dread")
	if int(foe.get("stolen_dice", 0)) > 0:
		shed.append("bound")
	foe.dread_turns = 0
	foe.stolen_dice = 0
	foe.clouded_move = -1
	foe.skip_streak = 0
	foe.stun_guard = false
	for held in ["mark_spent", "marks_kept", "plague", "plague_stone", "stacked_by", "poison_at_tick"]:
		foe.erase(held)
	foe.block = DeepRules.sat_floor(roundf(float(DeepCreatures.definition(foe).get("block", 0)) * float(foe.get("hp_scale", 1.0))))
	foe.hp = int(foe.max_hp)
	foe.hp_at_turn = int(foe.hp)
	foe.hurt_by = {}
	foe.hurt_by_color = {}
	foe.biggest_hit = 0
	foe.hardest_gem = {}
	## One that fell after its action comes up out of the water here; one about to act comes
	## up as that action opens, biting (`enemy_begin`).
	if not acts:
		foe.burrowed = false
	var gained: Array = []
	for trait_key in rise.get("traits", {}):
		foe.traits[str(trait_key)] = rise.traits[trait_key]
		gained.append(str(trait_key))
	var results: Array = []
	if not rise.get("effects", []).is_empty():
		var move: Dictionary = {"name": str(rise.get("name", "")), "kind": "ready", "trigger": {"kind": "rise"}, "effects": rise.effects}
		var trig: Dictionary = {"active": true, "dice": [], "kind": "rise", "value": 0, "count": 0}
		var resolved: Dictionary = DeepCreatures.resolved_move(foe, state, move, -1, trig, false, -1)
		var reactions: Dictionary = {}
		for effect in resolved.effects:
			results.append_array(_apply(state, foe, effect, rng, "", reactions))
	## The enrage clock runs on through every phase (the owner's pick). `rise_restarts_enrage` 1
	## starts it again here, so each phase has its own calm turns.
	if int(DeepContent.constant("rise_restarts_enrage", 0)) > 0:
		state.enrage_turn = int(state.get("turn", 0)) + int(DeepContent.constant("enrage_turn", 7))
	DeepCreatures.prepare(foe)
	DeepCreatures.refresh_bonuses(foe, state)
	## The run notes who has been seen getting up, so its bars are shown the next time (`DeepBestiary`).
	if not state.get("rose", null) is Array:
		state.rose = []
	if not state.rose.has(str(foe.get("key", ""))):
		state.rose.append(str(foe.get("key", "")))
	return _event(state, "enemy_rise", {"unit": str(foe.id), "bar": int(foe.bar), "bars": int(foe.get("bars", 1)), "name": str(foe.bar_name),
		"creature": str(foe.get("name", "")), "traits": gained, "shed": shed, "hp_after": int(foe.hp), "max_hp": int(foe.max_hp),
		"block_after": int(foe.block), "effects": results, "acts": acts})

static func _cut_heads(foe: Dictionary, loss: int) -> int:
	## A Crystal Hydra: every share of its health lost since its last action cuts a head off,
	## down to one. They grow back two for one as it next acts (`enemy_begin`).
	var share: int = DeepCreatures.trait_value(foe, "hydra", 0)
	if share <= 0 or loss <= 0:
		return 0
	var head: int = maxi(1, int(ceil(float(foe.max_hp) * float(share) / 100.0)))
	foe.hydra_taken = DeepRules.sat_add(int(foe.get("hydra_taken", 0)), loss)
	var cut: int = 0
	while int(foe.hydra_taken) >= head and foe.get("dice", []).size() > 1:
		foe.hydra_taken = int(foe.hydra_taken) - head
		foe.dice.pop_back()
		cut += 1
	foe.heads_cut = int(foe.get("heads_cut", 0)) + cut
	return cut

static func _tick_charge(state: Dictionary, foe: Dictionary, stunned: bool = false) -> Dictionary:
	## A blow wound up over turns: one action nearer each time it acts, cancelled if the party
	## takes enough off it meanwhile, let go when the count runs out. A stunned action still
	## counts, but cannot let the blow go: it waits for the next action the creature takes.
	var charge: Dictionary = foe.get("charging", {})
	if charge.is_empty():
		return {}
	var lost: int = int(charge.get("hp_at", foe.hp)) - int(foe.hp)
	if int(charge.get("cancel_pct", 0)) > 0 and lost * 100 >= int(foe.max_hp) * int(charge.cancel_pct):
		foe.charging = {}
		return {"broken": true, "lost": lost}
	if stunned and int(charge.get("turns", 1)) <= 1:
		charge.turns = 1
		return {"turns": 1}
	charge.turns = int(charge.get("turns", 1)) - 1
	if int(charge.turns) <= 0:
		foe.charging = {}
		var release: Array = charge.get("release", []).duplicate(true)
		## A charge that stores lets go exactly what it was dealt while it gathered.
		if bool(charge.get("store", false)):
			for effect in release:
				if str(effect.get("kind", "")) == "damage":
					effect.amount = int(charge.get("stored", 0))
		return {"release": release, "name": str(charge.get("name", "Release")), "stored": int(charge.get("stored", 0))}
	return {"turns": int(charge.turns)}

static func _regrow_escorts(state: Dictionary, leader: Dictionary, rng: RandomNumberGenerator) -> Array:
	## A Heartrot's tendrils grow back two turns after they die, unless all of them died
	## within two turns of each other: pruned together, they stay pruned.
	var within: int = DeepCreatures.trait_value(leader, "regrow_escorts", 0)
	if within <= 0 or leader.get("escorts", []).is_empty() or bool(leader.get("escorts_broken", false)):
		return []
	var dead: Array = []
	for id in leader.escorts:
		var escort: Dictionary = enemy(state, str(id))
		if not escort.is_empty() and int(escort.hp) <= 0:
			dead.append(escort)
	if dead.size() == leader.escorts.size():
		var earliest: int = 999
		var latest: int = 0
		for escort in dead:
			earliest = mini(earliest, int(escort.get("death_turn", 0)))
			latest = maxi(latest, int(escort.get("death_turn", 0)))
		if latest - earliest <= within:
			leader.escorts_broken = true
			return []
	var regrown: Array = []
	for escort in dead:
		if int(state.turn) - int(escort.get("death_turn", 0)) >= within and living(state.enemies).size() < max_creatures():
			escort.hp = int(escort.max_hp)
			escort.block = 0
			escort.statuses = {}
			escort.fled = false
			escort.death_turn = 0
			DeepCreatures.prepare(escort)
			DeepCreatures.refresh_bonuses(escort, state)
			regrown.append(str(escort.id))
	return regrown

static func _spoil(state: Dictionary, target: Dictionary, kind: String, effect: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## What a creature does to a hero bowl. A face blanked or locked over, a face ground down,
	## a die held shut, a die broken, a die filed a size smaller, a gem destroyed. Granite
	## answers none of it. Whatever is done to a die for the fight is put right when the fight
	## is (see `dice_after_fight`); only what is marked `permanent` on a die outlives it.
	var out: Dictionary = {"dice": [], "sockets": []}
	if str(target.get("side", "")) != "player" or bool(target.get("downed", false)):
		return out
	var permanent: bool = bool(effect.get("permanent", false))
	var pool: Array = target.get("dice", []).filter(func(d: Dictionary) -> bool: return str(d.get("material", "")) != "granite")
	if kind == "break_gem":
		var filled: Array = []
		for socket in range(target.get("rail", []).size()):
			if target.rail[socket] is Dictionary:
				filled.append(socket)
		## Never the last gem on the rail: a hero with nothing to fire is not a fight.
		if filled.size() < 2:
			return out
		var chosen: int = int(DeepRng.pick(rng, filled))
		if break_gem(state, target, chosen):
			out.sockets.append(chosen)
			## Melted for the rest of the fight: it does not grow back next turn.
			if permanent:
				target.broken_gems.pop_back()
				out.permanent = true
		return out
	if pool.is_empty() or (kind == "break_die" and target.get("dice", []).size() < 2):
		out.granite = true
		return out
	var pick: String = str(effect.get("pick", "random"))
	var amount: int = maxi(1, int(effect.get("amount", 1)))
	## Every die at once (the Infinite Void's dread), or the face every die lies on (the
	## Gardener's pruning): the same work, die by die.
	if (kind == "downgrade_die" and pick == "all") or (kind == "grind_die" and pick == "showing"):
		for die in pool:
			if kind == "downgrade_die":
				if DeepDice.TIERS.find(str(die.get("shape", ""))) <= DeepDice.TIERS.find("D4"):
					continue
				_remember_die(target, die)
				DeepOddities.resize(die, -1)
			else:
				var at: int = _showing_face(target, die)
				if at < 0:
					continue
				if not permanent: _remember_die(target, die)
				_grind(die, at)
				if permanent:
					var kept: Dictionary = target.get("fight_dice", {}).get(str(die.id), {})
					if not kept.is_empty():
						_grind(kept.was, at)
				else:
					_remember_die(target, die)
			out.dice.append(die.duplicate(true))
		out.permanent = permanent
		return out
	## Which die: whichever, or the biggest (a Glazier scores your best die).
	var die: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	if pick in ["high", "low"]:
		for candidate in pool:
			if (DeepDice.top(candidate) > DeepDice.top(die)) == (pick == "high") and DeepDice.top(candidate) != DeepDice.top(die):
				die = candidate
	match kind:
		"mar_die":
			_remember_die(target, die)
			var faces: Array = die.get("faces", [])
			for _once in range(mini(amount, faces.size())):
				var at: int = rng.randi_range(0, faces.size() - 1)
				DeepDice.etch(die, at, "blank" if DeepRng.chance(rng, 50.0) else "locked")
			out.dice.append(die.duplicate(true))
		"blank_face":
			## The face it is showing now burns off: blank until the fight is over.
			var rolls: Array = target.get("hand", []).filter(func(r: Dictionary) -> bool: return not bool(r.get("phantom", false)) and str(r.get("kind", "plain")) != "blank" and int(r.get("face", -1)) >= 0)
			rolls = rolls.filter(func(r: Dictionary) -> bool: return pool.any(func(d: Dictionary) -> bool: return str(d.id) == str(r.get("die_id", ""))))
			if rolls.is_empty():
				out.nothing = true
				return out
			var roll: Dictionary = DeepRng.pick(rng, rolls)
			for candidate in pool:
				if str(candidate.id) == str(roll.die_id):
					die = candidate
			_remember_die(target, die)
			DeepDice.etch(die, int(roll.face), "blank")
			out.face = int(roll.face)
			out.dice.append(die.duplicate(true))
		"grind_die":
			if not permanent:
				_remember_die(target, die)
			var faces: Array = die.get("faces", [])
			for _once in range(mini(amount, faces.size())):
				var at: int = rng.randi_range(0, faces.size() - 1)
				if pick == "high":
					## The top face, ground down a point.
					at = 0
					for index in range(faces.size()):
						if int(faces[index].get("value", 0)) > int(faces[at].get("value", 0)):
							at = index
				_grind(die, at)
				if permanent:
					var kept: Dictionary = target.get("fight_dice", {}).get(str(die.id), {})
					if not kept.is_empty():
						_grind(kept.was, at)
			out.permanent = permanent
			out.dice.append(die.duplicate(true))
		"lock_die":
			for roll in target.get("hand", []):
				if str(roll.get("die_id", "")) == str(die.get("id", "")):
					roll.locked = true
			out.dice.append(die.duplicate(true))
		"break_die":
			## Broken for the rest of the fight: it is kept aside, not grown back next turn.
			if permanent:
				_remember_die(target, die)
			if break_die(state, target, str(die.get("id", "")), "broken"):
				out.dice.append(die.duplicate(true))
				out.broken = str(die.get("id", ""))
				if permanent:
					target.broken_dice.pop_back()
					out.permanent = true
		"downgrade_die":
			## Never below a d4: a bowl can be worn down, not emptied out.
			var at_tier: int = DeepDice.TIERS.find(str(die.get("shape", "")))
			if at_tier <= DeepDice.TIERS.find("D4"):
				return out
			_remember_die(target, die)
			DeepOddities.resize(die, -1)
			out.dice.append(die.duplicate(true))
	return out

static func _showing_face(unit: Dictionary, die: Dictionary) -> int:
	## The face this die lies on in the hand, or -1.
	for roll in unit.get("hand", []):
		if str(roll.get("die_id", "")) == str(die.get("id", "")) and not bool(roll.get("phantom", false)):
			return int(roll.get("face", -1))
	return -1

static func _grind(die: Dictionary, at: int) -> void:
	## One face a point lower, never below 1. The die's top follows its faces (`DeepDice.top`);
	## a Phial's floor stays where it is, so a ground Phial's 3 is still no crown.
	var faces: Array = die.get("faces", [])
	if at < 0 or at >= faces.size():
		return
	faces[at].value = maxi(1, int(faces[at].get("value", 1)) - 1)

static func _ratchet_face(die: Dictionary, at: int, step: int) -> void:
	## One face a point higher or lower (never below 1). The top follows the faces, as `_grind`.
	var faces: Array = die.get("faces", [])
	if at < 0 or at >= faces.size():
		return
	faces[at].value = maxi(1, int(faces[at].get("value", 1)) + step)

static func _mosaic(state: Dictionary, unit: Dictionary, effect: Dictionary, rng: RandomNumberGenerator, dry: bool, reactions: Dictionary, socket: int, previous_socket: int) -> Array:
	## Mosaic: as many goes as its amount, each a random one of the table's effects at the
	## stone's Cut, the first 1x and each after `climb` more (1x, 2x, 3x; a Flawless one 1x, 3x,
	## 5x). Everything but Resonance grows with the stone's weight. A forecast draws nothing.
	var out: Array = []
	if dry:
		return out
	var table: Dictionary = effect.get("table", {})
	var keys: Array = DeepRules.MOSAIC_EFFECTS.filter(func(k: String) -> bool: return table.has(k))
	if keys.is_empty():
		return out
	var climb: int = maxi(1, int(effect.get("climb", 1)))
	var weight: float = float(effect.get("weight", 1.0))
	var cut: int = clampi(int(effect.get("cut_step", 0)), 0, DeepPatterns.STEPS - 1)
	for go in range(maxi(0, int(effect.get("amount", 0)))):
		var pick: String = str(keys[rng.randi_range(0, keys.size() - 1)])
		var times: int = 1 + go * climb
		var worth: int = DeepRules.sat_mul(int(table[pick][cut]), times)
		if pick != "resonance":
			worth = DeepRules.sat_floor(float(worth) * weight)
		var each: Dictionary = {"kind": pick, "target": DeepRules.default_target(pick), "amount": worth, "repeat": 1, "procs": 1, "scaled": pick != "resonance", "reactions": reactions}
		var did: Array = [_self_effect(state, unit, each, socket, previous_socket, dry, rng)] if pick == "resonance" else _apply(state, unit, each, rng, "", reactions)
		for result in did:
			result.mosaic = {"go": go + 1, "times": times}
			out.append(result)
		if done(state):
			break
	return out

static func _remember_die(unit: Dictionary, die: Dictionary) -> void:
	## A die as it was before the fight first laid a hand on it, kept to be given back.
	if not unit.has("fight_dice"):
		unit.fight_dice = {}
	var id: String = str(die.get("id", ""))
	if unit.fight_dice.has(id):
		return
	var at: int = 0
	for index in range(unit.get("dice", []).size()):
		if str(unit.dice[index].get("id", "")) == id:
			at = index
	## `grown` is how many sizes a Standing Ovation had already put on it: they come off the copy too.
	unit.fight_dice[id] = {"was": die.duplicate(true), "at": at, "grown": int(unit.get("fight_grown", {}).get(id, 0))}

static func dice_after_fight(unit: Dictionary) -> Array:
	## The bowl a hero walks out of a fight with: every die the fight shrank, blanked, ground
	## or destroyed for the fight is back as it was. What was done for good stays done.
	## A die broken this turn (a Glass die that shattered) would have grown back at the start
	## of the next one, and a fight that ends first does not get to keep it.
	## A Hot Streak's bonus die was only lent for a turn.
	var dice: Array = unit.get("dice", []).filter(func(d: Dictionary) -> bool: return not bool(d.get("bonus", false))).duplicate(true)
	_shrink_grown(unit, dice)
	for entry in unit.get("broken_dice", []):
		dice.insert(clampi(int(entry.get("at", 0)), 0, dice.size()), _regrown_die(unit, entry))
	var kept: Dictionary = unit.get("fight_dice", {})
	## A Standing Ovation's sizes come off again: each die filed down by as many as it grew,
	## keeping its own faces (a die the fight kept a copy of is seen to below).
	var ovation: Dictionary = unit.get("fight_grown", {})
	for die in dice:
		if ovation.has(str(die.get("id", ""))) and not kept.has(str(die.get("id", ""))):
			DeepOddities.resize(die, -int(ovation[str(die.get("id", ""))]))
	var ids: Array = kept.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool: return int(kept[a].get("at", 0)) < int(kept[b].get("at", 0)))
	for id in ids:
		var was: Dictionary = kept[id].get("was", {}).duplicate(true)
		if int(kept[id].get("grown", 0)) > 0:
			DeepOddities.resize(was, -int(kept[id].grown))
		var found: bool = false
		for index in range(dice.size()):
			if str(dice[index].get("id", "")) == str(id):
				dice[index] = was
				found = true
		if not found:
			dice.insert(clampi(int(kept[id].get("at", dice.size())), 0, dice.size()), was)
	return dice

# --- laws --------------------------------------------------------------------------------
##
## A keystone's law is one rule for the whole room (December 8, 2026, docs/RUN_SHAPE.md
## "Keystones and laws"): whatever it does to a player it does to a creature. So each is
## written once, in the one path both sides' blows (`_damage`) or ticks (`_tick`) go through,
## and never asks which side anybody is on. A law reads hits: Spikes, a mirror's return and
## health lost outright (`reactive`, `pure`) are answers and costs, and carry none. Each time a
## law acts it leaves a note on the blow or tick it acted on (`laws`: [{law, unit, amount}]),
## for the screen to hang its effect on.
##   MOMENTUM  a hit that takes health gives whoever landed it Strength, for the fight.
##   ROT       a share of every hit is laid on as Poison instead of landing.
##   HOT_IRON  ("Cinders") a hit Block stops Burns whoever threw it for a share of what was stopped.
##   SEEP      at the end of every turn everyone loses a share of the health they have.
##   SHATTER   a hit that breaks Block lands double what gets past it. (The law, a key in the
##             pack's `laws`; the gem of the same name is a skill and has nothing to do with it.)
##   FINALE    the biggest hit each side lands in its turn lands again, once that side is done.
## Inside one hit they go in this order: Rot sets its share aside; the rest meets Block; if that
## breaks the Block, what gets through is doubled; Cinders burns for a share of what the Block
## stopped; Momentum if health was lost. Finale's echo is a hit like any other and carries them all.

static func law(state: Dictionary, key: String) -> bool:
	## Whether this law binds the fight.
	var laws: Variant = state.get("laws", null)
	return laws is Array and laws.has(key)

static func _law_note(out: Dictionary, key: String, unit: Dictionary, amount: int, more: Dictionary = {}) -> void:
	## What a law just did, written onto the blow or the tick it did it to: who it touched
	## and how much.
	var note: Dictionary = {"law": key, "unit": str(unit.get("id", "")), "amount": amount}
	note.merge(more, true)
	if not out.get("laws", null) is Array:
		out.laws = []
	out.laws.append(note)

static func _takes_poison(target: Dictionary) -> bool:
	## Whether Poison can be laid on it at all (`_apply_one` turns it away from the immune).
	if str(target.get("gimmick", "")) == "poison_immune":
		return false
	return not (str(target.get("side", "")) == "enemy" and DeepCreatures.has_trait(target, "poison_immune"))

static func _seep_tick(state: Dictionary, unit: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	## Seep, the Tide Keystone's law: a share of the health this unit has left, lost outright.
	## Rounded down, so it never takes the last point (nor anything from 4 health or less at a
	## fifth). No Block soaks it and it is nobody's blow.
	var pct: int = clampi(DeepContent.law_number("SEEP", "pct", 20), 0, 99)
	var loss: int = DeepRules.sat_muldiv(maxi(0, int(unit.hp)), pct, 100)
	if loss <= 0:
		return {}
	unit.hp = int(unit.hp) - loss
	if str(unit.get("side", "")) == "player":
		tally_add(unit, "taken", loss)
	var tick: Dictionary = {"unit": str(unit.id), "kind": "seep", "amount": loss, "hp_after": unit.hp}
	_law_note(tick, "SEEP", unit, loss)
	_tick_wound(state, unit, tick, rng)
	return tick

static func _finale_note(state: Dictionary, source: Dictionary, target: Dictionary, amount: int, size: int, piercing: bool) -> void:
	## Finale's book: the biggest hit each side has landed this turn, the first of them on a tie.
	## A hit's size is what it did, as the rest of the fight counts a hit (`_note_result`): the
	## Block it struck and the health it took. `amount` is what was thrown, before Block, for the
	## echo to throw again; the gem it came from goes with it, so the echo is that gem's too.
	var side: String = str(source.get("side", ""))
	if size <= 0 or not side in ["player", "enemy"]:
		return
	if not state.get("finale", null) is Dictionary:
		state.finale = {}
	var held: Variant = state.finale.get(side, null)
	if held is Dictionary and int(held.get("turn", -1)) == int(state.get("turn", 0)) and int(held.get("size", 0)) >= size:
		return
	var entry: Dictionary = {"turn": int(state.get("turn", 0)), "source": str(source.get("id", "")), "target": str(target.get("id", "")), "amount": amount, "size": size}
	if piercing:
		entry.piercing = true
	if source.get("firing_colors", null) is Array:
		entry.colors = source.firing_colors.duplicate()
	if source.get("firing_stone", null) is Dictionary:
		entry.stone = source.firing_stone.duplicate(true)
	state.finale[side] = entry

static func _finale(state: Dictionary, side: String, rng: RandomNumberGenerator) -> Dictionary:
	## Finale, the Crown Keystone's law: once a side is done with its turn (every delver's rail,
	## or every creature's action), the biggest hit that side landed lands once more. One echo a
	## side, never one a unit, and it comes after the turn it echoes, so nothing is given away
	## early. The echo is a hit by the same attacker for what was thrown the first time: it meets
	## Block anew and carries the other laws like any hit, but is never itself counted for a
	## Finale. It goes at whoever the hit landed on if they still stand; otherwise where a
	## replayed gem would go (the creature its owner aims at, else the row's first), or for a
	## creature the first delver standing. Returns the event, or {} when there is nothing to echo.
	var held: Variant = state.get("finale", null)
	var best: Variant = held.get(side, null) if held is Dictionary else null
	if held is Dictionary:
		held.erase(side)
	if not law(state, "FINALE") or not best is Dictionary or int(best.get("turn", -1)) != int(state.get("turn", 0)):
		return {}
	var source: Dictionary = player(state, str(best.get("source", ""))) if side == "player" else enemy(state, str(best.get("source", "")))
	if source.is_empty() or int(source.get("hp", 0)) <= 0 or bool(source.get("downed", false)):
		return {}
	var target: Dictionary = enemy(state, str(best.get("target", ""))) if side == "player" else player(state, str(best.get("target", "")))
	if target.is_empty() or int(target.get("hp", 0)) <= 0 or bool(target.get("downed", false)) or bool(target.get("burrowed", false)):
		var others: Array = _targets(state, source, "enemy" if side == "player" else "hero")
		target = others[0] if not others.is_empty() else {}
	if target.is_empty():
		return {}
	## The gem the hit came from fires it again: its colors, its tally, its kills.
	if best.get("colors", null) is Array:
		source.firing_colors = best.colors.duplicate()
	if best.get("stone", null) is Dictionary:
		source.firing_stone = best.stone.duplicate(true)
	state.echoing = true
	var hit: Dictionary = _damage(state, source, target, int(best.get("amount", 0)), rng, true, {}, false, bool(best.get("piercing", false)))
	state.erase("echoing")
	source.erase("firing_colors")
	source.erase("firing_stone")
	source.erase("firing_hit")
	## A Mark the echo landed on is spent by it, as by any gem or move.
	_settle_marks(state)
	hit.kind = "damage"
	hit.target = str(target.id)
	hit.amount = int(best.get("amount", 0))
	_law_note(hit, "FINALE", source, DeepRules.sat_add(int(hit.get("absorbed", 0)), int(hit.get("hp_loss", 0))), {"target": str(target.id), "thrown": int(best.get("amount", 0))})
	return _event(state, "finale", {"law": "FINALE", "side": side, "unit": str(source.id), "target": str(target.id), "amount": int(best.get("amount", 0)),
		"echoes": int(best.get("size", 0)), "stone_id": str(best.get("stone", {}).get("stone_id", "")) if best.get("stone", null) is Dictionary else "", "hit": hit})

static func _damage(state: Dictionary, source: Dictionary, target: Dictionary, amount: int, rng: RandomNumberGenerator, settle: bool = true, reactions: Dictionary = {}, reactive: bool = false, piercing: bool = false, pure: bool = false) -> Dictionary:
	## `pure`: health lost rather than a blow (`lose_hp`): nothing below swells or shrinks it,
	## not Enrage, a Curse either side or a Mark (which it leaves standing), and it is no hit
	## for a Riposte. Pass `piercing` with it so no block soaks it either.
	var raw: int = maxi(0, amount)
	## Enrage hardens a creature's own blows, not what its Spikes or a mirror send back.
	if str(source.get("side", "")) == "enemy" and not reactive and not pure:
		var enraged_on: int = enrage_turn(state)
		if int(state.turn) >= enraged_on:
			raw = DeepRules.sat_add(raw, enrage_step(state) * (int(state.turn) - enraged_on + 1))
	if not pure:
		raw = DeepRules.outgoing_damage(raw, source.get("statuses", {}))
	var curse: int = 0 if pure else clampi(int(target.statuses.get("curse", 0)), 0, DeepRules.CURSE_MAX_STACKS)
	var marked: int = int(target.statuses.get("marked", 0)) if not reactive and not pure and amount > 0 else 0
	raw = DeepRules.sat_scale(raw, 100 + DeepRules.CURSE_PERCENT * curse, 100 + 25 * marked, 10000)
	## Marked is spent by the whole gem (or Birthstone, or creature's move) that lands on it,
	## not by its first blow: every blow of a Thousand Cuts takes the mark. The marks come off
	## once that gem is done (`_settle_marks`).
	if marked > 0:
		target.mark_spent = true
	var out: Dictionary = {"raw": raw}
	## A Mirror a delver holds up: the next blow a creature lands is split, its share sent
	## straight back at whoever threw it and the rest landing as it would.
	if str(target.get("side", "")) == "player" and str(source.get("side", "")) == "enemy" and not reactive and raw > 0 and int(target.statuses.get("reflect", 0)) > 0:
		var pct: int = clampi(int(target.statuses.get("reflect_pct", 50)), 0, 100)
		target.statuses.reflect = int(target.statuses.reflect) - 1
		if int(target.statuses.reflect) <= 0:
			target.statuses.erase("reflect")
			target.statuses.erase("reflect_pct")
		var sent: int = DeepRules.sat_muldiv(raw, pct, 100)
		if sent > 0:
			var back: Dictionary = _damage(state, target, source, sent, rng, false, {}, true)
			back.target = str(source.id)
			back.kind = "damage"
			out.reflected = back
			out.reflected_amount = sent
			raw -= sent
			out.raw = raw
	var is_enemy_target: bool = str(target.get("side", "")) == "enemy"
	## Down on its last point (`_stand`): nothing takes that until it has got back up.
	if is_enemy_target and bool(target.get("fallen", false)):
		out.merge({"absorbed": 0, "hp_loss": 0, "hp_after": int(target.hp), "block_after": int(target.block), "standing": true}, true)
		if settle:
			_check_outcome(state)
		return out
	if is_enemy_target and str(source.get("side", "")) == "player" and not reactive:
		## A mirror held up: the next blow on it goes straight back at whoever threw it.
		if int(target.get("mirror", 0)) > 0 and raw > 0:
			target.mirror = int(target.mirror) - 1
			var back: Dictionary = _damage(state, target, source, raw, rng, false, {}, true)
			back.target = str(source.id)
			back.kind = "damage"
			out.merge({"absorbed": 0, "hp_loss": 0, "hp_after": target.hp, "block_after": target.block, "mirrored": back}, true)
			if settle:
				_check_outcome(state)
			return out
		## A color it is drinking does it no harm.
		var colors: Array = source.get("firing_colors", [])
		for color in target.get("absorb", []):
			if colors.has(color):
				out.merge({"absorbed": 0, "hp_loss": 0, "hp_after": target.hp, "block_after": target.block, "drunk": str(color)}, true)
				if settle:
					_check_outcome(state)
				return out
		## Its escorts stand between it and the blow.
		var shielding: int = DeepCreatures.trait_value(target, "shielded_by_escorts", 0)
		if shielding > 0 and target.get("escorts", []).any(func(id: Variant) -> bool: return int(enemy(state, str(id)).get("hp", 0)) > 0):
			raw = raw * (100 - shielding) / 100
			out.shielded = true
			out.raw = raw
	## Gathering a blow: it keeps count of everything dealt to it, and takes only part of it.
	if is_enemy_target and not target.get("charging", {}).is_empty() and raw > 0:
		var charging: Dictionary = target.charging
		if bool(charging.get("store", false)):
			charging.stored = DeepRules.sat_add(int(charging.get("stored", 0)), raw)
		var guard: int = int(charging.get("guard_pct", 0))
		if guard > 0:
			raw = raw * (100 - clampi(guard, 0, 100)) / 100
			out.guarded = true
			out.raw = raw
	## Rot, the Root Keystone's law: a share of every hit is laid on as Poison instead, whoever
	## throws it and whoever takes it. The share comes off the blow as it would have landed
	## (after Enrage, Curse and a Mark), so Block meets only the rest; the Poison is laid once
	## the blow has landed (below). Nothing is held back from a target Poison cannot touch.
	var rot: int = 0
	if law(state, "ROT") and not reactive and not pure and raw > 0 and _takes_poison(target):
		rot = raw / maxi(1, DeepContent.law_number("ROT", "share", 3))
		raw -= rot
		out.raw = raw
	## Deep in the Rift a share of a creature's own blow gets past Block (`chip_pct`): Block
	## takes only the rest. Not a blow sent back, nor health lost outright.
	var blockable: int = raw
	var chip: int = int(state.get("chip_pct", 0))
	if chip > 0 and not is_enemy_target and str(source.get("side", "")) == "enemy" and not reactive and not pure:
		blockable = raw - DeepRules.sat_muldiv(raw, clampi(chip, 0, 100), 100)
		out.chipped = raw - blockable
	var absorbed: int = 0 if piercing else mini(int(target.block), blockable)
	target.block = int(target.block) - absorbed
	if absorbed > 0 and int(target.block) <= 0:
		_block_broken(state, target)
	## A Flawless Gilded Armor: every blow its owner's Block stops this turn pays.
	if absorbed > 0 and not reactive and int(target.get("gilded_pay", 0)) > 0 and str(source.get("side", "")) == "enemy":
		target.gold = DeepRules.sat_add(int(target.get("gold", 0)), int(target.gilded_pay))
		out.gilded_paid = int(target.gilded_pay)
		_flawless_note(state, target, str(target.get("gilded_stone", "")), "gilded")
	## Shatter, the Prism Keystone's law (the gem that was called Shatter is Fissure since December 9, 2026): a hit that breaks Block,
	## taking it from something to nothing, lands double what gets past it. A hit into no Block
	## breaks nothing; one the Block stops, chips or exactly meets has nothing getting past.
	if law(state, "SHATTER") and not reactive and not pure and absorbed > 0 and int(target.block) <= 0 and raw > absorbed:
		var more: int = DeepRules.sat_mul(raw - absorbed, maxi(1, DeepContent.law_number("SHATTER", "times", 2)) - 1)
		if more > 0:
			raw = DeepRules.sat_add(raw, more)
			out.raw = raw
			_law_note(out, "SHATTER", target, more, {"by": str(source.get("id", ""))})
	var loss: int = mini(int(target.hp), raw - absorbed)
	## Sturdy: no single blow takes more than its share of the creature's health.
	if is_enemy_target:
		var sturdy: int = DeepCreatures.trait_value(target, "sturdy", 0)
		if sturdy > 0:
			var cap: int = maxi(1, int(ceil(float(target.max_hp) * float(sturdy) / 100.0)))
			if loss > cap:
				out.capped = loss - cap
				loss = cap
	target.hp = int(target.hp) - loss
	var rescued: int = _lifeline(target)
	out.merge({"absorbed": absorbed, "hp_loss": loss, "hp_after": target.hp, "block_after": target.block}, true)
	if not reactive:
		_note_result(source, target, "damage", DeepRules.sat_add(absorbed, loss))
	## Finale keeps the biggest hit each side has landed this turn (`_finale` lands it again).
	if not reactive and not pure and law(state, "FINALE") and not bool(state.get("echoing", false)):
		_finale_note(state, source, target, amount, DeepRules.sat_add(absorbed, loss), piercing)
	if piercing:
		out.piercing = true
	if rescued > 0:
		out.lifeline = rescued
	if marked > 0:
		out.marked_spent = marked
	if not is_enemy_target:
		_note_hurt(state, source, target, out, reactive, pure)
	if str(target.get("side", "")) == "player":
		target.block_lost_accum = int(target.get("block_lost_accum", 0)) + absorbed
		tally_add(target, "taken", loss)
		tally_add(target, "blocked", absorbed)
		if bool(target.get("is_pet", false)) and loss > 0:
			target.hits = int(target.get("hits", 0)) + 1
		if int(target.hp) <= 0:
			target.downed = true
			target.block = 0
			out.downed = true
			if bool(target.get("is_pet", false)):
				target.fell = true
				out.pet_fell = true
			tally_add(target, "downs", 1)
		## A thief takes with every hit that draws blood: three pyrite, or three times that
		## for a Gilded one.
		var thieving: int = DeepCreatures.trait_value(source, "steal_gold", 0) if str(source.get("side", "")) == "enemy" else 0
		if thieving > 0 and loss > 0:
			var stolen: int = mini(3 * thieving, int(target.get("gold", 0)))
			target.gold = int(target.gold) - stolen
			source.stolen_gold = int(source.get("stolen_gold", 0)) + stolen
			out.stolen = stolen
		## Leeching (owner, November 18, 2026): it heals for the health its blows take, weighed
		## the way its own health is (a blow's weight taken off, its health's put on).
		if loss > 0 and not reactive and str(source.get("side", "")) == "enemy" and int(source.get("hp", 0)) > 0 and DeepCreatures.has_trait(source, "leeching"):
			var fed: int = _heal(source, maxi(1, DeepRules.sat_muldiv(loss, DeepCreatures.health_pct(source), maxi(1, DeepCreatures.damage_pct(source)))))
			if fed > 0:
				out.leeched = {"unit": str(source.id), "amount": fed, "hp_after": int(source.hp)}
	else:
		source.dealt = DeepRules.sat_add(int(source.get("dealt", 0)), loss)
		tally_add(source, "damage", loss)
		tally_add(source, "overkill", maxi(0, raw - loss))
		if not reactive:
			gem_tally(source, "damage", loss)
			if source.has("firing_stone"):
				source.firing_hit = DeepRules.sat_add(int(source.get("firing_hit", 0)), loss)
		if str(source.get("side", "")) == "player" and not reactive:
			## What this turn did to it, and who did it: read back by the creatures that
			## answer their hardest hit, their worst color or the hand that hurt them most.
			target.hurt_by[str(source.id)] = DeepRules.sat_add(int(target.get("hurt_by", {}).get(str(source.id), 0)), loss)
			for color in source.get("firing_colors", []):
				target.hurt_by_color[str(color)] = DeepRules.sat_add(int(target.get("hurt_by_color", {}).get(str(color), 0)), loss)
			if loss > int(target.get("biggest_hit", 0)):
				target.biggest_hit = loss
				var firing: Dictionary = source.get("firing_stone", {})
				if not firing.is_empty():
					target.hardest_gem = {"unit": str(source.id), "socket": int(firing.get("socket", -1)), "stone_id": str(firing.get("stone_id", ""))}
		if str(source.get("side", "")) == "player" and str(source.get("passive", {}).get("kind", "")) == "block_per_hit" and raw > 0 and not pure:
			## Riposte: every hit the Rogue lands raises block worth half her Resonance, and
			## at least 1 (owner, November 13, 2026: it was the whole Resonance).
			var parry: int = maxi(1, int(source.get("resonance", 0)) / 2)
			source.block = DeepRules.sat_add(int(source.block), parry)
			out.riposte = parry
		if DeepCreatures.has_trait(target, "cloud_socket") and loss > 0:
			for unit in state.players:
				unit.clouded = []
			out.uncloud = true
		## A Clouder's fog lifts off every rail the moment someone draws its blood, and a Star
		## Leech lets go of the gem of whoever hits it.
		if loss > 0 and str(source.get("side", "")) == "player":
			var lifted: Array = []
			for unit in state.players:
				var kept: Array = []
				for fog in unit.get("fog", []):
					if str(fog.get("by", "")) == str(target.id):
						unit.clouded.erase(int(fog.socket))
						lifted.append({"unit": str(unit.id), "socket": int(fog.socket)})
					else:
						kept.append(fog)
				unit.fog = kept
			if not lifted.is_empty():
				out.fog_lifted = lifted
			if source.get("clung", null) is Dictionary and str(source.clung.get("by", "")) == str(target.id):
				out.unclung = {"unit": str(source.id), "stone_id": str(source.clung.get("stone_id", ""))}
				source.erase("clung")
		if loss > 0:
			## Its claw opens the moment it is hurt.
			var freed: Array = _release_grip(state, target)
			if not freed.is_empty():
				out.released = freed
			var cut: int = _cut_heads(target, loss)
			if cut > 0:
				out.heads_cut = cut
				out.heads = target.dice.size()
		if not reactive and DeepCreatures.has_trait(target, "reflect_zero_resonance") and loss > 0 and int(source.get("resonance", 0)) <= 1 and str(source.get("side", "")) == "player":
			var back: int = loss / 2
			var reflections: Array = []
			for victim in living(state.players):
				var hit: Dictionary = _damage(state, target, victim, back, rng, false, {}, true)
				hit.target = str(victim.id)
				hit.kind = "damage"
				reflections.append(hit)
			out.reflections = reflections
		## Refracting: part of every blow it takes goes back at the whole party.
		var reflect: int = int(target.get("reflect", 0))
		if not reactive and reflect > 0 and loss > 0 and str(source.get("side", "")) == "player":
			var back: int = loss * reflect / 100
			if back > 0:
				var thrown: Array = out.get("reflections", [])
				## A mirror held up sends it at whoever threw the blow; a refraction at everyone.
				var victims: Array = [source] if bool(target.get("reflect_thrower", false)) else living(state.players)
				for victim in victims:
					var hit: Dictionary = _damage(state, target, victim, back, rng, false, {}, true)
					hit.target = str(victim.id)
					hit.kind = "damage"
					thrown.append(hit)
				out.reflections = thrown

		## It splits, room allowing: a fight never holds more than `max_creatures` standing.
		if DeepCreatures.has_trait(target, "split_on_big_hit") and int(target.hp) > 0 and loss * 100 >= int(target.max_hp) * 40 and living(state.enemies).size() < max_creatures():
			var half: int = maxi(1, int(target.hp) / 2)
			target.hp = half
			var twin: Dictionary = target.duplicate(true)
			twin.id = "%s_split%d" % [str(target.id), state.enemies.size()]
			twin.hp = half
			twin.max_hp = half
			## Met when the fight ends, like a creature called in (DeepBestiary.settled).
			twin.split_from = str(target.id)
			DeepCreatures.prepare(twin)
			for index in range(twin.dice.size()):
				twin.dice[index].id = "%s_d%d" % [str(twin.id), index]
			twin.statuses = {}
			twin.skip_streak = 0
			twin.clouded_move = -1
			## What it holds stays with the original: a split never doubles a stolen gem or purse.
			twin.held_gems = []
			twin.stolen_gold = 0
			twin.charging = {}
			## Nor does it carry the original's bars: the half that splits off dies once.
			twin.rises = []
			twin.bars = 1
			twin.bar = 1
			twin.bars_shown = false
			state.enemies.insert(state.enemies.find(target) + 1, twin)
			out.split = twin.id
		if _rise_again(target):
			out.risen = true
			out.hp_after = target.hp
		if _stand(state, target):
			out.fell = true
			out.hp_after = target.hp
			## The point it keeps was not taken: what the blow says it took and where it left
			## the bar add up to where the bar was.
			out.hp_loss = maxi(0, int(out.get("hp_loss", 0)) - 1)
		if int(target.hp) > 0:
			var crossed: Array = _thresholds(state, target, rng)
			if not crossed.is_empty():
				out.thresholds = crossed
		if int(target.hp) <= 0:
			out.killed = true
			_blood_feeds(state, target)
			## A Flawless Hone counts what it has killed, for the run.
			var killing: Dictionary = source.get("firing_stone", {})
			if not reactive and not killing.is_empty():
				var counts: Dictionary = source.get("run_counts", {})
				var kills_key: String = str(killing.get("stone_id", "")) + ":kills"
				counts[kills_key] = int(counts.get(kills_key, 0)) + 1
				source.run_counts = counts
				if bool(killing.get("note_kills", false)):
					_flawless_note(state, source, str(killing.get("stone_id", "")), "kill")
			if int(target.get("stolen_gold", 0)) > 0 and str(source.get("side", "")) == "player":
				source.gold = int(source.get("gold", 0)) + int(target.stolen_gold)
				out.recovered_gold = int(target.stolen_gold)
				target.stolen_gold = 0
			out.merge(_on_enemy_death(state, target, source, rng), true)
	## An Arsenic: every hit that gets past block leaves Poison behind. Health lost (`pure`) is
	## no hit: no Poison rides it, no Acid Armour or Spikes answers it.
	var venom: int = int(source.get("statuses", {}).get("envenom", 0))
	## A Flawless Arsenic's owner's Spikes and reflected blows carry it too.
	var thorned: bool = reactive and not str(source.get("envenom_thorns", "")).is_empty()
	if (not reactive or thorned) and not pure and venom > 0 and int(out.get("hp_loss", 0)) > 0 and is_enemy_target and int(target.hp) > 0 and str(source.get("side", "")) == "player":
		out.envenom = _apply_one(state, source, target, "poison", venom, {}, rng, reactions)
		if thorned:
			_flawless_note(state, source, str(source.envenom_thorns), "thorns")
	## Acid Armour: whoever hits it takes Poison for it. A stack for every hit is already the
	## price of a rail of many hits, so these are plain stacks (balance review C1, December 14,
	## 2026): they tick for their number, never weighed by the place as a creature's blows are.
	var acid: int = DeepCreatures.trait_value(target, "acid_armour", 0) if is_enemy_target else 0
	if not reactive and not pure and amount > 0 and acid > 0 and str(source.get("side", "")) == "player" and int(source.get("hp", 0)) > 0:
		out.acid = _apply_one(state, target, source, "poison", acid, {"plain": true}, rng, reactions)
	## A Bramble's Thorns, a delver's Acid Armour: every hit a creature lands on its owner, blocked
	## or not, leaves that much Poison on the creature.
	var thorns: int = int(target.get("statuses", {}).get("thorns", 0)) if str(target.get("side", "")) == "player" else 0
	if not reactive and not pure and amount > 0 and thorns > 0 and str(source.get("side", "")) == "enemy" and int(source.get("hp", 0)) > 0:
		out.thorns = _apply_one(state, target, source, "poison", thorns, {}, rng, reactions)
	## Jagged (W4, November 13, 2026): every blow it takes costs whoever threw it health, so a
	## rail of many small hits pays for each of them. Health lost, as Backlash is: no block
	## stops it (so no Riposte block either), and it never takes the last point.
	var jag: int = DeepCreatures.trait_value(target, "jagged", 0) if is_enemy_target else 0
	if not reactive and not pure and amount > 0 and jag > 0 and str(source.get("side", "")) == "player" and int(source.get("hp", 0)) > 1:
		var cut: int = mini(int(source.hp) - 1, jag)
		source.hp = int(source.hp) - cut
		tally_add(source, "taken", cut)
		out.jagged = {"unit": str(source.id), "amount": cut, "hp_after": int(source.hp), "by": str(target.id)}
	## Wrathful (owner, November 18, 2026): every blow it takes gives it Strength for the fight.
	var wrath: int = DeepCreatures.trait_value(target, "wrathful", 0) if is_enemy_target else 0
	if not reactive and not pure and amount > 0 and wrath > 0 and str(source.get("side", "")) == "player" and int(target.hp) > 0:
		target.statuses.strength = mini(99, int(target.statuses.get("strength", 0)) + wrath)
		out.wrath = {"unit": str(target.id), "amount": wrath, "strength": int(target.statuses.strength)}
	## The laws (see `law`), after everything the blow itself did. Rot's share goes on as Poison:
	## a Ward turns it away as it would any Poison, and it is no creature's own stack (the blow
	## it came off already carried the creature's weight; `plain`).
	if rot > 0 and int(target.hp) > 0:
		var laid: Dictionary = _apply_one(state, source, target, "poison", rot, {"plain": true}, rng, reactions)
		_law_note(out, "ROT", target, rot, {"by": str(source.get("id", "")), "warded": bool(laid.get("warded", false)), "poison": int(target.statuses.get("poison", 0))})
	## Brand (HOT_IRON), the Flame Keystone's law: a hit Block stops, in whole or in part, Burns
	## whoever threw it for a share of what was stopped.
	if law(state, "HOT_IRON") and not reactive and not pure and absorbed > 0 and int(source.get("hp", 0)) > 0 and source.get("statuses", null) is Dictionary:
		var branded: int = absorbed / maxi(1, DeepContent.law_number("HOT_IRON", "share", 3))
		if branded > 0:
			var seared: Dictionary = _apply_one(state, target, source, "burn", branded, {"plain": true}, rng, reactions)
			_law_note(out, "HOT_IRON", source, branded, {"by": str(target.get("id", "")), "warded": bool(seared.get("warded", false)), "burn": int(source.statuses.get("burn", 0))})
	## Momentum, the Drill Keystone's law: a hit that gets past Block (it took health) gives
	## whoever landed it Strength, for the fight. A blow that lands on several gives it for each.
	if law(state, "MOMENTUM") and not reactive and not pure and loss > 0 and int(source.get("hp", 0)) > 0 and source.get("statuses", null) is Dictionary:
		var gain: int = maxi(0, DeepContent.law_number("MOMENTUM", "strength", 1))
		source.statuses.strength = mini(99, int(source.statuses.get("strength", 0)) + gain)
		_law_note(out, "MOMENTUM", source, gain, {"strength": int(source.statuses.strength)})
	var spikes: int = int(target.statuses.get("spikes", 0))
	if not reactive and not pure and amount > 0 and spikes > 0 and not reactions.has(str(target.id)) and int(source.get("hp", 0)) > 0:
		reactions[str(target.id)] = true
		var retaliation: Dictionary = _damage(state, target, source, spikes, rng, false, {}, true)
		retaliation.target = str(source.id)
		retaliation.kind = "damage"
		out.spikes = retaliation
	if settle:
		_check_outcome(state)
	return out

static func _bleed(unit: Dictionary, loss: int) -> bool:
	## Blood a player pays for their own gem (a Bruise, a Bloodletting's price): soaked by no
	## block, and it can take the last of it. A Lifeline still catches them; otherwise they are
	## down, as a blow would leave them, and the fight's outcome is read as the gem settles.
	## True when it took them down.
	if loss <= 0 or bool(unit.get("downed", false)):
		return false
	unit.hp = maxi(0, int(unit.hp) - loss)
	if int(unit.hp) > 0:
		return false
	_lifeline(unit)
	if int(unit.hp) > 0:
		return false
	unit.downed = true
	unit.block = 0
	if str(unit.get("side", "")) == "player":
		tally_add(unit, "downs", 1)
	return true

static func _lifeline(unit: Dictionary) -> int:
	var stacks: int = int(unit.statuses.get("lifeline", 0))
	if int(unit.hp) > 0 or stacks <= 0:
		return 0
	unit.statuses.erase("lifeline")
	unit.lifeline_used = true
	unit.hp = mini(int(unit.max_hp), stacks)
	unit.downed = false
	unit.block = int(unit.get("block", 0)) + int(unit.statuses.get("lifeline_block", 0))
	unit.statuses.erase("lifeline_block")
	return int(unit.hp)

static func _heal(target: Dictionary, amount: int) -> int:
	if bool(target.get("downed", false)) or int(target.hp) <= 0:
		return 0
	amount = _heal_received(target, amount)
	var before: int = int(target.hp)
	target.hp = mini(int(target.max_hp), DeepRules.sat_add(before, maxi(0, amount)))
	return int(target.hp) - before

static func _heal_received(target: Dictionary, amount: int) -> int:
	## How much of a heal reaches its target before full health stops it.
	## Festering: what would heal only half does.
	if int(target.get("statuses", {}).get("festering", 0)) > 0:
		amount = maxi(0, amount) / 2
	## Festering Air: a Hazard tier cuts every heal a lapidary receives, all run long.
	var cut: int = int(target.get("run_mods", {}).get("heal_cut", 0))
	if cut > 0:
		amount = maxi(0, amount) * (100 - cut) / 100
	return maxi(0, amount)

static func _on_enemy_death(state: Dictionary, dead: Dictionary, killer: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## What a creature leaves behind: the turn it fell on (for whatever might grow it back),
	## the gems it was holding, a raw stone for a Hoard Mimic's killer, and the moves that
	## waited for this (a Puffball's burst), fired with the dead creature as their source.
	var out: Dictionary = {}
	dead.death_turn = int(state.turn)
	_note_kill(dead, killer)
	## How many have fallen this turn, for a Placer.
	state.turn_kills = int(state.get("turn_kills", 0)) + 1
	## A Flawless Confluence: the Poison on it goes to every other creature, each the whole of it.
	if not str(dead.get("plague", "")).is_empty():
		var thrower: Dictionary = player(state, str(dead.plague))
		var plagued: int = int(dead.get("poison_at_tick", dead.statuses.get("poison", 0)))
		if plagued > 0 and not thrower.is_empty():
			var spread: Array = []
			for other in living(state.enemies):
				spread.append(_apply_one(state, thrower, other, "poison", plagued, {}, rng))
			if not spread.is_empty():
				out.plague = spread
				_flawless_note(state, thrower, str(dead.get("plague_stone", "")), "plague")
		dead.erase("plague")
	var returned: Array = _return_gems(state, dead)
	if not returned.is_empty():
		out.returned_gems = returned
	var freed: Array = _release_grip(state, dead)
	if not freed.is_empty():
		out.released = freed
	if DeepCreatures.has_trait(dead, "drops_stone") and str(killer.get("side", "")) == "player":
		killer.raw_drops = int(killer.get("raw_drops", 0)) + 1
		out.raw_drop = true
	var burst: Array = []
	for move in DeepCreatures.death_moves(dead):
		var trig: Dictionary = {"active": true, "dice": [], "kind": "on_death", "value": 0, "count": 0}
		var resolved: Dictionary = DeepCreatures.resolved_move(dead, state, move, -1, trig, false, -1)
		var results: Array = []
		var reactions: Dictionary = {}
		for effect in resolved.effects:
			results.append_array(_apply(state, dead, effect, rng, "", reactions))
		burst.append({"move": str(move.get("name", "")), "effects": results})
	if not burst.is_empty():
		out.deathburst = burst
	if bool(dead.get("warden", false)):
		var routed: Array = _rout(state, dead, killer)
		if not routed.is_empty():
			out.routed = routed
			## What the brood was holding goes back as the boss's own does.
			for entry in routed:
				if entry.has("returned_gems"):
					out.returned_gems = out.get("returned_gems", []) + entry.returned_gems
				if entry.has("released"):
					out.released = out.get("released", []) + entry.released
	return out

static func _rout(state: Dictionary, boss: Dictionary, killer: Dictionary) -> Array:
	## A Warden's brood does not fight on without it: what it called into the fight, the
	## escorts it walked in with, and whatever those called in turn run off into the dark the
	## moment it falls, so the fight ends on the boss and not on its rats. A creature that came
	## in on its own (a Hazard's escort, a second boss) stays and fights. A thief among them
	## drops what it took for whoever landed the killing blow, as that blow would have made it.
	var brood: Dictionary = {str(boss.get("id", "")): true}
	var routed: Array = []
	var grew: bool = true
	while grew:
		grew = false
		for foe in state.get("enemies", []):
			var id: String = str(foe.get("id", ""))
			if brood.has(id) or bool(foe.get("warden", false)):
				continue
			if not brood.has(str(foe.get("summoned_by", ""))) and not brood.has(str(foe.get("escort_of", ""))):
				continue
			brood[id] = true
			grew = true
			if int(foe.get("hp", 0)) <= 0:
				continue
			var entry: Dictionary = {"unit": id, "hp": int(foe.hp)}
			if int(foe.get("stolen_gold", 0)) > 0 and str(killer.get("side", "")) == "player":
				killer.gold = int(killer.get("gold", 0)) + int(foe.stolen_gold)
				entry.recovered_gold = int(foe.stolen_gold)
				foe.stolen_gold = 0
			entry.stolen = int(foe.get("stolen_gold", 0))
			foe.fled = true
			foe.hp = 0
			var returned: Array = _return_gems(state, foe)
			if not returned.is_empty():
				entry.returned_gems = returned
			var freed: Array = _release_grip(state, foe)
			if not freed.is_empty():
				entry.released = freed
			routed.append(entry)
	return routed

# --- creatures ---------------------------------------------------------------------------

static func _enemy_act(state: Dictionary, foe: Dictionary, move: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var results: Array = []
	var reactions: Dictionary = {}
	## The move its blows land as, for the party's side to remember what hit them (`_note_hurt`).
	foe.blow_name = str(move.get("move", ""))
	for effect in move.get("effects", []):
		results.append_array(_apply(state, foe, effect, rng, "", reactions))
		if done(state):
			break
	_settle_marks(state)
	foe.beat = "impact"
	if int(move.index) >= 0 and int(move.index) < foe.move_states.size():
		foe.move_states[int(move.index)] = "used" if bool(move.get("combo", false)) else "resolved"
	## A blow that block took part of is counted at the health bar, and the step waits for it.
	var soaked: bool = results.any(func(r: Dictionary) -> bool:
		return str(r.get("kind", "")) == "damage" and int(r.get("absorbed", 0)) > 0 and not player(state, str(r.get("target", ""))).is_empty())
	return _event(state, "enemy_move", {"unit": foe.id, "move": str(move.get("move", "")), "index": int(move.index),
		"anim": str(move.get("anim", "")), "mark": str(move.get("mark", "")), "move_kind": str(move.get("move_kind", "")),
		"effects": results, "dice": move.get("dice", []), "burrowed": bool(foe.get("burrowed", false)), "release": bool(move.get("release", false)),
		"pace": count_pace(state), "duration": BASE_DURATION.enemy_move + (SOAK_SPAN * count_pace(state) if soaked else 0.0)})

static func _thresholds(state: Dictionary, foe: Dictionary, rng: RandomNumberGenerator) -> Array:
	## The moves that wait for its health to fall: each fires once, the moment its health first
	## reaches its share, with the creature as its source (the Hollow Crown calling its magpies).
	var out: Array = []
	if str(foe.get("side", "")) != "enemy" or int(foe.get("hp", 0)) <= 0:
		return out
	for called in DeepCreatures.moves_called(foe, "hp_below"):
		var move: Dictionary = called.move
		var name: String = str(move.get("name", ""))
		if foe.get("used_once", []).has(name) or int(foe.hp) * 100 > int(foe.max_hp) * int(move.get("trigger", {}).get("amount", 0)):
			continue
		foe.used_once.append(name)
		var trig: Dictionary = {"active": true, "dice": [], "kind": "hp_below", "value": 0, "count": 0}
		var resolved: Dictionary = DeepCreatures.resolved_move(foe, state, move, int(called.index), trig, false, -1)
		var results: Array = []
		var reactions: Dictionary = {}
		for effect in resolved.effects:
			results.append_array(_apply(state, foe, effect, rng, "", reactions))
		_settle_marks(state)
		out.append({"move": name, "unit": str(foe.id), "effects": results})
	if not out.is_empty() and not bool(foe.get("acting", false)):
		DeepCreatures.prepare(foe)
	return out

static func _settle_marks(state: Dictionary) -> void:
	## Marks spent by the gem, Birthstone or move that just finished come off now, so every
	## blow of it took them and the next thing to land starts clean.
	for unit in state.players + state.enemies:
		if bool(unit.get("mark_spent", false)):
			unit.erase("mark_spent")
			## What a Flawless Etch laid stays; the rest is spent.
			var kept: int = mini(int(unit.get("marks_kept", 0)), int(unit.statuses.get("marked", 0)))
			if kept > 0:
				unit.statuses.marked = kept
			else:
				unit.statuses.erase("marked")

static func _poison_tick(state: Dictionary, unit: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	## One round of poison on one unit: it hurts for its stacks and loses one. When a creature
	## is the one bleeding, every Apothecary in the party drinks Resonance from it (Leech).
	var poison: int = int(unit.statuses.get("poison", 0))
	if poison <= 0 or int(unit.hp) <= 0:
		return {}
	var loss: int = mini(int(unit.hp), tick_amount(state, unit, poison, "poison"))
	## A Flawless Hemlock's owner, this turn: the stacks tick and hurt nothing.
	if bool(unit.get("poison_safe", false)):
		loss = 0
	unit.hp = int(unit.hp) - loss
	unit.statuses.poison = poison - 1
	unit.poison_at_tick = poison
	_settle_heavy(unit, "poison")
	_note_tick(state, unit, "poison", loss)
	var tick: Dictionary = {"unit": str(unit.id), "kind": "poison", "amount": loss, "hp_after": unit.hp, "remaining": unit.statuses.poison}
	_tick_wound(state, unit, tick, rng)
	unit.erase("poison_at_tick")
	if str(unit.get("side", "")) == "enemy" and loss > 0:
		var leeches: Array = []
		for drinker in living(state.players):
			if str(drinker.get("passive", {}).get("kind", "")) == "heal_on_poison_tick" and int(drinker.get("resonance", 0)) > 0:
				var healed: int = _heal(drinker, int(drinker.resonance))
				if healed > 0:
					leeches.append({"unit": str(drinker.id), "amount": healed, "hp_after": drinker.hp})
		if not leeches.is_empty():
			tick.leech = leeches
	return tick

static func tick_amount(state: Dictionary, unit: Dictionary, stacks: int, kind: String = "poison") -> int:
	## What a round of Poison or Burn hurts for. The stacks a creature put on a player carry the
	## weight its blows carry here; anything else (a Hemlock's own Poison, stacks on a creature)
	## hurts for its stacks.
	return weighed_stacks(unit, kind, stacks, int(state.get("creature_damage_pct", 100)))

static func weighed_stacks(unit: Dictionary, kind: String, stacks: int, pct: int) -> int:
	if str(unit.get("side", "")) != "player" or pct == 100:
		return stacks
	var heavy: int = clampi(int(unit.get("creature_stacks", {}).get(kind, 0)), 0, maxi(0, stacks))
	return DeepRules.sat_add(stacks - heavy, DeepRules.sat_muldiv(heavy, pct, 100))

static func _settle_heavy(unit: Dictionary, kind: String) -> void:
	## The creatures' share never outlasts the stacks themselves (a tick, a cleanse).
	var held: Variant = unit.get("creature_stacks", null)
	if held is Dictionary and held.has(kind):
		held[kind] = mini(int(held[kind]), maxi(0, int(unit.get("statuses", {}).get(kind, 0))))

static func _note_tick(state: Dictionary, unit: Dictionary, kind: String, loss: int) -> void:
	## A tick's damage in the tally: taken by a player, or dealt by whoever's stacks they were.
	if str(unit.get("side", "")) == "player":
		tally_add(unit, "taken", loss)
	else:
		tally_add(player(state, str(unit.get("stacked_by", {}).get(kind, ""))), "damage", loss)

static func _burn_tick(state: Dictionary, unit: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	## One round of burning on one unit: it hurts for its stacks and loses one, the way poison
	## does, except that block soaks it first.
	var burn: int = int(unit.statuses.get("burn", 0))
	if burn <= 0 or int(unit.hp) <= 0:
		return {}
	var hurts: int = tick_amount(state, unit, burn, "burn")
	var soaked: int = mini(maxi(0, int(unit.get("block", 0))), hurts)
	unit.block = int(unit.get("block", 0)) - soaked
	if soaked > 0 and int(unit.block) <= 0:
		_block_broken(state, unit)
	var loss: int = mini(int(unit.hp), hurts - soaked)
	unit.hp = int(unit.hp) - loss
	unit.statuses.burn = burn - 1
	_settle_heavy(unit, "burn")
	_note_tick(state, unit, "burn", loss)
	tally_add(unit, "blocked", soaked)
	var tick: Dictionary = {"unit": str(unit.id), "kind": "burn", "amount": loss, "soaked": soaked, "hp_after": unit.hp, "block_after": int(unit.block), "remaining": unit.statuses.burn}
	_tick_wound(state, unit, tick, rng)
	return tick

static func _note_kill(dead: Dictionary, killer: Dictionary) -> void:
	## The tally's kills: the blow's, or for a tick, whoever's stacks they were.
	if killer.is_empty() or str(killer.get("side", "")) != "player":
		return
	tally_add(killer, "slain", 1)
	if bool(dead.get("warden", false)):
		tally_add(killer, "slain_wardens", 1)

static func _tick_wound(state: Dictionary, unit: Dictionary, tick: Dictionary, rng: RandomNumberGenerator = null) -> void:
	## What a round of poison or burning leaves: a Lifeline spent, a player down, a creature
	## dead (and its burst), or a creature hurt past the point it was waiting for. The burst
	## and the moves it wakes draw on the fight's own generator, so a replay plays the same.
	if rng == null:
		rng = RandomNumberGenerator.new()
	## Health lost to a tick is health lost: a Crayfish's claw opens, a Hydra's heads come off.
	if str(unit.get("side", "")) == "enemy" and int(tick.get("amount", 0)) > 0:
		var freed: Array = _release_grip(state, unit)
		if not freed.is_empty():
			tick.released = freed
		var cut: int = _cut_heads(unit, int(tick.amount))
		if cut > 0:
			tick.heads_cut = cut
			tick.heads = unit.dice.size()
	var rescued: int = _lifeline(unit)
	if rescued > 0:
		tick.lifeline = rescued
	if _rise_again(unit):
		tick.risen = true
		tick.hp_after = unit.hp
	if _stand(state, unit):
		tick.fell = true
		tick.hp_after = unit.hp
		tick.amount = maxi(0, int(tick.get("amount", 0)) - 1)
	if int(unit.hp) <= 0:
		if str(unit.get("side", "")) == "player":
			## A tick that takes a player down counts as a down, as a blow's does.
			if not bool(unit.get("downed", false)):
				tally_add(unit, "downs", 1)
			unit.downed = true
			unit.block = 0
		tick.killed = true
		_blood_feeds(state, unit)
		if str(unit.get("side", "")) == "enemy":
			tick.merge(_on_enemy_death(state, unit, {}, rng), true)
			_note_kill(unit, player(state, str(unit.get("stacked_by", {}).get(str(tick.get("kind", "")), ""))))
	elif str(unit.get("side", "")) == "enemy":
		var crossed: Array = _thresholds(state, unit, rng)
		if not crossed.is_empty():
			tick.thresholds = crossed
	if str(unit.get("side", "")) != "enemy":
		_note_tick_hurt(state, unit, tick)

static func _tick(state: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var ticks: Array = []
	_settle_marks(state)
	for unit in state.players + state.enemies:
		## A boss down on its last point sheds everything as it gets up: nothing ticks on it meanwhile.
		if int(unit.hp) <= 0 or bool(unit.get("downed", false)) or bool(unit.get("fallen", false)):
			continue
		## Seep first, off the health everyone ended the turn with; Poison, Burn and whatever
		## mends follow it.
		if law(state, "SEEP"):
			var seeped: Dictionary = _seep_tick(state, unit, rng)
			if not seeped.is_empty():
				ticks.append(seeped)
		var tick: Dictionary = _poison_tick(state, unit, rng)
		if not tick.is_empty():
			ticks.append(tick)
		var burning: Dictionary = _burn_tick(state, unit, rng)
		if not burning.is_empty():
			ticks.append(burning)
		if str(unit.get("side", "")) == "enemy" and DeepCreatures.has_trait(unit, "regrow") and int(unit.hp) > 0:
			var grown: int = _heal(unit, DeepRules.sat_muldiv(3, DeepCreatures.health_pct(unit), 100))
			if grown > 0:
				ticks.append({"unit": str(unit.id), "kind": "regrow", "amount": grown, "hp_after": unit.hp})
		## A heart fed by its tendrils: while any stands, it knits itself back together.
		if str(unit.get("side", "")) == "enemy" and int(unit.hp) > 0:
			var fed: int = DeepCreatures.trait_value(unit, "regen_with_escorts", 0)
			if fed > 0 and unit.get("escorts", []).any(func(id: Variant) -> bool: return int(enemy(state, str(id)).get("hp", 0)) > 0):
				var knit: int = _heal(unit, DeepRules.sat_muldiv(fed, DeepCreatures.health_pct(unit), 100))
				if knit > 0:
					ticks.append({"unit": str(unit.id), "kind": "regrow", "amount": knit, "hp_after": unit.hp, "escorts": true})
		## A Regenerating champion knits a share of itself back every turn.
		var knits: int = DeepCreatures.trait_value(unit, "regenerating", 0) if str(unit.get("side", "")) == "enemy" and int(unit.hp) > 0 else 0
		if knits > 0:
			var knit: int = _heal(unit, knits)
			if knit > 0:
				ticks.append({"unit": str(unit.id), "kind": "regeneration", "amount": knit, "hp_after": unit.hp, "remaining": 0})
		var regen: int = int(unit.statuses.get("regeneration", 0))
		if regen > 0:
			var healed: int = _heal(unit, regen)
			unit.statuses.regeneration = regen - 1
			if healed > 0:
				ticks.append({"unit": str(unit.id), "kind": "regeneration", "amount": healed, "hp_after": unit.hp, "remaining": regen - 1})
		for fading in ["curse", "dulled", "combo_breaker", "festering", "scorched"]:
			if int(unit.statuses.get(fading, 0)) > 0 and not unit.get("deferred_decay", {}).has(fading):
				unit.statuses[fading] = int(unit.statuses[fading]) - 1
		unit.erase("deferred_decay")
	_check_outcome(state)
	if ticks.is_empty():
		return {}
	return _event(state, "tick", {"ticks": ticks, "duration": BASE_DURATION.tick + tick_gaps(ticks.size())})

# --- turns -------------------------------------------------------------------------------

static func _end_turn(state: Dictionary, rng_dice: RandomNumberGenerator, rng_creatures: RandomNumberGenerator) -> Dictionary:
	state.queue = []
	_check_outcome(state)
	if done(state):
		state.announced = true
		return _event(state, "battle_over", {"outcome": str(state.outcome), "turns": int(state.turn)})
	return _begin_turn(state, rng_dice, rng_creatures)

static func _echoes_fade(state: Dictionary, unit: Dictionary) -> void:
	## An Echo's copies that were only for their own turn come off the rail, last first, and every
	## number that names a place on the rail is counted back past them (see `_join_rail`).
	var rail: Array = unit.get("rail", [])
	for at in range(rail.size() - 1, -1, -1):
		if not rail[at] is Dictionary or not bool(rail[at].get("echo_turn", false)):
			continue
		DeepStone.leave_rail(unit, at)
		for field in ["fired_sockets", "fizzled_sockets", "buried", "clouded"]:
			var places: Array = unit.get(field, [])
			for index in range(places.size() - 1, -1, -1):
				if int(places[index]) == at:
					places.remove_at(index)
				elif int(places[index]) > at:
					places[index] = int(places[index]) - 1
		_shift_holds(unit, at, -1, true)
		if int(unit.get("previous_socket", -1)) >= at:
			unit.previous_socket = int(unit.previous_socket) - 1
		var was: Array = unit.get("initial_rail", [])
		if at < was.size():
			was.remove_at(at)
		for entry in unit.get("broken_gems", []):
			if int(entry.get("at", -1)) > at:
				entry.at = int(entry.at) - 1
		for foe in state.get("enemies", []):
			for held in foe.get("held_gems", []):
				if str(held.get("unit", "")) == str(unit.id) and int(held.get("socket", -1)) > at:
					held.socket = int(held.socket) - 1
			var hardest: Dictionary = foe.get("hardest_gem", {})
			if str(hardest.get("unit", "")) == str(unit.id) and int(hardest.get("socket", -1)) > at:
				hardest.socket = int(hardest.socket) - 1

static func _flawless_stone(unit: Dictionary, skill: String) -> String:
	## The id of the first stone on this rail firing as this skill, for a note to sparkle.
	for at in range(unit.get("rail", []).size()):
		var stone: Dictionary = stone_at(unit, at)
		if str(stone.get("skill", "")) == skill:
			return str(stone.get("id", ""))
	return ""

static func _shrink_grown(unit: Dictionary, dice: Array) -> void:
	## Every die a Flawless Dread grew, back down by as many sizes. `DeepOddities.resize` keeps a
	## die's own faces, so a Glimmer or a Gilding on it in the meantime stays on it.
	var grown: Dictionary = unit.get("grown_dice", {})
	for die in dice:
		if grown.has(str(die.get("id", ""))):
			DeepOddities.resize(die, -int(grown[str(die.get("id", ""))]))

static func _grow_smallest(unit: Dictionary, dice: Array, steps: int) -> void:
	## This throw's smallest die, a size bigger for every step, one size at a time so the bowl evens
	## out. The real die grows for the turn (a reroll has to throw it too) and goes back after it.
	if not unit.has("grown_dice"):
		unit.grown_dice = {}
	for _step in range(steps):
		var smallest: int = -1
		for index in range(dice.size()):
			if smallest < 0 or DeepDice.top(dice[index]) < DeepDice.top(dice[smallest]):
				smallest = index
		if smallest < 0:
			return
		var die: Dictionary = dice[smallest]
		var id: String = str(die.get("id", ""))
		if not DeepOddities.resize(die, 1).is_empty():
			return
		## A die a player's Dread shrank is only this throw's copy, and needs no giving back.
		if is_same(_die_of(unit, id), die):
			unit.grown_dice[id] = int(unit.grown_dice.get(id, 0)) + 1

static func _begin_turn(state: Dictionary, rng_dice: RandomNumberGenerator, rng_creatures: RandomNumberGenerator) -> Dictionary:
	state.turn = int(state.get("turn", 0)) + 1
	state.phase = "planning"
	state.turn_kills = 0
	var base_rerolls: int = int(DeepContent.constant("rerolls", 2))
	var gifts: int = 0
	var frozen: bool = false
	var batteries: Array = []
	var auras: Dictionary = {}
	for foe in living(state.enemies):
		if DeepCreatures.has_trait(foe, "gift_rerolls"):
			gifts += 1
		## The Drill's Roller: it throws the party's dice for them, and nobody rerolls.
		if DeepCreatures.has_trait(foe, "roll_for_you"):
			frozen = true
		## What a creature's presence alone puts on the party, every turn: a Heartrot's rot,
		## a Kiln Wyrm's heat. It is kept up to the amount, never stacked.
		var aura: Dictionary = DeepCreatures.traits_for(foe).get("aura", {})
		for status in aura:
			auras[str(status)] = maxi(int(auras.get(str(status), 0)), int(aura[status]))
	## The party's best turn so far, which a Prismarch's charge throws back at them.
	var party_turn: int = 0
	for unit in state.players:
		party_turn += int(unit.get("dealt", 0))
	state.party_best_turn = maxi(int(state.get("party_best_turn", 0)), party_turn)
	var afflicted: Array = []
	var tolled: Array = []
	for unit in state.players:
		## An Echo's copy lasts the turn it was made in (a Flawless one, the fight).
		_echoes_fade(state, unit)
		## Rubble and fog both clear when a new turn is dug: a gimmick may take a socket for
		## one turn. What stays is the Foreman's rubble for its turns (3 since November 13,
		## 2026: the socket then digs itself out), and a Clouder's fog for its turns while the
		## Clouder stands and nobody has hit it (`_fog`).
		unit.buried = []
		var rubble: Array = []
		for entry in unit.get("rubble", []):
			var held: Dictionary = entry if entry is Dictionary else {"socket": int(entry), "turns": 0}
			if int(held.get("turns", 0)) > 0 and hold_left(held, int(state.turn)) <= 0:
				continue
			rubble.append(held)
			if not unit.buried.has(int(held.socket)):
				unit.buried.append(int(held.socket))
		unit.rubble = rubble
		unit.clouded = []
		var fogged: Array = []
		for fog in unit.get("fog", []):
			if int(enemy(state, str(fog.get("by", ""))).get("hp", 0)) > 0 and (int(fog.get("turns", 0)) <= 0 or hold_left(fog, int(state.turn)) > 0):
				fogged.append(fog)
				if not unit.clouded.has(int(fog.socket)):
					unit.clouded.append(int(fog.socket))
		unit.fog = fogged
		## A Star Leech that has died lets go.
		if unit.get("clung", null) is Dictionary and int(enemy(state, str(unit.clung.get("by", ""))).get("hp", 0)) <= 0:
			unit.erase("clung")
		## Retain preserves part of the unspent Block once. Spikes stay for the fight.
		_reset_defenses(unit)
		var pal: Dictionary = pet_of(state, str(unit.id))
		if not pal.is_empty():
			_reset_defenses(pal)
		## What was held up only until this turn (a Thornwork's Spikes) comes down.
		if unit.get("timed", null) is Dictionary:
			for status in unit.timed:
				var left: int = maxi(0, int(unit.statuses.get(str(status), 0)) - int(unit.timed[status]))
				if left > 0:
					unit.statuses[str(status)] = left
				else:
					unit.statuses.erase(str(status))
			unit.erase("timed")
		## What a Chainmail, a Contagion or a Rebound set up lasted the turn that has ended.
		unit.after_fire = []
		unit.on_block = []
		## What a Flawless line set up for the turn that has ended is over too.
		unit.erase("poison_safe")
		unit.erase("gilded_pay")
		unit.erase("gilded_stone")
		unit.erase("refracted")
		unit.overhealed = 0
		## A Flawless Cascade: what the turn after it left unspent carries on, once.
		if bool(unit.get("carrying_rerolls", false)):
			unit.erase("carrying_rerolls")
			if int(unit.get("rerolls", 0)) > 0:
				unit.granted_rerolls = int(unit.get("granted_rerolls", 0)) + int(unit.rerolls)
				_flawless_note(state, unit, str(unit.get("carry_stone", "")), "carry_rerolls")
		if bool(unit.get("carry_rerolls_next", false)):
			unit.erase("carry_rerolls_next")
			unit.carrying_rerolls = true
		## A die a Flawless Dread grew last turn goes back to its size, keeping anything worked on it.
		_shrink_grown(unit, unit.dice)
		unit.erase("grown_dice")
		## A Contra Luz that fired last turn: its phantoms are still in the hand.
		var carried_phantoms: Array = []
		## A Hot Streak's bonus die lasts the turn it was thrown for, unless a Contra Luz kept
		## that turn's phantoms: then it stays in the bowl for one more.
		var keep_bonus: bool = bool(unit.get("keep_phantoms", false))
		if bool(unit.get("keep_phantoms", false)):
			for roll in unit.get("hand", []):
				if bool(roll.get("phantom", false)):
					var kept: Dictionary = roll.duplicate(true)
					kept.held = true
					kept.rerolls = 0
					kept.kept = true
					carried_phantoms.append(kept)
		unit.keep_phantoms = false
		if not keep_bonus:
			unit.dice = unit.dice.filter(func(d: Dictionary) -> bool: return not bool(d.get("bonus", false)))
		## What last turn's High Roller earned for this one: a bonus die, double Resonance.
		var earned: Array = unit.get("bonus_dice_next", [])
		for index in range(earned.size()):
			var spec: Dictionary = earned[index]
			var extra_die: Dictionary = DeepDice.make(str(spec.get("shape", "D6")), "%s_bonus%d_%d" % [str(unit.id), int(state.turn), index],
				{"pattern": str(spec.get("pattern", ""))} if not str(spec.get("pattern", "")).is_empty() else {})
			extra_die.bonus = true
			unit.dice.append(extra_die)
		unit.bonus_dice_next = []
		unit.resonance_doubled = bool(unit.get("double_resonance_next", false))
		unit.double_resonance_next = false
		unit.streak = int(unit.get("streak_next", 0))
		unit.streak_next = 0
		## The Changing Face: the face Motley showed last turn, and how many turns running the
		## faces have changed. A turn that showed no face (a mixed hand, a stun) ends the run.
		unit.last_face = str(unit.get("face_shown", ""))
		unit.change = int(unit.get("change_now", 0))
		unit.face_shown = ""
		unit.change_now = 0
		## Mirror's reflection lasts until its owner's next turn, like Block.
		unit.statuses.erase("reflect")
		unit.statuses.erase("reflect_pct")
		if bool(unit.get("downed", false)):
			unit.hand = []
			unit.locked = true
			continue
		for status in auras:
			if int(unit.statuses.get(status, 0)) < int(auras[status]):
				unit.statuses[status] = int(auras[status])
				afflicted.append({"unit": str(unit.id), "kind": str(status), "amount": int(auras[status]), "aura": true})
		var charged: int = int(unit.statuses.get("charged", 0))
		unit.statuses.erase("charged")
		unit.initial_resonance = charged
		unit.resonance = charged
		if charged > 0:
			batteries.append({"unit": str(unit.id), "amount": charged, "resonance": charged})
		## Whatever was broken last turn is back in the bowl before anything is thrown.
		var regrown: Dictionary = _regrow(unit)
		var dice: Array = unit.dice.duplicate()
		## A daily dig's Short-Handed: the smallest die sits this throw out.
		if bool(unit.get("run_mods", {}).get("short_handed", false)) and dice.size() > 1:
			var smallest: int = 0
			for index in range(dice.size()):
				if DeepDice.top(dice[index]) < DeepDice.top(dice[smallest]):
					smallest = index
			dice.remove_at(smallest)
		## A Cave Crayfish's claw: the dice it holds sit this throw out (never the last).
		if unit.get("gripped", null) is Dictionary and not unit.gripped.is_empty():
			var held: Dictionary = unit.gripped
			var free: Array = dice.filter(func(d: Dictionary) -> bool: return not held.has(str(d.get("id", ""))))
			if not free.is_empty():
				dice = free
		var stolen: int = int(unit.get("stolen_dice", 0))
		while stolen > 0 and dice.size() > 1:
			dice.pop_back()
			stolen -= 1
		unit.stolen_dice = 0
		## Dread on a player: the bowl is thrown a size smaller a stack this turn. The dice
		## themselves are untouched; only this throw is.
		var dread: int = int(unit.statuses.get("dread", 0))
		if dread > 0:
			var shrunk: Array = []
			for die in dice:
				var copy: Dictionary = die.duplicate(true)
				var at: int = DeepDice.TIERS.find(str(copy.get("shape", "D6")))
				var steps: int = - mini(dread, maxi(0, at))
				if steps < 0:
					DeepOddities.resize(copy, steps)
				shrunk.append(copy)
			dice = shrunk
			unit.statuses.dread = dread - 1
			if int(unit.statuses.dread) <= 0:
				unit.statuses.erase("dread")
		## A Flawless Dread: the smallest die a size bigger for every stack it landed, this turn only.
		var grown: int = mini(int(unit.get("grow_next", 0)), 12)
		unit.erase("grow_next")
		if grown > 0:
			_grow_smallest(unit, dice, grown)
			_flawless_note(state, unit, _flawless_stone(unit, "DREAD"), "grow_die")
		unit.hand = DeepDice.roll_hand(dice, rng_dice, unit.get("hand", []))
		## What a Flawless Bind took last turn joins this throw.
		var taken_dice: Array = unit.get("bound_next", [])
		unit.erase("bound_next")
		for index in range(taken_dice.size()):
			var taken_die: Dictionary = DeepDice.make(str(taken_dice[index]), "%s_bound%d_%d" % [str(unit.id), int(state.turn), index])
			var taken_roll: Dictionary = DeepDice.roll_one(taken_die, rng_dice)
			taken_roll.phantom = true
			taken_roll.source_id = ""
			## Kept, as a Contra Luz's are: a reroll throws only the bowl (`DeepDice.reroll`).
			taken_roll.kept = true
			taken_roll.held = true
			carried_phantoms.append(taken_roll)
		if not taken_dice.is_empty():
			_flawless_note(state, unit, _flawless_stone(unit, "BIND"), "bound_phantoms")
		## A Paradox Moth's Unravel: a die rerolled last turn lands blank, and stays so.
		var blank: Array = unit.get("blank_next", [])
		if not blank.is_empty():
			for roll in unit.hand:
				if blank.has(str(roll.get("die_id", ""))):
					roll.value = 0
					roll.kind = "blank"
					roll.locked = true
					roll.locked_by_foe = true
					roll.blanked = true
			unit.blank_next = []
		unit.rerolled_dice = []
		unit.hand.append_array(carried_phantoms)
		_loaded(unit, [], rng_dice)
		## A Warden's rules on the dice this turn (W3): what counts for nothing, and the toll a
		## Hall of Mirrors takes on this throw.
		numb_hand(state, unit)
		var toll: Dictionary = set_toll(state, unit)
		if not toll.is_empty():
			tolled.append(toll)
		unit.regrown = regrown
		unit.dues = _pay_dues(state, unit)
		unit.crowned = _crowns_rolled(unit, unit.hand.filter(func(r: Dictionary) -> bool: return not bool(r.get("phantom", false))), true)
		unit.flips = int(unit.passive.get("amount", 1)) if str(unit.get("passive", {}).get("kind", "")) == "free_flip" else 0
		var extra: int = int(unit.passive.get("amount", 1)) if str(unit.get("passive", {}).get("kind", "")) == "extra_reroll" else 0
		var staked: Dictionary = unit.get("run_mods", {}).get("extra_rerolls", {})
		if staked is Dictionary and not staked.is_empty() and int(state.get("depth", 1)) <= int(staked.get("until_depth", 0)):
			## Steady Hands from the Grubstake: a reroll more down to depth 4 (its card says so).
			extra += int(staked.get("amount", 1))
		## A daily dig's Shaky Hands takes one away, and Cold Start one more on a fight's first turn.
		extra += int(unit.get("run_mods", {}).get("reroll_shift", 0))
		if int(state.turn) == 1:
			extra += int(unit.get("run_mods", {}).get("first_turn_rerolls", 0))
		unit.rerolls_max = maxi(0, base_rerolls + extra + gifts + int(unit.get("granted_rerolls", 0)))
		unit.rerolls = 0 if frozen else unit.rerolls_max
		unit.rerolled = 0
		tally_add(unit, "rerolls_given", int(unit.rerolls))
		tally_add(unit, "turns", 1)
		unit.granted_rerolls = 0
		unit.locked = false
		unit.block_lost = int(unit.get("block_lost_accum", 0))
		unit.block_lost_accum = 0
		## The count has already stepped on to the new turn: the one just played is the last.
		_note_turn(state, unit, int(state.turn) - 1)
		unit.dealt_last_turn = int(unit.get("dealt", 0))
		unit.dealt = 0
		unit.healed = 0
		var foes: Array = living(state.enemies)
		if enemy(state, str(unit.get("target", ""))).get("hp", 0) <= 0 and not foes.is_empty():
			unit.target = str(default_target(foes).id)
		unit.firing_target = str(unit.get("target", ""))
	## Refresh public movesets without rolling any enemy dice.
	var high: int = 0
	for unit in living(state.players):
		high = maxi(high, int(DeepHand.analyze(unit.hand).get("high", 0)))
	for foe in state.enemies:
		DeepCreatures.prepare(foe)
		DeepCreatures.refresh_bonuses(foe, state)
		if int(foe.hp) <= 0:
			continue
		var traits: Dictionary = DeepCreatures.traits_for(foe)
		if traits.has("block_from_high"):
			## The golem hardens to match the party's best die, weighed like its own block; the
			## passive does not pile up (its Harden does).
			foe.block = maxi(int(foe.block), DeepRules.sat_muldiv(high, DeepCreatures.health_pct(foe), 100))
		for trick in ["bury_socket", "cloud_socket"]:
			if not traits.has(trick):
				continue
			var victims: Array = living(state.players)
			for victim in victims:
				var filled: Array = []
				for socket in range(victim.rail.size()):
					if victim.rail[socket] is Dictionary and not victim.clouded.has(socket) and not victim.buried.has(socket):
						filled.append(socket)
				## Never the last open socket: a rail that cannot fire at all is a stalemate.
				if filled.size() >= 2:
					if _ward_blocks(victim):
						continue
					var socket: int = int(DeepRng.pick(rng_creatures, filled))
					if trick == "bury_socket":
						victim.buried.append(socket)
					else:
						victim.clouded.append(socket)
		## A Prismarch punishes a straight: whoever holds one has their highest die locked.
		if traits.has("punish_straight"):
			for victim in living(state.players):
				var run: int = int(DeepHand.analyze(victim.hand).get("straight", {}).get("length", 0))
				if run >= int(DeepContent.constant("punished_straight", 4)):
					var locked: Dictionary = _lock_dice(victim, "high", 1, rng_creatures)
					if not locked.get("dice", []).is_empty():
						afflicted.append({"unit": str(victim.id), "kind": "die_lock", "dice": locked.dice, "by": str(foe.id)})
	return _event(state, "turn_begin", {"turn": state.turn, "frozen": frozen, "charged": batteries, "afflicted": afflicted, "tolled": tolled,
		"hands": state.players.map(func(u: Dictionary) -> Dictionary: return {"unit": u.id, "hand": u.hand.duplicate(true), "rerolls": u.rerolls,
			"dues": u.get("dues", {}), "regrown": u.get("regrown", {}), "resonance": int(u.get("resonance", 0)),
			"crowned": u.get("crowned", []), "doubled": bool(u.get("resonance_doubled", false)),
			"locked": u.hand.filter(func(r: Dictionary) -> bool: return bool(r.get("locked_by_foe", false))).map(func(r: Dictionary) -> String: return str(r.die_id))})})

static func _check_outcome(state: Dictionary) -> void:
	if done(state):
		return
	if living(state.players).is_empty():
		state.erase("cleared")
		state.phase = "over"
		state.outcome = "defeat"
		_note_outcome(state)
	elif living(state.enemies).is_empty():
		## The last creature is down, but a rail still firing finishes its rung: the gems
		## after the killing blow may heal, shield or pay, and they are the player's.
		if _rail_firing(state):
			state.cleared = true
			return
		state.erase("cleared")
		state.phase = "over"
		state.outcome = "victory"
		_note_outcome(state)

static func _rail_firing(state: Dictionary) -> bool:
	## Whether the party's half of the turn is still playing: the next thing queued is part of
	## a rail (this player's next gem, or the next player's rail), not the creatures' turn.
	if str(state.get("phase", "")) != "resolving":
		return false
	var queue: Array = state.get("queue", [])
	return not queue.is_empty() and str(queue[0].get("kind", "")) in RUNG_STEPS

static func _close_cleared(state: Dictionary) -> void:
	state.erase("cleared")
	state.phase = "over"
	state.outcome = "victory"
	_note_outcome(state)

# --- forecast ----------------------------------------------------------------------------

static func forecast(state: Dictionary, player_id: String, keep: Variant = null) -> Dictionary:
	## What the rail would do with the hand as it stands: per socket, and in total. Runs the
	## real gem code on a copy of the fight, with coins landing heads and nothing queued.
	## `keep`, a dictionary, is handed the copy as the rail left it (`copy`: `deadly_faces`).
	var copy: Dictionary = state.duplicate(true)
	copy.phase = "resolving"
	## A Finale's book starts clean: only this rail's hits are in the running for the echo.
	copy.erase("finale")
	var unit: Dictionary = player(copy, player_id)
	if unit.is_empty():
		return {}
	numb_hand(copy, unit)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	unit.firing_target = str(unit.get("target", ""))
	unit.resonance = int(unit.get("initial_resonance", 0))
	unit.previous_fired = false
	unit.previous_amount = 0
	unit.previous_colors = []
	unit.previous_socket = -1
	unit.amplify = 1.0
	unit.nullify_next = false
	unit.cut_step_bonus = int(unit.passive.get("amount", 1)) if str(unit.get("passive", {}).get("kind", "")) == "first_gem_cut_step" else 0
	unit.fired_sockets = []
	unit.fizzled_sockets = []
	unit.tailings_paid = {}
	unit.repeat_next = 0
	unit.replaying = false
	unit.fired_count = 0
	unit.damp_carry = 0
	unit.force_after = {}
	unit.fired_colors = []
	unit.gem_results = {}
	unit.resonance_mult = 1
	var starting_pyrite: int = DeepRules.pyrite(unit)
	var sockets: Array = []
	var totals: Dictionary = {"damage": 0, "block": 0, "heal": 0, "gold": 0, "poison": 0, "fires": 0, "fizzles": 0}
	for socket in range(unit.rail.size()):
		if not unit.rail[socket] is Dictionary:
			sockets.append({"socket": socket, "empty": true})
			continue
		var stone: Dictionary = stone_at(unit, socket)
		var context: Dictionary = rail_context(copy, unit, socket)
		var preview: Dictionary = DeepStone.evaluate(stone, unit.hand, context)
		var fires: int = maxi(1, int(preview.get("fires", 1))) if preview.active else 0
		## A Certainty earlier on the rail has every gem after it firing whatever the hand says,
		## its repeats as well as its first go, the way the fight queues them.
		var certain: int = certain_times(unit, socket, false)
		fires = maxi(fires, certain)
		var event: Dictionary = {}
		var fired_effects: Array = []
		var activations: int = 0
		for repeat in range(maxi(1, fires)):
			var resolved: Dictionary = resolve_gem(copy, unit, socket, {"dry": true, "retrigger": repeat > 0, "force": repeat > 0 and repeat < certain}, rng)
			## Chatoyance and Certainty can fire a socket more than once. The socket's
			## count shows one activation; the rail's totals include every activation.
			## If the first changes the hand so the second fizzles, keep the first count.
			if str(resolved.get("kind", "")) == "gem_fire":
				activations += 1
				fired_effects.append_array(resolved.get("effects", []))
				event = resolved
			elif event.is_empty():
				event = resolved
		var entry: Dictionary = {"socket": socket, "stone_id": str(stone.id), "skill": str(stone.skill), "worn": str(stone.get("worn_from", "")),
			"active": activations > 0,
			"reason": str(event.get("reason", "")), "dice": event.get("dice", []), "resonance": int(event.get("resonance", 0)),
			"harmony": bool(event.get("harmony", false)), "cut_step": int(event.get("cut_step", 0)), "fires": activations,
			"effects": event.get("effects", []), "tally": event.get("tally", {}),
			"trigger": DeepPatterns.describe(DeepStone.skill_of(stone).get("trigger", {"kind": "always"}), int(preview.get("cut_step", 0)))}
		if entry.active:
			totals.fires += activations
			for effect in fired_effects:
				if str(effect.get("kind", "")) == "appraise":
					for hit in effect.get("hits", []):
						totals.damage += int(hit.get("raw", 0))
				if str(effect.get("kind", "")) == "invert_previous":
					for hit in effect.get("hits", []):
						var turned: String = str(hit.get("kind", ""))
						if totals.has(turned):
							totals[turned] += int(hit.get("raw", 0)) if turned == "damage" else int(hit.get("amount", 0))
				var kind: String = str(effect.get("kind", ""))
				if totals.has(kind):
					var amount: int = int(effect.get("amount", 0))
					if kind == "damage":
						amount = int(effect.get("raw", amount))
					totals[kind] += amount
		else:
			totals.fizzles += 1
		sockets.append(entry)
	totals.resonance = int(unit.resonance)
	var birthstone: Dictionary = {}
	if not unit.get("birthstone", {}).is_empty():
		var preview: Dictionary = resolve_birthstone(copy, unit, {"dry": true}, rng)
		## `colors` is every color the rail fired on the way to the stone, gem by gem (a Patchwork
		## reads them); `climbed` what the stone itself added to the Resonance (an Arpeggio's notes).
		birthstone = {"name": str(preview.get("name", "")), "fired": bool(preview.get("fired", false)), "tiers": preview.get("tiers", []),
			"resonance": int(preview.get("resonance", 0)), "climbed": int(preview.get("climbed", 0)), "colors": unit.get("fired_colors", []).duplicate(true)}
		for tier in preview.get("tiers", []):
			if not bool(tier.get("active", false)):
				continue
			for effect in tier.get("effects", []):
				var kind: String = str(effect.get("kind", ""))
				## What a stone's notes, prizes and gifts landed counts with the rest.
				if kind in ["arpeggio", "prize", "quilt"]:
					for hit in effect.get("hits", []):
						var landed: String = str(hit.get("kind", ""))
						if totals.has(landed):
							totals[landed] += int(hit.get("raw", hit.get("amount", 0))) if landed == "damage" else int(hit.get("amount", 0))
				if totals.has(kind):
					var amount: int = int(effect.get("amount", 0))
					if kind == "damage":
						amount = int(effect.get("raw", amount))
					totals[kind] += amount
	totals.gold = DeepRules.pyrite(unit) - starting_pyrite
	var outlook: Dictionary = {"sockets": sockets, "totals": totals, "birthstone": birthstone}
	## Finale: this rail's biggest hit as it would land again, counted with the rest. It is the
	## party's echo if nobody else in the party lands a bigger one.
	if law(copy, "FINALE"):
		var echo: Dictionary = _finale(copy, "player", rng)
		if not echo.is_empty():
			totals.damage += int(echo.hit.get("raw", 0))
			outlook.finale = {"unit": str(echo.unit), "target": str(echo.target), "amount": int(echo.amount), "stone_id": str(echo.get("stone_id", "")), "hit": echo.hit}
	if keep is Dictionary:
		keep.copy = copy
	return outlook

# --- deadly faces ------------------------------------------------------------------------------
##
## Deadly-face marks (L, docs/ODDITIES_DEC14.md, approved December 14, 2026): the faces of the
## creatures that would put someone on the party's side down this turn if they land, worked out on
## copies of the fight with the hand as it stands. Never on the fight itself, and never with a
## chance in it: a face kills or it does not.

## The most pairs of faces tried together for one reading: a room crowded with many-faced
## creatures stops there rather than hold the frame.
const DEADLY_PAIRS_MOST: int = 160
## How a face's marks outrank each other where one face is tried more than one way.
const DEADLY_RANK: Dictionary = {"saved": 1, "pair": 2, "kill": 3}

static func deadly_faces(state: Dictionary, player_id: String, watch_id: String = "") -> Dictionary:
	## {creature id: {move name: mark}} for the faces that would put `watch_id` down this turn: the
	## player themselves when it is empty, or any unit on the party's side by its id (a pet in
	## `state.pets`). A mark is {kind, move, faces, partners}:
	##   kind "kill": the face does it on its own; "pair": only beside another face, of another
	##     creature or of another of this one's dice, each named in `partners` [{unit, name,
	##     move}]; "saved": it would on its own, and a Lifeline catches it.
	##   faces: every [die, face] of that creature's dice (as they will be thrown) showing the move.
	## Counted after `player_id`'s rail has fired as `forecast` plays it (their Block, healing,
	## kills, stuns and Binds), and its close (a Second Wind); nobody else's rail is played. Then
	## the creatures' half of the turn is played on copies of that, Strength, Enrage, the laws and
	## the end of the turn's ticks and all, the chosen faces landing and every other die landing
	## blank (`_forced_roll`). A face is never marked for a fall the turn brings anyway: when the
	## watched unit falls with nothing landing at all, no face is the one that does it.
	## The whole reading at once; a screen works it through a few tries a frame instead
	## (`deadly_job`, `deadly_step`).
	var job: Dictionary = deadly_job(state, player_id, watch_id)
	deadly_step(job)
	return job.out

static func deadly_job(state: Dictionary, player_id: String, watch_id: String = "") -> Dictionary:
	## A reading of `deadly_faces`, ready to be worked through (`deadly_step`): the rail already
	## played on its copy (the forecast), the tries still to make. `job.out` holds the marks once
	## `job.done`. A job holds copies only: the fight can go on changing under it.
	var job: Dictionary = {"done": true, "out": {}}
	if str(state.get("phase", "")) != "planning":
		return job
	var me: Dictionary = player(state, player_id)
	if me.is_empty() or bool(me.get("downed", false)) or int(me.get("hp", 0)) <= 0:
		return job
	var watch: String = player_id if watch_id.is_empty() else watch_id
	var seen: Dictionary = _side_unit(state, watch)
	if seen.is_empty() or bool(seen.get("downed", false)) or int(seen.get("hp", 0)) <= 0:
		return job
	var base: Dictionary = _deadly_base(state, player_id, watch)
	if base.is_empty():
		return job
	## Every face that can land, one try a move a die: its other faces showing that move land the same.
	var faces: Array = []
	for foe in base.get("enemies", []):
		if int(foe.get("hp", 0)) <= 0 or int(enemy(state, str(foe.get("id", ""))).get("hp", 0)) <= 0:
			continue
		var dice: Array = DeepCreatures.effective_dice(foe)
		for at in range(dice.size()):
			var on_die: Dictionary = {}
			var list: Array = dice[at].get("faces", [])
			for index in range(list.size()):
				var move: String = str(list[index].get("move", "")) if list[index] is Dictionary else ""
				if move.is_empty():
					continue
				if on_die.has(move):
					on_die[move].faces.append([at, index])
					continue
				on_die[move] = {"unit": str(foe.id), "name": str(foe.get("name", "")), "die": at, "face": index, "move": move, "faces": [[at, index]]}
				faces.append(on_die[move])
	return {"done": false, "out": {}, "base": base, "watch": watch, "faces": faces, "at": 0, "solo": {}, "marks": {},
		"partners": [], "pairs": [], "pair_at": 0, "paired": false,
		## Pairs may be left untried when neither face does anything but take health off, and the two
		## together cannot reach the health left (see `_deadly_pairs`); never under Shatter, whose
		## broken Block doubles a blow, or deep in the Rift, where part of a blow gets past Block.
		"bounded": not law(base, "SHATTER") and int(base.get("chip_pct", 0)) <= 0}

static func deadly_step(job: Dictionary, budget_usec: int = 0) -> bool:
	## Works on a reading for about `budget_usec` microseconds (to the end when 0 or less), a try
	## at a time; true once it is done and `job.out` holds its marks.
	var until: int = Time.get_ticks_usec() + budget_usec
	while not bool(job.get("done", true)):
		_deadly_next(job)
		if budget_usec > 0 and Time.get_ticks_usec() >= until:
			break
	return bool(job.get("done", true))

static func _deadly_next(job: Dictionary) -> void:
	## One try of a reading: the turn with nothing landing first, then each face alone, then the
	## pairs still in question; then the marks are written out.
	var base: Dictionary = job.base
	var watch: String = str(job.watch)
	if not job.has("still"):
		job.still = _deadly_try(base, {}, watch)
		if bool(job.still.down):
			job.done = true
		return
	var still: Dictionary = job.still
	if int(job.at) < job.faces.size():
		var entry: Dictionary = job.faces[int(job.at)]
		job.at = int(job.at) + 1
		## One creature's move lands the same off any of its dice: tried once.
		var key: String = "%s|%s" % [entry.unit, entry.move]
		if not job.solo.has(key):
			job.solo[key] = _deadly_try(base, {entry.unit: {entry.die: entry.face}}, watch)
		var tried: Dictionary = job.solo[key]
		if bool(tried.down):
			_deadly_mark(job.marks, entry, "kill")
			return
		if bool(tried.saved) and not bool(still.saved):
			_deadly_mark(job.marks, entry, "saved")
		## Only a face that changed something can be half of a pair: hurt, laid a status, or
		## stirred a creature (its Strength, its rally, a creature called in).
		if str(tried.sign) != str(still.sign):
			entry.lost = maxi(0, int(still.ehp) - int(tried.ehp))
			entry.pure = str(tried.self_sign) == str(still.self_sign) and str(tried.foe_sign) == str(still.foe_sign)
			job.partners.append(entry)
		return
	if not bool(job.paired):
		job.paired = true
		job.pairs = _deadly_pairs(job)
		return
	if int(job.pair_at) < job.pairs.size():
		var pair: Array = job.pairs[int(job.pair_at)]
		job.pair_at = int(job.pair_at) + 1
		var a: Dictionary = pair[0]
		var b: Dictionary = pair[1]
		var forced: Dictionary = {a.unit: {a.die: a.face}}
		if a.unit == b.unit:
			forced[a.unit][b.die] = b.face
		else:
			forced[b.unit] = {b.die: b.face}
		if bool(_deadly_try(base, forced, watch).down):
			_deadly_mark(job.marks, a, "pair", b)
			_deadly_mark(job.marks, b, "pair", a)
		return
	for unit_id in job.marks:
		var by_move: Dictionary = {}
		for move in job.marks[unit_id]:
			var mark: Dictionary = job.marks[unit_id][move]
			if str(mark.kind) != "pair":
				mark.partners = []
			by_move[move] = mark
		job.out[unit_id] = by_move
	job.done = true

static func _deadly_pairs(job: Dictionary) -> Array:
	## The pairs of faces still worth trying together: each from another creature, or another die
	## of the same one, a move against a move once. A pair of faces that only take health (no status
	## laid, no creature stirred) is left out when all they took alone, Block and health, falls
	## short of the health left: together they can do no more than both (`deadly_job`'s `bounded`).
	var out: Array = []
	var seen: Dictionary = {}
	var partners: Array = job.partners
	var room: int = int(job.still.hp)
	for i in range(partners.size()):
		for j in range(i + 1, partners.size()):
			var a: Dictionary = partners[i]
			var b: Dictionary = partners[j]
			var same: bool = a.unit == b.unit
			if same and a.die == b.die:
				continue
			var ends: Array = ["%s|%s" % [a.unit, a.move], "%s|%s" % [b.unit, b.move]]
			ends.sort()
			var key: String = ("same:" if same else "") + "+".join(ends)
			if seen.has(key):
				continue
			seen[key] = true
			if bool(job.bounded) and bool(a.pure) and bool(b.pure) and int(a.lost) + int(b.lost) < room:
				continue
			out.append([a, b])
			if out.size() >= DEADLY_PAIRS_MOST:
				return out
	return out

static func _deadly_mark(marks: Dictionary, entry: Dictionary, kind: String, partner: Dictionary = {}) -> void:
	## Marks one face's move on its creature, keeping the strongest mark it has been given.
	if not marks.has(entry.unit):
		marks[entry.unit] = {}
	var mark: Dictionary = marks[entry.unit].get(entry.move, {})
	if mark.is_empty():
		mark = {"kind": kind, "move": str(entry.move), "faces": [], "partners": []}
		marks[entry.unit][entry.move] = mark
	elif int(DEADLY_RANK.get(kind, 0)) > int(DEADLY_RANK.get(str(mark.kind), 0)):
		mark.kind = kind
	for face in entry.faces:
		if not mark.faces.has(face):
			mark.faces.append(face)
	if not partner.is_empty():
		var named: Dictionary = {"unit": str(partner.unit), "name": str(partner.name), "move": str(partner.move)}
		if not mark.partners.has(named):
			mark.partners.append(named)

static func _side_unit(state: Dictionary, id: String) -> Dictionary:
	## A unit on the party's side by its id: a player, or anything standing with them (a pet).
	for unit in state.get("players", []) + state.get("pets", []):
		if unit is Dictionary and str(unit.get("id", "")) == id:
			return unit
	return {}

static func _deadly_base(state: Dictionary, player_id: String, watch: String) -> Dictionary:
	## The fight as `player_id`'s rail leaves it, ready for the creatures' half of the turn: the
	## forecast's copy (the fight itself, copied, when a Stun or a revive keeps the rail from
	## firing), the rail's close, and the creatures' steps queued as `start_resolution` queues
	## them, for the creatures standing as the turn opens. {} when nothing is left to play (every
	## creature fell to the rail).
	var me: Dictionary = player(state, player_id)
	var copy: Dictionary = {}
	var fires: bool = int(me.get("statuses", {}).get("stun", 0)) <= 0 and int(me.get("eligible_turn", 1)) <= int(state.get("turn", 0))
	if fires:
		var kept: Dictionary = {}
		forecast(state, player_id, kept)
		copy = kept.get("copy", {})
		if copy.is_empty():
			return {}
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		_perform(copy, {"kind": "rail_end", "unit": player_id}, rng, rng)
	else:
		copy = state.duplicate(true)
	if done(copy):
		return {}
	copy.phase = "resolving"
	copy.erase("cleared")
	var queue: Array = [{"kind": "creatures_begin"}]
	for foe in state.get("enemies", []):
		if int(foe.get("hp", 0)) > 0:
			queue.append({"kind": "enemy_begin", "unit": str(foe.id)})
	if law(copy, "FINALE"):
		queue.append({"kind": "finale", "side": "enemy"})
	queue.append({"kind": "tick"})
	copy.queue = queue
	## Whom the copy is played for: whatever picks one of the party's side at random may aim it there.
	copy.deadly_watch = watch
	return copy

static func _deadly_try(base: Dictionary, forced: Dictionary, watch: String) -> Dictionary:
	## The creatures' half of the turn played once on a copy of `base`, each creature landing the
	## faces `forced` names for it ({creature id: {die: face}}) and every other die blank. What it
	## left the watched unit: {down, saved (a Lifeline caught it), sign (what the turn changed,
	## to tell a face that did something from one that did nothing)}.
	var copy: Dictionary = base.duplicate(true)
	for foe in copy.get("enemies", []):
		foe.forced_faces = forced.get(str(foe.get("id", "")), {})
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var guard: int = 0
	while not copy.queue.is_empty() and not done(copy) and guard < 600:
		guard += 1
		_perform(copy, copy.queue.pop_front(), rng, rng)
	var unit: Dictionary = _side_unit(copy, watch)
	var down: bool = unit.is_empty() or int(unit.get("hp", 0)) <= 0 or bool(unit.get("downed", false))
	var before: Dictionary = _side_unit(base, watch)
	var saved: bool = not down and bool(unit.get("lifeline_used", false)) and not bool(before.get("lifeline_used", false))
	## What the turn left the unit (its health and Block, `ehp` the two together) and its statuses,
	## and what it left the creatures that bears on their blows.
	var hp: int = maxi(0, int(unit.get("hp", 0)))
	var block: int = maxi(0, int(unit.get("block", 0)))
	var self_sign: String = str([unit.get("statuses", {}), bool(unit.get("lifeline_used", false))])
	var foes: Array = [copy.get("enemies", []).size()]
	for foe in copy.get("enemies", []):
		foes.append([str(foe.get("id", "")), int(foe.get("hp", 0)) > 0, int(foe.get("statuses", {}).get("strength", 0)), int(foe.get("empowered", 0)),
			int(foe.get("rally_bonus", 0)), int(foe.get("damage_bonus", 0)), int(foe.get("escalate_bonus", 0)), int(foe.get("dice_upgrade", 0))])
	var foe_sign: String = str(foes)
	return {"down": down, "saved": saved, "hp": hp, "ehp": hp + block, "self_sign": self_sign, "foe_sign": foe_sign,
		"sign": "%d|%d|%s|%s" % [hp, block, self_sign, foe_sign]}

static func _forced_roll(foe: Dictionary, die: Dictionary, index: int) -> Dictionary:
	## A throw chosen rather than thrown, for `deadly_faces`' copies of the fight: the face
	## `foe.forced_faces` names for this die, or a blank (it lands no move) for a die it does not.
	var faces: Array = die.get("faces", [])
	var at: int = int(foe.get("forced_faces", {}).get(index, -1))
	var landed: bool = at >= 0 and at < faces.size()
	var face: Dictionary = faces[at] if landed and faces[at] is Dictionary else {}
	return {"die_id": str(die.get("id", "")), "shape": str(die.get("shape", "D6")), "material": str(die.get("material", "")),
		"value": DeepDice.face_value(face) if landed else 0, "face": at if landed else faces.size(), "kind": str(face.get("kind", "plain")) if landed else "blank",
		"top": DeepDice.top(die), "held": false, "rerolls": 0, "locked": false, "explosions": 0, "climbed": false, "shattered": false, "phantom": false}

# --- the fall ------------------------------------------------------------------------------------
##
## The death recap (X1, docs/ODDITIES_DEC14.md): every unit on the party's side keeps what hurt it
## this turn line by line (`hurts`: {turn, hp_from, lines}), and the moment one goes down the line
## that did it and the turn so far are kept as its `fall`, which the run carries to its end page
## (`DeepDescent._settle_fight`). A line: {kind ("blow", "poison", "burn", "seep", "price"), by,
## name, move, thrown, soaked, loss, hp_after, lifeline, laws}.

## The most lines a turn keeps (a rail of many small hits on a delver is summed by the page).
const HURTS_MOST: int = 40

static func _note_hurt(state: Dictionary, source: Dictionary, target: Dictionary, out: Dictionary, reactive: bool, pure: bool) -> void:
	## A blow that landed on the party's side (`_damage`): who threw it, as what, and what it did.
	var line: Dictionary = {"kind": "blow", "by": str(source.get("id", "")), "name": str(source.get("name", "")), "move": _hurt_move(state, source, target, reactive, pure),
		"thrown": int(out.get("raw", 0)), "soaked": int(out.get("absorbed", 0)), "loss": int(out.get("hp_loss", 0)), "hp_after": int(target.get("hp", 0))}
	if int(out.get("lifeline", 0)) > 0:
		line.lifeline = int(out.lifeline)
	if out.get("laws", null) is Array:
		line.laws = out.laws.map(func(n: Dictionary) -> String: return str(n.get("law", "")))
	_hurt_line(state, target, line)

static func _hurt_move(state: Dictionary, source: Dictionary, target: Dictionary, reactive: bool, pure: bool) -> String:
	## What a blow on the party's side was, in words: a creature's move, its Spikes, the Finale's
	## echo, or the delver's own gem.
	if bool(state.get("echoing", false)):
		return "Finale"
	if str(source.get("side", "")) == "enemy":
		if reactive:
			return "Spikes" if int(source.get("statuses", {}).get("spikes", 0)) > 0 else "Thrown back"
		return str(source.get("blow_name", ""))
	if str(source.get("id", "")) == str(target.get("id", "")):
		return "Its price" if pure else "Your own gem"
	return ""

static func _note_tick_hurt(state: Dictionary, unit: Dictionary, tick: Dictionary) -> void:
	## A round of Poison, Burn or Seep on the party's side (`_tick_wound`).
	var line: Dictionary = {"kind": str(tick.get("kind", "poison")), "loss": int(tick.get("amount", 0)), "soaked": int(tick.get("soaked", 0)), "hp_after": int(unit.get("hp", 0))}
	if int(tick.get("lifeline", 0)) > 0:
		line.lifeline = int(tick.lifeline)
	_hurt_line(state, unit, line)

static func _note_price(state: Dictionary, unit: Dictionary, stone: Dictionary, loss: int) -> void:
	## Blood a delver's own gem asked for as it fired (a Bruise, a Bloodletting).
	_hurt_line(state, unit, {"kind": "price", "name": str(DeepStone.skill_of(stone).get("name", stone.get("skill", ""))), "loss": loss, "hp_after": int(unit.get("hp", 0))})

static func _hurt_line(state: Dictionary, unit: Dictionary, line: Dictionary) -> void:
	## Keeps a line on this turn's list, starting the list afresh on a new turn, and keeps the
	## turn as the unit's fall when this line is the one that put it down.
	if int(line.get("loss", 0)) <= 0 and int(line.get("soaked", 0)) <= 0 and int(line.get("thrown", 0)) <= 0:
		return
	var turn: int = int(state.get("turn", 0))
	var hurts: Variant = unit.get("hurts", null)
	if not hurts is Dictionary or int(hurts.get("turn", -1)) != turn or int(hurts.get("seq", -1)) > int(state.get("seq", 0)):
		hurts = {"turn": turn, "hp_from": int(line.get("hp_after", 0)) + int(line.get("loss", 0)), "lines": []}
		unit.hurts = hurts
	hurts.seq = int(state.get("seq", 0))
	hurts.lines.append(line)
	if hurts.lines.size() > HURTS_MOST:
		hurts.lines.pop_front()
	if int(line.get("hp_after", 1)) <= 0 and int(line.get("loss", 0)) > 0:
		unit.fall = {"turn": turn, "depth": int(state.get("depth", 0)), "hp_from": int(hurts.get("hp_from", 0)), "blow": line.duplicate(true), "lines": hurts.lines.duplicate(true)}

# --- events --------------------------------------------------------------------------------

static func _quiet_step(event: Dictionary, quiet: bool) -> Dictionary:
	## A step that is resolved but not paced (P3, November 13, 2026): a fizzle on a rail where
	## nothing fires, a gem that only attacks once every creature is down. The clock moves
	## straight on to the next step; the screen plays it with the rest as one beat.
	if quiet and not event.is_empty():
		event.duration = 0.0
		event.quiet = true
	return event

static func _rail_quiet(state: Dictionary, unit: Dictionary) -> bool:
	## Whether nothing on this rail fires with the hand as it stands: no gem and no tier of the
	## Birthstone, by the same forecast the hand was planned with.
	var seen: Dictionary = forecast(state, str(unit.get("id", "")))
	if seen.is_empty() or int(seen.get("totals", {}).get("fires", 0)) > 0:
		return false
	return not bool(seen.get("birthstone", {}).get("fired", false))

static func _event(state: Dictionary, kind: String, fields: Dictionary) -> Dictionary:
	state.seq = int(state.get("seq", 0)) + 1
	var event: Dictionary = {"kind": kind, "seq": state.seq, "turn": int(state.get("turn", 0)), "duration": float(BASE_DURATION.get(kind, 0.4))}
	event.merge(fields, true)
	## What Flawless lines did since the last event, for the screen to sparkle (`_flawless_note`).
	if not state.get("flawless_notes", []).is_empty():
		event.flawless_notes = state.flawless_notes
		state.flawless_notes = []
	if done(state) and kind != "battle_over":
		event.battle_over = str(state.outcome)
	return event

static func _refuse(error: String) -> Dictionary:
	return {"ok": false, "error": error}

# --- pets (December 15, 2026; docs/ODDITIES_DEC14.md R3) -------------------------------------
##
## A pet is a unit of its own in `state.pets` (DeepPets.fighter): on the players' side for the
## blows it throws, never one of `state.players`. After its delver's rail it throws its own
## die at their target. A blow that lands on every delver lands on it too, at `hit_share`
## percent, unless it is hiding (Cower, Blink). Gems that Block or heal every ally reach it.

static func pet(state: Dictionary, id: String) -> Dictionary:
	for unit in state.get("pets", []):
		if str(unit.id) == id:
			return unit
	return {}

static func pet_of(state: Dictionary, owner_id: String) -> Dictionary:
	for unit in state.get("pets", []):
		if str(unit.get("owner", "")) == owner_id:
			return unit
	return {}

static func living_pets(state: Dictionary) -> Array:
	return living(state.get("pets", []))

static func _pets_in_reach(state: Dictionary) -> Array:
	## The pets a blow on every delver lands on: standing, and not hiding.
	return living_pets(state).filter(func(p: Dictionary) -> bool: return not bool(p.get("hidden", false)))

static func pet_share(amount: int) -> int:
	## What of a blow on every delver lands on a pet.
	if amount <= 0:
		return 0
	return maxi(1, int(ceil(float(amount) * float(DeepPets.section().get("hit_share", 50)) / 100.0)))

static func _fire_sum(effects: Array) -> Dictionary:
	## What a gem did, by kind, for an Echo Sprite to echo.
	var out: Dictionary = {"damage": 0, "block": 0, "heal": 0, "poison": 0}
	for effect in effects:
		var kind: String = str(effect.get("kind", ""))
		if not out.has(kind):
			continue
		var amount: int = int(effect.get("raw", effect.get("amount", 0))) if kind == "damage" else int(effect.get("amount", 0))
		out[kind] = DeepRules.sat_add(int(out[kind]), maxi(0, amount))
	return out

static func _pet_act(state: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## A pet's throw, after its delver's rail: one face of its die, done at their target.
	var unit: Dictionary = pet(state, str(s.unit))
	if unit.is_empty() or int(unit.get("hp", 0)) <= 0 or done(state):
		return {}
	var owner: Dictionary = player(state, str(unit.get("owner", "")))
	if owner.is_empty() or bool(owner.get("downed", false)) or targetable(state.enemies).is_empty():
		return {}
	unit.firing_target = aim(owner)
	unit.hidden = false
	var faces: Array = DeepPets.faces(unit)
	if faces.is_empty():
		return {}
	var face: int = rng.randi_range(0, faces.size() - 1)
	var move: Dictionary = faces[face]
	unit.face = face
	var amount: int = DeepPets.amount(unit, move)
	var results: Array = []
	var said: Dictionary = {}
	match str(move.get("kind", "")):
		"damage":
			results = _apply(state, unit, {"kind": "damage", "amount": amount, "target": "enemy"}, rng)
		"damage_all":
			results = _apply(state, unit, {"kind": "damage", "amount": amount, "target": "enemies"}, rng)
		"block_owner":
			results = _apply(state, unit, {"kind": "block", "amount": amount, "target": "pet_owner"}, rng)
		"block_both":
			results = _apply(state, unit, {"kind": "block", "amount": amount, "target": "pet_owner"}, rng)
			results.append_array(_apply(state, unit, {"kind": "block", "amount": amount, "target": "self"}, rng))
		"heal_owner":
			results = _apply(state, unit, {"kind": "heal", "amount": amount, "target": "pet_owner"}, rng)
		"pyrite_after":
			unit.fetched = int(unit.get("fetched", 0)) + amount
			said.fetched = amount
		"stone_after":
			unit.dug = int(unit.get("dug", 0)) + 1
			said.dug = 1
		"cower":
			unit.hidden = true
			said.hidden = true
		"blink":
			results = _apply(state, unit, {"kind": "damage", "amount": amount, "target": "enemy"}, rng)
			unit.hidden = true
			said.hidden = true
		"gnaw":
			var bitten: Dictionary = enemy(state, aim(unit))
			if bitten.is_empty() or int(bitten.hp) <= 0:
				bitten = default_target(targetable(state.enemies))
			var off: int = int(bitten.get("block", 0)) if bool(move.get("all", false)) else amount
			if off > 0:
				results = _apply(state, unit, {"kind": "remove_block", "amount": off, "target": "enemy"}, rng)
			if not done(state):
				results.append_array(_apply(state, unit, {"kind": "damage", "amount": DeepPets.amount(unit, move, "then"), "target": "enemy"}, rng))
		"grip":
			results = _apply(state, unit, {"kind": "damage", "amount": amount, "target": "enemy"}, rng)
			if not done(state):
				results.append_array(_apply(state, unit, {"kind": "stun", "amount": 1, "target": "enemy"}, rng))
		"stun_all":
			results = _apply(state, unit, {"kind": "stun", "amount": 1, "target": "enemies"}, rng)
		"poison_all":
			results = _apply(state, unit, {"kind": "poison", "amount": amount, "target": "enemies"}, rng)
		"thorns_owner":
			results = _apply(state, unit, {"kind": "thorns", "amount": amount, "target": "pet_owner", "until": "next_turn"}, rng)
		"guard_thorns":
			results = _apply(state, unit, {"kind": "block", "amount": DeepPets.amount(unit, move, "block"), "target": "pet_owner"}, rng)
			results.append_array(_apply(state, unit, {"kind": "thorns", "amount": DeepPets.amount(unit, move, "thorns"), "target": "pet_owner", "until": "next_turn"}, rng))
		"echo":
			## The last gem its delver's rail fired, again, at a share.
			var last: Dictionary = owner.get("last_fire", {})
			var share: int = int(move.get("share", 25))
			for kind in ["damage", "poison"]:
				var echoed: int = DeepRules.sat_muldiv(int(last.get(kind, 0)), share, 100)
				if echoed > 0 and not done(state):
					results.append_array(_apply(state, unit, {"kind": kind, "amount": echoed, "target": "enemy"}, rng))
			for kind in ["block", "heal"]:
				var echoed: int = DeepRules.sat_muldiv(int(last.get(kind, 0)), share, 100)
				if echoed > 0:
					results.append_array(_apply(state, unit, {"kind": kind, "amount": echoed, "target": "pet_owner"}, rng))
			said.echo = last.duplicate()
	unit.dealt_turn = 0
	for hit in results:
		if str(hit.get("kind", "")) == "damage":
			unit.dealt_turn = int(unit.dealt_turn) + int(hit.get("hp_loss", 0))
	_check_outcome(state)
	var fields: Dictionary = {"unit": str(unit.id), "owner": str(owner.id), "face": face, "faces": faces.size(), "die": str(unit.get("die", "D4")),
		"move": str(move.get("name", "")), "move_kind": str(move.get("kind", "")), "glyph": str(move.get("glyph", "")), "amount": amount,
		"words": DeepPets.face_words(unit, move), "effects": results, "hidden": bool(unit.get("hidden", false)), "duration": BASE_DURATION.enemy_move + 0.35}
	fields.merge(said)
	return _event(state, "pet_move", fields)

static func _test_vow(unit: Dictionary, vow: String) -> void:
	## A delver under the Oath Stone's vow (DeepDescent's `run_mods.oath`) has just done what it
	## forbids: the fight notes it, and the run breaks the oath when the fight settles.
	var oath: Dictionary = unit.get("run_mods", {}).get("oath", {})
	if oath.is_empty() or bool(oath.get("broken", false)) or bool(oath.get("kept", false)):
		return
	if (oath.get("vows", []) as Array).has(vow) and str(unit.get("oath_break", "")).is_empty():
		unit.oath_break = vow
