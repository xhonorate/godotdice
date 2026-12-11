extends SceneTree
## Enemy turns exercised through real battle steps and deterministic face sets.
var checks: int = 0
var failures: Array = []

func _init() -> void:
	planning_and_repeats()
	combinations()
	controls()
	party_effects()
	content_coverage()
	heavy_blows()
	print("Enemy turns: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func setup(key: String = "CAVE_TICK", players: int = 2) -> Dictionary:
	var party: Array = []
	for i in range(players):
		var dice: Array = []
		for j in range(5):
			dice.append(DeepDice.make("D6", "p%d_d%d" % [i, j]))
		var player: Dictionary = DeepBattle.make_player("p%d" % i, "Player", "ARDOR", [], dice)
		player.birthstone = {}
		party.append(player)
	var rng: Dictionary = DeepRng.streams(127, ["dice", "creatures"])
	var state: Dictionary = DeepBattle.begin(party, [key], {"depth": 1}, rng.dice, rng.creatures)
	return {"state": state, "rng": rng, "foe": state.enemies[0]}

func fixed(foe: Dictionary, values: Array) -> void:
	foe.dice = []
	for i in range(values.size()):
		foe.dice.append(DeepDice.make("D6", "e0_d%d" % i, {"faces": [DeepDice.face(int(values[i]))]}))

func landing(foe: Dictionary, names: Array) -> void:
	## One die for each name, its only face that one of the creature's moves: an action die
	## (docs/CREATURE_DICE.md) that lands on it whatever it throws.
	foe.dice = []
	for i in range(names.size()):
		var die: Dictionary = DeepDice.make("D6", "e0_d%d" % i, {"faces": [DeepDice.face(1)]})
		DeepCreatures.dress_face(die.faces[0], DeepCreatures.move_in(DeepCreatures.moves_for(foe), str(names[i])))
		foe.dice.append(die)

func with_moves(key: String, moves: Array, body: Callable) -> void:
	## Runs `body` with a creature's moves swapped for `moves`, and puts them back after.
	var def: Dictionary = DeepContent.creature(key)
	var saved: Dictionary = def.duplicate(true)
	def.moves = moves
	body.call()
	def.clear()
	def.merge(saved)

func amount_of(key: String, move: String) -> int:
	return int(DeepCreatures.move_in(DeepContent.creature(key).moves, move).effects[0].amount)

func events(fixture: Dictionary) -> Array:
	DeepBattle.start_resolution(fixture.state)
	var out: Array = []
	var copy: Dictionary = fixture.state.duplicate(true)
	while DeepBattle.has_steps(fixture.state) and out.size() < 120:
		var before: Dictionary = fixture.state.duplicate(true)
		var event: Dictionary = DeepBattle.step(fixture.state, fixture.rng.dice, fixture.rng.creatures)
		copy = DeepPatch.apply(copy, DeepPatch.diff(before, fixture.state))
		check(JSON.stringify(copy) == JSON.stringify(fixture.state), "each enemy event patches identically on a guest")
		out.append(event)
	return out

func select(all: Array, kind: String) -> Array:
	return all.filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == kind)

