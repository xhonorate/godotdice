extends SceneTree
## Birthstone shards down the mine (docs/SHARDS.md; view/run/parts/shards.gd, view/run/shard_marks.gd),
## on the desk and on the phone, headless: the shard rock says nothing of a shard before its first
## swing, and cracked says whose piece, the swings left and their price, and that a swing is never
## refused (pinned over the rock on the phone); the rock glows, cracks, shows its piece and frees it in
## its stone's color; a piece found for this player is given to their own profile and saved the
## moment it arrives, rings out, and its card waits its turn in the run's news with the mock's words
## (and a third piece's says the stone is whole); a party mate's piece is not theirs; the run's end
## has a row a stone, lost run or not; the fork's map wears this player's sleepers' pips with their
## words on hover and on a hold, never on a day's dig; and the conquest sheet says nothing of a boss
## bringing a delver.
##
## The app boots and a real run is set out, so the screen, the dock and the profile are the real
## ones. The desk is drawn as the smallest window draws it (text at its biggest).

const CANVAS := Vector2i(1600, 900)
const Shards = preload("res://view/run/parts/shards.gd")
const ShardMarks = preload("res://view/run/shard_marks.gd")
const Keystones = preload("res://view/run/parts/keystones.gd")
const VeinFace = preload("res://view/battle/vein_face.gd")
const Biomes = preload("res://view/battle/biomes.gd")
const Tips = preload("res://view/ui/tips.gd")

