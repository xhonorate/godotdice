extends SceneTree
## Gem overhaul: real activations, ordering, spending, persistence and forecast isolation.
var checks: int = 0
var failures: Array = []

func _init() -> void:
	triggers()
	attacks()
	status_gems()
	lifeline()
	fortune()
	tailings()
	upgrades()
	edge_cases()
	persistence()
	weight()
	reworked_gems()
	print("Gem updates: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func setup(foes: int = 3, allies: int = 2) -> Dictionary:
	var party: Array = []
	for p in range(allies):
		var bowl: Array = []
		for i in range(5):
			bowl.append(DeepDice.make("D20", "p%d_d%d" % [p, i]))
		var unit: Dictionary = DeepBattle.make_player("p%d" % p, "Player", "ARDOR", [], bowl)
		unit.passive = {}
		unit.birthstone = {}
		unit.hp = 1000
		unit.max_hp = 1000
		unit.ore = 100
		unit.haul = []
		party.append(unit)
	var rng: Dictionary = DeepRng.streams(19, ["dice", "creatures"])
	var keys: Array = []
	keys.resize(foes)
	keys.fill("CAVE_TICK")
	var state: Dictionary = DeepBattle.begin(party, keys, {"depth": 1}, rng.dice, rng.creatures)
	for foe in state.enemies:
		foe.hp = 1000
		foe.max_hp = 1000
		foe.block = 0
	return {"state": state, "player": state.players[0], "foe": state.enemies[0], "rng": rng}

func rolls(f: Dictionary, values: Array) -> void:
	for i in range(f.player.hand.size()):
		var roll: Dictionary = f.player.hand[i]
		roll.value = int(values[i])
		roll.face = int(values[i]) - 1
		roll.kind = "plain"
		roll.top = 20
		roll.held = false
		roll.rerolls = 1

func equip(f: Dictionary, key: String, flawless: bool = false, cut: int = 4, at: int = 0, carat: int = 1) -> void:
	f.player.sockets[at] = "ANY"
	f.player.rail[at] = DeepStone.make(key, carat, cut, 5 if flawless else 3, [], {}, "gem%d" % at)

func cast(f: Dictionary, key: String, values: Array = [5, 5, 5, 2, 2], flawless: bool = false, cut: int = 4, carat: int = 1) -> Dictionary:
	equip(f, key, flawless, cut, 0, carat)
	rolls(f, values)
	f.player.firing_target = f.player.target
	return DeepBattle.resolve_gem(f.state, f.player, 0, {"dry": true}, f.rng.dice)

func hit(f: Dictionary, target: Dictionary, amount: int) -> Dictionary:
	return DeepBattle._damage(f.state, f.foe, target, amount, f.rng.dice)

func fire(f: Dictionary, key: String, values: Array, flawless: bool = false, cut: int = 4, carat: int = 1) -> Dictionary:
	## As the fight fires it, not a forecast: procs roll their chance, a Hex draws its debuffs.
	equip(f, key, flawless, cut, 0, carat)
	rolls(f, values)
	f.player.firing_target = f.player.target
	return DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)

func _debuff_stacks(foe: Dictionary) -> int:
	## Every stack of the five a Hex may draw that stands on a creature.
	return int(foe.statuses.get("stun", 0)) + int(foe.statuses.get("marked", 0)) + int(foe.statuses.get("clouded", 0)) + int(foe.get("stolen_dice", 0)) + int(foe.get("dread_turns", 0))

func _drawn(event: Dictionary) -> Array:
	return event.get("effects", []).filter(func(e: Dictionary) -> bool: return bool(e.get("drawn", false))).map(func(e: Dictionary) -> String: return str(e.kind))

func _share(f: Dictionary) -> int:
	## The share of missing health the Shelter in socket 0 gives, as its weight makes it.
	var magnitude: float = float(DeepStone.effective(f.player.rail[0], DeepBattle.rail_context(f.state, f.player, 0)).magnitude)
	return DeepRules.sat_floor(100.0 * (1.0 + DeepRules.carat_steps(magnitude)))

