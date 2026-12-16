extends SceneTree
## The December 15, 2026 rooms and pets (docs/ODDITIES_DEC14.md): Fool's Bones, the Cracked
## Roof, a Stray and its pet in a fight, the Jeweled Lock, the Oath Stone, a Delver Coming Up,
## and the Dead Man's Kit.

var checks: int = 0
var failures: Array = []

func _init() -> void:
	_test_cards()
	_test_bones()
	_test_roof()
	_test_stray_and_pet()
	_test_pet_in_a_fight()
	_test_lock()
	_test_oath()
	_test_delver()
	_test_kit()
	_test_rift_keys()
	_test_pings()
	print("Dec 15 rooms: %d assertions, %d failures" % [checks, failures.size()])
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
	s.inclusions_revealed = true
	return s

func dice(character: String, prefix: String) -> Array:
	var out: Array = []
	var keys: Array = DeepContent.character(character).dice
	for index in range(keys.size()):
		out.append(DeepForge.die_from(keys[index], "%s%d" % [prefix, index]))
	return out

func config(seed_value: int, party: bool = true) -> Dictionary:
	var players: Array = [{"id": "a", "name": "Ada", "character": "ARDOR", "rail": [stone("STRIKE", 6, 4, 3, "a_strike"), stone("GUARD", 6, 4, 3, "a_guard"), stone("MEND", 6, 4, 3, "a_mend")], "dice": dice("ARDOR", "a")}]
	if party:
		players.append({"id": "b", "name": "Bo", "character": "VESPER", "rail": [stone("CLEAVE", 6, 4, 3, "b_cleave"), stone("CRUSH", 6, 4, 3, "b_crush"), stone("BARRAGE", 6, 4, 3, "b_barrage")], "dice": dice("VESPER", "b")})
	return {"seed": seed_value, "mine": "QUARRY", "boons": false, "players": players}

func cmd(state: Dictionary, who: String, kind: String, fields: Dictionary = {}) -> Dictionary:
	var c: Dictionary = {"kind": kind}
	c.merge(fields)
	return DeepDescent.command(state, who, c)

func run_at(seed_value: int, party: bool = true) -> Dictionary:
	var state: Dictionary = DeepDescent.new_run(config(seed_value, party))
	state.depth = 3
	state.phase = "tunnels"
	return state

func enter_card(state: Dictionary, key: String) -> void:
	## Straight into an oddity room holding this card.
	state.used_oddities = DeepDescent.oddity_pool(state).filter(func(k: Variant) -> bool: return str(k) != key)
	var streams: Dictionary = DeepDescent.streams_of(state)
	DeepDescent._enter(state, {"kind": "oddity", "id": "t"}, streams)
	state.rng = DeepRng.save(streams)

func choose(state: Dictionary, who: String, choice: String, payload: Dictionary = {}) -> Dictionary:
	return cmd(state, who, "oddity", {"choice": choice, "payload": payload})

func _test_cards() -> void:
	var cards: Dictionary = DeepContent.section("oddities")
	for key in ["FOOLS_BONES", "CRACKED_ROOF", "STRAY", "JEWELED_LOCK", "OATH_STONE", "DELVER_UP", "LOUPE_CABINET"]:
		check(cards.has(key) and DeepOddities.validate(cards[key]).is_empty(), "%s is a card in the deck" % key)
	check(not cards.has("OLD_PROSPECTOR") and not cards.has("SEAM"), "the Old Prospector and the Glittering Seam have left the deck")
	check(not DeepDescent.oddity_pool(run_at(1, false)).has("JEWELED_LOCK") and DeepDescent.oddity_pool(run_at(1, true)).has("JEWELED_LOCK"), "the Jeweled Lock is drawn only for a party")
	check(DeepContent.section("pets").get("roster", {}).size() == 7 and DeepPets.for_mine("SEEPS") == "CAVE_CRAYFISH" and DeepPets.for_mine("QUARRY") == "RAIL_RAT", "a stray for each mine")
	for die in DeepPets.LADDER:
		var faces: Array = DeepContent.section("pets").dice.get(die, [])
		check(faces.size() == DeepDice.SHAPES[die], "a pet's %s has %d faces" % [die, DeepDice.SHAPES[die]])

