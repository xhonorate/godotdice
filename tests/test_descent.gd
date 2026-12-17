extends SceneTree
## The run: tunnels, chambers, landings, wardens, salvage, and what comes home.

var checks: int = 0
var failures: Array = []

func _init() -> void:
	_test_open_and_tunnels()
	_test_unique_ids()
	_test_lantern_map()
	_test_abandon()
	_test_landing_commands()
	_test_motherlode()
	_test_merchant()
	_test_stall_stock()
	_test_dice_rooms()
	_test_oddity_reveal()
	_test_bot_runs()
	_test_hoard_opal()
	_test_hoard_geode()
	_test_no_carried_finds()
	_test_sparkle()
	_test_salvage()
	_test_grubstake()
	_test_profile()
	_test_mines()
	_test_absent()
	_test_saves()
	_test_coming_home()
	_test_twins()
	_test_loadout_luck()
	_test_deep_start()
	_test_deep_start_round5()
	_test_quarry_deep_cards()
	_test_lift_short()
	_test_json_round_trip()
	_test_refusal_changes_nothing()
	_test_hazard_ladder()
	_test_hazard_runs()
	_test_hazard_progress()
	_test_bestiary()
	_test_gamblers_pots()
	_test_tally()
	_test_spoils_and_chart()
	_test_rooms_nov13()
	_test_gemcutter_and_health()
	_test_unready()
	_test_keystones()
	print("Descent/profile: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func stone(skill: String, carat: int = 1, cut: int = 4, clarity: int = 3, id: String = "") -> Dictionary:
	var s: Dictionary = DeepStone.make(skill, carat, cut, clarity, [], {}, id if not id.is_empty() else skill.to_lower())
	s.appraised = true
	return s

func dice(character: String, prefix: String) -> Array:
	var out: Array = []
	var keys: Array = DeepContent.character(character).dice
	for index in range(keys.size()):
		out.append(DeepForge.die_from(keys[index], "%s%d" % [prefix, index]))
	return out

func _test_sparkle() -> void:
	for stacks in [0, 1, 4, 5, 37, 100, 150]:
		var state: Dictionary = DeepDescent.new_run(config(123, false))
		state.depth = 5
		var unit: Dictionary = state.players[0]
		unit.sparkle = stacks
		state.players[1].sparkle = 23
		var streams: Dictionary = DeepDescent.streams_of(state)
		var expected_rng: RandomNumberGenerator = DeepRng.restore(state.rng).stones
		var before: Dictionary = state.duplicate(true)
		var found: Dictionary = DeepDescent._find_stone(state, unit, streams, 3, "vein")
		var expected: Dictionary = DeepForge.roll_stone(expected_rng, DeepDescent.mine_of(state), 5, 3.0 + float(mini(stacks, 100)) * DeepRules.SPARKLE_LUCK, found.provenance, str(found.id))
		check(JSON.stringify(found) == JSON.stringify(expected), "%d stored Sparkle grants SPARKLE_LUCK a luck point each, capped, on the next find" % stacks)
		check(int(unit.sparkle) == 0 and int(state.players[1].sparkle) == 23, "a stone consumes every stack for its finder only, even below five")
		check(JSON.stringify(DeepPatch.apply(before, DeepPatch.diff(before, state))) == JSON.stringify(state), "Sparkle consumption and its stone patch identically for guests")
		var next: Dictionary = DeepDescent._find_stone(state, unit, streams, 3, "vein")
		expected = DeepForge.roll_stone(expected_rng, DeepDescent.mine_of(state), 5, 3, next.provenance, str(next.id))
		check(JSON.stringify(next) == JSON.stringify(expected), "the following stone receives no spent Sparkle bonus")
	var state: Dictionary = DeepDescent.new_run(config(456, false))
	state.depth = 1
	state.phase = "chamber"
	var streams: Dictionary = DeepDescent.streams_of(state)
	DeepDescent._start_fight(state, streams, false, "")
	state.rng = DeepRng.save(streams)
	for fighter in state.chamber.battle.players:
		fighter.quality_bonus = -1000 # Force no random drop in this scenario.
	state.chamber.battle.players[0].sparkle = 37
	DeepDescent._settle_fight(state, "victory")
	check(int(state.players[0].sparkle) == 37 and state.players[0].haul.is_empty(), "a victory with no stone preserves all earned Sparkle")
	state.phase = "chamber"
	DeepDescent._start_fight(state, DeepDescent.streams_of(state), true, "")
	check(int(state.chamber.battle.players[0].sparkle) == 37, "the next fight inherits stored Sparkle")
	DeepDescent._settle_fight(state, "victory")
	## An elite's stone is a card of its spoils, rolled with the Sparkle behind it; taking it spends it.
	var cards: Array = DeepDescent.spoils_of(state, "a").get("cards", [])
	check(not cards.is_empty() and str(cards[0].kind) == "stone" and int(state.players[0].sparkle) == 37, "the elite's spoils hold a stone, and the Sparkle waits on it being taken")
	check(cmd(state, "a", "spoils", {"pick": 0}).ok and int(state.players[0].sparkle) == 0 and state.players[0].haul.size() == 1, "the guaranteed elite stone, taken, spends all carried Sparkle")

func _test_unique_ids() -> void:
	## Vault stones keep the ids they were found with, and older runs handed the same few out
	## again. Two set stones that arrive sharing an id are told apart, and nothing found this
	## run can take an id a vault stone came down with.
	var setup: Dictionary = config(515, true)
	setup.players[0].rail[1].id = "st24"
	setup.players[0].rail[2].id = "st24"
	setup.players[1].rail[0].id = "st3"
	var state: Dictionary = DeepDescent.new_run(setup)
	var ids: Dictionary = {}
	for unit in state.players:
		for stone in DeepStone.rail_stones(unit):
			ids[str(stone.id)] = true
	check(ids.size() == 6, "every set stone has an id of its own: %s" % str(ids.keys()))
	for _i in range(40):
		var fresh: String = DeepDescent._id(state, "st")
		check(not ids.has(fresh), "a stone found down here never takes a set stone's id: %s" % fresh)
	## An old save's dice, written down by stock key and without their patterns, come back as
	## the dice their character brings now, and a doubled id is split.
	var profile: Dictionary = DeepProfile.new_profile()
	DeepProfile.unlock_character(profile, "FLORIN")
	var florin: Array = profile.characters.FLORIN.dice
	for index in range(profile.bowl.size()):
		if str(profile.bowl[index].id) == str(florin[0]):
			profile.bowl[index] = {"id": str(florin[0]), "key": "GAMBLERS_D6", "name": "Gambler's Die", "shape": "D6", "engraving": "",
				"faces": [1, 2, 3, 4, 5, 7].map(func(v: int) -> Dictionary: return {"value": v, "kind": "plain"})}
	profile.bowl.append(profile.bowl[0].duplicate(true))
	DeepProfile.migrate(profile)
	var mended: Dictionary = DeepProfile.bowl_die(profile, str(florin[0]))
	check(str(mended.get("pattern", "")) == "gamblers" and not mended.has("key") and DeepDice.describe(mended) != "Gambler's Die",
		"an old Gambler's Die comes back cut to its pattern: %s" % str(mended))
	var bowl_ids: Dictionary = {}
	for die in profile.bowl:
		bowl_ids[str(die.id)] = true
	check(bowl_ids.size() == profile.bowl.size(), "and no two dice in the bowl share an id")

func config(seed_value: int, strong: bool) -> Dictionary:
	var carat: int = 20 if strong else 3
	return {"seed": seed_value, "mine": "QUARRY", "boons": false, "players": [
		{"id": "a", "name": "Ada", "character": "ARDOR", "rail": [stone("STRIKE", carat, 4, 3, "a_strike"), stone("GUARD", carat, 4, 3, "a_guard"), stone("MEND", carat, 4, 3, "a_mend")], "dice": dice("ARDOR", "a")},
		{"id": "b", "name": "Bo", "character": "VESPER", "rail": [stone("CLEAVE", carat, 4, 3, "b_cleave"), stone("CRUSH", carat, 4, 3, "b_crush"), stone("BARRAGE", carat, 4, 3, "b_barrage")], "dice": dice("VESPER", "b")}]}

func cmd(state: Dictionary, who: String, kind: String, fields: Dictionary = {}) -> Dictionary:
	var c: Dictionary = {"kind": kind}
	c.merge(fields)
	return DeepDescent.command(state, who, c)

func resolve_fight(state: Dictionary) -> Array:
	var events: Array = []
	var guard: int = 0
	while DeepDescent.in_battle(state) and guard < 400:
		guard += 1
		var b: Dictionary = DeepDescent.battle(state)
		if str(b.phase) == "planning":
			for unit in b.players:
				if not bool(unit.locked):
					var r: Dictionary = cmd(state, str(unit.id), "lock")
					check(r.ok, "lock accepted: " + str(r.get("error", "")))
			continue
		var event: Dictionary = DeepDescent.step(state)
		if not event.is_empty():
			events.append(event)
		elif not DeepBattle.has_steps(b):
			break
	return events

func _test_open_and_tunnels() -> void:
	var state: Dictionary = DeepDescent.new_run(config(7, false))
	check(state.phase == "tunnels" and state.depth == 0, "a run opens at the top of the shaft with tunnels")
	check(DeepDescent.player(state, "a").name == "Ada" and DeepDescent.player(state, "b").name == "Bo", "players go down under their own names")
	var namesakes: Dictionary = config(7, false)
	for entry in namesakes.players:
		entry.name = "Player"
	var twins: Dictionary = DeepDescent.new_run(namesakes)
	check(DeepDescent.player(twins, "a").name == "Player 1" and DeepDescent.player(twins, "b").name == "Player 2", "two players by one name go down by their seat numbers")
	check(state.offers.size() in [2, 3], "two or three tunnel mouths: %d" % state.offers.size())
	for offer in state.offers:
		check(str(offer.kind) != "elite" and str(offer.kind) != "landing", "no elite or landing on the first step")
	check(not DeepDescent.player(state, "a").has("loupes") and DeepDescent.player(state, "a").ore == 0, "no loupes, no pyrite")
	check(not cmd(state, "a", "vote_tunnel", {"offer": "nope"}).ok, "an unknown tunnel is refused")
	var first: Dictionary = cmd(state, "a", "vote_tunnel", {"offer": state.offers[0].id})
	check(first.ok and not first.event.has("entered") and state.depth == 0, "one vote waits for the other")
	var second: Dictionary = cmd(state, "b", "vote_tunnel", {"offer": state.offers[0].id})
	check(second.ok and second.event.has("entered") and state.depth == 1, "the second vote enters the chamber")
	check(state.phase == "chamber", "now in a chamber of kind " + str(state.chamber.kind))
	check(not cmd(state, "a", "vote_tunnel", {"offer": "t0"}).ok, "no voting inside a chamber")
	## A split vote is drawn from the hat, not handed to the host: over a handful of runs
	## both ways get taken.
	var took: Dictionary = {}
	var said: bool = true
	for trial in range(24):
		var split: Dictionary = DeepDescent.new_run(config(300 + trial, false))
		var ways: Array = split.offers.map(func(o: Dictionary) -> String: return str(o.id))
		cmd(split, "a", "vote_tunnel", {"offer": ways[0]})
		var drawn: Dictionary = cmd(split, "b", "vote_tunnel", {"offer": ways[1]})
		took[str(split.path[0].id) == ways[0]] = true
		## And it is said: who wanted which way, which won, and that it was an even toss.
		var toss: Dictionary = drawn.get("event", {}).get("toss", {})
		said = said and str(toss.get("won", "")) == str(split.path[0].id) and str(toss.get("how", "")) == "toss" \
			and str(toss.get("votes", {}).get("a", "")) == ways[0] and str(toss.get("kinds", {}).get(str(split.path[0].id), "hidden")) != "hidden"
	check(took.has(true) and took.has(false), "a split vote goes either way, not always the host's")
	check(said, "every split vote says who wanted which way and which won")
	check(DeepDescent.is_landing(4) and DeepDescent.is_landing(8) and not DeepDescent.is_landing(5), "landings are counted on a beat of four depths")
	check(DeepDescent.is_warden_depth(8) and DeepDescent.is_warden_depth(12) and DeepDescent.is_warden_depth(16) and not DeepDescent.is_warden_depth(4) and not DeepDescent.is_warden_depth(24),
		"the Quarry's Wardens at 8 and 12 and its boss on the bottom floor, 16")
	check(DeepDescent.is_warden_depth(8, "RIFT") and DeepDescent.is_warden_depth(40, "RIFT") and DeepDescent.is_warden_depth(12, "RIFT") and not DeepDescent.is_warden_depth(10, "RIFT"),
		"the Rift has a boss every eighth floor and a smaller Warden halfway between (tests/test_phases.gd)")
	## The written depths are only roughly where the Wardens stand: this run's own schedule
	## says which landing each of them guards.
	var guards: Array = state.schedule.wardens
	var bottom: int = DeepContent.mine_bottom("QUARRY")
	check(guards.size() == 3 and int(guards[2]) == bottom and int(state.schedule.boss) == bottom, "two Wardens and the boss on the bottom floor: %s" % str(guards))
	check(guards.all(func(d: int) -> bool: return state.schedule.landings.has(d)), "and every one of them guards a landing")
	## And there is no other landing (playtest, December 9, 2026: "the only ones should be the
	## guaranteed landings before wardens/bosses"), in any mine, over many runs.
	var only_guarded: bool = true
	var listed: Array = []
	for seed_value in range(60):
		for mine_key in ["QUARRY", "SEEPS", "GEODE"]:
			var planned: Dictionary = DeepDescent.plan_shaft(DeepRng.streams(900 + seed_value).tunnels, DeepContent.mine(mine_key))
			only_guarded = only_guarded and planned.landings == planned.wardens and planned.landings.size() == DeepContent.mine(mine_key).get("warden_depths", []).size() + 1
			if seed_value == 0:
				listed.append("%s %s" % [mine_key, str(planned.landings)])
	check(only_guarded, "every landing has a Warden or the boss past it, and there are no others: %s" % ", ".join(listed))
	var rift_run: Dictionary = DeepDescent.new_run(config(31, true))
	rift_run.mine = "RIFT"
	rift_run.schedule = DeepDescent.plan_shaft(DeepRng.streams(31).tunnels, DeepContent.mine("RIFT"))
	var rift_landings: Array = range(1, 41).filter(func(d: int) -> bool: return DeepDescent.run_is_landing(rift_run, d))
	check(rift_landings == [4, 8, 12, 16, 20, 24, 28, 32, 36, 40] and rift_landings.all(func(d: int) -> bool: return DeepDescent.run_is_warden(rift_run, d)), "the Rift keeps a landing every fourth floor, each with a Warden: %s" % str(rift_landings))
	check(DeepDescent.warden_key(state, int(guards[0])) == "THE_FOREMAN" and DeepDescent.warden_key(state, int(guards[1])) == "THE_REGENT" and DeepDescent.warden_key(state, bottom) == "THE_DRILL",
		"warden keys by which landing they guard, and the boss at the bottom")
	check(DeepDescent.run_is_boss(state, bottom) and not DeepDescent.run_is_boss(state, int(guards[0])), "only the bottom floor is the boss's")

func _test_lantern_map() -> void:
	for seed_value in [3, 7, 19, 44, 90]:
		var state: Dictionary = DeepDescent.new_run(config(seed_value, true))
		var map: Dictionary = state.map
		## The first lift is the first Warden's, not always eight down: it wanders a floor either way.
		var lift_at: int = int(state.schedule.landings[0])
		check(int(map.from) == 0 and int(map.to) == lift_at and map.rows.size() == lift_at - 1 and lift_at >= 7 and lift_at <= 9 and DeepDescent.run_is_warden(state, lift_at),
			"the first stretch is charted from the top down to the first landing, the first Warden's (at %d)" % lift_at)
		for r in range(map.rows.size()):
			check(map.rows[r].size() == mini(2 + r, DeepDescent.MAP_WIDEST), "row %d is %d mouths wide" % [r, map.rows[r].size()])
		var offered: Array = state.offers.map(func(o: Dictionary) -> String: return str(o.id))
		check(offered == map.rows[0], "the first tunnels are the top row")
		## Every chamber is reachable, every chamber leads on, and no two ways cross.
		var reached: Dictionary = {}
		for r in range(map.rows.size()):
			var row: Array = map.rows[r]
			for i in range(row.size()):
				var node: Dictionary = map.nodes[str(row[i])]
				check(node.next.size() >= 1, "%s leads on" % node.id)
				## The shaft forks in two while it is still widening. Once it has reached its
				## widest the rows are the same size, and the way nearest the wall runs on
				## alone rather than crossing its neighbour.
				if r < map.rows.size() - 1 and map.rows[r + 1].size() > row.size():
					check(node.next.size() == 2, "%s forks two ways (%d)" % [node.id, node.next.size()])
				for child in node.next:
					reached[str(child)] = true
				if i > 0:
					var left: Dictionary = map.nodes[str(row[i - 1])]
					check(float(left.x) <= float(node.x), "lanes stay in order across a row")
					if r < map.rows.size() - 1:
						var right_most: int = map.rows[r + 1].find(left.next[left.next.size() - 1])
						var left_most: int = map.rows[r + 1].find(node.next[0])
						check(left_most >= right_most, "neighbouring ways never cross")
				if int(node.depth) <= 2:
					check(str(node.kind) != "elite", "no elite in the first two depths")
				if int(node.depth) <= 1:
					check(str(node.kind) != "merchant", "no merchant on the first step down")
			check(row.filter(func(id: Variant) -> bool: return bool(map.nodes[str(id)].hidden)).size() <= 1, "at most one dark mouth a depth")
			for kind in DeepDescent.DICE_ROOMS:
				check(row.filter(func(id: Variant) -> bool: return str(map.nodes[str(id)].kind) == kind).size() <= 1, "at most one %s a depth" % kind)
		for r in range(1, map.rows.size()):
			for id in map.rows[r]:
				check(reached.has(str(id)), "%s can be reached" % id)
		check(reached.has("landing"), "the last row opens onto the landing")
		var stalls: Array = map.nodes.values().filter(func(n: Dictionary) -> bool: return str(n.kind) == "merchant")
		check(stalls.size() >= 1, "every stretch has a merchant in it (seed %d)" % seed_value)
		var benches: Array = map.nodes.values().filter(func(n: Dictionary) -> bool: return str(n.kind) in DeepDescent.DICE_ROOMS)
		check(benches.size() >= 1, "every stretch has a smithy or a carver in it (seed %d)" % seed_value)
		## The lantern shows two depths ahead (the mouths already say what the first holds, so
		## the chart's worth is the floor past them); past that only glints.
		var deep: Dictionary = map.nodes[str(map.rows[1][0])]
		check(DeepDescent.revealed(state, deep) != bool(deep.hidden), "depth 2 is within the lantern from the top, unless it is a dark mouth")
		if map.rows.size() > 2:
			var past: Dictionary = map.nodes[str(map.rows[2][0])]
			check(not DeepDescent.revealed(state, past), "depth 3 is beyond the lantern from the top")
			check(DeepDescent.glint(past) in ["hostile", "glittering", "strange", "dark"], "but it glints")
		var shallow: Dictionary = map.nodes[str(map.rows[0][0])]
		check(DeepDescent.revealed(state, shallow) != bool(shallow.hidden), "depth 1 is lit unless it is a dark mouth")
		## Walk the first way offered: the offers after it are exactly where it leads.
		var first: String = str(state.offers[0].id)
		for unit in state.players:
			cmd(state, str(unit.id), "vote_tunnel", {"offer": first})
		check(str(state.map.at) == first and int(state.depth) == 1, "the party stands in the chamber it chose")
		var walked: int = 0
		while str(state.phase) != "tunnels" and str(state.phase) != "over" and walked < 60:
			walked += 1
			_advance_once(state)
		if str(state.phase) == "tunnels" and int(state.depth) == 1:
			var ways: Array = state.offers.map(func(o: Dictionary) -> String: return str(o.id))
			check(ways == map.nodes[first].next, "the tunnels on are the ways the chamber leads (%s)" % str(ways))
			if map.rows.size() > 2:
				var past: Dictionary = map.nodes[str(map.rows[2][0])]
				check(DeepDescent.revealed(state, past) != bool(past.hidden), "one depth down, the lantern reaches depth 3")
	## Lighting the way costs ore; it reveals the next floor's dark mouths only.
	var clear_floor: Dictionary = DeepDescent.new_run(config(10, true))
	DeepDescent.player(clear_floor, "a").ore = 25
	check(not DeepDescent.needs_light(clear_floor) and not cmd(clear_floor, "a", "light").ok,
		"the lantern cannot charge pyrite when the next floor has no dark mouths")
	var lit: Dictionary = DeepDescent.new_run(config(11, true))
	var a: Dictionary = DeepDescent.player(lit, "a")
	for id in lit.map.rows[0]:
		lit.map.nodes[str(id)].hidden = true
	var next_floor: Dictionary = lit.map.nodes[str(lit.map.rows[0][0])]
	var later_floor: Dictionary = lit.map.nodes[str(lit.map.rows[1][0])]
	a.ore = 3
	check(not cmd(lit, "a", "light").ok, "three pyrite is not enough to light the way")
	a.ore = 25
	check(cmd(lit, "a", "light").ok and int(a.ore) == 25 - DeepDescent.lantern_cost() and int(lit.map.lit_to) == 1,
		"lighting the way is paid in pyrite and reaches only the next floor")
	check(DeepDescent.revealed(lit, next_floor) and not DeepDescent.revealed(lit, later_floor), "lighting depth 1 does not reveal depth 2")
	check(not cmd(lit, "b", "light").ok, "the same floor cannot be lit twice")
	lit.depth = 1
	lit.map.at = str(lit.map.rows[0][0])
	for id in lit.map.rows[1]:
		lit.map.nodes[str(id)].hidden = true
	check(DeepDescent.needs_light(lit), "the lantern can be used again when the next floor has dark mouths")
	check(cmd(lit, "a", "light").ok and int(lit.map.lit_to) == 2 and DeepDescent.revealed(lit, later_floor),
		"lighting after moving down reveals the new next floor")
	## A landing charts the stretch below before anyone chooses to descend.
	var deeper: Dictionary = DeepDescent.new_run(config(101, true))
	var guard: int = 0
	while int(deeper.depth) < 4 and guard < 60 and str(deeper.phase) != "over":
		guard += 1
		_advance_once(deeper)
	if str(deeper.phase) == "landing":
		check(int(deeper.map.from) == 4 and int(deeper.map.to) == 8 and bool(deeper.map.nodes.landing.warden), "the landing charts the way to the warden at 8")
		check(DeepDescent.lit_to(deeper) == int(deeper.map.from), "a new stretch starts with no paid lighting")

func _test_abandon() -> void:
	var state: Dictionary = DeepDescent.new_run(config(77, false))
	for unit in state.players:
		unit.haul.append(DeepForge.roll_stone(DeepRng.streams(4).stones, DeepContent.mine("QUARRY"), 3, 0, {}, "%s_raw" % unit.id))
	var rail_before: Array = DeepDescent.player(state, "a").rail.duplicate(true)
	var r: Dictionary = cmd(state, "a", "abandon")
	check(r.ok and str(r.event.kind) == "abandoned" and state.phase == "salvage" and bool(state.abandoned), "abandoning the dig goes to salvage")
	check(state.salvage.a.rolls.size() == 1 and state.salvage.b.rolls.size() == 1, "every raw stone rolls its salvage die")
	check(DeepDescent.player(state, "a").rail == rail_before, "the rail stones are safe")
	check(not cmd(state, "a", "abandon").ok, "not twice")
	cmd(state, "a", "ready")
	cmd(state, "b", "ready")
	check(state.phase == "over" and state.outcome == "fallen", "it ends as a fall")

func _test_motherlode() -> void:
	## A motherlode: the vein's six spots and three to five rich seams besides, shared by
	## everyone like the rest of the rock, a fine stone all but loose in each.
	var state: Dictionary = DeepDescent.new_run(config(77, true))
	var a: Dictionary = DeepDescent.player(state, "a")
	var b: Dictionary = DeepDescent.player(state, "b")
	DeepDescent._enter(state, {"kind": "motherlode", "id": ""}, DeepDescent.streams_of(state))
	var spots: Array = state.chamber.vein.spots
	var rich: Array = spots.filter(func(sp: Dictionary) -> bool: return str(sp.glint) == "rich")
	var band: Array = DeepContent.constant("motherlode_rich", DeepDescent.MOTHERLODE_RICH)
	var fewest: int = int(band[0])
	var most: int = int(band[1])
	check(state.phase == "chamber" and not state.chamber.vein.has("hollow") and spots.size() == DeepDescent.VEIN_SPOTS + rich.size() \
		and rich.size() >= fewest and rich.size() <= most and int(state.chamber.vein.rich) == rich.size(), "a motherlode is the vein's six spots and %d rich seams besides" % rich.size())
	check(spots.all(func(sp: Dictionary) -> bool: return not sp.has("owner")) \
		and rich.all(func(sp: Dictionary) -> bool: return str(sp.kind) == "stone" and int(sp.hardness) >= 1 and int(sp.hardness) <= 2), "nobody owns a seam, and a rich one is a stone a swing or two in")
	check(range(rich.size()).all(func(i: int) -> bool: return int(rich[i].index) == DeepDescent.VEIN_SPOTS + i), "the rich seams come after the six")
	check(DeepDescent.swing_cost(state, a) == 0 and DeepDescent.swing_cost(state, b) == 0, "the first swing is free, as at any vein")
	## Anyone's pick: b breaks a rich seam out, and a the next.
	var hauled: int = b.haul.size()
	var hp: int = int(b.hp)
	var swings: int = 0
	var struck: Dictionary = {}
	while swings < 3:
		struck = cmd(state, "b", "strike", {"spot": int(rich[0].index)})
		swings += 1
		if not struck.ok or bool(struck.event.through):
			break
	check(struck.ok and bool(struck.event.through) and swings <= 2 and b.haul.size() == hauled + 1, "b breaks a rich seam out in %d: a stone" % swings)
	check(int(b.hp) == hp - swings * (swings - 1) / 2, "paid for on the vein's ladder: the first swing free, the next a point")
	var found: Dictionary = b.haul.back()
	check(str(found.get("provenance", {}).get("source", "")) == "motherlode" and str(found.provenance.finder) == "b", "the stone comes from the motherlode, b its finder")
	check(not cmd(state, "a", "strike", {"spot": int(rich[0].index)}).ok, "a seam once broken out is done with")
	hauled = a.haul.size()
	swings = 0
	var second: Dictionary = {}
	while swings < 3:
		second = cmd(state, "a", "strike", {"spot": int(rich[1].index)})
		swings += 1
		if not second.ok or bool(second.event.through):
			break
	check(second.ok and bool(second.event.through) and a.haul.size() == hauled + 1, "and a breaks out the next: the seams are anyone's")
	check(state.phase == "chamber" and bool(a.mining) and bool(b.mining), "the room waits while anyone is still swinging")
	check(cmd(state, "a", "stop_mining", {}).ok and state.phase == "chamber" and cmd(state, "b", "stop_mining", {}).ok and state.phase == "tunnels", "both put the pick down, and the ways on open")
	## Over many motherlodes the count of rich seams runs the whole band.
	var seen: Dictionary = {}
	for seed in range(1, 41):
		var again: Dictionary = DeepDescent.new_run(config(seed, true))
		DeepDescent._enter(again, {"kind": "motherlode", "id": ""}, DeepDescent.streams_of(again))
		seen[int(again.chamber.vein.rich)] = true
	check(seen.keys().size() == most - fewest + 1 and seen.keys().all(func(n: int) -> bool: return n >= fewest and n <= most), "over forty motherlodes every count from %d to %d turns up: %s" % [fewest, most, str(seen.keys())])
	## The fallen are carried, and the living choose the way.
	a.downed = true
	var depth_before: int = int(state.depth)
	check(not cmd(state, "a", "vote_tunnel", {"offer": str(state.offers[0].id)}).ok and str(a.vote).is_empty(), "a downed lapidary has no vote")
	check(cmd(state, "b", "vote_tunnel", {"offer": str(state.offers[0].id)}).ok and int(state.depth) == depth_before + 1, "and the one standing chooses alone")

func _test_landing_commands() -> void:
	var state: Dictionary = DeepDescent.new_run(config(101, true))
	var a: Dictionary = DeepDescent.player(state, "a")
	var b: Dictionary = DeepDescent.player(state, "b")
	## The bench is open before anything has happened: in the tunnels at the top.
	check(cmd(state, "a", "socket", {"stone_id": "a_mend", "index": 3}).ok and a.rail[3].id == "a_mend", "the bench is open in the tunnels: a Green stone fits an Any socket")
	check(cmd(state, "a", "socket", {"stone_id": "a_mend", "index": 2}).ok and a.rail[2].id == "a_mend" and a.rail[3] == null, "and moves back to its Green one")
	check(cmd(state, "a", "swap_die", {"index": 0, "die_id": "a1"}).ok and str(a.dice[0].id) == "a1" and str(a.dice[1].id) == "a0", "two dice in the tray change places")
	check(not cmd(state, "a", "swap_die", {"index": 0, "die_id": "a1"}).ok, "a die cannot swap with itself")
	## Walk a strong party straight to the first landing: the first Warden's (December 9, 2026).
	var landed_at: int = int(state.schedule.landings[0])
	var guard: int = 0
	while state.depth < landed_at and guard < 80 and str(state.phase) != "over":
		guard += 1
		_advance_once(state)
	check(state.phase == "landing" and state.depth == landed_at and bool(state.landing.get("warden_next", false)), "the party arrives at the landing at depth %d, the first Warden's (phase %s, depth %d)" % [landed_at, str(state.phase), int(state.depth)])
	check(not state.landing.has("stock"), "a landing keeps no stall: merchants are chambers of their own")
	var raw: Dictionary = DeepForge.roll_stone(DeepRng.streams(1).stones, DeepContent.mine("QUARRY"), 3, 0, {}, "raw1")
	raw.skill = "VENOM"
	a.haul.append(raw)
	check(not cmd(state, "a", "socket", {"stone_id": "raw1", "index": 3}).ok, "a raw stone cannot be set")
	check(not cmd(state, "a", "appraise", {"stone_id": "raw1"}).ok, "there is no paid lens at a landing")
	check(not cmd(state, "a", "sell", {"stone_id": "a_strike"}).ok and not cmd(state, "a", "buy", {"item_id": "x"}).ok, "nor anyone to trade with")
	## Two beats: the camp, where everyone takes their respite, and then the crossroads, where
	## the party chooses up or down together. Neither way on is open while anyone is at camp.
	## The winch wants paying first, and it wants more from deeper down: so much a depth for
	## every body in the cage, out of the party's pooled pyrite.
	## Both are hurt, so each has a respite to take (a whole party with nothing to read or throw
	## has it waived: `_test_spoils_and_chart`).
	a.hp = int(a.max_hp) - 10
	b.hp = int(b.max_hp) - 10
	check(not cmd(state, "a", "choose", {"choice": "descend"}).ok, "the way down waits on the respite")
	check(not cmd(state, "a", "choose", {"choice": "lift"}).ok and str(a.choice).is_empty(), "and so does the cage: it is chosen at the crossroads")
	check(not DeepDescent.at_crossroads(state) and DeepDescent.camp_waiting(state).size() == 2, "the party is at camp until everyone has taken a respite")
	check(cmd(state, "a", "station", {"at": "wish"}).ok and str(a.station) == "wish", "a player can be seen standing at the well before they use it")
	check(not cmd(state, "a", "station", {"at": "roof"}).ok and str(a.station) == "wish", "only at somewhere the landing has")
	var fare: int = DeepDescent.lift_cost(state)
	check(fare == int(round(10.5 * float(landed_at) * 2.0)), "the winch wants ten and a half pyrite a depth a head: %d at depth %d for two" % [fare, landed_at])
	a.respite = "rest"
	b.respite = "rest"
	check(DeepDescent.at_crossroads(state), "once both have rested the party is at the crossroads")
	a.ore = 0
	b.ore = 0
	check(not cmd(state, "a", "choose", {"choice": "lift"}).ok, "and no cage moves on empty pockets")
	## One full pocket is enough: the fare is the party's, not each player's.
	a.ore = fare
	check(cmd(state, "a", "choose", {"choice": "lift"}).ok and str(a.choice) == "lift", "a respite taken does not shut the cage: it is asked at the crossroads")
	check(DeepDescent.lift_asked_by(state) == "a", "and a has asked the party to ride up")
	check(cmd(state, "a", "choose", {"choice": "descend"}).ok and DeepDescent.lift_asked_by(state).is_empty() and not state.landing.has("lift_by"), "changing their mind takes the question back")
	a.choice = ""
	a.via = ""
	a.respite = ""
	b.respite = ""
	a.station = ""
	check(not cmd(state, "a", "respite", {"choice": "nap"}).ok, "rest, appraise or the well, nothing else")
	check(not cmd(state, "a", "respite", {"choice": "appraise", "stone_id": "a_strike"}).ok, "the landing's appraisal is for a raw stone")
	check(cmd(state, "a", "respite", {"choice": "appraise", "stone_id": "raw1"}).ok and bool(raw.appraised) and str(a.respite) == "appraise", "the landing appraises one raw stone free")
	check(not cmd(state, "a", "respite", {"choice": "rest"}).ok, "one respite a landing")
	check(str(state.landing.respites.a.choice) == "appraise", "the landing remembers what each player did")
	check(not cmd(state, "b", "respite", {"choice": "wish", "stone_id": "nothing"}).ok, "the well needs a stone you carry")
	var rough: Dictionary = stone("GUARD", 3, 2, 3, "b_rough")
	rough.appraised = true
	b.haul.append(rough)
	## The landing's well is the shaft's well: the stone goes and something may come back.
	var before_well: int = b.haul.size()
	var wished: Dictionary = cmd(state, "b", "respite", {"choice": "wish", "stone_id": "b_rough"})
	check(wished.ok and DeepOddities.find_stone(b, "b_rough").is_empty(), "the well takes the stone")
	check(wished.event.has("well") and int(wished.event.well.rung) >= 0 and b.haul.size() <= before_well, "and answers with a rung of its ladder")
	## Whatever the well paid out, the fare below is counted from empty pockets.
	b.ore = 0
	a.respite = ""
	a.hp = 10
	var share: int = int(ceil(float(a.max_hp) * 0.35))
	check(cmd(state, "a", "respite", {"choice": "rest"}).ok and int(a.hp) == 10 + share, "resting gives back 35%% of the most health (%d)" % int(a.hp))
	## The bench still works here, and down the mine any stone sits in any socket: a Violet
	## stone in the Red socket is unlit, not refused (only the loadout at home keeps colors).
	raw.appraised = true
	raw.inclusions_revealed = true
	check(cmd(state, "a", "socket", {"stone_id": "raw1", "index": 0}).ok and a.rail[0].id == "raw1" and a.haul.any(func(s: Dictionary) -> bool: return str(s.id) == "a_strike"), "a Violet stone goes into the Red socket down the mine, and the Strike there goes to the bag")
	check(not DeepStone.shows(raw, str(a.sockets[0])) and DeepStone.shows(raw, str(a.sockets[4])), "the Red socket does not show it; the Rainbow one does")
	check(cmd(state, "a", "socket", {"stone_id": "raw1", "index": 4}).ok and a.rail[4].id == "raw1" and a.rail[0] == null, "and it moves on to the Rainbow socket at the end")
	check(cmd(state, "a", "socket", {"stone_id": "a_strike", "index": 0}).ok and a.rail[0].id == "a_strike", "and the Strike goes back where it was")
	check(cmd(state, "a", "unsocket", {"index": 4}).ok and a.rail[4] == null and a.haul.filter(func(s: Dictionary) -> bool: return str(s.id) == "raw1").size() == 1, "and comes back out into the haul")
	a.bag_dice.append(DeepDice.make("D8", "spare"))
	check(not cmd(state, "a", "swap_die", {"index": 0, "die_id": "spare"}).ok and str(a.dice[0].id) != "spare", "a die from outside the five never takes a slot")
	check(not cmd(state, "a", "give", {"to": "b", "item_id": "spare"}).ok, "nor is a die handed to an ally")
	a.bag_dice.clear()
	check(not cmd(state, "a", "give", {"to": "a", "item_id": "x"}).ok, "not to yourself")
	## Nor a stone, for nothing: stones change hands only at the trading table, one for one.
	var a_rested: String = str(a.respite)
	var b_rested: String = str(b.respite)
	a.respite = ""
	b.respite = ""
	## Skills neither of them carries, so no trade leaves anyone holding a twin to settle.
	var mine_offer: Dictionary = stone("SPALL", 3, 2, 3, "trade_a")
	var their_offer: Dictionary = stone("SIPHON", 2, 1, 3, "trade_b")
	a.haul.append(mine_offer)
	b.haul.append(their_offer)
	check(not cmd(state, "a", "give", {"to": "b", "item_id": "trade_a"}).ok and a.haul.has(mine_offer), "a stone is never simply handed over")
	check(DeepDescent.can_trade(state), "a landing in a party has a trading table")
	## A gem set on the rail goes on the table too: it comes off the rail as it is offered, as
	## if dragged to the bag first (November 16, 2026). A copy of a vault stone never does, set
	## or loose: it goes home with neither of them.
	check(not cmd(state, "a", "trade_offer", {"stone_id": "a_strike", "to": "b"}).ok and a.rail[0] is Dictionary, "a vault copy set on the rail stays out of the trade")
	check(cmd(state, "a", "socket", {"stone_id": "trade_a", "index": 0}).ok and str(a.rail[0].id) == "trade_a", "a stone found down here is set in its place")
	check(cmd(state, "a", "trade_offer", {"stone_id": "trade_a", "to": "b"}).ok and a.haul.any(func(s: Dictionary) -> bool: return str(s.id) == "trade_a") and not (a.rail[0] is Dictionary), "and is offered straight off the rail, into the bag")
	check(cmd(state, "a", "trade_withdraw", {}).ok and cmd(state, "a", "socket", {"stone_id": "a_strike", "index": 0}).ok and str(a.rail[0].id) == "a_strike" and DeepDescent.trade_table(state).offers.is_empty(), "taken back, it stays loose, and the Strike is set again by hand")
	check(not cmd(state, "a", "trade_offer", {"stone_id": "nobody_has_this"}).ok, "only a stone of your own goes on the table")
	var sealed: Dictionary = stone("GUARD", 4, 2, 3, "trade_geode")
	sealed.geode = {"id": "trade_geode", "mine": "QUARRY"}
	a.haul.append(sealed)
	check(not cmd(state, "a", "trade_offer", {"stone_id": "trade_geode"}).ok and DeepDescent.trade_table(state).offers.is_empty(), "a sealed Geode never goes on the table")
	a.haul.erase(sealed)
	check(not cmd(state, "a", "trade_offer", {"stone_id": "trade_a", "to": "a"}).ok and not cmd(state, "a", "trade_offer", {"stone_id": "trade_a", "to": "zed"}).ok, "a stone is offered to someone else in the party")
	check(cmd(state, "a", "trade_offer", {"stone_id": "trade_a", "to": "b"}).ok and DeepDescent.trade_offer_of(state, "a") == {"stone": "trade_a", "to": "b"}, "a offers b a stone")
	check(DeepDescent.offers_to(state, "b") == ["a"] and DeepDescent.trade_partner(state, "a").is_empty(), "b is asked, and nobody is trading yet")
	check(not cmd(state, "a", "trade_accept", {}).ok, "and cannot accept a trade with nobody")
	check(cmd(state, "b", "trade_offer", {"stone_id": "trade_b"}).ok and DeepDescent.trade_partner(state, "a") == "b", "b answers with a stone, to whoever asked")
	check(cmd(state, "a", "trade_accept", {}).ok and a.haul.has(mine_offer) and str(a.respite).is_empty(), "one yes is not a trade")
	check(cmd(state, "b", "trade_offer", {"stone_id": "trade_b"}).ok and DeepDescent.trade_table(state).accepted.is_empty(), "putting a stone down again takes back every yes")
	check(cmd(state, "a", "trade_accept", {}).ok and cmd(state, "b", "trade_accept", {}).ok, "both say yes")
	check(b.haul.has(mine_offer) and a.haul.has(their_offer) and not a.haul.has(mine_offer) and not b.haul.has(their_offer), "and the stones cross the table")
	check(str(a.respite).is_empty() and str(b.respite).is_empty() and state.landing.trades.a.size() == 1, "trading is free: neither has used their respite")
	check(DeepDescent.trade_table(state).offers.is_empty(), "and the table is cleared")
	## One trade each at a landing: the table is done with both of them until the next one.
	check(DeepDescent.has_traded(state, "a") and DeepDescent.has_traded(state, "b"), "both have made their trade here")
	check(not cmd(state, "a", "trade_offer", {"stone_id": "trade_b"}).ok and not cmd(state, "b", "trade_offer", {"stone_id": "trade_a"}).ok, "and neither can sit down at the table again at this landing")
	## After a respite the table is still there to sit down at, at a landing nobody has traded at.
	state.landing.trades = {}
	a.respite = "rest"
	check(cmd(state, "a", "trade_offer", {"stone_id": "trade_b"}).ok and cmd(state, "b", "trade_offer", {"stone_id": "trade_a"}).ok, "a lapidary who has rested can still trade")
	check(cmd(state, "a", "trade_accept", {}).ok and cmd(state, "b", "trade_accept", {}).ok and a.haul.has(mine_offer) and b.haul.has(their_offer), "and the stones go back the way they came")
	a.respite = a_rested
	b.respite = b_rested
	a.haul.erase(mine_offer)
	b.haul.erase(their_offer)
	## The cage is asked once everyone is done at camp, respite and all.
	check(cmd(state, "a", "choose", {"choice": "lift"}).ok and state.phase == "landing", "one vote for the lift waits")
	## The other votes to descend: a tie, and a tie is a coin toss, never the first seat's say.
	## Over a handful of tosses both ways win, and each says who wanted what and which won.
	var outcomes: Dictionary = {}
	var told: bool = true
	var rode: Dictionary = {}
	for trial in range(24):
		var tie: Dictionary = state.duplicate(true)
		tie.rng = DeepRng.save(DeepRng.streams(500 + trial))
		var said: Dictionary = cmd(tie, "b", "choose", {"choice": "descend"})
		var toss: Dictionary = said.get("event", {}).get("toss", {})
		var went_up: bool = str(tie.phase) == "over"
		told = told and bool(said.ok) and str(toss.get("won", "")) == ("lift" if went_up else "descend") and str(toss.get("how", "")) == "toss" \
			and str(toss.get("votes", {}).get("a", "")) == "lift" and str(toss.get("votes", {}).get("b", "")) == "descend"
		outcomes[went_up] = true
		if went_up and rode.is_empty():
			rode = tie
	check(told, "every tie says who wanted what and which way the toss sent the party")
	check(outcomes.has(true) and outcomes.has(false), "a tie at the landing goes either way, not always the first seat's")
	check(str(rode.get("phase", "")) == "over" and str(rode.get("outcome", "")) == "extracted" and int(rode.get("depth", 0)) == landed_at, "a toss the lift won: extracted at depth %d" % landed_at)
	if not rode.is_empty():
		check(int(DeepDescent.player(rode, "a").ore) == 0 and int(DeepDescent.player(rode, "b").ore) == 0, "and the winch took the whole fare, the empty pocket's share off the full one")
		check(not cmd(rode, "a", "choose", {"choice": "descend"}).ok, "nothing more once the run is over")
		check(not cmd(rode, "a", "unsocket", {"index": 0}).ok, "and the bench is closed")

func _test_merchant() -> void:
	## Walk one step down, then make the next tunnel a stall.
	var state: Dictionary = DeepDescent.new_run(config(131, true))
	var guard: int = 0
	while (str(state.phase) != "tunnels" or int(state.depth) < 1) and guard < 40:
		guard += 1
		_advance_once(state)
	var offer: Dictionary = state.offers[0]
	offer.kind = "merchant"
	for unit in state.players:
		cmd(state, str(unit.id), "vote_tunnel", {"offer": offer.id})
	var stall_a: Array = DeepDescent.stall_stock(state, "a")
	var stall_b: Array = DeepDescent.stall_stock(state, "b")
	check(state.phase == "chamber" and str(state.chamber.kind) == "merchant" and stall_a.size() == 4, "a merchant lays out three stones and a die for each player")
	check(stall_a.filter(func(i: Dictionary) -> bool: return str(i.kind) == "stone").size() == 3 and stall_a.filter(func(i: Dictionary) -> bool: return str(i.kind) == "die").size() == 1, "three stones and one die")
	check(stall_a.map(func(i: Dictionary) -> String: return str(i.id)) != stall_b.map(func(i: Dictionary) -> String: return str(i.id)), "and every player is shown their own stall")
	var offered_die: Dictionary = stall_a.filter(func(i: Dictionary) -> bool: return str(i.kind) == "die")[0]
	var own_shapes: Array = DeepDescent.player(state, "a").dice.map(func(d: Dictionary) -> String: return str(d.shape))
	check(own_shapes.has(str(offered_die.die.shape)), "a die is only offered in a size that player carries")
	var variations: int = (1 if not str(offered_die.die.get("pattern", "")).is_empty() else 0) + (1 if not DeepDice.etchings(offered_die.die).is_empty() else 0) + (1 if not str(offered_die.die.get("material", "")).is_empty() else 0)
	check(variations >= 1 and variations <= 2, "and it carries one variation or two, never none and never all three: %d" % variations)
	check(stall_a.filter(func(i: Dictionary) -> bool: return str(i.kind) == "loupe").is_empty(), "and no loupes")
	var a: Dictionary = DeepDescent.player(state, "a")
	var b: Dictionary = DeepDescent.player(state, "b")
	var raws: Array = []
	for index in range(3):
		var raw: Dictionary = DeepForge.roll_stone(DeepRng.streams(5 + index).stones, DeepContent.mine("QUARRY"), 3, 0, {}, "raw%d" % index)
		## Skills Ada does not hold: a read stone of a skill on her rail would be a twin, and a
		## twin stops every command but the one that settles it.
		raw.skill = ["TEMPO", "ANCHOR", "BLOOM"][index]
		a.haul.append(raw)
		raws.append(raw)
	a.ore = 0
	check(not cmd(state, "a", "appraise", {"stone_id": "raw0"}).ok, "no pyrite, no appraisal")
	## A stone nobody has read still sells, for what its size class alone is worth.
	a.haul.append(DeepStone.make("STRIKE", 12, 3, 4, [], {}, "rough_lot"))
	check(cmd(state, "a", "sell", {"stone_id": "rough_lot"}).ok and int(a.ore) == DeepStone.rough_value(DeepStone.make("STRIKE", 12, 3, 4)) and int(a.ore) > 0,
		"a rough stone sells for its size class (%d pyrite)" % int(a.ore))
	check(int(a.ore) < DeepStone.value(DeepStone.make("STRIKE", 12, 3, 4)) / 2, "and for less than the same stone read")
	a.ore = 200
	check(DeepDescent.appraise_cost(state, "a") == 25, "the first appraisal at a stall costs twenty-five")
	check(cmd(state, "a", "appraise", {"stone_id": "raw0"}).ok and bool(raws[0].appraised) and int(a.ore) == 175, "the lens appraises a raw stone for pyrite")
	check(DeepDescent.appraise_cost(state, "a") == 75 and DeepDescent.appraise_cost(state, "b") == 25, "each appraisal costs the asker fifty more, and nobody else")
	check(cmd(state, "a", "appraise", {"stone_id": "raw1"}).ok and int(a.ore) == 100, "the second costs seventy-five")
	check(not cmd(state, "a", "appraise", {"stone_id": "raw1"}).ok, "not twice")
	var ore_before: int = int(a.ore)
	check(cmd(state, "a", "sell", {"stone_id": "raw1"}).ok and int(a.ore) > ore_before, "an appraised stone sells for pyrite")
	var item: Dictionary = DeepDescent.stall_stock(state, "a")[2]
	a.ore = 0
	check(not cmd(state, "a", "buy", {"item_id": item.id}).ok, "no pyrite, no stone")
	a.ore = int(item.price) + 10
	var haul_before: int = a.haul.size()
	check(cmd(state, "a", "buy", {"item_id": item.id}).ok and a.haul.size() == haul_before + 1 and int(a.ore) == 10 and str(item.sold) == "a", "a stone goes to the haul for its price and is marked sold")
	check(a.bag_dice.is_empty(), "and nothing goes to the bag of dice")
	check(not cmd(state, "b", "buy", {"item_id": item.id}).ok, "the other player cannot buy it again")
	check(cmd(state, "a", "swap_die", {"index": 0, "die_id": str(a.dice[1].id)}).ok, "the bench is open at the stall too")
	var unsold: String = str(DeepDescent.stall_stock(state, "a")[0].id)
	check(cmd(state, "a", "leave").ok and str(state.phase) == "chamber", "one player leaving waits for the other")
	check(not cmd(state, "a", "leave").ok, "leaving twice is refused")
	check(cmd(state, "b", "leave").ok and str(state.phase) == "tunnels", "when everyone has left, the tunnels open")
	check(DeepDescent.appraise_cost(state, "a") == 25, "the next stall starts its price again")
	check(not cmd(state, "a", "buy", {"item_id": unsold}).ok, "the stall is gone once the party walks on")

func _test_stall_stock() -> void:
	## The merchant knows who is coming (November 5, 2026): the first of their three stones is
	## for what their Birthstone wants, or failing that a color their sockets show. The rolls are
	## the same for a seed. In a run saved before forks (no `shape`) nothing a player holds
	## anywhere is laid out for them; in a run that branches (December 2026) the counter draws
	## from the run's whole pool, held gems included, but never two of one gem on a counter.
	var old_save: Callable = func(run: Dictionary) -> Dictionary:
		run.erase("shape")
		return run
	var open_stall: Callable = func(run: Dictionary) -> void:
		run.phase = "chamber"
		run.depth = 3
		run.chamber = {"kind": "merchant", "depth": 3, "settled": false}
		DeepDescent._open_stall(run, DeepDescent.streams_of(run))
	var stones_of: Callable = func(run: Dictionary, who: String) -> Array:
		return DeepDescent.stall_stock(run, who).filter(func(i: Dictionary) -> bool: return str(i.kind) == "stone").map(func(i: Dictionary) -> Dictionary: return i.stone)
	var tagged: Callable = func(skill: String, tags: Array) -> bool:
		return DeepContent.skill(skill).get("tags", []).any(func(t: Variant) -> bool: return tags.has(str(t)))
	var quarry: Array = DeepForge.skill_pool(DeepContent.mine("QUARRY"))
	var quarry_poison: Array = quarry.filter(func(k: String) -> bool: return tagged.call(k, ["poison"]))
	quarry_poison.sort()
	check(quarry_poison == ["MIASMA", "VENOM"], "the Quarry's poison skills are Miasma and Venom (the gem map, December 7, 2026), which these checks lean on: %s" % str(quarry_poison))
	var rue_cfg: Callable = func(seed_value: int, with_venom: bool) -> Dictionary:
		var cfg: Dictionary = config(seed_value, false)
		cfg.players[1].character = "RUE"
		cfg.players[1].dice = dice("RUE", "b")
		cfg.players[1].rail = [stone("CLEAVE", 3, 4, 3, "b_cleave"), stone("VENOM", 3, 4, 3, "b_venom") if with_venom else stone("BLOOM", 3, 4, 3, "b_bloom")]
		return cfg
	for seed_value in range(8):
		## Ada holds Strike, Guard and Mend on the rail, a raw Cleave and a read Tempo in the bag.
		var run: Dictionary = old_save.call(DeepDescent.new_run(rue_cfg.call(900 + seed_value, false)))
		var a: Dictionary = DeepDescent.player(run, "a")
		var raw: Dictionary = stone("CLEAVE", 2, 4, 3, "a_raw_cleave")
		raw.appraised = false
		a.haul.append_array([raw, stone("TEMPO", 2, 4, 3, "a_tempo")])
		open_stall.call(run)
		for who in ["a", "b"]:
			var unit: Dictionary = DeepDescent.player(run, who)
			var held: Array = DeepStone.rail_stones(unit).map(func(s: Dictionary) -> String: return str(s.skill)) + unit.haul.map(func(s: Dictionary) -> String: return str(s.skill))
			var offered: Array = stones_of.call(run, who)
			check(offered.size() == 3 and offered.all(func(s: Dictionary) -> bool: return not held.has(str(s.skill)) and bool(s.appraised)), "%s's stall holds no skill they carry, read or raw (seed %d): %s against %s" % [who, 900 + seed_value, str(offered.map(func(s: Dictionary) -> String: return str(s.skill))), str(held)])
			check(offered.all(func(s: Dictionary) -> bool: return str(DeepContent.skill(str(s.skill)).get("color", "")) != DeepContent.OPAL), "and no opal")
		## Rue, holding no Venom: her first stone is one of the Quarry's poison skills.
		var rue_first: Dictionary = stones_of.call(run, "b")[0]
		check(str(rue_first.skill) in ["VENOM", "MIASMA"], "Rue's stall leads with a poison stone (seed %d): %s" % [900 + seed_value, str(rue_first.skill)])
		## Ardor's Rally wants sets: his first stone carries a pair, triple, quad or quint tag.
		var ardor_first: Dictionary = stones_of.call(run, "a")[0]
		check(tagged.call(str(ardor_first.skill), ["pair", "triple", "quad", "quint"]), "Ardor's stall leads with a stone his Birthstone wants (seed %d): %s" % [900 + seed_value, str(ardor_first.skill)])
		## The same seed lays out the same stall.
		var again: Dictionary = old_save.call(DeepDescent.new_run(rue_cfg.call(900 + seed_value, false)))
		DeepDescent.player(again, "a").haul.append_array([raw.duplicate(true), stone("TEMPO", 2, 4, 3, "a_tempo")])
		open_stall.call(again)
		check(JSON.stringify(DeepDescent.stall_stock(again, "b")) == JSON.stringify(DeepDescent.stall_stock(run, "b")), "the same seed lays out the same stall (seed %d)" % (900 + seed_value))
	## Rue holding Venom already: her first stone is Miasma, the poison skill left to her, or one
	## of her sockets' colors (red, green or violet), and never a second Venom.
	for seed_value in range(8):
		var run: Dictionary = old_save.call(DeepDescent.new_run(rue_cfg.call(950 + seed_value, true)))
		open_stall.call(run)
		var first: Dictionary = stones_of.call(run, "b")[0]
		check(str(first.skill) != "VENOM" and str(DeepContent.skill(str(first.skill)).get("color", "")) in ["RED", "GREEN", "VIOLET"],
			"with Venom held, Rue's stall leads with a stone a socket of hers shows (seed %d): %s" % [950 + seed_value, str(first.skill)])
	## A run that branches: held gems may be laid out (a copy bought is a twin to fuse), never
	## two of one gem on one counter, and the Birthstone's lead stone stays.
	var held_seen: int = 0
	for seed_value in range(24):
		var run: Dictionary = DeepDescent.new_run(rue_cfg.call(1900 + seed_value, true))
		check(DeepDescent.branching(run), "a new run branches")
		var a: Dictionary = DeepDescent.player(run, "a")
		a.haul.append(stone("TEMPO", 2, 4, 3, "a_tempo"))
		open_stall.call(run)
		for who in ["a", "b"]:
			var unit: Dictionary = DeepDescent.player(run, who)
			var held: Array = DeepStone.rail_stones(unit).map(func(s: Dictionary) -> String: return str(s.skill)) + unit.haul.map(func(s: Dictionary) -> String: return str(s.skill))
			var skills: Array = stones_of.call(run, who).map(func(s: Dictionary) -> String: return str(s.skill))
			check(skills.size() == 3 and skills.all(func(k: Variant) -> bool: return skills.count(k) == 1 and DeepDescent.mine_of(run).skills.has(str(k))),
				"%s's counter (seed %d): three different gems of the run's pool: %s" % [who, 1900 + seed_value, str(skills)])
			held_seen += skills.filter(func(k: Variant) -> bool: return held.has(str(k))).size()
		var rue_first: Dictionary = stones_of.call(run, "b")[0]
		check(str(DeepContent.skill(str(rue_first.skill)).get("color", "")) in ["RED", "GREEN", "VIOLET"] or tagged.call(str(rue_first.skill), ["poison"]),
			"Rue's counter still leads with what her Birthstone or sockets want (seed %d): %s" % [1900 + seed_value, str(rue_first.skill)])
	check(held_seen > 0, "a gem a player already holds can be laid out on a branching run's counter (%d times in 24 stalls)" % held_seen)
	## A player who holds every skill of the mine is still shown three stones, drawn as they come.
	var full: Dictionary = DeepDescent.new_run(config(970, false))
	var hoarder: Dictionary = DeepDescent.player(full, "a")
	for key in quarry:
		hoarder.haul.append(stone(str(key), 1, 4, 3, "all_" + str(key).to_lower()))
	open_stall.call(full)
	check(stones_of.call(full, "a").size() == 3, "a player holding every skill is still shown three stones")
	## Loadout luck rides on a stall's stones as on every other: a light rail draws with it.
	var light: Dictionary = config(980, false)
	light.players[0].rail = [stone("STRIKE", 3, 4, 3, "a_strike")]
	var lucky: Dictionary = DeepDescent.new_run(light)
	var expected_rng: RandomNumberGenerator = DeepRng.restore(lucky.rng).stones
	var pools: Array = DeepDescent._stall_pools(DeepDescent.player(lucky, "a"), DeepDescent.mine_of(lucky), DeepDescent.branching(lucky))
	open_stall.call(lucky)
	var first_stone: Dictionary = stones_of.call(lucky, "a")[0]
	var expected: Dictionary = DeepForge.roll_stone(expected_rng, DeepDescent.mine_of(lucky), 3, 2.0 + 4.0, first_stone.provenance, str(first_stone.id), pools[0])
	expected.appraised = true
	expected.inclusions_revealed = true
	check(JSON.stringify(first_stone) == JSON.stringify(expected), "a stall's stone rolls with the buyer's loadout luck on top")

func _test_dice_rooms() -> void:
	## A smithy and a carver: one fixed card each, one piece of work a player, and never a
	## die that comes or goes — whole dice are bought at a merchant, not here.
	for kind in DeepDescent.DICE_ROOMS:
		var state: Dictionary = DeepDescent.new_run(config(141, true))
		var offer: Dictionary = state.offers[0]
		offer.kind = kind
		for unit in state.players:
			cmd(state, str(unit.id), "vote_tunnel", {"offer": offer.id})
		check(state.phase == "chamber" and str(state.chamber.kind) == kind and str(state.chamber.oddity) == DeepDescent.room_card(kind), "a %s holds its own card" % kind)
		check(state.used_oddities.is_empty(), "and uses up no oddity")
		var a: Dictionary = DeepDescent.player(state, "a")
		var die: Dictionary = a.dice[0]
		var shape: String = str(die.shape)
		var ids: Array = a.dice.map(func(d: Dictionary) -> String: return str(d.id))
		match kind:
			"smithy":
				check(cmd(state, "a", "oddity", {"choice": "hammer", "payload": {"die_id": str(die.id)}}).ok, "the smithy hammers a die")
				check(DeepOddities.SIZES.find(str(a.dice[0].shape)) == DeepOddities.SIZES.find(shape) + 1, "a size bigger (%s to %s)" % [shape, str(a.dice[0].shape)])
			"carver":
				## The chisel (review card M3): a cut raises a face at once; held or broken, the
				## work is recorded once it is put down.
				var low: int = int(a.dice[0].faces[0].value)
				check(cmd(state, "a", "oddity", {"choice": "chisel", "payload": {"die_id": str(die.id), "face": 0, "way": 1}}).ok and int(a.dice[0].faces[0].value) == low + 1, "the carver's chisel raises a face")
				if str(a.get("oddity_choice", "")).is_empty():
					check(cmd(state, "a", "oddity", {"choice": "chisel", "payload": {"done": true}}).ok, "and is put down with its cut")
				check(str(a.get("oddity_choice", "")) == "chisel", "the chisel's work is recorded")
		check(not cmd(state, "a", "oddity", {"choice": "pass"}).ok, "one piece of work each")
		check(a.dice.map(func(d: Dictionary) -> String: return str(d.id)) == ids and a.bag_dice.is_empty(), "the five are the same five")
		check(cmd(state, "b", "oddity", {"choice": "pass"}).ok and str(state.phase) == "tunnels", "once everyone has chosen the tunnels open")
	## A card drawn by chance is never a room's, and a vein never holds a die.
	var drawn: Dictionary = {}
	for seed_value in range(40):
		var state: Dictionary = DeepDescent.new_run(config(600 + seed_value, true))
		var offer: Dictionary = state.offers[0]
		offer.kind = "oddity" if seed_value % 2 == 0 else "vein"
		for unit in state.players:
			cmd(state, str(unit.id), "vote_tunnel", {"offer": offer.id})
		if str(offer.kind) == "oddity":
			drawn[str(state.chamber.oddity)] = true
		else:
			## And, on a run with keystones, the mine's key rock: one of the six at most.
			check(state.chamber.vein.spots.all(func(s: Dictionary) -> bool: return str(s.kind) in ["stone", "ore", "nothing", "keystone"])
				and state.chamber.vein.spots.filter(func(s: Dictionary) -> bool: return str(s.kind) == "keystone").size() <= 1, "a vein holds stones, pyrite or dust (seed %d)" % seed_value)
	check(not drawn.has("SMITHY") and not drawn.has("CARVER") and not drawn.has("FIELD_MEDIC") and drawn.size() > 5, "chance never draws a room's card (%s)" % ", ".join(drawn.keys()))
	## The Vat is an oddity card: drawn at an oddity like any other, its dip still works.
	var vat: Dictionary = DeepDescent.new_run(config(142, true))
	vat.used_oddities = DeepDescent.oddity_pool(vat).filter(func(k: Variant) -> bool: return str(k) != "VAT")
	var way: Dictionary = vat.offers[0]
	way.kind = "oddity"
	for unit in vat.players:
		cmd(vat, str(unit.id), "vote_tunnel", {"offer": way.id})
	check(str(vat.chamber.get("kind", "")) == "oddity" and str(vat.chamber.get("oddity", "")) == "VAT", "the Vat turns up at an oddity")
	var dipper: Dictionary = DeepDescent.player(vat, "a")
	var shape_was: String = str(dipper.dice[0].shape)
	check(str(vat.chamber.get("offer", {}).get("material", "")) in DeepDice.MATERIALS, "the vat has something in it before anybody chooses")
	var dipped: Dictionary = cmd(vat, "a", "oddity", {"choice": "dip", "payload": {"die_id": str(dipper.dice[0].id)}})
	check(dipped.ok and str(dipper.dice[0].material) == str(vat.chamber.offer.material), "the vat makes a die of what is in it")
	check(dipper.dice[0].faces.size() == int(DeepDice.SHAPES[shape_was]) and str(dipper.dice[0].shape) == shape_was, "and leaves its faces alone")

func _test_oddity_reveal() -> void:
	## Once the party has walked into an oddity, its room on the chart and its stop on the
	## trail remember the card.
	var state: Dictionary = DeepDescent.new_run(config(77, true))
	var offer: Dictionary = state.offers[0]
	offer.kind = "oddity"
	state.map.nodes[str(offer.id)].kind = "oddity"
	for unit in state.players:
		cmd(state, str(unit.id), "vote_tunnel", {"offer": offer.id})
	var key: String = str(state.chamber.get("oddity", ""))
	check(not key.is_empty() and str(state.path.back().get("oddity", "")) == key, "the trail remembers which oddity it was (%s)" % key)
	check(str(state.map.nodes[str(offer.id)].get("oddity", "")) == key, "and so does its room on the chart")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state))
	check(str(saved.path.back().get("oddity", "")) == key, "and a save keeps it")
	## The Vat hides behind the swirl like any oddity card: no mine charts one, and a day of
	## Midas keeps it out of the draw. A chart saved with a vat on it opens it as an oddity.
	check(DeepDescent.oddity_pool(state).has("VAT") and str(DeepContent.oddity("VAT").get("room", "")).is_empty(), "the Vat is one of the oddities")
	for mine_key in DeepContent.section("mines"):
		check(not DeepContent.mine(str(mine_key)).get("chambers", {}).has("vat"), "%s charts no vats" % str(mine_key))
	var midas: Dictionary = DeepDescent.new_run(config(79, true))
	midas.hazard_mods = ["MIDAS"]
	check(not DeepDescent.oddity_pool(midas).has("VAT"), "Midas keeps the Vat out of the draw")
	var old: Dictionary = DeepDescent.new_run(config(80, true))
	var old_way: Dictionary = old.offers[0]
	old_way.kind = "vat"
	for unit in old.players:
		cmd(old, str(unit.id), "vote_tunnel", {"offer": old_way.id})
	check(str(old.chamber.get("kind", "")) == "oddity" and not str(old.chamber.get("oddity", "")).is_empty(), "an old chart's vat opens as an oddity")
	## The Rest Stop is a room of its own now: it shows on the chart, holds its one card,
	## and is never drawn at an oddity.
	var rest: Dictionary = DeepDescent.new_run(config(78, true))
	var way: Dictionary = rest.offers[0]
	way.kind = "rest_stop"
	for unit in rest.players:
		cmd(rest, str(unit.id), "vote_tunnel", {"offer": way.id})
	check(str(rest.chamber.get("kind", "")) == "rest_stop" and str(rest.chamber.get("oddity", "")) == "FIELD_MEDIC", "a rest stop holds the Rest Stop card")
	check(rest.used_oddities.is_empty() and not rest.path.back().has("oddity"), "and uses up no oddity")
	for mine_key in DeepContent.section("mines"):
		check(float(DeepContent.mine(str(mine_key)).get("chambers", {}).get("rest_stop", 0)) > 0.0, "%s charts rest stops" % str(mine_key))