func reworked_gems() -> void:
	## Shelter (November 2026): every living ally, the one who fired it too, gains block equal to
	## their own missing health, its share growing by carat steps (x1 at one carat to x4 at 24).
	var f: Dictionary = setup(3, 3)
	var hurt: Array = [0, 300, 100]
	for i in range(3):
		f.state.players[i].hp = 1000 - int(hurt[i])
		f.state.players[i].block = 0
	var light: Dictionary = cast(f, "SHELTER", [5, 5, 2, 3, 4])
	check(light.kind == "gem_fire" and _share(f) == 100, "a one-carat Shelter gives 100% of the health missing")
	check(f.state.players.map(func(p: Dictionary) -> int: return int(p.block)) == [0, 300, 100], "each ally is shielded for exactly their own missing health, nothing at full: %s" % str(f.state.players.map(func(p: Dictionary) -> int: return int(p.block))))
	check(DeepStone.text(f.player.rail[0], DeepBattle.rail_context(f.state, f.player, 0)) == "Every ally gains Block equal to 100% of the health they are missing.", "and its card says so: %s" % DeepStone.text(f.player.rail[0], DeepBattle.rail_context(f.state, f.player, 0)))
	for p in f.state.players:
		p.block = 0
	cast(f, "SHELTER", [5, 5, 2, 3, 4], false, 4, 13)
	check(_share(f) == 200 and f.state.players.map(func(p: Dictionary) -> int: return int(p.block)) == [0, 600, 200], "a 13-carat Shelter (one carat step) gives twice the missing health: %s" % str(f.state.players.map(func(p: Dictionary) -> int: return int(p.block))))
	check(DeepStone.text(f.player.rail[0], DeepBattle.rail_context(f.state, f.player, 0)).contains("200% of the health"), "and its card reads the stone's share")
	for p in f.state.players:
		p.block = 0
	cast(f, "SHELTER", [5, 5, 2, 3, 4], false, 4, 24)
	check(_share(f) == 400 and int(f.state.players[1].block) == 1200, "a 24-carat Shelter gives four times the missing health: %d" % int(f.state.players[1].block))
	## Flawless: doubled while its owner is poisoned or burning (November 2026).
	for p in f.state.players:
		p.block = 0
		p.statuses.poison = 2
	cast(f, "SHELTER", [5, 5, 2, 3, 4], true)
	var share: int = _share(f)
	check(int(f.state.players[1].block) == 2 * (300 * share / 100) and int(f.state.players[2].block) == 2 * (100 * share / 100), "a poisoned Flawless Shelter shields each for twice their own missing health (share %d%%)" % share)
	check(DeepStone.flawless_text(f.player.rail[0], {}) == "Doubled if you are poisoned or burning.", "its Flawless line: %s" % DeepStone.flawless_text(f.player.rail[0], {}))
	## Hex: each go one stack of one debuff drawn at random from five; a one-carat stone has one go.
	const FIVE: Array = ["clouded", "die_steal", "dice_dread", "marked", "stun"]
	f = setup()
	var one: Dictionary = fire(f, "HEX", [20, 2, 3, 4, 5])
	var drawn: Array = _drawn(one)
	check(drawn.size() == 1 and FIVE.has(drawn[0]) and _debuff_stacks(f.foe) == 1, "a one-carat Hex lands exactly one of the five: %s" % str(drawn))
	check(DeepStone.text(f.player.rail[0], {}) == "Apply a random debuff: Clouded, Bound, Dread, Marked, or Stun.", "its card names the five")
	## A heavy stone has more goes (24 carats: four), each drawn on its own.
	f = setup()
	var heavy: Dictionary = fire(f, "HEX", [20, 2, 3, 4, 5], false, 4, 24)
	var many: Array = _drawn(heavy)
	check(many.size() == 4 and many.all(func(k: String) -> bool: return FIVE.has(k)) and _debuff_stacks(f.foe) == 4, "a 24-carat Hex draws four, every one from the list: %s" % str(many))
	## The same seed draws the same debuffs.
	var again: Dictionary = setup()
	check(_drawn(fire(again, "HEX", [20, 2, 3, 4, 5], false, 4, 24)) == many, "the same seed draws the same debuffs")
	## Over enough goes every one of the five comes up.
	var seen: Dictionary = {}
	for _time in range(20):
		for kind in _drawn(fire(f, "HEX", [20, 2, 3, 4, 5], false, 4, 24)):
			seen[kind] = true
	check(seen.size() == 5, "every one of the five is drawn in time: %s" % str(seen.keys()))
	## Combo Breaker turns a Stun, Bound, Clouded or Dread draw away as itself (it is not drawn
	## again), and the Marked draws still land.
	var broken: Dictionary = setup()
	broken.foe.statuses.ward = 0
	var stun_turned: bool = false
	var marked_landed: bool = false
	for _time in range(30):
		broken.foe.statuses.combo_breaker = 1
		var event: Dictionary = fire(broken, "HEX", [20, 2, 3, 4, 5], false, 4, 24)
		for result in event.get("effects", []):
			if not bool(result.get("drawn", false)):
				continue
			if str(result.kind) in DeepBattle.STOPPERS:
				check(bool(result.get("resisted", false)), "a %s draw is resisted under Combo Breaker" % str(result.kind))
				stun_turned = stun_turned or str(result.kind) == "stun"
			elif str(result.kind) == "marked":
				marked_landed = marked_landed or int(result.get("marked_after", 0)) > 0
	check(stun_turned and int(broken.foe.statuses.get("stun", 0)) == 0 and int(broken.foe.get("stolen_dice", 0)) == 0 and int(broken.foe.get("dread_turns", 0)) == 0 and int(broken.foe.statuses.get("clouded", 0)) == 0,
		"Combo Breaker resists a Stun draw, and no stopper landed")
	check(marked_landed and int(broken.foe.statuses.get("marked", 0)) > 0, "while the Marked draws land")
	## Flawless: then it loses 3 health (carat-scaled) for each different affliction on it, through
	## its block, swelled by nothing (a Curse on it, the Marks the Hex just drew) and spending no Mark.
	for spec in [[1, "one carat"], [13, "13 carats"]]:
		var g: Dictionary = setup()
		g.foe.block = 50
		g.foe.statuses.poison = 2
		g.foe.statuses.curse = 1
		var magnitude: float = 0.0
		var event: Dictionary = fire(g, "HEX", [20, 2, 3, 4, 5], true, 4, int(spec[0]))
		magnitude = float(DeepStone.effective(g.player.rail[0], DeepBattle.rail_context(g.state, g.player, 0)).magnitude)
		var count: int = DeepBattle.afflictions(g.foe)
		var expected: int = DeepRules.sat_muldiv(count, DeepRules.sat_floor(300.0 * magnitude), 100)
		var lost: Array = event.get("effects", []).filter(func(e: Dictionary) -> bool: return bool(e.get("lost_hp", false)))
		check(lost.size() == 1 and int(lost[0].hp_loss) == expected and int(lost[0].absorbed) == 0 and int(g.foe.block) == 50 and int(g.foe.hp) == 1000 - expected,
			"a Flawless Hex at %s loses %d (3 × x%.2f for each of %d afflictions) through its block: %s" % [str(spec[1]), expected, magnitude, count, str(lost)])
		check(count >= 3 and DeepStone.flawless_text(g.player.rail[0], {}) == "Target loses 3 health for each unique debuff on it.", "counting Poison, Curse and what it drew (%d), as its Flawless line says" % count)
		check(int(g.foe.statuses.get("marked", 0)) == _drawn(event).count("marked"), "and it spends none of the Marks it drew")
	## Afflictions are counted once each, every kind of them.
	var all: Dictionary = {"statuses": {"poison": 3, "burn": 1, "stun": 2, "curse": 1, "marked": 1, "dulled": 1, "clouded": 1, "festering": 1, "scorched": 1}, "dread_turns": 2, "stolen_dice": 1}
	check(DeepBattle.afflictions(all) == 11 and DeepBattle.afflictions({"statuses": {"ward": 3, "spikes": 2}}) == 0, "eleven kinds of affliction, each counted once; a Ward or Spikes is none")
	check(DeepBattle.afflictions({"statuses": {}, "clouded": [2]}) == 1 and DeepBattle.afflictions({"statuses": {"dread": 1}}) == 1, "a player's clouded socket and Dread count too")

