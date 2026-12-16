extends RefCounted
## The bestiary in the Poster look (November 27, 2026; build/poster_impl, boards QF-Bestiary): every
## creature in the mines on one list, and the creature picked large on a coral field.
##
## The panel (lanes/shell/SHELL.md): its name, its kind or its mine on the title strip, the
## creature live on its plinth in a frame (drag to turn it), its dice and their moves on an ink card
## beside it (a page a die, with what lands on no face and the field notes on pages after them),
## its numbers and the one line to remember under both, and the player's record against it at the
## foot. The work: how many are met, and the list, a band a mine from the Quarry down, the one list
## in the workshop besides the vault's that scrolls, so the whole of the mines reads as one descent.
## Under a band's head stands the line found written down in its mine (docs/LORE.md section 8).
##
## A creature not met yet is only its shadow, with no name and nothing said but where it is
## found. The list's portraits are pictures baked ahead of time (tools/creature_portraits.gd) and
## read on a worker thread, and the bands are laid in a frame apart, so opening the page never
## stalls: the picked creature is the one live 3D view on the page. What the player has met comes
## from their profile (DeepBestiary).

const Inspector = preload("res://view/inspect/inspector.gd")
## The creatures' models are loaded the first time one is shown, not with the workshop (the
## owner's workshop review L2, December 2, 2026: they are a large share of its scripts).
const CREATURE_STAGE: String = "res://view/creatures/creature_stage.gd"
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const Biomes = preload("res://view/battle/biomes.gd")
const MineMap = preload("res://view/home/mine_map.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const Roster = preload("res://view/home/roster.gd")
const Tips = preload("res://view/ui/tips.gd")
const LoreParts = preload("res://view/home/lore_parts.gd")

const CreatureLedger = preload("res://view/inspect/creature_ledger.gd")
const Look = preload("res://view/battle/creature_look.gd")
const EffectChips = preload("res://view/battle/effect_chips.gd")

const PORTRAITS: String = "res://view/creatures/portraits/"
## The list (the board's `.qfb-grid`): five tiles of 140 by 160 a row, 12 apart.
const TILE := Vector2(140, 160)
const COLUMNS: int = 5
const UNSEEN := Color(0.02, 0.03, 0.07, 0.92)
const ROLE_WORDS: Dictionary = {"warden": ["crown", "Warden", DeepUi.BAD], "boss": ["crown", "Final boss", DeepUi.ACCENT],
	"unmade": ["crown", "The Rift's own", Color("b8a8ff")], "escort": ["copy", "Escort", DeepUi.INFO]}
## How many phases a boss has, as its page says it.
const COUNT_WORDS: Array = ["One", "Two", "Three", "Four", "Five", "Six"]
## The panel's boxes (panel coordinates) and the work's (work coordinates), the board's.
const FRAME_AT := Vector2(26, 258)
const FRAME := Vector2(124, 124)
const INFO := Rect2(26, 398, 644, 470)
const STATS := Rect2(176, 258, 494, 124)
const COUNT := Rect2(0, 22, 380, 48)
## The big name's largest size, and where the title strip stands under it.
const NAME_MOST: int = 112
const STRIP_Y: float = 196.0
const LIST := Rect2(0, 88, 748, 812)
## The dice card's insides: its margins, the tabs' row, and the room left for a page.
const INFO_PAD := Vector4(26, 18, 24, 18)
const TABS_TALL: float = 36.0
## The gap under a move's row, and the size its name is set at.
const MOVE_GAP: float = 10.0
const NAME_SIZE: int = 19
## What the creature page's numbers are: the pack's, before a fight scales them (December 5, 2026).
const AS_WRITTEN: String = "As written: fights scale it up by mine, depth, and party."
## A move's faces stand in a column this wide, three chips of FACE a row.
const FACES_WIDE: float = 86.0
const FACE: float = 24.0

## Every portrait read so far, by path, so the list opens on pictures already in hand.
static var _pictures: Dictionary = {}

static func portrait(key: String) -> Texture2D:
	## The creature's baked picture, read now, or null for one not baked yet.
	var path: String = PORTRAITS + key.to_lower() + ".png"
	if not _pictures.has(path) and ResourceLoader.exists(path):
		_pictures[path] = load(path)
	return _pictures.get(path, null)

static func show_portrait(picture: TextureRect, key: String) -> void:
	## The picture into `picture`: at once if it has been read, or as soon as a worker thread
	## has read it.
	var path: String = PORTRAITS + key.to_lower() + ".png"
	if _pictures.has(path) or DisplayServer.get_name() == "headless":
		picture.texture = portrait(key)
		return
	if not ResourceLoader.exists(path):
		return
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)
	picture.add_child(Arrival.new(path))

static func _arrived(path: String) -> Texture2D:
	## A portrait a worker thread was reading, once it has: null while it is still reading.
	if not _pictures.has(path):
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return null
			ResourceLoader.THREAD_LOAD_LOADED:
				_pictures[path] = ResourceLoader.load_threaded_get(path)
			_:
				## Collected by another waiting picture already, or failed: read it here.
				_pictures[path] = load(path)
	return _pictures[path]

class Arrival extends Node:
	## Waits on one portrait's thread and hangs it on the picture it is a child of. Freed with
	## the picture, so a list rebuilt before it arrives never reaches a freed picture.
	var path: String
	func _init(portrait_path: String) -> void:
		path = portrait_path
	func _process(_delta: float) -> void:
		var texture: Texture2D = load("res://view/home/bestiary_page.gd").call("_arrived", path)
		if texture == null:
			return
		(get_parent() as TextureRect).texture = texture
		queue_free()

static func build(home: Control, content: VBoxContainer) -> void:
	if DeepUi.phone:
		load("res://view/phone/bestiary_phone.gd").build(home, content)
		return
	var order: Array = DeepBestiary.order()
	if not order.has(home._bestiary_pick) and not order.is_empty():
		home._bestiary_pick = _first_pick(home, order)
		home._bestiary_scroll = -1.0
	var at: Dictionary = home.areas(tone_for(home, home._bestiary_pick))
	var panel: Control = at.panel
	var work: Control = at.work
	## The creature picked: drawn again on its own when another is picked.
	var holder := Control.new()
	holder.name = "BestiaryDetail"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = panel.size
	panel.add_child(holder)
	home.region(holder, "bestiary_detail", func(box: Control) -> void: _detail(home, box))
	_count(home, work, order)
	var frame: PanelContainer = list_frame(home, work)
	frame.position = LIST.position
	frame.custom_minimum_size = LIST.size
	frame.size = LIST.size

static func tone_for(home: Control, key: String) -> Variant:
	## The panel's color: a foe's coral for a creature met, slate for a shadow not met yet.
	return "coral" if DeepBestiary.known(home.profile, key) else "slate"

static func list_frame(home: Control, parent: Control) -> PanelContainer:
	## The list's frame: ink, no outline, the bands scrolling inside it.
	var frame := PanelContainer.new()
	frame.name = "BestiaryFrame"
	frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	frame.clip_contents = true
	parent.add_child(frame)
	var scroller := ScrollContainer.new()
	scroller.name = "BestiaryScroll"
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	## The second scrollbar in the workshop, beside the vault's, and here on purpose: the
	## mines read as one descent.
	scroller.set_meta("may_scroll", true)
	frame.add_child(scroller)
	## A slim track, so the list shows that it runs on below.
	var track := DeepUi.flat(Color(DeepUi.SLATE, 0.6), Color(0, 0, 0, 0), 3, 0)
	track.content_margin_left = 3
	track.content_margin_right = 3
	scroller.get_v_scroll_bar().add_theme_stylebox_override("scroll", track)
	scroller.get_v_scroll_bar().value_changed.connect(func(value: float) -> void:
		if bool(scroller.get_meta("settled", false)):
			home._bestiary_scroll = value)
	var list := DeepUi.vbox(scroller, int(DeepUi.pt(6)) if DeepUi.phone else 14)
	list.name = "BestiaryList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.region(list, "bestiary_list", func(holder: Control) -> void: _list(home, holder))
	## The foot of the window fades to ink, so a list that runs on says so (`.qfb-list`'s mask).
	if not DeepUi.phone:
		var fade := Fade.new()
		fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		fade.offset_top = -90.0
		frame.add_child(fade)
	home.enter(frame, 0.05)
	return frame

