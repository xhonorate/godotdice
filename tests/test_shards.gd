extends SceneTree
## Birthstone shards (docs/SHARDS.md, December 17, 2026): a sleeping delver's stone is three
## pieces found in their own hall (the boss's, a vein's, an elite's), and the player wakes them
## once it is whole. A boss kill no longer brings anyone.

var checks: int = 0
var failures: Array = []

const ALL: Array = ["boss", "vein", "elite"]

class Loopback extends Node:
	## Two sessions wired to each other, as tests/test_net.gd wires them.
	signal packet_received(peer_id: String, bytes: PackedByteArray)
	signal peer_connected(peer_id: String)
	signal peer_disconnected(peer_id: String)
	signal connected
	signal failed(message: String)
	var other: Node = null
	var my_peer_id: String = "1"
	func send(_peer_id: String, bytes: PackedByteArray) -> Error:
		if other == null:
			return ERR_UNAVAILABLE
		other.packet_received.emit(my_peer_id, bytes.duplicate())
		return OK
	func close() -> void:
		pass

func _init() -> void:
	DeepSaveStore.override_directory = "user://test_scratch"
	_test_rule()
	_test_profile()
	_test_migration()
	_test_old_boss_rule_gone()
	_test_run_entry()
	_test_vein()
	_test_vein_odds()
	_test_elite()
	_test_boss()
	_test_not_wanted()
	_test_no_extra_rolls()
	_test_daily()
	_test_grants()
	_test_session()
	print("Shards: %d assertions, %d failures" % [checks, failures.size()])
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

func wants(character: String, missing: Array = ALL) -> Dictionary:
	return {DeepProfile.shard_hall(character): {"character": character, "missing": missing.duplicate()}}

func seat(id: String, name: String, wanted: Dictionary, carat: int = 20) -> Dictionary:
	return {"id": id, "name": name, "character": "ARDOR", "shards_wanted": wanted,
		"rail": [stone("STRIKE", carat, 4, 3, id + "_strike"), stone("GUARD", carat, 4, 3, id + "_guard"), stone("MEND", carat, 4, 3, id + "_mend")], "dice": dice("ARDOR", id)}

func config(seed_value: int, mine: String, wanted: Array) -> Dictionary:
	## A run set down in a mine, one seat for each table of wanted pieces: "a", "b", "c".
	var players: Array = []
	var ids: Array = ["a", "b", "c", "d"]
	for index in range(wanted.size()):
		players.append(seat(str(ids[index]), "P%d" % index, wanted[index]))
	return {"seed": seed_value, "mine": mine, "boons": false, "players": players}

func cmd(state: Dictionary, who: String, kind: String, fields: Dictionary = {}) -> Dictionary:
	var c: Dictionary = {"kind": kind}
	c.merge(fields)
	return DeepDescent.command(state, who, c)

func enter_vein(state: Dictionary, kind: String = "vein") -> void:
	state.phase = "tunnels"
	state.depth = 3
	state.chamber = {}
	DeepDescent._enter(state, {"kind": kind, "id": ""}, DeepDescent.streams_of(state))

func shard_spots(state: Dictionary) -> Array:
	return state.chamber.vein.spots.filter(func(sp: Dictionary) -> bool: return str(sp.kind) == "shard")

func won_fight(state: Dictionary, elite: bool, warden: String = "") -> Dictionary:
	## A fight begun and won at once, settled as a real win is.
	state.phase = "chamber"
	var kind: String = "warden" if not warden.is_empty() else ("elite" if elite else "fight")
	state.chamber = {"kind": kind, "depth": state.depth, "settled": false}
	var streams: Dictionary = DeepDescent.streams_of(state)
	DeepDescent._start_fight(state, streams, elite, warden)
	state.rng = DeepRng.save(streams)
	return DeepDescent._settle_fight(state, "victory")

func boss_fight(state: Dictionary) -> Dictionary:
	state.depth = DeepDescent.bottom_of(state)
	return won_fight(state, false, DeepDescent.warden_key(state, int(state.depth)))

# --- the rule ------------------------------------------------------------------------------------

func _test_rule() -> void:
	check(DeepProfile.SHARD_SOURCES == ALL, "three sources, boss, vein, elite: %s" % str(DeepProfile.SHARD_SOURCES))
	var halls: Dictionary = {"ARDOR": "", "VESPER": "SEEPS", "CADENCE": "GLASS_VEINS", "RUE": "WARRENS", "PUCK": "FURNACE", "FLORIN": "GEODE"}
	for key in halls:
		check(DeepProfile.shard_hall(str(key)) == str(halls[key]), "%s's pieces lie in %s (%s)" % [str(key), str(halls[key]) if not str(halls[key]).is_empty() else "no hall", DeepProfile.shard_hall(str(key))])
	check(float(DeepContent.constant("shard_vein_chance", 0)) == 25.0 and absf(float(DeepContent.constant("shard_elite_chance", 0)) - 33.3) < 0.01,
		"a vein holds the rock one time in four, an elite gives the piece one time in three")
	var swings: Dictionary = DeepContent.constant("shard_swings", {})
	check(swings.size() == 3 and swings.has("1") and swings.has("2") and swings.has("3"), "1 to 3 more swings free it: %s" % str(swings))