var checks: int = 0
var failures: Array = []
var screen: SubViewport
var app: Control
var canvas: Vector2
var form: String = "desk"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_rock_drawn()
	await _layout(false)
	await _layout(true)
	print("Shards run: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append("%s: %s" % [form, message])

func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame

# --- the rock, drawn ---------------------------------------------------------------------------------

func _rock_drawn() -> void:
	## The shard rock in 3D: in its stone's color, the key rock's glow, cracked by a swing to show its
	## piece under a crust that comes off a swing at a time, and the piece out on the last.
	form = "rock"
	var biome: Dictionary = Biomes.for_depth("SEEPS", 5, "fight")
	var spots: Array = []
	for i in range(6):
		spots.append({"index": i, "glint": ["bright", "glint", "dull"][i % 3]})
	var tone: Color = ShardMarks.tone("VESPER")
	spots[3] = {"index": 3, "kind": "shard", "glint": "shard", "character": "VESPER", "tone": tone}
	var face: Node3D = VeinFace.new()
	root.add_child(face)
	face.build(biome, spots, 3, false)
	check(face.glint_of(3) == "shard" and face.tone_of(3).is_equal_approx(tone), "the shard rock glows in its stone's color (%s)" % str(face.tone_of(3)))
	check(face.glint_of(1) == "glint" and not face.tone_of(1).is_equal_approx(tone), "the other rocks keep their own")
	check(face.key_spot() == -1, "it is not taken for the key rock")
	check(ShardMarks.tone("VESPER") != ShardMarks.tone("RUE") and ShardMarks.tone("RUE") != ShardMarks.tone("PUCK"), "each sleeper's stone is its own color")
	face.crack(3, ShardMarks.piece_texture("VESPER", 128), ShardMarks.piece_image("VESPER", 128))
	check(face.is_cracked(3) and face.exposed(3) >= 0.0, "the first swing cracks it and the piece shows")
	var crusts: Array = [face.crust_left(3)]
	for share in [0.5, 0.75]:
		face.expose(3, share, true)
		crusts.append(face.crust_left(3))
	check(crusts[0] >= 10 and crusts[0] > crusts[1] and crusts[1] > crusts[2], "more of the piece shows through its crust each swing: %s" % str(crusts))
	face.hollow(3, Color.WHITE)
	check(face.is_taken(3), "and the last swing frees it whole")
	face.free()
	var image: Image = ShardMarks.piece_image("VESPER", 64)
	check(image != null and not image.is_invisible() and image.get_width() == 64, "the piece is drawn")

# --- one layout ----------------------------------------------------------------------------------------

func _layout(phone: bool) -> void:
	form = "phone" if phone else "desk"
	await _boot(phone)
	await _set_out()
	await _rock()
	await _fight_pieces()
	await _party()
	await _run_end()
	await _fork()
	_conquest_words()
	if app.session.in_run():
		app._back_home()
	await _frames(2)
	app.queue_free()
	screen.queue_free()
	await _frames(2)

func _boot(phone: bool) -> void:
	if phone:
		OS.set_environment("DEEPCUT_FORM", "phone")
		if root.get_tree().node_added.is_connected(DeepUi.lean_watch):
			root.get_tree().node_added.disconnect(DeepUi.lean_watch)
	else:
		DeepUi.text_scale = 0.64
	DeepSaveStore.override_directory = "user://test_shards_run_%s" % form
	var scratch := DeepSaveStore.new()
	for file in ["profile.json", "settings.json", "run.json"]:
		scratch.remove(file)
	canvas = Vector2(DeepUi.PHONE_CANVAS) if phone else Vector2(CANVAS)
	screen = SubViewport.new()
	screen.size = Vector2i(canvas)
	root.add_child(screen)
	app = load("res://view/app.gd").new()
	screen.add_child(app)
	await process_frame
	if phone:
		DeepUi.phone = true
		DeepUi.desk_insets(canvas.y)
	check(DeepUi.phone == phone, "the game is drawn in this layout")

func _saved() -> Dictionary:
	return DeepSaveStore.new().load_profile()

func _set_out() -> void:
	## Ardor down the mine; every other delver asleep with no piece found.
	for key in DeepContent.characters_in_unlock_order():
		if str(key) != "ARDOR":
			app.profile.characters[str(key)].unlocked = false
	app.profile.shards = {}
	app.profile.shards_whole = []
	app.profile.current_character = "ARDOR"
	app._profile_changed()
	app._depart(7311)
	for _i in range(120):
		await process_frame
		if app.descent != null and app.descent.visible and app.session.in_run():
			break
	await _frames(2)
	check(app.session.in_run() and app.descent.visible, "a run is set out")

func _said_in(node: Node) -> String:
	var parts: PackedStringArray = []
	if node is Label or node is Button:
		parts.append(str(node.get("text")))
	elif node is RichTextLabel:
		parts.append((node as RichTextLabel).get_parsed_text())
	for child in node.get_children():
		var more: String = _said_in(child)
		if not more.is_empty():
			parts.append(more)
	return " ".join(parts)

func _inside(node: Node, what: String) -> void:
	## Everything shown in a container keeps to the screen; on the phone no word is under the floor
	## and no button is too small for a finger.
	var out: Array = []
	_scan(node, Rect2(Vector2.ZERO, canvas), out)
	check(out.is_empty(), "%s keeps to the screen: %s" % [what, "; ".join(out.slice(0, 4))])
	if DeepUi.phone:
		var small: Array = []
		_words(node, small)
		check(small.is_empty(), "%s sets no word under the phone's floor: %s" % [what, "; ".join(small.slice(0, 4))])

func _scan(node: Node, bounds: Rect2, found: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Control and (node is Container or node.get_parent() is Container):
		var rect: Rect2 = (node as Control).get_global_rect()
		if rect.size.x > 0.5 and rect.size.y > 0.5 and not bounds.grow(1.5).encloses(rect):
			found.append("%s at %s" % [str(node.name), str(rect)])
			return
	for child in node.get_children():
		_scan(child, bounds, found)

func _words(node: Node, found: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Label and not (node as Label).text.strip_edges().is_empty() and (node as Label).size.y > 0.5:
		var drawn: int = (node as Label).get_theme_font_size(&"font_size")
		if drawn < DeepUi.min_text():
			found.append("%s '%s' at %d" % [str(node.name), (node as Label).text.left(20), drawn])
	for child in node.get_children():
		_words(child, found)

func _card() -> Control:
	var found: Node = app.descent.find_child("ShardCard", false, false)
	return found as Control if found != null and (found as Control).visible else null

func _tell_now() -> void:
	## A piece's card waits for its ring to have the room; the suite does not wait it out.
	for item in app.descent._news:
		if str(item.get("kind", "")) == "shard":
			item.after = 0
	await _frames(3)

func _close_card() -> void:
	var shown: Control = _card()
	if shown != null:
		var go: Button = shown.find_child("GoOn", true, false)
		if go != null:
			go.pressed.emit()
	await _frames(2)

# --- the shard rock in a vein --------------------------------------------------------------------------

func _vein_room() -> Dictionary:
	## A plain vein with the shard rock of Vesper's stone in it, at the party's own run.
	var room: Dictionary = app.session.run.duplicate(true)
	## In Vesper's hall: only there does the rock give her piece.
	room.mines_done = [{"mine": "QUARRY"}]
	room.mine = "SEEPS"
	room.phase = "chamber"
	room.chamber = {"kind": "vein", "depth": int(room.get("depth", 1)), "settled": false}
	DeepDescent._dig_vein(room, DeepDescent.streams_of(room), false)
	var at: int = 0
	for spot in room.chamber.vein.spots:
		if str(spot.get("kind", "")) != "keystone":
			at = int(spot.index)
	room.chamber.vein.spots[at] = {"index": at, "kind": "shard", "glint": "shard", "taken": "", "result": {}, "hardness": 3, "struck": 0,
		"character": "VESPER", "mine": "SEEPS", "cracked": false}
	var me: Dictionary = DeepDescent.player(room, app.session.local_id)
	me.shards_wanted = {"SEEPS": {"character": "VESPER", "missing": ["boss", "vein", "elite"]}}
	me.strikes = 5
	me.hp = 200
	me.max_hp = 200
	return room

func _rock() -> void:
	var descent: Control = app.descent
	var me_id: String = app.session.local_id
	var room: Dictionary = _vein_room()
	var rock: Dictionary = DeepDescent.shard_rock(room)
	var spot_id: int = int(rock.spot)
	descent.show_state(room)
	await _frames(2)
	## Before its first swing: what any rock says, and nothing of a shard.
	var plain := VBoxContainer.new()
	screen.add_child(plain)
	var said_plain: String = ""
	if descent._pick_chip(plain, "spot:%d" % spot_id):
		said_plain = _said_in(plain)
	check(said_plain.contains("Glowing rock") and said_plain.contains("strike"), "the shard rock's plate says what it looks like and the swing's price: %s" % said_plain)
	for word in ["piece", "shard", "Vesper", "stone", "Birthstone"]:
		check(not said_plain.contains(word), "before its first swing nothing names a shard (%s)" % word)
	plain.free()
	## Cracked: the room's line and its plate.
	var struck: Dictionary = DeepDescent.command(room, me_id, {"kind": "strike", "spot": spot_id})
	check(struck.ok and bool(struck.event.get("shard", {}).get("cracked", false)), "a swing cracks it")
	descent.handle(struck.event)
	descent.show_state(room)
	await _frames(2)
	var left: int = int(DeepDescent.shard_rock(room).left)
	check(descent._cross_sub.text == Shards.stuck_words("VESPER", left) and descent._cross_sub.text.begins_with("A piece of Vesper's stone is stuck fast"),
		"the room says whose piece is stuck fast and how many swings free it (%s)" % descent._cross_sub.text)
	var plate := VBoxContainer.new()
	screen.add_child(plate)
	check(descent._pick_chip(plate, "spot:%d" % spot_id), "the cracked rock has a plate")
	var said: String = _said_in(plate)
	var bill: Dictionary = DeepDescent.shard_bill(room, me_id)
	check(said.contains("A piece of Vesper's stone") and said.contains("Stuck fast") and said.contains(Keystones.bill_words(bill)) and said.contains("Never refused") and said.contains("1 HP"),
		"its plate says whose piece, the swings left, each price and the whole, and that a swing is never refused: %s" % said)
	plate.free()
	if DeepUi.phone:
		var tag: Control = descent.find_child("ShardTag", true, false)
		check(tag != null and tag.visible and _said_in(tag).contains("Stuck fast") and _said_in(tag).contains("Vesper"), "the phone pins the bill over the rock")
		var legend: Control = descent.find_child("VeinLegend", true, false)
		var held_words: String = legend.tooltip_text + str(legend.get_meta("tip_said", "")) if legend != null else ""
		check(legend != null and held_words.contains("never refused") and held_words.contains("Vesper"), "the vein's legend, held, says the piece's price is the vein's")
	else:
		var line: Control = descent.find_child("ShardLine", true, false)
		check(line != null and _said_in(line).contains("the vein's price"), "the vein's legend has the piece's line")
	## Freed: given to the profile and saved at once, rung, and its card waits its turn.
	var freed: Dictionary = {}
	var guard: int = 0
	while guard < 8 and not DeepDescent.shard_rock(room).get("freed", false):
		guard += 1
		freed = DeepDescent.command(room, me_id, {"kind": "strike", "spot": spot_id})
	check(freed.get("ok", false) and str(freed.event.get("result", {}).get("kind", "")) == "shard" and not freed.event.get("shards", []).is_empty(), "the last swing frees the piece and the event carries it")
	var news_before: int = descent._news.size()
	descent.handle(freed.event)
	descent.show_state(room)
	check(DeepProfile.shards(app.profile, "VESPER") == ["vein"], "the vein's piece is on the profile the moment it arrives (%s)" % str(DeepProfile.shards(app.profile, "VESPER")))
	check(_saved().get("shards", {}).get("VESPER", []) == ["vein"], "and saved")
	check(descent._news.size() == news_before + 1 and str(descent._news[-1].kind) == "shard", "its card is put in line with the run's news")
	descent.show_state(room)
	check(descent._news.size() == news_before + 1, "a state shown again gives it nothing twice")
	await _frames(3)
	check(_card() == null, "the card waits while the piece rings out")
	await _wait(Shards.VEIN_WAIT + 0.2)
	var ring: Node = descent.find_child("ShardRing", false, false)
	check(ring != null and _said_in(ring).to_upper().contains("A PIECE OF VESPER'S STONE"), "the piece rings out with its tag")
	## Its turn: a sheet already waiting comes first, the card after.
	descent._news.push_front({"run_id": str(room.get("run_id", "")), "kind": "tier", "tier": 2})
	await _tell_now()
	check(_card() != null and descent._news.is_empty(), "the card comes up once the news before it has been told")
	var card: Control = _card()
	if card != null:
		var title: Label = card.find_child("Title", true, false)
		check(title != null and title.text == "A piece of Vesper's stone" and title.uppercase, "the card's title: A PIECE OF VESPER'S STONE")
		var found_said: Label = card.find_child("Eyebrow" if DeepUi.phone else "Found", true, false)
		check(found_said != null and found_said.text == "1 of 3 · found in the Seeps", "and 1 OF 3 · FOUND IN THE SEEPS (%s)" % (found_said.text if found_said != null else "none"))
		if not DeepUi.phone:
			var brow: Label = card.find_child("Eyebrow", true, false)
			check(brow != null and brow.text == "Vesper's Birthstone · %s" % str(DeepStone.birthstone("VESPER").name), "the desk's eyebrow names whose Birthstone it is")
		var pips: Control = card.find_child("Pips", true, false)
		check(pips != null and pips.get("lit") == [false, true, false], "its pips: the vein's lit, a pip a source as at home (%s)" % str(pips.get("lit") if pips != null else null))
		check((card.find_child("Pieces", true, false) as Label).text == "1 of 3 pieces", "1 of 3 pieces")
		check((card.find_child("Next", true, false) as Label).text == "Two more pieces wake Vesper, the Rogue.", "what the pieces come to: %s" % (card.find_child("Next", true, false) as Label).text)
		check((card.find_child("What", true, false) as Label).text == "A shard rock" and (card.find_child("FromLine", true, false) as Label).text == "Cracked open in a vein of the Seeps.", "where it came from")
		check((card.find_child("Kept", true, false) as Label).text == "Kept at the workshop already, even if this run is lost.", "and that it is kept")
		var drawn: Node = card.find_child("ShardStone", true, false)
		check(drawn != null and drawn.get("found") == ["vein"] and not bool(drawn.get("whole")), "the workshop's stone in three pieces, the vein's lit (%s)" % str(drawn.get("found") if drawn != null else null))
		check(descent._reading() and descent._keys_covered(), "while it is up the room's keys and the rest of the news wait")
		await _frames(2)
		_inside(card, "the piece's card")
		var go: Button = card.find_child("GoOn", true, false)
		check(go != null and go.text.to_lower().contains("go on"), "Go on puts it away")
		if DeepUi.phone and go != null:
			var reach: Node = go.get_node_or_null("Reach")
			var whole: Rect2 = go.get_global_rect().merge((reach as Control).get_global_rect()) if reach is Control else go.get_global_rect()
			check(minf(whole.size.x, whole.size.y) >= DeepUi.pt(44) - 0.5, "Go on is a finger wide (%s)" % str(whole.size))
		## Enter puts it away as well.
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = true
		card._input(enter)
		await _frames(2)
		check(_card() == null and not descent._reading(), "Enter puts the card away")

# --- a fight's pieces, and the third ---------------------------------------------------------------------

func _piece(source: String, character: String = "VESPER", to: Array = []) -> Dictionary:
	return {"kind": "shard", "character": character, "source": source, "mine": DeepProfile.shard_hall(character), "to": to if not to.is_empty() else [app.session.local_id], "depth": 8}

func _fight_pieces() -> void:
	var descent: Control = app.descent
	var boss_key: String = str(DeepContent.mine("SEEPS").get("boss", ""))
	descent._last_battle = {"enemies": [{"key": boss_key, "name": str(DeepContent.creature(boss_key).name), "warden": true, "max_hp": 900}]}
	descent.handle({"kind": "battle", "shards": [_piece("boss")]})
	check(DeepProfile.shard_count(app.profile, "VESPER") == 2 and _saved().shards.VESPER.size() == 2, "the boss's piece is given and saved with the fight's event")
	await _tell_now()
	var card: Control = _card()
	check(card != null, "the boss's piece has its card")
	if card != null:
		check((card.find_child("What", true, false) as Label).text == str(DeepContent.creature(boss_key).name) and (card.find_child("FromLine", true, false) as Label).text == "The Seeps' boss, beaten for the first time.",
			"it names the boss it came from: %s / %s" % [(card.find_child("What", true, false) as Label).text, (card.find_child("FromLine", true, false) as Label).text])
		check((card.find_child("Next", true, false) as Label).text == "One more piece wakes Vesper, the Rogue.", "one more piece wakes her")
		check((card.find_child("Pieces", true, false) as Label).text == "2 of 3 pieces", "2 of 3 pieces")
		var stone_drawn: Node = card.find_child("ShardStone", true, false)
		check(stone_drawn != null and stone_drawn.get("found") == ["vein", "boss"], "the stone lights the vein's and the boss's pieces (%s)" % str(stone_drawn.get("found") if stone_drawn != null else null))
		check((card.find_child("Pips", true, false) as Control).get("lit") == [true, true, false], "and its pips the boss's and the vein's")
	await _close_card()
	## The third, from an elite: the stone is whole.
	var elite_key: String = ""
	for key in DeepBestiary.in_mine("SEEPS"):
		if not bool(DeepContent.creature(str(key)).get("warden", false)):
			elite_key = str(key)
			break
	descent._last_battle = {"enemies": [{"key": elite_key, "name": str(DeepContent.creature(elite_key).get("name", "")), "max_hp": 300}]}
	descent.handle({"kind": "battle", "shards": [_piece("elite")]})
	check(DeepProfile.stone_whole(app.profile, "VESPER") and DeepProfile.whole_stones(app.profile) == ["VESPER"], "three pieces: the stone is whole, still asleep")
	await _tell_now()
	card = _card()
	check(card != null, "the third piece has its card")
	if card != null:
		check((card.find_child("Title", true, false) as Label).text == "Vesper's stone is whole", "VESPER'S STONE IS WHOLE")
		check((card.find_child("Next", true, false) as Label).text == "Wake Vesper at the workshop, however this run ends.", "and she is woken at the workshop")
		check((card.find_child("What", true, false) as Label).text == str(DeepContent.creature(elite_key).get("name", "")), "it names the elite it came from")
		var whole_drawn: Node = card.find_child("ShardStone", true, false)
		check(whole_drawn != null and bool(whole_drawn.get("whole")) and whole_drawn.get("found").size() == 3, "the stone drawn whole")
		_inside(card, "the whole stone's card")
	await _close_card()

func _party() -> void:
	## A party mate's piece is theirs alone: nothing given, nothing said. A piece for both is this
	## player's too.
	var descent: Control = app.descent
	var news: int = descent._news.size()
	descent.handle({"kind": "battle", "shards": [_piece("boss", "CADENCE", ["p_other"])]})
	check(DeepProfile.shard_count(app.profile, "CADENCE") == 0 and descent._news.size() == news, "a piece another player wanted is not this player's, and shows them nothing")
	descent.handle({"kind": "vein_strike", "shards": [_piece("vein", "CADENCE", ["p_other", app.session.local_id])]})
	check(DeepProfile.shards(app.profile, "CADENCE") == ["vein"] and descent._news.size() == news + 1, "a piece both wanted is given to each")
	await _tell_now()
	await _close_card()

# --- the run's end ----------------------------------------------------------------------------------------

func _run_end() -> void:
	var descent: Control = app.descent
	var me_id: String = app.session.local_id
	var over: Dictionary = app.session.run.duplicate(true)
	over.phase = "over"
	over.outcome = "fallen"
	over.abandoned = true
	over.shards_found = [_piece("vein"), _piece("boss"), _piece("elite"), _piece("vein", "CADENCE", [me_id, "p_other"]), _piece("boss", "RUE", ["p_other"])]
	descent._over_seen = {}
	descent._over_tab = "run"
	descent._end_shown = true
	descent.show_state(over)
	await _frames(3)
	var rows: Control = descent.find_child("ShardRows", true, false)
	check(rows != null and rows.is_visible_in_tree(), "the haul card has the pieces' rows on a run given up")
	if rows != null:
		var vesper: Control = rows.find_child("Shard_VESPER", true, false)
		var cadence: Control = rows.find_child("Shard_CADENCE", true, false)
		check(vesper != null and cadence != null and rows.find_child("Shard_RUE", true, false) == null, "a row a stone this player found pieces of, none for a party mate's")
		if vesper != null:
			check((vesper.find_child("Whose", true, false) as Label).text == "Three pieces of Vesper's stone", "whose stone (%s)" % (vesper.find_child("Whose", true, false) as Label).text)
			var kept: String = (vesper.find_child("Kept", true, false) as Label).text
			if DeepUi.phone:
				check(kept.begins_with("3 of 3 · kept · from a vein, "), "the count, kept, and where they came from: %s" % kept)
			else:
				check(kept.begins_with("From a vein, ") and kept.contains("3 of 3") and kept.ends_with("kept though the run was lost"), "where they came from and that they are kept: %s" % kept)
			check(int(vesper.find_child("Pips", true, false).get("found")) == 3, "its pips")
		if cadence != null:
			check(cadence.find_child("Pips", true, false).get("lit") == [false, true, false], "one vein piece lights the vein's pip (%s)" % str(cadence.find_child("Pips", true, false).get("lit")))
		if cadence != null:
			var one: String = (cadence.find_child("Kept", true, false) as Label).text
			check(one == ("1 of 3 · kept · from a vein" if DeepUi.phone else "From a vein · 1 of 3 · kept though the run was lost"), "one piece's row: %s" % one)
		var haul: Control = descent.find_child("HaulStrip", true, false)
		check(haul != null and haul.get_global_rect().grow(1.0).encloses(rows.get_global_rect()), "the rows stand on the haul card")
	_inside(descent, "the run's end with pieces found")
	## Won, the same rows, kept.
	over.outcome = "extracted"
	over.erase("abandoned")
	descent._over_seen = {}
	descent.show_state(over)
	await _frames(3)
	rows = descent.find_child("ShardRows", true, false)
	var home_line: String = (rows.find_child("Kept", true, false) as Label).text if rows != null else ""
	check(home_line.contains("· kept") and not home_line.contains("lost"), "a run come home says kept: %s" % home_line)
	## None found: no rows.
	over.shards_found = []
	descent._over_seen = {}
	descent.show_state(over)
	await _frames(2)
	check(descent.find_child("ShardRows", true, false) == null, "a run that found no piece adds no row")
	descent._end_shown = false
	descent._over_seen = {}

# --- the fork's map -------------------------------------------------------------------------------------

func _fork_run(daily: bool) -> Dictionary:
	var run: Dictionary = DeepDescent.new_run({"seed": 4242, "players": [{"id": "p0", "character": "ARDOR", "name": "Player"}]})
	if daily:
		run.daily = {"seed": 7, "date": "2026-12-17"}
	var bottom: int = int(DeepDescent.mine_of(run).get("depth", 16))
	run.phase = "landing"
	run.depth = bottom
	run.records.deepest = bottom
	run.records.boss = true
	run.landing = {"depth": bottom, "warden_next": true, "cleared": true, "respites": {}}
	if DeepDescent.keystones_on(run):
		run.keystones[str(run.mine)] = {"state": "taken", "by": "p0", "depth": 3}
	return run

func _fork() -> void:
	var Sheet: Script = load("res://view/inspect/conquest_sheet.gd")
	var book: Dictionary = app.profile.duplicate(true)
	book.shards = {"RUE": ["vein"]}
	book.shards_whole = []
	for key in DeepContent.characters_in_unlock_order():
		book.characters[str(key)].unlocked = str(key) == "ARDOR"
	book.characters.FLORIN.unlocked = true
	var run: Dictionary = _fork_run(false)
	var view: Dictionary = Sheet.view_of(run, book, {"unlocked": [], "purse": 0}, "p0")
	var wanted: Dictionary = view.get("shards", {})
	check(wanted.has("WARRENS") and int(wanted.WARRENS.found) == 1 and wanted.WARRENS.missing == ["boss", "elite"], "the Warrens' plate carries Rue's pieces: one found, two missing (%s)" % str(wanted.get("WARRENS", {})))
	check(not wanted.has("GEODE"), "an awake delver's hall has no pips")
	check(not wanted.has("QUARRY") and not wanted.has(DeepDescent.endless_mine()), "the Quarry and the Rift have none")
	var holder := Control.new()
	holder.size = canvas
	screen.add_child(holder)
	var stage := Control.new()
	stage.position = Vector2(DeepUi.safe_left, DeepUi.pt(44)) if DeepUi.phone else Vector2(16, 12)
	var area: Vector2 = Vector2((canvas.x - DeepUi.safe_left - DeepUi.safe_right) * 0.44, DeepUi.pt(290)) if DeepUi.phone else Vector2(Sheet.MAP_SIZE.x, 874.0)
	stage.custom_minimum_size = area
	stage.size = area
	holder.add_child(stage)
	Sheet.map(stage, view)
	await _frames(2)
	var shown: int = 0
	for key in view.get("tiers", []).reduce(func(all: Array, row: Array) -> Array: return all + row, []):
		var plate: Control = stage.find_child("Mine_" + str(key), true, false)
		var pill: Control = plate.find_child("ShardPips", true, false) if plate != null else null
		check((pill != null) == wanted.has(str(key)), "%s wears pips only for a sleeper of this player's" % str(key))
		if pill == null:
			continue
		shown += 1
		var entry: Dictionary = wanted[str(key)]
		check(int(pill.get_meta("found", -1)) == int(entry.found) and str(pill.get_meta("character", "")) == str(entry.character), "%s: the pips are its sleeper's, found lit" % str(key))
		var lit_now: Variant = (pill.find_child("Pips", true, false) as Control).get("lit")
		check(lit_now == DeepProfile.SHARD_SOURCES.map(func(s: String) -> bool: return not entry.missing.has(s)), "%s: a pip a source, the found ones lit (%s)" % [str(key), str(lit_now)])
		var box: Rect2 = plate.get_global_rect().grow(DeepUi.pt(16) if DeepUi.phone else 2.0)
		check(box.encloses(pill.get_global_rect()), "%s: the pips stand on the plate (%s in %s)" % [str(key), str(pill.get_global_rect()), str(plate.get_global_rect())])
		check((pill.find_child("Who", true, false) != null) != DeepUi.phone, "%s: the desk names the sleeper on the pill, the phone shows the pips alone" % str(key))
		if DeepUi.phone:
			check(minf(pill.size.x, pill.size.y) >= DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5, "%s: a finger can hold the pips (%s)" % [str(key), str(pill.size)])
		## The tip: on hover on the desk, on a hold on the phone.
		var build: Callable = pill.get_meta("tip_build", Callable())
		var tip: Control = build.call() if build.is_valid() else null
		var words: String = _said_in(tip) if tip != null else ""
		var who: String = Shards.name_of(str(entry.character))
		check(words.contains("%s stone" % Shards.whose(str(entry.character))) and words.to_lower().contains("%d of 3 pieces" % int(entry.found)) and words.contains(Shards.hall_words(str(key))), "%s: hovered, the pips say whose stone and how far along: %s" % [str(key), words])
		for source in entry.missing:
			check(words.contains(Shards.missing_words(str(source))), "%s: and what is still to find (%s)" % [str(key), str(source)])
		check(tip != null and pill.has_meta("tip_hold"), "%s: a finger held on the pips brings the same words up" % str(key))
		if tip != null:
			tip.free()
		check(not words.contains("Click") and words.contains(who), "%s: the words name %s and no click" % [str(key), who])
		if DeepUi.phone:
			check(Tips.open_sheet(pill) and Tips.sheet_open(), "%s: the hold opens the phone's card" % str(key))
			Tips.close_sheet()
	check(shown == wanted.keys().filter(func(k: Variant) -> bool: return view.tiers.any(func(r: Array) -> bool: return r.has(k))).size() and shown >= 1, "every hall on the map with a sleeper's pieces wears pips (%d)" % shown)
	holder.free()
	## A day's dig gives no pieces: no pips.
	var daily: Dictionary = Sheet.view_of(_fork_run(true), book, {}, "p0")
	check(daily.get("shards", {}).is_empty(), "the daily dig's fork has no pips")
	## Another player's sleepers are not this one's: the view is drawn from this player's profile.
	var awake: Dictionary = book.duplicate(true)
	for key in DeepContent.characters_in_unlock_order():
		awake.characters[str(key)].unlocked = true
	check(Sheet.view_of(run, awake, {}, "p0").get("shards", {}).is_empty(), "a player with everyone awake sees no pips")

func _conquest_words() -> void:
	## The old rule is gone from the conquest sheet: no boss brings a delver.
	var Sheet: Script = load("res://view/inspect/conquest_sheet.gd")
	var run: Dictionary = _fork_run(false)
	var view: Dictionary = Sheet.view_of(run, app.profile, {"unlocked": [{"character": "VESPER"}, {"tier": 2}], "purse": 150}, "p0")
	check(not view.has("joins"), "the sheet's view has no one joining")
	for key in view.get("offers", []):
		check(not Sheet.numbers_line(view, str(key)).contains("brings"), "%s's numbers say nothing of its boss bringing anyone: %s" % [str(key), Sheet.numbers_line(view, str(key))])
	var opened: String = Sheet.opened_line(view)
	check(not opened.contains("joined") and opened.contains("Hazard 2 is open") and opened.contains("+150 gold"), "what the kill opened, with no delver: %s" % opened)
	check(not (Sheet as Script).get_script_method_list().any(func(m: Dictionary) -> bool: return str(m.name) == "joins_after"), "the old unlock reckoning is gone")
