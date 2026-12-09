extends RefCounted
## The vault on the phone (docs/PHONE_UI.md, board home-vault, approved November 7, 2026), in the
## Poster look (November 27, 2026): the stone picked on the color panel beside the rail (its name,
## the jeweller's words, its card that scrolls when it is long, and Socket it, Wheel, Oven and the
## star at the panel's foot), the field re-inked in its gem color; the working area holds the
## views, Find, Unfound, the sort and rarity, the color swatches, and the stones in a grid that
## scrolls. The Unappraised view is the tray's bench (homecoming.gd), laid out for the phone there.

const VaultPage = preload("res://view/home/vault_page.gd")
const StoneBrowser = preload("res://view/home/stone_browser.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const Homecoming = preload("res://view/home/homecoming.gd")
const Tips = preload("res://view/ui/tips.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")

## A tile's edge, the columns of the grid, and the panel's width, in points.
const TILE_PT: float = 52.0
const COLUMNS: int = 5
const PANEL_PT: float = 300.0

static func build(home: Control, content: VBoxContainer) -> void:
	var tray: Array = home.profile.get("tray", [])
	if tray.is_empty() and home._vault_view == "unappraised":
		home._vault_view = "collection"
	if home._vault_view == "unappraised":
		var head := DeepUi.hbox(content, int(DeepUi.pt(8)))
		head.set_meta("swipe_tabs", true)
		_views(home, head, tray)
		Homecoming.bench(home, content, false)
		return
	VaultPage.settle_pick(home)
	var areas: Dictionary = home.areas(VaultPage.pick_tone(home), {"panel_pt": PANEL_PT, "look": VaultPage.pick_look(home)})
	var panel: Control = areas.panel
	var work: Control = areas.work
	var box: Rect2 = areas.work_box
	var column := DeepUi.vbox(work, int(DeepUi.pt(5)))
	column.position = box.position
	column.size = box.size
	## The views, Find and Unfound; the sort and rarity; the swatches: a part of their own.
	var tools := DeepUi.vbox(column, int(DeepUi.pt(4)))
	home.region(tools, "vault_tools", func(holder: Control) -> void: _tools(home, holder, tray))
	var scroller := ScrollContainer.new()
	scroller.name = "VaultScroll"
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroller.set_meta("may_scroll", true)
	column.add_child(scroller)
	var stones := DeepUi.vbox(scroller, 0)
	stones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.region(stones, "vault_stones", func(holder: Control) -> void: _stones(home, holder))
	var lamp := Control.new()
	lamp.name = "VaultLamp"
	lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(lamp)
	home.region(lamp, "vault_lamp", func(holder: Control) -> void: _card(home, holder))

static func _views(home: Control, row: Node, tray: Array) -> void:
	## Collection, and Unappraised with the tray's count; they turn with a sideways flick too.
	for entry in [["collection", "Collection"], ["unappraised", "Unappraised"]]:
		var view: String = str(entry[0])
		if view == "unappraised" and tray.is_empty():
			continue
		var b := DeepUi.tab_button(row, "", str(entry[1]), home._vault_view == view, func() -> void:
			if home._vault_view == view:
				return
			home._vault_view = view
			home._render(), 12, tray.size() if view == "unappraised" else 0)
		b.icon = null
		b.custom_minimum_size.y = DeepUi.pt(34)
		b.name = "VaultCollection" if view == "collection" else "VaultUnappraised"
		var pip: Node = b.get_node_or_null("Count")
		if pip != null:
			pip.name = "VaultTrayPip"

static func _tools(home: Control, holder: Control, tray: Array) -> void:
	var s: Dictionary = StoneBrowser.settings(home, "vault")
	var top := DeepUi.hbox(holder, int(DeepUi.pt(4)))
	top.set_meta("swipe_tabs", true)
	_views(home, top, tray)
	DeepUi.spacer(top)
	var loupe := DeepUi.quiet_button(top, "loupe", "" if str(s.query).is_empty() else str(s.query).left(10), func() -> void: StoneBrowser._search_panel(home, "vault"), false, 12)
	loupe.name = "Find"
	loupe.tooltip_text = "Find a stone: a skill, an inclusion, a mine, a word"
	loupe.custom_minimum_size = Vector2(DeepUi.pt(40), DeepUi.pt(34))
	var ghosts: CheckButton = StoneBrowser.unfound_switch(home, top, "vault", s)
	DeepUi.set_text_size(ghosts, 12)
	ghosts.custom_minimum_size.y = DeepUi.pt(34)
	var second := DeepUi.hbox(holder, int(DeepUi.pt(4)))
	StoneBrowser.sort_controls(home, second, "vault", s)
	StoneBrowser.rarity_dropdown(home, second, "vault", s)
	DeepUi.spacer(second)
	var owned: int = home.profile.get("vault", {}).size()
	var total: int = DeepProfile.known_skills(home.profile).size()
	## Named for VaultPage.recount, which tells it again once a haul is settled.
	var count := DeepUi.label(second, "%d of %d owned" % [owned, total], 11, DeepUi.MUTED)
	count.name = "VaultOwned"
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var swatches: HBoxContainer = StoneBrowser.swatches(home, holder, "vault", s)
	swatches.add_theme_constant_override("separation", int(DeepUi.pt(3)))
	for swatch in swatches.get_children():
		(swatch as Control).custom_minimum_size = Vector2(DeepUi.pt(40), DeepUi.pt(32))
		(swatch as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func _stones(home: Control, holder: Control) -> void:
	## The kept stones, and the places of the ones not kept yet, five to a row.
	var settings: Dictionary = StoneBrowser.settings(home, "vault")
	var kept: Array = StoneBrowser.sorted(home, home.profile.get("vault", {}).values(), "vault")
	var held: Dictionary = DeepProfile.owned(home.profile, home._vault_pick)
	if not kept.is_empty() and (home._vault_pick.is_empty() or (not held.is_empty() and not StoneBrowser.passes(held, settings))):
		home._vault_pick = str(kept[0].get("skill", ""))
		if home.region_holder("vault_lamp") != null:
			home.redraw(["vault_lamp"])
	var grid := GridContainer.new()
	grid.name = "VaultGrid"
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", int(DeepUi.pt(4)))
	grid.add_theme_constant_override("v_separation", int(DeepUi.pt(4)))
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(grid)
	var entries: Array = kept.map(func(stone: Dictionary) -> Dictionary: return {"skill": str(stone.get("skill", "")), "state": "owned", "stone": stone})
	if bool(settings.ghosts) and str(settings.query).strip_edges().is_empty() and str(settings.rarity).is_empty():
		for entry in DeepProfile.vault_grid(home.profile):
			if str(entry.state) == "owned":
				continue
			var color: String = str(DeepContent.skill(str(entry.skill)).get("color", "WHITE"))
			if settings.colors.is_empty() or settings.colors.has(color):
				entries.append(entry)
	if entries.is_empty():
		DeepUi.wrap(holder, "No stone matches.%s" % ("" if settings.colors.is_empty() else " Tap a picked swatch again to show every color."), 12, DeepUi.MUTED)
	for index in range(entries.size()):
		_tile(home, grid, entries[index])

static func _tile(home: Control, grid: GridContainer, entry: Dictionary) -> void:
	var key: String = str(entry.skill)
	var tile := VaultPage.VaultTile.new(entry.get("stone", {}), key, str(entry.state), key == home._vault_pick)
	tile.custom_minimum_size = Vector2(DeepUi.pt(TILE_PT), DeepUi.pt(TILE_PT) * 1.22)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.fresh = str(entry.state) == "owned" and bool(entry.stone.get("fresh", false))
	tile.favorite = DeepProfile.favorites(home.profile).has(key)
	tile.set_meta("skill", key)
	tile.set_meta("entry", entry)
	grid.add_child(tile)
	## On the phone a tap, not a press: a lift far from where the finger came down ends a drag or
	## a scroll (X18), and a hold is the close look.
	tile.chosen.connect(func() -> void: pass)
	## A kept stone's held card offers Details, the close look a right-click gives on the desk: it
	## had only Close, and said to hold for details inside the card the hold opened (December 5,
	## 2026; Tips drops that line on the phone).
	if str(entry.state) == "owned":
		var shown: Dictionary = entry.get("stone", {})
		Tips.hold(tile, func() -> void: load("res://view/inspect/inspector.gd").stone(shown))
	tile.gui_input.connect(func(event: InputEvent) -> void:
		if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			tile.set_meta("press_at", event.global_position)
			return
		if event.global_position.distance_to(tile.get_meta("press_at", event.global_position)) > Tips.HOLD_SLIP or load("res://view/ui/swipe.gd").flicked():
			return
		if not Tips.held(tile):
			DeepAudio.play("ui_tap", {"volume": 0.7})
			if tile.fresh and DeepProfile.unfresh(home.profile, key):
				home.touch()
			home._vault_pick = key
			if not home.redraw(["vault_stones", "vault_lamp"]):
				home._render())

static func _card(home: Control, holder: Control) -> void:
	## The stone picked on the panel: its name, the jeweller's words, its card (scrolling when it
	## is long), and Socket it, Wheel, Oven and the star at the foot.
	var shown: Dictionary = DeepProfile.owned(home.profile, home._vault_pick)
	home.set_tone(VaultPage.pick_tone(home), VaultPage.pick_look(home))
	var box: Rect2 = home._panel_box
	var room: float = box.size.x
	var column := DeepUi.vbox(holder, int(DeepUi.pt(4)))
	column.position = box.position
	column.size = box.size
	if shown.is_empty() and home.profile.get("seen", []).has(home._vault_pick):
		VaultPage._reference(home, column, home._vault_pick)
		return
	if shown.is_empty() and DeepProfile.known_skills(home.profile).has(home._vault_pick):
		VaultPage._unfound(home, column, home._vault_pick)
		return
	if shown.is_empty():
		var plate := DeepUi.plate(column, null, DeepUi.pt(10), DeepUi.pt(5))
		DeepUi.facet_name(plate, "The vault", 24, DeepUi.PAPER, DeepUi.INK_DEEP)
		DeepUi.wrap(column, "Stones you keep come here, one per skill.", 13, DeepUi.PAPER)
		return
	var fam: Dictionary = DeepUi.family(VaultPage.pick_tone(home))
	var skill: String = str(shown.get("skill", ""))
	var named := DeepUi.facet_name(column, DeepUi.skill_name(shown), VaultPage.name_size(DeepUi.skill_name(shown), room, 34), DeepUi.PAPER, DeepUi.INK)
	named.name = "BigName"
	named.clip_text = true
	var strip := DeepUi.title_strip(column, VaultPage._jeweller(shown), 18)
	strip.name = "TitleStrip"
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.set_meta("may_scroll", true)
	column.add_child(scroll)
	var card := DeepUi.plate(scroll, fam.field, DeepUi.pt(8), DeepUi.pt(4))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## Everything in the card held to the panel's width (less the plate's padding and its shadow).
	var inner: float = room - DeepUi.pt(16) - DeepUi.pt(10)
	var inside := DeepUi.vbox(card, int(DeepUi.pt(4)))
	var top := DeepUi.hbox(inside, int(DeepUi.pt(8)))
	var picture: Control = StoneCard.picture(top, shown, DeepUi.pt(56))
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var fires := DeepUi.vbox(top, int(DeepUi.pt(2)))
	fires.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.small_label(fires, "Fires on", DeepUi.DIM, Color(0, 0, 0, 0), 11)
	var described: Dictionary = DeepPatterns.describe(DeepStone.skill_of(shown).get("trigger", {"kind": "always"}), int(DeepStone.effective(shown, {}).cut_step))
	DiceIcons.build(fires, described, DeepUi.pt(16), DeepUi.PAPER)
	DeepUi.wrap(fires, str(described.get("words", "")), 11, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, inner - DeepUi.pt(66))
	DeepUi.small_label(inside, "Does", DeepUi.DIM, Color(0, 0, 0, 0), 11)
	DeepUi.effect_text(inside, DeepStone.text(shown, {}), 13, DeepUi.PAPER, true, inner)
	for line in DeepStone.proc_lines(shown, {}):
		var proc := DeepUi.stat(inside, "spark", str(line.text), DeepUi.GO_HI if bool(line.sure) else DeepUi.GOLD_HI, 11)
		VaultPage._wrap_words(proc, inner - DeepUi.pt(20))
	for key in shown.get("inclusions", []):
		var inclusion: Dictionary = DeepContent.inclusion(str(key))
		DeepUi.wrap(inside, "%s: %s" % [str(inclusion.get("name", key)), str(inclusion.get("text", ""))], 11, VaultPage.INCLUSION_TONE, HORIZONTAL_ALIGNMENT_LEFT, inner)
	if DeepStone.skill_of(shown).get("flawless", null) is Dictionary:
		var lit: bool = bool(DeepStone.effective(shown, {}).flawless)
		var flaw := DeepUi.hbox(inside, int(DeepUi.pt(4)))
		DeepUi.icon(flaw, "star" if lit else "star_line", DeepUi.pt(12), DeepUi.GOLD_HI if lit else DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		DeepUi.effect_text(flaw, "Flawless: " + DeepStone.flawless_text(shown, {}), 11, DeepUi.GOLD_HI if lit else DeepUi.MUTED, false, inner - DeepUi.pt(18))
	_numbers(home, inside, shown)
	var where: String = VaultPage._found_words(shown)
	if not where.is_empty():
		VaultPage._wrap_words(DeepUi.stat(inside, "map", where, DeepUi.MUTED, 11), inner - DeepUi.pt(20))
	VaultPage._wearers(home, inside, skill, 11)
	## Wheel, Oven, Flux and the star over Socket it, the green one, the panel's width at its
	## foot: five keys abreast did not fit the panel at a finger's size.
	var keys := DeepUi.hbox(column, int(DeepUi.pt(6)))
	var actions := DeepUi.hbox(column, int(DeepUi.pt(6)))
	var current: String = str(home.profile.get("current_character", DeepContent.starter_character()))
	var socket := DeepUi.go_button(actions, "target", "Socket it", func() -> void:
		home.edit_loadout(current, VaultPage._first_fit(home, current, skill), skill))
	socket.name = "SocketIt"
	socket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	socket.tooltip_text = "Open %s's sockets with this stone ready to set" % DeepContent.character_title(current)
	## On an ink plate, as the desk's: a green stone's field would swallow it.
	home.ink_under_go(actions)
	actions = keys
	for entry in VaultPage.MACHINE_KEYS:
		var kind: String = str(entry[0])
		var b := DeepUi.quiet_button(actions, str(entry[1]), str(entry[2]), func() -> void:
			home._rework_pick = skill
			home._market_view = str(DeepEconomy.MACHINE_VIEWS[kind])
			home.open("market", true), true, 12)
		b.name = "Vault" + str(entry[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var refusal: String = DeepEconomy.rework_refusal(home.profile, skill, kind)
		b.disabled = not refusal.is_empty() and not refusal.begins_with("That costs")
		b.tooltip_text = refusal if b.disabled else {"cut": "Recut it on the Wheel", "clarity": "Fire it in the Oven", "carat": "Grow it in the Flux, or it shatters"}.get(kind, "")
		Tips.attach(b, func() -> Control: return load("res://view/ui/plates.gd").words(str(entry[2]), b.tooltip_text))
	var star := VaultPage._favorite_star(home, actions, skill)
	var face := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 5.0, 0.0)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		star.add_theme_stylebox_override(state, face)
	## The Icon tier (review B1): 28 points drawn, reaching to 44.
	star.custom_minimum_size = Vector2(DeepUi.pt(DeepUi.PHONE_ICON), DeepUi.pt(DeepUi.PHONE_ICON))
	star.add_theme_constant_override("icon_max_width", int(DeepUi.pt(18)))
	DeepUi.finger_reach(star)
	home.enter(card, 0.05)

static func _numbers(home: Control, parent: Node, stone: Dictionary) -> void:
	## Its numbers two by two: carat, Cut, Clarity, grade and worth.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", int(DeepUi.pt(10)))
	grid.add_theme_constant_override("v_separation", int(DeepUi.pt(2)))
	parent.add_child(grid)
	var grade: Dictionary = DeepStone.grade(stone)
	var rows: Array = [["Carat", "%d of %d ct" % [int(stone.get("carat", 1)), DeepStone.carat_max()]], ["Cut", DeepContent.cut_name(int(stone.get("cut", 0)))],
		["Clarity", DeepContent.clarity_name(int(stone.get("clarity", 0)))], ["Grade", "%s %d" % [str(grade.name), int(grade.score)]], ["Worth", str(DeepStone.value(stone))]]
	for row in rows:
		var cell := DeepUi.hbox(grid, int(DeepUi.pt(4)))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeepUi.small_label(cell, str(row[0]), DeepUi.DIM, Color(0, 0, 0, 0), 11)
		var value := DeepUi.label(cell, str(row[1]), 12, DeepUi.PAPER)
		value.add_theme_font_override("font", DeepUi.bold_font())
