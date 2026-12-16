extends SceneTree
## The creatures in a fight as the owner settled them over the plates rethink (artifact
## NMAGkwooypHHUKxsB4tR71, docs/CREATURE_DICE.md): an inset tag at each creature's feet (its
## action dice standing in it, its name, health, block and a row of grey pills), the ledger
## at the side of the room (a row a face with its pips, keywords that explain themselves), the
## roll played on the tag, the right-click die window, and what the creatures' new moves show
## as they land: a face re-etched, a die grown, an echo becoming something else, a creature
## running off, a trait pinned for a turn, fog, rubble, a leech clinging, a die left blank, a
## lantern's price per reroll. And the Creature Tells marks on the dock.

const Look = preload("res://view/battle/creature_look.gd")
const Tag = preload("res://view/battle/creature_tag.gd")
const Ledger = preload("res://view/battle/enemy_panel.gd")
const EffectChips = preload("res://view/battle/effect_chips.gd")

var failures: Array = []
var checks: int = 0
var viewport: SubViewport

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _run() -> void:
	Engine.time_scale = 8.0
	viewport = SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	root.add_child(viewport)
	_chips()
	await _ledger()
	await _tags()
	await _block_drops()
	await _phases()
	await _screen()
	await _events()
	await _forecast_marks()
	await _phone()
	viewport.free()
	Engine.time_scale = 1.0
	print("Enemy UI: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

# --- fixtures ------------------------------------------------------------------------------------

func fight(keys: Array, players: int = 1, seed_value: int = 17) -> Dictionary:
	var party: Array = []
	for i in range(players):
		var bowl: Array = []
		for j in range(5):
			bowl.append(DeepDice.make("D6", "p%d_d%d" % [i, j]))
		var rail: Array = [DeepStone.make("STRIKE", 1, 4, 3, [], {}, "p%d_s0" % i), DeepStone.make("STRIKE", 1, 4, 3, [], {}, "p%d_s1" % i), DeepStone.make("STRIKE", 1, 4, 3, [], {}, "p%d_s2" % i)]
		var unit: Dictionary = DeepBattle.make_player("p" if i == 0 else "p%d" % i, "Player %d" % i, "ARDOR", rail, bowl)
		unit.birthstone = {}
		unit.passive = {}
		unit.hp = 1000
		unit.max_hp = 1000
		party.append(unit)
	var rng: Dictionary = DeepRng.streams(seed_value, ["dice", "creatures"])
	var state: Dictionary = DeepBattle.begin(party, keys, {"depth": 1}, rng.dice, rng.creatures)
	for foe in state.enemies:
		foe.max_hp = maxi(int(foe.max_hp), 2000)
		foe.hp = int(foe.max_hp)
		foe.hp_at_turn = int(foe.hp)
	return {"state": state, "rng": rng}

func force(foe: Dictionary, at_die: int, move_name: String) -> void:
	## One die of the creature lands on this move every time: it is given a single face.
	var move: Dictionary = DeepCreatures.move_in(DeepCreatures.moves_for(foe), move_name)
	var die: Dictionary = DeepDice.make("D6", "%s_d%d" % [str(foe.id), at_die], {"faces": [DeepDice.face(1)]})
	DeepCreatures.dress_face(die.faces[0], move)
	while foe.dice.size() <= at_die:
		foe.dice.append(die.duplicate(true))
	foe.dice[at_die] = die

func play(battle: Control, f: Dictionary, watch: Callable = Callable()) -> Array:
	## A whole turn as the run plays it: each step performed on the screen, then the state.
	var events: Array = []
	DeepBattle.force_lock(f.state)
	var opened: Dictionary = DeepBattle.start_resolution(f.state)
	battle.perform(opened)
	battle.show_state(f.state, 1)
	while DeepBattle.has_steps(f.state) and events.size() < 400:
		var event: Dictionary = DeepBattle.step(f.state, f.rng.dice, f.rng.creatures)
		if event.is_empty():
			continue
		events.append(event)
		battle.perform(event)
		if watch.is_valid():
			watch.call(event)
		battle.show_state(f.state, 1)
	return events

func _forecast_marks() -> void:
	## P11 (November 21, 2026): a lit socket's figure is the gem's own work (Tithe's pyrite, not
	## its Silk's block), and a gem whose blow a Mirror would send back (its target, or one its
	## splash reaches) wears the Mirror's mark on its socket while the hand is planned.
	var Screen: GDScript = load("res://view/battle/battle_screen.gd")
	var tithe: Array = Screen._main_badge({"skill": "TITHE", "effects": [{"kind": "block", "amount": 2}, {"kind": "gold", "amount": 13}]})
	check(str(tithe[0]) == "+13" and Color(tithe[1]) == DeepUi.ORE, "Tithe's figure is its pyrite, not its inclusion's block: %s" % str(tithe))
	var cleave: Array = Screen._main_badge({"skill": "CLEAVE", "effects": [{"kind": "damage", "amount": 36, "raw": 36}, {"kind": "block", "amount": 2}]})
	check(str(cleave[0]) == "36", "Cleave's figure is still its damage: %s" % str(cleave))
	var f: Dictionary = fight(["CAVE_TICK", "QUARTZ_GOLEM"], 1)
	var unit: Dictionary = f.state.players[0]
	unit.rail[0] = DeepStone.make("CLEAVE", 9, 2, 2, [], {}, "p_cleave")
	for k in range(unit.hand.size()):
		unit.hand[k].value = 6 if k < 2 else k
	unit.target = "e0"
	f.state.enemies[1].mirror = 1
	var battle: Control = load("res://view/battle/battle_screen.gd").new()
	viewport.add_child(battle)
	battle.local_id = "p"
	battle.show_state(f.state, 1, DeepBattle.forecast(f.state, "p"))
	await process_frame
	var mirror: Dictionary = battle._mirror_on(0)
	check(not mirror.is_empty() and str(mirror.foe.get("id", "")) == "e1" and int(mirror.back) > 0, "Cleave's splash onto a Mirror is seen in the forecast: %s" % str(mirror))
	var slot: Control = battle._local_page.socket_cards[0].get_node_or_null("Slot")
	var mark: Control = slot.get_node_or_null("Mark") if slot != null else null
	check(mark != null and str(mark.get_meta("key", "")).contains("Mirror"), "its socket wears the Mirror's mark")
	check(battle._mirror_on(1).is_empty(), "a gem whose blows meet no Mirror wears none")
	battle.free()

func screen_for(f: Dictionary) -> Control:
	var battle: Control = load("res://view/battle/battle_screen.gd").new()
	viewport.add_child(battle)
	battle.local_id = "p"
	battle.show_state(f.state, 1)
	return battle

static func faces_of(foe: Dictionary, move_name: String) -> int:
	var count: int = 0
	for die in DeepCreatures.effective_dice(foe):
		for face in die.get("faces", []):
			if face is Dictionary and str(face.get("move", "")) == move_name:
				count += 1
	return count

static func pips_in(row: Control) -> int:
	for node in row.find_children("*", "Control", true, false):
		if node is Look.Pips:
			return int((node as Look.Pips).count)
	return 0

static func badge_key(host: Control) -> String:
	var badge: Node = host.get_node_or_null("Mark")
	return str(badge.get_meta("key", "")) if badge != null else ""

# --- chips ---------------------------------------------------------------------------------------

func _chips() -> void:
	for on_enemy in [true, false]:
		var chips: Array = EffectChips._statuses({"curse": 3}, on_enemy)
		check(chips.size() == 1 and str(chips[0].text).contains("30% less") and str(chips[0].text).contains("30% more") and str(chips[0].text).contains("Maximum 10 stacks"), "Curse tooltips show ten percent per stack and the cap on either side")
	var sparkle_chips: Array = EffectChips.for_run({"sparkle": 100})
	check(sparkle_chips.size() == 1 and str(sparkle_chips[0].value) == "100/100" and str(sparkle_chips[0].text).contains("spends all 100") and str(sparkle_chips[0].text).contains("+%s luck" % str(snappedf(100.0 * DeepRules.SPARKLE_LUCK, 0.01))), "Sparkle chip explains its cap and complete next-find consumption")
	var acid: Dictionary = EffectChips.trait_entry("acid_armour", 1)
	check(str(acid.title) == "Acid Armor" and str(acid.text).contains("1 Poison"), "Acid Armor is a trait the ledger can say")
	## The turns bar is as wide as the capsule's flat top, never its faceted ends (November 5).
	var poison: Dictionary = EffectChips.entry("poison", "drop", "3", true, "Poison", "Hurts.", DeepUi.POISON, 3)
	var chip: EffectChips.Chip = EffectChips.Chip.new(poison, 13, true)
	## The plate takes its own minimum height whatever it is asked: the bar reads what it got.
	chip.plate.size = Vector2(44.0, 18.0)
	chip._fit_bar()
	## (The Poster chip leans its ends: the bar keeps inside both of them.)
	var flat: float = chip.plate.size.x - 2.0 * chip._lean()
	check(flat < chip.plate.size.x and is_equal_approx(chip._bar.custom_minimum_size.x, flat) and chip._bar.size_flags_horizontal == Control.SIZE_SHRINK_CENTER, "a chip's turns bar spans the capsule's flat top and centres on it: %.1f of %s" % [chip._bar.custom_minimum_size.x, str(chip.plate.size)])
	check(chip._value.visible and chip.plate_title() == "Poison", "a numbered chip shows its number and its plate is titled plainly")
	chip.free()
	## A party's chips are marks alone, the number moving to the plate's title.
	var mark: EffectChips.Chip = EffectChips.Chip.new(poison, 13, false, true)
	check(not mark._value.visible and mark.plate_title() == "Poison · 3", "a marks-only chip hides its number and says it on the plate: %s" % mark.plate_title())
	mark.free()
	var row: EffectChips.Row = EffectChips.Row.new(18)
	row.show_effects([poison])
	row.set_look(13.0, true)
	check(row._chips.is_empty() and row.marks_only and is_equal_approx(row.edge, 13.0), "a row shown another way lets go of its chips to build them again")
	row.show_effects([poison])
	check(row._chips.size() == 1 and (row._chips["poison"] as EffectChips.Chip).marks_only, "and builds them as marks alone")
	row.free()
	## The Combo Breaker chip for the rule since November 5: it broke free and acted.
	var broken: Array = EffectChips._statuses({"combo_breaker": 2}, true)
	check(broken.size() == 1 and str(broken[0].text).contains("broke free") and str(broken[0].text).ends_with("for 2 more turns."), "Combo Breaker at 2: %s" % str(broken[0].text))
	broken = EffectChips._statuses({"combo_breaker": 1}, true)
	check(broken.size() == 1 and str(broken[0].text).ends_with("cannot land on it this turn."), "Combo Breaker at 1 holds through this turn: %s" % str(broken[0].text))

# --- the ledger ----------------------------------------------------------------------------------

func _ledger() -> void:
	var panel: Control = Ledger.new()
	viewport.add_child(panel)
	var f: Dictionary = fight(["CAVE_TICK", "THE_HOLLOW_CROWN"])
	var tick: Dictionary = f.state.enemies[0]
	panel.show_foe(tick, f.state, "target", "")
	await process_frame
	await process_frame
	var named: Array = Look.distinct(tick).map(func(e: Dictionary) -> String: return str(e.move))
	check(panel.visible and panel.rows().keys() == named, "the ledger has a row for every move on the creature's faces, in die order: %s" % str(panel.rows().keys()))
	for name in named:
		check(pips_in(panel.row_for(name)) == faces_of(tick, name), "%s's pips are one dot a face (%d)" % [name, faces_of(tick, name)])
	check(str(panel._who.text) == "YOUR TARGET" and str(panel._name.text) == "CAVE TICK" and str(panel._dice_words.text) == Look.dice_words(tick) and str(panel._dice_words.text).begins_with("d6"), "the ledger says whose it is, its name and its dice (as written, the Poster head's 'd6 · 6 faces')")
	## Its block is a chip straddling the panel's top edge at the right, as on its tag: no row of
	## its own, and no foot line under the rows.
	tick.block = 7
	panel.show_foe(tick, f.state, "target", "")
	await process_frame
	await process_frame
	var chip: Control = panel._block
	check(chip.visible and str(panel._block_label.text) == "7", "the ledger's block is a chip: %s" % str(panel._block_label.text))
	check(chip.global_position.y < panel.global_position.y and chip.global_position.y + chip.size.y > panel.global_position.y, "the block chip straddles the ledger's top edge: chip %s, panel %s" % [str(chip.get_global_rect()), str(panel.get_global_rect())])
	check(is_equal_approx(chip.global_position.x + chip.size.x, panel.global_position.x + panel.size.x - 10.0), "the block chip stands at the ledger's right: chip %s, panel %s" % [str(chip.get_global_rect()), str(panel.get_global_rect())])
	check(panel.find_children("*", "Label", true, false).all(func(l: Label) -> bool: return not str(l.text).contains("turn its die over")), "the ledger has no foot line about the die")
	tick.block = 0
	panel.show_foe(tick, f.state, "target", "")
	check(not chip.visible, "no block, no chip")
	panel.set_lit("Latch")
	var lit_style: StyleBoxFlat = panel.row_for("Latch").get_theme_stylebox("panel")
	var dark_style: StyleBoxFlat = panel.row_for("Bite").get_theme_stylebox("panel")
	check(lit_style.bg_color.a > 0.05 and dark_style.bg_color.a < 0.01, "the face that landed is lit in the ledger, the others are not")
	check(lit_style.border_color == Look.ink("meddle") and dark_style.border_color == Look.ink("attack"), "a row's rule is its kind's ink")
	panel.show_foe(tick, f.state, "acting", "Bite")
	check(str(panel._who.text) == "ACTING" and panel.lit == "Bite", "an acting creature's ledger says so and keeps the landed face lit")
	panel.show_foe(tick, f.state, "looking", "")
	check(str(panel._who.text) == "LOOKING AT" and panel.lit.is_empty(), "the creature under the pointer is read as looked at")
	## A Warden: its traits and the moves on no face yet.
	var crown: Dictionary = f.state.enemies[1]
	panel.show_foe(crown, f.state, "target", "")
	await process_frame
	await process_frame
	check(panel.rows().has("Topple") and panel.rows().has("Summon"), "moves no face carries yet are listed, with when they come")
	check(Look.traits(crown).any(func(c: Dictionary) -> bool: return str(c.title) == "Sturdy"), "the Crown's Sturdy is one of its traits")
	check(Look.meaning("Sturdy", crown).contains("25%") and Look.meaning("Acid Armor", {"key": "SPORE_SLIME", "traits": {}}).contains("Poison"), "a keyword's meaning reads the creature's own number")
	for word in ["Marked", "Poison", "Burn", "Curse", "Dulled", "Festering", "Strength", "Stunned", "Drink", "Breaks", "Acid Armor", "Sturdy", "Steadfast", "Waterlogged"]:
		check(not Look.meaning(word).is_empty(), "the keyword %s is explained on hover" % word)
	var rtl := RichTextLabel.new()
	viewport.add_child(rtl)
	Look.write(rtl, "2 Marked and 3 damage, then Poison")
	check(rtl.get_parsed_text() == "2 Marked and 3 damage, then Poison", "keyword text keeps its words as written")
	rtl.free()
	## Every creature reads on one page: the ledger never stands taller than the room keeps for it.
	for key in DeepContent.section("creatures"):
		var foe: Dictionary = DeepCreatures.make(str(key), "ledger_" + str(key), 20, 4)
		DeepCreatures.prepare(foe)
		panel.max_height = 450.0
		panel.show_foe(foe, {}, "target", "")
		await process_frame
		await process_frame
		## Read a die at a time, its rows are that die's.
		var on_faces: int = Look.groups(foe)[panel.page].moves.size() if panel.paged else Look.distinct(foe).size()
		var expected: int = on_faces + Look.matches(foe).size() + Look.extras(foe).size()
		check(panel.rows().size() == expected, "%s's ledger has a row for each face move, match and called move (%d, got %d)" % [str(key), expected, panel.rows().size()])
		check(panel.size.y < 460.0 and panel.size.x < 550.0, "%s's ledger leaves room for the fight: %s" % [str(key), str(panel.size)])
	var wyrm: Dictionary = DeepCreatures.make("THE_KILN_WYRM", "wyrm", 20, 4)
	panel.max_height = 600.0
	panel.show_foe(wyrm, {}, "target", "")
	check(Look.groups(wyrm).size() == 3 and panel.dense and not panel.paged and panel.rows().size() == 10, "a Warden with three dice and ten moves reads one line a move where the room holds them")
	panel.max_height = 380.0
	panel.show_foe(wyrm, {}, "target", "")
	check(panel.paged and panel.rows().size() == Look.groups(wyrm)[0].moves.size(), "where it does not, it is read a die at a time")
	var breath: String = str(Look.groups(wyrm)[1].moves[0].move)
	panel.set_lit(breath)
	check(panel.page == 1 and panel.rows().has(breath) and panel.lit == breath, "the face that lands turns the ledger to its die")
	panel.max_height = 450.0
	var choir: Dictionary = DeepCreatures.make("THE_DROWNED_CHOIR", "choir", 1, 1)
	check(Look.groups(choir).size() == 1 and int(Look.groups(choir)[0].count) == 3 and Look.dice_words(choir) == "d6 ×3 · 18 faces", "dice written alike are listed once, with how many: %s" % Look.dice_words(choir))
	panel.free()

# --- the phone (the phone pass, December 3, 2026; build/mobile_pass F1-F3, L1-L4) ---------------

func _phone() -> void:
	## The phone's ledger and tags, built with the phone form switched on for this part alone.
	DeepUi.phone = true
	var panel: Control = Ledger.new()
	viewport.add_child(panel)
	## Every creature in one list: a row a move, every die at once, no pages and no die tabs; in
	## two columns where one would stand taller than the room over a phone's dock.
	var room: float = DeepUi.pt(230)
	for key in DeepContent.section("creatures"):
		var foe: Dictionary = DeepCreatures.make(str(key), "phone_" + str(key), 20, 4)
		DeepCreatures.prepare(foe)
		panel.max_height = room
		panel.show_foe(foe, {}, "target", "")
		await process_frame
		await process_frame
		var face_rows: int = 0
		for group in Look.groups(foe):
			face_rows += group.moves.size()
		var expected: int = face_rows + Look.matches(foe).size() + Look.extras(foe).size()
		var rows: Array = panel.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n.has_meta("phone_row"))
		check(rows.size() == expected and not panel.paged, "%s's phone ledger lists every move of every die at once (%d rows, got %d)" % [str(key), expected, rows.size()])
		check(panel.find_children("*", "Button", true, false).all(func(b: Button) -> bool: return b.name == "Fold"), "%s's phone ledger has no page or die keys, only its fold tab" % str(key))
		check(rows.all(func(r: Control) -> bool: return r.size.y <= DeepUi.pt(20)), "%s's moves stand one line each (about 18 points)" % str(key))
		var headers: int = panel.find_children("*", "Label", true, false).filter(func(n: Node) -> bool: return n.has_meta("die_header")).size()
		check(headers == (Look.groups(foe).size() if Look.groups(foe).size() > 1 else 0), "%s's dice are thin headers in the list (%d)" % [str(key), headers])
		check(panel.size.y <= room + DeepUi.pt(4), "%s's phone ledger stands inside the room (%.0f of %.0f)" % [str(key), panel.size.y, room])
		check(panel.size.x <= DeepUi.pt(Ledger.PHONE_WIDE) + 1.0 and (panel.two_columns or panel.size.x <= DeepUi.pt(Ledger.PHONE_NAMED) + 1.0), "%s's phone ledger is one column, or two at %d points (%s)" % [str(key), int(Ledger.PHONE_WIDE), str(panel.size / DeepUi.PT)])
	## The slimmer head: no "Your target" line; the name and the health on one line; the die a chip.
	var f: Dictionary = fight(["PIT_MOLE"])
	var mole: Dictionary = f.state.enemies[0]
	panel.max_height = room
	panel.show_foe(mole, f.state, "target", "")
	await process_frame
	await process_frame
	check(not panel._who.is_visible_in_tree() and str(panel._ph_hp.text) == "%d / %d" % [int(mole.hp), int(mole.max_hp)] and str(panel._die_chip_label.text) == Ledger.die_chip_words(mole) and str(panel._die_chip_label.text).begins_with("d"), "the phone's ledger head is its name, health and die chip on one line: %s, %s" % [str(panel._ph_hp.text), str(panel._die_chip_label.text)])
	check(is_equal_approx(panel._head.size.y, DeepUi.pt(28)), "the head is 28 points tall (%.0f)" % panel._head.size.y)
	## A move says its number after its name, or a short tag for what is not a number.
	var undertow: Dictionary = DeepCreatures.make("THE_UNDERTOW", "phone_undertow", 20, 4)
	var drag: Dictionary = Look.move_of(undertow, "Drag Under")
	check(not drag.is_empty() and Ledger.tag_parts(undertow, drag).words.has("Stun"), "Drag Under's tag says Stun: %s" % str(Ledger.tag_parts(undertow, drag)))
	var pound: Dictionary = Look.move_of(mole, str(Look.distinct(mole)[0].move))
	check(not str(Ledger.tag_parts(mole, pound).number).is_empty(), "a blow's row says its number: %s" % str(Ledger.tag_parts(mole, pound)))
	## The fold tab (L4): the ledger folds to a 28 point spine, its name and bar, and opens again.
	panel.set_folded(true)
	await process_frame
	await process_frame
	check(panel.folded and not panel._body.visible and panel._spine.visible and not panel._ph_hp.visible and panel.size.y <= DeepUi.pt(29), "folded, the ledger is a 28 point spine with its name and bar (%.0f)" % panel.size.y)
	panel.set_folded(false)
	await process_frame
	check(not panel.folded and panel._body.visible and panel.size.y > DeepUi.pt(40), "opened, the list is back")
	panel.free()
	## The slim tag (F2): name, health, bar and a block pill, no move chips; the target is a lit
	## edge, and while the ledger reads it, its bar alone (F3).
	var tag: Control = Tag.new()
	viewport.add_child(tag)
	mole.block = 5
	tag.update(mole, f.state, false, 0)
	await process_frame
	await process_frame
	check(tag.pill_count() == 0 and tag._block.visible and tag._block.get_parent() == tag._head, "the phone's tag has no move chips; its block is a pill on its line")
	check(tag.size.y <= DeepUi.pt(30), "the phone's tag is about 24 points tall (%.0f)" % (tag.size.y / DeepUi.PT))
	tag.update(mole, f.state, true, 0)
	check(not tag._flag.visible and tag._plate.ring.a > 0.5, "the phone's target wears a lit edge, not the coral head")
	tag.set_bar_only(true)
	await process_frame
	check(tag.is_bar_only() and not tag._head.visible and tag.size.y <= DeepUi.pt(12), "while the ledger reads the target its tag is its bar alone (%.0f)" % (tag.size.y / DeepUi.PT))
	check(tag._has_point(Vector2(tag.size.x * 0.5, -DeepUi.pt(6))), "the bar still takes a finger's least")
	## A finger targets on the lift of a tap, not on the press, and a hold only reads (December 5,
	## 2026: the press shrank the new target under the finger, its lift was lost, and the press grew
	## into a hold whose window took the next tap).
	tag.set_bar_only(false)
	var taps: Array = [0]
	tag.pressed.connect(func() -> void: taps[0] += 1)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = tag.size * 0.5
	var up: InputEventMouseButton = down.duplicate()
	up.pressed = false
	tag._on_input(down)
	check(taps[0] == 0, "the phone's tag does not target on the finger's press")
	tag._on_input(up)
	check(taps[0] == 1, "the phone's tag targets on the lift of a tap")
	tag._on_input(down)
	tag.set_meta("tip_held", true)
	tag._on_input(up)
	check(taps[0] == 1, "a hold on the phone's tag only reads it: its lift does not target")
	tag.set_meta("tip_held", false)
	tag._on_input(down)
	tag.set_bar_only(true)
	tag._on_input(up)
	check(taps[0] == 1 and not tag._finger_down, "a press whose head hides under the finger is over")
	tag.free()
	## A Warden's is the boss bar (F1): no pointer, no tag over its head.
	var boss: Control = Tag.new()
	viewport.add_child(boss)
	var hall: Dictionary = fight(["THE_HOLLOW_CROWN"])
	var crown: Dictionary = hall.state.enemies[0]
	crown.warden = true
	boss.set_boss_width(DeepUi.pt(700))
	boss.update(crown, hall.state, true, 0)
	await process_frame
	check(boss.boss_bar and not boss._plate.pointer_on and boss.size.x >= DeepUi.pt(700) - 1.0, "a Warden on the phone is a boss bar as wide as it is given, worn by no creature")
	boss.set_bar_only(true)
	check(not boss.is_bar_only(), "the boss bar never shrinks to its bar")
	boss.free()
	DeepUi.phone = false

