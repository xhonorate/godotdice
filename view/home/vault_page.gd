extends RefCounted
## The vault: one stone per skill, and one of the two lists in the workshop allowed to scroll.
## The Poster layout (November 27, 2026, build/poster_impl/targets/vault.png): the stone picked
## stands large on the color panel at the left, the field re-inked in its own gem color (its big
## name, the jeweller's words on the title strip, the stone on a faceted plate, what it fires on
## and what it does, its numbers, and Socket it, the Wheel, the Oven and the star); the working
## area at the right holds Find, the views, the color swatches, Unfound, the sort and rarity, and
## the grid of every skill, seven abreast. While anything waits on the tray, the Unappraised view
## shows it on the haul's table, the whole page wide.

const StoneBrowser = preload("res://view/home/stone_browser.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const GemView = preload("res://view/gems/gem_view.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const Homecoming = preload("res://view/home/homecoming.gd")
const Roster = preload("res://view/home/roster.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")

const TILE: int = 84
## About a row of tiles: the grid fills two of these a frame.
const COLUMNS: int = 7
## The panel's parts (the mockup's rhythm, in the panel's own coordinates): the stone's plate,
## the card of what it does beside it, the card of its numbers under both.
const PIC := Rect2(26, 332, 236, 300)
const INFO := Rect2(284, 332, 386, 300)
const STATS := Rect2(26, 650, 644, 106)
## The working area's rows: Find on the top row, the views and swatches, the sort, then the grid.
const FIND := Rect2(0, 22, 372, 48)
const TOOLS_Y: float = 86.0
const SORT_Y: float = 142.0
const GRID_Y: float = 192.0
const TILE_SIZE := Vector2(98, 122)
const TILE_GAP: int = 8
## The violet an inclusion is written in.
const INCLUSION_TONE := Color("c58bff")

static func build(home: Control, content: VBoxContainer) -> void:
	if DeepUi.phone:
		load("res://view/phone/vault_phone.gd").build(home, content)
		return
	var tray: Array = home.profile.get("tray", [])
	if tray.is_empty() and home._vault_view == "unappraised":
		home._vault_view = "collection"
	if home._vault_view == "unappraised":
		## The tray on the haul's table, the working area the whole width right of the rail (no
		## panel: the table shows the stone it is reading itself), as coming home lays it; the
		## views on the top row.
		## The table seats itself across the two areas (HaulTable._seat): the stone looked at on
		## the panel, the cards in the working area.
		var tray_areas: Dictionary = home.areas(HomeParts.page_tone("vault"))
		var head := DeepUi.hbox(tray_areas.work, 8)
		head.name = "VaultViews"
		head.position = Vector2(0, 22)
		head.size = Vector2(380, 48)
		_views(home, head, tray)
		home.enter(head)
		Homecoming.bench(home, content, false)
		return
	settle_pick(home)
	var areas: Dictionary = home.areas(pick_tone(home), {"look": pick_look(home)})
	var panel: Control = areas.panel
	var work: Control = areas.work
	var work_box: Rect2 = areas.work_box
	## Find on the top row, where the gold and the seats leave room.
	var find := DeepUi.hbox(work, 0)
	find.name = "VaultFind"
	find.position = FIND.position
	find.size = FIND.size
	_find(home, find)
	## The views, the swatches, Unfound, and under them the sort: a part of their own (see
	## home.region), drawn again with a filter.
	var tools := DeepUi.vbox(work, 8)
	tools.name = "VaultTools"
	tools.position = Vector2(0, TOOLS_Y)
	tools.size = Vector2(work_box.size.x, GRID_Y - TOOLS_Y - 8.0)
	home.region(tools, "vault_tools", func(holder: Control) -> void: _tools(home, holder))
	## The grid, the one list here allowed to scroll (its fade at the foot is the mockup's).
	var scroller := ScrollContainer.new()
	scroller.name = "VaultScroll"
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.set_meta("may_scroll", true)
	scroller.position = Vector2(0, GRID_Y)
	scroller.size = Vector2(work_box.size.x, work_box.end.y - GRID_Y)
	work.add_child(scroller)
	var stones := DeepUi.vbox(scroller, 0)
	stones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.region(stones, "vault_stones", func(holder: Control) -> void: _stones(home, holder))
	## The stone on show: drawn after the stones, which may move the pick to one a filter shows.
	var lamp := Control.new()
	lamp.name = "VaultLamp"
	lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(lamp)
	home.region(lamp, "vault_lamp", func(holder: Control) -> void: _lamp(home, holder))

static func place_status(home: Control) -> Dictionary:
	## The Vault's line on the menu and the rail: how much of the collection is kept, what waits
	## on the tray; its badge the tray's count, else a dot for stones not looked at yet.
	var kept: int = home.profile.get("vault", {}).size()
	var known: int = DeepProfile.known_skills(home.profile).size()
	var waiting: int = home.profile.get("tray", []).size()
	var line: String = "%d of %d gems" % [kept, known] + (" · %d to appraise" % waiting if waiting > 0 else "")
	var badge: int = waiting
	if badge == 0 and DeepProfile.fresh_count(home.profile) > 0:
		badge = DeepProfile.fresh_count(home.profile)
	return {"line": line, "badge": badge}

# --- the pick and its tone ---------------------------------------------------------------------------

static func settle_pick(home: Control) -> void:
	## The stone on show, settled before the page is laid: the first kept stone the filters show
	## when nothing is picked or a filter hides the one picked (a skill not kept stays picked).
	var settings: Dictionary = StoneBrowser.settings(home, "vault")
	var kept: Array = StoneBrowser.sorted(home, home.profile.get("vault", {}).values(), "vault")
	var held: Dictionary = DeepProfile.owned(home.profile, home._vault_pick)
	if not kept.is_empty() and (home._vault_pick.is_empty() or (not held.is_empty() and not StoneBrowser.passes(held, settings))):
		home._vault_pick = str(kept[0].get("skill", ""))

static func pick_tone(home: Control) -> Variant:
	## The panel's color: the gem color of the stone (or the skill) on show; the Vault's own violet
	## with nothing picked. A Transcendent stone reads as its first color, an opal as the opal.
	var key: String = home._vault_pick
	if key.is_empty():
		return null
	var held: Dictionary = DeepProfile.owned(home.profile, key)
	if not held.is_empty():
		return DeepStone.color(held)
	var color: String = str(DeepContent.skill(key).get("color", ""))
	return color if not color.is_empty() else null

static func pick_look(home: Control) -> String:
	## The panel's special field (CaveBackdrop.LOOKS; owner, December 2, 2026): a Transcendent
	## stands on its own night, an opal on play of color, a white stone on glass.
	var key: String = home._vault_pick
	if key.is_empty():
		return ""
	var held: Dictionary = DeepProfile.owned(home.profile, key)
	var skill: Dictionary = DeepStone.skill_of(held) if not held.is_empty() else DeepContent.skill(key)
	if str(skill.get("rarity", "")) == DeepContent.TRANSCENDENT:
		return "transcendent"
	match str(pick_tone(home)):
		DeepContent.OPAL: return "opal"
		"WHITE": return "diamond"
	return ""

static func _family(home: Control) -> Dictionary:
	var tone: Variant = pick_tone(home)
	return DeepUi.family(tone if tone != null else HomeParts.page_tone("vault"))

# --- the working area --------------------------------------------------------------------------------

static func _find(home: Control, holder: Control) -> void:
	## The search: it waits a beat after the last keystroke, then draws only the stones again, so
	## the box keeps its focus.
	var s: Dictionary = StoneBrowser.settings(home, "vault")
	var edit: LineEdit = DeepUi.search_box(holder, "a skill, an inclusion, a mine, a word…")
	edit.name = "Search_vault"
	edit.text = str(s.query)
	(edit.get_parent().get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wait := Timer.new()
	wait.one_shot = true
	wait.wait_time = 0.3
	edit.add_child(wait)
	wait.timeout.connect(func() -> void:
		StoneBrowser.settings(home, "vault").query = edit.text
		home._pages["vault_page"] = 0
		if not home.redraw(["vault_stones"]):
			home.set_meta("browse_focus", "vault")
			home._render())
	edit.text_changed.connect(func(_text: String) -> void: wait.start())
	if str(home.get_meta("browse_focus", "")) == "vault":
		home.remove_meta("browse_focus")
		edit.call_deferred("grab_focus")
		edit.set_deferred("caret_column", edit.text.length())

static func _views(home: Control, row: Node, tray: Array) -> void:
	## Collection, and Unappraised with the tray's count while anything waits on it.
	for entry in [["collection", "chest", "Collection"], ["unappraised", "loupe", "Unappraised"]]:
		var view: String = str(entry[0])
		if view == "unappraised" and tray.is_empty():
			continue
		var b := DeepUi.tab_button(row, str(entry[1]), str(entry[2]), home._vault_view == view, func() -> void:
			if home._vault_view == view:
				return
			home._vault_view = view
			home._render(), 15, tray.size() if view == "unappraised" else 0)
		## Words alone, as the mockup's tabs: the row has no room for a mark on each.
		b.icon = null
		b.custom_minimum_size.y = 46
		b.name = "VaultCollection" if view == "collection" else "VaultUnappraised"
		b.tooltip_text = "Every skill, kept or not" if view == "collection" else "%s waiting on the tray to be appraised and kept, sold, or turned in" % DeepUi.plural(tray.size(), "stone")
		var pip: Node = b.get_node_or_null("Count")
		if pip != null:
			pip.name = "VaultTrayPip"

static func _tools(home: Control, holder: Control) -> void:
	var s: Dictionary = StoneBrowser.settings(home, "vault")
	var tray: Array = home.profile.get("tray", [])
	var top := DeepUi.hbox(holder, 8)
	_views(home, top, tray)
	StoneBrowser.swatches(home, top, "vault", s)
	DeepUi.spacer(top)
	StoneBrowser.unfound_switch(home, top, "vault", s)
	var second := DeepUi.hbox(holder, 8)
	StoneBrowser.sort_controls(home, second, "vault", s)
	StoneBrowser.rarity_dropdown(home, second, "vault", s)
	DeepUi.spacer(second)
	var owned: int = home.profile.get("vault", {}).size()
	var total: int = DeepProfile.known_skills(home.profile).size()
	var count := DeepUi.label(second, "%d of %d gems owned" % [owned, total], 15, DeepUi.MUTED)
	count.name = "VaultOwned"
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var meter := HomeParts.lean_bar(second, 8.0, _family(home).field, DeepUi.SLATE_HI)
	meter.name = "VaultOwnedMeter"
	meter.custom_minimum_size = Vector2(96, 8)
	meter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.set_values(float(owned) / float(maxi(1, total)))
	StoneBrowser.layout_toggle(home, second, "vault", s)
	home.enter(holder, 0.18)

static func recount(home: Control) -> void:
	## The count, its meter and the tray's badge told again where they stand, without a redraw: a
	## haul settled on the Unappraised view left "13 of 105 gems owned" and a tray count of 1
	## beside a report of 14 and an empty tray (November 20, 2026).
	var owned: int = home.profile.get("vault", {}).size()
	var total: int = DeepProfile.known_skills(home.profile).size()
	var label: Node = home.find_child("VaultOwned", true, false)
	if label is Label:
		(label as Label).text = ("%d of %d owned" if DeepUi.phone else "%d of %d gems owned") % [owned, total]
	var meter: Node = home.find_child("VaultOwnedMeter", true, false)
	if meter != null and meter.has_method("set_values"):
		meter.call("set_values", float(owned) / float(maxi(1, total)))
	var pip: Node = home.find_child("VaultTrayPip", true, false)
	var waiting: int = home.profile.get("tray", []).size()
	if pip != null:
		if pip.has_method("set_count"):
			pip.call("set_count", waiting)
		elif waiting == 0:
			pip.queue_free()

static func _stones(home: Control, holder: Control) -> void:
	## The kept stones (and the places of the ones not kept yet), as tiles or as rows.
	var settings: Dictionary = StoneBrowser.settings(home, "vault")
	var kept: Array = StoneBrowser.sorted(home, home.profile.get("vault", {}).values(), "vault")
	var held: Dictionary = DeepProfile.owned(home.profile, home._vault_pick)
	if not kept.is_empty() and (home._vault_pick.is_empty() or (not held.is_empty() and not StoneBrowser.passes(held, settings))):
		home._vault_pick = str(kept[0].get("skill", ""))
		## A filter hid the stone on show: the panel follows the list. On a full render the lamp
		## region is not registered yet and is drawn after this with the new pick.
		if home.region_holder("vault_lamp") != null:
			home.redraw(["vault_lamp"])
	if str(settings.layout) == "list":
		StoneBrowser.table(home, holder, kept, {"context": "vault", "picked": home._vault_pick, "compact": true, "on_pick": func(stone: Dictionary) -> void:
			var was: String = home._vault_pick
			home._vault_pick = str(stone.get("skill", ""))
			if DeepProfile.unfresh(home.profile, home._vault_pick):
				home.touch()
			## The panel drawn again, and only the two rows whose mark moved restyled.
			if not home.redraw(["vault_lamp"]) or not StoneBrowser.repick(home.region_holder("vault_stones"), was, home._vault_pick):
				home._render()})
		if kept.is_empty():
			_none(holder, settings)
		return
	var grid := GridContainer.new()
	grid.name = "VaultGrid"
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", TILE_GAP)
	grid.add_theme_constant_override("v_separation", TILE_GAP)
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
		holder.remove_child(grid)
		grid.free()
		_none(holder, settings)
		return
	## A frame at a time whenever it is drawn, a sort or a search as much as the tab opening.
	_fill(home, grid, entries, 0, COLUMNS * 3 if not home._headless else entries.size())

static func _none(holder: Control, settings: Dictionary) -> void:
	## Nothing passes the filters: said where the stones would be, with the way back.
	var box := DeepUi.vbox(holder, 6)
	DeepUi.gap(box, 18)
	DeepUi.label(box, "No stone matches.", 18, DeepUi.PAPER).add_theme_font_override("font", DeepUi.bold_font())
	var why: Array = []
	if not settings.colors.is_empty():
		why.append("a color swatch is picked")
	if not str(settings.rarity).is_empty():
		why.append("only %s stones are shown" % str(settings.rarity).capitalize())
	if not str(settings.query).strip_edges().is_empty():
		why.append("the search says \"%s\"" % str(settings.query).strip_edges())
	if not why.is_empty():
		DeepUi.wrap(box, "Shown are only the stones that pass: " + ", and ".join(why) + ".", 15, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 600)

static func _fill(home: Control, grid: GridContainer, entries: Array, from: int, per_frame: int) -> void:
	## The grid `per_frame` tiles at a time, a frame apart, so opening the tab never stalls.
	if not is_instance_valid(grid):
		return
	if not grid.is_inside_tree():
		if from == 0:
			grid.tree_entered.connect(func() -> void: _fill(home, grid, entries, from, per_frame), CONNECT_ONE_SHOT)
		return
	var upto: int = mini(entries.size(), from + maxi(1, per_frame))
	for index in range(from, upto):
		_tile(home, grid, entries[index], index)
	if upto < entries.size():
		## Held weakly: a page rebuilt before the grid is full frees it, and the next frame
		## must find it gone rather than call into a freed capture.
		var held: WeakRef = weakref(grid)
		grid.get_tree().process_frame.connect(func() -> void:
			var still: GridContainer = held.get_ref() as GridContainer
			if still != null:
				_fill(home, still, entries, upto, per_frame), CONNECT_ONE_SHOT)

static func _tile(home: Control, grid: Container, entry: Dictionary, index: int) -> Control:
	## One place in the grid: a kept stone's tile, or the mark of one not kept yet.
	var key: String = str(entry.skill)
	var picked: bool = key == home._vault_pick
	var tile: VaultTile
	if str(entry.state) == "owned":
		var stone: Dictionary = entry.stone
		tile = VaultTile.new(stone, key, "owned", picked)
		if bool(stone.get("fresh", false)):
			tile.fresh = true
			tile.mouse_entered.connect(func() -> void:
				if not tile.fresh:
					return
				tile.fresh = false
				tile.queue_redraw()
				if DeepProfile.unfresh(home.profile, key):
					home.touch(), CONNECT_ONE_SHOT)
		tile.mouse_entered.connect(func() -> void: home.hover_stone(tile, stone, {}))
	else:
		tile = VaultTile.new({}, key, str(entry.state), picked)
	tile.favorite = DeepProfile.favorites(home.profile).has(key)
	tile.set_meta("skill", key)
	tile.set_meta("entry", entry)
	grid.add_child(tile)
	tile.chosen.connect(func() -> void:
		DeepAudio.play("ui_tap", {"volume": 0.7})
		_pick(home, key))
	home.enter(tile, 0.012 * mini(index, 40))
	return tile

static func _pick(home: Control, key: String) -> void:
	## A stone picked from the grid: the mark moves and the panel shows it (re-inked in its
	## color). Only those redrawn.
	var was: String = home._vault_pick
	if was == key:
		return
	home._vault_pick = key
	if not home.redraw(["vault_lamp"]):
		home._render()
		return
	_retile(home, was)
	_retile(home, key)

static func _retile(home: Control, key: String) -> void:
	## One tile told again whether it is the one picked, and whether it is a favorite.
	var holder: Control = home.region_holder("vault_stones")
	var grid: Node = holder.get_node_or_null("VaultGrid") if holder != null else null
	if grid == null or key.is_empty():
		return
	for child in grid.get_children():
		if str(child.get_meta("skill", "")) != key or child.is_queued_for_deletion():
			continue
		if child is VaultTile:
			(child as VaultTile).picked = key == home._vault_pick
			(child as VaultTile).favorite = DeepProfile.favorites(home.profile).has(key)
			(child as VaultTile).queue_redraw()
		return

class VaultTile extends Control:
	## A place in the vault's grid (the mockup's `.qfv-tile`): a leaning slate plate; a kept stone
	## its carat at the top left, NEW at the top right until looked at, its picture and its name
	## in the display face; the one on show a plate of its own gem color with ink words; a skill
	## not kept a darker plate with its mark (seen) or a question in its color (never found).
	signal chosen
	var stone: Dictionary = {}
	var skill: String = ""
	var state: String = "owned"
	var picked: bool = false
	var fresh: bool = false
	var favorite: bool = false
	var _thumb: Control = null
	var _hover: bool = false
	var _focus: bool = false

	func _init(held: Dictionary, key: String, how: String, on: bool) -> void:
		stone = held
		skill = key
		state = how
		picked = on
		custom_minimum_size = TILE_SIZE
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		var named: String = str(DeepContent.skill(key).get("name", key))
		if state == "owned":
			_thumb = Thumbs.GemThumb.new(stone, 64.0)
			_thumb.position = Vector2((TILE_SIZE.x - 64.0) * 0.5, 22.0)
			_thumb.size = Vector2(64, 64)
			_thumb.mouse_filter = Control.MOUSE_FILTER_PASS
			add_child(_thumb)
			tooltip_text = "%s\n%s · %s\nRight-click for details" % [DeepStone.name(stone), str(DeepStone.grade(stone).name), DeepUi.phone_words("Click to show it")]
			_thumb.tooltip_text = tooltip_text
		elif state == "seen":
			tooltip_text = DeepUi.phone_words("%s: seen, not kept.\nClick for a summary." % named)
		else:
			tooltip_text = DeepUi.phone_words("Not yet found.\nClick for where to look.")
		mouse_entered.connect(func() -> void:
			_hover = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hover = false
			queue_redraw())
		focus_entered.connect(func() -> void:
			_focus = not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			queue_redraw())
		focus_exited.connect(func() -> void:
			_focus = false
			queue_redraw())
		resized.connect(_place)

	func _place() -> void:
		## The picture centred in the tile's upper part, whatever the tile's size (the phone's grid).
		if _thumb == null:
			return
		var edge: float = floorf(minf(size.x * 0.66, size.y * 0.52))
		_thumb.size = Vector2(edge, edge)
		_thumb.position = Vector2((size.x - edge) * 0.5, size.y * 0.18)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (event as InputEventMouseButton).pressed:
			accept_event()
			chosen.emit()
		elif event.is_action_pressed("ui_accept"):
			accept_event()
			chosen.emit()

	func _plate(rect: Rect2, lean: float) -> PackedVector2Array:
		return PackedVector2Array([rect.position + Vector2(lean, 0), Vector2(rect.end.x, rect.position.y), rect.end - Vector2(lean, 0), Vector2(rect.position.x, rect.end.y)])

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var fam: Dictionary = DeepUi.family(DeepStone.color(stone) if not stone.is_empty() else str(DeepContent.skill(skill).get("color", "WHITE")))
		var fill: Color = DeepUi.SLATE
		if state != "owned":
			fill = DeepUi.SLATE_LO
		if picked:
			fill = fam.field
		elif _hover:
			fill = DeepUi.LINE if state == "owned" else DeepUi.SLATE
		draw_colored_polygon(_plate(rect, 6.0), fill)
		var bold: Font = DeepUi.bold_font()
		var ink: Color = fam.ink if picked else DeepUi.PAPER
		var small: int = DeepUi.readable(13)
		if state == "owned":
			if not DeepStone.is_birthstone(stone):
				draw_string(bold, Vector2(11, 8 + small * 0.8), "%d ct" % int(stone.get("carat", 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(ink, 0.8) if picked else DeepUi.MUTED)
			if fresh and DeepUi.phone:
				## No room for the word beside the carat on a finger-sized tile: a green bar along
				## its top edge says it is new.
				draw_rect(Rect2(Vector2(6, 0), Vector2(size.x - 6.0, DeepUi.pt(3))), DeepUi.GO_HI)
			elif fresh:
				var words: String = "NEW"
				var wide: float = bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x + 12.0
				var chip := Rect2(Vector2(size.x - 8.0 - wide, 6), Vector2(wide, small + 5.0))
				draw_colored_polygon(_plate(chip, 3.0), DeepUi.INK if picked else DeepUi.GO_HI)
				draw_string(bold, chip.position + Vector2(6, small * 0.86 + 1.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, small, DeepUi.GO_HI if picked else DeepUi.INK)
			var named: String = DeepUi.skill_name(stone)
			var face: Font = DeepUi.display_font()
			var px: int = DeepUi.readable(20)
			while px > DeepUi.min_text() and face.get_string_size(named, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 10.0:
				px -= 1
			var shown: String = named
			while face.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 10.0 and shown.length() > 2:
				shown = shown.left(shown.length() - 2) + "…"
			var w: float = face.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			## Leaning as the display names do: drawn sheared about its baseline.
			var base := Vector2((size.x - w) * 0.5 + 2.0, size.y - 9.0)
			draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.14, 1), base))
			draw_string(face, Vector2.ZERO, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		else:
			var color: String = str(DeepContent.skill(skill).get("color", "WHITE"))
			var hue: Color = fam.field if not picked else fam.ink
			if state == "seen":
				var glyph: Texture2D = GemIcons.texture(GemIcons.emblem(skill), GemIcons.baked_size(48.0))
				var edge: float = 46.0
				draw_texture_rect(glyph, Rect2(Vector2((size.x - edge) * 0.5, 22), Vector2(edge, edge)), false, Color(hue, 0.45 if not picked else 0.9))
				var named: String = str(DeepContent.skill(skill).get("name", skill))
				var px2: int = DeepUi.readable(14)
				var shown2: String = named
				while bold.get_string_size(shown2, HORIZONTAL_ALIGNMENT_LEFT, -1, px2).x > size.x - 10.0 and shown2.length() > 2:
					shown2 = shown2.left(shown2.length() - 2) + "…"
				var w2: float = bold.get_string_size(shown2, HORIZONTAL_ALIGNMENT_LEFT, -1, px2).x
				draw_string(bold, Vector2((size.x - w2) * 0.5, size.y - 12.0), shown2, HORIZONTAL_ALIGNMENT_LEFT, -1, px2, Color(ink, 0.9) if picked else DeepUi.DIM)
			else:
				var face2: Font = DeepUi.display_font()
				var qpx: int = 44
				var qw: float = face2.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, qpx).x
				var qbase := Vector2((size.x - qw) * 0.5, size.y * 0.5 + qpx * 0.34)
				draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.14, 1), qbase))
				draw_string(face2, Vector2.ZERO, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, qpx, Color(hue, 0.55) if not picked else Color(ink, 0.85))
				draw_set_transform_matrix(Transform2D.IDENTITY)
			if DeepUi.color_marks:
				DeepUi.draw_color_mark(self, Vector2(14, 14), 6.0, color, false, false, 0.7)
		if favorite:
			var star: Texture2D = GemIcons.texture("star", GemIcons.baked_size(18.0))
			var at := Vector2(size.x - 24.0, (28.0 if fresh else 6.0))
			draw_texture_rect(star, Rect2(at, Vector2(16, 16)), false, DeepUi.INK if picked else DeepUi.GOLD_HI)
		if _focus and has_focus():
			draw_polyline(_closed(_plate(rect.grow(4.0), 7.0)), DeepUi.PAPER, 3.0, true)

	func _closed(points: PackedVector2Array) -> PackedVector2Array:
		var out := points.duplicate()
		out.append(points[0])
		return out