func _test_bones() -> void:
	var state: Dictionary = run_at(41, false)
	enter_card(state, "FOOLS_BONES")
	check(str(state.chamber.oddity) == "FOOLS_BONES", "into Fool's Bones")
	var a: Dictionary = DeepDescent.player(state, "a")
	a.ore = 100
	var first: Dictionary = choose(state, "a", "throw")
	check(first.ok and bool(first.event.get("again", false)) and not bool(first.event.bones.black) and int(first.event.bones.n) == 1, "the first throw is always white, and the room asks again")
	var tries: Dictionary = state.chamber.tries.a
	check(int(tries.throws) == 1 and (tries.spent as Array).size() == 1, "a face that paid is black now")
	var blacks: int = 0
	var throws: int = 1
	var spent: int = 1
	while spent < 6 and throws < 60:
		a.hp = 500
		a.max_hp = 500
		var r: Dictionary = choose(state, "a", "throw")
		check(r.ok, "every throw is taken: %s" % str(r.get("error", "")))
		if not r.ok:
			break
		throws += 1
		spent = (r.event.bones.spent as Array).size()
		if bool(r.event.bones.black):
			blacks += 1
			check(int(r.event.bones.n) == throws, "a black face takes at the throw count")
	check(blacks > 0 and spent == 6, "faces land black once they have paid, until every face is black (%d throws)" % throws)
	check(str(a.oddity_choice) == "throw" and not choose(state, "a", "throw").ok, "with every face black the room is done")
	check(DeepOddities.bones_words({"ore": 40, "ore_pct": 10}, 1, false, 3) == "120 pyrite" and DeepOddities.bones_words({"hp": 10}, 4, true, 3) == "−30 HP", "the ledger's words: ×n")
	## A black face never takes the last health.
	var low: Dictionary = {"hp": 5, "max_hp": 40, "haul": [], "rail": [], "dice": [], "ore": 0}
	var out: Dictionary = {"made": [], "lost": [], "changed": [], "dice": []}
	DeepOddities._bones_face({"hp": 10}, low, 4, true, 3, DeepRng.streams(3).oddities, DeepDescent.mine_of(state), 3, {}, out)
	check(int(low.hp) == 1, "a black 1 stops at 1 HP")
	var gem: Dictionary = stone("STRIKE", 2, 4, 3, "dented")
	check(DeepStone.dent(gem, 5) == 1 and int(gem.carat) == 1 and int(DeepStone.unpolish(gem).carat) == 2, "a dented gem stops at 1 carat and goes home at its own weight")

func _test_roof() -> void:
	var state: Dictionary = run_at(52, true)
	enter_card(state, "CRACKED_ROOF")
	check(str(state.chamber.oddity) == "CRACKED_ROOF" and state.chamber.roof.cracked.is_empty(), "into the Cracked Roof, nothing cracked yet")
	var shown: Dictionary = DeepOddities.live_choice("CRACKED_ROOF", DeepContent.oddity("CRACKED_ROOF").choices[1], state.chamber, DeepDescent.player(state, "a"), 3)
	check(bool(shown.hidden), "no pile, no Take the pile")
	var first: Dictionary = choose(state, "a", "dig")
	check(first.ok and bool(first.event.get("again", false)) and state.chamber.roof.cracked.size() == 1, "the first dig is safe and cracks a face")
	check((state.chamber.tries.a.pile as Array).size() >= 1 or not (state.chamber.tries.a.get("choose", []) as Array).is_empty(), "and puts its find on the pile (or a pick of three)")
	## Bo digs under the same roof: the cracks are shared.
	var second: Dictionary = choose(state, "b", "dig")
	check(second.ok and (state.chamber.roof.cracked.size() == 2 or bool(state.chamber.roof.fallen)), "the party digs under one roof")
	## Keep digging until it falls; the roof never cracks the crown.
	var roof: Dictionary = state.chamber.roof
	var fell: Dictionary = {}
	var guard: int = 0
	while fell.is_empty() and guard < 40:
		guard += 1
		DeepDescent.player(state, "a").hp = 200
		var t: Dictionary = state.chamber.get("tries", {}).get("a", {})
		var r: Dictionary = choose(state, "a", "dig", {"pick": 0} if not (t.get("choose", []) as Array).is_empty() else {})
		if not r.ok:
			break
		if bool(r.event.get("fallen", false)):
			fell = r.event
	check(not (roof.cracked as Array).has(int(roof.crown)), "the crown never cracks")
	check(not fell.is_empty() and bool(roof.fallen), "dig long enough and the roof comes down")
	check(fell.has("buried") and str(DeepDescent.player(state, "b").oddity_choice) == "pass" and str(state.phase) == "tunnels", "a fall buries Bo's pile too and ends the room for everyone under it")
	## Taking a pile puts it in the bag.
	var calm: Dictionary = run_at(53, false)
	enter_card(calm, "CRACKED_ROOF")
	var dug: Dictionary = choose(calm, "a", "dig")
	var held: Array = calm.chamber.tries.a.get("pile", [])
	var bag_before: int = DeepDescent.player(calm, "a").haul.size()
	if not (calm.chamber.tries.a.get("choose", []) as Array).is_empty():
		choose(calm, "a", "dig", {"pick": 1})
		held = calm.chamber.tries.a.pile
	var took: Dictionary = choose(calm, "a", "take")
	check(dug.ok and took.ok and DeepDescent.player(calm, "a").haul.size() == bag_before + held.size() and str(calm.phase) == "tunnels", "Take the pile: into the bag, and the room is done")