# --- the profile ---------------------------------------------------------------------------------

func _test_profile() -> void:
	var p: Dictionary = DeepProfile.new_profile("Shards")
	check(p.shards == {} and p.shards_whole == [] and not DeepProfile.repair(p) and not DeepProfile.upgrade(p), "a new profile has no pieces, and nothing to mend")
	var wanted: Dictionary = DeepProfile.shards_wanted(p)
	check(wanted.size() == 5 and not wanted.has("QUARRY") and str(wanted.SEEPS.character) == "VESPER" and wanted.SEEPS.missing == ALL and str(wanted.GEODE.character) == "FLORIN",
		"a new player lacks every piece of the five sleepers' stones: %s" % str(wanted.keys()))
	check(DeepProfile.grant_shard(p, "VESPER", "vein") and not DeepProfile.grant_shard(p, "VESPER", "vein"), "a piece is new once")
	check(not DeepProfile.grant_shard(p, "VESPER", "keystone") and not DeepProfile.grant_shard(p, "ARDOR", "boss") and not DeepProfile.grant_shard(p, "NOBODY", "boss"),
		"no unknown source, no piece of the waking delver's stone, nobody unknown")
	DeepProfile.grant_shard(p, "VESPER", "elite")
	check(DeepProfile.shards(p, "VESPER") == ["vein", "elite"] and DeepProfile.shard_count(p, "VESPER") == 2 and not DeepProfile.stone_whole(p, "VESPER"),
		"two pieces, listed in order: %s" % str(DeepProfile.shards(p, "VESPER")))
	check(DeepProfile.shards_wanted(p).SEEPS.missing == ["boss"], "and only the boss's is still wanted")
	## Two stones made whole wake in the order they were finished.
	for source in ["elite", "boss", "vein"]:
		DeepProfile.grant_shard(p, "CADENCE", source)
	check(DeepProfile.stone_whole(p, "CADENCE") and DeepProfile.whole_stones(p) == ["CADENCE"], "the third piece makes the stone whole")
	DeepProfile.grant_shard(p, "VESPER", "boss")
	check(DeepProfile.whole_stones(p) == ["CADENCE", "VESPER"] and p.shards_whole == ["CADENCE", "VESPER"], "two whole stones, in the order they were finished: %s" % str(DeepProfile.whole_stones(p)))
	check(not DeepProfile.shards_wanted(p).has("SEEPS") and not DeepProfile.shards_wanted(p).has("GLASS_VEINS") and DeepProfile.shards_wanted(p).size() == 3,
		"a whole stone wants nothing more")
	check(not bool(p.characters.VESPER.unlocked) and not bool(p.characters.CADENCE.unlocked), "a whole stone's delver sleeps until woken")
	## The waking: as a delver always joined.
	var bowl: int = p.bowl.size()
	check(not DeepProfile.wake(p, "RUE"), "a delver whose stone is not whole cannot be woken")
	check(DeepProfile.wake(p, "VESPER") and bool(p.characters.VESPER.unlocked) and bool(p.characters.VESPER.get("fresh", false)) and p.bowl.size() == bowl + 5,
		"waking Vesper unlocks her, with her five dice in the bowl (%d)" % p.bowl.size())
	check(p.characters.VESPER.rail.any(func(s: Variant) -> bool: return s != null), "and her sockets set from the vault: %s" % str(p.characters.VESPER.rail))
	check(DeepProfile.whole_stones(p) == ["CADENCE"] and p.shards_whole == ["CADENCE"] and not DeepProfile.stone_whole(p, "VESPER"), "she leaves the whole list")
	check(not DeepProfile.wake(p, "VESPER") and not DeepProfile.grant_shard(p, "VESPER", "vein") and DeepProfile.shard_count(p, "VESPER") == 3, "woken once; her stone wants nothing more")
	check(DeepProfile.unlocked_characters(p) == ["ARDOR", "VESPER"], "Ardor and Vesper are awake: %s" % str(DeepProfile.unlocked_characters(p)))