func _advance_once(state: Dictionary) -> void:
	## One bot action toward the bottom: vote, strike, choose, lock, or step.
	## A twin in somebody's bag is settled first: nothing else is allowed until it is.
	for unit in state.players:
		if not unit.get("twin", {}).is_empty():
			cmd(state, str(unit.id), "twin", {"choice": "toss"})
			return
	match str(state.phase):
		"tunnels":
			var offer: Dictionary = state.offers[0]
			for candidate in state.offers:
				if str(candidate.kind) in ["vein", "oddity", "landing"]:
					offer = candidate
			for unit in state.players:
				if str(unit.get("vote", "")).is_empty():
					cmd(state, str(unit.id), "vote_tunnel", {"offer": offer.id})
					if str(state.phase) != "tunnels":
						return
		"chamber":
			if DeepDescent.in_battle(state):
				resolve_fight(state)
			elif str(state.chamber.kind) in DeepDescent.ROCK_ROOMS:
				## A keystone first (docs/RUN_SHAPE.md "Keystones and laws"): everyone's word on one
				## that is out, else the key rock until it is.
				for unit in state.players:
					## While the rest of its bill would leave half their health: this walker has Wardens to fight.
					var keyed: Dictionary = DeepDescent.keystone_move(state, str(unit.id), int(unit.max_hp) / 2)
					if not keyed.is_empty() and cmd(state, str(unit.id), str(keyed.kind), keyed).ok:
						return
				## The rock never runs out of swings, only the arm does: swing until the rock
				## refuses the next blow, then put the pick down.
				for unit in state.players:
					if not bool(unit.get("mining", false)):
						continue
					for spot in state.chamber.vein.spots:
						if str(spot.taken).is_empty() and str(spot.get("owner", unit.id)) == str(unit.id):
							if cmd(state, str(unit.id), "strike", {"spot": spot.index}).ok:
								return
							break
					cmd(state, str(unit.id), "stop_mining", {})
					return
			elif str(state.chamber.kind) == "merchant":
				for unit in state.players:
					if not bool(unit.get("ready", false)):
						cmd(state, str(unit.id), "leave")
						return
			elif str(state.chamber.kind) == "altar":
				for unit in state.players:
					if str(unit.get("altar_done", "")) != "left":
						cmd(state, str(unit.id), "altar_leave")
						return
			elif str(state.chamber.kind) in ["oddity"] + DeepDescent.CARD_ROOMS:
				var oddity: Dictionary = DeepContent.oddity(str(state.chamber.oddity))
				for unit in state.players:
					## A fallen lapidary is carried past the card; the room waits on the living.
					if str(unit.get("oddity_choice", "")).is_empty() and not bool(unit.get("downed", false)):
						var picked: Dictionary = oddity.choices[oddity.choices.size() - 1]
						for candidate in oddity.choices:
							if not candidate.has("needs") and str(candidate.action.kind) != "none":
								picked = candidate
						var r: Dictionary = cmd(state, str(unit.id), "oddity", {"choice": picked.id})
						if not r.ok:
							cmd(state, str(unit.id), "oddity", {"choice": oddity.choices[oddity.choices.size() - 1].id})
						return
			else:
				check(false, "stuck in chamber kind " + str(state.chamber.kind))
		"landing":
			## The camp first, everyone; then the crossroads.
			for unit in state.players:
				if str(unit.get("respite", "")).is_empty() and DeepDescent.needs_respite(state, unit):
					cmd(state, str(unit.id), "respite", {"choice": "rest"})
					return
			for unit in state.players:
				if str(unit.get("choice", "")).is_empty():
					cmd(state, str(unit.id), "choose", {"choice": "descend"})
					return
		"hoard":
			for unit in state.players:
				var mine_hoard: Dictionary = state.hoard[str(unit.id)]
				if str(mine_hoard.chosen).is_empty():
					cmd(state, str(unit.id), "pick_hoard", {"stone_id": mine_hoard.offers[0].id})
					return
		"salvage":
			for unit in state.players:
				if not bool(unit.ready):
					cmd(state, str(unit.id), "ready")
					return

func _test_bot_runs() -> void:
	## A strong party digs past the first warden, takes the hoard and carries it on to the next
	## lift: the Warden's hall has no cage of its own to ride up out of.
	var state: Dictionary = DeepDescent.new_run(config(200, true))
	var guard: int = 0
	var saw_warden: bool = false
	var saw_hoard: bool = false
	var bench_checked: bool = false
	var hall_checked: bool = false
	var mirror: Dictionary = state.duplicate(true)
	while str(state.phase) != "over" and guard < 600:
		guard += 1
		var before: Dictionary = state.duplicate(true)
		if str(state.phase) == "landing" and state.depth == 8 and bool(state.landing.get("cleared", false)):
			## The hall the Warden died in has no cage: asking for one is refused, and the only
			## way on is down to the next landing.
			if not hall_checked:
				hall_checked = true
				check(not cmd(state, "a", "choose", {"choice": "lift"}).ok, "a Warden's hall offers no lift")
			_advance_once(state)
		elif str(state.phase) == "landing" and state.depth > 8 and not bool(state.landing.get("cleared", false)) and saw_hoard:
			## The winch is paid out of the party's pocket; this run is about the loop, not the
			## economy, so the fare is simply there.
			state.players[0].ore = int(state.players[0].ore) + DeepDescent.lift_cost(state)
			_rest_all(state)
			for unit in state.players:
				cmd(state, str(unit.id), "choose", {"choice": "lift"})
		else:
			_advance_once(state)
		if DeepDescent.in_battle(state) and not bench_checked:
			bench_checked = true
			check(not cmd(state, "a", "unsocket", {"index": 0}).ok, "the bench waits until the fight is over")
		if str(state.chamber.get("kind", "")) == "warden":
			saw_warden = true
		if str(state.phase) == "hoard":
			saw_hoard = true
		mirror = DeepPatch.apply(mirror, DeepPatch.diff(before, state))
	check(state.phase == "over", "the run ends (guard %d)" % guard)
	check(saw_warden and saw_hoard, "the party fought the warden and took the hoard")
	check(state.outcome == "extracted" and state.depth > 8 and state.records.wardens == [8], "extracted from the first landing below the warden: %s depth %d wardens %s" % [str(state.outcome), int(state.depth), str(state.records.wardens)])
	check(JSON.stringify(mirror) == JSON.stringify(state), "a mirror fed patches of every command matches the host")
	check(state.players.all(func(p: Dictionary) -> bool: return p.bag_dice.is_empty() and p.dice.size() == 5), "no die was found, bought or given on the way down")
	var results: Dictionary = DeepDescent.results(state)
	check(results.players.has("a") and results.players.a.haul.size() >= 1, "the results carry each player's haul (%d stones)" % results.players.a.haul.size())
	check(results.players.a.haul.filter(func(s: Dictionary) -> bool: return str(s.provenance.get("source", "")) == "hoard").size() == 1, "one hoard stone came home")
	check(state.records.stones_found >= 2, "stones were found along the way: %d" % int(state.records.stones_found))
	## Weak parties also always finish, one way or another.
	var outcomes: Dictionary = {}
	for seed_value in range(6):
		var weak: Dictionary = DeepDescent.new_run(config(300 + seed_value, false))
		var steps: int = 0
		while str(weak.phase) != "over" and steps < 900:
			steps += 1
			if str(weak.phase) == "landing" and weak.depth >= 12:
				## Into the cage: everyone rests at camp, then the party rides up from the
				## crossroads. The winch's fare comes out of the party's pocket, so it is put
				## there first.
				weak.players[0].ore = int(weak.players[0].ore) + DeepDescent.lift_cost(weak)
				_rest_all(weak)
				for unit in weak.players:
					cmd(weak, str(unit.id), "choose", {"choice": "lift"})
			else:
				_advance_once(weak)
		check(weak.phase == "over", "a weak party's run ends too (seed %d, depth %d, phase %s)" % [seed_value, int(weak.depth), str(weak.phase)])
		outcomes[str(weak.outcome)] = int(outcomes.get(str(weak.outcome), 0)) + 1
	check(outcomes.size() >= 1, "outcomes: %s" % str(outcomes))
	## The same seed replays the same run.
	var one: Dictionary = DeepDescent.new_run(config(404, true))
	var two: Dictionary = DeepDescent.new_run(config(404, true))
	for _i in range(60):
		_advance_once(one)
		_advance_once(two)
	check(JSON.stringify(one) == JSON.stringify(two), "two runs from one seed agree after sixty bot actions")

func _test_hoard_opal() -> void:
	## The Warden's pile: three stones, each a different color, and now and then an opal in the
	## middle, a gem nothing else in the mine offers. The plain stones are read (review card R2,
	## November 2026); the opal stays in its rock, the pile's one gamble.
	var state: Dictionary = {}
	for seed in range(414, 514):
		state = DeepDescent.new_run(config(seed, true))
		state.depth = 8
		DeepDescent._offer_hoard(state)
		if DeepStone.is_opal(state.hoard.a.offers[1]):
			break
	var offers: Array = state.hoard.a.offers
	check(offers.size() == 3 and offers.all(func(s: Dictionary) -> bool: return bool(s.appraised) == not DeepStone.is_opal(s) and bool(s.inclusions_revealed) == not DeepStone.is_opal(s)),
		"the plain stones lie there read, the opal unread in its rock")
	var opal: Dictionary = offers[1]
	check(DeepStone.is_opal(opal), "the middle one is an opal: %s" % str(opal.skill))
	check(not DeepStone.fits(opal, "RED") and not DeepStone.fits(opal, "GOLD") and DeepStone.fits(opal, "ANY"), "an opal answers to none of the six: only an ANY socket takes it")
	var picked: Dictionary = cmd(state, "a", "pick_hoard", {"stone_id": str(opal.id)})
	check(picked.ok and bool(picked.event.raw) and not bool(picked.event.stone.appraised),
		"the opal comes off the pile raw")
	check(DeepDescent.player(state, "a").haul.any(func(s: Dictionary) -> bool: return str(s.id) == str(opal.id) and not bool(s.get("appraised", false))),
		"and goes into the haul that way, for a lens to open later")
	check(DeepDescent.player(state, "a").haul.any(func(s: Dictionary) -> bool: return DeepStone.is_opal(s)), "and the opal goes in the haul")
	## Whoever went down in the Warden's fight is carried past the pedestals.
	var fallen: Dictionary = DeepDescent.new_run(config(415, true))
	fallen.depth = 8
	DeepDescent.player(fallen, "b").downed = true
	DeepDescent._offer_hoard(fallen)
	check(not fallen.hoard.has("b") and fallen.hoard.has("a"), "a lapidary who is down is offered no hoard")
	check(not cmd(fallen, "b", "pick_hoard", {"stone_id": str(fallen.hoard.a.offers[0].id)}).ok, "and cannot take from anyone else's")
	var closing: Dictionary = cmd(fallen, "a", "pick_hoard", {"stone_id": str(fallen.hoard.a.offers[0].id)})
	check(closing.ok and bool(closing.event.get("landing", false)) and fallen.phase == "landing", "the pedestals are left behind once those standing have chosen")
	## The opal is the rare colour, not the rich one: rolled with less luck, it is generally
	## the smaller stone on the pile.
	var opal_carats: float = 0.0
	var other_carats: float = 0.0
	var opal_piles: int = 0
	var repeated: int = 0
	for trial in range(200):
		var pile: Dictionary = DeepDescent.new_run(config(900 + trial, true))
		pile.depth = 8
		DeepDescent._offer_hoard(pile)
		var stones: Array = pile.hoard.a.offers
		var colors: Array = []
		for stone in stones:
			if not DeepStone.is_opal(stone) and colors.has(str(DeepContent.skill(str(stone.skill)).color)):
				repeated += 1
			colors.append(str(DeepContent.skill(str(stone.skill)).color))
		if DeepStone.is_opal(stones[1]):
			opal_piles += 1
			opal_carats += float(stones[1].carat)
			other_carats += (float(stones[0].carat) + float(stones[2].carat)) / 2.0
	check(repeated == 0, "no two pedestals share a color (%d repeats in 200 piles)" % repeated)
	check(opal_piles > 0 and opal_piles < 200, "an opal is not guaranteed: %d of 200 piles hold one" % opal_piles)
	check(opal_carats / maxf(opal_piles, 1) < other_carats / maxf(opal_piles, 1), "a hoard's opal runs smaller than its other stones (%.1f vs %.1f carat on average)" % [opal_carats / maxf(opal_piles, 1) / 60.0, other_carats / maxf(opal_piles, 1) / 60.0])
	## And nothing else in the mine ever hands one out.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var wild: int = 0
	for _roll in range(400):
		if DeepStone.is_opal(DeepForge.roll_stone(rng, DeepContent.mine("QUARRY"), 20, 8)):
			wild += 1
	check(wild == 0, "no vein, drop or merchant ever cuts an opal (%d of 400)" % wild)