func triggers() -> void:
	var f: Dictionary = setup()
	for cut in range(5):
		for spec in [["MEND", 3 + cut, false], ["THRIVE", 12 - cut, true], ["APEX", 20 - 2 * cut, true], ["GLIMMER", 3 + cut, false]]:
			var key: String = spec[0]
			var threshold: int = int(spec[1])
			equip(f, key, false, cut)
			var accepted: int = threshold - 1 if key == "GLIMMER" else threshold
			rolls(f, [accepted, accepted, accepted, accepted, accepted])
			check(DeepStone.evaluate(f.player.rail[0], f.player.hand).active, "%s Cut %d accepts its boundary" % [key, cut])
			var rejected: int = threshold - 1 if bool(spec[2]) else threshold + (0 if key == "GLIMMER" else 1)
			rolls(f, [rejected, rejected, rejected, rejected, rejected])
			check(not DeepStone.evaluate(f.player.rail[0], f.player.hand).active, "%s Cut %d rejects outside its boundary" % [key, cut])
	check(cast(f, "SAP", [1, 2, 3, 4, 5]).kind == "gem_fizzle", "Sap needs a triple")
	check(cast(f, "DOUBLE_DOWN", [1, 2, 3, 4, 5]).kind == "gem_fizzle", "Double Down needs two ones")
	check(cast(f, "DOUBLE_DOWN", [1, 1, 3, 4, 5]).kind == "gem_fire", "Double Down accepts two ones")
	check(DeepContent.skill("SPALL").rarity == "COMMON" and DeepContent.skill("ANCHOR").rarity == "COMMON", "rarities updated")
	check(DeepContent.section("skills").size() - DeepContent.transcendents().size() == 109, "all 109 skills that can be found are present (the mine map added four, December 7, 2026)")
	check(DeepContent.transcendents().size() == 11, "and the eleven that are only made at an altar")
	for key in ["CROSSCUT", "DETONATE", "SHELTER", "MORTAR", "SIPHON", "STAKE", "APEX", "ENRICH", "APPRAISE", "GILDED_ARMOR", "TAILINGS"]:
		check(DeepForge.skill_pool(DeepContent.mine("RIFT")).has(key), key + " is in the deepest pool")
	## Invert was set aside with these once; it came back on October 24, 2026 as the Reverse Image gem.
	for key in ["POULTICE", "UNDERTOW", "SILENCE", "LEVEL", "MYCELIUM"]:
		check(DeepContent.skill(key).is_empty(), key + " was not added")

func attacks() -> void:
	var f: Dictionary = setup()
	f.player.target = f.state.enemies[2].id
	f.state.enemies[2].hp = 1
	cast(f, "STRIKE", [6, 6, 6, 6, 6], true)
	check(int(f.state.enemies[1].hp) == 964 and int(f.foe.hp) == 1000, "Strike finds the left adjacent enemy even after killing the last enemy")
	f = setup()
	f.player.target = f.state.enemies[1].id
	f.state.enemies[1].hp = 1
	cast(f, "CLEAVE")
	check(int(f.foe.hp) == 995 and int(f.state.enemies[2].hp) == 995, "Cleave splashes both neighbors after a lethal main hit")
	f = setup()
	for foe in f.state.enemies:
		foe.hp = 10
	var event: Dictionary = cast(f, "OVERKILL", [20, 20, 20, 20, 20], true)
	check(event.effects.size() == 3 and f.state.outcome == "victory", "Overkill can kill the whole enemy row")
	f = setup()
	f.foe.hp = 10
	event = cast(f, "OVERKILL", [20, 20, 20, 20, 20], true)
	check(event.effects.size() == 2 and int(f.state.enemies[2].hp) == 1000, "Overkill stops chaining when a target survives")
	f = setup()
	f.player.hp = 500
	cast(f, "FURY", [1, 2, 3, 4, 5], true)
	check(int(f.foe.hp) == 967, "Fury applies 50% missing HP after the Flawless magnitude: floor(5 × 3 × 1.5) × 1.5 = 33")
	f = setup()
	f.player.block_lost = 40
	f.foe.block = 10
	cast(f, "RIPOSTE", [1, 2, 3, 4, 5], true)
	check(int(f.player.block) == 20, "Payback gives a quarter of the 80 HP actually lost")
	f = setup()
	f.foe.block = 4
	cast(f, "SHATTER")
	check(int(f.foe.hp) == 996 and int(f.foe.block) == 0, "Shatter deals actual Block removed")
	f = setup()
	f.foe.block = 150
	cast(f, "SHATTER", [5, 5, 5, 2, 2], true)
	## What it deals lands on the Block still standing, like any blow.
	check(int(f.foe.hp) == 1000 and int(f.foe.block) == 150 - 22 - 22 and int(f.player.block) == 22, "Flawless Shatter strips what it strips, deals exactly that amount and hands it over: hp %d, its block %d, mine %d" % [int(f.foe.hp), int(f.foe.block), int(f.player.block)])
	## Apex deals the highest roll times its Cut (owner, December 9, 2026): x1 at Cut 1 to x5 at
	## Cut 5, and its card says so.
	for cut in range(5):
		f = setup()
		cast(f, "APEX", [20, 1, 2, 3, 4], false, cut)
		check(int(f.foe.hp) == 1000 - 20 * (cut + 1), "Apex at Cut %d deals 20 x %d: %d" % [cut + 1, cut + 1, 1000 - int(f.foe.hp)])
		check(DeepStone.text(f.player.rail[0]) == "Deal damage equal to your highest roll ×%d." % (cut + 1), "and its card reads x%d: %s" % [cut + 1, DeepStone.text(f.player.rail[0])])
	## Flawless Apex doubles when the roll it reads is a crown: its die on the highest face it
	## has. Every die here tops out at 20, so a 21 pushed past it is no crown (December 9, 2026).
	for value in [19, 20, 21]:
		f = setup()
		cast(f, "APEX", [value, 1, 2, 3, 4], true)
		check(int(f.foe.hp) == 1000 - int(value * 5 * 1.5 * (2 if value == 20 else 1)), "Apex doubles only when its roll is a crown: %d" % value)
	## A face that has climbed to 21 is the die's top now, and a crown.
	f = setup()
	equip(f, "APEX", true)
	rolls(f, [21, 1, 2, 3, 4])
	f.player.hand[0].top = 21
	f.player.firing_target = f.player.target
	DeepBattle.resolve_gem(f.state, f.player, 0, {"dry": true}, f.rng.dice)
	check(int(f.foe.hp) == 1000 - int(21 * 5 * 1.5 * 2), "a face climbed to 21 is its die's top: doubled")
	f = setup()
	equip(f, "APEX", true)
	rolls(f, [19, 6, 2, 3, 4])
	f.player.hand[1].top = 6
	f.player.firing_target = f.player.target
	DeepBattle.resolve_gem(f.state, f.player, 0, {"dry": true}, f.rng.dice)
	check(int(f.foe.hp) == 1000 - int(19 * 5 * 1.5), "another die on its top face does not double it: only the roll it reads counts")
	f = setup()
	f.foe.statuses.poison = 9
	f.state.enemies[1].statuses.ward = 1
	event = cast(f, "DETONATE", [5, 5, 3, 2, 2], true)
	## Four a stack, grown by the stone's carat steps (Flawless's x1.5 is a sixth of a step), not the whole curve.
	check(int(f.foe.statuses.poison) == 0 and int(f.foe.hp) == 1000 - 9 * DeepRules.sat_floor(4.0 * (1.0 + DeepRules.carat_steps(1.5))), "Detonate consumes all nine Poison for one hit, four a stack (%d)" % (1000 - int(f.foe.hp)))
	check(int(f.state.enemies[1].statuses.ward) == 0 and int(f.state.enemies[1].statuses.get("poison", 0)) == 0, "Ward intercepts poison spread")
	f = setup()
	f.player.target = f.state.enemies[1].id
	f.state.enemies[1].statuses.poison = 9
	f.state.enemies[1].hp = 1
	cast(f, "DETONATE", [5, 5, 3, 2, 2], true)
	check(int(f.foe.statuses.poison) == 4 and int(f.state.enemies[2].statuses.poison) == 4 and int(f.foe.hp) == 1000, "Detonate reapplies half consumed Poison to both neighbors after a kill")