func _test_stray_and_pet() -> void:
	var state: Dictionary = run_at(61, true)
	enter_card(state, "STRAY")
	check(str(state.chamber.offer.get("pet", "")) == "RAIL_RAT", "the Quarry's stray is a Rail Rat")
	var freed: Dictionary = choose(state, "a", "free", {"name_at": 2})
	var a: Dictionary = DeepDescent.player(state, "a")
	check(freed.ok and str(a.pet.key) == "RAIL_RAT" and str(a.pet.name) == DeepPets.pet_name("RAIL_RAT", 2) and str(a.pet.die) == "D4", "Free it: a Rail Rat on a d4, named")
	check(not choose(state, "b", "free").ok, "one stray to a room")
	check(choose(state, "b", "bait").ok, "the bait is still there")
	## Feeding: a die size, more health, healed.
	a.haul.append(DeepStone.make("STRIKE", 3, 2, 3, [], {}, "snack"))
	a.pet.hp = 5
	var fed: Dictionary = cmd(state, "a", "pet_feed", {"stone_id": "snack"})
	check(fed.ok and str(a.pet.die) == "D6" and int(a.pet.hp) > 5 and DeepOddities.find_stone(a, "snack").is_empty(), "a stone fed: d4 to d6, healed, the stone gone")
	var lent: Dictionary = DeepStone.make("GUARD", 3, 2, 3, [], {}, "lent_one")
	lent.lent = true
	a.haul.append(lent)
	check(not cmd(state, "a", "pet_feed", {"stone_id": "lent_one"}).ok, "never a stone lent from the Vault")
	var named: Dictionary = cmd(state, "a", "pet_name")
	check(named.ok and str(a.pet.name) == DeepPets.pet_name("RAIL_RAT", 3), "a tap on its name draws another")
	## Up the ladder and past it.
	var pet: Dictionary = DeepPets.make("PUFFBALL", 0, DeepContent.mine("WARRENS"), 3)
	for _n in range(8):
		DeepPets.feed(pet)
	check(str(pet.die) == "D20" and DeepPets.growth(pet) > 1.15, "six stones to a d20, then +10% on every number a stone")
	check(DeepPets.faces(pet).any(func(f: Dictionary) -> bool: return str(f.get("name", "")) == "Bloom"), "the d20 has its big move")
	check(DeepPets.mine_scale(DeepContent.mine("FURNACE"), 3) > DeepPets.mine_scale(DeepContent.mine("QUARRY"), 3), "a pet's numbers grow with the mine")
	## A second stray, with a pet at your heel: take this one, or treat yours.
	var later: Dictionary = run_at(62, false)
	var la: Dictionary = DeepDescent.player(later, "a")
	la.pet = DeepPets.make("RAIL_RAT", 0, DeepDescent.mine_of(later), 3)
	enter_card(later, "STRAY")
	var treat: Dictionary = DeepOddities.live_choice("STRAY", DeepContent.oddity("STRAY").choices[1], later.chamber, la, 3)
	check(not bool(treat.hidden) and str(treat.label).begins_with("Give"), "with a pet, the bait can be its treat")
	check(choose(later, "a", "treat").ok and str(la.pet.die) == "D6", "and the treat is a free feed")

