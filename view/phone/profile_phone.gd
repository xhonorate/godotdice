extends RefCounted
## You, on the phone (docs/PHONE_UI.md, board home-you, approved November 7, 2026; the Poster
## look, November 27, 2026). The desk's Player page in the phone's approved structure: the face,
## the name (changed in place) and Settings on top, the seven numbers, then the showcase, the
## mines and the recent runs as three tabs. The top and the numbers stand on the gold panel
## beside the rail, as the desk's do; the tabs are the work beside it.

const ProfilePage = preload("res://view/home/profile_page.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")

const TABS: Array = [["showcase", "star", "Showcase"], ["mines", "map", "Mines"], ["runs", "hourglass", "Recent runs"]]
## The gold panel's width beside the rail, in points.
const PANEL: float = 270.0

static func build(home: Control, _content: VBoxContainer) -> void:
	ProfilePage.seen_best(home)
	ProfilePage.fresh_page(home)
	var areas: Dictionary = home.areas(null, {"panel_pt": PANEL})
	var panel: Control = areas.panel
	var work: Control = areas.work
	var panel_box: Rect2 = areas.panel_box
	var work_box: Rect2 = areas.work_box
	var player_name: String = str(home.profile.get("name", DeepProfile.DEFAULT_NAME))
	var big: Label = home.panel_name(panel, player_name, 56)
	ProfilePage.keep_name(big, panel_box)
	var top: float = big.position.y + big.get_combined_minimum_size().y + DeepUi.pt(2)
	var column := VBoxContainer.new()
	column.name = "PanelColumn"
	column.add_theme_constant_override("separation", int(DeepUi.pt(6)))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	column.position = Vector2(panel_box.position.x, top)
	column.size = Vector2(panel_box.size.x, panel_box.end.y - top)
	var who := Control.new()
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	who.custom_minimum_size.y = DeepUi.pt(38)
	column.add_child(who)
	home.region(who, "player_who", func(holder: Control) -> void: ProfilePage.who_row(home, holder))
	_numbers(home, column)
	_since(home, column)
	## The work: the three tabs, and the one open under them.
	var page := VBoxContainer.new()
	page.name = "YouWork"
	page.add_theme_constant_override("separation", int(DeepUi.pt(6)))
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work.add_child(page)
	page.position = work_box.position
	page.size = work_box.size
	var tab: String = str(home.get_meta("you_tab", "showcase"))
	var tabs := DeepUi.hbox(page, int(DeepUi.pt(3)))
	## A sideways flick over the page turns them too (view/ui/swipe.gd).
	tabs.set_meta("swipe_tabs", true)
	for entry in TABS:
		var key: String = str(entry[0])
		var b := DeepUi.tab_button(tabs, str(entry[1]), str(entry[2]), key == tab, func() -> void:
			home.set_meta("you_tab", key)
			home._render(), 12)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = DeepUi.pt(32)
	var body := Control.new()
	body.name = "YouBody"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	var room := Vector2(work_box.size.x, work_box.size.y - DeepUi.pt(38))
	match tab:
		"mines":
			var holder := Control.new()
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.size = room
			body.add_child(holder)
			holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			home.region(holder, "player_mines", func(h: Control) -> void: ProfilePage.mines_block(home, h))
		"runs":
			_runs(home, body)
		_:
			_showcase(home, body, room)

static func _numbers(home: Control, column: VBoxContainer) -> void:
	## The seven numbers, two to a row (the last, the best daily, on its own), ink tiles over the
	## field's shade.
	var records: Dictionary = home.profile.get("records", {})
	var shade: Color = DeepUi.family(home.tone()).shadow
	var rows := DeepUi.vbox(column, int(DeepUi.pt(5)))
	rows.name = "Numbers"
	var line: HBoxContainer = null
	for index in range(ProfilePage.COUNTS.size()):
		var entry: Array = ProfilePage.COUNTS[index]
		if index % 2 == 0:
			line = DeepUi.hbox(rows, int(DeepUi.pt(6)))
		var tile := _tile(line, str(entry[0]), int(records.get(str(entry[1]), 0)), str(entry[2]), shade)
		tile.name = "Count_" + str(entry[1])
		ProfilePage._counter_tip(home, tile, str(entry[1]), records)
		home.enter(tile, 0.03 * index)

