extends RefCounted
## The rooms of December 15, 2026 (docs/ODDITIES_DEC14.md): Fool's Bones, the Cracked Roof, a
## Stray, the Jeweled Lock, the Oath Stone and a Delver Coming Up. Their cards are drawn by the
## rooms part (view/run/parts/rooms.gd) like any card's; this part adds what each reads off the
## room as it stands (`DeepOddities.live_choice`), the slate beside the cards that says what is
## at stake (the die's six faces, the beam and the pile, the party's picks), a Cracked Roof's
## pick of three, and the room's piece playing each throw, dig and key (`room_event`).
##
## Reached through the screen (`_screen`), untyped, as the rooms part is.

var _screen

const StoneCard = preload("res://view/gems/stone_card.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const Tips = preload("res://view/ui/tips.gd")

## The cards this part speaks for.
const CARDS: Array = ["FOOLS_BONES", "CRACKED_ROOF", "STRAY", "JEWELED_LOCK", "OATH_STONE", "DELVER_UP"]
## Fool's Bones' faces as the piece draws them, white (paid out) and black (taking).
const BONES_WHITE: Array = ["split_stone", "ore", "carat", "gilded_die", "heart_plus", "void_gem"]
const BONES_BLACK: Array = ["dissolving_rock", "coin_fall", "fall", "drop_die", "nicked_heart", "negative_gem"]
const BONE := Color("f1e9d3")
const COAL := Color("16131d")
const BLOOD := Color("ff4d5e")
const CROWN := Color("f2c14e")

## The name a stray is offered under before it is freed: a tap on it draws the next.
var _stray_name_at: int = -1
var _stray_room: String = ""

func _init(screen) -> void:
	_screen = screen

static func speaks_for(key: String) -> bool:
	return CARDS.has(key)

## While a throw or a dig plays out in the room, the cards and the slate keep showing the room
## as it stood before it (`_before`), so nothing gives the result away before the die lands.
var _busy_until: int = 0
var _before: Dictionary = {}
var _before_roof: Dictionary = {}

func _busy() -> bool:
	return Time.get_ticks_msec() < _busy_until

func _room() -> Dictionary:
	var room: Dictionary = _screen.run.get("chamber", {})
	if _busy() and not _before.is_empty():
		room = room.duplicate()
		var tries: Dictionary = room.get("tries", {}).duplicate()
		tries[_screen.local_id] = _before
		room.tries = tries
		if not _before_roof.is_empty():
			room.roof = _before_roof
	return room

func _tries() -> Dictionary:
	return _room().get("tries", {}).get(_screen.local_id, {})

func _hold_room(seconds: float) -> void:
	## Keeps the room as it was drawn for `seconds`, then draws it as it now stands.
	_busy_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	_screen._later(seconds + 0.05, func() -> void:
		if not _busy():
			_screen.show_state(_screen.run))

func live(key: String, choice: Dictionary, unit: Dictionary) -> Dictionary:
	return DeepOddities.live_choice(key, choice, _room(), unit, int(_screen.run.get("depth", 0)))

func payload(key: String, choice: Dictionary) -> Dictionary:
	## What a press on a card sends beyond the choice itself.
	if key == "STRAY" and str(choice.get("action", {}).get("kind", "")) == "stray_free":
		return {"name_at": _name_at()}
	return {}

func needs_picker(key: String, choice: Dictionary) -> bool:
	## Whether a press opens the card's ask (a gem to pledge) or goes straight in: a second
	## vow is sworn on the gem already pledged.
	if key == "OATH_STONE" and not (_tries().get("oath", []) as Array).is_empty():
		return false
	return not str(choice.get("needs", "")).is_empty()

func _name_at() -> int:
	var room_id: String = "%s|%d" % [str(_room().get("oddity", "")), int(_screen.run.get("depth", 0))]
	if _stray_room != room_id or _stray_name_at < 0:
		_stray_room = room_id
		_stray_name_at = int(_room().get("offer", {}).get("names_at", 0))
	return _stray_name_at

# --- the piece in the room ------------------------------------------------------------------

func piece() -> Node3D:
	var at: Node3D = _screen._stage.business() if _screen._stage != null else null
	return at if at != null and is_instance_valid(at) else null

func piece_state(key: String) -> Dictionary:
	## What the room's piece shows, from the room as it stands (docs/ODDITIES_DEC14.md).
	var room: Dictionary = _room()
	var tries: Dictionary = _tries()
	match key:
		"FOOLS_BONES":
			return {"spent": (tries.get("spent", []) as Array).duplicate(), "throws": int(tries.get("throws", 0))}
		"CRACKED_ROOF":
			var roof: Dictionary = room.get("roof", {})
			return {"cracked": (roof.get("cracked", []) as Array).duplicate(), "crown": int(roof.get("crown", 0)), "pile": (tries.get("pile", []) as Array).size(), "fallen": bool(roof.get("fallen", false))}
		"STRAY":
			return {"creature": str(room.get("offer", {}).get("pet", "RAIL_RAT")), "freed": not str(room.get("offer", {}).get("taken_by", "")).is_empty()}
		"JEWELED_LOCK":
			return {"stone": room.get("offer", {}).get("stone", {}), "seats": DeepDescent.living(_screen.run).size(), "turned": room.get("lock", {}).size()}
		"OATH_STONE":
			return {"vows": (_screen.me().get("run_mods", {}).get("oath", {}).get("vows", []) as Array).size()}
		"DELVER_UP":
			return {"character": str(room.get("offer", {}).get("delver", ""))}
	return {}

func dress_piece(key: String) -> void:
	if _busy():
		return
	var at: Node3D = piece()
	if at != null and at.has_method("set_state"):
		at.set_state(piece_state(key))

# --- the slate beside the cards ---------------------------------------------------------------

func side_cards(row: HBoxContainer, key: String, unit: Dictionary) -> void:
	if not _busy():
		## What the cards were last drawn from: the room as it stood before a throw lands.
		_before = (_screen.run.get("chamber", {}).get("tries", {}).get(_screen.local_id, {}) as Dictionary).duplicate(true)
		_before_roof = (_screen.run.get("chamber", {}).get("roof", {}) as Dictionary).duplicate(true)
	dress_piece(key)
	match key:
		"FOOLS_BONES":
			_bones_ledger(row, unit)
		"CRACKED_ROOF":
			_roof_slate(row, unit)
		"JEWELED_LOCK":
			_lock_seats(row)
		"STRAY":
			_stray_slate(row)
		"OATH_STONE":
			_oath_slate(row, unit)
		"DELVER_UP":
			_delver_slate(row)

func _slate(row: HBoxContainer, width_desk: float, width_phone: float) -> VBoxContainer:
	var tone: Color = DeepUi.GOLD if "GOLD" in DeepUi else Color("e2b23a")
	var plate: PanelContainer = _screen._slate(row, tone, DeepUi.pt(7) if DeepUi.phone else 14.0)
	plate.custom_minimum_size = Vector2(DeepUi.pt(width_phone) if DeepUi.phone else width_desk, 0)
	plate.size_flags_vertical = Control.SIZE_SHRINK_END
	plate.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := DeepUi.vbox(plate, int(DeepUi.pt(3)) if DeepUi.phone else 6)
	_screen._enter(plate, 0.08)
	return box

func _cap(box: Node, text: String, tone: Color = Color("ffd76a")) -> Label:
	var l: Label = DeepUi.label(box, text.to_upper(), 11 if DeepUi.phone else 12, tone)
	return l

func _face(parent: Node, glyph: String, look: String, size: float) -> PanelContainer:
	## A face of a die as a chip: bone with an ink mark, coal with a red one, or gold leaf.
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = BONE if look == "white" else (COAL if look == "black" else CROWN)
	style.set_corner_radius_all(int(size * 0.18))
	if look == "black":
		style.border_color = BLOOD
		style.set_border_width_all(2)
	chip.add_theme_stylebox_override("panel", style)
	chip.custom_minimum_size = Vector2(size, size)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(chip)
	var center := CenterContainer.new()
	chip.add_child(center)
	DeepUi.icon(center, glyph, size * 0.66, Color("10131e") if look == "white" else (BLOOD if look == "black" else Color("5a3a00")))
	return chip

func _bones_ledger(row: HBoxContainer, unit: Dictionary) -> void:
	var tries: Dictionary = _tries()
	var action: Dictionary = {}
	for choice in DeepContent.oddity("FOOLS_BONES").get("choices", []):
		if str(choice.get("action", {}).get("kind", "")) == "bones":
			action = choice.action
	var spent: Array = tries.get("spent", [])
	var n: int = int(tries.get("throws", 0)) + 1
	var box := _slate(row, 330.0, 236.0)
	_cap(box, "Throw %d · every face ×%d" % [n, n] if n > 1 else "Its six faces · every one pays")
	var size: float = DeepUi.pt(17) if DeepUi.phone else 24.0
	for face in range(DeepOddities.BONES_FACES.size()):
		var black: bool = spent.has(face)
		var line := DeepUi.hbox(box, int(DeepUi.pt(5)) if DeepUi.phone else 9)
		_face(line, str(BONES_BLACK[face] if black else BONES_WHITE[face]), "black" if black else "white", size)
		var words: String = DeepOddities.bones_words(action, face, black, n)
		var l: Label = DeepUi.label(line, words, 11 if DeepUi.phone else 13, BLOOD.lightened(0.2) if black else DeepUi.PAPER)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if black and not DeepUi.phone:
			DeepUi.label(line, "black", 11, DeepUi.DIM)
	var won: Array = []
	for entry in tries.get("log", []):
		if not bool(entry.get("black", false)):
			won.append(str(entry.get("words", "")).trim_prefix("White: ").trim_suffix("."))
	if not won.is_empty():
		DeepUi.wrap(box, "Yours so far: %s." % "; ".join(won), 11 if DeepUi.phone else 12, Color("6fe3b0"), HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(220) if DeepUi.phone else 300.0)
	elif not DeepUi.phone:
		DeepUi.wrap(box, "A face that has paid turns black, and takes instead.", 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 300.0)

func _roof_slate(row: HBoxContainer, unit: Dictionary) -> void:
	var roof: Dictionary = _room().get("roof", {})
	var cracked: Array = roof.get("cracked", [])
	var crown: int = int(roof.get("crown", 0))
	var box := _slate(row, 300.0, 214.0)
	_cap(box, "The beam's die")
	var strip := DeepUi.hbox(box, int(DeepUi.pt(3)) if DeepUi.phone else 6)
	var size: float = DeepUi.pt(18) if DeepUi.phone else 28.0
	for face in range(6):
		if face == crown:
			_face(strip, "crown", "crown", size)
		elif cracked.has(face):
			_face(strip, "bolt", "black", size)
		else:
			_face(strip, "pick", "white", size)
	var odds: Dictionary = DeepOddities.roof_odds(roof)
	var lines: Array = [["crown", CROWN, "1 crown: one gem of three"], ["bolt", BLOOD, "%d cracked: the roof falls" % int(odds.cracked)], ["pick", DeepUi.PAPER, "%d whole: %s" % [int(odds.whole), DeepOddities.roof_find(int(_tries().get("digs", 0)))]]]
	for entry in lines:
		DeepUi.stat(box, str(entry[0]), str(entry[2]), entry[1], 11 if DeepUi.phone else 13)
	var pile: Array = _tries().get("pile", [])
	if not pile.is_empty():
		_cap(box, "Your pile · buried if it falls", Color("9fb0d8"))
		for stone in pile:
			DeepUi.stat(box, "gem", DeepOddities.found_words(stone), DeepUi.color(DeepStone.color(stone)) if bool(stone.get("appraised", false)) else DeepUi.MUTED, 11 if DeepUi.phone else 12)

func _lock_seats(row: HBoxContainer) -> void:
	var box := _slate(row, 260.0, 190.0)
	_cap(box, "Choosing in secret")
	var picks: Dictionary = _room().get("lock", {})
	var done: Dictionary = _room().get("lock_done", {})
	for unit in DeepDescent.living(_screen.run):
		var line := DeepUi.hbox(box, int(DeepUi.pt(4)) if DeepUi.phone else 8)
		var who: String = "You" if str(unit.id) == _screen.local_id else str(unit.get("name", ""))
		DeepUi.icon(line, "person", DeepUi.pt(13) if DeepUi.phone else 16.0, DeepUi.PAPER)
		var name_label: Label = DeepUi.label(line, who, 12 if DeepUi.phone else 14, DeepUi.PAPER)
		name_label.custom_minimum_size.x = DeepUi.pt(42) if DeepUi.phone else 52.0
		var chosen: bool = picks.has(str(unit.id)) or not str(unit.get("oddity_choice", "")).is_empty()
		if not done.is_empty():
			var pick: String = str(picks.get(str(unit.id), "walked"))
			DeepUi.stat(line, "lock_open" if pick == "lock_pry" else ("chest" if pick == "lock_turn" else "next"), "pried" if pick == "lock_pry" else ("turned" if pick == "lock_turn" else "walked away"), BLOOD if pick == "lock_pry" else Color("6fe3b0"), 11 if DeepUi.phone else 13)
		elif chosen:
			DeepUi.stat(line, "check", "chosen", Color("6fe3b0"), 11 if DeepUi.phone else 13)
		else:
			DeepUi.stat(line, "hourglass", "choosing…", DeepUi.MUTED, 11 if DeepUi.phone else 13)
	if done.is_empty():
		DeepUi.wrap(box, "Nobody sees a pick until all of you have chosen." if not DeepUi.phone else "Picks show when all have chosen.", 11 if DeepUi.phone else 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(170) if DeepUi.phone else 236.0)

func _stray_slate(row: HBoxContainer) -> void:
	var offer: Dictionary = _room().get("offer", {})
	var key: String = str(offer.get("pet", ""))
	if not str(offer.get("taken_by", "")).is_empty():
		return
	var box := _slate(row, 230.0, 168.0)
	_cap(box, "It answers to")
	var line := DeepUi.hbox(box, int(DeepUi.pt(4)) if DeepUi.phone else 8)
	var at: int = _name_at()
	DeepUi.title(line, DeepPets.pet_name(key, at), 18 if DeepUi.phone else 26, DeepUi.PAPER)
	var redraw: Button = DeepUi.icon_button(line, "reroll", "", func() -> void:
		_stray_name_at = _name_at() + 1
		DeepAudio.play("ui_tap", {"volume": 0.6})
		_screen.show_state(_screen.run), 12, DeepUi.MUTED)
	redraw.tooltip_text = "Another name"
	redraw.custom_minimum_size = Vector2(DeepUi.pt(44), DeepUi.pt(44)) if DeepUi.phone else Vector2(32, 32)
	var def: Dictionary = DeepPets.def(key)
	DeepUi.stat(box, "die", "A %s · a d4 to start" % str(def.get("name", key.capitalize())).to_lower(), DeepUi.MUTED, 11 if DeepUi.phone else 13)
	var own: Dictionary = def.get("own", {})
	var young: Dictionary = DeepPets.make(key, 0, DeepDescent.mine_of(_screen.run), int(_screen.run.get("depth", 1)))
	DeepUi.wrap(box, "Its own move, at a d8: %s, %s." % [str(own.get("name", "")), DeepPets.face_words(young, own)],
		11 if DeepUi.phone else 12, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(156) if DeepUi.phone else 206.0)

func _oath_slate(row: HBoxContainer, unit: Dictionary) -> void:
	var oath: Dictionary = unit.get("run_mods", {}).get("oath", {})
	var sworn: Array = _tries().get("oath", [])
	if sworn.is_empty():
		return
	var box := _slate(row, 250.0, 180.0)
	_cap(box, "Sworn")
	var vows: Dictionary = DeepContent.oddity("OATH_STONE").get("vows", {})
	for vow in oath.get("vows", []):
		DeepUi.stat(box, "contract", str(vows.get(str(vow), {}).get("short", vow)), DeepUi.PAPER, 12 if DeepUi.phone else 14)
	var gem: Dictionary = DeepOddities.find_stone(unit, str(oath.get("stone_id", "")))
	if not gem.is_empty():
		DeepUi.stat(box, "carat", "On your %s: +%d carat%s a fight won" % [str(DeepStone.skill_of(gem).get("name", "")), (oath.get("vows", []) as Array).size(), "" if (oath.get("vows", []) as Array).size() == 1 else "s"], Color("6fe3b0"), 11 if DeepUi.phone else 13)

func _delver_slate(row: HBoxContainer) -> void:
	var who: String = str(_room().get("offer", {}).get("delver", ""))
	if who.is_empty():
		return
	var character: Dictionary = DeepContent.character(who)
	var stone: Dictionary = DeepContent.birthstone_def(who, "")
	var box := _slate(row, 260.0, 186.0)
	_cap(box, "%s's Birthstone" % str(character.get("name", who)))
	DeepUi.title(box, str(stone.get("name", "")), 16 if DeepUi.phone else 22, DeepUi.color(str(stone.get("color", "WHITE"))) if stone.has("color") else DeepUi.PAPER)
	var passive: Dictionary = character.get("passive", {})
	if not passive.is_empty():
		DeepUi.stat(box, "spark", str(passive.get("name", "")), DeepUi.PAPER, 12 if DeepUi.phone else 14)
		if not DeepUi.phone:
			DeepUi.wrap(box, str(passive.get("text", "")), 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 236.0)

# --- a Cracked Roof's pick of three ------------------------------------------------------------

func pick_page(content: VBoxContainer, key: String) -> bool:
	## The crown (or a deep dig) turned up three gems: the room is only this pick until it is made.
	if key != "CRACKED_ROOF":
		return false
	var choose: Array = _tries().get("choose", [])
	if choose.is_empty():
		return false
	dress_piece(key)
	var head := DeepUi.hbox(content, 10)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	DeepUi.stat(head, "crown", "One gem of three for the pile", CROWN, 14 if DeepUi.phone else 18)
	var row := DeepUi.hbox(content, int(DeepUi.pt(8)) if DeepUi.phone else 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for index in range(choose.size()):
		var stone: Dictionary = choose[index]
		var pick: int = index
		var take := func() -> void:
			DeepAudio.play("ui_confirm", {"volume": 0.7})
			_screen.command.emit({"kind": "oddity", "choice": "dig", "payload": {"pick": pick}})
		var tone: Color = DeepUi.color(DeepStone.color(stone))
		var card: PanelContainer = _screen._offer_card(row, tone, take, int(DeepUi.pt(7)) if DeepUi.phone else 14)
		card.custom_minimum_size.x = DeepUi.pt(184) if DeepUi.phone else 300.0
		_screen._numbered_card(card, take)
		var inner := DeepUi.vbox(card, int(DeepUi.pt(4)) if DeepUi.phone else 8)
		_screen._rooms()._read_stone_body(card, inner, stone, DeepUi.tier_color(str(DeepStone.grade(stone).tier)), DeepUi.pt(166) if DeepUi.phone else 268.0)
		_screen._enter(card, 0.1 + 0.08 * index)
	return true

# --- the room's moments -------------------------------------------------------------------------

func room_event(event: Dictionary) -> bool:
	## A throw, a dig, a key, a stray freed: the room's piece plays it, a toast says it, and the
	## card comes back up as the room now stands. True when the event is handled here.
	var mine: bool = str(event.get("unit", "")) == _screen.local_id
	var key: String = str(_room().get("oddity", ""))
	## The Dead Man's map unfolds over the chart (the result page says what it showed).
	if bool(event.get("map", false)) and mine:
		DeepAudio.play("map_unfold")
	if not speaks_for(key) and not event.has("lock") and not event.has("pet"):
		return false
	var at: Node3D = piece()
	if event.has("lock"):
		_lock_moment(event.lock, at)
		return bool(event.get("secret", false)) or not mine
	if bool(event.get("secret", false)):
		if mine:
			DeepAudio.play("lock_key", {"volume": 0.8})
		return true
	if event.get("bones", null) is Dictionary:
		var thrown: Dictionary = event.bones
		if mine:
			_hold_room(1.4)
		if at != null and at.has_method("throw_to"):
			at.throw_to(int(thrown.face), bool(thrown.black), func() -> void: dress_piece(key))
		else:
			DeepAudio.play("bones_throw")
		if mine:
			_screen._later(0.9, func() -> void:
				DeepAudio.play("bones_black" if bool(thrown.black) else "bones_white")
				if bool(thrown.black) and not _screen._headless:
					DeepUi.shake(_screen, 7.0, 0.3)
				_screen.toast(str(thrown.get("words", event.get("message", ""))), BLOOD if bool(thrown.black) else Color("6fe3b0"), BONES_BLACK[int(thrown.face)] if bool(thrown.black) else BONES_WHITE[int(thrown.face)], 3.4))
		return mine and bool(event.get("again", false))
	if event.get("dug", null) is Dictionary:
		var dug: Dictionary = event.dug
		if dug.has("picked"):
			if mine:
				DeepAudio.play("stone_found", {"volume": 0.8})
			dress_piece(key)
			return mine
		if mine:
			_hold_room(1.0)
		if bool(event.get("fallen", false)):
			if at != null and at.has_method("collapse"):
				at.collapse(func() -> void: dress_piece(key))
			else:
				DeepAudio.play("roof_fall")
			if not _screen._headless:
				DeepUi.shake(_screen, 14.0, 0.7)
			_screen.toast(str(event.get("message", "The roof comes down.")), BLOOD, "rolling_boulder", 3.6)
			return false
		if at != null and at.has_method("throw_to"):
			at.throw_to(int(dug.get("face", 0)), func() -> void:
				if dug.has("crack") and at.has_method("crack"):
					at.crack(int(dug.crack))
				dress_piece(key))
		else:
			DeepAudio.play("roof_creak")
		if bool(dug.get("crown", false)):
			if at != null and at.has_method("crown"):
				at.crown()
			DeepAudio.play("crown_chime")
		elif mine:
			_screen._later(0.6, func() -> void: DeepAudio.play("roof_crack", {"volume": 0.7}))
		if mine:
			_screen.toast(str(event.get("message", "")), CROWN if bool(dug.get("crown", false)) else Color("6fe3b0"), "crown" if bool(dug.get("crown", false)) else "pick", 3.0)
		return mine and bool(event.get("again", false))
	if event.get("pet", null) is Dictionary and key == "STRAY":
		if at != null and at.has_method("release") and str(_room().get("offer", {}).get("taken_by", "")) == str(event.get("unit", "")):
			at.call("release", func() -> void: dress_piece(key))
		DeepAudio.play("pet_feed" if event.has("fed") else "pet_free")
		return false
	if event.get("oath", null) is Dictionary:
		DeepAudio.play("oath_swear")
		dress_piece(key)
		if mine:
			_screen.toast(str(event.get("message", "")), Color("b98bff"), "contract", 3.0)
		return mine and bool(event.get("again", false))
	if event.get("borrowed", null) is Dictionary:
		DeepAudio.play("delver_swap")
		return false
	return false

func _lock_moment(done: Dictionary, at: Node3D) -> void:
	var outcome: String = str(done.get("outcome", ""))
	match outcome:
		"opened":
			if at != null and at.has_method("open"):
				at.open(Callable())
			else:
				DeepAudio.play("lock_open")
		"pried":
			if at != null and at.has_method("jam"):
				at.jam(Callable())
			else:
				DeepAudio.play("lock_jam")
		"cracked":
			if at != null and at.has_method("crack_gem"):
				at.crack_gem(Callable())
			else:
				DeepAudio.play("lock_crack")
	var good: bool = outcome == "opened" or (outcome == "pried" and str(done.get("by", "")) == _screen.local_id)
	_screen.toast(str(done.get("message", "")), Color("6fe3b0") if good else BLOOD, "chest" if outcome == "opened" else "lock", 4.0)

# --- a pet on the run: its chip over the dock, its sheet, feeding it ----------------------------

var _pet_chip: Button = null
var _sheet: Control = null
var _sheet_pick: String = ""

func sync_hud() -> void:
	## The reader's pet as a chip over their plate in the dock, outside a fight: a tap opens its
	## sheet (name, health, die, and a stone to feed it).
	var unit: Dictionary = _screen.me()
	var pet: Dictionary = unit.get("pet", {})
	var shown: bool = not pet.is_empty() and _screen._run_dock != null and _screen._run_dock.visible and not DeepDescent.in_battle(_screen.run)
	if not shown:
		if _pet_chip != null and is_instance_valid(_pet_chip):
			_pet_chip.visible = false
		if _sheet != null and is_instance_valid(_sheet) and pet.is_empty():
			close_sheet()
		return
	if _pet_chip == null or not is_instance_valid(_pet_chip):
		_pet_chip = Button.new()
		_pet_chip.name = "PetChip"
		_pet_chip.flat = true
		_pet_chip.focus_mode = Control.FOCUS_NONE
		var style := StyleBoxFlat.new()
		style.bg_color = Color("0a0d18")
		style.border_color = Color("f0b44c")
		style.set_border_width_all(2)
		style.border_width_bottom = 0
		style.content_margin_left = 6
		style.content_margin_right = 9
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		for state_name in ["normal", "hover", "pressed", "focus"]:
			var s: StyleBoxFlat = style.duplicate()
			if state_name == "hover":
				s.bg_color = Color("1b2440")
			_pet_chip.add_theme_stylebox_override(state_name, s)
		_pet_chip.pressed.connect(open_sheet)
		_pet_chip.tooltip_text = "Your pet: tap for its sheet, and to feed it."
		_screen.add_child(_pet_chip)
	_pet_chip.visible = true
	DeepUi.clear(_pet_chip)
	var line := DeepUi.hbox(_pet_chip, int(DeepUi.pt(4)) if DeepUi.phone else 7)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := _portrait(line, str(pet.key), DeepUi.pt(24) if DeepUi.phone else 32.0, false)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var named: Label = DeepUi.title(line, str(pet.get("name", "")), 13 if DeepUi.phone else 17, DeepUi.PAPER)
	named.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp: Label = DeepUi.label(line, "%d/%d" % [int(pet.hp), int(pet.max_hp)], 12 if DeepUi.phone else 14, Color("3fd08a") if int(pet.hp) * 2 >= int(pet.max_hp) else Color("ffb02e"))
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var die: Label = DeepUi.label(line, str(pet.die).to_lower(), 12 if DeepUi.phone else 14, Color("f0b44c"))
	die.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pet_chip.custom_minimum_size = Vector2(0, DeepUi.pt(44) if DeepUi.phone else 38.0)
	_place_chip.call_deferred()

func _place_chip() -> void:
	if _pet_chip == null or not is_instance_valid(_pet_chip):
		return
	_pet_chip.reset_size()
	var slab: Variant = _screen._run_dock.get("_slab") if _screen._run_dock != null else null
	var dock: Control = _screen._run_dock
	var at: Vector2 = Vector2(DeepUi.safe_left + 8.0, dock.global_position.y - _pet_chip.size.y)
	if slab is Control and is_instance_valid(slab):
		at = Vector2(maxf(DeepUi.safe_left + 4.0, (slab as Control).global_position.x), (slab as Control).global_position.y - _pet_chip.size.y - 2.0)
	_pet_chip.global_position = at

func _portrait(parent: Node, key: String, edge: float, grey: bool) -> TextureRect:
	var face := TextureRect.new()
	var path: String = "res://view/creatures/portraits/%s.png" % key.to_lower()
	if ResourceLoader.exists(path):
		face.texture = load(path)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2.ONE * edge
	face.flip_h = true
	if grey:
		face.modulate = Color(0.6, 0.6, 0.66)
	parent.add_child(face)
	return face

func close_sheet() -> void:
	if _sheet != null and is_instance_valid(_sheet):
		_sheet.queue_free()
	_sheet = null

func open_sheet() -> void:
	DeepAudio.play("ui_open", {"volume": 0.6})
	_sheet_pick = ""
	_draw_sheet()

func _draw_sheet() -> void:
	close_sheet()
	var unit: Dictionary = _screen.me()
	var pet: Dictionary = unit.get("pet", {})
	if pet.is_empty():
		return
	var phone: bool = DeepUi.phone
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.03, 0.06, 0.72)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close_sheet())
	_screen.add_child(veil)
	_sheet = veil
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(centre)
	var plate: PanelContainer = DeepUi.panel(centre, Color("0d1222"), Color("f0b44c"), 0, int(DeepUi.pt(8)) if phone else 18)
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	var cols := DeepUi.hbox(plate, int(DeepUi.pt(10)) if phone else 22)
	## Who it is.
	var who := DeepUi.vbox(cols, int(DeepUi.pt(3)) if phone else 6)
	who.custom_minimum_size.x = DeepUi.pt(150) if phone else 220.0
	_portrait(who, str(pet.key), DeepUi.pt(96) if phone else 180.0, false)
	var name_row := DeepUi.hbox(who, 6)
	DeepUi.title(name_row, str(pet.get("name", "")), 20 if phone else 32, DeepUi.PAPER)
	var rename: Button = DeepUi.icon_button(name_row, "reroll", "", func() -> void:
		DeepAudio.play("ui_tap", {"volume": 0.6})
		_screen.command.emit({"kind": "pet_name"})
		_screen._later(0.15, _draw_sheet), 12, DeepUi.MUTED)
	rename.tooltip_text = "Another name"
	rename.custom_minimum_size = Vector2(DeepUi.pt(44), DeepUi.pt(44)) if phone else Vector2(34, 34)
	DeepUi.wrap(who, "%s · found in %s" % [DeepPets.name_of(str(pet.key)), str(DeepContent.mine(str(pet.get("found_mine", ""))).get("name", "the mine"))], 11 if phone else 13, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(146) if phone else 216.0)
	DeepUi.stat(who, "heart", "%d / %d" % [int(pet.hp), int(pet.max_hp)], Color("3fd08a"), 12 if phone else 15)
	DeepUi.wrap(who, "%s together · %d damage" % [DeepUi.plural(int(pet.get("fights", 0)), "fight"), int(pet.get("damage", 0))], 11 if phone else 13, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(146) if phone else 216.0)
	## Its die.
	var dice := DeepUi.vbox(cols, int(DeepUi.pt(3)) if phone else 6)
	dice.custom_minimum_size.x = DeepUi.pt(230) if phone else 360.0
	_cap(dice, "Its die")
	var ladder := DeepUi.hbox(dice, int(DeepUi.pt(3)) if phone else 5)
	var at: int = DeepPets.LADDER.find(str(pet.die))
	for index in range(DeepPets.LADDER.size()):
		var tone: Color = Color("f0b44c") if index == at else (Color("3fb56b") if index == at + 1 else (Color("2a3148") if index > at else Color("1b2440")))
		var chip: PanelContainer = DeepUi.panel(ladder, tone, tone, 0, 4)
		DeepUi.label(chip, str(DeepPets.LADDER[index]).to_lower(), 11 if phone else 13, Color("1a1405") if index == at else (DeepUi.PAPER if index > at else DeepUi.DIM))
	_cap(dice, "On its %s" % str(pet.die).to_lower(), Color("9fb0d8"))
	for entry in DeepPets.counted(pet):
		var move: Dictionary = entry.move
		var row := DeepUi.hbox(dice, int(DeepUi.pt(4)) if phone else 8)
		DeepUi.icon(row, str(move.get("glyph", "die")), DeepUi.pt(12) if phone else 16.0, Color("ffd76a"))
		DeepUi.label(row, str(move.get("name", "")), 11 if phone else 14, DeepUi.PAPER)
		var words: Label = DeepUi.label(row, DeepPets.face_words(pet, move), 11 if phone else 13, DeepUi.MUTED)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.clip_text = true
		if int(entry.count) > 1:
			DeepUi.label(row, "×%d" % int(entry.count), 11 if phone else 12, DeepUi.DIM)
	## Feeding it.
	var feed := DeepUi.vbox(cols, int(DeepUi.pt(4)) if phone else 8)
	feed.custom_minimum_size.x = DeepUi.pt(190) if phone else 300.0
	_cap(feed, "Feed it a stone", Color("6fe3b0"))
	var next: String = DeepPets.next_die(pet)
	var grows: String = ("%s to %s" % [str(pet.die).to_lower(), next.to_lower()]) if not DeepPets.topped(pet) else "+10% on every number"
	DeepUi.wrap(feed, "%s, +%d max HP, and healed as a rest heals." % [grows.capitalize() if DeepPets.topped(pet) else grows, int(DeepPets.section().get("feed_hp", 4))], 11 if phone else 13, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(186) if phone else 296.0)
	if not DeepPets.topped(pet):
		var fresh: Array = DeepPets.new_on(pet, next)
		if not fresh.is_empty():
			DeepUi.wrap(feed, "New on a %s: %s." % [next.to_lower(), DeepUi.series(fresh)], 11 if phone else 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(186) if phone else 296.0)
	var bag: Array = unit.get("haul", []).filter(func(st: Dictionary) -> bool: return DeepPets.feed_refusal(unit, st).is_empty())
	bag.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(DeepStone.value(a)) < int(DeepStone.value(b)))
	if bag.is_empty():
		DeepUi.wrap(feed, "Your bag holds nothing it can eat.", 11 if phone else 13, DeepUi.DIM, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(186) if phone else 296.0)
	else:
		if _sheet_pick.is_empty() or not bag.any(func(st: Dictionary) -> bool: return str(st.id) == _sheet_pick):
			_sheet_pick = str(bag[0].id)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", int(DeepUi.pt(4)) if phone else 8)
		grid.add_theme_constant_override("v_separation", int(DeepUi.pt(4)) if phone else 8)
		feed.add_child(grid)
		for stone in bag.slice(0, 6):
			var id: String = str(stone.id)
			var tile: PanelContainer = StoneCard.tile(grid, stone, DeepUi.pt(40) if phone else 60.0, not phone)
			tile.add_theme_stylebox_override("panel", StoneCard.tile_style(DeepUi.color(DeepStone.color(stone)) if bool(stone.get("appraised", false)) else DeepUi.MUTED, id == _sheet_pick))
			tile.mouse_filter = Control.MOUSE_FILTER_STOP
			tile.gui_input.connect(func(e: InputEvent) -> void:
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					_sheet_pick = id
					DeepAudio.play("ui_tap", {"volume": 0.5})
					_draw_sheet())
		if bag.size() > 6:
			DeepUi.label(feed, "%d more in your bag" % (bag.size() - 6), 11 if phone else 12, DeepUi.DIM)
		var picked: Dictionary = {}
		for stone in bag:
			if str(stone.id) == _sheet_pick:
				picked = stone
		var go: Button = DeepUi.icon_button(feed, "heart_plus", "Feed %s the %s" % [str(pet.get("name", "")), DeepStone.raw_name(picked).to_lower() if not bool(picked.get("appraised", false)) else DeepUi.skill_name(picked)], func() -> void:
			_screen.command.emit({"kind": "pet_feed", "stone_id": _sheet_pick})
			DeepAudio.play("pet_feed")
			_screen._later(0.2, _draw_sheet), 13 if phone else 16, Color("08140d"))
		var go_style := StyleBoxFlat.new()
		go_style.bg_color = Color("3fd08a")
		go_style.content_margin_left = 12
		go_style.content_margin_right = 12
		go.add_theme_stylebox_override("normal", go_style)
		go.custom_minimum_size.y = DeepUi.pt(44) if phone else 42.0
	var shut: Button = DeepUi.icon_button(feed, "close", "Close", close_sheet, 12 if phone else 14, DeepUi.MUTED)
	shut.custom_minimum_size.y = DeepUi.pt(44) if phone else 34.0
	if DeepDescent.in_battle(_screen.run):
		DeepUi.label(feed, "Stones are fed between fights.", 11 if phone else 12, DeepUi.DIM)

