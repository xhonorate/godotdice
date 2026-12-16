extends SceneTree
## The battle step machine: planning, resolution one step at a time, creatures, statuses,
## Resonance, retriggers, the forecast and the patch stream.

var checks: int = 0
var failures: Array = []

func _init() -> void:
	_test_setup_and_planning()
	_test_resolution_flow()
	_test_self_harm()
	_test_resonance_and_birthstone()
	_test_birthstones()
	_test_passives()
	_test_hand_mutation_and_retriggers()
	_test_fingerprint()
	_test_opals()
	_test_creatures_and_statuses()
	_test_forecast_matches()
	_test_forecast_repeated_gems()
	_test_patch_stream()
	_test_whole_fights()
	_test_rung_finishes()
	_test_tally()
	_test_tally_pace_and_creatures()
	_test_tally_stats()
	_test_settled_pace()
	_test_laws()
	print("Battle: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func rngs(seed_value: int) -> Dictionary:
	return DeepRng.streams(seed_value, ["dice", "creatures"])

func stone(skill: String, carat: int = 1, cut: int = 4, clarity: int = 3, inclusions: Array = [], id: String = "") -> Dictionary:
	return DeepStone.make(skill, carat, cut, clarity, inclusions, {}, id if not id.is_empty() else skill.to_lower())

func dice(keys: Array, prefix: String) -> Array:
	var out: Array = []
	for index in range(keys.size()):
		out.append(DeepForge.die_from(keys[index], "%s%d" % [prefix, index]))
	return out

func hand(unit: Dictionary, numbers: Array) -> void:
	## Puts a chosen hand in a player's tray, on their own dice, as if rolled.
	var out: Array = []
	for index in range(numbers.size()):
		var die: Dictionary = unit.dice[index % unit.dice.size()]
		out.append({"die_id": str(die.id), "shape": str(die.shape), "material": str(die.get("material", "")), "value": int(numbers[index]), "face": 0, "kind": "plain",
			"top": DeepDice.top(die), "held": false, "rerolls": 0, "locked": false, "explosions": 0, "phantom": false})
	unit.hand = out

func player(id: String, rail: Array, character: String = "ARDOR") -> Dictionary:
	## Every socket a Rainbow, so every gem rings: these fights count Resonance by the gems
	## alone. Only a gem in a socket that shows it rings (November 18, 2026), which
	## `_test_lit_sockets` reads with the characters' real sockets.
	var unit: Dictionary = DeepBattle.make_player(id, id.capitalize(), character, rail, dice(DeepContent.character(character).dice, id))
	unit.sockets = unit.sockets.map(func(_socket: Variant) -> String: return UNLIT)
	return unit

## A socket that shows every stone, so everything set in it rings.
const UNLIT: String = "RAINBOW"

func lit_player(id: String, rail: Array, character: String = "ARDOR") -> Dictionary:
	## The same, with the character's real sockets, for what they light.
	return DeepBattle.make_player(id, id.capitalize(), character, rail, dice(DeepContent.character(character).dice, id))

func land_on(foe: Dictionary, move_name: String) -> void:
	## Every face of a creature's action dice carries this one of its moves, so whatever it
	## throws, that is what it does (docs/CREATURE_DICE.md).
	var move: Dictionary = DeepCreatures.move_in(DeepCreatures.moves_for(foe), move_name)
	for die in foe.dice:
		for face in die.faces:
			DeepCreatures.dress_face(face, move)

func birthstones(events: Array, unit_id: String = "") -> Array:
	return events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "birthstone" and (unit_id.is_empty() or str(e.unit) == unit_id))

func tier(event: Dictionary, name: String) -> Dictionary:
	for entry in event.get("tiers", []):
		if str(entry.get("name", "")) == name:
			return entry
	return {}

func effects_of(event: Dictionary, kind: String) -> Array:
	var out: Array = []
	for entry in event.get("tiers", []):
		for effect in entry.get("effects", []):
			if str(effect.get("kind", "")) == kind:
				out.append(effect)
	return out

func run_turn(state: Dictionary, r: Dictionary) -> Array:
	## Locks everyone, resolves the turn and returns every event it produced.
	for unit in state.players:
		unit.locked = true
	var events: Array = [DeepBattle.start_resolution(state)]
	var guard: int = 0
	while DeepBattle.has_steps(state) and guard < 200:
		guard += 1
		var event: Dictionary = DeepBattle.step(state, r.dice, r.creatures)
		if not event.is_empty():
			events.append(event)
	return events

func kinds(events: Array) -> Array:
	return events.map(func(e: Dictionary) -> String: return str(e.kind))

func fires(events: Array, unit_id: String = "") -> Array:
	return events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "gem_fire" and (unit_id.is_empty() or str(e.unit) == unit_id))

func damage_dealt(event: Dictionary) -> int:
	var total: int = 0
	for effect in event.get("effects", []):
		if str(effect.get("kind", "")) == "damage":
			total += int(effect.get("hp_loss", 0)) + int(effect.get("absorbed", 0))
	return total

func _test_setup_and_planning() -> void:
	var r: Dictionary = rngs(3)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE"), stone("GUARD"), stone("MEND")]), player("b", [stone("CLEAVE")], "CADENCE")],
		["CAVE_TICK", "SILT_SLIME"], {"depth": 3}, r.dice, r.creatures)
	check(state.phase == "planning" and state.turn == 1, "a fight opens in planning on turn one")
	check(state.players.size() == 2 and state.enemies.size() == 2, "two players, two creatures")
	var a: Dictionary = DeepBattle.player(state, "a")
	check(a.hand.size() == 5 and a.rerolls == 2, "Ardor rolls five dice and has the base two rerolls")
	check(DeepBattle.player(state, "b").rerolls == 3, "Cadence has three: Study adds one")
	check(a.rail.size() == DeepContent.character("ARDOR").sockets.size() and a.rail[3] == null, "the rail is padded to the character's sockets")
	check(a.birthstone.name == "Rally" and a.character == "ARDOR", "the unit carries its Birthstone")
	check(a.target == "e0", "the first creature is targeted by default")
	var tick: Dictionary = DeepBattle.enemy(state, "e0")
	check(tick.max_hp == int(round(16 * (1.0 + 0.05 * 2) * 2)), "creature HP scales with depth and doubles for a party of two: %d" % tick.max_hp)
	check(tick.hand.is_empty() and tick.moves.map(func(m: Dictionary) -> String: return str(m.name)) == ["Bite", "Gorge", "Latch"], "planning shows the moveset without rolling")
	check(not tick.has("intents"), "no prepared moves or player targets leak into planning")
	var before: Array = a.hand.duplicate(true)
	var chosen: Array = [before[0].die_id, before[1].die_id]
	var result: Dictionary = DeepBattle.command(state, "a", {"kind": "reroll", "dice": chosen}, r.dice)
	check(result.ok and result.event.kind == "reroll" and a.rerolls == 1, "a reroll spends one and reports")
	check(a.hand[2].held and not a.hand[0].held, "unselected dice are held")
	check(not DeepBattle.command(state, "a", {"kind": "reroll", "dice": []}, r.dice).ok, "an empty reroll is refused")
	check(not DeepBattle.command(state, "zz", {"kind": "lock"}, r.dice).ok, "an unknown player is refused")
	check(not DeepBattle.command(state, "a", {"kind": "target", "enemy": "nope"}, r.dice).ok, "an unknown target is refused")
	check(DeepBattle.command(state, "a", {"kind": "target", "enemy": "e1"}, r.dice).ok and a.target == "e1", "targeting works")
	check(DeepBattle.command(state, "a", {"kind": "lock"}, r.dice).ok and not DeepBattle.ready_to_resolve(state), "one lock is not enough")
	check(not DeepBattle.command(state, "a", {"kind": "reroll", "dice": chosen}, r.dice).ok, "a locked player cannot reroll")
	check(DeepBattle.command(state, "b", {"kind": "lock"}, r.dice).ok and DeepBattle.ready_to_resolve(state), "everyone locked: ready")
	check(DeepBattle.command(state, "b", {"kind": "unlock"}, r.dice).ok and not DeepBattle.ready_to_resolve(state), "unlocking takes it back")
	DeepBattle.command(state, "b", {"kind": "lock"}, r.dice)
	## With no reroll or shift left there is nothing to unlock for.
	var b_unit: Dictionary = DeepBattle.player(state, "b")
	var kept_rerolls: int = int(b_unit.rerolls)
	b_unit.rerolls = 0
	check(not DeepBattle.command(state, "b", {"kind": "unlock"}, r.dice).ok and bool(b_unit.locked), "a hand with nothing left to spend cannot be unlocked")
	b_unit.rerolls = kept_rerolls
	var begin: Dictionary = DeepBattle.start_resolution(state)
	check(begin.kind == "resolution_begin" and state.phase == "resolving", "resolution begins")
	check(not DeepBattle.command(state, "a", {"kind": "lock"}, r.dice).ok, "no commands while resolving")

func _test_resolution_flow() -> void:
	var r: Dictionary = rngs(11)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 3), stone("GUARD"), stone("MEND")])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	var a: Dictionary = DeepBattle.player(state, "a")
	hand(a, [3, 3, 5, 5, 5])
	var events: Array = run_turn(state, r)
	var seen: Array = kinds(events)
	check(seen[0] == "resolution_begin" and seen[1] == "rail_begin", "a turn opens with the rail: %s" % str(seen))
	check(seen.count("gem_fire") == 3, "three gems fire on a full house: %s" % str(seen))
	check(seen.find("rail_end") > seen.find("gem_fire"), "the rail closes after its gems")
	check(seen.has("enemy_move") or seen.has("battle_over"), "the creature acts or the fight ends")
	check(seen[seen.size() - 1] in ["turn_begin", "battle_over"], "a turn ends by beginning the next or ending the fight: %s" % seen[seen.size() - 1])
	var strike: Dictionary = fires(events)[0]
	check(strike.skill == "STRIKE" and damage_dealt(strike) == int(floor(18 * 1.5)), "Perfect Strike reads four dice, so carat 3 hits for 18 × 1.5 = 27 (%d)" % damage_dealt(strike))
	check(strike.effects[0].target == "e0" and strike.effects[0].has("hp_after"), "damage names its target and the HP after")
	var guard: Dictionary = fires(events)[1]
	check(guard.skill == "GUARD" and guard.effects[0].kind == "block" and int(guard.effects[0].block_after) > 0, "Guard raises block")
	check(int(guard.resonance) == 2, "Strike then Guard: Resonance 2 without harmony (%d)" % int(guard.resonance))
	if state.phase == "planning":
		check(state.turn == 2 and not a.locked and a.hand.size() == 5, "the next turn rolls a fresh hand and unlocks")

func _test_self_harm() -> void:
	## A Bruise's price can take the last of its owner's health (owner, Nov 17 2026): alone,
	## the fight is lost; in a party, they are down and the others fight on.
	var r: Dictionary = rngs(12)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 1, 4, 2, ["BRUISE"]), stone("GUARD")])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	var a: Dictionary = DeepBattle.player(state, "a")
	a.hp = 2
	a.block = 5
	hand(a, [3, 3, 5, 5, 5])
	var foe_before: int = int(state.enemies[0].hp)
	var events: Array = run_turn(state, r)
	var strike: Array = fires(events, "a").filter(func(e: Dictionary) -> bool: return str(e.skill) == "STRIKE")
	check(not strike.is_empty() and bool(strike[0].get("downed", false)) and int(strike[0].hp_cost) == 2, "Bruise's 2 HP takes the last 2, block or no block")
	check(int(a.hp) == 0 and bool(a.downed), "its owner is down at 0, not left on 1 (%d)" % int(a.hp))
	check(int(state.enemies[0].hp) == foe_before, "the blow it paid for with the last of them does not land")
	check(fires(events, "a").size() == 1, "and nothing after it on the rail fires")
	check(str(state.phase) == "over" and str(state.get("outcome", "")) == "defeat", "alone, that is the fight lost")
	check(kinds(events).has("battle_over"), "and the fight says so")
	## A Lifeline still catches them.
	state = DeepBattle.begin([player("a", [stone("STRIKE", 1, 4, 2, ["BRUISE"])])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	a = DeepBattle.player(state, "a")
	a.hp = 1
	a.statuses.lifeline = 7
	hand(a, [3, 3, 5, 5, 5])
	run_turn(state, r)
	check(not bool(a.downed) and int(a.hp) > 0, "a Lifeline catches a Bruise's fall")
	## In a party the others fight on.
	state = DeepBattle.begin([player("a", [stone("STRIKE", 1, 4, 2, ["BRUISE"])]), player("b", [stone("STRIKE", 1)])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	a = DeepBattle.player(state, "a")
	var b: Dictionary = DeepBattle.player(state, "b")
	a.hp = 2
	hand(a, [3, 3, 5, 5, 5])
	hand(b, [3, 3, 5, 5, 5])
	events = run_turn(state, r)
	check(bool(a.downed) and not bool(b.downed), "in a party only its owner goes down")
	check(not fires(events, "b").is_empty(), "and the next rail still plays")
	check(str(state.phase) != "over" or str(state.get("outcome", "")) != "defeat", "and the fight is not lost")
	## A forecast plays the fall on a copy of the fight.
	var forecast_state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 1, 4, 2, ["BRUISE"])])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	var fa: Dictionary = DeepBattle.player(forecast_state, "a")
	fa.hp = 2
	hand(fa, [3, 3, 5, 5, 5])
	DeepBattle.forecast(forecast_state, "a")
	check(int(fa.hp) == 2 and not bool(fa.downed), "a forecast of the fall leaves the real fight untouched")

func _test_resonance_and_birthstone() -> void:
	var r: Dictionary = rngs(21)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("CLEAVE"), stone("STRIKE"), stone("TITHE"), stone("GUARD")])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	var a: Dictionary = DeepBattle.player(state, "a")
	hand(a, [4, 4, 6, 6, 2])
	var events: Array = run_turn(state, r)
	var fired: Array = fires(events)
	check(fired.size() == 4, "every gem fires on two pairs")
	check(int(fired[0].resonance) == 1 and not bool(fired[0].harmony), "Cleave opens at 1")
	check(int(fired[1].resonance) == 3 and bool(fired[1].harmony), "Strike after Cleave: same color, harmony, 3 (%d)" % int(fired[1].resonance))
	check(int(fired[2].resonance) == 4 and not bool(fired[2].harmony), "Tithe is Gold after Red: 4")
	check(int(fired[3].resonance) == 5, "Guard closes the rail at 5")
	var seen: Array = kinds(events)
	check(seen.find("birthstone") > seen.rfind("gem_fire") and seen.find("birthstone") < seen.find("rail_end"), "the Birthstone resolves after the last gem and before the rail closes: %s" % str(seen))
	var rally: Dictionary = birthstones(events)[0]
	check(rally.name == "Rally" and bool(rally.fired) and int(rally.resonance) == 5, "Rally reads the Resonance the rail delivered (%d)" % int(rally.resonance))
	check(bool(tier(rally, "Rank").active) and int(tier(rally, "Rank").effects[0].amount) == 10 and str(tier(rally, "Rank").effects[0].kind) == "block", "a pair: Rank grants twice Resonance block")
	check(not bool(tier(rally, "File").active) and not bool(tier(rally, "Legion").active), "two pairs are not a triple")
	## A fizzle in the middle costs that gem its turn and nothing else: the count stands.
	var r2: Dictionary = rngs(22)
	var state2: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE"), stone("CRUSH"), stone("STRIKE", 1, 4, 3, [], "strike2"), stone("GUARD")])], ["QUARTZ_GOLEM"], {"depth": 1}, r2.dice, r2.creatures)
	hand(DeepBattle.player(state2, "a"), [1, 2, 3, 4, 6])
	var events2: Array = run_turn(state2, r2)
	var seen2: Array = kinds(events2)
	check(seen2.count("gem_fizzle") == 2, "Crush and Guard fizzle on all-distinct: %s" % str(seen2))
	var second_strike: Dictionary = fires(events2)[1]
	check(int(second_strike.resonance) == 2, "the fizzle left the count alone and the second Strike climbs from it (%d)" % int(second_strike.resonance))
	var dark: Array = events2.filter(func(e: Dictionary) -> bool: return str(e.kind) == "gem_fizzle")
	check(int(dark[0].resonance) == 1, "a dark gem reports the count it did not spend (%d)" % int(dark[0].resonance))
	var closed: Array = events2.filter(func(e: Dictionary) -> bool: return str(e.kind) == "rail_end")
	check(not closed.is_empty() and int(closed[0].get("resonance", -1)) == 2, "the rail closes on the count the fizzles never took (%s)" % str(closed))

