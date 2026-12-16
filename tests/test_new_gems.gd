extends SceneTree
## The October 2026 gems: each one fired for real, against the rules it was approved with.
const ConquestSheet = preload("res://view/inspect/conquest_sheet.gd")
var checks: int = 0
var failures: Array = []

func _init() -> void:
	blue()
	green()
	violet()
	red()
	white()
	gold()
	opals()
	r12()
	map_gems()
	print("New gems: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func setup(foes: int = 3, character: String = "ARDOR", keep_birthstone: bool = false) -> Dictionary:
	var party: Array = []
	for p in range(2):
		var bowl: Array = []
		for i in range(5):
			bowl.append(DeepDice.make("D20", "p%d_d%d" % [p, i]))
		var unit: Dictionary = DeepBattle.make_player("p%d" % p, "Player", character, [], bowl)
		## Rainbow sockets: every gem rings, so these fights count Resonance by the gems alone
		## (only a lit gem rings since November 18, 2026; tests/test_battle.gd reads that).
		unit.sockets = unit.sockets.map(func(_socket: Variant) -> String: return "RAINBOW")
		unit.passive = {}
		if not keep_birthstone:
			unit.birthstone = {}
		unit.hp = 1000
		unit.max_hp = 1000
		unit.ore = 100
		unit.haul = []
		party.append(unit)
	var rng: Dictionary = DeepRng.streams(23, ["dice", "creatures"])
	var keys: Array = []
	keys.resize(foes)
	keys.fill("CAVE_TICK")
	var state: Dictionary = DeepBattle.begin(party, keys, {"depth": 1}, rng.dice, rng.creatures)
	for foe in state.enemies:
		foe.hp = 1000
		foe.max_hp = 1000
		foe.block = 0
		foe.statuses = {}
	var player: Dictionary = state.players[0]
	player.target = str(state.enemies[0].id)
	player.firing_target = player.target
	player.resonance = 0
	player.statuses = {}
	player.block = 0
	return {"state": state, "player": player, "foe": state.enemies[0], "rng": rng}

func rolls(f: Dictionary, values: Array, held: bool = false) -> void:
	while f.player.hand.size() > values.size():
		f.player.hand.pop_back()
	for i in range(f.player.hand.size()):
		var roll: Dictionary = f.player.hand[i]
		roll.value = int(values[i])
		roll.face = int(values[i]) - 1
		roll.kind = "plain"
		roll.top = 20
		roll.held = held
		roll.rerolls = 0 if held else 1
		roll.phantom = false

func equip(f: Dictionary, key: String, at: int = 0, flawless: bool = false, carat: int = 1, cut: int = 4) -> void:
	## A Rainbow socket: the gem rings plain, so these counts are the gems' own.
	while f.player.rail.size() <= at:
		f.player.rail.append(null)
		f.player.sockets.append("RAINBOW")
	f.player.sockets[at] = "RAINBOW"
	f.player.rail[at] = DeepStone.make(key, carat, cut, 5 if flawless else 3, [], {}, "gem%d" % at)

func fire(f: Dictionary, key: String, values: Array = [], flawless: bool = false, carat: int = 1, held: bool = false) -> Dictionary:
	equip(f, key, 0, flawless, carat)
	if not values.is_empty():
		rolls(f, values, held)
	return DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)

func fired(event: Dictionary) -> bool:
	return str(event.get("kind", "")) == "gem_fire"

# --- Blue -----------------------------------------------------------------------------------------

func blue() -> void:
	var f: Dictionary = setup()
	check(fired(fire(f, "CALTROP", [1, 3, 5, 2, 4])) and int(f.player.statuses.get("spikes", 0)) == 3, "Caltrop: a Spikes for every odd die")
	DeepBattle._reset_defenses(f.player)
	check(int(f.player.statuses.get("spikes", 0)) == 3, "and they last past the Block reset")
	f = setup()
	fire(f, "CALTROP", [1, 3, 5, 2, 4], true)
	check(int(f.player.statuses.spikes) == 4 and int(f.player.block) == 4, "Flawless Caltrop gains Block equal to all its Spikes, the new ones included")

	f = setup()
	check(fired(fire(f, "BEZEL", [5, 5, 3, 3, 1])) and int(f.player.block) == 8, "Bezel: Block equal to both pair values")
	check(int(f.player.statuses.get("ward", 0)) == 1 and int(f.state.players[1].statuses.get("ward", 0)) == 1, "and every ally gains a Ward")

	f = setup()
	fire(f, "HARDENING", [1, 2, 3, 4, 5])
	var first: int = int(f.player.block)
	fire(f, "HARDENING", [1, 2, 3, 4, 5])
	fire(f, "HARDENING", [1, 2, 3, 4, 5])
	check(first == 3 and int(f.player.block) == 3 + 4 + 5, "Hardening: 3 Block, then a point more for every fire (every second fire November 17 to December 2, 2026)")
	check(int(f.player.run_counts.get("gem0", 0)) == 3, "its fires are counted on the unit for the run")

	f = setup()
	f.player.block = 40
	check(fired(fire(f, "BASH", [20, 1, 2, 3, 4])) and int(f.player.block) == 60 and int(f.foe.hp) == 970, "Bash: Block equal to the highest roll, then half your Block as damage, the Block kept (balance review G4, December 14, 2026): %d Block, %d hp" % [int(f.player.block), int(f.foe.hp)])
	f = setup()
	fire(f, "BASH", [20, 1, 2, 3, 4], true)
	## Block 20 x 1.5 for a Flawless stone, then all of it on the steps (a Flawless stone's 1.5
	## magnitude is a sixth of a step: 116%).
	check(int(f.player.block) == 30 and int(f.foe.hp) == 1000 - 34, "a Flawless Bash deals all of its Block, its own included: %d Block, %d hp" % [int(f.player.block), int(f.foe.hp)])
	f = setup()
	f.player.block = 40
	var bash: Dictionary = DeepStone.make("BASH", 1, 4, 3)
	check(DeepStone.total_amount(DeepStone.evaluate(bash, [roll_of(0, 20), roll_of(1, 2)])) == 20, "what an Echo repeats of a Bash is its Block: its blow is a share until it lands")

	f = setup()
	f.player.block = 40
	check(fired(fire(f, "FORTIFY", [5, 5, 5, 2, 2])) and int(f.player.block) == 60, "Fortify: half your Block again")

	f = setup()
	equip(f, "CHAINMAIL", 0)
	equip(f, "STRIKE", 1)
	rolls(f, [5, 5, 3, 2, 1])
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	check(int(f.player.block) == 0, "Chainmail does not pay for itself")
	DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
	check(int(f.player.block) == 2, "Chainmail: the gem after it gives 2 Block")
	DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
	check(f.player.get("after_fire", []).is_empty(), "and it ends with the turn")

	f = setup()
	equip(f, "REBOUND", 0)
	equip(f, "GUARD", 1)
	rolls(f, [1, 2, 3, 4, 5])
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	DeepBattle._apply(f.state, f.player, {"kind": "block", "target": "self", "amount": 5}, f.rng.dice)
	check(int(f.foe.hp) == 997, "Rebound: every Block gained this turn hits the target for 3")
	DeepBattle._apply(f.state, f.state.players[1], {"kind": "block", "target": "allies", "amount": 5}, f.rng.dice)
	check(int(f.foe.hp) == 994, "Block an ally gives counts too")