# --- the tags ------------------------------------------------------------------------------------

func _phases() -> void:
	## A boss that gets back up (November 18, 2026): a pip a phase on its tag once it has been
	## watched rising, the name of the phase it is on, and what it is while it is down.
	var f: Dictionary = fight(["THE_DRILL"])
	var drill: Dictionary = f.state.enemies[0]
	var tag: Control = Tag.new()
	viewport.add_child(tag)
	tag.update(drill, f.state, false, 0)
	await process_frame
	check(int(drill.bars) == 2 and not tag._pips.visible and not tag._phase.visible, "a boss nobody has watched get up shows no pips")
	check(not Look.traits(drill).any(func(c: Dictionary) -> bool: return str(c.key).begins_with("trait_bars")), "and its ledger says nothing of its phases")
	drill.bars_shown = true
	tag.update(drill, f.state, false, 0)
	check(tag._pips.visible and tag._pips.bars == 2 and tag._pips.bar == 1 and not tag._pips.fallen, "once it has been seen rising: a pip a phase")
	var known: Array = Look.traits(drill).filter(func(c: Dictionary) -> bool: return str(c.key).begins_with("trait_bars"))
	check(known.size() == 1 and str(known[0].title) == "Phase 1 of 2" and str(known[0].text).contains("Redline") and str(known[0].text).contains("Gains Molten"), "and the ledger says which phase it is on and what the next gives: %s" % str(known))
	drill.block = 0
	drill.statuses.erase("ward")
	DeepBattle._damage(f.state, f.state.players[0], drill, 999999, f.rng.dice)
	tag.update(drill, f.state, false, 0)
	check(tag._pips.fallen and tag.chips()._chips.has("fallen"), "down on its last point: the pip cracks and a chip says it cannot die this turn: %s" % str(tag.chips()._chips.keys()))
	DeepBattle._rise(f.state, drill, f.rng.creatures, false)
	tag.update(drill, f.state, false, 0)
	await process_frame
	check(tag._pips.bar == 2 and not tag._pips.fallen and tag._phase.visible and str(tag._phase.text) == "REDLINE", "risen: the second pip, and the phase's name by its own")
	check(tag.chips()._chips.has("trait_molten") and not tag.chips()._chips.has("fallen"), "what it took is a chip on the tag: %s" % str(tag.chips()._chips.keys()))
	check(tag.size.x >= tag._name.get_minimum_size().x + tag._phase.get_minimum_size().x + tag._pips.custom_minimum_size.x, "and the tag is wide enough for all of it")
	check(str(tag._name.text) == str(drill.name) and str(tag._name.text) == "The Drill", "its name is never cut short, and reads as written (the Poster tag's name is not in capitals)")
	tag.queue_free()