class Fade extends Control:
	## Ink, clear at its top and solid at its foot, over the list's last rows. Takes no press.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var ink: Color = DeepUi.INK
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x - 10.0, 0), Vector2(size.x - 10.0, size.y), Vector2(0, size.y)]),
			PackedColorArray([Color(ink, 0.0), Color(ink, 0.0), Color(ink, 0.92), Color(ink, 0.92)]))

static func _first_pick(home: Control, order: Array) -> String:
	## A new creature first, then the deepest the player has met, then the first of all.
	for key in order:
		if bool(DeepBestiary.entry(home.profile, str(key)).get("fresh", false)):
			return str(key)
	for index in range(order.size() - 1, -1, -1):
		if DeepBestiary.known(home.profile, str(order[index])):
			return str(order[index])
	return str(order[0])

static func pick(home: Control, key: String) -> void:
	## The creature onto the panel. The list is not built again: the two tiles change their looks
	## in place, so it stays exactly where it was scrolled.
	if home._bestiary_pick == key:
		return
	DeepAudio.play("ui_tap", {"volume": 0.7})
	var was: String = home._bestiary_pick
	home._bestiary_pick = key
	home._bestiary_leaf = 0
	var list: Control = home.region_holder("bestiary_list")
	if list != null:
		_restyle(home, list, was)
		_seen(home, list, key)
		_restyle(home, list, key)
	elif DeepBestiary.unfresh(home.profile, key):
		home.touch()
	if not home.redraw(["bestiary_detail"]):
		home._render()
		return
	home.set_tone(tone_for(home, key))

# --- the count ------------------------------------------------------------------------------------

static func _count(home: Control, work: Control, order: Array) -> void:
	## How many are met, and a bar of the share (`.qfb-count`).
	var met: int = DeepBestiary.known_count(home.profile, order)
	var row := HBoxContainer.new()
	row.name = "BestiaryCount"
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work.add_child(row)
	row.position = COUNT.position
	row.custom_minimum_size = COUNT.size
	row.size = COUNT.size
	var big := DeepUi.label(row, "%d of %d" % [met, order.size()], 24, DeepUi.PAPER)
	big.add_theme_font_override("font", DeepUi.bold_font())
	big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var word := DeepUi.label(row, "met", 16, DeepUi.MUTED)
	word.add_theme_font_override("font", DeepUi.semibold_font())
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var meter := HomeParts.lean_bar(row, 12.0, DeepUi.GOLD, DeepUi.SLATE_HI)
	meter.custom_minimum_size = Vector2(150, 12)
	meter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.set_values(float(met) / float(maxi(1, order.size())))
	home.enter(row)

# --- the list ----------------------------------------------------------------------------------

static func _list(home: Control, holder: Control) -> void:
	var mines: Array = DeepContent.mines_in_order()
	## A band a frame when the page first opens; all at once when it is only drawn again.
	_fill(home, holder, mines, 0, 1 if home._fresh and not home._headless else mines.size())

static func _fill(home: Control, holder: Control, mines: Array, from: int, per_frame: int) -> void:
	if not is_instance_valid(holder):
		return
	var upto: int = mini(mines.size(), from + maxi(1, per_frame))
	for index in range(from, upto):
		_stratum(home, holder, str(mines[index]), index)
	var tree := Engine.get_main_loop() as SceneTree
	var held: WeakRef = weakref(holder)
	if upto < mines.size():
		## Held weakly: a page rebuilt before the list is full frees it, and the next frame
		## must find it gone rather than call into a freed capture.
		tree.process_frame.connect(func() -> void:
			var still: Control = held.get_ref() as Control
			if still != null:
				_fill(home, still, mines, upto, per_frame), CONNECT_ONE_SHOT)
		return
	## Every band is down: back to where the list was, or to the creature picked, once it
	## has been laid out.
	tree.process_frame.connect(func() -> void:
		var still: Control = held.get_ref() as Control
		if still != null:
			_settle(home, still), CONNECT_ONE_SHOT)

static func _settle(home: Control, list: Control) -> void:
	var scroller := list.get_parent() as ScrollContainer
	if scroller == null:
		return
	if home._bestiary_scroll >= 0.0:
		scroller.scroll_vertical = int(home._bestiary_scroll)
	else:
		## The creature picked, in the middle of the list's window.
		var tile: Node = list.find_child("Creature_" + home._bestiary_pick, true, false)
		if tile is Control:
			var down: float = (tile as Control).global_position.y - list.global_position.y
			scroller.scroll_vertical = int(down + (tile as Control).size.y * 0.5 - scroller.size.y * 0.5)
	scroller.set_meta("settled", true)
	home._bestiary_scroll = scroller.scroll_vertical

static func _open(home: Control, mine_key: String) -> bool:
	return bool(home.profile.get("mines", {}).get(mine_key, {}).get("unlocked", false))