func _test_migration() -> void:
	## An old save, from before the pieces: the boss's piece for every hall it has beaten.
	var old: Dictionary = DeepProfile.new_profile("Old")
	old.erase("shards")
	old.erase("shards_whole")
	old.mines.SEEPS.boss = true
	old.mines.SEEPS.unlocked = true
	old.hazard = {"top": 1, "tiers": {"1": {"mines": {"WARRENS": {"unlocked": true, "boss": true, "deepest": 22, "wardens": [8, 16, 22], "runs": 1}}}}}
	check(DeepProfile.repair(old) and old.shards is Dictionary and old.shards_whole is Array, "repair puts the record back")
	check(DeepProfile.upgrade(old) and DeepProfile.shards(old, "VESPER") == ["boss"] and DeepProfile.shards(old, "RUE") == ["boss"] and DeepProfile.shards(old, "CADENCE").is_empty(),
		"the halls beaten, on any tier, give the boss's piece: %s" % str(old.shards))
	check(DeepProfile.unlocked_characters(old) == ["ARDOR"], "and wake nobody: %s" % str(DeepProfile.unlocked_characters(old)))
	check(not DeepProfile.upgrade(old), "and an upgraded save is left alone")
	## Delvers already awake stay awake, and want nothing.
	var kept: Dictionary = DeepProfile.new_profile("Kept")
	DeepProfile.unlock_character(kept, "VESPER")
	DeepProfile.unlock_character(kept, "CADENCE")
	for key in ["QUARRY", "SEEPS", "GEODE"]:
		kept.mines[key].boss = true
	DeepProfile.upgrade(kept)
	check(bool(kept.characters.VESPER.unlocked) and bool(kept.characters.CADENCE.unlocked) and DeepProfile.shards(kept, "VESPER").is_empty(),
		"delvers a boss brought under the old rule stay awake, with no pieces wanted")
	check(not DeepProfile.shards_wanted(kept).has("SEEPS") and not DeepProfile.shards_wanted(kept).has("GLASS_VEINS") and DeepProfile.shards(kept, "FLORIN") == ["boss"],
		"and the Hollow's boss beaten gives Florin's piece")
	check(not bool(kept.characters.RUE.unlocked) and not bool(kept.characters.PUCK.unlocked), "three bosses beaten bring nobody more")
	## A save with the vein's and elite's pieces already (written by hand) and its boss beaten: whole.
	var near: Dictionary = DeepProfile.new_profile("Near")
	near.shards = {"PUCK": ["vein", "elite"]}
	near.mines.FURNACE.boss = true
	DeepProfile.upgrade(near)
	check(DeepProfile.stone_whole(near, "PUCK") and near.shards_whole == ["PUCK"], "the boss's piece can finish a stone on the way in")
	## A damaged record is mended.
	var bad: Dictionary = DeepProfile.new_profile("Bad")
	bad.shards = "junk"
	bad.shards_whole = 7
	check(DeepProfile.repair(bad) and bad.shards == {} and bad.shards_whole == [], "a record of the wrong kind is put back empty")
	bad.shards = {"VESPER": ["vein", "vein", "nonsense"], "NOBODY": ["boss"], "ARDOR": ["boss"], "RUE": "x", "CADENCE": []}
	bad.shards_whole = ["RUE", 5, "VESPER"]
	check(DeepProfile.repair(bad) and bad.shards == {"VESPER": ["vein"]} and bad.shards_whole == [], "unknown delvers and sources go, twice is once, and the whole list holds only whole stones: %s %s" % [str(bad.shards), str(bad.shards_whole)])
	bad.shards = {"PUCK": ALL.duplicate()}
	check(DeepProfile.repair(bad) and bad.shards_whole == ["PUCK"] and DeepProfile.whole_stones(bad) == ["PUCK"], "a whole stone the list lost is put back on it")
	check(not DeepProfile.repair(bad), "and a mended record is left alone")

func _test_old_boss_rule_gone() -> void:
	var source: Script = load("res://sim/profile.gd")
	var names: Array = source.get_script_method_list().map(func(m: Dictionary) -> String: return str(m.name))
	check(not names.has("bosses_to_meet") and not names.has("_bring_lapidaries"), "the old rule's count is gone")
	var p: Dictionary = DeepProfile.new_profile("Bosses")
	var granted: Array = DeepProfile.grant_conquest(p, "QUARRY", 0, 1) + DeepProfile.grant_conquest(p, "SEEPS", 0, 2) + DeepProfile.grant_conquest(p, "GEODE", 1, 3)
	check(not granted.any(func(u: Dictionary) -> bool: return u.has("character")) and DeepProfile.unlocked_characters(p) == ["ARDOR"],
		"three bosses beaten bring nobody: %s" % str(granted))
	check(p.shards.is_empty(), "a conquest gives no piece of itself: the run does")
	var result: Dictionary = {"run_id": "r1", "mine": "GLASS_VEINS", "from_mine": "QUARRY", "outcome": "conquered", "depth": 22, "deepest": 22, "wardens": [8, 16, 22],
		"mines": [{"mine": "QUARRY", "deepest": 16, "wardens": [8, 12, 16], "boss": true, "slot": 1}, {"mine": "SEEPS", "deepest": 22, "wardens": [8, 16, 22], "boss": true, "slot": 2},
			{"mine": "GLASS_VEINS", "deepest": 22, "wardens": [8, 16, 22], "boss": true, "slot": 3}],
		"players": {"a": {"haul": [], "dice": [], "stats": {}, "rail": []}}}
	var home: Dictionary = DeepProfile.new_profile("Home")
	var applied: Dictionary = DeepProfile.apply_result(home, result, "a")
	check(not applied.unlocked.any(func(u: Dictionary) -> bool: return u.has("character")) and DeepProfile.unlocked_characters(home) == ["ARDOR"] and applied.shards.is_empty(),
		"a run home with three bosses beaten brings nobody either: %s" % str(applied.unlocked))
	DeepProfile.upgrade(home)
	check(DeepProfile.shards(home, "VESPER") == ["boss"] and DeepProfile.shards(home, "CADENCE") == ["boss"], "and the next load finds the halls' boss pieces held")

