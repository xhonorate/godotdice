extends SceneTree
## The shards at home and the stills (docs/SHARDS.md, December 17, 2026), on the desk and on the
## phone: a sleeping delver's page with none to three pieces of their stone, whole, and awake; the
## line-up's pips and its count; waking from the key and from the stone; two whole stones woken in
## the order they were finished, the workshop opening on the first; the still's clock, its press,
## its keys and Skip; the gate's still once, after the door's own scene, with the Rift line waiting
## for it; and nothing of the old rule (a boss brings a delver) left at home.

const Stills = preload("res://view/ui/stills.gd")
const Roster = preload("res://view/home/roster.gd")
const DelversPage = preload("res://view/home/delvers_page.gd")
const RiftScene = preload("res://view/run/rift_scene.gd")
const LoreLines = preload("res://view/run/parts/lore_lines.gd")

var checks: int = 0
var failures: Array = []
var screen: SubViewport
var canvas: Vector2

func _init() -> void:
	_test_words()
	_test_no_boss_rule()
	await _layout(false)
	await _layout(true)
	print("Shards at home: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _layout(phone: bool) -> void:
	## One layout: the app on its own canvas, a profile with Ardor alone awake.
	var form: String = "the phone" if phone else "the desk"
	if phone:
		OS.set_environment("DEEPCUT_FORM", "phone")
	else:
		OS.unset_environment("DEEPCUT_FORM")
		## The smallest window's text, where the desk's pages are at their fullest (tests/test_fit.gd).
		DeepUi.text_scale = 0.64
	if node_added.is_connected(DeepUi.lean_watch):
		node_added.disconnect(DeepUi.lean_watch)
	DeepSaveStore.override_directory = "user://test_shards_home" + ("_phone" if phone else "")
	var scratch := DeepSaveStore.new()
	for file in ["profile.json", "settings.json", "run.json"]:
		scratch.remove(file)
	canvas = Vector2(DeepUi.PHONE_CANVAS) if phone else Vector2(1600, 900)
	screen = SubViewport.new()
	screen.size = Vector2i(canvas)
	root.add_child(screen)
	var app: Control = load("res://view/app.gd").new()
	screen.add_child(app)
	await process_frame
	if phone:
		DeepUi.desk_insets(canvas.y)
	check(DeepUi.phone == phone, "%s's layout is the one drawn" % form)
	check(DeepProfile.unlocked_characters(app.profile) == ["ARDOR"], "%s: a new profile has Ardor alone awake" % form)
	await _sleeping(app, phone, form)
	await _lineup(app, phone, form)
	await _wakings(app, phone, form)
	await _still_clock(app, phone, form)
	await _gate(app, phone, form)
	app.queue_free()
	screen.queue_free()
	OS.unset_environment("DEEPCUT_FORM")
	DeepUi.text_scale = 1.0
	await process_frame

# --- the words, and the old rule gone ------------------------------------------------------------------

func _test_words() -> void:
	check(Roster.unlock_hint("VESPER") == "Asleep until her Birthstone is whole: three pieces, all in the Seeps", "Vesper's hint: %s" % Roster.unlock_hint("VESPER"))
	check(Roster.unlock_hint("CADENCE") == "Asleep until his Birthstone is whole: three pieces, all in the Glass Veins", "Cadence's hint: %s" % Roster.unlock_hint("CADENCE"))
	check(Roster.unlock_hint("ARDOR").is_empty(), "Ardor, awake from the start, has no hint")
	check(Roster.pronoun("ARDOR", 2) == "their" and Roster.pronoun("FLORIN", 1) == "him" and Roster.pronoun("PUCK", 0) == "she", "the owner's pronouns for the six")
	for key in DeepContent.characters_in_unlock_order():
		var who: String = str(key)
		if who == DeepContent.starter_character():
			continue
		var hall: String = DeepProfile.shard_hall(who)
		check(not hall.is_empty() and Stills.hall_of(who) == str(DeepContent.section("lore").delvers[who].home), "%s's waking is pictured over their own hall (%s)" % [who, Stills.hall_of(who)])
		check(ResourceLoader.exists(Stills.picture_path(Stills.waking(who))) and ResourceLoader.exists(Stills.stone_path(who)), "%s's hall and stone pictures are kept in assets/stills" % who)
		check(Stills.lines(Stills.waking(who)) == [str(DeepContent.section("lore").stills.wakings[who])], "%s's waking says the line in lore.stills.wakings" % who)
	check(Stills.lines(Stills.gate()) == Array(DeepContent.section("lore").stills.gate).map(func(l: Variant) -> String: return str(l)) and Stills.lines(Stills.gate()).size() == 2, "the gate's still says the two lines of lore.stills.gate, in order")
	for form in ["desk", "phone"]:
		check(ResourceLoader.exists(Stills.ART + "gate_%s.jpg" % form), "the gate's %s picture is kept" % form)
	## The reading time: 4 s and 1 s for every 4 words.
	var spec: Dictionary = Stills.waking("VESPER")
	var count: int = str(Stills.lines(spec)[0]).split(" ", false).size()
	check(Stills.words(spec) == count and is_equal_approx(Stills.reading_time(spec), 4.0 + float(count) / 4.0), "a still stays 4 s and 1 s for every 4 words (%d words, %.2f s)" % [count, Stills.reading_time(spec)])

func _test_no_boss_rule() -> void:
	## Nothing at home reads the old rule (the Nth different boss brings the Nth delver).
	var said: Array = []
	for folder in ["res://view/home", "res://view/phone"]:
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			var text: String = FileAccess.get_file_as_string(folder.path_join(file))
			for word in ["bosses_to_meet", "bosses_beaten", "_bring_lapidaries", "lapidary_boss_mine", "Joins once", "beaten the bosses"]:
				if text.contains(word):
					said.append("%s says %s" % [file, word])
	check(said.is_empty(), "no old boss rule is left at home: %s" % ", ".join(said))
	## And bosses beaten wake nobody.
	var profile: Dictionary = DeepProfile.new_profile()
	for mine in DeepContent.mines_in_order():
		DeepProfile.grant_conquest(profile, str(mine), 0)
	check(DeepProfile.unlocked_characters(profile) == ["ARDOR"], "every boss beaten wakes nobody (%s)" % str(DeepProfile.unlocked_characters(profile)))
	## A delver's page says nothing of bosses bringing anyone.
	check(not Roster.unlock_hint("VESPER").contains("boss") and not Roster.unlock_progress("VESPER", profile).contains("beaten"), "the hint and the progress speak of pieces, not bosses")

# --- a sleeping delver's page ------------------------------------------------------------------------

func _sleeping(app: Control, phone: bool, form: String) -> void:
	var home: Control = app.home
	var profile: Dictionary = app.profile
	var who: String = "VESPER"
	home.open("delvers")
	## None of three, then each source in a mixed order: what is lit follows what is found.
	var order: Array = ["vein", "boss", "elite"]
	for count in range(4):
		if count > 0:
			check(DeepProfile.grant_shard(profile, who, str(order[count - 1])), "%s: the %s piece is granted" % [form, str(order[count - 1])])
		home._roster_pick = who
		home.open("delvers", true)
		await _frames(2)
		var found: Array = DeepProfile.shards(profile, who)
		var whole: bool = count == 3
		var title: Node = home.find_child("AsleepTitle", true, false)
		check(title is Label and (title as Label).text == ("Whole" if whole else "Asleep"), "%s, %d of 3: it says %s (%s)" % [form, count, "Whole" if whole else "Asleep", _said(title)])
		check(home.find_child("LockedTitle", true, false) == null and home.find_child("UnlockHint", true, false) == null and _said(home).findn("locked") < 0,
			"%s, %d of 3: no Locked, no padlock's words" % [form, count])
		var stone: Node = home.find_child("ShardStone", true, false)
		check(stone is Control and home.find_child("DelverFrame", true, false).is_ancestor_of(stone), "%s, %d of 3: the stone in pieces stands in the frame" % [form, count])
		if stone is Control:
			for source in DeepProfile.SHARD_SOURCES:
				check(bool(stone.call("lit", str(source))) == found.has(source), "%s, %d of 3: the %s piece is %s" % [form, count, str(source), "lit" if found.has(source) else "dark"])
			check(stone.get("_art") != null, "%s: the stone's picture is drawn in the pieces" % form)
			check(bool(stone.get("whole")) == whole and ((stone as Control).mouse_filter == Control.MOUSE_FILTER_STOP) == whole, "%s, %d of 3: the stone is pressed only once whole" % [form, count])
		var said: Node = home.find_child("PiecesCount", true, false)
		check(said is Label and (said as Label).text == "%d of 3 pieces" % count, "%s: the plate counts %d of 3 pieces (%s)" % [form, count, _said(said)])
		var pips: Node = home.find_child("PiecesPlate", true, false).find_child("ShardPips", true, false) if home.find_child("PiecesPlate", true, false) != null else null
		check(pips != null and (pips.get("lit") as Array).count(true) == count, "%s: %d pips lit in the stone's color" % [form, count])
		var where: Node = home.find_child("WherePlate", true, false)
		if whole:
			check(where == null, "%s: a whole stone has no plate of where to look" % form)
			var wake_key: Node = home.find_child("WakeDelver", true, false)
			check(wake_key is Button and (wake_key as Button).text == "WAKE VESPER", "%s: the whole stone offers Wake Vesper (%s)" % [form, _said(wake_key)])
			var or_stone: Node = home.find_child("OrStone", true, false)
			check(or_stone is Label and (or_stone as Label).text == ("or tap her stone" if phone else "or press her stone"), "%s: and says the stone wakes her too (%s)" % [form, _said(or_stone)])
			if phone and wake_key is Control:
				check((wake_key as Control).size.y >= DeepUi.pt(44) - 0.5, "the phone's Wake key is 44 points tall (%d)" % int((wake_key as Control).size.y))
		else:
			check(where != null and home.find_child("WakeDelver", true, false) == null, "%s, %d of 3: where to look, and no Wake key" % [form, count])
			if where != null:
				for source in DeepProfile.SHARD_SOURCES:
					var row: Node = where.find_child("Source_" + str(source), true, false)
					check(row != null and bool(row.get_meta("found", false)) == found.has(source) and (row.find_child("Tick", true, false) != null) == found.has(source),
						"%s, %d of 3: the %s line is %s" % [form, count, str(source), "ticked" if found.has(source) else "open"])
				var boss_line: String = _said(where.find_child("Source_boss", true, false))
				check(boss_line.contains("Its boss") and not boss_line.contains(str(DeepContent.creature("THE_UNDERTOW").get("name", "?"))), "%s: a boss not met is not named (%s)" % [form, boss_line])
				check(_said(where).contains("the Seeps") and _said(home).contains("Three pieces wake her."), "%s: the plate names the hall, and three pieces wake her" % form)
		await _fits(screen, "%s: Vesper asleep with %d of 3 pieces" % [form, count])
	## The boss met: its line names it.
	var met: Dictionary = {"met": 1, "slain": 0, "lost": 0, "mines": {"SEEPS": 1}}
	var keep: Dictionary = profile.shards.duplicate(true)
	profile.shards.erase(who)
	profile.shards_whole = []
	profile.bestiary["THE_UNDERTOW"] = met
	home.open("delvers", true)
	await _frames(2)
	var named: String = _said(home.find_child("Source_boss", true, false))
	check(named.begins_with(str(DeepContent.creature("THE_UNDERTOW").get("name", "?"))), "%s: a boss met is named on its line (%s)" % [form, named])
	profile.bestiary.erase("THE_UNDERTOW")
	profile.shards = keep
	profile.shards_whole = [who]
	## Every sleeper with two pieces, then whole: each page holds its plates.
	for key in DeepContent.characters_in_unlock_order():
		var other: String = str(key)
		if other == "ARDOR" or other == who:
			continue
		DeepProfile.grant_shard(profile, other, "boss")
		DeepProfile.grant_shard(profile, other, "elite")
		home._roster_pick = other
		home.open("delvers", true)
		await _fits(screen, "%s: %s asleep with 2 of 3" % [form, other])
	## Whole: Vesper's page again, and the others' stones taken back for what follows.
	for key in ["CADENCE", "RUE", "PUCK", "FLORIN"]:
		profile.shards.erase(key)
	home._roster_pick = who
	home.open("delvers", true)
	await _fits(screen, "%s: Vesper's whole stone" % form)

# --- the line-up -------------------------------------------------------------------------------------

func _lineup(app: Control, phone: bool, form: String) -> void:
	var home: Control = app.home
	var profile: Dictionary = app.profile
	DeepProfile.grant_shard(profile, "RUE", "boss")
	home._roster_pick = "ARDOR"
	home.open("delvers", true)
	await _frames(2)
	for key in DeepContent.characters_in_unlock_order():
		var who: String = str(key)
		var tile: Node = home.find_child("Delver_" + who, true, false)
		check(tile is Button, "%s: %s has a tile" % [form, who])
		if not tile is Button:
			continue
		var pips: Node = tile.find_child("ShardPips", true, false)
		var said: String = _said(tile.find_child("Pieces", true, false))
		if who == "ARDOR":
			check(pips == null and tile.find_child("Pieces", true, false) == null, "%s: Ardor's tile has no pips" % form)
			continue
		var count: int = DeepProfile.shard_count(profile, who)
		var whole: bool = DeepProfile.stone_whole(profile, who)
		check(pips != null and (pips.get("lit") as Array).count(true) == count, "%s: %s's tile shows %d pips lit" % [form, who, count])
		var want: String = "Whole" if whole else (("%d/3" if phone else "%d of 3") % count)
		check(said == want, "%s: %s's tile says %s (%s)" % [form, who, want, said])
		check((tile.find_child("WholeDot", true, false) != null) == whole, "%s: %s's tile %s the gold dot" % [form, who, "wears" if whole else "has no"])
		check(not _said(tile).contains("Locked"), "%s: %s's tile no longer says Locked" % [form, who])
	if not phone:
		var count_node: Node = home.find_child("DelverCount", true, false)
		check(_said(count_node) == "1 of 6 awake", "the desk counts 1 of 6 awake (%s)" % _said(count_node))
	profile.shards.erase("RUE")

# --- waking ------------------------------------------------------------------------------------------

func _wakings(app: Control, phone: bool, form: String) -> void:
	var home: Control = app.home
	var profile: Dictionary = app.profile
	## From the key: Vesper's stone is whole.
	check(DeepProfile.stone_whole(profile, "VESPER"), "%s: Vesper's stone is whole" % form)
	home._roster_pick = "VESPER"
	home.open("delvers", true)
	await _frames(2)
	var wake_key: Node = home.find_child("WakeDelver", true, false)
	check(wake_key is Button, "%s: the Wake key is up" % form)
	if wake_key is Button:
		(wake_key as Button).pressed.emit()
	await _frames(2)
	check(DeepProfile.unlocked_characters(profile).has("VESPER") and not DeepProfile.stone_whole(profile, "VESPER"), "%s: the key wakes Vesper" % form)
	check(Stills.showing() and str(_now().get("kind", "")) == "waking" and str(_now().get("character", "")) == "VESPER", "%s: her waking still plays" % form)
	check(home.find_child("GoDownAs", true, false) != null and home.find_child("AsleepTitle", true, false) == null, "%s: under it her page shows her awake, Go down as Vesper" % form)
	var still = Stills.current()
	if still != null:
		check(screen.is_ancestor_of(still), "%s: the still plays on the workshop's own screen" % form)
		check(_said(still.find_child("Name", true, false)) == "Vesper" and _said(still.find_child("Title", true, false)) == "the Rogue" and _said(still.find_child("Line", true, false)) == str(DeepContent.section("lore").stills.wakings.VESPER),
			"%s: the still names her, her calling, and her line" % form)
		check(still.find_child("Stone", true, false) is TextureRect and (still.find_child("Stone", true, false) as TextureRect).texture != null and (still.find_child("Picture", true, false) as TextureRect).texture != null,
			"%s: her Birthstone over the Seeps, both pictures loaded" % form)
		still.advance(Stills.FADE + Stills.WRITE_IN + 0.1)
		await _fits(still, "%s: Vesper's waking still" % form)
		check(_inside(still.find_child("Writing", true, false), canvas), "%s: the still's writing stands on the screen" % form)
		still.advance(60.0)
		await _frames(1)
	check(not Stills.showing(), "%s: the still moves on" % form)
	## From the stone: Rue's stone made whole, pressed.
	for source in DeepProfile.SHARD_SOURCES:
		DeepProfile.grant_shard(profile, "RUE", str(source))
	home._roster_pick = "RUE"
	home.open("delvers", true)
	await _frames(2)
	var stone: Node = home.find_child("ShardStone", true, false)
	check(stone is Control and bool(stone.get("whole")), "%s: Rue's whole stone is in her frame" % form)
	if stone is Control:
		var down := InputEventMouseButton.new()
		down.button_index = MOUSE_BUTTON_LEFT
		down.pressed = true
		down.position = (stone as Control).size * 0.5
		stone.call("_gui_input", down)
		var up := down.duplicate() as InputEventMouseButton
		up.pressed = false
		stone.call("_gui_input", up)
		if phone:
			var face: Rect2 = (stone as Control).get_global_rect()
			check(face.size.x >= DeepUi.pt(44) and face.size.y >= DeepUi.pt(44), "the phone's stone is a finger's reach to tap (%s)" % str(face.size))
	await _frames(2)
	check(DeepProfile.unlocked_characters(profile).has("RUE") and Stills.showing(), "%s: a press on the whole stone wakes Rue and plays her still" % form)
	if Stills.showing():
		Stills.current().call("skip")
	await _frames(1)
	## Two whole stones, finished Puck then Cadence: the workshop opens on Puck's page coming home,
	## and once Puck is woken the page turns to Cadence.
	for key in ["PUCK", "CADENCE"]:
		for source in DeepProfile.SHARD_SOURCES:
			DeepProfile.grant_shard(profile, key, str(source))
	check(DeepProfile.whole_stones(profile) == ["PUCK", "CADENCE"], "%s: the two stones in the order they were finished (%s)" % [form, str(DeepProfile.whole_stones(profile))])
	home.open("bestiary")
	home.open("descend", false, false)
	home._render()
	await _frames(2)
	check(str(home.tab) == "delvers" and home._roster_pick == "PUCK" and home.find_child("WakeDelver", true, false) != null, "%s: coming home, the workshop opens on Puck's page (%s, %s)" % [form, home.tab, home._roster_pick])
	(home.find_child("WakeDelver", true, false) as Button).pressed.emit()
	await _frames(1)
	if Stills.showing():
		Stills.current().call("press")
		Stills.current().call("press")
	await _frames(2)
	check(DeepProfile.unlocked_characters(profile).has("PUCK") and not Stills.showing(), "%s: Puck woke and her still has gone" % form)
	check(home._roster_pick == "CADENCE" and home.find_child("WakeDelver", true, false) != null and str(home.find_child("WakeDelver", true, false).get("text")) == "WAKE CADENCE",
		"%s: the page turns to Cadence, the next whole stone (%s)" % [form, home._roster_pick])
	## Descend is a press away: the workshop does not open on him again.
	home.open("descend")
	await _frames(1)
	check(str(home.tab) == "descend", "%s: Descend opens once the workshop has shown the whole stones (%s)" % [form, home.tab])
	home._roster_pick = "CADENCE"
	home.open("delvers", true)
	(home.find_child("WakeDelver", true, false) as Button).pressed.emit()
	if Stills.showing():
		Stills.current().call("skip")
	await _frames(1)
	check(DeepProfile.whole_stones(profile).is_empty() and DeepProfile.unlocked_characters(profile).size() == 5, "%s: five awake, no whole stone left" % form)
	await _fits(screen, "%s: Cadence awake" % form)

# --- the still's clock, press, keys and Skip -------------------------------------------------------

func _still_clock(app: Control, phone: bool, form: String) -> void:
	var ended: Array = []
	var spec: Dictionary = Stills.waking("FLORIN")
	var still = Stills.play([spec], func() -> void: ended.append("one"), app)
	still.set_process(false)
	await _frames(1)
	var ink: ColorRect = still.find_child("Ink", true, false)
	var writing: Control = still.find_child("Writing", true, false)
	check(ink.color.a > 0.99 and writing.modulate.a < 0.01, "%s: a still starts as ink, its writing hidden" % form)
	still.advance(0.3)
	check(absf(ink.color.a - 0.5) < 0.02 and writing.modulate.a < 0.01, "%s: half way through the 0.6 s fade the ink is half lifted (%.2f), the writing not up" % [form, ink.color.a])
	still.advance(0.35)
	check(ink.color.a < 0.01 and writing.modulate.a < 0.5, "%s: the picture is up, the writing comes after" % form)
	## A press while the writing comes up shows it at once, and does not move on.
	still.press()
	check(writing.modulate.a > 0.99 and not bool(still.get("done")), "%s: a press shows the writing at once and stays" % form)
	var hint: Node = still.find_child("Hint", true, false)
	check(_said(hint) == ("Tap to continue" if phone else "Click to continue"), "%s: it says %s" % [form, _said(hint)])
	var skip_key: Node = still.find_child("SkipKey", true, false)
	if phone:
		check(skip_key is Button and (skip_key as Control).size.y >= DeepUi.pt(44) - 0.5, "the phone's Skip key is 44 points tall")
		if skip_key is Control:
			var box: Rect2 = (skip_key as Control).get_global_rect()
			check(box.end.x <= canvas.x - DeepUi.safe_right + 0.5 and box.end.y <= canvas.y - DeepUi.safe_bottom + 0.5, "the phone's Skip key stands inside the safe area (%s)" % str(box))
	else:
		check(skip_key == null, "the desk's single still has no Skip key: Esc skips")
	await _fits(still, "%s: Florin's waking still" % form)
	## A second press moves on: this one was alone, so it ends, and `after` is called once.
	still.press()
	check(bool(still.get("done")) and not bool(still.get("skipped")) and ended == ["one"], "%s: the next press moves on and the still ends (%s)" % [form, str(ended)])
	await _frames(1)
	## It moves on by itself after its reading time, and not before.
	var timed = Stills.play([spec], Callable(), app)
	timed.set_process(false)
	await _frames(1)
	timed.advance(Stills.reading_time(spec) - 0.05)
	check(not bool(timed.get("done")), "%s: up until its reading time" % form)
	timed.advance(0.1)
	check(bool(timed.get("done")), "%s: gone after it (%.2f s)" % [form, Stills.reading_time(spec)])
	await _frames(1)
	## Keys: Space and Enter press it, Escape skips the whole list.
	var list: Array = []
	var two = Stills.play([Stills.waking("RUE"), Stills.gate()], func() -> void: list.append("two"), app)
	two.set_process(false)
	await _frames(1)
	two._input(_key(KEY_SPACE))
	check(int(two.get("index")) == 0 and two.written(), "%s: Space shows the writing" % form)
	two._input(_key(KEY_ENTER))
	check(int(two.get("index")) == 1 and str(two.spec().get("kind", "")) == "gate", "%s: Enter moves on to the next still" % form)
	await _frames(1)
	check(two.find_child("SkipKey", true, false) != null, "%s: a list of stills has its Skip key" % form)
	two._input(_key(KEY_ESCAPE))
	check(bool(two.get("done")) and bool(two.get("skipped")) and list == ["two"], "%s: Escape skips every still left, and `after` is called once" % form)
	await _frames(1)
	## A click (a tap) anywhere presses it.
	var clicked = Stills.play([spec], Callable(), app)
	clicked.set_process(false)
	await _frames(2)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = canvas * Vector2(0.3, 0.3)
	click.global_position = click.position
	screen.push_input(click)
	check(clicked.written() and not bool(clicked.get("done")), "%s: a click on the still shows its writing" % form)
	var lift := click.duplicate() as InputEventMouseButton
	lift.pressed = false
	screen.push_input(lift)
	await _frames(1)
	screen.push_input(click)
	check(bool(clicked.get("done")), "%s: and the next moves on" % form)
	screen.push_input(lift)
	## On the phone, the Skip key.
	if phone:
		var keyed = Stills.play([spec, Stills.gate()], Callable(), app)
		await _frames(1)
		(keyed.find_child("SkipKey", true, false) as Button).pressed.emit()
		check(bool(keyed.get("done")) and bool(keyed.get("skipped")), "the phone's Skip key ends them all")
	await _frames(2)

# --- the gate's still --------------------------------------------------------------------------------

func _gate(app: Control, phone: bool, form: String) -> void:
	var profile: Dictionary = app.profile
	profile.erase(Stills.SEEN)
	## A sealed door plays no still.
	var sealed = RiftScene.new()
	sealed.kind = "sealed"
	app.add_child(sealed)
	sealed.call("_finish")
	await _frames(1)
	check(not Stills.showing() and not Stills.seen(profile, "gate"), "%s: a sealed door plays no still" % form)
	## The first door opened: after its scene, the gate's still, marked and saved.
	var opened = RiftScene.new()
	opened.kind = "open"
	app.add_child(opened)
	opened.call("_finish")
	await _frames(1)
	check(Stills.showing() and str(_now().get("kind", "")) == "gate", "%s: the door's scene ends on the gate's still" % form)
	check(Stills.seen(profile, "gate"), "%s: the profile keeps that it was seen" % form)
	var kept: Dictionary = DeepSaveStore.new().load_profile() if DeepSaveStore.new().has_method("load_profile") else {}
	if not kept.is_empty():
		check(Stills.seen(kept, "gate"), "%s: and it is saved" % form)
	var still = Stills.current()
	if still != null:
		var lines: Array = DeepContent.section("lore").stills.gate
		check(_said(still.find_child("Line1", true, false)) == str(lines[0]) and _said(still.find_child("Line2", true, false)) == str(lines[1]), "%s: the gate's two lines, in order" % form)
		check((still.find_child("Picture", true, false) as TextureRect).texture != null, "%s: over the open door" % form)
		still.advance(Stills.FADE + Stills.WRITE_IN + 0.1)
		await _fits(still, "%s: the gate's still" % form)
		## The Rift line waits for it: the room is not the player's while it is up.
		var stand := ScreenStandIn.new()
		app.add_child(stand)
		var dock := Control.new()
		stand.add_child(dock)
		stand._run_dock = dock
		stand.run = DeepDescent.new_run({"seed": 7, "players": [{"id": "p0", "character": "ARDOR", "name": "Player"}]})
		var part = LoreLines.new(stand)
		check(not part._room_free(), "%s: the Rift line waits while the gate's still is up" % form)
		still.skip()
		await _frames(1)
		check(part._room_free(), "%s: and is said once it has gone" % form)
		stand.queue_free()
	## Once only.
	var again = RiftScene.new()
	again.kind = "open"
	app.add_child(again)
	again.call("_finish")
	await _frames(1)
	check(not Stills.showing(), "%s: the second door opened plays no still" % form)
	await _frames(2)

class ScreenStandIn extends Control:
	## What the lore part reads of the run's screen to know whether the room is the player's.
	var run: Dictionary = {}
	var _walking: bool = false
	var _hold: Dictionary = {}
	var _twin_plate: Control = null
	var _find_plate: Control = null
	var _run_dock: Control = null
	func rift_playing() -> bool:
		return false
	func _keys_covered() -> bool:
		return false

# --- measuring -----------------------------------------------------------------------------------

func _now() -> Dictionary:
	## The still up now, as a spec.
	var up = Stills.current()
	return up.spec() if up != null else {}

func _key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event

func _inside(node: Node, room: Vector2) -> bool:
	return node is Control and Rect2(Vector2.ZERO, room).grow(1.5).encloses((node as Control).get_global_rect())

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _said(node: Node) -> String:
	## Every word a control shows, joined: its own text and its labels'.
	if node == null:
		return ""
	var parts: PackedStringArray = []
	if node is Label or node is Button:
		parts.append(str(node.get("text")))
	for child in node.get_children():
		var more: String = _said(child)
		if not more.is_empty():
			parts.append(more)
	return " ".join(parts)

func _fits(node: Node, what: String) -> void:
	## Twice round the loop, so every container has sorted its children. Then: everything laid out
	## lies inside the screen and inside whatever clips it (only a `may_scroll` list scrolls), no
	## word is set under the text floor, and on the phone every button is a finger wide.
	await process_frame
	await process_frame
	var found: Array = []
	_scan(node, Rect2(Vector2.ZERO, canvas), found)
	check(found.is_empty(), "%s fits its page: %s" % [what, "; ".join(found.slice(0, 4))])
	var small: Array = []
	var mine: Array = [node]
	if not DeepUi.phone and node == screen:
		mine = node.find_children("DelverFrame", "", true, false) + node.find_children("AsleepWord", "", true, false) + node.find_children("DelverLineup", "", true, false)
	for part in mine:
		_words(part, small)
	check(small.is_empty(), "%s sets no word under the text floor: %s" % [what, "; ".join(small.slice(0, 4))])
	if DeepUi.phone:
		var thin: Array = []
		_fingers(node, thin)
		check(thin.is_empty(), "%s: every button is a finger wide: %s" % [what, "; ".join(thin.slice(0, 4))])

func _scan(node: Node, bounds: Rect2, found: Array) -> void:
	if (node is CanvasItem and not (node as CanvasItem).visible) or (node is CanvasLayer and not (node as CanvasLayer).visible):
		return
	if node is ScrollContainer:
		if not bool(node.get_meta("may_scroll", false)):
			found.append("%s scrolls" % _name(node))
			return
		var window: Rect2 = (node as Control).get_global_rect()
		if window.size.x > 0.5 and window.size.y > 0.5 and not bounds.grow(1.5).encloses(window):
			found.append("%s at %s runs past %s" % [_name(node), _rect(window), _rect(bounds)])
		return
	var inner: Rect2 = bounds
	if node is Control and (node is Container or node.get_parent() is Container):
		var rect: Rect2 = (node as Control).get_global_rect()
		if rect.size.x > 0.5 and rect.size.y > 0.5 and not bounds.grow(1.5).encloses(rect):
			found.append("%s at %s runs past %s" % [_name(node), _rect(rect), _rect(bounds)])
			return
	if node is Control and (node as Control).clip_contents:
		inner = bounds.intersection((node as Control).get_global_rect())
	for child in node.get_children():
		_scan(child, inner, found)

func _words(node: Node, found: Array) -> void:
	if (node is CanvasItem and not (node as CanvasItem).visible) or (node is CanvasLayer and not (node as CanvasLayer).visible):
		return
	if (node is Label or node is Button) and not str(node.get("text")).strip_edges().is_empty() and (node as Control).size.y > 0.5:
		var drawn: int = (node as Control).get_theme_font_size(&"font_size")
		if drawn < DeepUi.min_text():
			found.append("%s set at %d (floor %d)" % [_name(node), drawn, DeepUi.min_text()])
	for child in node.get_children():
		_words(child, found)

func _fingers(node: Node, found: Array) -> void:
	## Every button on the phone at least FINGER_LEAST points either way.
	if (node is CanvasItem and not (node as CanvasItem).visible):
		return
	if node is BaseButton and (node as Control).is_visible_in_tree() and (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		var box: Vector2 = (node as Control).size
		if box.x < DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5 or box.y < DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5:
			found.append("%s is %dx%d" % [_name(node), int(box.x), int(box.y)])
	for child in node.get_children():
		_fingers(child, found)

func _name(node: Node) -> String:
	var parts: Array = []
	var at: Node = node
	while at != null and at != screen and parts.size() < 4:
		var label: String = at.get_class() if str(at.name).begins_with("@") else str(at.name)
		if at is Label or at is Button:
			label += "'%s'" % str(at.get("text")).left(24)
		parts.push_front(label)
		at = at.get_parent()
	return "/".join(parts)

func _rect(rect: Rect2) -> String:
	return "(%d,%d %dx%d)" % [int(rect.position.x), int(rect.position.y), int(rect.size.x), int(rect.size.y)]