# --- Green ----------------------------------------------------------------------------------------

func green() -> void:
	var f: Dictionary = setup()
	check(fired(fire(f, "LICHEN", [1, 2, 3, 4, 5], false, 1, true)) and int(f.player.statuses.get("regeneration", 0)) == 2, "Lichen: 2 Regeneration for kept dice")
	f = setup()
	fire(f, "LICHEN", [1, 2, 3, 4, 5], true, 1, true)
	check(int(f.player.statuses.get("regeneration", 0)) in [1, 2], "Flawless Lichen: its 3 Regeneration ticks at once, a stack gone for each tick")

	f = setup()
	f.player.hp = 990
	check(fired(fire(f, "WELLSPRING", [20, 20, 20, 20, 20])) and int(f.player.hp) == 1000 and int(f.player.block) == 40, "Wellspring: half the total healed, what spills past full becomes Block")

	f = setup()
	f.player.hp = 500
	f.player.dealt = 100
	check(fired(fire(f, "THIRST", [1, 2, 3, 4, 5])) and int(f.player.hp) == 524, "Thirst: 24% of the damage dealt this turn, at Perfect (30% before November 13, 2026)")
	f = setup()
	f.player.dealt = 100
	fire(f, "THIRST", [1, 2, 3, 4, 5], true)
	## 24% grown by the stone's carat steps (Flawless's x1.5 is a sixth of a step), not the whole curve.
	check(int(f.foe.hp) == 1000 - int(floor(24.0 * (1.0 + DeepRules.carat_steps(1.5)))), "Flawless Thirst: healing past full health is dealt to the target: %d" % (1000 - int(f.foe.hp)))

	f = setup()
	check(fired(fire(f, "HEARTWOOD", [5, 5, 5, 5, 1])) and int(f.player.max_hp) == 1003 and int(f.player.hp) == 1003, "Heartwood: 3 max HP, and healed as much")
	check(not fired(fire(f, "HEARTWOOD", [5, 5, 5, 1, 2])), "and only on four of a kind")
	f = setup()
	fire(f, "HEARTWOOD", [5, 5, 5, 5, 1], true)
	check(int(f.foe.hp) == 1000 - 150, "Flawless Heartwood: a blow worth a tenth of the max health it had")

# --- Violet ---------------------------------------------------------------------------------------

func violet() -> void:
	var f: Dictionary = setup()
	check(fired(fire(f, "PETRIFY", [7, 7, 7, 7, 1])) and int(f.foe.hp) == 972 and int(f.foe.statuses.get("stun", 0)) == 1, "Petrify: the four dice as damage, and a stun")

	f = setup()
	f.state.enemies[1].statuses.poison = 5
	f.state.enemies[2].statuses.poison = 6
	check(fired(fire(f, "CONFLUENCE", [1, 2, 3, 4, 5])), "Confluence fires on low dice")
	check(int(f.state.enemies[1].statuses.poison) == 0 and int(f.state.enemies[2].statuses.poison) == 0, "every other creature's Poison is gathered")
	check(int(f.foe.hp) == 989 and int(f.foe.statuses.poison) == 10, "onto the target, which ticks once")

	f = setup()
	f.foe.statuses.poison = 20
	check(fired(fire(f, "FERMENT", [1, 3, 5, 7, 9])) and int(f.foe.statuses.poison) == 26, "Ferment: 30% more Poison on the target")

	f = setup()
	check(fired(fire(f, "HEMLOCK", [20, 2, 4, 6, 8])), "Hemlock fires on even dice")
	check(int(f.player.statuses.get("poison", 0)) == 20, "you take Poison equal to your highest die, unswollen")
	check(f.state.enemies.all(func(e: Dictionary) -> bool: return int(e.statuses.get("poison", 0)) == 40), "every enemy takes twice your Poison")

	f = setup()
	fire(f, "ARSENIC", [5, 5, 3, 3, 1])
	check(int(f.player.statuses.get("envenom", 0)) == 1, "Arsenic: one stack for the fight")
	DeepBattle._apply(f.state, f.player, {"kind": "damage", "target": "enemy", "amount": 10, "repeat": 3}, f.rng.dice)
	check(int(f.foe.statuses.get("poison", 0)) == 3, "every hit past Block poisons")
	f.foe.block = 100
	DeepBattle._apply(f.state, f.player, {"kind": "damage", "target": "enemy", "amount": 10}, f.rng.dice)
	check(int(f.foe.statuses.get("poison", 0)) == 3, "a hit the Block took does not")

	f = setup()
	equip(f, "CONTAGION", 0)
	equip(f, "GUARD", 1)
	rolls(f, [1, 5, 5, 6, 7])
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
	check(int(f.foe.statuses.get("poison", 0)) == 1, "Contagion: the gem after it poisons the target")

# --- Red ------------------------------------------------------------------------------------------