func _test_pet_in_a_fight() -> void:
	var state: Dictionary = run_at(71, false)
	var a: Dictionary = DeepDescent.player(state, "a")
	a.pet = DeepPets.make("RAIL_RAT", 0, DeepDescent.mine_of(state), 3)
	a.pet.die = "D20"
	state.phase = "chamber"
	state.chamber = {"depth": int(state.depth), "settled": false, "kind": "fight"}
	var streams: Dictionary = DeepDescent.streams_of(state)
	DeepDescent._start_fight(state, streams, false, "")
	state.rng = DeepRng.save(streams)
	var b: Dictionary = DeepDescent.battle(state)
	check(b.get("pets", []).size() == 1 and str(b.pets[0].owner) == "a", "the pet stands beside its delver in the fight")
	var acted: int = 0
	var hit_pet: int = 0
	var guard: int = 0
	while DeepDescent.in_battle(state) and guard < 600:
		guard += 1
		var fight: Dictionary = DeepDescent.battle(state)
		if str(fight.phase) == "planning":
			cmd(state, "a", "lock")
			continue
		var event: Dictionary = DeepDescent.step(state)
		if event.is_empty():
			break
		var inner: Dictionary = event.get("battle", {})
		if str(inner.get("kind", "")) == "pet_move":
			acted += 1
		for hit in inner.get("effects", []):
			if str(hit.get("target", "")) == "pet:a":
				hit_pet += 1
	check(acted > 0, "it throws its own die (%d times)" % acted)
	check(int(a.get("pet", {}).get("fights", a.get("pets_lost", [{}]).back().get("fights", 0) if not a.get("pets_lost", []).is_empty() else 0)) == 1, "and the run counts the fight")
	## The deadly-face reading asked about the pet: on 1 health, every blow on the party kills it.
	var marked: Dictionary = run_at(72, false)
	var ma: Dictionary = DeepDescent.player(marked, "a")
	ma.pet = DeepPets.make("RAIL_RAT", 0, DeepDescent.mine_of(marked), 3)
	marked.phase = "chamber"
	marked.chamber = {"depth": int(marked.depth), "settled": false, "kind": "fight"}
	var ms: Dictionary = DeepDescent.streams_of(marked)
	DeepDescent._start_fight(marked, ms, false, "")
	marked.rng = DeepRng.save(ms)
	var mb: Dictionary = DeepDescent.battle(marked)
	mb.pets[0].hp = 1
	## Creatures the rail cannot fell before they act.
	for foe in mb.enemies:
		foe.hp = 99999
		foe.max_hp = 99999
	var pet_marks: Dictionary = DeepBattle.deadly_faces(mb, "a", str(mb.pets[0].id))
	check(not pet_marks.is_empty(), "a pet on 1 health: the faces that would put it down are marked")
	## A blow on every delver lands on the pet at half.
	check(DeepBattle.pet_share(9) == 5 and DeepBattle.pet_share(1) == 1, "a pet takes half of a blow on every delver, rounded up")
	## A pet that drops is gone for the run, and remembered.
	var owner: Dictionary = {"id": "x", "pet": DeepPets.make("RAIL_RAT", 0, DeepContent.mine("QUARRY"), 3)}
	var settled: Dictionary = DeepPets.settle(owner, {"hp": 0, "dealt": 30, "hits": 4}, 9, DeepContent.mine("SEEPS"), false)
	check(bool(settled.fell) and owner.pet.is_empty() and owner.pets_lost.size() == 1 and int(owner.pets_lost[0].fell_depth) == 9, "a pet that falls is gone, and remembered where")