func planning_and_repeats() -> void:
	var f: Dictionary = setup()
	check(f.foe.hand.is_empty() and not f.foe.has("intents"), "planning contains no future rolls or prepared intents")
	var untouched: Dictionary = DeepRng.streams(127, ["dice", "creatures"])
	check(f.rng.creatures.state == untouched.creatures.state, "enemy RNG is untouched during ordinary planning")
	## Three action dice: a Gorge, a Latch and a Bite, thrown in that order.
	landing(f.foe, ["Gorge", "Latch", "Bite"])
	f.state.players[0].block = 4
	DeepBattle.start_resolution(f.state)
	var order: Array = []
	var rolls: Array = []
	var moves: Array = []
	while DeepBattle.has_steps(f.state):
		var hp: int = int(f.state.players[0].hp)
		var event: Dictionary = DeepBattle.step(f.state, f.rng.dice, f.rng.creatures)
		order.append(str(event.kind))
		if str(event.kind) == "enemy_roll":
			rolls.append(event)
			check(f.foe.hand.size() == rolls.size(), "only the current die has been generated")
			check(int(f.state.players[0].hp) == hp, "rolling does not apply damage")
		if str(event.kind) == "enemy_ability":
			check(int(f.state.players[0].hp) == hp, "power-up does not apply damage before impact")
		if str(event.kind) == "enemy_move":
			moves.append(event)
	check(moves.map(func(e: Dictionary) -> String: return str(e.move)) == ["Gorge", "Latch", "Bite"], "each die fires the move on the face it landed, in the order thrown")
	var enemy_steps: Array = order.filter(func(k: String) -> bool: return k.begins_with("enemy_"))
	check(enemy_steps == ["enemy_begin", "enemy_roll", "enemy_ability", "enemy_move", "enemy_roll", "enemy_ability", "enemy_move",
		"enemy_roll", "enemy_ability", "enemy_move", "enemy_end"], "a die's move is shown and lands before the next die is thrown: %s" % str(enemy_steps))
	var gorge: int = amount_of("CAVE_TICK", "Gorge")
	var bite: int = amount_of("CAVE_TICK", "Bite")
	check(moves.size() == 3 and int(moves[0].effects[0].amount) == gorge and int(moves[2].effects[0].amount) == bite, "each face deals its own move's number, not the die's value")
	check(moves.size() == 3 and moves[0].effects.size() == 2 and int(moves[0].effects[0].hp_loss) == gorge - 4 and int(moves[0].effects[1].hp_loss) == gorge, "one attack uses each player's own block")
	check(moves.size() == 3 and moves[1].effects.size() == 2 and f.state.players.all(func(p: Dictionary) -> bool: return p.hand.size() == 4), "Latch suppresses a die for every player's next turn")
	check(f.foe.hand.is_empty(), "next planning clears old results")
	var dead: Dictionary = setup()
	dead.foe.hp = 0
	check(select(events(dead), "enemy_roll").is_empty(), "dead enemies never roll")

func combinations() -> void:
	var base: Dictionary = DeepContent.creature("MAGPIE")
	var saved: Dictionary = base.duplicate(true)
	base.moves = [
		{"name": "Tap", "trigger": {"kind": "always"}, "effects": [{"kind": "damage", "amount": {"term": "rolled"}}]},
		{"name": "Pair", "trigger": {"kind": "pair", "amount": 1}, "effects": [{"kind": "block", "amount": 1}]},
		{"name": "Triple", "trigger": {"kind": "triple", "amount": 1}, "dramatic": true, "effects": [{"kind": "block", "amount": 3}]}]
	var f: Dictionary = setup("MAGPIE")
	fixed(f.foe, [3, 3, 3])
	var out: Array = events(f)
	check(select(out, "enemy_move").map(func(e: Dictionary) -> String: return str(e.move)) == ["Tap", "Tap", "Pair", "Tap", "Triple"], "pair fires once at die two and triple at die three")
	var rolls: Array = select(out, "enemy_roll")
	check(str(rolls[0].states[1]) == "pending" and str(rolls[0].states[2]) == "pending", "incomplete possible combinations wait")
	check(bool(rolls[2].suspense), "a major triple's last die builds suspense")
	var suspense_foe: Dictionary = DeepCreatures.make("MAGPIE", "x", 1, 1)
	DeepCreatures.prepare(suspense_foe)
	suspense_foe.hand = [{"die_id": "a", "value": 3}, {"die_id": "b", "value": 3}]
	var d4: Dictionary = DeepDice.make("D4", "last")
	check(DeepCreatures.suspense(suspense_foe, [d4]), "suspense only reads revealed dice and possible faces")
	suspense_foe.hand[1].value = 2
	check(not DeepCreatures.suspense(suspense_foe, [d4]), "no suspense for an impossible triple")
	var sequence: Dictionary = {"trigger": {"kind": "straight", "amount": 3}}
	var history: Array = [{"die_id": "a", "value": 4}, {"die_id": "b", "value": 2}, {"die_id": "c", "value": 3}]
	check(bool(DeepCreatures.activation(sequence, history, true).active), "sequences accept any rolling order")
	var odd: Dictionary = {"trigger": {"kind": "all_odd", "amount": 2}}
	history = [{"die_id": "a", "value": 3}, {"die_id": "b", "value": 5}]
	check(not DeepCreatures.activation(odd, history, false).active and DeepCreatures.activation(odd, history, true).active, "all odd waits until the final die")
	check(not DeepCreatures.activation(odd, history.slice(0, 1), true).active, "suppression cannot turn a combination into a one-die bonus")
	base.clear()
	base.merge(saved)