func _test_no_carried_finds() -> void:
	## The Grubstake's stone and the Warden's and boss's hoards never offer a gem the player
	## already carries, on the rail or read in the bag; a raw stone in the bag does not count
	## (owner, December 6, 2026, review card V2). Only which skill comes out changes: the
	## stones stream ends where it would have, so a seed replays the same for the same choices.
	var mine: Dictionary = DeepDescent.mine_of(DeepDescent.new_run(config(1, true)))
	var table: Dictionary = DeepForge.skill_table(mine)
	var plain: Array = table.keys().filter(func(k: String) -> bool: return float(table[k]) > 0.0)
	plain.sort()
	var raw_skill: String = ""
	for key in plain:
		if not ["STRIKE", "GUARD", "MEND", "PROSPECT", "TERRACE", "MIST"].has(key) and (raw_skill.is_empty() or float(table[key]) > float(table[raw_skill])):
			raw_skill = str(key)
	var dress: Callable = func(unit: Dictionary) -> void:
		## Three read gems in the bag beside the rail's three, and one still in its rock.
		for key in ["PROSPECT", "TERRACE", "MIST"]:
			unit.haul.append(stone(key, 5, 4, 3, "bag_" + key.to_lower()))
		var rock: Dictionary = stone(raw_skill, 5, 4, 3, "bag_raw")
		rock.appraised = false
		unit.haul.append(rock)
	var probe: Dictionary = DeepDescent.new_run(config(1, true))
	dress.call(DeepDescent.player(probe, "a"))
	var carried: Array = DeepDescent.carried_skills(DeepDescent.player(probe, "a"))
	carried.sort()
	check(carried == ["GUARD", "MEND", "MIST", "PROSPECT", "STRIKE", "TERRACE"], "carried: the rail and the read bag, not the stone in its rock: %s" % str(carried))
	var twins: Array = []
	var rolled: int = 0
	var raw_seen: int = 0
	var drifted: int = 0
	var others_moved: int = 0
	for trial in range(240):
		var seed_value: int = 3100 + trial
		var boss: bool = trial % 3 == 0
		var plain_run: Dictionary = DeepDescent.new_run(config(seed_value, true))
		var dressed: Dictionary = DeepDescent.new_run(config(seed_value, true))
		dress.call(DeepDescent.player(dressed, "a"))
		for run in [plain_run, dressed]:
			run.depth = DeepDescent.bottom_of(run) if boss else 8
			DeepDescent._offer_hoard(run)
		for offered in dressed.hoard.a.offers:
			if DeepStone.is_geode(offered):
				continue
			rolled += 1
			if carried.has(str(offered.skill)):
				twins.append(str(offered.skill))
			if str(offered.skill) == raw_skill:
				raw_seen += 1
		if str(dressed.rng) != str(plain_run.rng):
			drifted += 1
		if str(dressed.hoard.b.offers.map(func(s: Dictionary) -> String: return str(s.skill) + str(s.carat))) != str(plain_run.hoard.b.offers.map(func(s: Dictionary) -> String: return str(s.skill) + str(s.carat))):
			others_moved += 1
	check(rolled > 600 and twins.is_empty(), "no Warden's or boss's pedestal holds a gem the player carries (%d of %d: %s)" % [twins.size(), rolled, str(twins.slice(0, 6))])
	check(raw_seen > 0, "a skill held only in its rock still comes out of a hoard (%s, %d times)" % [raw_skill, raw_seen])
	check(drifted == 0, "the hoard takes as many draws either way: the stream ends in the same place (%d of 240 drifted)" % drifted)
	check(others_moved == 0, "and the next player's pedestals are what they were (%d of 240 changed)" % others_moved)
	## Every opal but one carried: an opal pedestal holds that one. Every opal carried, and every
	## gem the rock gives: the hoard falls back to today's roll rather than offering nothing.
	var opals: Array = DeepForge.opal_pool()
	var spare: String = str(opals[opals.size() - 1])
	var opal_twins: int = 0
	var opal_seen: int = 0
	for trial in range(200):
		var run: Dictionary = DeepDescent.new_run(config(5200 + trial, true))
		run.depth = 8
		var unit: Dictionary = DeepDescent.player(run, "a")
		for key in opals:
			if str(key) != spare:
				unit.haul.append(stone(str(key), 3, 4, 3, "bag_" + str(key).to_lower()))
		DeepDescent._offer_hoard(run)
		var middle: Dictionary = run.hoard.a.offers[1]
		if DeepStone.is_opal(middle):
			opal_seen += 1
			if str(middle.skill) != spare:
				opal_twins += 1
	check(opal_seen > 0 and opal_twins == 0, "with every opal but %s carried, the opal pedestal holds %s (%d opal piles, %d twins)" % [spare, spare, opal_seen, opal_twins])
	var full: Dictionary = DeepDescent.new_run(config(5300, true))
	full.depth = 8
	var hoarder: Dictionary = DeepDescent.player(full, "a")
	for key in DeepForge.skill_pool(mine) + opals:
		hoarder.haul.append(stone(str(key), 3, 4, 3, "all_" + str(key).to_lower()))
	DeepDescent._offer_hoard(full)
	check(full.hoard.a.offers.size() == 3 and full.hoard.a.offers.all(func(s: Dictionary) -> bool: return not str(s.get("skill", "")).is_empty()),
		"with every gem the rock gives carried, the hoard still lays out three stones")
	## The Grubstake's stone: a Read Stone, a Fragile Find and the Pick of Three's three.
	var stake_twins: Array = []
	var staked: int = 0
	for trial in range(120):
		var run: Dictionary = DeepDescent.new_run(config(6100 + trial, true))
		var unit: Dictionary = DeepDescent.player(run, "a")
		dress.call(unit)
		var rng := RandomNumberGenerator.new()
		rng.seed = 6100 + trial
		var bag: Array = unit.haul.duplicate()
		for key in ["RAW_STONE", "FRAGILE_STONE"]:
			unit.haul = bag.duplicate()
			var made: Dictionary = DeepBoons.apply(run, unit, {"id": "t", "kind": "stone", "boons": [key], "needs": [], "picks": [], "pick_kind": ""}, {}, rng)
			for s in made.get("made", []):
				staked += 1
				if carried.has(str(s.skill)):
					stake_twins.append(key + ":" + str(s.skill))
		unit.haul = bag.duplicate()
		var pick: Dictionary = DeepBoons._make_offer(run, unit, "stone", ["PICK_STONE"], rng)
		for s in pick.picks:
			staked += 1
			if carried.has(str(s.skill)):
				stake_twins.append("PICK:" + str(s.skill))
	check(staked > 500 and stake_twins.is_empty(), "no Grubstake stone is a gem the player carries (%d of %d: %s)" % [stake_twins.size(), staked, str(stake_twins.slice(0, 6))])

func _test_hoard_geode() -> void:
	## The mine's last Warden trades its plainest pedestal for a Geode: sealed, carried up, and
	## cracked at the workshop for the loupe's fee.
	var boss: Dictionary = DeepDescent.new_run(config(616, true))
	boss.depth = DeepDescent.bottom_of(boss)
	check(DeepDescent.is_third_warden(boss, int(boss.depth)) and not DeepDescent.is_third_warden(boss, 8), "the third Warden is the mine's boss")
	DeepDescent._offer_hoard(boss)
	var offers: Array = boss.hoard.a.offers
	check(offers.size() == 3 and offers.filter(func(s: Dictionary) -> bool: return DeepStone.is_geode(s)).size() == 1 and DeepStone.is_geode(offers[2]), "the boss's hoard has one Geode, on the last pedestal")
	check(not DeepStone.is_geode(offers[0]) and not DeepStone.is_geode(offers[1]), "the opal's pedestal and the first keep their stones")
	var geode: Dictionary = offers[2]
	check(not bool(geode.appraised) and not bool(geode.inclusions_revealed) and str(geode.geode.mine) == "QUARRY" and str(geode.geode.id) == str(geode.id), "it is sealed, from the mine the party is in")
	var carats: Dictionary = DeepEconomy.geode_odds(geode.geode)
	check(int(geode.carat) >= int(carats.carat[0]) and int(geode.carat) <= int(carats.carat[1]), "and holds a stone of the weight its kind promises: %d ct" % int(geode.carat))
	var early: Dictionary = DeepDescent.new_run(config(617, true))
	early.depth = 8
	DeepDescent._offer_hoard(early)
	check(early.hoard.a.offers.all(func(s: Dictionary) -> bool: return not DeepStone.is_geode(s)), "a Warden before the last offers no Geode")
	check(cmd(boss, "a", "pick_hoard", {"stone_id": str(geode.id)}).ok and DeepDescent.player(boss, "a").haul.any(func(s: Dictionary) -> bool: return DeepStone.is_geode(s)), "the Geode can be taken, and rides in the haul")
	var unit: Dictionary = DeepDescent.player(boss, "a")
	check(DeepDescent.coming_home(boss, unit).any(func(s: Dictionary) -> bool: return DeepStone.is_geode(s)), "and comes home with the rest")
	check(not cmd(boss, "a", "socket", {"stone_id": str(geode.id), "index": 0}).ok, "it cannot be set in a socket down there")
	check(not cmd(boss, "a", "appraise", {"stone_id": str(geode.id)}).ok, "nor read at a lens")
	## Home: it waits on the tray sealed, and is cracked for the fee.
	var profile: Dictionary = DeepProfile.new_profile("Geoda")
	profile.gold = 1000
	var result: Dictionary = {"mine": "QUARRY", "outcome": "extracted", "depth": 3, "players": {"a": {"home": [geode.duplicate(true)]}}, "mines": [{"mine": "QUARRY", "deepest": 3, "wardens": [], "boss": false}]}
	DeepProfile.apply_result(profile, result, "a")
	check(profile.tray.size() == 1 and DeepStone.is_geode(profile.tray[0]), "on the tray it is still sealed")
	var sealed: Dictionary = profile.tray[0]
	var fee: int = DeepProfile.appraisal_fee(sealed)
	check(fee >= 12 and DeepStone.rough_value(sealed) > 0, "cracking has a fee, and selling it unopened a price: %d and %d" % [fee, DeepStone.rough_value(sealed)])
	var skill: String = str(sealed.skill)
	check(DeepProfile.appraise(profile, sealed) and int(profile.gold) == 1000 - fee, "cracking it takes the fee")
	check(not DeepStone.is_geode(sealed) and bool(sealed.appraised) and str(sealed.skill) == skill and int(profile.records.get("geodes", 0)) == 1, "the stone inside is an ordinary read stone, and the crack is counted")
	check(profile.seen.has(skill), "and its skill is seen")
	var other: Dictionary = DeepEconomy.roll_run_geode(DeepRng.streams(5).stones, "QUARRY", {}, "ge_x")
	profile.tray.append(other)
	var seen_before: int = profile.seen.size()
	var sold: Dictionary = DeepProfile.decide_tray(profile, "ge_x", false)
	check(bool(sold.ok) and int(sold.paid) == DeepStone.rough_value(other) and profile.seen.size() == seen_before, "an unopened Geode sells for its rough price and teaches nothing")

func _test_salvage() -> void:
	var state: Dictionary = DeepDescent.new_run(config(505, false))
	for unit in state.players:
		unit.hp = 1
		for _i in range(5):
			unit.haul.append(DeepForge.roll_stone(DeepRng.streams(_i).stones, DeepContent.mine("QUARRY"), 5, 0, {}, "%s_h%d" % [unit.id, _i]))
	var guard: int = 0
	while str(state.phase) != "salvage" and str(state.phase) != "over" and guard < 200:
		guard += 1
		if str(state.phase) == "tunnels":
			for candidate in state.offers:
				if str(candidate.kind) in ["fight", "elite"]:
					for unit in state.players:
						cmd(state, str(unit.id), "vote_tunnel", {"offer": candidate.id})
					break
			if str(state.phase) == "tunnels":
				_advance_once(state)
		else:
			_advance_once(state)
	check(state.phase == "salvage", "a party at one HP falls (phase %s)" % str(state.phase))
	var rolls: Array = state.salvage.a.rolls
	check(rolls.size() >= 5, "every haul stone was rolled (%d)" % rolls.size())
	var kept: int = 0
	for roll in rolls:
		check(int(roll.roll) >= 1 and int(roll.roll) <= int(roll.sides), "a salvage roll is on its die")
		check(bool(roll.kept) == (int(roll.roll) == int(roll.sides)), "only the top face keeps a stone")
		if roll.kept:
			kept += 1
	check(DeepDescent.player(state, "a").haul.size() == kept, "the haul is what survived")
	check(not cmd(state, "a", "vote_tunnel", {"offer": "t0"}).ok, "nothing but acknowledging is allowed")
	cmd(state, "a", "ready")
	check(state.phase == "salvage", "both must acknowledge")
	cmd(state, "b", "ready")
	check(state.phase == "over" and state.outcome == "fallen", "and then the run is over: fallen")
	## What the run taught outlives the run. Every gem read down there — the ones set in the
	## rail and the ones the salvage die took away — is in the vault's record of what the
	## player has laid eyes on, so a wipe still fills in the page for a gem they once held.
	var lost: Array = []
	for roll in rolls:
		if not bool(roll.kept) and bool(roll.stone.get("appraised", false)):
			lost.append(str(roll.stone.skill))
	var railed: Array = []
	for item in DeepDescent.player(state, "a").rail:
		if item is Dictionary and bool(item.get("appraised", false)):
			railed.append(str(item.skill))
	check(not railed.is_empty(), "the fallen party went down with gems in the rail")
	var results: Dictionary = DeepDescent.results(state)
	var seen: Array = results.players.a.get("seen", [])
	for skill in railed + lost:
		check(seen.has(skill), "%s was read this run and the run says so" % skill)
	var profile: Dictionary = DeepProfile.new_profile("Fallen")
	profile.vault.clear()
	profile.seen.clear()
	DeepProfile.apply_result(profile, results, "a")
	for skill in railed + lost:
		check(profile.seen.has(skill) and not profile.vault.has(skill), "%s reaches the vault as seen, not as owned, after a loss" % skill)

func _test_profile() -> void:
	var profile: Dictionary = DeepProfile.new_profile("Ada")
	check(profile.vault.has("STRIKE") and profile.vault.has("GUARD") and profile.vault.has("MEND"), "a new profile owns three starter stones")
	check(profile.characters.ARDOR.unlocked and not profile.characters.FLORIN.unlocked and profile.current_character == "ARDOR", "only Ardor is unlocked, and chosen")
	check(profile.bowl.size() == 5, "the bowl holds Ardor's five dice")
	var loadout: Dictionary = DeepProfile.loadout(profile, "ARDOR")
	check(loadout.rail.size() == DeepContent.character("ARDOR").sockets.size() and loadout.rail[0].skill == "STRIKE" and loadout.rail[1].skill == "GUARD" and loadout.rail[2].skill == "MEND" and loadout.rail[3] == null and loadout.dice.size() == 5, "the loadout is stones and dice ready for a run")
	var ardor_dice: Array = DeepContent.character("ARDOR").get("dice", [])
	check(loadout.dice.map(func(d: Dictionary) -> String: return str(d.shape)) == ardor_dice, "and the dice are Ardor's own: %s" % str(loadout.dice.map(func(d: Dictionary) -> String: return str(d.shape))))
	check(DeepProfile.set_rail(profile, "ARDOR", 3, "STRIKE") != "" and profile.characters.ARDOR.rail[0] == "STRIKE" and profile.characters.ARDOR.rail[3] == null, "the fourth socket is only filled in the mine")
	check(DeepProfile.set_rail(profile, "ARDOR", 1, "MEND") != "", "a Green stone does not fit the Blue socket")
	check(DeepProfile.set_rail(profile, "ARDOR", 2, null) == "" and DeepProfile.set_rail(profile, "ARDOR", 2, "MEND") == "", "a stone comes out and goes back in")
	check(DeepProfile.set_rail(profile, "FLORIN", 0, "STRIKE") != "", "a locked character refuses")
	check(DeepProfile.next_locked_character(profile) == "VESPER", "Vesper is the next unlock")
	var better: Dictionary = DeepStone.make("STRIKE", 9, 3, 4, [], {"source": "test"}, "better")
	var kept: Dictionary = DeepProfile.keep(profile, better)
	check(kept.replaced.carat == 2 and profile.gold == 0 and not kept.has("paid") and profile.vault.STRIKE.carat == 9, "keeping a second Strike replaces the first, for no gold")
	check(profile.records.best.stone.id == "better", "the best stone is remembered")
	var grid: Array = DeepProfile.vault_grid(profile)
	check(grid.size() == DeepContent.section("skills").size() - DeepContent.transcendents().size(), "the grid lists every skill but the Transcendents nobody has made")
	check(grid.filter(func(g: Dictionary) -> bool: return str(g.state) == "owned").size() == 3, "three owned")
	## A loadout fills only the first few sockets; the rest are filled in the mine.
	DeepProfile.keep(profile, DeepStone.make("CLEAVE", 4, 2, 2, [], {"source": "test"}, "cleave1"))
	check(DeepProfile.starting_rail_cap() == 3, "a loadout fills three sockets by default")
	check(DeepProfile.fillable_socket(profile, "ARDOR", 2) and not DeepProfile.fillable_socket(profile, "ARDOR", 3), "the third socket is the last one open")
	check(DeepProfile.set_rail(profile, "ARDOR", 3, "CLEAVE") != "" and DeepProfile.set_rail(profile, "ARDOR", 4, "CLEAVE") != "", "a stone is refused in a socket only the mine fills")
	check(DeepProfile.set_rail(profile, "ARDOR", 0, "CLEAVE") == "" and profile.characters.ARDOR.rail[0] == "CLEAVE", "a stone set over another replaces it")
	check(DeepProfile.set_rail(profile, "ARDOR", 0, "STRIKE") == "", "and Strike goes back")
	## An old save that set a stone past the third socket: it moves to an empty one it fits.
	profile.characters.ARDOR.rail = [null, "GUARD", "MEND", "STRIKE", null]
	var tidied: Array = ["STRIKE", "GUARD", "MEND"]
	while tidied.size() < DeepContent.character("ARDOR").sockets.size():
		tidied.append(null)
	check(DeepProfile.tidy(profile) and profile.characters.ARDOR.rail == tidied, "a stone in a mine socket moves into the loadout: %s" % str(profile.characters.ARDOR.rail))
	check(not DeepProfile.tidy(profile), "and a tidy rail is left as it is")
	var result: Dictionary = {"run_id": "r1", "mine": "QUARRY", "outcome": "extracted", "depth": 8, "deepest": 8, "wardens": [8], "mines": [{"mine": "QUARRY", "deepest": 8, "wardens": [8], "boss": false}],
		"players": {"a": {"haul": [DeepStone.make("VENOM", 4, 2, 2, ["SILK"], {}, "v1"), DeepStone.make("STRIKE", 1, 0, 3, [], {}, "s1")], "dice": [DeepDice.make("D20", "d20x")], "stats": {}, "rail": []}}}
	var applied: Dictionary = DeepProfile.apply_result(profile, result, "a")
	check(profile.tray.size() == 2 and profile.bowl.size() == 6, "two stones wait in the tray and a die joins the bowl (%d)" % profile.bowl.size())
	check(profile.mines.QUARRY.deepest == 8 and profile.mines.QUARRY.wardens == [8] and profile.records.runs == 1 and profile.records.extractions == 1, "records are written")
	check(applied.unlocked.is_empty() and not profile.characters.VESPER.unlocked and not profile.mines.SEEPS.unlocked, "the Quarry's Wardens unlock nobody, and its boss still stands: %s" % str(applied.unlocked))
	## A party that beat the Quarry's boss, pushed on into the Seeps and fell there: the Seeps
	## opens, though nobody rode up. A boss kill brings no delver (docs/SHARDS.md): Vesper sleeps
	## until her stone is whole and she is woken.
	var pushed: Dictionary = {"run_id": "r2", "mine": "SEEPS", "from_mine": "QUARRY", "outcome": "fallen", "depth": 9, "deepest": 9, "wardens": [8],
		"mines": [{"mine": "QUARRY", "deepest": 16, "wardens": [8, 12, 16], "boss": true}, {"mine": "SEEPS", "deepest": 9, "wardens": [8], "boss": false}],
		"players": {"a": {"haul": [], "dice": [], "stats": {}, "rail": []}}}
	applied = DeepProfile.apply_result(profile, pushed, "a")
	check(applied.unlocked.size() == 1 and applied.unlocked[0].get("mine", "") == "SEEPS" and not profile.characters.VESPER.unlocked, "the Quarry's boss opens the Seeps and brings nobody: %s" % str(applied.unlocked))
	check(profile.mines.QUARRY.boss and profile.mines.QUARRY.wardens == [8, 12, 16] and profile.mines.SEEPS.unlocked and profile.mines.SEEPS.deepest == 9,
		"both mines are written down")
	check(profile.bowl.size() == 6 and profile.records.runs == 2 and profile.records.falls == 1, "no new dice in the bowl (%d)" % profile.bowl.size())
	check(not DeepProfile.unlocked_mines(profile).has("GLASS_VEINS") and DeepProfile.unlocked_mines(profile).has("SEEPS"), "the Glass Veins stay sealed")
	## Vesper's stone made whole and woken: she joins as a delver always has.
	for source in DeepProfile.SHARD_SOURCES:
		DeepProfile.grant_shard(profile, "VESPER", source)
	check(DeepProfile.wake(profile, "VESPER") and profile.characters.VESPER.unlocked and profile.bowl.size() == 11, "woken, Vesper's five dice join the bowl (%d)" % profile.bowl.size())
	check(DeepProfile.open_sockets(profile, "VESPER") == 3 and not DeepProfile.fillable_socket(profile, "VESPER", 3),
		"a deeper mine open changes nothing: a lapidary fills only the sockets they have opened, in any mine")
	check(DeepProfile.loadout(profile, "VESPER").rail.slice(3).all(func(s: Variant) -> bool: return s == null), "and the rest go down empty")
	## The boss's fall is granted on the spot (view/app.gd): the run coming home finds it done
	## and says nothing twice.
	var early: Dictionary = DeepProfile.new_profile("Early")
	var granted: Array = DeepProfile.grant_conquest(early, "QUARRY", 0)
	check(granted.size() == 1 and str(granted[0].get("mine", "")) == "SEEPS" and not early.characters.VESPER.unlocked and early.mines.QUARRY.boss,
		"the Quarry's boss opens the Seeps the moment it falls: %s" % str(granted))
	check(DeepProfile.grant_conquest(early, "QUARRY", 0).is_empty(), "and only once")
	var came_home: Dictionary = DeepProfile.apply_result(early, pushed, "a")
	check(came_home.unlocked.is_empty() and not came_home.purses.is_empty(), "the run coming home grants nothing twice, and still pays the purse: %s" % str(came_home.unlocked))
	## Vesper's two Red sockets: a stone moves between them, and swaps with one already there.
	## She joined with them set from the vault; they start empty here.
	DeepProfile.set_rail(profile, "VESPER", 0, null)
	DeepProfile.set_rail(profile, "VESPER", 1, null)
	check(DeepProfile.set_rail(profile, "VESPER", 0, "STRIKE") == "" and DeepProfile.set_rail(profile, "VESPER", 1, "STRIKE") == "" and profile.characters.VESPER.rail.slice(0, 2) == [null, "STRIKE"], "moving a stone empties its old socket")
	check(DeepProfile.set_rail(profile, "VESPER", 0, "CLEAVE") == "" and DeepProfile.set_rail(profile, "VESPER", 0, "STRIKE") == "" and profile.characters.VESPER.rail.slice(0, 2) == ["STRIKE", "CLEAVE"], "a stone moved onto another swaps them: %s" % str(profile.characters.VESPER.rail))
	## Dice are never swapped: whatever an old save put in a slot, the loadout rolls their own.
	profile.characters.VESPER.dice[0] = "d20x"
	check(DeepProfile.loadout(profile, "VESPER").dice.map(func(d: Dictionary) -> String: return str(d.shape)) == DeepContent.character("VESPER").get("dice", []), "a lapidary always goes down with their own dice")
	## An old profile that wore settings comes across with its unlocks counted.
	var old: Dictionary = {"schema": 1, "id": "pfold", "name": "Old", "gold": 5, "vault": profile.vault.duplicate(true), "seen": [], "bowl": [], "mines": {}, "tray": [],
		"settings": {"SIGNET": {"unlocked": true, "rail": [], "dice": []}, "GAUNTLET": {"unlocked": true, "rail": [], "dice": []}, "CHAIN": {"unlocked": false}}, "current_setting": "GAUNTLET",
		"records": {"runs": 0, "extractions": 0, "falls": 0, "conquests": 0, "stones_kept": 0, "best": {}}, "history": [], "next_id": 1}
	var moved: Dictionary = DeepProfile.migrate(old)
	check(not moved.has("settings") and moved.current_character == "ARDOR" and moved.characters.ARDOR.unlocked and moved.characters.VESPER.unlocked and not moved.characters.CADENCE.unlocked, "one earned setting becomes one earned character")
	check(moved.characters.ARDOR.rail[0] == "STRIKE" and moved.bowl.size() == 10, "the vault is set into Ardor's rail and both characters' dice fill the bowl (%d)" % moved.bowl.size())
	var gold_before: int = profile.gold
	var decided: Dictionary = DeepProfile.decide_tray(profile, "s1", true)
	check(decided.ok and decided.kept and decided.replaced.id == "better" and profile.vault.STRIKE.id == "s1", "the player may keep a worse stone; the better one is let go")
	check(profile.gold == gold_before and int(decided.paid) == 0, "and pays nothing")
	## A stone nobody has read is nobody's first: sold rough it goes to a buyer for its size
	## class and teaches the vault nothing, or the vault would be handing out free appraisals.
	var rough_gold: int = int(profile.gold)
	var unread: Dictionary = DeepProfile.decide_tray(profile, "v1", false)
	check(unread.ok and not unread.kept and not profile.vault.has("VENOM") and not profile.seen.has("VENOM"), "an unappraised stone sells rough rather than being forced into the vault")
	check(int(profile.gold) == rough_gold + DeepStone.rough_value(DeepStone.make("VENOM", 4, 2, 2, ["SILK"], {}, "v1")), "and a buyer pays the size class for it")
	## The first stone of a skill, once read, is never sold: asked to sell it, the vault takes it anyway.
	var known: Dictionary = DeepStone.make("VENOM", 4, 2, 2, ["SILK"], {}, "v1b")
	known.appraised = true
	profile.tray.append(known)
	var first: Dictionary = DeepProfile.decide_tray(profile, "v1b", false)
	check(first.ok and first.kept and bool(first.get("forced", false)) and profile.tray.is_empty() and profile.vault.has("VENOM"), "the first stone of a skill is kept whatever is asked")
	## One whose skill is already in the vault can go to a buyer.
	var second: Dictionary = DeepStone.make("VENOM", 1, 0, 3, [], {}, "v2")
	second.appraised = true
	profile.tray.append(second)
	var gold_then: int = int(profile.gold)
	var sold: Dictionary = DeepProfile.decide_tray(profile, "v2", false)
	check(sold.ok and not sold.kept and profile.tray.is_empty() and int(profile.gold) > gold_then and str(profile.vault.VENOM.id) == "v1b", "a second stone of a skill may be sold")
	check(not DeepProfile.decide_tray(profile, "zzz", true).ok, "an unknown tray stone is refused")


func _test_absent() -> void:
	## A player who drops while the rest of the party is already waiting on them must not hold
	## it at the gate: `settle_absent` opens the gate for the ones still there, and only then.
	var setup: Dictionary = config(91, false)
	setup.boons = true
	var state: Dictionary = DeepDescent.new_run(setup)
	check(DeepDescent.settle_absent(state).is_empty() and state.phase == "grubstake", "nothing moves while everyone present still has to act")
	var offer: Dictionary = state.grubstake.offers.a[0]
	var took: Dictionary = cmd(state, "a", "stake", {"offer": offer.id, "payload": {"pick": 0} if offer.needs.has("pick") else {}})
	check(took.ok and state.phase == "grubstake", "one stake waits for the other: %s" % str(took.get("error", "")))
	check(DeepDescent.settle_absent(state).is_empty() and state.phase == "grubstake", "and still waits while the other is there")
	var charted_from: String = str(state.rng.tunnels.state)
	DeepDescent.set_connected(state, "b", false)
	var moved: Dictionary = DeepDescent.settle_absent(state)
	check(str(moved.get("kind", "")) == "moved_on" and state.phase == "tunnels", "the shaft head lets the party go without a player who dropped (%s)" % state.phase)
	check(str(state.rng.tunnels.state) != charted_from, "charting the first stretch is saved in the tunnels stream, not drawn again later")
	## The same at the mouths of the tunnels.
	DeepDescent.set_connected(state, "b", true)
	check(cmd(state, "a", "vote_tunnel", {"offer": state.offers[0].id}).ok and int(state.depth) == 0, "a vote waits for the other")
	DeepDescent.set_connected(state, "b", false)
	moved = DeepDescent.settle_absent(state)
	check(moved.has("entered") and int(state.depth) == 1, "the vote carries without a player who dropped")
	## Coming back, they are told what went on while they were away.
	var b_unit: Dictionary = DeepDescent.player(state, "b")
	var hurt: Dictionary = DeepBattle.player(DeepDescent.battle(state), "b") if DeepDescent.in_battle(state) else b_unit
	hurt.hp = int(hurt.hp) - 5
	DeepDescent.set_connected(state, "b", true)
	var back: Dictionary = b_unit.get("back", {})
	check(int(back.get("floors", -1)) == 1 and int(back.get("taken", -1)) == 5 and not b_unit.has("away"), "the one coming back hears the party went a floor down and they lost 5 (%s)" % str(back))
	DeepDescent.set_connected(state, "b", false)
	check(not b_unit.has("back") and b_unit.has("away"), "and it is forgotten when they go again")
	## And at the reckoning after a wipe.
	DeepDescent.set_connected(state, "b", true)
	check(cmd(state, "a", "abandon").ok and state.phase == "salvage", "the dig is given up")
	check(cmd(state, "a", "ready").ok and state.phase == "salvage", "one reckoning read waits for the other")
	DeepDescent.set_connected(state, "b", false)
	moved = DeepDescent.settle_absent(state)
	check(state.phase == "over" and str(moved.get("finished", "")) == "fallen", "the run ends without a player who dropped (%s)" % state.phase)
	## A real wipe leaves everyone down, and the reckoning still waits only on whoever is there.
	var wiped: Dictionary = DeepDescent.new_run(config(92, false))
	check(cmd(wiped, "a", "abandon").ok, "a second dig is given up")
	for unit in wiped.players:
		unit.downed = true
	check(cmd(wiped, "a", "ready").ok and wiped.phase == "salvage", "with everyone down, one reckoning read waits for the other")
	DeepDescent.set_connected(wiped, "b", false)
	DeepDescent.settle_absent(wiped)
	check(wiped.phase == "over", "and the run ends without the one who dropped, everyone down or not (%s)" % wiped.phase)

func _test_twins() -> void:
	## Swap keeps the newcomer where the held stone stood, toss keeps the held one; the one let
	## go is thrown away, or sold at a stall. A twin is never fused (owner, December 9, 2026).
	## A twin of a stone in the bag is a twin all the same.
	var state: Dictionary = DeepDescent.new_run(config(65, false))
	var a: Dictionary = DeepDescent.player(state, "a")
	var better: Dictionary = stone("GUARD", 6, 3, 3, "g2")
	a.haul.append(better)
	var noticed: Dictionary = cmd(state, "a", "socket", {"stone_id": "a_mend", "index": 3})
	check(noticed.ok and str(a.get("twin", {}).get("stone", "")) == "g2", "a twin is noticed after any command")
	check(not noticed.event.twins[0].has("fee"), "and the question names no fee: there is nothing to pay for")
	check(not cmd(state, "a", "twin", {"choice": "keep"}).ok, "a twin is swapped or tossed: nothing else")
	a.ore = 500
	var fuse_try: Dictionary = cmd(state, "a", "twin", {"choice": "fuse"})
	check(not fuse_try.ok and int(a.ore) == 500 and str(a.get("twin", {}).get("stone", "")) == "g2", "a twin is never fused, pyrite or not: %s" % str(fuse_try.get("error", "")))
	var ore_before: int = int(a.ore)
	var swapped: Dictionary = cmd(state, "a", "twin", {"choice": "swap"})
	check(swapped.ok and a.rail[1] is Dictionary and str(a.rail[1].id) == "g2" and not DeepStone.rail_stones(a).any(func(s: Dictionary) -> bool: return str(s.id) == "a_guard") and not a.haul.any(func(s: Dictionary) -> bool: return str(s.id) == "a_guard"),
		"swapped, the newcomer takes the socket and the held stone is gone")
	check(int(a.ore) == ore_before and not swapped.event.has("sold") and str(swapped.event.get("dropped", "")) == "a_guard", "away from a stall the held one is thrown away, for nothing")
	## At a stall the one let go goes on the scales instead.
	var third: Dictionary = stone("GUARD", 6, 1, 3, "g3")
	a.haul.append(third)
	cmd(state, "a", "socket", {"stone_id": "a_mend", "index": 2})
	check(str(a.get("twin", {}).get("stone", "")) == "g3" and str(a.twin.other) == "g2", "the next twin is asked about once the first is settled")
	var phase_was: String = str(state.phase)
	var chamber_was: Variant = state.get("chamber", {})
	state.phase = "chamber"
	state.chamber = {"kind": "merchant", "depth": 3, "settled": false}
	var price: int = DeepDescent.sale_price(state, third)
	check(price > 0 and DeepDescent.twin_sale(state, a, third) == price, "at a stall a twin let go fetches what the scales pay (%d)" % price)
	ore_before = int(a.ore)
	var sold: Dictionary = cmd(state, "a", "twin", {"choice": "toss"})
	check(sold.ok and str(a.rail[1].id) == "g2" and not a.haul.any(func(s: Dictionary) -> bool: return str(s.id) == "g3") and int(a.ore) == ore_before + price and int(sold.event.get("sold", 0)) == price,
		"tossed at a stall, the newcomer is sold and the held one stays: %s" % str(sold.get("error", "")))
	## A copy of a vault stone is never sold (that would spend the vault's own), nor a fragile one.
	var copy_twin: Dictionary = stone("STRIKE", 9, 4, 3, "s2")
	a.haul.append(copy_twin)
	DeepDescent.check_twins(state, a)
	check(str(a.get("twin", {}).get("other", "")) == "a_strike" and DeepDescent.twin_sale(state, a, a.rail[0]) == 0, "the held copy of a vault stone fetches nothing")
	ore_before = int(a.ore)
	var lent_out: Dictionary = cmd(state, "a", "twin", {"choice": "swap"})
	check(lent_out.ok and int(a.ore) == ore_before and not a.get("vault_spent", []).has("STRIKE"), "swapped at a stall, a vault copy is let go for nothing and the vault keeps its stone")
	var fragile_twin: Dictionary = stone("STRIKE", 3, 1, 3, "s3")
	fragile_twin.fragile = true
	check(DeepDescent.twin_sale(state, a, fragile_twin) == 0, "a fragile twin is never sold")
	state.chamber.settled = true
	check(DeepDescent.twin_sale(state, a, a.rail[0]) == 0, "nor anything once the stall has packed up")
	state.phase = phase_was
	state.chamber = chamber_was
	## Two read stones of one skill in the bag are twins too; a raw one keeps its secret.
	var bagged: Dictionary = stone("CRUSH", 4, 2, 3, "c1")
	var bagged_twin: Dictionary = stone("CRUSH", 5, 2, 3, "c2")
	var raw: Dictionary = stone("CRUSH", 9, 4, 3, "c3")
	raw.appraised = false
	a.haul.append_array([bagged, bagged_twin, raw])
	cmd(state, "a", "socket", {"stone_id": "a_mend", "index": 3})
	check(str(a.get("twin", {}).get("stone", "")) == "c2" and str(a.twin.other) == "c1", "the later of two read stones in the bag is the twin; the raw one is not asked about: %s" % str(a.get("twin", {})))
	check(cmd(state, "a", "twin", {"choice": "toss"}).ok and a.get("twin", {}).is_empty(), "and it is settled like any other")