func status_gems() -> void:
	var f: Dictionary = setup()
	cast(f, "BULWARK", [1, 2, 3, 4, 5], true)
	check(int(f.player.block) == 22 and int(f.player.statuses.retain) == 11, "Bulwark reads total and retains half of actual Block gained")
	cast(f, "MORTAR")
	check(int(f.player.statuses.retain) == 22, "Perfect Mortar adds 50% of 22 Block to 11 Retain: no cap")
	f = setup()
	cast(f, "BLOOM", [1, 3, 5, 2, 2], true)
	check(f.state.players.all(func(p: Dictionary) -> bool: return int(p.statuses.charged) == 3), "Bloom gives Charged per odd die to the party")
	cast(f, "RENEWAL", [1, 2, 3, 4, 5], true)
	check(int(f.player.statuses.get("regeneration", 0)) > 0, "Renewal's overflow is Regeneration")
	## A forecast (`cast` resolves dry) cannot know which debuff a Hex will draw, so it lands none.
	var forecast: Dictionary = cast(f, "HEX", [20, 2, 3, 4, 5])
	check(forecast.kind == "gem_fire" and forecast.effects.size() == 1 and bool(forecast.effects[0].get("nothing", false)) and _debuff_stacks(f.foe) == 0,
		"a forecast Hex draws no debuff: %s" % str(forecast.get("effects", [])))
	cast(f, "MIASMA", [2, 4, 6, 1, 1])
	check(f.state.enemies.all(func(e: Dictionary) -> bool: return int(e.statuses.poison) == 3), "Miasma gives one Poison per even die to every enemy")
	f.player.hp = 800
	cast(f, "SIPHON")
	check(int(f.player.hp) == 804, "Siphon heals 48% of the nine enemy Poison, floored (60% before November 13, 2026)")
	f = setup()
	cast(f, "CURSE", [1, 1, 2, 3, 4], true)
	check(int(f.foe.statuses.curse) == 2 and int(f.foe.max_hp) == 988 and int(f.foe.hp) == 985, "Curse stacks per one, lowers max HP per one (8 x 1.5), then deals stack damage (2 x 1.5, +20% from the Curse)")
	f = setup()
	f.foe.statuses.ward = 2
	cast(f, "CURSE", [1, 1, 2, 3, 4])
	check(int(f.foe.statuses.ward) == 0 and int(f.foe.max_hp) == 1000 and int(f.foe.statuses.get("curse", 0)) == 0, "Curse and max HP loss are separate wardable applications")
	cast(f, "MIST", [5, 5, 2, 3, 4], true)
	check(f.state.enemies.all(func(e: Dictionary) -> bool: return int(e.statuses.clouded) == 1), "Flawless Mist clouds all enemies")
	f.state.players[1].hp = 100
	cast(f, "SHELTER")
	check(int(f.state.players[1].block) == 900 and int(f.player.block) == 0, "Shelter shields each ally for the health they are missing, and nothing at full health")

func lifeline() -> void:
	var f: Dictionary = setup()
	cast(f, "LIFELINE", [5, 5, 5, 2, 2])
	check(f.state.players.all(func(p: Dictionary) -> bool: return int(p.statuses.lifeline) == 5), "Lifeline protects each living ally")
	cast(f, "LIFELINE", [5, 5, 5, 2, 2])
	var event: Dictionary = hit(f, f.player, 2000)
	check(int(f.player.hp) == 10 and not f.player.downed and int(event.lifeline) == 10 and not f.player.statuses.has("lifeline"), "lethal damage consumes every Lifeline stack and restores that HP")
	hit(f, f.player, 20)
	check(f.player.downed, "Lifeline is one use")
	cast(f, "LIFELINE")
	check(not f.player.statuses.has("lifeline"), "Lifeline does not grant stacks to an already downed ally")
	f = setup()
	cast(f, "LIFELINE", [5, 5, 5, 2, 2], true)
	f.player.statuses.poison = 1100
	event = DeepBattle._poison_tick(f.state, f.player)
	check(int(f.player.hp) == 7 and int(f.player.block) == 7 and event.has("lifeline"), "Flawless Lifeline rescues lethal Poison and restores Block")
	f = setup()
	cast(f, "LIFELINE")
	f.player.hp = 1
	f.foe.statuses.spikes = 20
	DeepBattle._damage(f.state, f.player, f.foe, 10, f.rng.dice)
	check(int(f.player.hp) == 5 and not f.player.downed, "Lifeline rescues lethal retaliation")

