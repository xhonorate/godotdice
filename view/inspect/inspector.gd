extends CanvasLayer
## The close look: right-click a stone, a die, a Geode or a creature anywhere and it opens here,
## large and live, with everything there is to know about it laid out beside it. The same
## sheet, dressed with light and a title, is how a new stone is presented when one is won.
##
## One sheet at a time, above every screen. Escape, a right-click or a click outside closes
## it. The 3D view inside it is the only one it costs, and only while it is open.
##
## The sheet never scrolls. Its name and tags stay at the top; what is said about the thing
## is split into pages (a stone's skill and its four C's; a creature's dice, a page a die),
## turned by the tabs under the name or by the arrow keys.

const GemView = preload("res://view/gems/gem_view.gd")
const DiceView = preload("res://view/dice/dice_view.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const EffectChips = preload("res://view/battle/effect_chips.gd")
## The creatures' models are loaded the first time one is shown, not with the workshop (the
## owner's workshop review L2, December 2, 2026: they are a large share of its scripts).
const CREATURE_STAGE: String = "res://view/creatures/creature_stage.gd"
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const GeodeView = preload("res://view/gems/geode_view.gd")
const ConquestSheet = preload("res://view/inspect/conquest_sheet.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")
const CutMarks = preload("res://view/gems/cut_marks.gd")
const CreatureLedger = preload("res://view/inspect/creature_ledger.gd")
const Look = preload("res://view/battle/creature_look.gd")

const FACE_TEXT: Dictionary = {
	"wild": "Wild: counts as any value for patterns, and as the die's top face for totals.",
	"exploding": "Exploding: rolls again and adds the result, up to three times.",
	"shiny": "Shiny: one Resonance more for every gem it helps light.",
	"golden": "Golden: pays pyrite every time it is rolled.",
	"tally": "Tally: goes up by 1 permanently each time it's rolled.",
	"sticky": "Sticky: carries into the next turn instead of being thrown again.",
	"twin": "Twin: counts as two dice in every set.",
	"doubled": "Doubled: counts as double its number everywhere.",
	"locked": "Locked: once it shows, the die cannot be rerolled for the rest of the fight.",
	"blank": "Blank: has no value and doesn't count toward any pattern."}
## What the Compare page has room for inside the sheet's own right-hand column.
const COMPARE_WIDTH := 560.0
## The sheet in the Facet look: what it keeps clear inside its edges (across, down) and how far
## its top is set right of its foot, as a share of its height.
const SHEET_PAD := Vector2(22, 20)
const SHEET_SLOPE: float = 0.025
const TERM_WORDS: Dictionary = {"high": "its highest die", "low": "its lowest die", "total": "its total", "value": "the matched value",
	"second": "the second matched value", "count": "the number of matching dice", "max_total": "the most its dice could roll",
	"odd": "its odd dice", "even": "its even dice", "distinct": "its different values", "run_high": "the top of its run",
	"run_length": "the length of its run", "set_value": "its best set's value", "set_count": "the size of its best set",
	"depth": "the depth", "turn": "the turn number", "dice": "its number of dice", "block": "its block", "hp": "its health",
	"hp_missing": "its missing health", "missing": "how far its total falls short"}
const TARGET_WORDS: Dictionary = {"hero": "one of you", "heroes": "all of you", "self": "itself", "enemy": "the target",
	"enemies": "every creature", "allies": "its allies", "all": "everyone"}

static var _sheet: CanvasLayer = null
## The workshop's vault, by skill, so a stone looked at anywhere — a stall's counter, a
## Warden's hoard, the bag halfway down the mine — can say whether one of its skill is
## already kept at home and set the two side by side. The shell keeps it current.
static var vault: Dictionary = {}

var _dim: ColorRect
var _panel: PanelContainer
var _stage: Control
var _stage_hint: Label
## The name and tags, above the pages.
var _head: VBoxContainer
var _tabs: HBoxContainer
var _book: VBoxContainer
## The page being written to.
var _details: VBoxContainer
## Every page: {name, glyph, box}, and `stage` for a page that shows its own thing on the
## stage (a creature's die) in place of what the sheet opened with (`_stage_default`).
var _pages: Array = []
var _stage_default: Control = null
var _title: Label
var _rays: Control
var _close: Button
## The grade pill's popup: how its score is worked out, animated in over the ordinary page.
var _reveal: Control
var _compare_view: Control
var _compare_return_page: Control
## Every tween the popup's timeline is running, so a second click or a close can kill them
## before a late callback reaches into a row `_open_reveal` has already freed.
var _reveal_tweens: Array = []
## Dismissed and fading out: it takes no more input.
var _closing: bool = false
## The sheet's hand-drawn plate (Plates.Back): slate, under a bar of the thing's color.
var _back: Plates.Back
## Its buttons are a choice the game waits on: nothing but one of them puts it away.
var _holds_choice: bool = false
## The choice Escape stands for on a sheet that holds one (an action marked "escape": the
## "Not now" of an unlock sheet), or null when Escape is no answer (December 5, 2026).
var _escape: Button = null
## The conquest's line of what the pick passes by (`_frame_route`).
var _conquest_note: Label = null

# --- opening -------------------------------------------------------------------------------

static func is_open() -> bool:
	return _sheet != null and is_instance_valid(_sheet)

static func close() -> void:
	if is_open():
		_sheet.call("_dismiss")

static func _begin(tone: Color, fanfare: Dictionary = {}) -> CanvasLayer:
	if DisplayServer.get_name() == "headless":
		return null
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	if is_open():
		_sheet.queue_free()
	_sheet = load("res://view/inspect/inspector.gd").new()
	## A fanfare brings its own sound with it; a plain close look only slides open.
	if fanfare.is_empty():
		DeepAudio.play("ui_open", {"volume": 0.6})
	tree.root.add_child(_sheet)
	_sheet.call("_frame", tone, fanfare)
	return _sheet

static func stone(item: Dictionary, opts: Dictionary = {}) -> void:
	if DeepStone.is_geode(item):
		## A Geode brought up from a mine: the rock and its odds, nothing of what is inside.
		geode(item.geode, {"sealed": true, "profile": opts.get("profile", {}), "fanfare": opts.get("fanfare", {})})
		return
	if DeepStone.is_birthstone(item):
		## `opts.unit` is the delver wearing it down the mine: the sheet then says what the stone
		## has come to this run (a Renown's Trophies) and whose passive goes down with it.
		var own := _begin(GemMesh.tint(item), opts.get("fanfare", {}))
		if own != null:
			own.call("_fill_birthstone", item, opts)
		return
	var appraised: bool = bool(item.get("appraised", true))
	var tone: Color = DeepUi.tier_color(str(DeepStone.grade(item).tier)) if appraised else DeepUi.color(DeepStone.color(item))
	var sheet := _begin(tone, opts.get("fanfare", {}))
	if sheet != null:
		sheet.call("_fill_stone", item, opts)

static func die(item: Dictionary, opts: Dictionary = {}) -> void:
	var sheet := _begin(DiceIcons.die_palette(item).body, opts.get("fanfare", {}))
	if sheet != null:
		sheet.call("_fill_die", item, opts)

static func geode(shelf_geode: Dictionary, opts: Dictionary = {}) -> void:
	## A Geode on the Market's shelf: the rock itself, turned by hand, and its odds in full.
	## `opts.profile` marks the skills already found and the favorites.
	var sheet := _begin(load("res://view/gems/geode.gd").theme_tone(shelf_geode), opts.get("fanfare", {}))
	if sheet != null:
		sheet.call("_fill_geode", shelf_geode, opts)

static func creature(foe: Dictionary, battle: Dictionary = {}, opts: Dictionary = {}) -> void:
	var sheet := _begin(DeepUi.BAD if bool(foe.get("warden", false)) else Color("c8a8ff"))
	if sheet != null:
		sheet.call("_fill_creature", foe, battle, opts)

static func member(unit: Dictionary) -> void:
	## Another player of the party, looked at: their rail, their bag and their dice, read only.
	var tone: Color = DeepUi.INFO
	var stone: Dictionary = DeepStone.birthstone_for(unit)
	if not stone.is_empty():
		tone = GemMesh.tint(stone)
	var sheet := _begin(tone)
	if sheet != null:
		sheet.call("_fill_member", unit, tone)

static func gathering(title: String, text: String, glyph: String, stones: Array = [], dice: Array = [], captions: Array = []) -> void:
	## Everything a "+X" stood for, side by side on one sheet: the phantom dice past the three
	## in the tray, the Void gems past the three on a socket. `dice` are [die, face] pairs to
	## draw, captioned by `captions`. Each opens on its own with a right-click.
	var sheet := _begin(DeepUi.INFO)
	if sheet != null:
		sheet.call("_fill_gathering", title, text, glyph, stones, dice, captions)

static func announce(title: String, text: String, glyph: String, tone: Color = DeepUi.ACCENT, opts: Dictionary = {}) -> CanvasLayer:
	## A big moment with no object: a new setting, a new mine. `opts.subtitle` goes under the
	## title; `opts.actions` ([{label, glyph, tone, call, disabled}]) replaces its one button
	## with a choice, each closing the sheet before it calls. Returns the sheet, if one opened.
	var sheet := _begin(tone, {"title": title, "subtitle": str(opts.get("subtitle", "")), "actions": opts.get("actions", [])})
	if sheet != null:
		sheet.call("_fill_announcement", text, glyph, tone)
	return sheet

static func conquest(view: Dictionary, actions: Array, footnote: String = "") -> CanvasLayer:
	## A mine's final boss is dead: the map of the mines beside the mine below, and the two
	## ways out of the hall under the sheet. `view` is what ConquestSheet draws.
	var sheet := _begin(DeepUi.ACCENT_HI, {"layout": "route", "view": view, "title": "%s conquered" % DeepContent.mine_name(str(view.get("mine", ""))),
		"subtitle": ConquestSheet.subtitle(view), "actions": actions, "footnote": footnote})
	if sheet != null:
		sheet.call("_fill_conquest", view)
	return sheet

static func past_run(run: Dictionary, dig: Callable = Callable()) -> void:
	## A run from the ledger, opened again (K5): who dug it and how it ended, its tally, the gems
	## taken down, and its seed with a copy key; `dig` starts the Descend page on that seed.
	var outcome: String = str(run.get("outcome", ""))
	var tone: Color = DeepUi.BAD if outcome == "fallen" else (DeepUi.ACCENT if outcome == "conquered" else DeepUi.GOOD)
	if bool(run.get("daily", false)):
		tone = DeepUi.INFO
	var sheet := _begin(tone)
	if sheet != null:
		sheet.call("_fill_past_run", run, dig, tone)

static func lapidary(character_key: String) -> void:
	## Someone new comes to the workshop: their plate and their Birthstone turning beside it,
	## and everything about them read out a line at a time rather than all at once.
	var character: Dictionary = DeepContent.character(character_key)
	if character.is_empty():
		return
	var stone: Dictionary = DeepStone.birthstone(character_key)
	var tone: Color = GemMesh.tint(stone) if not stone.is_empty() else DeepUi.ACCENT
	## On the phone its title stands at the top of the screen, where the run's strip and a hall's
	## banner are: they are dimmed out of the way, and the line under the title (the sheet names
	## them and their calling at its head anyway) is left off for the room (December 5, 2026).
	var fanfare: Dictionary = {"title": "A new delver", "subtitle": DeepContent.character_title(character_key), "button": "Take them on"}
	if DeepUi.phone:
		fanfare.dim = 0.94
		fanfare.erase("subtitle")
	var sheet := _begin(tone, fanfare)
	if sheet != null:
		sheet.call("_fill_lapidary", character_key, tone)

# --- the frame -----------------------------------------------------------------------------

func _frame(tone: Color, fanfare: Dictionary) -> void:
	if str(fanfare.get("layout", "")) == "route":
		_frame_route(tone, fanfare)
		return
	layer = 60
	var root := Control.new()
	DeepUi.use_theme(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_dim = ColorRect.new()
	## A moment may dim what is behind it deeper (`dim`): a new delver's title on the phone stood
	## over the hall's banner showing through (December 5, 2026).
	## Every won thing's title stands over the top of the screen, where the run's strip and the
	## room's banner are: dimmed deeper than a close look, or their words ran into the title (the
	## UI audit, December 9, 2026: "The Upper Galleries · Warden's APPRAISED" on the phone, "A NEW
	## DELVER" over a legible "THE BOTTOM OF THE QUARRY" on the desk).
	var deep: float = 0.74
	if not fanfare.is_empty():
		deep = 0.94 if DeepUi.phone else 0.92
	_dim.color = Color(0.0, 0.0, 0.01, float(fanfare.get("dim", deep)))
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	## A sheet whose buttons are a choice the game waits on (a conquered mine's two ways out)
	## stays up until one is taken: a tap beside it is not an answer (November 10, 2026).
	_holds_choice = not fanfare.get("actions", []).is_empty()
	_escape = null
	_dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			## The grade's count or the comparison stands over the page: a tap outside puts that
			## away first, then the sheet.
			if _close_overlay():
				return
			if _holds_choice:
				if not DeepUi.headless():
					DeepUi.shake(_panel, 4.0, 0.2)
				return
			_dismiss())
	root.add_child(_dim)
	if not fanfare.is_empty():
		_rays = Rays.new(tone)
		_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(_rays)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## On the phone centred between the side insets, which differ since only the island's side
	## keeps the full one (review E1, December 3, 2026).
	if DeepUi.phone:
		centre.offset_left = DeepUi.safe_left
		centre.offset_right = -DeepUi.safe_right
	root.add_child(centre)
	var column := DeepUi.vbox(centre, int(DeepUi.pt(4)) if DeepUi.phone else 14)
	if not fanfare.is_empty():
		## A won thing's banner: its title as a Facet name in paper over a hard shadow of its color.
		_title = DeepUi.facet_name(column, str(fanfare.get("title", "")), 36 if DeepUi.phone else int(fanfare.get("title_size", 44)), fanfare.get("title_color", DeepUi.PAPER), fanfare.get("title_shade", tone.darkened(0.15)), HORIZONTAL_ALIGNMENT_CENTER)
		_cap_line(_title)
		if not str(fanfare.get("subtitle", "")).is_empty():
			_cap_line(DeepUi.label(column, str(fanfare.subtitle), 12 if DeepUi.phone else 16, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER))
		## Whatever else a moment says under its name (a conquest's pills), drawn by the caller.
		var header: Callable = fanfare.get("header", Callable())
		if header.is_valid():
			header.call(column)
	## The sheet in the Poster look: an opaque ink plate, its ends leaning, a bar of the thing's
	## own color along its top and a hard shadow in that color's shade under it. The thing's name
	## stands on a dotted field of that color at the head of the words (`_named`).
	_panel = PanelContainer.new()
	var style := Plates.bare(SHEET_PAD.x, SHEET_PAD.y)
	style.content_margin_top = SHEET_PAD.y + 4.0
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_back = Plates.back(_panel, {"fill": DeepUi.INK, "slope": SHEET_SLOPE, "bar": [tone], "shadow": Vector2(12, 12), "shadow_tone": DeepUi.family(tone).shadow})
	_panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _close_overlay():
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not _holds_choice:
			_dismiss())
	column.add_child(_panel)
	var sheet := DeepUi.vbox(_panel, 10)
	var row := DeepUi.hbox(sheet, 24)
	var left := DeepUi.vbox(row, 8)
	_stage = Control.new()
	_stage.custom_minimum_size = Vector2(400, 460)
	_stage.mouse_filter = Control.MOUSE_FILTER_PASS
	left.add_child(_stage)
	var halo := Halo.new(tone)
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(halo)
	_stage_hint = DeepUi.label(left, "Drag to turn it", 12, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if DeepUi.phone and fanfare.is_empty():
		_phone_frame(root, row, tone)
		_dim.modulate.a = 0.0
		create_tween().tween_property(_dim, "modulate:a", 1.0, 0.18)
		DeepUi.pop_in(column, 0.0, 0.94, 0.26)
		return
	if DeepUi.phone:
		## A won thing on the phone: the column the screen's height inside its safe edges, the
		## panel taking what the title and the buttons leave, its words scrolling.
		var area: Vector2 = root.get_viewport_rect().size
		column.custom_minimum_size = Vector2(area.x - DeepUi.safe_left - DeepUi.safe_right, area.y - DeepUi.pt(8) - DeepUi.safe_bottom)
		_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_phone_sheet()
		row.add_theme_constant_override("separation", int(DeepUi.pt(12)))
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_stage.custom_minimum_size = Vector2(DeepUi.pt(240), 0)
		_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_stage_hint.visible = false
	var right := DeepUi.vbox(row, 12)
	right.custom_minimum_size = Vector2(600, 560)
	_head = DeepUi.vbox(right, 6)
	_tabs = DeepUi.hbox(right, 6)
	_tabs.visible = false
	if DeepUi.phone:
		right.custom_minimum_size = Vector2.ZERO
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		## Its words scroll in a well that says when more lies below (December 5, 2026: a new
		## delver's Birthstone line stood cut at the sheet's foot with no mark).
		_book = _phone_well(right)
	else:
		_book = DeepUi.vbox(right, 0)
	_book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	## The way out sits inside the sheet's bottom edge, never on whatever is behind it; a
	## won thing's one big button stands under the sheet instead, clear of the sheet's 12 pixel
	## shadow on the desk (it butted against it, the UI audit, December 9, 2026).
	if not fanfare.is_empty() and not DeepUi.phone:
		## (An empty spacer: one more of the column's 14 pixel gaps, 16 clear past the shadow.)
		DeepUi.gap(column, 0)
	var foot := DeepUi.hbox(sheet if fanfare.is_empty() else column, 12)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	if fanfare.is_empty():
		_close = DeepUi.quiet_button(foot, "cross_out", "Close", _dismiss, false, 15)
		_close.name = "Close"
		DeepUi.voice(_close, "ui_back")
		DeepUi.label(foot, "Tap outside to close" if DisplayServer.is_touchscreen_available() else "Esc, right-click, or click outside to close", 12, DeepUi.DIM)
	elif not fanfare.get("actions", []).is_empty():
		## The stone's own tint makes the main button, unless it is too dark or too grey to read
		## as one: Ill Omen's grey "Wear it" looked disabled (November 20, 2026).
		## The main one is the green action (the Poster's one green button a screen); an action
		## that names its own tone keeps it.
		var lead: Color = DeepUi.GO
		for action in fanfare.actions:
			var call: Callable = action.get("call", Callable())
			var chosen := func() -> void:
				_dismiss()
				if call.is_valid():
					call.call()
			var go: Button
			if bool(action.get("primary", true)):
				go = DeepUi.primary(foot, str(action.get("glyph", "check")), str(action.get("label", "")), chosen, 14 if DeepUi.phone else 18, action.get("tone", lead))
				go.custom_minimum_size.x = DeepUi.pt(150) if DeepUi.phone else 220.0
				if DeepUi.phone:
					go.custom_minimum_size.y = DeepUi.pt(40)
			else:
				go = DeepUi.quiet_button(foot, str(action.get("glyph", "cross_out")), str(action.get("label", "")), chosen, false, 13 if DeepUi.phone else 15)
				if action.has("tone"):
					go.add_theme_color_override("icon_normal_color", Color(action.tone))
			if bool(action.get("escape", false)):
				_escape = go
			if action.has("price"):
				DeepUi.priced(go, str(action.price), -1, str(action.get("price_glyph", "coin")))
			## A button the sheet speaks to again (the conquest's dig button names the mine chosen).
			if action.has("name"):
				go.name = str(action.name)
			if action.has("height") and not DeepUi.phone:
				go.custom_minimum_size.y = float(action.height)
			go.disabled = bool(action.get("disabled", false))
			if _close == null and not go.disabled:
				_close = go
		if not str(fanfare.get("footnote", "")).is_empty():
			_cap_line(DeepUi.label(column, str(fanfare.footnote), 12 if DeepUi.phone else 14, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		_close = DeepUi.primary(foot, "check", str(fanfare.get("button", "Wonderful")), _dismiss, 14 if DeepUi.phone else 18)
		_close.custom_minimum_size.x = DeepUi.pt(150) if DeepUi.phone else 240.0
		if DeepUi.phone:
			_close.custom_minimum_size.y = DeepUi.pt(40)
	## In: the sheet rises and settles; a won thing arrives in a burst of its own light.
	_dim.modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(_dim, "modulate:a", 1.0, 0.18)
	DeepUi.pop_in(column, 0.0, 0.88, 0.34)
	if not fanfare.is_empty():
		var burst := create_tween()
		burst.tween_interval(0.12)
		burst.tween_callback(func() -> void:
			DeepUi.burst(root, root.get_viewport_rect().size * 0.5 - Vector2(250, 40), tone.lightened(0.3), 90, 520.0, 1.3, 9.0)
			DeepUi.burst(root, root.get_viewport_rect().size * 0.5 - Vector2(250, 40), Color.WHITE, 40, 300.0, 1.0, 6.0)
			if _title != null:
				DeepUi.pulse(_title, 1.25, 0.5))
	## A Transcendent: wave after wave of every color, the title running through the wheel,
	## and the chord nothing else in the game is allowed to make.
	if bool(fanfare.get("transcendent", false)):
		DeepAudio.play("transcendent")
		var waves := create_tween()
		for wave in range(7):
			waves.tween_interval(0.3 if wave > 0 else 0.45)
			waves.tween_callback(func() -> void:
				var area: Vector2 = root.get_viewport_rect().size
				var at := Vector2(randf_range(0.18, 0.82) * area.x, randf_range(0.15, 0.7) * area.y)
				DeepUi.burst(root, at, DeepUi.rainbow_at(randf(), 0.75), 70, 460.0, 1.3, 8.0)
				DeepUi.burst(root, at, DeepUi.TRANSCENDENT_TONE, 24, 260.0, 1.0, 5.0))
		if _title != null:
			var glow := create_tween().set_loops()
			glow.tween_method(func(t: float) -> void:
				if is_instance_valid(_title):
					_title.add_theme_color_override("font_color", DeepUi.TRANSCENDENT_TONE.lerp(DeepUi.rainbow_at(t, 0.6), 0.6)), 0.0, 1.0, 2.6)

func _phone_sheet() -> void:
	## The phone's sheet fills the screen inside its safe edges: it leans only a little, keeps
	## no shadow (there is no room beside it for one) and pads in points.
	var pad: float = DeepUi.pt(8)
	var style := Plates.bare(pad + DeepUi.pt(2), pad)
	style.content_margin_top = pad + DeepUi.pt(2)
	_panel.add_theme_stylebox_override("panel", style)
	_back.put({"slope": 0.012, "shadow": Vector2.ZERO, "sliver": DeepUi.pt(2), "bar_width": DeepUi.pt(3)})

func _named(parent: Node, text: String, tone: Color, size: int = 28) -> Label:
	## A thing's name the Facet way: a Facet name on a leaning field of its own color, in ink
	## (or paper, where the field is too dark for ink) over a hard shadow of the other. The row
	## the name stands in is its parent, for a mark or a pill to stand beside it.
	var box := PanelContainer.new()
	var pad := Plates.bare(DeepUi.pt(9) if DeepUi.phone else 18.0, DeepUi.pt(2) if DeepUi.phone else 5.0)
	pad.content_margin_right = DeepUi.pt(6) if DeepUi.phone else 12.0
	box.add_theme_stylebox_override("panel", pad)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	Plates.back(box, {"fill": Color(0, 0, 0, 0), "band": 100000.0, "tone": tone, "slope": 0.28, "dots": 0.12})
	## The sheet's bar and its shadow wear the name's color too: one color to a sheet.
	if _back != null:
		_back.put({"bar": [tone], "shadow_tone": DeepUi.family(tone).shadow})
	var row := DeepUi.hbox(box, 10)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var ink: Color = DeepUi.on_field(tone)
	var said := DeepUi.facet_name(row, text, size, ink, Color(DeepUi.PAPER if ink == DeepUi.INK else DeepUi.INK, 0.55))
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	said.custom_minimum_size.x = 120
	return said

static func _name_room() -> Vector2:
	## What a name's field keeps round its words, across and down (`_named`).
	return Vector2(DeepUi.pt(15), DeepUi.pt(4)) if DeepUi.phone else Vector2(30, 10)

func _cap_line(line: Label) -> void:
	## A won thing's line under its title wraps inside the screen instead of running past it
	## (November 10, 2026: "<a long stone name>, already appraised and in your bag").
	var most: float = minf(1100.0, line.get_viewport_rect().size.x - DeepUi.safe_left - DeepUi.safe_right - DeepUi.pt(40))
	if line.get_combined_minimum_size().x > most:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = most
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

func _phone_frame(root: Control, row: HBoxContainer, tone: Color) -> void:
	## The phone's close look (board look): the sheet fills the screen inside its safe edges,
	## the picture stands in 250 points on the left and the words on the right, under a 44 point
	## way out at the top right; words that run long scroll in their column.
	var area: Vector2 = root.get_viewport_rect().size
	var edge: float = DeepUi.safe_bottom + DeepUi.pt(4)
	_phone_sheet()
	_panel.custom_minimum_size = Vector2(area.x - DeepUi.safe_left - DeepUi.safe_right, area.y - 2.0 * edge)
	## Inside the sheet's own margins (`_phone_sheet`: 10 points over, 8 under): counted as 8 and
	## 8, the sheet stood 4 pixels taller than the screen gave it, into its safe foot.
	var inner: float = area.y - 2.0 * edge - DeepUi.pt(18)
	row.add_theme_constant_override("separation", int(DeepUi.pt(12)))
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.custom_minimum_size = Vector2(DeepUi.pt(250), inner)
	_stage_hint.visible = false
	var right := DeepUi.vbox(row, int(DeepUi.pt(4)))
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.y = inner
	var top := DeepUi.hbox(right, int(DeepUi.pt(6)))
	_head = DeepUi.vbox(top, int(DeepUi.pt(3)))
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close = DeepUi.quiet_button(top, "cross_out", "", _dismiss, false, 15)
	_close.custom_minimum_size = Vector2(DeepUi.TOUCH * 0.5 + DeepUi.pt(22), DeepUi.TOUCH * 0.5 + DeepUi.pt(22))
	_close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_close.tooltip_text = "Close"
	_tabs = DeepUi.hbox(right, int(DeepUi.pt(3)))
	_tabs.visible = false
	_book = _phone_well(right)

func _phone_well(right: Control) -> VBoxContainer:
	## The words scroll in their column, and say so (mobile pass O2, December 3, 2026: a stone's
	## Flawless line stood cut at the sheet's foot with nothing to say more lay under it): while
	## there is more below, the column's foot fades out over a mark pointing down. The close look
	## and a won thing's sheet (a new delver's, December 5, 2026) both write into one.
	var well := Control.new()
	well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.clip_contents = true
	right.add_child(well)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.set_meta("may_scroll", true)
	well.add_child(scroll)
	var book: VBoxContainer = DeepUi.vbox(scroll, 0)
	book.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fade := TextureRect.new()
	fade.name = "MoreBelow"
	var ramp := Gradient.new()
	ramp.set_color(0, Color(DeepUi.INK, 0.0))
	ramp.set_color(1, Color(DeepUi.INK, 0.96))
	var shade := GradientTexture2D.new()
	shade.gradient = ramp
	shade.fill_from = Vector2(0.5, 0.0)
	shade.fill_to = Vector2(0.5, 1.0)
	shade.width = 4
	shade.height = 64
	fade.texture = shade
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	fade.offset_top = - DeepUi.pt(26)
	fade.visible = false
	well.add_child(fade)
	## The pager's "next" chevron turned to point down.
	var mark := DeepUi.icon(fade, "next", DeepUi.pt(12), DeepUi.MUTED)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	mark.position.y -= DeepUi.pt(2)
	mark.pivot_offset = Vector2.ONE * DeepUi.pt(6)
	mark.rotation = PI * 0.5
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var below := func(_value: float = 0.0) -> void:
		if is_instance_valid(fade) and is_instance_valid(bar):
			fade.visible = bar.max_value - bar.page > bar.value + 2.0
	bar.changed.connect(below)
	bar.value_changed.connect(below)
	return book

func _dismiss() -> void:
	if not is_instance_valid(self) or is_queued_for_deletion() or _closing:
		return
	_closing = true
	DeepAudio.play("ui_close", {"volume": 0.6})
	## While it fades it is already gone: a click meant for the screen under it lands there
	## instead of on the dimmer, and a second Esc does not close it twice.
	for node in find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween()
	tween.set_parallel(true)
	for child in get_children():
		if child is CanvasItem:
			tween.tween_property(child, "modulate:a", 0.0, 0.14)
	tween.chain().tween_callback(queue_free)
	if _sheet == self:
		_sheet = null

func _input(event: InputEvent) -> void:
	## While the sheet is up, the keyboard belongs to it: the arrows turn its pages.
	if _closing:
		## The key that closed it, pressed twice, is still the sheet's, not the screen's.
		if event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and _holds_choice:
			## Enter or Space takes the first choice offered; Escape is not an answer, unless one
			## of the choices says it is (`_escape`).
			if event.keycode != KEY_ESCAPE and _close != null and is_instance_valid(_close) and not _close.disabled:
				_close.pressed.emit()
			elif event.keycode == KEY_ESCAPE and _escape != null and is_instance_valid(_escape) and not _escape.disabled:
				_escape.pressed.emit()
		elif event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if _reveal != null and _reveal.visible:
				_close_reveal()
			elif _compare_view != null and _compare_view.visible:
				_close_compare()
			else:
				_dismiss()
		elif event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_TAB]:
			_step(-1 if event.keycode == KEY_LEFT else 1)
		get_viewport().set_input_as_handled()

# --- pages -------------------------------------------------------------------------------------

func _page(name: String, glyph: String) -> VBoxContainer:
	## Begin a page: everything written to `_details` after this goes on it. The first page
	## is shown; with more than one, a tab for each turns between them.
	var box := DeepUi.vbox(_book, 12)
	box.visible = _pages.is_empty()
	_pages.append({"name": name, "glyph": glyph, "box": box})
	_details = box
	_draw_tabs()
	if _pages.size() == 2 and not DeepUi.phone:
		_settle_book.call_deferred()
	return box

func _settle_book() -> void:
	## The sheet stands as tall for every page as for its tallest (the UI audit, December 9,
	## 2026): centred on the screen, a sheet whose pages differ in height moved its name, its
	## tabs and the tab just pressed up or down at every turn of a page (18 pixels on a boss).
	## Measured once the first page has been laid out, each page shown in turn within one frame.
	## The phone's words scroll in a well of their own height instead.
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(_book) or _pages.size() < 2:
		return
	var open: Array = _pages.map(func(page: Dictionary) -> bool: return (page.box as Control).visible)
	var tallest: float = 0.0
	for page in _pages:
		for other in _pages:
			(other.box as Control).visible = other == page
		tallest = maxf(tallest, (page.box as Control).get_combined_minimum_size().y)
	for index in range(_pages.size()):
		(_pages[index].box as Control).visible = bool(open[index])
	if tallest <= COLUMN_HEIGHT:
		_book.custom_minimum_size.y = maxf(_book.custom_minimum_size.y, ceilf(tallest))

func page_names() -> Array:
	var names: Array = _pages.map(func(page: Dictionary) -> String: return str(page.name))
	return names if not names.is_empty() else [""]

func show_page(name: String) -> void:
	for page in _pages:
		page.box.visible = str(page.name) == name
	_show_stage()
	_draw_tabs()

func _step(delta: int) -> void:
	if _pages.size() < 2:
		return
	var at: int = _pages.find_custom(func(page: Dictionary) -> bool: return page.box.visible)
	DeepAudio.play("ui_tab", {"volume": 0.6})
	show_page(str(_pages[posmod(at + delta, _pages.size())].name))

func _draw_tabs() -> void:
	DeepUi.clear(_tabs)
	_tabs.visible = _pages.size() > 1
	if not _tabs.visible:
		return
	for page in _pages:
		var name: String = str(page.name)
		DeepUi.tab_button(_tabs, str(page.glyph), name, page.box.visible, func() -> void: show_page(name), 13)

func _tag_row(parent: Node, gap: int = 8) -> HFlowContainer:
	## A row of pills under a name that wraps onto a second line instead of widening the sheet past
	## its column, or past the phone's screen (November 10, 2026: "You have a Strike at home" ran
	## off the right edge). A pill longer than the column wraps its own words (`_cap_pills`).
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", gap)
	row.add_theme_constant_override("v_separation", int(DeepUi.pt(3)) if DeepUi.phone else 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	## Measured once laid out: the column's width is the sheet's, not its pills'.
	row.ready.connect(func() -> void:
		row.get_tree().process_frame.connect(func() -> void:
			if is_instance_valid(row):
				_cap_pills(row), CONNECT_ONE_SHOT), CONNECT_ONE_SHOT)
	return row

func _close_room() -> float:
	## The phone close look's way out stands beside the name and its pills.
	return _close.size.x + DeepUi.pt(6) if DeepUi.phone and _close != null and is_instance_valid(_close) and _close.get_parent() == _head.get_parent() else 0.0

func _cap_pills(row: Control) -> void:
	## Any pill wider than the room its row has wraps its words at that width.
	if not row.is_inside_tree():
		return
	## The words' column: 600 on the desk; on the phone what the screen leaves beside the picture.
	var most: float = 600.0
	if DeepUi.phone:
		most = row.get_viewport_rect().size.x - DeepUi.safe_left - DeepUi.safe_right - DeepUi.pt(250 + 12 + 16 + 8) - _close_room()
	if most < 120.0:
		return
	for pill in row.get_children():
		if not pill is PanelContainer or (pill as Control).get_combined_minimum_size().x <= most:
			continue
		var value: Node = pill.find_child("Value", true, false)
		if value is Label:
			var spare: float = (pill as Control).get_combined_minimum_size().x - (value as Label).get_combined_minimum_size().x
			(value as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(value as Label).custom_minimum_size.x = maxf(60.0, most - spare)

static func _rung_style(bar: Color, pad: int = 4) -> StyleBoxFlat:
	## A line on a page that stands out from the rest (the rung a stone is cut to, a Birthstone's
	## tier): an opaque leaning plate a step lighter than the sheet, a bar of `bar` down its left.
	## With no bar it is bare, padded the same, so the lines stand in one column either way.
	var style := StyleBoxFlat.new()
	style.bg_color = DeepUi.SLATE_HI if bar.a > 0.0 else Color(0, 0, 0, 0)
	style.border_color = bar
	style.border_width_left = 4 if bar.a > 0.0 else 0
	style.set_corner_radius_all(0)
	style.set_content_margin_all(pad)
	style.content_margin_left = pad + 6
	style.anti_aliasing = true
	return DeepUi.lean(style)

func _section(glyph: String, text: String, tone: Color = DeepUi.ACCENT) -> VBoxContainer:
	var box := DeepUi.vbox(_details, 6)
	DeepUi.section(box, glyph, text, tone, 13)
	return box

# --- party members -----------------------------------------------------------------------------

const MEMBER_PAGE := 18

func _fill_member(unit: Dictionary, tone: Color) -> void:
	var character_key: String = str(unit.get("character", ""))
	_stage_hint.hide()
	var frame := DeepUi.center(_stage)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not character_key.is_empty():
		## Their face as things stand with them: hurt, or down.
		var roster: GDScript = load("res://view/home/roster.gd")
		var face: Control = roster.Portrait.new(character_key, Vector2(320, 380), false, false, true, DeepStone.birthstone_for(unit))
		face.mood = roster.resting_mood(unit)
		frame.add_child(face)
	var haul: Array = unit.get("haul", [])
	_named(_head, str(unit.get("name", "A delver")), tone, 30)
	var tags := _tag_row(_head)
	if not character_key.is_empty():
		## Named with the Birthstone they wear when it is not their first ("Ardor · Rampart").
		DeepUi.pill(tags, "person", load("res://view/home/roster.gd").unit_named(unit), DeepUi.INFO, 13)
	DeepUi.pill(tags, "heart", "%s / %s" % [DeepUi.number(int(unit.get("hp", 0))), DeepUi.number(int(unit.get("max_hp", 0)))], DeepUi.HP, 13, "Health")
	DeepUi.pill(tags, "ore", str(int(unit.get("ore", DeepRules.pyrite(unit)))), DeepUi.ORE, 13, "Pyrite")
	if bool(unit.get("downed", false)):
		DeepUi.pill(tags, "skull", "Down", DeepUi.BAD, 13)
	if not bool(unit.get("connected", true)):
		DeepUi.pill(tags, "hourglass", "Away", DeepUi.DIM, 13)
	## The rail, each stone as it fires, and their Birthstone after it, as the dock shows yours.
	var rail_stones: Array = DeepStone.rail_stones(unit)
	## The one they wear this run: a variant of their own, or one the day lent them.
	var birth: Dictionary = DeepStone.birthstone_for(unit)
	_page("Rail", "gem")
	var rail_box := _section("gem", "Their rail, in the order it fires")
	if rail_stones.is_empty():
		DeepUi.label(rail_box, "Nothing is set in their rail.", 14, DeepUi.MUTED)
	var flow: HFlowContainer = _member_stones(rail_box, rail_stones)
	if not birth.is_empty():
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		var said: Array = ["%s, their Birthstone" % str(birth.get("name", "")), str(birth.get("text", ""))]
		## What it has come to this run (a Renown's Trophies) is said with it, and on its sheet.
		var count: String = Plates.birth_count(unit)
		if not count.is_empty():
			said.append(count)
		card.tooltip_text = "\n".join(said + ["Right-click for details"])
		flow.add_child(card)
		## The picture adds the line about the right-click itself, and opens the stone's sheet
		## knowing who wears it.
		## A Birthstone is drawn larger than its slot and hung over its edges, over its own name
		## and the names in the row above (the UI audit, December 9, 2026): it is pictured
		## smaller in a slot the others' size, so it fills that slot as they fill theirs.
		var slot: float = _member_edge()
		var edge: float = floorf(slot / maxf(1.0, GemMesh.span(birth)))
		var picture: Control = StoneCard.marked_picture(card, birth, edge, "\n".join(said))
		picture.custom_minimum_size = Vector2(slot, slot)
		for thumb in picture.get_children():
			if thumb is Thumbs.GemThumb:
				(thumb as Thumbs.GemThumb).inspect_opts = {"unit": unit}
				(thumb as Control).position = Vector2.ONE * (slot - edge) * 0.5
		var named := DeepUi.hbox(card, 3)
		named.alignment = BoxContainer.ALIGNMENT_CENTER
		DeepUi.icon(named, "crown", DeepUi.glyph_px(12), tone.lightened(0.3))
		DeepUi.fit_label(named, str(birth.get("name", "")), 12, tone.lightened(0.3), DeepUi.pt(84) if DeepUi.phone else 84.0)
	## The bag, a page of it at a time.
	_page("Bag  %d" % haul.size(), "bag")
	var bag_box := _section("bag", "Loose stones they carry")
	if haul.is_empty():
		DeepUi.label(bag_box, "Their bag is empty.", 14, DeepUi.MUTED)
	else:
		_member_bag(bag_box, haul, 0)
	## The dice.
	var dice: Array = unit.get("dice", [])
	var spare: Array = unit.get("bag_dice", [])
	_page("Dice", "die")
	var dice_box := _section("die", "Their bowl")
	_member_dice(dice_box, dice)
	if not spare.is_empty():
		var spare_box := _section("bag", "Spare dice in the bag", DeepUi.MUTED)
		_member_dice(spare_box, spare)
	show_page("Rail")

func _member_edge() -> float:
	## How large a mate's stones and dice are pictured: on the phone in points, where 72 canvas
	## pixels stood a stone at 36 points under a carat tag at the text floor and a d12's number
	## under it (the UI audit, December 9, 2026).
	return DeepUi.pt(50) if DeepUi.phone else 72.0

func _member_named() -> float:
	## The width a name under one of a mate's pictures keeps to.
	return DeepUi.pt(64) if DeepUi.phone else 96.0

func _member_stones(parent: Node, stones: Array) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	parent.add_child(flow)
	for stone in stones:
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		card.tooltip_text = DeepUi.stone_name(stone) + "\nRight-click for details"
		flow.add_child(card)
		var shown: Dictionary = stone.duplicate()
		shown.appraised = bool(stone.get("appraised", true))
		StoneCard.marked_picture(card, shown, _member_edge())
		DeepUi.fit_label(card, DeepUi.skill_name(shown), 11, DeepUi.MUTED, _member_named())
	return flow

func _member_bag(parent: Node, haul: Array, from: int) -> void:
	## The bag never scrolls: it is turned a page at a time.
	DeepUi.clear(parent)
	DeepUi.section(parent, "bag", "Loose stones they carry", DeepUi.ACCENT, 13)
	var pages: int = maxi(1, int(ceil(float(haul.size()) / float(MEMBER_PAGE))))
	var at: int = clampi(from, 0, pages - 1)
	_member_stones(parent, haul.slice(at * MEMBER_PAGE, (at + 1) * MEMBER_PAGE))
	if pages > 1:
		var turn := DeepUi.hbox(parent, 8)
		turn.alignment = BoxContainer.ALIGNMENT_CENTER
		var back := DeepUi.icon_button(turn, "prev", "", func() -> void: _member_bag(parent, haul, at - 1), 13, DeepUi.MUTED)
		back.disabled = at <= 0
		DeepUi.label(turn, "%d of %d" % [at + 1, pages], 13, DeepUi.MUTED)
		var next := DeepUi.icon_button(turn, "next", "", func() -> void: _member_bag(parent, haul, at + 1), 13, DeepUi.MUTED)
		next.disabled = at >= pages - 1

func _member_dice(parent: Node, dice: Array) -> void:
	if dice.is_empty():
		DeepUi.label(parent, "No dice.", 14, DeepUi.MUTED)
		return
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	parent.add_child(flow)
	for die in dice:
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		card.tooltip_text = DeepDice.describe(die)
		flow.add_child(card)
		card.add_child(Thumbs.DieThumb.new(die, _member_edge()))
		var name_label := DeepUi.label(card, str(die.get("shape", "")).to_lower(), 11, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		name_label.custom_minimum_size.x = DeepUi.pt(50) if DeepUi.phone else 80.0

# --- stones ------------------------------------------------------------------------------------

# --- a Geode ---------------------------------------------------------------------------------------

## How many of a Geode's skills a page lists, and in how many columns.
const GEODE_PAGE := 42
const GEODE_COLUMNS := 3

func _fill_geode(shelf_geode: Dictionary, opts: Dictionary) -> void:
	## The odds a Geode prints, laid out in full: how its stones split by rarity and by grade,
	## how big they come and what one is worth; then every skill it can hold with its own
	## share, a page to a rarity.
	var Geode: Script = load("res://view/gems/geode.gd")
	var HomeParts: Script = load("res://view/home/home_parts.gd")
	var tone: Color = Geode.theme_tone(shelf_geode)
	var profile: Dictionary = opts.get("profile", {})
	var bought: bool = bool(shelf_geode.get("bought", false))
	var view: Control = GeodeView.new(shelf_geode, tone)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 30)
	view.open = bought
	_stage.add_child(view)
	view.enable_interaction()
	var odds: Dictionary = DeepEconomy.geode_odds(shelf_geode)
	_named(_head, Geode.geode_name(shelf_geode), tone)
	DeepUi.label(_head, Geode.geode_line(shelf_geode), 14, DeepUi.MUTED)
	var tags := _tag_row(_head)
	var weekly: bool = bool(shelf_geode.get("weekly", false))
	if bool(opts.get("sealed", false)):
		DeepUi.pill(tags, "pick", "Found in the mine", tone, 13)
	else:
		DeepUi.pill(tags, "calendar", "This week's" if weekly else "Today's", DeepUi.ACCENT if weekly else tone, 13)
	var carats: Array = odds.get("carat", [1, 1])
	DeepUi.pill(tags, "carat", "%d to %d ct" % [int(carats[0]), int(carats[1])], DeepUi.ACCENT, 13, "Every stone inside weighs this much")
	if weekly:
		DeepUi.pill(tags, "cut", DeepEconomy.need_text({"kind": "cut", "value": int(DeepContent.constant("geode_week_min_cut", 3))}), DeepUi.INFO, 13)
	if bought:
		DeepUi.pill(tags, "check", "Opened", DeepUi.MUTED, 13)
	elif bool(opts.get("sealed", false)):
		DeepUi.pill(tags, "lock", "Sealed", DeepUi.MUTED, 13, "Only the workshop can crack it open")
	else:
		DeepUi.pill(tags, "coin", "%d" % int(shelf_geode.get("price", 0)), DeepUi.ACCENT, 13, "Its price, in gold")
	## Every skill with its share, sorted into the rarities; the opals are a rarity of their own.
	var known: Callable = func(key: String) -> bool:
		return profile.get("vault", {}).has(key) or profile.get("seen", []).has(key)
	var favorites: Array = DeepProfile.favorites(profile) if not profile.is_empty() else []
	var by_rarity: Dictionary = {}
	for entry in odds.get("skills", []):
		var rarity: String = str(DeepContent.skill(str(entry[0])).get("rarity", "COMMON"))
		if not by_rarity.has(rarity):
			by_rarity[rarity] = []
		by_rarity[rarity].append(entry)
	var opals: Array = odds.get("opals", [])
	if float(odds.get("opal", 0.0)) > 0.0 and not opals.is_empty():
		by_rarity["MYTHIC"] = opals.map(func(key: Variant) -> Array: return [str(key), float(odds.opal) / float(opals.size())])
	var shares: Dictionary = Geode.rarity_shares(shelf_geode)
	## The first page: the whole of it at a glance.
	_page("Odds", "geode")
	var columns := DeepUi.hbox(_details, 24)
	var rarity_box := DeepUi.vbox(columns, 6)
	rarity_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.section(rarity_box, "gem", "By rarity", DeepUi.ACCENT, 13)
	var rarity_parts: Array = []
	for rarity in Geode.RARITIES:
		if float(shares.get(rarity, 0.0)) > 0.0:
			rarity_parts.append({"label": _rarity_word(rarity), "share": float(shares[rarity]), "color": Geode.rarity_tone(rarity), "rainbow": rarity == "MYTHIC"})
	rarity_box.add_child(HomeParts.OddsBar.new(rarity_parts))
	for rarity in Geode.RARITIES:
		if not by_rarity.has(rarity):
			continue
		var count: int = by_rarity[rarity].size()
		_odds_row(rarity_box, _rarity_word(rarity), Geode.rarity_tone(rarity), DeepUi.plural(count, "skill" if rarity != "MYTHIC" else "opal"), float(shares.get(rarity, 0.0)))
	var grade_box := DeepUi.vbox(columns, 6)
	grade_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.section(grade_box, "star", "By grade", DeepUi.ACCENT, 13)
	var tier_parts: Array = []
	for tier in DeepStone.TIERS:
		var share: float = float(odds.get("tiers", {}).get(tier, 0.0))
		if share > 0.0:
			tier_parts.append({"label": str(DeepStone.TIER_NAMES.get(tier, tier)), "share": share, "color": DeepUi.tier_color(tier)})
	grade_box.add_child(HomeParts.OddsBar.new(tier_parts))
	for tier in DeepStone.TIERS:
		var share: float = float(odds.get("tiers", {}).get(tier, 0.0))
		if share > 0.0:
			_odds_row(grade_box, str(DeepStone.TIER_NAMES.get(tier, tier)), DeepUi.tier_color(tier), "", share)
	var facts := _section("carat", "What comes out")
	var weighs := DeepUi.hbox(facts, 18)
	DeepUi.stat(weighs, "carat", "%d to %d carats" % [int(carats[0]), int(carats[1])], DeepUi.PAPER, 14, "Heavier than the mine's own rock gives")
	DeepUi.stat(weighs, "coin", "about %d" % int(round(float(odds.get("worth", 0.0)))), DeepUi.ACCENT, 14, "What its stone sells for, on average, in gold")
	if float(odds.get("opal", 0.0)) > 0.0:
		DeepUi.stat(weighs, "spark", "%s an opal" % _share_words(float(odds.opal)), DeepUi.OPAL_TONE, 14)
	DeepUi.wrap(facts, "Cut and cleared with more luck than the rock gives. It is never Void or fragile.", 13, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 580)
	if not profile.is_empty():
		var all_keys: Array = []
		for rarity in by_rarity:
			for entry in by_rarity[rarity]:
				all_keys.append(str(entry[0]))
		var unseen: int = all_keys.filter(func(k: String) -> bool: return not known.call(k)).size()
		var starred: int = all_keys.filter(func(k: String) -> bool: return favorites.has(k)).size()
		var yours := DeepUi.hbox(facts, 18)
		DeepUi.stat(yours, "question", "%s you have never found" % DeepUi.plural(unseen, "skill"), DeepUi.INFO if unseen > 0 else DeepUi.DIM, 13)
		if starred > 0:
			DeepUi.stat(yours, "star", "%s of your favorites" % DeepUi.plural(starred, "skill"), DeepUi.ACCENT_HI, 13)
	## Then a page to a rarity: every skill it can hold, likeliest first.
	for rarity in Geode.RARITIES:
		var list: Array = by_rarity.get(rarity, [])
		for start in range(0, list.size(), GEODE_PAGE):
			var chunk: Array = list.slice(start, start + GEODE_PAGE)
			var word: String = _rarity_word(rarity) + ("" if start == 0 else " %d" % (start / GEODE_PAGE + 1))
			_page(word, "star" if rarity != "MYTHIC" else "spark")
			DeepUi.label(_details, "%s: %s of its stones, split as below." % [DeepUi.plural(list.size(), "skill" if rarity != "MYTHIC" else "opal"), _share_words(float(shares.get(rarity, 0.0)))], 13, DeepUi.MUTED)
			var grid := GridContainer.new()
			grid.columns = GEODE_COLUMNS
			grid.add_theme_constant_override("h_separation", 14)
			grid.add_theme_constant_override("v_separation", 4)
			_details.add_child(grid)
			for entry in chunk:
				_skill_odds(grid, str(entry[0]), float(entry[1]), bool(known.call(str(entry[0]))) or profile.is_empty(), favorites.has(str(entry[0])))

func _odds_row(parent: Node, words: String, tone: Color, note: String, share: float) -> void:
	var row := DeepUi.hbox(parent, 8)
	DeepUi.label(row, words, 14, tone)
	if not note.is_empty():
		DeepUi.label(row, note, 12, DeepUi.DIM)
	DeepUi.spacer(row)
	DeepUi.label(row, _share_words(share), 14, DeepUi.PAPER)

func _skill_odds(parent: Node, key: String, share: float, known: bool, favorite: bool) -> void:
	## One skill a Geode can hold: its mark in its color (dim if never found), its name, its share.
	var def: Dictionary = DeepContent.skill(key)
	var hue: Color = DeepUi.color(str(def.get("color", "")))
	var row := DeepUi.hbox(parent, 6)
	row.custom_minimum_size.x = 186
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.tooltip_text = "%s: %s%s%s" % [str(def.get("name", key)), str(def.get("text", "")), "" if known else "\nNever found yet", "\nOne of your favorites" if favorite else ""]
	DeepUi.icon(row, GemIcons.emblem(key), 18, Color(hue, 1.0 if known else 0.4), row.tooltip_text, str(def.get("color", "")) == DeepContent.OPAL)
	var name := DeepUi.label(row, str(def.get("name", key)), 13, DeepUi.PAPER if known else DeepUi.DIM)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if favorite:
		DeepUi.icon(row, "star", 13, DeepUi.ACCENT_HI, row.tooltip_text)
	DeepUi.label(row, _share_words(share), 13, DeepUi.MUTED)

static func _rarity_word(rarity: String) -> String:
	return "Opals" if rarity == "MYTHIC" else rarity.capitalize()

static func _share_words(share: float) -> String:
	## A share as a percentage, as exact as it needs to be: a sliver is not rounded away.
	if share <= 0.0:
		return "0%"
	if share >= 0.095:
		return "%d%%" % int(round(share * 100.0))
	if share >= 0.0095:
		return "%.1f%%" % (share * 100.0)
	return "%.2f%%" % (share * 100.0)

func _market_buy(market: Dictionary) -> void:
	## A stone in the Market's case can be bought from its close look, beside the way out:
	## the case's own Buy, priced, closing the sheet as it buys. `market`: {price, buy (the
	## case's purchase), gold () -> int, replaces (a stone of its skill is already kept)}.
	if _close == null or not is_instance_valid(_close):
		return
	var price: int = int(market.get("price", 0))
	var call: Callable = market.get("buy", Callable())
	var purse: Callable = market.get("gold", Callable())
	var gold: int = int(purse.call()) if purse.is_valid() else price
	var foot: Node = _close.get_parent()
	var buy := DeepUi.icon_button(foot, "chest", "Buy", func() -> void:
		_dismiss()
		if call.is_valid():
			call.call(), 15, DeepUi.PAPER)
	DeepUi.priced(buy, str(price))
	foot.move_child(buy, _close.get_index())
	buy.disabled = gold < price or not call.is_valid()
	buy.tooltip_text = ("It goes into your vault%s." % (" in place of yours, which is let go for no gold" if bool(market.get("replaces", false)) else "")) if not buy.disabled else "You have %d gold." % gold
	DeepUi.voice(buy, "buy")

func _foot_act(act: Dictionary) -> void:
	## What the page the stone was opened from does with it, beside the way out (the socket
	## picker's "Set in socket 2"): `act` {label, glyph, call, tip}. It closes the sheet as it acts.
	if _close == null or not is_instance_valid(_close):
		return
	var call: Callable = act.get("call", Callable())
	var foot: Node = _close.get_parent()
	var go := DeepUi.icon_button(foot, str(act.get("glyph", "check")), str(act.get("label", "")), func() -> void:
		_dismiss()
		if call.is_valid():
			call.call(), 13 if DeepUi.phone else 15, DeepUi.ACCENT)
	foot.move_child(go, _close.get_index())
	go.disabled = not call.is_valid()
	if DeepUi.phone:
		go.custom_minimum_size.y = maxf(go.custom_minimum_size.y, DeepUi.pt(DeepUi.FINGER_LEAST))
	go.tooltip_text = str(act.get("tip", ""))

func _fill_stone(item: Dictionary, opts: Dictionary) -> void:
	var reference: bool = bool(opts.get("reference", false))
	if reference:
		_stage_hint.hide()
		var frame := DeepUi.center(_stage)
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		DeepUi.icon(frame, GemIcons.emblem(str(item.get("skill", ""))), 160, Color(DeepUi.color(DeepStone.color(item)), 0.65))
	else:
		var view := GemView.new()
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 40)
		view.set_slot(220.0)
		view.set_drift(true)
		view.set_spin(0.35)
		view.configure(item)
		view.enable_interaction()
		_stage.add_child(view)
	var appraised: bool = bool(item.get("appraised", true))
	var grade: Dictionary = DeepStone.grade(item)
	var tier: Color = DeepUi.tier_color(str(grade.tier))
	var color_key: String = DeepStone.color(item)
	var head := _head
	if not appraised:
		_named(head, DeepStone.raw_name(item), DeepUi.color(color_key))
		DeepUi.wrap(head, "Unappraised, and still half in its rock. Its color shows, and roughly how big it is; its skill, its exact weight, its cut, and whatever is frozen inside it do not. A merchant will appraise it for pyrite, a landing will do one for free, or it can wait for the Appraise tab at home.", 14, DeepUi.MUTED)
		var facts := _tag_row(head, 10)
		var named: Dictionary = DeepStone.size_class(int(item.get("carat", 1)))
		DeepUi.pill(facts, "carat", "%s: %s" % [str(named.name), str(named.range)], DeepUi.PAPER, 14)
		DeepUi.pill(facts, "gem", "%s: %s" % [str(DeepContent.color(color_key).get("name", color_key)), str(DeepContent.color(color_key).get("domain", ""))], DeepUi.color(color_key), 14, "", DeepUi.is_rainbow(color_key))
		if bool(item.get("inclusions_revealed", false)) and not item.get("inclusions", []).is_empty():
			var _page_container = _page("Inclusions", "spark")
			_inclusions(item, _page_container, opts.get("context", {}))
		return
	## A reference is a skill, not a stone: nobody owns it, so its grade and its worth are
	## numbers about a thing that does not exist and are left off the page entirely.
	var skill: Dictionary = DeepStone.skill_of(item)
	_named(head, str(skill.get("name", item.get("skill", ""))) if reference else DeepStone.name(item), DeepUi.color(color_key))
	var tags := _tag_row(head)
	var rarity: String = str(skill.get("rarity", "COMMON"))
	if not reference:
		var grade_pill := DeepUi.pill(tags, "star", "%s · grade %d of 100" % [str(grade.name), int(grade.score)], tier, 13)
		grade_pill.mouse_filter = Control.MOUSE_FILTER_STOP
		grade_pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		DeepUi.juice(grade_pill, 1.06)
		## Hovered, where its points come from; clicked, the count played out.
		Tips.attach(grade_pill, func() -> Control: return Plates.grade(item, "Click · watch it counted"), {"tone": tier, "below": true})
		grade_pill.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_open_reveal(item))
	StoneCard.rarity_tag(tags, rarity, 13)
	## What the Grubstake lent this stone, marked the way a fight's buffs are marked: the
	## rail is a copy for the length of a run, so none of it comes home.
	for field in ["carat", "cut", "clarity"]:
		StoneCard.staked_mark(tags, item, field, 13)
	if DeepStone.is_voided(item):
		DeepUi.pill(tags, "widening_spiral", "Void · until the run ends", DeepUi.VOID, 13, StoneCard.VOIDED_WORDS)
	if reference:
		DeepUi.pill(tags, "eye", "Seen, not kept", DeepUi.MUTED, 13, "One of these has passed through your hands. Its page can be found in the vault.")
	elif bool(item.get("temporary", false)):
		DeepUi.pill(tags, "hourglass", "Temporary · lent for this run", DeepUi.INFO, 13, "Filled an empty socket at the shaft head. It cannot be sold, kept, or wished on, and it is gone when the run ends.")
	elif DeepStone.is_fragile(item):
		DeepUi.pill(tags, "split_shield", "Fragile · cannot sell or keep", DeepUi.BAD, 13)
	elif opts.get("market", {}).is_empty():
		DeepUi.pill(tags, "coin", "%d" % DeepStone.value(item), DeepUi.ACCENT, 13, "Worth: what a buyer would pay, in gold")
	else:
		## Looked at in the Market's case: what it is worth and what the case asks, side by
		## side and named, so the two numbers are never taken for one another.
		var mult: String = ("%.1f" % float(DeepContent.constant("case_price_mult", 2.5))).trim_suffix(".0")
		DeepUi.pill(tags, "coin", "Worth · %d" % DeepStone.value(item), DeepUi.ACCENT, 13, "Worth: what a buyer would pay, in gold. The market sells at about %s times worth." % mult)
		DeepUi.pill(tags, "chest", "Buy · %d" % int(opts.market.get("price", 0)), DeepUi.ACCENT_HI, 13, "What the case asks for it, in gold.")
		_market_buy(opts.market)
	if opts.get("act", {}) is Dictionary and not (opts.get("act", {}) as Dictionary).is_empty():
		_foot_act(opts.act)
	## The stone of this skill already at home, if there is one and this is not it: the reader
	## is almost always deciding between the two, and the sheet says so rather than leaving
	## them to remember what is in the vault.
	var kept: Dictionary = kept_stone(item) if not reference else {}
	if not kept.is_empty():
		## Named for the skill, not "already in your vault": that read as if this were the same stone.
		var kept_pill := DeepUi.pill(tags, "chest", "You have a %s at home" % str(skill.get("name", item.get("skill", ""))), DeepUi.INFO, 13, "Click to compare with the %s you keep." % DeepStone.name(kept))
		kept_pill.mouse_filter = Control.MOUSE_FILTER_STOP
		kept_pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		DeepUi.juice(kept_pill, 1.06)
		kept_pill.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_open_compare(item, kept))
	## Everything below the tags is one page: what it does, when it fires, its purity.
	_page("The stone" if not kept.is_empty() else "", "gem" if not kept.is_empty() else "")
	var does := _section(GemIcons.emblem(str(item.get("skill", ""))), "What it does")
	var skill_row := DeepUi.hbox(does, 8)
	DeepUi.title(skill_row, str(skill.get("name", "")), 20, DeepUi.PAPER)
	## Beside the name, what the card does not make plain: Multi-hit, Splash, Next gem, Grows.
	## One hit on one target is the plain case and says nothing (C2 and after).
	CutMarks.pills(skill_row, item, opts.get("context", {}))
	var effective: Dictionary = DeepStone.effective(item, opts.get("context", {}))
	## The carats weight buys with: a Cavity's doubling and an Assayer's cap included, the same
	## number the inclusion's own line says.
	var weighed: int = int(round(float(effective.parts.weight)))
	if weighed != int(item.carat) or int(effective.cut_step) != int(item.cut) or int(effective.clarity) != int(item.clarity):
		DeepUi.wrap(does, "Effective: %d ct · %s Cut · %s Clarity" % [weighed, DeepContent.cut_name(int(effective.cut_step)), DeepContent.clarity_name(int(effective.clarity))], 12, DeepUi.INFO)
	_fight_buffs(does, opts.get("context", {}))
	var mods: Array = DeepStone.modifiers(item)
	_effect_line(does, item, mods, opts.get("context", {}))
	## A growth gem (Hone, Hardening) says how far it has come this run, here and on its hover
	## plate rather than on the socket (the owner, November 5).
	var fired: int = int(opts.get("context", {}).get("run_fires", 0))
	if fired > 0 and Plates.is_growth(item):
		DeepUi.stat(does, "spark", "Fired %s this run: it grows as it fires." % DeepUi.plural(fired, "time"), DeepUi.GOOD, 13)
	## A Black Opal says what it has taken in so far this run, in the order it took them.
	if int(skill.get("absorbs", 0)) > 0 and not reference:
		var taken: Array = item.get("absorbed", [])
		var said: String = "Nothing absorbed yet this run." if taken.is_empty() else "Absorbed this run: %s." % ", ".join(taken.map(func(k: Variant) -> String: return str(DeepContent.skill(str(k)).get("name", k))))
		DeepUi.stat(does, "opal_setting", said, DeepUi.OPAL_TONE, 13)
	StoneCard.carat_lines(does, item, opts.get("context", {}), 13)
	## A Transcendent's own count is exact (DeepStone.weight_note): said, so a heavy one is not
	## read as missing its bonus; a Black Opal's weight rides on the skills it fires.
	var weight_note: String = DeepStone.weight_note(item, opts.get("context", {}))
	if not weight_note.is_empty():
		DeepUi.stat(does, "carat", weight_note, DeepUi.ACCENT if DeepStone.weight_carried(item) else DeepUi.MUTED, 13,
			"Carat. What weight does for this gem.")
	if reference:
		DeepUi.stat(does, "eye", "Written as it comes out of the rock at its plainest: one carat, a Poor cut, nothing inside. The one you find will be its own.", DeepUi.DIM, 12)
	var carat_mult_mods: Array = mods.filter(func(m: Dictionary) -> bool: return str(m.get("kind", "")) == "carat_mult")
	if not carat_mult_mods.is_empty():
		var cm: Dictionary = carat_mult_mods[0]
		var counted: int = int(round(float(int(item.get("carat", 1))) * float(cm.get("amount", 1.0))))
		_inclusion_note(does, cm, "makes its carats count as %d for what weight buys." % counted)
	if bool(effective.flawless) and skill.get("flawless", null) is Dictionary:
		var flawless := DeepUi.hbox(does, 6)
		DeepUi.icon(flawless, "star", 14, DeepUi.tier_color("PEERLESS"))
		## Its own column, like the rungs below, so the rich text is not squeezed to nothing
		## beside the star.
		var flawless_said := DeepUi.vbox(flawless, 0)
		flawless_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CutMarks.effect_text(flawless_said, item, opts.get("context", {}), 13, DeepUi.tier_color("PEERLESS"), "Flawless: ", true)
	## When it fires: the whole ladder, with the rung this stone stands on. Each rung ends with
	## what that Cut makes of the card's number, where Cut moves one (B1).
	var fires := _section("cut", "When it fires")
	var trigger: Dictionary = skill.get("trigger", {"kind": "always"})
	var step: int = int(effective.cut_step)
	var ladder_key: String = CutMarks.ladder_key(skill)
	var ladder_numbers: Dictionary = skill.get("numbers", {})
	for rung in range(5):
		var described: Dictionary = DeepPatterns.describe(trigger, rung)
		var here: bool = rung == mini(step, 4)
		## The rung this stone stands on is a leaning plate a step lighter than the sheet, a bar
		## of the accent down its left; the others stand bare on the slate.
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", _rung_style(DeepUi.ACCENT if here else Color(0, 0, 0, 0)))
		fires.add_child(line)
		var cells := DeepUi.hbox(line, 10)
		var name_label := DeepUi.label(cells, DeepContent.cut_name(rung), 13, DeepUi.ACCENT_HI if here else DeepUi.DIM)
		## The rung names' column, the pictographs after it: in points on the phone, where 64 canvas
		## pixels held "Good" but not "Perfect", and its rung stood out of line (the UI audit,
		## December 9, 2026), and the pictograph stood at 9 points.
		name_label.custom_minimum_size.x = DeepUi.pt(46) if DeepUi.phone else 64.0
		var pictograph: HBoxContainer = DiceIcons.build(cells, described, DeepUi.pt(12) if DeepUi.phone else 18.0, DeepUi.PAPER if here else DeepUi.MUTED)
		if DeepUi.phone:
			for count in pictograph.get_children():
				if count is Label:
					DeepUi.set_text_size(count, 12)
		## Its own column, so the rich text (keywords and their hints) stretches instead of
		## collapsing beside the rung name and dice.
		var said := DeepUi.vbox(cells, 0)
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeepUi.effect_text(said, str(described.words), 12, DeepUi.PAPER if here else DeepUi.DIM)
		if not ladder_key.is_empty():
			_rung_value(cells, skill, ladder_numbers, ladder_key, rung, here, float(effective.magnitude))
	if step > int(item.get("cut", 0)):
		DeepUi.stat(fires, "spark", "It is judged %s above its cut." % DeepUi.plural(step - int(item.get("cut", 0)), "rung"), DeepUi.INFO, 12)
	var cut_override_mods: Array = mods.filter(func(m: Dictionary) -> bool: return str(m.get("kind", "")) == "cut_override")
	if not cut_override_mods.is_empty():
		var om: Dictionary = cut_override_mods[0]
		_inclusion_note(fires, om, "makes its cut count as %s." % DeepContent.cut_name(int(om.get("value", 0))))
	## Purity, and whatever is frozen inside it: the rest of the page. Its exact carat and
	## cut, and how they weigh into the grade, live in the grade pill's own popup instead.
	var clarity: int = int(item.get("clarity", 3))
	var purity := _section("clarity", "Clarity")
	var prow := DeepUi.hbox(purity, 10)
	DeepUi.title(prow, DeepContent.clarity_name(clarity), 18, DeepUi.PAPER)
	## Its own column, so the rich text (Resonance in its rainbow, Flawless in its gold) stretches
	## instead of collapsing beside the name.
	var clarity_said := DeepUi.vbox(prow, 0)
	clarity_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.effect_text(clarity_said, _clarity_words(clarity), 13, DeepUi.MUTED)
	_inclusions(item, purity, opts.get("context", {}))
	## Fired Flawless in the Oven: what the heat took still counts in its grade and worth (K7).
	if DeepStone.is_flawless(item) and not item.get("burnt", []).is_empty():
		DeepUi.stat(purity, "flame", "Fired clean of %s: still counted in its grade and worth." % ", ".join(item.burnt.map(func(k: Variant) -> String: return str(DeepContent.inclusion(str(k)).get("name", k)))), DeepUi.MUTED, 12)


func _fight_buffs(parent: Node, context: Dictionary) -> void:
	## What this gem was given mid-fight and keeps until the fight ends, rank by rank, with the
	## skill that gave it. The rail draws the same numbers on the socket; here they are named,
	## because a "+2" in a corner does not say who did it or how long it lasts.
	var raised: Dictionary = context.get("fight_buffs", {})
	var sources: Dictionary = context.get("buff_sources", {})
	for rank in ["carat", "cut", "clarity"]:
		var amount: int = int(raised.get(rank, 0))
		if amount <= 0:
			continue
		var named: Array = []
		for key in sources.get(rank, []):
			named.append("your Birthstone" if str(key) == "BIRTHSTONE" else str(DeepContent.skill(str(key)).get("name", key)))
		var from: String = "" if named.is_empty() else " from %s" % " and ".join(named)
		DeepUi.stat(parent, rank, "+%d %s for the rest of this fight%s." % [amount, rank.capitalize(), from], DeepUi.GOOD, 12)

static func kept_stone(item: Dictionary) -> Dictionary:
	## The stone of this skill in the workshop vault, unless this is that very stone.
	var mine: Dictionary = vault.get(str(item.get("skill", "")), {})
	return {} if mine.is_empty() or str(mine.get("id", "")) == str(item.get("id", "")) else mine

func _open_compare(item: Dictionary, kept: Dictionary) -> void:
	## Compare in place, then return to the stone's details instead of adding another page.
	## Only one of Compare and the grade reveal stands over the page at a time.
	if _reveal != null and _reveal.visible:
		_kill_reveal_tweens()
		_reveal.visible = false
	if not _pages.is_empty():
		_compare_return_page = _pages[0].box
		_compare_return_page.visible = false
	if _compare_view == null:
		_compare_view = DeepUi.center(_book)
		_compare_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_compare_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		DeepUi.clear(_compare_view)
	_compare_view.visible = true
	DeepAudio.play("ui_open", {"volume": 0.5})
	var content := DeepUi.vbox(_compare_view, 10)
	## Loaded rather than preloaded: the ceremony preloads this sheet, and two preloads that
	## name each other will not compile.
	var appraisal = load("res://view/gems/appraisal.gd")
	var sheet: Control = appraisal.Sheet.new(item, kept, {"width": COMPARE_WIDTH, "label_width": 88.0,
		"found_width": 228.0, "owned_width": 228.0, "owned_picture": true})
	content.add_child(sheet)
	sheet.call("show_all")
	var back := DeepUi.label(content, "Click to continue", 13, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_close_compare())

func _close_overlay() -> bool:
	## Puts away the grade's count or the comparison, if one is up, and says whether it did.
	if _reveal != null and is_instance_valid(_reveal) and _reveal.visible:
		_close_reveal()
		return true
	if _compare_view != null and is_instance_valid(_compare_view) and _compare_view.visible:
		_close_compare()
		return true
	return false

func _close_compare() -> void:
	if _compare_view != null:
		_compare_view.visible = false
	if is_instance_valid(_compare_return_page) and not (_reveal != null and _reveal.visible):
		_compare_return_page.visible = true
	_compare_return_page = null
	DeepAudio.play("ui_close", {"volume": 0.5})

func _effect_line(parent: Node, item: Dictionary, mods: Array, context: Dictionary = {}) -> void:
	## The effect is the reason a player opens this sheet, so it leads in bold, with the carat
	## multiplier folded into the same paragraph instead of a line of its own. Anything an
	## inclusion adds on top of the plain carat curve rides right after it, in that
	## inclusion's own color and mark, so the reader sees where the extra strength comes from.
	##
	## A skill whose every effect is a whole number has no multiplier to show: weight buys it
	## more goes instead, and `carat_lines` says so underneath in words. Writing "x3.4" beside
	## a Cascade would be a number that multiplies nothing.
	var scales: bool = DeepStone.magnitude_matters(item)
	var carat: int = int(item.get("carat", 1))
	var carat_mult: float = 1.0
	for m in mods:
		if str(m.get("kind", "")) == "carat_mult":
			carat_mult *= float(m.get("amount", 1.0))
	var base_mult: float = DeepStone.carat_multiplier(float(carat) * carat_mult)
	var rtl := RichTextLabel.new()
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.mouse_filter = Control.MOUSE_FILTER_PASS
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.push_font(DeepUi.bold_font())
	## Raw pixels on the desk; on the phone, its points at the phone's reading size.
	var big: int = DeepUi.readable(17) if DeepUi.phone else 17
	var small: int = DeepUi.readable(15) if DeepUi.phone else 15
	rtl.push_font_size(big)
	rtl.push_color(DeepUi.PAPER)
	## A number Cut raised over a Poor stone's is in Cut's gold with Cut's mark, its ladder a
	## hover (or a hold) away (A1).
	var eff: Dictionary = DeepStone.effective(item, context)
	CutMarks.push(rtl, CutMarks.stone_text(item, context), DeepStone.skill_of(item).get("numbers", {}), int(eff.cut_step), float(eff.magnitude), big)
	rtl.pop_all()
	if scales and base_mult != 1.0:
		rtl.add_text("  ")
		rtl.push_hint("Bonus from %d carat weight." % carat)
		rtl.push_color(DeepUi.ACCENT_HI)
		rtl.push_font_size(small)
		rtl.add_text("×%s " % _trim_number(base_mult))
		rtl.add_image(GemIcons.texture("carat", GemIcons.baked_size(float(small) + 1.0)), small, small, DeepUi.ACCENT_HI)
		rtl.pop_all()
	for m in mods:
		## carat_mult already rode into base_mult above (it scales the carat the curve reads,
		## not the curve's output), so only a true post-multiplier earns its own badge here.
		if not scales or str(m.get("kind", "")) != "magnitude":
			continue
		var inclusion: Dictionary = DeepContent.inclusion(str(m.get("inclusion", "")))
		var cls: String = str(inclusion.get("class", "PINPOINT"))
		var tone: Color = StoneCard.INCLUSION_TONES.get(cls, DeepUi.INFO)
		var glyph: String = str(StoneCard.INCLUSION_GLYPHS.get(cls, "spark"))
		rtl.add_text(" ")
		rtl.push_hint("%s: %s" % [str(inclusion.get("name", "")), str(inclusion.get("text", ""))])
		rtl.push_color(tone)
		rtl.push_font_size(small)
		rtl.add_text("×%s " % _trim_number(float(m.get("amount", 1.0))))
		rtl.add_image(GemIcons.texture(glyph, GemIcons.baked_size(float(small) + 1.0)), small, small, tone)
		rtl.pop_all()
	parent.add_child(rtl)
	## Held on the phone, a keyword (or a ×) says what it means, as the pointer does on a desk.
	if DeepUi.phone or DisplayServer.is_touchscreen_available():
		Tips.word_hold(rtl)

func _rung_value(cells: HBoxContainer, skill: Dictionary, numbers: Dictionary, key: String, rung: int, here: bool, magnitude: float) -> void:
	## The card's number at this rung, at the row's end: Cut's gold on the stone's own rung,
	## paper where it beats a Poor stone's, dim where it does not, and a small arrow where it
	## moved on from the rung above (down for a cost, which a better Cut lowers).
	var value: int = CutMarks.value_at(numbers, key, rung, magnitude)
	var cell := DeepUi.hbox(cells, 3)
	cell.alignment = BoxContainer.ALIGNMENT_END
	cell.custom_minimum_size.x = 84
	cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if rung > 0 and CutMarks.better(key, value, CutMarks.value_at(numbers, key, rung - 1, magnitude)):
		var arrow := DeepUi.icon(cell, "fall" if CutMarks.LOWER_IS_BETTER.has(key) else "rise", 12, CutMarks.TONE)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rose: bool = CutMarks.raised(numbers, key, rung)
	var tone: Color = CutMarks.TONE if here else (DeepUi.PAPER if rose else DeepUi.DIM)
	var said := DeepUi.label(cell, CutMarks.rung_words(skill, key, value), 13, tone)
	said.add_theme_font_override(&"font", DeepUi.bold_font())

func _inclusion_note(parent: Node, mod: Dictionary, text: String) -> void:
	## What an inclusion is doing to a stat behind the scenes: its own mark and color, with
	## the inclusion's text a hover away, wherever the stat it is bending shows up on the page.
	var inclusion: Dictionary = DeepContent.inclusion(str(mod.get("inclusion", "")))
	var cls: String = str(inclusion.get("class", "PINPOINT"))
	var tone: Color = StoneCard.INCLUSION_TONES.get(cls, DeepUi.INFO)
	var glyph: String = str(StoneCard.INCLUSION_GLYPHS.get(cls, "spark"))
	DeepUi.stat(parent, glyph, "%s %s" % [str(inclusion.get("name", "")), text], tone, 12, str(inclusion.get("text", "")))

func _trim_number(value: float) -> String:
	var text := "%.2f" % value
	text = text.rstrip("0")
	return text.rstrip(".")

# --- the grade pill's popup ----------------------------------------------------------------

func _open_reveal(item: Dictionary) -> void:
	## A second click while the last run is still animating must not let a late callback
	## reach into a row this call is about to free, so every tracked tween dies first.
	_kill_reveal_tweens()
	if _compare_view != null and _compare_view.visible:
		_compare_view.visible = false
		_compare_return_page = null
	if not _pages.is_empty():
		_pages[0].box.visible = false
	if _reveal == null:
		_reveal = DeepUi.center(_book)
		_reveal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_reveal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		DeepUi.clear(_reveal)
	_reveal.visible = true
	DeepAudio.play("ui_open", {"volume": 0.5})
	var inner := DeepUi.vbox(_reveal, 12)
	_animate_reveal(inner, item)

func _close_reveal() -> void:
	_kill_reveal_tweens()
	if _reveal != null:
		_reveal.visible = false
	if not _pages.is_empty() and not (_compare_view != null and _compare_view.visible):
		_pages[0].box.visible = true
	DeepAudio.play("ui_close", {"volume": 0.5})

func _reveal_tween() -> Tween:
	var t := create_tween()
	_reveal_tweens.append(t)
	return t

func _kill_reveal_tweens() -> void:
	for t in _reveal_tweens:
		if t != null and t.is_valid():
			t.kill()
	_reveal_tweens.clear()

func _animate_reveal(root: VBoxContainer, item: Dictionary) -> void:
	## Carat, Cut and Clarity count and fill in one after another, centred as one block; then
	## any inclusions, one at a time, each with what it adds to the grade; then what the three
	## C's and the skill's own rarity are worth; then the total, the grade flying in large,
	## the gold, and a way back out.
	var grade: Dictionary = DeepStone.grade(item)
	var breakdown: Dictionary = grade.get("breakdown", {})
	var raw_carat: int = int(item.get("carat", 1))
	var raw_cut: int = int(item.get("cut", 0))
	var clarity: int = int(item.get("clarity", 3))
	_reveal_row(root, "carat", "Carat", raw_carat, 1, float(raw_carat) / float(DeepStone.carat_max()), DeepUi.ACCENT, 0.0)
	_reveal_row(root, "cut", "Cut", -1, 0, float(raw_cut + 1) / 5.0, DeepUi.ACCENT, 0.5, DeepContent.cut_name(raw_cut))
	_reveal_row(root, "clarity", "Clarity", -1, 0, float(clarity + 1) / 6.0, DeepUi.ACCENT, 1.0, DeepContent.clarity_name(clarity))
	var at: float = 1.6
	var inclusions: Array = item.get("inclusions", [])
	if not inclusions.is_empty():
		var label := DeepUi.label(root, "Inclusions", 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		label.modulate.a = 0.0
		var heading_delay: float = at
		var t0 := _reveal_tween()
		t0.tween_interval(heading_delay)
		t0.tween_callback(func() -> void:
			if is_instance_valid(label):
				DeepUi.pop_in(label, 0.0, 0.9, 0.2))
		at += 0.25
		for key in inclusions:
			_inclusion_reveal_row(root, str(key), at)
			at += 0.3
		at += 0.2
	## What each is worth toward the grade, staggered a little after the values above settle.
	var contrib := DeepUi.vbox(root, 4)
	contrib.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var lines: Array = [["Carat", float(breakdown.get("carat_pts", 0.0))], ["Cut", float(breakdown.get("cut_pts", 0.0))],
		["Clarity", float(breakdown.get("clarity_pts", 0.0))], ["Rarity", float(breakdown.get("skill_pts", 0.0))]]
	## A Flawless stone has no inclusion rows above, but earns their 15 in full: said here.
	if DeepStone.is_flawless(item):
		lines.insert(3, ["Flawless", float(breakdown.get("inclusion_pts", 0.0))])
	const CONTRIB_STEP := 0.15
	for index in range(lines.size()):
		var line_row := DeepUi.hbox(contrib, 8)
		line_row.modulate.a = 0.0
		var name_label := DeepUi.label(line_row, str(lines[index][0]), 12, DeepUi.MUTED)
		name_label.custom_minimum_size.x = 70
		var pts_label := DeepUi.label(line_row, "0.0 pts", 12, DeepUi.PAPER)
		var target: float = float(lines[index][1])
		var delay: float = at + float(index) * CONTRIB_STEP
		var t := _reveal_tween()
		t.tween_interval(delay)
		t.tween_callback(func() -> void:
			if not is_instance_valid(line_row) or not is_instance_valid(pts_label):
				return
			DeepUi.pop_in(line_row, 0.0, 0.92, 0.22)
			_count_up_float(pts_label, 0.0, target, 0.4, " pts"))
	at += float(lines.size()) * CONTRIB_STEP + 0.5
	## The total, then the grade flying in large, then the gold, then a way back out.
	var total_row := DeepUi.hbox(root, 10)
	total_row.modulate.a = 0.0
	total_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	DeepUi.label(total_row, "Total", 15, DeepUi.MUTED)
	var total_label := DeepUi.title(total_row, "0", 26, DeepUi.PAPER)
	var total_start: float = at
	var t2 := _reveal_tween()
	t2.tween_interval(total_start)
	t2.tween_callback(func() -> void:
		if not is_instance_valid(total_row) or not is_instance_valid(total_label):
			return
		DeepUi.pop_in(total_row, 0.0, 0.9, 0.25)
		_count_up(total_label, 0, int(grade.score), 0.5))
	var finale := DeepUi.center(root)
	finale.modulate.a = 0.0
	var finale_box := DeepUi.vbox(finale, 6)
	var tier: Color = DeepUi.tier_color(str(grade.tier))
	var grade_label := DeepUi.facet_name(finale_box, str(grade.name), 40, DeepUi.PAPER, tier, HORIZONTAL_ALIGNMENT_CENTER)
	DeepUi.label(finale_box, "%d gold" % DeepStone.value(item), 18, DeepUi.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	var finale_start: float = total_start + 0.8
	var t3 := _reveal_tween()
	t3.tween_interval(finale_start)
	t3.tween_callback(func() -> void:
		if not is_instance_valid(finale) or not is_instance_valid(grade_label):
			return
		finale.modulate.a = 1.0
		grade_label.pivot_offset = grade_label.size * 0.5
		grade_label.scale = Vector2.ONE * 0.5
		grade_label.modulate.a = 0.0
		var fly := _reveal_tween()
		fly.set_parallel(true)
		fly.tween_property(grade_label, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		fly.tween_property(grade_label, "modulate:a", 1.0, 0.3)
		DeepAudio.play("ui_confirm", {"volume": 0.6}))
	var again := DeepUi.center(root)
	again.modulate.a = 0.0
	var continue_label := DeepUi.label(again, "Click to continue", 13, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	continue_label.mouse_filter = Control.MOUSE_FILTER_STOP
	continue_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	continue_label.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_close_reveal())
	var continue_start: float = finale_start + 0.7
	var t4 := _reveal_tween()
	t4.tween_interval(continue_start)
	t4.tween_callback(func() -> void:
		if not is_instance_valid(again) or not is_instance_valid(continue_label):
			return
		again.modulate.a = 1.0
		DeepUi.breathe(continue_label, 0.5, 1.4))

func _reveal_row(parent: Node, glyph: String, name: String, numeric_target: int, from_value: int, share: float, tone: Color, delay: float, text_value: String = "") -> void:
	var row := DeepUi.hbox(parent, 10)
	row.modulate.a = 0.0
	DeepUi.icon(row, glyph, 22, tone, GemIcons.hint(glyph))
	var label := DeepUi.label(row, name, 14, DeepUi.MUTED)
	label.custom_minimum_size.x = 64
	var value := DeepUi.title(row, "", 20, DeepUi.PAPER)
	value.custom_minimum_size.x = 90
	## The number as a leaning bar on ink, filled to its share as it is counted.
	var meter := Plates.meter(row, 0.0, "", tone, 12.0)
	meter.custom_minimum_size = Vector2(160, 12)
	meter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.pop_in(row, delay, 0.9, 0.3)
	var t := _reveal_tween()
	t.tween_interval(delay + 0.1)
	t.tween_callback(func() -> void:
		if not is_instance_valid(meter) or not is_instance_valid(value):
			return
		if DeepUi.headless():
			meter.put(clampf(share, 0.0, 1.0))
		else:
			_reveal_tween().tween_method(func(at: float) -> void:
				if is_instance_valid(meter):
					meter.put(at), 0.0, clampf(share, 0.0, 1.0), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if numeric_target >= 0:
			_count_up(value, from_value, numeric_target, 0.5)
		else:
			value.text = text_value
			DeepUi.pulse(value, 1.15, 0.3))

func _inclusion_reveal_row(parent: Node, key: String, delay: float) -> void:
	var inclusion: Dictionary = DeepContent.inclusion(key)
	var cls: String = str(inclusion.get("class", "PINPOINT"))
	var tone: Color = StoneCard.INCLUSION_TONES.get(cls, DeepUi.INFO)
	var glyph: String = str(StoneCard.INCLUSION_GLYPHS.get(cls, "spark"))
	var score: float = float(DeepStone.INCLUSION_SCORE.get(str(inclusion.get("rarity", "COMMON")), 2.0))
	var row := DeepUi.hbox(parent, 8)
	row.modulate.a = 0.0
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.tooltip_text = str(inclusion.get("text", ""))
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	DeepUi.icon(row, glyph, 16, tone, str(inclusion.get("text", "")))
	var name_label := DeepUi.label(row, str(inclusion.get("name", key)), 13, DeepUi.PAPER)
	name_label.custom_minimum_size.x = 110
	var sign: String = "+" if score >= 0.0 else ""
	DeepUi.label(row, "%s%s pts" % [sign, _trim_number(score)], 13, tone)
	var t := _reveal_tween()
	t.tween_interval(delay)
	t.tween_callback(func() -> void:
		if is_instance_valid(row):
			DeepUi.pop_in(row, 0.0, 0.9, 0.25))

func _count_up(label: Label, from: int, to: int, seconds: float) -> void:
	if not is_instance_valid(label):
		return
	if DeepUi.headless():
		label.text = str(to)
		return
	var apply := func(v: float) -> void:
		if is_instance_valid(label):
			label.text = str(int(round(v)))
	var t := _reveal_tween()
	t.tween_method(apply, float(from), float(to), seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _count_up_float(label: Label, from: float, to: float, seconds: float, suffix: String) -> void:
	if not is_instance_valid(label):
		return
	if DeepUi.headless():
		label.text = "%.1f%s" % [to, suffix]
		return
	var apply := func(v: float) -> void:
		if is_instance_valid(label):
			label.text = "%.1f%s" % [v, suffix]
	var t := _reveal_tween()
	t.tween_method(apply, from, to, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _fill_birthstone(item: Dictionary, opts: Dictionary = {}) -> void:
	## A Birthstone is fixed: no grade, no price and no four C's to weigh. What matters is
	## what each tier asks of the hand and what it does, and whose stone it is. `opts.unit` is
	## the delver wearing it down the mine: a stone lent for the day says so, and one that
	## grows all run (a Renown) says what it has come to, as a growth gem's sheet does.
	var bearer: Dictionary = opts.get("unit", {})
	var view := GemView.new()
	## The whole stage, not 40 pixels in from it: the stone is drawn the same size (its slot), but
	## a Birthstone's 24 carats filled its old 320-pixel view edge to edge, and a long one (Fan of
	## Knives) was cut off at both sides as it turned (November 20, 2026).
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	view.set_slot(220.0)
	view.set_drift(true)
	view.set_spin(0.35)
	view.configure(item)
	view.enable_interaction()
	_stage.add_child(view)
	var tint: Color = GemMesh.tint(item)
	var character_key: String = str(item.get("character", ""))
	var character: Dictionary = DeepContent.character(character_key)
	var head := _head
	_named(head, str(item.get("name", "")), tint)
	var tags := _tag_row(head)
	DeepUi.pill(tags, "crown", "%s's Birthstone" % str(character.get("name", character_key)), tint.lightened(0.3), 13)
	## Another delver's stone on this one: the day lent it (a Borrowed Birthstone).
	var wearer_key: String = str(bearer.get("character", character_key))
	if wearer_key != character_key:
		DeepUi.pill(tags, "calendar", "Lent to %s for the day" % str(DeepContent.character(wearer_key).get("name", wearer_key)), DeepUi.INFO, 13)
	DeepUi.pill(tags, "lock", "Always set, last in the rail", DeepUi.MUTED, 13)
	DeepUi.wrap(head, str(item.get("text", "")), 14, DeepUi.MUTED)
	var tiers: Array = item.get("tiers", [])
	_page("Its tiers", "cut")
	var how := _section("spark", "How it fires")
	var rule: String = "After every gem has had its turn, it reads the Resonance your rail built. Every tier your final hand satisfies fires on that Resonance."
	if tiers.any(func(t: Dictionary) -> bool: return bool(t.get("exclusive", false))):
		rule += " An exclusive tier that fires takes the others' place."
	DeepUi.effect_text(how, rule, 13, DeepUi.PAPER)
	## What it has come to this run, and what a deep start opened it with: here and on its tip
	## rather than on the dock, like a growth gem's count (the owner, November 12).
	if not bearer.is_empty():
		Plates.birth_notes(how, bearer, 13)
	## Every tier: the hand it asks for, drawn and said, and what it does.
	var box := _section("cut", "Its tiers" if tiers.size() > 1 else "Its tier")
	var die: String = DiceIcons.ladder_die(tiers)
	var lines: Array = []
	for tier in tiers:
		var penalty: bool = bool(tier.get("penalty", false))
		var tone: Color = DeepUi.BAD if penalty else tint.lightened(0.3)
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", _rung_style(tone, 8))
		box.add_child(line)
		lines.append(line)
		var cells := DeepUi.hbox(line, 14)
		var mark := DeepUi.center(cells)
		mark.custom_minimum_size.x = DeepUi.pt(70) if DeepUi.phone else 100.0
		var described: Dictionary = DeepPatterns.describe(tier.get("trigger", {"kind": "always"}), 0)
		var rung: int = DiceIcons.ladder_rung(tier, die)
		## On the phone in points: at 18 canvas pixels a tier's dice stood at 9 points beside
		## 13 point words (the UI audit, December 9, 2026).
		if rung > 0:
			DiceIcons.build_ladder(mark, [tier], die, rung, DeepUi.pt(12) if DeepUi.phone else 18.0, DeepUi.PAPER, DeepUi.DIM)
		else:
			DiceIcons.build(mark, described, DeepUi.pt(13) if DeepUi.phone else 20.0, DeepUi.PAPER, str(described.get("words", "")))
		var words := DeepUi.vbox(cells, 2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_row := DeepUi.hbox(words, 8)
		DeepUi.title(name_row, str(tier.get("name", "")), 17, DeepUi.PAPER)
		if penalty:
			DeepUi.chip(name_row, "Costs you", DeepUi.BAD, 11)
		if bool(tier.get("exclusive", false)):
			DeepUi.chip(name_row, "Exclusive", DeepUi.ACCENT, 11)
		## Every tier's text opens with the hand it needs, so the sentence is not said twice.
		DeepUi.effect_text(words, str(tier.get("text", "")), 13, DeepUi.PAPER)
	## A stone just bought (K9): it turns fast and slows, and its tiers light one by one.
	if bool(opts.get("reveal", false)) and not DeepUi.headless():
		view.set_spin(8.0)
		var slow := create_tween()
		slow.tween_method(func(spin: float) -> void:
			if is_instance_valid(view):
				view.set_spin(spin), 8.0, 0.35, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		for index in range(lines.size()):
			var line: Control = lines[index]
			line.modulate.a = 0.18
			var light := create_tween()
			light.tween_interval(0.45 + 0.28 * float(index))
			light.tween_callback(func() -> void:
				if is_instance_valid(line):
					DeepUi.pulse(line, 1.04, 0.3)
					DeepAudio.play("star", {"volume": 0.55}))
			light.tween_property(line, "modulate:a", 1.0, 0.25)
	## The rest of what the lapidary brings down with it: the wearer's own, under a lent stone.
	var wearer: Dictionary = DeepContent.character(wearer_key)
	var passive: Dictionary = wearer.get("passive", {})
	if not passive.is_empty():
		var own := _section("person", "%s's passive" % str(wearer.get("name", wearer_key)))
		DeepUi.title(own, str(passive.get("name", "")), 17, DeepUi.ACCENT_HI)
		DeepUi.effect_text(own, str(passive.get("text", "")), 13, DeepUi.PAPER)

func _clarity_words(clarity: int) -> String:
	match clarity:
		5: return "Rings for three times the Resonance and gains a unique Flawless ability."
		4: return "Rings the rail for twice the Resonance whenever it fires."
		3: return "An honest stone with nothing frozen inside."
	return "Carries %s, the quirks that make one stone unlike another." % DeepUi.plural(DeepStone.inclusion_slots(clarity), "inclusion")

func _inclusions(item: Dictionary, parent: Control, context: Dictionary = {}) -> void:
	if item.get("inclusions", []).is_empty():
		return
	## A grid, not a row per inclusion: the name column sizes to its widest pill, so every
	## description lines up under the last one instead of staggering with the name's length.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	for key in item.inclusions:
		var inclusion: Dictionary = DeepContent.inclusion(str(key))
		var badge := DeepUi.pill(grid, StoneCard.inclusion_glyph(str(key)), str(inclusion.get("name", key)), StoneCard.inclusion_tone(str(key)), 13)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		## A Fingerprint on a rail names what it is carrying, and is dimmed when it carries nothing.
		var carrying: Dictionary = context.get("fingerprint", {}) if str(key) == "FINGERPRINT" else {}
		var idle: bool = not carrying.is_empty() and str(carrying.get("inclusion", "")).is_empty()
		var words := DeepUi.wrap(grid, DeepStone.fingerprint_line(carrying) if not carrying.is_empty() else str(inclusion.get("text", "")), 13, DeepUi.MUTED if idle else DeepUi.PAPER)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if idle:
			badge.modulate.a = 0.6

# --- dice --------------------------------------------------------------------------------------

func _fill_die(item: Dictionary, opts: Dictionary) -> void:
	var roll: Dictionary = opts.get("roll", {})
	var view := DiceView.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 70)
	view.enable_interaction()
	_stage.add_child(view)
	view.configure(item, roll, false, false, DeepUi.ACCENT)
	var faces: Array = item.get("faces", [])
	var palette: Dictionary = DiceIcons.die_palette(item)
	var head := _head
	_named(head, DeepDice.describe(item), palette.body)
	var tags := _tag_row(head)
	var definition: Dictionary = DeepContent.die(str(item.get("key", "")))
	var shape_word: String = str(item.get("shape", definition.get("shape", "D6"))).to_lower()
	## The title already ends in the shape ("d8") unless a character named the die, so the pill
	## counts its faces instead of saying it twice; under a given name it says what die it is.
	var named: bool = not DeepDice.given_name(item).is_empty()
	DeepUi.pill(tags, "die", shape_word if named or faces.is_empty() else "%d faces" % faces.size(), palette.body, 13)
	if definition.has("rarity"):
		DeepUi.pill(tags, "star", str(definition.rarity).capitalize(), DeepUi.MUTED, 13)
	if not roll.is_empty():
		var shown: String = DiceIcons.face_text(int(roll.get("value", 0)), str(roll.get("kind", "plain")))
		DeepUi.pill(tags, "check", "showing %s" % shown, DeepUi.ACCENT, 13)
		if bool(roll.get("locked", false)):
			DeepUi.pill(tags, "lock_open", "locked in place", DeepUi.BAD, 13)
		elif int(roll.get("rerolls", 0)) > 0:
			DeepUi.pill(tags, "reroll", "rerolled %s" % DeepUi.plural(int(roll.rerolls), "time"), DeepUi.INFO, 13)
	## Its faces, each one clickable to turn the die to it. A big die keeps every face on the
	## one page and draws them smaller instead; what it rolls moves to a page of its own.
	var paged := faces.size() > 30
	var chip_edge: float = _face_chip_edge(faces.size())
	var gap: int = 8 if chip_edge >= 52.0 else 6
	_page("Faces" if paged else "Its faces", "die")
	var face_box := _section("die", "All %d faces" % faces.size() if paged else "Its faces")
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", gap)
	grid.add_theme_constant_override("v_separation", gap)
	face_box.add_child(grid)
	var values: Array = []
	var kinds: Dictionary = {}
	for index in range(faces.size()):
		var face: Variant = faces[index]
		var value: int = int(face.get("value", index + 1)) if face is Dictionary else int(face)
		var kind: String = str(face.get("kind", "plain")) if face is Dictionary else "plain"
		values.append(value)
		if kind != "plain":
			kinds[kind] = true
		var chip := Button.new()
		chip.flat = true
		chip.custom_minimum_size = Vector2(chip_edge, chip_edge + 6.0)
		chip.tooltip_text = FACE_TEXT.get(kind, "An ordinary face: %d." % value)
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var here: bool = not roll.is_empty() and int(roll.get("face", -1)) == index
		var tone: Color = palette.body if kind == "plain" else DiceIcons.face_kind_tint(kind)
		var drawn := DiceIcons.face(chip_edge - 12.0, value, tone, str(item.get("shape", "D6")), here, DiceIcons.face_text(value, kind))
		drawn.position = Vector2(6, 4)
		chip.add_child(drawn)
		var face_index: int = index
		chip.pressed.connect(func() -> void: view.focus_face(face_index))
		DeepUi.juice(chip, 1.12)
		grid.add_child(chip)
	if paged:
		_page("About", "hourglass")
	for kind in kinds:
		DeepUi.stat(_details, "spark", str(FACE_TEXT.get(kind, kind)), DiceIcons.face_kind_tint(str(kind)).lightened(0.2), 13)
	## What it tends to roll.
	var stats := _section("hourglass", "What it rolls")
	var total: float = 0.0
	var odd: int = 0
	var distinct: Dictionary = {}
	for value in values:
		total += float(value)
		distinct[value] = true
		if int(value) % 2 == 1:
			odd += 1
	var average: float = total / float(maxi(1, values.size()))
	var facts := _tag_row(stats, 10)
	DeepUi.pill(facts, "sum", "average %.1f" % average, DeepUi.PAPER, 13)
	DeepUi.pill(facts, "peak", "%d to %d" % [int(values.min()) if not values.is_empty() else 0, int(values.max()) if not values.is_empty() else 0], DeepUi.PAPER, 13)
	DeepUi.pill(facts, "odd", "%d odd, %d even" % [odd, values.size() - odd], DeepUi.PAPER, 13)
	DeepUi.wrap(stats, _die_character(values, distinct.size()), 13, DeepUi.MUTED)
	var pattern: String = str(item.get("pattern", ""))
	if not pattern.is_empty():
		var cut := _section("pick", "Cut to a pattern", DeepUi.ACCENT)
		DeepUi.title(cut, DeepDice.pattern_name(pattern), 18, DeepUi.ACCENT_HI)
		DeepUi.wrap(cut, str(DeepContent.pattern(pattern).get("text", "")), 14, DeepUi.PAPER)
	var material: String = str(item.get("material", ""))
	if not material.is_empty():
		var made := _section("spark", "Made of", DiceIcons.die_palette(item).body)
		DeepUi.title(made, DeepDice.material_name(material), 18, DeepUi.ACCENT_HI)
		DeepUi.wrap(made, str(DeepContent.material(material).get("text", "")), 14, DeepUi.PAPER)

static func _face_chip_edge(count: int) -> float:
	## The widest face chip that still lays `count` faces out inside the page's width and
	## height, so even a d100 shows every face on one page.
	for edge in [52.0, 46.0, 40.0, 34.0]:
		var gap: float = 8.0 if edge >= 52.0 else 6.0
		var across: int = maxi(1, int(floor((600.0 + gap) / (edge + gap))))
		var rows: int = int(ceil(float(count) / float(across)))
		if float(rows) * (edge + 6.0 + gap) <= 420.0:
			return edge
	return 34.0

func _die_character(values: Array, distinct: int) -> String:
	## A line on what the die is good for, read off its faces.
	if values.size() <= 4:
		return "Few faces: it repeats itself, which makes pairs and sets."
	if distinct < values.size():
		return "Repeated faces: it leans toward the values it carries twice, which makes pairs."
	if values.size() >= 12:
		return "Many faces: big totals and high dice, but it rarely matches anything."
	return "Evenly spread: a fair die."

# --- creatures ---------------------------------------------------------------------------------

## The width of the sheet's right-hand column, where the head's words wrap and a creature's
## face rows stand.
const HEAD_WIDTH: float = 600.0
## How tall the right-hand column stands at most, head, tabs and page together, before the sheet
## runs off the smallest window: a creature's rows are split into pages to fit under it.
const COLUMN_HEIGHT: float = 760.0
## The tabs over a creature's pages and the gaps round them.
const TABS_HEIGHT: float = 58.0
## A creature's die on the stage, turned by hand: as large as the approved window drew it.
const DIE_EDGE: float = 360.0

static func _lines_at(label: Label, width: float) -> int:
	## How many lines a wrapped label's words take at `width`, at the size it is drawn.
	var font: Font = label.get_theme_font(&"font")
	var size: int = label.get_theme_font_size(&"font_size")
	var tall: float = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, size).y
	return maxi(1, int(round(tall / maxf(1.0, font.get_height(size)))))

static func _tall_at(label: Label, width: float) -> float:
	## How tall a wrapped label stands at `width`.
	var font: Font = label.get_theme_font(&"font")
	var size: int = label.get_theme_font_size(&"font_size")
	return float(_lines_at(label, width)) * font.get_height(size)

func _fill_creature(foe: Dictionary, battle: Dictionary, opts: Dictionary) -> void:
	var key: String = str(foe.get("key", ""))
	## A live creature is read as it is (an echo as what it copies, its dice as the fight has
	## etched and grown them); a bare key as written, made for one player at the first depth.
	var live: Dictionary = foe if foe.has("dice") else DeepCreatures.make(key, "look_" + key, 1, 1)
	var definition: Dictionary = DeepCreatures.definition(live)
	## The stage holds the creature, and over it the die of whichever page is open: turnable,
	## centred beside its face rows, the way the battle's right-click window was approved.
	var warden: bool = bool(live.get("warden", false))
	var stage: Variant = load(CREATURE_STAGE).new(key, warden, str(live.get("echo_of", "")))
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(stage)
	_stage_default = stage
	var head := _head
	## A foe's name on a field of coral, a Warden's crown beside it.
	var title := _named(head, str(foe.get("name", definition.get("name", key))), DeepUi.BAD)
	var crown: float = 0.0
	if warden:
		var badge := DeepUi.facet_strip(title.get_parent(), "Warden", 14, DeepUi.PAPER, DeepUi.INK, "crown")
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		crown = badge.get_combined_minimum_size().x + 10.0
	var about := DeepUi.wrap(head, str(definition.get("text", "")), 14, DeepUi.MUTED)
	## How tall the head stands, worked out from its words: every page stands under it.
	var head_tall: float = _tall_at(title, HEAD_WIDTH - _name_room().x - crown) + _name_room().y + 6.0 + _tall_at(about, HEAD_WIDTH)
	if foe.has("hp"):
		## Its health as a leaning bar: coral on ink, the figure on it.
		## On the phone in points: an 18 pixel bar wrote its figure at 13 pixels, under the text
		## floor (the UI audit, December 9, 2026); the meter writes at 0.72 of its height.
		var bar_tall: float = DeepUi.pt(16) if DeepUi.phone else 18.0
		var life := DeepUi.hbox(head, 8)
		DeepUi.icon(life, "heart", DeepUi.pt(13) if DeepUi.phone else 18.0, DeepUi.BAD)
		var bar := Plates.meter(life, float(foe.hp) / float(maxi(1, int(foe.get("max_hp", 1)))), "%s / %s" % [DeepUi.number(int(foe.hp)), DeepUi.number(int(foe.get("max_hp", 1)))], DeepUi.BAD, bar_tall)
		bar.custom_minimum_size = Vector2(DeepUi.pt(150) if DeepUi.phone else 240.0, bar_tall)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		head_tall += 6.0 + bar_tall
	## What to remember about it, in a line (docs/BESTIARY.md, section 9), under its health
	## where every page shows it.
	var tip: String = str(definition.get("tip", ""))
	if not tip.is_empty():
		var remember := DeepUi.hbox(head, 6)
		var word := DeepUi.label(remember, "REMEMBER", 11, DeepUi.ACCENT_HI)
		word.add_theme_font_override("font", DeepUi.bold_font())
		var said := DeepUi.label(remember, tip, 13, DeepUi.PAPER)
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		said.custom_minimum_size.x = 200
		head_tall += 6.0 + _tall_at(said, HEAD_WIDTH - word.get_combined_minimum_size().x - 6.0)
	var effects: Array = EffectChips.for_enemy(foe, battle) if foe.has("hp") else []
	if not effects.is_empty():
		var chips := EffectChips.Row.new(16)
		head.add_child(chips)
		chips.show_effects(effects)
		head_tall += 6.0 + 26.0
	## Its dice, a page a die (or a set of like dice), each face's move a row beside the die
	## on the stage; what lands on no face after them (CreatureLedger). The page the reader
	## came by (`opts.move`) opens, its row lit and the die turned to it.
	var highlight: String = str(opts.get("move", ""))
	var tone: Color = DeepUi.BAD if warden else Color("c8a8ff")
	var opened: String = ""
	## The pages are measured on the ledger's rows; the Poster rows stand a little taller (their
	## names in the display face, their faces as small dice), so a page is filled to a share of it.
	for spec in CreatureLedger.pages(live, (COLUMN_HEIGHT - head_tall - TABS_HEIGHT) * POSTER_ROWS_SHARE, HEAD_WIDTH):
		_page(str(spec.name), "die" if not spec.group.is_empty() else "book")
		var view: Control = null
		if not spec.group.is_empty():
			view = _stage_die(spec.group.die, tone)
		_poster_rows(_details, live, spec, HEAD_WIDTH, {"lit": highlight, "view": view})
		if opened.is_empty() and not highlight.is_empty() and CreatureLedger.on_page(spec, highlight):
			opened = str(spec.name)
			if view != null:
				for index in range(spec.group.die.get("faces", []).size()):
					if str(spec.group.die.faces[index].get("move", "")) == highlight:
						view.call("focus_face", index)
						break
	## What is on it and what it has thrown this action, when there is any.
	var on_it: bool = effects.any(func(e: Dictionary) -> bool: return str(e.get("span", "")) != "trait")
	if on_it or not foe.get("hand", []).is_empty():
		_page("This turn", "sword")
		if on_it:
			var notes := _section("spark", "On it now")
			for effect in effects:
				if str(effect.get("span", "")) != "trait":
					DeepUi.stat(notes, str(effect.glyph), "%s: %s" % [str(effect.title), str(effect.text)], Color(effect.tone).lightened(0.2), 12)
		if not foe.get("hand", []).is_empty():
			var now := _section("die", "Thrown this action", DeepUi.BAD)
			var thrown := HFlowContainer.new()
			thrown.add_theme_constant_override("h_separation", 12)
			thrown.add_theme_constant_override("v_separation", 6)
			now.add_child(thrown)
			var shown: Array = foe.hand.slice(0, -1) if str(foe.get("beat", "")) == "roll" else foe.hand
			for roll in shown:
				if roll.has("mark"):
					var cell := DeepUi.hbox(thrown, 6)
					CreatureLedger.mark_chip(cell, str(roll.mark), str(roll.get("move_kind", "attack")), 26.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
					DeepUi.label(cell, str(roll.get("move", "")), 13, DeepUi.PAPER)
				else:
					thrown.add_child(DiceIcons.readable_face(26, int(roll.value), DiceIcons.die_palette(roll).body, str(roll.get("shape", "D6")), true))
	if not opened.is_empty():
		show_page(opened)

## How much of a creature page's height its rows are measured into (`_fill_creature`).
const POSTER_ROWS_SHARE: float = 0.78

func _poster_rows(parent: Node, foe: Dictionary, spec: Dictionary, width: float, opts: Dictionary = {}) -> VBoxContainer:
	## One page's moves as the Poster ledger reads them (`Look.poster_row`, the rows the Bestiary
	## and the fight's target panel stand on): a move's mark, its name in the display face, its
	## faces as small faces of its die at the right, its words under. Captions, sections and
	## traits as the ledger writes them (CreatureLedger).
	var box := DeepUi.vbox(parent, CreatureLedger.ROWS_APART)
	box.custom_minimum_size.x = width
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var view: Control = opts.get("view", null)
	var lit: String = str(opts.get("lit", ""))
	var faces: Array = spec.group.die.get("faces", []) if spec.get("group", {}) is Dictionary and spec.group.has("die") else []
	for item in spec.get("items", []):
		match str(item.kind):
			"caption":
				CreatureLedger.section_strip(box, str(item.text).to_upper(), CreatureLedger.NOTE_TEXT - 1, Color("c9d3ea"), DeepUi.INK)
			"section":
				CreatureLedger.section_strip(box, str(item.text).to_upper(), CreatureLedger.NOTE_TEXT - 1, DeepUi.INK, DeepUi.CORAL)
			"face":
				var entry: Dictionary = item.entry
				var move: Dictionary = DeepCreatures.move_in(DeepCreatures.moves_for(foe), str(entry.move))
				if move.is_empty():
					move = {"name": str(entry.move), "mark": str(entry.mark), "kind": str(entry.kind)}
				var row := Look.poster_row(box, foe, move, int(entry.count), "", false, str(item.name) == lit, width)
				var at: Array = []
				for index in range(faces.size()):
					if faces[index] is Dictionary and str(faces[index].get("move", "")) == str(entry.move):
						at.append(index)
				CreatureLedger._turns(row, view, at)
			"match":
				Look.poster_row(box, foe, item.move, 0, CreatureLedger.match_note(item.move), false, str(item.name) == lit, width)
			"waiting":
				var from: String = str(item.get("from", ""))
				Look.poster_row(box, foe, item.move, 0, ("from " + from) if not from.is_empty() else "no face yet", false, str(item.name) == lit, width)
			"called":
				var note: String = {"emerge": "as it comes up", "on_death": "when it dies", "action_begin": "each action"}.get(str(item.move.get("trigger", {}).get("kind", "")),
					DeepCreatures.trigger_words(item.move, foe).to_lower())
				Look.poster_row(box, foe, item.move, 0, note, false, str(item.name) == lit, width)
			"trait":
				CreatureLedger.trait_row(box, foe, str(item.key), item.value, width)
	return box

func _stage_die(die: Dictionary, tone: Color) -> Control:
	## The die of the page just begun, on the stage in the creature's place while its page is
	## open: as big as the stage holds it, vertically centred beside the rows.
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(holder)
	var view: Control = CreatureLedger.die_view(die, DIE_EDGE, tone)
	holder.add_child(view)
	_pages.back().stage = holder
	_show_stage()
	return view

func _show_stage() -> void:
	## The stage shows the die of the page that is open, or the creature where the page has none.
	var shown: Control = null
	for page in _pages:
		if page.has("stage") and is_instance_valid(page.stage):
			page.stage.visible = page.box.visible
			if page.box.visible:
				shown = page.stage
	if _stage_default != null and is_instance_valid(_stage_default):
		_stage_default.visible = shown == null

static func _dice_words(keys: Array) -> String:
	## A set of five dice said the short way: each kind once, by name, with how many of it.
	## Florin comes down with five of one die, and five copies of the same key spelled out
	## would take the pill clean across the page.
	## A die is written down as a shape ("D6") or as an object with what it was born with (Rue's
	## Phial, Florin's Gambler's dice): each is said the way the delver's page says it, never
	## as the object's own text.
	var order: Array = []
	var counts: Dictionary = {}
	for index in range(keys.size()):
		var name: String = DeepDice.describe(DeepForge.die_from(keys[index], "said_%d" % index))
		if not counts.has(name):
			order.append(name)
		counts[name] = int(counts.get(name, 0)) + 1
	var parts: Array = []
	for name in order:
		parts.append(str(name) if int(counts[name]) <= 1 else "%s ×%d" % [str(name), int(counts[name])])
	return ", ".join(parts)

static func wrap_stat(line: HBoxContainer) -> void:
	## A stat whose words run on to a second line instead of widening the row, its mark kept
	## level with the first.
	var value := line.get_node("Value") as Label
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for child in line.get_children():
		if child is TextureRect:
			(child as TextureRect).size_flags_vertical = Control.SIZE_SHRINK_BEGIN

func _effect_words(effect: Dictionary) -> String:
	var kind: String = str(effect.get("kind", ""))
	var amount: String = _amount_words(effect.get("amount", 0))
	var target: String = str(TARGET_WORDS.get(str(effect.get("target", "hero")), str(effect.get("target", ""))))
	var repeat: int = int(effect.get("repeat", 1))
	var words: String
	match kind:
		"damage": words = "Deals %s damage to %s" % [amount, target]
		"block": words = "Gains %s block" % amount
		"poison": words = "Poisons %s for %s" % [target, amount]
		"stun": words = "Stuns %s" % target
		"remove_block": words = "Strips %s block from %s" % [amount, target]
		"die_steal": words = "Takes %s of %s's dice for a turn" % [amount, target]
		"heal": words = "Heals %s" % amount
		_: words = "%s %s" % [kind.replace("_", " ").capitalize(), amount]
	return words + (" (%d times)" % repeat if repeat > 1 else "") + "."

func _amount_words(expr: Variant) -> String:
	if expr is int or expr is float:
		return str(int(expr))
	if not expr is Dictionary:
		return "some"
	if expr.has("const"):
		return str(int(expr.const ))
	if expr.has("term"):
		return str(TERM_WORDS.get(str(expr.term), str(expr.term).replace("_", " ")))
	var args: Array = []
	for argument in expr.get("args", []):
		args.append(_amount_words(argument))
	match str(expr.get("op", "+")):
		"+": return " plus ".join(args)
		"-": return " minus ".join(args)
		"*": return " × ".join(args)
		"min": return "the smaller of " + " and ".join(args)
		"max": return "the larger of " + " and ".join(args)
		"floor_div": return " divided by ".join(args)
		"pct": return "%s%% of %s" % [args[1] if args.size() > 1 else "100", args[0] if not args.is_empty() else ""]
	return "some"

func _resolved_words(effect: Dictionary) -> String:
	var kind: String = str(effect.get("kind", ""))
	var amount: int = int(effect.get("amount", 0)) * maxi(1, int(effect.get("repeat", 1)))
	match kind:
		"damage": return "%d damage" % amount
		"block": return "+%d block for itself" % amount
		"poison": return "%d poison" % amount
		"stun": return "a stun"
		"remove_block": return "strips %d block" % amount
		"die_steal": return "takes a die"
		"heal": return "heals %d" % amount
	return kind.replace("_", " ")

# --- announcements -----------------------------------------------------------------------------

func _fill_lapidary(character_key: String, tone: Color) -> void:
	## The plate fills the light, the Birthstone turns in front of it at the corner, and the
	## page beside them is written one line at a time.
	var character: Dictionary = DeepContent.character(character_key)
	var stone: Dictionary = DeepStone.birthstone(character_key)
	var portrait: Control = load("res://view/home/roster.gd").Portrait.new(character_key, Vector2(320, 380), false, false, true)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE, 16)
	portrait.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_stage.add_child(portrait)
	var gem_holder: Control = null
	if not stone.is_empty():
		## Small, in front of the plate and low to one side, the way a stone is held up to
		## the light beside the person whose it is.
		gem_holder = Control.new()
		gem_holder.custom_minimum_size = Vector2(180, 180)
		gem_holder.size = Vector2(180, 180)
		gem_holder.mouse_filter = Control.MOUSE_FILTER_PASS
		_stage.add_child(gem_holder)
		gem_holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 6)
		gem_holder.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		gem_holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
		var view := GemView.new()
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		view.set_slot(150.0)
		view.set_drift(true)
		view.set_spin(0.5)
		view.configure(stone)
		view.enable_interaction()
		view.inspectable = false
		gem_holder.add_child(view)
	## The page: one section at a time, each waiting on the one before it.
	var reveals: Array = []
	var name_row: Node = _named(_head, str(character.get("name", character_key)), tone, 40).get_parent()
	var title: String = str(character.get("title", ""))
	if not title.is_empty():
		DeepUi.facet_strip(name_row, title, 14, DeepUi.PAPER, DeepUi.INK, "person").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.gap(_head, 2)
	var blurb := DeepUi.wrap(_head, str(character.get("text", "")), 15, DeepUi.PAPER)
	blurb.custom_minimum_size.x = 560
	reveals.append(blurb)
	var page := _page("", "")
	## The phone's column is short: its parts stand closer (December 5, 2026).
	page.add_theme_constant_override("separation", int(DeepUi.pt(4)) if DeepUi.phone else 18)
	var inner: int = int(DeepUi.pt(2)) if DeepUi.phone else 6
	var stats := _tag_row(page, 14)
	DeepUi.pill(stats, "heart", "%d health" % int(character.get("hp", 0)), DeepUi.HP, 14)
	DeepUi.pill(stats, "gem", "%s" % DeepUi.plural(character.get("sockets", []).size(), "socket"), DeepUi.ACCENT, 14)
	DeepUi.pill(stats, "die", _dice_words(character.get("dice", [])), DeepUi.INFO, 14)
	reveals.append(stats)
	var passive: Dictionary = character.get("passive", {})
	if not passive.is_empty():
		var own := DeepUi.vbox(page, inner)
		DeepUi.section(own, "spark", "Their gift", DeepUi.ACCENT_HI)
		DeepUi.title(own, str(passive.get("name", "")), 20, DeepUi.ACCENT_HI)
		DeepUi.effect_text(own, str(passive.get("text", "")), 15, DeepUi.PAPER).custom_minimum_size.x = 560
		reveals.append(own)
	if not stone.is_empty():
		var birth := DeepUi.vbox(page, inner)
		DeepUi.section(birth, "crown", "Their Birthstone", tone.lightened(0.3))
		DeepUi.title(birth, str(stone.get("name", "")), 20, tone.lightened(0.35))
		DeepUi.wrap(birth, str(stone.get("text", "")), 15, DeepUi.PAPER).custom_minimum_size.x = 560
		for tier in stone.get("tiers", []):
			var line := DeepUi.hbox(birth, 8)
			DeepUi.icon(line, "cut", 15, tone.lightened(0.2)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var said := DeepUi.effect_text(line, "%s · %s" % [str(tier.get("name", "")), str(tier.get("text", ""))], 13, DeepUi.MUTED)
			said.custom_minimum_size.x = 530
			said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reveals.append(birth)
	if DeepUi.headless():
		return
	## The slow reveal: the plate comes up out of the dark, the stone lights beside it, and
	## then each part of the page is written in turn.
	portrait.modulate.a = 0.0
	portrait.scale = Vector2(1.06, 1.06)
	portrait.pivot_offset = portrait.size * 0.5
	if gem_holder != null:
		gem_holder.modulate.a = 0.0
	for part in reveals:
		(part as Control).modulate.a = 0.0
	if _close != null:
		_close.modulate.a = 0.0
		_close.disabled = true
	var reveal := create_tween()
	reveal.tween_interval(0.35)
	reveal.tween_property(portrait, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	reveal.parallel().tween_property(portrait, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if gem_holder != null:
		reveal.tween_callback(func() -> void:
			DeepAudio.play("gleam", {"volume": 0.8})
			if _rays != null and is_instance_valid(_rays):
				DeepUi.burst(_rays, _rays.size * 0.5 - Vector2(250, 40), tone.lightened(0.35), 50, 380.0, 1.1, 7.0))
		reveal.tween_property(gem_holder, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	for part in reveals:
		var shown: Control = part
		reveal.tween_interval(0.22)
		reveal.tween_callback(func() -> void:
			DeepAudio.play("ui_tab", {"volume": 0.45})
			if is_instance_valid(shown):
				DeepUi.pop_in(shown, 0.0, 0.98, 0.3))
		reveal.tween_property(shown, "modulate:a", 1.0, 0.3)
	if _close != null:
		reveal.tween_callback(func() -> void:
			if is_instance_valid(_close):
				_close.disabled = false
				DeepUi.breathe(_close, 0.7, 1.5))
		reveal.tween_property(_close, "modulate:a", 1.0, 0.35)

## How many things a gathering sheet lays out on one page before it turns to another.
const GATHERING_PAGE := 21

func _fill_past_run(run: Dictionary, dig: Callable, tone: Color) -> void:
	var roster: GDScript = load("res://view/home/roster.gd")
	var character_key: String = str(run.get("character", ""))
	var daily: bool = bool(run.get("daily", false))
	var outcome: String = str(run.get("outcome", ""))
	var mine_key: String = str(run.get("deepest_mine", run.get("mine", ""))) if daily else str(run.get("mine", ""))
	_stage_hint.hide()
	var frame := DeepUi.center(_stage)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not DeepContent.character(character_key).is_empty():
		var face: Control = roster.Portrait.new(character_key, Vector2(DeepUi.pt(150), DeepUi.pt(170)) if DeepUi.phone else Vector2(300, 340), false, false, true, roster.record_stone(run))
		face.mood = "bloodied" if outcome == "fallen" else ("victory" if outcome == "conquered" else "idle")
		frame.add_child(face)
	else:
		DeepUi.icon(frame, "calendar" if daily else "pick", 160, tone.lightened(0.2))
	## A dig given up is on the record as a fall; the sheet calls it by its own word.
	var heads: Dictionary = {"fallen": "Abandoned in %s" if load("res://view/home/home_parts.gd").gave_up(run) else "Fallen in %s", "conquered": "Conquered %s", "extracted": "Back from %s"}
	_named(_head, ("Daily dig · %s" if daily else str(heads.get(outcome, "%s"))) % DeepContent.mine_name(mine_key), tone)
	var tags := _tag_row(_head)
	DeepUi.pill(tags, "calendar", str(run.get("date", "")), DeepUi.MUTED, 13)
	DeepUi.pill(tags, "stairs", "depth %d" % int(run.get("depth", 0)), DeepUi.INFO, 13)
	if int(run.get("hazard", 0)) > 0:
		DeepUi.pill(tags, "skull", "Hazard %d" % int(run.hazard), DeepUi.BAD, 13)
	if not DeepContent.character(character_key).is_empty():
		DeepUi.pill(tags, "person", roster.named(character_key, roster.record_stone(run)), DeepUi.PAPER, 13)
	if daily:
		DeepUi.pill(tags, "star", "score %d" % int(run.get("score", 0)), DeepUi.ACCENT_HI, 13)
	else:
		DeepUi.pill(tags, "gem", DeepUi.plural(int(run.get("stones", 0)), "stone") + " home", DeepUi.ACCENT, 13)
	_page("", "")
	var ended := _section("flag", "How it ended")
	DeepUi.wrap(ended, str(run.get("cause", "")) if not str(run.get("cause", "")).is_empty() else ("Lost at depth %d" % int(run.get("depth", 0)) if outcome == "fallen" else "Rode up at depth %d" % int(run.get("depth", 0))), 15, DeepUi.PAPER)
	var tally: Dictionary = run.get("stats", {})
	if not tally.is_empty():
		var numbers := _section("star", "The run")
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", int(DeepUi.pt(10)) if DeepUi.phone else 22)
		grid.add_theme_constant_override("v_separation", 4)
		numbers.add_child(grid)
		for entry in [["target", "fights", "fights won"], ["skull", "slain", "slain"], ["hit", "damage", "damage"], ["shield", "block", "block"],
				["heart", "healed", "healed"], ["ore", "ore", "pyrite"], ["reroll", "rerolls", "rerolls"], ["hourglass", "turns", "turns"]]:
			var cell := DeepUi.hbox(grid, 6)
			DeepUi.icon(cell, str(entry[0]), DeepUi.glyph_px(13), DeepUi.MUTED)
			DeepUi.label(cell, DeepUi.number(int(tally.get(str(entry[1]), 0))), 14, DeepUi.PAPER)
			DeepUi.label(cell, str(entry[2]), 11, DeepUi.DIM)
	var rail: Array = run.get("rail", [])
	if not rail.is_empty():
		var down := _section("gem", "Taken down")
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 4)
		down.add_child(flow)
		for skill in rail:
			var def: Dictionary = DeepContent.skill(str(skill))
			var tag := DeepUi.hbox(flow, 4)
			DeepUi.icon(tag, GemIcons.emblem(str(skill)), DeepUi.glyph_px(14), DeepUi.color(str(def.get("color", ""))))
			DeepUi.label(tag, str(def.get("name", skill)), 13, DeepUi.PAPER)
	var seed: int = int(run.get("seed", 0))
	var seeded := _section("spark", "The seed")
	if seed == 0:
		DeepUi.label(seeded, "Not kept for this run.", 13, DeepUi.DIM)
		return
	var row := DeepUi.hbox(seeded, 10)
	var said := DeepUi.title(row, str(seed), 20, DeepUi.ACCENT_HI)
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var copy := DeepUi.icon_button(row, "copy", "Copy", func() -> void:
		DisplayServer.clipboard_set(str(seed))
		DeepAudio.play("ui_tap"), 13, DeepUi.PAPER)
	copy.tooltip_text = "Copies the seed, to share it or type it into Descend."
	if DeepUi.phone:
		copy.custom_minimum_size.y = DeepUi.pt(DeepUi.FINGER_LEAST)
	if daily:
		DeepUi.wrap(seeded, "The day's seam: everyone dug it that day. A seed dug again is an ordinary run.", 12, DeepUi.DIM)
	if dig.is_valid():
		_foot_act({"glyph": "descend", "label": "Dig this seed", "tip": "Opens Descend set to %s, this seed, as %s." % [DeepContent.mine_name(str(run.get("mine", ""))) if not daily else DeepContent.mine_name(DeepContent.starter_mine()),
			str(DeepContent.character(character_key).get("name", "you"))], "call": dig})

func _fill_gathering(title: String, text: String, glyph: String, stones: Array, dice: Array, captions: Array) -> void:
	_stage_hint.hide()
	var mark := DeepUi.center(_stage)
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	DeepUi.icon(mark, glyph, 160, DeepUi.INFO.lightened(0.2))
	_named(_head, title, DeepUi.INFO)
	DeepUi.wrap(_head, text, 14, DeepUi.MUTED).custom_minimum_size.x = 560
	var count: int = stones.size() + dice.size()
	var pages: int = maxi(1, int(ceil(float(count) / float(GATHERING_PAGE))))
	for page_index in range(pages):
		var page := _page("%d to %d" % [page_index * GATHERING_PAGE + 1, mini(count, (page_index + 1) * GATHERING_PAGE)] if pages > 1 else "", "gem" if not stones.is_empty() else "die")
		var from: int = page_index * GATHERING_PAGE
		var upto: int = mini(count, from + GATHERING_PAGE)
		if from < stones.size():
			_member_stones(page, stones.slice(from, mini(upto, stones.size())))
		if upto > stones.size():
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 10)
			flow.add_theme_constant_override("v_separation", 10)
			page.add_child(flow)
			for index in range(maxi(0, from - stones.size()), upto - stones.size()):
				var pair: Array = dice[index]
				var card := VBoxContainer.new()
				card.add_theme_constant_override("separation", 2)
				card.tooltip_text = str(captions[index]) if index < captions.size() else DeepDice.describe(pair[0])
				flow.add_child(card)
				card.add_child(Thumbs.DieThumb.new(pair[0], 72, int(pair[1])))
				var caption := DeepUi.label(card, str(captions[index]) if index < captions.size() else str(pair[0].get("shape", "")).to_lower(), 12, DeepUi.INFO, HORIZONTAL_ALIGNMENT_CENTER)
				caption.custom_minimum_size.x = 80
	if pages > 1:
		show_page("1 to %d" % GATHERING_PAGE)

func _frame_route(tone: Color, fanfare: Dictionary) -> void:
	## A mine's boss is dead (Inspector.conquest, ConquestSheet): the whole screen is the run's
	## route. The map down the left; on the right the title, a quiet line of what the kill opened,
	## the page of the mine chosen, a line of what is risked, and the two ways out of the hall.
	## On the phone the same halves inside its safe edges: the map and Return home on the left,
	## the page and Dig on the right.
	layer = 60
	var view: Dictionary = fanfare.get("view", {})
	var phone: bool = DeepUi.phone
	var root := Control.new()
	DeepUi.use_theme(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_dim = ColorRect.new()
	## All but black: at 0.93 the strip's right end showed under the title and the dock between
	## the map's plates (the UI audit, December 9, 2026, lane P's P-ag).
	_dim.color = Color(0.01, 0.015, 0.03, 0.97)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_holds_choice = true
	_dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and _panel != null and not DeepUi.headless():
			DeepUi.shake(_panel, 4.0, 0.2))
	root.add_child(_dim)
	_rays = Rays.new(tone)
	_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rays.modulate.a = 0.22
	root.add_child(_rays)
	var area: Vector2 = root.get_viewport_rect().size
	## In a window wider than 21:9 the two halves keep to the page in the middle (card E3,
	## December 6, 2026); the dim and the rays still cover the window.
	var page_x0: float = DeepUi.page_left(root)
	var left: float = page_x0 + (DeepUi.safe_left if phone else 16.0)
	var right_edge: float = page_x0 + DeepUi.page_size(root).x - (DeepUi.safe_right if phone else 16.0)
	var top: float = DeepUi.pt(5) if phone else 12.0
	var bottom: float = area.y - (DeepUi.safe_bottom + DeepUi.pt(2) if phone else 14.0)
	var screen := Control.new()
	screen.name = "RouteScreen"
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(screen)
	var actions: Array = fanfare.get("actions", [])
	var button_h: float = DeepUi.pt(46) if phone else 66.0
	var map_w: float = (right_edge - left) * 0.44 if phone else ConquestSheet.MAP_SIZE.x
	var gap: float = DeepUi.pt(12) if phone else 18.0
	var page_x: float = left + map_w + gap
	var page_w: float = right_edge - page_x
	## The left: (on the phone the title over) the map, and on the phone Return home under it.
	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", int(DeepUi.pt(4)) if phone else 0)
	left_col.position = Vector2(left, top)
	left_col.size = Vector2(map_w, bottom - top)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(left_col)
	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override("separation", int(DeepUi.pt(4)) if phone else 10)
	right_col.position = Vector2(page_x, top)
	right_col.size = Vector2(page_w, bottom - top)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(right_col)
	if phone:
		_title = ConquestSheet.title(left_col, view, int(DeepUi.pt(24))).get_child(0) as Label
	else:
		_title = ConquestSheet.title(right_col, view, 62).get_child(0) as Label
	## The boss's line and what the kill opened, quietly: beside it on the desk while both fit the
	## page's width, under it when they do not (the UI audit, December 9, 2026: a won run's
	## "The Rift is open · Hazard 1 is open · +250 gold ..." was cut short at the screen's edge).
	var opened: String = ConquestSheet.opened_line(view)
	var subtitle: String = str(fanfare.get("subtitle", ""))
	var stacked: bool = phone
	if not phone and not opened.is_empty():
		var face: Font = DeepUi.text_face(DeepUi.readable(17))
		var quiet_face: Font = DeepUi.text_face(DeepUi.readable(15))
		var wide: float = face.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(17)).x \
			+ 14.0 + quiet_face.get_string_size(opened, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(15)).x
		stacked = wide > page_w - 8.0
	var said: BoxContainer = VBoxContainer.new() if stacked else HBoxContainer.new()
	said.add_theme_constant_override("separation", 0 if stacked else 14)
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(said)
	var sub := DeepUi.label(said, subtitle, 12 if phone else 17, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_RIGHT if phone else HORIZONTAL_ALIGNMENT_LEFT)
	sub.name = "Subtitle"
	if not opened.is_empty():
		var quiet := DeepUi.label(said, opened, 11 if phone else 15, DeepUi.TRADE.lerp(DeepUi.PAPER, 0.25), HORIZONTAL_ALIGNMENT_RIGHT if phone else HORIZONTAL_ALIGNMENT_LEFT)
		quiet.name = "Opened"
		quiet.clip_text = true
		quiet.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		quiet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## The map's stage takes what the left column has left.
	_stage = Control.new()
	_stage.name = "RouteStage"
	_stage.mouse_filter = Control.MOUSE_FILTER_PASS
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var map_h: float = bottom - top
	if phone:
		var title_h: float = DeepUi.display_font().get_height(int(DeepUi.pt(24))) + DeepUi.pt(6)
		map_h = bottom - top - title_h - button_h - DeepUi.pt(16)
	_stage.custom_minimum_size = Vector2(map_w, map_h)
	left_col.add_child(_stage)
	## The page of the mine chosen.
	_panel = PanelContainer.new()
	_panel.name = "RoutePage"
	var style := DeepUi.poster_box(DeepUi.INK, DeepUi.family(DeepUi.ACCENT).shadow as Color, DeepUi.pt(3) if phone else 10.0, DeepUi.pt(4) if phone else 12.0, DeepUi.pt(9) if phone else 24.0)
	style.line = DeepUi.ACCENT_HI
	style.line_width = DeepUi.pt(1.5) if phone else 3.0
	style.dots = true
	style.dot_alpha = 0.25
	style.content_margin_top = DeepUi.pt(7) if phone else 20.0
	style.content_margin_bottom = DeepUi.pt(6) if phone else 16.0
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(_panel)
	_book = DeepUi.vbox(_panel, 0)
	_book.name = "ConquestPage"
	_book.custom_minimum_size.x = page_w - style.content_margin_left - style.content_margin_right
	## The line of what is risked, and of what the pick passes by.
	var notes := HBoxContainer.new()
	notes.add_theme_constant_override("separation", 16)
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(notes)
	_conquest_note = DeepUi.label(notes, "", 14, DeepUi.MUTED)
	_conquest_note.name = "PassedLine"
	_conquest_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_conquest_note.clip_text = true
	_conquest_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_conquest_note.visible = not phone
	var warn := DeepUi.hbox(notes, 6)
	warn.name = "Warning"
	DeepUi.icon(warn, "skull", DeepUi.glyph_px(11) if phone else 16.0, DeepUi.BAD).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var won: bool = bool(view.get("won", false))
	## A sealed Rift (a keystone short) is no way down to be warned about.
	warn.visible = not bool(view.get("sealed", false))
	DeepUi.label(warn, ("The run is won. Fall in the Rift and you lose the bag you carry." if won else "You carry your bag with you. Fall and risk losing everything."), 11 if phone else 15, DeepUi.BAD.lightened(0.2))
	if phone:
		warn.size_flags_horizontal = Control.SIZE_SHRINK_END
	## The two ways out: on the desk side by side under the page; on the phone Return home under
	## the map and Dig under the page.
	var footnote: String = str(fanfare.get("footnote", ""))
	if phone:
		if not footnote.is_empty():
			var note := DeepUi.label(left_col, footnote, 11, DeepUi.MUTED)
			note.clip_text = true
			note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			note.custom_minimum_size.x = map_w
			_stage.custom_minimum_size.y -= DeepUi.pt(16)
		for index in range(actions.size()):
			var holder: Control = left_col if index == 0 else right_col
			_action_button(holder, actions[index], 17)
	else:
		if not footnote.is_empty():
			var note := DeepUi.label(right_col, footnote, 14, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
			note.name = "Footnote"
		var foot := DeepUi.hbox(right_col, 18)
		foot.alignment = BoxContainer.ALIGNMENT_END
		for index in range(actions.size()):
			var go: Button = _action_button(foot, actions[index], 26)
			go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			go.size_flags_stretch_ratio = 0.75 if index == 0 else 1.25
	## In: the dimmer fades up, the screen pops, a burst of gold over the title.
	_dim.modulate.a = 0.0
	create_tween().tween_property(_dim, "modulate:a", 1.0, 0.18)
	DeepUi.pop_in(screen, 0.0, 0.94, 0.32)
	var burst := create_tween()
	burst.tween_interval(0.12)
	burst.tween_callback(func() -> void:
		if _title != null and is_instance_valid(_title):
			var at: Vector2 = _title.get_global_rect().get_center()
			DeepUi.burst(root, at, tone.lightened(0.3), 70, 480.0, 1.2, 8.0)
			DeepUi.pulse(_title, 1.15, 0.45))

func _action_button(parent: Node, action: Dictionary, size: int) -> Button:
	## One of a choice's buttons: closing the sheet, then doing what it says.
	var call: Callable = action.get("call", Callable())
	var chosen := func() -> void:
		_dismiss()
		if call.is_valid():
			call.call()
	## The Poster's big leaning button (go_button's look) in the action's own tone.
	var tone: Color = action.get("tone", DeepUi.GO)
	var height: float = DeepUi.pt(46) if DeepUi.phone else 66.0
	var styles: Dictionary = DeepUi._face_styles(tone, tone.lightened(0.14), DeepUi.family(tone).shadow, DeepUi.DEPTH, 12.0, DeepUi.gap_px(22), 0.0, DeepUi.LIFT)
	var go: Button = DeepUi._poster_button(parent, str(action.get("glyph", "check")), str(action.get("label", "")), chosen, size, DeepUi.display_font(), DeepUi.INK, DeepUi.INK, height, styles, true)
	if action.has("price"):
		DeepUi.priced(go, str(action.price), -1, str(action.get("price_glyph", "coin")))
	if action.has("name"):
		go.name = str(action.name)
	go.disabled = bool(action.get("disabled", false))
	if _close == null and not go.disabled:
		_close = go
	return go

func _fill_conquest(view: Dictionary) -> void:
	## The route down the left, the mine chosen on the page. A mine on offer pressed is picked;
	## one further down pointed at (or tapped) is read on the page until the pointer leaves it.
	var page: VBoxContainer = _book
	page.set_meta("view", view)
	ConquestSheet.map(_stage, view, _conquest_pick.bind(view, page), _conquest_read.bind(view, page))
	ConquestSheet.below(page, view)
	_conquest_dig(view)

func _conquest_pick(key: String, view: Dictionary, page: VBoxContainer) -> void:
	## Another mine on offer, picked: the map, the page, the note and the dig button follow.
	if _closing or (str(view.get("pick", "")) == key and str(view.get("read", "")).is_empty()):
		return
	view.pick = key
	view.read = ""
	ConquestSheet.map(_stage, view, _conquest_pick.bind(view, page), _conquest_read.bind(view, page))
	ConquestSheet.below(page, view)
	_conquest_dig(view)

func _conquest_read(key: String, view: Dictionary, page: VBoxContainer) -> void:
	## A mine further down, pointed at: read on the page (the pick stands, and Dig still names it).
	if _closing or str(view.get("read", "")) == key:
		return
	view.read = key
	ConquestSheet.below(page, view)

func _conquest_dig(view: Dictionary) -> void:
	var dig: Button = get_child(0).find_child("Dig", true, false) as Button if get_child_count() > 0 else null
	if dig != null:
		dig.text = ConquestSheet.dig_words(view)
	if _conquest_note != null and is_instance_valid(_conquest_note):
		_conquest_note.text = ConquestSheet.passed_line(view)

func conquest_choose(key: String) -> void:
	## A mine read from outside (a tunnel mouth in the hall pressed): the sheet turns to it.
	var page: VBoxContainer = find_child("ConquestPage", true, false) as VBoxContainer
	if page != null and _stage != null:
		var view: Variant = page.get_meta("view", null)
		if view is Dictionary:
			_conquest_pick(key, view, page)

func _fill_announcement(text: String, glyph: String, tone: Color) -> void:
	## A mark, not a thing: nothing to turn.
	_stage_hint.visible = false
	var mark := DeepUi.center(_stage)
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	DeepUi.icon(mark, glyph, 180, tone.lightened(0.25))
	DeepUi.wrap(_page("", ""), text, 18, DeepUi.PAPER).custom_minimum_size.x = 520

# --- light -------------------------------------------------------------------------------------

class Halo extends Control:
	## The pool of light the inspected thing stands in.
	var tone: Color
	var _clock: float = 0.0
	func _init(color: Color) -> void:
		tone = color
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		_clock += delta
		queue_redraw()
	func _draw() -> void:
		var glow: Texture2D = DeepUi.glow_texture()
		var centre := size * 0.5
		var pulse: float = 1.0 + 0.05 * sin(_clock * 1.8)
		var reach := size * 1.05 * pulse
		draw_texture_rect(glow, Rect2(centre - reach * 0.5, reach), false, Color(tone, 0.28))
		var floor_glow := Vector2(size.x * 0.8, size.y * 0.18)
		draw_texture_rect(glow, Rect2(Vector2(centre.x, size.y * 0.86) - floor_glow * 0.5, floor_glow), false, Color(tone, 0.4))
		for i in range(10):
			var t: float = fmod(_clock * 0.18 + float(i) / 10.0, 1.0)
			var x: float = centre.x + sin(float(i) * 2.1 + _clock * 0.4) * size.x * 0.3 * t
			draw_circle(Vector2(x, size.y * 0.86 - t * size.y * 0.8), 1.8, Color(tone.lightened(0.5), 0.8 * (1.0 - t)))

class Rays extends Control:
	## God rays wheeling behind a won thing, from where it stands: `offset` from the middle.
	var tone: Color
	var offset := Vector2(-250, -20)
	var _clock: float = 0.0
	func _init(color: Color) -> void:
		tone = color
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		_clock += delta
		queue_redraw()
	func _draw() -> void:
		var centre := size * 0.5 + offset
		var reach: float = size.length()
		var count := 14
		for i in range(count):
			var angle: float = _clock * 0.12 + TAU * float(i) / float(count)
			var width: float = 0.08 + 0.03 * sin(_clock * 1.3 + float(i))
			var a := centre + Vector2.from_angle(angle - width) * reach
			var b := centre + Vector2.from_angle(angle + width) * reach
			draw_colored_polygon(PackedVector2Array([centre, a, b]), Color(tone, 0.06))
		var glow: Texture2D = DeepUi.glow_texture()
		var core := Vector2(700, 700) * (1.0 + 0.06 * sin(_clock * 2.0))
		draw_texture_rect(glow, Rect2(centre - core * 0.5, core), false, Color(tone, 0.25))