func _test_birthstones() -> void:
	## Ardor: every satisfied tier fires, five of a kind lights all four.
	var r: Dictionary = rngs(71)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("GUARD")])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	hand(DeepBattle.player(state, "a"), [5, 5, 5, 5, 5])
	var rally: Dictionary = birthstones(run_turn(state, r))[0]
	check(rally.tiers.filter(func(x: Dictionary) -> bool: return bool(x.active)).size() == 4, "five of a kind fires Rank, File, Phalanx and Legion")
	check(int(rally.resonance) == 1 and int(tier(rally, "File").effects[0].raw) == 4 and tier(rally, "Legion").effects.size() == 5 and int(tier(rally, "Legion").effects[0].raw) == 7, "File deals 4×Res once, Legion 7×Res five times")
	check(tier(rally, "Phalanx").effects.filter(func(e: Dictionary) -> bool: return str(e.kind) == "stun").size() == 1, "Phalanx stuns")
	## Each lit tier is counted out on its own: what Resonance multiplies, Resonance, the figure.
	var rank_count: Dictionary = tier(rally, "Rank").get("count", {})
	var file_count: Dictionary = tier(rally, "File").get("count", {})
	check(str(rank_count.get("kind", "")) == "block" and int(rank_count.get("coef", 0)) == 2 and int(rank_count.get("res", -1)) == 1 and int(rank_count.get("amount", 0)) == 2,
		"Rank counts twice Resonance into its guard (%s)" % str(rank_count))
	check(str(file_count.get("kind", "")) == "damage" and int(file_count.get("coef", 0)) == 4 and int(file_count.get("res", -1)) == 1 and int(file_count.get("amount", 0)) == 4,
		"File counts its own four times Resonance (%s)" % str(file_count))
	check(int(tier(rally, "Legion").count.get("repeat", 0)) == 5 and not tier(rally, "Phalanx").count.has("amount") and str(tier(rally, "Phalanx").count.get("name", "")) == "Phalanx",
		"Legion lands five times; Phalanx has no figure, only its name called out")
	var counted: float = DeepBattle.BASE_DURATION.birthstone
	for lit in rally.tiers:
		if bool(lit.active):
			counted += DeepBattle.tier_span(lit)
	check(is_equal_approx(float(rally.duration), counted), "the Birthstone holds the step for every tier counted and landed in turn (%.2fs)" % float(rally.duration))
	var quick: Dictionary = file_count.duplicate()
	quick.pace = 0.5
	var off: Dictionary = file_count.duplicate()
	off.pace = 0.0
	check(is_equal_approx(DeepBattle.birth_span(quick), DeepBattle.birth_span(file_count) * 0.5) and is_equal_approx(DeepBattle.birth_span(off), DeepBattle.BIRTH_GLANCE),
		"a tier's count halves at Quick and is only glanced at with counts Off")
	## Vesper: five different values, one cut per point on the highest die; a crown on it lands
	## every cut twice (Clean Kill); a pair keeps it dark.
	var r2: Dictionary = rngs(72)
	var state2: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")], "VESPER")], ["QUARTZ_GOLEM"], {"depth": 1}, r2.dice, r2.creatures)
	DeepBattle.enemy(state2, "e0").hp = 300
	DeepBattle.enemy(state2, "e0").max_hp = 300
	var vesper: Dictionary = DeepBattle.player(state2, "a")
	hand(vesper, [1, 2, 3, 4, 7])
	var seven: Dictionary = birthstones(run_turn(state2, r2))[0]
	check(bool(seven.fired) and effects_of(seven, "damage").size() == 7 and not bool(tier(seven, "Clean Kill").active), "five different values: a 7 on the d12 is seven cuts, and no Clean Kill")
	var r2b: Dictionary = rngs(7200)
	var state2b: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")], "VESPER")], ["QUARTZ_GOLEM"], {"depth": 1}, r2b.dice, r2b.creatures)
	hand(DeepBattle.player(state2b, "a"), [1, 2, 3, 3, 11])
	var dark: Dictionary = birthstones(run_turn(state2b, r2b))[0]
	check(not bool(dark.fired), "a pair keeps Thousand Cuts dark, however high the d12")
	var r2c: Dictionary = rngs(7300)
	var state2c: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")], "VESPER")], ["QUARTZ_GOLEM"], {"depth": 1}, r2c.dice, r2c.creatures)
	DeepBattle.enemy(state2c, "e0").hp = 300
	DeepBattle.enemy(state2c, "e0").max_hp = 300
	hand(DeepBattle.player(state2c, "a"), [1, 2, 3, 4, 12])
	var clean: Dictionary = birthstones(run_turn(state2c, r2c))[0]
	check(bool(tier(clean, "Thousand Cuts").active) and bool(tier(clean, "Clean Kill").active) and effects_of(clean, "damage").size() == 24, "a crown on the d12: Clean Kill lands every cut twice (%d cuts)" % effects_of(clean, "damage").size())
	check(str(tier(clean, "Clean Kill").count.get("repeat_die", "")) == str(DeepBattle.player(state2c, "a").hand[4].die_id), "and its count takes how many from the d12 too")
	var r3b: Dictionary = rngs(73)
	var state3b: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")], "VESPER")], ["QUARTZ_GOLEM"], {"depth": 1}, r3b.dice, r3b.creatures)
	DeepBattle.enemy(state3b, "e0").hp = 300
	DeepBattle.enemy(state3b, "e0").max_hp = 300
	hand(DeepBattle.player(state3b, "a"), [1, 2, 3, 4, 11])
	var cuts: Dictionary = birthstones(run_turn(state3b, r3b))[0]
	var hits: Array = effects_of(cuts, "damage")
	check(bool(cuts.fired) and hits.size() == 11 and int(hits[0].amount) == 2, "an 11 on the d12 is eleven hits of twice Resonance (%d hits)" % hits.size())
	check(int(hits[hits.size() - 1].get("riposte", 0)) == 1, "Riposte: every hit raises block worth half the Resonance, and at least 1")
	## Half, rounded down: a Rogue at Resonance 9 parries 4 a hit (November 13, 2026).
	var rogue: Dictionary = DeepBattle.player(state3b, "a")
	rogue.resonance = 9
	var parried: Dictionary = DeepBattle._damage(state3b, rogue, DeepBattle.enemy(state3b, "e0"), 3, r3b.dice)
	check(int(parried.get("riposte", 0)) == 4, "Riposte at Resonance 9 is 4 block a hit: %s" % str(parried.get("riposte", 0)))
	var cuts_count: Dictionary = tier(cuts, "Thousand Cuts").count
	var d12: String = str(DeepBattle.player(state3b, "a").hand[4].die_id)
	check(int(cuts_count.get("repeat", 0)) == 11 and str(cuts_count.get("repeat_die", "")) == d12 and int(cuts_count.get("coef", 0)) == 2,
		"Thousand Cuts counts twice Resonance once and takes how many times from the d12 (%s)" % str(cuts_count))
	var large_rng: Dictionary = rngs(73100)
	var large_state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")], "VESPER")], ["QUARTZ_GOLEM"], {"depth": 1}, large_rng.dice, large_rng.creatures)
	var large_player: Dictionary = DeepBattle.player(large_state, "a")
	large_player.dice[4] = DeepDice.make("D100", str(large_player.dice[4].id))
	DeepBattle.enemy(large_state, "e0").hp = 1000
	DeepBattle.enemy(large_state, "e0").max_hp = 1000
	hand(large_player, [1, 2, 3, 4, 99])
	var large_cuts: Dictionary = birthstones(run_turn(large_state, large_rng))[0]
	check(bool(large_cuts.fired) and effects_of(large_cuts, "damage").size() == 99, "Thousand Cuts honours a d100 result without capping at twenty hits")
	## The step has to hold the whole run of bolts, however many there are, or the turn moves
	## on while the Birthstone is still throwing them.
	for played in [cuts, large_cuts]:
		var longest: float = 0.0
		for tier in played.tiers:
			if bool(tier.active):
				longest = maxf(longest, DeepBattle.hits_span(tier.effects))
		check(float(played.duration) >= longest, "a %d-hit Birthstone is given long enough to play it: %.2fs of %.2fs" % [effects_of(played, "damage").size(), longest, float(played.duration)])
	check(DeepBattle.hits_span(effects_of(large_cuts, "damage")) <= DeepBattle.HIT_SPAN, "and a hundred blows still close up into one beat")
	## Cadence: three in a row plays the last gem again, a straight of four hits the room, a
	## straight of five plays the rail again.
	var r4: Dictionary = rngs(74)
	var state4: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE"), stone("MEND")], "CADENCE")], ["QUARTZ_GOLEM", "CAVE_TICK"], {"depth": 1}, r4.dice, r4.creatures)
	for foe in state4.enemies:
		foe.hp = 300
		foe.max_hp = 300
	var cadence: Dictionary = DeepBattle.player(state4, "a")
	cadence.hp = 40
	hand(cadence, [2, 3, 4, 5, 6])
	var events4: Array = run_turn(state4, r4)
	var encores: Array = birthstones(events4)
	var again: Array = fires(events4).filter(func(e: Dictionary) -> bool: return bool(e.get("retrigger", false)) and not bool(e.get("replay", false)))
	check(fires(events4).size() == 6 and encores.size() == 2, "Encore replays both gems and the Birthstone once, and Motif plays the last gem again on each pass: %s" % str(kinds(events4)))
	check(again.size() == 2 and again.all(func(e: Dictionary) -> bool: return int(e.socket) == 1), "Motif's two goes are both the last gem that fired, Mend")
	check(bool(tier(encores[0], "Motif").active) and bool(tier(encores[1], "Motif").active), "three in a row lights Motif on both passes")
	check(bool(fires(events4)[2].replay) and int(fires(events4)[3].resonance) == 4, "the replayed gems keep climbing Resonance (%d)" % int(fires(events4)[3].resonance))
	check(int(tier(encores[0], "Overture").effects[0].raw) == 12 and int(tier(encores[1], "Overture").effects[0].raw) == 24, "Overture hits for 6×2 then 6×4")
	check(bool(encores[1].replay) and not bool(tier(encores[1], "Encore").active), "the second pass does not ask for a third")
	var r4b: Dictionary = rngs(7400)
	var state4b: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE"), stone("MEND")], "CADENCE")], ["QUARTZ_GOLEM"], {"depth": 1}, r4b.dice, r4b.creatures)
	DeepBattle.player(state4b, "a").hp = 40
	hand(DeepBattle.player(state4b, "a"), [2, 3, 4, 8, 11])
	var events4b: Array = run_turn(state4b, r4b)
	var motif: Dictionary = birthstones(events4b)[0]
	check(bool(tier(motif, "Motif").active) and not bool(tier(motif, "Overture").active) and fires(events4b).size() == 3 and int(fires(events4b)[2].socket) == 1 and bool(fires(events4b)[2].retrigger),
		"a run of three alone: Mend plays again after the Birthstone, at full strength: %s" % str(kinds(events4b)))
	## Rue: low dice poison, all low ticks it, all ones tick it Resonance times, and Leech drinks.
	var r5: Dictionary = rngs(75)
	var state5: Dictionary = DeepBattle.begin([player("a", [stone("VENOM")], "RUE")], ["QUARTZ_GOLEM"], {"depth": 1}, r5.dice, r5.creatures)
	var rue: Dictionary = DeepBattle.player(state5, "a")
	rue.hp = 50
	hand(rue, [1, 1, 2, 3, 1])
	var draught: Dictionary = birthstones(run_turn(state5, r5))[0]
	check(bool(tier(draught, "Tincture").active) and bool(tier(draught, "Draught").active) and not bool(tier(draught, "Dregs").active), "five low dice: Tincture and Draught, not Dregs")
	var ticked: Array = effects_of(draught, "tick_poison")
	check(ticked.size() == 1 and ticked[0].ticks.size() == 1 and int(ticked[0].ticks[0].amount) == 2, "Draught ticks the golem's two poison once (%s)" % str(ticked))
	check(ticked[0].ticks[0].has("leech") and int(ticked[0].ticks[0].leech[0].amount) == 1, "Leech heals Rue her Resonance when poison bites")
	var r6: Dictionary = rngs(76)
	var state6: Dictionary = DeepBattle.begin([player("a", [stone("VENOM", 8)], "RUE")], ["QUARTZ_GOLEM"], {"depth": 1}, r6.dice, r6.creatures)
	hand(DeepBattle.player(state6, "a"), [1, 1, 1, 1, 1])
	var dregs: Dictionary = birthstones(run_turn(state6, r6))[0]
	check(dregs.tiers.filter(func(x: Dictionary) -> bool: return bool(x.active)).size() == 3, "all ones fires every tier")
	## Puck: all odd is the Cruel Face; all odd and all different is Full Motley, which takes its place.
	var r7: Dictionary = rngs(77)
	var state7: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")], "PUCK")], ["QUARTZ_GOLEM"], {"depth": 1}, r7.dice, r7.creatures)
	hand(DeepBattle.player(state7, "a"), [1, 3, 5, 7, 9])
	var motley: Dictionary = birthstones(run_turn(state7, r7))[0]
	check(bool(tier(motley, "Full Motley").active) and not bool(tier(motley, "The Cruel Face").active) and bool(tier(motley, "The Cruel Face").get("eclipsed", false)), "Full Motley eclipses the Cruel Face")
	check(effects_of(motley, "damage").size() == 1 and int(effects_of(motley, "damage")[0].raw) == 8 and int(effects_of(motley, "block")[0].amount) == 8, "both faces, doubled")
	var r8: Dictionary = rngs(78)
	var state8: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")], "PUCK")], ["QUARTZ_GOLEM"], {"depth": 1}, r8.dice, r8.creatures)
	hand(DeepBattle.player(state8, "a"), [2, 4, 4, 6, 2])
	var kind: Dictionary = birthstones(run_turn(state8, r8))[0]
	check(bool(tier(kind, "The Kind Face").active) and not bool(tier(kind, "Full Motley").active), "all even with a repeat is only the Kind Face")
	## The Changing Face: a face different from last turn's pays double, and one more each turn
	## the faces keep changing; the same face twice, or a turn with no face, starts it over.
	var r9: Dictionary = rngs(79)
	var state9: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")], "PUCK")], ["QUARTZ_GOLEM"], {"depth": 1}, r9.dice, r9.creatures)
	for foe in state9.enemies:
		foe.hp = 9000
		foe.max_hp = 9000
	var harlequin: Dictionary = DeepBattle.player(state9, "a")
	hand(harlequin, [1, 3, 3, 5, 7])
	var first: Dictionary = birthstones(run_turn(state9, r9))[0]
	check(str(first.face) == "odd" and int(first.change) == 0 and int(effects_of(first, "damage")[0].raw) == 4, "the first face pays its plain four times Resonance")
	check(DeepBattle.next_face_pays(harlequin) == 2 and str(harlequin.last_face) == "odd", "and the other face is worth double next turn")
	hand(harlequin, [2, 4, 4, 6, 8])
	var second: Dictionary = birthstones(run_turn(state9, r9))[0]
	check(str(second.face) == "even" and int(second.change) == 1 and int(effects_of(second, "block")[0].amount) == 8, "the Kind Face after the Cruel one pays double")
	var changed: Dictionary = tier(second, "The Kind Face").count
	check(int(changed.get("change", 0)) == 2 and int(changed.get("coef", 0)) == 8 and int(changed.get("amount", 0)) == 8, "and is counted out doubled (%s)" % str(changed))
	hand(harlequin, [1, 3, 5, 5, 9])
	var third: Dictionary = birthstones(run_turn(state9, r9))[0]
	check(int(third.change) == 2 and int(effects_of(third, "damage")[0].raw) == 12, "and the Cruel Face after that pays triple")
	hand(harlequin, [1, 1, 3, 5, 7])
	var fourth: Dictionary = birthstones(run_turn(state9, r9))[0]
	check(int(fourth.change) == 0 and int(effects_of(fourth, "damage")[0].raw) == 4, "the same face twice running starts over")
	hand(harlequin, [2, 4, 6, 8, 10])
	var fifth: Dictionary = birthstones(run_turn(state9, r9))[0]
	check(bool(tier(fifth, "Full Motley").active) and int(fifth.change) == 1 and int(effects_of(fifth, "damage")[0].raw) == 16 and int(effects_of(fifth, "block")[0].amount) == 16, "a Full Motley on a changed face is doubled too")
	hand(harlequin, [1, 2, 3, 4, 5])
	var none: Dictionary = birthstones(run_turn(state9, r9))[0]
	check(not bool(none.fired) and str(none.face) == "" and DeepBattle.next_face_pays(harlequin) == 1, "a mixed hand shows no face, and the run is over")
	hand(harlequin, [1, 3, 5, 7, 9])
	var afresh: Dictionary = birthstones(run_turn(state9, r9))[0]
	check(int(afresh.change) == 0 and int(effects_of(afresh, "damage")[0].raw) == 8, "so the next face pays plain again")
	## Florin: Lucky deals Resonance a crown; two crowns earn a reroll next turn, three a bonus
	## Gambler's die, four double Resonance next turn, five the Jackpot; none is a Bust.
	## A golem stout enough to outlast the whole rail, so every tier is reached and reported.
	var gambler := func(id: String, bank: int, seed_value: int) -> Dictionary:
		var streams: Dictionary = rngs(seed_value)
		var unit: Dictionary = DeepBattle.make_player(id, "Florin", "FLORIN", [stone("STRIKE")], dice(DeepContent.character("FLORIN").dice, id))
		## His sockets are Gold: a Red Strike in one would ring nothing (November 18, 2026).
		unit.sockets = unit.sockets.map(func(_socket: Variant) -> String: return UNLIT)
		unit.ore = bank
		var fight: Dictionary = DeepBattle.begin([unit], ["QUARTZ_GOLEM"], {"depth": 1}, streams.dice, streams.creatures)
		for foe in fight.enemies:
			foe.hp = 9000
			foe.max_hp = 9000
		return {"state": fight, "rng": streams}
	## A chosen hand, as if thrown, with no crowns banked from the real throw: the rail rings
	## once for Strike, so High Roller reads Resonance 1.
	var deal := func(unit: Dictionary, numbers: Array) -> void:
		hand(unit, numbers)
		unit.initial_resonance = 0
	var nine: Dictionary = gambler.call("a", 100, 79)
	var florin9: Dictionary = DeepBattle.player(nine.state, "a")
	check(int(florin9.pot) == 0 and DeepRules.pyrite(florin9) == 100, "nothing is staked as the fight opens")
	deal.call(florin9, [7, 7, 7, 1, 2])
	var roller: Dictionary = birthstones(run_turn(nine.state, nine.rng))[0]
	check(bool(tier(roller, "Lucky").get("active", false)) and int(tier(roller, "Lucky").effects[0].amount) == 21, "three crowns at Resonance 1 deal 21: seven times Resonance a crown")
	check(bool(tier(roller, "Heating Up").get("active", false)) and bool(tier(roller, "Hot Streak").get("active", false)) and not bool(tier(roller, "On Fire").get("active", false))
		and not bool(tier(roller, "Jackpot").get("active", false)) and not bool(tier(roller, "Bust").get("active", false)), "three crowns light Lucky, Heating Up and Hot Streak, and no further")
	## The next turn has begun: Heating Up's reroll is in it, and Hot Streak's die is in the bowl.
	check(int(florin9.rerolls_max) == int(DeepContent.constant("rerolls", 2)) + 1, "Heating Up adds a reroll to the next turn (%d)" % int(florin9.rerolls_max))
	var lent: Array = florin9.dice.filter(func(d: Dictionary) -> bool: return bool(d.get("bonus", false)))
	check(lent.size() == 1 and str(lent[0].shape) == "D6" and str(lent[0].pattern) == "gamblers" and florin9.hand.size() == 6, "Hot Streak puts a Gambler's die in the next throw")
	check(florin9.hand.any(func(r: Dictionary) -> bool: return bool(r.get("bonus", false)) and not bool(r.get("phantom", false))), "it is thrown with the hand, so it can be thrown again")
	check(DeepBattle.dice_after_fight(florin9).size() == 5, "and it never leaves the fight with him")
	deal.call(florin9, [1, 2, 3, 4, 5])
	run_turn(nine.state, nine.rng)
	check(florin9.dice.size() == 5 and florin9.hand.size() == 5, "the bonus die is gone the turn after")
	var ten: Dictionary = gambler.call("a", 100, 80)
	var florin10: Dictionary = DeepBattle.player(ten.state, "a")
	deal.call(florin10, [7, 7, 7, 7, 1])
	var fire: Dictionary = birthstones(run_turn(ten.state, ten.rng))[0]
	check(bool(tier(fire, "On Fire").get("active", false)) and bool(florin10.resonance_doubled), "four crowns: On Fire doubles the next turn's Resonance")
	deal.call(florin10, [7, 1, 2, 3, 4])
	var doubled: Dictionary = birthstones(run_turn(ten.state, ten.rng))[0]
	check(bool(doubled.get("doubled", false)) and int(doubled.resonance) == 2 and int(tier(doubled, "Lucky").effects[0].amount) == 14, "and High Roller reads the whole total twice over (%d)" % int(doubled.resonance))
	check(not bool(florin10.resonance_doubled), "for that one turn")
	var eleven: Dictionary = gambler.call("a", 100, 81)
	var florin11: Dictionary = DeepBattle.player(eleven.state, "a")
	deal.call(florin11, [7, 7, 7, 7, 7])
	var jackpot: Dictionary = birthstones(run_turn(eleven.state, eleven.rng))[0]
	var jackpot_hits: Array = tier(jackpot, "Jackpot").get("effects", []).filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "damage")
	check(bool(tier(jackpot, "Jackpot").get("active", false)) and jackpot_hits.size() == 7 and jackpot_hits.all(func(e: Dictionary) -> bool: return int(e.amount) == 10), "five crowns: the Jackpot deals 10x Resonance seven times (%d hits)" % jackpot_hits.size())
	check(int(florin11.gold) == 10, "and pays 10x Resonance in pyrite (%d)" % int(florin11.gold))
	check(bool(tier(jackpot, "Lucky").get("active", false)) and bool(tier(jackpot, "On Fire").get("active", false)), "every tier it passed on the way pays too")
	var twelve: Dictionary = gambler.call("a", 100, 82)
	var florin12: Dictionary = DeepBattle.player(twelve.state, "a")
	deal.call(florin12, [1, 2, 3, 4, 5])
	var bust: Dictionary = birthstones(run_turn(twelve.state, twelve.rng))[0]
	## The bank pays first, so a Bust that downs him has still taken its pyrite.
	var paid: Array = effects_of(bust, "lose_pyrite")
	var bled: Array = effects_of(bust, "damage")
	## Pyrite only since the balance review of December 14, 2026 (F1): no health.
	check(bool(tier(bust, "Bust").get("active", false)) and bled.is_empty(),
		"no crown: a Bust takes no health off him (%s)" % str(tier(bust, "Bust").effects))
	check(DeepRules.pyrite(florin12) == 99 and paid.size() == 1 and int(paid[0].get("lost", 0)) == 1, "and Resonance out of his bank (%d left)" % DeepRules.pyrite(florin12))
	var broke: Dictionary = gambler.call("b", 0, 83)
	var florin13: Dictionary = DeepBattle.player(broke.state, "b")
	deal.call(florin13, [1, 2, 3, 4, 5])
	run_turn(broke.state, broke.rng)
	check(DeepRules.pyrite(florin13) == 0 and int(florin13.pyrite_delta) == 0, "a Bust takes no more than the bank holds")

