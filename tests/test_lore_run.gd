extends SceneTree
## The lore a player meets down the mine (view/run/parts/lore_lines.gd; docs/LORE.md section 8),
## on the desk and on the phone, headless: a delver's words rise from their corner of the dock
## once when a moment of theirs comes (a mine's first room walked into, a keystone taken, the
## hall with the Rift's door), are heard into the player's own profile and saved, and step out
## for the next press without taking it; a found line's paper tag stands in its room, opens its
## note, and is found and saved by that press; nothing is said in a fight, under a sheet, or to
## a run picked up again part way down; and the plate, the tag and the note keep to the screen
## and clear of the dock, the room's head and a party's seat tabs with the longest lines.
##
## The app boots and real runs are set out, so the dock, the room's head and the profile are the
## real ones. The desk is drawn as the smallest window draws it (text at its biggest).

const CANVAS := Vector2i(1600, 900)
const Appraisal = preload("res://view/gems/appraisal.gd")
const LoreLines = preload("res://view/run/parts/lore_lines.gd")

var checks: int = 0
var failures: Array = []
var screen: SubViewport
var app: Control
var canvas: Vector2
## "desk" or "phone", said before every message.
var form: String = "desk"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	await _layout(false)
	await _layout(true)
	print("Lore run: %d assertions, %d failures" % [checks, failures.size()])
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

# --- one layout ------------------------------------------------------------------------------------

func _layout(phone: bool) -> void:
	form = "phone" if phone else "desk"
	await _boot(phone)
	await _first_room()
	await _next_runs()
	await _picked_up_again()
	await _keystone()
	await _gate()
	await _fights_and_sheets()
	await _party()
	await _longest()
	if app.session.in_run():
		app._back_home()
	await _frames(2)
	app.queue_free()
	screen.queue_free()
	await _frames(2)

func _boot(phone: bool) -> void:
	## The game on a viewport of its own, its saves in a scratch folder: the desk's smallest
	## window, then (the desk's app gone) the phone's canvas with an iPhone's insets.
	if phone:
		OS.set_environment("DEEPCUT_FORM", "phone")
		if root.get_tree().node_added.is_connected(DeepUi.lean_watch):
			root.get_tree().node_added.disconnect(DeepUi.lean_watch)
	else:
		DeepUi.text_scale = 0.64
	DeepSaveStore.override_directory = "user://test_lore_run_%s" % form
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
	check(DeepUi.phone == phone and app.get_global_rect().size == canvas, "the game is drawn in this layout on %s" % str(canvas))

func _saved() -> Dictionary:
	## The profile as the save file holds it now.
	return DeepSaveStore.new().load_profile()

func _set_out(who: String, seed_value: int) -> Control:
	## A new run as `who`, stood at the shaft head with its stakes still to take.
	if app.session.in_run():
		app._back_home()
		await _frames(2)
	DeepProfile.unlock_character(app.profile, who)
	app.profile.current_character = who
	app._profile_changed()
	app._depart(seed_value)
	for _i in range(120):
		await process_frame
		if app.descent != null and app.descent.visible and app.session.in_run():
			break
	await _frames(2)
	return app.descent

func _take_stake() -> void:
	## The shaft head's stake, one that asks for nothing where there is one, and whatever it
	## put up over the room put away again: a stone read, a result held, a twin, a find.
	var run: Dictionary = app.session.run
	if str(run.get("phase", "")) != "grubstake":
		return
	var offers: Array = run.grubstake.offers[app.session.local_id]
	var offer: Dictionary = offers[0]
	for candidate in offers:
		if candidate.get("needs", []).is_empty():
			offer = candidate
			break
	app.session.send({"kind": "stake", "offer": offer.id, "payload": {"pick": 0} if offer.get("needs", []).has("pick") else {}})
	await _clear_room()

func _clear_room() -> void:
	for _i in range(4):
		await process_frame
		if Appraisal.is_open():
			Appraisal.current().close()
		if not app.session.local_player().get("twin", {}).is_empty():
			app.session.send({"kind": "twin", "choice": "toss"})
		if not app.descent._hold.is_empty():
			app.descent._release()
		app.descent._close_find()

func _spoken(lore) -> void:
	## Long enough for a line that is due to be said and its plate laid out.
	for _i in range(8):
		await process_frame
		if lore.plate() != null:
			break
	await _frames(3)

func _press(at: Vector2) -> void:
	## A real press and its release, through the viewport.
	for down in [true, false]:
		var button := InputEventMouseButton.new()
		button.position = at
		button.global_position = at
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = down
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		screen.push_input(button)
	await _frames(2)