func fortune() -> void:
	var f: Dictionary = setup()
	cast(f, "TITHE", [4, 4, 1, 2, 3], true)
	check(int(f.player.gold) == 6 and int(f.foe.hp) == 994, "Tithe deals exactly Pyrite gained")
	f = setup()
	cast(f, "JACKPOT", [5, 5, 5, 5, 5])
	check(int(f.player.gold) == 25, "normal Jackpot has no five-kind bonus")
	f = setup()
	cast(f, "JACKPOT", [5, 5, 5, 5, 5], true)
	check(int(f.player.gold) == 187, "Flawless five-kind Jackpot pays 25 × 5 × 1.5, floored")
	f = setup()
	cast(f, "JACKPOT", [5, 5, 5, 1, 2], true)
	check(int(f.player.gold) == 22, "Flawless triple does not receive the five-kind multiplier")
	f = setup()
	var event: Dictionary = cast(f, "LUCKY_SEVEN", [7, 7, 7, 7, 1], true)
	check(event.effects.size() == 14 and int(f.player.gold) == 49 and int(f.foe.hp) == 930, "four sevens become seven hits and seven payouts, each with normal Flawless magnitude")
	f = setup()
	cast(f, "WAGER", [20, 1, 2, 3, 4])
	check(DeepRules.pyrite(f.player) == 70 and int(f.foe.hp) == 980, "Wager pays once and deals high-roll damage")
	f.foe.hp = 10
	cast(f, "WAGER", [20, 1, 2, 3, 4])
	check(DeepRules.pyrite(f.player) == 100, "Wager kill refunds twice the exact stake")
	f.player.ore = 0
	f.player.gold = 29
	f.player.pyrite_delta = 0
	event = cast(f, "WAGER")
	check(event.kind == "gem_fizzle" and int(f.player.pyrite_delta) == 0, "insufficient funds cannot partially pay")
	event = DeepBattle.resolve_gem(f.state, f.player, 0, {"force": true}, f.rng.dice)
	check(event.kind == "gem_fizzle", "forced activation cannot bypass payment")
	f.player.gold = 30
	cast(f, "WAGER")
	check(DeepRules.pyrite(f.player) == 0, "combat earnings can fund Wager")
	check(DeepBattle.resolve_gem(f.state, f.player, 0, {"retrigger": true}, f.rng.dice).kind == "gem_fizzle", "repeat needs its own payment")
	f = setup()
	cast(f, "STAKE", [1, 2, 3, 4, 5], true)
	## A multiplier grows by its carat steps, not the whole curve: Flawless's x1.5 is a sixth of a step.
	check(DeepRules.pyrite(f.player) == 0 and is_equal_approx(float(f.player.amplify), 2.0), "Flawless Stake spends all 100 for 1% each")
	f = setup()
	cast(f, "STAKE", [1, 2, 3, 4, 5])
	check(DeepRules.pyrite(f.player) == 95 and is_equal_approx(float(f.player.amplify), 1.5), "an ordinary Stake spends an exact five for 50%")
	cast(f, "GILDED_ARMOR", [1, 2, 3, 4, 5])
	## Its share of the 95 Pyrite is read off the pack at a Perfect cut. It is a multiplier
	## (steps since November 17, 2026), so the Stake's x1.5 lifts it by a sixth, not by half.
	var gilded: int = 95 * int(DeepContent.skill("GILDED_ARMOR").effects[0].amount.args[1].ladder[4]) / 100
	check(int(f.player.block) == int(floor(float(gilded) * (1.0 + DeepRules.carat_steps(1.5)))), "Gilded Armor uses remaining available Pyrite and a share of the preceding amplification: %d x 1.17 (got %d)" % [gilded, int(f.player.block)])
	## Gilded Armor reads a straight now that it wears the trigger Windfall used to ask for.
	## On its own fixture, because a gem that stays dark spends the amplification above.
	check(cast(setup(), "GILDED_ARMOR").kind == "gem_fizzle", "Gilded Armor needs a straight")

func tailings() -> void:
	## Two dark gems ahead of it: Tailings pays for each, once, and never again this turn.
	var f: Dictionary = setup()
	equip(f, "CRUSH", false, 4, 0)
	equip(f, "CRUSH", false, 4, 1)
	equip(f, "TAILINGS", false, 4, 2)
	equip(f, "CRUSH", false, 4, 3)
	rolls(f, [1, 2, 3, 4, 9])
	var prediction: Dictionary = DeepBattle.forecast(f.state, "p0")
	check(prediction.sockets[2].active and int(prediction.totals.gold) == 10, "forecast pays Perfect Tailings 5 Pyrite for each of two earlier fizzles")
	check(int(f.player.gold) == 0, "the Tailings forecast leaves the live purse alone")
	check(not DeepStone.evaluate(f.player.rail[2], f.player.hand, DeepBattle.rail_context(f.state, f.player, 2)).active, "Tailings with nothing fizzled stays dark")
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
	var event: Dictionary = DeepBattle.resolve_gem(f.state, f.player, 2, {}, f.rng.dice)
	check(event.kind == "gem_fire" and int(f.player.gold) == 10, "Tailings pays for both earlier fizzles")
	event = DeepBattle.resolve_gem(f.state, f.player, 2, {"retrigger": true}, f.rng.dice)
	check(event.kind == "gem_fizzle" and int(f.player.gold) == 10, "a replayed Tailings cannot collect the same fizzles twice")
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	event = DeepBattle.resolve_gem(f.state, f.player, 2, {"retrigger": true}, f.rng.dice)
	check(event.kind == "gem_fizzle", "a socket fizzling again the same turn does not pay again")
	DeepBattle.resolve_gem(f.state, f.player, 3, {}, f.rng.dice)
	DeepBattle.resolve_gem(f.state, f.player, 2, {"retrigger": true}, f.rng.dice)
	check(int(f.player.gold) == 15, "a fresh fizzle after Tailings is paid on its next go")
	for cut in range(5):
		f = setup()
		equip(f, "CRUSH", false, 4, 0)
		equip(f, "TAILINGS", false, cut, 1)
		rolls(f, [1, 2, 3, 4, 9])
		DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
		DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
		check(int(f.player.gold) == cut + 1, "Tailings pays %d per fizzle at Cut %d" % [cut + 1, cut])
	f = setup()
	equip(f, "CRUSH", false, 4, 0)
	equip(f, "CRUSH", false, 4, 1)
	equip(f, "TAILINGS", true, 4, 2)
	rolls(f, [1, 2, 3, 4, 9])
	for socket in range(3):
		DeepBattle.resolve_gem(f.state, f.player, socket, {}, f.rng.dice)
	check(int(f.player.gold) == 15, "Flawless Tailings pays 10 × 1.5, with no bonus: its line is the restart")
	## A new turn clears what was paid along with what fizzled.
	f.state.queue = [{"kind": "rail_begin", "unit": "p0"}]
	DeepBattle._perform(f.state, f.state.queue.pop_front(), f.rng.dice, f.rng.creatures)
	check(f.player.tailings_paid.is_empty() and f.player.fizzled_sockets.is_empty(), "the rail's next turn starts with nothing paid")