func controls() -> void:
	var f: Dictionary = setup()
	f.foe.stolen_dice = 1
	f.foe.dread_turns = 2
	var before_rng: int = f.rng.creatures.state
	var out: Array = events(f)
	check(select(out, "enemy_roll").is_empty() and select(out, "enemy_move").is_empty(), "Bind can suppress the last die")
	check(f.rng.creatures.state == before_rng and int(f.foe.dread_turns) == 1, "skipped action consumes duration without consuming RNG")
	check(str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D4", "Dread lowers a d6 to d4")
	DeepBattle._apply(f.state, f.state.players[0], {"kind": "dice_dread", "target": "enemy", "amount": 3}, f.rng.dice)
	check(int(f.foe.dread_turns) == 4 and str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D2", "Dread stacks additional tier penalties down to d2")
	DeepBattle._apply(f.state, f.foe, {"kind": "dice_upgrade", "target": "self", "amount": 1}, f.rng.dice)
	check(str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D2", "upgrade and stacked Dread combine without mutating base dice")
	f.foe.dread_turns = 1
	DeepCreatures.finish(f.foe)
	check(str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D8" and str(f.foe.dice[0].shape) == "D6", "Dread expiration preserves upgrades")
	f.foe.dice_upgrade = 99
	check(str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D100", "tier upgrades stop at d100")
	f.foe.dread_turns = 1
	check(str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D60", "Dread lowers capped upgraded dice instead of spending invisible tiers")
	f = setup("THE_FOREMAN")
	f.foe.statuses.stun = 1
	check(f.foe.dice.size() >= 2 and select(events(f), "enemy_roll").is_empty(), "stun skips all dice of a multi-die enemy")
	f = setup()
	fixed(f.foe, [1, 2, 3])
	f.foe.stolen_dice = 1
	out = events(f)
	check(select(out, "enemy_roll").map(func(e: Dictionary) -> int: return int(e.roll.value)) == [1, 2], "Bind suppresses the last die in order")

	## A face that grows its dice mid-action: the die it was thrown on keeps its roll, the next
	## one is thrown a size up and still lands on its move.
	with_moves("CAVE_TICK", [
		{"name": "Grow", "kind": "ready", "mark": "f_up", "text": "Its dice grow", "trigger": {"kind": "face"}, "effects": [{"kind": "dice_upgrade", "target": "self", "amount": 1}]},
		{"name": "Nip", "kind": "attack", "mark": "f_sword", "text": "{0} damage", "trigger": {"kind": "face"}, "effects": [{"kind": "damage", "target": "heroes", "amount": 1}]}], func() -> void:
		var upgraded: Dictionary = setup()
		landing(upgraded.foe, ["Grow", "Nip"])
		var upgraded_rolls: Array = select(events(upgraded), "enemy_roll")
		check(upgraded_rolls.size() == 2 and str(upgraded_rolls[0].die.shape) == "D6" and str(upgraded_rolls[1].die.shape) == "D8"
			and str(upgraded_rolls[0].roll.move) == "Grow" and str(upgraded_rolls[1].roll.move) == "Nip", "a buff changes the next unrolled die while preserving the previous roll"))

	var durations: Array = []
	for carat in [1, 8]:
		var casting: Dictionary = setup()
		var caster: Dictionary = casting.state.players[0]
		caster.rail[3] = DeepStone.make("DREAD", carat, 4, 3)
		for i in range(caster.hand.size()):
			caster.hand[i].value = i + 1
		DeepBattle.resolve_gem(casting.state, caster, 3, {}, casting.rng.dice)
		durations.append(int(casting.foe.dread_turns))
	check(int(durations[0]) > 0 and int(durations[1]) > int(durations[0]), "heavier Dread stones apply more tier-reducing stacks")

func party_effects() -> void:
	var f: Dictionary = setup("CAVE_TICK", 4)
	for kind in ["poison", "stun", "curse", "die_steal", "remove_block"]:
		var result: Array = DeepBattle._apply(f.state, f.foe, {"kind": kind, "target": "hero", "amount": 1}, f.rng.dice)
		check(result.size() == 4, "%s reaches every living player even through legacy hero targeting" % kind)
	for p in f.state.players:
		p.hp = 1
	var hits: Array = DeepBattle._apply(f.state, f.foe, {"kind": "damage", "target": "heroes", "amount": 10}, f.rng.dice)
	check(hits.size() == 4 and f.state.outcome == "defeat", "a lethal party attack resolves all four victims")

	## A Prism Golem's Refract sends part of every blow back at the whole party; a Glass Wyrm's
	## Mirror at whoever threw it.
	var reflected: Dictionary = setup("PRISM_GOLEM", 4)
	landing(reflected.foe, ["Refract"])
	events(reflected)
	reflected.foe.block = 0
	var rebound: Dictionary = DeepBattle._damage(reflected.state, reflected.state.players[0], reflected.foe, 4, reflected.rng.dice)
	check(rebound.get("reflections", []).size() == 4, "a refraction damages every player")
	var mirrored: Dictionary = setup("GLASS_WYRM", 4)
	landing(mirrored.foe, ["Mirror"])
	events(mirrored)
	mirrored.foe.block = 0
	var others: Array = mirrored.state.players.slice(1).map(func(p: Dictionary) -> int: return int(p.hp))
	var thrower_hp: int = int(mirrored.state.players[0].hp)
	var back: Dictionary = DeepBattle._damage(mirrored.state, mirrored.state.players[0], mirrored.foe, 4, mirrored.rng.dice)
	check(back.get("reflections", []).size() == 1 and str(back.reflections[0].target) == "p0" and int(mirrored.state.players[0].hp) < thrower_hp
		and mirrored.state.players.slice(1).map(func(p: Dictionary) -> int: return int(p.hp)) == others, "a mirror sends it back at the thrower alone")
	## A Clouder's Fog clouds a socket on every player's rail, still there as the next turn opens.
	var fog: Dictionary = setup("CLOUDER", 4)
	for p in fog.state.players:
		p.rail[0] = DeepStone.make("STRIKE", 1, 4, 3)
		p.rail[1] = DeepStone.make("GUARD", 1, 4, 3)
	landing(fog.foe, ["Fog"])
	events(fog)
	check(fog.state.players.all(func(p: Dictionary) -> bool: return p.clouded.size() == 1 and p.get("fog", []).size() == 1), "fog affects every player's rail")
	## Under a moth's Lantern a reroll is free; a lantern written with a blood price takes it
	## from every player.
	var moth: Dictionary = setup("LANTERN_MOTH", 4)
	landing(moth.foe, ["Lantern"])
	events(moth)
	var before: Array = moth.state.players.map(func(p: Dictionary) -> int: return int(p.hp))
	DeepBattle.command(moth.state, "p0", {"kind": "reroll", "dice": ["p0_d0"]}, moth.rng.dice)
	check(moth.state.players.map(func(p: Dictionary) -> int: return int(p.hp)) == before, "the moth's lantern takes no blood for a reroll")
	moth.foe.traits.reroll_drain = 1
	DeepBattle.command(moth.state, "p1", {"kind": "reroll", "dice": ["p1_d0"]}, moth.rng.dice)
	for i in range(4):
		check(int(moth.state.players[i].hp) == int(before[i]) - 1, "a priced lantern's reroll drain reaches player %d" % i)

	var simultaneous: Dictionary = setup("PRISM_GOLEM", 4)
	landing(simultaneous.foe, ["Refract"])
	events(simultaneous)
	simultaneous.foe.hp = 4
	simultaneous.foe.block = 0
	for p in simultaneous.state.players:
		p.hp = 1
	DeepBattle._damage(simultaneous.state, simultaneous.state.players[0], simultaneous.foe, 4, simultaneous.rng.dice)
	check(simultaneous.state.outcome == "defeat" and DeepBattle.living(simultaneous.state.players).is_empty(), "lethal reflection settles after every victim, including when the enemy also dies")

func heavy_blows() -> void:
	## A creature's heavy blows (DeepCreatures.heavy_moves, read from content): an attack at
	## least 1.5x its lightest and near its biggest, and a Warden's biggest. Its windup step says
	## so and holds HEAVY_HOLD longer, the same on every client.
	check(DeepCreatures.heavy_moves(DeepContent.creature("THE_DRILL")) == ["Overdrive"], "the Drill's Overdrive is its heavy blow, Bore is not: %s" % str(DeepCreatures.heavy_moves(DeepContent.creature("THE_DRILL"))))
	check(DeepCreatures.heavy_moves(DeepContent.creature("VEIN_WRAITH")) == ["Wail"], "a Vein Wraith's Wail (twice its Drain) is heavy")
	check(DeepCreatures.heavy_moves(DeepContent.creature("LANTERN_MOTH")).is_empty(), "a creature with one attack it can weigh has no heavy blow")
	check(DeepCreatures.heavy_moves(DeepContent.creature("THE_GARDENER")) == ["Ram"], "a Warden's only attack is its heavy blow")
	var mole: Array = DeepCreatures.heavy_moves(DeepContent.creature("PIT_MOLE"))
	check(mole.has("Erupt") and mole.has("Rake") and not mole.has("Claw"), "a Pit Mole's Erupt and Rake are heavy, its Claw is not")
	## A blow sized by the fight (Mirror Image throws the party's high die) is never heavy; the
	## Regent's Shard Volley (December 9, 2026: it replaced Reflection, which was sized by what it
	## took) is its one written attack, and so its heavy blow.
	var regent: Array = DeepCreatures.heavy_moves(DeepContent.creature("THE_REGENT"))
	check(regent == ["Shard Volley"], "blows sized by the fight are never heavy; the Regent's Shard Volley is: %s" % str(regent))
	check(DeepCreatures.move_weight({"kind": "attack", "effects": [{"kind": "damage", "amount": 2, "repeat": 10}]}) == 20, "a blow's weight is its damage times its hits")
	for key in DeepContent.section("creatures"):
		var definition: Dictionary = DeepContent.creature(str(key))
		for name in DeepCreatures.heavy_moves(definition):
			check(str(DeepCreatures.move_in(definition.moves, str(name)).get("kind", "")) == "attack", "%s's heavy %s is an attack" % [key, name])
	## The step itself: an Overdrive's windup is marked heavy and held longer than a Bore's.
	var f: Dictionary = setup("THE_DRILL")
	landing(f.foe, ["Bore", "Overdrive"])
	var shown: Array = select(events(f), "enemy_ability")
	check(shown.size() == 2, "both drives are shown")
	if shown.size() == 2:
		check(not bool(shown[0].get("heavy", false)) and bool(shown[1].get("heavy", false)), "Overdrive is marked heavy, Bore is not")
		check(is_equal_approx(float(shown[1].get("heavy_hold", 0.0)), DeepCreatures.HEAVY_HOLD), "and says how long it holds")
		var plain: float = DeepBattle.BASE_DURATION.enemy_ability + DeepBattle.tally_span(shown[1].get("tally", {}))
		check(float(shown[1].duration) >= plain + DeepCreatures.HEAVY_HOLD - 0.001, "its step waits for the hold: %.2f s" % float(shown[1].duration))

func content_coverage() -> void:
	## Every face of every creature's dice names one of its moves and lands as that move, at
	## every size Dread or an upgrade can throw the die; and every creature has an attack face
	## unless its card says it never attacks (the Puffball).
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 127
	for key in DeepContent.section("creatures"):
		var definition: Dictionary = DeepContent.creature(str(key))
		var names: Array = definition.moves.map(func(m: Dictionary) -> String: return str(m.name))
		var attacks: int = 0
		for die in definition.get("dice", []):
			for face in die.get("faces", []):
				var move: Dictionary = DeepCreatures.move_in(definition.moves, str(face))
				check(names.has(str(face)) and str(move.get("trigger", {}).get("kind", "")) == "face", "%s face %s is one of its face moves" % [key, str(face)])
				if str(move.get("kind", "")) == "attack":
					attacks += 1
		var never: bool = str(definition.get("text", "")).contains("never attacks")
		check(attacks > 0 or never, "%s has an attack face" % key)
		check(not never or attacks == 0, "%s's card says it never attacks, and none of its faces is an attack" % key)
		var made: Dictionary = DeepCreatures.make(str(key), "x", 1, 1, {}, rng)
		var moves: Array = DeepCreatures.moves_for(made)
		for at in range(made.dice.size()):
			var base: int = DeepCreatures.TIERS.find(str(made.dice[at].shape))
			for tier in range(DeepCreatures.TIERS.size()):
				made.dice_upgrade = tier - base
				var die: Dictionary = DeepCreatures.effective_dice(made)[at]
				var stray: Array = []
				for face in die.faces:
					var history: Array = [{"die_id": str(die.id), "value": int(face.value), "top": DeepDice.top(die), "move": str(face.get("move", ""))}]
					var fired: Array = moves.filter(func(m: Dictionary) -> bool:
						return not DeepCreatures.is_combination(m) and str(m.get("trigger", {}).get("kind", "")) == "face" and DeepCreatures.activation(m, history, true).active)
					if fired.size() != 1 or str(fired[0].name) != str(face.get("move", "")):
						stray.append(int(face.value))
				var shape: String = str(DeepCreatures.TIERS[tier])
				check(str(die.shape) == shape and die.faces.size() == int(DeepDice.SHAPES[shape]) and stray.is_empty(),
					"%s die %d thrown as a %s lands every face as one of its moves (strays: %s)" % [key, at, shape, str(stray)])
		made.dice_upgrade = 0