# --- a pet's last fight ---------------------------------------------------------------------------

func pets_after_fight(settle: Dictionary) -> void:
	## What each pet fetched, said; one that fell, mourned: a fanfare and its card.
	var fetched: Dictionary = settle.get("pets", {}).get(_screen.local_id, {})
	if not fetched.is_empty():
		var bits: Array = []
		if int(fetched.get("ore", 0)) > 0:
			bits.append("%d pyrite" % int(fetched.ore))
		if int(fetched.get("stones", 0)) > 0:
			bits.append(DeepUi.plural(int(fetched.stones), "raw stone"))
		_screen._later(1.6, func() -> void: _screen.toast("%s fetched %s." % [str(fetched.get("name", "Your pet")), DeepUi.series(bits)], Color("f0b44c"), "coins"))
	## The Oath Stone: a carat for a fight won under the vow, or the carats lost to a broken one.
	var sworn: Dictionary = settle.get("oath", {}).get(_screen.local_id, {})
	if not sworn.is_empty():
		var gem: Dictionary = DeepOddities.find_stone(_screen.me(), str(sworn.get("stone_id", "")))
		var gem_name: String = str(DeepStone.skill_of(gem).get("name", "gem"))
		if sworn.has("why"):
			_screen._later(1.3, func() -> void:
				DeepAudio.play("oath_break")
				_screen.toast("Your vow is broken: your %s loses %s." % [gem_name, DeepUi.plural(int(sworn.get("lost", 0)), "carat")], DeepUi.BAD, "contract", 3.4))
		elif int(sworn.get("gained", 0)) > 0:
			_screen._later(1.3, func() -> void:
				DeepAudio.play("oath_kept")
				_screen.toast("Vow kept: your %s gains %s (+%d so far)." % [gem_name, DeepUi.plural(int(sworn.gained), "carat"), int(sworn.get("total", 0))], Color("b98bff"), "contract", 3.4))
	var down: Dictionary = settle.get("boss_down", {}).get(_screen.local_id, {})
	if not down.is_empty():
		if down.has("oath_kept"):
			_screen._later(2.0, func() -> void: _screen.toast("Your oath is kept to the boss: its %s stay for the run." % DeepUi.plural(int(down.oath_kept), "carat"), Color("b98bff"), "contract", 3.4))
		if bool(down.get("birthstone_back", false)):
			_screen._later(2.6, func() -> void:
				DeepAudio.play("delver_swap")
				_screen.toast("Your own Birthstone comes home.", DeepUi.ACCENT, "flip", 3.0))
	if not str(settle.get("rift_key", "")).is_empty():
		_screen._later(1.0, func() -> void: DeepAudio.play("keystone_crack"))
	for gone in settle.get("pets_fell", []):
		var entry: Dictionary = gone
		var mine: bool = str(entry.get("unit", "")) == _screen.local_id
		_screen._later(1.1, func() -> void: _mourn(entry.get("pet", {}), mine, str(DeepDescent.player(_screen.run, str(entry.get("unit", ""))).get("name", ""))))

