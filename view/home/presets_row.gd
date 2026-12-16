extends RefCounted
## Loadout presets on the sockets page (X3, December 15, 2026; DeepPresets): three slots per
## delver, switched in one press. On the desk a band of three plates under the socket cards,
## each with its number, whether it is in use, and its stones' marks socket by socket; on the
## phone three chips in the page's head, their stones as color dots, a hold for the whole of
## one. Save, then a slot, keeps the sockets as they stand in it (over what it held); a press
## on an empty slot saves into it at once. Switching clicks each stone that moved into its
## socket in turn; a stone the vault no longer holds is left out and said.

const Tips = preload("res://view/ui/tips.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")

## The delver whose slots are waiting for a Save to land ("" for none).
static var saving: String = ""
## The last thing done to a slot, for the page drawn after it: {kind ("use" or "save"),
## character, slot, changed (socket indices), missing, refused, msec}.
static var beat: Dictionary = {}
## How long after a press its beat still plays on the page drawn for it.
const BEAT_FRESH: int = 1500

# --- what a slot says -----------------------------------------------------------------------------

static func _state(home: Control, character_key: String, slot: int, used: int) -> Dictionary:
	## {preset, empty, in_use, missing, words, tone}: what a slot says and in which color.
	var preset: Dictionary = DeepPresets.at(home.profile, character_key, slot)
	var missing: Array = DeepPresets.missing(home.profile, character_key, slot) if not preset.is_empty() else []
	var out: Dictionary = {"preset": preset, "empty": preset.is_empty(), "in_use": slot == used, "missing": missing}
	if saving == character_key:
		out.words = "Save here"
		out.tone = DeepUi.GOLD_HI
	elif preset.is_empty():
		out.words = "Empty"
		out.tone = DeepUi.DIM
	elif not missing.is_empty():
		out.words = ("In use · %d missing" if slot == used else "%d missing") % missing.size()
		out.tone = DeepUi.CORAL
	elif slot == used:
		out.words = "In use"
		out.tone = DeepUi.GO_HI
	else:
		out.words = "Saved"
		out.tone = DeepUi.MUTED
	return out

static func describe(home: Control, character_key: String, slot: int) -> String:
	## The whole of a slot in words, for its plate (hover) and its hold (the phone).
	var preset: Dictionary = DeepPresets.at(home.profile, character_key, slot)
	var head: String = "Preset %d" % (slot + 1)
	if saving == character_key:
		return DeepUi.phone_words("%s\nClick to save the sockets as they stand here%s." % [head, "" if preset.is_empty() else ", in place of what it holds"])
	if preset.is_empty():
		return DeepUi.phone_words("%s: empty.\nClick to save the sockets as they stand in it." % head)
	var names: Array = []
	var gone: Array = []
	for skill in preset.rail:
		if not skill is String:
			continue
		var called: String = str(DeepContent.skill(str(skill)).get("name", skill))
		if DeepProfile.owned(home.profile, str(skill)).is_empty():
			gone.append(called)
		else:
			names.append(called)
	var lines: Array = ["%s: %s" % [head, DeepUi.series(names) if not names.is_empty() else "no stones held"]]
	var worn: Dictionary = DeepContent.birthstone_def(character_key, str(preset.get("birthstone", "")))
	if not worn.is_empty():
		lines.append("Wearing %s" % str(worn.get("name", "their Birthstone")))
	if not gone.is_empty():
		lines.append("No longer in the vault: %s. Its socket stays empty." % DeepUi.series(gone))
	lines.append(DeepUi.phone_words("Click to switch to it."))
	return "\n".join(lines)

# --- pressing a slot ----------------------------------------------------------------------------

static func press(home: Control, character_key: String, slot: int, from: Control) -> void:
	## A slot pressed: saved into while Save is waiting (or while it is empty), else switched to.
	if saving == character_key or DeepPresets.is_empty_slot(home.profile, character_key, slot):
		save(home, character_key, slot, from)
		return
	use(home, character_key, slot, from)

static func save(home: Control, character_key: String, slot: int, from: Control) -> void:
	var why: String = DeepPresets.save(home.profile, character_key, slot)
	saving = ""
	if not why.is_empty():
		home.refuse_at(from, why)
		home._render()
		return
	beat = {"kind": "save", "character": character_key, "slot": slot, "msec": Time.get_ticks_msec()}
	DeepAudio.play("ui_confirm", {"volume": 0.9})
	home.profile_changed.emit()