func red() -> void:
	var f: Dictionary = setup()
	check(fired(fire(f, "CREST", [20, 20, 3, 4, 5])) and int(f.foe.hp) == 1000 - 160, "Crest: four times the crowns' total at Perfect")
	f = setup()
	fire(f, "CREST", [20, 20, 3, 4, 5], true)
	check(int(f.player.gold) >= 40, "Flawless Crest: every crown pays its value in Pyrite")

	f = setup()
	f.player.hp = 600
	check(fired(fire(f, "GRUDGE", [1, 2, 3, 4, 5])) and int(f.foe.hp) == 1000 - 320, "Grudge: 80% of the missing health at Perfect")
	f = setup()
	f.player.hp = 600
	fire(f, "GRUDGE", [1, 2, 3, 4, 5], false, 13)
	check(int(f.foe.hp) == 1000 - 640, "a 13-carat Grudge reads its share on the steps, twice 80%% (not the whole curve's four times; balance review G3, December 14, 2026): %d hp" % int(f.foe.hp))

	f = setup()
	fire(f, "HONE", [1, 2, 3, 4, 5])
	fire(f, "HONE", [1, 2, 3, 4, 5])
	fire(f, "HONE", [1, 2, 3, 4, 5])
	check(int(f.foe.hp) == 1000 - 4 - 5 - 6, "Hone: 4, then a point more for every fire (every second fire November 17 to December 2, 2026)")

	f = setup()
	var flurry: Dictionary = fire(f, "FLURRY", [5, 5, 1, 2, 3])
	check(fired(flurry) and int(f.foe.hp) == 990 and flurry.effects.size() == 5, "Flurry: five hits of 2 for a pair of 5s")

	f = setup()
	check(fired(fire(f, "TEMPER", [12, 1, 2, 3, 4])) and int(f.player.statuses.get("strength", 0)) == 1, "Temper: Strength for a high die")
	DeepBattle._apply(f.state, f.player, {"kind": "damage", "target": "enemy", "amount": 10, "repeat": 2}, f.rng.dice)
	check(int(f.foe.hp) == 1000 - 22, "and every blow deals a point more")
	## A die showing 12 / 11 / 10 / 9 / 8 by Cut since the balance review of December 14, 2026 (was 20 down to 12).
	check(not fired(fire(f, "TEMPER", [7, 1, 2, 3, 4])), "a Perfect Temper needs an 8")

	f = setup()
	check(fired(fire(f, "BLOODLETTING", [2, 4, 6, 8, 10])) and int(f.player.hp) == 996 and is_equal_approx(float(f.player.amplify), 1.5), "Bloodletting: 4 health for 50% on the next gem")
	f.player.hp = 3
	var dark: Dictionary = fire(f, "BLOODLETTING", [2, 4, 6, 8, 10])
	check(not fired(dark) and str(dark.get("reason", "")) == "Not enough health." and int(f.player.hp) == 3, "and never the last of it")

	f = setup()
	f.player.fight_resonance = 40
	check(fired(fire(f, "CRESCENDO", [1, 2, 3, 4, 5])) and int(f.foe.hp) == 980, "Crescendo: half of the fight's Resonance at Perfect")
	f = setup()
	var rail: Dictionary = {"kind": "rail_end", "unit": f.player.id}
	f.player.resonance = 7
	DeepBattle._perform(f.state, rail, f.rng.dice, f.rng.creatures)
	check(int(f.player.fight_resonance) == 7, "every rail's Resonance goes on the fight's tally")

# --- White ----------------------------------------------------------------------------------------

func white() -> void:
	var f: Dictionary = setup()
	fire(f, "SEDIMENT", [9, 4, 12, 15, 18])
	check(f.player.hand.size() == 6 and bool(f.player.hand[5].phantom) and int(f.player.hand[5].value) == 4, "Sediment: a phantom of the lowest die")
	f = setup()
	fire(f, "SEDIMENT", [9, 4, 12, 15, 18], true)
	check(int(f.player.hand[5].value) == 1, "Flawless Sediment's phantom shows a 1")

	f = setup()
	fire(f, "OVERTURN", [1, 14, 12, 15, 18])
	check(int(f.player.hand[0].value) == 20, "Overturn: a 1 on a d20 is turned to its 20")

	f = setup()
	f.player.resonance = 10
	check(fired(fire(f, "LODESTONE", [1, 2, 3, 4, 9])) and int(f.player.statuses.get("charged", 0)) == 3, "Lodestone: 30% of the Resonance stored at Perfect")
	f = setup()
	f.player.resonance = 10
	fire(f, "LODESTONE", [1, 2, 3, 4, 9], false, 24)
	check(int(f.player.statuses.get("charged", 0)) <= 11, "never more than the Resonance there is: %d" % int(f.player.statuses.get("charged", 0)))

	f = setup(3, "ARDOR", true)
	f.player.resonance = 10
	fire(f, "BIRTHRIGHT", [1, 2, 3, 4, 5])
	var queued: Array = f.state.queue.filter(func(q: Dictionary) -> bool: return str(q.get("kind", "")) == "birthstone")
	check(queued.size() == 1 and int(queued[0].get("share", 0)) == 100 and bool(queued[0].get("replay", false)), "Birthright: the Birthstone queued now, at its share, as a replay")

	f = setup()
	check(fired(fire(f, "TUMBLE", [1, 2, 3, 4, 5])) and f.player.hand.size() == 6 and bool(f.player.hand[5].phantom) and str(f.player.hand[5].shape) == "D6", "Tumble: a phantom d6 on a poor throw")
	check(not fired(fire(f, "TUMBLE", [20, 20, 20, 20, 20])), "and not on a good one")

	f = setup()
	f.player.fired_colors = [["RED"], ["BLUE"], ["RED"]]
	fire(f, "SPECTRUM", [1, 2, 3, 4, 5])
	check(int(f.foe.hp) == 997 and int(f.player.block) == 3, "Spectrum: one gift a colour that fired")
	f = setup()
	f.player.fired_colors = [["RED"], ["BLUE"], ["RED"]]
	fire(f, "SPECTRUM", [1, 2, 3, 4, 5], true)
	check(int(f.foe.hp) == 1000 - 9, "Flawless Spectrum counts every gem: two Reds, twice the damage, swollen by Flawless")
	invert()
	terrace()

func turn_around(f: Dictionary, did: Dictionary, carat: int = 1, flawless: bool = false) -> Dictionary:
	## An Invert at socket 1 reading what the gem at socket 0 is said to have done.
	equip(f, "CASCADE", 0)
	equip(f, "INVERT", 1, flawless, carat)
	f.player.gem_results = {"gem0": did}
	rolls(f, [5, 5, 1, 2, 3])
	return DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)

func pair_then_invert(f: Dictionary, left: String, values: Array) -> Dictionary:
	## The gem at socket 0 fires for real on this hand, then the Invert after it.
	equip(f, left, 0)
	equip(f, "INVERT", 1)
	rolls(f, values)
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	return DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)