func _test_loadout_luck() -> void:
	## Travelling light or heavy: luck on every stone the mine gives a player, by how many
	## stones they brought against three.
	check(DeepDescent.loadout_luck(3) == 0.0 and DeepDescent.loadout_luck(0) == 6.0 and DeepDescent.loadout_luck(1) == 4.0 and DeepDescent.loadout_luck(6) == -6.0, "two luck a stone away from three, either way")
	var light: Dictionary = config(66, false)
	light.players[0].rail = [stone("STRIKE", 3, 4, 3, "a_strike")]
	light.players[1].rail = [stone("CLEAVE", 3, 4, 3, "b_cleave"), stone("CRUSH", 3, 4, 3, "b_crush"), stone("BARRAGE", 3, 4, 3, "b_barrage"), stone("STRIKE", 3, 4, 3, "b_strike"), stone("GUARD", 3, 4, 3, "b_guard")]
	light.players[1].sockets = 6
	var state: Dictionary = DeepDescent.new_run(light)
	var a: Dictionary = state.players[0]
	var b: Dictionary = state.players[1]
	check(int(a.loadout_stones) == 1 and float(a.loadout_luck) == 4.0 and int(b.loadout_stones) == 5 and float(b.loadout_luck) == -4.0, "each player's loadout luck is their own: %s, %s" % [str(a.loadout_luck), str(b.loadout_luck)])
	## A locked socket never counts (owner, November 17, 2026): a stone past the open sockets
	## does not go down and costs no luck.
	var locked: Dictionary = config(66, false)
	locked.players[0].rail = [stone("STRIKE", 3, 4, 3, "a_strike"), stone("CLEAVE", 3, 4, 3, "a_cleave"), stone("CRUSH", 3, 4, 3, "a_crush"), stone("GUARD", 3, 4, 3, "a_guard"), stone("BARRAGE", 3, 4, 3, "a_barrage")]
	locked.players[0].sockets = 3
	var held: Dictionary = DeepDescent.new_run(locked).players[0]
	check(int(held.loadout_stones) == 3 and float(held.loadout_luck) == 0.0, "stones past the open sockets cost no luck: %d, %s" % [int(held.loadout_stones), str(held.loadout_luck)])
	state.depth = 5
	var streams: Dictionary = DeepDescent.streams_of(state)
	var expected_rng: RandomNumberGenerator = DeepRng.restore(state.rng).stones
	var found: Dictionary = DeepDescent._find_stone(state, a, streams, 3, "vein")
	var expected: Dictionary = DeepForge.roll_stone(expected_rng, DeepDescent.mine_of(state), 5, 3.0 + 4.0, found.provenance, str(found.id))
	check(JSON.stringify(found) == JSON.stringify(expected), "a find rolls with the finder's loadout luck on top")
	var heavy: Dictionary = DeepDescent._find_stone(state, b, streams, 3, "vein")
	expected = DeepForge.roll_stone(expected_rng, DeepDescent.mine_of(state), 5, 3.0 - 4.0, heavy.provenance, str(heavy.id))
	check(JSON.stringify(heavy) == JSON.stringify(expected), "and a heavy loadout takes luck off")

func deep_cfg(seed_value: int, mine: String) -> Dictionary:
	return config(seed_value, false).merged({"mine": mine, "boons": true}, true)

func quarry_plain(o: Dictionary) -> bool:
	## A card of the Quarry's own hand: nothing made better, no deep-start mark, and a deep card
	## only if the Quarry deals it (its `quarry`), its words then filled with what it holds.
	var deep_keys: Array = o.boons.filter(func(key: Variant) -> bool: return str(DeepContent.boon(str(key)).group) == "deep")
	if o.has("k") or o.has("upgraded") or o.has("deep"):
		return false
	if deep_keys.is_empty():
		return not o.has("texts")
	return deep_keys.all(func(key: Variant) -> bool: return str(DeepContent.boon(str(key)).get("quarry", "")) != "") and o.texts.size() == o.boons.size() \
		and o.texts.all(func(t: Variant) -> bool: return not str(t).contains("{"))

func stake_payload(offer: Dictionary) -> Dictionary:
	## A payload any card will take: the first stones a pouch allows, no swaps, the first pick.
	var needs: Array = offer.get("needs", [])
	if needs.has("picks"):
		return {"picks": range(int(offer.get("take", 1)))}
	if needs.has("swaps"):
		return {"swaps": {}}
	if needs.has("pick"):
		return {"pick": 0}
	return {}

func take_stake(state: Dictionary, who: String, index: int) -> Dictionary:
	var offer: Dictionary = state.grubstake.offers[who][index]
	return cmd(state, who, "stake", {"offer": str(offer.id), "payload": stake_payload(offer)})

func enter_room(state: Dictionary, kind: String, room: String = "") -> void:
	## Straight into a room of this kind, as a vote for its tunnel would.
	var streams: Dictionary = DeepDescent.streams_of(state)
	DeepDescent._enter(state, {"kind": kind, "id": room}, streams)
	state.rng = DeepRng.save(streams)

func _test_deep_start() -> void:
	## A deep start (November 2026, docs/DEEP_START.md): k mines skipped, read off the pack's order.
	var order: Array = DeepContent.mines_in_order()
	for at in range(order.size()):
		check(DeepDescent.mines_skipped(str(order[at])) == at, "%s skips %d mines" % [str(order[at]), at])
	check(DeepDescent.skipped_mines("WARRENS") == order.slice(0, 3), "the Warrens skip the three mines above them")
	## Deep starts are gone (December 2026, docs/RUN_SHAPE.md): every run starts at the Quarry,
	## and a run set down in a deeper mine (tests and bots only) plays that mine as a later place
	## in the run, `slot_from`, with no deep start: its shaft head is the Quarry's own hand, a
	## stone, a kit and terms, with only the deep cards the Quarry deals (December 7, 2026,
	## `_test_quarry_deep_cards`) and nothing made better.
	for mine in ["SEEPS", "GLASS_VEINS", "WARRENS", "RIFT"]:
		var slot: int = DeepDescent.run_mines() + 1 if mine == "RIFT" else 2
		for seed_value in range(6):
			var run: Dictionary = DeepDescent.new_run(deep_cfg(800 + seed_value, mine))
			check(not run.has("deep_start") and str(run.phase) == "grubstake" and DeepDescent.branching(run) and DeepDescent.run_slot(run) == slot,
				"%s: no deep start, played as place %d in the run (%d)" % [mine, slot, DeepDescent.run_slot(run)])
			for who in ["a", "b"]:
				var offers: Array = run.grubstake.offers[who]
				var plain: bool = offers.map(func(o: Dictionary) -> String: return str(o.kind)) == ["stone", "kit", "terms"]
				for o in offers:
					plain = plain and quarry_plain(o)
				check(plain,
					"%s seed %d %s: the Quarry's own stakes, no deep-start card, nothing made better: %s" % [mine, seed_value, who, str(offers.map(func(o: Dictionary) -> Array: return o.boons))])
		check(JSON.stringify(DeepDescent.new_run(deep_cfg(800, mine)).grubstake.offers) == JSON.stringify(DeepDescent.new_run(deep_cfg(800, mine)).grubstake.offers), "%s: the same seed, the same cards" % mine)
	var stronger: Array = DeepBoons.stronger_pool(DeepDescent.player(DeepDescent.new_run(deep_cfg(800, "WARRENS")), "a"))
	check(not stronger.has("STEADY_HANDS") and not stronger.has("SOFT_ROCK") and not stronger.any(func(key: Variant) -> bool: return str(DeepContent.boon(str(key)).group) in ["cost", "deep"])
		and ["REWARD_HP", "REWARD_CARATS", "REWARD_ORE", "REWARD_WILD", "REWARD_ALL", "STAKED", "HARDY", "HAMMERED", "RAW_STONE"].all(func(key: Variant) -> bool: return stronger.has(key)),
		"the better stake's pool: stones, kit and rewards, no costs, no Steady Hands, no Soft Rock: %s" % str(stronger))
	## The first mine's own grubstake: a stone, a kit and terms, nothing made better.
	var quarry: Dictionary = DeepDescent.new_run(config(800, false).merged({"boons": true}, true))
	check(not quarry.has("deep_start") and quarry.grubstake.offers.a.map(func(o: Dictionary) -> String: return str(o.kind)) == ["stone", "kit", "terms"]
		and quarry.grubstake.offers.a.all(func(o: Dictionary) -> bool: return quarry_plain(o)),
		"the Quarry's grubstake is a stone, a kit and terms")
	## The Quarry's stakes, better for every mine skipped; a cost stays what it was.
	var scaled: Callable = func(key: String, k: int) -> Dictionary: return DeepBoons.upgraded_effect(DeepContent.boon(key).effects[0], k)
	for k in range(1, 7):
		check(int(scaled.call("STAKED", k).amount) == 40 * (1 + k) and int(scaled.call("REWARD_ORE", k).amount) == 90 * (1 + k), "k %d: pyrite x%d" % [k, 1 + k])
		check(int(scaled.call("HARDY", k).amount) == 12 + 6 * k and int(scaled.call("REWARD_HP", k).amount) == 25 + 6 * k, "k %d: health +6%% a mine" % k)
		check(int(scaled.call("RAW_STONE", k).depth) == int(DeepContent.boon("RAW_STONE").effects[0].depth) + 2 * k and int(scaled.call("PICK_STONE", k).depth) == int(DeepContent.boon("PICK_STONE").effects[0].depth) + 2 * k, "k %d: a stone from two floors deeper a mine" % k)
		check(int(scaled.call("STAKE_CARAT", k).amount) == 2 + k and int(scaled.call("REWARD_CARATS", k).amount) == 4 + 2 * k, "k %d: carats half again a mine" % k)
		check(int(scaled.call("STAKE_CUT", k).amount) == 1 + k / 3 and int(scaled.call("REWARD_ALL", k).carat) == 1 + k / 2, "k %d: a Cut step every three mines, a carat every two" % k)
		check(int(scaled.call("HAMMERED", k).count) == mini(1 + k, 5) and int(scaled.call("REWARD_WILD", k).count) == mini(1 + int(ceil(float(k) / 2.0)), 5), "k %d: more charges" % k)
		check(int(scaled.call("STEADY_HANDS", k).until_depth) == 4 * (1 + k) and int(scaled.call("SOFT_ROCK", k).fights) == 3 + k, "k %d: the rerolls and the soft rock last longer" % k)
		for cost in ["COST_HP", "COST_WOUND", "COST_CHIPPED"]:
			check(scaled.call(cost, k) == DeepContent.boon(cost).effects[0], "k %d: %s costs what it always did" % [k, cost])
	var seeps: Dictionary = DeepDescent.new_run(deep_cfg(810, "SEEPS"))
	check(DeepBoons.stake_text(seeps, "STAKED", 2) == "120 pyrite in hand." and DeepBoons.stake_text(seeps, "HARDY", 3) == "+30% health for this run."
		and DeepBoons.stake_text(seeps, "STEADY_HANDS", 1) == "+1 reroll every turn down to depth 8."
		and DeepBoons.stake_text(seeps, "REWARD_ALL", 1) == "Every stone set on your rail gains 1 carat, a Cut step, and a Clarity step for this run."
		and DeepBoons.stake_text(seeps, "COST_WOUND", 4) == str(DeepContent.boon("COST_WOUND").text), "a better stake's words carry its numbers; a cost's are its own")
	check(DeepBoons.stake_text(seeps, "FRAGILE_STONE", 6).contains("depth %d" % int(DeepDescent.mine_of(seeps).depth)), "a Fragile Find never comes from deeper than the Seeps go (%d floors in its place)" % int(DeepDescent.mine_of(seeps).depth))
	## A better stake does what its words say.
	var sa: Dictionary = DeepDescent.player(seeps, "a")
	var rng: RandomNumberGenerator = DeepRng.streams(810).boons
	var ore_was: int = int(sa.ore)
	check(DeepBoons.apply(seeps, sa, DeepBoons._make_offer(seeps, sa, "kit", ["STAKED"], rng, 2).merged({"id": "x"}, true), {}, rng).ok and int(sa.ore) == ore_was + 120, "a better Staked two mines down pays 120")
	DeepBoons.apply(seeps, sa, DeepBoons._make_offer(seeps, sa, "kit", ["STEADY_HANDS"], rng, 2), {}, rng)
	check(int(sa.run_mods.extra_rerolls.until_depth) == 12, "and a better Steady Hands lasts to depth 12")
	## Every deep card's words are short, at every depth.
	var deep_runs: Array = []
	for k in range(1, 7):
		deep_runs.append(DeepDescent.new_run(deep_cfg(820 + k, str(order[k]))))
	for key in DeepBoons.pool("deep"):
		for k in range(1, 7):
			var run: Dictionary = deep_runs[k - 1]
			var card: Dictionary = DeepBoons._make_deep_offer(run, run.players[0], str(key), DeepRng.streams(820 + k).boons, k)
			## The Bag of Dice keeps the owner's own words, which run a little longer.
			var most: int = 80 if str(key) == "BAG_OF_DICE" else 60
			check(str(card.texts[0]).length() <= most and not str(card.texts[0]).contains("{"), "%s at k %d: '%s' (%d)" % [str(key), k, str(card.texts[0]), str(card.texts[0]).length()])
	## A Bag of Gems: 4 + k read stones of skills the player does not hold, take 1 + ceil(k/2).
	for k in [1, 3, 6]:
		var run: Dictionary = DeepDescent.new_run(deep_cfg(830 + k, str(order[k])))
		var a: Dictionary = DeepDescent.player(run, "a")
		a.haul.append(stone("VENOM", 3, 4, 3, "a_venom"))
		var luck: float = float(a.loadout_luck)
		var bag: Dictionary = DeepBoons._make_deep_offer(run, a, "BAG_OF_GEMS", DeepRng.streams(830 + k).boons, k)
		var skills: Array = bag.picks.map(func(s: Dictionary) -> String: return str(s.skill))
		var above: Array = DeepDescent.skipped_mines(str(order[k]))
		check(bag.picks.size() == 4 + k and int(bag.take) == 1 + int(ceil(float(k) / 2.0)) and skills.all(func(s: Variant) -> bool: return skills.count(s) == 1),
			"k %d: %d distinct stones, take %d" % [k, bag.picks.size(), int(bag.take)])
		check(not skills.any(func(s: Variant) -> bool: return str(s) in ["STRIKE", "GUARD", "MEND", "VENOM"]), "none of a skill the player holds: %s" % str(skills))
		check(bag.picks.all(func(s: Dictionary) -> bool: return (bool(s.appraised) and not DeepStone.is_fragile(s) and str(DeepContent.skill(str(s.skill)).color) != DeepContent.OPAL
			and str(s.provenance.source) == "deep_start" and above.has(str(s.provenance.mine)))), "every one read, sound, no opal, from a mine above")
		var take: int = int(bag.take)
		var rng_take: RandomNumberGenerator = DeepRng.streams(1).boons
		check(not DeepBoons.apply(run, a, bag, {"picks": range(take - 1)}, rng_take).ok and not DeepBoons.apply(run, a, bag, {"picks": range(take + 1)}, rng_take).ok, "fewer or more than %d is refused" % take)
		check(not DeepBoons.apply(run, a, bag, {"picks": [0, 0] + range(2, take)}, rng_take).ok, "and one stone twice")
		## Taken through the shaft head's command: they are finds, and the loadout's luck stays.
		bag.id = "stake0"
		run.grubstake.offers.a[0] = bag
		var found_was: int = int(a.stats.stones)
		var haul_was: int = a.haul.size()
		var took: Dictionary = cmd(run, "a", "stake", {"offer": "stake0", "payload": {"picks": range(take)}})
		check(took.ok and a.haul.size() == haul_was + take and took.event.made.size() == take and int(a.stats.stones) == found_was + take, "k %d: the %d taken go into the bag as finds" % [k, take])
		check(float(a.loadout_luck) == luck and int(a.loadout_stones) == 3 and bool(took.event.get("deep", false)) and int(took.event.k) == k, "and the loadout's luck is untouched")
	## A Bag of Dice: 2 + k dice like the player's own; swap any for any, the rest are gone.
	var dice_run: Dictionary = DeepDescent.new_run(deep_cfg(840, "WARRENS"))
	var da: Dictionary = DeepDescent.player(dice_run, "a")
	var bag_dice: Dictionary = DeepBoons._make_deep_offer(dice_run, da, "BAG_OF_DICE", DeepRng.streams(840).boons, 3)
	var own: Array = da.dice.map(func(d: Dictionary) -> String: return str(d.id))
	var bag_ids: Array = bag_dice.picks.map(func(d: Dictionary) -> String: return str(d.id))
	check(bag_dice.picks.size() == 5 and bag_ids.all(func(id: Variant) -> bool: return bag_ids.count(id) == 1 and not own.has(id)), "a Warrens bag holds five dice of its own: %s" % str(bag_ids))
	var again: Dictionary = DeepDescent.new_run(deep_cfg(840, "WARRENS"))
	check(JSON.stringify(DeepBoons._make_deep_offer(again, DeepDescent.player(again, "a"), "BAG_OF_DICE", DeepRng.streams(840).boons, 3)) == JSON.stringify(bag_dice), "the same seed fills the same bag")
	var rng_dice: RandomNumberGenerator = DeepRng.streams(2).boons
	check(not DeepBoons.apply(dice_run, da, bag_dice, {"swaps": {"0": "nope"}}, rng_dice).ok, "a die that is not yours is refused")
	check(not DeepBoons.apply(dice_run, da, bag_dice, {"swaps": {"0": own[0], "1": own[0]}}, rng_dice).ok, "one of yours swapped twice is refused")
	check(not DeepBoons.apply(dice_run, da, bag_dice, {"swaps": {"9": own[0]}}, rng_dice).ok, "and a die the bag does not hold")
	var kept: Dictionary = da.dice[1].duplicate(true)
	var swapped: Dictionary = DeepBoons.apply(dice_run, da, bag_dice, {"swaps": {"0": own[0], "2": own[3]}}, rng_dice)
	check(swapped.ok and DeepDescent.same_die(da.dice[0], bag_dice.picks[0]) and DeepDescent.same_die(da.dice[3], bag_dice.picks[2]) and str(da.dice[0].id) == own[0] and str(da.dice[3].id) == own[3],
		"each die swapped in takes the place and the id of the one it replaces")
	check(DeepDescent.same_die(da.dice[1], kept) and da.dice.size() == own.size() and swapped.swapped == [{"die_id": own[0], "pick": 0}, {"die_id": own[3], "pick": 2}], "the rest are untouched: %s" % str(swapped.get("swapped", [])))
	var still: String = JSON.stringify(da.dice)
	check(DeepBoons.apply(dice_run, da, bag_dice, {"swaps": {}}, rng_dice).ok and JSON.stringify(da.dice) == still, "and swapping none keeps every die")
	## One Material: three to choose from, never the one every die shares; every die takes it.
	for die in da.dice:
		die.material = "iron"
	var shared_seen: bool = false
	for seed_value in range(10):
		var materials: Dictionary = DeepBoons._make_deep_offer(dice_run, da, "ONE_MATERIAL", DeepRng.streams(850 + seed_value).boons, 3)
		shared_seen = shared_seen or materials.picks.has("iron")
		check(materials.picks.size() == 3 and materials.picks.all(func(m: Variant) -> bool: return materials.picks.count(m) == 1 and str(m) in DeepDice.MATERIALS), "three different materials: %s" % str(materials.picks))
	check(not shared_seen, "never the iron every die is already made of")
	var cast: Dictionary = DeepBoons._make_deep_offer(dice_run, da, "ONE_MATERIAL", DeepRng.streams(860).boons, 3)
	var made_of: Dictionary = DeepBoons.apply(dice_run, da, cast, {"pick": 1}, rng_dice)
	check(made_of.ok and str(made_of.material) == str(cast.picks[1]) and da.dice.all(func(d: Dictionary) -> bool: return str(d.material) == str(cast.picks[1])), "every die takes the material picked")
	## Heirloom Polish: the stones brought from the vault, and only those, +k carats and a Cut step.
	var hcfg: Dictionary = deep_cfg(870, "FURNACE")
	hcfg.players[0].rail = [stone("STRIKE", 3, 1, 3, "a_strike"), stone("GUARD", 5, 2, 3, "a_guard")]
	var heir_run: Dictionary = DeepDescent.new_run(hcfg)
	var ha: Dictionary = DeepDescent.player(heir_run, "a")
	var found: Dictionary = stone("TEMPO", 2, 1, 3, "found_tempo")
	ha.rail[2] = found
	ha.haul.append(stone("CLEAVE", 2, 1, 3, "bag_cleave"))
	var polish: Dictionary = DeepBoons._make_deep_offer(heir_run, ha, "HEIRLOOM_POLISH", DeepRng.streams(870).boons, 4)
	check(int(polish.carats) == 4 and int(polish.cut) == 1, "four mines down: four carats and a Cut step")
	var polished: Dictionary = DeepBoons.apply(heir_run, ha, polish, {}, DeepRng.streams(870).boons)
	check(polished.ok and int(ha.rail[0].carat) == 7 and int(ha.rail[0].cut) == 2 and int(ha.rail[1].carat) == 9 and int(ha.rail[1].cut) == 3 and ha.rail[0].has("staked"), "the brought stones are polished, and marked for it")
	check(int(found.carat) == 2 and int(found.cut) == 1 and int(ha.haul[0].carat) == 2 and polished.changed.size() == 2, "a stone found or bagged is not")
	## Deep Purse: 60 a mine and 2 + floor(k/2) raw stones from the mines above.
	var purse_run: Dictionary = DeepDescent.new_run(deep_cfg(880, "GEODE"))
	var pa: Dictionary = DeepDescent.player(purse_run, "a")
	var purse: Dictionary = DeepBoons._make_deep_offer(purse_run, pa, "DEEP_PURSE", DeepRng.streams(880).boons, 5)
	var pyrite_was: int = int(pa.ore)
	var bag_was: int = pa.haul.size()
	check(int(purse.ore) == 300 and purse.stones.size() == 4 and purse.stones.all(func(s: Dictionary) -> bool: return not bool(s.appraised) and not DeepStone.is_fragile(s)), "five mines down: 300 pyrite and four raw stones")
	check(DeepBoons.apply(purse_run, pa, purse, {}, DeepRng.streams(880).boons).ok and int(pa.ore) == pyrite_was + 300 and pa.haul.size() == bag_was + 4, "and both are taken")
	## Smith's Voucher: the next k smithies or carvers visited do better work, for its holder only;
	## a visit spends one whether or not any work is taken.
	var vrun: Dictionary = DeepDescent.new_run(deep_cfg(890, "GLASS_VEINS"))
	var va: Dictionary = DeepDescent.player(vrun, "a")
	var vb: Dictionary = DeepDescent.player(vrun, "b")
	var voucher: Dictionary = DeepBoons._make_deep_offer(vrun, va, "SMITHS_VOUCHER", DeepRng.streams(890).boons, 2)
	voucher.id = "stake0"
	vrun.grubstake.offers.a[0] = voucher
	check(cmd(vrun, "a", "stake", {"offer": "stake0"}).ok and int(va.vouchers) == 2, "two mines down: two vouchers")
	var plain_for_b: int = 0
	for index in range(vrun.grubstake.offers.b.size()):
		if str(vrun.grubstake.offers.b[index].boons[0]) != "SMITHS_VOUCHER":
			plain_for_b = index
			break
	check(take_stake(vrun, "b", plain_for_b).ok and int(vb.get("vouchers", 0)) == 0, "the other player has none")
	enter_room(vrun, "smithy")
	check(vrun.chamber.get("vouchered", []) == ["a"] and int(va.vouchers) == 1, "the first smithy spends one, for its holder")
	var mine_now: Array = DeepDescent.room_choices(vrun, "a")
	var theirs: Array = DeepDescent.room_choices(vrun, "b")
	check(mine_now.map(func(c: Dictionary) -> String: return str(c.id)) == theirs.map(func(c: Dictionary) -> String: return str(c.id)), "both are shown the same choices by id")
	check(bool(mine_now[0].get("improved", false)) and str(mine_now[0].label) == "Hammer a die **two sizes** bigger" and DeepContent.plain(str(mine_now[0].label)) == "Hammer a die two sizes bigger"
		and not theirs[0].has("improved") and str(theirs[0].label) == "Hammer a die bigger" and DeepDescent.bench_upgrade(vrun, "a") == "voucher" and DeepDescent.bench_upgrade(vrun, "b") == "",
		"the holder's hammer is the better one, the other's the plain one")
	check(not mine_now.back().has("improved") and str(mine_now.back().id) == "pass", "walking away is the same for both")
	var shape_a: int = DeepOddities.SIZES.find(str(va.dice[0].shape))
	var shape_b: int = DeepOddities.SIZES.find(str(vb.dice[0].shape))
	var hammer_a: Dictionary = cmd(vrun, "a", "oddity", {"choice": "hammer", "payload": {"die_id": str(va.dice[0].id)}})
	check(hammer_a.ok and bool(hammer_a.event.get("improved", false)) and str(hammer_a.event.get("upgrade", "")) == "voucher" and DeepOddities.SIZES.find(str(va.dice[0].shape)) == shape_a + 2
		and not str(hammer_a.event.message).contains("*"), "the better hammer raises a die two sizes, and says so plainly")
	check(cmd(vrun, "b", "oddity", {"choice": "hammer", "payload": {"die_id": str(vb.dice[0].id)}}).ok and DeepOddities.SIZES.find(str(vb.dice[0].shape)) == shape_b + 1, "the plain one a size")
	enter_room(vrun, "well")
	check(int(va.vouchers) == 1, "a well spends no voucher")
	cmd(vrun, "a", "oddity", {"choice": "pass"})
	cmd(vrun, "b", "oddity", {"choice": "pass"})
	enter_room(vrun, "carver")
	var steel: Dictionary = DeepDescent.room_choices(vrun, "a")[0]
	check(int(va.vouchers) == 0 and bool(steel.get("improved", false)) and str(steel.get("needs", "")) == "chisel"
		and DeepOddities.chisel_sure(steel.get("action", {})) == 3, "the carver spends the last: the steel chisel, three sure cuts")
	## The steel chisel never breaks in its first three cuts: never less than the three faces
	## the better carver used to raise.
	var face_die: Dictionary = va.dice[1]
	var faces_was: Array = face_die.faces.map(func(f: Dictionary) -> int: return int(f.value))
	var sure_cuts: Array = [cmd(vrun, "a", "oddity", {"choice": "chisel", "payload": {"die_id": str(face_die.id), "face": 0, "way": 1}}),
		cmd(vrun, "a", "oddity", {"choice": "chisel", "payload": {"die_id": str(face_die.id), "face": 1, "way": 1}}),
		cmd(vrun, "a", "oddity", {"choice": "chisel", "payload": {"die_id": str(va.dice[2].id), "face": 0, "way": 1}})]
	check(sure_cuts.all(func(r: Dictionary) -> bool: return bool(r.ok) and bool(r.event.get("again", false))) and int(face_die.faces[0].value) == faces_was[0] + 1
		and int(face_die.faces[1].value) == faces_was[1] + 1 and str(va.get("oddity_choice", "")).is_empty(), "three sure cuts, and the steel chisel still holds")
	var put_down: Dictionary = cmd(vrun, "a", "oddity", {"choice": "chisel", "payload": {"done": true}})
	check(put_down.ok and int(put_down.event.chisel.cuts) == 3 and not bool(put_down.event.chisel.broke) and put_down.event.dice.size() == 2, "put down: its three cuts, two dice")
	cmd(vrun, "b", "oddity", {"choice": "pass"})
	enter_room(vrun, "smithy")
	check(vrun.chamber.get("vouchered", []).is_empty() and not DeepDescent.room_choices(vrun, "a")[0].has("improved"), "after k visits the work is plain again")
	## A visit spends its voucher even when no work is taken.
	var idle: Dictionary = DeepDescent.new_run(deep_cfg(891, "SEEPS"))
	DeepDescent.player(idle, "a").vouchers = 1
	idle.phase = "tunnels"
	enter_room(idle, "carver")
	check(idle.chamber.vouchered == ["a"] and cmd(idle, "a", "oddity", {"choice": "pass"}).ok and int(DeepDescent.player(idle, "a").vouchers) == 0, "walking away still spends it")
	## The rest of the better work, card by card (`DeepOddities.apply`).
	var bench: Dictionary = {"dice": [DeepDice.make("D6", "w0"), DeepDice.make("D20", "w1"), DeepDice.make("D8", "w2")], "bag_dice": [], "haul": [], "rail": []}
	var wrng: RandomNumberGenerator = DeepRng.streams(5).oddities
	var wctx: Dictionary = {"mine": DeepContent.mine("SEEPS"), "depth": 3, "run": "t"}
	check(DeepOddities.apply({"kind": "downsize", "steps": 2}, bench, {"die_id": "w1"}, wrng, wctx).ok and DeepOddities.SIZES.find(str(bench.dice[1].shape)) == DeepOddities.SIZES.find("D20") - 2, "the better file takes a die two sizes down")
	var top: String = str(DeepOddities.SIZES.back())
	bench.dice.append(DeepDice.make(DeepOddities.SIZES[DeepOddities.SIZES.size() - 2], "w3"))
	check(DeepOddities.apply({"kind": "upsize", "steps": 2}, bench, {"die_id": "w3"}, wrng, wctx).ok and str(bench.dice[3].shape) == top, "and the better hammer as far as dice go, one size short of the top")
	var stamp_ctx: Dictionary = wctx.merged({"offer": {"pattern": "even"}}, true)
	var stamped: Dictionary = DeepOddities.apply({"kind": "pattern", "every_die": true}, bench, {}, wrng, stamp_ctx)
	check(stamped.ok and stamped.dice.size() == bench.dice.filter(func(d: Dictionary) -> bool: return DeepDice.pattern_allows("even", str(d.shape))).size()
		and bench.dice.all(func(d: Dictionary) -> bool: return str(d.get("pattern", "")) == "even" or not DeepDice.pattern_allows("even", str(d.shape))), "the better stamp cuts the pattern into every die that takes it")
	var low: Dictionary = DeepDice.make("D6", "w4")
	bench.dice.append(low)
	var lowered: Dictionary = DeepOddities.apply({"kind": "lower_face", "amount": 1, "faces": 3}, bench, {"picks": [{"die_id": "w4", "face": 5}, {"die_id": "w4", "face": 0}]}, wrng, wctx)
	check(not lowered.ok and int(low.faces[5].value) == 6, "a lower that reaches a 1 is refused whole, and nothing is cut")
	check(not DeepOddities.apply({"kind": "raise_face", "amount": 1, "faces": 3}, bench, {"picks": [{"die_id": "w4", "face": 1}, {"die_id": "w4", "face": 1}]}, wrng, wctx).ok, "one face twice is refused")
	check(not DeepOddities.apply({"kind": "raise_face", "amount": 1, "faces": 3}, bench, {"picks": [{"die_id": "w4", "face": 1}, {"die_id": "w4", "face": 2}, {"die_id": "w4", "face": 3}, {"die_id": "w4", "face": 4}]}, wrng, wctx).ok, "and a fourth face")
	check(DeepOddities.apply({"kind": "lower_face", "amount": 1, "faces": 3}, bench, {"picks": [{"die_id": "w4", "face": 5}, {"die_id": "w4", "face": 4}]}, wrng, wctx).ok and int(low.faces[5].value) == 5 and int(low.faces[4].value) == 4, "and the better lower takes two faces down")
	var etched: Dictionary = DeepOddities.apply({"kind": "etch", "top_face": true}, bench, {}, wrng, wctx.merged({"offer": {"etching": "golden"}}, true))
	var tops_golden: bool = true
	for die in bench.dice:
		var best: int = 0
		for index in range(die.faces.size()):
			if int(die.faces[index].value) > int(die.faces[best].value):
				best = index
		tops_golden = tops_golden and str(die.faces[best].get("kind", "plain")) == "golden"
	check(etched.ok and tops_golden and etched.dice.size() == bench.dice.size(), "the better etching takes on the top face of every die")