# --- the run -------------------------------------------------------------------------------------

func _test_run_entry() -> void:
	var state: Dictionary = DeepDescent.new_run(config(5, "SEEPS", [wants("VESPER"), {}]))
	check(state.players[0].shards_wanted == wants("VESPER") and state.players[1].shards_wanted == {}, "each player's wanted pieces ride on their run entry")
	var junk: Dictionary = {"SEEPS": {"character": "RUE", "missing": ["boss"]}, "QUARRY": {"character": "ARDOR", "missing": ALL}, "WARRENS": {"character": "RUE", "missing": ["vein", "nope", "vein"]},
		"FURNACE": {"character": "PUCK", "missing": "boss"}, "GEODE": "x"}
	var cleaned: Dictionary = DeepDescent.new_run(config(5, "SEEPS", [junk])).players[0].shards_wanted
	check(cleaned == {"WARRENS": {"character": "RUE", "missing": ["vein"]}}, "a table of the wrong shape is cleaned: %s" % str(cleaned))
	check(DeepDescent.hall_delver(state) == "VESPER" and DeepDescent.hall_delver(DeepDescent.new_run(config(5, "QUARRY", [{}]))).is_empty()
		and DeepDescent.hall_delver(DeepDescent.new_run(config(5, "RIFT", [{}]))).is_empty(), "the Seeps are Vesper's hall; the Quarry and the Rift nobody's")
	check(DeepDescent.shard_wanted(state, "vein") and DeepDescent.shard_wanted(state, "vein", "a") and not DeepDescent.shard_wanted(state, "vein", "b"), "and who lacks the hall's piece is known")

func _shard_vein(mine: String, wanted: Array, from_seed: int = 1) -> Dictionary:
	## The first run from this seed on whose plain vein the shard rock lies.
	for seed_value in range(from_seed, from_seed + 400):
		var state: Dictionary = DeepDescent.new_run(config(seed_value, mine, wanted))
		enter_vein(state)
		if not DeepDescent.shard_rock(state).is_empty():
			return state
	return {}