func invert() -> void:
	## Each thing it reads, turned around at half.
	var f: Dictionary = setup()
	check(fired(turn_around(f, {"damage": 10})) and int(f.player.block) == 5, "Invert: damage dealt becomes Block")
	f = setup()
	turn_around(f, {"block": 10})
	check(int(f.foe.hp) == 995, "Block gained becomes damage on the target")
	f = setup()
	turn_around(f, {"block": 6, "retain": 4})
	check(int(f.foe.hp) == 995, "Retain counts as Block")
	f = setup()
	turn_around(f, {"heal": 10})
	check(int(f.foe.statuses.get("poison", 0)) == 5, "healing becomes Poison on the target")
	f = setup()
	turn_around(f, {"regeneration": 4})
	check(int(f.foe.statuses.get("poison", 0)) == 2, "Regeneration becomes Poison too")
	f = setup()
	f.player.hp = 900
	turn_around(f, {"poison": 10})
	check(int(f.player.hp) == 905, "Poison applied becomes healing")
	f = setup()
	turn_around(f, {"spikes": 10})
	check(int(f.foe.statuses.get("marked", 0)) == 5, "Spikes become Marked on the target")
	f = setup()
	turn_around(f, {"marked": 10})
	check(int(f.player.statuses.get("spikes", 0)) == 5, "Marked becomes Spikes")
	f = setup()
	turn_around(f, {"strength": 10})
	check(int(f.foe.statuses.get("curse", 0)) == 5, "Strength becomes Curse on the target")
	f = setup()
	turn_around(f, {"curse": 4})
	check(int(f.player.statuses.get("strength", 0)) == 2, "Curse becomes Strength")
	f = setup()
	var small: Dictionary = turn_around(f, {"damage": 1})
	check(fired(small) and int(f.player.block) == 0 and bool(small.effects[0].get("nothing", false)), "a share that rounds down to nothing gives nothing")

	## Its share grows by carat steps; Flawless is all of it.
	for spec in [[1, 50], [13, 100], [24, 200]]:
		f = setup()
		turn_around(f, {"damage": 100}, int(spec[0]))
		check(int(f.player.block) == int(spec[1]), "at %d carats it gives back %d%%: %d" % [int(spec[0]), int(spec[1]), int(f.player.block)])
		check(DeepStone.text(f.player.rail[1]).contains("%d%%" % int(spec[1])), "and its card says so: " + DeepStone.text(f.player.rail[1]))
	f = setup()
	turn_around(f, {"damage": 100}, 1, true)
	## Flawless also swells the stone's magnitude by half, which a carat step reads (116%).
	check(int(f.player.block) == 116, "Flawless: all of it, and the Flawless weight on top: %d" % int(f.player.block))
	f = setup()
	turn_around(f, {"damage": 100}, 13, true)
	check(int(f.player.block) >= 200, "Flawless at 13 carats: twice it at least: %d" % int(f.player.block))

	## It stays dark with nothing beside it to turn around, even when forced.
	f = setup()
	equip(f, "INVERT", 1)
	rolls(f, [5, 5, 1, 2, 3])
	check(not fired(DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)), "dark with the socket before it empty")
	check(not fired(DeepBattle.resolve_gem(f.state, f.player, 1, {"force": true}, f.rng.dice)), "even when it is forced to fire")
	f = setup()
	equip(f, "INVERT", 0)
	rolls(f, [5, 5, 1, 2, 3])
	check(not fired(DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)), "dark in the first socket")
	f = setup()
	var dark: Dictionary = pair_then_invert(f, "TEMPER", [5, 5, 1, 2, 3])
	check(not fired(dark) and str(dark.get("reason", "")).contains("turn around"), "dark when the gem before it fizzled: " + str(dark.get("reason", "")))
	f = setup()
	check(not fired(pair_then_invert(f, "CASCADE", [5, 5, 1, 2, 3])), "dark when the gem before it only gave a reroll")
	f = setup()
	f.foe.statuses.ward = 1
	check(not fired(pair_then_invert(f, "VENOM", [6, 6, 1, 2, 3])), "dark when Ward turned the gem before it's Poison away")
	f = setup()
	check(not fired(pair_then_invert(f, "TITHE", [6, 6, 1, 2, 3])), "Pyrite turns into nothing")

	## What it reads is what really happened.
	f = setup()
	f.foe.block = 4
	equip(f, "STRIKE", 0)
	equip(f, "INVERT", 1)
	rolls(f, [5, 5, 1, 2, 3])
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	var landed: int = 1000 - int(f.foe.hp) + 4
	DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
	check(landed > 4 and int(f.player.block) == landed / 2, "Strike's damage, Block knocked off included, comes back as Block: %d of %d" % [int(f.player.block), landed])
	f = setup()
	pair_then_invert(f, "GUARD", [6, 6, 1, 2, 3])
	check(int(f.foe.hp) == 997, "Guard's 6 Block comes back as 3 damage")
	f = setup()
	f.player.hp = 997
	pair_then_invert(f, "MEND", [6, 6, 7, 7, 6])
	check(int(f.foe.statuses.get("poison", 0)) == 1, "Mend's healing past full is not counted: 3 healed, 1 Poison")
	f = setup()
	f.player.hp = 900
	pair_then_invert(f, "VENOM", [6, 6, 1, 2, 3])
	check(int(f.player.hp) == 903 and int(f.foe.statuses.get("poison", 0)) == 6, "Venom's 6 Poison comes back as 3 healing")
	f = setup()
	pair_then_invert(f, "ETCH", [6, 6, 1, 2, 3])
	check(int(f.player.statuses.get("spikes", 0)) == 1, "Etch's 2 Marked come back as 1 Spikes")

	## Only the most recent go counts, and a replay reads it again.
	f = setup()
	equip(f, "GUARD", 0)
	equip(f, "INVERT", 1)
	rolls(f, [8, 8, 1, 2, 3])
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	rolls(f, [4, 4, 1, 2, 3])
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
	check(int(f.foe.hp) == 998, "it reads the gem before it's latest go (4 Block, not 8)")
	DeepBattle.resolve_gem(f.state, f.player, 1, {"retrigger": true}, f.rng.dice)
	check(int(f.foe.hp) == 996, "and a replay of the Invert reads that go again")
	DeepBattle._perform(f.state, {"kind": "rail_begin", "unit": f.player.id}, f.rng.dice, f.rng.creatures)
	check(f.player.get("gem_results", {}).is_empty(), "what the gems did is forgotten as the next rail begins")

	## The forecast sees it too.
	f = setup()
	equip(f, "GUARD", 0)
	equip(f, "INVERT", 1)
	rolls(f, [6, 6, 1, 2, 3])
	var ahead: Dictionary = DeepBattle.forecast(f.state, f.player.id)
	check(bool(ahead.sockets[1].active) and int(ahead.totals.damage) == 3, "the forecast lights the Invert and counts its damage: %d" % int(ahead.totals.damage))
	check(int(f.foe.hp) == 1000 and int(f.player.block) == 0, "and changes nothing")
	f = setup()
	equip(f, "TEMPER", 0)
	equip(f, "INVERT", 1)
	rolls(f, [6, 6, 1, 2, 3])
	check(not bool(DeepBattle.forecast(f.state, f.player.id).sockets[1].active), "and leaves it dark when the gem before it will not fire")