func _block_drops() -> void:
	## N3 (the owner, December 6, 2026): a blow that goes into a creature's Block says so in Block's
	## blue where the damage number would have stood ("−14 Block"), beside the health's number when
	## part of it got through, and the Block chips on the tag and the ledger flash as it drops.
	var Screen: GDScript = load("res://view/battle/battle_screen.gd")
	var all_in: Array = Screen.hit_numbers({"hp_loss": 0, "absorbed": 14})
	check(all_in.size() == 1 and str(all_in[0].text) == "−14 Block" and bool(all_in[0].block) and not bool(all_in[0].get("beside", false)), "a blow Block took whole says −14 Block in the damage number's place: %s" % str(all_in))
	var part: Array = Screen.hit_numbers({"hp_loss": 6, "absorbed": 14})
	check(part.size() == 2 and str(part[0].text) == "−6" and not bool(part[0].block) and str(part[1].text) == "−14 Block" and bool(part[1].block) and bool(part[1].beside), "a blow that breaks through says what its health lost, and what Block took beside it: %s" % str(part))
	check(int(all_in[0].get("size", 0)) == int(Screen.hit_numbers({"hp_loss": 14}).front().get("size", -1)), "Block's number alone is as big as the damage number would have been")
	var plain: Array = Screen.hit_numbers({"hp_loss": 9})
	check(plain.size() == 1 and str(plain[0].text) == "−9" and not bool(plain[0].block), "a blow with no Block in the way is its number alone: %s" % str(plain))
	check(str(Screen.hit_numbers({"hp_loss": 0, "absorbed": 3, "mirrored": {}})[0].text) == "Mirrored", "a mirrored blow says so")
	## The tag's chip: a drop is seen, a rise or the same number is not.
	var f: Dictionary = fight(["CAVE_TICK", "MAGPIE"])
	var tick: Dictionary = f.state.enemies[0]
	var tag: Control = Tag.new()
	viewport.add_child(tag)
	tick.block = 20
	tag.update(tick, f.state, true, 0)
	check(tag.block_dropped == 0 and tag._block.visible, "a tag first shown with Block flashes nothing")
	tick.block = 6
	tag.update(tick, f.state, true, 0)
	check(tag.block_dropped == 14 and tag._block.visible and str(tag._block_label.text) == "6", "Block dropping 20 to 6 is a drop of 14 on the tag, its chip saying 6 (%d)" % tag.block_dropped)
	tick.block = 9
	tag.update(tick, f.state, true, 0)
	check(tag.block_dropped == 14, "Block growing is no drop")
	tick.block = 0
	tag.update(tick, f.state, true, 0)
	check(tag.block_dropped == 9 and not tag._block.visible, "Block broken to nothing drops the rest and the chip goes at once (%d)" % tag.block_dropped)
	tag.free()
	## The ledger's chip, for the same creature only.
	var panel: Control = Ledger.new()
	viewport.add_child(panel)
	tick.block = 12
	panel.show_foe(tick, f.state, "target", "")
	tick.block = 5
	panel.show_foe(tick, f.state, "target", "")
	check(panel.block_dropped == 7, "the ledger sees the same creature's Block drop 12 to 5 (%d)" % panel.block_dropped)
	var magpie: Dictionary = f.state.enemies[1]
	magpie.block = 0
	panel.show_foe(magpie, f.state, "target", "")
	check(panel.block_dropped == 7, "turning the ledger to another creature with less Block is no drop")
	panel.free()
	await process_frame