# --- the panel: the stone on show ---------------------------------------------------------------------

static func _lamp(home: Control, holder: Control) -> void:
	## The stone on show, large on its own color: a kept stone, a skill seen but not kept, a skill
	## never found, or an empty vault.
	var shown: Dictionary = DeepProfile.owned(home.profile, home._vault_pick)
	var tone: Variant = pick_tone(home)
	home.set_tone(tone, pick_look(home))
	if shown.is_empty() and home.profile.get("seen", []).has(home._vault_pick):
		_reference(home, holder, home._vault_pick)
		return
	if shown.is_empty() and DeepProfile.known_skills(home.profile).has(home._vault_pick):
		_unfound(home, holder, home._vault_pick)
		return
	if shown.is_empty():
		home.panel_name(holder, "The vault", name_size("The vault"))
		home.panel_strip(holder, "Nothing kept yet")
		var card := _card(holder, STATS.position - Vector2(0, 318), Vector2(STATS.size.x, 200), tone)
		var box := DeepUi.vbox(card, 10)
		DeepUi.label(box, "Stones you keep come here, one per skill.", 20, DeepUi.PAPER).add_theme_font_override("font", DeepUi.bold_font())
		DeepUi.wrap(box, "Every stone you bring home is appraised on the tray and kept, sold, or turned in. The first of each skill always stays: it is a stone of the collection.", 16, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 560)
		return
	var skill: String = str(shown.get("skill", ""))
	var fam: Dictionary = _family(home)
	home.panel_name(holder, DeepUi.skill_name(shown), name_size(DeepUi.skill_name(shown)))
	home.panel_strip(holder, _jeweller(shown))
	## The stone itself, live, on its faceted plate (the mockup's `.qfv-pic`).
	var plate := Facets.new(fam.shadow)
	plate.position = PIC.position
	plate.size = PIC.size
	holder.add_child(plate)
	var view := GemView.new()
	view.custom_minimum_size = Vector2(200, 200)
	view.position = Vector2((PIC.size.x - 200.0) * 0.5, 60.0)
	view.size = Vector2(200, 200)
	view.call("set_drift", true)
	view.call("set_spin", 0.3)
	view.set("inspectable", true)
	view.call("configure", shown)
	view.call("enable_interaction")
	view.tooltip_text = DeepUi.phone_words("Drag to turn it · right-click for its close look")
	plate.add_child(view)
	home.enter(plate, 0.12)
	_info(home, holder, shown, fam)
	_stats(home, holder, shown, fam)
	_actions(home, holder, shown, skill)