static func use(home: Control, character_key: String, slot: int, from: Control) -> void:
	var result: Dictionary = DeepPresets.apply(home.profile, character_key, slot)
	if not bool(result.get("ok", false)):
		home.refuse_at(from, str(result.get("error", "")))
		return
	home._bench_socket = -1
	home._socket_sure = ""
	beat = {"kind": "use", "character": character_key, "slot": slot, "changed": result.changed, "missing": result.missing,
		"refused": result.refused, "birthstone": bool(result.birthstone), "msec": Time.get_ticks_msec()}
	if result.changed.is_empty() and not bool(result.birthstone):
		DeepAudio.play("ui_tap", {"volume": 0.8})
	home.profile_changed.emit()

static func arm(home: Control, character_key: String) -> void:
	## Save pressed: the slots wait for where to keep the sockets (pressed again, it is put away).
	saving = "" if saving == character_key else character_key
	DeepAudio.play("ui_toggle" if not saving.is_empty() else "ui_back", {"volume": 0.8})
	home._render()

static func _fresh_beat(character_key: String) -> Dictionary:
	if beat.is_empty() or str(beat.get("character", "")) != character_key or Time.get_ticks_msec() - int(beat.get("msec", 0)) > BEAT_FRESH:
		return {}
	var out: Dictionary = beat
	beat = {}
	return out

# --- the desk: a band under the socket cards ------------------------------------------------------

static func desk_band(home: Control, panel: Control, rect: Rect2, character_key: String) -> Array:
	## Three plates and the Save key across `rect` (panel coordinates). The plates, in slot order.
	if not saving.is_empty() and saving != character_key:
		saving = ""
	var used: int = DeepPresets.in_use(home.profile, character_key)
	var band := HBoxContainer.new()
	band.name = "Presets"
	band.add_theme_constant_override("separation", 12)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(band)
	band.position = rect.position
	band.size = rect.size
	var save_w: float = 132.0
	var tile_w: float = floorf((rect.size.x - save_w - 12.0 * 3.0) / 3.0)
	var tiles: Array = []
	for slot in range(DeepPresets.SLOTS):
		var tile: Button = _desk_tile(home, band, character_key, slot, used, Vector2(tile_w, rect.size.y))
		tiles.append(tile)
	var armed: bool = saving == character_key
	var key := DeepUi.quiet_button(band, "cross_out" if armed else "copy", "Cancel" if armed else "Save", func() -> void: arm(home, character_key), true, 17)
	key.name = "PresetSave"
	key.custom_minimum_size = Vector2(save_w, 56)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.tooltip_text = "Put away: no preset is saved." if armed else "Save these sockets as a preset: press Save, then the slot to keep them in."
	if armed:
		key.add_theme_color_override("font_color", DeepUi.GOLD_HI)
	var none_set: bool = DeepPresets.stones(DeepPresets.current(home.profile, character_key)) == 0
	key.disabled = none_set and not armed
	if key.disabled:
		key.tooltip_text = "Set a stone first: there is nothing to save."
	home.enter(band, 0.22)
	_land(home, character_key, tiles)
	return tiles

static func _desk_tile(home: Control, parent: Node, character_key: String, slot: int, used: int, size: Vector2) -> Button:
	var said: Dictionary = _state(home, character_key, slot, used)
	var b := Button.new()
	b.name = "PresetUse_%d" % slot
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = size
	_dress(b, said, saving == character_key, 10.0)
	parent.add_child(b)
	DeepUi.juice(b, 1.02)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 20
	column.offset_right = -24
	column.offset_top = 8
	column.offset_bottom = -8
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(column)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 10)
	column.add_child(head)
	var number := DeepUi.label(head, str(slot + 1), 34, DeepUi.GOLD_HI if bool(said.in_use) or saving == character_key else (DeepUi.DIM if bool(said.empty) else DeepUi.PAPER))
	number.name = "Number"
	number.add_theme_font_override("font", DeepUi.display_font())
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not DeepUi.headless():
		number.material = DeepUi.lean_material()
	var word := DeepUi.label(head, str(said.words), 15, said.tone)
	word.name = "State"
	word.add_theme_font_override("font", DeepUi.bold_font())
	word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bool(said.empty):
		var hint := DeepUi.label(column, DeepUi.phone_words("Click to save these sockets") if saving != character_key else "Keeps these sockets", 13, DeepUi.MUTED)
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		_marks(column, home, character_key, said.preset, 26.0)
	b.tooltip_text = describe(home, character_key, slot)
	DeepUi.voice(b, "ui_tap")
	b.pressed.connect(func() -> void:
		if Tips.held(b):
			return
		press(home, character_key, slot, b))
	return b