func _test_vein() -> void:
	## Three in the party: a and b lack Vesper's vein piece, c does not. b has fallen.
	var state: Dictionary = _shard_vein("SEEPS", [wants("VESPER"), wants("VESPER", ["vein", "elite"]), {}])
	check(not state.is_empty(), "a vein in the Seeps holds a shard rock")
	if state.is_empty():
		return
	var rock: Dictionary = DeepDescent.shard_rock(state)
	var spot: Dictionary = state.chamber.vein.spots[int(rock.spot)]
	var hardness: int = int(spot.hardness)
	check(str(spot.glint) == "shard" and str(rock.character) == "VESPER" and str(rock.mine) == "SEEPS" and hardness - 1 >= 1 and hardness - 1 <= 3,
		"the rock glows in Vesper's color and wants 1 to 3 swings after the crack: %s" % str(spot))
	check(not bool(rock.cracked) and int(rock.left) == -1 and not bool(rock.freed) and DeepDescent.shard_bill(state, "a").is_empty(), "before the first swing nothing is known of it")
	var keyed: Array = state.chamber.vein.spots.filter(func(sp: Dictionary) -> bool: return str(sp.kind) == "keystone")
	check(DeepDescent.keystones_on(state) and keyed.size() == 1 and int(keyed[0].index) != int(rock.spot), "it never takes the key rock's place")
	var a: Dictionary = DeepDescent.player(state, "a")
	var b: Dictionary = DeepDescent.player(state, "b")
	b.downed = true
	b.mining = false
	var crack: Dictionary = cmd(state, "a", "strike", {"spot": int(rock.spot)})
	check(crack.ok and not bool(crack.event.through) and bool(crack.event.shard.cracked) and int(crack.event.shard.left) == hardness - 1 and int(crack.event.hp_cost) == 0
		and not crack.event.has("shards"), "the first swing cracks it: %d more to free it" % (hardness - 1))
	var bill: Dictionary = DeepDescent.shard_bill(state, "a")
	check(int(bill.swings) == hardness - 1 and bill.costs == range(1, hardness), "each more swing at the striker's own climbing price: %s" % str(bill.get("costs", [])))
	check(DeepDescent.shard_move(state, "a", 1).get("spot", -1) == int(rock.spot), "a walker knows the next swing")
	## Low on health: the swing is never refused, and leaves whoever swung on 1.
	a.hp = 2
	var last: Dictionary = {}
	for _swing in range(hardness - 1):
		last = cmd(state, "a", "strike", {"spot": int(rock.spot)})
		check(last.ok and int(a.hp) >= 1, "a swing at the shard rock is never refused: %s" % str(last.get("error", "")))
	check(int(a.hp) == 1 or hardness - 1 == 1, "and leaves the striker on 1 health at worst (%d)" % int(a.hp))
	check(last.ok and bool(last.event.through) and bool(last.event.shard.freed) and str(last.event.result.kind) == "shard", "the last swing frees it")
	var pieces: Array = last.event.get("shards", [])
	check(pieces.size() == 1 and str(pieces[0].kind) == "shard" and str(pieces[0].character) == "VESPER" and str(pieces[0].source) == "vein" and str(pieces[0].mine) == "SEEPS"
		and pieces[0].to == ["a", "b"], "the vein's piece goes to everyone who lacks it, fallen b too, not c: %s" % str(pieces))
	check(DeepDescent.shards_found(state).size() == 1 and a.shards_wanted.SEEPS.missing == ["boss", "elite"] and b.shards_wanted.SEEPS.missing == ["elite"],
		"found, it is recorded and wanted no more: %s %s" % [str(a.shards_wanted), str(b.shards_wanted)])
	var results: Dictionary = DeepDescent.results(state)
	check(results.shards.a == [{"character": "VESPER", "source": "vein", "mine": "SEEPS"}] and results.shards.b.size() == 1 and results.shards.c.is_empty(),
		"the run's results list each player's pieces: %s" % str(results.shards))
	## Nobody lacks it now: no vein in this run holds the rock again.
	var again: int = 0
	for _vein in range(60):
		enter_vein(state)
		again += shard_spots(state).size()
	check(again == 0, "once found, no vein holds it again (%d)" % again)
	## Walked away from, it is gone with the room.
	var left: Dictionary = _shard_vein("SEEPS", [wants("VESPER")], 50)
	if not left.is_empty():
		var at: int = int(DeepDescent.shard_rock(left).spot)
		cmd(left, "a", "strike", {"spot": at})
		var walked: Dictionary = cmd(left, "a", "stop_mining")
		check(walked.ok and bool(walked.event.get("finished", false)) and DeepDescent.shards_found(left).is_empty() and left.players[0].shards_wanted.SEEPS.missing == ALL,
			"walked away from, the rock is gone with the room and nothing is found")

func _test_vein_odds() -> void:
	var rocks: int = 0
	var after: Dictionary = {}
	var places: Dictionary = {}
	var beside_key: bool = true
	for seed_value in range(1, 401):
		var state: Dictionary = DeepDescent.new_run(config(seed_value, "SEEPS", [wants("VESPER")]))
		enter_vein(state)
		var found: Array = shard_spots(state)
		if found.size() > 1:
			beside_key = false
		if found.is_empty():
			continue
		rocks += 1
		after[int(found[0].hardness) - 1] = int(after.get(int(found[0].hardness) - 1, 0)) + 1
		places[int(found[0].index)] = true
		var keyed: Array = state.chamber.vein.spots.filter(func(sp: Dictionary) -> bool: return str(sp.kind) == "keystone")
		if keyed.size() != 1 or state.chamber.vein.spots.size() != DeepDescent.VEIN_SPOTS:
			beside_key = false
	check(rocks >= 65 and rocks <= 135, "about one plain vein in four holds the rock: %d of 400" % rocks)
	check(beside_key and places.size() == DeepDescent.VEIN_SPOTS, "one rock at most, beside the key rock, in any of the six places")
	check(after.size() == 3 and int(after.get(1, 0)) > int(after.get(3, 0)) and int(after.get(2, 0)) > int(after.get(3, 0)), "1, 2 or 3 more swings, 3 the least likely: %s" % str(after))
	## Never a motherlode, never a vein outside the hall, every Hazard tier.
	var lodes: int = 0
	var wrong: int = 0
	var hazard: int = 0
	for seed_value in range(1, 121):
		var lode: Dictionary = DeepDescent.new_run(config(seed_value, "SEEPS", [wants("VESPER")]))
		enter_vein(lode, "motherlode")
		lodes += shard_spots(lode).size()
		var other: Dictionary = DeepDescent.new_run(config(seed_value, "GLASS_VEINS", [wants("VESPER")]))
		enter_vein(other)
		wrong += shard_spots(other).size()
		var quarry: Dictionary = DeepDescent.new_run(config(seed_value, "QUARRY", [wants("VESPER")]))
		enter_vein(quarry)
		wrong += shard_spots(quarry).size()
		var tiered_config: Dictionary = config(seed_value, "SEEPS", [wants("VESPER")])
		tiered_config.hazard = 3
		var tiered: Dictionary = DeepDescent.new_run(tiered_config)
		enter_vein(tiered)
		hazard += shard_spots(tiered).size()
	check(lodes == 0, "a motherlode never holds the rock")
	check(wrong == 0, "nor a vein in another hall, or in the Quarry")
	check(hazard >= 12, "a Hazard tier's veins hold it too: %d of 120" % hazard)