static func _stratum(home: Control, list: Control, mine_key: String, index: int) -> void:
	## One mine's band (`.qfb-band`): its numeral and name in the display face, its stretch and how
	## many of its creatures are met, how many are new, and the creatures themselves.
	var mine: Dictionary = DeepContent.mine(mine_key)
	var record: Dictionary = home.profile.get("mines", {}).get(mine_key, {})
	var open: bool = _open(home, mine_key)
	var band := Stratum.new(mine_key, index, open)
	band.name = "Stratum_" + mine_key
	list.add_child(band)
	var phone: bool = DeepUi.phone
	var box := DeepUi.vbox(band, int(DeepUi.pt(4)) if phone else 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := DeepUi.hbox(box, int(DeepUi.pt(6)) if phone else 14)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var keys: Array = DeepBestiary.in_mine(mine_key)
	var numeral := DeepUi.label(head, MineMap.numeral(mine_key) + " ·", 18 if phone else 36, DeepUi.GOLD_HI if open else DeepUi.DIM)
	numeral.add_theme_font_override("font", DeepUi.display_font())
	if not DeepUi.headless():
		numeral.material = DeepUi.lean_material()
	var named := DeepUi.label(head, str(mine.get("name", mine_key)), 18 if phone else 36, DeepUi.PAPER if open else DeepUi.DIM)
	named.add_theme_font_override("font", DeepUi.display_font())
	if not DeepUi.headless():
		named.material = DeepUi.lean_material()
	var state: String = "Not reached" if not open else ("Beaten" if bool(record.get("boss", false)) else "")
	var met_words: String = "%d of %d met" % [DeepBestiary.known_count(home.profile, keys), keys.size()]
	var said: String = met_words if phone else ("%s · %s" % [str(Biomes.for_depth(mine_key, 1).get("name", "")), met_words])
	if not state.is_empty():
		said = state + " · " + said
	var meta := DeepUi.label(head, said, 11 if phone else 16, DeepUi.MUTED if open else DeepUi.DIM)
	meta.add_theme_font_override("font", DeepUi.semibold_font())
	meta.size_flags_vertical = Control.SIZE_SHRINK_END
	meta.clip_text = true
	meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not open:
		var lock := DeepUi.icon(head, "lock", DeepUi.pt(11) if phone else 18.0, DeepUi.DIM, MineMap.sealed_hint(mine_key))
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fresh := DeepUi.chip(head, "0 new", DeepUi.GO_HI, 11 if phone else 13)
	fresh.name = "Fresh"
	fresh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_count_fresh(home, band)
	_found_lines(home, box, mine_key)
	var grid := GridContainer.new()
	grid.columns = 4 if phone else COLUMNS
	grid.add_theme_constant_override("h_separation", int(DeepUi.pt(4)) if phone else 12)
	grid.add_theme_constant_override("v_separation", int(DeepUi.pt(4)) if phone else 12)
	box.add_child(grid)
	for key in keys:
		_tile(home, grid, str(key))

static func _found_lines(home: Control, box: Node, mine_key: String) -> void:
	## What was found written down in this mine (docs/LORE.md section 8), kept under its band's
	## head: what it was written on, over its words. The Rift's band keeps the gate's as well. While
	## anything of the band's is still to find, one quiet row says so.
	var phone: bool = DeepUi.phone
	var waiting: bool = false
	for listed in DeepLore.band_places(mine_key):
		var place: String = str(listed)
		if not DeepLore.found(home.profile, place):
			waiting = true
			continue
		var found: Dictionary = DeepLore.found_line(place)
		var kept := DeepUi.vbox(box, int(DeepUi.pt(1)) if phone else 2)
		kept.name = "Found_" + place
		kept.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var on := DeepUi.small_label(kept, str(found.get("on", "")), LoreParts.WRITTEN_ON, Color(0, 0, 0, 0), 11 if phone else 13)
		on.name = "On"
		on.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var words := DeepUi.wrap(kept, str(found.get("text", "")), 11 if phone else 16, DeepUi.PAPER)
		words.name = "Words"
		words.add_theme_font_override("font", DeepUi.semibold_font())
	if waiting:
		LoreParts.blank(box, "Nothing found here yet", 11 if phone else 15).name = "FoundBlank"

static func _count_fresh(home: Control, band: Stratum) -> void:
	## The band's chip for how many of its creatures are new, hidden when none are.
	var chip: Node = band.find_child("Fresh", true, false)
	if not chip is Control:
		return
	var count: int = DeepBestiary.in_mine(band.mine).filter(func(k: Variant) -> bool:
		return bool(DeepBestiary.entry(home.profile, str(k)).get("fresh", false))).size()
	(chip as Control).visible = count > 0
	for label in chip.find_children("*", "Label", true, false):
		(label as Label).text = "%d new" % count

static func _tile_styles(home: Control, key: String) -> Dictionary:
	## A tile's looks (`.qfb-tile`): slate, a line lighter under the pointer; the one picked a slab
	## of the foe's coral; one not met sunk into the deepest slate.
	var known: bool = DeepBestiary.known(home.profile, key)
	var picked: bool = key == home._bestiary_pick
	var lean: float = DeepUi.pt(3) if DeepUi.phone else 6.0
	var rest: Color = DeepUi.CORAL if picked else (DeepUi.SLATE if known else DeepUi.SLATE_LO)
	var lit: Color = DeepUi.CORAL_HI if picked else DeepUi.LINE
	var out: Dictionary = {}
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		out[state] = DeepUi.poster_box(rest if state in ["normal", "disabled"] else lit, Color(0, 0, 0, 0), 0.0, lean, 0.0)
	out["focus"] = DeepUi.focus_box(lean, 3.0)
	return out

static func _restyle(home: Control, list: Control, key: String) -> void:
	var tile: Node = list.find_child("Creature_" + key, true, false)
	if not tile is Button:
		return
	for state in _tile_styles(home, key).keys():
		(tile as Button).add_theme_stylebox_override(state, _tile_styles(home, key)[state])
	var picked: bool = key == home._bestiary_pick
	var known: bool = DeepBestiary.known(home.profile, key)
	var named: Node = tile.find_child("TileName", true, false)
	if named is Label:
		(named as Label).add_theme_color_override("font_color", DeepUi.INK if picked else (DeepUi.PAPER if known else DeepUi.DIM))
	var crown: Node = tile.find_child("Crown", true, false)
	if crown is CanvasItem:
		(crown as CanvasItem).modulate = DeepUi.INK if picked else Color.WHITE

static func _seen(home: Control, list: Control, key: String) -> void:
	## A new creature looked at: its tag goes, and its band's count of new ones drops.
	if not DeepBestiary.unfresh(home.profile, key):
		return
	home.touch()
	var tile: Node = list.find_child("Creature_" + key, true, false)
	if tile == null:
		return
	var tag: Node = tile.find_child("New", true, false)
	if tag != null:
		tag.queue_free()
	_restyle(home, list, key)
	var band: Node = list.find_child("Stratum_" + DeepBestiary.home(key), false, false)
	if band is Stratum:
		_count_fresh(home, band)

static func _tile(home: Control, grid: GridContainer, key: String) -> void:
	## One creature in the list: its picture, its name (or ??? and its shadow), a crown for a
	## Warden or a boss, NEW until the pointer first rests on it. A button: a press (Enter) picks it.
	var def: Dictionary = DeepContent.creature(key)
	var record: Dictionary = DeepBestiary.entry(home.profile, key)
	var known: bool = int(record.get("met", 0)) > 0
	var role: String = DeepBestiary.role(key)
	var phone: bool = DeepUi.phone
	var tile := Button.new()
	tile.name = "Creature_" + key
	tile.focus_mode = Control.FOCUS_ALL
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var styles: Dictionary = _tile_styles(home, key)
	for state in styles:
		tile.add_theme_stylebox_override(state, styles[state])
	var edge: float = tile_edge()
	var size: Vector2 = Vector2(edge, edge + DeepUi.pt(16)) if phone else TILE
	tile.custom_minimum_size = size
	grid.add_child(tile)
	var reach: float = edge if phone else 108.0
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	## Drawn well under the size it was baked at: read from its mipmaps, or it shimmers.
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.position = Vector2((size.x - reach) * 0.5, 0.0 if phone else 6.0)
	picture.size = Vector2(reach, reach)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not known:
		picture.self_modulate = UNSEEN
	tile.add_child(picture)
	show_portrait(picture, key)
	if not known:
		var mark := DeepUi.icon(picture, "question", reach * 0.3, Color(DeepUi.MUTED, 0.5))
		mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif ROLE_WORDS.has(role):
		var crown := DeepUi.icon(tile, str(ROLE_WORDS[role][0]), DeepUi.pt(10) if phone else 20.0, DeepUi.GOLD_HI)
		crown.name = "Crown"
		crown.position = Vector2(DeepUi.pt(3), DeepUi.pt(2)) if phone else Vector2(11, 9)
		crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if key == home._bestiary_pick:
			crown.modulate = DeepUi.INK
	if bool(record.get("fresh", false)):
		var tag := DeepUi.chip(tile, "NEW", DeepUi.GO_HI, 11 if phone else 13)
		tag.name = "New"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.position = Vector2(size.x - (DeepUi.pt(30) if phone else 52.0), DeepUi.pt(2) if phone else 8.0)
		tile.mouse_entered.connect(func() -> void:
			var list: Control = home.region_holder("bestiary_list")
			if list != null:
				_seen(home, list, key), CONNECT_ONE_SHOT)
	var name: String = str(def.get("name", key)) if known else "???"
	var named := DeepUi.label(tile, name, 11 if phone else 19, DeepUi.INK if key == home._bestiary_pick else (DeepUi.PAPER if known else DeepUi.DIM), HORIZONTAL_ALIGNMENT_CENTER)
	named.name = "TileName"
	named.add_theme_font_override("font", DeepUi.display_font() if not phone else DeepUi.bold_font())
	if not phone and not DeepUi.headless():
		named.material = DeepUi.lean_material()
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.mouse_filter = Control.MOUSE_FILTER_IGNORE
	named.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE)
	named.offset_left = 6
	named.offset_right = -6
	named.offset_bottom = -(DeepUi.pt(2) if phone else 10.0)
	named.offset_top = named.offset_bottom - named.get_combined_minimum_size().y
	## A long name in the display face: shrunk to the tile, to the floor, then trimmed.
	var px: int = DeepUi.readable(11 if phone else 19)
	var face: Font = named.get_theme_font("font")
	while px > DeepUi.min_text() and face.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 16.0:
		px -= 1
	named.add_theme_font_size_override("font_size", px)
	tile.tooltip_text = ("%s\nMet %d · Slain %d" % [name, int(record.get("met", 0)), int(record.get("slain", 0))]) if known else "Not met yet: %s" % _home_words(key)
	tile.pressed.connect(func() -> void:
		if not Tips.held(tile):
			pick(home, key))