func upgrades() -> void:
	var f: Dictionary = setup()
	cast(f, "GLIMMER", [1, 2, 3, 4, 5])
	check(int(f.player.dice[0].faces[0].value) == 2 and int(f.player.dice[1].faces[1].value) == 2 and int(f.player.dice[2].faces[2].value) == 3, "Glimmer raises only the first die below the threshold")
	check(int(f.player.hand[0].value) == 2 and int(f.player.dice[0].faces[19].value) == 20, "face upgrade affects later gems without changing other faces")
	cast(f, "GLIMMER", [1, 2, 3, 4, 5], true)
	check(int(f.player.dice[0].faces[19].value) == 21 and int(f.player.dice[1].faces[19].value) == 20, "Flawless Glimmer upgrades every face of the first matched die only")
	f = setup()
	equip(f, "GLIMMER")
	rolls(f, [15, 9, 9, 9, 9])
	f.player.hand[0].kind = "exploding"
	f.player.hand[0].face = 1
	f.player.hand[0].base = 2
	f.player.firing_target = f.player.target
	check(DeepStone.evaluate(f.player.rail[0], f.player.hand).active, "an exploding die that landed on a low face counts as low, whatever it threw again")
	DeepBattle.resolve_gem(f.state, f.player, 0, {"dry": true}, f.rng.dice)
	check(int(f.player.dice[0].faces[1].value) == 3 and int(f.player.hand[0].base) == 3 and int(f.player.hand[0].value) == 16, "Glimmer raises the exploding face itself, and the roll with it")
	rolls(f, [15, 9, 9, 9, 9])
	f.player.hand[0].kind = "exploding"
	f.player.hand[0].base = 9
	check(not DeepStone.evaluate(f.player.rail[0], f.player.hand).active, "an exploding face at or over the threshold is not low")
	f = setup()
	f.player.dice[0].top = 20
	cast(f, "GLIMMER", [1, 3, 4, 5, 6])
	check(int(f.player.hand[0].top) == 20, "raising a low face does not inflate an explicit maximum")
	f = setup()
	equip(f, "POLISH", false, 4, 1)
	equip(f, "STRIKE", false, 4, 0)
	equip(f, "STRIKE", false, 4, 2)
	f.player.rail[2].clarity = 4
	equip(f, "GUARD", false, 4, 3)
	rolls(f, [1, 2, 3, 4, 5])
	var stored: String = JSON.stringify(f.player.rail)
	DeepBattle.resolve_gem(f.state, f.player, 1, {"dry": true}, f.rng.dice)
	check(f.player.gem_buffs.has("gem0") and f.player.gem_buffs.has("gem2") and not f.player.gem_buffs.has("gem3") and not f.player.gem_buffs.has("gem1"), "Polish affects adjacent occupied sockets")
	var ev: Dictionary = DeepStone.evaluate(f.player.rail[2], f.player.hand, DeepBattle.rail_context(f.state, f.player, 2))
	check(ev.effects.size() == 2 and int(ev.resonance_gain) == 3, "temporary Clarity enables Flawless line and Resonance")
	check(JSON.stringify(f.player.rail) == stored, "temporary rank upgrades never mutate stored gems")
	equip(f, "FACET", true, 4, 1)
	rolls(f, [20, 2, 3, 4, 5])
	DeepBattle.resolve_gem(f.state, f.player, 1, {"dry": true}, f.rng.dice)
	check(not f.player.gem_buffs.has("gem3") or int(f.player.gem_buffs.gem3.get("cut", 0)) == 0, "a Flawless Facet reaches only its neighbours")
	equip(f, "ENRICH", true, 4, 1)
	DeepBattle.resolve_gem(f.state, f.player, 1, {"dry": true}, f.rng.dice)
	check(f.player.rail[1] is Dictionary, "a forecast Flawless Enrich destroys nothing")
	f = setup()
	equip(f, "STRIKE", false, 4, 0)
	equip(f, "ENRICH", false, 4, 1)
	equip(f, "STRIKE", false, 4, 2)
	equip(f, "GUARD", false, 4, 3)
	rolls(f, [1, 2, 3, 4, 5])
	DeepBattle.resolve_gem(f.state, f.player, 1, {"dry": true}, f.rng.dice)
	check(int(f.player.gem_buffs.gem0.carat) == 1 and int(f.player.gem_buffs.gem2.carat) == 1
		and not f.player.gem_buffs.has("gem1") and not f.player.gem_buffs.has("gem3"), "and an ordinary one only its neighbours")
	f = setup()
	f.player.haul = [DeepStone.make("STRIKE", 1, 0, 3, [], {}, "raw0"), DeepStone.make("GUARD", 1, 0, 3, [], {}, "raw1")]
	equip(f, "APPRAISE", true)
	rolls(f, [5, 5, 2, 3, 4])
	var before: String = JSON.stringify(f.state)
	DeepBattle.forecast(f.state, "p0")
	check(JSON.stringify(f.state) == before, "forecast never appraises live stones or consumes currency")
	var worth: int = DeepStone.value(f.player.haul[0]) + DeepStone.value(f.player.haul[1])
	cast(f, "APPRAISE", [5, 5, 2, 3, 4], true)
	check(f.player.haul.all(func(s: Dictionary) -> bool: return s.appraised and s.inclusions_revealed) and int(f.foe.hp) == 1000 - worth * 150 / 100, "Appraise identifies stones and deals their combined value, x1.5 when Flawless")
	cast(f, "APPRAISE")
	check(int(f.foe.hp) == 1000 - worth * 150 / 100, "already identified stones cannot pay again")