func _test_elite() -> void:
	var hits: int = 0
	var ordinary: int = 0
	var shown: Dictionary = {}
	for seed_value in range(1, 301):
		var state: Dictionary = DeepDescent.new_run(config(seed_value, "SEEPS", [wants("VESPER"), wants("VESPER", ["elite"]), {}]))
		state.depth = 5
		state.players[1].downed = true
		var settle: Dictionary = won_fight(state, true)
		if settle.has("shards"):
			hits += 1
			shown = settle.shards[0]
			if state.players[0].shards_wanted.SEEPS.missing != ["boss", "vein"] or state.players[1].shards_wanted.has("SEEPS"):
				shown = {}
		var plain: Dictionary = DeepDescent.new_run(config(seed_value, "SEEPS", [wants("VESPER")]))
		plain.depth = 5
		if won_fight(plain, false).has("shards"):
			ordinary += 1
	check(hits >= 70 and hits <= 130, "an elite won in the hall gives the piece about one time in three: %d of 300" % hits)
	check(str(shown.get("source", "")) == "elite" and shown.get("to", []) == ["a", "b"], "to everyone who lacks it, fallen or not: %s" % str(shown))
	check(ordinary == 0, "an ordinary fight never does")
	## Lost, nothing.
	var lost: Dictionary = DeepDescent.new_run(config(3, "SEEPS", [wants("VESPER")]))
	lost.depth = 5
	lost.phase = "chamber"
	lost.chamber = {"kind": "elite", "depth": 5, "settled": false}
	DeepDescent._start_fight(lost, DeepDescent.streams_of(lost), true, "")
	check(not DeepDescent._settle_fight(lost, "defeat").has("shards") and not lost.has("shard_rng"), "a lost elite rolls nothing")

func _test_boss() -> void:
	var state: Dictionary = DeepDescent.new_run(config(9, "SEEPS", [wants("VESPER", ["boss"]), wants("VESPER"), {}]))
	state.players[1].downed = true
	var settle: Dictionary = boss_fight(state)
	var pieces: Array = settle.get("shards", [])
	check(bool(state.records.boss) and pieces.size() == 1 and str(pieces[0].source) == "boss" and pieces[0].to == ["a", "b"] and not state.players[0].shards_wanted.has("SEEPS"),
		"the hall's final boss gives its piece to everyone who lacks it, standing or fallen: %s" % str(pieces))
	check(not boss_fight(state).has("shards"), "and only once")
	## A Warden is not the boss.
	var warden: Dictionary = DeepDescent.new_run(config(9, "SEEPS", [wants("VESPER")]))
	warden.depth = int(warden.schedule.wardens[0])
	check(not won_fight(warden, false, DeepDescent.warden_key(warden, int(warden.depth))).has("shards"), "a Warden gives no piece")
	## The Rift is nobody's hall.
	var rift: Dictionary = DeepDescent.new_run(config(9, "RIFT", [wants("VESPER"), wants("FLORIN")]))
	rift.depth = 24
	check(not won_fight(rift, false, DeepDescent.warden_key(rift, 24)).has("shards") and DeepDescent.shards_found(rift).is_empty(), "the Rift's bosses give none")
	## A real fight: the piece rides on the step's event.
	var real: Dictionary = DeepDescent.new_run(config(9, "SEEPS", [wants("VESPER")]))
	real.depth = DeepDescent.bottom_of(real)
	real.phase = "chamber"
	real.chamber = {"kind": "warden", "depth": real.depth, "settled": false}
	var streams: Dictionary = DeepDescent.streams_of(real)
	DeepDescent._start_fight(real, streams, false, DeepDescent.warden_key(real, int(real.depth)))
	real.rng = DeepRng.save(streams)
	for foe in real.chamber.battle.enemies:
		foe.hp = 1
		foe.max_hp = 1
	var carried: Array = []
	var guard: int = 0
	while DeepDescent.in_battle(real) and guard < 600:
		guard += 1
		var b: Dictionary = DeepDescent.battle(real)
		if str(b.phase) == "planning":
			for unit in b.players:
				if not bool(unit.locked):
					cmd(real, str(unit.id), "lock")
			continue
		var event: Dictionary = DeepDescent.step(real)
		if event.has("shards"):
			carried.append_array(event.shards)
	check(str(real.chamber.battle.get("outcome", "")) == "victory" and carried.size() == 1 and str(carried[0].source) == "boss", "a boss beaten step by step says so on the step's event: %s" % str(carried))