static func _home_words(key: String) -> String:
	## Where a creature not met is found, in a few words: its mine.
	return "found in %s" % DeepContent.mine_name(DeepBestiary.home(key))

static func tile_edge() -> float:
	## A creature's picture in the list: the desk's tile; on the phone three to a row of the list.
	return DeepUi.pt(62) if DeepUi.phone else TILE.x

class Stratum extends MarginContainer:
	## One mine's band of the list: its head and its tiles, on the page's ink. A sealed mine's band
	## is quieter (its head dim, a lock beside it).
	var mine: String
	var open: bool
	var index: int
	func _init(mine_key: String, at: int, is_open: bool) -> void:
		mine = mine_key
		index = at
		open = is_open
		mouse_filter = Control.MOUSE_FILTER_PASS
		add_theme_constant_override("margin_left", 2)
		add_theme_constant_override("margin_right", int(DeepUi.pt(4)) if DeepUi.phone else 12)
		add_theme_constant_override("margin_top", 0)
		add_theme_constant_override("margin_bottom", int(DeepUi.pt(6)) if DeepUi.phone else 6)

# --- the creature picked ---------------------------------------------------------------------

static func big_name(home: Control, holder: Control, text: String, most: int, room: float) -> Label:
	## The big name (`home.panel_name`). A name that begins with "The " has its THE set small before
	## the word (the board's `.qfb-the`), so the word itself stands large and clear of the edge.
	var lead: String = ""
	var word: String = text
	if text.length() > 4 and text.substr(0, 4).to_lower() == "the ":
		lead = text.substr(0, 3)
		word = text.substr(4)
	var face: Font = DeepUi.display_font()
	var lead_w := func(size: int) -> float:
		if lead.is_empty():
			return 0.0
		return face.get_string_size("THE", HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(maxi(11, int(size * 0.42)))).x + float(DeepUi.readable(size)) * 0.1 + 6.0
	var px: int = most
	while px > 22 and face.get_string_size(word.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x * 1.04 + float(DeepUi.readable(px)) * 0.22 + float(lead_w.call(px)) > room:
		px -= 2
	var big: Label = home.panel_name(holder, word, px)
	big.set_meta("full_name", text)
	if lead.is_empty():
		return big
	var shift: float = lead_w.call(px)
	var the := DeepUi.facet_name(holder, lead, maxi(11, int(px * 0.42)), DeepUi.PAPER, DeepUi.INK)
	the.name = "BigNameLead"
	the.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var big_px: int = big.get_theme_font_size("font_size")
	var small_px: int = the.get_theme_font_size("font_size")
	the.position = Vector2(big.position.x, big.position.y + face.get_ascent(big_px) - face.get_ascent(small_px))
	big.position.x += shift
	big.size.x = maxf(0.0, big.size.x - shift)
	if home._fresh and not home._headless:
		DeepUi.slam(the, 0.16)
	return big

static func _detail(home: Control, holder: Control) -> void:
	var key: String = home._bestiary_pick
	var def: Dictionary = DeepContent.creature(key)
	if def.is_empty():
		return
	var record: Dictionary = DeepBestiary.entry(home.profile, key)
	var known: bool = int(record.get("met", 0)) > 0
	var role: String = DeepBestiary.role(key)
	var tone: Color = DeepUi.CORAL if known else DeepUi.family("slate").field
	## The panel follows the creature: its dice card as tall as its busiest page needs, and the
	## rest to its name and its frame (`_lay`).
	var foe: Dictionary = DeepCreatures.make(key, "bestiary_" + key, 1, 1) if known else {}
	_layout = _lay(card_need(home, key, def, record, foe) if known else 0.0)
	## Its name large (??? until met), and on the strip its kind or its mine.
	big_name(home, holder, str(def.get("name", key)) if known else "???", int(_layout.name_px), 644.0)
	var strip: String = DeepContent.mine_name(DeepBestiary.home(key))
	if known and ROLE_WORDS.has(role):
		strip = "%s · %s" % [str(ROLE_WORDS[role][1]), strip]
	var titled: Control = home.panel_strip(holder, strip if known else "Not met yet")
	titled.position.y = float(_layout.strip_y)
	if known:
		spar_key(home, holder, key, titled, 670.0)
	## The creature on its plinth, in its frame (drag to turn it), or its shadow.
	var frame_rect: Rect2 = _layout.frame
	var frame := Roster.Frame.new("", {}, false, tone, frame_rect.size + Vector2(12, 12))
	frame.name = "CreatureFrame"
	frame.position = frame_rect.position
	holder.add_child(frame)
	var window: Rect2 = frame.window_rect().grow(-6.0)
	if known:
		var stage: Variant = load(CREATURE_STAGE).new(key, bool(def.get("warden", false)))
		stage.name = "BestiaryStage"
		stage.fit = true
		stage.position = window.position
		stage.size = window.size
		stage.tooltip_text = "Drag to turn it"
		frame.add_child(stage)
	else:
		var shadow := TextureRect.new()
		shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		shadow.self_modulate = UNSEEN
		shadow.position = window.position
		shadow.size = window.size
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(shadow)
		show_portrait(shadow, key)
		var mark := DeepUi.icon(frame, "question", 56, Color(DeepUi.MUTED, 0.6))
		mark.position = window.get_center() - Vector2(28, 28)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home.enter(frame, 0.18)
	if not known:
		_unknown(home, holder, key)
		return
	_stats(home, holder, def, record)
	_dice_card(home, holder, key, def, foe, record)

static func spar_key(home: Control, holder: Control, key: String, strip: Control, right: float) -> Button:
	## Spar (X2, the Sparring Pit): a bout with this creature, met already, with the loadout as
	## it stands and nothing won or lost; at the right end of the strip's line, on the desk and
	## the phone alike. Alone only: the pit is for one.
	var where: Dictionary = DeepSparring.place(home.profile, key)
	var solo: bool = str(home.status) in ["local", "offline"]
	var b := DeepUi.quiet_button(holder, "sword", "Spar", func() -> void: home.spar_requested.emit(key), true, 18)
	b.name = "SparButton"
	b.disabled = not solo
	var called: String = str(DeepContent.creature(key).get("name", key))
	b.tooltip_text = ("A bout in the Sparring Pit with the %s as it stands in %s: your loadout as it is now, nothing won or lost. Leave whenever you like." % [called, load("res://view/run/spar_pit.gd").place_words(where)]) if solo \
		else "The Sparring Pit is for one: leave the party to spar."
	DeepUi.voice(b, "ui_confirm")
	Tips.hold(b, Callable())
	b.add_theme_color_override("icon_normal_color", DeepUi.GOLD_HI)
	b.add_theme_color_override("icon_hover_color", DeepUi.GOLD_HI.lightened(0.25))
	b.add_theme_color_override("icon_pressed_color", DeepUi.GOLD_HI)
	b.size = b.get_combined_minimum_size()
	var tall: float = strip.get_combined_minimum_size().y
	var gap: float = DeepUi.pt(8) if DeepUi.phone else 14.0
	var strip_end: float = strip.position.x + strip.get_combined_minimum_size().x
	if strip_end + gap > right - b.size.x:
		## A long strip ("Final boss · The Glass Veins"): the mark alone, its word on its plate.
		b.text = ""
		b.size = b.get_combined_minimum_size()
	if strip_end + gap > right - b.size.x:
		## Still no room on the line: under it, at the right.
		b.position = Vector2(right - b.size.x, strip.position.y + tall + gap * 0.5)
		return b
	b.position = Vector2(right - b.size.x, strip.position.y + roundf((tall - b.size.y) * 0.5))
	return b

static func _card(parent: Control, rect: Rect2, tone: Variant, pad: Vector4) -> PanelContainer:
	## An ink plate (the kit's) placed on the panel at `rect`, with its own margins.
	var card := DeepUi.plate(parent, tone, 0.0)
	var style: StyleBox = card.get_theme_stylebox("panel")
	style.content_margin_left = pad.x
	style.content_margin_top = pad.y
	style.content_margin_right = pad.z
	style.content_margin_bottom = pad.w
	card.position = rect.position
	card.custom_minimum_size = rect.size
	card.size = rect.size
	return card

static func _unknown(home: Control, holder: Control, key: String) -> void:
	## Not met: where to look, and nothing else. The place is said as exactly as a met one's
	## (the depths, the landing, the bottom floor): its name, dice and moves stay hidden.
	var stats: Rect2 = _layout.stats
	var card := _card(holder, Rect2(stats.position, Vector2(stats.size.x, PANEL_FOOT - stats.position.y)), "slate", Vector4(24, 18, 22, 18))
	card.name = "CreatureUnknown"
	var box := DeepUi.vbox(card, 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said := DeepUi.wrap(box, "Not met yet. Its name, its dice, and what it does are written down the first time a fight opens on it.", 16, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, stats.size.x - 46.0)
	said.add_theme_font_override("font", DeepUi.semibold_font())
	DeepUi.small_label(box, "Where to look", DeepUi.DIM, DeepUi.GOLD)
	var lines: Array = []
	for haunt in _places(key):
		var line: Array = _haunt_words(home.profile, haunt)
		if not lines.has(str(line[1])):
			lines.append(str(line[1]))
			var row := DeepUi.hbox(box, 8)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			DeepUi.icon(row, str(line[0]), 16, DeepUi.GOLD_HI).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			DeepUi.wrap(row, str(line[1]), 15, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, stats.size.x - 72.0)
	home.enter(card, 0.22)

static func _name_of(profile: Dictionary, key: String) -> String:
	## Another creature, by name once the player has met it.
	if not DeepBestiary.known(profile, key):
		return "a creature you have not met"
	return str(DeepContent.creature(key).get("name", key))

# --- its dice, a page a die -----------------------------------------------------------------------

static func _dice_card(home: Control, holder: Control, key: String, def: Dictionary, foe: Dictionary, record: Dictionary) -> void:
	## Its dice and their moves on an ink card across the panel (`.qfb-info`): a page a die, every
	## move on it in two columns (its mark, its name, its faces as small faces of the die, what it
	## does); what lands on no face on the last die's page or its own; then the field notes. Tabs
	## over the pages, one a die (BestiaryLeaves).
	var card := _card(holder, _layout.info, "coral", INFO_PAD)
	card.name = "CreatureDice"
	var box := DeepUi.vbox(card, 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home.region(box, "bestiary_leaf", func(inner: Control) -> void: _leaves(home, inner, key, def, record, foe))
	home.enter(card, 0.26)

static func _inner() -> Vector2:
	## What a page of the dice card has at the most (the frame at its least): its width, and its
	## height under the tabs. Rows are set closer only past this.
	return Vector2(INFO.size.x - INFO_PAD.x - INFO_PAD.z, INFO.size.y - INFO_PAD.y - INFO_PAD.w - TABS_TALL - 8.0)

## The creature on show's panel, as `_lay` set it: {name_px, strip_y, frame, stats, info}.
static var _layout: Dictionary = {}
## The panel box's foot, the frame's least and most (the board's 236 x 300 less its shadow).
const PANEL_FOOT: float = 868.0
const FRAME_LEAST: float = 124.0
const FRAME_MOST := Vector2(230, 290)
## The frame's height the name gives way for: past it, the name stays large.
const FRAME_GOOD: float = 230.0
## How much taller a page's rows stand than their estimate, for sizing the card (measured at the
## smallest window's text with probe_dice.gd; the busiest pages ran 1.33 over).
const SIZE_SPARE: float = 1.4

static func card_need(home: Control, key: String, def: Dictionary, record: Dictionary, foe: Dictionary) -> float:
	## How tall the dice card stands for this creature: its busiest page (as it is set: closer
	## rows where the most room would not hold them), with the tabs and the card's margins. The
	## same on every page of one creature, so the card never jumps as its tabs are turned.
	var room: Vector2 = _inner()
	var most: float = 0.0
	for page in leaves(home, key, def, record, foe, room):
		most = maxf(most, _page_need(page, foe, room.x))
	return minf(INFO.size.y, most + TABS_TALL + 8.0 + INFO_PAD.y + INFO_PAD.w + 6.0)

static func _page_need(page: Dictionary, foe: Dictionary, width: float) -> float:
	## A page's height as drawn: the estimates run short of the rows as they stand (measured at
	## the smallest window's text with probe_dice.gd), so they are taken with room to spare.
	if bool(page.get("notes", false)):
		return _notes_tall(page.items, width) * 1.2
	var dense: bool = bool(page.get("dense", false))
	return (_caption_tall() if page.has("group") else 0.0) + _grid_tall(page.items, foe, width, dense) * (DENSE_SPARE if dense else SIZE_SPARE)

## How much taller the closer rows stand than their estimate.
const DENSE_SPARE: float = 1.6

static func _lay(need: float) -> Dictionary:
	## The panel's split for a dice card `need` tall: the name as large as the rest allows (178
	## where it can, down to NAME_MOST), the frame filling what is left above the card (between
	## FRAME_LEAST and FRAME_MOST, the board's shape), the stats card beside it at its height,
	## and the dice card to the panel's foot.
	var px: int = 178
	var strip_y: float = 0.0
	var top: float = 0.0
	var row: float = 0.0
	while true:
		strip_y = 100.0 + float(px) * 0.88
		top = strip_y + 62.0
		row = PANEL_FOOT - top - need - 14.0
		if row >= FRAME_GOOD or px <= NAME_MOST:
			break
		px -= 6
	var tall: float = clampf(row, FRAME_LEAST, FRAME_MOST.y)
	var wide: float = clampf(tall * 0.79, FRAME_LEAST, FRAME_MOST.x)
	var frame := Rect2(26, top, wide, tall)
	var stats := Rect2(26.0 + wide + 26.0, top, 644.0 - wide - 26.0, tall)
	var info_y: float = top + tall + 14.0
	return {"name_px": px, "strip_y": strip_y, "frame": frame, "stats": stats, "info": Rect2(26, info_y, 644, PANEL_FOOT - info_y)}

static func _columns() -> int:
	## Two columns of moves across the desk's card; one down the phone's.
	return 1 if DeepUi.phone else 2

static func leaves(home: Control, key: String, def: Dictionary, record: Dictionary, foe: Dictionary, room: Vector2) -> Array:
	## Every page of the card, as {name, tip, items, group?, dense, columns}: a die's (or a set of
	## like dice's) moves on one page, set closer (`dense`) where they would not fit; what lands on
	## no face on the last die's page when it fits there, else a page of its own (More); the
	## field notes (Notes), with where it lives on a page of its own when the two do not fit.
	var out: Array = []
	var all: Array = CreatureLedger.groups(foe)
	for group in all:
		var items: Array = []
		for entry in group.moves:
			items.append({"kind": "face", "entry": entry, "group": group})
		out.append({"name": CreatureLedger.group_name(group, all), "tip": CreatureLedger.group_caption(group, all), "group": group, "items": items})
	var loose: Dictionary = CreatureLedger.extras(foe)
	var rest: Array = []
	for move in loose.matches:
		rest.append({"kind": "match", "move": move})
	for pair in loose.waiting:
		rest.append({"kind": "waiting", "move": pair[0], "from": str(pair[1])})
	for move in loose.called:
		rest.append({"kind": "called", "move": move})
	for pair in loose.traits:
		rest.append({"kind": "trait", "key": str(pair[0]), "value": pair[1]})
	if not rest.is_empty():
		var last: Dictionary = out.back() if not out.is_empty() else {}
		if last.has("group") and _fit(last.items + rest, foe, room, true) >= 0:
			last.items.append_array(rest)
		else:
			out.append({"name": "More", "tip": "What lands on no face of its own, and what it is", "items": rest})
	## A die's moves at the full size, in two columns on the desk: the closer rows (`dense`) put
	## the faces beside the words and run taller in a column this narrow (measured at the smallest
	## window's text, November 30, 2026).
	for page in out:
		page["dense"] = _dense_for(page, foe, room)
	## The field notes: its phases (once seen), where it was met, and where it lives.
	var notes: Array = []
	var phases: Array = phase_lines(home.profile, key)
	if not phases.is_empty():
		notes.append({"kind": "section", "text": "Phases", "name": "BestiaryPhases"})
		for line in phases:
			notes.append({"kind": "line", "glyph": str(line.glyph), "text": str(line.words), "tip": str(line.tip)})
	var met_in: Array = []
	var mines: Dictionary = record.get("mines", {})
	for mine in DeepContent.mines_in_order():
		if mines.has(str(mine)):
			met_in.append("%s (to depth %d)" % [DeepContent.mine_name(str(mine)), int(mines[str(mine)])])
	if not met_in.is_empty():
		notes.append({"kind": "section", "text": "Met in"})
		notes.append({"kind": "line", "glyph": "map", "text": ", ".join(met_in) + ".", "tip": ""})
	var lives: Array = [ {"kind": "section", "text": "Where it lives"}]
	var said: Array = []
	for haunt in _places(key):
		var line: Array = _haunt_words(home.profile, haunt)
		if not said.has(str(line[1])):
			said.append(str(line[1]))
			lives.append({"kind": "line", "glyph": str(line[0]), "text": str(line[1]), "tip": ""})
	if _notes_tall(notes + lives, room.x) <= room.y:
		out.append({"name": "Notes", "tip": "Where it was met, where it lives, and what it does as a boss", "items": notes + lives, "notes": true})
	else:
		out.append({"name": "Notes", "tip": "Where it was met, and what it does as a boss", "items": notes, "notes": true})
		out.append({"name": "Where it lives", "tip": "Every place it is found", "items": lives, "notes": true})
	return out

## For measuring only (build/poster_impl/lanes/pages-a/probe_dice.gd): 0 or 1 sets every page's rows.
static var probe_dense: int = -1

static func _dense_for(page: Dictionary, foe: Dictionary, room: Vector2) -> bool:
	## Whether a page's moves are set closer: only where they would not fit at the full size.
	if probe_dense >= 0:
		return probe_dense == 1
	if room.y > 9000.0 or not page.has("items"):
		return false
	var top: float = _caption_tall() if page.has("group") else 0.0
	return top + _grid_tall(page.items, foe, room.x, false) * TALL_SPARE > room.y

## How much taller the full rows stand than their estimate (measured at the smallest window's text).
const TALL_SPARE: float = 1.25

static func _notes_tall(items: Array, width: float) -> float:
	var total: float = 0.0
	for item in items:
		total += _item_tall(item, {}, width, false)
	return total

static func _fit(items: Array, foe: Dictionary, room: Vector2, captioned: bool) -> int:
	## How a page's moves are set: 0 at the full size, 1 closer (a line a move), -1 when even
	## that does not fit the page. A page that scrolls (the phone's) is always 0.
	if room.y > 9000.0:
		return 0
	var top: float = _caption_tall() if captioned else 0.0
	for dense in [false, true]:
		if top + _grid_tall(items, foe, room.x, dense) <= room.y:
			return 1 if dense else 0
	return -1

static func _grid_tall(items: Array, foe: Dictionary, width: float, dense: bool) -> float:
	## The page's moves in its columns, row by row: each row as tall as the taller of its pair.
	var columns: int = _columns()
	var column_w: float = (width - 14.0 * float(columns - 1)) / float(columns)
	var total: float = 0.0
	var at: int = 0
	while at < items.size():
		var row: float = 0.0
		for k in range(columns):
			if at + k < items.size():
				row = maxf(row, _item_tall(items[at + k], foe, column_w, dense))
		total += row
		at += columns
	return total

static func _caption_tall() -> float:
	return _probe("Lamp", 24, 0.0, DeepUi.display_font()) + 8.0

static func _item_tall(item: Dictionary, foe: Dictionary, width: float, dense: bool) -> float:
	## How tall one item of a page stands at `width`, with the gap under it.
	var gap: float = MOVE_GAP
	match str(item.kind):
		"section":
			return float(DeepUi.readable(13)) + 12.0
		"line":
			return _tall(str(item.text), 15, width - 26.0) + 8.0
		"trait":
			var line: Array = CreatureLedger.trait_line(foe, str(item.key), item.value)
			return _probe("Bury", NAME_SIZE, 0.0, DeepUi.display_font()) + 2.0 + _tall(str(line[2]), 15, width - FACES_WIDE - 12.0) + gap
	var move: Dictionary = _move_of(item, foe)
	var words: String = _move_words(foe, move)
	if dense:
		## Look.poster_row, dense: the mark, the name in bold and the words on one wrapped line, the
		## faces at its right end.
		var faces: int = int(item.get("entry", {}).get("count", 0))
		var right: float = (float(faces) * (Look.POSTER_FACE_DENSE + 4.0) + 8.0) if faces > 0 else 70.0
		var said: String = str(move.get("name", "")) + "  " + words
		return _tall(said, Look.WORD_SIZE + 1, maxf(60.0, width - 16.0 - 8.0 - right)) + 14.0 + gap
	## Look.poster_row: its name's line (the display name, the faces beside it), its words under
	## the whole width, and the row's own padding.
	var line_h: float = maxf(_probe("Bury", Look.POSTER_NAME, 0.0, DeepUi.display_font()), Look.POSTER_FACE + 4.0)
	var under: float = (4.0 + _tall(words, Look.POSTER_WORDS, width)) if not words.is_empty() else 0.0
	return line_h + under + 16.0 + gap

static func _tall(text: String, size: int, width: float) -> float:
	## Words as a move's row sets them (CreatureLedger.words: the kit's face for the size), with a
	## little to spare for a rich label's lines.
	return _probe(text, size, width, DeepUi.text_face(DeepUi.readable(size))) * 1.08 + 2.0

static var _probed: Dictionary = {}

static func _probe(text: String, size: int, width: float, font: Font) -> float:
	## How tall a label of these words stands, measured on a label as the page sets it (wrapped
	## to `width`, or on one line for 0), so a page is split where it really runs out.
	var px: int = DeepUi.readable(size)
	var key: String = "%s|%d|%d|%d" % [text, px, int(width), font.get_instance_id()]
	if _probed.has(key):
		return _probed[key]
	var probe := Label.new()
	probe.text = text
	probe.add_theme_font_override("font", font)
	probe.add_theme_font_size_override("font_size", px)
	if width > 0.0:
		probe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		probe.size = Vector2(width, 0)
	var tall: float = probe.get_minimum_size().y
	probe.free()
	_probed[key] = tall
	return tall

static func _move_of(item: Dictionary, foe: Dictionary) -> Dictionary:
	if item.has("move"):
		return item.move
	var entry: Dictionary = item.entry
	var move: Dictionary = DeepCreatures.move_in(DeepCreatures.moves_for(foe), str(entry.move))
	return move if not move.is_empty() else {"name": str(entry.move), "mark": str(entry.mark), "kind": str(entry.kind)}

static func _move_words(foe: Dictionary, move: Dictionary) -> String:
	return DeepCreatures.move_text(foe, move)

static func _leaves(home: Control, box: Control, key: String, def: Dictionary, record: Dictionary, foe: Dictionary) -> void:
	var room: Vector2 = _inner()
	var pages: Array = leaves(home, key, def, record, foe, room)
	var at: int = clampi(int(home._bestiary_leaf), 0, pages.size() - 1)
	## One tab a die, then More (when anything is left over) and Notes: each its whole word.
	var tabs := HBoxContainer.new()
	tabs.name = "BestiaryLeaves"
	tabs.add_theme_constant_override("separation", 6)
	tabs.custom_minimum_size.y = TABS_TALL - 4.0
	box.add_child(tabs)
	for index in range(pages.size()):
		var to: int = index
		var tab := DeepUi.tab_button(tabs, "", str(pages[index].name), index == at, func() -> void:
			home._bestiary_leaf = to
			if not home.redraw(["bestiary_leaf"]):
				home._render(), 14)
		tab.name = "Leaf_" + str(pages[index].name).replace(" ", "_")
		## Words alone: a mark's room left empty took a page name's width.
		tab.icon = null
		tab.tooltip_text = str(pages[index].get("tip", ""))
	var page := DeepUi.vbox(box, 0)
	page.name = "BestiaryPage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page(home, page, foe, pages[at], room)

static func _page(home: Control, page: Control, foe: Dictionary, spec: Dictionary, room: Vector2) -> void:
	## One page: a die's caption ("Lamp  d6 · 6 faces") and its moves in the card's columns, or
	## what lands on no face, or the field notes.
	if spec.has("group"):
		var group: Dictionary = spec.group
		var head := DeepUi.hbox(page, 10)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var called := DeepUi.label(head, str(spec.name), 24, DeepUi.PAPER)
		called.add_theme_font_override("font", DeepUi.display_font())
		if not DeepUi.headless():
			called.material = DeepUi.lean_material()
		var shape: String = str(group.shape).to_lower()
		var kind := DeepUi.label(head, ("%s ×%d · %d faces each" % [shape, int(group.count), int(group.faces)]) if int(group.count) > 1 else ("%s · %d faces" % [shape, int(group.faces)]), 14, DeepUi.MUTED)
		kind.add_theme_font_override("font", DeepUi.bold_font())
		kind.size_flags_vertical = Control.SIZE_SHRINK_END
		DeepUi.gap(page, 8)
	if bool(spec.get("notes", false)):
		for item in spec.items:
			if str(item.kind) == "section":
				var title := DeepUi.small_label(page, str(item.text), DeepUi.DIM, DeepUi.GOLD)
				if item.has("name"):
					title.name = str(item.name)
				DeepUi.gap(page, 6)
				continue
			var row := DeepUi.hbox(page, 8)
			row.mouse_filter = Control.MOUSE_FILTER_PASS if not str(item.tip).is_empty() else Control.MOUSE_FILTER_IGNORE
			row.tooltip_text = str(item.tip)
			var mark := DeepUi.icon(row, str(item.glyph), 16, DeepUi.GOLD_HI)
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var words := DeepUi.wrap(row, str(item.text), 15, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, room.x - 26.0)
			words.add_theme_font_override("font", DeepUi.semibold_font())
			words.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if not str(item.tip).is_empty():
				Tips.hold(row, Callable())
			DeepUi.gap(page, 8)
		return
	## The moves, in the card's columns: the fight's own rows (Look.poster_row, lane foes).
	var columns: int = _columns()
	var column_w: float = (room.x - 14.0 * float(columns - 1)) / float(columns)
	var dense: bool = bool(spec.get("dense", false))
	var grid := GridContainer.new()
	grid.name = "BestiaryMoves"
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 0)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(grid)
	for item in spec.items:
		var cell := DeepUi.vbox(grid, 0)
		cell.custom_minimum_size.x = column_w
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if str(item.kind) == "trait":
			_trait_row(cell, foe, item, column_w)
		else:
			var move: Dictionary = _move_of(item, foe)
			var note: String = ""
			match str(item.kind):
				"match":
					note = CreatureLedger.match_note(move)
				"waiting":
					note = ("from " + str(item.from)) if not str(item.get("from", "")).is_empty() else "no face yet"
				"called":
					note = {"emerge": "as it comes up", "on_death": "when it dies", "action_begin": "each action"}.get(str(move.get("trigger", {}).get("kind", "")),
						DeepCreatures.trigger_words(move, foe).to_lower())
			var faces: int = int(item.get("entry", {}).get("count", 0)) if str(item.kind) == "face" else 0
			Look.poster_row(cell, foe, move, faces, note, dense, false, column_w).name = "Move_" + str(move.get("name", "")).replace(" ", "_")
		DeepUi.gap(cell, MOVE_GAP)

static func _trait_row(parent: Control, foe: Dictionary, item: Dictionary, width: float) -> void:
	## A trait it carries: its mark and name in the trait's violet, "always", and what it means.
	var line: Array = CreatureLedger.trait_line(foe, str(item.key), item.value)
	var top := DeepUi.hbox(parent, 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(top, str(line[0]), 18, DeepUi.TRAIT).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var named := DeepUi.label(top, str(line[1]), NAME_SIZE, DeepUi.TRAIT)
	named.add_theme_font_override("font", DeepUi.display_font())
	if not DeepUi.headless():
		named.material = DeepUi.lean_material()
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var always := DeepUi.label(top, "always", 13, DeepUi.DIM)
	always.add_theme_font_override("font", DeepUi.bold_font())
	CreatureLedger.words(parent, str(line[2]), 15, DeepUi.MUTED, width, foe)

# --- its numbers and the player's record --------------------------------------------------------

static func _stats(home: Control, holder: Control, def: Dictionary, record: Dictionary) -> void:
	## Its health, threat and block as written, the one line to remember (`.qfb-stats`), and the
	## player's record against it (`.qfb-record`): met, slain, fights lost, when first met.
	var stats: Rect2 = _layout.stats
	var card := _card(holder, stats, "coral", Vector4(24, 12, 22, 12))
	card.name = "CreatureStats"
	var box := DeepUi.vbox(card, 8)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nums := DeepUi.hbox(box, 18)
	nums.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var facts: Array = [["Health", "heart", str(int(def.get("hp", 0))), DeepUi.GO_HI, "Its health as written. Deeper floors, deeper mines, and a bigger party breed it tougher."],
		["Threat", "skull", str(int(def.get("threat", 1))), DeepUi.MUTED, "How much of a fight's budget it takes. Fights are made from a budget that grows with depth and the party."]]
	if int(def.get("block", 0)) > 0:
		facts.append(["Block", "shield", str(int(def.block)), DeepUi.BLOCK, "The block it starts every fight with, as written. Like its health, it grows deeper down."])
	for index in range(facts.size()):
		if index > 0:
			var rule := ColorRect.new()
			rule.color = DeepUi.LINE
			rule.custom_minimum_size = Vector2(2, 40)
			rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nums.add_child(rule)
		var fact: Array = facts[index]
		var cell := DeepUi.vbox(nums, 6)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.tooltip_text = str(fact[4])
		DeepUi.small_label(cell, str(fact[0])).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var value := DeepUi.hbox(cell, 8)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.icon(value, str(fact[1]), 22, fact[3]).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number := DeepUi.label(value, str(fact[2]), 26, DeepUi.PAPER)
		number.add_theme_font_override("font", DeepUi.bold_font())
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Tips.hold(cell, Callable())
	## Said on the page, not only on the hover: a fight's numbers are these after the mine, the
	## depth and the party have bred it tougher (a Quarry Rail Rat of 9 meets you with 17), so
	## the page read as wrong (December 5, 2026).
	var written := DeepUi.wrap(nums, AS_WRITTEN, 14, DeepUi.MUTED)
	written.name = "AsWritten"
	written.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	written.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tip: String = str(def.get("tip", ""))
	if not tip.is_empty():
		var line := DeepUi.hbox(box, 8)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.icon(line, "eye", 16, DeepUi.GOLD_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var remember := RichTextLabel.new()
		remember.name = "Remember"
		remember.fit_content = true
		remember.scroll_active = false
		remember.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		## The card's width less its margins and the mark: held inside the card, never past it.
		remember.custom_minimum_size.x = stats.size.x - 46.0 - 24.0
		remember.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.set_text_size(remember, 14)
		remember.add_theme_font_override("normal_font", DeepUi.semibold_font())
		remember.add_theme_font_override("bold_font", DeepUi.bold_font())
		remember.add_theme_font_size_override("bold_font_size", DeepUi.readable(14))
		remember.add_theme_color_override("default_color", DeepUi.PAPER)
		line.add_child(remember)
		remember.push_bold()
		remember.push_color(DeepUi.GOLD_HI)
		remember.add_text("Remember: ")
		remember.pop()
		remember.pop()
		remember.add_text(tip)
	## The record: the numbers in bold, the date muted (where it was met is on the Notes page).
	var tally := DeepUi.hbox(box, 16)
	tally.name = "CreatureRecord"
	tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry in [[int(record.get("met", 0)), "met", "How many of it you have come up against."],
			[int(record.get("slain", 0)), "slain", "How many of it fell in fights you were in."],
			[int(record.get("lost", 0)), "fights lost", "Fights you lost with it still standing."]]:
		var cell := DeepUi.hbox(tally, 5)
		cell.tooltip_text = str(entry[2])
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		var value := DeepUi.label(cell, DeepUi.number(int(entry[0])), 16, DeepUi.PAPER)
		value.add_theme_font_override("font", DeepUi.bold_font())
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var word := DeepUi.label(cell, str(entry[1]), 14, DeepUi.MUTED)
		word.add_theme_font_override("font", DeepUi.semibold_font())
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Tips.hold(cell, Callable())
	var first: String = str(record.get("first", ""))
	if not first.is_empty():
		DeepUi.spacer(tally)
		DeepUi.stat(tally, "calendar", first, DeepUi.MUTED, 14, "First met")
	home.enter(card, 0.22)

# --- the words its notes are made of -------------------------------------------------------------

static func phase_lines(profile: Dictionary, key: String) -> Array:
	## A boss that has to be beaten more than once (`rising`), once this player has watched it
	## get back up: how many phases it has and the share of its health each holds, then a line
	## for each time it rises, as {glyph, words, tip}. Nothing before then: the first time it
	## gets back up is a surprise (owner, November 18, 2026).
	var rising: Dictionary = DeepContent.creature(key).get("rising", {})
	var rises: Array = rising.get("rises", [])
	if rises.is_empty() or not DeepBestiary.seen_rising(profile, key):
		return []
	var lines: Array = [ {"glyph": "heart", "words": "%s phases, each with %d%% of its health." % [str(COUNT_WORDS[clampi(rises.size(), 0, COUNT_WORDS.size() - 1)]), clampi(int(rising.get("health_pct", 100)), 1, 100)],
		"tip": "When its health runs out it stays on 1 health, and on its next action it gets back up at full health with everything on it shed."}]
	for index in range(rises.size()):
		var rise: Dictionary = rises[index]
		var called: String = str(rise.get("name", ""))
		## The mark of the first trait it takes, and under the pointer what each of them does.
		var glyph: String = "question"
		var meanings: Array = []
		for trait_key in rise.get("traits", {}):
			var chip: Dictionary = EffectChips.trait_entry(str(trait_key), rise.traits[trait_key])
			if meanings.is_empty():
				glyph = str(chip.glyph)
			meanings.append("%s: %s" % [str(chip.title), str(chip.text)])
		lines.append({"glyph": glyph, "words": "%s: %s" % [called if not called.is_empty() else DeepCreatures.bar_title(index + 1), DeepCreatures.rise_words(rise)],
			"tip": "\n".join(meanings)})
	return lines

static func _places(key: String) -> Array:
	## Every place it is found, a mine's bands gathered into one entry however many stretches
	## of it the creature is drawn in, so each mine is said as one line.
	var haunts: Array = []
	## The endless mines that remember it as one of their smaller Wardens, each said once.
	var between: Array = []
	for haunt in DeepBestiary.haunts(key):
		var last: Dictionary = haunts.back() if not haunts.is_empty() else {}
		if str(haunt.kind) == "band" and str(last.get("kind", "")) == "band" and str(last.get("mine", "")) == str(haunt.mine):
			last.spans.append(haunt)
		elif str(haunt.kind) == "band":
			haunts.append({"kind": "band", "mine": str(haunt.mine), "spans": [haunt]})
		elif str(haunt.kind) == "remembered" and not between.has(str(haunt.mine)) and DeepContent.mine(str(haunt.mine)).get("remembered_wardens", []).has(key):
			## A smaller Warden, remembered at the landing halfway between two of the bosses the
			## mine remembers (DeepDescent.stands_between), not one of those bosses.
			between.append(str(haunt.mine))
			haunts.append({"kind": "remembered", "mine": str(haunt.mine), "between": true})
		else:
			haunts.append(haunt)
	return haunts

static func _haunt_words(profile: Dictionary, haunt: Dictionary) -> Array:
	## [glyph, words] for one place it is found.
	var mine: String = DeepContent.mine_name(str(haunt.get("mine", "")))
	match str(haunt.kind):
		"band":
			var stretches: Array = []
			for span in haunt.get("spans", [haunt]):
				var from: int = int(span.from)
				var to: int = int(span.to)
				if to <= 0:
					stretches.append("every floor" if from <= 1 else "depth %d on down" % from)
				else:
					stretches.append("depths %d–%d" % [from, to])
			return ["pick", "%s · %s" % [mine, " and ".join(stretches)]]
		"warden":
			return ["crown", "%s · Warden of the landing near depth %d" % [mine, int(haunt.depth)]]
		"boss":
			return ["crown", "%s · final boss, on the bottom floor (depth %d)" % [mine, int(haunt.depth)]]
		"remembered":
			if bool(haunt.get("between", false)):
				return ["crown", "%s · comes back on the landing halfway between two of its Wardens, with a trait more" % mine]
			return ["crown", "%s · comes back as one of its Wardens, with a trait more" % mine]
		"unmade":
			return ["crown", "%s · every %dth floor, in place of a Warden" % [mine, int(haunt.every)]]
		"escort":
			return ["copy", "Walks in beside %s" % _name_of(profile, str(haunt.of))]
		"summoned":
			return ["copy", "Called into fights by %s" % _name_of(profile, str(haunt.by))]
		"echo":
			var names: Array = haunt.get("mines", []).map(func(k: Variant) -> String: return DeepContent.mine_name(str(k)))
			return ["ghost", "Takes the shape of a creature from %s" % DeepUi.series(names, "or")]
	return ["spark", str(haunt.kind)]
