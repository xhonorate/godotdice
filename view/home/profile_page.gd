extends RefCounted
## The player's own page, opened from Player at the rail's foot (the Poster look, November 27,
## 2026: build/poster_impl boards QF-Player, targets player.png and player_edit.png).
##
## On the gold panel, the thing on show is the player: their name large, their face and the
## name changed in place, their seven counters as big ink tiles, and since when they have dug
## and how many gems they own. On the ink work beside it: the showcase (their best five stones,
## which the party sees too, each headed in its color; a press reads what it does), the mines
## (the one on show large, with its conquests by Birthstone; the rest as chips) and the recent
## runs (each a way back into that run's sheet).

const HomeParts = preload("res://view/home/home_parts.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const MineMap = preload("res://view/home/mine_map.gd")
const Roster = preload("res://view/home/roster.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")

## The recent runs a page holds (the work's column has room for four under its pager).
const RUNS_PAGE: int = 4
## The panel's rhythm (QF-Player), in the panel's own coordinates: the face and the name's button,
## the seven counters, the card of when and how many.
const WHO_AT := Vector2(26, 256)
const COUNTERS := Rect2(26, 356, 644, 394)
const SINCE := Rect2(26, 770, 644, 98)
## The work's (work coordinates): the showcase's head, its cards, the stone's line, and the two
## columns under them.
const SHOW_HEAD := Rect2(0, 22, 380, 70)
const SHOW_CARDS := Rect2(0, 104, 748, 236)
const READ := Rect2(0, 358, 748, 58)
const MINES := Rect2(0, 438, 344, 442)
const RUNS := Rect2(368, 438, 380, 442)
## The seven counters: [mark, record, words].
const COUNTS: Array = [["pick", "runs", "Expeditions"], ["lift", "extractions", "Extractions"], ["crown", "conquests", "Conquests"], ["skull", "falls", "Falls"],
	["flag", "commissions", "Commissions"], ["contract", "contracts", "Contracts"], ["calendar", "best_daily", "Best daily"]]

static func build(home: Control, content: VBoxContainer) -> void:
	if DeepUi.phone:
		load("res://view/phone/profile_phone.gd").build(home, content)
		return
	seen_best(home)
	fresh_page(home)
	var areas: Dictionary = home.areas(null)
	var panel: Control = areas.panel
	var work: Control = areas.work
	var player_name: String = str(home.profile.get("name", DeepProfile.DEFAULT_NAME))
	keep_name(home.panel_name(panel, player_name), areas.panel_box)
	var who := _place(panel, Rect2(WHO_AT, Vector2(644, 78)))
	home.region(who, "player_who", func(holder: Control) -> void: who_row(home, holder))
	_counters(home, _place(panel, COUNTERS))
	_since(home, _place(panel, SINCE))
	showcase(home, work, SHOW_HEAD, SHOW_CARDS, READ)
	var mines := _place(work, MINES)
	home.region(mines, "player_mines", func(holder: Control) -> void: mines_block(home, holder))
	_runs(home, _place(work, RUNS))

static func keep_name(big: Label, box: Rect2) -> void:
	## The big name kept to the panel: a name too long even at its least size is cut with an
	## ellipsis inside the panel (its whole self on a tooltip), not run on under the work.
	big.clip_text = true
	big.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	big.size = Vector2(box.size.x - (DeepUi.pt(6) if DeepUi.phone else 20.0), big.size.y)

static func seen_best(home: Control) -> void:
	## Looking is enough: the chip's pip for a new record goes once the page is opened.
	var records: Dictionary = home.profile.get("records", {})
	var best_score: int = int(records.get("best", {}).get("score", -1))
	if best_score > int(home.profile.get("best_seen", -1)):
		home.profile.best_seen = best_score
		home.call_deferred("touch")

static func _place(parent: Control, rect: Rect2) -> Control:
	## A box laid by hand at `rect` in its area.
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = rect.position
	box.size = rect.size
	box.custom_minimum_size = rect.size
	parent.add_child(box)
	return box

# --- the face and the name ---------------------------------------------------------------------

static func who_row(home: Control, holder: Control) -> void:
	## The player's face, and Change name; pressed, the name's editor in its place (player_edit):
	## NAME, the field, Save, and a cross that leaves it as it was. Enter saves, Escape leaves.
	var tone: Dictionary = DeepUi.family(home.tone())
	var phone: bool = DeepUi.phone
	var row := DeepUi.hbox(holder, int(DeepUi.pt(6)) if phone else 20)
	row.name = "Who"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	var player_name: String = str(home.profile.get("name", DeepProfile.DEFAULT_NAME))
	row.add_child(Face.new(player_name, DeepUi.pt(36) if phone else 78.0, tone.shadow))
	if not bool(home.get_meta("player_naming", false)):
		var rename: Button
		if phone:
			rename = DeepUi.quiet_button(row, "contract", "Name", func() -> void: start_naming(home), true, 13)
			rename.custom_minimum_size = Vector2(DeepUi.pt(84), DeepUi.pt(36))
		else:
			rename = DeepUi.menu_button(row, "contract", "Change name", func() -> void: start_naming(home))
			_ink_row(rename, tone.shadow)
			rename.custom_minimum_size.y = 56.0
		rename.name = "Rename"
		rename.tooltip_text = "The name other players see in your party."
		rename.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if phone:
			## Settings live here on the phone: the desk's gear has no place on the rail.
			var gear := DeepUi.quiet_button(row, "gear", "Settings", func() -> void: home.settings_requested.emit(), true, 12)
			gear.name = "Settings"
			gear.custom_minimum_size = Vector2(DeepUi.pt(44), DeepUi.pt(36))
			gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return
	var said := PanelContainer.new()
	said.add_theme_stylebox_override("panel", _slab(DeepUi.INK, 7.0, DeepUi.pt(8) if phone else 16.0))
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	said.custom_minimum_size.y = DeepUi.pt(36) if phone else 56.0
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(said)
	if not phone:
		var word := DeepUi.small_label(said, "Name", DeepUi.DIM)
		word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		said.visible = false
	var field := LineEdit.new()
	field.name = "NameField"
	field.max_length = DeepProfile.NAME_LIMIT
	field.text = player_name
	field.placeholder_text = DeepProfile.DEFAULT_NAME
	field.custom_minimum_size = Vector2(DeepUi.pt(80), DeepUi.pt(36)) if phone else Vector2(236, 56)
	field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if phone:
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.set_text_size(field, 15 if phone else 22)
	_paper_field(field)
	row.add_child(field)
	var save := DeepUi.quiet_button(row, "check", "Save", func() -> void: save_naming(home, field.text), true, 13 if phone else 17)
	save.name = "SaveName"
	save.add_theme_color_override("font_color", DeepUi.GO_HI)
	save.add_theme_color_override("font_hover_color", DeepUi.GO_HI)
	save.custom_minimum_size = Vector2(DeepUi.pt(52), DeepUi.pt(36)) if phone else Vector2(110, 56)
	save.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	save.disabled = player_name.strip_edges().is_empty()
	save.tooltip_text = "Save the name (Enter)"
	var cancel := DeepUi.quiet_button(row, "cross_out", "", func() -> void: stop_naming(home), true, 15)
	cancel.name = "CancelName"
	cancel.custom_minimum_size = Vector2(DeepUi.pt(32), DeepUi.pt(36)) if phone else Vector2(56, 56)
	cancel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cancel.tooltip_text = "Keep the name as it was (Esc)"
	DeepUi.voice(cancel, "ui_back")
	## What is typed outlives the page being drawn again under it (the party's lobby changing).
	field.text = str(home.get_meta("player_draft", player_name))
	save.disabled = field.text.strip_edges().is_empty()
	field.text_changed.connect(func(value: String) -> void:
		home.set_meta("player_draft", value)
		if is_instance_valid(save):
			save.disabled = value.strip_edges().is_empty())
	field.text_submitted.connect(func(value: String) -> void: save_naming(home, value))
	field.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
			if is_instance_valid(field):
				field.accept_event()
			stop_naming(home))
	## Bound to the field itself, so a page drawn again before it lands drops it quietly.
	field.grab_focus.call_deferred()
	field.select_all.call_deferred()