func _test_lock() -> void:
	for case in [["turn", "turn", "opened"], ["pry", "turn", "pried"], ["pry", "pry", "cracked"]]:
		var state: Dictionary = run_at(81, true)
		enter_card(state, "JEWELED_LOCK")
		check(state.chamber.offer.has("stone") and bool(state.chamber.offer.stone.get("appraised", false)), "the gem in the lock is shown, appraised")
		var gem_id: String = str(state.chamber.offer.stone.id)
		var first: Dictionary = choose(state, "a", str(case[0]))
		check(first.ok and bool(first.event.get("secret", false)) and not first.event.has("lock"), "a pick is secret, and nothing turns until everyone has picked")
		var second: Dictionary = choose(state, "b", str(case[1]))
		check(second.ok and str(second.event.get("lock", {}).get("outcome", "")) == str(case[2]), "%s + %s: %s" % case)
		var a: Dictionary = DeepDescent.player(state, "a")
		match str(case[2]):
			"pried":
				check(not DeepOddities.find_stone(a, gem_id).is_empty(), "the lone pryer takes the gem")
			"cracked":
				check(DeepOddities.find_stone(a, gem_id).is_empty() and int(a.hp) < int(a.max_hp), "two pry: the gem cracks, and the springs bite")
		check(str(state.phase) == "tunnels", "and the room is done")

func _test_oath() -> void:
	var state: Dictionary = run_at(91, false)
	enter_card(state, "OATH_STONE")
	check((state.chamber.offer.get("vows", []) as Array).size() == 3, "three vows of five")
	var a: Dictionary = DeepDescent.player(state, "a")
	var gem_id: String = str(a.rail[0].id)
	var carat: int = int(a.rail[0].carat)
	var sworn: Dictionary = choose(state, "a", "vow0", {"stone_id": gem_id})
	check(sworn.ok and bool(sworn.event.get("again", false)) and not a.run_mods.oath.is_empty(), "a vow sworn on a rail gem; a second may follow")
	check(choose(state, "a", "vow1").ok and (a.run_mods.oath.vows as Array).size() == 2, "a second vow on the same gem")
	## A fight won keeping both: two carats.
	a.run_mods.oath.vows = ["no_block", "no_healing"]
	var fighter: Dictionary = a.duplicate(true)
	var paid: Dictionary = DeepDescent._oath_after_fight(state, a, fighter, "victory", 2)
	check(int(paid.get("gained", 0)) == 2 and int(DeepOddities.find_stone(a, gem_id).carat) == carat + 2, "a won fight under two vows pays two carats")
	## Broken: the carats go.
	DeepBattle._test_vow(fighter, "no_block")
	var broke: Dictionary = DeepDescent._oath_after_fight(state, a, fighter, "victory", 2)
	check(str(broke.get("why", "")) == "no_block" and int(DeepOddities.find_stone(a, gem_id).carat) == carat and bool(a.run_mods.oath.broken), "broken, the gem loses what the oath gave")

func _test_delver() -> void:
	var state: Dictionary = run_at(101, false)
	enter_card(state, "DELVER_UP")
	var who: String = str(state.chamber.offer.get("delver", ""))
	check(not who.is_empty() and who != "ARDOR", "someone else climbs past (%s)" % who)
	var a: Dictionary = DeepDescent.player(state, "a")
	var own_key: String = str(a.birthstone_key)
	check(choose(state, "a", "swap").ok and str(a.birthstone_key) == DeepContent.birthstone_key(who, "") and str(a.passive) == str(DeepContent.character(who).get("passive", {"kind": "none"})), "Swap: their Birthstone and passive")
	check(DeepDescent._give_back(a) and str(a.birthstone_key) == own_key and not a.has("borrowed"), "and back when the boss falls")

func _test_kit() -> void:
	var state: Dictionary = run_at(111, false)
	enter_card(state, "LOUPE_CABINET")
	var a: Dictionary = DeepDescent.player(state, "a")
	a.haul.append(DeepStone.make("STRIKE", 7, 2, 3, [], {}, "raw_big"))
	a.haul.append(DeepStone.make("GUARD", 2, 2, 3, [], {}, "raw_small"))
	a.haul.append(DeepStone.make("MEND", 5, 2, 3, [], {}, "raw_mid"))
	var ore: int = int(a.ore)
	var all: Dictionary = choose(state, "a", "dig")
	check(all.ok and bool(DeepOddities.find_stone(a, "raw_big").appraised) and bool(DeepOddities.find_stone(a, "raw_mid").appraised) and not bool(DeepOddities.find_stone(a, "raw_small").get("appraised", false)),
		"Dig out the rest: the loupe reads the two heaviest raw stones")
	check(int(a.ore) > ore and int(state.get("map", {}).get("lit_to", 0)) >= int(state.get("map", {}).get("to", 99)) or state.get("map", {}).is_empty(), "his purse, and the map lights the chart")