func _test_not_wanted() -> void:
	var rocks: int = 0
	var given: int = 0
	for seed_value in range(1, 151):
		var state: Dictionary = DeepDescent.new_run(config(seed_value, "SEEPS", [{}, wants("RUE")]))
		enter_vein(state)
		rocks += shard_spots(state).size()
		state.depth = 5
		if won_fight(state, true).has("shards"):
			given += 1
		if boss_fight(state).has("shards"):
			given += 1
		if state.has("shard_rng") or not DeepDescent.shards_found(state).is_empty():
			given += 1
	check(rocks == 0 and given == 0, "nobody lacking this hall's pieces: no rock, no elite's piece, no boss's, no roll (%d, %d)" % [rocks, given])
	var partly: Dictionary = DeepDescent.new_run(config(4, "SEEPS", [wants("VESPER", ["boss"])]))
	var veins: int = 0
	for _vein in range(80):
		enter_vein(partly)
		veins += shard_spots(partly).size()
	check(veins == 0 and not partly.has("shard_rng"), "lacking only the boss's piece, the veins hold no rock and roll nothing")

func _test_no_extra_rolls() -> void:
	for seed_value in [11, 12, 13, 14, 15, 16, 17, 18]:
		var bare: Dictionary = DeepDescent.new_run(config(seed_value, "SEEPS", [{}, {}]))
		var other: Dictionary = DeepDescent.new_run(config(seed_value, "SEEPS", [wants("RUE"), {}]))
		var wanting: Dictionary = DeepDescent.new_run(config(seed_value, "SEEPS", [wants("VESPER"), {}]))
		check(bare.rng == other.rng and bare.rng == wanting.rng, "setting out draws the same with or without pieces wanted")
		enter_vein(bare)
		enter_vein(other)
		enter_vein(wanting)
		check(bare.rng == other.rng and not bare.has("shard_rng") and not other.has("shard_rng") and bare.chamber.vein.spots == other.chamber.vein.spots,
			"a vein nobody lacks the piece of draws nothing more")
		var same: bool = bare.rng == wanting.rng and wanting.has("shard_rng")
		for index in range(bare.chamber.vein.spots.size()):
			if str(wanting.chamber.vein.spots[index].kind) != "shard" and wanting.chamber.vein.spots[index] != bare.chamber.vein.spots[index]:
				same = false
		check(same, "and one somebody lacks draws on its own stream: the rest of the rock is the same")
		bare.depth = 5
		wanting.depth = 5
		var plain: Dictionary = won_fight(bare, true)
		var rolled: Dictionary = won_fight(wanting, true)
		check(bare.rng == wanting.rng and plain.rewards.keys() == rolled.rewards.keys() and str(plain.rewards.a.get("spoils", {})) == str(rolled.rewards.a.get("spoils", {})),
			"an elite's roll for the piece moves nothing else")

func _test_daily() -> void:
	var seats: Array = [{"id": "a", "name": "Ada"}, {"id": "b", "name": "Bo"}]
	var made: Dictionary = DeepEconomy.daily_config("2026-10-10", seats, "daily_shards")
	made.mine = "SEEPS"
	for entry in made.players:
		entry.shards_wanted = wants("VESPER")
	var rocks: int = 0
	var given: int = 0
	for seed_value in range(1, 81):
		made.seed = seed_value
		var state: Dictionary = DeepDescent.new_run(made)
		if seed_value == 1:
			check(state.players.all(func(u: Dictionary) -> bool: return u.shards_wanted.is_empty()) and DeepDescent.hall_delver(state).is_empty(), "the daily dig brings nobody's wanted pieces")
		enter_vein(state)
		rocks += shard_spots(state).size()
		state.depth = 5
		if won_fight(state, true).has("shards") or boss_fight(state).has("shards"):
			given += 1
	check(rocks == 0 and given == 0, "and gives none (%d, %d)" % [rocks, given])

# --- the client's grant --------------------------------------------------------------------------