static func start_naming(home: Control) -> void:
	home.set_meta("player_naming", true)
	home.set_meta("player_draft", str(home.profile.get("name", DeepProfile.DEFAULT_NAME)))
	if not home.redraw(["player_who"]):
		home._render()

static func stop_naming(home: Control) -> void:
	home.set_meta("player_naming", false)
	if home.has_meta("player_draft"):
		home.remove_meta("player_draft")
	if not home.redraw(["player_who"]):
		home._render()

static func fresh_page(home: Control) -> void:
	## Opened anew (not drawn again in place): the name's editor is put away.
	if bool(home.get("_fresh")):
		home.set_meta("player_naming", false)
		if home.has_meta("player_draft"):
			home.remove_meta("player_draft")

static func save_naming(home: Control, value: String) -> void:
	## A blank name is not saved. The app saves it, tells the party and draws the workshop again
	## (through the menu, which is where it hears of names).
	var player_name: String = value.strip_edges().left(DeepProfile.NAME_LIMIT)
	if player_name.is_empty():
		return
	home.set_meta("player_naming", false)
	if home.has_meta("player_draft"):
		home.remove_meta("player_draft")
	DeepAudio.play("ui_confirm")
	var menu: Node = home.get_tree().get_first_node_in_group("game_menu") if home.is_inside_tree() else null
	if menu != null and menu.has_method("rename"):
		menu.call("rename", player_name)
		if is_instance_valid(home) and home.is_inside_tree() and str(home.profile.get("name", "")) == player_name:
			return
	home.profile.name = player_name
	home.profile_changed.emit()

static func _paper_field(field: LineEdit) -> void:
	## The name's field as player_edit.png draws it: paper, leaning ends, ink words leaning.
	var box := DeepUi.poster_box(DeepUi.PAPER, Color(0, 0, 0, 0), 0.0, 7.0, 0.0)
	box.content_margin_left = DeepUi.pt(8) if DeepUi.phone else 16.0
	box.content_margin_right = DeepUi.pt(6) if DeepUi.phone else 12.0
	field.add_theme_stylebox_override("normal", box)
	var lit: DeepUi.PosterBox = box.duplicate()
	lit.line = DeepUi.INK
	lit.line_width = 3.0
	field.add_theme_stylebox_override("focus", lit)
	field.add_theme_color_override("font_color", DeepUi.INK)
	field.add_theme_color_override("caret_color", DeepUi.INK)
	field.add_theme_color_override("font_placeholder_color", Color(DeepUi.INK, 0.45))
	field.add_theme_color_override("selection_color", Color(DeepUi.GOLD, 0.6))
	field.add_theme_color_override("font_selected_color", DeepUi.INK)
	field.add_theme_font_override("font", DeepUi.bold_font())

static func _slab(fill: Color, lean: float, pad: float) -> DeepUi.PosterBox:
	var box := DeepUi.poster_box(fill, Color(0, 0, 0, 0), 0.0, lean, 0.0)
	box.content_margin_left = pad
	box.content_margin_right = pad
	return box

static func _ink_row(b: Button, shade: Color) -> void:
	## The kit's sheet row worn on a color field: ink, a hard shadow of the field's shade.
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style: StyleBox = b.get_theme_stylebox(state)
		if style is DeepUi.PosterBox:
			var box: DeepUi.PosterBox = style.duplicate()
			box.fill = DeepUi.INK if state == "normal" else (DeepUi.SLATE_HI if state == "hover" else DeepUi.INK_DEEP)
			box.shadow = shade
			box.depth = 6.0
			b.add_theme_stylebox_override(state, box)

class Face extends Control:
	## The player's face on an ink plate with a hard shadow of the field's shade (QF-Player's av):
	## their Steam picture (64 pixels, never drawn larger than it can bear) or their initial.
	var shade: Color
	func _init(player_name: String, edge: float, shadow_tone: Color) -> void:
		shade = shadow_tone
		custom_minimum_size = Vector2(edge, edge)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var face := HomeParts.Avatar.new(player_name, minf(edge - 12.0, 72.0))
		face.position = Vector2((edge - face.custom_minimum_size.x) * 0.5, (edge - face.custom_minimum_size.y) * 0.5)
		add_child(face)
	func _draw() -> void:
		var lean: float = size.x * 0.12
		var depth: float = DeepUi.pt(4) if DeepUi.phone else 8.0
		var shape := func(at: Vector2) -> PackedVector2Array:
			return PackedVector2Array([at + Vector2(lean, 0), at + Vector2(size.x, 0), at + Vector2(size.x - lean, size.y), at + Vector2(0, size.y)])
		draw_colored_polygon(shape.call(Vector2(depth, depth)), shade)
		draw_colored_polygon(shape.call(Vector2.ZERO), DeepUi.INK)

# --- the counters, and since when --------------------------------------------------------------

static func _counters(home: Control, box: Control) -> void:
	## The seven counters as big ink tiles over the field's shade, four over three (QF-Player).
	var records: Dictionary = home.profile.get("records", {})
	var shade: Color = DeepUi.family(home.tone()).shadow
	var rows := DeepUi.vbox(box, 16)
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for line in [COUNTS.slice(0, 4), COUNTS.slice(4)]:
		var row := DeepUi.hbox(rows, 14)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for entry in line:
			var tile := counter(row, str(entry[0]), int(records.get(str(entry[1]), 0)), str(entry[2]), shade, 76, 13)
			tile.name = "Count_" + str(entry[1])
			_counter_tip(home, tile, str(entry[1]), records)
			home.enter(tile, 0.04 * float(COUNTS.find(entry)))

