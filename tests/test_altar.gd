extends SceneTree
## The altar and the Transcendent gems: what five gems make, what the made gem is like, where
## altars stand on the map, the room itself, what the vault loses and learns, and each
## Transcendent doing the one thing only it does.

var checks: int = 0
var failures: Array = []

func _init() -> void:
	_test_recipes()
	_test_refusals()
	_test_making()
	_test_never_rolled()
	_test_map()
	_test_room()
	_test_vault_and_secrecy()
	_test_black_opal_absorbs()
	_test_rainbow_seam()
	_test_procession()
	_test_quintessence()
	_test_gemini()
	_test_certainty()
	_test_out_of_reach()
	_test_trigger_swaps()
	_test_second_five_recipes()
	_test_zenith_and_nadir()
	_test_mosaic()
	_test_syzygy()
	_test_equinox()
	print("Altar: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func gem(skill: String, carat: int = 4, cut: int = 2, clarity: int = 3, inclusions: Array = [], id: String = "") -> Dictionary:
	var s: Dictionary = DeepStone.make(skill, carat, cut, clarity, inclusions, {}, id if not id.is_empty() else "%s_%d" % [skill.to_lower(), randi()])
	s.appraised = true
	s.inclusions_revealed = true
	return s

func five(skills: Array, carat: int = 4, cut: int = 2, clarity: int = 3) -> Array:
	return skills.map(func(k: String) -> Dictionary: return gem(k, carat, cut, clarity))

func rngs(seed_value: int) -> Dictionary:
	return DeepRng.streams(seed_value, ["dice", "creatures"])

func dice_of(character: String, prefix: String) -> Array:
	var out: Array = []
	var keys: Array = DeepContent.character(character).dice
	for index in range(keys.size()):
		out.append(DeepForge.die_from(keys[index], "%s%d" % [prefix, index]))
	return out

func player(id: String, rail: Array, character: String = "ARDOR") -> Dictionary:
	return DeepBattle.make_player(id, id.capitalize(), character, rail, dice_of(character, id))

func hand(unit: Dictionary, numbers: Array) -> void:
	var out: Array = []
	for index in range(numbers.size()):
		var die: Dictionary = unit.dice[index % unit.dice.size()]
		out.append({"die_id": str(die.id), "shape": str(die.shape), "material": str(die.get("material", "")), "value": int(numbers[index]), "face": 0, "kind": "plain",
			"top": DeepDice.top(die), "held": false, "rerolls": 0, "locked": false, "explosions": 0, "phantom": false})
	unit.hand = out

func run_turn(state: Dictionary, r: Dictionary) -> Array:
	for unit in state.players:
		unit.locked = true
	var events: Array = [DeepBattle.start_resolution(state)]
	var guard: int = 0
	while DeepBattle.has_steps(state) and guard < 400:
		guard += 1
		var event: Dictionary = DeepBattle.step(state, r.dice, r.creatures)
		if not event.is_empty():
			events.append(event)
	return events

func at_socket(events: Array, socket: int) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "gem_fire" and int(e.get("socket", -1)) == socket)

func effect(event: Dictionary, kind: String) -> Dictionary:
	for e in event.get("effects", []):
		if str(e.get("kind", "")) == kind:
			return e
	return {}

func run_config(seed_value: int, rail_a: Array = []) -> Dictionary:
	return {"seed": seed_value, "mine": "QUARRY", "boons": false, "players": [
		{"id": "a", "name": "Ada", "character": "ARDOR", "rail": rail_a, "dice": dice_of("ARDOR", "a")},
		{"id": "b", "name": "Bo", "character": "VESPER", "rail": [], "dice": dice_of("VESPER", "b")}]}

func into(state: Dictionary, kind: String) -> void:
	## Walks the party into a chamber of this kind, whatever the map offered.
	state.offers = [ {"id": "test_" + kind, "kind": kind, "hidden": false}]
	for unit in state.players:
		DeepDescent.command(state, str(unit.id), {"kind": "vote_tunnel", "offer": "test_" + kind})

# --- what five gems make -------------------------------------------------------------------------

