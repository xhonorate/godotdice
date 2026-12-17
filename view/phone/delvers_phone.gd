extends RefCounted
## Delvers on the phone in the Poster look (November 27, 2026; the desk's QF-Delvers carried to the
## phone's approved structure, docs/PHONE_UI.md). A delver: the one looked at on their field at the
## left (name, title, framed picture, who they are and their passive, their health, sockets and
## dice, the green action), and on ink at the right the six in a line-up over the Birthstone being
## read (its tiers scroll when they run long; its three stones at the foot) or, under the second of
## its two tabs, their Memory (docs/LORE.md section 8). Their sockets: the page
## right of the rail on ink, as it was: the way back and who, the sockets as the fight's cards, the
## count and the tools, and the vault's stones in a grid that scrolls. Tap a socket, then a stone.

const DelversPage = preload("res://view/home/delvers_page.gd")
const Roster = preload("res://view/home/roster.gd")
const StoneBrowser = preload("res://view/home/stone_browser.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const Tips = preload("res://view/ui/tips.gd")
const DescendPage = preload("res://view/home/descend_page.gd")
const MineMap = preload("res://view/home/mine_map.gd")

## The panel's width, in points (SHELL.md's `panel_pt`).
const PANEL_PT: float = 300.0

static func build(home: Control, content: VBoxContainer) -> void:
	var current: String = str(home.profile.get("current_character", DeepContent.starter_character()))
	if home._roster_pick.is_empty() or DeepContent.character(home._roster_pick).is_empty():
		home._roster_pick = current
	var unlocked: Array = DeepProfile.unlocked_characters(home.profile)
	if not unlocked.has(home._roster_pick):
		home._roster_view = "dossier"
	if home._roster_view == "sockets":
		_sockets(home, home._roster_pick)
		return
	_dossier(home, current, unlocked)

static func name_size(text: String, room: float) -> int:
	## The big name's size, asked as the shell asks it, stepped down until it fits the panel.
	var px: int = 44
	while px > 24 and DeepUi.display_font().get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x * 1.06 > room:
		px -= 2
	return px

# --- the dossier ------------------------------------------------------------------------------------

static func _dossier(home: Control, current: String, unlocked: Array) -> void:
	var key: String = home._roster_pick
	var joined: bool = unlocked.has(key)
	var character: Dictionary = DeepContent.character(key)
	var worn: Dictionary = Roster.worn_stone(home.profile, key) if joined else DeepStone.birthstone(key)
	var tone: Color = Roster.field_tone(worn)
	var at: Dictionary = home.areas(tone, {"panel_pt": PANEL_PT})
	var panel: Control = at.panel
	var work: Control = at.work
	var box: Rect2 = at.panel_box
	var wbox: Rect2 = at.work_box
	home.panel_name(panel, str(character.get("name", key)), name_size(str(character.get("name", key)), box.size.x))
	var strip: Control = home.panel_strip(panel, str(character.get("title", "")))
	var top: float = strip.position.y + strip.get_combined_minimum_size().y + DeepUi.pt(8)
	var foot: float = box.end.y - (DeepUi.pt(52) if joined else 0.0)
	var body := VBoxContainer.new()
	body.name = "DelverBody"
	body.add_theme_constant_override("separation", int(DeepUi.pt(6)))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(body)
	body.position = Vector2(box.position.x, top)
	body.size = Vector2(box.size.x, maxf(0.0, foot - top))
	if joined:
		_panel_open(home, panel, body, key, key == current, worn, tone)
	else:
		_panel_asleep(home, body, key, worn, tone)
	## The work: the line-up, and the Birthstone read under it.
	var column := VBoxContainer.new()
	column.name = "DelverWork"
	column.add_theme_constant_override("separation", int(DeepUi.pt(6)))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work.add_child(column)
	column.position = wbox.position
	column.size = wbox.size
	var row := HBoxContainer.new()
	row.name = "DelverLineup"
	row.add_theme_constant_override("separation", int(DeepUi.pt(4)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	for listed in DeepContent.characters_in_unlock_order():
		var who: String = str(listed)
		var record: Dictionary = home.profile.get("characters", {}).get(who, {})
		var open: bool = bool(record.get("unlocked", false))
		var stone: Dictionary = Roster.worn_stone(home.profile, who) if open else DeepStone.birthstone(who)
		var tile := Roster.lineup_tile(row, who, who == key, who == current, open, bool(record.get("fresh", false)), stone, Roster.field_tone(stone),
			func() -> void:
				## Not the lift that ends a hold, nor the one that ends a flick across the two tabs.
				if not Tips.held(row) and not DelversPage.Swipe.flicked():
					DelversPage._look_at(home, who), home.profile)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.x = 0
		DelversPage.hold_to_go(home, tile, who, open, current)
	var holder := VBoxContainer.new()
	holder.name = "BirthstoneArea"
	holder.add_theme_constant_override("separation", int(DeepUi.pt(5)))
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(holder)
	home.region(holder, "birthstone", func(inner: Control) -> void: _birth_panel(home, inner, key, joined, wbox.size.x))

static func _panel_open(home: Control, panel: Control, body: VBoxContainer, key: String, chosen: bool, worn: Dictionary, tone: Color) -> void:
	## Framed, with who they are and their passive beside the frame; their numbers under both;
	## the green action at the panel's foot.
	var character: Dictionary = DeepContent.character(key)
	var passive: Dictionary = character.get("passive", {})
	var shades: Dictionary = DeepUi.family(tone)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", int(DeepUi.pt(8)))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(top)
	var frame := Roster.Frame.new(key, worn, false, tone, Vector2(DeepUi.pt(88), DeepUi.pt(112)))
	frame.name = "DelverFrame"
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(frame)
	var info := DeepUi.plate(top, tone, DeepUi.pt(7), DeepUi.pt(4))
	info.name = "DelverInfo"
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var said := DeepUi.vbox(info, int(DeepUi.pt(3)))
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DelversPage._semibold(DeepUi.wrap(said, str(character.get("text", "")), 11, DeepUi.PAPER))
	DeepUi.small_label(said, "Passive", DeepUi.DIM, Color(0, 0, 0, 0), 11)
	var named := DelversPage._display(DeepUi.label(said, str(passive.get("name", "Passive")), 15, shades.hl))
	named.name = "PassiveName"
	DelversPage._semibold(DeepUi.wrap(said, str(passive.get("text", "")), 11, DeepUi.MUTED))
	_numbers(home, body, key, tone, true)
	## The one green action.
	var row: HBoxContainer = home.panel_actions(panel)
	if chosen:
		var change := DeepUi.go_button(row, "gem", "Change sockets", func() -> void: home.edit_loadout(key))
		change.name = "ChangeSockets"
		change.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var picked: String = key
		var go := DeepUi.go_button(row, "descend", "Go down", func() -> void: home.choose_character(picked))
		go.name = "GoDownAs"
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var change := DeepUi.quiet_button(row, "gem", "Sockets", func() -> void: home.edit_loadout(key), true, 12)
		change.name = "ChangeSockets"

static func _numbers(home: Control, body: VBoxContainer, key: String, tone: Color, joined: bool) -> void:
	## Health and the sockets on one line, their dice on the next, on an ink plate. A tap on a
	## socket opens the loadout at it.
	var character: Dictionary = DeepContent.character(key)
	var card := DeepUi.plate(body, tone, DeepUi.pt(7), DeepUi.pt(4))
	card.name = "DelverStats"
	var box := DeepUi.vbox(card, int(DeepUi.pt(4)))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := DeepUi.hbox(box, int(DeepUi.pt(6)))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(line, "heart", DeepUi.pt(13), DeepUi.GO_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp := DeepUi.label(line, str(int(character.get("hp", 0))), 15, DeepUi.PAPER)
	hp.add_theme_font_override("font", DeepUi.bold_font())
	hp.tooltip_text = "Health"
	var sockets: Array = character.get("sockets", [])
	var loadout: Dictionary = DeepProfile.loadout(home.profile, key)
	var rings := DeepUi.hbox(line, int(DeepUi.pt(2)))
	rings.name = "DelverSockets"
	rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge: float = DeepUi.pt(20)
	for index in range(sockets.size()):
		var set_stone: Variant = loadout.rail[index] if joined and index < loadout.rail.size() else null
		var locked: bool = not DeepProfile.fillable_socket(home.profile, key, index)
		var ring := DelversPage.Ring.new(str(sockets[index]), set_stone if set_stone is Dictionary else {}, locked, edge)
		rings.add_child(ring)
		if joined:
			var at: int = index
			ring.mouse_filter = Control.MOUSE_FILTER_STOP
			ring.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not Tips.held(ring):
					DeepAudio.play("ui_tap")
					home.edit_loadout(key, at))
	var stone: Dictionary = Roster.worn_stone(home.profile, key) if joined else DeepStone.birthstone(key)
	if not stone.is_empty():
		rings.add_child(DelversPage.Ring.new("BIRTHSTONE", stone, false, edge, HomeParts.birth_tone(stone)))
	var dice_line := DeepUi.hbox(box, int(DeepUi.pt(4)))
	dice_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(dice_line, "Their dice", DeepUi.DIM, Color(0, 0, 0, 0), 11).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dice: Array = loadout.get("dice", []) if joined else []
	if dice.is_empty():
		var index: int = 0
		for die_key in character.get("dice", []):
			dice.append(DeepForge.die_from(die_key, "roster_%s_%d" % [key, index]))
			index += 1
	dice_line.tooltip_text = home.OWN_DICE
	## The die's numeral is part of its picture, about a quarter of its edge on a d6 (less on a
	## d8): at 22 points it read at 6, under the text floor, where the floor's test (which reads
	## labels) could not see it. At 30 a d6's numeral stands at the floor (December 5, 2026).
	for die in dice:
		dice_line.add_child(Thumbs.DieThumb.new(die, DeepUi.pt(30)))

static func _panel_asleep(home: Control, body: VBoxContainer, key: String, stone: Dictionary, tone: Color) -> void:
	## Not woken yet (docs/SHARDS.md, mocks shards_page_p and shards_wake_p): their stone in three
	## pieces in the frame, ASLEEP and the pieces counted beside it; their numbers under it; and
	## where each piece is found, a line a source, ticked once it is. Whole, the stone rings in the
	## frame, WHOLE stands beside it, and Wake <Name> (44 points tall) or a tap on the stone wakes them.
	var sleep: Dictionary = Roster.shard_state(home.profile, key)
	var whole: bool = bool(sleep.whole)
	var named: String = str(DeepContent.character(key).get("name", key))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", int(DeepUi.pt(10)))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(top)
	var frame := Roster.Frame.new("", {}, true, tone, Vector2(DeepUi.pt(88), DeepUi.pt(112)))
	frame.name = "DelverFrame"
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(frame)
	DelversPage.shard_stone(home, frame, key, stone, sleep)
	var column := DeepUi.vbox(top, int(DeepUi.pt(4)))
	column.name = "AsleepWord"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.facet_name(column, "Whole" if whole else "Asleep", 30, DeepUi.PAPER, DeepUi.INK, HORIZONTAL_ALIGNMENT_CENTER).name = "AsleepTitle"
	DelversPage.pieces_plate(column, key, sleep, stone, tone)
	if whole:
		var wake_key := DeepUi.go_button(column, "spark", "Wake %s" % named, func() -> void: DelversPage.wake(home, key))
		wake_key.name = "WakeDelver"
		## A whole key 44 points tall (the mock), kept so as the key fits its words again.
		var tall := func() -> void: wake_key.custom_minimum_size.y = DeepUi.pt(44)
		wake_key.get_node("Words").minimum_size_changed.connect(tall)
		tall.call()
		var or_stone := DelversPage._semibold(DeepUi.label(column, "or tap %s stone" % Roster.pronoun(key, 2), 11, DeepUi.on_field(tone), HORIZONTAL_ALIGNMENT_CENTER))
		or_stone.name = "OrStone"
	else:
		var how := DelversPage._semibold(DeepUi.label(column, "Three pieces wake %s." % Roster.pronoun(key, 1), 11, DeepUi.on_field(tone), HORIZONTAL_ALIGNMENT_CENTER))
		how.name = "WakeHow"
	_numbers(home, body, key, tone, false)
	if not whole:
		DelversPage.where_plate(body, home, key, sleep, tone, body.size.x)

static func _birth_panel(home: Control, holder: Control, key: String, joined: bool, width: float) -> void:
	## The Birthstone read: its head (the stone, its name and standing, and at the right end the two
	## tabs, the Birthstone and the delver's Memory: `_memory_panel`), its words with Wear or Unlock
	## at their right end (or the Unlock's question), its tiers (scrolling when they run long), its
	## three stones.
	var head := DeepUi.hbox(holder, int(DeepUi.pt(6)))
	head.name = "BirthHead"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if str(home._birth_tab) == "memory":
		_memory_panel(home, holder, head, key, width)
		return
	var read: String = home.birth_read(key)
	var stone: Dictionary = DeepStone.birthstone(key, read)
	var state: String = HomeParts.birth_state(home.profile, key, read)
	if not joined and state == "worn":
		state = "owned"
	var asking: bool = joined and state == "locked" and str(home._birth_sure) == read
	var emblem := Thumbs.GemThumb.new(stone, DeepUi.pt(30))
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(emblem)
	var name_row := DeepUi.hbox(head, int(DeepUi.pt(5)))
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DelversPage._state_tag(home, name_row, key, read, state, joined)
	DeepUi.spacer(head)
	var tabs := _tabs(home, head, key)
	## The name has what its standing and the tabs leave it: smaller to fit, then cut short.
	var room: float = width - DeepUi.pt(30) - DeepUi.pt(6) * 3.0 - tabs.get_combined_minimum_size().x - DeepUi.pt(4)
	for tag in name_row.get_children():
		room -= (tag as Control).get_combined_minimum_size().x + DeepUi.pt(5)
	var asked: int = 17
	while asked > 13 and DelversPage._wide(str(stone.get("name", "")), asked, DeepUi.display_font()) > room:
		asked -= 1
	var named := DelversPage._display(DeepUi.label(name_row, str(stone.get("name", "")), asked, DeepUi.PAPER), DeepUi.INK_DEEP)
	named.name = "BirthName"
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.custom_minimum_size.x = maxf(0.0, minf(room, DelversPage._wide(str(stone.get("name", "")), asked, DeepUi.display_font()))) + DeepUi.pt(4)
	name_row.move_child(named, 0)
	if asking:
		DelversPage._ask_row(home, holder, key, read)
	else:
		## What is done with the stone (Wear, Unlock) shares the words' line, at its right end.
		var line: Control = holder
		var line_wide: float = 0.0
		if joined and state != "worn":
			line = DeepUi.hbox(holder, int(DeepUi.pt(6)))
			line.name = "BirthLine"
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			DelversPage._birth_act(home, line, key, read, state)
			line_wide = width - DeepUi.pt(2)
			for act in line.get_children():
				line_wide -= (act as Control).get_combined_minimum_size().x + DeepUi.pt(6)
		var words: Control = HomeParts.stone_words(line, str(stone.get("text", "")), stone, 11, DeepUi.MUTED, line_wide)
		words.name = "BirthWords"
		if line != holder:
			line.move_child(words, 0)
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if joined and not DeepProfile.stone_conquests(home.profile, key, read).is_empty():
			var mastered := DeepUi.wrap(holder, MineMap.mastered_in(home.profile, key, read), 11, DeepUi.GOLD_HI)
			mastered.name = "MasteredIn"
	## The tiers, a row each, in a list that scrolls when they run past the room.
	var scroll := ScrollContainer.new()
	scroll.name = "BirthTiers"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.set_meta("may_scroll", true)
	holder.add_child(scroll)
	var inside := DeepUi.vbox(scroll, 0)
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ladder := DeepUi.vbox(inside, int(DeepUi.pt(3)))
	ladder.name = "BirthLadder"
	ladder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tiers: Array = stone.get("tiers", [])
	var die: String = DiceIcons.ladder_die(tiers)
	var span: int = DiceIcons.ladder_span(die) if not die.is_empty() else 5
	var left_w: float = DeepUi.pt(84)
	for index in range(tiers.size()):
		var tier: Dictionary = tiers[index]
		var row := PanelContainer.new()
		row.name = "Tier_%d" % index
		var face := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3), 0.0)
		face.content_margin_left = DeepUi.pt(7)
		face.content_margin_right = DeepUi.pt(6)
		face.content_margin_top = DeepUi.pt(4)
		face.content_margin_bottom = DeepUi.pt(4)
		row.add_theme_stylebox_override("panel", face)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		ladder.add_child(row)
		var line := DeepUi.hbox(row, int(DeepUi.pt(6)))
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var left := DeepUi.vbox(line, int(DeepUi.pt(2)))
		left.custom_minimum_size.x = left_w
		left.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tier_name := DelversPage._display(DeepUi.label(left, str(tier.get("name", "")), 12, DeepUi.PAPER))
		tier_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tier_name.custom_minimum_size.x = left_w
		var rung: int = DiceIcons.ladder_rung(tier, die) if not die.is_empty() else 0
		if rung > 0:
			left.add_child(Roster.Pips.new(rung, span, DeepUi.pt(8)))
		else:
			DiceIcons.build(left, DeepPatterns.describe(tier.get("trigger", {"kind": "always"}), 0), DeepUi.pt(10), DeepUi.MUTED, str(tier.get("text", "")))
		DelversPage._tier_words(line, str(tier.get("text", "")), stone, 11, width - left_w - DeepUi.pt(26))
	## The three stones, to read (and so to buy and to wear).
	DelversPage.birth_row(home, holder, key, read, joined, width)

static func _tabs(home: Control, head: HBoxContainer, key: String) -> HBoxContainer:
	## The head's two tabs (`DelversPage.birth_tabs`), 30 points tall and reaching to a finger's 44.
	var tabs: HBoxContainer = DelversPage.birth_tabs(home, head, key)
	tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for tab in tabs.get_children():
		DeepUi.finger_reach(tab as Control)
	return tabs

static func _memory_panel(home: Control, holder: Control, head: HBoxContainer, key: String, width: float) -> void:
	## The delver's Memory, where their Birthstone stood (docs/LORE.md section 8): its title and how
	## much of it has been heard beside the two tabs, then a row for each place a line comes back to
	## them. Five rows stand in the column; on a shorter screen they scroll in it.
	DelversPage._display(DeepUi.label(head, "Memory", 30, DeepUi.PAPER), DeepUi.INK_DEEP).name = "MemoryTitle"
	DelversPage.memory_count(home, head, key)
	DeepUi.spacer(head)
	_tabs(home, head, key)
	var scroll := ScrollContainer.new()
	scroll.name = "MemoryList"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.set_meta("may_scroll", true)
	holder.add_child(scroll)
	var rows := DeepUi.vbox(scroll, 0)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## (As tall as the tallest, three lines of words, so the five stand alike.)
	DelversPage.memory_rows(home, rows, key, width, DeepUi.pt(49.5))

# --- their sockets -----------------------------------------------------------------------------------

static func _sockets(home: Control, character_key: String) -> void:
	## The page right of the rail, on ink (`panel_pt` 0): one row of the way back, the delver
	## (step through with the arrows) and Going down; the sockets as the fight's cards; the count,
	## the luck, how to set one, the browser's tools and Fill; and the vault's stones, scrolling.
	var character: Dictionary = DeepContent.character(character_key)
	var record: Dictionary = home.profile.characters.get(character_key, {"rail": [], "dice": []})
	var sockets: Array = character.get("sockets", [])
	var rail_cap: int = DeepProfile.open_sockets(home.profile, character_key)
	if not DeepProfile.fillable_socket(home.profile, character_key, home._bench_socket) or home._bench_socket >= sockets.size():
		home._bench_socket = -1
	var filled: int = 0
	for index in range(rail_cap):
		if home.rail_skill(record, index) != "":
			filled += 1
	var worn: Dictionary = Roster.worn_stone(home.profile, character_key)
	var at: Dictionary = home.areas(Roster.field_tone(worn), {"panel_pt": 0})
	var work: Control = at.work
	var wbox: Rect2 = at.work_box
	var content := VBoxContainer.new()
	content.name = "LoadoutPage"
	content.add_theme_constant_override("separation", int(DeepUi.pt(6)))
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work.add_child(content)
	content.position = wbox.position
	content.size = wbox.size
	var head := DeepUi.hbox(content, int(DeepUi.pt(8)))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The way back is the key a way back is everywhere, and it goes back where the page was opened from.
	var way: Array = home.sockets_way()
	var back := DeepUi.way_out(str(way[0]), func() -> void:
		DelversPage._pick_order = {}
		home.sockets_back(), true, "", str(way[2]), false, false)
	back.name = "LoadoutBack"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(back)
	DeepUi.spacer(head)
	var owned: Array = DeepProfile.unlocked_characters(home.profile)
	var previous := DeepUi.quiet_button(head, "prev", "", func() -> void: home.step_character(-1), false, 12)
	previous.name = "PrevDelver"
	previous.disabled = owned.size() < 2
	previous.custom_minimum_size = Vector2(DeepUi.pt(DeepUi.PHONE_ICON), DeepUi.pt(DeepUi.PHONE_ICON))
	var named := DeepUi.facet_name(head, str(character.get("name", character_key)), 20, DeepUi.PAPER, DeepUi.family(Roster.field_tone(worn)).shadow)
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var next := DeepUi.quiet_button(head, "next", "", func() -> void: home.step_character(1), false, 12)
	next.name = "NextDelver"
	next.disabled = owned.size() < 2
	next.custom_minimum_size = Vector2(DeepUi.pt(DeepUi.PHONE_ICON), DeepUi.pt(DeepUi.PHONE_ICON))
	DeepUi.spacer(head)
	## Three presets and Save (X3): a tap switches, Save then a slot keeps the sockets there.
	load("res://view/home/presets_row.gd").phone_row(home, head, character_key)
	var going := DeepUi.small_label(head, "Going down", DeepUi.GO_HI, Color(0, 0, 0, 0), 11)
	going.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## The sockets, a card each, and the Birthstone at the end.
	var rail_row := DeepUi.hbox(content, int(DeepUi.pt(5)))
	rail_row.name = "LoadoutSockets"
	rail_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in range(sockets.size()):
		var skill: String = home.rail_skill(record, index)
		var stone: Dictionary = DeepProfile.owned(home.profile, skill) if DeepProfile.fillable_socket(home.profile, character_key, index) and skill != "" else {}
		var card: Control = DelversPage._socket_card(home, rail_row, index, str(sockets[index]), stone, character_key)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RailWarnings.loadout(home, rail_row, character_key)
	var birth: Control = DelversPage._birth_card(home, rail_row, character_key, worn)
	birth.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HomeParts.swap_tile(home, birth, character_key)
	## The count and its luck, how to set one, and the tools.
	var bar := DeepUi.hbox(content, int(DeepUi.pt(6)))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## A locked socket's price pressed once: its question (Unlock / Not yet) takes the bar's place
	## until it is answered (December 5, 2026).
	if str(home._socket_sure) == character_key and DeepEconomy.socket_price(home.profile, character_key) >= 0:
		bar.visible = false
		var ask := DelversPage.socket_ask(home, content, character_key)
		content.move_child(ask, bar.get_index())
	var count := DeepUi.label(bar, "%d of %d set" % [filled, rail_cap], 12, DeepUi.GO_HI if filled >= rail_cap else DeepUi.PAPER)
	count.name = "SetCount"
	count.add_theme_font_override("font", DeepUi.bold_font())
	DescendPage.luck_key(bar, filled)
	var how := DeepUi.label(bar, "tap a socket, then a stone" if home._bench_socket < 0 else "choose a stone for socket %d" % (home._bench_socket + 1), 11, DeepUi.MUTED if home._bench_socket < 0 else DeepUi.GOLD_HI)
	how.name = "SocketsHow"
	DeepUi.spacer(bar)
	var tools := StoneBrowser.toolbar_phone(home, bar, "sockets")
	tools.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := DeepUi.quiet_button(bar, "spark", "Fill", func() -> void: DelversPage.fill_empty(home, character_key), false, 11)
	fill.name = "FillEmpty"
	fill.custom_minimum_size.y = DeepUi.pt(30)
	fill.tooltip_text = "Puts the best-graded stone that fits into each empty socket."
	fill.disabled = filled >= rail_cap or home.profile.get("vault", {}).is_empty()
	## The vault's stones, nine a row, scrolling.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.set_meta("may_scroll", true)
	content.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "LoadoutStones"
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", int(DeepUi.pt(5)))
	grid.add_theme_constant_override("v_separation", int(DeepUi.pt(5)))
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	home.wire(scroll, {}, Callable(), func(data: Dictionary) -> bool:
		return str(data.get("kind", "")) == "loadout_stone" and int(data.get("from_socket", -1)) >= 0,
		func(data: Dictionary) -> void:
			home.set_socket.call_deferred(character_key, int(data.from_socket), null, "ui_back"))
	## Those that fit the picked socket first, and the order kept while stones are set (K1).
	var stones: Array = DelversPage.pick_order(home, character_key, StoneBrowser.sorted(home, home.profile.get("vault", {}).values(), "sockets"))
	if not home._socket_ready.is_empty():
		for index in range(stones.size()):
			if str(stones[index].skill) == home._socket_ready:
				stones.push_front(stones.pop_at(index))
				break
	if stones.is_empty():
		DeepUi.label(grid, "The vault is empty." if home.profile.get("vault", {}).is_empty() else "No kept stone matches.", 13, DeepUi.DIM)
	for stone in stones:
		var chosen_key: String = str(stone.skill)
		var in_rail: bool = false
		for index in range(rail_cap):
			in_rail = in_rail or home.rail_skill(record, index) == chosen_key
		var fits: bool = DelversPage.pick_refusal(home, character_key, chosen_key).is_empty()
		var tile := StoneCard.tile(grid, stone, DeepUi.pt(44))
		## A long name at 11 points or on two lines, not cut (November 20, 2026).
		HomeParts.phone_caption(tile)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.modulate = Color(1, 1, 1, 1.0 if fits else 0.3)
		if in_rail:
			home.tile_mark(tile, "check", DeepUi.GOOD, "Already set")
		DelversPage.mark_opal(home, tile, character_key, chosen_key)
		var shown_stone: Dictionary = stone
		## Held, the picture's card says what it does; its Details is the close look, with "Set in socket N".
		DelversPage.dress_pick(home, tile, character_key, shown_stone, fits)
		var thumb: Variant = tile.get_meta("thumb", null)
		home.wire(tile, {"kind": "loadout_stone", "skill": chosen_key, "from_socket": -1}, func() -> Control: return Thumbs.GemThumb.new(shown_stone, DeepUi.pt(40)), Callable(), Callable())
		## A tap sets it: in the picked socket, or, with none picked, the first empty one it fits.
		tile.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				tile.set_meta("press_at", event.global_position)
			if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or event.pressed or Tips.held(tile):
				return
			if thumb is Control and is_instance_valid(thumb) and Tips.held(thumb):
				return
			var target: int = home._bench_socket if home._bench_socket >= 0 and fits else DelversPage._empty_fit(home, character_key, chosen_key)
			if target >= 0:
				home.set_socket(character_key, target, chosen_key, "dice_lock")
			elif event.global_position.distance_to(tile.get_meta("press_at", event.global_position)) <= Tips.HOLD_SLIP:
				## Said, not swallowed: a greyed stone tapped did nothing (November 20, 2026). Not
				## the lift that ends a scroll of the list.
				home.refuse_at(tile, DelversPage.set_refusal(home, character_key, chosen_key)))