static func counter(parent: Node, glyph: String, value: int, words: String, shade: Color, size: int, label_size: int) -> PanelContainer:
	## One counter: its mark at the top, the number large and leaning (dim at nought, stepped
	## down to fit its tile), its name in small capitals under it.
	var tile := PanelContainer.new()
	var depth: float = DeepUi.pt(4) if DeepUi.phone else 9.0
	var style := DeepUi.poster_box(DeepUi.INK, shade, depth, DeepUi.pt(5) if DeepUi.phone else 9.0, 0.0)
	style.content_margin_left = DeepUi.pt(8) if DeepUi.phone else 22.0
	style.content_margin_right = DeepUi.pt(6) if DeepUi.phone else 16.0
	style.content_margin_top = DeepUi.pt(5) if DeepUi.phone else 20.0
	style.content_margin_bottom = DeepUi.pt(5) if DeepUi.phone else 18.0
	tile.add_theme_stylebox_override("panel", style)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(tile)
	var column := DeepUi.vbox(tile, 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark := DeepUi.icon(column, glyph, DeepUi.glyph_px(12) if DeepUi.phone else 26.0, DeepUi.GOLD_HI)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.spacer(column, false)
	var number := DeepUi.label(column, HomeParts.gold_words(value), size, DeepUi.PAPER if value > 0 else DeepUi.DIM)
	number.name = "Value"
	number.add_theme_font_override("font", DeepUi.bold_font())
	if not DeepUi.headless():
		number.material = DeepUi.lean_material()
	number.set_meta("fit_from", size)
	## No width of its own: the tiles of a row stay one width, and the number steps down instead.
	number.clip_text = true
	number.resized.connect(_fit_number.bind(number))
	var said := DeepUi.small_label(column, words, DeepUi.MUTED, Color(0, 0, 0, 0), label_size)
	said.name = "Words"
	said.clip_text = true
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	said.resized.connect(_fit_words.bind(said))
	return tile

static func _fit_words(said: Label) -> void:
	## A counter's name too wide for its tile in the spaced capitals (the smallest window's large
	## text) closes up to plain bold capitals rather than lose its end.
	if not is_instance_valid(said) or said.size.x < 8.0:
		return
	var px: int = said.get_theme_font_size("font_size")
	if DeepUi.bold_font().get_string_size(said.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + float(said.text.length()) * 2.0 > said.size.x:
		if said.get_theme_font("font") != DeepUi.bold_font():
			said.add_theme_font_override("font", DeepUi.bold_font())

static func _fit_number(number: Label) -> void:
	## A number too wide for its tile steps down until it fits (a thousand runs, a big daily).
	var room: float = number.size.x - 6.0 - float(number.get_meta(&"lean_room", 0.0))
	if room < 8.0:
		return
	var key: String = "%s|%d" % [number.text, int(room)]
	if str(number.get_meta("fitted", "")) == key:
		return
	number.set_meta("fitted", key)
	var font: Font = DeepUi.bold_font()
	var asked: int = int(number.get_meta("fit_from", 76))
	while asked > 15 and font.get_string_size(number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x > room:
		asked -= 2
	if int(number.get_meta(&"text_asked", -1)) != asked:
		DeepUi.set_text_size(number, asked)

static func _counter_tip(home: Control, tile: Control, record: String, records: Dictionary) -> void:
	## Two counters say more under the pointer or a held finger: the daily digs are counted
	## apart from the expeditions, and the best daily keeps each day's best.
	if record == "runs":
		var text: String = "Runs down the mines. The daily digs are counted apart, under Best daily (%d dug)." % int(records.get("dailies", 0))
		Tips.attach(tile, func() -> Control: return Plates.words("Expeditions", text))
	elif record == "best_daily":
		var bests: Array = records.get("daily_bests", []).duplicate()
		bests.reverse()
		var said: Array = ["%s dug. Your best score on each day's seam:" % DeepUi.plural(int(records.get("dailies", 0)), "daily dig")]
		for day in bests.slice(0, 10):
			said.append("%s: %d (%d gold)" % [str(day.get("date", "")), int(day.get("score", 0)), int(day.get("gold", 0))])
		var text: String = "\n".join(said) if not bests.is_empty() else "No daily digs yet."
		Tips.attach(tile, func() -> Control: return Plates.words("Best daily", text))

static func since_words(home: Control) -> Array:
	## [the first run's date or "Not yet", gems owned, gems known].
	var history: Array = home.profile.get("history", [])
	var since: String = str(history[0].get("date", "")) if not history.is_empty() else ""
	return [since if not since.is_empty() else "Not yet", home.profile.get("vault", {}).size(), DeepProfile.known_skills(home.profile).size()]

static func _since(home: Control, box: Control) -> void:
	## Since when, and how many gems of how many: an ink card with a hard shadow.
	var said: Array = since_words(home)
	var card := PanelContainer.new()
	var style := DeepUi.poster_box(DeepUi.INK, DeepUi.family(home.tone()).shadow, 12.0, 10.0, 0.0)
	style.content_margin_left = 30
	style.content_margin_right = 30
	card.add_theme_stylebox_override("panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := DeepUi.hbox(card, 30)
	row.name = "Since"
	_number_block(row, "Delving since", str(said[0]), "", str(said[0]) != "Not yet")
	var rule := ColorRect.new()
	rule.color = DeepUi.LINE
	rule.custom_minimum_size = Vector2(2, 44)
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(rule)
	_number_block(row, "Gems owned", str(said[1]), "of %d" % int(said[2]), true)
	home.enter(card, 0.3)

static func _number_block(row: Node, title: String, value: String, after: String, lit: bool) -> void:
	var column := DeepUi.vbox(row, 6)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.small_label(column, title, DeepUi.DIM)
	var line := DeepUi.hbox(column, 8)
	var number := DeepUi.label(line, value, 28, DeepUi.PAPER if lit else DeepUi.DIM)
	number.add_theme_font_override("font", DeepUi.bold_font())
	if not DeepUi.headless():
		number.material = DeepUi.lean_material()
	if not after.is_empty():
		var rest := DeepUi.label(line, after, 17, DeepUi.MUTED)
		rest.add_theme_font_override("font", DeepUi.semibold_font())
		rest.size_flags_vertical = Control.SIZE_SHRINK_END

# --- the showcase --------------------------------------------------------------------------------

static func picked_stone(home: Control, stones: Array) -> Dictionary:
	## The showcase's stone being read: the one pressed last, else the first.
	var id: String = str(home.get_meta("showcase_pick", ""))
	for stone in stones:
		if str(stone.get("id", "")) == id:
			return stone
	return stones[0] if not stones.is_empty() else {}

static func showcase(home: Control, work: Control, head_rect: Rect2, cards_rect: Rect2, read_rect: Rect2) -> void:
	## Five kept stones (the starred ones first, then the best by grade: what the party sees), each
	## a card headed in its own color; a press on one reads what it does on the line under them.
	if head_rect.has_area():
		var head := DeepUi.vbox(_place(work, head_rect), 8)
		head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		DeepUi.small_label(head, "Showcase", DeepUi.DIM)
		var line := DeepUi.wrap(head, "Your starred stones first, then your best by grade. The party sees them too.", 15, DeepUi.MUTED)
		line.add_theme_font_override("font", DeepUi.semibold_font())
	var stones: Array = DeepProfile.showcase(home.profile)
	var cards_box := _place(work, cards_rect)
	var read_box := _place(work, read_rect)
	if stones.is_empty():
		var card := DeepUi.plate(cards_box, null, 24.0, 8.0, DeepUi.SLATE)
		card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.offset_right = -10
		card.offset_bottom = -10
		var column := DeepUi.vbox(card, 12)
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		DeepUi.icon(column, "gem", 48, DeepUi.DIM).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		DeepUi.label(column, "Keep a stone to start the showcase.", 18, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", DeepUi.semibold_font())
		DeepUi.label(column, "Stones come home from the mines and the Market; the Vault keeps them.", 15, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		var go := DeepUi.quiet_button(column, "gem", "To the Vault", func() -> void: home.open("vault"))
		go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		home.enter(card, 0.1)
		return
	var row := DeepUi.hbox(cards_box, DeepUi.pt(6) if DeepUi.phone else 10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_right = -(DeepUi.pt(4) if DeepUi.phone else 8.0)
	row.offset_bottom = -(DeepUi.pt(4) if DeepUi.phone else 8.0)
	var reader := Reader.new()
	read_box.add_child(reader)
	reader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cards: Array = []
	var shown: Dictionary = picked_stone(home, stones)
	for index in range(stones.size()):
		var stone: Dictionary = stones[index]
		var card := ShowcaseCard.new()
		card.name = "Showcase_%d" % index
		row.add_child(card)
		card.setup(stone, str(stone.get("id", "")) == str(shown.get("id", "")))
		cards.append(card)
		card.pressed.connect(func() -> void:
			home.set_meta("showcase_pick", str(stone.get("id", "")))
			for other in cards:
				(other as ShowcaseCard).set_picked(other == card)
			reader.read(stone))
		card.mouse_entered.connect(func() -> void: home.hover_stone(card, stone, {}))
		## Its grade, part by part, under the pointer or a held finger: why a heavy Perfect Clear
		## stone can sit under a lighter Included one. A right-click opens its close look.
		Tips.attach(card, func() -> Control: return Plates.grade(stone), {"tone": DeepUi.tier_color(str(DeepStone.grade(stone).tier)), "below": true})
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
				card.accept_event()
				load("res://view/inspect/inspector.gd").call("stone", stone, {"profile": home.profile}))
		home.enter(card, 0.05 + 0.04 * index)
	reader.read(shown)

class ShowcaseCard extends Button:
	## A showcase stone (QF-Player's shc): a slate card leaning, headed in its gem's color with its
	## name, the stone, its grade and weight, its cut and clarity. Its face lifts under the
	## pointer and sinks under a press; the one being read wears its color's light round it.
	var stone: Dictionary = {}
	var family: Dictionary = {}
	var picked: bool = false
	var _face: VBoxContainer
	var _name: Label
	const HEAD: float = 44.0

	func setup(shown: Dictionary, is_picked: bool) -> void:
		stone = shown
		family = DeepUi.family(DeepStone.color(stone))
		text = DeepUi.skill_name(stone)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeepUi.set_text_size(self, 13)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(key, Color(0, 0, 0, 0))
		var head: float = DeepUi.pt(22) if DeepUi.phone else HEAD
		_face = VBoxContainer.new()
		_face.name = "Face"
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.add_theme_constant_override("separation", int(DeepUi.pt(2)) if DeepUi.phone else 4)
		add_child(_face)
		var top := Control.new()
		top.custom_minimum_size.y = head
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.add_child(top)
		_name = DeepUi.label(top, text, 28, family.ink)
		_name.name = "Name"
		_name.add_theme_font_override("font", DeepUi.display_font())
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if not DeepUi.headless():
			_name.material = DeepUi.lean_material()
		var picture := DeepUi.center(_face)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var edge: float = DeepUi.pt(46) if DeepUi.phone else 104.0
		picture.custom_minimum_size.y = edge + (DeepUi.pt(4) if DeepUi.phone else 8.0)
		StoneCard.picture(picture, stone, edge)
		var grade: Dictionary = DeepStone.grade(stone)
		var size: int = 11 if DeepUi.phone else 16
		var line := DeepUi.hbox(_face, int(DeepUi.pt(4)) if DeepUi.phone else 8)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		var tier := DeepUi.label(line, "%s %d" % [str(DeepStone.TIER_NAMES.get(str(grade.tier), grade.tier)), int(grade.score)], size, DeepUi.tier_color(str(grade.tier)))
		tier.add_theme_font_override("font", DeepUi.bold_font())
		var weight := DeepUi.label(line, "%d ct" % int(stone.get("carat", 1)), size, DeepUi.PAPER)
		weight.add_theme_font_override("font", DeepUi.bold_font())
		var cut := DeepUi.label(_face, "%s · %s" % [DeepContent.cut_name(int(stone.get("cut", 0))), DeepContent.clarity_name(int(stone.get("clarity", 0)))], 11 if DeepUi.phone else 14, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		cut.add_theme_font_override("font", DeepUi.semibold_font())
		cut.clip_text = true
		cut.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cut.tooltip_text = cut.text
		cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_picked(is_picked)
		resized.connect(_lay)
		draw.connect(_lay)
		mouse_entered.connect(func() -> void: DeepAudio.play("ui_hover", {"volume": 0.45, "gap": 0.07}))
		pressed.connect(func() -> void: DeepAudio.play("ui_tap"))

	func set_picked(on: bool) -> void:
		picked = on
		var lean: float = DeepUi.pt(4) if DeepUi.phone else 7.0
		var depth: float = DeepUi.pt(4) if DeepUi.phone else 7.0
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var box := DeepUi.poster_box(DeepUi.SLATE_HI if on else DeepUi.SLATE, family.shadow, depth, lean, 0.0)
			match state:
				"hover":
					box.fill = DeepUi.SLATE_HI
					box.face = Vector2(-3, -3)
				"pressed", "hover_pressed":
					box.face = Vector2(depth, depth) * 0.7
				"focus":
					box = DeepUi.focus_box(lean, 5.0)
			if on and state != "focus":
				box.line = family.hi
				box.line_width = 3.0
			add_theme_stylebox_override(state, box)
		queue_redraw()

	func _shift() -> Vector2:
		var mode: int = get_draw_mode()
		if mode == BaseButton.DRAW_HOVER:
			return Vector2(-3, -3)
		if mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED:
			return Vector2(DeepUi.pt(4) if DeepUi.phone else 7.0, DeepUi.pt(4) if DeepUi.phone else 7.0) * 0.7
		return Vector2.ZERO

	func _lay() -> void:
		## The face (the head's name, the stone, the lines) rides the card's face.
		if _face == null:
			return
		var at: Vector2 = _shift()
		var pad: float = DeepUi.pt(4) if DeepUi.phone else 8.0
		if _face.position != at or _face.size.x != size.x:
			_face.position = at
			_face.size = Vector2(size.x, _face.get_combined_minimum_size().y)
		var head: float = DeepUi.pt(22) if DeepUi.phone else HEAD
		_name.position = Vector2(pad + (DeepUi.pt(4) if DeepUi.phone else 10.0), 0)
		_name.size = Vector2(size.x - pad * 2.0 - (DeepUi.pt(6) if DeepUi.phone else 14.0), head)
		_fit()

	func _fit() -> void:
		## The name steps down to fit the head (28 to 15 at the desk), then is cut.
		var room: float = _name.size.x
		if room < 8.0:
			return
		var key: String = "%d" % int(room)
		if str(_name.get_meta("fitted", "")) == key:
			return
		_name.set_meta("fitted", key)
		var face: Font = DeepUi.display_font()
		var asked: int = 28 if not DeepUi.phone else 15
		var least: int = 15 if not DeepUi.phone else 11
		while asked > least and face.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x > room:
			asked -= 1
		DeepUi.set_text_size(_name, asked)
		if face.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x > room:
			_name.tooltip_text = _name.text
			_name.mouse_filter = Control.MOUSE_FILTER_PASS

	func _get_minimum_size() -> Vector2:
		return Vector2(0, _face.get_combined_minimum_size().y + (DeepUi.pt(4) if DeepUi.phone else 10.0)) if _face != null else Vector2.ZERO

	func _draw() -> void:
		## The head band in the gem's color with its dots, cut to the card's leaning ends.
		var at: Vector2 = _shift()
		var lean: float = DeepUi.pt(4) if DeepUi.phone else 7.0
		var head: float = DeepUi.pt(22) if DeepUi.phone else HEAD
		var drop: float = lean * head / maxf(size.y, 1.0)
		var points := PackedVector2Array([at + Vector2(lean, 0), at + Vector2(size.x, 0), at + Vector2(size.x - drop, head), at + Vector2(lean - drop, head)])
		draw_colored_polygon(points, family.field)
		var uvs := PackedVector2Array()
		for point in points:
			uvs.append(point / DeepUi.DOT_CELL)
		draw_polygon(points, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, DeepUi.poster_dots())

class Reader extends PanelContainer:
	## The line under the showcase (QF-Player's read): "Click a stone", then the stone's mark in
	## its color, its name, and what it does.
	var _row: HBoxContainer
	var _key: Control
	var _named: Label
	var _does: RichTextLabel
	func _init() -> void:
		name = "StoneLine"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, DeepUi.pt(4) if DeepUi.phone else 8.0, 0.0)
		style.content_margin_left = DeepUi.pt(10) if DeepUi.phone else 20.0
		style.content_margin_right = DeepUi.pt(10) if DeepUi.phone else 20.0
		style.content_margin_top = DeepUi.pt(3) if DeepUi.phone else 6.0
		style.content_margin_bottom = DeepUi.pt(3) if DeepUi.phone else 6.0
		add_theme_stylebox_override("panel", style)
		_row = DeepUi.hbox(self, int(DeepUi.pt(8)) if DeepUi.phone else 14)
		var tag := DeepUi.small_label(_row, DeepUi.phone_words("Click a stone"), DeepUi.DIM)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.custom_minimum_size.x = DeepUi.pt(74) if DeepUi.phone else 128.0
		_key = Diamond.new()
		_key.custom_minimum_size = Vector2(DeepUi.pt(9), DeepUi.pt(9)) if DeepUi.phone else Vector2(16, 16)
		_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_row.add_child(_key)
		_named = DeepUi.label(_row, "", 12 if DeepUi.phone else 16, DeepUi.PAPER)
		_named.add_theme_font_override("font", DeepUi.bold_font())
		_named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var room := VBoxContainer.new()
		room.alignment = BoxContainer.ALIGNMENT_CENTER
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		room.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.add_child(room)
		_does = RichTextLabel.new()
		room.add_child(_does)
	func read(stone: Dictionary) -> void:
		if stone.is_empty():
			return
		var family: Dictionary = DeepUi.family(DeepStone.color(stone))
		(_key as Diamond).tone = family.field
		_key.queue_redraw()
		_named.text = DeepUi.skill_name(stone)
		_named.add_theme_color_override("font_color", family.hl)
		var room: Node = _does.get_parent()
		_does.queue_free()
		_does = DeepUi.effect_text(room, DeepStone.text(stone), 12 if DeepUi.phone else 15, DeepUi.PAPER, false, 0.0)
		_does.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_does.custom_minimum_size.x = DeepUi.pt(120) if DeepUi.phone else 300.0

class Diamond extends Control:
	var tone: Color = Color.WHITE
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), tone)

# --- conquests, by Birthstone ---------------------------------------------------------------------
##
## A mine's final boss is beaten by a delver wearing one of their three Birthstones, and the
## ledger keeps it by stone (`DeepProfile.stone_conquests`). The mine on show ends in a small
## column for every delver met: three cut marks, one a stone, lit in the stone's own color once
## it has won there. The delvers' faces head the columns.

## A mark's edge, the gap between a delver's three, and the gap between delvers.
const MARK: float = 10.0
const MARK_GAP: float = 3.0
const MARK_SPACE: int = 8

static func marks_width(edge: float = MARK) -> float:
	return edge * 3.0 + MARK_GAP * 2.0

class StoneMarks extends Control:
	## One delver's Birthstones against one mine: [tint, won] for each.
	var marks: Array = []
	var edge: float = 10.0
	func _init(profile: Dictionary, character_key: String, mine_key: String, mark_edge: float) -> void:
		edge = mark_edge
		var said: Array = []
		for key in DeepContent.birthstone_keys(character_key):
			var stone: Dictionary = DeepStone.birthstone(character_key, str(key))
			var won: bool = DeepProfile.stone_conquests(profile, character_key, str(key)).has(mine_key)
			marks.append([load("res://view/gems/gem_mesh.gd").tint(stone), won])
			said.append("%s: %s" % [str(stone.get("name", "")), "beaten" if won else "not yet"])
		custom_minimum_size = Vector2(edge * 3.0 + MARK_GAP * 2.0, edge)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = "%s in %s, by the Birthstone worn\n%s" % [str(DeepContent.character(character_key).get("name", character_key)), DeepContent.mine_name(mine_key), "\n".join(said)]
	func lit_count() -> int:
		return marks.filter(func(m: Array) -> bool: return bool(m[1])).size()
	func _draw() -> void:
		var half: float = edge * 0.5
		for index in range(marks.size()):
			var centre := Vector2(half + (edge + MARK_GAP) * float(index), size.y * 0.5)
			var cut := PackedVector2Array([centre + Vector2(0, -half), centre + Vector2(half, 0), centre + Vector2(0, half), centre + Vector2(-half, 0)])
			var tint: Color = marks[index][0]
			if bool(marks[index][1]):
				draw_colored_polygon(cut, tint.lightened(0.15))
				cut.append(cut[0])
				draw_polyline(cut, tint.lightened(0.55), 1.5, true)
			else:
				## An empty setting: the outline alone, dim.
				cut.append(cut[0])
				draw_polyline(cut, Color(DeepUi.LINE_HI, 0.75), 1.0, true)

static func stone_heads(row: Node, met: Array, face: float, edge: float = MARK) -> void:
	## The faces over the columns, each as wide as a delver's three marks.
	var cells := DeepUi.hbox(row, MARK_SPACE)
	cells.name = "StoneHeads"
	for key in met:
		var cell := DeepUi.center(cells)
		cell.custom_minimum_size.x = marks_width(edge)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.tooltip_text = "%s: the final bosses beaten, one mark a Birthstone, lit once it has won." % DeepContent.character_title(str(key))
		var plate := Roster.Portrait.new(str(key), Vector2(face, face))
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(plate)

static func stone_marks(row: Node, profile: Dictionary, met: Array, mine_key: String, edge: float = MARK) -> void:
	## The columns on a mine; an endless mine has no bottom to beat, and keeps their room.
	var cells := DeepUi.hbox(row, MARK_SPACE)
	cells.name = "StoneMarks"
	cells.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for key in met:
		if DeepContent.is_endless(mine_key):
			DeepUi.gap(cells, marks_width(edge)).mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			cells.add_child(StoneMarks.new(profile, str(key), mine_key, edge))

# --- the mines -----------------------------------------------------------------------------------

static func shown_mine(home: Control) -> String:
	## The mine on show: the one pressed last, else the one set to go down, else the first open.
	var records: Dictionary = home.profile.get("mines", {})
	var open: Array = DeepContent.mines_in_order().filter(func(k: Variant) -> bool: return bool(records.get(str(k), {}).get("unlocked", false)))
	for key in [str(home.get_meta("player_mine", "")), str(home.call("chosen_mine"))]:
		if open.has(key):
			return key
	return str(open[0]) if not open.is_empty() else DeepContent.starter_mine()

static func opened_by(mine_key: String) -> String:
	## The mine whose bottom opens this one, by name ("" for none).
	for key in DeepContent.mines_in_order():
		if str(DeepContent.mine(str(key)).get("next", "")) == mine_key:
			return DeepContent.mine_name(str(key))
	return ""

static func mines_block(home: Control, holder: Control) -> void:
	## The mine on show large (its numeral and name in its own color, how deep, its crowns, its
	## runs, a mark a depth, and its conquests by Birthstone), then the rest as chips: an open one
	## shows itself on a press; a sealed one says what opens it.
	var phone: bool = DeepUi.phone
	var column := DeepUi.vbox(holder, int(DeepUi.pt(5)) if phone else 12)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not phone:
		var head := DeepUi.hbox(column, 8)
		head.custom_minimum_size.y = 30
		DeepUi.small_label(head, "Mines", DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var key: String = shown_mine(home)
	mine_card(home, column, key)
	var others: Array = DeepContent.mines_in_order().filter(func(k: Variant) -> bool: return str(k) != key)
	var records: Dictionary = home.profile.get("mines", {})
	var sealed_all: bool = others.all(func(k: Variant) -> bool: return not bool(records.get(str(k), {}).get("unlocked", false)))
	DeepUi.small_label(column, "Not reached yet" if sealed_all else "Other mines", DeepUi.DIM).custom_minimum_size.y = DeepUi.pt(12) if phone else 22.0
	var grid := GridContainer.new()
	grid.name = "MineChips"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", int(DeepUi.pt(6)) if phone else 8)
	grid.add_theme_constant_override("v_separation", int(DeepUi.pt(5)) if phone else 6)
	column.add_child(grid)
	for other in others:
		_mine_chip(home, grid, str(other))
	home.enter(column, 0.2)

static func mine_card(home: Control, parent: Node, key: String) -> void:
	var phone: bool = DeepUi.phone
	var record: Dictionary = home.profile.get("mines", {}).get(key, {})
	var mine: Dictionary = DeepContent.mine(key)
	var family: Dictionary = DeepUi.family(Plates.mine_tone(key))
	var card := PanelContainer.new()
	card.name = "MineCard"
	var style := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, DeepUi.pt(4) if phone else 8.0, 0.0)
	style.content_margin_left = DeepUi.pt(12) if phone else 22.0
	style.content_margin_right = DeepUi.pt(10) if phone else 20.0
	style.content_margin_top = DeepUi.pt(7) if phone else 16.0
	style.content_margin_bottom = DeepUi.pt(7) if phone else 18.0
	card.add_theme_stylebox_override("panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.tooltip_text = str(mine.get("description", mine.get("blurb", "")))
	parent.add_child(card)
	var box := DeepUi.vbox(card, int(DeepUi.pt(5)) if phone else 12)
	var head := DeepUi.hbox(box, int(DeepUi.pt(8)) if phone else 14)
	var numeral := DeepUi.label(head, MineMap.numeral(key), 18 if phone else 30, family.field)
	numeral.add_theme_font_override("font", DeepUi.display_font())
	numeral.size_flags_vertical = Control.SIZE_SHRINK_END
	var named := DeepUi.label(head, DeepContent.mine_name(key), 22 if phone else 40, family.hl)
	named.name = "MineName"
	named.add_theme_font_override("font", DeepUi.display_font())
	DeepUi.name_look(named, 22 if phone else 40, family.shadow)
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var bottom: int = DeepContent.mine_bottom(key)
	var deepest: int = int(record.get("deepest", 0))
	var crowns: int = mine.get("warden_depths", []).size() + 1
	var beaten: int = record.get("wardens", []).size()
	var stats := DeepUi.hbox(box, int(DeepUi.pt(8)) if phone else 14)
	stats.name = "MineStats"
	var size: int = 12 if phone else 15
	_stat_words(stats, "deepest", "%d of %d" % [deepest, bottom] if bottom > 0 else str(deepest), "", size).tooltip_text = "The deepest you have reached here."
	var crown_row := DeepUi.hbox(stats, 3)
	crown_row.mouse_filter = Control.MOUSE_FILTER_PASS
	crown_row.tooltip_text = "Wardens and the final boss beaten." if bottom > 0 else "Wardens beaten (the Rift has no bottom)."
	if bottom > 0:
		for i in range(crowns):
			DeepUi.icon(crown_row, "crown", DeepUi.glyph_px(size, 2), DeepUi.GOLD_HI if i < mini(beaten, crowns) else DeepUi.LINE_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.gap(crown_row, 3)
		_bold(crown_row, "%d of %d" % [mini(beaten, crowns), crowns], size, DeepUi.PAPER)
	else:
		DeepUi.icon(crown_row, "crown", DeepUi.glyph_px(size, 2), DeepUi.GOLD_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bold(crown_row, str(beaten), size, DeepUi.PAPER)
	_stat_words(stats, "", str(int(record.get("runs", 0))), " run" if int(record.get("runs", 0)) == 1 else " runs", size).tooltip_text = "Runs down this mine."
	## A mark a depth, lit as far as the player has been (the Rift: one long bar against 64).
	var marks := DepthMarks.new()
	marks.name = "DepthMarks"
	marks.count = bottom if bottom > 0 else 0
	marks.reached = deepest
	marks.tone = family.field
	marks.custom_minimum_size.y = DeepUi.pt(6) if phone else 12.0
	box.add_child(marks)
	## The conquests, by Birthstone: a column a delver met, their face over it.
	var met: Array = DeepProfile.unlocked_characters(home.profile)
	if bottom > 0:
		var faces := DeepUi.vbox(box, int(DeepUi.pt(2)) if phone else 4)
		faces.name = "Conquests"
		stone_heads(faces, met, DeepUi.pt(13) if phone else 22.0, DeepUi.pt(6) if phone else MARK)
		stone_marks(faces, home.profile, met, key, DeepUi.pt(6) if phone else MARK)
	else:
		DeepUi.label(box, "No bottom to beat: as deep as you dare.", 11 if phone else 14, DeepUi.DIM)

static func _stat_words(row: Node, before: String, value: String, after: String, size: int) -> HBoxContainer:
	var words := DeepUi.hbox(row, 4)
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	if not before.is_empty():
		var lead := DeepUi.label(words, before, size, DeepUi.MUTED)
		lead.add_theme_font_override("font", DeepUi.semibold_font())
	_bold(words, value, size, DeepUi.PAPER)
	if not after.is_empty():
		var rest := DeepUi.label(words, after.strip_edges(), size, DeepUi.MUTED)
		rest.add_theme_font_override("font", DeepUi.semibold_font())
	return words

static func _bold(row: Node, text: String, size: int, tone: Color) -> Label:
	var said := DeepUi.label(row, text, size, tone)
	said.add_theme_font_override("font", DeepUi.bold_font())
	return said

class DepthMarks extends Control:
	## A leaning mark a depth down to the bottom, gold as far as the player has been.
	var count: int = 16
	var reached: int = 0
	var tone: Color = Color.WHITE
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var h: float = size.y
		var lean: float = h * 0.25
		if count <= 0:
			var share: float = clampf(float(reached) / 64.0, 0.0, 1.0)
			draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(size.x, 0), Vector2(size.x - lean, h), Vector2(0, h)]), DeepUi.SLATE_HI)
			var w: float = maxf(lean * 2.0, size.x * share)
			draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(w, 0), Vector2(w - lean, h), Vector2(0, h)]), DeepUi.GOLD)
			return
		var gap: float = 4.0 if size.x / float(count) > 10.0 else 2.0
		var each: float = (size.x - gap * float(count - 1)) / float(count)
		for i in range(count):
			var x: float = float(i) * (each + gap)
			draw_colored_polygon(PackedVector2Array([Vector2(x + lean, 0), Vector2(x + each, 0), Vector2(x + each - lean, h), Vector2(x, h)]), DeepUi.GOLD if i < reached else DeepUi.SLATE_HI)

static func _mine_chip(home: Control, grid: GridContainer, key: String) -> void:
	## Another mine: open, its numeral in its color and its name, pressed to show it (a thin bar
	## of how deep along its foot); sealed, dim behind a lock, saying what opens it.
	var phone: bool = DeepUi.phone
	var record: Dictionary = home.profile.get("mines", {}).get(key, {})
	var open: bool = bool(record.get("unlocked", false))
	var family: Dictionary = DeepUi.family(Plates.mine_tone(key))
	var chip := Button.new()
	chip.name = "Mine_" + key
	chip.text = DeepContent.mine_name(key)
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.custom_minimum_size = Vector2(0, DeepUi.pt(30) if phone else 38.0)
	chip.focus_mode = Control.FOCUS_ALL if open else Control.FOCUS_NONE
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if open else Control.CURSOR_ARROW
	DeepUi.set_text_size(chip, 12 if phone else 15)
	for name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		chip.add_theme_color_override(name, Color(0, 0, 0, 0))
	var lean: float = DeepUi.pt(3) if phone else 6.0
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fill: Color = DeepUi.SLATE if open else DeepUi.SLATE_LO
		if open and state in ["hover", "pressed", "hover_pressed"]:
			fill = DeepUi.SLATE_HI
		chip.add_theme_stylebox_override(state, DeepUi.poster_box(fill, Color(0, 0, 0, 0), 0.0, lean, 0.0))
	chip.add_theme_stylebox_override("focus", DeepUi.focus_box(lean, 3.0))
	grid.add_child(chip)
	var row := DeepUi.hbox(chip, int(DeepUi.pt(5)) if phone else 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = DeepUi.pt(8) if phone else 12.0
	row.offset_right = -(DeepUi.pt(4) if phone else 6.0)
	var size: int = 12 if phone else 15
	if not open:
		DeepUi.icon(row, "lock", DeepUi.glyph_px(size, -1), DeepUi.DIM).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var numeral := _bold(row, MineMap.numeral(key), size, family.field if open else DeepUi.DIM)
	numeral.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var named := DeepUi.label(row, DeepContent.mine_name(key), size, DeepUi.PAPER if open else DeepUi.DIM)
	named.add_theme_font_override("font", DeepUi.semibold_font())
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if open:
		var bottom: int = DeepContent.mine_bottom(key)
		var deepest: int = int(record.get("deepest", 0))
		chip.tooltip_text = "%s: deepest %s. Show it." % [DeepContent.mine_name(key), ("%d of %d" % [deepest, bottom]) if bottom > 0 else str(deepest)]
		var bar := ColorRect.new()
		bar.color = family.field
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(bar)
		var share: float = clampf(float(deepest) / float(bottom if bottom > 0 else 64), 0.0, 1.0)
		chip.resized.connect(func() -> void:
			bar.position = Vector2(lean + 2.0, chip.size.y - 3.0)
			bar.size = Vector2(maxf(2.0, (chip.size.x - lean * 2.0 - 4.0) * share), 3.0))
		chip.pressed.connect(func() -> void:
			DeepAudio.play("ui_tap")
			home.set_meta("player_mine", key)
			if not home.redraw(["player_mines"]):
				home._render())
	else:
		chip.tooltip_text = MineMap.sealed_hint(key)
		## A press says why in place, as a sealed stop on Descend does: it said nothing, and only a
		## hover told (verify-a, November 30, 2026).
		chip.mouse_default_cursor_shape = Control.CURSOR_ARROW
		var why: String = chip.tooltip_text
		chip.pressed.connect(func() -> void: home.refuse_at(chip, why))

# --- the recent runs -----------------------------------------------------------------------------

static func outcome_word(run: Dictionary) -> String:
	if bool(run.get("daily", false)):
		return "Daily dig"
	if HomeParts.gave_up(run):
		return "Abandoned"
	return {"fallen": "Fallen", "conquered": "Conquered", "extracted": "Extracted"}.get(str(run.get("outcome", "")), str(run.get("outcome", "")).capitalize())

static func outcome_tone(run: Dictionary) -> Color:
	if bool(run.get("daily", false)):
		return DeepUi.INFO
	return {"fallen": DeepUi.DANGER, "conquered": DeepUi.GOLD_HI, "extracted": DeepUi.GO_HI}.get(str(run.get("outcome", "")), DeepUi.PAPER)

static func run_meta(run: Dictionary) -> String:
	## "The Quarry · depth 12 · 5 stones"; a daily's score in place of its stones.
	var daily: bool = bool(run.get("daily", false))
	var where: String = DeepContent.mine_name(str(run.get("deepest_mine", run.get("mine", ""))) if daily else str(run.get("mine", "")))
	var tail: String = ("score %s" % HomeParts.gold_words(int(run.get("score", 0)))) if daily else DeepUi.plural(int(run.get("stones", 0)), "stone")
	return "%s · depth %d · %s" % [where, int(run.get("depth", 0)), tail]

static func _runs(home: Control, holder: Control) -> void:
	## Newest first, four a page under the pager; each a way back into that run's sheet.
	var column := DeepUi.vbox(holder, 8)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var head := DeepUi.hbox(column, 8)
	head.custom_minimum_size.y = 30
	DeepUi.small_label(head, "Recent runs", DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.spacer(head)
	var history: Array = home.profile.get("history", []).duplicate()
	history.reverse()
	if history.is_empty():
		var card := DeepUi.plate(column, null, 20.0, 8.0, DeepUi.SLATE)
		var box := DeepUi.vbox(card, 6)
		DeepUi.label(box, "No runs yet.", 18, DeepUi.PAPER).add_theme_font_override("font", DeepUi.semibold_font())
		DeepUi.wrap(box, "Every expedition and daily dig is kept here: how it ended, how deep, what it brought home, and its seed to dig again.", 15, DeepUi.MUTED)
		home.enter(card, 0.25)
		return
	var shown: int = 0
	for run in home.paged(head, "ledger", history, RUNS_PAGE):
		var row := run_row(home, column, run, false)
		home.enter(row, 0.25 + 0.04 * shown)
		shown += 1

static func run_row(home: Control, parent: Node, run: Dictionary, compact: bool) -> Button:
	## One run (QF-Player's run): a slate slab, a key of its outcome's color, the outcome large,
	## its date, where and how deep and what it brought, who dug it (and in which Birthstone),
	## how it ended. A press (a tap) opens its sheet, with its seed.
	var phone: bool = DeepUi.phone
	var tone: Color = outcome_tone(run)
	var b := Button.new()
	b.name = "Run"
	b.text = outcome_word(run)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = "Open this run: how it ended, its tally, and its seed."
	DeepUi.set_text_size(b, 13)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(key, Color(0, 0, 0, 0))
	var lean: float = DeepUi.pt(4) if phone else 7.0
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, DeepUi.poster_box(DeepUi.SLATE if state == "normal" else DeepUi.SLATE_HI, Color(0, 0, 0, 0), 0.0, lean, 0.0))
	b.add_theme_stylebox_override("focus", DeepUi.focus_box(lean, 3.0))
	b.custom_minimum_size.y = (DeepUi.pt(44) if compact else DeepUi.pt(60)) if phone else 80.0
	parent.add_child(b)
	var key_bar := ColorRect.new()
	key_bar.color = tone
	key_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(key_bar)
	var lines := DeepUi.vbox(b, int(DeepUi.pt(1)) if phone else 2)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.offset_left = DeepUi.pt(12) if phone else 28.0
	lines.offset_right = -(DeepUi.pt(20) if phone else 42.0)
	var top := DeepUi.hbox(lines, 8)
	var word := DeepUi.label(top, outcome_word(run), 15 if phone else 26, DeepUi.DANGER if str(run.get("outcome", "")) == "fallen" and not bool(run.get("daily", false)) else DeepUi.PAPER)
	word.add_theme_font_override("font", DeepUi.display_font())
	if not DeepUi.headless():
		word.material = DeepUi.lean_material()
	word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var date := DeepUi.label(top, str(run.get("date", "")), 11 if phone else 15, DeepUi.MUTED)
	date.add_theme_font_override("font", DeepUi.semibold_font())
	date.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var meta := DeepUi.label(lines, run_meta(run), 11 if phone else 15, DeepUi.MUTED)
	meta.name = "RunWhere"
	meta.add_theme_font_override("font", DeepUi.semibold_font())
	meta.clip_text = true
	meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var character: String = str(run.get("character", ""))
	var cause: String = str(run.get("cause", ""))
	var who_line: HBoxContainer = null
	if not DeepContent.character(character).is_empty() or not cause.is_empty():
		who_line = DeepUi.hbox(lines if not compact else top, int(DeepUi.pt(4)) if phone else 6)
		if compact:
			top.move_child(who_line, 1)
	if not DeepContent.character(character).is_empty():
		## Who dug it, and in which Birthstone when it was not their first: "Ardor · Rampart".
		var stone: Dictionary = Roster.record_stone(run)
		var edge: float = DeepUi.pt(12) if phone else 18.0
		who_line.add_child(Roster.Portrait.new(character, Vector2(edge, edge), false, false, false, stone))
		var who := DeepUi.label(who_line, Roster.named(character, stone, false), 11 if phone else 13, DeepUi.MUTED if Roster.is_first(character, stone) else Roster.stone_tone(stone))
		who.name = "DugAs"
		who.add_theme_font_override("font", DeepUi.semibold_font())
		who.mouse_filter = Control.MOUSE_FILTER_PASS
		who.tooltip_text = DeepContent.character_title(character) if Roster.is_first(character, stone) else "%s, wearing %s" % [DeepContent.character_title(character), str(stone.get("name", ""))]
	if not cause.is_empty() and not compact:
		var why := DeepUi.label(who_line, ("· " if who_line.get_child_count() > 0 else "") + cause, 11 if phone else 13, DeepUi.DIM)
		why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		why.clip_text = true
		why.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var chevron := DeepUi.icon(b, "next", DeepUi.glyph_px(12) if phone else 18.0, DeepUi.DIM)
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.resized.connect(func() -> void:
		key_bar.position = Vector2(DeepUi.pt(5) if phone else 10.0, b.size.y * 0.5 - (DeepUi.pt(14) if phone else 22.0))
		key_bar.size = Vector2(DeepUi.pt(2) if phone else 4.0, DeepUi.pt(28) if phone else 44.0)
		var c: float = chevron.custom_minimum_size.x
		chevron.position = Vector2(b.size.x - c - (DeepUi.pt(6) if phone else 16.0), (b.size.y - c) * 0.5)
		chevron.size = Vector2(c, c))
	b.mouse_entered.connect(func() -> void: chevron.modulate = DeepUi.PAPER)
	b.mouse_exited.connect(func() -> void: chevron.modulate = DeepUi.DIM)
	b.pressed.connect(func() -> void:
		if phone and load("res://view/ui/swipe.gd").flicked():
			return
		open_run(home, run))
	return b

static func open_run(home: Control, run: Dictionary) -> void:
	## A ledger row is a way into that run (K5): its sheet, with its seed to dig again.
	DeepAudio.play("ui_open", {"volume": 0.6})
	var dig: Callable = (func() -> void: home.dig_seed(run)) if int(run.get("seed", 0)) != 0 else Callable()
	load("res://view/inspect/inspector.gd").past_run(run, dig)

static func run_where(run: Dictionary) -> String:
	## A ledger row's place and how it ended (K5): "The Quarry · Fell to The Foreman, turn 15".
	var daily: bool = bool(run.get("daily", false))
	var where: String = DeepContent.mine_name(str(run.get("deepest_mine", run.get("mine", ""))) if daily else str(run.get("mine", "")))
	if daily:
		return "Daily dig · %s" % where
	var cause: String = str(run.get("cause", ""))
	return "%s · %s" % [where, cause if not cause.is_empty() else str(run.get("outcome", "")).capitalize()]

static func opens_run(home: Control, row: Control, run: Dictionary) -> void:
	## A row that is not a button, made a way into that run (a click, a tap).
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.tooltip_text = "Open this run: how it ended, its tally, and its seed."
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not Tips.held(row):
			if DeepUi.phone and load("res://view/ui/swipe.gd").flicked():
				return
			open_run(home, run))