func terrace() -> void:
	## Terrace (November 19, 2026): a phantom die one above your highest die.
	var f: Dictionary = setup()
	check(fired(fire(f, "TERRACE", [1, 4, 5, 6, 6])) and f.player.hand.size() == 6, "Terrace: one phantom at 1 ct")
	var ghost: Dictionary = f.player.hand[5]
	check(bool(ghost.phantom) and int(ghost.value) == 7 and str(ghost.shape) == "D20" and str(ghost.source_id) == "", "it shows one above the highest die, the size of the die it steps from: %s" % str(ghost))
	check(int(DeepHand.analyze(f.player.hand).straight.length) == 4, "and 4-5-6 becomes a straight of four")

	f = setup()
	fire(f, "TERRACE", [1, 4, 5, 6, 6], false, 13)
	var shown: Array = f.player.hand.slice(5).map(func(r: Dictionary) -> int: return int(r.value))
	check(shown == [7, 8], "13 ct: two goes, each one above the last: %s" % str(shown))
	check(int(DeepHand.analyze(f.player.hand).straight.length) == 5, "a straight of five")

	f = setup()
	rolls(f, [1, 2, 3, 6, 6])
	for roll in f.player.hand:
		roll.shape = "D6"
		roll.top = 6
	equip(f, "TERRACE", 0)
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	ghost = f.player.hand[5]
	check(int(ghost.value) == 7 and str(ghost.shape) == "D8" and int(ghost.top) == 8, "a 7 above a d6 is a d8: %s" % str(ghost))

	f = setup()
	rolls(f, [1, 4, 5, 6, 6])
	f.player.hand[0].kind = "wild"
	equip(f, "TERRACE", 0)
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	check(int(f.player.hand[5].value) == 21 and str(f.player.hand[5].shape) == "D24", "a wild reads as its top: a 21, a size up: %s" % str(f.player.hand[5]))

	f = setup()
	fire(f, "TERRACE", [3, 4, 5, 9, 11], true)
	shown = f.player.hand.slice(5).map(func(r: Dictionary) -> int: return int(r.value))
	check(shown == [12, 2], "Flawless: one above the highest, one below the lowest: %s" % str(shown))
	check(int(DeepHand.analyze(f.player.hand).straight.length) == 4, "the 2 makes 2-3-4-5")
	f = setup()
	fire(f, "TERRACE", [3, 4, 5, 9, 11], true, 24)
	shown = f.player.hand.slice(5).map(func(r: Dictionary) -> int: return int(r.value))
	## Flawless swells the goes as it swells every number, so a heavy one climbs past four.
	var climbs: bool = shown.size() >= 5 and int(shown.back()) == 2
	for index in range(shown.size() - 1):
		climbs = climbs and int(shown[index]) == 12 + index
	check(climbs, "a heavy Flawless stone climbs several steps and goes down once: %s" % str(shown))
	f = setup()
	fire(f, "TERRACE", [1, 4, 5, 9, 11], true)
	check(f.player.hand.size() == 6, "nothing under 1")

	f = setup()
	equip(f, "TERRACE", 0, false, 1, 0)
	rolls(f, [1, 1, 2, 3, 4])
	check(not fired(DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)), "a Poor Terrace wants five different values")
	f = setup()
	equip(f, "TERRACE", 0, false, 1, 0)
	rolls(f, [1, 5, 2, 3, 4])
	check(fired(DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)) and int(f.player.hand[5].value) == 6, "and fires on them")

	## Barrage after it counts the phantoms in the straight.
	f = setup()
	equip(f, "TERRACE", 0, false, 13)
	equip(f, "BARRAGE", 1)
	rolls(f, [1, 4, 5, 6, 6])
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	var before: int = int(f.foe.hp)
	DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
	check(before - int(f.foe.hp) == (4 + 5 + 6 + 7 + 8) + 5 * 2, "Barrage after a 13 ct Terrace hits five times, each its die plus 2: %d" % (before - int(f.foe.hp)))

# --- Gold -----------------------------------------------------------------------------------------

func gold() -> void:
	var f: Dictionary = setup()
	check(not fired(fire(f, "PLACER", [1, 2, 3, 4, 5])), "Placer stays dark until something has died")
	f.state.turn_kills = 2
	fire(f, "PLACER", [1, 2, 3, 4, 5], false, 24)
	check(int(f.player.get("placer_drops", 0)) == 8, "a heavy Placer finds stones for every kill: %d" % int(f.player.get("placer_drops", 0)))
	f = setup()
	f.foe.hp = 5
	DeepBattle._apply(f.state, f.player, {"kind": "damage", "target": "enemy", "amount": 50}, f.rng.dice)
	check(int(f.state.get("turn_kills", 0)) == 1, "a creature falling is counted for the turn")
	DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
	check(int(f.state.get("turn_kills", 0)) == 0, "and the count starts over each turn")

	f = setup()
	check(fired(fire(f, "DIVIDEND", [1, 2, 3, 4, 5], false, 1, true)) and int(f.player.gold) == 10, "Dividend: a Pyrite for every 10 carried, up to 10")

	f = setup()
	fire(f, "GILDING", [20, 1, 2, 3, 4])
	check(str(f.player.dice[0].faces[19].get("kind", "")) == "golden", "Gilding: the face the highest die shows is Golden")
	fire(f, "GILDING", [20, 1, 2, 3, 4])
	check(str(f.player.dice[1].faces[0].get("kind", "")) != "golden", "a face already Golden passes to the next highest die")

	f = setup()
	var rattle: Dictionary = fire(f, "RATTLE", [1, 12, 13, 14, 15])
	check(fired(rattle) and bool(f.player.hand[0].get("rethrown", false)) and int(f.player.hand[0].rerolls) == 1, "Rattle: the lowest die is thrown again, no reroll counted")