func _test_deep_start_round5() -> void:
	## A better A Read Stone or Pick of Three on a deep start is rolled in the starting mine:
	## its depth (4 + 2k, never below the mine's bottom) is counted inside that mine, and the
	## pool, the luck and the carat band are that mine's, never the Quarry's.
	for mine in ["WARRENS", "RIFT"]:
		var run: Dictionary = DeepDescent.new_run(deep_cfg(900, mine))
		var unit: Dictionary = DeepDescent.player(run, "a")
		## No run is given a deep start any more; the better stakes are still made for k mines.
		var k: int = DeepDescent.mines_skipped(mine)
		var start: Dictionary = DeepDescent.mine_of(run)
		var depth: int = int(DeepContent.boon("RAW_STONE").effects[0].depth) + 2 * k
		if int(start.get("depth", 0)) > 0:
			depth = mini(depth, int(start.depth))
		for n in range(4):
			var first := RandomNumberGenerator.new()
			first.seed = 900 + n
			var before: int = first.state
			## Never a gem already carried (review card V2): the hand roll leaves them out too.
			var carried: Array = DeepDescent.carried_skills(unit)
			var made: Dictionary = DeepBoons.apply(run, unit, DeepBoons._make_offer(run, unit, "stone", ["RAW_STONE"], first, k), {}, first).made[0]
			var again := RandomNumberGenerator.new()
			again.seed = 900 + n
			again.state = before
			var id: String = "%s_stake%08x" % ["a", again.randi()]
			var by_hand: Dictionary = DeepForge.roll_stone(again, start, depth, 0, {}, id, DeepDescent.without_carried(start, [], carried))
			check(not carried.has(str(made.skill)), "%s: a better Read Stone is never a gem already carried (%s)" % [mine, str(made.skill)])
			check(str(made.provenance.mine) == mine and int(made.provenance.depth) == depth and DeepForge.skill_pool(start).has(str(made.skill)),
				"%s: a better Read Stone comes from the %s at depth %d: %s" % [mine, mine, depth, str(made.provenance)])
			check(str(made.skill) == str(by_hand.skill) and int(made.carat) == int(by_hand.carat) and int(made.cut) == int(by_hand.cut) and int(made.clarity) == int(by_hand.clarity),
				"%s: graded with the %s's luck and carat band, exactly as that mine rolls it" % [mine, mine])
		var picks: Dictionary = DeepBoons._make_offer(run, unit, "stone", ["PICK_STONE"], DeepRng.streams(901).boons, k)
		check(picks.picks.all(func(s: Dictionary) -> bool: return str(s.provenance.mine) == mine and int(s.provenance.depth) == 4 + 2 * k and DeepForge.skill_pool(start).has(str(s.skill))),
			"%s: and a better Pick of Three's three come from it too" % mine)
	## Hammered and A Wild Face are charges, each on a die the player chooses, at the Quarry too.
	var quarry: Dictionary = DeepDescent.new_run(config(905, false).merged({"boons": true}, true))
	var qa: Dictionary = DeepDescent.player(quarry, "a")
	var qrng: RandomNumberGenerator = DeepRng.streams(905).boons
	var hammer: Dictionary = DeepBoons._make_offer(quarry, qa, "kit", ["HAMMERED"], qrng, 0)
	check(hammer.needs == ["charges"] and hammer.charges == {"kind": "resize", "count": 1} and not hammer.has("k"), "a Quarry Hammered is one size upgrade: %s" % str(hammer))
	check(str(DeepContent.boon("HAMMERED").text) == "One size upgrade: the die you choose is one size bigger for this run.", "and says so")
	var first_die: Dictionary = qa.dice[0]
	var first_at: int = DeepOddities.SIZES.find(str(first_die.shape))
	check(not DeepBoons.apply(quarry, qa, hammer, {"dice": []}, qrng).ok and not DeepBoons.apply(quarry, qa, hammer, {"dice": ["nope"]}, qrng).ok
		and not DeepBoons.apply(quarry, qa, hammer, {"dice": [str(first_die.id), str(first_die.id)]}, qrng).ok, "no die, a die not yours, or a second charge it does not have is refused")
	var others: String = JSON.stringify(qa.dice.slice(1))
	check(DeepBoons.apply(quarry, qa, hammer, {"dice": [str(first_die.id)]}, qrng).ok and DeepOddities.SIZES.find(str(qa.dice[0].shape)) == first_at + 1 and JSON.stringify(qa.dice.slice(1)) == others,
		"the die chosen is a size bigger, the rest untouched")
	## Deep: min(1 + k, 5) charges, the same die as often as it will take one.
	var hrun: Dictionary = DeepDescent.new_run(deep_cfg(906, "WARRENS"))
	var ha: Dictionary = DeepDescent.player(hrun, "a")
	var deep_hammer: Dictionary = DeepBoons._make_offer(hrun, ha, "kit", ["HAMMERED"], DeepRng.streams(906).boons, 3)
	check(deep_hammer.charges == {"kind": "resize", "count": 4} and deep_hammer.texts == ["4 size upgrades: each makes a die you choose one size bigger."], "three mines down, four size upgrades: %s" % str(deep_hammer.get("texts", [])))
	var picked: Array = [str(ha.dice[1].id), str(ha.dice[1].id), str(ha.dice[2].id)]
	var bowl: String = JSON.stringify(ha.dice)
	var preview: Array = DeepBoons.charge_preview(ha, "resize", picked)
	check(JSON.stringify(ha.dice) == bowl and DeepOddities.SIZES.find(str(preview[1].shape)) == DeepOddities.SIZES.find(str(ha.dice[1].shape)) + 2
		and DeepOddities.SIZES.find(str(preview[2].shape)) == DeepOddities.SIZES.find(str(ha.dice[2].shape)) + 1, "the preview: two on one die, one on another, and the dice themselves untouched")
	check(DeepBoons.apply(hrun, ha, deep_hammer, {"dice": picked}, DeepRng.streams(906).boons).ok and JSON.stringify(ha.dice) == JSON.stringify(preview), "and the charges do exactly what the preview showed (one left unused)")
	var biggest: String = str(DeepOddities.SIZES.back())
	ha.dice[3] = DeepDice.make(biggest, str(ha.dice[3].id))
	ha.dice[4] = DeepDice.make(str(DeepOddities.SIZES[DeepOddities.SIZES.size() - 2]), str(ha.dice[4].id))
	check(not DeepBoons.can_charge(ha.dice[3], "resize") and DeepBoons.can_charge(ha.dice[4], "resize"), "a die as big as dice come takes no size upgrade")
	check(not DeepBoons.apply(hrun, ha, deep_hammer, {"dice": [str(ha.dice[3].id)]}, DeepRng.streams(906).boons).ok
		and not DeepBoons.apply(hrun, ha, deep_hammer, {"dice": [str(ha.dice[4].id), str(ha.dice[4].id)]}, DeepRng.streams(906).boons).ok, "nor a second one once it gets there")
	## A Wild Face: the charged die's lowest face turns wild; again, the next lowest not wild yet.
	var wild: Dictionary = DeepBoons._make_offer(quarry, qa, "terms", ["COST_HP", "REWARD_WILD"], qrng, 0)
	check(wild.needs.has("charges") and wild.charges == {"kind": "wild", "count": 1}
		and str(DeepContent.boon("REWARD_WILD").text) == "One wild face: the lowest face of the die you choose turns wild.", "a Quarry Wild Face is one charge, on terms too")
	var plain_d6: Dictionary = DeepDice.make("D6", "wild_d6")
	var wq: Dictionary = {"dice": [plain_d6]}
	var twice: Array = DeepBoons.charge_preview(wq, "wild", ["wild_d6", "wild_d6"])
	check(twice[0].faces.map(func(f: Dictionary) -> String: return "*" if str(f.get("kind", "plain")) == "wild" else str(int(f.value))) == ["*", "*", "3", "4", "5", "6"],
		"1/2/3/4/5/6, then */2/3/4/5/6, then */*/3/4/5/6")
	var all_wild: Array = DeepBoons.charge_preview(wq, "wild", ["wild_d6", "wild_d6", "wild_d6", "wild_d6", "wild_d6", "wild_d6"])
	check(not DeepBoons.can_charge(all_wild[0], "wild") and DeepBoons.can_charge(plain_d6, "wild"), "a die with every face wild takes no more")
	var expected: Array = DeepBoons.charge_preview(qa, "wild", [str(qa.dice[2].id)])
	var wild_taken: Dictionary = DeepBoons.apply(quarry, qa, wild, {"dice": [str(qa.dice[2].id)]}, qrng)
	check(wild_taken.ok and JSON.stringify(qa.dice[2]) == JSON.stringify(expected[2]) and qa.dice[2].faces.filter(func(f: Dictionary) -> bool: return str(f.kind) == "wild").size() == 1,
		"taken through terms, the die chosen turns its lowest face wild")
	var deep_wild: Dictionary = DeepBoons._make_offer(hrun, ha, "reward", ["REWARD_WILD"], DeepRng.streams(907).boons, 3)
	check(deep_wild.charges == {"kind": "wild", "count": 3} and deep_wild.texts == ["3 wild faces, each on the lowest face of a die you choose."]
		and int(DeepBoons.upgraded_effect(DeepContent.boon("REWARD_WILD").effects[0], 6).count) == 4, "deep: 1 + ceil(k/2) wild faces")
	## A Bag of Dice's free swap: the hand named, from the player's own dice and the bag's.
	var brun: Dictionary = DeepDescent.new_run(deep_cfg(908, "WARRENS"))
	var ba: Dictionary = DeepDescent.player(brun, "a")
	var bag: Dictionary = DeepBoons._make_deep_offer(brun, ba, "BAG_OF_DICE", DeepRng.streams(908).boons, 3)
	check(bag.texts == ["Swap any of your dice around with 5 random ones drawn from the bag."], "the Bag of Dice speaks the owner's words: %s" % str(bag.texts))
	var own: Array = ba.dice.map(func(d: Dictionary) -> String: return str(d.id))
	var in_bag: Array = bag.picks.map(func(d: Dictionary) -> String: return str(d.id))
	var brng: RandomNumberGenerator = DeepRng.streams(909).boons
	check(not DeepBoons.apply(brun, ba, bag, {"hand": own.slice(0, 4)}, brng).ok and not DeepBoons.apply(brun, ba, bag, {"hand": own.slice(0, 4) + ["nope"]}, brng).ok
		and not DeepBoons.apply(brun, ba, bag, {"hand": own.slice(0, 4) + [own[0]]}, brng).ok, "a hand of the wrong size, a stranger die or one die twice is refused")
	var kept_first: Dictionary = ba.dice[0].duplicate(true)
	var hand: Array = [in_bag[1], own[0], own[1], in_bag[0], own[4]]
	var swapped: Dictionary = DeepBoons.apply(brun, ba, bag, {"hand": hand}, brng)
	check(swapped.ok and ba.dice.map(func(d: Dictionary) -> String: return str(d.id)) == [own[2], own[0], own[1], own[3], own[4]],
		"each bag die taken keeps a left-out die's id, in slot order: %s" % str(ba.dice.map(func(d: Dictionary) -> String: return str(d.id))))
	check(DeepDescent.same_die(ba.dice[0], bag.picks[1]) and DeepDescent.same_die(ba.dice[3], bag.picks[0]) and DeepDescent.same_die(ba.dice[1], kept_first)
		and swapped.swapped == [{"die_id": own[2], "pick": 1, "slot": 0}, {"die_id": own[3], "pick": 0, "slot": 3}], "and the hand is the one named: %s" % str(swapped.get("swapped", [])))
	var order_only: Array = ba.dice.map(func(d: Dictionary) -> String: return str(d.id))
	order_only.reverse()
	var reordered: Dictionary = DeepBoons.apply(brun, ba, bag, {"hand": order_only}, brng)
	check(reordered.ok and ba.dice.map(func(d: Dictionary) -> String: return str(d.id)) == order_only and str(reordered.message) == "You set your dice in a new order.", "the player's own dice in a new order is a hand too")
	## Smith's Voucher's words.
	check(DeepBoons._make_deep_offer(brun, ba, "SMITHS_VOUCHER", DeepRng.streams(910).boons, 3).texts == ["3 vouchers: better work at a smithy, carver, or gemcutter."], "the voucher's words")
	## A lucky bench: one smithy or carver in twenty is better for the whole party, free, drawn
	## from the run's seed and the room so it is never drawn again.
	var lucky_run: Dictionary = DeepDescent.new_run(deep_cfg(911, "SEEPS"))
	var saved: String = JSON.stringify(lucky_run.rng)
	var lucky: int = 0
	var found: String = ""
	var plain_room: String = ""
	## Asked as the room will stand once entered: a floor deeper, and the carver a floor after that.
	var next_floor: Dictionary = lucky_run.duplicate(true)
	next_floor.depth = int(lucky_run.depth) + 1
	var floor_after: Dictionary = lucky_run.duplicate(true)
	floor_after.depth = int(lucky_run.depth) + 2
	for n in range(2000):
		if DeepDescent.bench_lucky(next_floor, "smithy", "r%d" % n):
			lucky += 1
			if found.is_empty():
				found = "r%d" % n
		if plain_room.is_empty() and not DeepDescent.bench_lucky(floor_after, "carver", "r%d" % n):
			plain_room = "r%d" % n
	check(lucky >= 60 and lucky <= 140, "about one bench in twenty is lucky: %d of 2000" % lucky)
	check(JSON.stringify(lucky_run.rng) == saved and DeepDescent.bench_lucky(next_floor, "smithy", found) and DeepDescent.bench_lucky(next_floor, "smithy", found), "asking draws on no stream of the run's, and asks the same every time")
	var la: Dictionary = DeepDescent.player(lucky_run, "a")
	la.vouchers = 1
	lucky_run.phase = "tunnels"
	enter_room(lucky_run, "smithy", found)
	check(bool(lucky_run.chamber.lucky) and lucky_run.chamber.vouchered.is_empty() and int(la.vouchers) == 1, "a lucky smithy spends nobody's voucher")
	check(DeepDescent.bench_upgrade(lucky_run, "a") == "luck" and DeepDescent.bench_upgrade(lucky_run, "b") == "luck"
		and DeepDescent.room_choices(lucky_run, "b")[0].get("improved", false) and DeepDescent.room_choices(lucky_run, "a")[2].get("improved", false), "and shows the whole party the better work")
	var lucky_hammer: Dictionary = cmd(lucky_run, "b", "oddity", {"choice": "hammer", "payload": {"die_id": str(DeepDescent.player(lucky_run, "b").dice[0].id)}})
	check(lucky_hammer.ok and str(lucky_hammer.event.get("upgrade", "")) == "luck", "its work says it was luck")
	cmd(lucky_run, "a", "oddity", {"choice": "pass"})
	enter_room(lucky_run, "carver", plain_room)
	check(not bool(lucky_run.chamber.lucky) and lucky_run.chamber.vouchered == ["a"] and int(la.vouchers) == 0 and DeepDescent.bench_upgrade(lucky_run, "a") == "voucher" and DeepDescent.bench_upgrade(lucky_run, "b") == "",
		"a plain bench spends the voucher as ever")
	cmd(lucky_run, "a", "oddity", {"choice": "pass"})
	cmd(lucky_run, "b", "oddity", {"choice": "pass"})
	enter_room(lucky_run, "well", found)
	check(DeepDescent.bench_upgrade(lucky_run, "a") == "" and not lucky_run.chamber.has("lucky"), "a well is never a lucky bench")
	## The upgrade marks: only the better work's words carry them, every one closed, and the
	## words read plain through DeepContent.plain.
	check(DeepContent.plain("Hammer a die **two sizes** bigger.") == "Hammer a die two sizes bigger.", "plain takes the marks out")
	for room in ["SMITHY", "CARVER"]:
		for choice in DeepContent.oddity(room).choices:
			check(not str(choice.get("label", "")).contains("*") and not str(choice.get("text", "")).contains("*"), "%s %s: the plain words carry no marks" % [room, str(choice.id)])
			if choice.has("improved"):
				check(str(choice.improved.text).contains("**") and str(choice.improved.text).count("**") % 2 == 0 and not DeepContent.plain(str(choice.improved.text)).contains("*")
					and not DeepContent.plain(str(choice.improved.label)).contains("*"), "%s %s: the better words mark their upgrade: %s" % [room, str(choice.id), str(choice.improved.text)])

func _test_quarry_deep_cards() -> void:
	## December 7, 2026: with deep starts gone, three deep cards are dealt at the Quarry for a
	## start with more to it: Bag of Dice and Smith's Voucher with the kit stakes, One Material
	## with the rewards, behind a cost. No mercy draw holds one; the deep start's better stake
	## never does.
	var kit: Array = DeepBoons.quarry_pool("kit")
	var reward: Array = DeepBoons.quarry_pool("reward")
	check(kit.has("BAG_OF_DICE") and kit.has("SMITHS_VOUCHER") and not kit.has("ONE_MATERIAL") and reward.has("ONE_MATERIAL") and not reward.has("BAG_OF_DICE"),
		"Bag of Dice and Smith's Voucher join the kit, One Material the rewards: %s / %s" % [str(kit), str(reward)])
	for key in ["BAG_OF_GEMS", "HEIRLOOM_POLISH", "DEEP_PURSE"]:
		check(not kit.has(key) and not reward.has(key), "%s draws on the mines above: never dealt at the Quarry" % key)
	check(not DeepBoons.quarry_pool("kit", "mercy").any(func(key: Variant) -> bool: return str(DeepContent.boon(str(key)).group) == "deep"), "a mercy kit is never a deep card")
	check(not DeepBoons.stronger_pool(DeepDescent.player(DeepDescent.new_run(deep_cfg(800, "WARRENS")), "a")).any(func(key: Variant) -> bool: return str(DeepContent.boon(str(key)).group) == "deep"),
		"the better stake's pool is as it was")
	## The validator: only a deep card, only a kit or a reward, only a card that needs no mine above.
	var bad_slot: Dictionary = DeepContent.boon("BAG_OF_DICE").duplicate(true)
	bad_slot.quarry = "stone"
	var bad_card: Dictionary = DeepContent.boon("HEIRLOOM_POLISH").duplicate(true)
	bad_card.quarry = "kit"
	var bad_group: Dictionary = DeepContent.boon("STAKED").duplicate(true)
	bad_group.quarry = "kit"
	check(not DeepBoons.validate(bad_slot, {}).is_empty() and not DeepBoons.validate(bad_card, {}).is_empty() and not DeepBoons.validate(bad_group, {}).is_empty()
		and DeepBoons.validate(DeepContent.boon("BAG_OF_DICE"), {}).is_empty(), "the validator holds a Quarry deep card to its rules")
	## Dealt in the ordinary hand, over many seeds, always as the Quarry's own card.
	var seen: Dictionary = {}
	for seed_value in range(80):
		var c: Dictionary = config(4000 + seed_value, false)
		c.boons = true
		c.players[1].last_depth = 2
		c.players[1].last_outcome = "fallen"
		var s: Dictionary = DeepDescent.new_run(c)
		for o in s.grubstake.offers.a:
			for key in o.boons:
				if str(DeepContent.boon(str(key)).group) == "deep":
					seen[str(key)] = int(seen.get(str(key), 0)) + 1
			check(quarry_plain(o), "seed %d: a Quarry card, its words filled: %s %s" % [4000 + seed_value, str(o.boons), str(o.get("texts", []))])
		check(not s.grubstake.offers.b.any(func(o: Dictionary) -> bool: return str(o.kind) == "kit" and str(DeepContent.boon(str(o.boons[0])).group) == "deep"),
			"seed %d: a lapidary shown mercy draws no deep card as their kit" % (4000 + seed_value))
	check(seen.has("BAG_OF_DICE") and seen.has("SMITHS_VOUCHER") and seen.has("ONE_MATERIAL") and seen.size() == 3, "all three turn up in 80 hands, and no other: %s" % str(seen))
	## Each one taken at the Quarry.
	var run: Dictionary = DeepDescent.new_run(config(4200, false))
	var u: Dictionary = DeepDescent.player(run, "a")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var bag: Dictionary = DeepBoons._make_offer(run, u, "kit", ["BAG_OF_DICE"], rng, 0)
	check(str(bag.kind) == "kit" and bag.needs == ["swaps"] and str(bag.pick_kind) == "dice" and bag.picks.size() == 2 and not bag.has("deep")
		and str(bag.texts[0]) == "Swap any of your dice around with 2 random ones drawn from the bag.", "a Quarry Bag of Dice holds two dice: %s" % str(bag.texts))
	check(bag.picks.all(func(d: Dictionary) -> bool: return not u.dice.any(func(own: Dictionary) -> bool: return DeepDescent.same_die(own, d))), "neither bag die is one the player has")
	var hand: Array = u.dice.map(func(d: Dictionary) -> String: return str(d.id))
	var first_id: String = str(hand[0])
	hand[0] = str(bag.picks[1].id)
	var swapped: Dictionary = DeepBoons.apply(run, u, bag, {"hand": hand}, rng)
	check(swapped.ok and str(u.dice[0].id) == first_id and str(u.dice[0].shape) == str(bag.picks[1].shape) and str(u.dice[0].get("pattern", "")) == str(bag.picks[1].get("pattern", "")),
		"a bag die swapped in takes the first die's place and id: %s" % str(swapped.get("error", "")))
	var voucher: Dictionary = DeepBoons._make_offer(run, u, "kit", ["SMITHS_VOUCHER"], rng, 0)
	check(int(voucher.rooms) == 1 and str(voucher.texts[0]) == "1 voucher: better work at a smithy, carver, or gemcutter.", "a Quarry Smith's Voucher holds one: %s" % str(voucher.texts))
	check(DeepBoons.apply(run, u, voucher, {}, rng).ok and int(u.vouchers) == 1, "taken, the player holds one voucher")
	var material: Dictionary = DeepBoons._make_offer(run, u, "terms", ["COST_HP", "ONE_MATERIAL"], rng, 0)
	check(material.needs == ["pick"] and str(material.pick_kind) == "material" and material.picks.size() == 3 and material.names == ["Thinner Blood", "One Material"]
		and str(material.texts[0]) == str(DeepContent.boon("COST_HP").text) and str(material.texts[1]) == "Every die you carry takes one material: pick of 3.",
		"One Material behind a cost: three materials, the cost's words and its own: %s" % str(material.texts))
	check(not DeepBoons.apply(run, u, material, {}, rng).ok, "One Material needs one of its three")
	var health: int = int(u.max_hp)
	var dyed: Dictionary = DeepBoons.apply(run, u, material, {"pick": 2}, rng)
	check(dyed.ok and u.dice.all(func(d: Dictionary) -> bool: return str(d.material) == str(material.picks[2])) and str(dyed.material) == str(material.picks[2]) and int(u.max_hp) < health,
		"taken, every die wears the material and the cost is paid (%d health to %d)" % [health, int(u.max_hp)])
	## Through the command, as the screens send it: the staked event says the material.
	var cmd_run: Dictionary = DeepDescent.new_run(config(4201, false).merged({"boons": true}, true))
	var ca: Dictionary = DeepDescent.player(cmd_run, "a")
	var crng := RandomNumberGenerator.new()
	crng.seed = 7
	cmd_run.grubstake.offers.a[2] = DeepBoons._make_offer(cmd_run, ca, "terms", ["COST_WOUND", "ONE_MATERIAL"], crng, 0)
	cmd_run.grubstake.offers.a[2].id = "stake2"
	var staked: Dictionary = cmd(cmd_run, "a", "stake", {"offer": "stake2", "payload": {"pick": 0}})
	check(staked.ok and str(staked.event.get("material", "")) == str(cmd_run.grubstake.offers.a[2].picks[0]) and not staked.event.has("deep"), "the staked event names the material, no deep mark: %s" % str(staked.get("error", "")))

func _test_coming_home() -> void:
	## Everything found on a run comes home, the bag and whatever was set on the rail; the
	## rail's copies of vault stones never do, wherever they ended up.
	var state: Dictionary = DeepDescent.new_run(config(64, false))
	var a: Dictionary = DeepDescent.player(state, "a")
	check(a.rail.filter(func(s: Variant) -> bool: return s is Dictionary).all(func(s: Dictionary) -> bool: return bool(s.get("lent", false))), "the rail goes down as copies of the vault's stones")
	## A rail holds one stone of each skill: a second Guard beside the vault's is refused.
	var twin: Dictionary = stone("GUARD", 6, 3, 3, "found_guard")
	twin.provenance = {"run": str(state.run_id), "source": "vein"}
	a.haul.append(twin)
	var refused: Dictionary = cmd(state, "a", "socket", {"stone_id": "found_guard", "index": 3})
	check(not refused.ok and str(refused.get("error", "")).contains("Guard"), "a second Guard is not set beside the first: %s" % str(refused.get("error", "")))
	var found: Dictionary = stone("CLEAVE", 6, 3, 3, "found_cleave")
	found.provenance = {"run": str(state.run_id), "source": "vein"}
	a.haul.append(found)
	var set_it: Dictionary = cmd(state, "a", "socket", {"stone_id": "found_cleave", "index": 3})
	check(set_it.ok and a.rail[3] is Dictionary and str(a.rail[3].id) == "found_cleave", "a stone found down here is set on the rail: %s" % str(set_it.get("error", "")))
	## Nobody carries two of one gem: the read Guard in the bag is a twin of the one set, and
	## the next thing that happens asks about it; until it is settled nothing else goes.
	check(set_it.event.has("twins") and str(a.get("twin", {}).get("stone", "")) == "found_guard" and str(a.twin.other) == "a_guard", "a read twin in the bag is noticed as soon as anything happens: %s" % str(a.get("twin", {})))
	var held: Dictionary = cmd(state, "a", "unsocket", {"index": 0})
	check(not held.ok and str(held.get("error", "")).contains("twin"), "and nothing else goes until it is settled: %s" % str(held.get("error", "")))
	check(cmd(state, "a", "twin", {"choice": "toss"}).ok and a.get("twin", {}).is_empty() and not a.haul.any(func(s: Dictionary) -> bool: return str(s.id) == "found_guard"), "tossed, the twin is gone and the bench is open again")
	check(cmd(state, "a", "unsocket", {"index": 0}).ok and a.haul.any(func(s: Dictionary) -> bool: return str(s.id) == "a_strike"), "a copy of a vault stone is taken off the rail into the bag")
	var home: Array = DeepDescent.coming_home(state, a).map(func(s: Dictionary) -> String: return str(s.id))
	check(home.has("found_cleave") and not home.has("a_strike") and not home.has("a_guard") and not home.has("a_mend"), "what comes home is what was found, set or not: %s" % str(home))
	var phase_was: String = str(state.phase)
	var landing_was: Dictionary = state.landing
	state.phase = "landing"
	state.landing = {"depth": int(state.depth), "cleared": false, "respites": {}}
	var copy_offer: Dictionary = cmd(state, "a", "trade_offer", {"stone_id": "a_strike"})
	check(not copy_offer.ok and str(copy_offer.get("error", "")).contains("vault"), "a copy of a vault stone never goes on the trading table: %s" % str(copy_offer.get("error", "")))
	state.phase = phase_was
	state.landing = landing_was
	## Ridden up: the find set on the rail reaches the tray; no copy of the vault's Strike does.
	DeepDescent._finish(state, "extracted")
	var profile: Dictionary = DeepProfile.new_profile("Ada")
	var vault_before: Dictionary = profile.vault.duplicate(true)
	DeepProfile.apply_result(profile, DeepDescent.results(state), "a")
	var tray: Array = profile.tray.map(func(s: Dictionary) -> String: return str(s.id))
	check(tray.has("found_cleave") and not tray.has("a_strike"), "the tray is handed the find on the rail and no copy of a vault stone: %s" % str(tray))
	check(profile.tray.all(func(s: Dictionary) -> bool: return not s.has("lent")), "and nothing on the tray is marked as a copy")
	check(profile.vault == vault_before, "the vault is not touched by what the rail did down there")
	## A fall: the find on the rail is safe and rolls nothing; a copy in the bag rolls nothing either.
	var fell: Dictionary = DeepDescent.new_run(config(65, false))
	var b: Dictionary = DeepDescent.player(fell, "a")
	var kept_find: Dictionary = stone("SPALL", 4, 3, 3, "found_spall")
	kept_find.provenance = {"run": str(fell.run_id), "source": "vein"}
	b.haul.append(kept_find)
	check(cmd(fell, "a", "socket", {"stone_id": "found_spall", "index": 3}).ok and cmd(fell, "a", "unsocket", {"index": 1}).ok, "a find set and a copy taken off before the fall")
	check(cmd(fell, "a", "abandon").ok, "the dig is given up")
	var rolled: Array = fell.salvage.get("a", {}).get("rolls", []).map(func(r: Dictionary) -> String: return str(r.stone.id))
	check(not rolled.has("a_guard") and not rolled.has("found_spall"), "the salvage rolls for neither the vault's copy nor the find on the rail: %s" % str(rolled))
	check(DeepDescent.coming_home(fell, b).any(func(s: Dictionary) -> bool: return str(s.id) == "found_spall"), "and the find on the rail comes home from a fall")

func _rest_all(state: Dictionary) -> void:
	## The cage is asked at the crossroads: everyone still owing a respite rests at camp first.
	for unit in state.players:
		if DeepDescent.needs_respite(state, unit) and not bool(unit.get("downed", false)):
			cmd(state, str(unit.id), "respite", {"choice": "rest"})

func _test_lift_short() -> void:
	## The cage is paid for when it is ridden. One lapidary chooses it while the party can pay;
	## the other then throws the party's pyrite down the well and chooses the way down. When the
	## tie's coin toss goes to the cage, nobody rides on credit: the cage's chooser is asked again.
	var state: Dictionary = DeepDescent.new_run(config(66, false))
	state.depth = 4
	DeepDescent._arrive_landing(state, DeepDescent.streams_of(state))
	var a: Dictionary = DeepDescent.player(state, "a")
	var b: Dictionary = DeepDescent.player(state, "b")
	var cost: int = DeepDescent.lift_cost(state)
	a.ore = 0
	b.ore = cost
	check(cmd(state, "a", "respite", {"choice": "rest"}).ok and cmd(state, "b", "respite", {"choice": "rest"}).ok and DeepDescent.at_crossroads(state), "both rest, and the party is at the crossroads")
	check(cmd(state, "a", "choose", {"choice": "lift"}).ok, "the cage is chosen while the party can pay for it (%d)" % cost)
	## Spent after the cage was chosen (anything that takes pyrite).
	b.ore = 0
	var short: Dictionary = {}
	for trial in range(24):
		var tie: Dictionary = state.duplicate(true)
		tie.rng = DeepRng.save(DeepRng.streams(700 + trial))
		var down: Dictionary = cmd(tie, "b", "choose", {"choice": "descend"})
		if down.ok and down.event.has("lift_short"):
			short = tie
			check(tie.phase == "landing" and str(DeepDescent.player(tie, "a").choice) == "" and not down.event.has("toss"),
				"nobody rides on credit: the cage's chooser is asked again, and no toss is told (%s)" % tie.phase)
			break
	check(not short.is_empty(), "a toss that goes to the cage finds the purse short")
	if not short.is_empty():
		check(cmd(short, "a", "choose", {"choice": "lift"}).ok == false, "and the cage cannot be chosen again while the purse is short")

func _test_json_round_trip() -> void:
	## A run read back from a checkpoint, or mirrored to a guest over the wire, has every number
	## as a float, and `[5.0].has(5)` is false: the schedule must still say where the landings
	## and the Wardens stand.
	var state: Dictionary = DeepDescent.new_run(config(91, false))
	var back: Dictionary = JSON.parse_string(JSON.stringify(state))
	var agree: bool = true
	for depth in range(1, 30):
		if DeepDescent.run_is_landing(back, depth) != DeepDescent.run_is_landing(state, depth) or DeepDescent.run_is_warden(back, depth) != DeepDescent.run_is_warden(state, depth):
			agree = false
	check(agree, "a checkpointed run keeps its landings and Wardens")
	check(DeepPatch.holds([5.0, 9.0], 5) and DeepPatch.holds([5, 9], 9) and not DeepPatch.holds([5.0, 9.0], 4), "whole numbers are found in a list read back from JSON")

func _test_refusal_changes_nothing() -> void:
	## Everything a player can already see is noted at the top of every command. A refused
	## command is never sent to the party, so the note it made would never reach a guest's
	## mirror: it is taken back with the refusal, and the next command that goes through
	## makes it again.
	var state: Dictionary = DeepDescent.new_run(config(92, false))
	state.players[0].haul.append(stone("CLEAVE", 2, 2, 3, "seen_probe"))
	var before: Array = state.players.map(func(p: Dictionary) -> Variant: return p.get("seen", []).duplicate())
	var refused: Dictionary = cmd(state, "a", "strike", {"spot": 99})
	var after: Array = state.players.map(func(p: Dictionary) -> Variant: return p.get("seen", []).duplicate())
	check(not bool(refused.ok) and after == before, "a refused command leaves the record of what was seen alone (%s -> %s)" % [str(before), str(after)])
	var offers: Array = state.get("offers", [])
	if not offers.is_empty():
		cmd(state, "a", "vote_tunnel", {"offer": str(offers[0].id)})
		check(state.players[0].get("seen", []).has("CLEAVE"), "and the next command that goes through notes it")

func _test_saves() -> void:
	## A crash between the old save going and the new one landing leaves only the backup. That
	## backup is what comes back, never a fresh profile that the next save would write over it.
	var store := DeepSaveStore.new("user://test_scratch")
	store.remove("profile.json")
	var profile: Dictionary = DeepProfile.new_profile("Ada")
	store.save_profile(profile)
	profile.name = "Ada again"
	store.save_profile(profile)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.directory.path_join("profile.json")))
	check(str(store.load_profile().get("name", "")) == "Ada", "a missing save comes back from its backup (%s)" % str(store.load_profile().get("name", "")))
	store.remove("profile.json")
	check(store.load_profile().is_empty(), "and a save cleared on purpose stays cleared")

func _test_grubstake() -> void:
	## The shaft head: everyone sees three stakes, a fallen lapidary is shown mercy, everyone
	## takes exactly one stake, and the tunnels wait for the party.
	var setup: Dictionary = config(77, false)
	setup.boons = true
	setup.players[0].last_depth = 9
	setup.players[0].last_outcome = "extracted"
	setup.players[1].last_depth = 2
	setup.players[1].last_outcome = "fallen"
	var state: Dictionary = DeepDescent.new_run(setup)
	check(state.phase == "grubstake" and state.offers.is_empty(), "a run opens at the shaft head")
	var a_offers: Array = state.grubstake.offers.a
	var b_offers: Array = state.grubstake.offers.b
	var kinds_a: Array = a_offers.map(func(o: Dictionary) -> String: return str(o.kind))
	check(kinds_a == ["stone", "kit", "terms"], "three stakes and no more, a veteran or not: %s" % str(kinds_a))
	## A pick is three raw stones of three colors, and the one taken is read on the spot.
	var picks_seen: int = 0
	for seed_value in range(30):
		var c: Dictionary = config(300 + seed_value, false)
		c.boons = true
		var s: Dictionary = DeepDescent.new_run(c)
		for o in s.grubstake.offers.a:
			## A stone's pick (One Material is a pick of materials, `_test_quarry_deep_cards`).
			if not o.needs.has("pick") or str(o.pick_kind) != "stone":
				continue
			picks_seen += 1
			var colors: Array = o.picks.map(func(st: Dictionary) -> String: return DeepStone.color(st))
			var distinct: Dictionary = {}
			for color in colors:
				distinct[color] = true
			check(o.picks.size() == 3 and distinct.size() == 3 and not colors.has("OPAL"), "a pick is three raw stones of three colors: %s" % str(colors))
			check(o.picks.all(func(st: Dictionary) -> bool: return not bool(st.appraised)), "none of them read until one is taken")
			var who: Dictionary = DeepDescent.player(s, "a")
			if not str(who.get("stake", "")).is_empty():
				continue
			var took: Dictionary = cmd(s, "a", "stake", {"offer": o.id, "payload": {"pick": 1}})
			check(took.ok and bool(took.event.pick) and took.event.made.size() == 1 and bool(took.event.made[0].appraised) and bool(took.event.made[0].inclusions_revealed), "the one taken is appraised at once: %s" % str(took.get("error", "")))
			check(who.haul.any(func(st: Dictionary) -> bool: return str(st.id) == str(o.picks[1].id) and bool(st.appraised)), "and goes into the haul known")
			check(str(took.event.message).contains("Under the loupe"), "and the words say so: %s" % str(took.event.message))
	check(picks_seen > 0, "some seed offered a pick (%d)" % picks_seen)
	check(b_offers.size() == 3 and DeepContent.boon(str(b_offers[1].boons[0])).get("tags", []).has("mercy"), "a lapidary who fell early is shown mercy: %s" % str(b_offers[1].boons))
	check(bool(b_offers[1].get("mercy", false)) and not bool(a_offers[1].get("mercy", false)), "the mercy kit is marked, so its card can say why")
	## Most new lapidaries fall at the first Warden, past the first landing: a fall in a mine
	## whose first Warden they have never beaten is shown mercy too, and only that.
	var late: Dictionary = config(77, false)
	late.boons = true
	for p in late.players:
		p.last_depth = 8
		p.last_outcome = "fallen"
	late.players[1].last_warden_unbeaten = true
	var late_run: Dictionary = DeepDescent.new_run(late)
	check(not bool(DeepBoons.standing(DeepDescent.player(late_run, "a")).mercy) and bool(DeepBoons.standing(DeepDescent.player(late_run, "b")).mercy),
		"a fall at depth 8 is shown mercy only while that mine's first Warden was never beaten")
	var book: Dictionary = {"mines": {"QUARRY": {"wardens": [], "boss": false}}}
	var fell: Dictionary = {"mine": "QUARRY", "outcome": "fallen", "depth": 8}
	check(DeepBoons.warden_unbeaten(book, fell) and DeepBoons.warden_unbeaten({}, fell), "a mine with no Warden beaten (or no record) is unbeaten")
	book.mines.QUARRY.wardens = [8]
	check(not DeepBoons.warden_unbeaten(book, fell) and not DeepBoons.warden_unbeaten(book, {}), "one Warden beaten, or no run at all, and it is not")
	check(a_offers[2].boons.size() == 2 and DeepContent.boon(str(a_offers[2].boons[0])).group == "cost" and DeepBoons.quarry_pool("reward").has(str(a_offers[2].boons[1])), "terms are a cost and a reward")
	check(not cmd(state, "a", "vote_tunnel", {"offer": "x"}).ok, "no tunnels before the stake is taken")
	var picked: Array = a_offers.filter(func(o: Dictionary) -> bool: return o.needs.has("pick"))
	if not picked.is_empty():
		check(not cmd(state, "a", "stake", {"offer": picked[0].id, "payload": {}}).ok, "a pick stake needs one of its three")
	var take: Callable = func(who: String, offer: Dictionary) -> Dictionary:
		var payload: Dictionary = {}
		if offer.needs.has("pick"):
			payload.pick = 0
		return cmd(state, who, "stake", {"offer": offer.id, "payload": payload})
	var taken: Dictionary = take.call("a", a_offers[1])
	check(taken.ok and taken.event.kind == "staked" and DeepDescent.player(state, "a").stake == a_offers[1].id, "a stake is taken: %s" % str(taken.get("error", "")))
	check(not take.call("a", a_offers[0]).ok, "only one stake each")
	check(state.phase == "grubstake", "the party waits for everyone")
	var taken_b: Dictionary = take.call("b", b_offers[0])
	check(taken_b.ok and bool(taken_b.event.get("finished", false)) and state.phase == "tunnels" and not state.offers.is_empty(), "when everyone has staked the tunnels open: %s" % str(taken_b.get("error", "")))
	## Every effect, applied directly.
	var quiet: Dictionary = DeepDescent.new_run(config(78, false))
	var u: Dictionary = DeepDescent.player(quiet, "a")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var offer_of: Callable = func(keys: Array, needs: Array = []) -> Dictionary: return {"id": "t", "kind": "kit", "boons": keys, "needs": needs, "picks": [], "pick_kind": ""}
	var before_hp: int = int(u.max_hp)
	check(DeepBoons.apply(quiet, u, offer_of.call(["HARDY"]), {}, rng).ok and int(u.max_hp) == before_hp + int(round(before_hp * 0.12)) and u.hp == u.max_hp, "Hardy raises max and current health (%d to %d)" % [before_hp, int(u.max_hp)])
	check(DeepBoons.apply(quiet, u, offer_of.call(["STAKED"]), {}, rng).ok and int(u.ore) == 40, "Staked pays 40 pyrite")
	## A stake on a stone lands on one drawn at random from the rail, never an empty socket.
	## Everything it does is for the run: the rail is a copy of the vault, so a stake may
	## promise a truer cut or a heavier stone without either ever being farmable.
	var sockets_hit: Dictionary = {}
	for _i in range(24):
		var carats: Dictionary = DeepBoons.apply(quiet, u, offer_of.call(["STAKE_CARAT"], ["socket"]), {}, rng)
		sockets_hit[int(carats.socket)] = true
	check(sockets_hit.size() > 1 and sockets_hit.keys().all(func(k: int) -> bool: return u.rail[k] is Dictionary), "the socket is drawn at random, from set stones only: %s" % str(sockets_hit.keys()))
	var carats_before: Array = u.rail.map(func(s: Variant) -> int: return int(s.carat) if s is Dictionary else 0)
	var heavier: Dictionary = DeepBoons.apply(quiet, u, offer_of.call(["STAKE_CARAT"], ["socket"]), {}, rng)
	var heavy_at: int = int(heavier.socket)
	var heart: Dictionary = u.rail[heavy_at]
	check(heavier.ok and int(heart.carat) == mini(int(carats_before[heavy_at]) + 2, DeepStone.carat_max()) and int(heart.staked.carat) >= 2,
		"Weighed Heavier adds two carats for the run and marks the stone (%d carats)" % int(heart.carat))
	var cuts_before: Array = u.rail.map(func(s: Variant) -> int: return int(s.cut) if s is Dictionary else 0)
	var truer: Dictionary = DeepBoons.apply(quiet, u, offer_of.call(["STAKE_CUT"], ["socket"]), {}, rng)
	var truer_at: int = int(truer.socket)
	## A stone already at the top of the ladder takes no step, and the mark says so.
	var truer_lift: int = mini(int(cuts_before[truer_at]) + 1, DeepPatterns.STEPS - 1) - int(cuts_before[truer_at])
	check(truer.ok and int(u.rail[truer_at].cut) == int(cuts_before[truer_at]) + truer_lift and int(u.rail[truer_at].staked.get("cut", 0)) >= truer_lift,
		"A Truer Set lifts a Cut step for the run and marks the stone (lifted %d)" % truer_lift)
	## A stake that sends a stone back to the wheel or the oven marks it too, so the stone that
	## goes home is the one that came down, whichever way the draw went.
	var wheel_rng := RandomNumberGenerator.new()
	var restored: int = 0
	for attempt in range(20):
		wheel_rng.seed = 900 + attempt
		var went_down: Dictionary = u.rail[truer_at].duplicate(true)
		went_down.erase("staked")
		var wheel_unit: Dictionary = {"rail": [went_down.duplicate(true)]}
		DeepBoons._effect(quiet, wheel_unit, {"kind": "reroll_clarity"}, {}, 0, -1, wheel_rng, {})
		DeepBoons._effect(quiet, wheel_unit, {"kind": "reroll_cut"}, {}, 0, -1, wheel_rng, {})
		var home: Dictionary = DeepStone.unstake(wheel_unit.rail[0].duplicate(true))
		if int(home.cut) == int(went_down.cut) and int(home.clarity) == int(went_down.clarity) and home.get("inclusions", []) == went_down.get("inclusions", []):
			restored += 1
	check(restored == 20, "a staked reroll of Cut or Clarity comes off at the shaft head (%d of 20)" % restored)
	## The whole rail at once, and it steps clarity away from Clear on whichever side it leans.
	var whole_before: Array = u.rail.map(func(s: Variant) -> Array: return [int(s.carat), int(s.cut), int(s.clarity)] if s is Dictionary else [])
	var whole: Dictionary = DeepBoons.apply(quiet, u, offer_of.call(["REWARD_ALL"]), {}, rng)
	var clear: int = DeepContent.clear_index()
	var all_up: bool = true
	for index in range(u.rail.size()):
		if not u.rail[index] is Dictionary:
			continue
		var was: Array = whole_before[index]
		var now: Dictionary = u.rail[index]
		if int(now.carat) != mini(int(was[0]) + 1, DeepStone.carat_max()) or int(now.cut) != mini(int(was[1]) + 1, DeepPatterns.STEPS - 1):
			all_up = false
		if absi(int(now.clarity) - clear) <= absi(int(was[2]) - clear) and int(was[2]) != 0 and int(was[2]) != DeepContent.clarities().size() - 1:
			all_up = false
	check(whole.ok and all_up and whole.changed.size() >= 1, "The Whole Rail lifts every set stone: %s" % str(whole.get("message", "")))
	var bare: Dictionary = u.duplicate(true)
	bare.rail = [null, null, null, null, null]
	check(not DeepBoons.apply(quiet, bare, offer_of.call(["STAKE_CARAT"], ["socket"]), {}, rng).ok, "an empty rail is refused")
	var haul_before: int = u.haul.size()
	var raw: Dictionary = DeepBoons.apply(quiet, u, offer_of.call(["RAW_STONE"]), {}, rng)
	check(raw.ok and u.haul.size() == haul_before + 1 and bool(u.haul[u.haul.size() - 1].appraised), "A Read Stone joins the haul already read")
	var frail: Dictionary = DeepBoons.apply(quiet, u, offer_of.call(["FRAGILE_STONE"]), {}, rng)
	var loaned: Dictionary = u.haul[u.haul.size() - 1]
	check(frail.ok and DeepStone.is_fragile(loaned) and DeepStone.known_fragile(loaned) and bool(loaned.appraised),
		"A Fragile Find comes read, and is known to be fragile from the start")
	check(int(loaned.carat) > 0 and not DeepProfile.first_of_skill({"vault": {}}, loaned), "and it can never reach the vault")
	## And nothing a stake lent the rail rides the lift: a boosted stone taken out of its
	## socket and carried up in the haul arrives as the stone that went down.
	var lent: Dictionary = u.rail[heavy_at].duplicate(true)
	var lent_was: Dictionary = lent.staked.was.duplicate(true)
	var back: Dictionary = DeepStone.unstake(lent)
	check(not back.has("staked") and int(back.carat) == int(lent_was.carat) and int(back.cut) == int(lent_was.cut)
		and int(back.clarity) == int(lent_was.clarity) and back.inclusions == lent_was.inclusions,
		"a staked stone carried home comes back the way it went down (%d ct, not %d)" % [int(back.carat), int(u.rail[heavy_at].carat)])
	check(DeepBoons.apply(quiet, u, offer_of.call(["SOFT_ROCK"]), {}, rng).ok and int(u.run_mods.soft_rock) == 3, "Soft Rock is remembered for three fights")
	check(DeepBoons.apply(quiet, u, offer_of.call(["STEADY_HANDS"]), {}, rng).ok and int(u.run_mods.extra_rerolls.until_depth) == 4, "Steady Hands is remembered until the landing")
	var hp_before: int = int(u.hp)
	check(DeepBoons.apply(quiet, u, offer_of.call(["COST_WOUND"]), {}, rng).ok and int(u.hp) == hp_before - int(floor(hp_before * 0.3)), "A Bad Fall costs 30%% of current health (%d to %d)" % [hp_before, int(u.hp)])
	## A Wild Face and Hammered are charges on a die the player chooses (November 2026).
	var wild_offer: Dictionary = offer_of.call(["REWARD_WILD"], ["charges"]).merged({"charges": {"kind": "wild", "count": 1}}, true)
	var wild: Dictionary = DeepBoons.apply(quiet, u, wild_offer, {"dice": [str(u.dice[1].id)]}, rng)
	check(wild.ok and wild.dice.size() == 1 and u.bag_dice.is_empty() and u.dice[1].faces.any(func(f: Dictionary) -> bool: return str(f.kind) == "wild"),
		"a Wild Face turns a face of the die chosen wild, and adds no die")
	var shapes_before: Array = u.dice.map(func(d: Dictionary) -> String: return str(d.shape))
	var hammer_offer: Dictionary = offer_of.call(["HAMMERED"], ["charges"]).merged({"charges": {"kind": "resize", "count": 1}}, true)
	var hammered: Dictionary = DeepBoons.apply(quiet, u, hammer_offer, {"dice": [str(u.dice[2].id)]}, rng)
	var grown: Array = range(u.dice.size()).filter(func(i: int) -> bool: return str(u.dice[i].shape) != str(shapes_before[i]))
	check(hammered.ok and grown == [2] and u.dice.size() == 5 and u.bag_dice.is_empty(), "Hammered works the die chosen and adds no die: %s" % str(hammered.get("message", "")))
	check(not grown.is_empty() and DeepOddities.SIZES.find(str(u.dice[grown[0]].shape)) == DeepOddities.SIZES.find(str(shapes_before[grown[0]])) + 1, "a size bigger")
	check(not DeepBoons.validate({"name": "x", "group": "kit", "effects": [ {"kind": "die", "key": "D6"}]}, DeepContent.pack()).is_empty(), "no stake hands out a die")
	check(DeepContent.section("boons").keys().all(func(k: Variant) -> bool: return str(DeepContent.boon(str(k)).get("group", "")) in DeepBoons.GROUPS), "no long shots are left in the pack")
	## Terms never pair what they exclude, over many seeds.
	var bad_pairs: int = 0
	var terms_seen: int = 0
	for seed_value in range(40):
		var c: Dictionary = config(200 + seed_value, false)
		c.boons = true
		var s: Dictionary = DeepDescent.new_run(c)
		for pid in ["a", "b"]:
			for o in s.grubstake.offers[pid]:
				if str(o.kind) == "terms":
					terms_seen += 1
					if not DeepBoons._pairs(str(o.boons[0]), str(o.boons[1])):
						bad_pairs += 1
	check(terms_seen == 80 and bad_pairs == 0, "terms respect not_with over %d offers (%d bad)" % [terms_seen, bad_pairs])
	## Soft Rock halves the first fight's creatures and Steady Hands adds a reroll at depth 1.
	var fought: bool = false
	for seed_value in range(79, 110):
		var s: Dictionary = DeepDescent.new_run(config(seed_value, false))
		var offer: Dictionary = {}
		for candidate in s.offers:
			if str(candidate.kind) in ["fight", "elite"] and not bool(candidate.get("hidden", false)):
				offer = candidate
		if offer.is_empty():
			continue
		var staker: Dictionary = DeepDescent.player(s, "a")
		staker.run_mods = {"soft_rock": 3, "extra_rerolls": {"amount": 1, "until_depth": 4}}
		cmd(s, "a", "vote_tunnel", {"offer": offer.id})
		cmd(s, "b", "vote_tunnel", {"offer": offer.id})
		if not DeepDescent.in_battle(s):
			continue
		var b: Dictionary = DeepDescent.battle(s)
		var halved: bool = true
		for foe in b.enemies:
			if int(foe.hp) > int(foe.max_hp) / 2:
				halved = false
		check(halved and int(staker.run_mods.soft_rock) == 2, "Soft Rock opens the fight against cracked creatures and is spent by one")
		## A creature that hands rerolls out adds its own on top of the stake's.
		var gifts: int = b.enemies.filter(func(e: Dictionary) -> bool: return str(e.get("gimmick", "")) == "gift_rerolls").size()
		check(int(DeepBattle.player(b, "a").rerolls) == 3 + gifts, "Steady Hands gives Ardor a third reroll at depth 1 (%d, %d gifted)" % [int(DeepBattle.player(b, "a").rerolls), gifts])
		fought = true
		break
	check(fought, "a fight was found to test the run mods against")

