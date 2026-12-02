extends RefCounted
## The workshop's shell on the desk (the Poster redesign, November 27, 2026): the menu on the left.
##
## On Home (Descend) it is a wide ink column: the cut logo on one line, the five places as big
## rows (Descend lit as a gold slab; the rest in their place's color, each with its status line
## and badge), Player and Menu at its foot. Choosing any other place narrows
## it to a rail 120 px wide in half a second: the logo head across the top, the places as marks
## over small names (the current one a slab of its color), a status spot, Player and the gear at
## the foot. Going back to Descend widens it again. The places keep one order and one spot.
##
## `Frame` paints the ink and the paper edges (the column, the rail and its logo head, and on a
## page split into two areas the ink of the working area and the panel's paper edge). The rows,
## items and foot are built into the workshop's `_bar` by `build`.

const HomeParts = preload("res://view/home/home_parts.gd")

## Home's column: its edge at the top and at the foot; the rail's width and its logo head.
const COLUMN_TOP: float = 482.0
const COLUMN_FOOT: float = 458.0
const RAIL: float = 120.0
const HEAD := Vector2(300, 92)
## How long the column takes to narrow to the rail, and to widen back.
const NARROW: float = 0.52
## The cut logo's size and spot on the column and on the rail's head.
const LOGO_WIDE: int = 118
const LOGO_RAIL: int = 62
const LOGO_WIDE_AT := Vector2(28, 22)
const LOGO_RAIL_AT := Vector2(20, 12)
## The foot's keys stand this far over the bottom edge, on both (the owner, December 2, 2026).
const FOOT_Y: float = 832.0

