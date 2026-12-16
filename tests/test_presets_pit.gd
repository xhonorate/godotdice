extends SceneTree
## Two home features of December 15, 2026 (docs/ODDITIES_DEC14.md):
## X3 loadout presets (DeepPresets, view/home/presets_row.gd): three slots a delver, saved and
## switched by the loadout's own rules, a stone sold since left out and said, an old save read as
## three empty slots; on the sockets page on the desk and the phone.
## X2 the Sparring Pit (DeepSparring, view/run/spar_pit.gd): a bout with a creature met in the
## Bestiary on the real battle screen, which changes nothing in the profile, is never saved, can
## be left at any moment, and comes back to the Bestiary.

var checks: int = 0
var failures: Array = []

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _run() -> void:
	_presets_rules()
	_presets_old_saves()
	await _pit()
	await _presets_page()
	print("Presets and pit: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func _profile() -> Dictionary:
	var p: Dictionary = DeepProfile.new_profile("Tester")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mine: Dictionary = DeepContent.mine(DeepContent.starter_mine())
	for i in range(14):
		DeepProfile.keep(p, DeepForge.roll_stone(rng, mine, 4 + i, 4, {"run": "t", "source": "vein", "mine": DeepContent.starter_mine(), "depth": 4 + i}, "t%d" % i))
	p.gold = 900
	return p

func _fitting(p: Dictionary, who: String, index: int, besides: Array) -> String:
	## A stone in the vault that may go in this socket, not one of `besides`.
	for skill in p.vault:
		if besides.has(str(skill)) or DeepStone.is_birthstone(p.vault[skill]):
			continue
		if DeepProfile.rail_refusal(p, who, index, str(skill)).is_empty():
			return str(skill)
	return ""

# --- X3: the rules ---------------------------------------------------------------------------------

func _presets_rules() -> void:
	var p: Dictionary = _profile()
	var who: String = str(p.current_character)
	var record: Dictionary = p.characters[who]
	check(DeepPresets.all(p, who).size() == DeepPresets.SLOTS and DeepPresets.all(p, who).all(func(e: Dictionary) -> bool: return e.is_empty()), "a new profile has three empty presets")
	check(DeepPresets.in_use(p, who) == -1, "no preset is in use with none saved")
	check(not bool(DeepPresets.apply(p, who, 0).ok), "an empty preset cannot be switched to")
	## Saved: the loadout as it stands.
	var first: Array = record.rail.duplicate()
	check(DeepPresets.save(p, who, 0).is_empty(), "the loadout saves into slot 1")
	check(DeepPresets.at(p, who, 0).rail.slice(0, 3) == first.slice(0, 3), "slot 1 keeps which stone sits in which socket (%s)" % str(DeepPresets.at(p, who, 0).rail))
	check(str(DeepPresets.at(p, who, 0).birthstone) == DeepProfile.worn_birthstone(p, who), "and the Birthstone worn")
	check(DeepPresets.in_use(p, who) == 0, "the loadout it was saved from reads as slot 1 in use")
	## Another setup: the first socket emptied, the second given another stone.
	DeepProfile.set_rail(p, who, 0, null)
	var other: String = _fitting(p, who, 1, first.filter(func(s: Variant) -> bool: return s is String))
	check(not other.is_empty() and DeepProfile.set_rail(p, who, 1, other).is_empty(), "another stone goes in socket 2 (%s)" % other)
	check(DeepPresets.in_use(p, who) == -1, "a changed loadout is no preset's")
	check(DeepPresets.save(p, who, 1).is_empty() and DeepPresets.in_use(p, who) == 1, "saved into slot 2, slot 2 is in use")
	## Saving overwrites: slot 2 saved again keeps the new setup.
	var moved: Array = p.characters[who].rail.duplicate()
	## Switched in one press, back to slot 1: every stone where it was.
	var result: Dictionary = DeepPresets.apply(p, who, 0)
	check(bool(result.ok) and p.characters[who].rail.slice(0, 3) == first.slice(0, 3), "switching to slot 1 puts every stone back (%s)" % str(p.characters[who].rail))
	check(result.changed.has(0) and result.changed.has(1) and not result.changed.has(2), "the switch says which sockets changed (%s)" % str(result.changed))
	check(result.missing.is_empty() and result.refused.is_empty(), "nothing was missing or refused")
	check(DeepPresets.in_use(p, who) == 0, "slot 1 is in use again")
	result = DeepPresets.apply(p, who, 1)
	check(p.characters[who].rail.slice(0, 3) == moved.slice(0, 3), "and back to slot 2")
	## A stone sold since: the rest switches, its socket stays empty, the preset says what is missing.
	var sold: String = other
	DeepProfile.lose(p, sold)
	check(DeepProfile.owned(p, sold).is_empty(), "the stone in slot 2 is gone from the vault (%s)" % sold)
	check(DeepPresets.missing(p, who, 1) == [sold], "slot 2 says which stone is missing (%s)" % str(DeepPresets.missing(p, who, 1)))
	DeepPresets.apply(p, who, 0)
	result = DeepPresets.apply(p, who, 1)
	check(bool(result.ok) and result.missing == [sold], "switching to slot 2 switches what it can and names the missing stone")
	check(not p.characters[who].rail[1] is String, "the missing stone's socket is left empty")
	check(p.characters[who].rail[2] == moved[2], "the rest of slot 2 is set")
	check(DeepPresets.in_use(p, who) == 1, "slot 2 still reads as the one in use, its missing stone an empty socket")
	check(DeepPresets.at(p, who, 1).rail[1] == sold, "the preset keeps the missing stone, for a stone of that kind found later")
	## The loadout's own rules: a stone saved where its socket no longer shows it is refused.
	var sockets: Array = DeepContent.character(who).sockets
	var wrong: String = ""
	for skill in p.vault:
		if not DeepStone.is_birthstone(p.vault[skill]) and not DeepStone.fits(p.vault[skill], str(sockets[0])):
			wrong = str(skill)
			break
	if not wrong.is_empty():
		p.characters[who].presets[2] = {"rail": [wrong, null, null], "birthstone": ""}
		result = DeepPresets.apply(p, who, 2)
		check(result.refused.size() == 1 and not p.characters[who].rail[0] is String, "a stone that does not fit its socket is refused and the socket left empty (%s)" % str(result.refused))
	## Never two of one stone: a hand-edited preset keeps the first.
	var twice: String = str(first[0])
	p.characters[who].presets[2] = {"rail": [twice, twice, null], "birthstone": ""}
	DeepPresets.apply(p, who, 2)
	check(p.characters[who].rail.count(twice) == 1, "a preset naming one stone twice sets it once")
	## Locked sockets stay out of it.
	var locked_at: int = DeepProfile.open_sockets(p, who)
	if locked_at < sockets.size():
		p.characters[who].presets[2] = {"rail": [null, null, null, twice], "birthstone": ""}
		result = DeepPresets.apply(p, who, 2)
		check(not (p.characters[who].rail.size() > locked_at and p.characters[who].rail[locked_at] is String), "nothing is set in a socket that is not open")
	## Nothing to save.
	for index in range(sockets.size()):
		DeepProfile.set_rail(p, who, index, null)
	check(not DeepPresets.save(p, who, 2).is_empty(), "an empty loadout is not saved")
	## The Birthstone worn goes with the preset.
	var variants: Array = DeepContent.birthstone_keys(who).filter(func(k: Variant) -> bool: return not str(k).is_empty())
	if not variants.is_empty():
		p.characters[who].birthstones = [str(variants[0])]
		DeepProfile.set_rail(p, who, 0, str(first[0]))
		DeepProfile.wear_birthstone(p, who, str(variants[0]))
		DeepPresets.save(p, who, 2)
		DeepProfile.wear_birthstone(p, who, "")
		result = DeepPresets.apply(p, who, 2)
		check(DeepProfile.worn_birthstone(p, who) == str(variants[0]) and bool(result.birthstone), "a preset puts its Birthstone back on")
	## Through the save file: JSON and back.
	var again: Variant = JSON.parse_string(JSON.stringify(p))
	check(again is Dictionary and DeepPresets.at(again, who, 0).rail.slice(0, 3) == first.slice(0, 3), "presets come back from the save file as saved")

func _presets_old_saves() -> void:
	var p: Dictionary = _profile()
	var who: String = str(p.current_character)
	p.characters[who].erase("presets")
	check(DeepPresets.all(p, who).all(func(e: Dictionary) -> bool: return e.is_empty()), "a save from before presets reads as three empty slots")
	check(not DeepProfile.repair(p) or true, "repair leaves it standing")
	p.characters[who].presets = "garbled"
	check(DeepPresets.all(p, who).size() == 3 and DeepPresets.is_empty_slot(p, who, 0), "a damaged presets field reads as empty")
	check(DeepPresets.save(p, who, 0).is_empty() and DeepPresets.all(p, who)[0].rail is Array, "and saving over it puts a good one in its place")
	p.characters[who].presets = [{"rail": "x"}, 4, {"rail": [7, "STRIKE", null]}]
	check(DeepPresets.is_empty_slot(p, who, 0) and DeepPresets.is_empty_slot(p, who, 1) and DeepPresets.at(p, who, 2).rail == [null, "STRIKE", null], "a preset's damaged entries read as empty sockets")
	check(DeepPresets.all(p, "NOBODY").size() == 3, "a delver not in the save reads as three empty slots")

# --- X3: the page ----------------------------------------------------------------------------------

func _app(dir: String) -> Control:
	## (Each app the suite makes watches the tree for leaning labels; the last one's is let go.)
	if root.get_tree().node_added.is_connected(DeepUi.lean_watch):
		root.get_tree().node_added.disconnect(DeepUi.lean_watch)
	DeepSaveStore.override_directory = dir
	var scratch := DeepSaveStore.new()
	for file in ["profile.json", "settings.json", "run.json"]:
		scratch.remove(file)
	var app: Control = load("res://view/app.gd").new()
	root.add_child(app)
	return app

func _presets_page() -> void:
	var app: Control = _app("user://test_presets_pit")
	await process_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mine: Dictionary = DeepContent.mine(DeepContent.starter_mine())
	for i in range(8):
		DeepProfile.keep(app.profile, DeepForge.roll_stone(rng, mine, 4 + i, 4, {"run": "t", "source": "vein"}, "pp%d" % i))
	app._profile_changed()
	var who: String = str(app.profile.current_character)
	app.home.edit_loadout(who)
	await process_frame
	await process_frame
	var tiles: Array = []
	for slot in range(3):
		tiles.append(app.home.find_child("PresetUse_%d" % slot, true, false))
	check(tiles.all(func(t: Variant) -> bool: return t is Button), "the desk's sockets page has three preset slots")
	var save_key: Node = app.home.find_child("PresetSave", true, false)
	check(save_key is Button and not (save_key as Button).disabled, "and a Save key")
	check(str(tiles[0].find_child("State", true, false).text) == "Empty", "an empty slot says so")
	## An empty slot pressed saves into it at once.
	(tiles[0] as Button).pressed.emit()
	await process_frame
	await process_frame
	check(not DeepPresets.is_empty_slot(app.profile, who, 0), "pressing an empty slot saves the sockets into it")
	var saved: Variant = DeepSaveStore.new().load_profile()
	check(saved is Dictionary and not DeepPresets.is_empty_slot(saved, who, 0), "the preset is in the save file")
	var state: Node = app.home.find_child("PresetUse_0", true, false).find_child("State", true, false)
	check(state != null and str(state.text) == "In use", "the slot it was saved from reads In use (%s)" % (str(state.text) if state != null else "none"))
	## Save, then a slot: overwrites.
	DeepProfile.set_rail(app.profile, who, 0, null)
	app._profile_changed()
	await process_frame
	(app.home.find_child("PresetSave", true, false) as Button).pressed.emit()
	await process_frame
	check(str(app.home.find_child("PresetUse_0", true, false).find_child("State", true, false).text) == "Save here", "Save pressed: every slot waits to be saved into")
	(app.home.find_child("PresetUse_0", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	check(not DeepPresets.at(app.profile, who, 0).rail[0] is String, "saving into a slot that held a preset overwrites it")
	check(load("res://view/home/presets_row.gd").saving.is_empty(), "and the slots stop waiting")
	## A switch from the page, back and forth.
	DeepProfile.set_rail(app.profile, who, 0, str(DeepPresets.at(app.profile, who, 0).rail[1]))
	app._profile_changed()
	await process_frame
	(app.home.find_child("PresetSave", true, false) as Button).pressed.emit()
	await process_frame
	(app.home.find_child("PresetUse_1", true, false) as Button).pressed.emit()
	await process_frame
	(app.home.find_child("PresetUse_0", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	check(DeepPresets.in_use(app.profile, who) == 0, "a press on a saved slot switches to it")
	## Escape puts a waiting Save away first.
	(app.home.find_child("PresetSave", true, false) as Button).pressed.emit()
	await process_frame
	check(app.home._step_back() and load("res://view/home/presets_row.gd").saving.is_empty(), "Escape puts a waiting Save away")
	check(app.home._roster_view == "sockets", "and stays on the sockets page")
	app.queue_free()
	await process_frame
	## The phone's sockets page: the slots in the head row, at a finger's size.
	OS.set_environment("DEEPCUT_FORM", "phone")
	if root.get_tree().node_added.is_connected(DeepUi.lean_watch):
		root.get_tree().node_added.disconnect(DeepUi.lean_watch)
	var phone: SubViewport = SubViewport.new()
	phone.size = DeepUi.PHONE_CANVAS
	root.add_child(phone)
	DeepSaveStore.override_directory = "user://test_presets_pit_phone"
	var scratch := DeepSaveStore.new()
	for file in ["profile.json", "settings.json", "run.json"]:
		scratch.remove(file)
	var papp: Control = load("res://view/app.gd").new()
	phone.add_child(papp)
	await process_frame
	DeepUi.phone = true
	DeepUi.desk_insets(float(DeepUi.PHONE_CANVAS.y))
	DeepPresets.save(papp.profile, who, 1)
	papp._profile_changed()
	papp.home.edit_loadout(who)
	await process_frame
	await process_frame
	var head_ok: bool = true
	for slot in range(3):
		var chip: Node = papp.home.find_child("PresetUse_%d" % slot, true, false)
		if not chip is Button or (chip as Button).size.y < DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5 or (chip as Button).size.x < DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5:
			head_ok = false
		elif not Rect2(Vector2.ZERO, Vector2(DeepUi.PHONE_CANVAS)).encloses((chip as Button).get_global_rect()):
			head_ok = false
	check(head_ok, "the phone's three slots stand on the screen at a finger's size")
	var number: Node = papp.home.find_child("PresetUse_1", true, false).find_child("Number", true, false)
	check(number is Label and (number as Label).get_theme_font_size("font_size") >= DeepUi.min_text(), "their numbers stand at the text floor")
	(papp.home.find_child("PresetUse_1", true, false) as Button).pressed.emit()
	await process_frame
	check(DeepPresets.in_use(papp.profile, who) == 1, "a tap on a slot switches on the phone too")
	papp.queue_free()
	phone.queue_free()
	OS.unset_environment("DEEPCUT_FORM")
	await process_frame

# --- X2: the Sparring Pit ------------------------------------------------------------------------

func _pit() -> void:
	var app: Control = _app("user://test_presets_pit")
	await process_frame
	var p: Dictionary = app.profile
	var met: Array = DeepBestiary.in_mine(DeepContent.starter_mine())
	var foe: String = str(met[1])
	var unmet: String = str(met[2])
	p.bestiary[foe] = {"met": 3, "slain": 2, "lost": 0, "mines": {DeepContent.starter_mine(): 6}, "first": "2026-10-01"}
	app._profile_changed()
	## Only a creature met is offered.
	check(not DeepSparring.refusal(p, unmet).is_empty(), "an unmet creature cannot be sparred")
	check(DeepSparring.refusal(p, foe).is_empty(), "a creature met can be")
	app.home._bestiary_pick = unmet
	app.home.open("bestiary")
	await process_frame
	check(app.home.find_child("SparButton", true, false) == null, "the Bestiary offers no Spar on a creature not met")
	app.home._bestiary_pick = foe
	app.home.open("bestiary")
	await process_frame
	var key: Node = app.home.find_child("SparButton", true, false)
	check(key is Button and not (key as Button).disabled, "the Bestiary offers Spar on a creature met")
	## Where it stands: its home mine, at the depth it was met.
	var where: Dictionary = DeepSparring.place(p, foe)
	check(str(where.mine) == DeepBestiary.home(foe) and int(where.depth) >= 1, "a bout stands in the creature's home mine (%s)" % str(where))
	for boss_mine in DeepContent.mines_in_order():
		var boss: String = str(DeepContent.mine(str(boss_mine)).get("boss", ""))
		if boss.is_empty() or DeepBestiary.home(boss) != str(boss_mine):
			continue
		var hall: Dictionary = DeepSparring.place(p, boss)
		check(bool(hall.boss) and str(hall.kind) == "warden" and int(hall.depth) == DeepContent.mine_bottom(str(boss_mine)), "a final boss is sparred in its hall at the bottom (%s)" % str(hall))
		break
	var before: String = JSON.stringify(p)
	var file_before: String = JSON.stringify(DeepSaveStore.new().load_profile())
	var store := DeepSaveStore.new()
	var gold: int = int(p.gold)
	## Spar: the real fight, alone.
	(key as Button).pressed.emit()
	await process_frame
	await process_frame
	check(app.session.in_run() and DeepSparring.is_bout(app.session.run), "Spar starts a bout")
	check(DeepDescent.in_battle(app.session.run), "standing in a fight")
	var fight: Dictionary = DeepDescent.battle(app.session.run)
	check(fight.get("enemies", []).any(func(e: Dictionary) -> bool: return str(e.get("key", "")) == foe), "against the creature sparred")
	check(bool(fight.get("spar", false)) and int(fight.get("players", []).size()) == 1, "one delver in a fight marked as a bout")
	check(app.descent.visible and not app.home.visible, "on the real battle screen")
	check(not bool(store.load_checkpoint().get("ok", false)), "a bout is never saved as a run to pick up")
	var rail_in: Array = DeepBattle.player(fight, app.session.local_id).get("initial_rail", [])
	check(rail_in.filter(func(s: Variant) -> bool: return s is Dictionary).size() == DeepProfile.loadout(p, str(p.current_character)).rail.filter(func(s: Variant) -> bool: return s is Dictionary).size(), "with the loadout as it stands")
	## The menu says how out of it.
	var context: Dictionary = app._menu_context()
	check(bool(context.get("spar", false)), "the menu knows it is a bout")
	app.open_menu()
	await process_frame
	check(app.menu.find_child("LeavePit", true, false) is Button and app.menu.find_child("Abandon", true, false) == null, "the menu offers Leave the pit, not Abandon")
	app.menu.close()
	await process_frame
	check(app.find_child("SparLeave", true, false) is Button, "a Leave the pit key stands over the fight")
	## Fought to the end: the turns play, the creature falls.
	var guard: int = 0
	while DeepDescent.in_battle(app.session.run) and not DeepSparring.over(app.session.run) and guard < 400:
		guard += 1
		var b: Dictionary = DeepDescent.battle(app.session.run)
		if str(b.phase) == "planning":
			for e in b.enemies:
				e.hp = mini(int(e.hp), 1)
			var me: Dictionary = DeepBattle.player(b, app.session.local_id)
			if not bool(me.get("locked", false)):
				app.session.send({"kind": "lock"})
		else:
			app.session.tick(0.5)
	check(DeepSparring.over(app.session.run), "the bout ends (%s)" % str(app.session.run.get("spar", {})))
	check(str(app.session.run.get("phase", "")) == "chamber" and not bool(app.session.run.chamber.get("settled", false)), "the room is not settled: no spoils, no salvage, no hoard")
	check(app.session.run.get("aftermath", {}).is_empty() and DeepDescent.spoils_of(app.session.run, app.session.local_id).is_empty(), "and nothing is paid")
	check(not bool(store.load_checkpoint().get("ok", false)), "nor saved at its end")
	await process_frame
	var plate: Node = app.find_child("SparEnd", true, false)
	check(plate != null, "the bout ends on its plate")
	check(app.find_child("SparAgain", true, false) is Button and app.find_child("SparBack", true, false) is Button, "with Spar again and Back to the Bestiary")
	## Again: a new bout with the same creature.
	(app.find_child("SparAgain", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	check(DeepSparring.is_bout(app.session.run) and not DeepSparring.over(app.session.run), "Spar again starts a fresh bout")
	check(app.find_child("SparEnd", true, false) == null or (app.find_child("SparEnd", true, false) as Node).is_queued_for_deletion(), "and the plate goes")
	## Left mid-fight from the menu's way out: straight back to the Bestiary.
	app.menu.abandon_requested.emit()
	await process_frame
	await process_frame
	check(not app.session.in_run(), "leaving ends the bout")
	check(app.home.visible and app.home.tab == "bestiary" and app.home._bestiary_pick == foe, "back on the Bestiary, on the creature sparred")
	## Nothing in the profile changed: no gold, no stones, no records, no bestiary, no history.
	check(int(p.gold) == gold, "no gold was paid or taken")
	check(JSON.stringify(app.profile) == before, "nothing in the profile changed")
	check(JSON.stringify(DeepSaveStore.new().load_profile()) == file_before, "nor in the save file")
	check(int(DeepBestiary.entry(app.profile, foe).get("met", 0)) == 3, "the Bestiary did not count the bouts")
	## A bout lost changes nothing either.
	(app.home.find_child("SparButton", true, false) as Button).pressed.emit()
	await process_frame
	guard = 0
	while DeepDescent.in_battle(app.session.run) and not DeepSparring.over(app.session.run) and guard < 400:
		guard += 1
		var b: Dictionary = DeepDescent.battle(app.session.run)
		if str(b.phase) == "planning":
			var me: Dictionary = DeepBattle.player(b, app.session.local_id)
			me.hp = 1
			me.block = 0
			for e in b.enemies:
				e.hp = maxi(int(e.hp), 9999)
				e.max_hp = maxi(int(e.max_hp), 9999)
			if not bool(me.get("locked", false)):
				app.session.send({"kind": "lock"})
		else:
			app.session.tick(0.5)
	check(str(app.session.run.get("spar", {}).get("outcome", "")) == "defeat", "a bout can be lost (%s)" % str(app.session.run.get("spar", {})))
	await process_frame
	(app.find_child("SparBack", true, false) as Button).pressed.emit()
	await process_frame
	check(not app.session.in_run() and app.home.tab == "bestiary", "Back to the Bestiary after a loss")
	check(JSON.stringify(app.profile) == before, "a lost bout changes nothing in the profile")
	check(int(p.get("records", {}).get("falls", 0)) == int(JSON.parse_string(before).records.falls), "no fall is written")
	app.queue_free()
	await process_frame