func _test_mines() -> void:
	## The mines in order, each opening the next, and only the last without a bottom.
	var order: Array = DeepContent.mines_in_order()
	check(order[0] == "QUARRY" and order[order.size() - 1] == "RIFT" and order.size() == 7, "seven mines, the Quarry first and the Rift last: %s" % str(order))
	for index in range(order.size() - 1):
		check(str(DeepContent.mine(str(order[index])).get("next", "")) == str(order[index + 1]), "%s opens onto %s" % [order[index], order[index + 1]])
		check(DeepContent.mine_bottom(str(order[index])) > 0 and not DeepContent.is_endless(str(order[index])), "%s has a bottom" % order[index])
	check(DeepContent.is_endless("RIFT") and DeepContent.mine_bottom("RIFT") == 0, "the Rift has none")
	## Every skill outside the opals is found in exactly one mine's batch.
	var homes: Dictionary = {}
	for key in order:
		for skill in DeepContent.mine(str(key)).get("batch", []):
			homes[str(skill)] = int(homes.get(str(skill), 0)) + 1
	for skill in DeepContent.section("skills"):
		if str(DeepContent.skill(str(skill)).get("color", "")) == DeepContent.OPAL or DeepContent.is_transcendent(str(skill)):
			continue
		check(int(homes.get(str(skill), 0)) == 1, "%s belongs to exactly one mine's batch (%d)" % [skill, int(homes.get(str(skill), 0))])
	## A mine's pool is its own batch and the batches above it.
	var quarry_pool: Array = DeepForge.skill_pool(DeepContent.mine("QUARRY"))
	var seeps_pool: Array = DeepForge.skill_pool(DeepContent.mine("SEEPS"))
	check(quarry_pool.has("STRIKE") and quarry_pool.has("JACKPOT") and not quarry_pool.has("APEX") and not quarry_pool.has("ARSENIC"), "the Quarry holds only its own batch")
	check(seeps_pool.has("STRIKE") and seeps_pool.has("GRUDGE") and not seeps_pool.has("BIRTHRIGHT"), "the Seeps adds its batch to the Quarry's")
	check(DeepForge.skill_pool(DeepContent.mine("RIFT")).has("STAKE") and DeepForge.skill_pool(DeepContent.mine("RIFT")).has("BRAMBLE"), "the Rift holds every batch")
	## Carat stays inside each mine's band, however much luck is piled on.
	var rng: RandomNumberGenerator = DeepRng.streams(77).stones
	for key in order:
		var mine: Dictionary = DeepContent.mine(str(key))
		var band: Dictionary = DeepForge.carat_band(mine, 1)
		var heaviest: int = 0
		var over_soft: int = 0
		var rolls: int = 3000
		for i in range(rolls):
			var carat: int = DeepForge.roll_carat(rng, DeepForge.luck(mine, 24, 18.0), band)
			heaviest = maxi(heaviest, carat)
			if carat > int(band.soft):
				over_soft += 1
		check(heaviest <= int(band.cap), "%s never gives up a stone over %d carats (heaviest %d)" % [key, int(band.cap), heaviest])
		check(float(over_soft) / float(rolls) < 0.12, "%s rarely gives up one over %d, even on maxed luck (%d in %d)" % [key, int(band.soft), over_soft, rolls])
	var quarry: Dictionary = DeepContent.mine("QUARRY")
	var ordinary_over: int = 0
	for i in range(3000):
		if int(DeepForge.roll_stone(rng, quarry, 14, 0.0).carat) > 5:
			ordinary_over += 1
	check(ordinary_over < 90, "an ordinary find deep in the Quarry is over five carats less than one time in thirty (%d in 3000)" % ordinary_over)
	var rift: Dictionary = DeepContent.mine("RIFT")
	check(int(DeepForge.carat_band(rift, 1).cap) == 17 and int(DeepForge.carat_band(rift, 17).cap) == 19 and int(DeepForge.carat_band(rift, 400).cap) == DeepStone.carat_max(),
		"the Rift's cap climbs a carat a Warden, to the most a stone can weigh")
	## Deeper mines breed tougher creatures; the Rift keeps compounding.
	var tick_quarry: Dictionary = DeepCreatures.make("CAVE_TICK", "t", 5, 1, DeepDescent.creature_scale(quarry, 5))
	var tick_seeps: Dictionary = DeepCreatures.make("CAVE_TICK", "t", 5, 1, DeepDescent.creature_scale(DeepContent.mine("SEEPS"), 5))
	check(int(tick_seeps.max_hp) >= int(tick_quarry.max_hp) * 17 / 10 and float(tick_seeps.damage_mult) > 1.0, "a Seeps tick is far tougher than a Quarry one (%d vs %d)" % [int(tick_seeps.max_hp), int(tick_quarry.max_hp)])
	check(float(DeepDescent.creature_scale(rift, 17).hp) > float(DeepDescent.creature_scale(rift, 9).hp) * 1.9, "the Rift doubles its creatures' health every eight floors")
	## A run set down in a deeper mine (tests and bots only since December 2026) comes down with
	## the sockets each lapidary has opened filled from the vault and a purse. It is lent no
	## temporary stones and offered no dice swaps, and has no deep cards (`_test_deep_start`).
	var cfg: Dictionary = config(31, true)
	for entry in cfg.players:
		entry.rail = entry.rail + [stone("STRIKE", 3, 4, 3, "%s_fourth" % entry.id), stone("TEMPO", 3, 4, 3, "%s_fifth" % entry.id)]
	var quarry_run: Dictionary = DeepDescent.new_run(cfg.duplicate(true))
	check(quarry_run.players[0].rail[3] == null and int(quarry_run.players[0].ore) == 0 and quarry_run.players[0].temps.is_empty(), "a Quarry run fills three sockets, lends nothing and starts with no pyrite")
	var bought: Dictionary = cfg.duplicate(true)
	bought.players[0].sockets = 4
	var opened: Dictionary = DeepDescent.new_run(bought)
	check(str(opened.players[0].rail[3].get("id", "")) == "a_fourth" and opened.players[0].rail[4] == null and opened.players[1].rail[3] == null, "a socket bought fills from the vault, in the Quarry too, for whoever bought it")
	cfg.mine = "SEEPS"
	var seeps_run: Dictionary = DeepDescent.new_run(cfg)
	check(seeps_run.players[0].rail[3] == null and seeps_run.players.all(func(p: Dictionary) -> bool: return p.temps.is_empty() and p.get("dice_offers", []).is_empty()),
		"a Seeps run lends no temporary stone for a shut socket and offers no dice")
	check(int(seeps_run.players[0].ore) == int(DeepContent.mine("SEEPS").start_pyrite), "and starts with a purse")
	var empty_bought: Dictionary = bought.duplicate(true)
	empty_bought.mine = "SEEPS"
	empty_bought.players[0].rail[3] = null
	check(DeepDescent.new_run(empty_bought).players[0].temps.is_empty(), "nor for a socket bought and left empty")
	var worked: Dictionary = DeepDescent.new_run(config(616, true).merged({"mine": "FURNACE", "boons": true}, true))
	check(str(worked.phase) == "grubstake" and DeepDescent.dice_offers_left(DeepDescent.player(worked, "a")) == 0 and DeepDescent.temporary_left(DeepDescent.player(worked, "a")) == 0,
		"a Furnace start goes straight to its stakes")
	check(take_stake(worked, "a", 0).ok, "and a stake is taken at once")
	check(DeepDescent.new_run(config(616, true)).players[0].get("dice_offers", []).is_empty(), "the Quarry offers no dice")
	## The bench's reworking of a die (now a Bag of Dice's, `DeepBoons._bag_dice`) strays further
	## from its size the deeper the mine: about three in ten a size off in the Seeps, nearly
	## every one in the Geode.
	var sizes: Array = DeepOddities.SIZES
	for spec in [["SEEPS", 0.15, 0.45], ["GEODE", 0.9, 1.0]]:
		var tuning: Dictionary = DeepContent.mine(str(spec[0])).get("start_dice_offer", {})
		var strayed: int = 0
		var sides: int = 0
		for seed_value in range(30):
			var bench: RandomNumberGenerator = DeepRng.streams(700 + seed_value, ["outfit"]).outfit
			for die in dice("ARDOR", "s"):
				for side in [-1, 1]:
					sides += 1
					var offered: Dictionary = DeepDescent._offered_die(die, side * DeepDescent._offer_steps(bench, tuning), tuning, bench)
					if sizes.find(str(offered.shape)) != sizes.find(str(die.shape)):
						strayed += 1
		var share: float = float(strayed) / float(maxi(1, sides))
		check(share >= float(spec[1]) and share <= float(spec[2]), "%s reworked dice are a size off %.0f%% of the time" % [str(spec[0]), share * 100.0])
	check(int(seeps_run.schedule.boss) == DeepContent.mine_bottom("SEEPS") and seeps_run.schedule.wardens.size() == 3, "the Seeps plans its own shaft: %s" % str(seeps_run.schedule))
	## The boss's hall has a cage, and a way on into the next mine.
	var bottom: int = DeepContent.mine_bottom("QUARRY")
	var hall: Dictionary = DeepDescent.new_run(config(32, true))
	hall.phase = "landing"
	hall.depth = bottom
	hall.records.deepest = bottom
	hall.records.wardens = hall.schedule.wardens.duplicate()
	hall.records.boss = true
	hall.landing = {"depth": bottom, "warden_next": true, "cleared": true, "respites": {}}
	check(DeepDescent.in_boss_hall(hall) and DeepDescent.is_conquered(hall), "the party stands in the boss's hall, the mine conquered")
	var ride: Dictionary = hall.duplicate(true)
	ride.players[0].ore = DeepDescent.lift_cost(ride)
	## The respite was taken at this landing before the boss was fought; it does not shut the
	## cage the fight opened.
	ride.players[0].respite = "rest"
	ride.players[1].respite = "wish"
	check(cmd(ride, "a", "choose", {"choice": "lift"}).ok, "a respite taken before the boss does not keep anyone off its cage")
	ride.players[1].downed = true
	check(not cmd(ride, "b", "choose", {"choice": "lift"}).ok, "a lapidary who is down has no vote")
	ride.players[1].downed = false
	cmd(ride, "b", "choose", {"choice": "lift"})
	check(ride.phase == "over" and ride.outcome == "conquered", "the boss's hall has a cage, and riding it up conquers the mine")
	var on: Dictionary = hall.duplicate(true)
	on.players[0].ore = 40
	on.players[0].hp = 7
	on.players[0].haul.append(stone("APEX", 2, 2, 3, "carried_apex"))
	## The fork (December 2026): two mines on offer, and the way down names one of them.
	var forks: Array = DeepDescent.fork_offers(on)
	check(forks.size() == 2, "two mines on offer from the Quarry's hall: %s" % str(forks))
	check(not cmd(on, "a", "choose", {"choice": "descend"}).ok, "with two on offer, pushing on must name its mine")
	var into: String = str(forks[1])
	check(cmd(on, "a", "choose", {"choice": "descend", "via": into}).ok, "pushing on is a choice at the boss's hall")
	var pushed: Dictionary = cmd(on, "b", "choose", {"choice": "descend", "via": into})
	check(pushed.ok and str(pushed.event.get("next_mine", "")) == "QUARRY" and str(pushed.event.get("into", "")) == into and on.mine == into and on.depth == 0 and on.phase == "tunnels" and not on.offers.is_empty(),
		"both pushing on carries the party into the top of the mine they named")
	check(int(on.carried) == bottom and int(on.heat) == int(DeepContent.constant("chain_heat", 2)) and on.mines_done.size() == 1 and bool(on.mines_done[0].boss) and int(on.mines_done[0].get("slot", 0)) == 1, "the mine above is carried in the record, with its place in the run")
	check(int(on.players[0].ore) == 40 and int(on.players[0].hp) == 7 and on.players[0].haul.size() == 1, "and everything carried comes along: the purse, the wounds, the haul")
	check(int(on.schedule.boss) == int(DeepDescent.slot_tuning(2).depth) and on.records.wardens.is_empty() and not bool(on.records.boss) and DeepDescent.run_slot(on) == 2, "the mine below keeps its own records, as long as its place in the run sets")
	on.depth = 2
	check(DeepDescent.lift_cost(on) == roundi(float(DeepContent.constant("lift_ore_per_depth", 10.5)) * (bottom + 2) * 2), "the winch charges for every floor down from the workshop")
	var summary: Dictionary = DeepDescent.results(on)
	check(summary.mines.size() == 2 and summary.mines[0].mine == "QUARRY" and summary.mines[1].mine == into and summary.from_mine == "QUARRY", "the results write a record for each mine")
	## A fight in the pushed-on Seeps is bred for its heat.
	var streams: Dictionary = DeepDescent.streams_of(on)
	on.phase = "chamber"
	on.depth = 3
	on.chamber = {"kind": "fight", "depth": 3, "settled": false}
	DeepDescent._start_fight(on, streams, false, "")
	check(int(on.chamber.battle.threat) == 3 + int(on.heat) and int(on.chamber.battle.depth) == 3, "its creatures are bred for depth %d" % int(on.chamber.battle.threat))
	## The Rift's Wardens take their turns, and there is no bottom to it. In a run saved before
	## forks (no `shape`) they come in the content's order; a run that branches puts the bosses
	## it passed by first (`_test_run_shape`).
	var deep: Dictionary = DeepDescent.new_run(config(33, true))
	deep.erase("shape")
	deep.mine = "RIFT"
	deep.schedule = DeepDescent.plan_shaft(DeepRng.streams(33).tunnels, rift)
	check(DeepDescent.run_is_warden(deep, 8) and DeepDescent.run_is_warden(deep, 48) and not DeepDescent.run_is_boss(deep, 48), "a Warden every eighth floor of the Rift, none of them the last")
	check(DeepDescent.warden_key(deep, 8) == "THE_DRILL" and DeepDescent.warden_key(deep, 16) == "THE_UNDERTOW" and DeepDescent.warden_key(deep, 24) == "THE_PRISMARCH"
		and DeepDescent.warden_key(deep, 32) == "THE_HEARTROT" and DeepDescent.warden_key(deep, 48) == "THE_KILN_WYRM" and DeepDescent.warden_key(deep, 56) == "THE_HOLLOW_CROWN" and DeepDescent.warden_key(deep, 64) == "THE_DRILL", "the Rift remembers the bosses above it, in order")
	check(DeepDescent.warden_key(deep, 40) == "THE_UNMADE" and DeepDescent.warden_key(deep, 80) == "THE_UNMADE" and DeepDescent.warden_key(deep, 88) == "THE_PRISMARCH", "and every fifth Rift Warden is the Unmade")

func hazard_config(seed_value: int, tier: int, mine: String = "QUARRY") -> Dictionary:
	var made: Dictionary = config(seed_value, true)
	made.hazard = tier
	made.mine = mine
	return made

func _test_hazard_ladder() -> void:
	## The ladder (docs/HAZARDS.md): twenty tiers, each carrying every one below it.
	check(DeepContent.hazard_max() == 20 and DeepContent.hazard_tiers().size() == 20, "twenty Hazard tiers")
	check(DeepContent.hazard_keys(3) == ["OLD_BLOOD", "COLD_START", "SHORT_REST"], "tier 3 carries the first three: %s" % str(DeepContent.hazard_keys(3)))
	check(DeepContent.hazard_tier(20).get("key", "") == "CROWNS_COURT" and DeepContent.hazard_tier(21).is_empty() and DeepContent.hazard_tier(0).is_empty(), "tier 20 adds Crown's Court, and there is nothing past either end")
	check(DeepContent.validate(DeepContent.pack()).is_empty(), "the pack with its ladder is valid")
	## Heavier stones: the Hollow's band reaches 24 at the top of the ladder, the Quarry's barely moves.
	var hollow: Dictionary = DeepContent.mine("GEODE")
	var quarry: Dictionary = DeepContent.mine("QUARRY")
	var top: Dictionary = DeepForge.carat_band(DeepForge.at_hazard(hollow, 20), 1)
	check(int(top.cap) == 24 and int(top.soft) == 19 and is_equal_approx(float(top.pressure), 65.0), "the Hollow on Hazard 20 runs 19 / 24 with pressure 65: %s" % str(top))
	check(int(DeepForge.carat_band(DeepForge.at_hazard(quarry, 20), 1).cap) == 8, "the Quarry's cap rises by one")
	check(not DeepForge.carat_band(hollow, 1).has("pressure") and int(DeepForge.carat_band(hollow, 1).cap) == 17, "tier 0 is the band as it was")
	check(is_equal_approx(DeepForge.luck(DeepForge.at_hazard(hollow, 20), 24) - DeepForge.luck(hollow, 24), 8.0), "Hazard 20 rolls with eight more luck")
	var rng: RandomNumberGenerator = DeepRng.streams(91).stones
	var heaviest: int = 0
	var full: int = 0
	var lifted: Dictionary = DeepForge.at_hazard(hollow, 20)
	for i in range(20000):
		var carat: int = DeepForge.roll_carat(rng, DeepForge.luck(lifted, 30, 3.0), top)
		heaviest = maxi(heaviest, carat)
		if carat == 24:
			full += 1
	check(heaviest == 24 and full > 100 and full < 1500, "an elite in the Hollow on Hazard 20 finds a 24-carat stone now and then (%d in 20000)" % full)
	var stone_found: Dictionary = DeepForge.roll_stone(rng, lifted, 12, 0.0, {"source": "test"})
	check(int(stone_found.provenance.get("hazard", 0)) == 20, "a stone remembers the tier it was found on")
	check(not DeepForge.roll_stone(rng, hollow, 12, 0.0, {"source": "test"}).provenance.has("hazard"), "and an ordinary one says nothing of it")
	## The day's gold scales with the tier, and a later dig pays only what it adds.
	var profile: Dictionary = DeepProfile.new_profile("Ada")
	profile.mines.QUARRY.boss = true
	var date: String = "2026-10-14"
	var first: Dictionary = DeepEconomy.settle_daily(profile, {"score": 500}, date, 4)
	check(int(first.paid) == int(floor(DeepEconomy.daily_payout(500) * 1.2)), "Hazard 4 pays the day's gold times 1.2 (%d)" % int(first.paid))
	var again: Dictionary = DeepEconomy.settle_daily(profile, {"score": 500}, date, 10)
	check(int(again.paid) == DeepEconomy.daily_gold(500, 10) - int(first.paid) and int(again.paid) > 0, "the same score on Hazard 10 pays only the difference (%d)" % int(again.paid))
	check(is_equal_approx(DeepEconomy.daily_gold_mult(20), 2.0), "twice the gold at Hazard 20")

func _test_hazard_runs() -> void:
	## A run carries its tier and every hazard under it, fixed when it sets out.
	var plain: Dictionary = DeepDescent.new_run(config(500, true))
	check(DeepDescent.hazard_tier(plain) == 0 and not plain.has("hazard_mods") and not DeepDescent.has_mod(plain, "OLD_BLOOD"), "an ordinary run carries no hazard")
	var six: Dictionary = DeepDescent.new_run(hazard_config(500, 6))
	check(DeepDescent.hazard_tier(six) == 6 and six.hazard_mods.size() == 6 and DeepDescent.has_mod(six, "NARROW_SHAFT") and not DeepDescent.has_mod(six, "WARDENS_PRIDE"), "a Hazard 6 run carries six hazards")
	var ada: Dictionary = six.players[0]
	check(int(ada.hp) == int(ada.max_hp), "nothing on Hazard 6 takes health at the start (%d of %d)" % [int(ada.hp), int(ada.max_hp)])
	## Narrow Shaft: only the first three stones set go down, left to right; empty sockets do not count.
	var heavy: Dictionary = hazard_config(502, 6)
	heavy.players[0].sockets = 6
	heavy.players[0].rail = [stone("STRIKE", 20, 4, 3, "n_strike"), null, stone("GUARD", 20, 4, 3, "n_guard"), stone("MEND", 20, 4, 3, "n_mend"), stone("CLEAVE", 20, 4, 3, "n_cleave"), stone("CRUSH", 20, 4, 3, "n_crush")]
	var narrow: Dictionary = DeepDescent.player(DeepDescent.new_run(heavy), "a")
	var went: Array = narrow.rail.filter(func(each: Variant) -> bool: return each is Dictionary).map(func(each: Dictionary) -> String: return str(each.skill))
	check(went == ["STRIKE", "GUARD", "MEND"] and int(narrow.loadout_stones) == 3 and is_zero_approx(float(narrow.loadout_luck)), "Narrow Shaft takes the first three stones down and leaves the rest: %s" % str(went))
	check(DeepDescent.left_behind(heavy.players[0].rail, 6, DeepDescent.rail_limit(6)) == [4, 5] and DeepDescent.left_behind(heavy.players[0].rail, 6, DeepDescent.rail_limit(5)).is_empty(), "the sockets left home are the ones past the third stone, and none below the tier")
	var five: Dictionary = hazard_config(502, 5)
	five.players[0].sockets = 6
	five.players[0].rail = heavy.players[0].rail
	check(DeepDescent.player(DeepDescent.new_run(five), "a").rail.filter(func(each: Variant) -> bool: return each is Dictionary).size() == 5, "below Narrow Shaft every stone goes down")
	check(int(ada.run_mods.get("first_turn_rerolls", 0)) == -1, "Cold Start takes a reroll from every fight's first turn")
	check(int(DeepDescent.mine_of(six).get("hazard", 0)) == 6 and not DeepDescent.mine_of(plain).has("hazard"), "the rock knows the tier")
	## A Cursed Run on the day and on the tier adds up.
	var cursed: Dictionary = DeepDescent.new_run(hazard_config(501, 19))
	cursed.daily = {"date": "2026-10-14", "rail": "LENT_RAIL", "mods": ["CURSED_RUN"]}
	check(DeepDescent.mod_count(cursed, "CURSED_RUN") == 2, "the day's Cursed Run and the tier's count twice")
	## Short Rest and Festering Air: resting gives back 25%, cut by a fifth.
	var sixteen: Dictionary = DeepDescent.new_run(hazard_config(502, 16))
	var resting: Dictionary = sixteen.players[0]
	resting.hp = 1
	var share: int = int(ceil(float(resting.max_hp) * 0.25)) * 80 / 100
	check(DeepDescent.rest_amount(resting, sixteen) == share, "a rest on Hazard 16 gives back %d (%d)" % [share, DeepDescent.rest_amount(resting, sixteen)])
	## Old Blood breeds the creatures ten floors deeper; Early Enrage, Bigger Teeth and
	## Champions reach the fight.
	var fight: Dictionary = DeepDescent.new_run(hazard_config(503, 10))
	fight.phase = "chamber"
	fight.depth = 3
	var streams: Dictionary = DeepDescent.streams_of(fight)
	DeepDescent._start_fight(fight, streams, true, "")
	var b: Dictionary = DeepDescent.battle(fight)
	check(int(b.threat) == 13, "Old Blood: creatures on floor 3 are bred for floor 13 (%d)" % int(b.threat))
	check(DeepBattle.enrage_turn(b) == 6 and DeepBattle.enrage_step(b) == 3, "Early Enrage: turn 6, three a turn")
	check(b.enemies.all(func(f: Dictionary) -> bool: return int(f.get("dice_upgrade", 0)) == 1), "Bigger Teeth: every creature's dice are a size up")
	check(b.enemies.filter(func(f: Dictionary) -> bool: return not str(f.get("champion", "")).is_empty()).size() == 1, "Champions: one creature in an elite fight is a champion")
	## Gauntlet and Dark Mouths on the map.
	var dark: Dictionary = DeepDescent.new_run(hazard_config(504, 17))
	var dark_streams: Dictionary = DeepDescent.streams_of(dark)
	var two_dark: bool = false
	for _stretch in range(6):
		DeepDescent._chart(dark, dark_streams)
		var rows: Array = dark.map.rows
		check(rows[rows.size() - 1].all(func(id: Variant) -> bool: return str(dark.map.nodes[str(id)].kind) == "elite"), "Gauntlet: the floor before the landing is all elites")
		for row in rows:
			var hidden: int = row.filter(func(id: Variant) -> bool: return bool(dark.map.nodes[str(id)].hidden)).size()
			check(hidden < row.size() or row.size() == 1, "Dark Mouths never hides a whole floor")
			two_dark = two_dark or hidden == 2
		dark.depth = int(dark.map.to)
	check(two_dark, "Dark Mouths hides two on a floor now and then")
	## Escorts and Crown's Court: the Hollow Crown on Hazard 20 fights beside a remembered boss.
	## Since December 2026 the boss above the Rift is whichever stands in the run's last mine:
	## the Geode is set down there (`slot`), as the third mine of the run.
	var court_cfg: Dictionary = hazard_config(505, 20, "GEODE")
	court_cfg.slot = DeepDescent.run_mines()
	var court: Dictionary = DeepDescent.new_run(court_cfg)
	court.depth = 32
	court.phase = "chamber"
	DeepDescent._start_fight(court, DeepDescent.streams_of(court), false, "THE_HOLLOW_CROWN")
	var hall: Dictionary = DeepDescent.battle(court)
	var bosses: Array = hall.enemies.filter(func(f: Dictionary) -> bool: return bool(f.get("warden", false)))
	check(bosses.size() == 2 and str(bosses[0].key) == "THE_HOLLOW_CROWN" and not str(bosses[1].get("remembered", "")).is_empty(), "Crown's Court: a remembered boss stands beside the Crown: %s" % str(bosses.map(func(f: Dictionary) -> String: return str(f.name))))
	check(hall.enemies.size() <= DeepBattle.max_creatures(), "and the hall never holds more than %d" % DeepBattle.max_creatures())
	check(bosses.all(func(f: Dictionary) -> bool: return int(f.statuses.get("ward", 0)) >= 2), "Warden's Pride: the bosses come in behind two Ward")
	var escorted: Dictionary = DeepDescent.new_run(hazard_config(506, 14))
	escorted.depth = 8
	escorted.phase = "chamber"
	DeepDescent._start_fight(escorted, DeepDescent.streams_of(escorted), false, "THE_FOREMAN")
	check(DeepDescent.battle(escorted).enemies.size() == 2, "Escorts: the Foreman brings a creature from the Quarry's deepest band")
	## The results carry the tier home.
	check(int(DeepDescent.results(six).get("hazard", 0)) == 6 and not DeepDescent.results(plain).has("hazard"), "the results say which tier the run was on")

func _test_hazard_progress() -> void:
	## Every tier keeps its own map, starting from the Quarry; reaching the Rift opens the next.
	var profile: Dictionary = DeepProfile.new_profile("Ada")
	check(DeepProfile.hazard_top(profile) == 0, "nobody starts with a Hazard tier")
	for key in DeepContent.mines_in_order():
		profile.mines[str(key)].unlocked = true
	check(DeepProfile.upgrade(profile) and DeepProfile.hazard_top(profile) == 1, "a profile that has reached the Rift is given Hazard 1")
	check(DeepProfile.open_mines(profile, 1) == ["QUARRY"] and DeepProfile.open_mines(profile, 0).size() == 7, "Hazard 1 opens on the Quarry alone")
	var won: Dictionary = {"mine": "QUARRY", "outcome": "conquered", "hazard": 1, "depth": 16, "deepest": 16, "wardens": [8, 12], "players": {"a": {}},
		"mines": [{"mine": "QUARRY", "deepest": 16, "wardens": [8, 12], "boss": true}]}
	var applied: Dictionary = DeepProfile.apply_result(profile, won, "a")
	check(DeepProfile.open_mines(profile, 1) == ["QUARRY", "SEEPS"], "the Drill beaten on Hazard 1 opens the Seeps on Hazard 1")
	check(applied.unlocked.any(func(u: Dictionary) -> bool: return str(u.get("mine", "")) == "SEEPS" and int(u.get("hazard", 0)) == 1), "and says so")
	check(int(profile.mines.QUARRY.runs) == 0, "the ordinary map's records are untouched")
	check(int(profile.history.back().get("hazard", 0)) == 1, "the history remembers the tier")
	## The Hollow's boss on the highest tier opens the Rift there, and the next tier.
	var hollow: Dictionary = {"mine": "GEODE", "outcome": "conquered", "hazard": 1, "depth": 32, "deepest": 32, "wardens": [12, 24], "players": {"a": {}},
		"mines": [{"mine": "GEODE", "deepest": 32, "wardens": [12, 24], "boss": true}]}
	var reached: Dictionary = DeepProfile.apply_result(profile, hollow, "a")
	check(DeepProfile.hazard_top(profile) == 2 and reached.unlocked.any(func(u: Dictionary) -> bool: return int(u.get("tier", 0)) == 2), "reaching the Rift on Hazard 1 opens Hazard 2")
	check(DeepProfile.open_mines(profile, 2) == ["QUARRY"], "and Hazard 2 starts from the Quarry again")
	## Reaching it again on a lower tier opens nothing more.
	DeepProfile.apply_result(profile, {"mine": "GEODE", "outcome": "conquered", "hazard": 0, "depth": 32, "players": {"a": {}}, "mines": [{"mine": "GEODE", "deepest": 32, "wardens": [], "boss": true}]}, "a")
	check(DeepProfile.hazard_top(profile) == 2, "a lower tier's Rift opens nothing more")
	## The party plays a tier everyone has, and a mine everyone has opened on it.
	var guest: Dictionary = {"hazard_top": 3, "hazard_open": ["QUARRY", "SEEPS"]}
	check(DeepSession.member_open_mines(guest, 2).size() == 7 and DeepSession.member_open_mines(guest, 3) == ["QUARRY", "SEEPS"], "a member has every mine below their highest tier, and their own on it")
	check(DeepSession.clean_member_fields({"hazard_top": 99.0, "hazard_open": ["QUARRY", "NOWHERE"]}) == {"hazard_top": 20}, "a member's tier is clamped and unknown mines are dropped")