func _test_passives() -> void:
	## Second Wind: Ardor heals for the rerolls he did not spend.
	var r: Dictionary = rngs(91)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("GUARD", 20)])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	var a: Dictionary = DeepBattle.player(state, "a")
	a.hp = 50
	hand(a, [6, 6, 1, 2, 3])
	var events: Array = run_turn(state, r)
	var closes: Dictionary = events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "rail_end")[0]
	check(int(closes.unused_rerolls) == 2 and int(closes.healed) == 2 * int(closes.resonance) and int(closes.resonance) > 0,
		"Second Wind pays two unused rerolls the Resonance the rail built, as it closes (%s)" % str(closes))
	var wind: Dictionary = closes.get("count", {})
	check(int(wind.get("coef", 0)) == 2 and int(wind.get("res", 0)) == int(closes.resonance) and int(wind.get("amount", 0)) == 2 * int(closes.resonance) and str(wind.get("kind", "")) == "heal",
		"Second Wind is counted out: the rerolls left, times the Resonance (%s)" % str(wind))
	check(float(closes.duration) >= DeepBattle.BASE_DURATION.rail_end + DeepBattle.birth_span(wind), "and the rail's close waits for it to be counted")
	check(not wind.has("nothing"), "a Second Wind that heals is counted out in full")
	## At full health it heals nothing: no count, only a grey pill for a glance (F1, Nov 13).
	var r_full: Dictionary = rngs(91)
	var full_state: Dictionary = DeepBattle.begin([player("a", [stone("GUARD", 20)])], ["QUARTZ_GOLEM"], {"depth": 1}, r_full.dice, r_full.creatures)
	hand(DeepBattle.player(full_state, "a"), [6, 6, 1, 2, 3])
	var full_close: Dictionary = run_turn(full_state, r_full).filter(func(e: Dictionary) -> bool: return str(e.kind) == "rail_end")[0]
	var idle: Dictionary = full_close.get("count", {})
	check(int(full_close.healed) == 0 and str(idle.get("nothing", "")) == "nothing to heal" and is_equal_approx(DeepBattle.birth_span(idle), DeepBattle.BIRTH_GLANCE),
		"at full health Second Wind is a glance that says there is nothing to heal (%s)" % str(idle))
	var opens: Dictionary = events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "rail_begin")[0]
	check(int(opens.healed) == 0, "nothing is healed as the rail opens, when there is no Resonance to heal on")
	## Sleight: Puck shifts one die to the opposite parity before locking.
	var r2: Dictionary = rngs(92)
	var state2: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")], "PUCK")], ["QUARTZ_GOLEM"], {"depth": 1}, r2.dice, r2.creatures)
	var puck: Dictionary = DeepBattle.player(state2, "a")
	hand(puck, [1, 3, 5, 2, 4])
	var id: String = str(puck.hand[0].die_id)
	check(int(puck.flips) == 1, "the Harlequin starts a turn with one parity shift")
	var flipped: Dictionary = DeepBattle.command(state2, "a", {"kind": "flip", "die": id}, r2.dice)
	check(flipped.ok and int(puck.hand[0].value) == 6 and int(puck.flips) == 0, "a 1 on a d6 shifts to the opposite parity: 6")
	check(not DeepBattle.command(state2, "a", {"kind": "flip", "die": id}, r2.dice).ok, "one parity shift a turn")
	check(not DeepBattle.command(state2, "a", {"kind": "flip", "die": id}, r2.dice).ok, "and Ardor has none")
	var d8_rng: Dictionary = rngs(94)
	var d8_state: Dictionary = DeepBattle.begin([player("c", [stone("STRIKE")], "PUCK")], ["QUARTZ_GOLEM"], {"depth": 1}, d8_rng.dice, d8_rng.creatures)
	var harlequin: Dictionary = DeepBattle.player(d8_state, "c")
	hand(harlequin, [1, 3, 5, 2, 4])
	## The Harlequin's bowl is d6 d6 d8 d8 d10, so the 2 lies on the second d8.
	var d8_id: String = str(harlequin.hand[3].die_id)
	var d8_shift: Dictionary = DeepBattle.command(d8_state, "c", {"kind": "flip", "die": d8_id}, d8_rng.dice)
	check(d8_shift.ok and int(harlequin.hand[3].value) == 7, "a 2 on a d8 shifts to 7, the opposite parity")
	var d3_rng: Dictionary = rngs(95)
	var d3_state: Dictionary = DeepBattle.begin([player("d", [stone("STRIKE")], "PUCK")], ["QUARTZ_GOLEM"], {"depth": 1}, d3_rng.dice, d3_rng.creatures)
	var odd_sided: Dictionary = DeepBattle.player(d3_state, "d")
	odd_sided.dice[0] = DeepDice.make("D3", "d_puck_d3")
	hand(odd_sided, [1, 3, 5, 2, 4])
	var d3_id: String = str(odd_sided.hand[0].die_id)
	var d3_shift: Dictionary = DeepBattle.command(d3_state, "d", {"kind": "flip", "die": d3_id}, d3_rng.dice)
	check(d3_shift.ok and int(odd_sided.hand[0].value) == 2, "a 1 on a d3 shifts to the nearest value of the other parity")
	## All or Nothing: Florin throws the whole bowl or none of it, and every crown that comes up,
	## on any throw, rings the rail once before it starts.
	var r3: Dictionary = rngs(93)
	var gambler: Dictionary = DeepBattle.make_player("a", "Florin", "FLORIN", [stone("STRIKE")], dice(DeepContent.character("FLORIN").dice, "a"))
	gambler.ore = 200
	var state3: Dictionary = DeepBattle.begin([gambler], ["QUARTZ_GOLEM"], {"depth": 1}, r3.dice, r3.creatures)
	var florin: Dictionary = DeepBattle.player(state3, "a")
	var opening: int = florin.hand.filter(func(r: Dictionary) -> bool: return DeepBattle.is_crown(r)).size()
	check(int(florin.pot) == 0 and int(florin.initial_resonance) == opening, "the opening throw's crowns are banked as Resonance (%d of %d)" % [int(florin.initial_resonance), opening])
	var thrown: Dictionary = DeepBattle.command(state3, "a", {"kind": "reroll", "dice": [str(florin.hand[0].die_id)]}, r3.dice)
	var again: int = florin.hand.filter(func(r: Dictionary) -> bool: return DeepBattle.is_crown(r)).size()
	check(thrown.ok and thrown.event.dice.size() == 5, "asking for one die throws all five")
	check(int(florin.initial_resonance) == opening + again and thrown.event.crowned.size() == again, "and its crowns ring too: %d + %d" % [opening, again])
	check(int(DeepBattle.player(state, "a").pot) == 0, "nobody sits down with a stake")
	var picky: Dictionary = DeepBattle.begin([player("z", [stone("STRIKE")])], ["QUARTZ_GOLEM"], {"depth": 1}, r3.dice, r3.creatures)
	var knight: Dictionary = DeepBattle.player(picky, "z")
	var one: Dictionary = DeepBattle.command(picky, "z", {"kind": "reroll", "dice": [str(knight.hand[0].die_id)]}, r3.dice)
	check(one.ok and one.event.dice.size() == 1, "everyone else still picks the dice they throw")