func _test_recipes() -> void:
	var made: Dictionary = DeepAltar.recipe_for(five(["STRIKE", "CLEAVE", "CRUSH", "STRIKE", "EMBER"]))
	check(str(made.get("skill", "")) == "SEAM_RED" and str(made.kind) == "seam", "five Red gems, repeats and all, make the Red Seam")
	check(str(DeepAltar.recipe_for(five(["GLIMMER", "MIRROR", "CASCADE", "FACET", "PRISM"])).get("skill", "")) == "SEAM_WHITE", "five White gems make the White Seam")
	check(str(DeepAltar.recipe_for(five(["BARRAGE", "AEGIS", "RENEWAL", "DREAD", "GILDED_ARMOR"])).get("skill", "")) == "PROCESSION",
		"the five straight gems make Procession, though they are also five colors")
	check(str(DeepAltar.recipe_for(five(["GILDED_ARMOR", "DREAD", "BARRAGE", "RENEWAL", "AEGIS"])).get("skill", "")) == "PROCESSION", "in any order")
	check(str(DeepAltar.recipe_for(five(["SEAM_RED", "SEAM_BLUE", "SEAM_GREEN", "SEAM_GOLD", "SEAM_WHITE"])).get("skill", "")) == "RAINBOW_SEAM",
		"five different Seams make the Rainbow Seam")
	check(DeepAltar.recipe_for(five(["SEAM_RED", "SEAM_RED", "SEAM_GREEN", "SEAM_GOLD", "SEAM_WHITE"])).is_empty(), "five Seams with one twice stay cold")
	check(str(DeepAltar.recipe_for(five(["PINFIRE", "DOUBLET", "MATRIX", "ECHO", "PRELUDE"])).get("skill", "")) == "BLACK_OPAL", "the five other opals make the Black Opal")
	check(str(DeepAltar.recipe_for(five(["FIRE_OPAL", "DOUBLET", "MATRIX", "ECHO", "PRELUDE"])).get("skill", "")) != "BLACK_OPAL", "and Fire Opal is no longer one of them: Pinfire took its place")
	check(str(DeepAltar.recipe_for(five(["LODESTONE", "CRESCENDO", "BARRAGE", "AEGIS", "DREAD"])).get("skill", "")) == "PROCESSION", "Lodestone and Crescendo, straight gems now, can make Procession")
	check(str(DeepAltar.recipe_for(five(["CRUSH", "SAP", "BASTION", "SHATTER", "JACKPOT"])).get("skill", "")) == "QUINTESSENCE", "the three-of-a-kind gems make Quintessence")
	check(str(DeepAltar.recipe_for(five(["CLEAVE", "GUARD", "VENOM", "TITHE", "CASCADE"])).get("skill", "")) == "GEMINI", "the common pair gems make Gemini")
	check(str(DeepAltar.recipe_for(five(["STRIKE", "RIPOSTE", "SIPHON", "MIASMA", "THIRST"])).get("skill", "")) == "CERTAINTY", "the any-hand gems make Certainty")
	## Prism wakes on all-different dice since R12 round 3 (December 1, 2026): it is a Mosaic gem now.
	check(str(DeepAltar.recipe_for(five(["SPALL", "HONE", "HARDENING", "PROSPECT", "PRISM"])).get("skill", "")) == "MOSAIC", "Prism makes Mosaic with the all-different gems")
	## A trigger recipe takes any five different gems that wake on it, not one set of five.
	check(str(DeepAltar.recipe_for(five(["DETONATE", "FLURRY", "SHELTER", "MIST", "APPRAISE"])).get("skill", "")) == "GEMINI", "any five pair gems make Gemini")
	check(str(DeepAltar.recipe_for(five(["CHAINMAIL", "ETCH", "INVERT", "CLEAVE", "DETONATE"])).get("skill", "")) == "GEMINI", "rare ones among them too")
	check(str(DeepAltar.recipe_for(five(["GRUDGE", "THIRST", "STRIKE", "RIPOSTE", "SIPHON"])).get("skill", "")) == "CERTAINTY", "any five any-hand gems make Certainty")
	check(str(DeepAltar.recipe_for(five(["CLEAVE", "CLEAVE", "GUARD", "VENOM", "TITHE"])).get("skill", "")) != "GEMINI", "a pair gem twice is not five pair gems")
	check(str(DeepAltar.recipe_for(five(["CLEAVE", "GUARD", "VENOM", "TITHE", "CRUSH"])).get("skill", "")) != "GEMINI", "nor is four pair gems and a three-of-a-kind one")
	for key in ["GEMINI", "PROCESSION", "QUINTESSENCE", "CERTAINTY"]:
		var wake: String = str(DeepContent.skill(key).altar.get("trigger", ""))
		check(DeepAltar.trigger_gems(wake).size() >= 5, "%s takes five or more gems that wake on %s" % [key, wake])
	var colors: Dictionary = DeepAltar.recipe_for(five(["STRIKE", "GUARD", "MEND", "HEX", "TITHE"]))
	check(str(colors.get("kind", "")) == "opal" and str(colors.skill).is_empty(), "five different colors make an opal still to be drawn")
	check(str(DeepAltar.recipe_for(five(["STRIKE", "GUARD", "MEND", "TITHE", "FIRE_OPAL"])).get("kind", "")) == "opal", "an opal counts as a color of its own")
	check(DeepAltar.recipe_for(five(["STRIKE", "STRIKE", "GUARD", "MEND", "TITHE"])).is_empty(), "two Reds and three others stay cold")
	check(DeepAltar.recipe_for(five(["FIRE_OPAL", "FIRE_OPAL", "DOUBLET", "MATRIX", "ECHO"])).is_empty(), "five opals that are no recipe stay cold")
	check(DeepAltar.recipe_for(five(["STRIKE", "CLEAVE", "CRUSH", "STRIKE"])).is_empty(), "four gems make nothing")
	## A Zoning does not change a gem's color at the altar.
	var zoned: Array = five(["STRIKE", "CLEAVE", "CRUSH", "STRIKE", "EMBER"])
	zoned[0].inclusions = ["ZONING_BLUE"]
	check(str(DeepAltar.recipe_for(zoned).get("skill", "")) == "SEAM_RED", "a Zoning is not a color at the altar")

func _test_refusals() -> void:
	var raw: Dictionary = gem("STRIKE")
	raw.appraised = false
	check(not DeepAltar.refusal(raw).is_empty(), "a stone still in its rock cannot go on the altar")
	var lent: Dictionary = gem("STRIKE")
	lent.temporary = true
	check(not DeepAltar.refusal(lent).is_empty(), "nor can a temporary stone")
	check(not DeepAltar.refusal(gem("PROCESSION")).is_empty(), "nor a Transcendent")
	check(not DeepAltar.refusal(DeepStone.birthstone("ARDOR")).is_empty(), "nor a Birthstone")
	check(DeepAltar.refusal(gem("STRIKE")).is_empty(), "an ordinary read gem can")
	var with_raw: Array = five(["STRIKE", "CLEAVE", "CRUSH", "STRIKE", "EMBER"])
	with_raw[2].appraised = false
	check(DeepAltar.recipe_for(with_raw).is_empty(), "five with a raw one among them stay cold")

# --- the gem that comes out ------------------------------------------------------------------------

func _test_making() -> void:
	var mine: Dictionary = DeepContent.mine("QUARRY")
	var cuts: Dictionary = {}
	var clarities: Dictionary = {}
	var carat_sum: int = 0
	var trials: int = 400
	var in_range: bool = true
	for seed_value in range(trials):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var offered: Array = five(["STRIKE", "CLEAVE", "CRUSH", "STRIKE", "EMBER"], 8, 2, DeepContent.clear_index())
		var made: Dictionary = DeepAltar.make(rng, offered, {"kind": "seam", "skill": "SEAM_RED"}, mine, {"run": "r"}, "st%d" % seed_value)
		cuts[int(made.cut)] = int(cuts.get(int(made.cut), 0)) + 1
		clarities[int(made.clarity)] = int(clarities.get(int(made.clarity), 0)) + 1
		carat_sum += int(made.carat)
		in_range = in_range and int(made.carat) >= 9 and int(made.carat) <= 11
		if seed_value == 0:
			check(str(made.skill) == "SEAM_RED" and bool(made.appraised) and bool(made.inclusions_revealed), "the made gem is the recipe's, already read")
			check(str(made.provenance.get("source", "")) == "altar", "and says it came from an altar")
	check(in_range, "five 8-carat gems make a 9 to 11 carat one: 20-30% more, nudged by one at most")
	var mean: float = float(carat_sum) / float(trials)
	check(mean > 9.5 and mean < 10.5, "and about 10 on average (%.2f)" % mean)
	var fine: int = int(cuts.get(3, 0))
	check(fine > trials * 3 / 4 and cuts.keys().all(func(k: Variant) -> bool: return int(k) >= 2 and int(k) <= 4),
		"five Good gems make a Keen one most of the time, never more than a rung off: %s" % str(cuts))
	var pristine: int = DeepContent.clarity_index("PRISTINE")
	check(int(clarities.get(pristine, 0)) > trials * 3 / 4, "five Clear gems make a Pristine one most of the time: %s" % str(clarities))
	## The top of every ladder holds.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var best: Dictionary = DeepAltar.make(rng, five(["STRIKE", "CLEAVE", "CRUSH", "STRIKE", "EMBER"], 22, 4, DeepContent.clarity_index("FLAWLESS")),
		{"kind": "seam", "skill": "SEAM_RED"}, mine, {}, "best")
	check(int(best.carat) == DeepStone.carat_max() and int(best.cut) >= 3 and int(best.clarity) >= DeepContent.clarity_index("PRISTINE"),
		"five of the very best never make anything past the top of the ladder")
	## Inclusions come from the five first.
	var intricate: int = DeepContent.clarity_index("INTRICATE")
	var carried: Array = five(["STRIKE", "CLEAVE", "CRUSH", "STRIKE", "EMBER"], 4, 2, intricate)
	for stone in carried:
		stone.inclusions = ["SILK", "NEEDLE", "ZONING_BLUE"]
	rng.seed = 11
	var kept: Dictionary = DeepAltar.make(rng, carried, {"kind": "transcendent", "skill": "PROCESSION"}, mine, {}, "kept")
	check(not kept.inclusions.has("ZONING_BLUE"), "a Zoning of a color the new gem already counts as is left behind")
	if DeepStone.inclusion_slots(int(kept.clarity)) >= 2:
		check(kept.inclusions.has("SILK") and kept.inclusions.has("NEEDLE"), "and the rest of what the five carried goes into the new gem")
	check(kept.inclusions.size() <= DeepStone.inclusion_slots(int(kept.clarity)), "never more inclusions than the Clarity has room for")
	## An opal drawn at random is never a Transcendent.
	var drawn: Dictionary = {}
	for seed_value in range(200):
		rng.seed = seed_value
		var opal: Dictionary = DeepAltar.make(rng, five(["STRIKE", "GUARD", "MEND", "HEX", "TITHE"]), {"kind": "opal", "skill": ""}, mine, {}, "o")
		drawn[str(opal.skill)] = true
	check(drawn.keys().all(func(k: Variant) -> bool: return DeepContent.skill(str(k)).color == "OPAL" and not DeepContent.is_transcendent(str(k))),
		"five colors make an ordinary opal, never a Transcendent: %s" % str(drawn.keys()))
	check(drawn.size() > 4, "and any of them")