func _test_bestiary() -> void:
	## Every creature in the pack is filed under one mine, has somewhere it is found, and the
	## creatures that only walk in beside another follow it on its page.
	var order: Array = DeepBestiary.order()
	check(order.size() == DeepContent.section("creatures").size(), "every creature is in the bestiary once: %d of %d" % [order.size(), DeepContent.section("creatures").size()])
	for key in DeepContent.section("creatures"):
		check(order.count(str(key)) == 1, "%s is filed exactly once" % key)
		check(not DeepBestiary.haunts(str(key)).is_empty(), "%s is found somewhere" % key)
	for mine in DeepContent.mines_in_order():
		check(not DeepBestiary.in_mine(str(mine)).is_empty(), "%s has creatures of its own" % mine)
	var veins: Array = DeepBestiary.in_mine("GLASS_VEINS")
	check(veins.find("PRISM") == veins.find("THE_PRISMARCH") + 1, "the Prism follows the Prismarch on its page: %s" % str(veins))
	check(DeepBestiary.role("THE_DRILL") == "boss" and DeepBestiary.role("THE_FOREMAN") == "warden" and DeepBestiary.role("PRISM") == "escort" and DeepBestiary.role("CAVE_TICK") == "creature",
		"roles: a boss, a Warden, an escort and an ordinary creature")
	check(DeepBestiary.haunts("THE_DRILL").any(func(h: Dictionary) -> bool: return str(h.kind) == "remembered" and str(h.mine) == "RIFT"), "the Drill is also remembered in the Rift")
	check(DeepBestiary.haunts("RAIL_RAT").any(func(h: Dictionary) -> bool: return str(h.kind) == "summoned" and str(h.by) == "THE_DRILL"), "the Rail Rat is called in by the Drill")
	var clouder: Array = DeepBestiary.haunts("CLOUDER").filter(func(h: Dictionary) -> bool: return str(h.mine) == "QUARRY")
	check(clouder.size() == 1 and int(clouder[0].from) == 5 and int(clouder[0].to) == 16, "the Quarry's bands draw the Clouder from depth 5 to the bottom, as one stretch: %s" % str(clouder))
	## A fight settled: what was called in is met, what fell is slain, and a lost fight is lost
	## once to each kind still standing (not to what fled).
	var fight: Dictionary = {"mine": "QUARRY", "depth": 6}
	var foes: Array = [{"key": "CAVE_TICK", "hp": 0}, {"key": "CAVE_TICK", "hp": 5}, {"key": "CAVE_TICK", "hp": 3}, {"key": "MAGPIE", "hp": 4, "fled": true}]
	DeepBestiary.met(fight, foes)
	foes.append({"key": "RAIL_RAT", "hp": 0, "summoned": true})
	DeepBestiary.settled(fight, foes, "defeat")
	var tick: Dictionary = fight.bestiary.CAVE_TICK
	check(int(tick.met) == 3 and int(tick.slain) == 1 and int(tick.lost) == 1 and int(tick.mines.QUARRY) == 6, "three ticks met, one slain, the fight lost to them once: %s" % str(tick))
	check(int(fight.bestiary.RAIL_RAT.met) == 1 and int(fight.bestiary.RAIL_RAT.slain) == 1, "a rat called in is met when the fight ends: %s" % str(fight.bestiary.RAIL_RAT))
	check(int(fight.bestiary.MAGPIE.met) == 1 and int(fight.bestiary.MAGPIE.slain) == 0 and int(fight.bestiary.MAGPIE.lost) == 0, "a magpie that fled is neither slain nor a winner: %s" % str(fight.bestiary.MAGPIE))
	## A whole run writes it down, and the run's results carry it home. A run without keystones:
	## this is the bestiary's count of one walked run, and it wants its walker to beat the first
	## Warden as it always has (the key rock's price and Momentum on the Foreman change that fight).
	var plain_run: Dictionary = config(202, true)
	plain_run.keystones = false
	var state: Dictionary = DeepDescent.new_run(plain_run)
	var guard: int = 0
	while str(state.phase) != "over" and guard < 600:
		guard += 1
		if str(state.phase) == "landing" and state.depth > 8 and not bool(state.landing.get("cleared", false)) and state.records.wardens.has(8):
			state.players[0].ore = int(state.players[0].ore) + DeepDescent.lift_cost(state)
			_rest_all(state)
			for unit in state.players:
				cmd(state, str(unit.id), "choose", {"choice": "lift"})
		else:
			_advance_once(state)
	check(state.phase == "over" and int(state.records.fights) > 1, "the run ends after several fights (%d)" % int(state.records.fights))
	var seen: Dictionary = state.get("bestiary", {})
	var met_total: int = 0
	for key in seen:
		check(not DeepContent.creature(str(key)).is_empty(), "%s met on the run is a creature" % key)
		check(int(seen[key].slain) <= int(seen[key].met), "%s was not slain more often than met" % key)
		check(seen[key].mines.keys() == ["QUARRY"], "%s was met in the Quarry: %s" % [key, str(seen[key].mines)])
		met_total += int(seen[key].met)
	check(met_total >= int(state.records.fights), "every fight met at least one creature: %d over %d fights" % [met_total, int(state.records.fights)])
	check(seen.has("THE_FOREMAN") and int(seen.THE_FOREMAN.met) == 1 and int(seen.THE_FOREMAN.slain) == 1, "the first Warden met and slain once: %s" % str(seen.get("THE_FOREMAN", {})))
	var results: Dictionary = DeepDescent.results(state)
	check(JSON.stringify(results.get("bestiary", {})) == JSON.stringify(seen), "the results carry what the party met")
	## Home: the first time, everything is new; the second time, only the numbers grow.
	var profile: Dictionary = DeepProfile.new_profile("Ada")
	var applied: Dictionary = DeepProfile.apply_result(profile, results, "a")
	check(applied.get("first_met", []).size() == seen.size(), "every creature met is new to the profile: %s" % str(applied.get("first_met", [])))
	check(DeepBestiary.fresh_count(profile) == seen.size() and DeepBestiary.known(profile, "THE_FOREMAN"), "and marked new until looked at")
	check(not str(DeepBestiary.entry(profile, "THE_FOREMAN").get("first", "")).is_empty(), "the day it was first met is written down")
	results.run_id = "again"
	var twice: Dictionary = DeepProfile.apply_result(profile, results, "a")
	check(twice.get("first_met", []).is_empty() and int(DeepBestiary.entry(profile, "THE_FOREMAN").met) == 2 and int(DeepBestiary.entry(profile, "THE_FOREMAN").slain) == 2, "a second run adds to the record and is new to nobody")
	check(DeepBestiary.unfresh(profile, "THE_FOREMAN") and not DeepBestiary.unfresh(profile, "THE_FOREMAN") and DeepBestiary.fresh_count(profile) == seen.size() - 1, "looking at it once takes the mark off")
	check(DeepBestiary.known_count(profile) == seen.size(), "the bestiary counts what was met: %d" % DeepBestiary.known_count(profile))
	## An older profile gains an empty bestiary; a creature no longer in the pack is skipped.
	var old: Dictionary = DeepProfile.new_profile("Old")
	old.erase("bestiary")
	check(DeepProfile.upgrade(old) and old.get("bestiary", null) is Dictionary, "an older profile gains a bestiary")
	check(DeepBestiary.merge(old, {"NO_SUCH_THING": {"met": 1}}).is_empty() and old.bestiary.is_empty(), "a creature no longer in the pack is not written down")

func _test_gamblers_pots() -> void:
	## Two Gamblers in one party, with someone else in the first seat: each stakes from his own
	## bank, and a won fight hands each his own pot back. Nobody is paid another's stake.
	var players: Array = []
	for spec in [["a", "ARDOR"], ["b", "FLORIN"], ["c", "FLORIN"]]:
		players.append({"id": spec[0], "name": spec[0], "character": spec[1], "rail": [], "dice": dice(str(spec[1]), str(spec[0]))})
	var state: Dictionary = DeepDescent.new_run({"seed": 11, "mine": "QUARRY", "boons": false, "players": players})
	var banks: Array = [100, 200, 300]
	for index in range(3):
		state.players[index].ore = banks[index]
	state.depth = 1
	state.phase = "chamber"
	DeepDescent._start_fight(state, DeepDescent.streams_of(state), false, "")
	var fighters: Array = state.chamber.battle.players
	check(fighters.all(func(f: Dictionary) -> bool: return int(f.pot) == 0), "nobody sits down with a stake: %s" % str(fighters.map(func(f: Dictionary) -> int: return int(f.pot))))
	DeepBattle.stake(fighters[1], 15)
	DeepBattle.stake(fighters[2], 40)
	var settle: Dictionary = DeepDescent._settle_fight(state, "victory")
	var paid: Array = []
	for index in range(3):
		var unit: Dictionary = state.players[index]
		paid.append(int(unit.ore) - int(banks[index]))
		check(int(settle.rewards.get(str(unit.id), {}).get("ore", -1)) == int(unit.ore) - int(banks[index]), "%s is paid what the spoils say" % str(unit.id))
	check(paid[0] == paid[1] and paid[1] == paid[2] and paid[0] > 0, "every pot goes back to the Gambler who staked it, so all three end up the same fight's pay ahead: %s" % str(paid))

func _test_tally() -> void:
	## The tally rides into a fight and back to the run when it settles, counts what the purse
	## paid, names every player in the results, and comes home with the run's record.
	var state: Dictionary = DeepDescent.new_run(config(200, true))
	var guard: int = 0
	var fought: bool = false
	while str(state.phase) != "over" and guard < 600:
		guard += 1
		if str(state.phase) == "landing" and state.depth > 8 and not bool(state.landing.get("cleared", false)):
			state.players[0].ore = int(state.players[0].ore) + DeepDescent.lift_cost(state)
			_rest_all(state)
			for unit in state.players:
				cmd(state, str(unit.id), "choose", {"choice": "lift"})
		else:
			_advance_once(state)
		if not fought and int(state.players[0].stats.get("fights", 0)) == 1 and not DeepDescent.in_battle(state):
			fought = true
			var first: Dictionary = state.players[0].stats
			check(int(first.get("damage", 0)) > 0 and int(first.get("turns", 0)) > 0 and not first.get("gems", {}).is_empty(), "the fight's tally came back to the run: %s" % str(first))
	check(fought and state.phase == "over", "the tally run ends (guard %d)" % guard)
	var ada: Dictionary = state.players[0]
	check(int(ada.stats.get("fights", 0)) >= 2 and int(ada.stats.get("wardens", 0)) == 1, "fights and the Warden are counted: %d / %d" % [int(ada.stats.get("fights", 0)), int(ada.stats.get("wardens", 0))])
	check(int(ada.stats.get("spent", 0)) > 0, "the lift fare is counted as pyrite spent: %d" % int(ada.stats.get("spent", 0)))
	var results: Dictionary = DeepDescent.results(state)
	check(str(results.players.a.name) == "Ada" and str(results.players.a.character) == "ARDOR" and int(results.players.a.stats.fights) == int(ada.stats.fights), "the results name each player with their tally")
	var profile: Dictionary = DeepProfile.new_profile("Ada")
	DeepProfile.apply_result(profile, results, "a")
	var entry: Dictionary = profile.history.back()
	check(int(entry.get("stats", {}).get("fights", 0)) == int(ada.stats.fights), "the run's record keeps the tally")
	check(entry.get("party", []).size() == 2 and str(entry.party[1].name) == "Bo" and int(entry.party[1].stats.get("fights", 0)) > 0, "and the party's: %s" % str(entry.get("party", [])))
	## A run begun before the tally was kept is read whole.
	var old: Dictionary = {"id": "x", "side": "player", "stats": {"damage": 5, "fights": 1}}
	var whole: Dictionary = DeepBattle.stats_of(old)
	check(int(whole.damage) == 5 and int(whole.fights) == 1 and whole.gems.is_empty() and whole.has("best_hit"), "an old tally is made whole: %s" % str(whole))

func _won_fight(state: Dictionary, elite: bool, quality: int = 0) -> Dictionary:
	## A fight begun and won at once: the spoils are laid out as a real win lays them.
	state.phase = "chamber"
	state.chamber = {"kind": "elite" if elite else "fight", "depth": state.depth, "settled": false}
	var streams: Dictionary = DeepDescent.streams_of(state)
	DeepDescent._start_fight(state, streams, elite, "")
	state.rng = DeepRng.save(streams)
	for fighter in state.chamber.battle.players:
		fighter.quality_bonus = quality
	return DeepDescent._settle_fight(state, "victory")

func _test_spoils_and_chart() -> void:
	## The spoils (review cards R1, R4, B1): three cards after a won fight, one taken or all
	## skipped; a stone card after two dry fights; an elite's stone of a rail color.
	var state: Dictionary = DeepDescent.new_run(config(3301, true))
	state.depth = 2
	var settle: Dictionary = _won_fight(state, false)
	var offer: Dictionary = DeepDescent.spoils_of(state, "a")
	var cards: Array = offer.get("cards", [])
	check(cards.size() == 3 and str(cards[2].kind) == "ore" and int(cards[2].ore) > 0, "a won fight lays out three cards, the last more pyrite: %s" % str(cards.map(func(c: Dictionary) -> String: return str(c.kind))))
	check(cards.any(func(c: Dictionary) -> bool: return str(c.kind) == "die" and c.has("after") and DeepOddities.find_die(DeepDescent.player(state, "a"), str(c.die_id)).size() > 0), "one card is a die's work, named in full")
	check(cards.all(func(c: Dictionary) -> bool: return str(c.kind) != "stone" or bool(c.stone.get("appraised", false))), "a stone card is read")
	check(settle.rewards.a.has("spoils") and not DeepDescent.spoils_of(state, "b").is_empty(), "everyone standing gets spoils of their own")
	var purse: int = int(DeepDescent.player(state, "a").ore)
	var taken: Dictionary = cmd(state, "a", "spoils", {"pick": 2})
	check(taken.ok and int(DeepDescent.player(state, "a").ore) == purse + int(cards[2].ore) and DeepDescent.spoils_of(state, "a").is_empty(), "the pyrite card pays on top, and the spoils are done")
	check(not cmd(state, "a", "spoils", {"pick": 0}).ok, "and cannot be taken twice")
	## The pyrite card is a share of the fight's base pay only, never of the pyrite the
	## player's gems and dice made in it (owner, November 17, 2026).
	var rich: Dictionary = DeepDescent.new_run(config(3301, true))
	rich.depth = 2
	rich.phase = "chamber"
	rich.chamber = {"kind": "fight", "depth": rich.depth, "settled": false}
	var rich_streams: Dictionary = DeepDescent.streams_of(rich)
	DeepDescent._start_fight(rich, rich_streams, false, "")
	rich.rng = DeepRng.save(rich_streams)
	rich.chamber.battle.players[0].gold = 400
	var rich_settle: Dictionary = DeepDescent._settle_fight(rich, "victory")
	var base_pay: int = int(DeepContent.constant("ore_per_fight", 20)) + 2
	var share: int = maxi(5, int(ceil(float(base_pay) * float(DeepContent.constant("spoils_pyrite_pct", 150)) / 100.0 / 5.0)) * 5)
	var rich_card: Array = DeepDescent.spoils_of(rich, "a").cards.filter(func(c: Dictionary) -> bool: return str(c.kind) == "ore")
	check(int(rich_settle.rewards.a.earned) >= base_pay + 400 and rich_card.size() == 1 and int(rich_card[0].ore) == share, "the pyrite card reads the base pay (%d), not the gems' 400: %s" % [share, str(rich_card)])
	## Walking on skips whatever is still open.
	var voted: Dictionary = cmd(state, "b", "vote_tunnel", {"offer": str(state.offers[0].id)})
	check(voted.ok and bool(voted.event.get("spoils_skipped", false)) and DeepDescent.spoils_of(state, "b").is_empty(), "a vote down a tunnel skips the spoils still open")
	## A die's work does what its card says.
	var dier: Dictionary = DeepDescent.new_run(config(3302, true))
	dier.depth = 2
	_won_fight(dier, false)
	var die_cards: Array = DeepDescent.spoils_of(dier, "a").cards.filter(func(c: Dictionary) -> bool: return str(c.kind) == "die")
	var pick: int = DeepDescent.spoils_of(dier, "a").cards.find(die_cards[0])
	var worked: Dictionary = cmd(dier, "a", "spoils", {"pick": pick})
	var after: Dictionary = DeepOddities.find_die(DeepDescent.player(dier, "a"), str(die_cards[0].die_id))
	check(worked.ok and JSON.stringify(after) == JSON.stringify(die_cards[0].after), "the die's work is done as the card showed it (%s)" % str(die_cards[0].work))
	## Pity: two fights in a row with no stone, and the third's spoils hold one.
	var dry: Dictionary = DeepDescent.new_run(config(3303, true))
	dry.depth = 2
	for _fight in range(2):
		_won_fight(dry, false, -1000)
		check(not DeepDescent.spoils_of(dry, "a").cards.any(func(c: Dictionary) -> bool: return str(c.kind) == "stone"), "no stone card when the drop misses")
		cmd(dry, "a", "spoils", {"pick": -1})
	check(int(DeepDescent.player(dry, "a").get("spoils_dry", 0)) == 2, "two dry fights are counted")
	_won_fight(dry, false, -1000)
	check(str(DeepDescent.spoils_of(dry, "a").cards[0].kind) == "stone", "and the third's spoils hold a stone however the drop rolls")
	check(cmd(dry, "a", "spoils", {"pick": 0}).ok and int(DeepDescent.player(dry, "a").spoils_dry) == 0, "taking it ends the dry spell")
	## An elite's stone is of a color set on the rail.
	var rail_colors: Array = ["RED", "BLUE", "GREEN"]
	for seed in range(3310, 3318):
		var elite: Dictionary = DeepDescent.new_run(config(seed, true))
		elite.depth = 4
		_won_fight(elite, true)
		var first: Dictionary = DeepDescent.spoils_of(elite, "a").cards[0]
		var colors: Array = DeepStone.rail_stones(DeepDescent.player(elite, "a")).map(func(st: Dictionary) -> String: return DeepStone.color(st))
		check(str(first.kind) == "stone" and colors.has(DeepStone.color(first.stone)), "seed %d: an elite's spoils hold a read stone of a rail color (%s in %s)" % [seed, DeepStone.color(first.stone) if first.has("stone") else "none", str(colors)])
	## The top of a mine (review card M1): every way down opens on a fight, and meets another by the third floor.
	for seed in range(1, 80):
		var top: Dictionary = DeepDescent.new_run(config(seed, true))
		var map: Dictionary = top.map
		var first_row: Array = map.rows[0]
		check(first_row.all(func(id: Variant) -> bool: return str(map.nodes[str(id)].kind) == "fight"), "seed %d: the first floor is all fights" % seed)
		for id in first_row:
			var reach: Array = []
			var ahead: Array = [str(id)]
			for _floor in range(2):
				var next: Array = []
				for at in ahead:
					for child in map.nodes[str(at)].next:
						if map.nodes.has(str(child)) and str(child) != "landing":
							next.append(str(child))
				reach.append_array(next)
				ahead = next
			check(reach.is_empty() or reach.any(func(r: String) -> bool: return str(map.nodes[r].kind) in ["fight", "elite"]), "seed %d: %s reaches another fight by the third floor" % [seed, str(id)])
	## A landing with nothing to do (review card M2): the respite is waived.
	var idle: Dictionary = DeepDescent.new_run(config(3320, true))
	var who: Dictionary = DeepDescent.player(idle, "a")
	idle.landing = {"depth": 4, "cleared": false, "respites": {}}
	idle.phase = "landing"
	who.hp = int(who.max_hp)
	who.haul = []
	check(DeepDescent.respite_waived(idle, who) and not DeepDescent.needs_respite(idle, who), "whole, with nothing to read or throw: the respite is waived")
	who.hp = int(who.max_hp) - 5
	check(DeepDescent.needs_respite(idle, who), "hurt, it is owed")
	who.hp = int(who.max_hp)
	who.haul = [DeepForge.roll_stone(DeepRng.streams(4).stones, DeepContent.mine("QUARRY"), 3, 0, {}, "raw9")]
	who.haul[0].appraised = false
	check(DeepDescent.needs_respite(idle, who), "with a raw stone to read, it is owed")
	## A read stone the well would take no longer keeps it owed (the owner, November 21, 2026):
	## whole with nothing to read counts as taken, and the well stays open as a choice.
	who.haul[0].appraised = true
	check(DeepDescent.can_wish(who.haul[0], who) and DeepDescent.respite_waived(idle, who) and not DeepDescent.needs_respite(idle, who), "whole, nothing to read, a read stone the well would take: the respite counts as taken")
	check(cmd(idle, "a", "respite", {"choice": "wish", "stone_id": "raw9"}).ok and str(who.respite) == "wish", "and the well still takes the stone if they throw it")
	## In a party, a player whose respite counts as taken is not waited on.
	var pair: Dictionary = DeepDescent.new_run(config(3321, false))
	pair.depth = 4
	DeepDescent._arrive_landing(pair, DeepDescent.streams_of(pair))
	var whole: Dictionary = DeepDescent.player(pair, "a")
	var hurt: Dictionary = DeepDescent.player(pair, "b")
	whole.hp = int(whole.max_hp)
	whole.haul = []
	hurt.hp = int(hurt.max_hp) - 5
	check(DeepDescent.camp_waiting(pair).map(func(p: Dictionary) -> String: return str(p.id)) == ["b"], "the party waits on the hurt player only")
	check(cmd(pair, "b", "respite", {"choice": "rest"}).ok and DeepDescent.at_crossroads(pair), "and once they rest the party is at the crossroads, nobody throwing anything")


func _test_stall_luck() -> void:
	## Review card S1, round 3: a stall stone is now and then a lucky find, rolled far above its
	## depth; a Void can come out of the rock at a stall as anywhere, and is laid out like any
	## other stone, and bought.
	var state: Dictionary = DeepDescent.new_run(config(1316, false))
	state.depth = 3
	state.phase = "tunnels"
	enter_room(state, "merchant")
	var a: Dictionary = DeepDescent.player(state, "a")
	var mine: Dictionary = DeepDescent.mine_of(state)
	var streams: Dictionary = DeepDescent.streams_of(state)
	var plain: Array = []
	var lucky: Array = []
	var void_item: Dictionary = {}
	for visit in range(1500):
		for item in DeepDescent._stall_goods(state, a, streams, mine):
			if str(item.kind) != "stone":
				continue
			(lucky if bool(item.get("lucky", false)) else plain).append(item)
			if void_item.is_empty() and (item.stone.get("inclusions", []) as Array).has("VOID"):
				void_item = item
		if visit >= 400 and not void_item.is_empty():
			break
	var share: float = float(lucky.size()) / float(maxi(1, lucky.size() + plain.size()))
	check(share > 0.04 and share < 0.14, "about one stall stone in twelve is a lucky find (%.3f)" % share)
	var mean := func(items: Array, field: String) -> float:
		var sum: float = 0.0
		for item in items:
			sum += float(item.stone.get(field, 0)) if field != "price" else float(item.price)
		return sum / float(maxi(1, items.size()))
	check(float(mean.call(lucky, "carat")) >= float(mean.call(plain, "carat")) + 2.0, "a lucky find is heavier by a carat or two and more (%.2f against %.2f)" % [mean.call(lucky, "carat"), mean.call(plain, "carat")])
	check(lucky.all(func(i: Dictionary) -> bool: return int(i.stone.cut) >= 2), "never cut Poor or Fair")
	var clear: int = DeepContent.clear_index()
	check(lucky.all(func(i: Dictionary) -> bool: return int(i.stone.clarity) > clear or int(i.stone.clarity) < clear - 1), "never Included or Clear")
	check(lucky.filter(func(i: Dictionary) -> bool: return int(i.stone.clarity) > clear).size() * 2 > lucky.size(), "mostly Pristine or Flawless")
	check(lucky.all(func(i: Dictionary) -> bool: return int(i.stone.carat) <= DeepForge.carat_cap(mine, 3)), "and never past what this mine gives at this depth")
	check(float(mean.call(lucky, "price")) > float(mean.call(plain, "price")) * 1.5, "priced on its worth: dearer (%.0f against %.0f)" % [mean.call(lucky, "price"), mean.call(plain, "price")])
	check(lucky.all(func(i: Dictionary) -> bool: return int(i.price) == DeepStone.value(i.stone) * 2), "at twice its worth, as every stall stone is")
	## The same run lays out the same goods: a copy rolls the same lucky finds.
	var twin: Dictionary = state.duplicate(true)
	var first: Array = DeepDescent._stall_goods(state, a, DeepDescent.streams_of(state), mine).map(func(i: Dictionary) -> String: return "%s|%s|%s" % [str(i.id), str(i.get("lucky", false)), str(i.get("stone", {}).get("carat", ""))])
	var again: Array = DeepDescent._stall_goods(twin, DeepDescent.player(twin, "a"), DeepDescent.streams_of(twin), mine).map(func(i: Dictionary) -> String: return "%s|%s|%s" % [str(i.id), str(i.get("lucky", false)), str(i.get("stone", {}).get("carat", ""))])
	check(first == again, "the same run lays out the same goods, lucky or not")
	## A Void stone at the stall: laid out, priced and bought like any other.
	check(not void_item.is_empty(), "a Void stone can come out at a stall")
	if not void_item.is_empty():
		check(int(void_item.price) > 0 and bool(void_item.stone.get("appraised", false)), "laid out read and priced")
		var stock: Array = DeepDescent.stall_stock(state, "a")
		stock[0] = void_item
		a.ore = int(void_item.price)
		var bought: Dictionary = cmd(state, "a", "buy", {"item_id": str(void_item.id)})
		check(bought.ok and a.haul.any(func(st: Dictionary) -> bool: return str(st.id) == str(void_item.stone.id) and DeepStone.is_slotless(st)), "and bought, Void and all: %s" % str(bought.get("error", "")))

func _test_rooms_nov13() -> void:
	## Lane rooms (Nov 13 2026 review): the stall's Restock (S1), the rest stop's Polish (B1),
	## and the carver's chisel (M3). Round 3 (Nov 16): the merchant's polishing wheel is gone
	## (R3), a Restock costs 15 more each time with no last one, and a stall stone may be a
	## lucky find or come out Void (S1).
	var state: Dictionary = DeepDescent.new_run(config(1313, false))
	state.depth = 3
	state.phase = "tunnels"
	enter_room(state, "merchant")
	var a: Dictionary = DeepDescent.player(state, "a")
	a.ore = 400
	check(DeepDescent.restock_cost(state, "a") == 15, "a stall's Restock costs 15")
	var strike: Dictionary = a.rail[0]
	var carat: int = int(strike.carat)
	check(not cmd(state, "a", "polish", {"stone_id": str(strike.id)}).ok and int(strike.carat) == carat and int(a.ore) == 400, "the merchant polishes nothing: the wheel is gone")
	check(not state.chamber.has("polishes"), "and the stall keeps no count of polishes")
	a.haul.append(stone("BULWARK", 2, 4, 3, "loose_bulwark"))
	check(DeepDescent.polish_refusal(a, a.haul.back()) != "" and DeepDescent.polish_refusal(a, strike).is_empty(), "only a gem set in a socket is polished (at a rest stop)")
	var heavy: Dictionary = DeepDescent.player(state, "b").rail[0]
	heavy.carat = DeepStone.carat_max()
	check(not DeepDescent.polish_refusal(DeepDescent.player(state, "b"), heavy).is_empty(), "nor one as heavy as stones come")
	## A Restock lays out new goods for that player alone; what was bought stays bought.
	var before: Array = DeepDescent.stall_stock(state, "a").map(func(i: Dictionary) -> String: return str(i.id))
	var others: Array = DeepDescent.stall_stock(state, "b").map(func(i: Dictionary) -> String: return str(i.id))
	var restocked: Dictionary = cmd(state, "a", "restock")
	var after: Array = DeepDescent.stall_stock(state, "a").map(func(i: Dictionary) -> String: return str(i.id))
	check(restocked.ok and int(a.ore) == 385 and after.size() == before.size() and not after.any(func(id: String) -> bool: return before.has(id)), "a Restock (15) lays out all new goods")
	check(int(restocked.event.get("next", 0)) == 25, "and says the next costs 25")
	check(DeepDescent.stall_stock(state, "b").map(func(i: Dictionary) -> String: return str(i.id)) == others, "and not the other player's")
	check(DeepDescent.stall_stock(state, "a").all(func(i: Dictionary) -> bool: return str(i.get("kind", "")) == "die" or (bool(i.stone.get("appraised", false)) and not DeepStone.is_opal(i.stone))),
		"read stones and a die, as the stall always shops")
	check(cmd(state, "a", "restock").ok and cmd(state, "a", "restock").ok and int(a.ore) == 315, "then 25, then 45")
	check(DeepDescent.restock_cost(state, "a") == 75 and cmd(state, "a", "restock").ok and int(a.ore) == 240 and DeepDescent.restock_cost(state, "a") == 115, "round(15 + 5x + 5x²): dearer by more every time, with no last one")
	check([0, 1, 2, 3, 4, 9].map(func(x: int) -> int: return DeepDescent.restock_price_at(x)) == [15, 25, 45, 75, 115, 465], "the price after x Restocks is round(15 + 5x + 5x²)")
	check(DeepDescent.restock_cost(state, "b") == 15, "and the other player's count is their own")
	a.ore = 10
	check(not cmd(state, "a", "restock").ok and int(a.ore) == 10, "a purse short of the price is refused")
	_test_stall_luck()
	## The run's results take the polish off the stones that go home (a find set on the rail;
	## a rest stop's Polish lasts the run).
	var found: Dictionary = stone("CLEAVE", 5, 4, 3, "found_cleave")
	found.provenance = {"run": str(state.run_id)}
	a.rail[2] = found
	DeepStone.polish(found, 1)
	state.outcome = "extracted"
	var home: Array = DeepDescent.results(state).players.a.home
	var cleave: Array = home.filter(func(st: Dictionary) -> bool: return str(st.id) == "found_cleave")
	check(cleave.size() == 1 and int(cleave[0].carat) == 5 and not cleave[0].has("polished") and int(found.carat) == 6, "a polished find goes home at its own weight")
	check(DeepStone.unpolish(cleave[0].duplicate()).get("carat", 0) == 5, "and taking it off twice takes nothing more")
	## The rest stop: Rest, or Cook a meal for max HP that lasts the run (owner, December 7,
	## 2026: the meal came in and Polish a gem went out). The cloth's work is still in the rules
	## for a run saved with a polished stone, and no card offers it.
	var camp: Dictionary = DeepDescent.new_run(config(1314, false))
	camp.phase = "tunnels"
	enter_room(camp, "rest_stop")
	var ids: Array = DeepContent.oddity(str(camp.chamber.oddity)).choices.map(func(c: Dictionary) -> String: return str(c.id))
	check(ids == ["heal", "meal"], "a rest stop offers Rest or Cook a meal (%s)" % str(ids))
	var ca: Dictionary = DeepDescent.player(camp, "a")
	var guard: Dictionary = ca.rail[1]
	var guard_carat: int = int(guard.carat)
	check(not cmd(camp, "a", "oddity", {"choice": "polish", "payload": {"stone_id": str(guard.id)}}).ok and int(guard.carat) == guard_carat, "the rest stop polishes nothing any more")
	var shone: Dictionary = DeepOddities.apply({"kind": "polish", "carats": 1}, ca, {"stone_id": str(guard.id)}, DeepRng.streams(1314).oddities, {"mine": DeepDescent.mine_of(camp), "depth": 1})
	check(shone.ok and int(guard.carat) == guard_carat + 1 and DeepStone.polished(guard) == 1 and int(shone.polished.socket) == 1, "the cloth's own work still puts a carat on a set gem: %s" % str(shone.get("error", "")))
	ca.hp = int(ca.max_hp) - 20
	var hp_was: int = int(ca.hp)
	var most_was: int = int(ca.max_hp)
	var fed: Dictionary = cmd(camp, "a", "oddity", {"choice": "meal", "payload": {}})
	check(fed.ok and int(ca.max_hp) == most_was + 5 and int(ca.hp) == hp_was + 5 and int(fed.event.get("max_hp", 0)) == 5, "a meal gives 5 max HP and as much health: %s" % str(fed.get("error", "")))
	var cb: Dictionary = DeepDescent.player(camp, "b")
	var whole: int = int(cb.max_hp)
	cb.hp = whole
	check(cmd(camp, "b", "oddity", {"choice": "meal", "payload": {}}).ok and int(cb.max_hp) == whole + 5 and int(cb.hp) == whole + 5, "and at full health too")
	## The plain chisel: always one cut, never more than five; walking away puts it down.
	var broke_at: Dictionary = {}
	for seed_value in range(60):
		var bench: Dictionary = DeepDescent.new_run(config(2000 + seed_value, false))
		bench.phase = "tunnels"
		enter_room(bench, "carver")
		if bool(bench.chamber.get("lucky", false)):
			## A lucky bench hands everyone the steel chisel.
			continue
		var ba: Dictionary = DeepDescent.player(bench, "a")
		var die: Dictionary = ba.dice[0]
		var cuts: int = 0
		while str(ba.get("oddity_choice", "")).is_empty() and cuts < 9:
			var r: Dictionary = cmd(bench, "a", "oddity", {"choice": "chisel", "payload": {"die_id": str(die.id), "face": cuts % die.faces.size(), "way": 1}})
			if not r.ok:
				break
			cuts += 1
		broke_at[cuts] = int(broke_at.get(cuts, 0)) + 1
	check(broke_at.keys().all(func(k: Variant) -> bool: return int(k) >= 1 and int(k) <= 5), "the plain chisel breaks after 1 to 5 cuts (%s)" % str(broke_at))
	check(broke_at.keys().size() >= 3, "and not always after the same number")
	var held: Dictionary = DeepDescent.new_run(config(2100, false))
	held.phase = "tunnels"
	enter_room(held, "carver")
	var ha: Dictionary = DeepDescent.player(held, "a")
	held.chamber.tries = {"a": {"chisel": true, "cuts": [{"die_id": str(ha.dice[0].id), "face": 0, "way": 1, "from": {"value": 1, "kind": "plain"}, "to": {"value": 2, "kind": "plain"}}], "choice": "chisel"}}
	check(not cmd(held, "a", "oddity", {"choice": "etch", "payload": {"die_id": str(ha.dice[0].id), "face": 1}}).ok, "with the chisel in hand, nothing else is taken up")
	var walked: Dictionary = cmd(held, "a", "oddity", {"choice": "pass"})
	check(walked.ok and str(ha.oddity_choice) == "chisel" and int(walked.event.chisel.cuts) == 1 and not held.chamber.tries.has("a"), "walking away puts the chisel down with its cut")
	check(not cmd(held, "b", "oddity", {"choice": "chisel", "payload": {"done": true}}).ok, "a chisel never cut with cannot be put down")
	var low_die: Dictionary = DeepDescent.player(held, "b").dice[0]
	low_die.faces[0] = DeepDice.face(1, "plain")
	check(not cmd(held, "b", "oddity", {"choice": "chisel", "payload": {"die_id": str(low_die.id), "face": 0, "way": -1}}).ok, "a 1 cannot be cut lower")
	var lowered: Dictionary = cmd(held, "b", "oddity", {"choice": "chisel", "payload": {"die_id": str(low_die.id), "face": low_die.faces.size() - 1, "way": -1}})
	check(lowered.ok, "a face comes down by one")

func _to_tunnels(state: Dictionary) -> void:
	## On down until the party is choosing a way again.
	var guard: int = 0
	while str(state.phase) != "tunnels" and guard < 80:
		guard += 1
		_advance_once(state)

func _test_unready() -> void:
	## Done early, and not done after all (the owner, November 17, 2026): a vote, a stall left, a
	## pick put down, an altar or a card walked on from and a landing's answer are taken back
	## while the party still waits; work that was done stays done; alone, nothing to take back.
	var state: Dictionary = DeepDescent.new_run(config(171, true))
	var guard: int = 0
	while (str(state.phase) != "tunnels" or int(state.depth) < 1) and guard < 40:
		guard += 1
		_advance_once(state)
	check(str(state.phase) == "tunnels", "unready: the party reaches a crossroads")
	## Every room below is tried from this same crossroads.
	var base: Dictionary = state.duplicate(true)
	var way: Dictionary = state.offers[0]
	way.kind = "merchant"
	check(DeepDescent.can_unready(state, "a").is_empty() and not cmd(state, "a", "unready").ok, "unready: nothing to take back before choosing a way")
	check(cmd(state, "a", "vote_tunnel", {"offer": way.id}).ok and DeepDescent.can_unready(state, "a") == "vote", "unready: a way chosen can be taken back")
	var taken: Dictionary = cmd(state, "a", "unready")
	check(taken.ok and str(DeepDescent.player(state, "a").vote).is_empty() and str(taken.event.kind) == "unready" and str(taken.event.what) == "vote", "unready: the vote is withdrawn, and the party is told")
	check(cmd(state, "b", "vote_tunnel", {"offer": way.id}).ok and str(state.phase) == "tunnels", "unready: the party waits on whoever took their vote back")
	check(cmd(state, "a", "vote_tunnel", {"offer": way.id}).ok and str(state.phase) == "chamber" and str(state.chamber.kind) == "merchant", "unready: and goes on once they choose again")
	## The stall.
	check(cmd(state, "a", "leave").ok and DeepDescent.can_unready(state, "a") == "stall", "unready: a stall left early can be gone back to")
	check(cmd(state, "a", "unready").ok and not bool(DeepDescent.player(state, "a").ready), "unready: Keep shopping puts them back at the counter")
	check(cmd(state, "b", "leave").ok and DeepDescent.at_stall(state), "unready: the stall stays open for them")
	check(DeepDescent.can_unready(state, "b") == "stall" and DeepDescent.can_unready(state, "a").is_empty(), "unready: only whoever has left can go back")
	check(cmd(state, "a", "leave").ok and str(state.phase) == "tunnels", "unready: and packs up once everyone has left it")
	check(DeepDescent.can_unready(state, "b").is_empty() and not cmd(state, "b", "unready").ok, "unready: a stall the party has left is gone")
	## The rock.
	state = base.duplicate(true)
	way = state.offers[0]
	way.kind = "vein"
	for who in ["a", "b"]:
		cmd(state, who, "vote_tunnel", {"offer": way.id})
	if str(state.phase) == "chamber" and str(state.chamber.kind) in DeepDescent.ROCK_ROOMS:
		check(cmd(state, "a", "stop_mining").ok and DeepDescent.can_unready(state, "a") == "vein", "unready: a pick put down early can be picked up again")
		check(cmd(state, "a", "unready").ok and bool(DeepDescent.player(state, "a").mining), "unready: and swings again")
		check(cmd(state, "b", "stop_mining").ok and str(state.phase) == "chamber", "unready: the rock waits for them")
		check(cmd(state, "a", "stop_mining").ok and str(state.phase) == "tunnels", "unready: and is done with once they put it down again")
	else:
		check(false, "unready: a vein room opens to test the pick on")
	## An altar walked on from, with nothing made and with something made.
	var altar: Dictionary = state.duplicate(true)
	altar.phase = "chamber"
	altar.chamber = {"kind": "altar", "depth": int(altar.depth), "settled": false, "altar": {"b": {"made": {}}}}
	DeepDescent.player(altar, "a").altar_done = "left"
	DeepDescent.player(altar, "b").altar_done = "left"
	check(cmd(altar, "a", "unready").ok and str(DeepDescent.player(altar, "a").altar_done).is_empty(), "unready: back to an altar walked away from")
	check(cmd(altar, "b", "unready").ok and str(DeepDescent.player(altar, "b").altar_done) == "made", "unready: back to an altar after making something keeps it made")
	## A card walked away from, and a card's work.
	var card: Dictionary = base.duplicate(true)
	var odd: Dictionary = card.offers[0]
	odd.kind = "oddity"
	for who in ["a", "b"]:
		cmd(card, who, "vote_tunnel", {"offer": odd.id})
	if str(card.phase) == "chamber" and str(card.chamber.get("kind", "")) == "oddity":
		var walk: String = ""
		for choice in DeepDescent.room_choices(card, "a"):
			if str(choice.get("action", {}).get("kind", "none")) == "none" and str(choice.get("needs", "")).is_empty():
				walk = str(choice.id)
		if not walk.is_empty():
			check(cmd(card, "a", "oddity", {"choice": walk, "payload": {}}).ok and DeepDescent.can_unready(card, "a") == "oddity", "unready: a card walked away from can be gone back to")
			check(cmd(card, "a", "unready").ok and str(DeepDescent.player(card, "a").oddity_choice).is_empty() and not card.chamber.results.has("a"), "unready: and its choice is open again")
			check(str(card.phase) == "chamber", "unready: the card stays up for them")
	## A landing's answer.
	var landing: Dictionary = state.duplicate(true)
	landing.phase = "landing"
	landing.landing = {"depth": int(landing.depth), "warden_next": false, "cleared": false, "respites": {}}
	for unit in landing.players:
		unit.respite = "rest"
		unit.ore = 999
	check(DeepDescent.at_crossroads(landing) and cmd(landing, "a", "choose", {"choice": "lift"}).ok and DeepDescent.lift_asked_by(landing) == "a", "unready: the cage asked for at a landing")
	check(DeepDescent.can_unready(landing, "a") == "landing" and cmd(landing, "a", "unready").ok, "unready: an answer up or down can be taken back")
	check(str(DeepDescent.player(landing, "a").choice).is_empty() and DeepDescent.lift_asked_by(landing).is_empty() and not landing.landing.has("lift_by"), "unready: and the cage is asked of nobody now")
	check(cmd(landing, "b", "choose", {"choice": "descend"}).ok and str(landing.phase) == "landing", "unready: the landing waits for the one who took it back")
	## The fallen, and a lapidary alone.
	DeepDescent.player(landing, "b").downed = true
	check(not cmd(landing, "b", "unready").ok and DeepDescent.can_unready(landing, "b").is_empty(), "unready: the fallen have nothing to take back")
	var solo_config: Dictionary = config(172, true)
	solo_config.players = [solo_config.players[0]]
	var solo: Dictionary = DeepDescent.new_run(solo_config)
	_to_tunnels(solo)
	check(DeepDescent.can_unready(solo, "a").is_empty(), "unready: alone there is no wait to take back")
	## A run picked up again starts every vote afresh.
	var resumed: Dictionary = base.duplicate(true)
	DeepDescent.player(resumed, "a").vote = str(resumed.offers[0].id)
	DeepDescent.forget_votes(resumed)
	check(resumed.players.all(func(p: Dictionary) -> bool: return str(p.get("vote", "")).is_empty()), "forget_votes: a checkpoint's votes are not carried into the run picked up again")