func _test_fingerprint() -> void:
	## A Fingerprint carries the first inclusion of the gem before it: a Cleave behind a Cat's
	## Eye reads the 1 as wild and finds a pair of sixes it could not find alone.
	var r: Dictionary = rngs(41)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 1, 4, 2, ["CATS_EYE"], "eye"), stone("CLEAVE", 1, 4, 2, ["FINGERPRINT"], "print")])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	var a: Dictionary = DeepBattle.player(state, "a")
	hand(a, [1, 6, 2, 3, 5])
	var copied: Dictionary = DeepBattle.stone_at(a, 1)
	check(str(copied.get("copied", "")) == "CATS_EYE" and not a.rail[1].has("copied"), "the Fingerprint carries Cat's Eye, and the rail itself is untouched")
	check(DeepStone.evaluate(copied, a.hand, DeepBattle.rail_context(state, a, 1)).active, "so Cleave reads the 1 as wild and fires")
	var bare: Dictionary = DeepStone.make("CLEAVE", 1, 4, 2, [], {}, "bare")
	check(not DeepStone.evaluate(bare, a.hand, DeepBattle.rail_context(state, a, 1)).active, "which a Cleave without it cannot")
	## In the first socket, or behind a gem with nothing to give, it carries nothing.
	check(DeepStone.fingerprint_source([a.rail[1]], 0) == {"inclusion": "", "from": {}}, "the first socket has nothing before it")
	var plain: Array = [stone("STRIKE"), a.rail[1]]
	check(str(DeepStone.fingerprint_source(plain, 1).inclusion).is_empty() and DeepStone.fingerprinted(plain, 1, plain[1]) == plain[1], "nor behind a gem without inclusions")
	## It skips another Fingerprint and a Void for the next inclusion along.
	var layered: Array = [stone("STRIKE", 1, 4, 1, ["FINGERPRINT", "VOID", "SPARK"]), a.rail[1]]
	check(str(DeepStone.fingerprint_source(layered, 1).inclusion) == "SPARK", "and passes over a Fingerprint and a Void to the Spark behind them")

func _test_hand_mutation_and_retriggers() -> void:
	var r: Dictionary = rngs(31)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("GLIMMER", 1, 4), stone("CLEAVE")])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	var a: Dictionary = DeepBattle.player(state, "a")
	hand(a, [2, 3, 4, 5, 6])
	var events: Array = run_turn(state, r)
	var fired: Array = fires(events)
	check(fired.size() == 2, "Glimmer raises the 2 to a 3 and Cleave finds its pair: %s" % str(kinds(events)))
	check(fired.size() >= 2 and fired[0].effects[0].kind == "upgrade_faces" and int(fired[1].effects[0].amount) == 6, "Cleave reads the new pair of threes")
	## Echo, an opal now, lays a Void copy of the last gem that fired into the rail.
	var r2: Dictionary = rngs(32)
	var state2: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 3), stone("ECHO", 1, 4, 5)])], ["THE_REGENT"], {"depth": 3}, r2.dice, r2.creatures)
	var echoer: Dictionary = DeepBattle.player(state2, "a")
	hand(echoer, [5, 5, 2, 3, 1])
	var fired2: Array = fires(run_turn(state2, r2))
	check(fired2.size() == 3 and str(fired2[2].skill) == "STRIKE" and int(fired2[2].socket) == 2 and not bool(fired2[2].get("retrigger", false)),
		"Echo lays a copy of Strike in the rail and it fires on its own: %s" % str(fired2.map(func(e: Dictionary) -> String: return str(e.skill))))
	var copy: Variant = echoer.rail[2]
	check(copy is Dictionary and str(copy.skill) == "STRIKE" and copy.inclusions.has("VOID") and str(copy.id) != "strike",
		"the copy is a Void gem of its own: %s" % str(copy))
	check(int(DeepStone.place_of(echoer, 2).socket) == 1 and int(DeepStone.place_of(echoer, 2).rider) == 0,
		"riding the Echo's socket, so the screens fold it back under it")
	hand(echoer, [5, 5, 2, 3, 1])
	var again2: Array = fires(run_turn(state2, r2))
	check(again2.size() == 4 and int(again2[3].socket) == 3, "it is still there the turn after, with a second copy ahead of it: %s" % str(again2.map(func(e: Dictionary) -> int: return int(e.socket))))
	## Chatoyance fires twice and Refract rolls a phantom copy of the largest die.
	var r3: Dictionary = rngs(33)
	var state3: Dictionary = DeepBattle.begin([player("a", [stone("REFRACT"), stone("CRUSH", 1, 4, 2, ["CHATOYANCE"])])], ["QUARTZ_GOLEM"], {"depth": 1}, r3.dice, r3.creatures)
	var refractor: Dictionary = DeepBattle.player(state3, "a")
	hand(refractor, [6, 6, 6, 2, 1])
	var events3: Array = run_turn(state3, r3)
	var fired3: Array = fires(events3)
	check(fired3.size() == 3, "Refract, then Crush twice: %s" % str(fired3.map(func(e: Dictionary) -> String: return str(e.skill))))
	## Ardor's bowl is d6 d6 d6 d8 d8: the largest are the d8s, and of the two the one showing 2.
	var thrown3: Dictionary = fired3[0].effects[0]
	## The effect names the phantom by id; it is gone from the hand once the turn is over.
	var ghost: Array = thrown3.get("dice", [])
	check(str(thrown3.kind) == "phantom_roll" and ghost.size() == 1 and str(refractor.dice[3].shape) == "D8" and str(ghost[0]).begins_with(str(refractor.dice[3].id) + "_ph"),
		"a phantom d8 is thrown, a copy of the larger die showing more: %s" % str(ghost))
	check(int(thrown3.get("value", 0)) >= 1 and int(thrown3.get("value", 0)) <= 8, "and lands on one of its own faces")
	check(fired3[1].skill == "CRUSH" and int(fired3[1].effects[0].amount) == 30, "Crush reads the triple of sixes: matched value 6 × 5")
	## Facet passes a Cut step, Double Down can empty the next gem.
	var r4: Dictionary = rngs(34)
	var state4: Dictionary = DeepBattle.begin([player("a", [stone("FACET"), stone("CLEAVE", 1, 0)])], ["QUARTZ_GOLEM"], {"depth": 1}, r4.dice, r4.creatures)
	hand(DeepBattle.player(state4, "a"), [4, 4, 1, 2, 6])
	var fired4: Array = fires(run_turn(state4, r4))
	check(fired4.size() == 2 and int(fired4[1].cut_step) == 1, "Facet lifts Poor Cleave to Fair so a pair of fours fires")

func at_socket(events: Array, socket: int) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "gem_fire" and int(e.get("socket", -1)) == socket)