func _test_rift_keys() -> void:
	## K3: a Rift boss that was a passed-by mine's boss gives up that mine's keystone.
	var made: Dictionary = config(121, true)
	made.keystones = true
	var state: Dictionary = DeepDescent.new_run(made)
	state.mines_done = [{"mine": "QUARRY"}, {"mine": "SEEPS"}, {"mine": "FURNACE"}]
	state.mine = "RIFT"
	state.keystones = {"QUARRY": {"state": "taken"}, "SEEPS": {"state": "taken"}, "FURNACE": {"state": "taken"}}
	var passed: Array = DeepDescent.passed_by(state)
	check(passed.has("GLASS_VEINS") and not passed.has("SEEPS"), "the mines the run passed by")
	var boss: String = str(DeepContent.mine("GLASS_VEINS").get("boss", ""))
	check(DeepDescent._rift_key_offer(state, boss) == "GLASS_VEINS", "the Glass Veins' boss falls in the Rift: its keystone cracks out")
	check(DeepDescent._rift_key_offer(state, str(DeepContent.mine("SEEPS").get("boss", ""))) == "" or str(DeepDescent.rift_key(state).get("mine", "")) == "GLASS_VEINS", "a visited mine's boss gives nothing new")
	state.rift_key = {"mine": "GLASS_VEINS", "warden": boss, "votes": {}}
	var laws_before: int = DeepDescent.party_laws(state).size()
	check(cmd(state, "a", "rift_key", {"choice": "take"}).ok and DeepDescent.rift_key(state).has("mine"), "one word given, the other still to come")
	var last: Dictionary = cmd(state, "b", "rift_key", {"choice": "take"})
	check(last.ok and bool(last.event.decided.taken) and DeepDescent.carried_keystones(state).has("GLASS_VEINS") and DeepDescent.party_laws(state).size() == laws_before + 1, "taken: a fourth law")
	## Swapped in: one carried keystone's law ends.
	state.rift_key = {"mine": "WARRENS", "warden": "x", "votes": {}}
	cmd(state, "a", "rift_key", {"choice": "swap", "swap": "SEEPS"})
	var swapped: Dictionary = cmd(state, "b", "rift_key", {"choice": "swap", "swap": "SEEPS"})
	check(swapped.ok and str(swapped.event.decided.get("swapped", "")) == "SEEPS" and not DeepDescent.carried_keystones(state).has("SEEPS") and DeepDescent.carried_keystones(state).has("WARRENS"), "swapped in: the Seeps' law ends, the Warrens' begins")
	check(not cmd(state, "a", "rift_key", {"choice": "take"}).ok, "and nothing waits any more")

func _test_pings() -> void:
	## X4: a party marks a creature for the turn.
	var state: Dictionary = run_at(131, true)
	state.phase = "chamber"
	state.chamber = {"depth": int(state.depth), "settled": false, "kind": "fight"}
	var streams: Dictionary = DeepDescent.streams_of(state)
	DeepDescent._start_fight(state, streams, false, "")
	state.rng = DeepRng.save(streams)
	var b: Dictionary = DeepDescent.battle(state)
	var foe: String = str(b.enemies[0].id)
	check(cmd(state, "a", "ping", {"enemy": foe, "mark": "focus"}).ok and str(b.pings.a.mark) == "focus", "Ada marks a creature Focus")
	check(not cmd(state, "a", "ping", {"enemy": foe, "mark": "dance"}).ok, "only Mine, Focus and Stun it")
	check(cmd(state, "a", "ping", {"enemy": foe, "mark": "focus"}).ok and not b.pings.has("a"), "the same mark again takes it off")
	cmd(state, "b", "ping", {"enemy": foe, "mark": "stun"})
	cmd(state, "a", "lock")
	cmd(state, "b", "lock")
	check(not b.has("pings"), "pings last the turn they were made in")
