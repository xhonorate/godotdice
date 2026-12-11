extends SceneTree
## The run's shape (December 2026, docs/RUN_SHAPE.md): the Quarry, two mines chosen at forks,
## then the Rift; each mine tuned by its place in the run; the run's gem pool; the Rift's
## Wardens; fights of at most two kinds and brute fights; conquest and delvers by count; and
## a run saved before forks still going down the old chain.

var checks: int = 0
var failures: Array = []

func _init() -> void:
	_test_fork_offers()
	_test_planned_route()
	_test_fork_votes()
	_test_slot_tuning()
	_test_stones_by_place()
	_test_gem_pool()
	_test_rift_wardens()
	_test_run_won()
	_test_packs_and_brutes()
	_test_conquest_by_slot()
	_test_delvers_by_count()
	_test_old_saves()
	_test_chart_route()
	print("Run shape: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func stone(skill: String, carat: int = 3, id: String = "") -> Dictionary:
	var s: Dictionary = DeepStone.make(skill, carat, 4, 3, [], {}, id if not id.is_empty() else skill.to_lower())
	s.appraised = true
	return s

func dice(character: String, prefix: String) -> Array:
	var out: Array = []
	var keys: Array = DeepContent.character(character).dice
	for index in range(keys.size()):
		out.append(DeepForge.die_from(keys[index], "%s%d" % [prefix, index]))
	return out

func config(seed_value: int, mine: String = "QUARRY", slot: int = 0) -> Dictionary:
	var made: Dictionary = {"seed": seed_value, "mine": mine, "boons": false, "players": [
		{"id": "a", "name": "Ada", "character": "ARDOR", "rail": [stone("STRIKE", 3, "a_strike"), stone("GUARD", 3, "a_guard"), stone("MEND", 3, "a_mend")], "dice": dice("ARDOR", "a")},
		{"id": "b", "name": "Bo", "character": "VESPER", "rail": [stone("CLEAVE", 3, "b_cleave"), stone("CRUSH", 3, "b_crush"), stone("TEMPO", 3, "b_tempo")], "dice": dice("VESPER", "b")}]}
	if slot > 0:
		made.slot = slot
	return made

func cmd(state: Dictionary, who: String, kind: String, fields: Dictionary = {}) -> Dictionary:
	var c: Dictionary = {"kind": kind}
	c.merge(fields)
	return DeepDescent.command(state, who, c)

func to_hall(state: Dictionary) -> void:
	## Stand the party in the hall of the mine's beaten boss, as the fight leaves it.
	var bottom: int = DeepDescent.bottom_of(state)
	state.phase = "landing"
	state.depth = bottom
	state.records.deepest = bottom
	state.records.wardens = state.schedule.wardens.duplicate()
	state.records.boss = true
	state.landing = {"depth": bottom, "warden_next": true, "cleared": true, "respites": {}}
	## With its keystone taken on the way down (docs/RUN_SHAPE.md "Keystones and laws"; the door's
	## own rules are tests/test_descent.gd's), so the run's shape is what these tests read.
	if DeepDescent.keystones_on(state) and not DeepContent.keystone(str(state.mine)).is_empty():
		state.keystones[str(state.mine)] = {"state": "taken", "by": "a", "depth": bottom}

func push_into(state: Dictionary, mine: String) -> Dictionary:
	## Both players go down from the boss's hall into `mine`. Returns the closing vote's event.
	to_hall(state)
	var first: Dictionary = cmd(state, "a", "choose", {"choice": "descend", "via": mine})
	var second: Dictionary = cmd(state, "b", "choose", {"choice": "descend", "via": mine})
	check(first.ok and second.ok and str(state.mine) == mine, "the party goes down into %s: %s %s" % [mine, str(first.get("error", "")), str(second.get("error", ""))])
	return second.get("event", {})

func batch_of(mine: String) -> Array:
	return DeepContent.mine(mine).get("batch", [])

func _test_fork_offers() -> void:
	var middle: Array = DeepDescent.middle_mines()
	var order: Array = DeepContent.mines_in_order()
	check(middle.size() == 5 and not middle.has("QUARRY") and not middle.has(DeepDescent.endless_mine()), "five middle mines: %s" % str(middle))
	var ever: Dictionary = {}
	for seed_value in range(40):
		var run: Dictionary = DeepDescent.new_run(config(100 + seed_value))
		check(DeepDescent.branching(run) and DeepDescent.run_slot(run) == 1 and str(run.mine) == "QUARRY", "a new run branches and starts at the Quarry, place 1 (seed %d)" % (100 + seed_value))
		var offers: Array = DeepDescent.fork_offers(run)
		check(offers.size() == int(DeepContent.constant("fork_offers", 2)) and offers[0] != offers[1] and offers.all(func(k: Variant) -> bool: return middle.has(str(k)))
			and order.find(str(offers[0])) < order.find(str(offers[1])), "two different middle mines on offer, shallowest first (seed %d): %s" % [100 + seed_value, str(offers)])
		check(DeepDescent.fork_offers(DeepDescent.new_run(config(100 + seed_value))) == offers, "the same seed, the same offers (seed %d)" % (100 + seed_value))
		for key in offers:
			ever[str(key)] = true
		## The second fork offers two of the mines not yet entered.
		var into: String = str(offers[0])
		push_into(run, into)
		var second: Array = DeepDescent.fork_offers(run)
		check(second.size() == 2 and not second.has(into) and second.all(func(k: Variant) -> bool: return middle.has(str(k))), "the second fork offers two mines not yet entered (seed %d): %s" % [100 + seed_value, str(second)])
		## After the third mine, the Rift alone; in the Rift, nothing.
		push_into(run, str(second[1]))
		## Asked in its boss's hall, its keystone taken: the door wants every mine's (`to_hall`).
		to_hall(run)
		check(DeepDescent.fork_offers(run) == [DeepDescent.endless_mine()], "after the third mine the way goes to the Rift alone (seed %d)" % (100 + seed_value))
		to_hall(run)
		check(cmd(run, "a", "choose", {"choice": "descend"}).ok and cmd(run, "b", "choose", {"choice": "descend"}).ok and str(run.mine) == DeepDescent.endless_mine(),
			"one on offer: the way down goes without naming it (seed %d)" % (100 + seed_value))
		check(DeepDescent.fork_offers(run).is_empty() and DeepDescent.run_slot(run) == DeepDescent.run_mines() + 1, "the Rift has no fork (seed %d)" % (100 + seed_value))
	check(ever.size() == middle.size(), "over forty seeds every middle mine is offered: %s" % str(ever.keys()))

func _test_planned_route() -> void:
	## The whole route is drawn when the run starts (December 3, 2026): two mine II, three mine
	## III; the middle mine III is reached from either mine II, each side one only through its own.
	var middle: Array = DeepDescent.middle_mines()
	var centres: Dictionary = {}
	for seed_value in range(30):
		var run: Dictionary = DeepDescent.new_run(config(800 + seed_value))
		var map: Dictionary = DeepDescent.route_map(run)
		check(not map.is_empty() and map.tiers.size() == 3 and map.tiers[0] == ["QUARRY"] and map.tiers[1].size() == 2 and map.tiers[2].size() == 3, "a new run draws its route: %s" % str(map.get("tiers", [])))
		var drawn: Array = map.tiers[1] + map.tiers[2]
		var unique: Dictionary = {}
		for key in drawn:
			unique[str(key)] = true
		check(unique.size() == 5 and drawn.all(func(k: Variant) -> bool: return middle.has(str(k))), "the route holds the five middle mines once each (seed %d)" % (800 + seed_value))
		var a: String = str(map.tiers[1][0])
		var b: String = str(map.tiers[1][1])
		var left: String = str(map.tiers[2][0])
		var centre: String = str(map.tiers[2][1])
		var right: String = str(map.tiers[2][2])
		centres[centre] = true
		check(map.reach[a] == [left, centre] and map.reach[b] == [centre, right], "each mine II reaches its own side and the middle (seed %d)" % (800 + seed_value))
		check(DeepDescent.fork_offers(run) == map.tiers[1], "the first fork offers the two mine II of the route (seed %d)" % (800 + seed_value))
		check(DeepDescent.route_map(DeepDescent.new_run(config(800 + seed_value))) == map, "the same seed, the same route (seed %d)" % (800 + seed_value))
		var into: String = b if seed_value % 2 == 1 else a
		push_into(run, into)
		check(DeepDescent.route_map(run) == map and DeepDescent.on_route(run), "the route stands as drawn once the run is under way (seed %d)" % (800 + seed_value))
		var second: Array = DeepDescent.fork_offers(run)
		check(second == map.reach[into], "the second fork offers the two mine III %s reaches: %s (seed %d)" % [into, str(second), 800 + seed_value])
		var shut: String = right if into == a else left
		to_hall(run)
		check(not cmd(run, "a", "choose", {"choice": "descend", "via": shut}).ok, "the mine III on the other side is out of reach: %s (seed %d)" % [shut, 800 + seed_value])
		push_into(run, str(second[1]))
		to_hall(run)
		check(DeepDescent.fork_offers(run) == [DeepDescent.endless_mine()], "and after it the Rift (seed %d)" % (800 + seed_value))
	check(centres.size() >= 4, "over thirty seeds the middle mine III varies: %s" % str(centres.keys()))
	## A run set down deeper for a test, or one that went off the route, draws as before.
	check(DeepDescent.route_map(DeepDescent.new_run(config(850, "FURNACE", 2))).is_empty(), "a run started deeper has no planned route")
	var off: Dictionary = DeepDescent.new_run(config(851))
	var map2: Dictionary = DeepDescent.route_map(off)
	var outside: String = str(map2.tiers[2][0])
	DeepDescent._push_on(off, DeepDescent.streams_of(off), outside)
	check(not DeepDescent.on_route(off) and DeepDescent.fork_offers(off).size() == 2 and not DeepDescent.fork_offers(off).has(outside), "a run off its route draws its second fork from the mines left: %s" % str(DeepDescent.fork_offers(off)))

func _test_fork_votes() -> void:
	var run: Dictionary = DeepDescent.new_run(config(200))
	to_hall(run)
	var offers: Array = DeepDescent.fork_offers(run)
	var not_offered: Array = DeepDescent.middle_mines().filter(func(k: Variant) -> bool: return not offers.has(str(k)))
	check(not cmd(run, "a", "choose", {"choice": "descend"}).ok, "with two on offer, a way down that names no mine is refused")
	check(not cmd(run, "a", "choose", {"choice": "descend", "via": str(not_offered[0])}).ok, "and one naming a mine not on offer: %s" % str(not_offered[0]))
	check(not cmd(run, "a", "choose", {"choice": "descend", "via": DeepDescent.endless_mine()}).ok and str(run.phase) == "landing" and str(DeepDescent.player(run, "a").choice).is_empty(), "and the Rift from the first fork; nothing is chosen")
	## Both name the same mine: it goes, and nobody tossed for it.
	var same: Dictionary = push_into(run, str(offers[1]))
	check(str(same.get("into", "")) == str(offers[1]) and not same.has("fork_toss") and str(same.get("next_mine", "")) == "QUARRY", "both naming one mine take the party into it: %s" % str(same.get("into", "")))
	## A split vote is a coin toss between the two named, never the first seat's say.
	var won: Dictionary = {}
	for seed_value in range(16):
		var split: Dictionary = DeepDescent.new_run(config(300 + seed_value))
		to_hall(split)
		var named: Array = DeepDescent.fork_offers(split)
		check(cmd(split, "a", "choose", {"choice": "descend", "via": str(named[0])}).ok, "a names %s" % str(named[0]))
		var closed: Dictionary = cmd(split, "b", "choose", {"choice": "descend", "via": str(named[1])})
		var toss: Dictionary = closed.get("event", {}).get("fork_toss", {})
		check(closed.ok and named.has(str(split.mine)) and str(toss.get("won", "")) == str(split.mine) and str(toss.get("how", "")) == "toss"
			and toss.get("votes", {}) == {"a": str(named[0]), "b": str(named[1])}, "a tie is tossed between the two named (seed %d): %s" % [300 + seed_value, str(toss)])
		won[named.find(str(split.mine))] = true
	check(won.has(0) and won.has(1), "over sixteen tied votes each seat's mine is won at least once: %s" % str(won.keys()))

func _test_slot_tuning() -> void:
	var slots: Array = DeepContent.constant("run_slots", [])
	check(slots.size() == DeepDescent.run_mines() + 1, "a place in the run for each mine and the Rift")
	var quarry: Dictionary = DeepDescent.mine_of(DeepDescent.new_run(config(400)))
	check(int(quarry.depth) == int(slots[0].depth) and float(quarry.hp_mult) == float(slots[0].hp_mult) and quarry.carat == slots[0].carat, "the Quarry is tuned as the first place")
	for slot in [2, 3]:
		var tuning: Dictionary = DeepDescent.slot_tuning(slot)
		for mine in DeepDescent.middle_mines():
			var run: Dictionary = DeepDescent.new_run(config(400 + slot, str(mine), slot))
			var shaped: Dictionary = DeepDescent.mine_of(run)
			check(DeepDescent.run_slot(run) == slot and int(shaped.depth) == int(tuning.depth) and float(shaped.hp_mult) == float(tuning.hp_mult) and float(shaped.damage_mult) == float(tuning.damage_mult)
				and shaped.carat == tuning.carat and int(shaped.luck) == int(tuning.luck) and shaped.warden_depths == tuning.warden_depths,
				"%s in place %d: depth %d, health x%s, carats %s, whatever the mine" % [str(mine), slot, int(shaped.depth), str(shaped.hp_mult), str(shaped.carat)])
			check(int(run.schedule.boss) == int(tuning.depth) and DeepDescent.bottom_of(run) == int(tuning.depth), "%s in place %d: its boss on the last floor, %d" % [str(mine), slot, int(tuning.depth)])
			var bands: Array = shaped.get("bands", [])
			check(bands.all(func(b: Dictionary) -> bool: return int(b.from_depth) >= 1 and int(b.from_depth) <= int(tuning.depth)), "%s in place %d: its creature bands fit its length" % [str(mine), slot])
	## The same mine reads its place: the Furnace second is gentler than the Furnace third.
	var second: Dictionary = DeepDescent.mine_of(DeepDescent.new_run(config(410, "FURNACE", 2)))
	var third: Dictionary = DeepDescent.mine_of(DeepDescent.new_run(config(410, "FURNACE", 3)))
	check(float(third.hp_mult) > float(second.hp_mult) and int(third.carat.cap) > int(second.carat.cap), "the Furnace third is tougher and richer than the Furnace second")
	## A mine reached by a fork is tuned as its place too.
	var run: Dictionary = DeepDescent.new_run(config(411))
	var into: String = str(DeepDescent.fork_offers(run)[0])
	push_into(run, into)
	var reached: Dictionary = DeepDescent.mine_of(run)
	check(DeepDescent.run_slot(run) == 2 and int(reached.depth) == int(slots[1].depth) and float(reached.hp_mult) == float(slots[1].hp_mult), "%s reached by the fork is the second place" % into)
	check(int(run.mines_done[0].get("slot", 0)) == 1, "the mine left is recorded with its place")
	## The Rift's place sets its strength and carats; it keeps its endless shape.
	var rift: Dictionary = DeepDescent.mine_of(DeepDescent.new_run(config(412, DeepDescent.endless_mine())))
	check(bool(rift.endless) and float(rift.hp_mult) == float(slots[3].hp_mult) and rift.carat == slots[3].carat, "the Rift is the fourth place")

func _test_stones_by_place() -> void:
	## December 7, 2026: three mines grow the stones less than the old chain did. A Hazard tier
	## lifts each place's band by the place's own `hazard_carats` (at Hazard 20), whichever mine
	## stands there, and rolls kinder by `hazard_luck` a tier; the Rift counts its luck by Wardens.
	var top: int = DeepContent.hazard_max()
	var per_tier: float = float(DeepContent.constant("hazard_luck", 0.25))
	var lifts: Dictionary = {}
	for slot in [1, 2, 3]:
		var tuning: Dictionary = DeepDescent.slot_tuning(slot)
		var mines: Array = ["QUARRY"] if slot == 1 else DeepDescent.middle_mines()
		for mine in mines:
			var plain: Dictionary = DeepDescent.mine_of(DeepDescent.new_run(config(420 + slot, str(mine), 0 if slot == 1 else slot)))
			var made: Dictionary = config(420 + slot, str(mine), 0 if slot == 1 else slot)
			made.hazard = top
			var hard: Dictionary = DeepDescent.mine_of(DeepDescent.new_run(made))
			var band: Dictionary = DeepForge.carat_band(hard, 1)
			var lift: int = int(band.cap) - int(tuning.carat.cap)
			check(lift == int(tuning.hazard_carats) and int(band.soft) - int(tuning.carat.soft) == lift,
				"%s in place %d on Hazard %d: band %s, lifted by the place's %d" % [str(mine), slot, top, str(band), int(tuning.hazard_carats)])
			check(is_equal_approx(DeepForge.luck(hard, 10) - DeepForge.luck(plain, 10), per_tier * float(top)), "%s in place %d: Hazard %d rolls %.1f luckier" % [str(mine), slot, top, per_tier * float(top)])
			lifts[slot] = lift
	check(int(lifts[1]) < int(lifts[2]) and int(lifts[2]) < int(lifts[3]), "the higher tiers lift the later places further: %s" % str(lifts))
	## The Rift: no shallows (its first floor as lucky as mine III's bottom), and its band and its
	## luck climb with every Warden by its place's numbers.
	var slots: Array = DeepContent.constant("run_slots", [])
	var place: Dictionary = slots[3]
	var rift: Dictionary = DeepDescent.mine_of(DeepDescent.new_run(config(430, DeepDescent.endless_mine())))
	var third: Dictionary = DeepDescent.mine_of(DeepDescent.new_run(config(430, "WARRENS", 3)))
	var every: int = DeepDescent.warden_every(rift)
	check(DeepForge.luck(rift, 1) >= DeepForge.luck(third, int(third.depth)), "the Rift's first floor rolls at least as kindly as mine III's bottom: %.1f vs %.1f" % [DeepForge.luck(rift, 1), DeepForge.luck(third, int(third.depth))])
	check(is_equal_approx(DeepForge.luck(rift, every + 1) - DeepForge.luck(rift, every), float(place.luck_per_warden)) and is_equal_approx(DeepForge.luck(rift, every), DeepForge.luck(rift, 1)),
		"the Rift's luck climbs %s at each Warden and not between" % str(place.luck_per_warden))
	check(int(DeepForge.carat_band(rift, every + 1).cap) - int(DeepForge.carat_band(rift, 1).cap) == int(place.carat_per_warden), "its band climbs %s carats a Warden" % str(place.carat_per_warden))
	check(int(DeepForge.carat_band(rift, 1000).cap) == DeepStone.carat_max(), "up to the most a stone can weigh")

func _test_gem_pool() -> void:
	var all: Array = DeepContent.section("skills").keys().filter(func(k: Variant) -> bool: return not DeepContent.is_transcendent(str(k)))
	var owners: Dictionary = DeepForge.batch_owners()
	var unbatched: Array = all.filter(func(k: Variant) -> bool: return str(owners.get(str(k), "")).is_empty())
	var run: Dictionary = DeepDescent.new_run(config(500))
	var pool: Array = DeepDescent.mine_of(run).skills
	check(batch_of("QUARRY").all(func(k: Variant) -> bool: return pool.has(str(k))) and unbatched.all(func(k: Variant) -> bool: return pool.has(str(k))), "the Quarry's pool: its batch and every unbatched gem")
	var middle: Array = DeepDescent.middle_mines()
	check(middle.all(func(m: Variant) -> bool: return batch_of(str(m)).all(func(k: Variant) -> bool: return not pool.has(str(k)))), "and no middle mine's batch before the party goes in")
	check(batch_of(DeepDescent.endless_mine()).is_empty(), "no gem is the Rift's alone")
	var into: String = str(DeepDescent.fork_offers(run)[1])
	push_into(run, into)
	pool = DeepDescent.mine_of(run).skills
	check(batch_of(into).all(func(k: Variant) -> bool: return pool.has(str(k))) and batch_of("QUARRY").all(func(k: Variant) -> bool: return pool.has(str(k))), "entering %s adds its batch to the Quarry's" % into)
	var second: String = str(DeepDescent.fork_offers(run)[0])
	push_into(run, second)
	pool = DeepDescent.mine_of(run).skills
	check(batch_of(into).all(func(k: Variant) -> bool: return pool.has(str(k))) and batch_of(second).all(func(k: Variant) -> bool: return pool.has(str(k))), "the gems of every mine entered stay in the pool")
	var passed: Array = DeepDescent.passed_by(run)
	check(passed.size() == 3 and passed.all(func(m: Variant) -> bool: return batch_of(str(m)).all(func(k: Variant) -> bool: return not pool.has(str(k)))), "a passed-by mine's batch gems are never found: %s" % str(passed))
	check(DeepForge.skill_pool(DeepDescent.mine_of(run)).all(func(k: Variant) -> bool: return pool.has(str(k))), "the rock draws only from the run's pool")
	push_into(run, DeepDescent.endless_mine())
	var rift_pool: Array = DeepDescent.mine_of(run).skills.duplicate()
	var expected: Array = all.map(func(k: Variant) -> String: return str(k))
	expected.sort()
	check(rift_pool == expected, "in the Rift every gem but the Transcendents can be found (%d of %d)" % [rift_pool.size(), expected.size()])

func _test_rift_wardens() -> void:
	var run: Dictionary = DeepDescent.new_run(config(600))
	push_into(run, str(DeepDescent.fork_offers(run)[0]))
	push_into(run, str(DeepDescent.fork_offers(run)[1]))
	push_into(run, DeepDescent.endless_mine())
	var passed: Array = DeepDescent.passed_by(run)
	var bosses: Array = passed.map(func(m: Variant) -> String: return str(DeepContent.mine(str(m)).boss))
	var wardens: Array = DeepDescent.mine_of(run).wardens
	check(wardens.slice(0, bosses.size()) == bosses, "the Rift's first Wardens are the bosses of the mines passed by, in order: %s" % str(wardens))
	var listed: Array = DeepContent.mine(DeepDescent.endless_mine()).wardens
	check(wardens.size() == listed.size() and listed.all(func(k: Variant) -> bool: return wardens.count(k) == 1), "then the rest of the bosses, each once")
	var rest: Array = listed.filter(func(k: Variant) -> bool: return not bosses.has(str(k)))
	check(wardens.slice(bosses.size()) == rest, "the rest in the content's order: %s" % str(rest))
	check(DeepDescent.warden_key(run, 8) == bosses[0] and DeepDescent.warden_key(run, 16) == bosses[1], "the first boss met in the Rift is the first passed by: %s" % DeepDescent.warden_key(run, 8))

func _test_run_won() -> void:
	var run: Dictionary = DeepDescent.new_run(config(700))
	check(not DeepDescent.run_won(run), "a run is not won at the start")
	to_hall(run)
	check(not DeepDescent.run_won(run) and DeepDescent.lift_cost(run) > 0, "nor at the first boss's hall, whose cage still costs")
	push_into(run, str(DeepDescent.fork_offers(run)[0]))
	push_into(run, str(DeepDescent.fork_offers(run)[0]))
	check(DeepDescent.run_slot(run) == DeepDescent.run_mines() and not DeepDescent.run_won(run), "the third mine begun, not won yet")
	to_hall(run)
	check(DeepDescent.run_won(run), "its boss dead, the run is won")
	check(DeepDescent.lift_cost(run) == 0, "and the cage up from its hall is free")
	run.depth = int(run.depth) - 1
	check(DeepDescent.lift_cost(run) > 0, "only from the hall itself")
	run.depth = int(run.depth) + 1
	var ride: Dictionary = run.duplicate(true)
	for unit in ride.players:
		unit.ore = 0
	check(cmd(ride, "a", "choose", {"choice": "lift"}).ok and cmd(ride, "b", "choose", {"choice": "lift"}).ok and str(ride.phase) == "over" and str(ride.outcome) == "conquered", "a party with no pyrite rides up from the last hall")
	push_into(run, DeepDescent.endless_mine())
	check(DeepDescent.run_won(run), "and down in the Rift the run stays won")

func _test_packs_and_brutes() -> void:
	var most: int = int(DeepContent.constant("pack_most", 3))
	var kinds_most: int = int(DeepContent.constant("fight_kinds", 2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var too_many: Array = []
	var rolled: int = 0
	for mine in DeepContent.mines_in_order():
		var def: Dictionary = DeepContent.mine(str(mine))
		for depth in [1, 4, 8, 12, 16, 20]:
			for elite in [false, true]:
				for _i in range(40):
					var keys: Array = DeepForge.encounter(rng, def, depth, elite)
					var kinds: Dictionary = {}
					for key in keys:
						kinds[key] = true
					rolled += 1
					if keys.is_empty() or keys.size() > most or kinds.size() > kinds_most:
						too_many.append(keys)
	check(too_many.is_empty(), "%d packs, none empty, none over %d creatures or %d kinds: %s" % [rolled, most, kinds_most, str(too_many.slice(0, 3))])
	var odd_brutes: Array = []
	var pairs: int = 0
	for depth in [1, 8, 20]:
		for _i in range(60):
			var keys: Array = DeepForge.encounter(rng, DeepContent.mine("WARRENS"), depth, false, true)
			if keys.is_empty() or keys.size() > 2 or (keys.size() == 2 and keys[0] != keys[1]):
				odd_brutes.append(keys)
			if keys.size() == 2:
				pairs += 1
	check(odd_brutes.is_empty() and pairs > 0, "a brute fight is one creature or two of a kind (%d pairs): %s" % [pairs, str(odd_brutes.slice(0, 3))])
	## About brute_pct of ordinary fights in a run that branches are brutes; no elite is; a run
	## saved before forks has none.
	var run: Dictionary = DeepDescent.new_run(config(800))
	var streams: Dictionary = DeepDescent.streams_of(run)
	var brutes: int = 0
	var events: int = 0
	var fights: int = 600
	for _i in range(fights):
		run.phase = "chamber"
		run.depth = 5
		run.chamber = {"kind": "fight", "depth": 5, "settled": false}
		var begun: Dictionary = DeepDescent._start_fight(run, streams, false, "")
		if bool(run.chamber.get("brute", false)):
			brutes += 1
		if bool(begun.get("brute", false)):
			events += 1
	var share: float = 100.0 * float(brutes) / float(fights)
	var pct: float = float(DeepContent.constant("brute_pct", 33))
	check(absf(share - pct) <= 6.0 and events == brutes, "brute fights come about %d%% of the time: %.1f%% of %d" % [int(pct), share, fights])
	var elite_brutes: int = 0
	for _i in range(100):
		run.chamber = {"kind": "elite", "depth": 5, "settled": false}
		DeepDescent._start_fight(run, streams, true, "")
		if bool(run.chamber.get("brute", false)):
			elite_brutes += 1
	check(elite_brutes == 0, "an elite fight is never a brute one")
	var old: Dictionary = DeepDescent.new_run(config(801))
	old.erase("shape")
	var old_streams: Dictionary = DeepDescent.streams_of(old)
	var old_brutes: int = 0
	for _i in range(100):
		old.phase = "chamber"
		old.depth = 5
		old.chamber = {"kind": "fight", "depth": 5, "settled": false}
		DeepDescent._start_fight(old, old_streams, false, "")
		if bool(old.chamber.get("brute", false)):
			old_brutes += 1
	check(old_brutes == 0, "a run saved before forks has no brute fights")

func _test_conquest_by_slot() -> void:
	var rift: String = DeepDescent.endless_mine()
	var profile: Dictionary = DeepProfile.new_profile("Shape")
	var first: Array = DeepProfile.grant_conquest(profile, "QUARRY", 0, 1)
	check(not first.any(func(u: Dictionary) -> bool: return u.has("mine")) and not bool(profile.mines.SEEPS.unlocked) and not bool(profile.mines[rift].unlocked),
		"the Quarry's boss in a branching run opens no mine below: %s" % str(first))
	var second: Array = DeepProfile.grant_conquest(profile, "FURNACE", 0, 2)
	check(not second.any(func(u: Dictionary) -> bool: return u.has("mine")) and not bool(profile.mines[rift].unlocked), "nor the second mine's: %s" % str(second))
	var third: Array = DeepProfile.grant_conquest(profile, "GLASS_VEINS", 0, DeepDescent.run_mines())
	check(third.any(func(u: Dictionary) -> bool: return str(u.get("mine", "")) == rift) and bool(profile.mines[rift].unlocked) and bool(profile.mines.GLASS_VEINS.boss), "the last mine's boss opens the Rift: %s" % str(third))
	check(not bool(profile.mines.WARRENS.unlocked), "and the mine below it in the old chain stays as it was")
	## The run coming home grants it from the record's slot.
	var home: Dictionary = DeepProfile.new_profile("Home")
	var result: Dictionary = {"run_id": "r1", "mine": "SEEPS", "from_mine": "QUARRY", "outcome": "conquered", "depth": 22, "deepest": 22, "wardens": [8, 16],
		"mines": [{"mine": "QUARRY", "deepest": 16, "wardens": [8, 12, 16], "boss": true, "slot": 1}, {"mine": "WARRENS", "deepest": 22, "wardens": [8, 16, 22], "boss": true, "slot": 2},
			{"mine": "SEEPS", "deepest": 22, "wardens": [8, 16, 22], "boss": true, "slot": 3}],
		"players": {"a": {"haul": [], "dice": [], "stats": {}, "rail": []}}}
	var applied: Dictionary = DeepProfile.apply_result(home, result, "a")
	var opened: Array = applied.unlocked.filter(func(u: Dictionary) -> bool: return u.has("mine")).map(func(u: Dictionary) -> String: return str(u.mine))
	check(opened == [rift], "a run home from its third mine opens the Rift and nothing else: %s" % str(applied.unlocked))
	## A record from before forks (no slot) still opens the mine below.
	var chain: Dictionary = DeepProfile.new_profile("Chain")
	var legacy: Array = DeepProfile.grant_conquest(chain, "QUARRY", 0)
	check(legacy.any(func(u: Dictionary) -> bool: return str(u.get("mine", "")) == "SEEPS"), "a conquest with no place in a run opens the mine below, as before")

func _test_delvers_by_count() -> void:
	var order: Array = DeepContent.characters_in_unlock_order()
	check(order.size() >= 4 and DeepProfile.bosses_to_meet(str(order[0])) == 0, "the starter waits for no boss")
	for at in range(1, order.size()):
		check(DeepProfile.bosses_to_meet(str(order[at])) == at, "%s joins after %d different bosses" % [str(order[at]), at])
	var profile: Dictionary = DeepProfile.new_profile("Count")
	var joined_by: Callable = func(granted: Array) -> Array:
		return granted.filter(func(u: Dictionary) -> bool: return u.has("character")).map(func(u: Dictionary) -> String: return str(u.character))
	check(DeepProfile.bosses_beaten(profile).is_empty() and not bool(profile.characters[str(order[1])].unlocked), "nobody joins before a boss falls")
	check(joined_by.call(DeepProfile.grant_conquest(profile, "QUARRY", 0, 1)) == [str(order[1])], "the first boss brings the second delver")
	check(joined_by.call(DeepProfile.grant_conquest(profile, "QUARRY", 1, 1)).is_empty() and DeepProfile.bosses_beaten(profile) == ["QUARRY"], "the same boss on another tier brings nobody")
	check(joined_by.call(DeepProfile.grant_conquest(profile, "GEODE", 0, 2)) == [str(order[2])] and not bool(profile.characters[str(order[3])].unlocked), "a second different boss, whichever mine, brings the third")
	check(joined_by.call(DeepProfile.grant_conquest(profile, "SEEPS", 2, 3)) == [str(order[3])], "a third, on any tier, the fourth")
	check(DeepProfile.bosses_beaten(profile).size() == 3, "three different bosses beaten: %s" % str(DeepProfile.bosses_beaten(profile)))
	## An old profile whose bosses fell under an earlier rule is brought up to date.
	var old: Dictionary = DeepProfile.new_profile("Old")
	for key in ["QUARRY", "SEEPS"]:
		old.mines[key].boss = true
		old.mines[key].unlocked = true
	DeepProfile.upgrade(old)
	check(bool(old.characters[str(order[1])].unlocked) and bool(old.characters[str(order[2])].unlocked) and (order.size() < 4 or not bool(old.characters[str(order[3])].unlocked)),
		"an old profile with two bosses beaten has the two delvers they bring, and no more")

func _test_old_saves() -> void:
	## A run saved before forks has no `shape`: it goes down its mine's `next`, every mine as
	## written, and nothing is asked at the boss's hall.
	var run: Dictionary = DeepDescent.new_run(config(900))
	run.erase("shape")
	run.erase("slot_from")
	check(not DeepDescent.branching(run) and not DeepDescent.run_won(run), "a run without a shape does not branch")
	var written: Dictionary = DeepContent.mine("QUARRY")
	check(int(DeepDescent.mine_of(run).depth) == int(written.depth) and float(DeepDescent.mine_of(run).get("hp_mult", 1.0)) == float(written.get("hp_mult", 1.0)), "its mine is as written")
	to_hall(run)
	var next: String = str(written.next)
	check(DeepDescent.fork_offers(run) == [next], "its one way on is the mine's next: %s" % str(DeepDescent.fork_offers(run)))
	check(cmd(run, "a", "choose", {"choice": "descend"}).ok and cmd(run, "b", "choose", {"choice": "descend"}).ok and str(run.mine) == next, "and both going down takes it there")
	var below: Dictionary = DeepDescent.mine_of(run)
	check(float(below.get("hp_mult", 1.0)) == float(DeepContent.mine(next).get("hp_mult", 1.0)) and int(below.depth) == int(DeepContent.mine(next).depth), "the mine below is as written, not tuned by place")
	check(not run.mines_done[0].has("slot"), "and its record carries no place")
	to_hall(run)
	check(DeepDescent.fork_offers(run) == [str(DeepContent.mine(next).next)] and not DeepDescent.run_won(run) and DeepDescent.lift_cost(run) > 0, "the chain goes on down past the second mine, and nothing is won")

func _test_chart_route() -> void:
	## The chart zoomed out (view/run/shaft_map.gd `_route_plan`, December 9, 2026): a run's planned
	## route, a row a place, and what each mine is to the run as it goes down it.
	var chart: Control = load("res://view/run/shaft_map.gd").new()
	root.add_child(chart)
	chart.size = Vector2(382, 560)
	var run: Dictionary = DeepDescent.new_run(config(870))
	var map: Dictionary = DeepDescent.route_map(run)
	## The run as the screen hands it over, without its lamp and keys (not built in a test's _init).
	chart.run = run
	chart.zoomed = true
	var plan: Dictionary = chart._route_plan()
	var rift: String = DeepDescent.endless_mine()
	check(plan.rows.size() == 4 and plan.rows[0] == ["QUARRY"] and plan.rows[1] == map.tiers[1] and plan.rows[2] == map.tiers[2] and plan.rows[3] == [rift], "the chart's route is the Quarry, two mine II, three mine III, and the Rift: %s" % str(plan.rows))
	check(str(plan.states.QUARRY) == "here" and map.tiers[1].all(func(k: Variant) -> bool: return str(plan.states[str(k)]) == "next")
		and map.tiers[2].all(func(k: Variant) -> bool: return str(plan.states[str(k)]) == "later") and str(plan.states[rift]) == "rift", "in the Quarry: both mine II are the next fork, every mine III lies further on: %s" % str(plan.states))
	check(plan.reach.QUARRY == map.tiers[1], "the Quarry leads to both mine II")
	var rects: Array = plan.rects.values()
	var apart: bool = true
	for i in range(rects.size()):
		for j in range(i + 1, rects.size()):
			if (rects[i] as Rect2).intersects(rects[j] as Rect2):
				apart = false
		if not Rect2(Vector2.ZERO, chart.size).encloses(rects[i]):
			apart = false
	check(apart, "no two plates overlap and every plate is inside the panel")
	var into: String = str(map.tiers[1][1])
	push_into(run, into)
	chart.run = run
	plan = chart._route_plan()
	var shut: String = str(map.tiers[2][0])
	check(str(plan.states.QUARRY) == "done" and str(plan.states[into]) == "here" and str(plan.states[str(map.tiers[1][0])]) == "passed"
		and map.reach[into].all(func(k: Variant) -> bool: return str(plan.states[str(k)]) == "next") and str(plan.states[shut]) == "shut", "down in %s: the Quarry beaten, the other mine II passed by, the two it reaches next, %s out of reach: %s" % [into, shut, str(plan.states)])
	check(chart._route_look(plan, "QUARRY", into) == "walked" and chart._route_look(plan, "QUARRY", str(map.tiers[1][0])) == "faint" and chart._route_look(plan, into, str(map.reach[into][0])) == "open", "the way walked is a track, the way not taken faint, the ways on open")
	chart.queue_free()