func _test_opals() -> void:
	## The five opals. Each is checked for the thing only it does, and the pair of
	## Seams at the end for the thing none of them may do: repeat another opal.
	var r: Dictionary = rngs(9)

	## A Seam plays back one color and leaves the rest of the rail alone.
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("GUARD", 4, 4, 3, [], "g1"),
		stone("MEND", 1, 4, 3, [], "m1"), stone("SEAM_RED", 1, 4, 3, [], "h1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	var events: Array = run_turn(state, r)
	check(at_socket(events, 0).size() == 2, "a Red Seam plays the Red gem that fired a second time")
	check(at_socket(events, 1).size() == 1 and at_socket(events, 2).size() == 1, "and leaves the Blue and the Green where they are")
	check(bool(at_socket(events, 0)[1].get("retrigger", false)), "the second go is marked a repeat")

	## Every opal answers to Resonance the rail has already built, so none of them can lead it.
	state = DeepBattle.begin([player("a", [stone("FIRE_OPAL", 1, 4, 3, [], "f0")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(at_socket(events, 0).is_empty(), "an opal first in the rail has no Resonance to answer to, and stays dark")

	## A Fire Opal grows every gem but itself, and the heat outlasts the turn.
	state = DeepBattle.begin([player("a", [stone("STRIKE", 4, 4, 3, [], "s0"), stone("FIRE_OPAL", 1, 4, 3, [], "f1"), stone("STRIKE", 4, 4, 3, [], "s1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(int(state.players[0].gem_buffs.get("s1", {}).get("carat", 0)) == 1, "a Fire Opal puts one carat on the gem beside it, at any Cut")
	check(int(state.players[0].gem_buffs.get("f1", {}).get("carat", 0)) == 0, "and none at all on itself")
	check(int(at_socket(events, 2)[0].carat) == 5, "the gem after it fires as a 5-carat stone, not a 4")
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(int(state.players[0].gem_buffs.get("s1", {}).get("carat", 0)) == 2 and int(at_socket(events, 2)[0].carat) == 6,
		"and the heat is still on the rail next turn")

	## A Doublet wears the gem before it, at its own weight.
	state = DeepBattle.begin([player("a", [stone("STRIKE", 1, 4, 3, [], "s1"), stone("DOUBLET", 10, 4, 3, [], "d1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(str(at_socket(events, 1)[0].skill) == "STRIKE" and str(at_socket(events, 1)[0].worn) == "s1",
		"a Doublet fires as the gem it wears")
	check(int(at_socket(events, 1)[0].carat) == 10 and damage_dealt(at_socket(events, 1)[0]) > damage_dealt(at_socket(events, 0)[0]),
		"and wears it at its own weight, so the heavy slice hits harder than the gem itself")

	## A Matrix wakes what stayed dark: the first two of them, and all of them when Flawless.
	state = DeepBattle.begin([player("a", [stone("GUARD", 4, 4, 3, [], "g1"), stone("CRUSH", 4, 4, 3, [], "c1"),
		stone("CRUSH", 4, 4, 3, [], "c2"), stone("CRUSH", 4, 4, 3, [], "c3"), stone("MATRIX", 1, 4, 3, [], "x1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [2, 2, 3, 4, 6])
	events = run_turn(state, r)
	var dark: Array = events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "gem_fizzle" and int(e.get("socket", -1)) == 1)
	check(dark.size() == 1 and at_socket(events, 1).size() == 1 and at_socket(events, 2).size() == 1,
		"a Crush with no triple stays dark, and a Matrix fires the first two of them anyway")
	check(at_socket(events, 3).is_empty(), "and stops at two")
	check(bool(at_socket(events, 1)[0].get("forced", false)), "a woken gem knows the hand never asked for it")
	state = DeepBattle.begin([player("a", [stone("GUARD", 4, 4, 3, [], "g1"), stone("CRUSH", 4, 4, 3, [], "c1"),
		stone("CRUSH", 4, 4, 3, [], "c2"), stone("CRUSH", 4, 4, 3, [], "c3"), stone("MATRIX", 1, 4, 5, [], "x1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [2, 2, 3, 4, 6])
	events = run_turn(state, r)
	check(at_socket(events, 3).size() == 1, "a Flawless Matrix wakes every gem that stayed dark")

	## A Prelude hands the next gem a second go — and in the last socket, the Birthstone.
	state = DeepBattle.begin([player("a", [stone("GUARD", 4, 4, 3, [], "g1"), stone("PRELUDE", 1, 4, 3, [], "p1"), stone("STRIKE", 4, 4, 3, [], "s1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [2, 2, 3, 4, 6])
	events = run_turn(state, r)
	check(at_socket(events, 2).size() == 3, "a Perfect Prelude gives the gem after it two more goes")
	state = DeepBattle.begin([player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("PRELUDE", 1, 4, 3, [], "p1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 2, 3, 4, 6])
	events = run_turn(state, r)
	check(birthstones(events, "a").size() == 3, "last in the rail, what goes again is the Birthstone")

	## A Seam plays its own color: a Red Seam is an opal, no color, so a Blue Seam leaves it.
	state = DeepBattle.begin([player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("GUARD", 4, 4, 3, [], "g1"),
		stone("SEAM_RED", 1, 4, 3, [], "h1"), stone("SEAM_BLUE", 1, 4, 3, [], "h2")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	var blue: Array = at_socket(events, 3)
	check(blue.size() == 1 and str(blue[0].effects[0].sockets) == "[1]",
		"a Blue Seam plays the Blue gem and steps over the Red Seam, which is no color at all")
	check(at_socket(events, 0).size() == 2 and at_socket(events, 1).size() == 2 and at_socket(events, 2).size() == 1,
		"each gem was played once more and no opal was played twice")
	_test_opals_together(r)
	_test_lit_sockets(r)

func _test_opals_together(r: Dictionary) -> void:
	## Opals never copy or replay opals (owner, November 13, 2026, back to the rule before
	## October 29): a Doublet wears the nearest gem behind it that is no opal, a Seam or Matrix
	## leaves the opals before it, an Echo never copies one. Replays still only reach gems
	## earlier on the rail than the gem replaying.
	## A Rainbow Seam replays the Strike and the Guard, never the Red Seam before it.
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("GUARD", 4, 4, 3, [], "g1"),
		stone("SEAM_RED", 1, 4, 3, [], "h1"), stone("RAINBOW_SEAM", 1, 4, 3, [], "h2")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	var events: Array = run_turn(state, r)
	check(at_socket(events, 2).size() == 1, "a Rainbow Seam leaves the Red Seam before it: opals never replay opals")
	check(at_socket(events, 0).size() == 3 and at_socket(events, 1).size() == 2 and at_socket(events, 3).size() == 1,
		"the Strike plays three times (its own, the Red Seam's, the Rainbow Seam's), the Guard twice: %d, %d, %d" % [at_socket(events, 0).size(), at_socket(events, 1).size(), at_socket(events, 3).size()])
	## A Seam after a Rainbow Seam never reaches back to it.
	state = DeepBattle.begin([player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("RAINBOW_SEAM", 1, 4, 3, [], "h2"), stone("SEAM_RED", 1, 4, 3, [], "h1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(at_socket(events, 1).size() == 1 and at_socket(events, 0).size() == 3, "a Red Seam after a Rainbow Seam plays the Strike, never the Rainbow Seam")
	## A Doublet passes over the Red Seam behind it and wears the Strike.
	state = DeepBattle.begin([player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("SEAM_RED", 1, 4, 3, [], "h1"), stone("DOUBLET", 1, 4, 3, [], "d1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(not at_socket(events, 2).is_empty() and str(at_socket(events, 2)[0].worn) == "s1" and at_socket(events, 0).size() == 2,
		"a Doublet passes over the Red Seam behind it and wears the Strike: %s" % str(at_socket(events, 2).map(func(e: Dictionary) -> String: return str(e.get("worn", "")))))
	## A Matrix wakes only gems before it that are not opals.
	state = DeepBattle.begin([player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("SEAM_RED", 1, 4, 3, [], "h1"), stone("MATRIX", 1, 4, 3, [], "x1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	var fighter: Dictionary = state.players[0]
	fighter.initial_resonance = 0
	hand(fighter, [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(at_socket(events, 2).size() == 1, "a Matrix is never woken back: %d" % at_socket(events, 2).size())
	var unit: Dictionary = {"rail": [stone("STRIKE", 4, 4, 3, [], "s1"), stone("SEAM_RED", 1, 4, 3, [], "h1"), stone("MATRIX", 1, 4, 3, [], "x1")], "sockets": ["RED", "RAINBOW", "RAINBOW"]}
	check(DeepBattle.repeatable(unit, 0) and not DeepBattle.repeatable(unit, 1) and DeepBattle.repeatable(unit, 1, false),
		"an opal is out of an opal's reach, and in the Birthstone's")
	## An Echo never copies an opal, and a Doublet behind an Echo has nothing to wear.
	check(DeepBattle.is_echo(stone("ECHO")) and not DeepBattle.is_echo(stone("STRIKE")), "an Echo is known by its skill")
	var pair: Dictionary = player("a", [stone("ECHO", 1, 4, 3, [], "e1"), stone("DOUBLET", 1, 4, 3, [], "d1")])
	DeepStone.flatten_rail(pair)
	check(DeepBattle.worn_socket(pair, 1) == -1 and not DeepBattle.is_echo(DeepBattle.stone_at(pair, 1)), "a Doublet never wears the Echo behind it")
	state = DeepBattle.begin([player("a", [stone("GUARD", 4, 4, 3, [], "g1"), stone("ECHO", 1, 4, 5, [], "e1"), stone("ECHO", 1, 4, 5, [], "e2")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	for _turn in range(3):
		hand(state.players[0], [4, 4, 5, 5, 5])
		run_turn(state, r)
	var copies: Array = state.players[0].rail.filter(func(s: Variant) -> bool: return s is Dictionary and str(s.get("id", "")).contains("void"))
	check(not copies.is_empty() and copies.all(func(s: Dictionary) -> bool: return not DeepStone.is_opal(s)), "two Echoes lay copies of the Guard, never of each other: %s" % str(copies.map(func(s: Dictionary) -> String: return str(s.skill))))
	check(state.players[0].rail.size() <= DeepBattle.MAX_RAIL, "and the rail stays within its cap")
	## The marks the rail and the loadout show where an opal cannot reach.
	var blocks: Dictionary = DeepBattle.opal_blocks([stone("STRIKE", 4, 4, 3, [], "s1"), stone("SEAM_BLUE", 1, 4, 3, [], "h1"), stone("DOUBLET", 1, 4, 3, [], "d1"),
		stone("ECHO", 1, 4, 3, [], "e1"), stone("RAINBOW_SEAM", 1, 4, 3, [], "h2")])
	check(blocks.has(2) and int(blocks[2][0].at) == 1 and str(blocks[2][0].skill) == "SEAM_BLUE", "the Doublet is marked for the Blue Seam it passes over: %s" % str(blocks))
	check(not blocks.has(3), "an Echo behind a Doublet that wears the Strike copies it, so it is not marked")
	check(blocks.has(4) and blocks[4].map(func(m: Dictionary) -> int: return int(m.at)) == [1, 3], "a Rainbow Seam is marked for the Blue Seam and the Echo before it, not the Doublet wearing a gem: %s" % str(blocks.get(4, [])))
	check(DeepBattle.opal_block_line(stone("DOUBLET", 1, 4, 3, [], "d1"), blocks[2][0]) == "Can't copy Blue Seam: opals never copy opals.", "the plate says why")
	blocks = DeepBattle.opal_blocks([stone("SEAM_RED", 1, 4, 3, [], "h1"), stone("ECHO", 1, 4, 3, [], "e1"), stone("GEMINI", 4, 4, 3, [], "m1"), stone("PRELUDE", 1, 4, 3, [], "p1")])
	check(blocks.has(1) and str(blocks[1][0].verb) == "copy", "an Echo right behind a Seam is marked")
	check(blocks.has(2) and blocks[2].size() == 2 and str(blocks[2][0].verb) == "fire", "a Gemini between two opals is marked for both")
	check(not blocks.has(0) and not blocks.has(3), "a Seam with nothing before it and a Prelude are not marked")

func _test_lit_sockets(r: Dictionary) -> void:
	## A gem rings only from a socket that shows its color (November 18, 2026): there it rings
	## its point (and Harmony's); anywhere else it rings nothing. A Rainbow socket shows
	## everything, opals included, and nothing else shows an opal.
	## Ardor's sockets: Red, Blue, Green, then three Rainbows.
	var state: Dictionary = DeepBattle.begin([lit_player("a", [stone("STRIKE", 4, 4, 3, [], "s1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	var events: Array = run_turn(state, r)
	check(bool(at_socket(events, 0)[0].get("lit", false)) and bool(at_socket(events, 0)[0].get("rang", false)) and int(at_socket(events, 0)[0].gain) == 1, "a Red gem in the Red socket is lit and rings its point (the socket adds none of its own)")
	state = DeepBattle.begin([lit_player("a", [null, stone("STRIKE", 4, 4, 3, [], "s1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(not bool(at_socket(events, 1)[0].get("lit", false)) and not bool(at_socket(events, 1)[0].get("rang", true)) and int(at_socket(events, 1)[0].gain) == 0 and int(at_socket(events, 1)[0].resonance) == 0, "the same gem in the Blue socket is unlit and rings nothing")
	state = DeepBattle.begin([lit_player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), null, null, stone("FIRE_OPAL", 1, 4, 3, [], "f1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(bool(at_socket(events, 3)[0].get("lit", false)) and int(at_socket(events, 3)[0].gain) == 1, "an opal in a Rainbow socket is lit and rings")
	state = DeepBattle.begin([lit_player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("FIRE_OPAL", 1, 4, 3, [], "f1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(not bool(at_socket(events, 1)[0].get("lit", false)) and int(at_socket(events, 1)[0].gain) == 0, "and in the Blue socket it is not, and rings nothing")
	## A two-tone socket shows either color; a rider sits in no socket and is never lit.
	var puck: Dictionary = DeepBattle.begin([lit_player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("VENOM", 4, 4, 3, [], "v1")], "PUCK")], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(puck.players[0], [4, 4, 5, 5, 5])
	events = run_turn(puck, r)
	check(bool(at_socket(events, 0)[0].get("lit", false)) and bool(at_socket(events, 1)[0].get("lit", false)), "Puck's Red/Blue socket shows a Red gem and the Green/Violet one a Violet gem")
	var void_strike: Dictionary = stone("STRIKE", 4, 4, 3, ["VOID"], "s2")
	var rider: Dictionary = lit_player("a", [stone("GUARD", 4, 4, 3, [], "g1")])
	DeepStone.normalize_rail(rider)
	rider.riders[0].append(void_strike)
	state = DeepBattle.begin([rider], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	check(str(state.players[0].sockets[1]) == DeepContent.SOCKET_NONE and not bool(at_socket(events, 1)[0].get("lit", false)), "a rider fires in no socket, and no socket lights for it")
	check(bool(at_socket(events, 1)[0].get("rang", false)) and int(at_socket(events, 1)[0].gain) >= 1, "but it sits in no wrong socket either, so it rings")
	## An unlit gem gives no Harmony to the gem after it: a Red Strike lit in the Red socket,
	## a Red Cleave in the Blue one and a Red Crush in the Green one (both unlit), then a Red
	## Flurry lit in the first Rainbow.
	state = DeepBattle.begin([lit_player("a", [stone("STRIKE", 4, 4, 3, [], "s1"), stone("CLEAVE", 4, 4, 3, [], "c1"), stone("CRUSH", 4, 4, 3, [], "k1"), stone("FLURRY", 4, 4, 3, [], "f1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	events = run_turn(state, r)
	var red_red: Array = at_socket(events, 2)
	var after_dark: Array = at_socket(events, 3)
	check(not red_red.is_empty() and not bool(red_red[0].get("harmony", true)) and int(red_red[0].gain) == 0, "a Red gem after a Red one, both unlit: no Harmony, nothing rung")
	check(not after_dark.is_empty() and bool(after_dark[0].get("rang", false)) and not bool(after_dark[0].get("harmony", true)) and int(after_dark[0].gain) == 1,
		"a lit Red gem after an unlit Red one takes no Harmony from it")

func _test_creatures_and_statuses() -> void:
	var r: Dictionary = rngs(41)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("GUARD", 8)])], ["CAVE_TICK"], {"depth": 1}, r.dice, r.creatures)
	var a: Dictionary = DeepBattle.player(state, "a")
	hand(a, [6, 6, 1, 2, 3])
	## Whatever the tick throws it lands a Gorge: the blow is what this part weighs.
	land_on(DeepBattle.enemy(state, "e0"), "Gorge")
	var events: Array = run_turn(state, r)
	var moves: Array = events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "enemy_move")
	check(moves.size() >= 1, "the tick moved")
	var hit: Dictionary = moves[0]
	var dmg: Array = hit.effects.filter(func(e: Dictionary) -> bool: return str(e.kind) == "damage")
	check(not dmg.is_empty(), "its Gorge is a blow")
	if not dmg.is_empty():
		check(int(dmg[0].absorbed) + int(dmg[0].hp_loss) == int(dmg[0].raw), "damage is split between block and HP")
		check(int(dmg[0].absorbed) > 0, "block absorbed some of it")
	check(int(a.block_lost) == int(dmg[0].absorbed) if not dmg.is_empty() else false, "block lost is remembered for Payback next turn")
	check(state.turn == 2 and int(a.block) == 0, "unused block falls away when the next turn begins (%d left)" % int(a.block))
	## A creature's block soaks one volley of gems, then falls away as it moves.
	var r6: Dictionary = rngs(46)
	var state6: Dictionary = DeepBattle.begin([player("a", [stone("GUARD")])], ["QUARTZ_GOLEM"], {"depth": 1}, r6.dice, r6.creatures)
	var golem6: Dictionary = DeepBattle.enemy(state6, "e0")
	check(int(golem6.block) >= 6, "the golem opens behind its block (%d)" % int(golem6.block))
	DeepBattle.player(state6, "a").locked = true
	DeepBattle.start_resolution(state6)
	var first_move: Dictionary = {}
	var guard6: int = 0
	while DeepBattle.has_steps(state6) and first_move.is_empty() and guard6 < 50:
		guard6 += 1
		var event6: Dictionary = DeepBattle.step(state6, r6.dice, r6.creatures)
		if str(event6.get("kind", "")) == "enemy_move":
			first_move = event6
	check(not first_move.is_empty() and int(golem6.block) == 0, "the golem's leftover block is gone by the time it moves (%d)" % int(golem6.block))
	## Poison ticks and stun skips.
	var r2: Dictionary = rngs(42)
	## The golem is stunned outright: a Hex, which once bound it here, draws its debuff at random
	## since November 2026.
	var state2: Dictionary = DeepBattle.begin([player("a", [stone("VENOM", 4)])], ["QUARTZ_GOLEM"], {"depth": 1}, r2.dice, r2.creatures)
	DeepBattle.enemy(state2, "e0").statuses.stun = 1
	hand(DeepBattle.player(state2, "a"), [6, 6, 1, 2, 3])
	var events2: Array = run_turn(state2, r2)
	var seen2: Array = kinds(events2)
	var golem: Dictionary = DeepBattle.enemy(state2, "e0")
	check(seen2.has("skip") and not seen2.has("enemy_move"), "a stunned golem skips its move: %s" % str(seen2))
	check(seen2.has("tick"), "poison ticked")
	var tick: Dictionary = events2.filter(func(e: Dictionary) -> bool: return str(e.kind) == "tick")[0]
	check(int(tick.ticks[0].amount) == int(floor(6 * 1.75)) and int(golem.statuses.poison) == int(floor(6 * 1.75)) - 1, "poison hurts for its stacks and loses one (%s)" % str(tick.ticks[0]))
	## Party wipe and victory are both endings.
	var r3: Dictionary = rngs(43)
	var state3: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 20)])], ["LANTERN_MOTH"], {"depth": 1}, r3.dice, r3.creatures)
	hand(DeepBattle.player(state3, "a"), [6, 5, 4, 3, 2])
	var events3: Array = run_turn(state3, r3)
	check(state3.phase == "over" and state3.outcome == "victory" and kinds(events3)[kinds(events3).size() - 1] == "battle_over", "a 20-carat Strike ends the moth: %s" % str(kinds(events3)))
	check(bool(fires(events3)[0].effects[0].get("killed", false)), "the killing blow is marked")
	var r4: Dictionary = rngs(44)
	var weak: Dictionary = player("a", [stone("TITHE")])
	weak.hp = 1
	var state4: Dictionary = DeepBattle.begin([weak], ["QUARTZ_GOLEM", "QUARTZ_GOLEM"], {"depth": 10}, r4.dice, r4.creatures)
	hand(DeepBattle.player(state4, "a"), [1, 2, 3, 4, 5])
	for golem4 in state4.enemies:
		land_on(golem4, "Pound")
	var events4: Array = run_turn(state4, r4)
	check(state4.outcome == "defeat" and bool(DeepBattle.player(state4, "a").downed), "one HP against two golems is a wipe: %s" % str(kinds(events4)))
	## Enrage adds damage late: the same Flutter on turn 1 and on turn 8 (two turns of enrage).
	var flutters: Array = []
	for on_turn in [1, 8]:
		var r5: Dictionary = rngs(45)
		var state5: Dictionary = DeepBattle.begin([player("a", [stone("GUARD", 20)])], ["LANTERN_MOTH"], {"depth": 1}, r5.dice, r5.creatures)
		state5.turn = on_turn
		hand(DeepBattle.player(state5, "a"), [6, 6, 1, 3, 5])
		land_on(DeepBattle.enemy(state5, "e0"), "Flutter")
		var events5: Array = run_turn(state5, r5)
		var move5: Array = events5.filter(func(e: Dictionary) -> bool: return str(e.kind) == "enemy_move" and str(e.move) == "Flutter")
		flutters.append(int(move5[0].effects[0].raw) if not move5.is_empty() else -1)
	var flutter_amount: int = int(DeepCreatures.move_in(DeepContent.creature("LANTERN_MOTH").moves, "Flutter").effects[0].amount)
	check(int(flutters[0]) == flutter_amount and int(flutters[1]) == flutter_amount + 2 * DeepBattle.enrage_step({}),
		"on turn 8 the moth's Flutter of %d becomes %d with enrage: %s" % [flutter_amount, flutter_amount + 2 * DeepBattle.enrage_step({}), str(flutters)])

func _test_forecast_matches() -> void:
	var r: Dictionary = rngs(51)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("GLIMMER", 1, 4), stone("CLEAVE", 2), stone("STRIKE", 3), stone("GUARD", 5)])], ["QUARTZ_GOLEM"], {"depth": 4}, r.dice, r.creatures)
	var a: Dictionary = DeepBattle.player(state, "a")
	hand(a, [2, 3, 4, 5, 6])
	var forecast: Dictionary = DeepBattle.forecast(state, "a")
	check(forecast.sockets.size() == DeepContent.character("ARDOR").sockets.size() and forecast.sockets[1].active and forecast.sockets[3].active, "the forecast sees Cleave and Guard firing after Glimmer")
	check(a.hand[0].value == 2 and state.phase == "planning", "the forecast leaves the real state alone")
	check(forecast.has("birthstone") and bool(forecast.birthstone.fired), "the forecast sees Rally firing on the pair Glimmer makes")
	var events: Array = run_turn(state, r)
	var fired: Array = fires(events)
	var actual_damage: int = 0
	var actual_block: int = 0
	var landed: Array = []
	for event in fired:
		landed.append_array(event.effects)
	for event in birthstones(events):
		for entry in event.tiers:
			landed.append_array(entry.effects)
	for effect in landed:
		if str(effect.kind) == "damage":
			actual_damage += int(effect.raw)
		if str(effect.kind) == "block":
			actual_block += int(effect.amount)
	check(int(forecast.totals.damage) == actual_damage, "forecast damage equals what happened: %d vs %d" % [int(forecast.totals.damage), actual_damage])
	check(int(forecast.totals.block) == actual_block, "forecast block equals what happened: %d vs %d" % [int(forecast.totals.block), actual_block])
	check(int(forecast.totals.resonance) == int(fired[fired.size() - 1].resonance), "forecast Resonance matches")

func _test_forecast_repeated_gems() -> void:
	var r: Dictionary = rngs(614)
	var unit: Dictionary = player("a", [stone("STRIKE", 1, 4, 2, ["CHATOYANCE"]), stone("GUARD", 1, 4, 2, ["CHATOYANCE"])])
	unit.birthstone = {}
	unit.passive = {}
	var state: Dictionary = DeepBattle.begin([unit], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	state.enemies[0].hp = 10000
	state.enemies[0].max_hp = 10000
	hand(DeepBattle.player(state, "a"), [6, 6, 2, 3, 1])
	var before: String = JSON.stringify(state)
	var preview: Dictionary = DeepBattle.forecast(state, "a")
	check(JSON.stringify(state) == before, "repeated-gem forecasting leaves the live fight untouched")
	var actual: Dictionary = {"damage": 0, "block": 0}
	var fired: Array = fires(run_turn(state, r))
	for event in fired:
		for effect in event.get("effects", []):
			var kind: String = str(effect.get("kind", ""))
			if actual.has(kind):
				actual[kind] += int(effect.get("raw", effect.get("amount", 0))) if kind == "damage" else int(effect.get("amount", 0))
	check(fired.size() == 4 and int(preview.totals.fires) == 4, "both Chatoyance gems fire twice in the forecast and live turn")
	check(int(preview.totals.damage) == int(actual.damage), "forecast adds both Chatoyance hits: %d vs %d" % [int(preview.totals.damage), int(actual.damage)])
	check(int(preview.totals.block) == int(actual.block), "forecast adds both Chatoyance block gains: %d vs %d" % [int(preview.totals.block), int(actual.block)])
	var changing: Dictionary = DeepBattle.begin([player("a", [stone("GLIMMER", 1, 4, 2, ["CHATOYANCE"])])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	hand(DeepBattle.player(changing, "a"), [6, 8, 8, 8, 8])
	var changed: Dictionary = DeepBattle.forecast(changing, "a")
	check(bool(changed.sockets[0].active) and int(changed.sockets[0].fires) == 1, "Glimmer stays lit when its first activation raises its only qualifying die past the trigger for its repeat")

func _test_patch_stream() -> void:
	var r: Dictionary = rngs(61)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE"), stone("GUARD"), stone("VENOM")]), player("b", [stone("CLEAVE"), stone("MEND")], "RUE")],
		["CAVE_TICK", "MAGPIE"], {"depth": 2}, r.dice, r.creatures)
	var mirror: Dictionary = state.duplicate(true)
	for unit in state.players:
		unit.locked = true
	DeepBattle.start_resolution(state)
	var steps: int = 0
	var bytes: int = 0
	while DeepBattle.has_steps(state) and steps < 100:
		var before: Dictionary = state.duplicate(true)
		var event: Dictionary = DeepBattle.step(state, r.dice, r.creatures)
		if event.is_empty():
			continue
		var patch: Variant = DeepPatch.diff(before, state)
		bytes += JSON.stringify(patch).length()
		mirror = DeepPatch.apply(mirror, patch)
		steps += 1
	check(steps > 3, "several steps were streamed")
	check(JSON.stringify(mirror) == JSON.stringify(state), "a mirror fed patches ends identical to the host")
	check(bytes / steps < 12000, "a patch is a few kilobytes at most (%d bytes per step)" % (bytes / steps))
	check(DeepPatch.diff({"a": 1}, {"a": 1.0}) == null, "ints and floats that agree do not patch")
	check(DeepPatch.apply({"x": 1}, DeepPatch.diff({"x": 1}, {"y": [1, 2]})) == {"y": [1, 2]}, "keys are removed and added")

func _test_rung_finishes() -> void:
	## The gem that kills the last creature does not end the fight on the spot: the rest of
	## that rail still fires, so a heal or a shield after the killing blow is not lost.
	var r: Dictionary = rngs(77)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 6), stone("GUARD"), stone("MEND")])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	for foe in state.enemies:
		foe.hp = 1
	var unit: Dictionary = state.players[0]
	unit.hp = 10
	hand(unit, [3, 3, 1, 2, 5])
	var events: Array = run_turn(state, r)
	var fired: Array = fires(events, "a").map(func(e: Dictionary) -> int: return int(e.socket))
	check(fired.has(0) and fired.has(2), "the gems after the killing blow still fire: %s" % str(fired))
	check(int(unit.hp) > 10, "and the Mend after it heals: %d" % int(unit.hp))
	check(str(state.outcome) == "victory" and DeepBattle.done(state), "and the fight is won once the rail is done")
	check(not kinds(events).has("enemy_begin"), "and no creature takes a turn after it")
	var over: Array = events.filter(func(e: Dictionary) -> bool: return e.has("battle_over") or str(e.kind) == "battle_over")
	check(not over.is_empty() and str(over[0].kind) in ["rail_end", "battle_over"], "the rail's end is what closes the fight: %s" % str(kinds(events)))
	## In a party, an ally's rail queued after the killing blow still plays: their heal is
	## theirs whether or not the creatures were already dead when it came round.
	var r2: Dictionary = rngs(78)
	var party: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 6)]), player("b", [stone("GUARD"), stone("MEND")])], ["QUARTZ_GOLEM"], {"depth": 1}, r2.dice, r2.creatures)
	for foe in party.enemies:
		foe.hp = 1
	var killer: Dictionary = DeepBattle.player(party, "a")
	var ally: Dictionary = DeepBattle.player(party, "b")
	ally.hp = 10
	hand(killer, [3, 3, 1, 2, 5])
	hand(ally, [3, 3, 1, 2, 5])
	var shared: Array = run_turn(party, r2)
	var ally_fired: Array = fires(shared, "b").map(func(e: Dictionary) -> int: return int(e.socket))
	check(ally_fired.has(1) and int(ally.hp) > 10, "an ally's Mend after the last creature fell still heals: %s, %d" % [str(ally_fired), int(ally.hp)])
	check(str(party.outcome) == "victory" and not kinds(shared).has("enemy_begin"), "and the fight is won once every rail is done")

func _test_whole_fights() -> void:
	## A bot that never rerolls plays fights at three depths. Every fight ends, the same seed
	## replays the same events, and deeper fights are harder.
	var wins: Dictionary = {}
	var streams: Array = []
	for depth in [1, 6, 14]:
		var won: int = 0
		for seed_value in range(12):
			var r: Dictionary = rngs(1000 + depth * 100 + seed_value)
			var mine: Dictionary = DeepContent.mine("QUARRY")
			var keys: Array = DeepForge.encounter(r.creatures, mine, depth)
			var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 4, 2), stone("GUARD", 3, 2), stone("MEND", 2, 2), stone("CLEAVE", 3, 3)]),
				player("b", [stone("BARRAGE", 4, 3), stone("TEMPO", 3, 2), stone("VENOM", 3, 2), stone("BLOOM", 2, 3), stone("CRUSH", 4, 2)], "VESPER")], keys, {"depth": depth}, r.dice, r.creatures)
			var log: Array = []
			var guard: int = 0
			while str(state.phase) != "over" and guard < 60:
				guard += 1
				log.append_array(run_turn(state, r).map(func(e: Dictionary) -> String: return str(e.kind) + ":" + str(e.get("unit", "")) + ":" + str(e.get("effects", []).size())))
			check(state.phase == "over", "a fight at depth %d ends (turn %d)" % [depth, state.turn])
			if state.outcome == "victory":
				won += 1
			if seed_value == 0:
				streams.append(log)
		wins[depth] = won
	check(wins[1] >= wins[14], "depth 14 is not easier than depth 1: %s" % str(wins))
	check(wins[1] >= 6, "a two-player party mostly wins at depth 1: %s" % str(wins))
	var r_a: Dictionary = rngs(1000 + 100)
	var r_b: Dictionary = rngs(1000 + 100)
	var keys_a: Array = DeepForge.encounter(r_a.creatures, DeepContent.mine("QUARRY"), 1)
	var keys_b: Array = DeepForge.encounter(r_b.creatures, DeepContent.mine("QUARRY"), 1)
	var s_a: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")])], keys_a, {"depth": 1}, r_a.dice, r_a.creatures)
	var s_b: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")])], keys_b, {"depth": 1}, r_b.dice, r_b.creatures)
	var log_a: Array = []
	var log_b: Array = []
	var guard2: int = 0
	while str(s_a.phase) != "over" and guard2 < 40:
		guard2 += 1
		log_a.append(JSON.stringify(run_turn(s_a, r_a)))
		log_b.append(JSON.stringify(run_turn(s_b, r_b)))
	check(log_a == log_b, "the same seeds replay the same fight")

func _test_tally() -> void:
	## A gem's count says what really happened: the dice it read and what they showed, how
	## the skill made them its number, every multiplier laid on it, and the figure that landed.
	var r: Dictionary = rngs(83)
	var bowl: Array = dice(DeepContent.character("ARDOR").dice, "a")
	bowl[1].material = "ruby"
	var rail: Array = [stone("STRIKE", 7, 2, 3), stone("CRUSH", 16, 2, 5), stone("GUARD", 9, 3, 3), stone("CASCADE", 3, 4, 3)]
	var state: Dictionary = DeepBattle.begin([DeepBattle.make_player("a", "A", "ARDOR", rail, bowl)], ["RAIL_RAT"], {"depth": 1}, r.dice, r.creatures)
	for foe in state.enemies:
		foe.hp = 999
		foe.max_hp = 999
	hand(DeepBattle.player(state, "a"), [4, 4, 4, 2, 5])
	var by_skill: Dictionary = {}
	for event in fires(run_turn(state, r), "a"):
		by_skill[str(event.skill)] = event
	var strike: Dictionary = by_skill.get("STRIKE", {}).get("tally", {})
	check(strike.get("dice", []).map(func(d: Dictionary) -> int: return int(d.value)) == [2, 4, 4] and strike.get("link", {"op": "?"}).is_empty() and int(strike.get("base", 0)) == 10,
		"a Strike's three low dice add up to its number: %s" % str(strike))
	check(strike.get("mults", []).map(func(m: Dictionary) -> String: return str(m.what)) == ["material", "carat"] and int(strike.get("amount", 0)) == 37,
		"then the Ruby die and seven carats multiply it, 10 x 1.5 x 2.5 = 37: %s" % str(strike.get("mults", [])))
	var landed: Array = by_skill.get("STRIKE", {}).get("effects", []).filter(func(e: Dictionary) -> bool: return str(e.kind) == "damage")
	check(not landed.is_empty() and int(landed[0].get("raw", 0)) == int(strike.get("amount", -1)), "and 37 is what the blow carried")
	var crush: Dictionary = by_skill.get("CRUSH", {}).get("tally", {})
	check(str(crush.get("link", {}).get("op", "")) == "x" and int(crush.link.get("from", 0)) == 4 and int(crush.link.get("by", 0)) == 5 and int(crush.get("base", 0)) == 20,
		"a Crush is the matched value five times over, not its dice added up: %s" % str(crush.get("link", {})))
	check(crush.get("mults", []).map(func(m: Dictionary) -> String: return str(m.what)) == ["material", "carat", "clarity"] and int(crush.get("amount", 0)) == 213,
		"Ruby, sixteen carats and Flawless: 20 x 1.5 x 4.75 x 1.5 = 213 (%d)" % int(crush.get("amount", 0)))
	var guard: Dictionary = by_skill.get("GUARD", {}).get("tally", {})
	check(str(guard.get("kind", "")) == "block" and str(guard.get("link", {}).get("op", "")) == "=" and int(guard.get("base", 0)) == 4,
		"a Guard's number is its pair's value, which the dice only woke: %s" % str(guard))
	check(guard.get("mults", []).size() == 1 and int(guard.get("amount", 0)) == 12, "a red Ruby does nothing for a blue gem; nine carats triple it")
	var cascade: Dictionary = by_skill.get("CASCADE", {}).get("tally", {})
	check(not cascade.get("dice", []).is_empty() and not cascade.has("amount"), "a gem with no figure to land shows only the dice that woke it")
	for skill in by_skill:
		var event: Dictionary = by_skill[skill]
		var tally: Dictionary = event.get("tally", {})
		check(float(event.duration) >= DeepBattle.BASE_DURATION.gem_fire + DeepBattle.tally_span(tally) - 0.001, "%s holds the step long enough to count itself out" % skill)
		if not tally.has("amount"):
			continue
		var magnitude: float = 1.0
		for m in tally.mults:
			magnitude *= float(m.x)
		var added: int = 0
		for entry in tally.adds:
			added += int(entry.by)
		check(int(floor(float(tally.base) * magnitude + 0.0001)) + added == int(tally.amount), "%s's count adds up: %d x %.4f + %d = %d" % [skill, int(tally.base), magnitude, added, int(tally.amount)])

func _test_tally_pace_and_creatures() -> void:
	## The host's count pace shortens every count alike, the forecast keeps each gem's count
	## for the plate a hovered gem shows, and a creature's blow is counted the same way: its
	## dice, the mine's weight on it, what goes on top, and block soaking it as it lands.
	var full: Dictionary = {"dice": [{"id": "a", "value": 3}, {"id": "b", "value": 4}], "amount": 10, "mults": [{"what": "carat", "x": 1.5}], "adds": [], "link": {}}
	var quick: Dictionary = full.duplicate(true)
	quick.pace = 0.5
	var off: Dictionary = full.duplicate(true)
	off.pace = 0.0
	check(is_equal_approx(DeepBattle.tally_span(quick), DeepBattle.tally_span(full) * 0.5), "Quick plays a count in half the time")
	check(is_equal_approx(DeepBattle.tally_span(off), DeepBattle.TALLY_GLANCE), "Off shows only the figure, for a moment")
	var r: Dictionary = rngs(91)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 7, 2, 3), stone("GUARD", 9, 3, 3)])], ["RAIL_RAT"], {"depth": 1}, r.dice, r.creatures)
	var a: Dictionary = DeepBattle.player(state, "a")
	hand(a, [4, 4, 6, 2, 5])
	## The rat bites whatever it throws: its blow is what gets counted.
	for rat in state.enemies:
		land_on(rat, "Bite")
	var forecast: Dictionary = DeepBattle.forecast(state, "a")
	check(int(forecast.sockets[0].get("tally", {}).get("amount", -1)) == 25, "the forecast keeps a gem's count for the plate a hover shows: %s" % str(forecast.sockets[0].get("tally", {})))
	for foe in state.enemies:
		foe.hp = 999
		foe.max_hp = 999
		foe.damage_mult = 3.0
	state.count_pace = 0.5
	a.hp = 500
	a.max_hp = 500
	var events: Array = run_turn(state, r)
	var gem: Dictionary = fires(events, "a")[0]
	check(is_equal_approx(float(gem.tally.get("pace", 1.0)), 0.5), "a gem's count carries the pace the host chose")
	var counted: Array = events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "enemy_ability" and not e.get("tally", {}).is_empty())
	check(not counted.is_empty(), "a creature's blow is counted before it lands")
	for event in counted:
		var tally: Dictionary = event.tally
		var magnitude: float = 1.0
		for m in tally.mults:
			magnitude *= float(m.x)
		var added: int = 0
		for entry in tally.adds:
			added += int(entry.by)
		check(int(floor(float(tally.base) * magnitude + 0.0001)) + added == int(tally.amount), "%s's count adds up: %d x %.2f + %d = %d" % [str(event.move), int(tally.base), magnitude, added, int(tally.amount)])
		check(tally.mults.any(func(m: Dictionary) -> bool: return str(m.what) == "depth" and is_equal_approx(float(m.x), 3.0)), "the mine's weight on it is laid on as a multiplier")
		check(float(event.duration) >= DeepBattle.BASE_DURATION.enemy_ability + DeepBattle.tally_span(tally) - 0.001, "the creature's step waits for its count")
	var soaked: Array = events.filter(func(e: Dictionary) -> bool:
		return str(e.kind) == "enemy_move" and e.get("effects", []).any(func(h: Dictionary) -> bool: return str(h.get("target", "")) == "a" and int(h.get("absorbed", 0)) > 0))
	check(not soaked.is_empty() and float(soaked[0].duration) > DeepBattle.BASE_DURATION.enemy_move, "a blow block takes part of waits to be counted at the bar")

func _test_tally_stats() -> void:
	## The run's tally: what a player did, kept on the unit through the whole fight (never
	## reset by a new turn), with every blow credited to the gem that threw it, and a tick's
	## damage and kill to whoever put the last stacks on.
	var r: Dictionary = rngs(4242)
	var a: Dictionary = player("a", [stone("STRIKE", 6, 3), stone("GUARD", 3, 2), stone("MEND", 2, 2)])
	var state: Dictionary = DeepBattle.begin([a], ["CAVE_TICK", "CAVE_TICK"], {"depth": 3}, r.dice, r.creatures)
	var guard: int = 0
	while str(state.phase) != "over" and guard < 30:
		guard += 1
		run_turn(state, r)
	var unit: Dictionary = DeepBattle.player(state, "a")
	var tally: Dictionary = DeepBattle.stats_of(unit)
	var lost: int = 0
	for foe in state.enemies:
		lost += int(foe.max_hp) - maxi(0, int(foe.hp))
	check(state.phase == "over", "the tally fight ends (turn %d)" % int(state.turn))
	check(int(tally.damage) == lost, "damage dealt is every point the creatures lost, over every turn: %d vs %d" % [int(tally.damage), lost])
	check(int(tally.turns) == int(state.turn), "a turn is counted for every turn: %d vs %d" % [int(tally.turns), int(state.turn)])
	check(int(tally.rerolls_given) == int(state.turn) * int(DeepContent.constant("rerolls", 2)), "rerolls given count every turn's: %d" % int(tally.rerolls_given))
	check(int(tally.block) > 0 and int(tally.block) >= int(tally.blocked), "block gained, and the damage it blocked: %d / %d" % [int(tally.block), int(tally.blocked)])
	check(int(tally.healed) + int(tally.overheal) > 0, "a Mend heals or overheals: %d / %d" % [int(tally.healed), int(tally.overheal)])
	var hands: int = 0
	for kind in tally.hands:
		hands += int(tally.hands[kind])
	check(hands == int(state.turn), "a hand is counted for every rail: %d" % hands)
	var strike: Dictionary = tally.gems.get("strike", {})
	check(int(strike.get("fires", 0)) > 0 and int(strike.get("damage", 0)) > 0, "the Strike keeps its own tally: %s" % str(strike))
	check(int(strike.get("best", 0)) <= int(tally.best_hit.get("amount", 0)) and str(tally.best_hit.get("stone_id", "")) in ["strike", "guard", "mend", "birthstone"], "the biggest hit names its stone (or the Birthstone): %s" % str(tally.best_hit))
	var fired_as: int = 0
	for key in strike.get("as", {}):
		fired_as += int(strike.as[key])
	check(fired_as == int(strike.get("fires", 0)), "every fire notes the skill it fired as: %s" % str(strike))
	check(int(tally.best_turn.get("amount", 0)) > 0 and int(tally.best_turn.amount) <= int(tally.damage), "the best turn is part of the damage: %s" % str(tally.best_turn))
	check(str(tally.best_turn.get("creature", "")) == "Cave Tick", "the best turn remembers the creature: %s" % str(tally.best_turn))
	if state.outcome == "victory":
		check(int(tally.slain) == 2, "both ticks slain: %d" % int(tally.slain))
	var gem_damage: int = 0
	for id in tally.gems:
		gem_damage += int(tally.gems[id].damage)
	check(gem_damage <= int(tally.damage), "the gems' damage is within the player's: %d vs %d" % [gem_damage, int(tally.damage)])
	## Poison: its ticks and its kills belong to whoever put the last stacks on.
	var r2: Dictionary = rngs(77)
	var b: Dictionary = player("b", [stone("VENOM", 4, 3)], "RUE")
	var s2: Dictionary = DeepBattle.begin([b, player("c", [stone("GUARD", 2, 2)])], ["CAVE_TICK"], {"depth": 1}, r2.dice, r2.creatures)
	var foe: Dictionary = s2.enemies[0]
	foe.statuses.poison = 5
	foe.stacked_by = {"poison": "b"}
	foe.hp = 3
	var before: int = int(DeepBattle.stats_of(DeepBattle.player(s2, "b")).damage)
	var tick: Dictionary = DeepBattle._poison_tick(s2, foe)
	var poisoner: Dictionary = DeepBattle.stats_of(DeepBattle.player(s2, "b"))
	check(int(poisoner.damage) == before + 3 and bool(tick.get("killed", false)), "a poison tick's damage is the poisoner's: %d" % int(poisoner.damage))
	check(int(poisoner.slain) == 1, "a poison kill is the poisoner's: %d" % int(poisoner.slain))
	check(int(DeepBattle.stats_of(DeepBattle.player(s2, "c")).slain) == 0, "and nobody else's")
	## Taken, blocked and downed; a revive is the reviver's.
	var c: Dictionary = DeepBattle.player(s2, "c")
	c.block = 10
	c.hp = 25
	DeepBattle._damage(s2, foe, c, 30, r2.dice, false)
	var took: Dictionary = DeepBattle.stats_of(c)
	check(int(took.taken) == 20 and int(took.blocked) == 10, "taken and blocked: %d / %d" % [int(took.taken), int(took.blocked)])
	DeepBattle._damage(s2, foe, c, 50, r2.dice, false)
	check(int(DeepBattle.stats_of(c).downs) == 1 and bool(c.downed), "a fall is counted")
	DeepBattle._apply_one(s2, DeepBattle.player(s2, "b"), c, "revive", 10, {}, r2.dice)
	check(int(DeepBattle.stats_of(DeepBattle.player(s2, "b")).revives) == 1 and not bool(c.downed), "a revive is the reviver's")
	## What a player puts on creatures and on the party, by kind.
	var venom: Dictionary = DeepBattle._apply_one(s2, DeepBattle.player(s2, "b"), foe, "poison", 4, {}, r2.dice)
	DeepBattle._apply_one(s2, DeepBattle.player(s2, "b"), c, "regeneration", 2, {}, r2.dice)
	var gave: Dictionary = DeepBattle.stats_of(DeepBattle.player(s2, "b"))
	var landed: int = 0 if venom.has("immune") or venom.has("warded") else 4
	check(int(gave.debuffs.get("poison", 0)) == landed and int(gave.buffs.get("regeneration", 0)) == 2, "debuffs and buffs by kind: %s / %s" % [str(gave.debuffs), str(gave.buffs)])
	check(landed == 0 or str(foe.get("stacked_by", {}).get("poison", "")) == "b", "the creature knows whose poison it carries")
	## Hands are named by the best thing they show.
	for entry in [[[4, 4, 4, 4, 4], "quint"], [[2, 2, 2, 2, 5], "quad"], [[1, 2, 3, 4, 5], "straight"], [[2, 2, 2, 5, 5], "full_house"], [[6, 6, 6, 1, 2], "triple"],
			[[3, 3, 5, 5, 1], "two_pair"], [[3, 3, 1, 5, 6], "pair"], [[1, 3, 5, 2, 6], "distinct"]]:
		hand(a, entry[0])
		check(DeepBattle.hand_name(DeepHand.analyze(a.hand)) == str(entry[1]), "%s is %s, not %s" % [str(entry[0]), str(entry[1]), DeepBattle.hand_name(DeepHand.analyze(a.hand))])

func _test_settled_pace() -> void:
	## P3 (November 13, 2026): a rail on which nothing fires is one beat, its fizzles unpaced; once
	## every creature is down, a gem that only attacks still resolves but is not played, and one
	## that shields still is.
	var r: Dictionary = rngs(131)
	var state: Dictionary = DeepBattle.begin([player("a", [stone("GRAFT", 1, 0, 3, [], "g1"), stone("GRAFT", 1, 0, 3, [], "g2")])], ["QUARTZ_GOLEM"], {"depth": 1}, r.dice, r.creatures)
	hand(DeepBattle.player(state, "a"), [1, 2, 4, 5, 6])
	var events: Array = run_turn(state, r)
	var opens: Array = events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "rail_begin")
	var fizzles: Array = events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "gem_fizzle")
	check(not opens.is_empty() and bool(opens[0].get("nothing_fires", false)), "a hand that fires nothing says so as its rail begins")
	check(fizzles.size() == 2 and fizzles.all(func(e: Dictionary) -> bool: return bool(e.get("quiet", false)) and float(e.duration) == 0.0),
		"and its fizzles take no beat of their own (%s)" % str(fizzles.map(func(e: Dictionary) -> float: return float(e.duration))))
	var r2: Dictionary = rngs(132)
	var state2: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 1, 4, 3, [], "s1"), stone("STRIKE", 1, 4, 3, [], "s2"), stone("GUARD", 1, 4, 3, [], "g")])], ["QUARTZ_GOLEM"], {"depth": 1}, r2.dice, r2.creatures)
	DeepBattle.enemy(state2, "e0").hp = 1
	hand(DeepBattle.player(state2, "a"), [6, 6, 5, 4, 2])
	var events2: Array = run_turn(state2, r2)
	var fired: Array = events2.filter(func(e: Dictionary) -> bool: return str(e.kind) == "gem_fire")
	var by_socket: Dictionary = {}
	for e in fired:
		by_socket[int(e.socket)] = e
	check(by_socket.has(0) and not bool(by_socket[0].get("unopposed", false)), "the blow that wins the fight is played in full")
	check(by_socket.has(1) and bool(by_socket[1].get("unopposed", false)) and float(by_socket[1].duration) == 0.0,
		"a gem that only attacks, with nothing left standing, resolves but is not played")
	check(by_socket.has(2) and not bool(by_socket[2].get("unopposed", false)) and float(by_socket[2].duration) > 0.0,
		"a gem that shields still plays once the creatures are down")
	check(str(state2.get("outcome", "")) == "victory", "and the fight is won")
	## In a party, the rails fire in seat order: the second seat's rail still plays after the
	## first seat's won the fight, its attacks unplayed and its guard played.
	var r3: Dictionary = rngs(133)
	var state3: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 1, 4, 3, [], "a1")]), player("b", [stone("STRIKE", 1, 4, 3, [], "b1"), stone("GUARD", 1, 4, 3, [], "b2")])],
		["QUARTZ_GOLEM"], {"depth": 1}, r3.dice, r3.creatures)
	DeepBattle.enemy(state3, "e0").hp = 1
	hand(DeepBattle.player(state3, "a"), [6, 6, 5, 4, 2])
	hand(DeepBattle.player(state3, "b"), [6, 6, 5, 4, 2])
	var fired3: Array = run_turn(state3, r3).filter(func(e: Dictionary) -> bool: return str(e.kind) == "gem_fire")
	var seat_b: Array = fired3.filter(func(e: Dictionary) -> bool: return str(e.unit) == "b")
	check(fired3.size() >= 3 and str(fired3[0].unit) == "a" and not bool(fired3[0].get("unopposed", false)), "the first seat's blow wins the fight, played in full")
	check(seat_b.size() == 2 and bool(seat_b[0].get("unopposed", false)) and not bool(seat_b[1].get("unopposed", false)) and int(DeepBattle.player(state3, "b").block) > 0,
		"the second seat's rail still resolves: its attack unplayed, its guard played and kept (%s)" % str(seat_b.map(func(e: Dictionary) -> bool: return bool(e.get("unopposed", false)))))

# --- laws ----------------------------------------------------------------------------------

func _law_fight(laws: Array) -> Dictionary:
	## A delver and a Cave Tick under these laws, both stripped to round numbers: the blows
	## are thrown by hand, so each law is read on its own.
	var r: Dictionary = rngs(71)
	var context: Dictionary = {"depth": 1}
	if not laws.is_empty():
		context.laws = laws
	var state: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")])], ["CAVE_TICK"], context, r.dice, r.creatures)
	for unit in [DeepBattle.player(state, "a"), DeepBattle.enemy(state, "e0")]:
		_bare(unit)
	return state

func _bare(unit: Dictionary, hp: int = 100, block: int = 0) -> void:
	unit.hp = hp
	unit.max_hp = maxi(hp, 100)
	unit.block = block
	unit.statuses = {}
	unit.erase("creature_stacks")

func _sides(state: Dictionary, way: String) -> Array:
	## [who throws, who takes]: the delver at the creature, or the creature at the delver.
	var a: Dictionary = DeepBattle.player(state, "a")
	var e: Dictionary = DeepBattle.enemy(state, "e0")
	return [a, e] if way == "player" else [e, a]

func _law_notes(hit: Dictionary, key: String) -> Array:
	return hit.get("laws", []).filter(func(n: Dictionary) -> bool: return str(n.get("law", "")) == key)

func _test_laws() -> void:
	## A keystone's law binds players and creatures alike (December 8, 2026): every check below
	## is made twice, the delver's blow on the creature and the creature's on the delver, and
	## asks for the same numbers both ways.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for way in ["player", "creature"]:
		## No keystone, no law: a blow is a blow.
		var plain: Dictionary = _law_fight([])
		var ends: Array = _sides(plain, way)
		ends[1].block = 6
		var bare_hit: Dictionary = DeepBattle._damage(plain, ends[0], ends[1], 12, rng)
		check(not plain.has("laws") and not DeepBattle.law(plain, "ROT") and int(bare_hit.absorbed) == 6 and int(bare_hit.hp_loss) == 6 and not bare_hit.has("laws")
			and ends[1].statuses.is_empty() and ends[0].statuses.is_empty(), "%s: without a keystone no law acts: 12 into 6 Block is 6 stopped and 6 taken, and nothing else" % way)
		## Momentum: a hit that takes health gives whoever landed it 1 Strength.
		var m: Dictionary = _law_fight(["MOMENTUM"])
		ends = _sides(m, way)
		var through: Dictionary = DeepBattle._damage(m, ends[0], ends[1], 5, rng)
		check(DeepBattle.law(m, "MOMENTUM") and int(through.hp_loss) == 5 and int(ends[0].statuses.get("strength", 0)) == 1 and _law_notes(through, "MOMENTUM").size() == 1
			and str(_law_notes(through, "MOMENTUM")[0].unit) == str(ends[0].id) and int(_law_notes(through, "MOMENTUM")[0].amount) == 1, "%s: Momentum gives whoever landed a hit past Block 1 Strength, and says so" % way)
		ends[1].block = 10
		var stopped: Dictionary = DeepBattle._damage(m, ends[0], ends[1], 5, rng)
		check(int(stopped.hp_loss) == 0 and int(ends[0].statuses.get("strength", 0)) == 1 and _law_notes(stopped, "MOMENTUM").is_empty(), "%s: a hit Block stops whole gives nothing" % way)
		var partly: Dictionary = DeepBattle._damage(m, ends[0], ends[1], 7, rng)
		check(int(partly.absorbed) == 5 and int(partly.hp_loss) == 2 and int(ends[0].statuses.get("strength", 0)) == 2, "%s: one that gets partly through does" % way)
		## Spikes answer a blow; an answer is no hit, so it earns nothing.
		ends[1].statuses.spikes = 3
		var spiked: Dictionary = DeepBattle._damage(m, ends[0], ends[1], 4, rng)
		check(spiked.has("spikes") and int(spiked.spikes.hp_loss) == 3 and int(ends[1].statuses.get("strength", 0)) == 0 and int(ends[0].statuses.get("strength", 0)) == 3,
			"%s: Spikes that draw blood are an answer, not a hit: no Strength for them" % way)
		## Rot: a fifth of every hit is laid on as Poison instead, past any Block (a third until the
		## balance review of December 14, 2026).
		var rot: Dictionary = _law_fight(["ROT"])
		ends = _sides(rot, way)
		var open_hit: Dictionary = DeepBattle._damage(rot, ends[0], ends[1], 15, rng)
		check(int(open_hit.raw) == 12 and int(open_hit.hp_loss) == 12 and int(ends[1].statuses.get("poison", 0)) == 3 and int(ends[1].hp) == 88
			and _law_notes(open_hit, "ROT").size() == 1 and str(_law_notes(open_hit, "ROT")[0].unit) == str(ends[1].id) and int(_law_notes(open_hit, "ROT")[0].amount) == 3,
			"%s: under Rot a hit for 15 lands 12 and leaves 3 Poison" % way)
		_bare(ends[1], 100, 5)
		var walled: Dictionary = DeepBattle._damage(rot, ends[0], ends[1], 15, rng)
		check(int(walled.absorbed) == 5 and int(walled.hp_loss) == 7 and int(ends[1].statuses.get("poison", 0)) == 3, "%s: Block meets only the 12, and the 3 Poison goes past it" % way)
		_bare(ends[1])
		var small: Dictionary = DeepBattle._damage(rot, ends[0], ends[1], 4, rng)
		check(int(small.hp_loss) == 4 and int(ends[1].statuses.get("poison", 0)) == 0 and _law_notes(small, "ROT").is_empty(), "%s: a hit for 4 has no fifth to hold back" % way)
		## A Ward turns the Poison away as it would any, and the share is lost with it.
		ends[1].statuses.ward = 1
		var warded: Dictionary = DeepBattle._damage(rot, ends[0], ends[1], 15, rng)
		check(int(warded.hp_loss) == 12 and int(ends[1].statuses.get("poison", 0)) == 0 and int(ends[1].statuses.get("ward", 0)) == 0 and bool(_law_notes(warded, "ROT")[0].warded),
			"%s: a Ward stops Rot's Poison and is spent on it" % way)
		## The stacks are plain on either side: a creature's weight is in the blow already.
		_bare(ends[1])
		rot.creature_damage_pct = 250
		DeepBattle._damage(rot, ends[0], ends[1], 15, rng)
		check(DeepBattle.tick_amount(rot, ends[1], int(ends[1].statuses.get("poison", 0)), "poison") == 3, "%s: Rot's 3 Poison hurts for 3 wherever the fight is" % way)
		## Cinders (HOT_IRON): a hit Block stops Burns whoever threw it for a fifth of what was stopped.
		var brand: Dictionary = _law_fight(["HOT_IRON"])
		ends = _sides(brand, way)
		ends[1].block = 15
		var seared: Dictionary = DeepBattle._damage(brand, ends[0], ends[1], 15, rng)
		check(int(seared.absorbed) == 15 and int(seared.hp_loss) == 0 and int(ends[0].statuses.get("burn", 0)) == 3 and _law_notes(seared, "HOT_IRON").size() == 1
			and str(_law_notes(seared, "HOT_IRON")[0].unit) == str(ends[0].id) and int(_law_notes(seared, "HOT_IRON")[0].amount) == 3, "%s: 15 stopped by Block Burns the attacker for 3" % way)
		ends[1].block = 4
		var grazed: Dictionary = DeepBattle._damage(brand, ends[0], ends[1], 9, rng)
		check(int(grazed.absorbed) == 4 and int(ends[0].statuses.get("burn", 0)) == 3 and _law_notes(grazed, "HOT_IRON").is_empty(), "%s: 4 stopped has no fifth: no Burn" % way)
		var bare_blow: Dictionary = DeepBattle._damage(brand, ends[0], ends[1], 9, rng)
		check(int(bare_blow.absorbed) == 0 and int(ends[0].statuses.get("burn", 0)) == 3, "%s: and a hit on no Block burns nobody" % way)
		brand.creature_damage_pct = 250
		check(DeepBattle.tick_amount(brand, ends[0], 3, "burn") == 3, "%s: the Burn hurts for its stacks on either side" % way)
		## All three on one blow: 15 into 6 Block. Rot holds 3 back, Block stops 6 of the 12, 6 land.
		var all: Dictionary = _law_fight(["MOMENTUM", "ROT", "HOT_IRON"])
		ends = _sides(all, way)
		ends[1].block = 6
		var blow: Dictionary = DeepBattle._damage(all, ends[0], ends[1], 15, rng)
		check(int(blow.absorbed) == 6 and int(blow.hp_loss) == 6 and int(ends[1].statuses.get("poison", 0)) == 3 and int(ends[0].statuses.get("burn", 0)) == 1
			and int(ends[0].statuses.get("strength", 0)) == 1 and blow.laws.size() == 3, "%s: three laws on one blow each do their part" % way)
		## Shatter (the Prism Keystone's law, not the gem of that name): a hit that breaks Block
		## lands double what gets past it.
		var sh: Dictionary = _law_fight(["SHATTER"])
		ends = _sides(sh, way)
		ends[1].block = 6
		var broke: Dictionary = DeepBattle._damage(sh, ends[0], ends[1], 10, rng)
		check(int(broke.absorbed) == 6 and int(broke.hp_loss) == 8 and int(broke.raw) == 14 and int(ends[1].block) == 0 and int(ends[1].hp) == 92 and _law_notes(broke, "SHATTER").size() == 1
			and str(_law_notes(broke, "SHATTER")[0].unit) == str(ends[1].id) and int(_law_notes(broke, "SHATTER")[0].amount) == 4, "%s: 10 into 6 Block breaks it, and the 4 that get past land as 8" % way)
		var bare: Dictionary = DeepBattle._damage(sh, ends[0], ends[1], 10, rng)
		check(int(bare.absorbed) == 0 and int(bare.hp_loss) == 10 and _law_notes(bare, "SHATTER").is_empty(), "%s: a hit into no Block breaks nothing and is not doubled" % way)
		ends[1].block = 20
		var chipped: Dictionary = DeepBattle._damage(sh, ends[0], ends[1], 10, rng)
		check(int(chipped.absorbed) == 10 and int(chipped.hp_loss) == 0 and int(ends[1].block) == 10 and _law_notes(chipped, "SHATTER").is_empty(), "%s: a hit the Block stops, or only chips, is unchanged" % way)
		var exact: Dictionary = DeepBattle._damage(sh, ends[0], ends[1], 10, rng)
		check(int(exact.absorbed) == 10 and int(exact.hp_loss) == 0 and int(ends[1].block) == 0 and _law_notes(exact, "SHATTER").is_empty(), "%s: a hit exactly the Block's size breaks it and doubles nothing" % way)
		## An answer is no hit: Spikes that break the attacker's Block are not doubled.
		ends[0].block = 3
		ends[1].statuses.spikes = 5
		var answered: Dictionary = DeepBattle._damage(sh, ends[0], ends[1], 4, rng)
		check(answered.has("spikes") and int(answered.spikes.absorbed) == 3 and int(answered.spikes.hp_loss) == 2, "%s: Spikes that break Block land what they land, undoubled" % way)
		## The order inside one hit (the ruling): Rot sets its fifth aside, the rest meets Block, a
		## broken Block doubles what gets through, Cinders burns for a fifth of what was stopped,
		## Momentum if health was lost. 15 into 6 Block: 3 held back, 12 meet 6, 6 get through as 12.
		var order: Dictionary = _law_fight(["ROT", "SHATTER", "HOT_IRON", "MOMENTUM"])
		ends = _sides(order, way)
		ends[1].block = 6
		var ruled: Dictionary = DeepBattle._damage(order, ends[0], ends[1], 15, rng)
		check(int(ruled.absorbed) == 6 and int(ruled.hp_loss) == 12 and int(ruled.raw) == 18 and int(ends[1].statuses.get("poison", 0)) == 3 and int(ends[0].statuses.get("burn", 0)) == 1
			and int(ends[0].statuses.get("strength", 0)) == 1 and int(_law_notes(ruled, "SHATTER")[0].amount) == 6 and int(_law_notes(ruled, "ROT")[0].amount) == 3 and ruled.laws.size() == 4,
			"%s: Rot's fifth, then Block, then Shatter's double, then Cinders and Momentum (%d lost, %d Poison, %d Burn)" % [way, int(ruled.hp_loss), int(ends[1].statuses.get("poison", 0)), int(ends[0].statuses.get("burn", 0))])
		## Finale: the biggest hit a side landed this turn lands again, once, when that side is done.
		var side: String = "player" if way == "player" else "enemy"
		var other_side: String = "enemy" if way == "player" else "player"
		var fin: Dictionary = _law_fight(["FINALE"])
		fin.turn = 3
		ends = _sides(fin, way)
		DeepBattle._damage(fin, ends[0], ends[1], 5, rng)
		ends[1].block = 4
		DeepBattle._damage(fin, ends[0], ends[1], 9, rng)
		DeepBattle._damage(fin, ends[0], ends[1], 9, rng)
		DeepBattle._damage(fin, ends[0], ends[1], 2, rng)
		check(int(ends[1].hp) == 100 - 5 - 5 - 9 - 2 and int(fin.finale[side].size) == 9 and int(fin.finale[side].amount) == 9 and not fin.finale.has(other_side), "%s: the book keeps the biggest hit of the turn, the first of two alike" % way)
		ends[1].block = 3
		var echo: Dictionary = DeepBattle._finale(fin, side, rng)
		check(str(echo.get("kind", "")) == "finale" and str(echo.side) == side and str(echo.unit) == str(ends[0].id) and str(echo.target) == str(ends[1].id) and int(echo.amount) == 9 and int(echo.echoes) == 9
			and int(echo.hit.absorbed) == 3 and int(echo.hit.hp_loss) == 6 and int(ends[1].hp) == 79 - 6, "%s: the echo throws the same 9 again, and it meets the Block that stands now" % way)
		check(_law_notes(echo.hit, "FINALE").size() == 1 and str(_law_notes(echo.hit, "FINALE")[0].unit) == str(ends[0].id) and str(_law_notes(echo.hit, "FINALE")[0].target) == str(ends[1].id)
			and int(_law_notes(echo.hit, "FINALE")[0].amount) == 9 and int(_law_notes(echo.hit, "FINALE")[0].thrown) == 9, "%s: and says so: who threw it, at whom, how much" % way)
		check(DeepBattle._finale(fin, side, rng).is_empty() and DeepBattle._finale(fin, other_side, rng).is_empty() and not fin.has("echoing"), "%s: one echo a side, and the echo is never itself echoed" % way)
		## Last turn's biggest hit is not this turn's.
		DeepBattle._damage(fin, ends[0], ends[1], 7, rng)
		fin.turn = 4
		check(DeepBattle._finale(fin, side, rng).is_empty(), "%s: a hit from the turn before is not echoed" % way)
		## An answer is no hit: Spikes are never the biggest hit of anyone's turn.
		ends[1].statuses.spikes = 50
		DeepBattle._damage(fin, ends[0], ends[1], 3, rng)
		check(not fin.finale.has(other_side) and int(fin.finale[side].size) == 3, "%s: Spikes that answer a hit are not in the book" % way)
		## The echo is a hit like any other: under Momentum it earns Strength again.
		var fm: Dictionary = _law_fight(["FINALE", "MOMENTUM"])
		ends = _sides(fm, way)
		DeepBattle._damage(fm, ends[0], ends[1], 6, rng)
		var again: Dictionary = DeepBattle._finale(fm, side, rng)
		check(int(again.hit.hp_loss) == 6 and int(ends[0].statuses.get("strength", 0)) == 2 and _law_notes(again.hit, "MOMENTUM").size() == 1, "%s: the echo carries the other laws: 1 Strength for the hit, 1 for its echo" % way)
		## Without the keystone nothing is kept and nothing echoes.
		var quiet: Dictionary = _law_fight(["MOMENTUM"])
		ends = _sides(quiet, way)
		DeepBattle._damage(quiet, ends[0], ends[1], 6, rng)
		check(not quiet.has("finale") and DeepBattle._finale(quiet, side, rng).is_empty(), "%s: no Finale without its keystone" % way)
	## Seep: at the end of every turn everyone loses a quarter of the health they have, first.
	var pct: int = DeepContent.law_number("SEEP", "pct", 0)
	var seep: Dictionary = _law_fight(["SEEP"])
	var sa: Dictionary = DeepBattle.player(seep, "a")
	var se: Dictionary = DeepBattle.enemy(seep, "e0")
	sa.hp = 80
	se.hp = 46
	sa.statuses.poison = 3
	var ticked: Dictionary = DeepBattle._tick(seep, rng)
	var seeps: Array = ticked.get("ticks", []).filter(func(t: Dictionary) -> bool: return str(t.kind) == "seep")
	check(pct == 25 and int(sa.hp) == 80 - 20 - 3 and int(se.hp) == 46 - 11 and seeps.size() == 2 and int(seeps[0].amount) == 20 and int(seeps[1].amount) == 11
		and str(seeps[0].laws[0].law) == "SEEP", "Seep takes a quarter of everyone's health, rounded down, before Poison ticks (delver %d, creature %d)" % [int(sa.hp), int(se.hp)])
	check(str(ticked.ticks[0].kind) == "seep" and str(ticked.ticks[1].kind) == "poison", "Seep is the first tick on a unit, Poison after it")
	sa.hp = 3
	se.hp = 1
	sa.statuses = {}
	var low: Dictionary = DeepBattle._tick(seep, rng)
	check(int(sa.hp) == 3 and int(se.hp) == 1 and low.is_empty(), "it never takes the last point: nothing from 3 health or less")
	sa.hp = 80
	se.hp = 46
	var none: Dictionary = _law_fight([])
	DeepBattle.player(none, "a").hp = 80
	DeepBattle._tick(none, rng)
	check(int(DeepBattle.player(none, "a").hp) == 80, "and without the keystone nothing seeps")
	## Where the echo goes when the one it hit is gone: a delver's at the creature they aim at,
	## a creature's at the first delver standing.
	var r2: Dictionary = rngs(73)
	var two: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")])], ["CAVE_TICK", "CAVE_TICK"], {"depth": 1, "laws": ["FINALE"]}, r2.dice, r2.creatures)
	var ta: Dictionary = DeepBattle.player(two, "a")
	var first: Dictionary = DeepBattle.enemy(two, "e0")
	var second: Dictionary = DeepBattle.enemy(two, "e1")
	_bare(ta)
	_bare(first, 8)
	_bare(second)
	ta.target = "e1"
	DeepBattle._damage(two, ta, first, 20, rng)
	var moved: Dictionary = DeepBattle._finale(two, "player", rng)
	check(int(first.hp) <= 0 and str(moved.get("target", "")) == "e1" and int(moved.amount) == 20 and int(moved.echoes) == 8 and int(second.hp) == 80,
		"a kill's echo goes at the creature its owner aims at, thrown as it was first thrown (20), though it only had 8 to take")
	var r3: Dictionary = rngs(74)
	var pair: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE")]), player("b", [stone("GUARD")], "VESPER")], ["CAVE_TICK"], {"depth": 1, "laws": ["FINALE"]}, r3.dice, r3.creatures)
	var pa: Dictionary = DeepBattle.player(pair, "a")
	var pb: Dictionary = DeepBattle.player(pair, "b")
	var tick_foe: Dictionary = DeepBattle.enemy(pair, "e0")
	_bare(pa, 6)
	_bare(pb)
	_bare(tick_foe)
	DeepBattle._damage(pair, tick_foe, pb, 4, rng)
	DeepBattle._damage(pair, tick_foe, pa, 9, rng)
	var onto: Dictionary = DeepBattle._finale(pair, "enemy", rng)
	check(bool(pa.get("downed", false)) and str(onto.get("target", "")) == "b" and int(onto.amount) == 9 and int(pb.hp) == 100 - 4 - 9, "a creature's echo of a blow that downed its target goes at the first delver standing")
	## A whole turn through the step machine, under Rot, Shatter and Finale: the party's echo
	## comes after the rail and before the creatures act, theirs after they act and before the
	## tick, and the forecast counted the party's.
	var fr: Dictionary = rngs(72)
	var fore: Dictionary = DeepBattle.begin([player("a", [stone("STRIKE", 8)])], ["CAVE_TICK"], {"depth": 1, "laws": ["ROT", "SHATTER", "FINALE"]}, fr.dice, fr.creatures)
	var fa: Dictionary = DeepBattle.player(fore, "a")
	var fe: Dictionary = DeepBattle.enemy(fore, "e0")
	_bare(fe, 500, 3)
	land_on(fe, "Gorge")
	hand(fa, [6, 6, 1, 2, 3])
	var seen: Dictionary = DeepBattle.forecast(fore, "a")
	check(not fore.has("finale") and int(fe.hp) == 500 and int(fe.block) == 3, "the forecast leaves the fight and Finale's book alone")
	var law_events: Array = run_turn(fore, fr)
	var landed: int = 0
	var shattered: int = 0
	for event in fires(law_events):
		for effect in event.effects:
			if str(effect.kind) == "damage":
				landed += int(effect.raw)
				shattered += _law_notes(effect, "SHATTER").size()
	for event in birthstones(law_events):
		for entry in event.tiers:
			for effect in entry.effects:
				if str(effect.kind) == "damage":
					landed += int(effect.raw)
	var echoes: Array = law_events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "finale")
	var order_of: Array = kinds(law_events)
	var ours: Array = echoes.filter(func(e: Dictionary) -> bool: return str(e.side) == "player")
	var theirs: Array = echoes.filter(func(e: Dictionary) -> bool: return str(e.side) == "enemy")
	check(ours.size() == 1 and theirs.size() == 1 and str(ours[0].unit) == "a" and str(theirs[0].unit) == "e0" and str(theirs[0].target) == "a", "a turn under Finale has one echo for the party and one for the creatures (%s)" % str(order_of))
	if ours.size() == 1 and theirs.size() == 1:
		var our_at: int = law_events.find(ours[0])
		var their_at: int = law_events.find(theirs[0])
		var moves_at: Array = range(law_events.size()).filter(func(i: int) -> bool: return str(law_events[i].kind) == "enemy_move")
		var tick_at: int = order_of.find("tick")
		check(our_at > order_of.rfind("gem_fire") and not moves_at.is_empty() and our_at < int(moves_at[0]) and their_at > int(moves_at[-1]) and (tick_at < 0 or their_at < tick_at),
			"the party's echo lands after its rail and before the creatures act; theirs after they act and before the tick")
		check(landed > 0 and shattered >= 1 and int(seen.totals.damage) == landed + int(ours[0].hit.raw) and int(seen.finale.amount) == int(ours[0].amount) and str(seen.finale.target) == "e0",
			"the forecast counts what lands under Rot and Shatter, and the party's echo with it: %d forecast, %d landed and %d echoed" % [int(seen.totals.damage), landed, int(ours[0].hit.raw)])
		check(int(fe.statuses.get("poison", 0)) > 0 and int(fa.statuses.get("poison", 0)) > 0, "and Rot rode every one of those hits, the echoes too")
