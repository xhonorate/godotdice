extends RefCounted
## The bestiary on the phone in the Poster look (November 27, 2026; the desk's QF-Bestiary carried to
## the phone's approved structure, docs/PHONE_UI.md). The creature picked on its coral field at the
## left: its name, its kind or mine, its model in a frame (drag to turn it) beside its numbers, its
## record and the line to remember, then its pages under tabs (its dice, what lands on no face, its
## field notes), the page scrolling when it is taller than the panel. On ink at the right: how many
## are met, and the list down every mine, four to a row, scrolling as the desk's does.

const BestiaryPage = preload("res://view/home/bestiary_page.gd")
## The creatures' models are loaded the first time one is shown, not with the workshop (the
## owner's workshop review L2, December 2, 2026: they are a large share of its scripts).
const CREATURE_STAGE: String = "res://view/creatures/creature_stage.gd"
const Roster = preload("res://view/home/roster.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const Tips = preload("res://view/ui/tips.gd")

## The panel's width, in points (SHELL.md's `panel_pt`).
const PANEL_PT: float = 330.0
## The model's frame, in points.
const MODEL := Vector2(116.0, 116.0)

static func build(home: Control, content: VBoxContainer) -> void:
	var order: Array = DeepBestiary.order()
	if not order.has(home._bestiary_pick) and not order.is_empty():
		home._bestiary_pick = BestiaryPage._first_pick(home, order)
		home._bestiary_scroll = -1.0
	var at: Dictionary = home.areas(BestiaryPage.tone_for(home, home._bestiary_pick), {"panel_pt": PANEL_PT})
	var panel: Control = at.panel
	var work: Control = at.work
	var wbox: Rect2 = at.work_box
	var holder := Control.new()
	holder.name = "BestiaryDetail"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = panel.size
	panel.add_child(holder)
	var box: Rect2 = at.panel_box
	home.region(holder, "bestiary_detail", func(inner: Control) -> void: _detail(home, inner, box))
	## The work: the count, then the list.
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(DeepUi.pt(4)))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work.add_child(column)
	column.position = wbox.position
	column.size = wbox.size
	var head := DeepUi.hbox(column, int(DeepUi.pt(6)))
	head.name = "BestiaryCount"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var met: int = DeepBestiary.known_count(home.profile, order)
	var big := DeepUi.label(head, "%d of %d" % [met, order.size()], 15, DeepUi.PAPER)
	big.add_theme_font_override("font", DeepUi.bold_font())
	DeepUi.label(head, "met", 11, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var meter := HomeParts.lean_bar(head, DeepUi.pt(5), DeepUi.GOLD, DeepUi.SLATE_HI)
	meter.custom_minimum_size = Vector2(DeepUi.pt(80), DeepUi.pt(5))
	meter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.set_values(float(met) / float(maxi(1, order.size())))
	var frame: PanelContainer = BestiaryPage.list_frame(home, column)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL

static func _detail(home: Control, holder: Control, box: Rect2) -> void:
	var key: String = home._bestiary_pick
	var def: Dictionary = DeepContent.creature(key)
	if def.is_empty():
		return
	var record: Dictionary = DeepBestiary.entry(home.profile, key)
	var known: bool = int(record.get("met", 0)) > 0
	var role: String = DeepBestiary.role(key)
	var tone: Color = DeepUi.CORAL if known else DeepUi.family("slate").field
	var called: String = str(def.get("name", key)) if known else "???"
	BestiaryPage.big_name(home, holder, called, 40, box.size.x)
	var where: String = DeepContent.mine_name(DeepBestiary.home(key))
	if known and BestiaryPage.ROLE_WORDS.has(role):
		where = "%s · %s" % [str(BestiaryPage.ROLE_WORDS[role][1]), where]
	var strip: Control = home.panel_strip(holder, where if known else "Not met yet")
	var top_y: float = strip.position.y + strip.get_combined_minimum_size().y + DeepUi.pt(6)
	## Spar (X2): a bout in the Sparring Pit, at the right end of the strip's line.
	if known:
		var spar: Button = BestiaryPage.spar_key(home, holder, key, strip, box.end.x)
		top_y = maxf(top_y, spar.position.y + spar.size.y + DeepUi.pt(6))
	var body := VBoxContainer.new()
	body.name = "CreatureBody"
	body.add_theme_constant_override("separation", int(DeepUi.pt(5)))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(body)
	body.position = Vector2(box.position.x, top_y)
	body.size = Vector2(box.size.x, maxf(0.0, box.end.y - top_y))
	var top := DeepUi.hbox(body, int(DeepUi.pt(8)))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The model in its frame, turned by a drag as on the desk; or its shadow.
	var frame := Roster.Frame.new("", {}, false, tone, Vector2(DeepUi.pt(MODEL.x), DeepUi.pt(MODEL.y)))
	frame.name = "CreatureFrame"
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(frame)
	var window: Rect2 = frame.window_rect().grow(-DeepUi.pt(2))
	if known:
		var stage: Variant = load(CREATURE_STAGE).new(key, bool(def.get("warden", false)))
		stage.name = "BestiaryStage"
		stage.fit = true
		stage.position = window.position
		stage.size = window.size
		frame.add_child(stage)
	else:
		var shadow := TextureRect.new()
		shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		shadow.self_modulate = BestiaryPage.UNSEEN
		shadow.position = window.position
		shadow.size = window.size
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(shadow)
		BestiaryPage.show_portrait(shadow, key)
	var side := DeepUi.plate(top, tone, DeepUi.pt(6), DeepUi.pt(4))
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var facts := DeepUi.vbox(side, int(DeepUi.pt(3)))
	facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not known:
		DeepUi.wrap(facts, "Not met yet. Its name, its dice, and what it does are written down the first time a fight opens on it.", 11, DeepUi.PAPER)
		var where_plate := DeepUi.plate(body, tone, DeepUi.pt(6), DeepUi.pt(4))
		where_plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var page := _scroll(where_plate)
		DeepUi.small_label(page, "Where to look", DeepUi.DIM, DeepUi.GOLD, 11)
		var said: Array = []
		for haunt in BestiaryPage._places(key):
			var line: Array = BestiaryPage._haunt_words(home.profile, haunt)
			if not said.has(str(line[1])):
				said.append(str(line[1]))
				_line(page, str(line[0]), str(line[1]), "")
		return
	var numbers := DeepUi.hbox(facts, int(DeepUi.pt(8)))
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat(numbers, "heart", str(int(def.get("hp", 0))), DeepUi.GO_HI, "Its health as written. Deeper floors, deeper mines, and a bigger party breed it tougher.")
	_stat(numbers, "skull", str(int(def.get("threat", 1))), DeepUi.MUTED, "How much of a fight's budget it takes.")
	if int(def.get("block", 0)) > 0:
		_stat(numbers, "shield", str(int(def.block)), DeepUi.BLOCK, "The block it starts every fight with, as written.")
	## What these numbers are, on the page (the desk's line; December 5, 2026).
	DeepUi.wrap(facts, BestiaryPage.AS_WRITTEN, 11, DeepUi.MUTED).name = "AsWritten"
	DeepUi.small_label(facts, "Your record", DeepUi.DIM, Color(0, 0, 0, 0), 11)
	var tally := DeepUi.hbox(facts, int(DeepUi.pt(6)))
	tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry in [[int(record.get("met", 0)), "met"], [int(record.get("slain", 0)), "slain"], [int(record.get("lost", 0)), "lost"]]:
		var cell := DeepUi.hbox(tally, int(DeepUi.pt(2)))
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var value := DeepUi.label(cell, DeepUi.number(int(entry[0])), 13, DeepUi.PAPER)
		value.add_theme_font_override("font", DeepUi.bold_font())
		DeepUi.label(cell, str(entry[1]), 11, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_END
	var first: String = str(record.get("first", ""))
	if not first.is_empty():
		DeepUi.label(facts, "First met " + first, 11, DeepUi.MUTED)
	var tip: String = str(def.get("tip", ""))
	if not tip.is_empty():
		var remember := DeepUi.wrap(facts, "Remember: " + tip, 11, DeepUi.GOLD_HI)
		remember.name = "Remember"
	## Its pages under tabs on an ink plate; the page scrolls in it.
	var plate := DeepUi.plate(body, tone, DeepUi.pt(6), DeepUi.pt(4))
	plate.name = "CreatureDice"
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var leaf := DeepUi.vbox(plate, int(DeepUi.pt(4)))
	leaf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var foe: Dictionary = DeepCreatures.make(key, "bestiary_" + key, 1, 1)
	home.region(leaf, "bestiary_leaf", func(inner: Control) -> void: _leaves(home, inner, key, def, record, foe, box.size.x))

static func _stat(parent: Node, glyph: String, value: String, tone: Color, tip: String) -> void:
	var cell := DeepUi.hbox(parent, int(DeepUi.pt(3)))
	cell.tooltip_text = tip
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	DeepUi.icon(cell, glyph, DeepUi.pt(12), tone).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said := DeepUi.label(cell, value, 15, DeepUi.PAPER)
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Tips.hold(cell, Callable())

static func _line(parent: Node, glyph: String, text: String, tip: String) -> void:
	var row := DeepUi.hbox(parent, int(DeepUi.pt(4)))
	row.tooltip_text = tip
	row.mouse_filter = Control.MOUSE_FILTER_PASS if not tip.is_empty() else Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(row, glyph, DeepUi.pt(11), DeepUi.GOLD_HI).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	DeepUi.wrap(row, text, 11, DeepUi.PAPER).size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func _scroll(body: Control) -> VBoxContainer:
	## A page taller than the panel scrolls in it (the phone may scroll a long card).
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.set_meta("may_scroll", true)
	body.add_child(scroll)
	var page := DeepUi.vbox(scroll, int(DeepUi.pt(4)))
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return page

static func _leaves(home: Control, box: Control, key: String, def: Dictionary, record: Dictionary, foe: Dictionary, width: float) -> void:
	## Its pages as the desk has them (a page a die, what lands on no face, the field notes), none
	## split for height: the page scrolls.
	var room := Vector2(width - DeepUi.pt(26), 100000.0)
	var pages: Array = BestiaryPage.leaves(home, key, def, record, foe, room)
	var at: int = clampi(int(home._bestiary_leaf), 0, pages.size() - 1)
	var tabs := HFlowContainer.new()
	tabs.name = "BestiaryLeaves"
	## A sideways flick over the page turns its leaves too (view/ui/swipe.gd).
	tabs.set_meta("swipe_tabs", true)
	tabs.add_theme_constant_override("h_separation", int(DeepUi.pt(3)))
	tabs.add_theme_constant_override("v_separation", int(DeepUi.pt(3)))
	box.add_child(tabs)
	for index in range(pages.size()):
		var to: int = index
		var tab := DeepUi.tab_button(tabs, "", str(pages[index].name), index == at, func() -> void:
			home._bestiary_leaf = to
			if not home.redraw(["bestiary_leaf"]):
				home._render(), 11)
		tab.name = "Leaf_" + str(pages[index].name).replace(" ", "_")
		tab.icon = null
		tab.custom_minimum_size.y = DeepUi.pt(30)
	var page := _scroll(box)
	page.name = "BestiaryPage"
	BestiaryPage._page(home, page, foe, pages[at], room)