func _test_grants() -> void:
	var found: Array = [{"kind": "shard", "character": "VESPER", "source": "vein", "mine": "SEEPS", "to": ["a", "b"], "depth": 4},
		{"kind": "shard", "character": "CADENCE", "source": "boss", "mine": "GLASS_VEINS", "to": ["b"], "depth": 22}]
	var p: Dictionary = DeepProfile.new_profile("A")
	var got: Array = DeepProfile.take_shards(p, found, "a")
	check(got.size() == 1 and str(got[0].character) == "VESPER" and str(got[0].source) == "vein" and str(got[0].mine) == "SEEPS" and int(got[0].count) == 1 and not bool(got[0].whole),
		"a client gives its own player only their own pieces: %s" % str(got))
	check(DeepProfile.take_shards(p, found, "a").is_empty() and DeepProfile.shards(p, "VESPER") == ["vein"], "and again gives nothing: a second grant does nothing")
	var q: Dictionary = DeepProfile.new_profile("B")
	DeepProfile.grant_shard(q, "CADENCE", "vein")
	DeepProfile.grant_shard(q, "CADENCE", "elite")
	var both: Array = DeepProfile.take_shards(q, found, "b")
	check(both.size() == 2 and bool(both[1].whole) and int(both[1].count) == 3 and DeepProfile.whole_stones(q) == ["CADENCE"], "a third piece says the stone is whole: %s" % str(both))
	## Settling gives them again: harmless for a client that had them, and the way home for one that missed the event.
	var state: Dictionary = DeepDescent.new_run(config(9, "SEEPS", [wants("VESPER"), wants("VESPER")]))
	boss_fight(state)
	state.phase = "over"
	state.outcome = "fallen"
	var results: Dictionary = DeepDescent.results(state)
	var had: Dictionary = DeepProfile.new_profile("Had")
	check(DeepProfile.take_shards(had, DeepDescent.shards_found(state), "a").size() == 1, "the run screen gives the boss's piece the moment it falls")
	var settled: Dictionary = DeepProfile.apply_result(had, results, "a")
	check(settled.shards.is_empty() and DeepProfile.shards(had, "VESPER") == ["boss"], "settling finds it held, and says nothing new")
	var missed: Dictionary = DeepProfile.new_profile("Missed")
	var home: Dictionary = DeepProfile.apply_result(missed, results, "b")
	check(home.shards.size() == 1 and DeepProfile.shards(missed, "VESPER") == ["boss"], "a player who missed the event gets it on settling, even from a lost run")
	## A whole stone's delver is woken at home, never by the run.
	var whole: Dictionary = DeepProfile.new_profile("Whole")
	DeepProfile.grant_shard(whole, "VESPER", "vein")
	DeepProfile.grant_shard(whole, "VESPER", "elite")
	DeepProfile.apply_result(whole, results, "a")
	check(DeepProfile.whole_stones(whole) == ["VESPER"] and not bool(whole.characters.VESPER.unlocked), "a stone made whole by a run waits at home to be woken")

func _test_session() -> void:
	var good: Dictionary = {"SEEPS": {"character": "VESPER", "missing": ["vein", "elite"]}}
	check(DeepSession.clean_member_fields({"shards_wanted": good}).shards_wanted == good, "a member says what pieces they lack")
	check(DeepSession.clean_member_fields({"shards_wanted": {"SEEPS": {"character": "RUE", "missing": ["vein"]}}}).shards_wanted.is_empty()
		and not DeepSession.clean_member_fields({"shards_wanted": "all of them"}).has("shards_wanted"), "and a wrong table is dropped")
	var profile: Dictionary = DeepProfile.new_profile("Host")
	var loadout: Dictionary = DeepProfile.loadout(profile, "ARDOR")
	var host := DeepSession.new()
	var guest := DeepSession.new()
	root.add_child(host)
	root.add_child(guest)
	var host_wire := Loopback.new()
	var guest_wire := Loopback.new()
	host_wire.my_peer_id = "1"
	guest_wire.my_peer_id = "2"
	host_wire.other = guest_wire
	guest_wire.other = host_wire
	host.start_local({"name": "Ada", "character": "ARDOR", "rail": loadout.rail, "dice": loadout.dice, "shards_wanted": DeepProfile.shards_wanted(profile)})
	host.attach_transport(host_wire)
	guest.is_host = false
	guest.attach_transport(guest_wire)
	guest.hello({"name": "Bo", "character": "ARDOR", "rail": loadout.rail, "dice": loadout.dice, "shards_wanted": good})
	guest.update_member({"ready": true})
	check(host.lobby.members.p1.get("shards_wanted", {}) == good, "a guest's wanted pieces reach the host with their join data")
	var started: Dictionary = host.start_run(77)
	check(started.ok and DeepDescent.player(host.run, "p0").shards_wanted == DeepProfile.shards_wanted(profile) and DeepDescent.player(host.run, "p1").shards_wanted == good,
		"and ride on each player's run entry: %s" % str(DeepDescent.player(host.run, "p1").get("shards_wanted", null)))
	check(DeepDescent.player(guest.run, "p1").get("shards_wanted", {}).size() == 1, "the guest's mirror has them too")
	guest.update_member({"shards_wanted": {}})
	check(host.lobby.members.p1.get("shards_wanted", null) == {}, "a member who found them says so")
	host.queue_free()
	guest.queue_free()