func _tags() -> void:
	var f: Dictionary = fight(["CAVE_TICK", "THE_HOLLOW_CROWN", "THE_DROWNED_CHOIR"])
	var tick: Dictionary = f.state.enemies[0]
	var tag: Control = Tag.new()
	viewport.add_child(tag)
	tick.statuses["poison"] = 3
	tick.block = 5
	tag.update(tick, f.state, true, 0)
	await process_frame
	var faces: Array = Look.distinct(tick)
	check(tag.pill_count() == faces.size() and tag.dice_count() == DeepCreatures.effective_dice(tick).size(), "the tag has a pill a face move and its dice standing in it")
	var bite: Control = tag.pill_of("Bite")
	var said: Array = bite.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(said == [Look.number(tick, Look.move_of(tick, "Bite"))], "in a crowd of three a pill is the move's mark and its number, nothing more: %s" % str(said))
	## The Poster tag (November 27, 2026): with two in the room its chips say the moves' names
	## too, while the row stays inside NAMED_ROW; the target wears its coral head.
	var pair: Dictionary = fight(["CAVE_TICK", "MAGPIE"])
	var duo: Control = Tag.new()
	viewport.add_child(duo)
	duo.update(pair.state.enemies[1], pair.state, true, 0)
	await process_frame
	var peck: Control = duo.pill_of("Peck")
	var peck_words: Array = peck.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) if peck != null else []
	check(peck_words == ["Peck " + Look.number(pair.state.enemies[1], Look.move_of(pair.state.enemies[1], "Peck"))] and duo._pills.get_combined_minimum_size().x <= Tag.NAMED_ROW + 1.0, "with two in the room a chip says the move's name and number: %s" % str(peck_words))
	check(duo._flag.visible and duo._flag_label.text.to_upper() == "YOUR TARGET" and str(duo._hp.text) == "%d / %d" % [int(pair.state.enemies[1].hp), int(pair.state.enemies[1].max_hp)], "the target wears its coral head, its health a number beside its name")
	duo.free()
	check(tag._block.visible and str(tag._block_label.text) == "5", "its block is a chip on the tag's corner")
	var chip_keys: Array = tag.chips()._chips.keys()
	check(chip_keys.has("poison") and not chip_keys.has("block"), "its statuses hang under it as chips; its block is not one of them: %s" % str(chip_keys))
	var row: Control = tag.chips()
	check(row.position.y >= tag.size.y and row.position.y + tag.chips_height() <= tag.standing_height() + 0.5, "a row of chips hangs in the room kept under the tag: %s, standing %.0f" % [str(row.get_rect()), tag.standing_height()])
	check(is_equal_approx(tag.standing_height(), tag.size.y + Tag.CHIP_ROOM), "what lands on it never changes how much room the tag takes, so it does not move")
	var poison_chip: Control = row.chip_for("poison")
	check(poison_chip != null and poison_chip.get_child(0) is EffectChips.TurnBar, "a creature's chip wears its turns over it")
	check(tag.is_targeted(), "the target's tag is lit")
	check(tag.size.x >= Tag.MIN_WIDTH and tag.size.y > 30.0, "the tag is at least its narrowest")
	## A Warden's tag: wider, its pills named, in one row.
	var crown: Dictionary = f.state.enemies[1]
	var big: Control = Tag.new()
	viewport.add_child(big)
	big.update(crown, f.state, false, 0)
	await process_frame
	var crush: Control = big.pill_of("Crush")
	var crush_words: String = " ".join(crush.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	check(big.size.x >= Tag.WARDEN_WIDTH and crush_words.contains("Crush"), "a Warden's tag is wide and its pills say their names: '%s'" % crush_words)
	var rows: Dictionary = {}
	for pill in big._pills.get_children():
		rows[roundi((pill as Control).position.y)] = true
	check(rows.size() == 1, "a Warden's pills stand in one row")
	## A pinned trait is a chip while it lasts; what the creature always is is not.
	crown.traits["gift_rerolls"] = true
	crown.pinned = {"gift_rerolls": true}
	big.update(crown, f.state, false, 0)
	var crown_chips: Array = big.chips()._chips.keys()
	## Since November 18, 2026 a named trait (Sturdy, Molten, Jagged, ...) is a chip on the tag as
	## well: the Rift rolls them, a boss takes them as it rises, and the body wears them.
	check(crown_chips.has("pinned_gift_rerolls") and crown_chips.has("trait_sturdy"), "a pinned Lantern is a chip, and so is a named trait: %s" % str(crown_chips))
	var assayer: Dictionary = DeepCreatures.make("THE_ASSAYER", "e7", 1, 1, {})
	DeepCreatures.prepare(assayer)
	big.update(assayer, f.state, false, 0)
	check(not big.chips()._chips.keys().any(func(k: Variant) -> bool: return str(k).begins_with("trait_")), "what else a creature always is (the Assayer's carat cap) stays in the ledger: %s" % str(big.chips()._chips.keys()))
	big.update(crown, f.state, false, 0)
	crown.traits.erase("gift_rerolls")
	crown.pinned = {}
	big.update(crown, f.state, false, 0)
	check(not big.chips()._chips.has("pinned_gift_rerolls"), "the pinned chip goes as it wears off")
	## The Choir: three dice, and the match its faces make together.
	var choir: Dictionary = f.state.enemies[2]
	var three: Control = Tag.new()
	viewport.add_child(three)
	three.update(choir, f.state, false, 0)
	await process_frame
	check(three.dice_count() == 3 and three.pill_of("Requiem Chorus") != null, "three dice stand in the Choir's tag, and its Requiem Chorus is a pill")
	var spots: Array = Tag.dice_spots(3, 70.0)
	check(Tag.dice_inset(spots) >= Tag.INSET and spots.size() == 3, "three dice fit the tag's inset")
	## Several dice stand nearly as big as one, overlapped, none further out than the screen keeps clear.
	var one: float = float(Tag.dice_spots(1, 70.0)[0][1])
	for count in range(2, 7):
		var stack: Array = Tag.dice_spots(count, 70.0)
		check(float(stack[0][1]) >= one * 0.75 and (stack[stack.size() - 1][0] as Vector2).x >= -float(load("res://view/battle/battle_screen.gd").TAG_REACH), "%d dice stand at least three quarters as big as one (%d px against %d), within the tag's reach" % [count, int(stack[0][1]), int(one)])
	## A die thrown from behind the stack swaps round to the front.
	check(three.place_of(0) == 0 and three.place_of(2) == 2, "the first die stands at the front of the stack")
	var choir_roll: Dictionary = DeepDice.roll_one(choir.dice[2], f.rng.creatures)
	choir_roll.turn_tag = 1
	three.roll({"unit": str(choir.id), "die": choir.dice[2], "roll": choir_roll, "roll_index": 2, "duration": 0.75})
	check(three.place_of(2) == 0 and three.place_of(0) == 2 and three.place_of(1) == 1, "the thrown third die swaps to the front, the first goes back to its place")
	check(three._dice.get_child(three._dice.get_child_count() - 1) == three.die_mark(2), "the thrown die is drawn over the others")
	three.settle()
	three.update(choir, f.state, false, 0)
	check(three.place_of(2) == 0, "the stack keeps its order as the tag is shown again")
	## The throw: the die grows, lands, and its face is a pill over it.
	var roll: Dictionary = DeepDice.roll_one(tick.dice[0], f.rng.creatures)
	var landed: Dictionary = tick.dice[0].faces[int(roll.face)]
	roll.move = str(landed.move)
	roll.mark = str(landed.mark)
	roll.move_kind = str(landed.move_kind)
	roll.turn_tag = 1
	## The solid is rendered at the size it is shown (its place times FRAME, in physical pixels,
	## one to one here), and GROW times larger for the throw (November 5).
	var rest_edge: float = float(tag._holders[0].edge)
	var rest_view: Control = tag.die_view(0)
	## Smoothed by drawing it at twice the size, not by multisampling (T1, December 6, 2026).
	check(is_equal_approx(rest_view.size.x, roundf(rest_edge * Tag.FRAME)) and is_equal_approx(rest_view.scale.x * rest_view.size.x, rest_edge * Tag.FRAME) and not "msaa" in rest_view and is_equal_approx(rest_view.SUPERSAMPLE, 2.0), "at rest the die is rendered at the size it is drawn, supersampled: %s at %.2f" % [str(rest_view.size), rest_view.scale.x])
	check(is_equal_approx(rest_view.position.x + rest_view.pivot_offset.x, rest_edge) and is_equal_approx(rest_view.position.y + rest_view.pivot_offset.y, rest_edge * 0.5), "the die grows about its place's right edge, half way down")
	tag.roll({"unit": str(tick.id), "die": tick.dice[0], "roll": roll, "roll_index": 0, "duration": 0.75})
	check(tag.grown(0) and tag.rolling() == 0, "the thrown die grows on the tag")
	check(is_equal_approx(rest_view.size.x, roundf(rest_edge * Tag.FRAME * Tag.GROW)) and is_equal_approx(rest_view.scale.x * rest_view.size.x, rest_edge * Tag.FRAME * Tag.GROW), "thrown, it is rendered again at its grown size: %s at %.2f" % [str(rest_view.size), rest_view.scale.x])
	check(tag.result_words().begins_with(str(landed.move)), "what it landed on is a pill over the die: '%s'" % tag.result_words())
	check(tag._result.position.y < 0.0, "the result pill stands over the die, above the tag, not over the creature's head")
	tag.settle()
	check(not tag.grown(0) and tag.result_words().is_empty(), "the die goes back into the tag as the action ends")
	check(is_equal_approx(rest_view.size.x, roundf(rest_edge * Tag.FRAME)), "and is rendered at its resting size again")
	## A blow of a quarter of its health or more is an impact: the tag tells the screen the
	## share (its own hold and blink need a screen; its bar snaps with none).
	var shares: Array = []
	tag.struck.connect(func(share: float) -> void: shares.append(share))
	tick.hp = int(tick.max_hp) / 2
	tag.update(tick, f.state, true, 0)
	check(shares.size() == 1 and absf(float(shares[0]) - 0.5) < 0.01 and absf(tag._bar.shown() - 0.5) < 0.01, "half its health in one blow is an impact of 0.5: %s" % str(shares))
	tick.hp = int(tick.max_hp) / 2 - int(tick.max_hp) / 10
	tag.update(tick, f.state, true, 0)
	tick.hp = int(tick.max_hp)
	tag.update(tick, f.state, true, 0)
	check(shares.size() == 1, "a tenth is no impact, and healing never is: %s" % str(shares))
	check(Tag.IMPACT_SHARE == 0.25 and Tag.HEAVY_SHARE == 0.5 and Tag.HealthBar.HOLD > 0.1 and Tag.HealthBar.EASE >= 0.3, "the impact thresholds and the bar's beat are as the owner asked")
	## The blow's mark is shaped by the move that landed it.
	var Slash = load("res://view/battle/battle_screen.gd").Slash
	check(Slash.shape_of("bite") == "bite" and Slash.shape_of("peck") == "bite" and Slash.shape_of("spit") == "sting" and Slash.shape_of("drill") == "sting" and Slash.shape_of("slam") == "slam" and Slash.shape_of("cast") == "bolt" and Slash.shape_of("breath") == "bolt" and Slash.shape_of("claw") == "claw" and Slash.shape_of("") == "claw" and Slash.shape_of("rally") == "claw", "a bite is two jaws, a spit a sting, a slam a smear, a cast a crack of light, the rest claws")
	tag.free()
	big.free()
	three.free()

# --- the screen ----------------------------------------------------------------------------------

func _screen() -> void:
	var f: Dictionary = fight(["CAVE_TICK", "QUARTZ_GOLEM"], 2)
	var party_state: Dictionary = f.state
	var battle: Control = screen_for(f)
	await process_frame
	var aim: String = str(party_state.players[0].target)
	var other: String = "e1" if aim != "e1" else "e0"
	check(battle._plates.size() == 2 and battle._plates.values().all(func(p: Variant) -> bool: return p is Tag), "every creature has its tag")
	## In a party the tabs are wider and their chips a size under the reader's own, numbered
	## like them (November 16, 2026: marks alone were too small to read and said no numbers).
	var SeatTab = load("res://view/battle/battle_screen.gd").SeatTab
	check(is_equal_approx(battle._my_tab.face.custom_minimum_size.x, SeatTab.PARTY_WIDTH) and not battle._my_tab.chips.marks_only and is_equal_approx(battle._my_tab.chips.edge, SeatTab.PARTY_CHIP_EDGE), "a party's tabs are wide and their chips numbered")
	check(SeatTab.PARTY_CHIP_EDGE >= 16.0 and SeatTab.CHIP_EDGE > SeatTab.PARTY_CHIP_EDGE, "a party's chips are readable (%.0f px) and the lone reader's larger (%.0f px)" % [SeatTab.PARTY_CHIP_EDGE, SeatTab.CHIP_EDGE])
	check(battle._enemy_panel != null and battle._enemy_panel.visible and battle._enemy_panel.enemy_id == aim and battle._enemy_panel.who == "target", "the ledger reads the target")
	battle._hover_creature(other)
	check(battle._enemy_panel.enemy_id == other and battle._enemy_panel.who == "looking", "pointing at another creature hands the ledger to it")
	check(battle._plates[other]._hover and not battle._plates[aim]._hover, "the creature under the pointer has its tag edged")
	check(str(party_state.players[0].target) == aim, "pointing leaves the attack target alone")
	battle._hover_creature("")
	check(battle._enemy_panel.enemy_id == aim and battle._enemy_panel.who == "target", "the ledger goes back to the target when the pointer leaves")
	## The ledger stands on the side of the room away from the creature it reads.
	check(battle._ledger_right("e0") and not battle._ledger_right("e1"), "the ledger stands opposite the creature it reads")
	## Acting.
	party_state.enemies[0].acting = true
	party_state.phase = "resolving"
	battle.show_state(party_state, 1)
	await process_frame
	check(battle._plates["e0"].is_acting() and not battle._plates["e1"].is_acting() and battle._plates["e1"].modulate.a < 1.0, "the acting creature's tag is lit and the others step back")
	check(battle._enemy_panel.enemy_id == "e0" and battle._enemy_panel.who == "acting", "the ledger reads the creature acting")
	check(not battle._plates["e0"].get_global_rect().intersects(battle._my_tab.face.get_global_rect()), "the acting tag leaves the party's tabs visible")
	party_state.enemies[0].acting = false
	party_state.phase = "planning"
	battle.show_state(party_state, 1)
	## A real throw, played as the run plays it.
	var lit: Array = []
	var shut: Array = []
	var events: Array = play(battle, f, func(event: Dictionary) -> void:
		if str(event.kind) == "enemy_roll" and str(event.unit) == "e0":
			lit.append([str(event.roll.get("move", "")), battle._lit_move, battle._plates["e0"].grown(int(event.roll_index)), battle._plates["e0"].result_words(), battle._enemy_panel.lit])
		if str(event.kind) == "enemy_end" and str(event.unit) == "e0":
			shut.append([battle._enemy_roll_id, battle._plates["e0"].grown(0), battle._plates["e0"].result_words()]))
	check(not lit.is_empty() and lit.all(func(l: Array) -> bool: return str(l[0]) == str(l[1]) and bool(l[2]) and str(l[3]).begins_with(str(l[0]))), "each throw grows the die on the tag, says its face over it and lights it in the ledger: %s" % str(lit))
	check(not shut.is_empty() and shut.all(func(s: Array) -> bool: return str(s[0]).is_empty() and not bool(s[1]) and str(s[2]).is_empty()), "the die goes back as the action ends: %s" % str(shut))
	check(events.any(func(e: Dictionary) -> bool: return str(e.kind) == "enemy_move"), "the creatures acted")
	## Right-click in a party planning its turn: the party's pings first (X4, December 15, 2026),
	## their "Look closer" the die window; once the turn resolves, the die window at once.
	var pinged: bool = str(battle.state.get("phase", "")) == "planning" and battle._ping_view().offer("e0")
	check(not pinged or battle._ping_view()._menu != null, "in a party planning its turn a right-click offers the pings")
	battle._ping_view().close_menu()
	battle._inspect_creature("e0", "", true)
	await process_frame
	var window: Control = battle._die_window
	var first: Array = Look.face_dice(party_state.enemies[0])[0].moves
	check(window != null and is_instance_valid(window) and window.rows() >= first.size(), "right-click opens the creature's die beside a row for each of its faces")
	check(window != null and window.die_view().interactive, "the die in the window turns by hand")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	window._input(esc)
	await process_frame
	check(battle._die_window == null, "Esc closes the die window")
	## The Creature Tells marks on the dock (October 27, 2026), and who did it named on them.
	party_state = fight(["CAVE_TICK", "CLOUDER"], 2).state
	battle.show_state(party_state, 1)
	await process_frame
	var hero: Dictionary = party_state.players[0]
	hero.clouded = [0]
	hero.fog = [{"socket": 0, "by": "e1"}]
	hero.buried = [2]
	hero.rubble = [2]
	party_state.enemies[0].statuses.poison = 3
	party_state.enemies[0].statuses.curse = 1
	var locked_roll: Dictionary = hero.hand[0]
	locked_roll.lock_next = true
	var sitting_out: Dictionary = hero.hand[hero.hand.size() - 1]
	hero.hand.remove_at(hero.hand.size() - 1)
	hero.gripped = {str(sitting_out.die_id): "e1"}
	var inspection_stone: Dictionary = hero.rail[1]
	hero.rail[1] = null
	party_state.enemies[1].held_gems = [{"unit": "p", "socket": 1, "stone": inspection_stone}]
	battle.show_state(party_state, 1)
	await process_frame
	await process_frame
	var fogged: Control = battle._socket_cards[0].get_node("Slot")
	check(fogged.get_node_or_null("Fog") != null and badge_key(fogged).contains("Clouded by Clouder"), "a clouded socket wears fog and a badge naming the creature that fogged it: %s" % badge_key(fogged))
	var buried_slot: Control = battle._socket_cards[2].get_node("Slot")
	check(buried_slot.get_node_or_null("Rubble") != null and badge_key(buried_slot).contains("rest of the fight"), "rubble for the fight says so: %s" % badge_key(buried_slot))
	var held_ring: Control = battle._socket_cards[1].get_node("Slot/Ring")
	check(bool(held_ring.get("ghost")) and battle._socket_cards[1].get_node("Slot").get_node_or_null("Mark") != null, "a socket whose gem a creature holds shows the ghost of the gem and a badge")
	var locked_holder: Control = (battle._dice_views[str(locked_roll.die_id)] as Control).get_parent()
	check(locked_holder.get_node_or_null("Crackle") != null and locked_holder.get_node_or_null("Mark") != null and locked_holder.get_node("DimPane").visible, "a die a creature locked is dimmed, crackling and badged")
	check(battle._tray_box.get_node_or_null("Ghost_" + str(sitting_out.die_id)) != null, "a die in a crayfish's claw keeps a ghost seat in the tray")
	var model: CrystalCreature = battle._creature("e0")
	if model == null:
		model = CrystalCreature.make("CAVE_TICK")
		viewport.add_child(model)
		model.wear_statuses(party_state.enemies[0].statuses, 0.0)
		await process_frame
	var worn: Node = model.get_node_or_null("Wear")
	check(worn != null and int(worn._want.get("poison", 0)) == 3 and int(worn._want.get("curse", 0)) == 1, "a poisoned, cursed creature wears both on its model")
	hero.clouded = []
	hero.fog = []
	battle.show_state(party_state, 1)
	await process_frame
	check(fogged.get_node_or_null("Fog") == null, "the fog goes when the socket clears")
	## Rubble and fog that hold for 3 turns count them down on the socket (W1, F6).
	hero.rubble = [{"socket": 2, "laid": int(party_state.turn), "turns": 3}]
	hero.clouded = [0]
	hero.fog = [{"socket": 0, "by": "e1", "laid": int(party_state.turn) - 1, "turns": 3}]
	battle.show_state(party_state, 1)
	await process_frame
	var count: Control = buried_slot.get_node_or_null("HoldCount")
	check(count != null and str(count.get_meta("key", "")).begins_with("3|") and badge_key(buried_slot).contains("for 3 turns") and badge_key(buried_slot).contains("after 3 more turns"),
		"rubble for 3 turns counts them on the socket and its plate says so: %s" % badge_key(buried_slot))
	var fog_count: Control = fogged.get_node_or_null("HoldCount")
	check(fog_count != null and str(fog_count.get_meta("key", "")).begins_with("3|") and badge_key(fogged).contains("lifts on its own after 3 more turns"),
		"fog for 3 turns counts them too: %s" % badge_key(fogged))
	hero.rubble = []
	hero.buried = []
	hero.clouded = []
	hero.fog = []
	battle.show_state(party_state, 1)
	await process_frame
	check(buried_slot.get_node_or_null("HoldCount") == null and fogged.get_node_or_null("HoldCount") == null, "the count goes with the rubble and the fog")
	## A Star Leech on the finest gem; a die a Paradox Moth left blank.
	party_state = fight(["STAR_LEECH", "PARADOX_MOTH"], 1).state
	battle.show_state(party_state, 1)
	await process_frame
	hero = party_state.players[0]
	hero.clung = {"stone_id": str(hero.rail[0].id), "socket": 0, "by": "e0"}
	var blank: Dictionary = hero.hand[1]
	blank.value = 0
	blank.kind = "blank"
	blank.locked = true
	blank.locked_by_foe = true
	blank.blanked = true
	battle.show_state(party_state, 1)
	await process_frame
	await process_frame
	var clung_slot: Control = battle._socket_cards[0].get_node("Slot")
	check(badge_key(clung_slot).contains("Star Leech clings"), "a gem a leech clings to wears its mark and name: %s" % badge_key(clung_slot))
	var blank_holder: Control = (battle._dice_views[str(blank.die_id)] as Control).get_parent()
	check(badge_key(blank_holder).contains("Blanked by Paradox Moth") and blank_holder.get_node("DimPane").visible and blank_holder.get_node_or_null("Crackle") == null, "a blanked die is dimmed and badged as blanked, not as locked: %s" % badge_key(blank_holder))
	## The party's statuses still fit along the dock.
	for member in party_state.players:
		member.sparkle = 100
		member.statuses = {"poison": 5, "stun": 2, "curse": 3, "ward": 99, "retain": 20, "charged": 125, "marked": 10, "regeneration": 6, "spikes": 4, "dulled": 5}
	battle.show_state(party_state, 1)
	await process_frame
	await process_frame
	for chip in battle._effects.get_children():
		check(chip.get_global_rect().end.x <= 1600 and chip.get_global_rect().position.x >= 0, "the expanded status collection fits without horizontal scrolling")
	battle.free()

# --- what the new moves show -----------------------------------------------------------------------

func _events() -> void:
	## A Magpie's Snatch turns its face to Flee: the tag and the ledger have the new face at once.
	var f: Dictionary = fight(["MAGPIE"], 1)
	var magpie: Dictionary = f.state.enemies[0]
	var battle: Control = screen_for(f)
	await process_frame
	check(battle._plates["e0"].pill_of("Flee") == null and battle._enemy_panel.rows().has("Flee"), "before Snatch, Flee is on no face: the ledger lists it as waiting, the tag has no pill for it")
	for face in magpie.dice[0].faces:
		DeepCreatures.dress_face(face, DeepCreatures.move_in(DeepCreatures.moves_for(magpie), "Snatch"))
	battle.show_state(f.state, 1)
	var etched: Array = []
	play(battle, f, func(event: Dictionary) -> void:
		for effect in event.get("effects", []):
			if effect is Dictionary and not effect.get("etched", []).is_empty():
				etched.append(effect.etched))
	check(not etched.is_empty(), "Snatch re-etched its own face")
	check(battle._plates["e0"].pill_of("Flee") != null and pips_in(battle._enemy_panel.row_for("Flee")) == faces_of(magpie, "Flee"), "the re-etched face is a pill on the tag and pips in the ledger as soon as it lands")
	## Its Flee: it runs off with what it took, and its tag goes.
	force(magpie, 0, "Flee")
	play(battle, f)
	check(bool(magpie.get("fled", false)) and (not battle._plates.has("e0") or battle._plates["e0"].fading), "a creature that flees takes its tag with it")
	battle.free()
	## The Hollow Crown's Rise: its die grows a size, with new faces.
	f = fight(["THE_HOLLOW_CROWN"], 1)
	var crown: Dictionary = f.state.enemies[0]
	battle = screen_for(f)
	await process_frame
	for face in crown.dice[0].faces:
		DeepCreatures.dress_face(face, DeepCreatures.move_in(DeepCreatures.moves_for(crown), "Rise"))
	battle.show_state(f.state, 1)
	play(battle, f)
	check(str(crown.dice[0].shape) == "D8" and battle._plates["e0"]._dice_key.contains("D8"), "a die grown a size is drawn the size it is now: %s" % battle._plates["e0"]._dice_key)
	check(battle._plates["e0"].pill_of("Topple") != null and battle._plates["e0"].pill_of("Summon") != null, "its new faces are pills on the tag")
	battle.free()
	## A Crystal Hydra's Sprout: another head, another die on the tag.
	f = fight(["CRYSTAL_HYDRA"], 1)
	var hydra: Dictionary = f.state.enemies[0]
	battle = screen_for(f)
	await process_frame
	var heads: int = battle._plates["e0"].dice_count()
	force(hydra, 0, "Sprout")
	battle.show_state(f.state, 1)
	play(battle, f)
	check(battle._plates["e0"].dice_count() == heads + 1 and hydra.dice.size() == heads + 1, "a grown head stands in the tag as another die (%d → %d)" % [heads, battle._plates["e0"].dice_count()])
	battle.free()
	## A Void Echo's Echo Anew: it becomes another creature, and its tag says which.
	f = fight(["VOID_ECHO"], 1, 31)
	var echo: Dictionary = f.state.enemies[0]
	battle = screen_for(f)
	await process_frame
	var was: String = str(battle._plates["e0"]._name.text)
	force(echo, 0, "Echo Anew")
	battle.show_state(f.state, 1)
	play(battle, f)
	check(int(echo.get("morphs", 0)) > 0 and str(battle._plates["e0"]._name.text) == str(echo.name) and str(battle._plates["e0"]._name.text) != was, "an echo that becomes something else wears its new name: %s → %s" % [was, str(battle._plates["e0"]._name.text)])
	battle.free()
	## A Lantern Moth's Lantern: pinned until its next action, a chip while it lasts.
	f = fight(["LANTERN_MOTH"], 1)
	var moth: Dictionary = f.state.enemies[0]
	battle = screen_for(f)
	await process_frame
	force(moth, 0, "Lantern")
	battle.show_state(f.state, 1)
	var pinned_seen: Array = []
	play(battle, f, func(event: Dictionary) -> void:
		if str(event.kind) == "enemy_move":
			pinned_seen.append(battle._plates["e0"].chips()._chips.has("pinned_gift_rerolls")))
	check(battle._plates["e0"].chips()._chips.has("pinned_gift_rerolls"), "a pinned Lantern is a chip on its tag through the party's turn")
	## Its Singe the next turn: a price per reroll the party spent, said over the die.
	force(moth, 0, "Singe")
	DeepBattle.command(f.state, "p", {"kind": "reroll", "dice": f.state.players[0].hand.map(func(r: Dictionary) -> String: return str(r.die_id))}, f.rng.dice)
	battle.show_state(f.state, 1)
	var priced: Array = []
	var unpinned: Array = []
	play(battle, f, func(event: Dictionary) -> void:
		if str(event.kind) == "enemy_begin" and str(event.unit) == "e0":
			unpinned.append(event.get("unpinned", []))
		if str(event.kind) == "enemy_move" and str(event.get("move", "")) == "Singe":
			priced.append(battle._plates["e0"].result_words()))
	check(not unpinned.is_empty() and unpinned[0].has("gift_rerolls") and not battle._plates["e0"].chips()._chips.has("pinned_gift_rerolls"), "the pinned chip goes as the creature's next action opens")
	check(not priced.is_empty() and str(priced[0]).contains("reroll"), "a per-reroll price says the rerolls and what it came to: %s" % str(priced))
	battle.free()