func _test_never_rolled() -> void:
	for key in DeepContent.section("mines"):
		var pool: Array = DeepForge.skill_pool(DeepContent.mine(str(key)))
		check(not pool.any(func(k: Variant) -> bool: return DeepContent.is_transcendent(str(k))), "no Transcendent in %s's rock" % str(key))
	check(not DeepForge.opal_pool().any(func(k: Variant) -> bool: return DeepContent.is_transcendent(str(k))), "nor in the opals a hoard reaches for")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var found: bool = false
	for _i in range(1500):
		var stone: Dictionary = DeepForge.roll_stone(rng, DeepContent.mine("GEODE"), 30, 10.0)
		found = found or DeepStone.is_transcendent(stone)
	check(not found, "and a thousand and a half stones out of the deep rock hold none")
	check(not DeepEconomy.commission_pool(DeepProfile.new_profile()).any(func(k: Variant) -> bool: return DeepContent.is_transcendent(str(k))), "no commission asks for one")

# --- the map ------------------------------------------------------------------------------------------

func _test_map() -> void:
	var first_stretch: int = 0
	var later: int = 0
	var doubled: bool = false
	## The altar's chart weight (2.0 since November 5, 2026; 0.4 before, one stretch in fifty)
	## puts one in about every eleven stretches. Enough seeds that a shift in the map's draws
	## cannot push the count out of band.
	var runs: int = 2000
	for seed_value in range(runs):
		var state: Dictionary = DeepDescent.new_run(run_config(seed_value))
		for node in state.map.nodes.values():
			if str(node.kind) == "altar":
				first_stretch += 1
		state.depth = DeepDescent.landing_every()
		DeepDescent._chart(state, DeepDescent.streams_of(state))
		var here: int = state.map.nodes.values().filter(func(n: Dictionary) -> bool: return str(n.kind) == "altar").size()
		later += here
		doubled = doubled or here > 1
	check(first_stretch == 0, "no altar in the first stretch of a mine")
	check(not doubled, "never two in one stretch")
	check(later >= 100 and later <= 300, "but one in about eleven stretches below it (%d in %d)" % [later, runs])
	check(DeepDescent.glint({"kind": "altar"}) == "strange", "its mouth glints strange")

# --- the room -------------------------------------------------------------------------------------------

func _test_room() -> void:
	var state: Dictionary = DeepDescent.new_run(run_config(42))
	var a: Dictionary = DeepDescent.player(state, "a")
	var b: Dictionary = DeepDescent.player(state, "b")
	## Five different Reds: a second Strike would be a twin, and a twin in the bag stops every
	## command but the one that settles it.
	for stone in five(["STRIKE", "CLEAVE", "CRUSH", "SPALL", "EMBER"]):
		a.haul.append(stone)
	var raw: Dictionary = gem("APEX")
	raw.appraised = false
	a.haul.append(raw)
	into(state, "altar")
	check(DeepDescent.at_altar(state), "the party stands at the altar")
	var reds: Array = a.haul.slice(0, 5).map(func(s: Dictionary) -> String: return str(s.id))
	var refused: Dictionary = DeepDescent.command(state, "a", {"kind": "altar", "stone_ids": reds.slice(0, 4)})
	check(not bool(refused.ok), "four gems are refused")
	var with_raw: Array = reds.slice(0, 4) + [str(raw.id)]
	check(not bool(DeepDescent.command(state, "a", {"kind": "altar", "stone_ids": with_raw}).ok), "a raw stone among them is refused")
	check(not bool(DeepDescent.command(state, "a", {"kind": "altar", "stone_ids": reds.slice(0, 4) + [reds[0]]}).ok), "one gem in two sockets is refused")
	check(a.haul.size() == 6, "and a refusal gives nothing up")
	var done: Dictionary = DeepDescent.command(state, "a", {"kind": "altar", "stone_ids": reds})
	check(bool(done.ok) and str(done.event.kind) == "altar_made", "five Reds are given up")
	check(str(done.event.made.skill) == "SEAM_RED" and not bool(done.event.transcendent), "for a Red Seam")
	check(a.haul.size() == 2 and a.haul.any(func(s: Dictionary) -> bool: return str(s.skill) == "SEAM_RED"), "which is in the bag in their place")
	check(not bool(DeepDescent.command(state, "a", {"kind": "altar", "stone_ids": reds}).ok), "and nobody makes two things at one altar")
	check(DeepDescent.at_altar(state), "the room waits for the rest of the party")
	var left: Dictionary = DeepDescent.command(state, "b", {"kind": "altar_leave"})
	check(bool(left.ok) and not bool(left.event.get("finished", false)) and DeepDescent.at_altar(state), "and for whoever made something, until they walk on too")
	left = DeepDescent.command(state, "a", {"kind": "altar_leave"})
	check(bool(left.ok) and bool(left.event.get("finished", false)), "and closes when the last of them walks on")
	check(str(state.phase) == "tunnels", "and the party moves on")

	## A cold set: refused, and nothing changes hands.
	state = DeepDescent.new_run(run_config(43))
	a = DeepDescent.player(state, "a")
	for stone in five(["STRIKE", "STRIKE", "GUARD", "MEND", "TITHE"]):
		a.haul.append(stone)
	into(state, "altar")
	var cold: Dictionary = DeepDescent.command(state, "a", {"kind": "altar", "stone_ids": a.haul.map(func(s: Dictionary) -> String: return str(s.id))})
	check(not bool(cold.ok) and a.haul.size() == 5, "a set the circle does not know is refused and kept")

	## The rail can be given up, and a copy of a vault stone is written down as spent.
	var rail: Array = five(["BARRAGE", "AEGIS", "RENEWAL"])
	state = DeepDescent.new_run(run_config(44, rail))
	a = DeepDescent.player(state, "a")
	for stone in five(["DREAD", "GILDED_ARMOR"]):
		a.haul.append(stone)
	into(state, "altar")
	var ids: Array = DeepStone.rail_stones(a).map(func(s: Dictionary) -> String: return str(s.id)) + a.haul.map(func(s: Dictionary) -> String: return str(s.id))
	var made: Dictionary = DeepDescent.command(state, "a", {"kind": "altar", "stone_ids": ids})
	check(bool(made.ok) and bool(made.event.transcendent) and str(made.event.made.skill) == "PROCESSION", "the straight gems, rail and bag, make Procession")
	check(DeepStone.rail_stones(a).is_empty(), "the rail gave its three up")
	check(a.vault_spent.size() == 3 and a.vault_spent.has("BARRAGE"), "and the three vault copies are written down as spent")
	check(a.transcended.has("PROCESSION"), "and the player is known to have made Procession")
	DeepDescent.command(state, "b", {"kind": "altar_leave"})
	DeepDescent.command(state, "a", {"kind": "altar_leave"})
	var results: Dictionary = DeepDescent.results(state)
	check(results.players.a.vault_spent.has("AEGIS") and results.players.a.transcended.has("PROCESSION"), "the run's results carry both home")

