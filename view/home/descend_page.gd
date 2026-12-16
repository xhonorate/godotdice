extends RefCounted
## Descend, the workshop's Home: where a run starts (the Poster redesign, November 27, 2026).
##
## On the desk the page stands on a field of the color of the Birthstone the delver goes down in,
## right of the menu column. At the left the delver: their portrait in an ink frame, the row that
## picks another (Q and E), and what they carry (their passive and Birthstone; the Hazard tier
## once the Rift has been reached). At the right their name large over a strip of their title and
## a strip of what goes down with them (health, dice, sockets; a socket opens their loadout), and
## the ink card of the way down: Expedition or the day's seam, the seven mines as numbered stops,
## the chosen mine with its record, crowns and purses, then the one green action that names the
## delver and the fare, insurance and the seed. On the day's seam the left side is the delver the
## day lends and the day's cards. The phone's page is view/phone/descend_phone.gd.

const MineMap = preload("res://view/home/mine_map.gd")
const Roster = preload("res://view/home/roster.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const Plates = preload("res://view/ui/plates.gd")
const Tips = preload("res://view/ui/tips.gd")

const DAILY_KIND_WORDS: Dictionary = {"rail": "Rail rule", "hazard": "Hazard", "blessing": "Blessing", "twist": "Twist"}
const SIDE_WIDTH: float = 450.0

## The desk's boxes (canvas px; SHELL.md part 3). Left: the portrait, the picker strip, the plate
## of what the delver carries. Right: the big name, its strip, the strip of what goes down, the card.
const PORTRAIT := Rect2(524, 92, 340, 340)
const PICKER := Rect2(518, 448, 352, 56)
const WAYS := Rect2(524, 520, 340, 356)
const NAME_AT := Vector2(900, 92)
const NAME_MOST: int = 172
const STRIP_AT := Vector2(912, 250)
const STATS := Rect2(892, 316, 640, 60)
const CARD := Rect2(904, 394, 672, 482)
## A head row on the expedition's card, as tall as the pill it may carry.
const HEAD_TALL: float = 27.0

static func build(home: Control, content: VBoxContainer) -> void:
	_to_the_quarry(home)
	if DeepUi.phone:
		load("res://view/phone/descend_phone.gd").build(home, content)
		return
	var daily: bool = not str(home.lobby.get("daily", "")).is_empty()
	var plan: Dictionary = DeepEconomy.daily_plan(day_of(home)) if daily else {}
	var who: String = DeepEconomy.daily_lapidary(plan) if daily else str(home.profile.get("current_character", DeepContent.starter_character()))
	var stone: Dictionary = Roster.daily_stone(plan) if daily else Roster.worn_stone(home.profile, who)
	## One color a context: the field is the Birthstone the delver goes down in.
	var tone: Color = poster_tone(HomeParts.birth_tone(stone))
	var page: Control = home.home_area(tone)
	var shade: Color = CaveShade.family_of(tone).get("shadow", tone.darkened(0.4))
	_portrait(home, page, who, stone, daily, shade)
	if daily:
		_lent_strip(home, page, plan)
		_day_cards(home, page, plan, stone)
	else:
		_picker(home, page, who)
		_ways(home, page, who, stone)
	_named(home, page, who, stone, daily, plan)
	_carried(home, page, who, stone, daily, plan)
	var card := _plate(page, CARD, shade)
	card.name = "WayDown"
	var box := DeepUi.vbox(card, 8)
	_mode_switch(home, box, daily)
	if daily:
		_day_card(home, box, plan)
	else:
		_mine_card(home, box)
	_fit_card(card)
	home.enter(card, 0.12)

const CaveShade = preload("res://view/home/cave_backdrop.gd")

static func _to_the_quarry(home: Control) -> void:
	## Every run starts at the Quarry (December 2026): a party set to another mine (a lobby from
	## before, a test) is set back to it by the host.
	if str(home.lobby.get("daily", "")).is_empty() and home.is_host and home.chosen_mine() != DeepContent.starter_mine():
		home.mine_chosen.emit.call_deferred(DeepContent.starter_mine())

static func poster_tone(tint: Color) -> Color:
	## A Birthstone's tint as a field: its own hue, bold and bright, as the mockups drew Ardor's deep
	## red as the poster red (e4515b). A grey or white stone stays as quiet as it is.
	if tint.s < 0.12:
		return Color.from_hsv(tint.h, tint.s, clampf(tint.v, 0.55, 0.8))
	return Color.from_hsv(tint.h, clampf(tint.s, 0.4, 0.68), maxf(tint.v, 0.88))

static func day_of(home: Control) -> String:
	var date: String = str(home.lobby.get("daily", ""))
	return date if not date.is_empty() else DeepEconomy.today()

static func _plate(page: Control, rect: Rect2, shade: Color) -> PanelContainer:
	## An ink plate on the field: opaque, its ends leaning, a hard shadow of the field's own shadow
	## 12 px down and right (the kit's plate, once the kit lane has it in).
	var plate := PanelContainer.new()
	var kit: Script = load("res://view/ui_kit.gd")
	if _kit_has("plate_style"):
		plate.add_theme_stylebox_override("panel", kit.call("plate_style", shade, 22.0, 12.0, DeepUi.INK))
	else:
		var box := StyleBoxFlat.new()
		box.bg_color = DeepUi.INK
		box.skew = Vector2(10.0 / maxf(rect.size.y, 1.0), 0.0)
		box.shadow_color = shade
		box.shadow_size = 0
		box.shadow_offset = Vector2(12, 12)
		box.content_margin_left = 26
		box.content_margin_right = 26
		box.content_margin_top = 20
		box.content_margin_bottom = 20
		box.anti_aliasing = true
		plate.add_theme_stylebox_override("panel", box)
	plate.mouse_filter = Control.MOUSE_FILTER_PASS
	plate.position = rect.position
	plate.size = rect.size
	plate.custom_minimum_size = rect.size
	page.add_child(plate)
	return plate

static func _kit_has(method: String) -> bool:
	## Whether the kit lane's piece has landed yet (KIT.md part 1 promises it).
	var kit: Script = load("res://view/ui_kit.gd")
	return kit.get_script_method_list().any(func(m: Dictionary) -> bool: return str(m.get("name", "")) == method)

static func _portrait(home: Control, page: Control, who: String, stone: Dictionary, daily: bool, shade: Color) -> void:
	## The delver going down in a square ink frame with cut corners (a painted portrait will fill
	## it later). A press opens their page on Delvers; on the day's seam it is the day's delver.
	var frame := PortraitFrame.new()
	frame.name = "Portrait"
	frame.shade = shade
	frame.position = PORTRAIT.position
	frame.size = PORTRAIT.size
	frame.custom_minimum_size = PORTRAIT.size
	page.add_child(frame)
	var face := Roster.Portrait.new(who, PORTRAIT.size - Vector2(36, 36), false, false, false, stone)
	face.position = Vector2(14, 14)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(face)
	if daily:
		frame.tooltip_text = "%s, lent for the day with the day's stones and dice." % DeepContent.character_title(who)
		frame.mouse_filter = Control.MOUSE_FILTER_PASS
	else:
		frame.tooltip_text = "%s: press for their page (dossier, sockets, Birthstones)." % DeepContent.character_title(who)
		frame.focus_mode = Control.FOCUS_ALL
		frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		frame.pressed.connect(func() -> void:
			DeepAudio.play("ui_tap")
			home._roster_pick = who
			home._roster_view = "dossier"
			home._bench_socket = -1
			home.open("delvers", true))
	home.enter(frame, 0.04)

class PortraitFrame extends Button:
	## The portrait's ink frame: a square with cut corners and a hard shadow of the field's shade.
	var shade: Color = Color.BLACK
	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		for look in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(look, StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", DeepUi.focus_ring(0, 4.0))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var w: float = size.x - 12.0
		var h: float = size.y - 12.0
		var cut: float = 26.0
		var shape := func(at: Vector2) -> PackedVector2Array:
			return PackedVector2Array([at + Vector2(cut, 0), at + Vector2(w - cut, 0), at + Vector2(w, cut), at + Vector2(w, h - cut),
				at + Vector2(w - cut, h), at + Vector2(cut, h), at + Vector2(0, h - cut), at + Vector2(0, cut)])
		draw_colored_polygon(shape.call(Vector2(12, 12)), shade)
		draw_colored_polygon(shape.call(Vector2.ZERO), DeepUi.PAPER if (is_hovered() and focus_mode != Control.FOCUS_NONE) else DeepUi.INK)
		if is_hovered() and focus_mode != Control.FOCUS_NONE:
			var inner := PackedVector2Array()
			for p in shape.call(Vector2.ZERO):
				inner.append(p.lerp(Vector2(w, h) * 0.5, 0.012))
			draw_colored_polygon(inner, DeepUi.INK)

static func _picker(home: Control, page: Control, current: String) -> void:
	## Who goes down: every delver's face on an ink strip, Q and E at its ends. A press picks; a
	## right-click (a held finger) opens their page. A locked one says how they join.
	var strip := PanelContainer.new()
	strip.name = "Picker"
	var box := StyleBoxFlat.new()
	box.bg_color = DeepUi.INK
	box.skew = Vector2(8.0 / PICKER.size.y, 0.0)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.anti_aliasing = true
	strip.add_theme_stylebox_override("panel", box)
	strip.position = PICKER.position
	strip.size = PICKER.size
	strip.custom_minimum_size = PICKER.size
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	page.add_child(strip)
	var row := DeepUi.hbox(strip, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var hint: String = "Q and E step through the delvers"
	var q := HomeParts.keycaps(row, ["Q"], hint)
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var owned: Array = DeepProfile.unlocked_characters(home.profile)
	for key in DeepContent.characters_in_unlock_order():
		var unlocked: bool = owned.has(str(key))
		var wears: Dictionary = Roster.worn_stone(home.profile, str(key)) if unlocked else {}
		var face := Roster.Portrait.new(str(key), Vector2(42, 42), not unlocked, str(key) == current, false, wears)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		face.tooltip_text = Roster.named(str(key), wears) if unlocked else "Locked. " + Roster.unlock_hint(str(key)) + "."
		row.add_child(face)
		if str(key) == current:
			face.tooltip_text += "\nGoing down. Right-click for their page."
		if unlocked:
			face.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			if str(key) != current:
				face.tooltip_text += "\nPress to go down as them. Right-click for their page."
			var picked: String = str(key)
			var their_page := func() -> void:
				DeepAudio.play("ui_tap")
				home._roster_pick = picked
				home._roster_view = "dossier"
				home._bench_socket = -1
				home.open("delvers", true)
			Tips.hold(face, their_page)
			face.gui_input.connect(func(event: InputEvent) -> void:
				if not event is InputEventMouseButton or not event.pressed:
					return
				if event.button_index == MOUSE_BUTTON_RIGHT:
					their_page.call()
				elif event.button_index == MOUSE_BUTTON_LEFT and picked != current:
					home.choose_character(picked))
			if str(key) != current:
				DeepUi.juice(face, 1.08)
		else:
			face.modulate.a = 0.55
		if bool(home.profile.get("characters", {}).get(str(key), {}).get("fresh", false)):
			HomeParts.pin(face, 0, home.PIP_NEW, true)
	var e := HomeParts.keycaps(row, ["E"], hint)
	e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.enter(strip, 0.08)

static func _lent_strip(home: Control, page: Control, plan: Dictionary) -> void:
	## On the day's seam the picker's place says who the day lends: nobody else can go down today.
	var strip := PanelContainer.new()
	strip.name = "Lent"
	var box := StyleBoxFlat.new()
	box.bg_color = DeepUi.INK
	box.skew = Vector2(8.0 / PICKER.size.y, 0.0)
	box.content_margin_left = 18
	box.content_margin_right = 14
	box.anti_aliasing = true
	strip.add_theme_stylebox_override("panel", box)
	strip.position = PICKER.position
	strip.size = PICKER.size
	strip.custom_minimum_size = PICKER.size
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	strip.tooltip_text = "The whole party goes down as this delver, with the stones and dice the day lends. Nothing of yours goes down."
	page.add_child(strip)
	var column := DeepUi.vbox(strip, 0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	DeepUi.label(column, "LENT FOR THE DAY", 12, DeepUi.DIM).add_theme_font_override("font", DeepUi.caps_font())
	var said := DeepUi.label(column, lent_words(plan), 16, DeepUi.PAPER)
	said.name = "LentAs"
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.clip_text = true
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	said.custom_minimum_size.x = PICKER.size.x - 40.0
	home.enter(strip, 0.08)

static func _ways(home: Control, page: Control, who: String, stone: Dictionary) -> void:
	## What the delver carries down, on an ink plate under the picker: their passive and the
	## Birthstone they wear, each named in its color with what it does; under it the Hazard tier
	## once the Rift has been reached (`_hazard`).
	var character: Dictionary = DeepContent.character(who)
	var shade: Color = CaveShade.family_of(poster_tone(HomeParts.birth_tone(stone))).get("shadow", Color.BLACK)
	var hazard_on: bool = DeepProfile.hazard_top(home.profile) > 0
	var rect := WAYS
	if hazard_on:
		rect.size.y -= 122.0
	var plate := _plate(page, rect, shade)
	plate.name = "Ways"
	var box := DeepUi.vbox(plate, 4)
	var passive: Dictionary = character.get("passive", {})
	_small_caps(box, "PASSIVE")
	var passive_name := DeepUi.label(box, str(passive.get("name", "Passive")), 20, DeepUi.ACCENT_HI)
	passive_name.add_theme_font_override("font", DeepUi.display_font())
	DeepUi.name_look(passive_name, 20, Color(0, 0, 0, 0))
	var passive_words := DeepUi.wrap(box, str(passive.get("text", "")), 14, DeepUi.MUTED)
	passive_words.custom_minimum_size.x = rect.size.x - 52.0
	DeepUi.gap(box, 6)
	_small_caps(box, "BIRTHSTONE")
	var tone: Color = Roster.stone_tone(stone) if not stone.is_empty() else DeepUi.INFO
	var worn := DeepUi.label(box, str(stone.get("name", "Birthstone")), 20, HomeParts.tone_words(tone))
	worn.name = "WornStone"
	worn.add_theme_font_override("font", DeepUi.display_font())
	DeepUi.name_look(worn, 20, Color(0, 0, 0, 0))
	worn.mouse_filter = Control.MOUSE_FILTER_PASS
	worn.tooltip_text = "%s wears %s. %s" % [str(character.get("name", who)), str(stone.get("name", "")), DeepUi.phone_words("Click the Birthstone at the end of their sockets to change it.")]
	var words := HomeParts.stone_words(box, str(stone.get("text", "")), stone, 14, DeepUi.MUTED, rect.size.x - 52.0)
	words.name = "WornWords"
	## As tall as what it says: the field shows under it.
	plate.custom_minimum_size.y = 0.0
	plate.size.y = 0.0
	home.enter(plate, 0.1)
	if hazard_on:
		_hazard(home, page, Rect2(WAYS.position.x, WAYS.end.y - 110.0, WAYS.size.x, 110.0), shade)

static func _small_caps(parent: Node, text: String, tone: Color = DeepUi.DIM) -> Label:
	## The small capital label over a block (the kit's small_label, once it has landed).
	if _kit_has("small_label"):
		return load("res://view/ui_kit.gd").call("small_label", parent, text, tone)
	var said := DeepUi.label(parent, text, 12, tone)
	said.add_theme_font_override("font", DeepUi.caps_font())
	DeepUi.set_text_size(said, 12)
	said.add_theme_font_override("font", DeepUi.caps_font())
	return said

static func _hazard(home: Control, page: Control, rect: Rect2, shade: Color) -> void:
	## The Hazard tier the party goes down on (docs/HAZARDS.md), once the Rift has been reached:
	## the tier and its newest hazard, a step down and up, and a pip for every tier (lit to the
	## party's, locked past the highest open to everyone). The host picks; a guest is told so.
	var tier: int = int(home.lobby.get("hazard", 0))
	var top: int = DeepProfile.hazard_top(home.profile)
	var cap: int = mini(party_cap(home.lobby), top)
	var plate := _plate(page, rect, shade)
	plate.name = "Hazard"
	plate.tooltip_text = MineMap.hazard_list(tier)
	var box := DeepUi.vbox(plate, 6)
	var head := DeepUi.hbox(box, 6)
	var said := DeepUi.label(head, "HAZARD %d" % tier if tier > 0 else "NO HAZARD", 15, DeepUi.INK if tier > 0 else DeepUi.MUTED)
	said.add_theme_font_override("font", DeepUi.caps_font())
	var chip_box := StyleBoxFlat.new()
	chip_box.bg_color = Color("ff7a6b") if tier > 0 else DeepUi.SLATE_HI
	chip_box.skew = Vector2(0.2, 0)
	chip_box.content_margin_left = 8
	chip_box.content_margin_right = 8
	said.add_theme_stylebox_override("normal", chip_box)
	var adds: Dictionary = DeepContent.hazard_tier(tier)
	var line := DeepUi.label(head, (str(adds.get("name", "")) + (" +%d" % (tier - 1) if tier > 1 else "")) if tier > 0 else "The ordinary map", 13, DeepUi.PAPER if tier > 0 else DeepUi.MUTED)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.clip_text = true
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	## The step down and up at the head's right end, slim, and the pips the plate's whole width
	## under it (December 9, 2026: between the two keys twenty-one diamonds had 9 px each and ran
	## into each other). The newest rule's line is the phone's short one ("Lean Seams +12").
	var steps := DeepUi.hbox(head, 2)
	steps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for way in [-1, 1]:
		var to: int = tier + way
		var step := DeepUi.icon_button(steps, "prev" if way < 0 else "next", "", Callable(), 14, DeepUi.PAPER)
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var worn: StyleBox = step.get_theme_stylebox(state)
			if worn != null:
				var slim: StyleBox = worn.duplicate()
				slim.content_margin_left = 4
				slim.content_margin_right = 4
				step.add_theme_stylebox_override(state, slim)
		step.custom_minimum_size = Vector2(28, 30)
		step.tooltip_text = ("Hazard %d" % to) if to >= 0 and to <= cap else ("No lower tier" if to < 0 else "Reach the Rift on Hazard %d to open the next" % tier)
		step.disabled = to < 0 or to > cap
		step.pressed.connect(func() -> void:
			if not home.is_host:
				home.refuse_at(step, "The host picks the Hazard tier.")
				return
			DeepAudio.play("ui_confirm", {"volume": 0.7})
			home.hazard_chosen.emit(to))
		if way < 0:
			var pips := HazardPips.new(tier, top, cap, home.is_host)
			pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pips.custom_minimum_size.y = 36
			pips.picked.connect(func(picked: int) -> void:
				if not home.is_host:
					home.refuse_at(pips, "The host picks the Hazard tier.")
					return
				DeepAudio.play("ui_confirm", {"volume": 0.7})
				home.hazard_chosen.emit(picked))
			box.add_child(pips)
	home.enter(plate, 0.12)

class HazardPips extends Control:
	## A leaning diamond for every tier, 0 to the ladder's top: lit to the party's tier, the
	## party's own filled and rimmed in paper, ink in a coral rim up to the highest open to
	## everyone, quiet past it. A press picks one (the host's); each says what it adds.
	signal picked(tier: int)
	var tier: int = 0
	var top: int = 0
	var cap: int = 0
	var host: bool = true
	var _hover: int = -1
	func _init(at: int, highest: int, party: int, can_pick: bool) -> void:
		tier = at
		top = highest
		cap = party
		host = can_pick
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _step() -> float:
		return size.x / float(DeepContent.hazard_max() + 1)
	func _at(x: float) -> int:
		return clampi(int(x / maxf(1.0, _step())), 0, DeepContent.hazard_max())
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var over: int = _at(event.position.x)
			if over != _hover:
				_hover = over
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if host and over <= cap else Control.CURSOR_ARROW
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var at: int = _at(event.position.x)
			if at != tier and at <= cap:
				picked.emit(at)
	func _get_tooltip(at_position: Vector2) -> String:
		var at: int = _at(at_position.x)
		if at == 0:
			return "Hazard 0: no hazards. Start in any mine you have opened."
		var entry: Dictionary = DeepContent.hazard_tier(at)
		var adds: String = "Hazard %d adds %s: %s" % [at, str(entry.get("name", "")), str(entry.get("text", ""))]
		if at > top:
			return "%s\nReach the Rift on Hazard %d to open it." % [adds, at - 1]
		if at > cap:
			return "%s\nNot everyone in the party has it open." % adds
		return adds
	func _draw() -> void:
		var step: float = _step()
		var coral := Color("ff7a6b")
		## Every diamond keeps inside its own step with a gap to the next, however long the
		## ladder (December 9, 2026: they overlapped): as wide as its step allows, never wider, and
		## taller than wide when the step is narrow. The party's tier stands taller, not wider;
		## every fifth a little taller, to count by.
		var rim: float = 2.0 if step >= 16.0 else 1.5
		var gap: float = maxf(2.0, step * 0.16)
		var half_w: float = clampf(step * 0.5 - gap * 0.5 - rim, 1.5, 7.0)
		var most: float = size.y * 0.5 - rim - 1.0
		for at in range(DeepContent.hazard_max() + 1):
			var c := Vector2(step * (float(at) + 0.5), size.y * 0.5)
			var half_h: float = minf(maxf(half_w, 6.0) + (1.5 if at % 5 == 0 and at > 0 else 0.0), most - 4.0)
			var edge: Color = (coral if at > 0 else DeepUi.MUTED) if at <= cap else DeepUi.LINE
			var fill: Color = DeepUi.INK
			if at == tier:
				fill = coral if at > 0 else DeepUi.MUTED
				edge = DeepUi.PAPER
				half_h = minf(half_h + 4.0, most)
			elif at > 0 and at < tier:
				fill = coral.darkened(0.45)
			if at == _hover and host and at <= cap:
				edge = edge.lightened(0.4)
			## The lean stays inside the diamond's own width, so its tips never reach the next.
			var by: float = minf(half_h * 0.28, half_w * 0.6)
			var out_w: float = half_w + rim
			var out_h: float = half_h + rim * maxf(1.0, half_h / half_w) * 0.8
			draw_colored_polygon(PackedVector2Array([c + Vector2(by, -out_h), c + Vector2(out_w, 0), c + Vector2(-by, out_h), c + Vector2(-out_w, 0)]), edge)
			draw_colored_polygon(PackedVector2Array([c + Vector2(by, -half_h), c + Vector2(half_w, 0), c + Vector2(-by, half_h), c + Vector2(-half_w, 0)]), fill)

static func _day_cards(home: Control, page: Control, plan: Dictionary, stone: Dictionary) -> void:
	## On the day's seam the plate under the strip holds the day's four cards (each named in its
	## kind's color with what it does) and what the day lends.
	var shade: Color = CaveShade.family_of(poster_tone(HomeParts.birth_tone(stone))).get("shadow", Color.BLACK)
	var plate := _plate(page, WAYS, shade)
	plate.name = "DayCards"
	var box := DeepUi.vbox(plate, 6)
	_small_caps(box, "TODAY'S SEAM")
	for key in [str(plan.rail)] + plan.get("mods", []):
		var mod: Dictionary = DeepEconomy.daily_mod(str(key))
		var kind: String = str(mod.get("kind", "hazard"))
		var hue: Color = _daily_tone(kind)
		var line := DeepUi.hbox(box, 8)
		DeepUi.icon(line, str(mod.get("glyph", "spark")), 20, hue, str(DAILY_KIND_WORDS.get(kind, ""))).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var name: String = str(mod.get("name", key))
		if str(key) == "DROUGHT" and plan.has("drought"):
			name = "%s: no %s" % [name, str(DeepContent.color(str(plan.drought)).get("name", plan.drought))]
		if str(key) == "BORROWED_BIRTHSTONE" and plan.has("birthstone"):
			name = borrowed_words(name, plan)
		var words := _card_words(name, str(DAILY_KIND_WORDS.get(kind, "")), str(mod.get("text", "")), hue.lightened(0.1))
		words.custom_minimum_size.x = WAYS.size.x - 52.0 - 28.0
		line.add_child(words)
	if not lent_note(plan).is_empty():
		DeepUi.wrap(box, lent_note(plan), 13, Roster.stone_tone(stone)).name = "LentStone"
	home.enter(plate, 0.1)

static func _named(home: Control, page: Control, who: String, stone: Dictionary, daily: bool, plan: Dictionary) -> void:
	## The delver's name, as large as the right side lets it stand, and their title on the ink strip.
	var character: Dictionary = DeepContent.character(who)
	var text: String = str(character.get("name", who))
	var room: float = 1576.0 - NAME_AT.x
	var px: int = NAME_MOST
	var font: Font = DeepUi.display_font()
	while px > 96 and font.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 0.18 > room:
		px -= 2
	var big := DeepUi.facet_name(page, text, px, DeepUi.PAPER, DeepUi.INK)
	big.name = "BigName"
	big.position = NAME_AT + Vector2(0, -px * 0.2)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title: String = DeepContent.character_title(who)
	var after: String = title.substr(title.find(",") + 1).strip_edges() if title.contains(",") else title
	if not Roster.is_first(who, stone):
		after = "%s, in %s" % [after, str(stone.get("name", ""))]
	if daily:
		after = "%s, lent for the day" % after
	## The strip steps its words down until it ends inside the page, as the name over it does:
	## "the Harlequin, in Highs and Lows, lent for the day" ran 10 px past the edge at 32.
	var strip_room: float = 1576.0 - STRIP_AT.x
	var strip_px: int = 32
	while strip_px > 22 and _strip_wide(font, after, strip_px) > strip_room:
		strip_px -= 2
	var strip: Control = home.panel_strip(page, after, strip_px)
	strip.position = STRIP_AT
	if not home._fresh or DeepUi.headless():
		return
	home._slam(big, 0.16)

static func _strip_wide(font: Font, text: String, size: int) -> float:
	## How wide the kit's title strip stands with `text` at `size`: its words and the margin
	## each side (`DeepUi.title_strip`).
	var px: float = float(DeepUi.readable(size))
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x + roundf(px * 0.7) * 2.0

static func _carried(home: Control, page: Control, who: String, stone: Dictionary, daily: bool, plan: Dictionary) -> void:
	## What goes down with them, on an ink strip under the title: health, the five dice, and the
	## sockets with the Birthstone at their end (a press on a socket opens it on Delvers). On the
	## day's seam the day's stones in its sockets, which nobody changes.
	var strip := PanelContainer.new()
	strip.name = "Carried"
	var box := StyleBoxFlat.new()
	box.bg_color = DeepUi.INK
	box.skew = Vector2(10.0 / STATS.size.y, 0.0)
	box.content_margin_left = 22
	box.content_margin_right = 22
	box.anti_aliasing = true
	strip.add_theme_stylebox_override("panel", box)
	strip.position = STATS.position
	strip.size = STATS.size
	strip.custom_minimum_size = STATS.size
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	page.add_child(strip)
	var row := DeepUi.hbox(strip, 12)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	var character: Dictionary = DeepContent.character(who)
	var hp := DeepUi.hbox(row, 6)
	hp.mouse_filter = Control.MOUSE_FILTER_PASS
	hp.tooltip_text = "Health: %s goes down with %d." % [str(character.get("name", who)), int(character.get("hp", 0))]
	DeepUi.icon(hp, "heart", 22, DeepUi.GOOD).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hp_said := DeepUi.label(hp, str(int(character.get("hp", 0))), 26, DeepUi.PAPER)
	hp_said.add_theme_font_override("font", DeepUi.display_font())
	hp_said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DeepUi.name_look(hp_said, 26, Color(0, 0, 0, 0))
	var unit := DeepUi.label(hp, "HP", 13, DeepUi.MUTED)
	unit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bar_rule(row)
	if not daily:
		var loadout: Dictionary = DeepProfile.loadout(home.profile, who)
		var dice := DeepUi.hbox(row, 5)
		dice.name = "Dice"
		dice.mouse_filter = Control.MOUSE_FILTER_PASS
		dice.tooltip_text = home.OWN_DICE
		for die in loadout.dice:
			var die_thumb := Thumbs.DieThumb.new(die, 34)
			die_thumb.mouse_filter = Control.MOUSE_FILTER_PASS
			die_thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dice.add_child(die_thumb)
		_bar_rule(row)
		var rail := DeepUi.hbox(row, 4)
		rail.name = "Sockets"
		## The Birthstone at the strip's end changes the one worn, here (the owner's request,
		## December 2, 2026): a press hangs their three under it.
		home.socket_strip(rail, who, loadout, 38.0, false, func(index: int) -> void: home.edit_loadout(who, index), barred(home, who), barred_tip(home), true)
	else:
		var seat: int = maxi(0, home.lobby.get("order", []).find(home.local_id))
		var stones: Array = DeepEconomy.daily_rail(plan, who, seat)
		var sockets: Array = character.get("sockets", [])
		var rail := DeepUi.hbox(row, 4)
		rail.name = "Sockets"
		for index in range(sockets.size()):
			var lent: Variant = stones[index] if index < stones.size() else null
			home.kit_socket(rail, str(sockets[index]), lent if lent is Dictionary else {}, 38.0)
		home.kit_socket(rail, "BIRTHSTONE", stone, 38.0)
	home.enter(strip, 0.06)

static func _bar_rule(row: Node) -> void:
	## A thin upright rule between the strip's three parts.
	var rule := ColorRect.new()
	rule.color = DeepUi.LINE
	rule.custom_minimum_size = Vector2(2, 30)
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rule)

static func _mine_card(home: Control, box: VBoxContainer) -> void:
	## The expedition (review page S4, December 2026): every run starts at the Quarry, so the mine
	## tabs that picked a deep start are gone. The run's route (I the Quarry, II and III chosen at
	## the forks, the Rift if the party dares), a line on how it goes, the record of the mines
	## beaten with the best run, then what stands between the party and the way down, and the way down.
	var tier: int = int(home.lobby.get("hazard", 0))
	var records: Dictionary = DeepProfile.mine_records(home.profile, tier)
	var head := DeepUi.section(box, "", "Every run", DeepUi.ACCENT, 13)
	head.name = "EveryRun"
	## As tall with the Hazard pill as without it: turning a tier on or off moved everything
	## under it (the owner, December 2, 2026).
	head.custom_minimum_size.y = HEAD_TALL
	if tier > 0:
		var hz := DeepUi.pill(head, "skull", "Hazard %d" % tier, Color("ff7a6b"), 13, MineMap.hazard_list(tier))
		hz.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_party_ready(home, head)
	DeepUi.gap(box, 2).name = "RouteGap"
	route_row(box, records)
	DeepUi.gap(box, 2).name = "RunGap"
	var told := DeepUi.wrap(box, "After each boss, choose the next mine or ride up: its gems are the ones you find.", 14, Color("cfd2da"))
	told.name = "RunWords"
	told.custom_minimum_size.x = CARD.size.x - 48.0
	DeepUi.gap(box, 1).name = "BeatenGap"
	var beaten_head := DeepUi.section(box, "", "Mines beaten", DeepUi.ACCENT, 13)
	beaten_head.name = "MinesBeaten"
	beaten_head.custom_minimum_size.y = HEAD_TALL
	var best: String = best_run_words(home.profile)
	if not best.is_empty():
		var pill := DeepUi.pill(beaten_head, "crown", "Best: " + best, DeepUi.ACCENT_HI, 13, "Your deepest run: the mines it went through and how far it got.")
		pill.name = "BestRun"
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var grid := GridContainer.new()
	grid.name = "Records"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(grid)
	var tile_w: float = floorf((CARD.size.x - 48.0 - 12.0) / 3.0)
	for key in DeepContent.mines_in_order():
		if DeepContent.is_endless(str(key)):
			continue
		grid.add_child(_record_tile(str(key), records.get(str(key), {}), tile_w))
	## What stands in the way or is worth knowing, a line each: a refusal, the loadout's luck.
	var said := DeepUi.vbox(box, 4)
	said.name = "Said"
	var current: String = str(home.profile.get("current_character", DeepContent.starter_character()))
	var light: float = _loadout_luck(home, current)
	var luck: Dictionary = luck_said(loaded(home, current))
	if not barred(home, current).is_empty():
		DeepUi.stat(said, "cross_out", "%d stay home: %s" % [barred(home, current).size(), "Narrow Shaft lets only the first %d down" % DeepDescent.rail_limit(tier)], DeepUi.BAD, 13, barred_tip(home))
	elif not luck.is_empty():
		var why := DeepUi.stat(said, "gem", "%s %s · %s" % [str(luck.short), MineMap.luck_stars(light).strip_edges(), str(luck.why)], DeepUi.GOOD if light > 0.0 else DeepUi.BAD, 13, str(luck.tip))
		why.name = "LuckWhy"
		_wrap_stat(why)
	DeepUi.spacer(box, false)
	_go(home, box)

static func route_row(parent: Node, records: Dictionary = {}) -> HBoxContainer:
	## Every run's route, as leaning steps with arrows between: I the Quarry (its depths), the
	## places chosen at the forks (dashed: one of so many mines), and the Rift at the end. The
	## phone's is a line of short ones (descend_phone.gd).
	var phone: bool = DeepUi.phone
	var row := DeepUi.hbox(parent, int(DeepUi.pt(3)) if phone else 8)
	row.name = "Route"
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var slots: int = DeepDescent.run_mines()
	var offered: int = int(DeepContent.constant("fork_offers", 2))
	var starter: String = DeepContent.starter_mine()
	var depth: int = int(DeepDescent.slot_tuning(1).get("depth", DeepContent.mine_bottom(starter)))
	var steps: Array = [{"kind": "done", "name": "%s · %s" % [Numerals.slot_numeral(1), DeepContent.mine_name(starter)], "short": "I Quarry", "under": "%d depths" % depth,
		"tone": Color(str(DeepContent.mine(starter).get("palette", "c9a26b"))), "tip": "Every run starts at the Quarry: %d depths, its boss at the bottom." % depth}]
	for place in range(2, slots + 1):
		var from: int = offered if place == 2 else maxi(1, offered)
		steps.append({"kind": "pick", "name": "%s · your pick" % Numerals.slot_numeral(place), "short": "%s pick" % Numerals.slot_numeral(place),
			"under": "1 of %d mines" % from if place == 2 else "1 of %d" % from, "tone": DeepUi.ACCENT,
			"tip": ("After the Quarry's boss: one of %d mines, or ride up. The whole route is drawn when the run starts, so you can see where each leads." % from) if place == 2
				else "After mine %s's boss: one of the %d mines the mine before it leads to, or ride up." % [Numerals.slot_numeral(place - 1), from]})
	var rift: String = DeepDescent.endless_mine()
	if not rift.is_empty():
		var open: bool = bool(records.get(rift, {}).get("unlocked", false))
		steps.append({"kind": "rift", "name": "∞ · Rift", "short": "∞ Rift", "under": "open" if open and phone else "if you dare", "tone": Color(str(DeepContent.mine(rift).get("palette", "8b7dff"))),
			"tip": "After the third boss the run is won. The Rift below it has no bottom, and every gem can turn up there."})
	for index in range(steps.size()):
		if index > 0:
			var arrow := DeepUi.label(row, "→", 12 if phone else 18, DeepUi.MUTED)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_RouteStep.new(steps[index]))
	return row

class Numerals:
	static func slot_numeral(slot: int) -> String:
		return ["I", "II", "III", "IV", "V", "VI"][slot - 1] if slot >= 1 and slot <= 6 else str(slot)

class _RouteStep extends PanelContainer:
	## One step of the route: the Quarry on gold, a place chosen at a fork in a dashed outline,
	## the Rift on violet; its name in capitals over a short line (the phone: the name alone).
	var step: Dictionary = {}
	func _init(of: Dictionary) -> void:
		step = of
		var phone: bool = DeepUi.phone
		var style := StyleBoxEmpty.new()
		style.content_margin_left = DeepUi.pt(9) if phone else 16.0
		style.content_margin_right = DeepUi.pt(8) if phone else 14.0
		style.content_margin_top = DeepUi.pt(3) if phone else 7.0
		style.content_margin_bottom = DeepUi.pt(3) if phone else 7.0
		add_theme_stylebox_override("panel", style)
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = str(of.get("tip", ""))
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var words := DeepUi.vbox(self, -2)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kind: String = str(of.get("kind", ""))
		var ink: Color = {"done": Color("f2cf6a"), "pick": DeepUi.PAPER, "rift": Color("b3a6ff")}.get(kind, DeepUi.PAPER)
		var named := DeepUi.label(words, str(of.get("short" if phone else "name", "")), 12 if phone else 15, ink)
		named.add_theme_font_override("font", DeepUi.caps_font())
		named.uppercase = true
		named.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not phone:
			DeepUi.label(words, str(of.get("under", "")), 12, DeepUi.MUTED).mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var lean: float = DeepUi.pt(4) if DeepUi.phone else 7.0
		var corners := PackedVector2Array([Vector2(lean, 0), Vector2(size.x, 0), Vector2(size.x - lean, size.y), Vector2(0, size.y)])
		match str(step.get("kind", "")):
			"done":
				draw_colored_polygon(corners, Color("4a4031"))
			"rift":
				draw_colored_polygon(corners, Color("2a2350"))
			_:
				var ring: Array = Array(corners)
				ring.append(corners[0])
				for index in range(ring.size() - 1):
					draw_dashed_line(ring[index], ring[index + 1], Color(DeepUi.PAPER, 0.55), 1.5, 4.0)

static func _record_tile(key: String, record: Dictionary, width: float) -> PanelContainer:
	## A mine in the record of mines beaten: its name in its color and how far it has gone:
	## beaten (with its crown), the Wardens felled, the deepest reached, or not yet.
	var tone: Color = Color(str(DeepContent.mine(key).get("palette", "c9a26b")))
	var beaten: bool = bool(record.get("boss", false))
	var deepest: int = int(record.get("deepest", 0))
	var met: bool = beaten or deepest > 0
	var tile := PanelContainer.new()
	tile.name = "Record_" + key
	var style := DeepUi.lean(DeepUi.flat(DeepUi.SLATE_LOW.lerp(tone, 0.16 if met else 0.04), Color(0, 0, 0, 0), 0, 0))
	style.border_color = tone if met else tone.darkened(0.55)
	style.border_width_left = 3
	style.content_margin_left = 12
	style.content_margin_right = 10
	tile.add_theme_stylebox_override("panel", style)
	tile.custom_minimum_size = Vector2(width, 34)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	var line := DeepUi.hbox(tile, 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var named := DeepUi.label(line, DeepContent.mine_name(key).trim_prefix("The "), 14, tone.lightened(0.35) if met else DeepUi.DIM)
	named.add_theme_font_override("font", DeepUi.caps_font())
	named.uppercase = true
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var crowns: int = DeepContent.mine(key).get("warden_depths", []).size() + 1
	var felled: int = mini(record.get("wardens", []).size(), crowns - 1)
	var said: String = "Not yet"
	if beaten:
		said = "Beaten"
	elif felled > 0:
		said = "%d of %d" % [felled, crowns]
	elif deepest > 0:
		said = "Deepest %d" % deepest
	if beaten or felled > 0:
		DeepUi.icon(line, "crown", 14, DeepUi.ACCENT_HI if beaten else DeepUi.ACCENT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.label(line, said, 12, DeepUi.PAPER if met else DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.tooltip_text = "%s: %s%s" % [DeepContent.mine_name(key), "its boss beaten" if beaten else ("%d of %d crowns" % [felled, crowns] if felled > 0 else ("deepest %d" % deepest if deepest > 0 else "not met yet")),
		", %s" % DeepUi.plural(int(record.get("runs", 0)), "run") if int(record.get("runs", 0)) > 0 else ""]
	return tile

static func best_run_words(profile: Dictionary) -> String:
	## The deepest run in the ledger: "Quarry → Seeps → Glass Veins · Rift depth 6", or where a
	## run kept no route, the mine it ended in and the depth ("Glass Veins depth 11"). "" for none.
	var best: Dictionary = {}
	var best_score: int = -1
	for entry in profile.get("history", []):
		if not entry is Dictionary or bool(entry.get("daily", false)):
			continue
		var route: Array = entry.get("route", [])
		var mine: String = str(entry.get("mine", ""))
		var places: int = route.size() if not route.is_empty() else (4 if DeepContent.is_endless(mine) else (1 if mine == DeepContent.starter_mine() else 2))
		var score: int = places * 1000 + int(entry.get("depth", 0))
		if score > best_score:
			best_score = score
			best = entry
	if best.is_empty() or int(best.get("depth", 0)) <= 0:
		return ""
	var short := func(key: Variant) -> String: return DeepContent.mine_name(str(key)).trim_prefix("The ")
	var route: Array = best.get("route", [])
	var last: String = str(best.get("mine", ""))
	if route.size() > 1:
		var through: Array = route.slice(0, route.size() - 1).map(short)
		return "%s · %s depth %d" % [" → ".join(through), short.call(last), int(best.get("depth", 0))] if DeepContent.is_endless(last) \
			else "%s depth %d" % [" → ".join(route.map(short)), int(best.get("depth", 0))]
	return "%s depth %d" % [short.call(last), int(best.get("depth", 0))]

static func _wrap_stat(row: Control) -> void:
	var words: Node = row.get_node_or_null("Value")
	if words is Label:
		(words as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(words as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func _stop(home: Control, key: String, record: Dictionary, chosen: bool, tier: int) -> Button:
	## One mine as a numbered stop in its own color: lit when chosen, a padlock when sealed (a
	## press, a hold or the pointer says what opens it), a crown once its bottom has fallen.
	var stop := MineStop.new()
	stop.name = "Stop_" + key
	stop.numeral = MineMap.numeral(key)
	stop.tone = Color(str(DeepContent.mine(key).get("palette", "c9a26b")))
	stop.chosen = chosen
	stop.sealed = not bool(record.get("unlocked", false))
	stop.beaten = bool(record.get("boss", false))
	stop.custom_minimum_size = Vector2(46, 42)
	var name: String = DeepContent.mine_name(key)
	if stop.sealed:
		stop.tooltip_text = "%s, sealed. %s" % [name, MineMap.sealed_hint(key, tier)]
	else:
		stop.tooltip_text = "%s%s\n%s" % [name, " (chosen)" if chosen else "", "Deepest %d%s." % [int(record.get("deepest", 0)), " · bottom beaten" if stop.beaten else ""]]
		if not home.is_host and not chosen:
			stop.tooltip_text += "\nThe host picks the mine."
	stop.pressed.connect(func() -> void:
		if stop.sealed:
			home.refuse_at(stop, "%s is sealed. %s" % [name, MineMap.sealed_hint(key, tier)])
		elif not home.is_host:
			if not chosen:
				home.refuse_at(stop, "The host picks the mine.")
		elif not chosen:
			DeepAudio.play("ui_confirm", {"volume": 0.7})
			home.mine_chosen.emit(key))
	Tips.hold(stop, Callable())
	return stop

class MineStop extends Button:
	## A stop's leaning slab: ink with its numeral in the mine's color and a bar of it underneath;
	## filled with the color and inked when chosen; slate with a padlock when sealed.
	var numeral: String = ""
	var tone: Color = Color.WHITE
	var chosen: bool = false
	var sealed: bool = false
	var beaten: bool = false
	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for look in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(look, StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", DeepUi.focus_ring(0, 3.0))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var by: float = 6.0
		var hot: bool = is_hovered()
		var fill: Color = DeepUi.SLATE if sealed else (tone if chosen else (DeepUi.SLATE_HI if hot else DeepUi.SLATE))
		draw_colored_polygon(PackedVector2Array([Vector2(by, 0), Vector2(w, 0), Vector2(w - by, h), Vector2(0, h)]), fill)
		if not chosen and not sealed:
			draw_colored_polygon(PackedVector2Array([Vector2(1.0, h - 4.0), Vector2(w - by + 0.6, h - 4.0), Vector2(w - by, h), Vector2(0, h)]), tone)
		if sealed:
			var lock: Texture2D = load("res://view/gems/gem_icons.gd").texture("lock", 48)
			draw_texture_rect(lock, Rect2(Vector2(w * 0.5 - 9.0, h * 0.5 - 9.0), Vector2(18, 18)), false, DeepUi.DIM if not hot else DeepUi.MUTED)
		else:
			var px: int = 20
			var font: Font = DeepUi.caps_font()
			var wide: float = font.get_string_size(numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(font, Vector2((w - wide) * 0.5, h * 0.5 + px * 0.36 - (1.0 if chosen else 2.0)), numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
				DeepUi.on_field(tone) if chosen else tone.lightened(0.25))
		if beaten:
			var crown: Texture2D = load("res://view/gems/gem_icons.gd").texture("crown", 32)
			draw_texture_rect(crown, Rect2(Vector2(w - 15.0, -6.0), Vector2(14, 14)), false, DeepUi.ACCENT_HI)

class DepthTrack extends Control:
	## How far down the chosen mine the player has been: a segment a depth, lit in gold as far as
	## the deepest reached; a leaning diamond for each Warden and for the bottom (gold once fallen,
	## coral while standing) with the gold its first fall still pays over it; under its end the
	## mine the bottom opens and who it lets out. The Rift has no bottom: a bar that fades.
	var key: String = ""
	var record: Dictionary = {}
	var profile: Dictionary = {}
	var _spots: Array = []
	func setup(mine_key: String, mine_record: Dictionary, of: Dictionary) -> void:
		key = mine_key
		record = mine_record
		profile = of
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		queue_redraw()
	func _get_tooltip(at_position: Vector2) -> String:
		for spot in _spots:
			if (spot.rect as Rect2).has_point(at_position):
				return str(spot.text)
		return ""
	func _draw() -> void:
		_spots.clear()
		var mine: Dictionary = DeepContent.mine(key)
		var bottom: int = DeepContent.mine_bottom(key)
		var deepest: int = int(record.get("deepest", 0))
		var bar_y: float = 22.0
		var bar_h: float = 12.0
		var gold: Color = DeepUi.ACCENT
		var small: int = DeepUi.readable(12)
		var face: Font = DeepUi.text_face(small)
		if bottom <= 0:
			var every: int = DeepDescent.warden_every(mine)
			var reach: float = clampf(float(deepest) / 64.0, 0.0, 1.0)
			draw_rect(Rect2(Vector2(0, bar_y), Vector2(size.x, bar_h)), DeepUi.SLATE_HI)
			if deepest > 0:
				draw_rect(Rect2(Vector2(0, bar_y), Vector2(size.x * reach, bar_h)), gold)
			draw_string(face, Vector2(0, bar_y + bar_h + small + 4.0), "No bottom: a Warden every %d floors, and the stones grow with each." % every, HORIZONTAL_ALIGNMENT_LEFT, size.x, small, DeepUi.MUTED)
			_spots.append({"rect": Rect2(Vector2.ZERO, size), "text": "Endless. Deepest %d. A Warden every %d floors." % [deepest, every]})
			return
		var gap: float = 4.0
		## Inset so the bottom's diamond and its purse stay inside the card.
		var x0: float = 4.0
		var seg: float = (size.x - 20.0 - gap * float(bottom - 1)) / float(bottom)
		for depth in range(1, bottom + 1):
			var x: float = x0 + float(depth - 1) * (seg + gap)
			var lit: bool = depth <= deepest
			draw_colored_polygon(PackedVector2Array([Vector2(x + 3.0, bar_y), Vector2(x + seg, bar_y), Vector2(x + seg - 3.0, bar_y + bar_h), Vector2(x, bar_y + bar_h)]),
				gold if lit else DeepUi.SLATE_HI)
		var crowns: Array = mine.get("warden_depths", []).duplicate()
		crowns.append(bottom)
		var beaten: Array = record.get("wardens", [])
		var below: String = str(mine.get("next", ""))
		for index in range(crowns.size()):
			var depth: int = int(crowns[index])
			var boss: bool = index == crowns.size() - 1
			var won: bool = beaten.any(func(d: Variant) -> bool: return absi(int(d) - depth) <= 1) if not boss else bool(record.get("boss", false))
			var cx: float = x0 + float(depth - 1) * (seg + gap) + seg * 0.5
			var c := Vector2(cx, bar_y + bar_h * 0.5)
			var r: float = 11.0 if boss else 9.0
			var by: float = r * 0.28
			var rim: Color = DeepUi.INK
			var fill: Color = DeepUi.ACCENT_HI if won else DeepUi.INK
			draw_colored_polygon(PackedVector2Array([c + Vector2(by, -r - 2.5), c + Vector2(r + 2.5, 0), c + Vector2(-by, r + 2.5), c + Vector2(-r - 2.5, 0)]), rim if won else Color("ff7a6b"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(by, -r), c + Vector2(r, 0), c + Vector2(-by, r), c + Vector2(-r, 0)]), fill)
			var mark: Texture2D = load("res://view/gems/gem_icons.gd").texture("crown" if boss or not won else "check", 32)
			draw_texture_rect(mark, Rect2(c - Vector2(r, r) * 0.6, Vector2(r, r) * 1.2), false, DeepUi.INK if won else Color("ff7a6b"))
			## Its purse, the first time it falls, in gold over it.
			var full: int = DeepEconomy.conquest_purse(key) if boss else DeepEconomy.warden_purse(key, index)
			var paid: bool = (profile.get("conquest_paid", []).has(key)) if boss else profile.get("warden_paid", []).has(DeepProfile.warden_mark(key, index))
			var who: String = "the final boss" if boss else "a Warden"
			var tip: String = "Depth %d: %s%s." % [depth, who, " (beaten)" if won else ""]
			if not paid and full > 0:
				var words: String = "+%d" % full
				var wide: float = face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
				draw_string(face, Vector2(cx - wide * 0.5, bar_y - r - 6.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, small, DeepUi.ACCENT_HI)
				tip += "\nThe first time it falls: +%d gold, paid once, at home, even if you fall later." % full
			elif full > 0:
				tip += "\nIts %d gold for falling the first time is paid." % full
			if boss and not below.is_empty():
				var lapidary: String = str(DeepContent.mine(below).get("lapidary", ""))
				if not lapidary.is_empty():
					var joined: bool = DeepProfile.unlocked_characters(profile).has(lapidary)
					tip += "\n%s" % ("%s already travels with you." % DeepContent.character_title(lapidary) if joined else "%s joins you when it falls." % DeepContent.character_title(lapidary))
				if not won:
					tip += "\nBeating it opens %s." % DeepContent.mine_name(below)
			_spots.append({"rect": Rect2(c - Vector2(r + 8.0, r + 18.0), Vector2((r + 8.0) * 2.0, r * 2.0 + 26.0)), "text": tip})
		## What the bottom opens, under the track's right end, until it has fallen.
		if not bool(record.get("boss", false)) and not below.is_empty():
			var opens: String = "opens %s" % DeepContent.mine_name(below)
			var wide: float = face.get_string_size(opens, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
			var at := Vector2(size.x - wide, bar_y + bar_h + small + 6.0)
			var lock: Texture2D = load("res://view/gems/gem_icons.gd").texture("lock", 32)
			draw_texture_rect(lock, Rect2(at + Vector2(-16.0, -small * 0.85), Vector2(12, 12)), false, DeepUi.ACCENT)
			draw_string(face, at, opens, HORIZONTAL_ALIGNMENT_LEFT, -1, small, DeepUi.ACCENT)
		var won_count: int = mini(beaten.size(), crowns.size() - 1) + (1 if bool(record.get("boss", false)) else 0)
		var count_words: String = "%d of %d crowns" % [won_count, crowns.size()]
		draw_string(face, Vector2(0, bar_y + bar_h + small + 6.0), count_words, HORIZONTAL_ALIGNMENT_LEFT, -1, small, DeepUi.MUTED)

static func party_cap(lobby: Dictionary) -> int:
	## The highest Hazard tier every member of the party has unlocked.
	var cap: int = DeepContent.hazard_max()
	for id in lobby.get("order", []):
		var member: Dictionary = lobby.get("members", {}).get(id, {})
		if bool(member.get("connected", true)):
			cap = mini(cap, int(member.get("hazard_top", 0)))
	return maxi(0, cap)

static func _mode_switch(home: Control, side: VBoxContainer, daily: bool) -> void:
	## Expedition or the day's seam, as the card's two tabs. The host chooses for the party; a guest
	## sees which. At the row's right end the chosen mine's crowns, or the day's countdown.
	var row := DeepUi.hbox(side, 6)
	row.name = "Modes"
	for entry in [["", "descend", "Expedition"], ["daily", "calendar", "Daily dig"]]:
		var mode: String = str(entry[0])
		var on: bool = (mode == "daily") == daily
		var button := DeepUi.tab_button(row, str(entry[1]), str(entry[2]), on, func() -> void:
			if home.is_host:
				home.daily_chosen.emit(DeepEconomy.today() if mode == "daily" else ""), 14)
		button.custom_minimum_size.x = 172
		if not home.is_host and not on:
			button.disabled = true
			button.tooltip_text = "The host chooses where the party goes."
		if mode == "daily" and not daily and DeepEconomy.daily_state(home.profile) == "fresh":
			HomeParts.pin(button, 0, home.PIP_NEW, true)
			button.tooltip_text = "Today's seam: not dug yet"
	DeepUi.spacer(row)
	if daily:
		var date: String = day_of(home)
		var left: int = DeepEconomy.seconds_to_tomorrow()
		var clock := DeepUi.stat(row, "hourglass", "%dh %02dm left" % [left / 3600, (left % 3600) / 60], DeepUi.MUTED, 14, "A new seam opens every day at midnight UTC.")
		clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		countdown(home, clock, date, " left")
		return
	## (The chosen mine's crowns stood here while the run could start in any mine: every run
	## starts at the Quarry now, and its record is in the card, December 2026.)

static func head_start(home: Control, mine_key: String) -> Dictionary:
	## What the Birthstone the chosen delver wears opens a start in this mine with: a Renown its
	## Trophies, a Bloodroot its max health, for the mines skipped
	## (`DeepDescent.birthstone_head_start`). {and: " and 24 Trophies", said: "Renown opens with
	## 24 Trophies.", tip: a line more for a tooltip}; {} for any other stone, and in the first mine.
	var current: String = str(home.profile.get("current_character", DeepContent.starter_character()))
	var worn: String = DeepProfile.worn_birthstone(home.profile, current)
	var given: Dictionary = DeepDescent.birthstone_head_start({"birthstone": DeepContent.birthstone_def(current, worn)}, mine_key)
	var words: String = Plates.head_start_words(given)
	if words.is_empty():
		return {}
	var said: String = Plates.birth_opens(str(DeepStone.birthstone(current, worn).get("name", "")), given)
	return {"and": " and %s" % words, "said": said, "tip": "\n%s A little under what the walk down would have grown it to." % said}

static func _loadout_luck(home: Control, character: String) -> float:
	## The luck the delver's loadout puts on every stone found: see DeepDescent.loadout_luck.
	return DeepDescent.loadout_luck(loaded(home, character))

static func loaded(home: Control, character: String) -> int:
	## How many stones the delver's loadout sets in their open sockets.
	var rail: Array = DeepProfile.loadout(home.profile, character).rail
	var stones: int = 0
	for index in range(mini(rail.size(), DeepProfile.open_sockets(home.profile, character))):
		if rail[index] is Dictionary:
			stones += 1
	## Narrow Shaft lets only the first few down: luck counts what goes.
	var limit: int = DeepDescent.rail_limit(int(home.lobby.get("hazard", 0)))
	return stones if limit < 0 else mini(stones, limit)

static func barred(home: Control, character: String) -> Array:
	## The sockets whose stones the party's Hazard tier keeps home (Narrow Shaft): every stone
	## past the first three, left to right. [] below that tier.
	return DeepDescent.left_behind(DeepProfile.loadout(home.profile, character).rail, DeepProfile.open_sockets(home.profile, character),
		DeepDescent.rail_limit(int(home.lobby.get("hazard", 0))))

static func barred_tip(home: Control) -> String:
	## Why a stone crossed out on the rail stays home.
	return "Narrow Shaft (Hazard %d): only the first %d stones in your loadout go down, left to right. This one stays in the vault." % [
		int(home.lobby.get("hazard", 0)), DeepDescent.rail_limit(int(home.lobby.get("hazard", 0)))]

static func luck_key(parent: Node, stones: int, size: int = 11, short: bool = false) -> Button:
	## The phone's word for it: "4 loaded · -2 luck" as a key whose tap (or hold) brings up the
	## card that says why and how to lose it (S3). Null for a loadout of three.
	var luck: Dictionary = luck_said(stones)
	if luck.is_empty():
		return null
	var Tips: Script = load("res://view/ui/tips.gd")
	var Plates: Script = load("res://view/ui/plates.gd")
	var light: bool = DeepDescent.loadout_luck(stones) > 0.0
	var words: String = ("%+d luck" if short else "%d loaded · %+d luck") % ([int(DeepDescent.loadout_luck(stones))] if short else [stones, int(DeepDescent.loadout_luck(stones))])
	var key := DeepUi.icon_button(parent, "gem", words, Callable(), size, DeepUi.GOOD if light else DeepUi.BAD)
	key.flat = true
	key.custom_minimum_size.y = DeepUi.pt(DeepUi.FINGER_LEAST)
	key.name = "LuckKey"
	Tips.attach(key, func() -> Control: return Plates.words(str(luck.short), str(luck.tip)))
	key.pressed.connect(func() -> void: Tips.open_sheet(key))
	return key

static func luck_said(stones: int) -> Dictionary:
	## Travelling light or heavy, said with its cause and its cure (S3, November 13, 2026). The
	## line leaves the luck itself to the "Traveling light · +2 luck" beside it: with a pixel more
	## between words it no longer fit the Descend column in one line (November 21, 2026).
	## {short: "Traveling heavy · -2 luck", why: "4 stones loaded (3 travel light): -2 luck.
	## Take one out to lose it.", tip: the same, longer}. {} for a loadout of three.
	var luck: float = DeepDescent.loadout_luck(stones)
	if luck == 0.0:
		return {}
	var base: int = int(DeepContent.constant("loadout_luck_base", 3))
	var per: int = int(DeepContent.constant("loadout_luck_per_stone", 2))
	var loaded_words: String = "%s loaded" % DeepUi.plural(stones, "stone")
	if luck < 0.0:
		var over: int = stones - base
		return {"short": "Traveling heavy · %+d luck" % int(luck), "word": "Traveling heavy",
			"why": "%s (%d travel light). Take %s out to lose it." % [loaded_words, base, "one" if over == 1 else str(over)],
			"why_long": "%s (%d travel light): %+d luck. Take %s out to lose it." % [loaded_words, base, int(luck), "one" if over == 1 else str(over)],
			"tip": "%s, and %d travel light: every stone the mine gives you rolls %d luck worse, %d for each stone over %d. Take %s out to lose it." % [loaded_words, base, -int(luck), per, base, "one" if over == 1 else str(over)]}
	return {"short": "Traveling light · %+d luck" % int(luck), "word": "Traveling light",
		"why": "%s (%d is even): %d luck for each socket left empty." % [loaded_words, base, per],
		"why_long": "%s (%d is even): %+d luck, %d for each socket left empty." % [loaded_words, base, int(luck), per],
		"tip": "%s, and %d is even: every stone the mine gives you rolls %d luck better, %d for each socket left empty." % [loaded_words, base, int(luck), per]}

static func _daily_tone(kind: String) -> Color:
	match kind:
		"hazard": return DeepUi.BAD
		"blessing": return DeepUi.GOOD
		"twist": return Color("c58bff")
	return DeepUi.INFO

static func borrowed_words(name: String, plan: Dictionary) -> String:
	## "Borrowed Birthstone: Florin's Blackjack": whose stone the day borrows, and which of their three.
	return "%s: %s's %s" % [name, DeepContent.character_title(str(plan.get("birthstone", ""))).get_slice(",", 0), str(Roster.daily_stone(plan).get("name", "Birthstone"))]

static func lent_words(plan: Dictionary) -> String:
	## The delver the day lends, named with the Birthstone it lends them when that is not their
	## first: "Ardor, wearing Rampart". A borrowed stone is named by its own name.
	var character: String = DeepEconomy.daily_lapidary(plan)
	var stone: Dictionary = Roster.daily_stone(plan)
	if Roster.is_first(character, stone):
		return DeepContent.character_title(character)
	return "%s, wearing %s" % [str(DeepContent.character(character).get("name", character)), str(stone.get("name", "Birthstone"))]

static func lent_note(plan: Dictionary) -> String:
	## What is said under the name about a stone that is not the delver's first: it is the
	## day's, whether or not anyone owns it. "" on a day that lends the first.
	var character: String = DeepEconomy.daily_lapidary(plan)
	var stone: Dictionary = Roster.daily_stone(plan)
	if Roster.is_first(character, stone):
		return ""
	if str(stone.get("character", "")) != character:
		return "%s is %s's Birthstone, borrowed for the day." % [str(stone.get("name", "")), str(DeepContent.character(str(stone.get("character", ""))).get("name", ""))]
	return "%s is lent for the day, whether or not you own it." % str(stone.get("name", ""))

static func _card_words(name: String, kind_words: String, said: String, tone: Color) -> RichTextLabel:
	## One of the day's cards as a paragraph: its name in its kind's colour, the kind, then what
	## it does, wrapped at the side column's width.
	var words := RichTextLabel.new()
	words.fit_content = true
	words.scroll_active = false
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## A wrapping rich text beside a sized sibling stands no width (and draws nothing) unless it
	## is given one: the column's inside, less the card's margins and the mark.
	words.custom_minimum_size.x = SIDE_WIDTH - 28.0 - 28.0
	DeepUi.set_text_size(words, 12)
	words.push_font_size(DeepUi.readable(14))
	words.push_color(tone)
	words.add_text(name)
	words.pop()
	words.pop()
	if not kind_words.is_empty():
		words.push_font_size(DeepUi.readable(11))
		words.push_color(DeepUi.DIM)
		words.add_text("  " + kind_words)
		words.pop()
		words.pop()
	words.push_color(DeepUi.MUTED)
	words.add_text("  " + said)
	words.pop()
	return words

static func countdown(home: Control, clock: HBoxContainer, date: String, after: String) -> void:
	## Keeps the day's countdown true while the page stands, and when the day turns, turns the
	## page with it (X9): the new seam chosen for the party, its lent delver's picture taken
	## first so it never shows as a blank stand-in, then the page drawn again.
	var ticker := Timer.new()
	ticker.wait_time = 15.0
	ticker.autostart = true
	clock.add_child(ticker)
	var value: Node = clock.get_node_or_null("Value")
	ticker.timeout.connect(func() -> void:
		if not is_instance_valid(home) or not is_instance_valid(clock):
			return
		var left: int = DeepEconomy.seconds_to_tomorrow()
		if value is Label:
			(value as Label).text = "%dh %02dm%s" % [left / 3600, (left % 3600) / 60, after]
		var today: String = DeepEconomy.today()
		if today == date:
			return
		ticker.stop()
		warm_daily(today, func() -> void:
			if not is_instance_valid(home):
				return
			DeepEconomy.roll_day(home.profile)
			if home.is_host:
				home.daily_chosen.emit(today)
			home._render()))

static func warm_daily(date: String, then: Callable = Callable()) -> void:
	## Takes the picture of the day's lent Birthstone ahead of the page that shows it (X9: Ill
	## Omen drew as a blank cushion right after the day turned). `then` once it is ready.
	var stone: Dictionary = Roster.daily_stone(DeepEconomy.daily_plan(date))
	if stone.is_empty() or DeepUi.headless():
		if then.is_valid():
			then.call()
		return
	var called: Array = [false]
	var once := func(_texture: Variant = null) -> void:
		if called[0]:
			return
		called[0] = true
		if then.is_valid():
			then.call()
	if Thumbs.request(Thumbs.gem_key(stone), "gem", {"stone": stone}, once) != null:
		once.call()
		return
	## Never held up for long by a slow picture.
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.create_timer(2.0).timeout.connect(once)

## The par lines' own colors: bronze, silver and gold.
const MEDAL_TONES: Dictionary = {"BRONZE": Color("d39a62"), "SILVER": Color("c9d3e2"), "GOLD": Color("ffcf5a")}

static func par_block(home: Control, box: VBoxContainer, date: String, days_apart: bool = false) -> void:
	## The day's par lines with the gold each pays, how far the day's best is from the next one,
	## the streak of days dug, and the last seven days (K4, November 13, 2026). Local: a Steam
	## board comes later (Todo.md). `days_apart`: the last seven days on a row of their own (the
	## desk's card is narrower than the column they stood in).
	var phone: bool = DeepUi.phone or days_apart
	var best: int = int(DeepEconomy.daily_best(home.profile, date).score)
	var played: bool = DeepEconomy.daily_played(home.profile, date)
	var lines := DeepUi.hbox(box, int(DeepUi.pt(4)) if phone else 6)
	lines.name = "ParLines"
	var next: Dictionary = {}
	for line in DeepEconomy.daily_par(date):
		var medal: String = str(line.medal)
		var reached: bool = played and best >= int(line.score)
		if not reached and next.is_empty():
			next = line
		var tone: Color = MEDAL_TONES.get(medal, DeepUi.ACCENT)
		var chip := DeepUi.pill(lines, "check" if reached else "crown", "%s %d · +%d" % [str(DeepEconomy.DAILY_MEDAL_NAMES.get(medal, medal)), int(line.score), int(line.gold)],
			tone if reached else tone.darkened(0.25), 11, "%s par: a day's best of %d pays %d gold more, once." % [str(DeepEconomy.DAILY_MEDAL_NAMES.get(medal, medal)), int(line.score), int(line.gold)])
		if not reached:
			chip.modulate.a = 0.8
	## The ladder as one bar, your best today on it (the owner's workshop review U5, December 2,
	## 2026: the desk's card stood a third empty under the par lines).
	var ladder := MedalBar.new(DeepEconomy.daily_par(date), best if played else -1)
	ladder.name = "MedalBar"
	ladder.custom_minimum_size = Vector2(0, DeepUi.pt(34) if DeepUi.phone else 76.0)
	ladder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(ladder)
	var standing := DeepUi.hbox(box, int(DeepUi.pt(6)) if phone else 8)
	standing.name = "ParStanding"
	if played and not next.is_empty():
		DeepUi.label(standing, "%d to %s" % [int(next.score) - best, str(DeepEconomy.DAILY_MEDAL_NAMES.get(str(next.medal), "")).to_lower()], 11, DeepUi.MUTED)
	elif played:
		DeepUi.label(standing, "Every par line reached today", 11, MEDAL_TONES.GOLD)
	var streak: int = DeepEconomy.daily_streak(home.profile, date)
	DeepUi.stat(standing, "flame", "%d-day streak" % streak if streak > 0 else "No streak yet", DeepUi.ACCENT_HI if streak > 0 else DeepUi.DIM, 11,
		"Days in a row with the day's seam dug. Dig today to keep it.")
	DeepUi.spacer(standing)
	## The last seven days dug: a dot in the colour of the best line reached, the score under it.
	var recent: Array = DeepEconomy.daily_recent(home.profile, 7)
	if recent.is_empty():
		return
	## On the phone a row of their own, under the streak: beside "Every par line reached today"
	## and the streak, seven scores ran the page past the screen's right edge (November 16, 2026).
	var days_row: HBoxContainer = standing
	if phone:
		days_row = DeepUi.hbox(box, 0)
		days_row.name = "LastDaysRow"
		DeepUi.spacer(days_row)
	var days := DeepUi.hbox(days_row, int(DeepUi.pt(3)) if phone else 4)
	days.name = "LastDays"
	recent.reverse()
	for day in recent:
		var cell := DeepUi.vbox(days, 0)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var medal: String = str(day.medal)
		DeepUi.icon(cell, "crown" if not medal.is_empty() else "calendar", DeepUi.glyph_px(10), MEDAL_TONES.get(medal, DeepUi.DIM)).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		DeepUi.label(cell, str(int(day.score)), 11, DeepUi.PAPER if not medal.is_empty() else DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		cell.tooltip_text = "%s: best %d%s, %d gold" % [str(day.date), int(day.score), (" · " + str(DeepEconomy.DAILY_MEDAL_NAMES.get(medal, ""))) if not medal.is_empty() else "", int(day.gold)]

class MedalBar extends Control:
	## The day's par lines as one leaning bar (review U5): bronze, silver and gold stretches up to
	## each line's score, a tick and the score under each, and today's best as a paper marker on
	## the bar with its number over it ("Not dug yet" before a dig).
	var lines: Array = []
	var best: int = -1

	func _init(par: Array, today_best: int) -> void:
		lines = par
		best = today_best
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = "The day's par lines: reach one with your best dig today and it pays its gold once." + ("" if best >= 0 else "
Not dug yet today.")

	func _draw() -> void:
		if lines.is_empty() or size.x < 40.0:
			return
		var phone: bool = DeepUi.phone
		var top_px: float = DeepUi.pt(13) if phone else 20.0
		var bar_h: float = DeepUi.pt(9) if phone else 16.0
		var lean: float = bar_h * 0.6
		var top: float = top_px
		var most: float = float(int(lines.back().score)) * 1.15
		var left: float = 4.0
		var room: float = size.x - lean - 8.0
		var at := func(score: float) -> float: return left + room * clampf(score / most, 0.0, 1.0)
		var quad := func(x0: float, x1: float, tone: Color) -> void:
			if x1 - x0 < 0.5:
				return
			draw_colored_polygon(PackedVector2Array([Vector2(x0 + lean, top), Vector2(x1 + lean, top), Vector2(x1, top + bar_h), Vector2(x0, top + bar_h)]), tone)
		quad.call(left - 2.0, left + room + 2.0, DeepUi.INK)
		var from: float = 0.0
		var reached: float = float(maxi(best, 0))
		for line in lines:
			var tone: Color = MEDAL_TONES.get(str(line.medal), DeepUi.ACCENT)
			var to: float = float(int(line.score))
			quad.call(at.call(from), at.call(to), Color(tone, 0.28))
			if reached > from:
				quad.call(at.call(from), at.call(minf(to, reached)), tone)
			from = to
		if reached > from:
			quad.call(at.call(from), at.call(reached), MEDAL_TONES.GOLD.lightened(0.3))
		var font: Font = DeepUi.bold_font()
		var px: int = DeepUi.readable(11)
		for line in lines:
			var x: float = at.call(float(int(line.score)))
			var tone: Color = MEDAL_TONES.get(str(line.medal), DeepUi.ACCENT)
			draw_line(Vector2(x + lean, top - 3.0), Vector2(x, top + bar_h + 3.0), DeepUi.INK, 3.0, true)
			draw_line(Vector2(x + lean, top - 3.0), Vector2(x, top + bar_h + 3.0), tone, 1.5, true)
			var words: String = str(int(line.score))
			var w: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(font, Vector2(clampf(x - w * 0.5, 0.0, size.x - w), top + bar_h + font.get_ascent(px) + 4.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone)
		var said: String = "Best today %d" % best if best >= 0 else "Not dug yet"
		var sw: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if best >= 0:
			var bx: float = at.call(float(best))
			draw_colored_polygon(PackedVector2Array([Vector2(bx + lean * 0.5 - 6.0, top - 9.0), Vector2(bx + lean * 0.5 + 6.0, top - 9.0), Vector2(bx + lean * 0.5, top - 1.0)]), DeepUi.PAPER)
			draw_string(font, Vector2(clampf(bx - sw * 0.5, 0.0, size.x - sw), top - 11.0), said, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DeepUi.PAPER)
		else:
			draw_string(font, Vector2(left, top - 6.0), said, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DeepUi.MUTED)

static func _go(home: Control, box: VBoxContainer) -> void:
	## The way down, or for a guest, the word that they are ready; how ready the party is; and
	## what this player pays at the shaft head, with the insurance on their haul.
	## On the desk the lines that stand between the party and the way down come first, the one
	## green action under them, insurance and the seed at the card's foot (the mockup's order).
	## (How ready the party is stands on the card's row of stops or the day's title: `_party_ready`.)
	var lobby: Dictionary = home.lobby
	var me: Dictionary = lobby.members.get(home.local_id, {})
	var order: Array = lobby.get("order", [])
	if not str(lobby.get("daily", "")).is_empty():
		_go_daily(home, box, me)
		return
	var who: String = str(DeepContent.character(str(home.profile.get("current_character", ""))).get("name", "you"))
	## The tier goes into the button's words: nobody sets out on one by accident.
	var tier: int = int(lobby.get("hazard", 0))
	if tier > 0:
		who = "%s · Hazard %d" % [who, tier]
	var insured: bool = bool(home.profile.get("outfit", {}).get("insure", false))
	var cost: int = DeepEconomy.departure(home.chosen_mine(), insured)
	var purse: int = int(home.profile.get("gold", 0))
	var short: Array = order.filter(func(id: Variant) -> bool: return home.member_short(lobby.members.get(id, {})))
	_empty_rail(home, box)
	if not home.is_host:
		if purse < cost:
			## Wrapped like the host's warnings, so the long sentence never widens the column.
			_warn(box, "coin", "You can't pay the %d gold fare to %s. The host needs to pick a mine you can afford." % [cost, DeepContent.mine_name(home.chosen_mine())], Color("ffb04a"), "")
		elif home.status != "joined":
			DeepUi.stat(box, "hourglass", "Connecting to the host…", DeepUi.MUTED, 13)
		## What they pay for, over the way down, as the host's is.
		var guest_foot := DeepUi.hbox(box, 8)
		guest_foot.name = "Foot"
		_insurance_toggle(home, guest_foot, insured)
		DeepUi.spacer(guest_foot)
		DeepUi.label(guest_foot, "The host picks the mine and the seed.", 13, DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		## A guest's one green action is their word that they are ready.
		var ready := _main(box, "check", "Unready" if bool(me.get("ready", false)) else "Ready as %s" % who,
			func() -> void: home.member_changed.emit({"ready": not bool(me.get("ready", false))}))
		ready.name = "Ready"
		if cost > 0 and not bool(me.get("ready", false)):
			_price_main(ready, cost, 36)
		_fit_main(ready)
		ready.tooltip_text = "Tell the host you are ready to go down. The host sets out when everyone is." if not bool(me.get("ready", false)) else "Not ready after all."
		ready.disabled = home.status != "joined"
		return
	if short.size() == 1 and str(short[0]) == home.local_id and insured and purse >= DeepEconomy.fare(home.chosen_mine()):
		_wrap_stat(DeepUi.stat(box, "coin", "Your %d gold can't cover the insurance: turn it off to go down." % purse, DeepUi.BAD, 13))
	elif not short.is_empty():
		var names: Array = short.map(func(id: Variant) -> String: return "You" if str(id) == home.local_id else home.member_name(str(id)))
		_warn(box, "coin", "%s can't pay the fare to %s. Pick a mine everyone can afford." % [_who(names), DeepContent.mine_name(home.chosen_mine())], Color("ffb04a"), " and ".join(names), _faces(lobby, short))
	elif not _hazard_blocked(home).is_empty():
		var names: Array = _hazard_blocked(home).map(func(id: Variant) -> String: return "You" if str(id) == home.local_id else home.member_name(str(id)))
		_warn(box, "lock", "%s %s not opened %s on Hazard %d. Pick a mine everyone has." % [_who(names), "have" if names.size() > 1 or names[0] == "You" else "has",
			DeepContent.mine_name(home.chosen_mine()), tier], Color("ffb04a"), " and ".join(names), _faces(lobby, _hazard_blocked(home)))
	elif not home.can_start:
		DeepUi.stat(box, "hourglass", "Waiting for everyone to be ready.", DeepUi.MUTED, 13)
	## What the run is set out with, on one row over the way down (the owner, December 2, 2026:
	## under the green button they read as an afterthought): the insurance at the left, the seed
	## at the right.
	var seed_row := DeepUi.hbox(box, 8)
	seed_row.name = "Foot"
	_insurance_toggle(home, seed_row, insured)
	DeepUi.spacer(seed_row)
	var seed_word := DeepUi.label(seed_row, "Seed", 14, DeepUi.PAPER)
	seed_word.add_theme_font_override("font", DeepUi.bold_font())
	seed_word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_word.tooltip_text = "Go down a seed of your own: the same mines, rooms, and stones for anyone who goes down it. Leave it blank for a new one."
	seed_word.mouse_filter = Control.MOUSE_FILTER_PASS
	## Kept across the Daily dig's page, which has no field (`typed_seed`, November 20, 2026).
	var typed: String = home.typed_seed()
	## A seed sent from a past run (K5) is typed in for the player.
	if home.has_meta("seed_next"):
		typed = str(home.get_meta("seed_next"))
		home.remove_meta("seed_next")
	home._seed = LineEdit.new()
	## A number or a word (a word is hashed to a seed, HomeScreen.seed_value); long enough for either.
	home._seed.max_length = 32
	home._seed.placeholder_text = "blank for a new one"
	home._seed.text = typed
	home._seed.custom_minimum_size = Vector2(220, 0)
	home._seed.tooltip_text = seed_word.tooltip_text
	seed_row.add_child(home._seed)
	home.keep_seed(home._seed)
	## The one green action, at the card's foot: it names the delver (and the tier), and carries the fare.
	var go := _main(box, "descend", "Descend as %s" % who, func() -> void:
		home.depart_requested.emit(home.seed_value()))
	if cost > 0:
		_price_main(go, cost, 36)
	_fit_main(go)
	go.name = "Descend"
	go.tooltip_text = (("Taken from your purse at the shaft head: the fare%s." % (" and the insurance" if insured else "")) if cost > 0 else "The Quarry costs nothing to go down.") + " (Enter)"
	DeepUi.voice(go, "depart")
	go.disabled = not home.can_start or bool(lobby.get("started", false))

static func _empty_rail(home: Control, box: VBoxContainer) -> void:
	## Every socket the delver has open is empty: their rail would do nothing down there.
	## Said in red over the way down, with the way to the socket picker beside it. Only for
	## the first mine: below it, every empty socket is offered a temporary stone at the shaft head.
	if home.chosen_mine() != DeepContent.starter_mine():
		return
	var current: String = str(home.profile.get("current_character", DeepContent.starter_character()))
	var open: int = DeepProfile.open_sockets(home.profile, current)
	var rail: Array = DeepProfile.loadout(home.profile, current).rail
	if open <= 0 or rail.slice(0, open).any(func(s: Variant) -> bool: return s is Dictionary):
		return
	var line := DeepUi.hbox(box, 8)
	var said := DeepUi.stat(line, "gem", "No stones set: your rail will do nothing.", DeepUi.BAD, 12)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var words: Label = said.get_node("Value")
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fix := DeepUi.icon_button(line, "gem", "Set stones", func() -> void: home.edit_loadout(current, 0), 13, DeepUi.BAD)
	fix.tooltip_text = "Open %s's sockets and set stones from your Vault." % str(DeepContent.character(current).get("name", "your delver"))
	fix.size_flags_vertical = Control.SIZE_SHRINK_CENTER

static func _hazard_blocked(home: Control) -> Array:
	## Everyone going down who has not opened the party's mine on the party's tier.
	var tier: int = int(home.lobby.get("hazard", 0))
	if tier <= 0:
		return []
	var out: Array = []
	for id in home.lobby.get("order", []):
		var member: Dictionary = home.lobby.get("members", {}).get(id, {})
		if bool(member.get("connected", true)) and not DeepSession.member_open_mines(member, tier).has(home.chosen_mine()):
			out.append(str(id))
	return out

static func _go_daily(home: Control, box: VBoxContainer, me: Dictionary) -> void:
	## The way down the day's seam: nothing to pay and nothing to insure. Whether it pays is
	## each player's own question, said beside the button.
	var date: String = str(home.lobby.get("daily", ""))
	var state: String = DeepEconomy.daily_state(home.profile, date)
	var best: Dictionary = DeepEconomy.daily_best(home.profile, date)
	var pays: String = {"fresh": "Your first dig today is paid in full.", "played": "Your best today is %d. This dig pays only what it adds." % int(best.score),
		"locked": "You have not beaten the Quarry: digging pays you nothing."}.get(state, "")
	if not home.is_host:
		_wrap_stat(DeepUi.stat(box, "calendar", "The host is taking the party down today's seam. " + pays, DeepUi.MUTED, 13))
		var ready := _main(box, "check", "Unready" if bool(me.get("ready", false)) else "I'm ready", func() -> void: home.member_changed.emit({"ready": not bool(me.get("ready", false))}))
		ready.name = "Ready"
		ready.disabled = home.status != "joined"
		return
	if not home.can_start:
		DeepUi.stat(box, "hourglass", "Waiting for everyone to be ready.", DeepUi.MUTED, 13)
	else:
		_wrap_stat(DeepUi.stat(box, "calendar", pays if state != "locked" else "You are paid from the day you beat the Quarry.", DeepUi.GOOD if state == "fresh" else DeepUi.MUTED, 13))
	## Before the Quarry falls the seam is still open to dig, unpaid, as it is to a guest.
	var words: String = "Dig today's seam" if state == "fresh" else ("Dig it again" if state == "played" else "Dig today's seam (unpaid)")
	var go := _main(box, "calendar", words, func() -> void: home.depart_requested.emit(0))
	go.name = "Descend"
	go.tooltip_text = "Down the day's seam as the delver it lends, with its stones and dice. Nothing of yours goes down, and nothing found comes home: it is scored and paid for. (Enter)"
	DeepUi.voice(go, "depart")
	go.disabled = not home.can_start or bool(home.lobby.get("started", false))

static func _main(parent: Node, glyph: String, text: String, callback: Callable) -> Button:
	## THE green main action (the kit's go_button once the kit lane has it in; until then its
	## primary in the go green), full width of the card.
	var button: Button
	if _kit_has("go_button"):
		## Large (96) when the card has the room under what stands over it, the foot under it
		## included; else the kit's smaller one (72), so warnings never push the card off its box.
		var used: float = (parent as Control).get_combined_minimum_size().y if parent is Control else 0.0
		var large: bool = used + 8.0 + 96.0 + 8.0 + 48.0 <= CARD.size.y - 40.0
		button = load("res://view/ui_kit.gd").call("go_button", parent, glyph, text, callback, large)
	else:
		button = DeepUi.primary(parent, glyph, text.to_upper(), callback, 26, Color("3fb56b"))
		button.add_theme_font_override("font", DeepUi.display_font())
		button.custom_minimum_size.y = 84
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button

static func _party_ready(home: Control, row: HBoxContainer) -> void:
	## In a party, how many of it are ready, at the right end of a row of the card.
	var lobby: Dictionary = home.lobby
	var order: Array = lobby.get("order", [])
	if order.size() <= 1:
		return
	var ready_count: int = order.filter(func(id: Variant) -> bool:
		return str(id) == str(lobby.get("host", "p0")) or bool(lobby.members.get(id, {}).get("ready", false))).size()
	var pill := DeepUi.pill(row, "party", "%d of %d ready" % [ready_count, order.size()], DeepUi.GOOD if ready_count == order.size() else DeepUi.MUTED, 13,
		"A party of %d: the host sets out once everyone is ready. The seats at the top right say who is." % order.size())
	pill.name = "PartyReady"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER

static func _fit_card(card: PanelContainer) -> void:
	## The card keeps to its box: with warnings over it, the main action stands at its smaller height.
	var over: float = card.get_combined_minimum_size().y - CARD.size.y
	if over <= 0.0:
		return
	## First the line on how a run goes (the route's steps say it under the pointer too), and the
	## gaps beside it; then the main action stands at its smaller height.
	for name in ["RunWords", "RunGap", "RouteGap", "BeatenGap"]:
		var spare: Node = card.find_child(name, true, false)
		if spare is Control and (spare as Control).visible and over > 0.0:
			(spare as Control).visible = false
			over -= (spare as Control).get_combined_minimum_size().y + 8.0
			if spare is Label and not (spare as Label).text.is_empty():
				card.find_child("Route", true, false).tooltip_text = (spare as Label).text
	if over <= 0.0:
		return
	for name in ["Descend", "Ready"]:
		var main: Node = card.find_child(name, true, false)
		if main is Button:
			(main as Button).custom_minimum_size.y = maxf(56.0, (main as Button).custom_minimum_size.y - over)

static func _price_main(button: Button, cost: int, px: int) -> void:
	## The fare on the main action. The kit's go_button draws its words as a row of its own over a
	## button whose text is hidden (`priced` would set an invisible tag on it): the coin and the sum
	## go at the end of that row, in its ink. Any other button takes the kit's price tag.
	var row: Node = button.get_node_or_null("Words")
	if not row is HBoxContainer:
		DeepUi.priced(button, str(cost), px)
		return
	var gap := Control.new()
	gap.custom_minimum_size.x = 10
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	var coin := DeepUi.icon(row, "coin", px * 0.9, DeepUi.INK)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sum := DeepUi.label(row, DeepUi.number(cost), px, DeepUi.INK)
	sum.name = "Price"
	sum.add_theme_font_override("font", DeepUi.display_font())
	if not DeepUi.headless():
		sum.material = DeepUi.lean_material()

static func _fit_main(button: Button) -> void:
	## The words of the main action (and its fare) kept inside the card: a long name with a Hazard
	## tier set them past its edge. Shrunk a step at a time to a floor; past that, cut.
	var room: float = CARD.size.x - 56.0
	var word: Node = button.get_node_or_null("Words/Word")
	if word is Label:
		var price: Node = button.get_node_or_null("Words/Price")
		var row: Control = button.get_node("Words")
		var px: int = (word as Label).get_theme_font_size("font_size")
		while row.get_combined_minimum_size().x + 56.0 > room and px > 24:
			px -= 2
			DeepUi.set_text_size(word as Label, px)
			if price is Label:
				DeepUi.set_text_size(price as Label, px)
		button.custom_minimum_size.x = minf(room, row.get_combined_minimum_size().x + 56.0)
		return
	var size_px: int = button.get_theme_font_size("font_size")
	while button.get_combined_minimum_size().x > room and size_px > 22:
		size_px -= 2
		button.add_theme_font_size_override("font_size", size_px)
	if button.get_combined_minimum_size().x > room:
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.custom_minimum_size.x = 0.0

static func _day_card(home: Control, box: VBoxContainer, plan: Dictionary) -> void:
	## The day's seam: where it runs, that it is everyone's, how it is scored and paid, the day's
	## par lines and streak, then the way down. Its cards stand on the plate at the left.
	var date: String = day_of(home)
	var mine: Dictionary = DeepContent.mine(str(plan.mine))
	var title_row := DeepUi.hbox(box, 12)
	var title := DeepUi.label(title_row, "%s, and on down" % str(mine.get("name", plan.mine)), 34, Color(str(mine.get("palette", "c9a26b"))).lightened(0.25))
	title.add_theme_font_override("font", DeepUi.display_font())
	DeepUi.name_look(title, 34, Color(str(mine.get("palette", "c9a26b"))).darkened(0.55))
	title.tooltip_text = "It starts at the top of the Quarry and goes on through every mine, as deep as you want to go."
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	var same := DeepUi.label(title_row, "Same for everyone today", 14, DeepUi.MUTED)
	same.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var knee: int = int(DeepContent.constant("daily_score_knee", 1000))
	var best: Dictionary = DeepEconomy.daily_best(home.profile, date)
	var standing := DeepUi.hbox(box, 8)
	var tier: int = int(home.lobby.get("hazard", 0))
	var paid_words: String = "Paid in gold for your score" if tier <= 0 else "Score paid ×%s on Hazard %d" % [String.num(DeepEconomy.daily_gold_mult(tier), 2), tier]
	DeepUi.stat(standing, "coin", paid_words, DeepUi.ACCENT, 14,
		"Your score is the worth of the stones you bring up\nplus the pyrite you carry. A fall scores only what the salvage dice save.\nA score pays %d gold at %d, and half the rate past that,\nmore on a Hazard tier: twice as much at Hazard %d.\nNothing you find is kept." % [DeepEconomy.daily_payout(knee), knee, DeepContent.hazard_max()]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match DeepEconomy.daily_state(home.profile, date):
		"locked":
			DeepUi.pill(standing, "lock", "Unpaid until the Quarry falls", DeepUi.DIM, 12, "You are paid from the day you beat the Quarry.")
		"played":
			DeepUi.pill(standing, "star", "Best today %d" % int(best.score), DeepUi.GOOD, 12, "Paid %d gold. Another dig today pays only the gold its score adds." % int(best.gold))
		_:
			DeepUi.pill(standing, "star", "Not dug yet today", DeepUi.ACCENT, 12)
	_party_ready(home, standing)
	par_block(home, box, date, true)
	DeepUi.spacer(box, false)
	_go(home, box)

static func _insurance_toggle(home: Control, parent: Node, insured: bool) -> Button:
	## Insurance on the haul, remembered from one run to the next until turned off.
	var price: int = DeepEconomy.insurance(home.chosen_mine())
	var cover := DeepUi.icon_button(parent, "check" if insured else "split_shield", "Insured" if insured else "Insure",
		Callable(), 13, DeepUi.GOOD if insured else DeepUi.MUTED)
	## A held finger reads what it covers (or why it is greyed) on the kit's plate, and the lift
	## that ends the hold is not a tap: the phone toggled it with no word of what it covers
	## (November 20, 2026).
	cover.pressed.connect(func() -> void:
		if not Tips.held(cover):
			home.set_insured(not insured))
	Tips.hold(cover, Callable())
	cover.tooltip_text = "Insurance: if the dig is lost, every salvage die is thrown twice and the better throw kept. Paid at the shaft head, every run, until you turn it off."
	if insured:
		DeepUi.selected_style(cover, DeepUi.GOOD)
	elif int(home.profile.get("gold", 0)) < DeepEconomy.departure(home.chosen_mine(), true):
		cover.disabled = true
		## The reason first, as a greyed Unlock gives it, then what insurance does: the price alone
		## explains nothing (November 20, 2026).
		var gold: int = int(home.profile.get("gold", 0))
		var fare: int = DeepEconomy.fare(home.chosen_mine())
		var reason: String = ("You have %d gold. Insurance costs %d." % [gold, price]) if fare <= 0 \
			else ("You have %d gold. The fare down and the insurance cost %d together." % [gold, DeepEconomy.departure(home.chosen_mine(), true)])
		cover.tooltip_text = reason + "\n" + cover.tooltip_text
	## Last: the price tag widens whatever look the button ends up with.
	DeepUi.priced(cover, str(price))
	return cover

static func _who(names: Array) -> String:
	## One delver by name; several by count, their names in the warning's tooltip.
	return str(names[0]) if names.size() == 1 else "%d of you" % names.size()

static func _faces(lobby: Dictionary, ids: Array) -> Array:
	## The delvers the members named in a warning are going down as, each with the Birthstone
	## they wear: [character, stone].
	return ids.map(func(id: Variant) -> Array:
		var member: Dictionary = lobby.get("members", {}).get(id, {})
		return [str(member.get("character", DeepContent.starter_character())), Roster.member_stone(member)])

static func _warn(box: Node, glyph: String, text: String, color: Color, tooltip: String, faces: Array = []) -> void:
	## A warning about the party. It wraps under its mark rather than pushing the page wider.
	## The delvers it names sit after the mark, so two players called alike are told apart.
	var row := DeepUi.stat(box, glyph, text, color, 12, tooltip)
	for index in range(mini(faces.size(), 4)):
		var face := Roster.Portrait.new(str(faces[index][0]), Vector2(24, 24), false, false, false, faces[index][1])
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(face)
		row.move_child(face, 1 + index)
	var words: Label = row.get_node("Value")
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