static func _jeweller(stone: Dictionary) -> String:
	## The title strip's words: the stone's grade as a jeweller says it, without the skill's name
	## the big name already shows ("Fair Flawless 3-carat"). A Birthstone says whose it is.
	if DeepStone.is_birthstone(stone):
		return "A Birthstone"
	return "%s %s %d-carat" % [DeepContent.cut_name(int(stone.get("cut", 0))), DeepContent.clarity_name(int(stone.get("clarity", 0))), int(stone.get("carat", 1))]

static func _card(holder: Control, at: Vector2, edge: Vector2, tone: Variant, pad_x: float = 26.0, pad_y: float = 20.0) -> PanelContainer:
	## An ink card on the panel, its hard shadow in the field's shade, held to its box: what is
	## laid in it is fitted to the box before it is built (`_info_level`).
	var card := PanelContainer.new()
	var style := DeepUi.plate_style(tone, 0.0, 12.0)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x - 2.0
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	card.add_theme_stylebox_override("panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.position = at
	card.size = edge
	card.custom_minimum_size = edge
	card.clip_contents = true
	holder.add_child(card)
	return card

class Facets extends Control:
	## The faceted plate a stone (or a Geode) stands on (the mockups' `.qfv-pic` / `.qfm-pic`): an
	## ink octagon cut into four facets of slate, a hard shadow in the field's shade; `window` an
	## inner ink window inset that far (the Market's).
	var shade: Color = DeepUi.INK_DEEP
	var cut_x: float = 0.22
	var cut_y: float = 0.18
	var window: float = 0.0
	var lit: Color = DeepUi.SLATE
	func _init(shadow: Color, cx: float = 0.22, cy: float = 0.18, inset: float = 0.0, top: Color = DeepUi.SLATE) -> void:
		shade = shadow
		cut_x = cx
		cut_y = cy
		window = inset
		lit = top
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _p(x: float, y: float, r: Rect2) -> Vector2:
		return r.position + Vector2(r.size.x * x, r.size.y * y)
	func _octagon(r: Rect2) -> PackedVector2Array:
		return PackedVector2Array([_p(cut_x, 0, r), _p(1.0 - cut_x, 0, r), _p(1, cut_y, r), _p(1, 1.0 - cut_y, r), _p(1.0 - cut_x, 1, r), _p(cut_x, 1, r), _p(0, 1.0 - cut_y, r), _p(0, cut_y, r)])
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var mid := 0.46 if window <= 0.0 else 0.5
		draw_colored_polygon(_octagon(Rect2(Vector2(12, 12), size)), shade)
		draw_colored_polygon(_octagon(r), DeepUi.INK)
		draw_colored_polygon(PackedVector2Array([_p(cut_x, 0, r), _p(1.0 - cut_x, 0, r), _p(0.5, mid, r)]), lit)
		draw_colored_polygon(PackedVector2Array([_p(1.0 - cut_x, 0, r), _p(1, cut_y, r), _p(1, 1.0 - cut_y, r), _p(0.5, mid, r)]), DeepUi.SLATE_LO if window <= 0.0 else DeepUi.SLATE)
		draw_colored_polygon(PackedVector2Array([_p(0, cut_y, r), _p(cut_x, 0, r), _p(0.5, mid, r), _p(0, 1.0 - cut_y, r)]), DeepUi.SLATE_LO)
		draw_colored_polygon(PackedVector2Array([_p(0, 1.0 - cut_y, r), _p(0.5, mid, r), _p(1, 1.0 - cut_y, r), _p(1.0 - cut_x, 1, r), _p(cut_x, 1, r)]), DeepUi.INK_DEEP)
		if window > 0.0:
			draw_colored_polygon(_octagon(r.grow(-window)), DeepUi.INK)

static func _info_level(stone: Dictionary, width: float, height: float) -> int:
	## How much the card of what a stone does can say in its box: 0 everything at full size; 1 a
	## size smaller; 2 the inclusions a line each (whole on hover and on a hold); 3 the inclusions
	## by name alone. Worked out from the fonts before anything is built, so the card never grows.
	for level in range(4):
		if _info_height(stone, width, level) <= height:
			return level
	return 3

static func _lines(text: String, px: int, width: float, font: Font) -> int:
	var tall: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, px).y
	return maxi(1, int(ceilf(tall / maxf(1.0, font.get_height(px)) - 0.05)))