# --- Opals ----------------------------------------------------------------------------------------

func opals() -> void:
	var f: Dictionary = setup()
	f.player.resonance = 6
	check(fired(fire(f, "PINFIRE", [1, 2, 3, 4, 5])) and int(f.player.resonance) == 6 + 1 + 6, "Pinfire: as much Resonance again as the rail had")
	f = setup()
	f.player.resonance = 6
	equip(f, "PINFIRE", 0, true)
	equip(f, "STRIKE", 1)
	rolls(f, [1, 2, 3, 4, 5])
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	var before: int = int(f.player.resonance)
	DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
	check(int(f.player.resonance) - before == 2, "Flawless Pinfire: every gem after it rings twice as loud")

	f = setup()
	f.player.resonance = 6
	check(fired(fire(f, "CONTRA_LUZ", [1, 2, 3, 4, 5])) and f.player.hand.size() == 6, "Contra Luz: a phantom d6")
	var kept: int = int(f.player.hand[5].value)
	DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
	var carried: Array = f.player.hand.filter(func(r: Dictionary) -> bool: return bool(r.get("phantom", false)))
	check(carried.size() == 1 and int(carried[0].value) == kept, "its phantoms stay into the next turn, showing what they showed")
	f.player.hand = DeepDice.reroll(f.player.hand, f.player.dice, ["p0_d0", "p0_d1"], f.rng.dice)
	check(f.player.hand.filter(func(r: Dictionary) -> bool: return bool(r.get("phantom", false))).size() == 1, "a reroll leaves the kept phantom in the hand")
	DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
	check(f.player.hand.filter(func(r: Dictionary) -> bool: return bool(r.get("phantom", false))).is_empty(), "and go when it did not fire again")

	f = setup()
	f.player.dice[2] = DeepDice.make("D6", "small")
	for _time in range(3):
		f.player.resonance = 6
		fire(f, "HYDROPHANE", [1, 2, 3, 4, 5])
	check(str(f.player.dice[2].shape) == "D8" and int(f.player.dice[2].get("drops", 0)) == 0, "Hydrophane: three drops and the smallest die grows a size")
	f = setup()
	f.player.dice[2] = DeepDice.make("D6", "small")
	for _time in range(3):
		f.player.resonance = 6
		fire(f, "HYDROPHANE", [1, 2, 3, 4, 5], true)
	check(str(f.player.dice[2].shape) == "D4", "Flawless Hydrophane shrinks it instead")

# --- R12 reworks (December 1, 2026) ----------------------------------------------------------------

func roll_of(index: int, value: int, rerolled: bool = false, kind: String = "plain") -> Dictionary:
	return {"die_id": "r%d" % index, "key": "D20", "shape": "D20", "value": value, "face": value - 1, "kind": kind, "top": 20,
		"held": not rerolled, "rerolls": 1 if rerolled else 0, "locked": false, "explosions": 0, "engraving": "", "phantom": false}

func hits_of(event: Dictionary) -> Array:
	var out: Array = []
	for effect in event.get("effects", []):
		if str(effect.get("kind", "")) == "damage":
			out.append(int(effect.get("amount", 0)))
	return out