func persistence() -> void:
	## The current pack pays 20 + depth per ordinary fight. Elites double winnings, while
	## spending/refunds remain exact and defeat pays no winnings.
	for spec in [[0, 50, -30, false, "victory", 41], [100, 0, -30, false, "victory", 91], [100, 0, 30, true, "victory", 172], [0, 50, -30, true, "victory", 112], [100, 0, -30, false, "defeat", 70], [0, 50, -30, false, "defeat", 0]]:
		var f: Dictionary = setup(1, 1)
		var state: Dictionary = DeepDescent.new_run({"seed": 11, "mine": "QUARRY", "boons": false, "players": [{"id": "p0", "name": "Player", "character": "ARDOR", "rail": [], "dice": f.player.dice}]})
		state.players[0].ore = int(spec[0])
		state.depth = 1
		state.phase = "chamber"
		DeepDescent._start_fight(state, DeepDescent.streams_of(state), bool(spec[3]), "")
		var fighter: Dictionary = state.chamber.battle.players[0]
		fighter.gold = int(spec[1])
		fighter.pyrite_delta = int(spec[2])
		fighter.quality_bonus = -1000
		fighter.max_hp += 1
		fighter.dice[0].faces[0].value += 1
		fighter.haul = [DeepStone.make("STRIKE", 1, 1, 3, [], {}, "found")]
		fighter.haul[0].appraised = true
		fighter.gem_buffs = {"test": {"cut": 2}}
		DeepDescent._settle_fight(state, str(spec[4]))
		check(int(state.players[0].ore) == int(spec[5]), "Pyrite settlement %s expected %d got %d" % [str(spec), int(spec[5]), int(state.players[0].ore)])
		check(int(state.players[0].max_hp) == int(fighter.max_hp) and int(state.players[0].dice[0].faces[0].value) == 2 and state.players[0].haul[0].appraised, "HP, die upgrades and appraisal persist to run")
		var before: String = JSON.stringify(state)
		DeepDescent.step(state)
		check(JSON.stringify(state) == before, "replaying a settled step cannot settle spending twice")
		if str(spec[4]) == "victory":
			state.phase = "chamber"
			DeepDescent._start_fight(state, DeepDescent.streams_of(state), false, "")
			check(state.chamber.battle.players[0].gem_buffs.is_empty() and int(state.chamber.battle.players[0].pyrite_delta) == 0, "temporary ranks and spending ledger reset at next fight")

func edge_cases() -> void:
	var f: Dictionary = setup(1)
	f.foe.hp = 1
	cast(f, "LUCKY_SEVEN", [7, 7, 7, 7, 1], true)
	check(int(f.player.gold) == 49 and f.state.outcome == "victory", "Lucky Seven pays its full reward even on the final killing hit")
	f = setup()
	equip(f, "GLIMMER")
	rolls(f, [1, 3, 4, 5, 6])
	var ghost: Dictionary = DeepDice.phantom(f.player.hand[0], "ghost")
	f.player.hand.append(ghost)
	var event: Dictionary = DeepBattle.resolve_gem(f.state, f.player, 0, {"dry": true}, f.rng.dice)
	check(int(ghost.value) == 1 and not event.effects[0].dice.has("ghost"), "Glimmer cannot upgrade a phantom die")
	f = setup()
	equip(f, "STAKE")
	equip(f, "WAGER", false, 4, 1)
	rolls(f, [20, 1, 2, 3, 4])
	f.player.ore = 30
	var before: String = JSON.stringify(f.state)
	var prediction: Dictionary = DeepBattle.forecast(f.state, "p0")
	check(prediction.sockets[0].active and not prediction.sockets[1].active and int(prediction.totals.gold) == -5, "forecast accounts for spending before a later paid gem")
	check(JSON.stringify(f.state) == before, "paid forecast leaves the live balance and amplification unchanged")
	f = setup()
	equip(f, "ENRICH")
	equip(f, "STRIKE", false, 4, 1)
	rolls(f, [1, 2, 3, 4, 5])
	before = JSON.stringify(f.state)
	prediction = DeepBattle.forecast(f.state, "p0")
	check(JSON.stringify(f.state) == before and int(prediction.sockets[1].effects[0].amount) == 17, "forecast uses temporary Carat growth on its copy for later gems")
	f = setup()
	equip(f, "APPRAISE")
	rolls(f, [5, 5, 2, 3, 4])
	f.player.haul = [DeepStone.make("STRIKE", 1, 0, 3, [], {}, "raw")]
	prediction = DeepBattle.forecast(f.state, "p0")
	check(int(prediction.totals.damage) == DeepStone.value(f.player.haul[0]), "forecast counts appraisal damage")
	f = setup()
	var maximum: int = int(f.player.max_hp)
	cast(f, "THRIVE", [8, 1, 2, 3, 4], true)
	check(int(f.player.max_hp) == maximum + 1, "a one-carat Flawless Thrive grants one permanent max HP")
	cast(f, "CROSSCUT", [1, 3, 5, 2, 2], true)
	check(int(f.foe.hp) == 987 and int(f.player.block) == 0, "Crosscut deals odd-die damage, with no Block rider now")
	f = setup()
	cast(f, "MIRROR", [5, 5, 2, 2, 1])
	check(int(f.player.statuses.get("reflect", 0)) == 1 and int(f.player.statuses.get("reflect_pct", 0)) == 50, "Mirror holds up a half reflection for the next blow")
	var mirror_foe: int = int(f.foe.hp)
	var struck: Dictionary = hit(f, f.player, 10)
	check(int(struck.get("reflected_amount", 0)) == 5 and int(f.foe.hp) == mirror_foe - 5 and int(f.player.hp) == 995, "it sends half of a 10 back and takes the other half")
	check(not f.player.statuses.has("reflect") and not f.player.statuses.has("reflect_pct"), "and is spent on it")
	hit(f, f.player, 10)
	check(int(f.player.hp) == 985, "so the next blow lands whole")
	f = setup()
	cast(f, "MIRROR", [5, 5, 2, 2, 1], true)
	mirror_foe = int(f.foe.hp)
	hit(f, f.player, 10)
	check(int(f.player.hp) == 1000 and int(f.foe.hp) == mirror_foe - 10, "a Flawless Mirror sends all of it back")
	f = setup()
	cast(f, "MIRROR", [5, 5, 2, 2, 1], false, 0)
	check(not f.player.statuses.has("reflect"), "a Poor Mirror wants the higher pair at 6 or more")
	cast(f, "MIRROR", [6, 6, 1, 1, 2], false, 0)
	check(int(f.player.statuses.get("reflect", 0)) == 1, "and only the higher one has to clear it")
	cast(f, "MIRROR", [6, 6, 1, 1, 2], false, 0)
	check(int(f.player.statuses.get("reflect", 0)) == 2, "a second firing adds a blow")
	f.player.statuses.erase("reflect")
	f.player.statuses.erase("reflect_pct")
	cast(f, "MIRROR", [5, 5, 2, 2, 1], false, 4, 24)
	check(int(f.player.statuses.get("reflect", 0)) >= 4, "a heavy Mirror reflects more blows (%d at 24 carats)" % int(f.player.statuses.get("reflect", 0)))
	for cut in range(5):
		f = setup()
		f.player.ore = 50 - 5 * cut
		var old_pyrite: int = DeepRules.pyrite(f.player)
		cast(f, "WAGER", [20, 1, 2, 3, 4], false, cut)
		check(DeepRules.pyrite(f.player) == 0 and int(f.player.pyrite_delta) == -old_pyrite, "Wager pays its exact price at Cut %d" % cut)
		f = setup()
		f.player.ore = 25 - 5 * cut
		cast(f, "STAKE", [1, 2, 3, 4, 5], false, cut)
		check(DeepRules.pyrite(f.player) == 0 and is_equal_approx(float(f.player.amplify), 1.5), "Stake always amplifies 50%% at Cut %d" % cut)