static func _info_height(stone: Dictionary, width: float, level: int) -> float:
	## The card's children one under the other, each as tall as its lines, 8 apart (the card's
	## column), a few pixels spare.
	var body: Font = DeepUi.body_font()
	var bold: Font = DeepUi.bold_font()
	var label_px: int = DeepUi.readable(13)
	var words_px: int = DeepUi.readable(16 if level == 0 else 15)
	var does_px: int = DeepUi.readable(18 if level == 0 else 16)
	var small_px: int = DeepUi.readable(15 if level == 0 else 14)
	var line := func(px: int, font: Font) -> float: return ceilf(font.get_height(px)) + 1.0
	var parts: Array = []
	var described: Dictionary = DeepPatterns.describe(DeepStone.skill_of(stone).get("trigger", {"kind": "always"}), int(DeepStone.effective(stone, {}).cut_step))
	parts.append(line.call(label_px, bold))
	var tag_w: float = 104.0
	parts.append(maxf(34.0, float(_lines(str(described.get("words", "")), words_px, width - tag_w - 12.0, bold)) * line.call(words_px, bold)))
	parts.append(4.0)
	parts.append(line.call(label_px, bold))
	parts.append(float(_lines(_plain(DeepStone.text(stone, {})), does_px, width, bold)) * line.call(does_px, bold))
	for entry in DeepStone.proc_lines(stone, {}):
		parts.append(float(_lines(str(entry.text), small_px, width - 28.0, bold)) * line.call(small_px, bold))
	var inside: Array = stone.get("inclusions", [])
	if not inside.is_empty():
		if level >= 3:
			parts.append(line.call(small_px, body) + 10.0)
		else:
			for key in inside:
				var inclusion: Dictionary = DeepContent.inclusion(str(key))
				var said: String = "%s: %s" % [str(inclusion.get("name", key)), str(inclusion.get("text", ""))]
				parts.append(line.call(small_px, body) if level >= 2 else float(_lines(said, small_px, width, body)) * line.call(small_px, body))
	if DeepStone.skill_of(stone).get("flawless", null) is Dictionary:
		parts.append(18.0 + float(_lines("Flawless: " + DeepStone.flawless_text(stone, {}), small_px, width - 62.0, bold)) * line.call(small_px, bold))
	var total: float = 8.0 * float(parts.size() - 1) + 6.0
	for part in parts:
		total += float(part)
	return total