static func _dress(b: Button, said: Dictionary, armed: bool, lean_px: float) -> void:
	## A slot's face: an ink plate, its outline gold while in use or waiting for a Save, dashed
	## dim (as an empty socket is) while empty.
	var line: Color = DeepUi.GOLD if armed or bool(said.in_use) else (Color(DeepUi.CORAL, 0.8) if not said.missing.is_empty() else (DeepUi.LINE if not bool(said.empty) else Color(DeepUi.LINE, 0.6)))
	var width: float = DeepUi.pt(2) if DeepUi.phone else 3.0
	for look in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		var box: DeepUi.PosterBox = DeepUi.poster_box(DeepUi.INK if look != "hover" else DeepUi.SLATE, DeepUi.INK_DEEP, DeepUi.pt(3) if DeepUi.phone else 6.0, lean_px, 0.0)
		box.line = line
		box.line_width = width
		if look == "pressed":
			box.face = Vector2(2, 2)
		if look == "focus":
			box = DeepUi.focus_box(lean_px)
		b.add_theme_stylebox_override(look, box)

static func _marks(parent: Node, home: Control, character_key: String, preset: Dictionary, edge: float) -> HBoxContainer:
	## The preset's stones socket by socket, each its emblem in its color; an empty socket a dim
	## ring, a stone no longer held a coral cross; the Birthstone it wears after a gap.
	var row := HBoxContainer.new()
	row.name = "Marks"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(edge * 0.28))
	parent.add_child(row)
	var open: int = DeepProfile.open_sockets(home.profile, character_key)
	var rail: Array = preset.get("rail", [])
	for index in range(open):
		var skill: Variant = rail[index] if index < rail.size() else null
		var glyph: String = "die"
		var tone: Color = Color(DeepUi.LINE_HI, 0.7)
		var tip: String = "Socket %d: empty" % (index + 1)
		if skill is String:
			var stone: Dictionary = DeepProfile.owned(home.profile, str(skill))
			if stone.is_empty():
				glyph = "cross_out"
				tone = DeepUi.CORAL
				tip = "%s: no longer in the vault" % str(DeepContent.skill(str(skill)).get("name", skill))
			else:
				glyph = GemIcons.emblem(str(skill))
				tone = DeepUi.color(DeepStone.color(stone))
				tip = DeepStone.name(stone)
		var mark: Control
		if skill is String:
			mark = DeepUi.icon(row, glyph, edge, tone, tip, skill is String and DeepUi.is_rainbow(DeepStone.color(DeepProfile.owned(home.profile, str(skill)))))
		else:
			mark = EmptyRing.new(edge)
			row.add_child(mark)
		mark.name = "Mark_%d" % index
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var worn: Dictionary = DeepContent.birthstone_def(character_key, str(preset.get("birthstone", "")))
	if not worn.is_empty():
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(edge * 0.3, 1)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gap)
		var born := DeepUi.icon(row, str(worn.get("emblem", "gem")), edge, DeepUi.GOLD_HI, str(worn.get("name", "")))
		born.name = "MarkBirthstone"
		born.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row

class EmptyRing extends Control:
	## An empty socket in a preset's marks: a dim ring the size of a mark.
	var edge: float = 20.0
	func _init(size_px: float) -> void:
		edge = size_px
		custom_minimum_size = Vector2(size_px, size_px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_arc(size * 0.5, edge * 0.32, 0.0, TAU, 24, Color(DeepUi.LINE_HI, 0.8), maxf(1.5, edge * 0.08), true)

# --- the phone: three chips in the head -----------------------------------------------------------

static func phone_row(home: Control, parent: Node, character_key: String) -> Array:
	## Three chips and the Save key, in the sockets page's head row. The chips, in slot order.
	if not saving.is_empty() and saving != character_key:
		saving = ""
	var used: int = DeepPresets.in_use(home.profile, character_key)
	var row := DeepUi.hbox(parent, int(DeepUi.pt(4)))
	row.name = "Presets"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var chips: Array = []
	for slot in range(DeepPresets.SLOTS):
		chips.append(_phone_chip(home, row, character_key, slot, used))
	var armed: bool = saving == character_key
	var key := DeepUi.quiet_button(row, "cross_out" if armed else "copy", "Cancel" if armed else "Save", func() -> void: arm(home, character_key), false, 13)
	key.name = "PresetSave"
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.tooltip_text = "Put away: no preset is saved." if armed else "Save these sockets as a preset: tap Save, then the slot to keep them in."
	if armed:
		key.add_theme_color_override("font_color", DeepUi.GOLD_HI)
	key.disabled = DeepPresets.stones(DeepPresets.current(home.profile, character_key)) == 0 and not armed
	if key.disabled:
		key.tooltip_text = "Set a stone first: there is nothing to save."
	Tips.hold(key, Callable())
	_land(home, character_key, chips)
	return chips

static func _phone_chip(home: Control, parent: Node, character_key: String, slot: int, used: int) -> Button:
	var said: Dictionary = _state(home, character_key, slot, used)
	var b := Button.new()
	b.name = "PresetUse_%d" % slot
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(DeepUi.pt(58), DeepUi.pt(DeepUi.FINGER_LEAST))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dress(b, said, saving == character_key, DeepUi.pt(3))
	parent.add_child(b)
	DeepUi.press_feel(b)
	DeepUi.finger_reach(b)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(DeepUi.pt(4)))
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(row)
	var number := DeepUi.label(row, str(slot + 1), 15, DeepUi.GOLD_HI if bool(said.in_use) or saving == character_key else (DeepUi.DIM if bool(said.empty) else DeepUi.PAPER))
	number.name = "Number"
	number.add_theme_font_override("font", DeepUi.display_font())
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dots := Dots.new(home, character_key, said, saving == character_key)
	dots.name = "Marks"
	row.add_child(dots)
	b.tooltip_text = describe(home, character_key, slot)
	Tips.hold(b, Callable())
	DeepUi.voice(b, "ui_tap")
	b.pressed.connect(func() -> void:
		if Tips.held(b):
			return
		press(home, character_key, slot, b))
	return b