func _test_vault_and_secrecy() -> void:
	var profile: Dictionary = DeepProfile.new_profile("Ada")
	for key in ["BARRAGE", "AEGIS", "STRIKE"]:
		DeepProfile.keep(profile, gem(key))
	var grid: Array = DeepProfile.vault_grid(profile)
	check(not grid.any(func(e: Dictionary) -> bool: return DeepContent.is_transcendent(str(e.skill))), "the vault shows no Transcendent before one is made")
	check(DeepProfile.known_skills(profile).size() == DeepContent.section("skills").size() - DeepContent.transcendents().size(), "nor counts one")
	var absorbed: Dictionary = gem("BLACK_OPAL")
	absorbed.absorbed = ["STRIKE", "GUARD"]
	var result: Dictionary = {"mine": "QUARRY", "outcome": "extracted", "depth": 4, "deepest": 4, "players": {"pa": {
		"home": [gem("PROCESSION"), absorbed], "seen": [], "dice": [], "vault_spent": ["BARRAGE", "AEGIS"], "transcended": ["PROCESSION"], "ore": 0}}}
	var applied: Dictionary = DeepProfile.apply_result(profile, result, "pa")
	check(not profile.vault.has("BARRAGE") and not profile.vault.has("AEGIS") and profile.vault.has("STRIKE"), "the vault loses what was given up, and only that")
	check(applied.vault_spent.size() == 2, "and says so")
	grid = DeepProfile.vault_grid(profile)
	check(grid.any(func(e: Dictionary) -> bool: return str(e.skill) == "PROCESSION"), "the vault shows Procession once it has been made")
	check(not grid.any(func(e: Dictionary) -> bool: return str(e.skill) == "GEMINI"), "and still no other Transcendent")
	check(str(grid[grid.size() - 1].skill) == "PROCESSION", "in a row of its own after every color")
	check(not profile.tray.any(func(s: Dictionary) -> bool: return s.has("absorbed")), "a Black Opal comes home with nothing it took in down there")

func _test_black_opal_absorbs() -> void:
	var opal: Dictionary = gem("BLACK_OPAL", 4, 4, 3, [], "bo1")
	var state: Dictionary = DeepDescent.new_run(run_config(51, [gem("STRIKE", 4, 4, 3, [], "s1"), opal]))
	var a: Dictionary = DeepDescent.player(state, "a")
	var meal: Dictionary = gem("GUARD", 3, 2, 3, [], "food")
	var raw: Dictionary = gem("APEX", 3, 2, 3, [], "rough")
	raw.appraised = false
	a.haul = [meal, raw]
	into(state, "fight")
	check(DeepDescent.in_battle(state), "a fight opens")
	var on_rail: Dictionary = DeepStone.rail_stones(a)[1]
	check(on_rail.get("absorbed", []) == ["GUARD"], "the Black Opal took the read gem's skill")
	check(a.haul.size() == 1 and str(a.haul[0].id) == "rough", "and the gem is gone, but a raw stone is never taken")
	var fighter: Dictionary = DeepBattle.player(DeepDescent.battle(state), "a")
	check(DeepStone.rail_stones(fighter)[1].get("absorbed", []) == ["GUARD"], "the fight's rail knows what it took")
	## And fires it: a hand with a pair lights the Guard it took in, from its own socket.
	var r: Dictionary = rngs(2)
	var fight: Dictionary = DeepBattle.begin([player("a", [gem("STRIKE", 4, 4, 3, [], "s1"), on_rail.duplicate(true)])], ["THE_REGENT"], {"depth": 2}, r.dice, r.creatures)
	hand(fight.players[0], [4, 4, 5, 5, 5])
	var events: Array = run_turn(fight, r)
	var from_opal: Array = at_socket(events, 1)
	check(from_opal.any(func(e: Dictionary) -> bool: return str(e.get("absorbed", "")) == "GUARD" and str(e.skill) == "GUARD"), "when it fires, the Guard it took fires from its socket")
	## A Flawless one still takes one, and is a carat heavier for it, for the rest of the run.
	var flawless: Dictionary = gem("BLACK_OPAL", 4, 4, DeepContent.clarity_index("FLAWLESS"), [], "bo2")
	state = DeepDescent.new_run(run_config(52, [flawless]))
	a = DeepDescent.player(state, "a")
	a.haul = [gem("GUARD"), gem("MEND"), gem("HEX")]
	into(state, "fight")
	check(DeepStone.rail_stones(a)[0].get("absorbed", []).size() == 1 and a.haul.size() == 2, "a Flawless Black Opal takes one")
	check(int(DeepStone.rail_stones(a)[0].carat) == 5, "and gains a carat for it")

# --- the gems in a fight ---------------------------------------------------------------------------