static func name_size(text: String, room: float = 600.0, most: int = 178) -> int:
	## The big name's size, stepped down until the leaning capitals and their shadow fit `room`.
	var face: Font = DeepUi.display_font()
	var px: int = most
	while px > 56 and face.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x * 1.04 + float(px) * 0.3 > room:
		px -= 4
	return px

static func _plain(text: String) -> String:
	## Effect text without its markup, for measuring.
	var regex := RegEx.new()
	regex.compile("\\[[^\\]]*\\]")
	return regex.sub(text, "", true)

static func _info(home: Control, holder: Control, stone: Dictionary, fam: Dictionary) -> void:
	## What it fires on and what it does (the mockup's `.qfv-info`), fitted to its box.
	var card := _card(holder, INFO.position, INFO.size, fam.field, 26.0, 22.0)
	card.name = "VaultInfo"
	var width: float = INFO.size.x - 50.0 - 10.0
	var level: int = _info_level(stone, width, INFO.size.y - 44.0)
	var box := DeepUi.vbox(card, 8)
	var skill: Dictionary = DeepStone.skill_of(stone)
	DeepUi.small_label(box, "Fires on", DeepUi.DIM)
	var fires := DeepUi.hbox(box, 12)
	var described: Dictionary = DeepPatterns.describe(skill.get("trigger", {"kind": "always"}), int(DeepStone.effective(stone, {}).cut_step))
	var tag := PanelContainer.new()
	var tag_style := DeepUi.poster_box(DeepUi.SLATE_HI, Color(0, 0, 0, 0), 0.0, 5.0, 0.0)
	tag_style.content_margin_left = 11
	tag_style.content_margin_right = 11
	tag_style.content_margin_top = 3
	tag_style.content_margin_bottom = 3
	tag.add_theme_stylebox_override("panel", tag_style)
	tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tag.mouse_filter = Control.MOUSE_FILTER_PASS
	fires.add_child(tag)
	DiceIcons.build(tag, described, 18, DeepUi.PAPER)
	var said := DeepUi.wrap(fires, str(described.get("words", "")), 16 if level == 0 else 15, DeepUi.PAPER)
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.gap(box, 4)
	DeepUi.small_label(box, "Does", DeepUi.DIM)
	var does := DeepUi.effect_text(box, DeepStone.text(stone, {}), 18 if level == 0 else 16, DeepUi.PAPER, true)
	does.custom_minimum_size.x = width
	var small: int = 15 if level == 0 else 14
	for entry in DeepStone.proc_lines(stone, {}):
		var proc := DeepUi.stat(box, "spark", str(entry.text), DeepUi.GO_HI if bool(entry.sure) else DeepUi.GOLD_HI, small,
			"Carat. An effect that cannot be a fraction happens more often instead of harder.")
		_wrap_words(proc, width - 24.0)
	var inside: Array = stone.get("inclusions", [])
	if level >= 3 and not inside.is_empty():
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 4)
		box.add_child(row)
		for key in inside:
			var capsule := DeepUi.pill(row, StoneCard.inclusion_glyph(str(key)), str(DeepContent.inclusion(str(key)).get("name", key)), INCLUSION_TONE, 14)
			var whole: String = str(key)
			Tips.attach(capsule, func() -> Control: return _inclusion_plate(whole))
			Tips.hold(capsule, Callable())
	else:
		for key in inside:
			var inclusion: Dictionary = DeepContent.inclusion(str(key))
			var read := DeepUi.wrap(box, "%s: %s" % [str(inclusion.get("name", key)), str(inclusion.get("text", ""))], small, INCLUSION_TONE)
			read.custom_minimum_size.x = width
			if level >= 2:
				read.max_lines_visible = 1
				read.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				read.mouse_filter = Control.MOUSE_FILTER_PASS
				var whole: String = str(key)
				Tips.attach(read, func() -> Control: return _inclusion_plate(whole))
				Tips.hold(read, Callable())
	if skill.get("flawless", null) is Dictionary:
		DeepUi.spacer(box, false)
		var lit: bool = bool(DeepStone.effective(stone, {}).flawless)
		var flaw := PanelContainer.new()
		var flaw_style := DeepUi.poster_box(DeepUi.SLATE if lit else DeepUi.SLATE_LO, Color(0, 0, 0, 0), 0.0, 6.0, 0.0)
		flaw_style.content_margin_left = 12
		flaw_style.content_margin_right = 14
		flaw_style.content_margin_top = 9
		flaw_style.content_margin_bottom = 9
		flaw.add_theme_stylebox_override("panel", flaw_style)
		flaw.mouse_filter = Control.MOUSE_FILTER_PASS
		flaw.tooltip_text = "Lit: this stone is Flawless." if lit else "Lit only on a Flawless stone: the Oven can fire one up to it."
		box.add_child(flaw)
		var flaw_row := DeepUi.hbox(flaw, 10)
		DeepUi.icon(flaw_row, "star" if lit else "star_line", 16, DeepUi.GOLD_HI if lit else DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var text := DeepUi.effect_text(flaw_row, "Flawless: " + DeepStone.flawless_text(stone, {}), small, DeepUi.GOLD_HI if lit else DeepUi.MUTED)
		text.custom_minimum_size.x = width - 52.0
	home.enter(card, 0.16)

static func _wrap_words(stat: Control, width: float) -> void:
	## A stat's words wrap at `width` rather than widen the card they stand in.
	for child in stat.get_children():
		if child is Label:
			(child as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(child as Label).custom_minimum_size.x = width
			(child as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func _inclusion_plate(key: String) -> Control:
	var inclusion: Dictionary = DeepContent.inclusion(key)
	return Plates.words(str(inclusion.get("name", key)), str(inclusion.get("text", "")), "Inclusion", INCLUSION_TONE)

static func _stats(home: Control, holder: Control, stone: Dictionary, fam: Dictionary) -> void:
	## Its numbers (the mockup's `.qfv-stats`): carat, Cut, Clarity, grade and worth across, where
	## it was found and whose sockets hold it under them.
	var card := _card(holder, STATS.position, STATS.size, fam.field, 26.0, 12.0)
	card.name = "VaultStats"
	var box := DeepUi.vbox(card, 10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var nums := DeepUi.hbox(box, 20)
	var grade: Dictionary = DeepStone.grade(stone)
	var entries: Array = []
	if DeepStone.is_birthstone(stone):
		entries = [["Grade", str(grade.name), "", "Its grade"], ["Worth", "—", "", "A Birthstone is never sold"]]
	else:
		entries = [["Carat", str(int(stone.get("carat", 1))), " of %d ct" % DeepStone.carat_max(), "Its carat, against the heaviest a stone can be"],
			["Cut", DeepContent.cut_name(int(stone.get("cut", 0))), "", "Its Cut, from %s to %s" % [DeepContent.cut_name(0), DeepContent.cut_name(DeepContent.cuts().size() - 1)]],
			["Clarity", DeepContent.clarity_name(int(stone.get("clarity", 0))), "", "Its Clarity, from the most included to Flawless"],
			["Grade", "%s %d" % [str(grade.name), int(grade.score)], "", "Its grade, out of 100"],
			["Worth", str(DeepStone.value(stone)), "", "What a buyer would pay, in gold"]]
	var value_px: int = 24
	var room: float = STATS.size.x - 52.0 - 42.0 * float(entries.size() - 1)
	while value_px > 18 and _nums_width(entries, value_px) > room:
		value_px -= 2
	for index in range(entries.size()):
		var entry: Array = entries[index]
		if index > 0:
			var rule := ColorRect.new()
			rule.color = DeepUi.LINE
			rule.custom_minimum_size = Vector2(2, 36)
			rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nums.add_child(rule)
		var cell := DeepUi.vbox(nums, 4)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.tooltip_text = str(entry[3])
		DeepUi.small_label(cell, str(entry[0]), DeepUi.DIM)
		var line := DeepUi.hbox(cell, 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var big := DeepUi.label(line, str(entry[1]), value_px, DeepUi.PAPER)
		big.add_theme_font_override("font", DeepUi.bold_font())
		if not DeepUi.headless():
			big.material = DeepUi.lean_material()
		if not str(entry[2]).is_empty():
			var tail := DeepUi.label(line, str(entry[2]), 15, DeepUi.PAPER)
			tail.add_theme_font_override("font", DeepUi.bold_font())
			tail.size_flags_vertical = Control.SIZE_SHRINK_END
	var meta := DeepUi.hbox(box, 26)
	var where: String = _found_words(stone)
	if not where.is_empty():
		var found := DeepUi.hbox(meta, 8)
		found.mouse_filter = Control.MOUSE_FILTER_PASS
		found.tooltip_text = "Where it was found"
		DeepUi.icon(found, "map", 16, DeepUi.MUTED)
		DeepUi.label(found, where, 15, DeepUi.MUTED)
	_wearers(home, meta, str(stone.get("skill", "")), 15)
	home.enter(card, 0.26)

static func _nums_width(entries: Array, px: int) -> float:
	var bold: Font = DeepUi.bold_font()
	var total: float = 0.0
	for entry in entries:
		var value: float = bold.get_string_size(str(entry[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x + bold.get_string_size(str(entry[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(15)).x
		var label: float = bold.get_string_size(str(entry[0]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(13)).x * 1.18
		total += maxf(value, label)
	return total

static func _found_words(stone: Dictionary) -> String:
	## "Found in The Quarry, depth 11"; a Geode's or a contract's stone says so.
	var where: Variant = stone.get("provenance", {})
	if not where is Dictionary or str((where as Dictionary).get("mine", "")).is_empty():
		return ""
	var mine: String = DeepContent.mine_name(str(where.mine))
	match str(where.get("source", "")):
		"geode":
			return "From a Geode of %s" % mine
		"contract":
			return "By contract, %s's rock" % mine
	var out: String = "Found in %s" % mine
	if where.has("depth"):
		out += ", depth %d" % int(where.depth)
	if int(where.get("hazard", 0)) > 0:
		out += " · Hazard %d" % int(where.hazard)
	return out

static func _wearers(home: Control, parent: Node, skill: String, size: int = 12) -> void:
	## Whose sockets it is set in, by portrait.
	var wearing: Array = []
	for key in DeepProfile.unlocked_characters(home.profile):
		if home.profile.characters[key].get("rail", []).has(skill):
			wearing.append(str(key))
	var row := DeepUi.hbox(parent, 6)
	if wearing.is_empty():
		DeepUi.stat(row, "target", "Not in anyone's sockets", DeepUi.MUTED if size > 12 else DeepUi.DIM, size)
		return
	DeepUi.label(row, "In", size, DeepUi.MUTED)
	for key in wearing:
		var face := Roster.Portrait.new(key, Vector2(24, 24), false, false, false, Roster.worn_stone(home.profile, key))
		face.tooltip_text = "In %s's sockets" % DeepContent.character_title(key)
		row.add_child(face)
	DeepUi.label(row, ", ".join(wearing.map(func(k: Variant) -> String: return str(DeepContent.character(str(k)).get("name", k)))) + ("'s sockets" if size > 12 else ""), size, DeepUi.MUTED)

## The Market's machines a vault stone can be sent to from its page: [kind, glyph, name, what it
## does]. The Flux joined the Wheel and the Oven on December 8, 2026.
const MACHINE_KEYS: Array = [["cut", "cut", "Wheel", "Recut its Cut on the Wheel, at the Market"],
	["clarity", "flame", "Oven", "Fire its Clarity in the Oven, at the Market"],
	["carat", "carat", "Flux", "Grow its carat in the Flux, at the Market (or it shatters)"]]

static func _actions(home: Control, holder: Control, stone: Dictionary, skill: String) -> void:
	## Socket it (the green one), the Wheel, the Oven, the Flux and the star.
	var row: HBoxContainer = home.panel_actions(holder)
	var current: String = str(home.profile.get("current_character", DeepContent.starter_character()))
	var socket := DeepUi.go_button(row, "target", "Socket it", func() -> void:
		home.edit_loadout(current, _first_fit(home, current, skill), skill))
	socket.name = "SocketIt"
	socket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	socket.tooltip_text = "Open %s's sockets with this stone ready to set" % DeepContent.character_title(current)
	for entry in MACHINE_KEYS:
		var kind: String = str(entry[0])
		var b := DeepUi.quiet_button(row, str(entry[1]), str(entry[2]), func() -> void:
			home._rework_pick = skill
			home._market_view = str(DeepEconomy.MACHINE_VIEWS[kind])
			home.open("market", true), true)
		b.name = "Vault" + str(entry[2])
		b.custom_minimum_size = Vector2(84, 84)
		## Three machines and the star beside Socket it: tighter sides than a lone key's, so the
		## row stays inside the panel.
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var face: StyleBox = b.get_theme_stylebox(state)
			if face != null:
				face.content_margin_left = 9
				face.content_margin_right = 9
		var refusal: String = DeepEconomy.rework_refusal(home.profile, skill, kind)
		b.disabled = not refusal.is_empty() and not refusal.begins_with("That costs")
		b.tooltip_text = refusal if b.disabled else str(entry[3])
	_favorite_star(home, row, skill)
	home.enter(row, 0.32)

static func _favorite_star(home: Control, holder: Control, skill: String) -> Button:
	## The favorite star: an outline until it is pressed, filled while the skill is a favorite. A
	## favorite's tile wears the star too, and the Market marks anything that could be one. In a
	## row (the desk's actions) it is an ink key as tall as the row; laid over a card (the phone)
	## just the mark.
	var on: bool = DeepProfile.favorites(home.profile).has(skill)
	var star := Button.new()
	star.name = "Favorite"
	star.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	star.icon = GemIcons.texture("star" if on else "star_line", GemIcons.baked_size(48.0))
	star.expand_icon = true
	star.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star.add_theme_color_override("icon_normal_color", DeepUi.GOLD_HI if on else DeepUi.MUTED)
	star.add_theme_color_override("icon_hover_color", DeepUi.GOLD_HI)
	star.add_theme_color_override("icon_pressed_color", DeepUi.GOLD)
	star.add_theme_color_override("icon_focus_color", DeepUi.GOLD_HI if on else DeepUi.MUTED)
	star.tooltip_text = DeepUi.phone_words("A favorite. Click to take the star off.") if on else "Make it a favorite: its tile wears a star, and the Market marks anything that could be one."
	if holder is HBoxContainer and not DeepUi.phone:
		var face := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 7.0, 0.0)
		face.content_margin_left = 22
		face.content_margin_right = 22
		face.content_margin_top = 22
		face.content_margin_bottom = 22
		var lit: DeepUi.PosterBox = face.duplicate()
		lit.fill = DeepUi.SLATE_HI
		star.add_theme_stylebox_override("normal", face)
		star.add_theme_stylebox_override("hover", lit)
		star.add_theme_stylebox_override("pressed", lit)
		star.add_theme_stylebox_override("hover_pressed", lit)
		star.add_theme_stylebox_override("focus", DeepUi.focus_box(7.0, 4.0))
		star.custom_minimum_size = Vector2(84, 84)
		star.focus_mode = Control.FOCUS_ALL
	else:
		## Just the mark: the theme's padding would squeeze the icon to nothing in a box this small.
		for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			star.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		star.focus_mode = Control.FOCUS_NONE
		star.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		star.offset_left = -36
		star.offset_right = 0
		star.offset_top = 0
		star.offset_bottom = 36
	star.pressed.connect(func() -> void:
		DeepProfile.toggle_favorite(home.profile, skill)
		DeepAudio.play("ui_toggle", {"volume": 0.7})
		## The star on the panel and on the tile; nothing else on the page shows it.
		home.changed(["vault_lamp"])
		_retile(home, skill))
	holder.add_child(star)
	return star

static func _first_fit(home: Control, character: String, skill: String) -> int:
	## The socket a stone would go in: the first open one it fits, empty sockets first.
	var sockets: Array = DeepContent.character(character).get("sockets", [])
	var record: Dictionary = home.profile.get("characters", {}).get(character, {})
	var fallback: int = -1
	for index in range(sockets.size()):
		if not DeepProfile.fillable_socket(home.profile, character, index):
			continue
		if not DeepProfile.rail_refusal(home.profile, character, index, skill).is_empty():
			continue
		if home.rail_skill(record, index).is_empty():
			return index
		if fallback < 0:
			fallback = index
	return fallback

static func _where_to_look(home: Control, key: String) -> Array:
	## Where a skill not found yet comes out of the rock, as [glyph, words, tone] lines.
	var mine: String = ""
	for candidate in DeepContent.mines_in_order():
		if DeepContent.mine(str(candidate)).get("batch", []).has(key):
			mine = str(candidate)
			break
	if DeepContent.is_transcendent(key):
		return [["spark", "Only made at an altar.", DeepUi.PAPER]]
	if mine.is_empty():
		return [["pick", "Any mine's rock can hold it.", DeepUi.PAPER]]
	## A mine's own batch comes out of its rock most often, and joins the run's pool once the party
	## goes in, so every mine after it on that run can hold it too (DeepDescent.shaped_mine).
	var out: Array = [["pick", "Found in %s." % DeepContent.mine_name(mine).replace("The ", "the "), DeepUi.PAPER], ["depth", "Most often there, and in every mine after it on the same run.", DeepUi.MUTED]]
	if not bool(home.profile.get("mines", {}).get(mine, {}).get("unlocked", false)):
		out.append(["lock", "%s is still sealed." % DeepContent.mine_name(mine), DeepUi.DIM])
	return out

static func _reference(home: Control, holder: Control, key: String) -> void:
	## A skill seen but not kept: only the skill is remembered; there is no kept stone to model or
	## value. Its mark on the plate, its rules at one carat, Poor and Clear.
	var stone: Dictionary = DeepStone.reference_stone(key)
	var skill: Dictionary = DeepContent.skill(key)
	if DeepUi.phone:
		_reference_phone(home, holder, key, stone, skill)
		return
	var fam: Dictionary = _family(home)
	home.panel_name(holder, str(skill.get("name", key)), name_size(str(skill.get("name", key))))
	home.panel_strip(holder, "Seen, not kept")
	var plate := Facets.new(fam.shadow)
	plate.position = PIC.position
	plate.size = PIC.size
	holder.add_child(plate)
	var mark := DeepUi.icon(plate, GemIcons.emblem(key), 120, Color(fam.field, 0.85))
	mark.position = Vector2((PIC.size.x - 120.0) * 0.5, 80.0)
	_info(home, holder, stone, fam)
	var card := _card(holder, STATS.position, STATS.size, fam.field, 26.0, 14.0)
	var box := DeepUi.vbox(card, 8)
	var tags := DeepUi.hbox(box, 10)
	StoneCard.rarity_tag(tags, str(skill.get("rarity", "COMMON")), 15)
	DeepUi.pill(tags, "eye", "Seen, not kept", DeepUi.MUTED, 15)
	DeepUi.wrap(box, "Shown here at one carat, Poor cut, and Clear clarity. The stone you find will have its own.", 15, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 590)
	_set_aside_row(home, holder, key)
	home.enter(card, 0.1)

static func _unfound(home: Control, holder: Control, key: String) -> void:
	## A skill never found: something to chase. Its color, its rarity and the mine whose rock it
	## first comes out of; its name and its mark stay hidden until one is found.
	var skill: Dictionary = DeepContent.skill(key)
	var color: String = str(skill.get("color", "WHITE"))
	if DeepUi.phone:
		_unfound_phone(home, holder, key, skill, color)
		return
	var fam: Dictionary = _family(home)
	var named: Dictionary = DeepContent.color(color)
	home.panel_name(holder, "Unfound", name_size("Unfound"))
	home.panel_strip(holder, "A %s gem · %s" % [str(named.get("name", color)).to_lower(), str(skill.get("rarity", "COMMON")).capitalize()])
	var plate := Facets.new(fam.shadow)
	plate.position = PIC.position
	plate.size = PIC.size
	holder.add_child(plate)
	var mark := DeepUi.label(plate, "?", 150, Color(fam.field, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	mark.add_theme_font_override("font", DeepUi.display_font())
	mark.position = Vector2(0, 40)
	mark.size = Vector2(PIC.size.x, 200)
	var card := _card(holder, INFO.position, INFO.size, fam.field, 26.0, 22.0)
	var box := DeepUi.vbox(card, 10)
	DeepUi.small_label(box, "Where to look", DeepUi.DIM)
	for line in _where_to_look(home, key):
		var stat := DeepUi.stat(box, str(line[0]), str(line[1]), line[2], 16)
		_wrap_words(stat, INFO.size.x - 90.0)
	DeepUi.spacer(box, false)
	DeepUi.wrap(box, "Its name and its mark are written here the first time one is appraised.", 15, DeepUi.DIM, HORIZONTAL_ALIGNMENT_LEFT, INFO.size.x - 60.0)
	var stats := _card(holder, STATS.position, STATS.size, fam.field, 26.0, 14.0)
	var row := DeepUi.vbox(stats, 8)
	var tags := DeepUi.hbox(row, 10)
	StoneCard.rarity_tag(tags, str(skill.get("rarity", "COMMON")), 15)
	DeepUi.pill(tags, "gem", "%s · %s" % [str(named.get("name", color)), str(named.get("domain", ""))], fam.hl, 15)
	DeepUi.wrap(row, "One stone of each skill can be kept. This place is still empty.", 15, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 590)
	home.enter(card, 0.1)

static func _set_aside_row(home: Control, holder: Control, key: String) -> void:
	## A skill not kept has nothing to socket: the actions row says how one is got instead.
	var row: HBoxContainer = home.panel_actions(holder)
	var plate := PanelContainer.new()
	var style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 10.0, 0.0)
	style.content_margin_left = 22
	style.content_margin_right = 22
	plate.add_theme_stylebox_override("panel", style)
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(plate)
	var line := DeepUi.hbox(plate, 12)
	DeepUi.icon(line, "geode", 26, DeepUi.GOLD_HI)
	var words: String = "Find one in the rock, crack one from a Geode, or buy one cut at the Market."
	if DeepContent.is_transcendent(key):
		words = "Made at an altar down the mine, from the stones its recipe names."
	DeepUi.wrap(line, words, 16, DeepUi.PAPER).size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func _reference_phone(home: Control, side: Control, key: String, stone: Dictionary, skill: Dictionary) -> void:
	## The phone's card for a skill seen but not kept (the panel's column).
	var hue: Color = DeepUi.color(DeepStone.color(stone))
	var card := DeepUi.plate(side, hue, DeepUi.pt(8), DeepUi.pt(5))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column := DeepUi.vbox(card, int(DeepUi.pt(5)))
	var top := DeepUi.hbox(column, int(DeepUi.pt(8)))
	DeepUi.icon(top, GemIcons.emblem(key), DeepUi.pt(40), Color(hue, 0.75))
	var named := DeepUi.vbox(top, 0)
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.facet_name(named, str(skill.get("name", key)), 20, DeepUi.PAPER, DeepUi.family(hue).shadow)
	var tags := DeepUi.hbox(named, int(DeepUi.pt(4)))
	StoneCard.rarity_tag(tags, str(skill.get("rarity", "COMMON")), 11)
	DeepUi.pill(tags, "eye", "Seen, not kept", DeepUi.MUTED, 11)
	_favorite_star(home, top, key).custom_minimum_size = Vector2(DeepUi.pt(36), DeepUi.pt(36))
	DiceIcons.build(column, DeepPatterns.describe(skill.get("trigger", {"kind": "always"}), int(stone.cut)), DeepUi.pt(16), DeepUi.PAPER)
	DeepUi.effect_text(column, DeepStone.text(stone), 12, DeepUi.PAPER, true)
	DeepUi.wrap(column, "Shown here at one carat, Poor cut, and Clear clarity. The stone you find will have its own.", 11, DeepUi.DIM)
	home.enter(card, 0.05)

static func _unfound_phone(home: Control, side: Control, key: String, skill: Dictionary, color: String) -> void:
	var hue: Color = DeepUi.color(color)
	var card := DeepUi.plate(side, hue, DeepUi.pt(8), DeepUi.pt(5))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column := DeepUi.vbox(card, int(DeepUi.pt(5)))
	var top := DeepUi.hbox(column, int(DeepUi.pt(8)))
	var mark := DeepUi.label(top, "?", 40, Color(hue, 0.7))
	mark.add_theme_font_override("font", DeepUi.display_font())
	var named := DeepUi.vbox(top, 0)
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.facet_name(named, "Not yet found", 20, DeepUi.PAPER, DeepUi.family(hue).shadow)
	var tags := DeepUi.hbox(named, int(DeepUi.pt(4)))
	StoneCard.rarity_tag(tags, str(skill.get("rarity", "COMMON")), 11)
	var colored: Dictionary = DeepContent.color(color)
	DeepUi.pill(tags, "gem", str(colored.get("name", color)), hue, 11)
	DeepUi.small_label(column, "Where to look", DeepUi.DIM, Color(0, 0, 0, 0), 11)
	for line in _where_to_look(home, key):
		var stat := DeepUi.stat(column, str(line[0]), str(line[1]), line[2], 12)
		_wrap_words(stat, DeepUi.pt(220))
	DeepUi.wrap(column, "Its name and its mark are written here the first time one is appraised.", 11, DeepUi.DIM)
	home.enter(card, 0.05)