func _mourn(pet: Dictionary, mine: bool, owner: String) -> void:
	DeepAudio.play("pet_fanfare", {"volume": 0.9 if mine else 0.6})
	var phone: bool = DeepUi.phone
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.03, 0.06, 0.55)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen.add_child(veil)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(centre)
	var plate: PanelContainer = DeepUi.panel(centre, Color("0d1222"), Color("8a96b6"), 0, int(DeepUi.pt(10)) if phone else 22)
	var row := DeepUi.hbox(plate, int(DeepUi.pt(10)) if phone else 20)
	_portrait(row, str(pet.get("key", "")), DeepUi.pt(80) if phone else 130.0, true)
	var words := DeepUi.vbox(row, int(DeepUi.pt(3)) if phone else 6)
	DeepUi.title(words, "%s fell" % str(pet.get("name", "")), 24 if phone else 40, DeepUi.PAPER)
	var found: String = str(DeepContent.mine(str(pet.get("found_mine", ""))).get("name", "the mine"))
	DeepUi.label(words, "%s%s · with %s since %s, depth %d" % [DeepPets.name_of(str(pet.get("key", ""))), "" if mine else " (%s's)" % owner, "you" if mine else owner, found, int(pet.get("found_depth", 0))], 12 if phone else 15, DeepUi.MUTED)
	DeepUi.label(words, "%s together · %d damage · %s beside you" % [DeepUi.plural(int(pet.get("fights", 0)), "fight"), int(pet.get("damage", 0)), DeepUi.plural(int(pet.get("hits", 0)), "blow")], 12 if phone else 16, DeepUi.PAPER)
	DeepUi.label(words, "Tap to go on.", 11 if phone else 13, DeepUi.DIM)
	plate.modulate = Color(1, 1, 1, 0)
	var tween := plate.create_tween()
	tween.tween_property(plate, "modulate:a", 1.0, 0.6)
	var gone := func() -> void:
		if is_instance_valid(veil):
			var out := veil.create_tween()
			out.tween_property(veil, "modulate:a", 0.0, 0.4)
			out.tween_callback(veil.queue_free)
	veil.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			gone.call())
	_screen._later(6.0, gone)