func _test_rainbow_seam() -> void:
	var r: Dictionary = rngs(9)
	var state: Dictionary = DeepBattle.begin([player("a", [gem("STRIKE", 4, 4, 3, [], "s1"), gem("GUARD", 4, 4, 3, [], "g1"),
		gem("MEND", 1, 4, 3, [], "m1"), gem("RAINBOW_SEAM", 1, 4, 3, [], "rs")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 5, 5, 5])
	var events: Array = run_turn(state, r)
	check(at_socket(events, 0).size() == 2 and at_socket(events, 1).size() == 2 and at_socket(events, 2).size() == 2,
		"a Rainbow Seam plays every gem that fired a second time, whatever its color")

func _test_procession() -> void:
	var r: Dictionary = rngs(4)
	var state: Dictionary = DeepBattle.begin([player("a", [gem("PROCESSION", 1, 2, 3, [], "p1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [2, 3, 4, 5, 6])
	var fired: Array = at_socket(run_turn(state, r), 0)
	check(fired.size() == 1, "Procession fires on a straight")
	if fired.size() == 1:
		var e: Dictionary = fired[0]
		var hit: Dictionary = effect(e, "damage")
		check(int(hit.get("raw", hit.get("amount", 0))) == 18 or int(hit.get("amount", 0)) == 18, "300%% of a 6 is 18 damage at Good: %s" % str(hit))
		check(int(effect(e, "block").get("amount", 0)) == 18, "300% of it as Block")
		check(int(effect(e, "heal").get("amount", 0)) == 3, "60% of it healed")
		check(int(effect(e, "poison").get("amount", 0)) == 1, "30% of a 6 is still a Poison, never rounded to nothing")
		check(int(effect(e, "gold").get("amount", 0)) == 1, "and a Pyrite")
	## Poor: a 10% share of a 5 is half a point, and still pays one.
	var def: Dictionary = DeepContent.skill("PROCESSION")
	var low: Dictionary = DeepStone.evaluate(gem("PROCESSION", 1, 0, 3), [{"die_id": "d0", "value": 1, "top": 6}, {"die_id": "d1", "value": 2, "top": 6},
		{"die_id": "d2", "value": 3, "top": 6}, {"die_id": "d3", "value": 4, "top": 6}, {"die_id": "d4", "value": 5, "top": 6}], {})
	check(bool(low.active) and def.effects.size() == 5, "a Poor Procession takes a straight of five")
	for e in low.get("effects", []):
		if str(e.kind) in ["poison", "gold"]:
			check(int(e.amount) == 1, "a tenth of a 5 is one %s, not none" % str(e.kind))
	## Heavier stones: the share is taken after carat.
	var heavy: Dictionary = DeepStone.evaluate(gem("PROCESSION", 10, 2, 3), [{"die_id": "d0", "value": 2, "top": 6}, {"die_id": "d1", "value": 3, "top": 6},
		{"die_id": "d2", "value": 4, "top": 6}, {"die_id": "d3", "value": 5, "top": 6}, {"die_id": "d4", "value": 6, "top": 6}], {})
	for e in heavy.get("effects", []):
		if str(e.kind) == "poison":
			check(int(e.amount) == 5, "a 10-carat Good Procession poisons for 5 off a 6 (30%% after carat), got %d" % int(e.amount))
	## Flawless: a straight of five plays all of it twice.
	state = DeepBattle.begin([player("a", [gem("PROCESSION", 1, 2, DeepContent.clarity_index("FLAWLESS"), [], "p2")]), player("b", [], "VESPER")],
		["RAIL_RAT", "RAIL_RAT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [2, 3, 4, 5, 6])
	hand(state.players[1], [1, 1, 1, 1, 1])
	run_turn(state, r)
	check(int(state.players[0].get("gold", 0)) > 0 and int(state.players[1].get("gold", 0)) == 0, "a Flawless Procession pays its owner alone")

func _test_quintessence() -> void:
	var r: Dictionary = rngs(5)
	var state: Dictionary = DeepBattle.begin([player("a", [gem("QUINTESSENCE", 10, 0, 3, [], "q1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [5, 5, 5, 5, 5])
	var fired: Array = at_socket(run_turn(state, r), 0)
	check(fired.size() == 1, "Quintessence fires on five of a kind")
	check(int(state.players[0].gem_buffs.get("q1", {}).get("carat", 0)) == 5, "and gains exactly five carats, however heavy it is")
	hand(state.players[0], [5, 5, 5, 5, 4])
	check(at_socket(run_turn(state, r), 0).is_empty(), "four of a kind is not enough")
	var flawless: Dictionary = DeepBattle.begin([player("a", [gem("STRIKE", 1, 4, 3, [], "s1"), gem("QUINTESSENCE", 1, 4, DeepContent.clarity_index("FLAWLESS"), [], "q2")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(flawless.players[0], [2, 2, 2, 2, 2])
	run_turn(flawless, r)
	check(int(flawless.players[0].gem_buffs.get("s1", {}).get("carat", 0)) == 5, "a Flawless one gives the rest of the rail five carats too")

func _test_gemini() -> void:
	var r: Dictionary = rngs(6)
	var rail: Array = [gem("STRIKE", 1, 4, 3, [], "s0"), gem("GEMINI", 1, 4, 3, [], "gm"), gem("GUARD", 1, 4, 3, [], "g2")]
	var state: Dictionary = DeepBattle.begin([player("a", rail.duplicate(true))], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [3, 3, 5, 5, 1])
	var events: Array = run_turn(state, r)
	check(at_socket(events, 0).size() == 2, "two pairs: the gem before Gemini fires once more")
	check(at_socket(events, 2).size() == 2, "and the gem after it once before its own turn")
	state = DeepBattle.begin([player("a", rail.duplicate(true))], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [6, 6, 6, 6, 1])
	events = run_turn(state, r)
	check(at_socket(events, 0).size() == 2 and at_socket(events, 2).size() == 2, "four of a kind counts as two pairs")
	state = DeepBattle.begin([player("a", rail.duplicate(true))], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [6, 6, 6, 2, 2])
	events = run_turn(state, r)
	check(at_socket(events, 0).size() == 2 and at_socket(events, 2).size() == 2, "so does a full house")
	state = DeepBattle.begin([player("a", rail.duplicate(true))], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [6, 6, 4, 3, 1])
	events = run_turn(state, r)
	check(at_socket(events, 0).size() == 2 and at_socket(events, 2).size() == 1, "one pair, one go: the gem before it")
	## Ten alike are five pairs, not ten goes: before, after, before, after, before.
	state = DeepBattle.begin([player("a", rail.duplicate(true))], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	var ten: Array = []
	for index in range(10):
		ten.append({"die_id": "t%d" % index, "shape": "D6", "material": "", "value": 4, "face": 0, "kind": "plain", "top": 6,
			"held": false, "rerolls": 0, "locked": false, "explosions": 0, "phantom": false})
	state.players[0].hand = ten
	state.players[0].locked = true
	DeepBattle.start_resolution(state)
	state.queue = []
	var gm_fire: Dictionary = DeepBattle.resolve_gem(state, state.players[0], 1, {}, r.dice)
	var order: Array = state.queue.map(func(q: Dictionary) -> int: return int(q.get("socket", -1)))
	check(not gm_fire.is_empty() and order == [0, 2, 0, 2, 0], "ten alike: five goes, alternating before and after: %s" % str(order))
	## One beside it to fire takes every go.
	state = DeepBattle.begin([player("a", [gem("GEMINI", 1, 4, 3, [], "gm"), gem("GUARD", 1, 4, 3, [], "g1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [3, 3, 5, 5, 1])
	check(at_socket(run_turn(state, r), 1).size() == 3, "a Gemini at the end of the rail gives its one neighbour both pairs")
	## Flawless: one more again, if the two share a color.
	var bright: Array = rail.duplicate(true)
	bright[1].clarity = DeepContent.clarity_index("FLAWLESS")
	state = DeepBattle.begin([player("a", bright)], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [6, 6, 4, 3, 1])
	var twins_share: bool = DeepStone.colors(state.players[0].rail[0], "").has(str(DeepStone.colors(state.players[0].rail[2], "")[0]))
	check(at_socket(run_turn(state, r), 0).size() == (3 if twins_share else 2), "a Flawless Gemini fires neighbours of one color once more")
	## Never an opal.
	state = DeepBattle.begin([player("a", [gem("STRIKE", 1, 4, 3, [], "s0"), gem("SEAM_RED", 1, 4, 3, [], "sr"), gem("GEMINI", 1, 4, 3, [], "gm"), gem("GUARD", 1, 4, 3, [], "g3")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [6, 6, 4, 3, 1])
	events = run_turn(state, r)
	check(at_socket(events, 1).size() <= 1, "an opal beside Gemini answers only to its Resonance")
	## Not even a Doublet wearing it: the two would wake each other for ever.
	state = DeepBattle.begin([player("a", [gem("STRIKE", 1, 4, 3, [], "s0"), gem("GEMINI", 1, 4, 3, [], "gm"), gem("DOUBLET", 1, 4, 3, [], "db"), gem("STRIKE", 1, 4, 3, [], "s3")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [4, 4, 4, 4, 4])
	events = run_turn(state, r)
	check(at_socket(events, 2).size() <= 1, "a Doublet beside Gemini is never woken by it")
	check(at_socket(events, 1).size() <= 3, "and wearing Gemini, it wakes Gemini no more than once a pair")
	## A phantom die makes a pair like any other.
	state = DeepBattle.begin([player("a", [gem("SEDIMENT", 1, 4, 3, [], "rf"), gem("GEMINI", 1, 4, 3, [], "gm"), gem("STRIKE", 1, 4, 3, [], "s2")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [6, 5, 4, 2, 1])
	events = run_turn(state, r)
	check(not at_socket(events, 1).is_empty(), "a phantom copying the lowest die gives Gemini its pair")
	## What weight does for a Transcendent is said where no multiplier or proc line says it.
	check(DeepStone.weight_note(gem("GEMINI", 24)).contains("exact") and DeepStone.weight_note(gem("CERTAINTY", 24)).contains("exact"), "a heavy Gemini or Certainty says its count is exact")
	check(DeepStone.weight_note(gem("BLACK_OPAL", 24)).contains("×") and DeepStone.weight_carried(gem("BLACK_OPAL", 24)), "a Black Opal says its weight rides on what it absorbed")
	check(DeepStone.weight_note(gem("RAINBOW_SEAM", 24)).is_empty() and not DeepStone.proc_lines(gem("RAINBOW_SEAM", 24)).is_empty(), "a Rainbow Seam's weight is its proc line")
	check(DeepStone.weight_note(gem("PROCESSION", 24)).is_empty() and DeepStone.weight_note(gem("STRIKE", 24)).is_empty(), "and a gem whose numbers swell says nothing more")

func _test_out_of_reach() -> void:
	## A Transcendent counts as an opal for the gems that copy or replay (owner, November 17,
	## 2026): no Seam, Matrix or Rainbow Seam replays it, no Echo copies it, no Doublet wears
	## it, no Gemini fires it, and the rail marks each the way it marks an opal.
	var r: Dictionary = rngs(8)
	for key in ["GEMINI", "CERTAINTY", "PROCESSION", "QUINTESSENCE"]:
		check(DeepStone.out_of_reach(gem(key)), "%s is out of every copy's reach" % key)
	check(DeepStone.out_of_reach(gem("SEAM_RED")) and not DeepStone.out_of_reach(gem("STRIKE")), "as an opal is, and a plain gem is not")
	## A Red Seam plays the Strike again, never the Quintessence beside it.
	var state: Dictionary = DeepBattle.begin([player("a", [gem("STRIKE", 1, 4, 3, [], "s0"), gem("QUINTESSENCE", 1, 4, 3, [], "q1"), gem("SEAM_RED", 1, 4, 3, [], "sr")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [5, 5, 5, 5, 5])
	var events: Array = run_turn(state, r)
	check(at_socket(events, 0).size() == 2 and at_socket(events, 1).size() == 1, "a Red Seam replays the Strike and leaves the Quintessence (%d, %d)" % [at_socket(events, 0).size(), at_socket(events, 1).size()])
	## A Rainbow Seam leaves a Procession.
	state = DeepBattle.begin([player("a", [gem("STRIKE", 1, 4, 3, [], "s0"), gem("PROCESSION", 1, 4, 3, [], "p1"), gem("RAINBOW_SEAM", 1, 4, 3, [], "rs")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 2, 3, 4, 5])
	events = run_turn(state, r)
	check(at_socket(events, 1).size() == 1 and at_socket(events, 0).size() >= 2, "a Rainbow Seam replays the Strike, never the Procession")
	## A Doublet passes over a Certainty to the gem behind it.
	var unit: Dictionary = player("a", [gem("STRIKE", 1, 4, 3, [], "s0"), gem("CERTAINTY", 1, 4, 3, [], "c1"), gem("DOUBLET", 1, 4, 3, [], "d2")])
	check(DeepBattle.worn_socket(unit, 2) == 0, "a Doublet wears the Strike behind the Certainty, not the Certainty")
	check(not DeepBattle.repeatable(unit, 1) and DeepBattle.repeatable(unit, 1, false), "nothing that copies reaches the Certainty; a Birthstone still does")
	## A Gemini never fires a Gemini, so two side by side do not wake each other.
	state = DeepBattle.begin([player("a", [gem("STRIKE", 1, 4, 3, [], "s0"), gem("GEMINI", 1, 4, 3, [], "g1"), gem("CERTAINTY", 1, 4, 3, [], "c2")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [3, 3, 5, 5, 1])
	events = run_turn(state, r)
	check(at_socket(events, 0).size() == 3 and at_socket(events, 2).size() <= 1, "a Gemini beside a Certainty gives both pairs to the Strike (%d) and never fires the Certainty" % at_socket(events, 0).size())
	## An Echo after a Transcendent copies nothing.
	state = DeepBattle.begin([player("a", [gem("QUINTESSENCE", 1, 4, 3, [], "q0"), gem("ECHO", 1, 4, 3, [], "e1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [5, 5, 5, 5, 5])
	var size_before: int = state.players[0].rail.size()
	run_turn(state, r)
	check(state.players[0].rail.size() == size_before, "an Echo never copies a Transcendent")
	## The rail and the loadout say so, as for an opal.
	var rail: Array = [gem("STRIKE", 1, 4, 3, [], "s0"), gem("GEMINI", 1, 4, 3, [], "g1"), gem("SEAM_RED", 1, 4, 3, [], "sr"), gem("DOUBLET", 1, 4, 3, [], "db")]
	var blocks: Dictionary = DeepBattle.opal_blocks(rail)
	check(blocks.has(2) and blocks[2].any(func(m: Dictionary) -> bool: return int(m.at) == 1 and str(m.verb) == "replay"), "a Seam is marked for the Gemini it leaves: %s" % str(blocks))
	check(blocks.has(3) and blocks[3].any(func(m: Dictionary) -> bool: return int(m.at) == 1 and str(m.verb) == "copy"), "and a Doublet for the Gemini it passes over")
	check(DeepBattle.opal_block_line(rail[2], blocks[2][0]).contains("Transcendent"), "in words that say why: %s" % DeepBattle.opal_block_line(rail[2], blocks[2][0]))
	var twin_gemini: Dictionary = DeepBattle.opal_blocks([gem("GEMINI", 1, 4, 3, [], "g0"), gem("GEMINI", 1, 4, 3, [], "g1")])
	check(twin_gemini.has(0) and twin_gemini.has(1) and DeepBattle.opal_block_line(gem("GEMINI"), twin_gemini[0][0]).contains("Transcendent"), "two Geminis are marked for each other")

func _test_certainty() -> void:
	var r: Dictionary = rngs(7)
	var state: Dictionary = DeepBattle.begin([player("a", [gem("CERTAINTY", 1, 0, 3, [], "c0"), gem("GUARD", 1, 0, 3, [], "g1"), gem("CRUSH", 1, 0, 3, [], "k2")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 2, 4, 5, 6])
	var events: Array = run_turn(state, r)
	check(at_socket(events, 1).size() == 1 and bool(at_socket(events, 1)[0].forced), "a Guard with no pair fires anyway after Certainty")
	check(at_socket(events, 2).size() == 1, "and so does a Crush with nothing matched")
	var forecast: Dictionary = DeepBattle.forecast(state, "a")
	hand(state.players[0], [1, 2, 4, 5, 6])
	forecast = DeepBattle.forecast(state, "a")
	check(bool(forecast.sockets[1].active), "the forecast shows them firing too")
	## Without it they stay dark.
	state = DeepBattle.begin([player("a", [gem("GUARD", 1, 0, 3, [], "g1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 2, 4, 5, 6])
	check(at_socket(run_turn(state, r), 0).is_empty(), "the same Guard alone stays dark")
	## Flawless: the gems it forces read the highest die.
	state = DeepBattle.begin([player("a", [gem("CERTAINTY", 1, 0, DeepContent.clarity_index("FLAWLESS"), [], "c0"), gem("GUARD", 1, 0, 3, [], "g1")])],
		["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 2, 4, 5, 6])
	var forced: Array = at_socket(run_turn(state, r), 1)
	check(forced.size() == 1 and int(forced[0].effects[0].amount) == 6, "a Flawless Certainty's Guard reads the 6, for a pair of sixes")
	## Never the gems before it.
	state = DeepBattle.begin([player("a", [gem("GUARD", 1, 0, 3, [], "g0"), gem("CERTAINTY", 1, 0, 3, [], "c1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 2, 4, 5, 6])
	check(at_socket(run_turn(state, r), 0).is_empty(), "a gem before Certainty is not touched")

func _test_trigger_swaps() -> void:
	check(str(DeepContent.skill("BASTION").trigger.kind) == "triple" and str(DeepContent.skill("LIFELINE").trigger.kind) == "full_house",
		"Bastion and Lifeline traded triggers")
	check(str(DeepContent.skill("MORTAR").trigger.kind) == "even" and str(DeepContent.skill("MIASMA").trigger.kind) == "always",
		"Mortar and Miasma traded triggers")
	var ints: Callable = func(ladder: Array) -> Array: return ladder.map(func(v: Variant) -> int: return int(v))
	check(ints.call(DeepContent.skill("BASTION").trigger.ladder) == [6, 5, 4, 3, 2] and ints.call(DeepContent.skill("LIFELINE").trigger.ladder) == [5, 4, 3, 2, 1],
		"each on the other's ladder")

# --- the second five (November 18, 2026) ------------------------------------------------------

func _test_second_five_recipes() -> void:
	check(str(DeepAltar.recipe_for(five(["BASH", "HEX", "GILDING", "REFRACT", "FACET"])).get("skill", "")) == "ZENITH", "the high-roll gems make Zenith")
	check(str(DeepAltar.recipe_for(five(["EMBER", "MEND", "CONTAGION", "RATTLE", "SEDIMENT"])).get("skill", "")) == "NADIR", "the low-die gems make Nadir")
	check(str(DeepAltar.recipe_for(five(["SPALL", "HONE", "PROSPECT", "ENRICH", "SPECTRUM"])).get("skill", "")) == "MOSAIC", "any five all-different gems make Mosaic")
	check(str(DeepAltar.recipe_for(five(["BEZEL", "GRAFT", "BIND", "ARSENIC", "MIRROR"])).get("skill", "")) == "SYZYGY", "the two-pair gems make Syzygy")
	check(str(DeepAltar.recipe_for(five(["TEMPO", "MORTAR", "CROSSCUT", "CALTROP", "BLOOM"])).get("skill", "")) == "EQUINOX", "odd and even gems together make Equinox")
	check(str(DeepAltar.recipe_for(five(["BLOODLETTING", "TEMPO", "MORTAR", "HEMLOCK", "FERMENT"])).get("skill", "")) == "EQUINOX", "four even and one odd will do")
	check(DeepAltar.trigger_gems(["even", "odd"]).size() >= 5, "a list of triggers takes the gems of either")
	## Every Transcendent stays craftable: a trigger change that empties a recipe fails here
	## (R12, December 1, 2026, moved the high-roll five to `at_least`, and Zenith's recipe with them).
	for key in DeepContent.transcendents():
		var recipe: Dictionary = DeepContent.skill(key).get("altar", {})
		if recipe.has("trigger"):
			var pool: Array = DeepAltar.trigger_gems(recipe.trigger)
			check(pool.size() >= 5, "%s's recipe (%s) takes five or more gems: %s" % [key, str(recipe.trigger), str(pool)])
			check(DeepAltar.recipe_for(five(pool.slice(0, 5))).get("skill", "") == key, "and five of them make %s" % key)
		else:
			check(recipe.get("from", []).size() >= 5, "%s's list names five or more gems" % key)
	var zenith: Array = DeepAltar.trigger_gems(DeepContent.skill("ZENITH").altar.trigger)
	check(zenith == ["APEX", "BASH", "FACET", "GILDING", "HEX", "REFRACT", "TEMPER", "THRIVE"], "Zenith takes any five gems that want a high die: %s" % str(zenith))
	for key in DeepContent.transcendents():
		var def: Dictionary = DeepContent.skill(key)
		if str(def.color) != DeepContent.OPAL:
			check(DeepContent.color_KEYS.all(func(c: String) -> bool: return def.get("colors", []).has(c)), "%s counts as all six colors" % key)

func _test_zenith_and_nadir() -> void:
	var r: Dictionary = rngs(21)
	## Ardor throws three d6 and two d8: a 6 and a 5 are high, the 2, 1 and 3 low.
	var state: Dictionary = DeepBattle.begin([player("a", [gem("ZENITH", 1, 2, 3, [], "z0")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	var unit: Dictionary = state.players[0]
	hand(unit, [6, 5, 2, 1, 3])
	var before: int = int(unit.dice[0].faces[0].value)
	var fired: Array = at_socket(run_turn(state, r), 0)
	check(fired.size() == 1, "Zenith fires on a high roll")
	if fired.size() == 1:
		check(int(effect(fired[0], "damage").get("amount", 0)) == 13, "it deals the two high dice once raised, 7 and 6: %s" % str(effect(fired[0], "damage")))
		check(effect(fired[0], "ratchet").get("dice", []).size() == 2, "and raises those two only")
	check(int(unit.dice[0].faces[0].value) == before + 1 and int(unit.dice[2].faces[0].value) == before, "the face the high die showed is a point higher, a low die's is not")
	check(int(DeepBattle.dice_after_fight(unit)[0].faces[0].value) == before, "and the die goes home as it was")
	state = DeepBattle.begin([player("a", [gem("ZENITH", 1, 2, DeepContent.clarity_index("FLAWLESS"), [], "z1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	unit = state.players[0]
	hand(unit, [6, 5, 2, 1, 3])
	run_turn(state, r)
	check(int(DeepBattle.dice_after_fight(unit)[0].faces[0].value) == before + 1, "a Flawless Zenith's raised face stays raised for the run")
	## Nadir: three low dice are 15 Block; the 1 deals 10; the 2 and the 3 sink a point.
	state = DeepBattle.begin([player("a", [gem("NADIR", 1, 2, 3, [], "n0")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	unit = state.players[0]
	hand(unit, [6, 5, 2, 1, 3])
	fired = at_socket(run_turn(state, r), 0)
	check(fired.size() == 1, "Nadir fires on a low die")
	if fired.size() == 1:
		check(int(effect(fired[0], "block").get("amount", 0)) == 15, "5 Block for each of the three low dice")
		var hits: Array = fired[0].effects.filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "damage")
		check(hits.size() == 1 and int(hits[0].get("amount", 0)) == 10, "and 10 damage for the one already at 1: %s" % str(hits))
	if fired.size() == 1:
		var sunk: Array = effect(fired[0], "ratchet").get("dice", [])
		check(sunk.size() == 2 and sunk.has(str(unit.dice[2].id)) and sunk.has(str(unit.dice[4].id)), "the 2 and the 3 sink a point; the 1 stays and the high dice are left alone: %s" % str(sunk))
	state = DeepBattle.begin([player("a", [gem("NADIR", 1, 2, 3, [], "n1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [6, 5, 4, 5, 6])
	check(at_socket(run_turn(state, r), 0).is_empty(), "with no die at 3 or under, a Good Nadir stays dark")

func _test_mosaic() -> void:
	var r: Dictionary = rngs(22)
	var state: Dictionary = DeepBattle.begin([player("a", [gem("MOSAIC", 1, 2, 3, [], "m0")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 2, 3, 4, 5])
	var fired: Array = at_socket(run_turn(state, r), 0)
	check(fired.size() == 1, "Mosaic fires on five different values")
	if fired.size() == 1:
		var goes: Array = fired[0].effects.filter(func(e: Dictionary) -> bool: return e.has("mosaic"))
		check(goes.map(func(e: Dictionary) -> int: return int(e.mosaic.times)) == [1, 2, 3, 4, 5], "five goes, each one stronger: %s" % str(goes))
		var table: Dictionary = DeepContent.skill("MOSAIC").effects[0].table
		for e in goes:
			var kind: String = str(e.get("kind", ""))
			check(table.has(kind), "each go is one of the six: %s" % kind)
			if table.has(kind) and kind != "block":
				check(int(e.get("amount", 0)) == int(table[kind][2]) * int(e.mosaic.times), "%s at Good, %dx: %s" % [kind, int(e.mosaic.times), str(e)])
	state = DeepBattle.begin([player("a", [gem("MOSAIC", 1, 2, DeepContent.clarity_index("FLAWLESS"), [], "m1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 2, 3, 4, 5])
	fired = at_socket(run_turn(state, r), 0)
	if fired.size() == 1:
		var goes: Array = fired[0].effects.filter(func(e: Dictionary) -> bool: return e.has("mosaic"))
		check(goes.map(func(e: Dictionary) -> int: return int(e.mosaic.times)) == [1, 3, 5, 7, 9], "a Flawless Mosaic climbs 1x, 3x, 5x, 7x, 9x")

func _test_syzygy() -> void:
	var r: Dictionary = rngs(23)
	var state: Dictionary = DeepBattle.begin([player("a", [gem("SYZYGY", 1, 2, 3, [], "y0")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [5, 5, 4, 4, 1])
	var fired: Array = at_socket(run_turn(state, r), 0)
	check(fired.size() == 1 and int(effect(fired[0], "damage").get("amount", 0)) == 20, "Syzygy deals the two pairs multiplied: 5 x 4")
	check(fired.size() == 1 and effect(fired[0], "block").is_empty(), "and no Block unless it is Flawless")
	state = DeepBattle.begin([player("a", [gem("SYZYGY", 1, 2, DeepContent.clarity_index("FLAWLESS"), [], "y1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [5, 5, 4, 4, 1])
	fired = at_socket(run_turn(state, r), 0)
	check(fired.size() == 1 and int(effect(fired[0], "block").get("amount", 0)) == int(effect(fired[0], "damage").get("amount", -1)), "a Flawless one gains that much Block too")

func _test_equinox() -> void:
	var r: Dictionary = rngs(24)
	## Three odd and two even: one apart. Tempo at Good wants three even dice, and has two.
	var state: Dictionary = DeepBattle.begin([player("a", [gem("TEMPO", 1, 2, 3, [], "t0")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 3, 5, 2, 4])
	check(at_socket(run_turn(state, r), 0).is_empty(), "a Tempo alone stays dark on two even dice")
	state = DeepBattle.begin([player("a", [gem("EQUINOX", 1, 2, 3, [], "e0"), gem("TEMPO", 1, 2, 3, [], "t1")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 3, 5, 2, 4])
	var events: Array = run_turn(state, r)
	check(at_socket(events, 0).size() == 1, "Equinox fires on a hand one apart")
	var tempo: Array = at_socket(events, 1)
	check(tempo.size() == 1 and int(effect(tempo[0], "block").get("amount", 0)) == 10, "after it every die is even to the Tempo: 2 Block for each of five")
	state = DeepBattle.begin([player("a", [gem("EQUINOX", 1, 2, DeepContent.clarity_index("FLAWLESS"), [], "e1"), gem("TEMPO", 1, 2, 3, [], "t2")])], ["THE_REGENT"], {"depth": 3}, r.dice, r.creatures)
	hand(state.players[0], [1, 3, 5, 2, 4])
	tempo = at_socket(run_turn(state, r), 1)
	check(tempo.size() == 1 and int(effect(tempo[0], "block").get("amount", 0)) == 20, "a Flawless Equinox counts each die twice: 20")
	var lopsided: Dictionary = DeepPatterns.evaluate({"kind": "balanced", "ladder": [1, 2, 3, 4, 5]}, 0, DeepHand.analyze([{"die_id": "a", "value": 1, "top": 6}, {"die_id": "b", "value": 3, "top": 6},
		{"die_id": "c", "value": 5, "top": 6}, {"die_id": "d", "value": 1, "top": 6}, {"die_id": "e", "value": 2, "top": 6}]))
	check(not bool(lopsided.active), "a Poor Equinox wants them no more than one apart; four odd and one even is three")