class Dots extends Control:
	## A phone chip's stones as dots in their colors (an opal's in every hue), up to the open
	## sockets; an empty socket a dim ring, a stone no longer held a coral ring; or, empty, a
	## short dash.
	var colors: Array = []
	var empty: bool = false
	func _init(home: Control, character_key: String, said: Dictionary, armed: bool) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty = bool(said.empty)
		if not empty:
			var rail: Array = said.preset.get("rail", [])
			for index in range(DeepProfile.open_sockets(home.profile, character_key)):
				var skill: Variant = rail[index] if index < rail.size() else null
				if not skill is String:
					colors.append("")
				elif DeepProfile.owned(home.profile, str(skill)).is_empty():
					colors.append("missing")
				else:
					colors.append(DeepStone.color(DeepProfile.owned(home.profile, str(skill))))
		var across: int = maxi(1, colors.size()) if not empty else 2
		custom_minimum_size = Vector2(DeepUi.pt(6) * float(mini(across, 4)) + DeepUi.pt(2) * float(maxi(0, mini(across, 4) - 1)), DeepUi.pt(14))
	func _draw() -> void:
		var r: float = DeepUi.pt(2.6)
		var step: float = DeepUi.pt(8)
		var mid: float = size.y * 0.5
		if empty:
			draw_line(Vector2(r, mid), Vector2(size.x - r, mid), Color(DeepUi.LINE_HI, 0.8), DeepUi.pt(1.5), true)
			return
		## Two rows of up to four when there are more than four.
		var per: int = 4
		var rows: int = int(ceil(float(colors.size()) / float(per)))
		for index in range(colors.size()):
			var col: int = index % per
			var line: int = index / per
			var at := Vector2(r + float(col) * step, mid + (float(line) - float(rows - 1) * 0.5) * DeepUi.pt(6.5))
			var key: String = str(colors[index])
			if key.is_empty():
				draw_arc(at, r * 0.9, 0.0, TAU, 16, Color(DeepUi.LINE_HI, 0.9), DeepUi.pt(1), true)
			elif key == "missing":
				draw_arc(at, r * 0.9, 0.0, TAU, 16, DeepUi.CORAL, DeepUi.pt(1.2), true)
			elif DeepUi.is_rainbow(key):
				for k in range(6):
					draw_arc(at, r * 0.55, TAU * float(k) / 6.0, TAU * float(k + 1) / 6.0, 4, DeepUi.rainbow_at(float(k) / 6.0, 0.6), r * 0.9)
			else:
				draw_circle(at, r, DeepUi.color(key))

# --- the beat after a press -----------------------------------------------------------------------