func weight() -> void:
	## Every gem answers to its carat. A 24-carat Clear stone fires at x10: a whole-number
	## effect happens exactly four times over, and everything else is ten times the number.
	var f: Dictionary = setup()
	cast(f, "GLIMMER", [1, 2, 3, 4, 5], false, 4, 24)
	check(int(f.player.dice[0].faces[0].value) == 5 and int(f.player.hand[0].value) == 5, "a heavy Glimmer raises the face four times over")
	## Every proc judges its die again: under "below 6" a 5 is raised once, to 6, and the
	## next proc moves on to the next die still under the line, or does nothing at all.
	f = setup()
	cast(f, "GLIMMER", [5, 5, 2, 6, 6], false, 3, 24)
	var shown: Array = f.player.hand.map(func(r: Dictionary) -> int: return int(r.value))
	check(shown == [6, 6, 4, 6, 6], "a heavy Glimmer never lifts a die past its line: %s" % str(shown))
	check(int(f.player.dice[0].faces[4].value) == 6 and int(f.player.dice[2].faces[1].value) == 4, "and the dice keep exactly those raises")
	f = setup()
	cast(f, "GLIMMER", [5, 6, 6, 6, 6], false, 3, 24)
	shown = f.player.hand.map(func(r: Dictionary) -> int: return int(r.value))
	check(shown == [6, 6, 6, 6, 6], "with no die left under the line, the spare procs do nothing: %s" % str(shown))
	f = setup()
	var maximum: int = int(f.player.max_hp)
	cast(f, "THRIVE", [8, 1, 2, 3, 4], true, 4, 24)
	check(int(f.player.max_hp) == maximum + 5, "a heavy Flawless Thrive (x15) grants five max HP")
	f = setup()
	equip(f, "STRIKE", false, 4, 0)
	equip(f, "ENRICH", false, 4, 1, 24)
	equip(f, "STRIKE", false, 4, 2)
	rolls(f, [1, 2, 3, 4, 5])
	DeepBattle.resolve_gem(f.state, f.player, 1, {"dry": true}, f.rng.dice)
	check(int(f.player.gem_buffs.gem0.carat) == 4 and int(f.player.gem_buffs.gem2.carat) == 4, "a heavy Enrich gives its neighbours four carats")
	f = setup()
	equip(f, "STRIKE", false, 4, 0)
	equip(f, "FACET", false, 4, 1, 24)
	rolls(f, [20, 2, 3, 4, 5])
	DeepBattle.resolve_gem(f.state, f.player, 1, {"dry": true}, f.rng.dice)
	check(int(f.player.gem_buffs.gem0.cut) == 4, "a heavy Facet gives four Cut steps")
	f = setup()
	equip(f, "STRIKE", false, 4, 0)
	equip(f, "ECHO", false, 4, 1, 24)
	rolls(f, [1, 2, 3, 4, 5])
	f.player.firing_target = f.player.target
	var size: int = f.player.rail.size()
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
	check(f.player.rail.size() == size + 4, "a heavy Echo makes four Void copies (%d -> %d)" % [size, f.player.rail.size()])
	f = setup()
	f.player.block = 10
	cast(f, "MORTAR", [2, 4, 6, 8, 10], false, 0, 24)
	check(int(f.player.statuses.retain) == 10, "a heavy Mortar retains ten times its share")
	f = setup()
	cast(f, "STAKE", [1, 2, 3, 4, 5], false, 4, 24)
	check(DeepRules.pyrite(f.player) == 95 and is_equal_approx(float(f.player.amplify), 3.0), "a heavy Stake pays its exact price for four times the amplification")
	f = setup()
	cast(f, "CURSE", [1, 1, 2, 3, 4], false, 4, 24)
	check(int(f.foe.statuses.curse) == 8 and int(f.foe.max_hp) == 920, "a heavy Curse applies its stacks four times over and ten times the max HP loss")
	f = setup()
	f.foe.statuses.curse = 2
	cast(f, "CURSE", [1, 2, 3, 4, 5], true, 4, 24)
	check(int(f.foe.statuses.curse) == 7 and int(f.foe.max_hp) == 940 and int(f.foe.hp) == 762, "a heavy Flawless Curse (x15) hits for its 7 stacks x15, +70% from the Curse")
	f = setup()
	f.player.haul = [DeepStone.make("STRIKE", 1, 0, 3, [], {}, "raw0")]
	var worth: int = DeepStone.value(f.player.haul[0])
	cast(f, "APPRAISE", [5, 5, 2, 3, 4], false, 4, 24)
	check(int(f.foe.hp) == 1000 - worth * 10, "a heavy Appraise throws the stone for ten times its worth")
	f = setup()
	equip(f, "CRUSH", false, 4, 0)
	equip(f, "TAILINGS", true, 4, 1, 24)
	rolls(f, [1, 2, 3, 4, 9])
	DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)
	DeepBattle.resolve_gem(f.state, f.player, 1, {}, f.rng.dice)
	check(int(f.player.gold) == 75, "a heavy Flawless Tailings swells its Pyrite")