func r12() -> void:
	## Barrage: one hit for each die in the straight, its value plus 0 / 0 / 1 / 1 / 2 by Cut.
	var f: Dictionary = setup()
	equip(f, "BARRAGE", 0, false, 1, 4)
	rolls(f, [3, 4, 5, 6, 1])
	var event: Dictionary = DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	check(hits_of(event) == [5, 6, 7, 8] and int(f.foe.hp) == 1000 - 26, "a Perfect Barrage on 3-4-5-6 hits 5, 6, 7 and 8: %s" % str(hits_of(event)))
	f = setup()
	equip(f, "BARRAGE", 0, false, 1, 0)
	rolls(f, [2, 3, 4, 5, 6])
	event = DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	check(hits_of(event) == [2, 3, 4, 5, 6], "a Poor one on a straight of five adds nothing: %s" % str(hits_of(event)))
	f = setup()
	equip(f, "BARRAGE", 0, false, 1, 2)
	rolls(f, [7, 8, 9, 10, 1])
	event = DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	check(hits_of(event) == [8, 9, 10, 11], "a Good one adds 1 to each: %s" % str(hits_of(event)))
	check(DeepStone.text(f.player.rail[0]) == "Each die in the straight deals damage equal to the value it shows, plus 1.", "and its card says so: " + DeepStone.text(f.player.rail[0]))
	## The stone's weight goes on every hit, each floored on its own.
	f = setup()
	equip(f, "BARRAGE", 0, false, 13, 4)
	rolls(f, [3, 4, 5, 6, 1])
	var magnitude: float = float(DeepStone.effective(f.player.rail[0], DeepBattle.rail_context(f.state, f.player, 0)).magnitude)
	event = DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	var expected: Array = [3, 4, 5, 6].map(func(v: int) -> int: return DeepRules.sat_floor(float(v + 2) * magnitude))
	check(magnitude > 1.0 and hits_of(event) == expected, "a 13-carat Barrage weighs each hit: %s, %s" % [str(hits_of(event)), str(expected)])
	## Whatever changes the amount later changes each hit in proportion (an Echo's half).
	check(DeepRules.hit_amount({"amount": 3, "per_hit": [2, 4], "per_hit_ref": 3}, 1) == 4 and DeepRules.hit_amount({"amount": 6, "per_hit": [2, 4], "per_hit_ref": 3}, 1) == 8,
		"a hit follows its amount")
	check(DeepRules.effect_total({"amount": 6, "repeat": 2, "per_hit": [2, 4], "per_hit_ref": 3}) == 12, "and the hits add up")
	## Flawless: every hit past Block rings.
	f = setup()
	equip(f, "BARRAGE", 0, true, 1, 4)
	rolls(f, [3, 4, 5, 6, 1])
	f.player.resonance = 0
	event = DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	check(int(event.get("rung", 0)) == 4, "a Flawless Barrage's four hits ring four: %d" % int(event.get("rung", 0)))

	## Fury: the rerolled dice added up.
	f = setup()
	equip(f, "FURY", 0, false, 1, 4)
	rolls(f, [3, 4, 5, 6, 7])
	f.player.hand[0].rerolls = 0
	f.player.hand[0].held = true
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	check(int(f.foe.hp) == 1000 - (4 + 5 + 6 + 7), "Fury deals the total of the rerolled dice, the held 3 left out: %d" % (1000 - int(f.foe.hp)))
	check(DeepStone.text(f.player.rail[0]) == "Deal damage equal to the total of the dice you rerolled this turn.", "in those words")
	var twin_hand: Array = [roll_of(0, 9, true, "twin"), roll_of(1, 4, true), roll_of(2, 6, false)]
	var read: Dictionary = DeepHand.analyze(twin_hand)
	check(int(read.rerolled_total) == 22 and DeepRules.term("rerolled_total", {}, {"a": read}) == 22, "a rerolled Twin counts its number twice: %d" % int(read.rerolled_total))

	## The big-face bonus: count_at_least with `of`.
	var mixed: Array = [roll_of(0, 8), roll_of(1, 9), roll_of(2, 10, true), roll_of(3, 2, true), roll_of(4, 7, true)]
	var a: Dictionary = DeepHand.analyze(mixed)
	check(DeepRules.count_at_least(a, 8, "even") == 2 and DeepRules.count_at_least(a, 7, "odd") == 2 and DeepRules.count_at_least(a, 7) == 4,
		"8+ even: 8 and 10; 7+ odd: 9 and 7; 7+ of any: four")
	check(DeepRules.count_at_least(a, 7, "held") == 2 and DeepRules.count_at_least(a, 7, "rerolled") == 2, "7+ held: 8 and 9; rerolled: 10 and 7")
	check(a.held_ids == ["r0", "r1"] and a.rerolled_ids == ["r2", "r3", "r4"], "the hand names its held and rerolled dice")
	mixed[2].kind = "twin"
	a = DeepHand.analyze(mixed)
	check(DeepRules.count_at_least(a, 8, "even") == 3 and DeepRules.count_at_least(a, 7, "rerolled") == 3, "a Twin counts twice")
	mixed[2].kind = "wild"
	a = DeepHand.analyze(mixed)
	check(DeepRules.count_at_least(a, 8, "even") == 2 and DeepRules.count_at_least(a, 7, "odd") == 3, "a wild is either parity")
	mixed[2].kind = "plain"
	a = DeepHand.analyze(mixed)
	DeepHand.both_parities(a, 1)
	check(DeepRules.count_at_least(a, 7, "odd") == 4 and DeepRules.count_at_least(a, 8, "even") == 3, "after an Equinox every die is both")
	check(DeepRules.validate_expression({"term": "count_at_least", "value": 7, "of": "odd"}, "t").is_empty()
		and not DeepRules.validate_expression({"term": "count_at_least", "value": 7, "of": "blue"}, "t").is_empty()
		and not DeepRules.validate_expression({"term": "count_value", "value": 7, "of": "odd"}, "t").is_empty(), "`of` is checked")

	## Tempo, Anchor, Bloom, Caltrop: the big faces count twice.
	f = setup()
	fire(f, "TEMPO", [2, 4, 8, 10, 3])
	check(int(f.player.block) == (4 + 2) * 2, "Tempo: 2 Block for each even die, 4 for an 8 or 10: %d" % int(f.player.block))
	check(DeepStone.text(f.player.rail[0]) == "2 Block for every even die, 4 for one showing 8 or more.", "Tempo's words")
	f = setup()
	fire(f, "ANCHOR", [7, 8, 2, 3, 9], false, 1, true)
	check(int(f.player.block) == (5 + 3) * 2, "Anchor: 2 Block for each held die, 4 for a 7 or more: %d" % int(f.player.block))
	f = setup()
	equip(f, "ANCHOR", 0, false, 1)
	rolls(f, [7, 8, 2, 3, 9], true)
	f.player.hand[4].held = false
	f.player.hand[4].rerolls = 1
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	check(int(f.player.block) == (4 + 2) * 2, "a rerolled 9 is not held: %d" % int(f.player.block))
	check(DeepStone.text(f.player.rail[0]) == "2 Block for every die you did not reroll, 4 for one showing 7 or more.", "Anchor's words")
	f = setup()
	for unit in f.state.players:
		unit.hp = 500
	fire(f, "BLOOM", [7, 9, 1, 3, 2])
	check(int(f.player.hp) == 506 and int(f.state.players[1].hp) == 506, "Bloom: every ally healed 1 for each odd die, 2 for a 7 or more: %d" % int(f.player.hp))
	check(DeepStone.text(f.player.rail[0]) == "Heal every ally 1 for each odd die, 2 for one showing 7 or more.", "Bloom's words")
	f = setup()
	fire(f, "CALTROP", [7, 9, 1, 3, 2])
	check(int(f.player.statuses.get("spikes", 0)) == 6, "Caltrop: 1 Spikes for each odd die, 2 for a 7 or more: %d" % int(f.player.statuses.get("spikes", 0)))
	check(DeepStone.text(f.player.rail[0]) == "Gain 1 Spikes for every odd die, 2 for one showing 7 or more.", "Caltrop's words")
	f = setup()
	fire(f, "CALTROP", [7, 9, 1, 3, 2], true)
	check(int(f.player.statuses.get("spikes", 0)) > 6 and int(f.player.block) == int(f.player.statuses.spikes), "a Flawless Caltrop still gains Block equal to its Spikes")
	f = setup()
	fire(f, "TEMPO", [2, 4, 8, 10, 6], true)
	var all_even: int = int(f.player.block)
	f = setup()
	fire(f, "TEMPO", [2, 4, 8, 10, 3], true)
	check(all_even > 2 * int(f.player.block), "a Flawless Tempo on all even dice still gains twice as much: %d, %d" % [all_even, int(f.player.block)])

	## The high five wake on a die showing 10 / 9 / 8 / 7 / 6, by Cut.
	for key in ["BASH", "HEX", "GILDING", "REFRACT", "FACET"]:
		var trigger: Dictionary = DeepContent.skill(key).trigger
		check(str(trigger.kind) == "at_least" and trigger.ladder.map(func(v: Variant) -> int: return int(v)) == [10, 9, 8, 7, 6], "%s wakes on a high die" % key)
		for cut in range(5):
			var need: int = 10 - cut
			var gem: Dictionary = DeepStone.make(key, 1, cut, 3)
			var low: Array = [roll_of(0, need - 1), roll_of(1, 2), roll_of(2, 3)]
			var high: Array = [roll_of(0, need), roll_of(1, 2), roll_of(2, 3)]
			check(not DeepStone.evaluate(gem, low).active and DeepStone.evaluate(gem, high).active, "%s at Cut %d wants a %d" % [key, cut, need])
	check(DeepPatterns.words({"kind": "at_least", "ladder": [10, 9, 8, 7, 6]}, 0) == "A die showing at least 10.", "the trigger reads like the others: " + DeepPatterns.words({"kind": "at_least", "ladder": [10, 9, 8, 7, 6]}, 0))
	check(DeepPatterns.words(DeepContent.skill("APEX").trigger, 4).begins_with("A die showing at least"), "Apex says it the same way")