static func _tile(parent: Node, glyph: String, value: int, words: String, shade: Color) -> PanelContainer:
	## A number on the phone: its mark and the number on one line, its name under them.
	var tile := PanelContainer.new()
	var style := DeepUi.poster_box(DeepUi.INK, shade, DeepUi.pt(3), DeepUi.pt(4), 0.0)
	style.content_margin_left = DeepUi.pt(8)
	style.content_margin_right = DeepUi.pt(6)
	style.content_margin_top = DeepUi.pt(3)
	style.content_margin_bottom = DeepUi.pt(4)
	tile.add_theme_stylebox_override("panel", style)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(tile)
	var column := DeepUi.vbox(tile, 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := DeepUi.hbox(column, int(DeepUi.pt(5)))
	DeepUi.icon(line, glyph, DeepUi.glyph_px(12), DeepUi.GOLD_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := DeepUi.label(line, HomeParts.gold_words(value), 20, DeepUi.PAPER if value > 0 else DeepUi.DIM)
	number.name = "Value"
	number.add_theme_font_override("font", DeepUi.bold_font())
	if not DeepUi.headless():
		number.material = DeepUi.lean_material()
	number.clip_text = true
	number.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var said := DeepUi.label(column, words, 11, DeepUi.MUTED)
	said.add_theme_font_override("font", DeepUi.semibold_font())
	said.clip_text = true
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return tile

static func _since(home: Control, column: VBoxContainer) -> void:
	## Since when, and how many gems: one ink strip.
	var said: Array = ProfilePage.since_words(home)
	var card := PanelContainer.new()
	card.name = "Since"
	var style := DeepUi.poster_box(DeepUi.INK, DeepUi.family(home.tone()).shadow, DeepUi.pt(4), DeepUi.pt(4), 0.0)
	style.content_margin_left = DeepUi.pt(10)
	style.content_margin_right = DeepUi.pt(8)
	style.content_margin_top = DeepUi.pt(4)
	style.content_margin_bottom = DeepUi.pt(4)
	card.add_theme_stylebox_override("panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(card)
	var row := DeepUi.hbox(card, int(DeepUi.pt(10)))
	for pair in [["Delving since", str(said[0]), ""], ["Gems owned", str(said[1]), "of %d" % int(said[2])]]:
		var block := DeepUi.vbox(row, 0)
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeepUi.label(block, str(pair[0]), 11, DeepUi.DIM).add_theme_font_override("font", DeepUi.semibold_font())
		var line := DeepUi.hbox(block, int(DeepUi.pt(3)))
		var number := DeepUi.label(line, str(pair[1]), 15, DeepUi.PAPER if str(pair[1]) != "Not yet" else DeepUi.DIM)
		number.add_theme_font_override("font", DeepUi.bold_font())
		if not DeepUi.headless():
			number.material = DeepUi.lean_material()
		if not str(pair[2]).is_empty():
			var rest := DeepUi.label(line, str(pair[2]), 11, DeepUi.MUTED)
			rest.size_flags_vertical = Control.SIZE_SHRINK_END
	home.enter(card, 0.2)

static func _showcase(home: Control, body: Control, room: Vector2) -> void:
	## Five stones, three over two, each a card headed in its color; the line under them reads the
	## one tapped. A hold shows its grade.
	var stones: Array = DeepProfile.showcase(home.profile)
	var line: float = DeepUi.pt(42)
	if stones.is_empty():
		var card := DeepUi.plate(body, null, DeepUi.pt(12), DeepUi.pt(4), DeepUi.SLATE)
		card.position = Vector2.ZERO
		card.size = Vector2(room.x - DeepUi.pt(4), 0)
		var column := DeepUi.vbox(card, int(DeepUi.pt(6)))
		DeepUi.label(column, "Keep a stone to start the showcase.", 14, DeepUi.PAPER).add_theme_font_override("font", DeepUi.semibold_font())
		DeepUi.wrap(column, "Your starred stones come first, then your best by grade; the party sees them too.", 12, DeepUi.MUTED)
		var go := DeepUi.quiet_button(column, "gem", "To the Vault", func() -> void: home.open("vault"), false, 12)
		go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return
	var cards_rect := Rect2(Vector2.ZERO, Vector2(room.x, room.y - line - DeepUi.pt(6)))
	var read_rect := Rect2(Vector2(0, room.y - line), Vector2(room.x, line))
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = room
	body.add_child(holder)
	## The desk's showcase lays its cards in one row; the phone's sets them three over two.
	ProfilePage.showcase(home, holder, Rect2(), cards_rect, read_rect)
	var row: Node = holder.find_child("Showcase_0", true, false)
	if row != null:
		var old: HBoxContainer = row.get_parent()
		var grid := GridContainer.new()
		grid.name = "ShowcaseGrid"
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", int(DeepUi.pt(6)))
		grid.add_theme_constant_override("v_separation", int(DeepUi.pt(8)))
		old.get_parent().add_child(grid)
		grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		grid.offset_right = -DeepUi.pt(4)
		for card in old.get_children():
			old.remove_child(card)
			grid.add_child(card)
			(card as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
		old.queue_free()

static func _runs(home: Control, body: Control) -> void:
	## Every run, newest first, in a list that scrolls (the phone may: a long list).
	var history: Array = home.profile.get("history", []).duplicate()
	history.reverse()
	if history.is_empty():
		var card := DeepUi.plate(body, null, DeepUi.pt(12), DeepUi.pt(4), DeepUi.SLATE)
		var column := DeepUi.vbox(card, int(DeepUi.pt(4)))
		DeepUi.label(column, "No runs yet.", 14, DeepUi.PAPER).add_theme_font_override("font", DeepUi.semibold_font())
		DeepUi.wrap(column, "Every expedition and daily dig is kept here, with its seed to dig again.", 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(300))
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_meta("may_scroll", true)
	body.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := DeepUi.vbox(scroll, int(DeepUi.pt(4)))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for run in history:
		ProfilePage.run_row(home, box, run, false)
	home.enter(scroll, 0.05)