func _key(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		screen.push_input(key)
	await _frames(2)

func _party_of(run: Dictionary, seats: int) -> Dictionary:
	## The run with seats beside the reader's, as the fit suites stage a party: other delvers.
	var shared: Dictionary = run.duplicate(true)
	var kinds: Array = ["CADENCE", "RUE", "PUCK"]
	var names: Array = ["Guest With A Long Name", "Mara the Unyielding", "Quill"]
	for i in range(1, seats):
		var mate: Dictionary = shared.players[0].duplicate(true)
		mate.id = "p_mate%d" % i
		mate.name = names[(i - 1) % names.size()]
		mate.character = kinds[(i - 1) % kinds.size()]
		mate.seat = i
		shared.players.append(mate)
	return shared

func _boss_hall(run: Dictionary, me_id: String) -> void:
	## The run stood in its last mine's beaten boss hall, every keystone taken on the way: the
	## hall with the Rift's door.
	for stage in range(DeepDescent.run_mines()):
		var bottom: int = int(DeepDescent.mine_of(run).get("depth", 16))
		run.keystones[str(run.mine)] = {"state": "taken", "by": me_id, "depth": 3}
		run.phase = "landing"
		run.depth = bottom
		run.records.deepest = bottom
		run.records.boss = true
		run.landing = {"depth": bottom, "warden_next": true, "cleared": true, "respites": {}}
		if stage < DeepDescent.run_mines() - 1:
			DeepDescent._push_on(run, DeepDescent.streams_of(run), str(DeepDescent.fork_offers(run)[0]))

# --- what stands where -------------------------------------------------------------------------------

func _corners(control: Control) -> Rect2:
	## The box a control fills on the screen, turned or not.
	var across: Transform2D = control.get_global_transform()
	var box := Rect2(across * Vector2.ZERO, Vector2.ZERO)
	for corner in [Vector2(control.size.x, 0), Vector2(0, control.size.y), control.size]:
		box = box.expand(across * corner)
	return box

func _deaf(node: Node) -> bool:
	## Whether a control and everything in it lets every press through.
	if node is Control and (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return false
	for child in node.get_children():
		if not _deaf(child):
			return false
	return true

func _head_parts(descent: Control) -> Array:
	## The room's head as it stands: its banner, its line, and the rows under them.
	var out: Array = []
	if not descent._crossroads.visible:
		return out
	var parts: Array = [descent._cross_plate, descent._cross_sub_plate]
	for row in [descent._cross_hint, descent._cross_wait, descent._cross_ask]:
		if row != null and row.is_visible_in_tree():
			parts.append_array(row.get_children())
	for part in parts:
		if part is Control and (part as Control).is_visible_in_tree() and (part as Control).size.x > 0.0:
			out.append((part as Control).get_global_rect())
	return out

func _whole(label: Label) -> bool:
	## Every line of a label is drawn, and none runs past its own box.
	return label.get_visible_line_count() >= label.get_line_count() and label.get_minimum_size().y <= label.size.y + 1.0

func _plate_stands(lore, descent: Control, what: String) -> void:
	## The plate is on the screen over the dock, clear of the room's head, the seat tabs and the
	## tag; its tail is at the speaker; its words are whole, at the text floor, and deaf.
	var plate = lore.plate()
	check(plate != null, "%s: a plate is up" % what)
	if plate == null:
		return
	var view := Rect2(Vector2.ZERO, canvas)
	var reach: Rect2 = plate.reach()
	var box := Rect2(plate.global_position, plate.box.size)
	var spot: Dictionary = descent._run_dock.speaker()
	check(view.grow(0.5).encloses(reach), "%s: the plate, its shadow and its tail are on the screen (%s)" % [what, str(reach)])
	check(reach.end.y <= float(spot.top) + 0.5, "%s: the plate stands over the dock, not on it (%s, the dock's top %d)" % [what, str(reach), int(spot.top)])
	for part in _head_parts(descent):
		check(not (part as Rect2).intersects(reach), "%s: the plate is clear of the room's head (%s against %s)" % [what, str(reach), str(part)])
	for tab in spot.tabs:
		check(not (tab as Rect2).intersects(box), "%s: the plate is clear of every seat tab (%s against %s)" % [what, str(box), str(tab)])
	if lore.tag() != null:
		check(not lore.tag().get_global_rect().intersects(reach), "%s: the plate is clear of the paper tag" % what)
	var tip: Vector2 = plate.tip()
	if spot.tabs.is_empty():
		var face: Rect2 = spot.face
		check(not plate.side and tip.x >= face.position.x and tip.x <= face.end.x and absf(tip.y - float(spot.top)) <= 4.0, "%s: the tail comes down to the delver's face on the dock (%s, the face %s)" % [what, str(tip), str(face)])
	elif DeepUi.phone:
		var own: Rect2 = spot.tab
		check(not plate.side and tip.x >= own.position.x and tip.x <= own.end.x and tip.y <= own.position.y + 2.0 and tip.y >= own.position.y - 6.0, "%s: the tail comes down to the reader's own tab (%s, the tab %s)" % [what, str(tip), str(own)])
	else:
		var own: Rect2 = spot.tab
		check(plate.side and tip.y >= own.position.y and tip.y <= own.end.y and tip.x >= own.end.x - 2.0 and tip.x <= own.end.x + 60.0, "%s: the tail points out of the plate's side at the reader's own tab (%s, the tab %s)" % [what, str(tip), str(own)])
	var most: float = DeepUi.pt(LoreLines.SAY_WIDE.y) if DeepUi.phone else LoreLines.SAY_WIDE.x
	check(plate.box.size.x <= most + 0.5, "%s: the plate is no wider than the mockups' (%d)" % [what, int(plate.box.size.x)])
	check(_whole(plate.words) and _whole(plate.who), "%s: its words are whole (%d lines)" % [what, plate.words.get_line_count()])
	check(plate.words.get_theme_font_size("font_size") >= DeepUi.min_text() and plate.who.get_theme_font_size("font_size") >= DeepUi.min_text() - 2, "%s: its words stand at the text floor" % what)
	check(_deaf(plate), "%s: no part of the plate takes a press" % what)

func _tag_stands(lore, descent: Control, what: String) -> void:
	## The tag is on the screen in the room, clear of the room's head, a page's cards, the dock
	## and a delver's words; pressable, with its looks; a finger's size on the phone.
	var tag: Button = lore.tag()
	check(tag != null, "%s: the tag stands in the room" % what)
	if tag == null:
		return
	var view := Rect2(Vector2.ZERO, canvas)
	var box: Rect2 = tag.get_global_rect()
	var dock_top: float = descent._run_dock._dock.get_global_rect().position.y
	check(view.encloses(box) and box.position.y >= descent._body.get_global_rect().position.y, "%s: the tag is on the screen, under the strip (%s)" % [what, str(box)])
	check(box.end.y < dock_top, "%s: the tag is clear of the dock (%s)" % [what, str(box)])
	for part in _head_parts(descent):
		check(not (part as Rect2).intersects(box), "%s: the tag is clear of the room's head (%s against %s)" % [what, str(box), str(part)])
	for card in descent._page_things():
		check(not (card as Rect2).intersects(box), "%s: the tag is clear of the page's cards (%s against %s)" % [what, str(box), str(card)])
	for tab in descent._run_dock.speaker().tabs:
		check(not (tab as Rect2).intersects(box), "%s: the tag is clear of the seat tabs" % what)
	if lore.plate() != null:
		check(not lore.plate().reach().intersects(box), "%s: the tag is clear of the delver's words" % what)
	check(tag.get_theme_font_size("font_size") >= DeepUi.min_text(), "%s: the tag's words stand at the text floor" % what)
	var rest: StyleBox = tag.get_theme_stylebox("normal")
	check(rest is DeepUi.PosterBox and (rest as DeepUi.PosterBox).fill == LoreLines.PAPER_NOTE and (rest as DeepUi.PosterBox).lean > 0.0 and (rest as DeepUi.PosterBox).depth > 0.0, "%s: the tag is paper, leaning, over a hard shadow" % what)
	var over: StyleBox = tag.get_theme_stylebox("hover")
	var down: StyleBox = tag.get_theme_stylebox("pressed")
	check(over is DeepUi.PosterBox and down is DeepUi.PosterBox and (over as DeepUi.PosterBox).face.y < 0.0 and (down as DeepUi.PosterBox).face.y > 0.0 and tag.has_theme_stylebox_override("focus"),
		"%s: the tag lifts under the pointer, sinks when pressed and wears the focus ring" % what)
	if DeepUi.phone:
		check(box.size.y >= DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5 and box.size.x >= DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5, "%s: the tag is a finger's least or more (%s)" % [what, str(box.size)])
		var pad: Node = tag.get_node_or_null("Reach")
		check(pad is Control and (pad as Control).get_global_rect().size.y >= DeepUi.pt(44) - 0.5, "%s: the tag's reach is 44 points tall" % what)

func _note_stands(lore, found: Dictionary, what: String) -> void:
	## The note lies on the screen, paper a little crooked, what it was written on over its words.
	var note: Control = lore._note if lore.note_open() else null
	check(note != null, "%s: the note is open" % what)
	if note == null:
		return
	var paper: Control = note.paper
	var box: Rect2 = _corners(paper)
	check(Rect2(Vector2.ZERO, canvas).encloses(box), "%s: the note lies on the screen (%s)" % [what, str(box)])
	var on: Label = paper.find_child("On", true, false)
	var words: Label = paper.find_child("Words", true, false)
	check(on != null and on.text == str(found.on) and words != null and words.text == str(found.text), "%s: the note says what it was written on and its words, and nothing else" % what)
	if on != null and words != null:
		check(_whole(words) and _whole(on), "%s: the note's words are whole (%d lines)" % [what, words.get_line_count()])
		check(words.get_theme_font_size("font_size") >= DeepUi.min_text() and on.get_theme_font_size("font_size") >= DeepUi.min_text() - 2, "%s: the note's words stand at the text floor" % what)
	var style: StyleBox = paper.get_theme_stylebox("panel")
	check(style is DeepUi.PosterBox and (style as DeepUi.PosterBox).fill == LoreLines.PAPER_NOTE and absf(paper.rotation_degrees - LoreLines.NOTE_TURN) < 0.01, "%s: the note is paper, a little crooked" % what)
	check(note.veil.get_global_rect().encloses(Rect2(Vector2.ZERO, canvas)) and note.mouse_filter == Control.MOUSE_FILTER_STOP, "%s: its veil lies over the whole screen and takes the press" % what)

# --- the Quarry's first room ---------------------------------------------------------------------------

func _first_room() -> void:
	var descent: Control = await _set_out("ARDOR", 9101)
	var lore = descent._lore()
	check(descent.visible and descent._run_dock.visible and str(app.session.run.phase) == "grubstake", "a run sets out at the shaft head")
	check(lore.plate() == null and lore.tag() == null, "at the shaft head, before the stake is taken, nobody speaks and nothing is found")
	var sent: Array = []
	var heard := func(command: Dictionary) -> void: sent.append(command)
	await _take_stake()
	descent.command.connect(heard)
	await _spoken(lore)
	check(str(app.session.run.phase) == "tunnels" and int(app.session.run.depth) == 0, "the stake taken, the party stands at the Quarry's first crossroads")
	var plate = lore.plate()
	check(plate != null and plate.words.text == DeepLore.line("ARDOR", "woken") and plate.who.text == "Ardor", "walking into the Quarry's first room, Ardor says their first words (%s)" % (plate.words.text if plate != null else "nothing"))
	check(DeepLore.heard(app.profile, "ARDOR", "woken") and DeepLore.heard_count(app.profile, "ARDOR") == 1, "and the line is heard into the profile, that one alone")
	check(DeepLore.heard(_saved(), "ARDOR", "woken"), "and the profile is saved with it")
	check(not app.session.run.has("lore") and not app.session.local_player().has("lore"), "nothing of it is kept in the run")
	_plate_stands(lore, descent, "the Quarry's first room")
	## Its found line: a paper tag in the room.
	await _wait(LoreLines.TAG_WAIT + 0.3)
	var tag: Button = lore.tag()
	check(tag != null and tag.text == str(DeepLore.found_line("QUARRY").tag) and tag.modulate.a > 0.9, "the Quarry's notice stands in its first room as a tag (%s)" % (tag.text if tag != null else "none"))
	_tag_stands(lore, descent, "the Quarry's first room")
	check(not DeepLore.found(app.profile, "QUARRY"), "standing there, it is not found yet")
	## The same room shown again says nothing more.
	descent.show_state(app.session.run)
	await _frames(4)
	check(lore.plate() == plate and DeepLore.heard_count(app.profile, "ARDOR") == 1, "the same room shown again says nothing new")
	## The next press anywhere puts the words away, and still does its own work.
	await _wait(LoreLines.SAY_GRACE + 0.1)
	var chart: Control = descent.find_child("ChartButton", true, false)
	check(chart != null and not descent._chart_open, "the chart's key is on the strip, the chart shut")
	if chart != null:
		await _press(chart.get_global_rect().get_center())
		check(descent._chart_open, "the press that puts the words away is not swallowed: it opened the chart")
		check(lore.plate() == null or lore._plate_going >= 0.0, "and the words step out for it")
		await _wait(LoreLines.SAY_OUT + 0.15)
		check(lore.plate() == null, "and are gone a moment later")
		descent.toggle_chart()
		await _frames(3)
	## The tag pressed: the note, found and saved.
	await _wait(0.3)
	tag = lore.tag()
	check(tag != null and tag.mouse_filter == Control.MOUSE_FILTER_STOP, "the tag takes a press once it can be seen")
	if tag != null:
		await _press(tag.get_global_rect().get_center())
	check(lore.note_open(), "a press on the tag opens the note")
	_note_stands(lore, DeepLore.found_line("QUARRY"), "the Quarry's note")
	check(DeepLore.found(app.profile, "QUARRY") and DeepLore.found(_saved(), "QUARRY"), "opening it finds the line, and the profile is saved with it")
	check(lore.tag() == null, "found, the tag has done its work")
	## A press anywhere closes it, and is the note's own: nothing under it is pressed.
	if chart != null:
		await _press(chart.get_global_rect().get_center())
		check(not lore.note_open() and not descent._chart_open, "a press anywhere closes the note, and presses nothing under it")
	## Escape closes it too, before it is the way into the menu.
	lore.open_note("QUARRY")
	await _frames(2)
	check(lore.note_open(), "the note opens again when asked")
	await _key(KEY_ESCAPE)
	check(not lore.note_open() and not app.menu.is_open(), "Escape closes the note and does not open the menu")
	descent.command.disconnect(heard)
	check(sent.is_empty(), "none of it sends the run a command (%s)" % str(sent))
	## With no press, the words go after their six seconds.
	lore.say("ARDOR", DeepLore.line("ARDOR", "woken"))
	await _frames(2)
	lore.tick(LoreLines.SAY_HOLD - 0.5)
	check(lore.plate() != null, "with no press the words are still up near six seconds on")
	lore.tick(0.6)
	lore.tick(LoreLines.SAY_OUT + 0.05)
	check(lore.plate() == null, "and gone after six")

func _next_runs() -> void:
	## The next run says the next line due there, the tag is not offered again, and once a
	## delver has nothing left for a room they say nothing.
	var descent: Control = await _set_out("ARDOR", 9102)
	var lore = descent._lore()
	await _take_stake()
	await _spoken(lore)
	var plate = lore.plate()
	check(plate != null and plate.words.text == DeepLore.line("ARDOR", "own"), "the next run down, Ardor says the Quarry's own line (%s)" % (plate.words.text if plate != null else "nothing"))
	check(DeepLore.heard(_saved(), "ARDOR", "own"), "and it is saved")
	await _wait(LoreLines.TAG_WAIT + 0.2)
	check(lore.tag() == null, "found once, the Quarry's notice is not offered again")
	descent = await _set_out("ARDOR", 9103)
	lore = descent._lore()
	await _take_stake()
	await _spoken(lore)
	check(lore.plate() == null and DeepLore.heard_count(app.profile, "ARDOR") == 2, "a third run finds Ardor with nothing more to say in the Quarry")

func _picked_up_again() -> void:
	## A run picked up again (the app binds the screen, then shows the saved state): nothing is
	## said part way down a mine, nor in a first room the party had already walked into.
	var descent: Control = await _set_out("PUCK", 9104)
	var lore = descent._lore()
	await _take_stake()
	await _spoken(lore)
	check(lore.plate() != null and lore.plate().words.text == DeepLore.line("PUCK", "woken"), "Puck's first words, the first time down")
	## In the first room again, with a line still due there (Puck's is the Quarry's).
	app.profile.lore.found.erase("QUARRY")
	check(DeepLore.due(app.profile, "PUCK", {"kind": "mine", "mine": "QUARRY"}) == "hall", "Puck has a line for the Quarry still unheard")
	descent.bind(app.session.local_id, app.session.forecast)
	descent.show_state(app.session.run)
	await _spoken(lore)
	check(lore.plate() == null and not DeepLore.heard(app.profile, "PUCK", "hall"), "picked up again in the first room, the delver is not woken twice")
	await _wait(LoreLines.TAG_WAIT + 0.2)
	check(lore.tag() != null, "though the room's tag still stands there, not found yet")
	## Part way down the mine.
	var deep: Dictionary = app.session.run.duplicate(true)
	deep.depth = 3
	DeepDescent._offer_tunnels(deep, DeepDescent.streams_of(deep))
	descent.bind(app.session.local_id, app.session.forecast)
	descent.show_state(deep)
	await _spoken(lore)
	await _wait(LoreLines.TAG_WAIT + 0.2)
	check(lore.plate() == null and lore.tag() == null and not DeepLore.heard(app.profile, "PUCK", "hall"), "picked up again part way down a mine, nothing is said and nothing stands in the room")
	## And walked into afresh, the line is said.
	descent = await _set_out("PUCK", 9105)
	lore = descent._lore()
	await _take_stake()
	await _spoken(lore)
	check(lore.plate() != null and lore.plate().words.text == DeepLore.line("PUCK", "hall") and DeepLore.heard(app.profile, "PUCK", "hall"), "the next run walked into the Quarry, Puck says it")
	DeepLore.find(app.profile, "QUARRY")

# --- a keystone ----------------------------------------------------------------------------------------

func _keystone() -> void:
	var descent: Control = await _set_out("CADENCE", 9106)
	var lore = descent._lore()
	var me_id: String = app.session.local_id
	await _take_stake()
	await _spoken(lore)
	check(lore.plate() != null and lore.plate().words.text == DeepLore.line("CADENCE", "woken"), "Cadence's first words")
	check(DeepDescent.keystones_on(app.session.run), "the run sets out with keystones")
	## A vein with its key rock, struck until the keystone is out.
	var run: Dictionary = app.session.run
	run.depth = 3
	run.phase = "chamber"
	run.chamber = {"kind": "vein", "depth": 3, "settled": false}
	DeepDescent._dig_vein(run, DeepDescent.streams_of(run), false)
	var rock: Dictionary = DeepDescent.key_rock(run)
	run.players[0].strikes = 5
	descent.show_state(run)
	await _frames(3)
	check(lore.plate() == null, "walking on puts the first words away")
	var guard: int = 0
	while DeepDescent.keystone_pending(run).is_empty() and guard < 9:
		guard += 1
		DeepDescent.command(run, me_id, {"kind": "strike", "spot": int(rock.spot)})
	check(not DeepDescent.keystone_pending(run).is_empty(), "the key rock gives up its keystone")
	descent.show_state(run)
	await _spoken(lore)
	var card: Node = descent.find_child("KeystoneCard", true, false)
	check(card != null and lore.plate() == null and not DeepLore.heard(app.profile, "CADENCE", "hall"), "while the freed keystone's card is up, nobody speaks")
	## Left in its rock, there is nothing to say of it.
	var left: Dictionary = run.duplicate(true)
	DeepDescent.command(left, me_id, {"kind": "keystone", "choice": "leave"})
	descent.show_state(left)
	await _spoken(lore)
	check(lore.plate() == null and not DeepLore.heard(app.profile, "CADENCE", "hall"), "a keystone left in its rock is not spoken of")
	## Taken: the card goes, and whoever cut it has a word.
	descent.show_state(run)
	await _frames(2)
	check(DeepDescent.command(run, me_id, {"kind": "keystone", "choice": "take"}).ok and DeepDescent.keystone_state(run, str(run.mine)) == "taken", "the party takes the keystone")
	descent.show_state(run)
	await _spoken(lore)
	var plate = lore.plate()
	check(plate != null and plate.words.text == DeepLore.line("CADENCE", "hall") and plate.who.text == "Cadence", "the keystone taken and its card gone, Cadence says his line (%s)" % (plate.words.text if plate != null else "nothing"))
	check(DeepLore.heard(app.profile, "CADENCE", "hall") and DeepLore.heard(_saved(), "CADENCE", "hall"), "heard and saved")
	_plate_stands(lore, descent, "a vein, a keystone taken")
	descent.show_state(run)
	await _frames(3)
	check(lore.plate() == plate, "and not said twice of the same keystone")

# --- the hall with the Rift's door ------------------------------------------------------------------------

func _gate() -> void:
	var descent: Control = await _set_out("RUE", 9107)
	var lore = descent._lore()
	var me_id: String = app.session.local_id
	await _take_stake()
	await _spoken(lore)
	check(lore.plate() != null and lore.plate().words.text == DeepLore.line("RUE", "woken"), "Rue's first words")
	var run: Dictionary = app.session.run
	_boss_hall(run, me_id)
	check(descent._place_of(run).has("door"), "the last mine's beaten boss hall has the Rift's door")
	## The boss just dead: its pedestals. The tag stands there already, and nobody speaks.
	DeepDescent._offer_hoard(run)
	descent.show_state(run)
	await _spoken(lore)
	await _wait(LoreLines.TAG_WAIT + 0.3)
	check(str(run.phase) == "hoard" and lore.plate() == null and not DeepLore.heard(app.profile, "RUE", "gate"), "over the hoard's pedestals nobody speaks")
	check(lore.tag() != null and lore.tag().text == str(DeepLore.found_line(DeepLore.GATE).tag), "the gate's tag stands in the hall from the moment its boss is dead")
	_tag_stands(lore, descent, "the door hall's hoard")
	var stood: Button = lore.tag()
	## The hall the player's, the beaten mine's sheet waiting its turn: the delver's word first.
	run.phase = "landing"
	run.hoard = {}
	descent.conquered(str(run.mine), [], 0, app.profile)
	descent.show_state(run)
	await _spoken(lore)
	var plate = lore.plate()
	check(plate != null and plate.words.text == DeepLore.line("RUE", "gate"), "in the hall with the Rift's door, Rue says the gate's line (%s)" % (plate.words.text if plate != null else "nothing"))
	check(DeepLore.heard(app.profile, "RUE", "gate") and DeepLore.heard(_saved(), "RUE", "gate"), "heard and saved")
	check(descent._conquest_item.is_empty() and not descent._news.is_empty(), "the beaten mine's sheet waits while the delver speaks")
	_plate_stands(lore, descent, "the door's hall")
	await _wait(LoreLines.TAG_WAIT + 0.3)
	check(lore.tag() == stood and stood.modulate.a > 0.9, "the tag stays through the hall's two beats")
	_tag_stands(lore, descent, "the door's hall")
	check(not DeepLore.found(app.profile, DeepLore.GATE), "never pressed, the gate's line is not found")
	## The next press lets the sheet through.
	await _press(Vector2(canvas.x * 0.5, descent._body.get_global_rect().position.y + 4.0))
	await _wait(LoreLines.SAY_OUT + 0.2)
	## (Headless the sheet itself never opens; the hall keeps what it was shown for.)
	check(lore.plate() == null and not descent._conquest_item.is_empty() and descent._news.is_empty(), "the words gone, the beaten mine's sheet has its turn")
	## Once a run.
	descent.show_state(run)
	await _spoken(lore)
	check(lore.plate() == null and DeepLore.heard_count(app.profile, "RUE") == 2, "the gate's line is said once")
	## The tag pressed in the hall.
	var tag: Button = lore.tag()
	if tag != null:
		tag.pressed.emit()
		await _frames(2)
	check(lore.note_open() and DeepLore.found(_saved(), DeepLore.GATE), "the gate's tag opens its note, found and saved")
	_note_stands(lore, DeepLore.found_line(DeepLore.GATE), "the gate's note")
	## The party moves on under an open note: it is put away.
	var gone: Dictionary = run.duplicate(true)
	gone.phase = "over"
	gone.outcome = "conquered"
	lore.open_note(DeepLore.GATE)
	await _frames(1)
	descent.show_state(gone)
	await _frames(2)
	check(not lore.note_open() and lore.tag() == null and lore.plate() == null, "the run moved on, the note is put away with the room")
	descent.show_state(run)
	await _frames(2)

# --- fights and sheets --------------------------------------------------------------------------------------

func _fights_and_sheets() -> void:
	## A sheet over the room holds a line back until the room is the player's again.
	var descent: Control = await _set_out("FLORIN", 9108)
	var lore = descent._lore()
	descent.open_bench("")
	await _take_stake()
	await _spoken(lore)
	check(str(app.session.run.phase) == "tunnels" and descent._bench.is_open() and lore.plate() == null and not DeepLore.heard(app.profile, "FLORIN", "woken"), "under the open bench the line waits")
	descent._bench.close()
	await _spoken(lore)
	check(lore.plate() != null and lore.plate().words.text == DeepLore.line("FLORIN", "woken"), "the bench shut, Florin says it")
	## A sheet opened over the words drops them.
	descent.open_bench("")
	await _frames(3)
	check(lore.plate() == null, "a sheet opened over the words puts them away at once")
	descent._bench.close()
	await _frames(3)
	check(lore.plate() == null, "and they do not come back")
	## A fight: no words, no tag.
	descent = await _set_out("VESPER", 9109)
	lore = descent._lore()
	await _take_stake()
	await _spoken(lore)
	check(lore.plate() != null and lore.plate().words.text == DeepLore.line("VESPER", "woken"), "Vesper's first words")
	app.profile.lore.found.erase("QUARRY")
	descent.show_state(app.session.run)
	await _wait(LoreLines.TAG_WAIT + 0.2)
	check(lore.tag() != null, "with the Quarry's notice unfound again, its tag stands")
	var fight: Dictionary = app.session.run.duplicate(true)
	fight.depth = 1
	fight.phase = "chamber"
	fight.chamber = {"kind": "fight", "depth": 1, "settled": false}
	DeepDescent._start_fight(fight, DeepDescent.streams_of(fight), false, "")
	descent.show_state(fight)
	await _frames(4)
	check(DeepDescent.in_battle(fight) and lore.plate() == null and lore.tag() == null, "a fight: the words and the tag are gone")
	lore.say("VESPER", DeepLore.line("VESPER", "own"))
	await _frames(3)
	check(lore.plate() == null, "and nothing said stays up over a fight")
	DeepLore.find(app.profile, "QUARRY")

# --- a party ---------------------------------------------------------------------------------------------

func _party() -> void:
	## Only the delver this player plays speaks, into this player's profile, whoever else is down
	## there; and the plate stands clear of the party's seat tabs, its tail at the reader's own.
	app.profile.lore = {"heard": {}, "found": []}
	var descent: Control = await _set_out("VESPER", 9110)
	var lore = descent._lore()
	await _take_stake()
	var shared: Dictionary = _party_of(app.session.run, 4)
	descent.show_state(shared)
	await _spoken(lore)
	var plate = lore.plate()
	check(plate != null and plate.who.text == "Vesper" and plate.words.text == DeepLore.line("VESPER", "woken"), "in a party of four the reader's own delver speaks")
	check(app.profile.lore.heard.keys() == ["VESPER"], "and nobody else's lines are heard (%s)" % str(app.profile.lore.heard.keys()))
	check(descent._run_dock.speaker().tabs.size() == 4, "the party's four seat tabs stand on the dock")
	_plate_stands(lore, descent, "a party of four")
	await _wait(LoreLines.TAG_WAIT + 0.3)
	_tag_stands(lore, descent, "a party of four")
	## The longest lines beside the tabs.
	for said in [["CADENCE", "own"], ["RUE", "gate"], ["VESPER", "hall"]]:
		lore.say(str(said[0]), DeepLore.line(str(said[0]), str(said[1])))
		await _frames(3)
		_plate_stands(lore, descent, "a party of four, %s's %s line" % [str(said[0]).capitalize(), str(said[1])])
	## Two seats.
	descent.show_state(_party_of(app.session.run, 2))
	await _frames(3)
	lore.say("VESPER", DeepLore.line("PUCK", "gate"))
	await _frames(3)
	_plate_stands(lore, descent, "a party of two")
	descent.show_state(app.session.run)
	await _frames(3)

# --- the longest lines ---------------------------------------------------------------------------------------

func _longest() -> void:
	## Every line of every delver on the plate, every found line's tag and note: none cut off,
	## all on the screen and clear of the dock and the room's head.
	var descent: Control = app.descent
	var lore = descent._lore()
	descent.show_state(app.session.run)
	await _frames(3)
	var longest: int = 0
	for key in DeepContent.section("characters"):
		for slot in DeepLore.slots(str(key)):
			var line: String = DeepLore.line(str(key), slot)
			longest = maxi(longest, line.length())
			lore.say(str(key), line)
			await _frames(3)
			_plate_stands(lore, descent, "%s's %s line" % [str(key).capitalize(), slot])
	check(longest >= 110, "the longest lines were among them (%d letters)" % longest)
	lore._drop_plate()
	app.profile.lore.found = []
	for place in DeepLore.places():
		var found: Dictionary = DeepLore.found_line(str(place))
		lore._close_tag()
		lore._sync_tag(str(place))
		await _frames(2)
		lore.tick(LoreLines.TAG_WAIT + 0.3)
		await _frames(1)
		check(lore.tag() != null and lore.tag().text == str(found.tag), "%s has its tag" % str(place))
		_tag_stands(lore, descent, "the tag of %s" % str(place))
		lore.open_note(str(place))
		await _frames(3)
		_note_stands(lore, found, "the note of %s" % str(place))
		lore.close_note()
		await _frames(2)
	check(DeepLore.places().all(func(place: Variant) -> bool: return DeepLore.found(app.profile, str(place))), "every note opened is found")