class Badges:
	## The places' marks, drawn the same on the column and the rail.
	static func mark(item: CanvasItem, at: Vector2, count: int, radius: float, px: int) -> void:
		## A place's mark (the owner's workshop review U2): a count on gold, or a paper dot for new.
		var gold: Color = DeepUi.GOLD_HI
		if count > 0:
			var words: String = "99+" if count > 99 else str(count)
			var font: Font = DeepUi.bold_font()
			var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var half: float = maxf(0.0, wide * 0.5 - radius * 0.45)
			for side in [-half, half]:
				item.draw_circle(at + Vector2(side, 0), radius + 3.0, DeepUi.INK)
			item.draw_rect(Rect2(at + Vector2(-half, -radius - 3.0), Vector2(half * 2.0, (radius + 3.0) * 2.0)), DeepUi.INK)
			for side in [-half, half]:
				item.draw_circle(at + Vector2(side, 0), radius, gold)
			item.draw_rect(Rect2(at + Vector2(-half, -radius), Vector2(half * 2.0, radius * 2.0)), gold)
			item.draw_string(font, at + Vector2(-wide * 0.5, px * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DeepUi.INK)
		else:
			item.draw_circle(at, radius * 0.55 + 3.0, DeepUi.INK)
			item.draw_circle(at, radius * 0.55, DeepUi.PAPER)

static func build(home: Control, bar: Control, wide: bool, coming_home: bool) -> void:
	## The menu as the workshop stands: the wide column on Home, the rail anywhere else. Coming
	## home the rail's places wait (dimmed, deaf) and its status spot says where the run came back from.
	var tabs: Array = home.TABS
	var logo: Control = DeepUi.cut_title(bar, "DEEP CUT", LOGO_WIDE if wide else LOGO_RAIL)
	logo.name = "Logo"
	logo.position = LOGO_WIDE_AT if wide else LOGO_RAIL_AT
	var status_spot: Label = null
	if not wide:
		status_spot = DeepUi.label(bar, "", 13, DeepUi.MUTED)
		status_spot.name = "StatusSpot"
		status_spot.position = Vector2(14, 620)
		status_spot.size = Vector2(100, 110)
		status_spot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status_spot.add_theme_font_override("font", DeepUi.semibold_font())
		status_spot.add_theme_constant_override("line_spacing", 2)
	for index in range(tabs.size()):
		var key: String = str(tabs[index][0])
		var said: Dictionary = home.place_status(key)
		var item: Button
		if wide:
			## Descend is the page on show: its row is lit and says nothing more (the page says it).
			var lit: bool = key == "descend"
			item = PlaceRow.new(key, str(tabs[index][1]), str(tabs[index][2]), HomeParts.page_tone(key), lit, "" if lit else str(said.get("line", "")), int(said.get("badge", 0)))
			item.position = Vector2(20, 186 + index * 100)
		else:
			item = RailItem.new(key, str(tabs[index][1]), str(tabs[index][2]), HomeParts.page_tone(key), key == str(home.tab) and not coming_home, int(said.get("badge", 0)))
			item.position = Vector2(0, 112 + index * 98)
		item.name = "Tab_" + key
		item.tooltip_text = "%s (%d)\n%s" % [str(tabs[index][1]), index + 1, str(said.get("line", ""))]
		bar.add_child(item)
		if coming_home:
			item.disabled = true
			item.modulate.a = 0.4
			item.tooltip_text = "The workshop opens once the haul is settled"
		else:
			item.pressed.connect(func() -> void:
				DeepAudio.play("ui_tab")
				home.open(key))
		if status_spot != null:
			var line: String = str(said.get("line", ""))
			var spot: Label = status_spot
			var own: Callable = func() -> String: return str(spot.get_meta("own", ""))
			for signal_name in ["mouse_entered", "focus_entered"]:
				item.connect(signal_name, func() -> void:
					if is_instance_valid(spot):
						spot.text = line.replace(" · ", "\n"))
			for signal_name in ["mouse_exited", "focus_exited"]:
				item.connect(signal_name, func() -> void:
					if is_instance_valid(spot):
						spot.text = own.call())
	if status_spot != null:
		var own_line: String = ""
		if coming_home:
			## Where the run came back from and how it ended, and under it the vault's count, which
			## counts up as kept stones fly into it (the old top bar said these).
			var history: Array = home.profile.get("history", [])
			var last: Dictionary = history.back() if not history.is_empty() else {}
			var outcome: String = str(last.get("outcome", "extracted"))
			own_line = ("Salvaged from %s" if outcome == "fallen" else "Back from %s") % DeepContent.mine_name(str(last.get("mine", DeepContent.starter_mine())))
			own_line += "\n" + ({"fallen": "fell at depth %d", "conquered": "conquered it, depth %d"}.get(outcome, "rode the lift at depth %d") % int(last.get("depth", 0)))
			var holder := VBoxContainer.new()
			holder.position = Vector2(12, 606)
			holder.size = Vector2(100, 28)
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.add_child(holder)
			var mark: Control = load("res://view/home/homecoming.gd").vault_mark(home, holder, 15, true)
			mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			status_spot.position.y = 644
		elif str(home.tab) in home.TABS.map(func(t: Array) -> String: return str(t[0])):
			own_line = str(home.place_status(str(home.tab)).get("line", "")).replace(" · ", "\n")
		status_spot.set_meta("own", own_line)
		status_spot.text = own_line
	_foot(home, bar, wide)

static func _foot(home: Control, bar: Control, wide: bool) -> void:
	## Player and the gear, and the version: at the column's foot on Home, the rail's elsewhere.
	var player_name: String = str(home.profile.get("name", DeepProfile.DEFAULT_NAME))
	var open: bool = str(home.tab) == "profile" and not bool(home.call("homecoming"))
	var chip := Button.new()
	chip.name = "PlayerName"
	chip.text = player_name
	chip.tooltip_text = "%s · Your profile, records and showcase" % player_name
	chip.clip_text = true
	chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	chip.alignment = HORIZONTAL_ALIGNMENT_LEFT
	chip.focus_mode = Control.FOCUS_ALL
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.add_theme_font_override("font", DeepUi.bold_font())
	DeepUi.set_text_size(chip, 16 if wide else 14)
	chip.add_theme_font_override("font", DeepUi.bold_font())
	var face_px: float = 34.0 if wide else 30.0
	for look in ["normal", "hover", "pressed", "focus", "disabled"]:
		var fill: Color = DeepUi.PAPER if open else (DeepUi.LINE if look in ["hover", "pressed"] else DeepUi.SLATE)
		var box: StyleBoxFlat = chip_style(fill)
		box.content_margin_left = face_px + 16.0
		box.content_margin_right = 14.0
		if look == "focus":
			box = DeepUi.focus_ring(0, 3.0)
		chip.add_theme_stylebox_override(look, box)
	for look in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		chip.add_theme_color_override(look, DeepUi.INK if open else DeepUi.PAPER)
	chip.size = Vector2(WIDE_KEY if wide else 104.0, 48)
	chip.position = Vector2(WIDE_FOOT_LEFT, FOOT_Y) if wide else Vector2(8, FOOT_Y - 56.0)
	chip.pressed.connect(func() -> void:
		DeepAudio.play("ui_tab")
		home.open("profile"))
	bar.add_child(chip)
	var face := HomeParts.Avatar.new(player_name, face_px)
	face.position = Vector2(9, (48.0 - face_px) * 0.5)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(face)
	if int(home.profile.get("records", {}).get("best", {}).get("score", -1)) > int(home.profile.get("best_seen", -1)) and not home.profile.get("records", {}).get("best", {}).is_empty():
		HomeParts.pin(chip, 0, home.PIP_NEW, true)
	## The way into the game's menu (the owner, December 2, 2026: the gear read as Settings): three
	## leaning bars and the word, as wide as Player on the narrow rail, beside it on the wide one.
	var gear := Button.new()
	gear.name = "Gear"
	gear.text = "Menu"
	gear.tooltip_text = "Menu: settings, how to play, quit (Esc)"
	gear.focus_mode = Control.FOCUS_ALL
	gear.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gear.alignment = HORIZONTAL_ALIGNMENT_LEFT
	DeepUi.set_text_size(gear, 16 if wide else 14)
	gear.add_theme_font_override("font", DeepUi.bold_font())
	var mark_px: float = 22.0
	for look in ["normal", "hover", "pressed", "focus"]:
		var box: StyleBoxFlat = chip_style(DeepUi.LINE if look in ["hover", "pressed"] else DeepUi.SLATE)
		box.content_margin_left = 14.0 + mark_px + 8.0
		box.content_margin_right = 14.0
		if look == "focus":
			box = DeepUi.focus_ring(0, 3.0)
		gear.add_theme_stylebox_override(look, box)
	for look in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		gear.add_theme_color_override(look, DeepUi.PAPER)
	gear.size = Vector2(chip.size.x, 48)
	gear.position = Vector2(chip.position.x + chip.size.x + WIDE_FOOT_GAP, FOOT_Y) if wide else Vector2(chip.position.x, FOOT_Y)
	gear.pressed.connect(func() -> void:
		DeepAudio.play("ui_open", {"volume": 0.7})
		home.menu_requested.emit())
	bar.add_child(gear)
	var mark := DeepUi.icon(gear, "menu", mark_px, DeepUi.PAPER)
	mark.position = Vector2(14, (48.0 - mark_px) * 0.5)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## (No version here: the game menu says it, the owner's call of December 2, 2026.)

## On the wide column Player and Menu share its foot half and half (the owner, December 2,
## 2026): from the left margin to inside the column's leaning edge, a gap between them.
const WIDE_FOOT_LEFT: float = 24.0
const WIDE_FOOT_RIGHT: float = COLUMN_FOOT - 28.0
const WIDE_FOOT_GAP: float = 10.0
const WIDE_KEY: float = (WIDE_FOOT_RIGHT - WIDE_FOOT_LEFT - WIDE_FOOT_GAP) * 0.5

static func chip_style(fill: Color) -> StyleBoxFlat:
	## The shell's small slabs (Player, the gear): flat, leaning 6 px ends, no outline.
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(0)
	box.set_content_margin_all(8)
	box.skew = Vector2(6.0 / 48.0, 0.0)
	box.anti_aliasing = true
	return box

# --- the ink ----------------------------------------------------------------------------------------

class Frame extends Control:
	## The ink of the menu (the column on Home, the rail and its logo head elsewhere) and its paper
	## edge, and on a split page the working area's ink and the panel's paper edge. `t` runs from 0
	## (Home's column) to 1 (the rail); the shell tweens it as places change.
	var t: float = 0.0:
		set(value):
			t = value
			queue_redraw()
	## The panel's right edge at the top (it leans 16 px left by the foot); 0 for no split.
	var panel_x1: float = 0.0:
		set(value):
			panel_x1 = value
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func eased() -> float:
		## How far the ink has gone from the column (0) to the rail (1), as it is drawn: what rides
		## the change (the logo) follows this, not a curve of its own.
		return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

	func _draw() -> void:
		for shape in shapes():
			draw_colored_polygon(shape[0], shape[1])

	func shapes() -> Array:
		## Every polygon the frame lays, [points, color] in its own coordinates, in drawing order. A
		## panel's wipe keeps its band off them, so the menu and its logo head stay over it.
		var out: Array = []
		var h: float = size.y
		if panel_x1 > 0.0:
			## The working area on ink, and the panel's paper edge leaning with it.
			var x: float = panel_x1
			out.append([PackedVector2Array([Vector2(x + 7.0, 0), Vector2(size.x, 0), Vector2(size.x, h), Vector2(x - 9.0, h)]), DeepUi.INK])
			out.append([PackedVector2Array([Vector2(x, 0), Vector2(x + 7.0, 0), Vector2(x - 9.0, h), Vector2(x - 16.0, h)]), DeepUi.PAPER])
		## Home's column and the rail as one shape of six points, so one can become the other.
		var wide_ink: Array = [Vector2(0, 0), Vector2(482, 0), Vector2(476, 92), Vector2(458, 92), Vector2(458, h), Vector2(0, h)]
		var rail_ink: Array = [Vector2(0, 0), Vector2(300, 0), Vector2(292, 92), Vector2(120, 92), Vector2(120, h), Vector2(0, h)]
		var wide_edge: Array = [Vector2(482, 0), Vector2(491, 0), Vector2(485, 99), Vector2(467, 99), Vector2(467, h), Vector2(458, h), Vector2(458, 92), Vector2(476, 92)]
		var rail_edge: Array = [Vector2(300, 0), Vector2(307, 0), Vector2(298, 99), Vector2(127, 99), Vector2(127, h), Vector2(120, h), Vector2(120, 92), Vector2(292, 92)]
		## Home's column leans its whole height (482 at the top, 458 at the foot).
		if t <= 0.0:
			out.append([PackedVector2Array([Vector2(0, 0), Vector2(482, 0), Vector2(458, h), Vector2(0, h)]), DeepUi.INK])
			out.append([PackedVector2Array([Vector2(482, 0), Vector2(491, 0), Vector2(467, h), Vector2(458, h)]), DeepUi.PAPER])
			return out
		var ease_t: float = eased()
		var ink := PackedVector2Array()
		for i in range(wide_ink.size()):
			ink.append((wide_ink[i] as Vector2).lerp(rail_ink[i], ease_t))
		var edge := PackedVector2Array()
		for i in range(wide_edge.size()):
			edge.append((wide_edge[i] as Vector2).lerp(rail_edge[i], ease_t))
		out.append([edge, DeepUi.PAPER])
		out.append([ink, DeepUi.INK])
		return out

# --- Home's rows ------------------------------------------------------------------------------------

class PlaceRow extends Button:
	## One place on Home's column, 428 x 92: its key bar and mark in its color, its name in
	## display capitals with its badge, its status line under it. Under the pointer or the
	## keyboard a slab of its color sweeps in and the words turn ink; Descend is lit so always.
	var key: String = ""
	var tone: Color = Color.WHITE
	var lit: bool = false
	var badge: int = 0
	var _show: float = 0.0
	var _name: Label
	var _line: Label
	var _mark: TextureRect
	var _glyph: String = ""
	var _tween: Tween = null

	func _init(place: String, words: String, glyph: String, place_tone: Color, is_lit: bool, line: String, count: int) -> void:
		key = place
		tone = place_tone
		lit = is_lit
		badge = count
		_glyph = glyph
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size = Vector2(428, 92)
		custom_minimum_size = size
		add_theme_stylebox_override("focus", DeepUi.focus_ring(0, 3.0))
		for look in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(look, StyleBoxEmpty.new())
		_show = 1.0 if lit else 0.0
		_mark = DeepUi.icon(self, glyph, 32, tone)
		_mark.position = Vector2(32, 30)
		_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name = Label.new()
		_name.text = words.to_upper()
		_name.add_theme_font_override("font", DeepUi.display_font())
		_name.add_theme_font_size_override("font_size", 50)
		_name.position = Vector2(86, 6 if not line.is_empty() else 20)
		_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_name)
		DeepUi.name_look(_name, 50, Color(DeepUi.ACCENT_HI, 0.6) if lit else Color(0, 0, 0, 0))
		_line = DeepUi.label(self, line, 16, DeepUi.MUTED)
		_line.add_theme_font_override("font", DeepUi.semibold_font())
		_line.position = Vector2(88, 60)
		_line.size = Vector2(300, 24)
		_line.clip_text = true
		_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_line.visible = not line.is_empty()
		mouse_entered.connect(_light.bind(true))
		mouse_exited.connect(_light.bind(false))
		focus_entered.connect(_light.bind(true))
		focus_exited.connect(_light.bind(false))
		_paint()

	func _light(on: bool) -> void:
		if lit:
			return
		var to: float = 1.0 if on or has_focus() or is_hovered() else 0.0
		if _tween != null:
			_tween.kill()
		if DeepUi.headless():
			_show = to
			_paint()
			return
		_tween = create_tween()
		_tween.tween_method(func(v: float) -> void:
			_show = v
			_paint(), _show, to, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _paint() -> void:
		var inked: bool = _show > 0.5
		_name.add_theme_color_override("font_color", DeepUi.INK if inked else DeepUi.PAPER)
		_line.add_theme_color_override("font_color", DeepUi.INK if inked else DeepUi.MUTED)
		_mark.modulate = DeepUi.INK if inked else tone
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x * _show
		if w > 1.0:
			## The slab sweeps in from the left, leaning 12 px at its ends.
			draw_colored_polygon(PackedVector2Array([Vector2(12, 0), Vector2(w, 0), Vector2(maxf(0.0, w - 12.0), size.y), Vector2(0, size.y)]), tone)
		if not lit and _show < 0.99:
			## The key bar: a short leaning bar of the place's color at the row's left.
			draw_colored_polygon(PackedVector2Array([Vector2(13, 22), Vector2(18, 22), Vector2(13, 70), Vector2(8, 70)]), Color(tone, 1.0 - _show))
		## (No arrow on the lit row: beside the green Descend it read as a second start button, the
		## owner's workshop review U4, December 2, 2026. The lit slab says it is the page on show.)
		if badge != 0:
			## The badge after the name (review U2): a count on gold for something waiting to be
			## done, a small paper dot for something new; ringed in ink so it reads on any slab.
			var name_w: float = DeepUi.display_font().get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
			var at := Vector2(_name.position.x + name_w + 18.0, 18.0)
			Badges.mark(self, at, badge, 13.0, 15)

	func set_badge(count: int) -> void:
		badge = count
		queue_redraw()

# --- the rail's items -------------------------------------------------------------------------------

class RailItem extends Button:
	## One place on the rail, 120 x 90: its mark in its color over its name in small capitals.
	## The current place is a slab of its color with ink on it; under the pointer a slate slab.
	var key: String = ""
	var tone: Color = Color.WHITE
	var current: bool = false
	var badge: int = 0
	var _hot: bool = false
	var _mark: TextureRect
	var _name: Label

	func _init(place: String, words: String, glyph: String, place_tone: Color, is_current: bool, count: int) -> void:
		key = place
		tone = place_tone
		current = is_current
		badge = count
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size = Vector2(120, 90)
		custom_minimum_size = size
		add_theme_stylebox_override("focus", DeepUi.focus_ring(0, -2.0))
		for look in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(look, StyleBoxEmpty.new())
		_mark = DeepUi.icon(self, glyph, 30, DeepUi.INK if current else tone)
		_mark.position = Vector2(45, 16)
		_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name = Label.new()
		_name.text = words.to_upper()
		_name.add_theme_font_override("font", DeepUi.caps_font())
		_name.add_theme_font_size_override("font_size", DeepUi.caps_size(13))
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.position = Vector2(0, 56)
		_name.size = Vector2(120, 20)
		_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_name)
		mouse_entered.connect(_set_hot.bind(true))
		mouse_exited.connect(_set_hot.bind(false))
		focus_entered.connect(_set_hot.bind(true))
		focus_exited.connect(_set_hot.bind(false))
		_paint()

	func _set_hot(on: bool) -> void:
		_hot = on or is_hovered() or has_focus()
		_paint()

	func _paint() -> void:
		_name.add_theme_color_override("font_color", DeepUi.INK if current else (DeepUi.PAPER if _hot else DeepUi.MUTED))
		_mark.modulate = DeepUi.INK if current else tone
		queue_redraw()

	func _draw() -> void:
		if current or _hot:
			draw_rect(Rect2(Vector2(8, 0), Vector2(size.x - 16.0, size.y)), tone if current else DeepUi.SLATE_HI)
		if not current:
			draw_rect(Rect2(Vector2(0, 22), Vector2(5, 46)), tone)
		if badge != 0:
			Badges.mark(self, Vector2(_mark.position.x + 34.0, _mark.position.y + 2.0), badge, 11.0, 13)

	func set_badge(count: int) -> void:
		badge = count
		queue_redraw()