# --- The mine map's four (December 7, 2026) ---------------------------------------------------------

func gained_gold(f: Dictionary, flawless: bool = false, carat: int = 1, count: int = -1) -> int:
	equip(f, "ROOTSTOCK", 0, flawless, carat)
	if count >= 0:
		f.player.run_counts = {"gem0": count}
	rolls(f, [1, 2, 3, 4, 5])
	var before: int = int(f.player.get("gold", 0))
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	return int(f.player.get("gold", 0)) - before

func map_gems() -> void:
	# Bramble: Block from both pairs, and Thorns until the owner's next turn.
	var f: Dictionary = setup()
	check(fired(fire(f, "BRAMBLE", [5, 5, 3, 3, 1])) and int(f.player.block) == 8, "Bramble: Block equal to both pair values")
	check(int(f.player.statuses.get("thorns", 0)) == 2, "and 2 Thorns: %s" % str(f.player.statuses))
	DeepBattle._damage(f.state, f.foe, f.player, 5, f.rng.creatures)
	check(int(f.foe.statuses.get("poison", 0)) == 2 and int(f.player.block) == 3, "a creature's blow the Block stopped still takes 2 Poison")
	DeepBattle._damage(f.state, f.foe, f.player, 5, f.rng.creatures)
	check(int(f.foe.statuses.get("poison", 0)) == 4, "and every hit takes it again")
	DeepBattle._damage(f.state, f.player, f.foe, 5, f.rng.dice)
	check(int(f.foe.statuses.get("poison", 0)) == 4, "the owner's own blows lay none")
	DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
	check(int(f.player.statuses.get("thorns", 0)) == 0, "the Thorns fall away as the owner's next turn opens")
	f = setup()
	fire(f, "BRAMBLE", [5, 5, 3, 3, 1], false, 13)
	check(int(f.player.statuses.get("thorns", 0)) == 8, "a 13 ct Bramble lays 8 Thorns: %d" % int(f.player.statuses.get("thorns", 0)))
	f = setup()
	fire(f, "BRAMBLE", [5, 5, 3, 3, 1], true)
	var kept: int = int(f.player.statuses.get("thorns", 0))
	DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
	check(kept > 0 and int(f.player.statuses.get("thorns", 0)) == kept, "a Flawless Bramble's Thorns last the fight")
	fire(f, "BRAMBLE", [5, 5, 3, 3, 1], true)
	check(int(f.player.statuses.get("thorns", 0)) == kept * 2, "and stack as it fires again")

	# Rootstock: 1 Pyrite, and 1 more for every fire this run before it.
	f = setup()
	var paid: Array = [gained_gold(f), gained_gold(f), gained_gold(f)]
	check(paid == [1, 2, 3], "Rootstock: 1 Pyrite, then 2, then 3: %s" % str(paid))
	f = setup()
	check(gained_gold(f, false, 13, 9) == 20, "a 13 ct stone's tenth fire pays 10 by steps, x2")
	check(DeepStone.text(DeepStone.make("ROOTSTOCK", 13, 4, 3, [], {}, "t")) == "Gain 2 Pyrite, plus 2 for every time it has fired this run.", "its card says the stone's own numbers")
	var weight: float = 1.0 + DeepRules.carat_steps(DeepStone.effective(DeepStone.make("ROOTSTOCK", 1, 4, 5, [], {}, "t")).magnitude)
	f = setup()
	var tenth: int = gained_gold(f, true, 1, 9)
	var eleventh: int = gained_gold(f, true, 1, 10)
	check(tenth == 10 * int(floor(10.0 * weight)) and eleventh == int(floor(11.0 * weight)), "a Flawless Rootstock's tenth fire pays ten times over, the eleventh does not: %d, %d" % [tenth, eleventh])

	# Afterglow: every ally heals a share of the Resonance so far.
	f = setup()
	for unit in f.state.players:
		unit.hp = 900
	f.player.resonance = 10
	check(fired(fire(f, "AFTERGLOW", [1, 2, 3, 4, 5])), "Afterglow fires on a straight")
	check(int(f.player.hp) == 920 and int(f.state.players[1].hp) == 920, "every ally heals 200%% of the 10 Resonance at Perfect: %d, %d" % [int(f.player.hp), int(f.state.players[1].hp)])
	f = setup()
	f.player.resonance = 10
	fire(f, "AFTERGLOW", [1, 2, 3, 4, 5], true)
	var charged: Array = f.state.players.map(func(u: Dictionary) -> int: return int(u.statuses.get("charged", 0)))
	check(charged == [10, 10], "a Flawless Afterglow keeps healing past full as Charged, no more than the 10 Resonance it read: %s" % str(charged))

	# Gold Leaf: heal 1 for every 10 Pyrite carried, up to 10.
	f = setup()
	f.player.hp = 900
	check(fired(fire(f, "GOLD_LEAF", [5, 5, 5, 1, 2])) and int(f.player.hp) == 910, "Gold Leaf: 100 Pyrite heals 10")
	f = setup()
	f.player.hp = 900
	fire(f, "GOLD_LEAF", [5, 5, 5, 1, 2], true)
	check(int(f.player.hp) == 930, "Flawless: 1 for every 5, up to 20, at the Flawless weight: %d" % int(f.player.hp))

	# The fork sheet says what a mine is known for, its gems Red to White.
	check(ConquestSheet.gems_line("WARRENS", 12) == "Found here · 12 gems · Poison and growth", "the fork sheet's line: %s" % ConquestSheet.gems_line("WARRENS", 12))
	var laid: Array = ConquestSheet.by_color(DeepContent.mine("WARRENS").get("batch", []))
	var colors: Array = laid.map(func(k: Variant) -> int: return ConquestSheet.COLOR_ORDER.find(str(DeepContent.skill(str(k)).color)))
	var sorted_colors: Array = colors.duplicate()
	sorted_colors.sort()
	check(laid.size() == 12 and colors == sorted_colors, "and lays the gems out by color: %s" % str(laid))