static func _land(home: Control, character_key: String, tiles: Array) -> void:
	## Drawn again after a press: a switch clicks each moved stone into its socket in turn and
	## lights the slot; a save stamps the slot. Waits a frame for the cards to be placed.
	var fresh: Dictionary = _fresh_beat(character_key)
	if fresh.is_empty():
		return
	var slot: int = int(fresh.get("slot", -1))
	var tile: Control = tiles[slot] if slot >= 0 and slot < tiles.size() else null
	if str(fresh.kind) == "save":
		## A frame on, once the slot has its size.
		if tile != null and not home._headless:
			home.get_tree().process_frame.connect(func() -> void:
				if is_instance_valid(tile) and tile.is_inside_tree():
					_stamp(home, tile), CONNECT_ONE_SHOT)
		return
	## A switch: said when something could not be set.
	var gone: Array = fresh.get("missing", []).map(func(s: Variant) -> String: return str(DeepContent.skill(str(s)).get("name", s)))
	var parts: Array = []
	if not gone.is_empty():
		parts.append("%s %s no longer in the vault" % [DeepUi.series(gone), "is" if gone.size() == 1 else "are"])
	for refused in fresh.get("refused", []):
		parts.append("%s could not be set in socket %d (%s)" % [str(DeepContent.skill(str(refused.skill)).get("name", refused.skill)), int(refused.socket) + 1, str(refused.why)])
	if not parts.is_empty():
		var sentence: String = "; ".join(parts)
		var alone: bool = gone.size() + fresh.get("refused", []).size() == 1
		home.tell("Preset %d is on. %s, so %s empty." % [slot + 1, sentence[0].to_upper() + sentence.substr(1), "its socket stays" if alone else "their sockets stay"], DeepUi.CORAL, "cross_out")
	if home._headless:
		return
	if tile != null:
		home.get_tree().process_frame.connect(func() -> void:
			if is_instance_valid(tile) and tile.is_inside_tree():
				DeepUi.pulse(tile, 1.08, 0.3), CONNECT_ONE_SHOT)
	var changed: Array = fresh.get("changed", [])
	## Its own sound: gems clicking into their sockets, quick and rising (`preset_switch`).
	if not changed.is_empty() or bool(fresh.get("birthstone", false)):
		DeepAudio.play("preset_switch", {"volume": 0.9})
	var order: int = 0
	for index in changed:
		var delay: float = 0.08 + 0.075 * float(order)
		var socket: int = int(index)
		order += 1
		var shell: WeakRef = weakref(home)
		home.get_tree().create_timer(delay).timeout.connect(func() -> void:
			## The card is looked up now: the page's cards may be laid after the slots (the phone's).
			var host: Control = shell.get_ref() as Control
			if host == null or not host.is_inside_tree():
				return
			var grid: Node = host.find_child("LoadoutSockets", true, false)
			var landed: Control = grid.find_child("Socket_%d" % socket, false, false) as Control if grid != null else null
			if landed == null or not landed.is_inside_tree():
				return
			DeepUi.spring(landed, 0.14, 3.0, 0.42)
			var at: Vector2 = landed.global_position + landed.size * Vector2(0.5, 0.32) - host.global_position
			DeepUi.burst(host, at, DeepUi.GOLD_HI, 12, 150.0, 0.45, 4.0))

static func _stamp(home: Control, tile: Control) -> void:
	## SAVED over the slot: it lands large and settles, the slot flashes gold, its marks pop in.
	if home._headless:
		return
	DeepUi.pulse(tile, 1.06, 0.3)
	var marks: Node = tile.find_child("Marks", true, false)
	if marks is Control:
		var at: float = 0.05
		for mark in (marks as Control).get_children():
			if mark is Control:
				DeepUi.pop_in(mark as Control, at, 0.4, 0.28)
				at += 0.04
	var flash := ColorRect.new()
	flash.color = Color(DeepUi.GOLD_HI, 0.55)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tile.add_child(flash)
	var fade := flash.create_tween()
	fade.tween_property(flash, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(flash.queue_free)
	var word := DeepUi.label(tile, "SAVED", 26 if not DeepUi.phone else 13, DeepUi.INK)
	word.name = "SavedStamp"
	word.add_theme_font_override("font", DeepUi.display_font())
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = DeepUi.GOLD_HI
	plate.content_margin_left = DeepUi.pt(5) if DeepUi.phone else 10.0
	plate.content_margin_right = plate.content_margin_left
	word.add_theme_stylebox_override("normal", plate)
	word.size = word.get_combined_minimum_size()
	word.position = (tile.size - word.size) * 0.5
	word.pivot_offset = word.size * 0.5
	word.rotation = deg_to_rad(-6.0)
	word.scale = Vector2.ONE * 1.8
	word.modulate.a = 0.0
	var tween := word.create_tween()
	tween.set_parallel(true)
	tween.tween_property(word, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(word, "modulate:a", 1.0, 0.12)
	tween.chain().tween_property(word, "modulate:a", 0.0, 0.3).set_delay(0.7)
	tween.chain().tween_callback(word.queue_free)
	DeepAudio.play("dice_lock", {"volume": 0.9, "pitch": 0.85})