func _test_gemcutter_and_health() -> void:
	## The Gemcutter (owner, December 7, 2026): a room on the chart where gems are worked. It
	## took the Cutter's Wheel's and the Annealing Oven's work off the oddity deck.
	var cards: Dictionary = DeepContent.section("oddities")
	check(DeepDescent.CARD_ROOMS.has("gemcutter") and DeepDescent.room_card("gemcutter") == "GEMCUTTER" and DeepOddities.validate(DeepContent.oddity("GEMCUTTER")).is_empty(),
		"the gemcutter is a room with a card of its own")
	check(not cards.has("CUTTERS_WHEEL") and not cards.has("ANNEALING_OVEN") and not DeepDescent.oddity_pool(DeepDescent.new_run(config(5100, true))).has("GEMCUTTER"),
		"the Wheel and the Oven have left the deck, and chance never draws the room's card")
	for key in DeepContent.mines_in_order():
		check(float(DeepContent.mine(str(key)).get("chambers", {}).get("gemcutter", 0)) > 0.0, "%s charts gemcutters" % str(key))
	## A plain room and a lucky one, asked as the room will stand once entered (a floor deeper).
	var probe: Dictionary = DeepDescent.new_run(config(5100, true))
	probe.depth = int(probe.depth) + 1
	var plain_room: String = ""
	var lucky_room: String = ""
	for n in range(600):
		if DeepDescent.bench_lucky(probe, "gemcutter", "g%d" % n):
			if lucky_room.is_empty():
				lucky_room = "g%d" % n
		elif plain_room.is_empty():
			plain_room = "g%d" % n
	check(not plain_room.is_empty() and not lucky_room.is_empty(), "a gemcutter is lucky now and then, as a smithy is")
	## The plain work: a recut, a firing, one raw stone read. One piece of work each.
	var run: Dictionary = DeepDescent.new_run(config(5100, true))
	run.phase = "tunnels"
	enter_room(run, "gemcutter", plain_room)
	var a: Dictionary = DeepDescent.player(run, "a")
	var b: Dictionary = DeepDescent.player(run, "b")
	var shown: Array = DeepDescent.room_choices(run, "a")
	check(str(run.chamber.oddity) == "GEMCUTTER" and not bool(run.chamber.lucky) and run.used_oddities.is_empty(), "a gemcutter holds its own card and uses up no oddity")
	check(shown.map(func(c: Dictionary) -> String: return str(c.id)) == ["recut", "fire", "appraise", "pass"] and not shown.any(func(c: Dictionary) -> bool: return bool(c.get("improved", false))),
		"its plain work: recut, fire, appraise, or leave it")
	a.haul.append(stone("BULWARK", 6, 2, 3, "loose_bulwark"))
	var recut: Dictionary = cmd(run, "a", "oddity", {"choice": "recut", "payload": {"stone_id": "loose_bulwark"}})
	var after: Dictionary = DeepOddities.find_stone(a, "loose_bulwark")
	check(recut.ok and (recut.event.has("broke") or int(after.get("cut", 2)) != 2), "the wheel draws the Cut again, never the one it went in with: %s" % str(recut.get("error", "")))
	check(not cmd(run, "a", "oddity", {"choice": "fire", "payload": {"stone_id": str(a.rail[0].id)}}).ok, "one piece of work each")
	b.haul.append(DeepStone.make("STRIKE", 4, 2, 3, [], {}, "raw_one"))
	b.haul.append(DeepStone.make("GUARD", 4, 2, 3, [], {}, "raw_two"))
	check(not cmd(run, "b", "oddity", {"choice": "appraise", "payload": {"stone_ids": ["raw_one", "raw_two"]}}).ok and not bool(DeepOddities.find_stone(b, "raw_one").get("appraised", false)),
		"the plain loupe reads one stone, not two")
	var read_one: Dictionary = cmd(run, "b", "oddity", {"choice": "appraise", "payload": {"stone_id": "raw_one"}})
	check(read_one.ok and bool(DeepOddities.find_stone(b, "raw_one").appraised) and not bool(DeepOddities.find_stone(b, "raw_two").get("appraised", false)) and str(run.phase) == "tunnels",
		"and reads it; once everyone has chosen the tunnels open")
	## A Smith's Voucher is spent here as at a smithy, for the better work.
	var vrun: Dictionary = DeepDescent.new_run(config(5100, true))
	var va: Dictionary = DeepDescent.player(vrun, "a")
	va.vouchers = 1
	vrun.phase = "tunnels"
	enter_room(vrun, "gemcutter", plain_room)
	var better: Array = DeepDescent.room_choices(vrun, "a")
	check(vrun.chamber.vouchered == ["a"] and int(va.vouchers) == 0 and DeepDescent.bench_upgrade(vrun, "a") == "voucher" and DeepDescent.bench_upgrade(vrun, "b") == "",
		"a gemcutter spends a voucher for its holder alone")
	check(bool(better[0].get("improved", false)) and bool(better[0].action.get("better", false)) and int(better[0].action.shatter) == 0
		and str(better[1].action.kind) == "push_clarity" and int(better[1].action.shatter) == 0 and int(better[2].action.most) == 3 and str(better[2].needs) == "raw_stones"
		and not bool(DeepDescent.room_choices(vrun, "b")[0].get("improved", false)), "the better work: a sure recut, the heat pushed with no crack, three stones read")
	var rng: RandomNumberGenerator = DeepRng.streams(5101).oddities
	var ctx: Dictionary = {"mine": DeepDescent.mine_of(vrun), "depth": 3, "run": "r1"}
	var truer: bool = true
	for trial in range(160):
		var was: int = trial % 4
		var p: Dictionary = {"haul": [stone("GUARD", 5, was, 3, "g")], "rail": []}
		var r: Dictionary = DeepOddities.apply(better[0].action, p, {"stone_id": "g"}, rng, ctx)
		truer = truer and r.ok and p.haul.size() == 1 and int(p.haul[0].cut) > was and int(r.verdict.better) == 1
	check(truer, "the better recut always comes out better and never shatters")
	var perfect: Dictionary = stone("GUARD", 5, DeepContent.cuts().size() - 1, 3, "g")
	check(not DeepOddities.apply(better[0].action, {"haul": [perfect], "rail": []}, {"stone_id": "g"}, rng, ctx).ok and not DeepOddities.work_refusal(better[0].action, perfect).is_empty()
		and DeepOddities.work_refusal(shown[0].action, perfect).is_empty(), "a stone already cut as well as they come is turned away from it, and not from the plain wheel")
	var pushed: bool = true
	for trial in range(60):
		var p: Dictionary = {"haul": [stone("GUARD", 5, 2, 3 + trial % 2, "g")], "rail": []}
		var r: Dictionary = DeepOddities.apply(better[1].action, p, {"stone_id": "g"}, rng, ctx)
		pushed = pushed and r.ok and p.haul.size() == 1 and int(p.haul[0].clarity) == 4 + trial % 2
	check(pushed, "the better firing pushes Clear to Pristine and Pristine to Flawless, and never cracks")
	for index in range(4):
		va.haul.append(DeepStone.make("STRIKE", 3 + index, 2, 3, [], {}, "raw_%d" % index))
	check(not cmd(vrun, "a", "oddity", {"choice": "appraise", "payload": {"stone_ids": ["raw_0", "raw_1", "raw_2", "raw_3"]}}).ok and not bool(DeepOddities.find_stone(va, "raw_0").get("appraised", false)),
		"the better loupe reads three, not four, and a refused handful reads nothing")
	var three: Dictionary = cmd(vrun, "a", "oddity", {"choice": "appraise", "payload": {"stone_ids": ["raw_0", "raw_1", "raw_2"]}})
	check(three.ok and three.event.get("revealed", []).size() == 3 and ["raw_0", "raw_1", "raw_2"].all(func(id: String) -> bool: return bool(DeepOddities.find_stone(va, id).appraised))
		and not bool(DeepOddities.find_stone(va, "raw_3").get("appraised", false)), "three raw stones are read at one sitting: %s" % str(three.get("error", "")))
	## A lucky room gives the better work to the whole party and spends nobody's voucher.
	var lrun: Dictionary = DeepDescent.new_run(config(5100, true))
	var la: Dictionary = DeepDescent.player(lrun, "a")
	la.vouchers = 1
	lrun.phase = "tunnels"
	enter_room(lrun, "gemcutter", lucky_room)
	check(bool(lrun.chamber.lucky) and lrun.chamber.vouchered.is_empty() and int(la.vouchers) == 1 and DeepDescent.bench_upgrade(lrun, "b") == "luck"
		and bool(DeepDescent.room_choices(lrun, "b")[1].get("improved", false)), "a lucky gemcutter does its better work for everyone, free")
	## On the chart: never two on a floor, and a mine that goes long without one is given one.
	var charted: int = 0
	var one_a_floor: bool = true
	for seed_value in range(40):
		var chart: Dictionary = DeepDescent.new_run(config(5200 + seed_value, true))
		var landings: Array = chart.schedule.landings
		var seen: int = 0
		for index in range(landings.size()):
			var map: Dictionary = chart.map
			for row in map.rows:
				var here: int = row.filter(func(id: Variant) -> bool: return str(map.nodes[str(id)].kind) == "gemcutter").size()
				one_a_floor = one_a_floor and here <= 1
				seen += here
			if index >= landings.size() - 1:
				break
			chart.depth = int(map.to)
			var streams: Dictionary = DeepDescent.streams_of(chart)
			DeepDescent._chart(chart, streams)
			chart.rng = DeepRng.save(streams)
		if seen > 0:
			charted += 1
	check(one_a_floor, "at most one gemcutter a floor")
	check(charted >= 38, "nearly every Quarry charts a gemcutter somewhere (%d of 40)" % charted)
	## An elite's spoils: more health for the run in the pyrite card's place, by the mine's place.
	var elite: Dictionary = DeepDescent.new_run(config(5300, true))
	elite.depth = 4
	_won_fight(elite, true)
	var spoils: Array = DeepDescent.spoils_of(elite, "a").cards
	check(spoils.size() == 3 and str(spoils[2].kind) == "max_hp" and int(spoils[2].max_hp) == 4 and not spoils.any(func(c: Dictionary) -> bool: return str(c.kind) == "ore"),
		"an elite's last card is 4 max HP in the Quarry, in the pyrite card's place: %s" % str(spoils.map(func(c: Dictionary) -> String: return str(c.kind))))
	var ea: Dictionary = DeepDescent.player(elite, "a")
	ea.hp = int(ea.max_hp) - 10
	var hp_was: int = int(ea.hp)
	var most_was: int = int(ea.max_hp)
	var took: Dictionary = cmd(elite, "a", "spoils", {"pick": 2})
	check(took.ok and int(ea.max_hp) == most_was + 4 and int(ea.hp) == hp_was + 4 and int(took.event.get("max_hp", 0)) == 4, "taking it raises max HP and heals as much")
	var by_place: Array = []
	for place in range(1, 6):
		var placed: Dictionary = elite.duplicate(true)
		placed.slot_from = place - 1
		placed.mines_done = []
		by_place.append(DeepDescent.elite_max_hp(placed))
	check(by_place == [4, 6, 8, 10, 10], "4, 6, 8, and 10 in the Rift and past it: %s" % str(by_place))
	## A run saved in the old Wheel's room finds only the way on, and can take it.
	var stale: Dictionary = DeepDescent.new_run(config(5400, true))
	stale.phase = "chamber"
	stale.chamber = {"kind": "oddity", "oddity": "CUTTERS_WHEEL", "depth": 1, "settled": false, "results": {}, "offer": {}, "tries": {}}
	check(DeepDescent.room_choices(stale, "a").map(func(c: Dictionary) -> String: return str(c.id)) == ["pass"] and cmd(stale, "a", "oddity", {"choice": "pass"}).ok
		and cmd(stale, "b", "oddity", {"choice": "pass"}).ok and str(stale.phase) == "tunnels", "a room whose card has left the pack holds only the way on")
	## The Dead Man's Kit (reworked December 15, 2026): its purse, when the whole kit is dug out,
	## pays 20 pyrite and 2 a floor.
	var purse: Dictionary = DeepContent.oddity("LOUPE_CABINET").choices[2]
	check(str(purse.action.kind) == "kit_all" and DeepOddities.ore_amount(purse.action, 12) == 44 and DeepOddities.choice_text(purse, 5).contains("30 pyrite"), "the Kit's purse: 20 pyrite and 2 a floor")

# --- keystones -----------------------------------------------------------------------------

func key_config(seed_value: int, strong: bool = true) -> Dictionary:
	## A run that sets out with keystones, whatever the pack's switch says.
	var made: Dictionary = config(seed_value, strong)
	made.keystones = true
	return made

func _key_vein(seed_value: int) -> Dictionary:
	## A keystone run standing in a plain vein of the Quarry.
	var state: Dictionary = DeepDescent.new_run(key_config(seed_value))
	DeepDescent._enter(state, {"kind": "vein", "id": ""}, DeepDescent.streams_of(state))
	return state

func _free_key_rock(state: Dictionary, who: String) -> Dictionary:
	## Swings at the key rock until it gives the keystone up; the last swing's result.
	var at: int = int(DeepDescent.key_rock(state).spot)
	var last: Dictionary = {}
	for _swing in range(12):
		last = cmd(state, who, "strike", {"spot": at})
		if not last.ok or bool(last.event.get("through", false)):
			break
	return last

func _to_boss_hall(state: Dictionary) -> void:
	## Sets the party down in the hall of this mine's dead boss, camp done.
	var bottom: int = DeepDescent.bottom_of(state)
	state.phase = "landing"
	state.depth = bottom
	state.chamber = {}
	state.records.deepest = bottom
	state.records.wardens = state.schedule.wardens.duplicate()
	state.records.boss = true
	state.landing = {"depth": bottom, "warden_next": true, "cleared": true, "respites": {}}
	for unit in state.players:
		unit.choice = ""
		unit.via = ""

func _push_into(state: Dictionary, mine_key: String) -> bool:
	for unit in state.players:
		if not cmd(state, str(unit.id), "choose", {"choice": "descend", "via": mine_key}).ok:
			return false
	return str(state.mine) == mine_key

func _test_keystones() -> void:
	## Three keystones open the Rift (December 8, 2026, docs/RUN_SHAPE.md "Keystones and laws").
	## The pack's switch is on since their screens went in (view/run/parts/keystones.gd); a run
	## set out without them (its config says so, or it was saved before them) plays as runs always did.
	check(bool(DeepContent.constant("keystones_on", false)), "the pack's keystones switch is on")
	var off_config: Dictionary = config(5, true)
	off_config.keystones = false
	var off: Dictionary = DeepDescent.new_run(off_config)
	DeepDescent._enter(off, {"kind": "vein", "id": ""}, DeepDescent.streams_of(off))
	check(not off.has("keystones") and not DeepDescent.keystones_on(off) and DeepDescent.keystone_slots(off).is_empty() and DeepDescent.party_laws(off).is_empty()
		and DeepDescent.rift_open(off) and not DeepDescent.rift_lost(off) and DeepDescent.key_rock(off).is_empty()
		and off.chamber.vein.spots.all(func(sp: Dictionary) -> bool: return str(sp.kind) in ["stone", "ore", "nothing"]), "a run without keystones has no key rock, no laws, and an open Rift")
	check(not cmd(off, "a", "keystone", {"choice": "take"}).ok, "and nothing to take")
	## Every mine above the Rift keeps one, each with a name; four have their law written.
	var named: Array = []
	for key in DeepContent.mines_in_order():
		var kept: Dictionary = DeepContent.keystone(str(key))
		if DeepContent.is_endless(str(key)):
			check(kept.is_empty(), "the Rift keeps no keystone")
		else:
			named.append(str(kept.get("name", "")))
			check(not str(kept.get("name", "")).is_empty() and (str(kept.get("law", "")).is_empty() or not DeepContent.law(str(kept.law)).is_empty()), "%s keeps a keystone with a name, and a law the pack has written or none yet" % str(key))
	check(named.size() == 6 and named.has("The Drill Keystone") and named.has("The Crown Keystone") and DeepContent.validate().is_empty(), "six keystones, and the pack validates")
	## All six laws are written (round 9, December 8, 2026), each keystone its own.
	var written: Dictionary = {}
	for key in DeepContent.mines_in_order():
		var law_key: String = str(DeepContent.keystone(str(key)).get("law", ""))
		if not law_key.is_empty():
			written[law_key] = str(key)
	check(written.size() == 6 and str(written.get("SHATTER", "")) == "GLASS_VEINS" and str(written.get("FINALE", "")) == "GEODE" and written.keys().all(func(k: Variant) -> bool: return not DeepContent.law(str(k)).is_empty()),
		"six laws, one a keystone: Shatter is the Prism's and Finale the Crown's (%s)" % str(written))
	check(str(DeepContent.law("HOT_IRON").name) == "Cinders" and DeepContent.law_number("SEEP", "pct", 0) == 25 and DeepContent.law_text("SEEP").contains("a quarter")
		and DeepContent.law_number("SHATTER", "times", 0) == 2 and not DeepContent.skill("SHATTER").is_empty(), "Cinders by name, Seep at a quarter, Shatter doubling; the gem called Shatter is still a gem")
	## Whatever the pack's numbers are today (Seep's share was 20% and is a quarter, said in words).
	check(DeepContent.law_text("MOMENTUM").contains("%d Strength" % DeepContent.law_number("MOMENTUM", "strength", 0)) and DeepContent.law_number("SEEP", "pct", 0) > 0 and DeepContent.law_number("ROT", "share", 0) == 5
		and DeepContent.section("laws").keys().all(func(k: Variant) -> bool: return not DeepContent.law_text(str(k)).is_empty() and not DeepContent.law_text(str(k)).contains("{")), "a law's text carries its numbers: %s" % DeepContent.law_text("MOMENTUM"))
	## A keystone run starts with the door empty: the Quarry's place known, two not chosen yet.
	var fresh: Dictionary = DeepDescent.new_run(key_config(5))
	var door: Array = DeepDescent.keystone_slots(fresh)
	check(DeepDescent.keystones_on(fresh) and door.size() == 3 and str(door[0].mine) == "QUARRY" and str(door[0].name) == "The Drill Keystone" and str(door[0].law) == "MOMENTUM" and str(door[0].state).is_empty()
		and str(door[1].mine).is_empty() and str(door[2].mine).is_empty() and DeepDescent.keystone_due(fresh), "the door has three places: the Quarry's, and two not chosen yet")
	check(DeepDescent.keystones_missing(fresh) == ["QUARRY"] and not DeepDescent.rift_open(fresh) and not DeepDescent.rift_lost(fresh) and DeepDescent.party_laws(fresh).is_empty(), "short of the Quarry's, but nothing lost yet")
	## KR_VEIN: while the keystone is in the rock every mine charts a plain vein in the light,
	## in every stretch that has room for one, and the top of the mine still opens on fights with
	## a second within reach.
	var mines_ok: int = 0
	var tops: int = 0
	var shown: int = 0
	var stretches: int = 0
	for seed in range(1, 41):
		var run: Dictionary = DeepDescent.new_run(key_config(seed))
		var bottom: int = DeepDescent.bottom_of(run)
		var any: bool = false
		for _stretch in range(12):
			var nodes: Dictionary = run.map.nodes
			stretches += 1
			if nodes.values().any(func(n: Dictionary) -> bool: return str(n.kind) == "vein" and not bool(n.hidden)):
				shown += 1
				any = true
			if int(run.map.from) == 0 and run.map.rows[0].all(func(id: Variant) -> bool: return str(nodes[str(id)].kind) == "fight") and DeepDescent._first_fights_hold(nodes, run.map.rows):
				tops += 1
			if int(run.map.to) >= bottom:
				break
			## On to the next stretch: stand on this one's landing and chart from there.
			run.depth = int(run.map.to)
			var streams: Dictionary = DeepDescent.streams_of(run)
			DeepDescent._chart(run, streams)
			run.rng = DeepRng.save(streams)
		if any and str(run.get("key_veins", "")) == "QUARRY|1":
			mines_ok += 1
	check(mines_ok == 40 and tops == 40, "every one of 40 Quarries charts a plain vein in the light, its top still fights first (%d mines, %d tops)" % [mines_ok, tops])
	check(shown * 4 >= stretches * 3, "and most stretches have one: %d of %d" % [shown, stretches])
	## A stretch that is all stall and bench goes without, unless it is the mine's last and the
	## mine has shown none: then a room gives way.
	var tight: Dictionary = {"n1": {"id": "n1", "depth": 15, "kind": "merchant", "hidden": false, "next": []}, "n2": {"id": "n2", "depth": 15, "kind": "carver", "hidden": true, "next": []}}
	var hat := RandomNumberGenerator.new()
	hat.seed = 3
	check(not DeepDescent._chart_vein(tight, [["n1", "n2"]], 1, false, hat) and str(tight.n1.kind) == "merchant" and str(tight.n2.kind) == "carver", "a stretch that is all stall and bench is left as it is")
	check(DeepDescent._chart_vein(tight, [["n1", "n2"]], 1, false, hat, true) and str(tight.n2.kind) == "vein" and not bool(tight.n2.hidden) and str(tight.n1.kind) == "merchant",
		"the mine's last stretch with none shown makes room: the bench gives way before the stall, and the vein is lit")
	## The key rock: one of a plain vein's six, never in a motherlode.
	var wants: Dictionary = {}
	var places: Dictionary = {}
	var single: bool = true
	for seed in range(1, 201):
		var dug: Dictionary = _key_vein(seed)
		var keyed: Array = dug.chamber.vein.spots.filter(func(sp: Dictionary) -> bool: return str(sp.kind) == "keystone")
		if keyed.size() != 1 or dug.chamber.vein.spots.size() != DeepDescent.VEIN_SPOTS or str(keyed[0].glint) != "key" or str(keyed[0].mine) != "QUARRY":
			single = false
			continue
		wants[int(keyed[0].hardness) - 1] = int(wants.get(int(keyed[0].hardness) - 1, 0)) + 1
		places[int(keyed[0].index)] = true
	check(single and places.size() == DeepDescent.VEIN_SPOTS, "every plain vein has exactly one key rock, and over 200 veins it turns up in every place")
	check(wants.size() == 4 and wants.has(3) and wants.has(4) and wants.has(5) and wants.has(6) and int(wants[3]) > int(wants[5]) and int(wants[4]) > int(wants[6]) and int(wants[3]) + int(wants[4]) > 2 * (int(wants[5]) + int(wants[6])),
		"after the crack it wants 3, 4, 5 or 6 more swings, likeliest first: %s" % str(wants))
	var lode: Dictionary = DeepDescent.new_run(key_config(7))
	DeepDescent._enter(lode, {"kind": "motherlode", "id": ""}, DeepDescent.streams_of(lode))
	check(DeepDescent.key_rock(lode).is_empty(), "a motherlode never holds the keystone")
	## Cracking it, the bill, and freeing it.
	var state: Dictionary = _key_vein(11)
	var a: Dictionary = DeepDescent.player(state, "a")
	var b: Dictionary = DeepDescent.player(state, "b")
	var rock: Dictionary = DeepDescent.key_rock(state)
	var hardness: int = int(state.chamber.vein.spots[int(rock.spot)].hardness)
	check(not bool(rock.cracked) and int(rock.left) == -1 and DeepDescent.keystone_bill(state, "a").is_empty(), "before the first swing nothing is known of it")
	var hp: int = int(a.hp)
	var haul: int = a.haul.size()
	var ore: int = int(a.ore)
	var crack: Dictionary = cmd(state, "a", "strike", {"spot": int(rock.spot)})
	check(crack.ok and not bool(crack.event.through) and bool(crack.event.keystone.cracked) and int(crack.event.keystone.left) == hardness - 1 and int(crack.event.hp_cost) == 0
		and DeepDescent.keystone_state(state, "QUARRY") == "cracked", "the first swing cracks it and shows the keystone: %d more to free it" % (hardness - 1))
	var bill: Dictionary = DeepDescent.keystone_bill(state, "a")
	var owed: Array = range(1, hardness)
	check(int(bill.swings) == hardness - 1 and bill.costs == owed and int(bill.total) == (hardness - 1) * hardness / 2 and not bool(bill.floor) and int(bill.pays) == int(bill.total),
		"the bill is said up front: the vein's own price, still climbing: %s" % str(bill.costs))
	check(DeepDescent.keystone_bill(state, "b").costs == range(0, hardness - 1), "and it is each striker's own price: b has not swung yet")
	var freed: Dictionary = _free_key_rock(state, "a")
	check(freed.ok and bool(freed.event.through) and bool(freed.event.keystone.freed) and str(freed.event.result.kind) == "keystone" and int(a.hp) == hp - int(bill.total)
		and a.haul.size() == haul and int(a.ore) == ore, "the last swing frees it, paid for swing by swing, and the rock gave nothing else")
	check(DeepDescent.keystone_state(state, "QUARRY") == "freed" and str(DeepDescent.keystone_pending(state).mine) == "QUARRY" and state.phase == "chamber" and DeepDescent.keystone_bill(state, "a").is_empty(),
		"freed, it waits on the party's word")
	var other: int = (int(rock.spot) + 1) % DeepDescent.VEIN_SPOTS
	check(not cmd(state, "b", "strike", {"spot": other}).ok, "no more swings until the party has said")
	check(cmd(state, "a", "stop_mining", {}).ok and cmd(state, "b", "stop_mining", {}).ok and state.phase == "chamber", "putting the picks down does not close the room over a keystone")
	check(not cmd(state, "a", "keystone", {"choice": "keep"}).ok, "the word is take or leave")
	## A party of two: one says, the room waits; a split is a coin toss.
	var solo_take: Dictionary = state.duplicate(true)
	var said: Dictionary = cmd(state, "a", "keystone", {"choice": "leave"})
	check(said.ok and not said.event.has("decided") and DeepDescent.keystone_state(state, "QUARRY") == "freed", "one word of two decides nothing yet")
	check(cmd(state, "a", "keystone", {"choice": "take"}).ok and str(DeepDescent.keystone_pending(state).votes.a) == "take", "and may be changed until the last has spoken")
	var both: Dictionary = cmd(state, "b", "keystone", {"choice": "take"})
	check(both.ok and bool(both.event.decided.taken) and str(both.event.decided.name) == "The Drill Keystone" and str(both.event.decided.law) == "MOMENTUM" and not both.event.decided.has("toss")
		and DeepDescent.keystone_state(state, "QUARRY") == "taken" and DeepDescent.keystone_pending(state).is_empty(), "both take it: it is the party's")
	check(state.phase == "tunnels" and bool(both.event.get("finished", false)), "and with the picks already down the ways on open")
	check(DeepDescent.party_keystones(state) == ["QUARRY"] and DeepDescent.party_laws(state) == ["MOMENTUM"] and not DeepDescent.keystone_due(state)
		and DeepDescent.rift_open(state) and DeepDescent.keystones_missing(state).is_empty(), "taken, its law is the party's and nothing is missing so far")
	## Its law binds the next fight, both sides; a run that carries none starts fights with none.
	DeepDescent._enter(state, {"kind": "fight", "id": ""}, DeepDescent.streams_of(state))
	check(state.chamber.battle.get("laws", []) == ["MOMENTUM"] and DeepBattle.law(state.chamber.battle, "MOMENTUM"), "the next fight is under Momentum")
	var lawless: Dictionary = DeepDescent.new_run(key_config(11))
	DeepDescent._enter(lawless, {"kind": "fight", "id": ""}, DeepDescent.streams_of(lawless))
	check(not lawless.chamber.battle.has("laws"), "a party carrying no keystone fights under no law")
	## No more key rocks in a mine whose keystone is out.
	var after: Dictionary = solo_take.duplicate(true)
	cmd(after, "a", "keystone", {"choice": "take"})
	cmd(after, "b", "keystone", {"choice": "take"})
	DeepDescent._enter(after, {"kind": "vein", "id": ""}, DeepDescent.streams_of(after))
	check(DeepDescent.key_rock(after).is_empty(), "a mine whose keystone is taken shows no more key rocks")
	## Left in the rock: no law, no more key rocks, and the Rift is lost for the run.
	var left: Dictionary = solo_take.duplicate(true)
	cmd(left, "a", "keystone", {"choice": "leave"})
	var gone: Dictionary = cmd(left, "b", "keystone", {"choice": "leave"})
	check(gone.ok and not bool(gone.event.decided.taken) and DeepDescent.keystone_state(left, "QUARRY") == "left" and DeepDescent.party_laws(left).is_empty()
		and DeepDescent.rift_lost(left) and not DeepDescent.rift_open(left), "both leave it: it stays in the rock, and the Rift stays shut")
	DeepDescent._enter(left, {"kind": "vein", "id": ""}, DeepDescent.streams_of(left))
	check(DeepDescent.key_rock(left).is_empty(), "and the mine shows no more key rocks")
	## A split word is a coin toss, said as one.
	var takes: int = 0
	for flip in range(12):
		var split: Dictionary = solo_take.duplicate(true)
		split.rng = DeepRng.save(DeepRng.streams(900 + flip))
		cmd(split, "a", "keystone", {"choice": "take"})
		var tossed: Dictionary = cmd(split, "b", "keystone", {"choice": "leave"})
		var how: Dictionary = tossed.event.decided.get("toss", {})
		if str(how.get("how", "")) != "toss" or (str(how.get("won", "")) == "take") != bool(tossed.event.decided.taken):
			takes = -100
		if bool(tossed.event.decided.taken):
			takes += 1
	check(takes > 0 and takes < 12, "one each way is a coin toss, and it falls both ways over twelve (%d taken)" % takes)
	## The fallen are not asked, and someone gone does not hold the room.
	var carried: Dictionary = solo_take.duplicate(true)
	DeepDescent.player(carried, "b").downed = true
	check(not cmd(carried, "b", "keystone", {"choice": "leave"}).ok, "a downed lapidary has no word on it")
	var alone: Dictionary = cmd(carried, "a", "keystone", {"choice": "take"})
	check(alone.ok and bool(alone.event.decided.taken), "and the one standing decides alone")
	var absent: Dictionary = solo_take.duplicate(true)
	cmd(absent, "a", "keystone", {"choice": "take"})
	DeepDescent.set_connected(absent, "b", false)
	var moved: Dictionary = DeepDescent.settle_absent(absent)
	check(not moved.is_empty() and bool(moved.keystone.taken) and DeepDescent.keystone_state(absent, "QUARRY") == "taken", "when the one still to speak leaves, the rest have said")
	## Nobody left standing to say: what was said decides, and with nothing said it is taken.
	var nobody: Dictionary = solo_take.duplicate(true)
	DeepDescent.player(nobody, "b").downed = true
	DeepDescent.set_connected(nobody, "a", false)
	var kept: Dictionary = DeepDescent.settle_absent(nobody)
	check(not kept.is_empty() and bool(kept.keystone.taken) and bool(kept.get("finished", false)) and nobody.phase == "tunnels", "a freed keystone nobody is left standing to speak for is taken, and the room closes")
	## A swing at the key rock is never refused: at worst it leaves the striker on 1 health.
	var thin: Dictionary = _key_vein(12)
	var ta: Dictionary = DeepDescent.player(thin, "a")
	var trock: Dictionary = DeepDescent.key_rock(thin)
	var plain_spot: int = (int(trock.spot) + 1) % DeepDescent.VEIN_SPOTS
	ta.strikes = 5
	ta.hp = 3
	check(not cmd(thin, "a", "strike", {"spot": plain_spot}).ok and int(ta.hp) == 3, "an ordinary rock refuses a swing that would finish you")
	var bled: Dictionary = cmd(thin, "a", "strike", {"spot": int(trock.spot)})
	check(bled.ok and int(ta.hp) == 1 and int(bled.event.hp_cost) == 2 and int(ta.strikes) == 6, "the key rock takes what it can and leaves 1 health")
	var tbill: Dictionary = DeepDescent.keystone_bill(thin, "a")
	check(bool(tbill.floor) and int(tbill.pays) == 0 and int(tbill.total) > 0, "from 1 health the bill says so: it will cost nothing more")
	var dry: Dictionary = _free_key_rock(thin, "a")
	check(dry.ok and bool(dry.event.keystone.freed) and int(ta.hp) == 1, "and it can still be freed")
	## Walked away from, cracked: the next plain vein has a fresh key rock.
	var walked: Dictionary = _key_vein(13)
	cmd(walked, "a", "strike", {"spot": int(DeepDescent.key_rock(walked).spot)})
	cmd(walked, "a", "stop_mining", {})
	cmd(walked, "b", "stop_mining", {})
	check(walked.phase == "tunnels" and DeepDescent.keystone_state(walked, "QUARRY") == "cracked" and DeepDescent.keystone_due(walked), "a cracked key rock can be walked away from")
	DeepDescent._enter(walked, {"kind": "vein", "id": ""}, DeepDescent.streams_of(walked))
	check(not DeepDescent.key_rock(walked).is_empty() and not bool(DeepDescent.key_rock(walked).cracked), "and the next plain vein holds it again, uncracked")
	## The Rift's door. Three taken: the way down from the last boss opens. One short: the won
	## run ends in that boss's hall, and the cage up is free.
	var run3: Dictionary = DeepDescent.new_run(key_config(61))
	run3.keystones["QUARRY"] = {"state": "taken", "by": "a", "depth": 3}
	_to_boss_hall(run3)
	var second: String = str(DeepDescent.fork_offers(run3)[0])
	check(DeepDescent.fork_offers(run3).size() == 2 and _push_into(run3, second), "the first fork is as it was: two mines, and the party goes into one")
	check(DeepDescent.keystone_slots(run3).size() == 3 and str(DeepDescent.keystone_slots(run3)[1].mine) == second and DeepDescent.keystones_missing(run3) == [second]
		and DeepDescent.party_laws(run3) == ["MOMENTUM"], "its keystone is now asked for, and the Quarry's law came along")
	run3.keystones[second] = {"state": "taken", "by": "b", "depth": 4}
	_to_boss_hall(run3)
	var third: String = str(DeepDescent.fork_offers(run3)[0])
	check(_push_into(run3, third) and DeepDescent.run_slot(run3) == 3, "on into the third mine")
	_to_boss_hall(run3)
	var short: Dictionary = run3.duplicate(true)
	check(DeepDescent.fork_offers(short).is_empty() and DeepDescent.next_mine(short).is_empty() and DeepDescent.keystones_missing(short) == [third] and DeepDescent.rift_lost(short)
		and DeepDescent.run_won(short), "one keystone short, there is no way down from the last boss: the run is won here")
	var sealed: Dictionary = cmd(short, "a", "choose", {"choice": "descend"})
	check(not sealed.ok and str(sealed.error).contains("sealed") and str(sealed.error).contains(str(DeepContent.keystone(third).name)), "going down is refused, and the refusal names the keystone: %s" % str(sealed.get("error", "")))
	check(DeepDescent.lift_cost(short) == 0 and cmd(short, "a", "choose", {"choice": "lift"}).ok and cmd(short, "b", "choose", {"choice": "lift"}).ok
		and short.phase == "over" and short.outcome == "conquered", "the cage up is free, and riding it ends the run conquered")
	check(DeepDescent.results(short).keystones.size() == 3 and str(DeepDescent.results(short).keystones[2].state).is_empty(), "the results carry the door as the run left it")
	run3.keystones[third] = {"state": "taken", "by": "a", "depth": 6}
	var rift: String = DeepDescent.endless_mine()
	check(DeepDescent.rift_open(run3) and DeepDescent.fork_offers(run3) == [rift] and _push_into(run3, rift), "with all three the way down opens, into the Rift")
	check(DeepDescent.keystone_slots(run3).size() == 3 and DeepDescent.party_keystones(run3).size() == 3 and not DeepDescent.keystone_due(run3) and DeepDescent.rift_open(run3),
		"in the Rift the door stays as it was filled, and no keystone is due")
	var laws_below: Array = DeepDescent.party_laws(run3)
	check(laws_below.has("MOMENTUM") and laws_below.size() == [second, third].filter(func(k: String) -> bool: return not str(DeepContent.keystone(k).law).is_empty()).size() + 1,
		"every written law of the three binds the Rift's fights: %s" % str(laws_below))
	DeepDescent._enter(run3, {"kind": "vein", "id": ""}, DeepDescent.streams_of(run3))
	check(DeepDescent.key_rock(run3).is_empty(), "and the Rift's veins hold no key rock")
	## Saves: a run saved before keystones loads and plays without them; a keystone run
	## saved over a cracked rock picks up where it was.
	var old_config: Dictionary = config(14, true)
	old_config.keystones = false
	var old: Dictionary = JSON.parse_string(JSON.stringify(DeepDescent.new_run(old_config)))
	DeepDescent._enter(old, {"kind": "vein", "id": ""}, DeepDescent.streams_of(old))
	check(not DeepDescent.keystones_on(old) and DeepDescent.key_rock(old).is_empty() and cmd(old, "a", "strike", {"spot": 0}).ok, "a save from before keystones loads and mines as it did")
	var saved: Dictionary = _key_vein(15)
	var srock: Dictionary = DeepDescent.key_rock(saved)
	cmd(saved, "a", "strike", {"spot": int(srock.spot)})
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(saved))
	check(DeepDescent.keystones_on(loaded) and DeepDescent.key_rock(loaded) == DeepDescent.key_rock(saved) and DeepDescent.keystone_bill(loaded, "a").costs.size() == int(DeepDescent.key_rock(saved).left)
		and DeepDescent.keystone_state(loaded, "QUARRY") == "cracked", "a keystone run saved over a cracked rock loads with its bill")
	var resumed: Dictionary = _free_key_rock(loaded, "a")
	check(resumed.ok and bool(resumed.event.keystone.freed) and cmd(loaded, "a", "keystone", {"choice": "take"}).ok and cmd(loaded, "b", "keystone", {"choice": "take"}).ok
		and DeepDescent.party_laws(loaded) == ["MOMENTUM"], "and is freed and taken as if it had never been put down")
	## A run picked up from its checkpoint asks the word again.
	var asked: Dictionary = solo_take.duplicate(true)
	cmd(asked, "a", "keystone", {"choice": "take"})
	DeepDescent.forget_votes(asked)
	check(DeepDescent.keystone_pending(asked).votes.is_empty() and DeepDescent.keystone_state(asked, "QUARRY") == "freed", "a resumed run asks the party's word on a freed keystone again")
