extends SceneTree
## Deadly-face marks and the death recap (L and X1, docs/ODDITIES_DEC14.md): which creature faces
## would put a delver down this turn, counted after their rail as the hand stands
## (`DeepBattle.deadly_faces`), and the turn's hurts kept on the unit as it falls (`fall`).

const DeadlyMarks = preload("res://view/battle/deadly_marks.gd")
const FallRecap = preload("res://view/run/parts/fall_recap.gd")

var checks: int = 0
var failures: Array = []

func _init() -> void:
	_test_kills_alone()
	_test_kills_with_a_partner()
	_test_rail_block_saves()
	_test_lifeline_saves()
	_test_rail_kill_and_doom()
	_test_watching_another()
	_test_switch_off()
	_test_fall_recap()
	call_deferred("_views")

func _views() -> void:
	## The marks on the screen: the desk's pills and ledger rows, the phone's strip and rows, the
	## words on hover and hold, and the switch.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	root.add_child(viewport)
	await _test_desk_marks(viewport)
	await _test_phone_marks(viewport)
	await _test_recap_page(viewport)
	viewport.free()
	print("Deadly: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func _screen_on(viewport: SubViewport, state: Dictionary) -> Control:
	var battle: Control = load("res://view/battle/battle_screen.gd").new()
	viewport.add_child(battle)
	battle.local_id = "p0"
	battle.show_state(state, 1, DeepBattle.forecast(state, "p0"))
	await process_frame
	await process_frame
	var keeper: Node = battle.get_node_or_null("DeadlyMarks")
	if keeper != null:
		keeper.call("finish")
	await process_frame
	return battle

static func said_in(node: Node) -> String:
	var out: Array = []
	for child in [node] + node.find_children("*", "", true, false):
		if child is Label:
			out.append((child as Label).text)
		elif child is RichTextLabel:
			out.append((child as RichTextLabel).get_parsed_text())
	return " ".join(out)

func _test_desk_marks(viewport: SubViewport) -> void:
	var state: Dictionary = fight(["CAVE_TICK", "RAIL_RAT"], [fighter("p0")])
	var tick: Dictionary = foe_of(state, "CAVE_TICK")
	state.players[0].hp = blow(state, "CAVE_TICK", "Gorge")
	state.players[0].target = str(tick.id)
	var battle: Control = await _screen_on(viewport, state)
	var keeper: Node = battle.get_node_or_null("DeadlyMarks")
	check(keeper != null and not (keeper.call("marks") as Dictionary).is_empty(), "the screen reads the marks while the hand is planned")
	var tag: Control = battle._plates.get(str(tick.id), null)
	check(tag != null and (tag.call("deadly") as Dictionary).has("Gorge"), "the Cave Tick's tag is told Gorge kills")
	var gorge: Control = tag.call("pill_of", "Gorge") if tag != null else null
	var latch: Control = tag.call("pill_of", "Latch") if tag != null else null
	check(gorge != null and gorge.get_node_or_null("Deadly") != null and str(gorge.get_node("Deadly").get("kind")) == "kill", "Gorge's pill wears the red mark")
	check(latch != null and latch.get_node_or_null("Deadly") == null, "Latch's, which hurts nobody, does not")
	## The tick's Bite kills only beside the rat's Bite: amber.
	var bite: Control = tag.call("pill_of", "Bite") if tag != null else null
	check(bite != null and bite.get_node_or_null("Deadly") != null and str(bite.get_node("Deadly").get("kind")) == "pair", "its Bite, deadly only beside the rat's, wears amber")
	check(gorge != null and gorge.find_children("*", "Label", true, false).all(func(l: Label) -> bool: return not l.text.contains("Kill")), "the mark says no words")
	if gorge != null:
		var plate: Control = (gorge.get_meta("tip_build") as Callable).call()
		check(said_in(plate).contains("Kills you"), "Gorge's hover plate says it kills you: " + said_in(plate))
		plate.free()
	var ledger: Control = battle._enemy_panel
	var row: Control = ledger.call("row_for", "Gorge") if ledger != null else null
	check(row != null and row.get_node_or_null("Deadly") != null, "Gorge's ledger row wears its strip")
	check(ledger.call("row_for", "Latch") != null and (ledger.call("row_for", "Latch") as Control).get_node_or_null("Deadly") == null, "Latch's row does not")
	if row != null and row.get_node_or_null("Deadly/Tab") != null:
		var tab: Control = row.get_node("Deadly/Tab")
		var words: Control = (tab.get_meta("tip_build") as Callable).call()
		check(said_in(words).contains("Kills you"), "the row's tab says it on hover: " + said_in(words))
		words.free()
	## A hand change is read again: Block enough from a reroll's new rail turns the marks off.
	state.players[0].hp = 999
	battle.show_state(state, 1, DeepBattle.forecast(state, "p0"))
	keeper.call("finish")
	await process_frame
	check(gorge.get_node_or_null("Deadly") == null or not is_instance_valid(gorge), "with health to spare the mark goes")
	state.players[0].hp = blow(state, "CAVE_TICK", "Gorge")
	battle.show_state(state, 1, DeepBattle.forecast(state, "p0"))
	keeper.call("finish")
	await process_frame
	check((tag.call("pill_of", "Gorge") as Control).get_node_or_null("Deadly") != null, "and comes back when the health falls short again")
	## The switch.
	DeadlyMarks.set_enabled(false)
	await process_frame
	await process_frame
	check((tag.call("pill_of", "Gorge") as Control).get_node_or_null("Deadly") == null, "Settings' switch off takes every mark down")
	check(row == null or not is_instance_valid(row) or row.get_node_or_null("Deadly") == null, "and the rows' strips")
	DeadlyMarks.set_enabled(true)
	await process_frame
	keeper.call("finish")
	await process_frame
	check((tag.call("pill_of", "Gorge") as Control).get_node_or_null("Deadly") != null, "and on again puts them back")
	## Nothing while the turn resolves.
	state.phase = "resolving"
	battle.show_state(state, 1)
	await process_frame
	check((tag.call("pill_of", "Gorge") as Control).get_node_or_null("Deadly") == null, "no marks while the turn plays out")
	battle.free()

func _test_phone_marks(viewport: SubViewport) -> void:
	DeepUi.phone = true
	var state: Dictionary = fight(["CAVE_TICK", "RAIL_RAT"], [fighter("p0")])
	var tick: Dictionary = foe_of(state, "CAVE_TICK")
	var rat: Dictionary = foe_of(state, "RAIL_RAT")
	state.players[0].hp = blow(state, "CAVE_TICK", "Gorge")
	state.players[0].target = str(rat.id)
	var battle: Control = await _screen_on(viewport, state)
	var tag: Control = battle._plates.get(str(tick.id), null)
	var strip: Control = tag.find_child("DeadlyStrip", true, false) if tag != null else null
	check(strip != null and strip.visible, "the phone's tag takes one strip")
	check(tag != null and tag.find_children("Deadly", "", true, false).is_empty(), "and no pill marks (it has no pills)")
	if strip != null:
		check(strip.size.y >= DeepUi.pt(12.0) and strip.get_node_or_null("Reach") != null, "the strip has a finger's reach")
		var held: Control = (strip.get_meta("tip_build") as Callable).call()
		check(said_in(held).contains("Gorge") and said_in(held).contains("Kills you"), "a hold on the strip lists the deadly face and says it: " + said_in(held))
		held.free()
	var rat_tag: Control = battle._plates.get(str(rat.id), null)
	var rat_strip: Control = rat_tag.find_child("DeadlyStrip", true, false) if rat_tag != null else null
	check(rat_strip != null and rat_strip.visible and str(rat_strip.get("kind")) == "pair", "the rat, deadly only beside the tick, wears an amber strip")
	## The ledger reads the tick: its row is marked and its hold says it first.
	battle._hover_creature(str(tick.id))
	await process_frame
	var row: Control = battle._enemy_panel.call("row_for", "Gorge")
	check(row != null and row.get_node_or_null("Deadly") != null, "the phone's ledger row wears its strip")
	check(row != null and str(row.get_meta("deadly_words", "")) == "Kills you", "and its hold says the words")
	## With health to spare every strip goes.
	state.players[0].hp = 999
	battle.show_state(state, 1, DeepBattle.forecast(state, "p0"))
	battle.get_node("DeadlyMarks").call("finish")
	await process_frame
	check(strip != null and not strip.visible and rat_strip != null and not rat_strip.visible, "a creature with no deadly face has no strip")
	battle.free()
	DeepUi.phone = false

func _test_recap_page(_viewport: SubViewport) -> void:
	## The words the run's end page builds from a fall (the page itself is held to the screen by
	## test_fit and test_fit_phone).
	var fall: Dictionary = {"turn": 3, "depth": 4, "hp_from": 20, "blow": {"kind": "blow", "name": "Quartz Golem", "move": "Crush", "loss": 9, "soaked": 3},
		"lines": [{"kind": "blow", "by": "e1", "name": "Rail Rat", "move": "Bite", "loss": 4, "soaked": 2}, {"kind": "blow", "by": "e0", "name": "Quartz Golem", "move": "Shardstorm", "loss": 3},
			{"kind": "blow", "by": "e0", "name": "Quartz Golem", "move": "Shardstorm", "loss": 3}, {"kind": "poison", "loss": 1},
			{"kind": "blow", "by": "e0", "name": "Quartz Golem", "move": "Crush", "loss": 9, "soaked": 3}]}
	var lines: Array = FallRecap.lines_of(fall)
	check(lines.size() == 4, "a run of the same blow is one line (%d)" % lines.size())
	check(int(lines[1].count) == 2 and int(lines[1].loss) == 6, "the Shardstorm's two hits on one line: %s" % str(lines[1]))
	check(bool(lines.back().killer) and not bool(lines[0].killer), "the last line is the blow that did it")
	check(FallRecap.aside_of(lines[0]).contains("2 soaked by Block"), "what Block soaked is said: " + FallRecap.aside_of(lines[0]))
	check(FallRecap.shows({"outcome": "fallen"}, {"fall": fall}), "a fall with its turn kept has the recap")
	check(not FallRecap.shows({"outcome": "fallen", "abandoned": true}, {"fall": fall}), "an abandoned dig has none")
	check(not FallRecap.shows({"outcome": "extracted"}, {"fall": fall}), "nor a run that came up")
	check(FallRecap.shows({"outcome": "fallen"}, {"pets_lost": [{"name": "Rex"}]}), "a pet lost on the way is told there too")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func rngs(seed_value: int) -> Dictionary:
	return DeepRng.streams(seed_value, ["dice", "creatures"])

func stone(skill: String, carat: int = 1, cut: int = 4, clarity: int = 3) -> Dictionary:
	return DeepStone.make(skill, carat, cut, clarity, [], {}, skill.to_lower())

func fighter(id: String, rail: Array = []) -> Dictionary:
	## A delver with plain d6s, every socket a Rainbow, and no Birthstone: what fires is the rail.
	var dice: Array = []
	for index in range(5):
		dice.append(DeepDice.make("D6", "%s_d%d" % [id, index]))
	var unit: Dictionary = DeepBattle.make_player(id, id.capitalize(), "ARDOR", rail, dice)
	unit.sockets = unit.sockets.map(func(_socket: Variant) -> String: return "RAINBOW")
	unit.birthstone = {}
	unit.passive = {"kind": "none"}
	return unit

func hand(unit: Dictionary, numbers: Array) -> void:
	var out: Array = []
	for index in range(numbers.size()):
		var die: Dictionary = unit.dice[index % unit.dice.size()]
		out.append({"die_id": str(die.id), "shape": str(die.shape), "material": "", "value": int(numbers[index]), "face": int(numbers[index]) - 1, "kind": "plain",
			"top": DeepDice.top(die), "held": false, "rerolls": 0, "locked": false, "explosions": 0, "phantom": false})
	unit.hand = out

func fight(keys: Array, party: Array) -> Dictionary:
	var r: Dictionary = rngs(41)
	var state: Dictionary = DeepBattle.begin(party, keys, {"depth": 1}, r.dice, r.creatures)
	## Only the creatures asked for: no escorts or callers-in to muddy the count.
	state.enemies = state.enemies.filter(func(e: Dictionary) -> bool: return keys.has(str(e.key)))
	for unit in state.players:
		hand(unit, [1, 2, 3, 5, 6])
		unit.target = str(state.enemies[0].id)
		unit.statuses = {}
		unit.block = 0
	return state

func foe_of(state: Dictionary, key: String) -> Dictionary:
	for foe in state.enemies:
		if str(foe.key) == key:
			return foe
	return {}

func blow(state: Dictionary, foe_key: String, move: String, watch: String = "p0") -> int:
	## What one face takes off the watched unit this turn, played the way `deadly_faces` plays it,
	## on a copy with health to spare.
	var copy: Dictionary = state.duplicate(true)
	var unit: Dictionary = DeepBattle._side_unit(copy, watch)
	unit.hp = 999
	unit.max_hp = 999
	var base: Dictionary = DeepBattle._deadly_base(copy, "p0", watch)
	var foe: Dictionary = foe_of(base, foe_key)
	var at: int = -1
	var dice: Array = DeepCreatures.effective_dice(foe)
	for index in range(dice[0].faces.size()):
		if str(dice[0].faces[index].get("move", "")) == move:
			at = index
			break
	var played: Dictionary = base.duplicate(true)
	for other in played.enemies:
		other.forced_faces = {0: at} if str(other.id) == str(foe.id) else {}
	var rng := RandomNumberGenerator.new()
	while not played.queue.is_empty() and not DeepBattle.done(played):
		DeepBattle._perform(played, played.queue.pop_front(), rng, rng)
	return 999 - int(DeepBattle._side_unit(played, watch).hp)

func marks_of(state: Dictionary, foe_key: String, watch: String = "") -> Dictionary:
	return DeepBattle.deadly_faces(state, "p0", watch).get(str(foe_of(state, foe_key).id), {})

func _test_kills_alone() -> void:
	var state: Dictionary = fight(["CAVE_TICK"], [fighter("p0")])
	var gorge: int = blow(state, "CAVE_TICK", "Gorge")
	var bite: int = blow(state, "CAVE_TICK", "Bite")
	check(gorge > bite and bite > 0, "the Cave Tick's Gorge hits harder than its Bite (%d, %d)" % [gorge, bite])
	state.players[0].hp = gorge
	var before: String = JSON.stringify(state)
	var marks: Dictionary = marks_of(state, "CAVE_TICK")
	check(JSON.stringify(state) == before, "reading the deadly faces changes nothing in the fight")
	check(str(marks.get("Gorge", {}).get("kind", "")) == "kill", "a face that takes you to 0 on its own is red: %s" % str(marks))
	check(not marks.has("Bite") and not marks.has("Latch"), "a face that leaves you standing is not marked")
	var showing: int = 0
	for face in DeepCreatures.effective_dice(foe_of(state, "CAVE_TICK"))[0].faces:
		if str(face.get("move", "")) == "Gorge":
			showing += 1
	check(marks.get("Gorge", {}).get("faces", []).size() == showing, "the mark lists every face showing the move")
	check(marks.get("Gorge", {}).get("partners", []).is_empty(), "a face that kills alone names no partner")
	## One point more and it no longer kills.
	state.players[0].hp = gorge + 1
	check(marks_of(state, "CAVE_TICK").is_empty(), "with one more point of health nothing on it kills")
	## Strength on the creature is counted.
	state.players[0].hp = bite + 1
	check(marks_of(state, "CAVE_TICK").is_empty() or not marks_of(state, "CAVE_TICK").has("Bite"), "a Bite one short does not kill")
	foe_of(state, "CAVE_TICK").statuses.strength = 3
	check(marks_of(state, "CAVE_TICK").has("Bite"), "the creature's Strength makes its Bite deadly")
	## So is the end of the turn's Poison on you.
	foe_of(state, "CAVE_TICK").statuses.erase("strength")
	state.players[0].hp = gorge + 1
	state.players[0].statuses.poison = 1
	check(str(marks_of(state, "CAVE_TICK").get("Gorge", {}).get("kind", "")) == "kill", "Gorge and the Poison tick after it put you down: red")

func _test_kills_with_a_partner() -> void:
	var state: Dictionary = fight(["CAVE_TICK", "RAIL_RAT"], [fighter("p0")])
	var gorge: int = blow(state, "CAVE_TICK", "Gorge")
	var rat_bite: int = blow(state, "RAIL_RAT", "Bite")
	var rat_gnaw: int = blow(state, "RAIL_RAT", "Gnaw")
	state.players[0].hp = gorge + rat_bite
	check(gorge + rat_gnaw < gorge + rat_bite, "a Rail Rat's Bite hits harder than its Gnaw")
	var tick: Dictionary = marks_of(state, "CAVE_TICK")
	var rat: Dictionary = marks_of(state, "RAIL_RAT")
	check(str(tick.get("Gorge", {}).get("kind", "")) == "pair", "Gorge kills only beside the rat's Bite: amber (%s)" % str(tick))
	var named: Array = tick.get("Gorge", {}).get("partners", []).map(func(p: Dictionary) -> String: return "%s:%s" % [p.name, p.move])
	check(named.has("Rail Rat:Bite"), "Gorge's mark names the rat's Bite: %s" % str(named))
	check(not named.has("Rail Rat:Gnaw"), "and not the Gnaw, which falls short")
	check(str(rat.get("Bite", {}).get("kind", "")) == "pair", "the rat's Bite is amber too")
	check(rat.get("Bite", {}).get("partners", []).any(func(p: Dictionary) -> bool: return str(p.move) == "Gorge"), "and names Gorge")
	check(not rat.has("Gnaw"), "the Gnaw kills with nothing")
	## The words name the partner, and never a chance.
	var said: String = DeadlyMarks.words(tick.get("Gorge", {}))
	check(said.begins_with("Kills you with") and said.contains("Bite") and not said.contains("%"), "the hover words name the partner: " + said)
	check(DeadlyMarks.words({"kind": "kill"}) == "Kills you", "a red mark's words")
	check(DeadlyMarks.words({"kind": "saved"}) == "Lifeline saves you", "a Lifeline's words")

func _test_rail_block_saves() -> void:
	var unit: Dictionary = fighter("p0", [stone("GUARD")])
	var state: Dictionary = fight(["CAVE_TICK"], [unit])
	hand(state.players[0], [6, 6, 1, 2, 3])
	var gorge: int = blow(state, "CAVE_TICK", "Gorge")
	var block: int = int(DeepBattle.forecast(state, "p0").get("totals", {}).get("block", 0))
	check(block > 0, "the Guard raises Block with this hand (%d)" % block)
	## The Block is already in `blow`'s count: with no gem the same health would fall.
	var bare: Dictionary = fight(["CAVE_TICK"], [fighter("p0")])
	var raw: int = blow(bare, "CAVE_TICK", "Gorge")
	check(raw == gorge + block or gorge == 0, "the rail's Block soaks the blow before it lands (%d raw, %d after %d Block)" % [raw, gorge, block])
	state.players[0].hp = raw
	bare.players[0].hp = raw
	check(marks_of(bare, "CAVE_TICK").has("Gorge"), "with nothing on the rail Gorge kills at that health")
	check(not marks_of(state, "CAVE_TICK").has("Gorge"), "the rail's Block saves you: no mark")
	## A reroll that breaks the pair takes the Block away again: the marks follow the hand.
	hand(state.players[0], [1, 2, 3, 4, 6])
	check(marks_of(state, "CAVE_TICK").has("Gorge"), "a hand that no longer fires the Guard is marked again")

func _test_lifeline_saves() -> void:
	var state: Dictionary = fight(["CAVE_TICK"], [fighter("p0")])
	var gorge: int = blow(state, "CAVE_TICK", "Gorge")
	state.players[0].hp = gorge
	state.players[0].statuses.lifeline = 3
	var marks: Dictionary = marks_of(state, "CAVE_TICK")
	check(str(marks.get("Gorge", {}).get("kind", "")) == "saved", "a face your Lifeline would catch is not deadly: %s" % str(marks))
	## With Poison enough to finish what the Lifeline left, it kills after all.
	state.players[0].statuses.poison = 5
	marks = marks_of(state, "CAVE_TICK")
	check(str(marks.get("Gorge", {}).get("kind", "")) == "kill", "the Lifeline catches the blow and the Poison tick ends it: red")

func _test_rail_kill_and_doom() -> void:
	var state: Dictionary = fight(["CAVE_TICK"], [fighter("p0", [stone("GUARD")])])
	var gorge: int = blow(state, "CAVE_TICK", "Gorge")
	state.players[0].hp = 1
	## A creature stunned for its action throws nothing: it is not marked.
	foe_of(state, "CAVE_TICK").statuses.stun = 1
	check(marks_of(state, "CAVE_TICK").is_empty(), "a creature stunned for its action throws nothing: no marks")
	foe_of(state, "CAVE_TICK").statuses.erase("stun")
	check(not marks_of(state, "CAVE_TICK").is_empty(), "the same creature, not stunned, kills a delver on 1")
	## Poison that kills whatever lands: no face is the one that does it.
	state.players[0].hp = gorge
	state.players[0].statuses.poison = gorge * 3
	check(DeepBattle.deadly_faces(state, "p0").is_empty(), "a fall the turn brings anyway marks no face")
	## Nothing while the turn resolves, or for a delver who is down.
	state.players[0].statuses.erase("poison")
	state.phase = "resolving"
	check(DeepBattle.deadly_faces(state, "p0").is_empty(), "nothing is read while the turn resolves")

func _test_watching_another() -> void:
	## Asked about another unit on the party's side: its fall, after this player's rail.
	var state: Dictionary = fight(["CAVE_TICK"], [fighter("p0"), fighter("p1")])
	var gorge: int = blow(state, "CAVE_TICK", "Gorge", "p1")
	state.players[1].hp = gorge
	state.players[0].hp = 999
	var mine: Dictionary = marks_of(state, "CAVE_TICK")
	var theirs: Dictionary = marks_of(state, "CAVE_TICK", "p1")
	check(mine.is_empty(), "nothing kills me")
	check(str(theirs.get("Gorge", {}).get("kind", "")) == "kill", "Gorge would kill the unit watched")
	check(DeadlyMarks.words(theirs.get("Gorge", {}), "Rex") == "Kills Rex", "the words name whom it kills")

func _test_switch_off() -> void:
	var state: Dictionary = fight(["CAVE_TICK"], [fighter("p0")])
	state.players[0].hp = blow(state, "CAVE_TICK", "Gorge")
	var was: bool = DeadlyMarks.enabled
	DeadlyMarks.enabled = true
	check(not DeadlyMarks.read(state, "p0").is_empty(), "with the switch on the marks are read")
	DeadlyMarks.enabled = false
	check(DeadlyMarks.read(state, "p0").is_empty(), "with Deadly-face marks off in Settings nothing is marked")
	DeadlyMarks.enabled = was
	check(bool(DeadlyMarks.DEFAULT_ON), "the switch is on by default")

func _test_fall_recap() -> void:
	## A turn played for real: the rat's Bite, then the tick's Gorge puts the delver down.
	var state: Dictionary = fight(["RAIL_RAT", "CAVE_TICK"], [fighter("p0")])
	var bite: int = blow(state, "RAIL_RAT", "Bite")
	var gorge: int = blow(state, "CAVE_TICK", "Gorge")
	for pair in [["RAIL_RAT", "Bite"], ["CAVE_TICK", "Gorge"]]:
		var foe: Dictionary = foe_of(state, str(pair[0]))
		var move: Dictionary = DeepCreatures.move_in(DeepCreatures.moves_for(foe), str(pair[1]))
		for die in foe.dice:
			for face in die.faces:
				DeepCreatures.dress_face(face, move)
	state.players[0].hp = bite + gorge - 1
	state.players[0].locked = true
	var r: Dictionary = rngs(5)
	DeepBattle.start_resolution(state)
	var guard: int = 0
	while DeepBattle.has_steps(state) and guard < 200:
		guard += 1
		DeepBattle.step(state, r.dice, r.creatures)
	var unit: Dictionary = state.players[0]
	check(bool(unit.get("downed", false)), "the delver went down")
	var fall: Dictionary = unit.get("fall", {})
	check(not fall.is_empty(), "the fall is kept on the unit")
	check(str(fall.get("blow", {}).get("name", "")) == "Cave Tick" and str(fall.get("blow", {}).get("move", "")) == "Gorge", "the blow that did it is named: %s" % str(fall.get("blow", {})))
	check(int(fall.get("blow", {}).get("loss", 0)) == gorge - 1, "with what it took (%s)" % str(fall.get("blow", {})))
	var lines: Array = fall.get("lines", [])
	check(lines.size() == 2 and str(lines[0].get("move", "")) == "Bite" and str(lines[0].get("name", "")) == "Rail Rat", "the turn's damage, line by line: %s" % str(lines))
	check(int(fall.get("hp_from", 0)) == bite + gorge - 1, "and the health the turn started on")
	check(int(fall.get("turn", 0)) == 1, "on the turn it happened")
	## A Poison tick that ends it is the blow.
	var poisoned: Dictionary = fight(["CAVE_TICK"], [fighter("p0")])
	var tick: Dictionary = foe_of(poisoned, "CAVE_TICK")
	var latch: Dictionary = DeepCreatures.move_in(DeepCreatures.moves_for(tick), "Latch")
	for die in tick.dice:
		for face in die.faces:
			DeepCreatures.dress_face(face, latch)
	poisoned.players[0].hp = 2
	poisoned.players[0].statuses.poison = 4
	poisoned.players[0].locked = true
	DeepBattle.start_resolution(poisoned)
	guard = 0
	while DeepBattle.has_steps(poisoned) and guard < 200:
		guard += 1
		DeepBattle.step(poisoned, r.dice, r.creatures)
	var ended: Dictionary = poisoned.players[0].get("fall", {})
	check(str(ended.get("blow", {}).get("kind", "")) == "poison", "a Poison tick that puts you down is the blow: %s" % str(ended))
	## The run takes it from the fighter as the fight settles.
	check(FallRecap.blow_words(fall.get("blow", {})).contains("Gorge"), "the recap names the move: " + FallRecap.blow_words(fall.get("blow", {})))
	check(FallRecap.blow_words(ended.get("blow", {})) == "Poison", "a tick is named for what it is")