# --- the Rift's remembered keystones (K3) -------------------------------------------------------

const Keystones = preload("res://view/run/parts/keystones.gd")
const KeystoneMarks = preload("res://view/run/keystone_marks.gd")

var _swap_open: bool = false

func rift_key_card(content: VBoxContainer) -> void:
	## A keystone a Rift boss gave up, waiting in the hall: take it, swap it in, or leave it.
	var offer: Dictionary = DeepDescent.rift_key(_screen.run)
	if offer.is_empty():
		return
	var phone: bool = DeepUi.phone
	var mine_key: String = str(offer.mine)
	var def: Dictionary = DeepContent.keystone(mine_key)
	var law: String = str(def.get("law", ""))
	var tone: Color = KeystoneMarks.tone(mine_key)
	var plate: PanelContainer = _screen._slate(content, tone, DeepUi.pt(8) if phone else 16.0)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := DeepUi.hbox(plate, int(DeepUi.pt(8)) if phone else 18)
	KeystoneMarks.mark(row, mine_key, DeepUi.pt(44) if phone else 76.0, "held")
	var words := DeepUi.vbox(row, int(DeepUi.pt(2)) if phone else 5)
	var mine_name: String = str(DeepContent.mine(mine_key).get("name", mine_key))
	DeepUi.label(words, ("%s keystone · out of its boss's hide" % Keystones.of_mine(mine_name)).to_upper(), 11 if phone else 12, tone)
	DeepUi.title(words, str(def.get("name", "")), 18 if phone else 26, DeepUi.PAPER)
	DeepUi.stat(words, "scales", "%s: %s" % [Keystones.law_name(law), Keystones.law_text(law)], DeepUi.PAPER, 11 if phone else 13)
	var carried: Array = DeepDescent.carried_keystones(_screen.run)
	DeepUi.label(words, "You carry %s. More laws pay nothing of themselves." % DeepUi.plural(carried.size(), "law"), 11 if phone else 12, DeepUi.MUTED)
	var said: String = str(offer.get("votes", {}).get(_screen.local_id, ""))
	var answers := DeepUi.hbox(words, int(DeepUi.pt(5)) if phone else 10)
	var say := func(choice: String, swap: String) -> void:
		DeepAudio.play("ui_confirm", {"volume": 0.7})
		_swap_open = false
		_screen.command.emit({"kind": "rift_key", "choice": choice, "swap": swap})
	for entry in [["take", "Take it", "check"], ["swap", "Swap it in", "flip"], ["leave", "Leave it", "next"]]:
		var choice: String = str(entry[0])
		var key: Button = DeepUi.icon_button(answers, str(entry[2]), str(entry[1]), func() -> void:
			if choice == "swap":
				_swap_open = not _swap_open
				_screen.show_state(_screen.run)
			else:
				say.call(choice, ""), 12 if phone else 15, DeepUi.GOLD_HI if said == choice or said.begins_with(choice + ":") else DeepUi.PAPER)
		key.custom_minimum_size = Vector2(0, DeepUi.pt(44) if phone else 40.0)
		if choice == "swap" and carried.is_empty():
			key.disabled = true
	if _swap_open and not carried.is_empty():
		var which := DeepUi.hbox(words, int(DeepUi.pt(4)) if phone else 8)
		DeepUi.label(which, "Its law ends:", 11 if phone else 13, DeepUi.MUTED)
		for held in carried:
			var held_key: String = str(held)
			var pick: Button = DeepUi.icon_button(which, "", Keystones.law_name(str(DeepContent.keystone(held_key).get("law", ""))), func() -> void: say.call("swap", held_key), 11 if phone else 13, KeystoneMarks.tone(held_key))
			pick.custom_minimum_size = Vector2(0, DeepUi.pt(44) if phone else 34.0)
	if _screen.run.get("players", []).size() > 1:
		var votes: Array = []
		for id in offer.get("votes", {}):
			votes.append("%s: %s" % [str(DeepDescent.player(_screen.run, str(id)).get("name", id)), str(offer.votes[id]).replace("swap:", "swap for ")])
		if not votes.is_empty():
			DeepUi.label(words, " · ".join(votes), 11 if phone else 12, DeepUi.MUTED)
	_screen._enter(plate, 0.1)

func rift_key_event(event: Dictionary) -> void:
	var decided: Dictionary = event.get("decided", {})
	if decided.is_empty():
		return
	DeepAudio.play("keystone_crack" if bool(decided.get("taken", false)) else "ui_close")
	var name: String = str(decided.get("name", "The keystone"))
	var words: String = "%s is the party's: its law binds every fight from here." % name if bool(decided.get("taken", false)) else "%s stays in the hall." % name
	if decided.has("swapped"):
		words = "%s is in; %s's law ends." % [name, str(DeepContent.keystone(str(decided.swapped)).get("name", "the other"))]
	_screen.toast(words, KeystoneMarks.tone(str(decided.get("mine", ""))), "lock_open", 3.6)
