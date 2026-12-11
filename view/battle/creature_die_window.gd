extends Control
## Right-click on a creature (the plates rethink, the owner's rounds four, five and eleven):
## the room dims and a window opens with its die, large enough to turn over by hand, standing
## vertically centred beside the list of what each of its faces does. Pointing at a row turns
## that face to the front. A creature with several dice has a button a die under it. Esc, or
## a click outside the window, closes it; its foot opens the creature's Bestiary page.

const DiceView = preload("res://view/dice/dice_view.gd")
const Look = preload("res://view/battle/creature_look.gd")
const Tag = preload("res://view/battle/creature_tag.gd")
const Inspector = preload("res://view/inspect/inspector.gd")
const Sheet = preload("res://view/inspect/creature_ledger.gd")

signal closed

const WIDTH: float = 820.0
const DIE_EDGE: float = 260.0
const PICTURE: float = 1.35
const TOP: float = 80.0
## How wide the rows' words run: the window's inside less the die's column and the gap.
const ROWS_W: float = WIDTH - 48.0 - 300.0 - 20.0
## The Facet look (the owner's boards): a slate window leaning as a plate leans, a bar of the
## colour of a foe along its top and a hard shadow under it; whose die it is in small capitals
## of that colour, the title in the display face over a shadow of it, the moves as ink rows
## with a bar of their kind's colour (`Sheet.facet_row`).
const FOE := Color("ff7a6b")

var foe: Dictionary = {}
var battle: Dictionary = {}
var die_index: int = 0
var _window: PanelContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _view: DiceView
var _tabs: HBoxContainer
var _list: VBoxContainer
var _cap: Label
var _closing: bool = false

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	## Over everything a resolving turn throws up in the room (words at 50, sparks and pills at
	## 60, counts at 45, the riders at 30), so they go under its dim: at 20 a Birthstone's count,
	## "Resonance ×3" and the count's sparks drew inside its frame (playtest, November 20, 2026).
	z_index = 80
	var dim := ColorRect.new()
	dim.color = Color(0.016, 0.024, 0.047, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_window = PanelContainer.new()
	_window.mouse_filter = Control.MOUSE_FILTER_STOP
	## The Poster plate (lane foes, November 27, 2026): ink, leaning ends, a hard shadow of the
	## foe's coral in shade, a bar of coral along its top.
	var style: StyleBox = DeepUi.plate_style("coral", 20.0, 12.0)
	style.set("top", DeepUi.CORAL)
	style.set("top_width", 6.0)
	style.content_margin_top = 24
	style.content_margin_bottom = 20
	style.content_margin_left = 24
	style.content_margin_right = 24
	_window.add_theme_stylebox_override("panel", style)
	_window.custom_minimum_size.x = WIDTH
	add_child(_window)
	var columns := DeepUi.hbox(_window, 20)
	columns.mouse_filter = Control.MOUSE_FILTER_PASS
	_left = DeepUi.vbox(columns, 8)
	_left.custom_minimum_size.x = 300
	_left.alignment = BoxContainer.ALIGNMENT_CENTER
	_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_left.mouse_filter = Control.MOUSE_FILTER_PASS
	## The solid is drawn with room round it, so its picture is larger than its place for the
	## die itself to fill the place.
	var stand := Control.new()
	stand.custom_minimum_size = Vector2(DIE_EDGE, DIE_EDGE)
	stand.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stand.mouse_filter = Control.MOUSE_FILTER_PASS
	_left.add_child(stand)
	_view = DiceView.new()
	var drawn: float = roundf(DIE_EDGE * PICTURE)
	_view.custom_minimum_size = Vector2(drawn, drawn)
	_view.size = _view.custom_minimum_size
	_view.position = Vector2.ONE * (DIE_EDGE - drawn) * 0.5
	_view.interactive = true
	_view.tilt = true
	stand.add_child(_view)
	var drag := DeepUi.label(_left, "DRAG TO TURN IT OVER", 10, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	drag.add_theme_font_override("font", DeepUi.bold_font())
	_tabs = DeepUi.hbox(_left, 6)
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.mouse_filter = Control.MOUSE_FILTER_PASS
	_right = DeepUi.vbox(columns, 5)
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_right.mouse_filter = Control.MOUSE_FILTER_PASS
	var top_row := DeepUi.hbox(_right, 8)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap = DeepUi.label(top_row, "", 11, Color("ff9c90"))
	_cap.add_theme_font_override("font", DeepUi.caps_font())
	_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## A phone has no Escape: "Esc · tap outside to close" there named a key it does not have
	## (November 20, 2026).
	var close := DeepUi.label(top_row, "Tap outside to close" if DeepUi.phone else "Esc · click outside to close", 11, DeepUi.MUTED)
	close.add_theme_font_override("font", DeepUi.bold_font())
	var title := DeepUi.facet_name(_right, "What each face does", 20, DeepUi.PAPER, FOE)
	title.text = "WHAT EACH FACE DOES"
	_list = DeepUi.vbox(_right, 0)
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	## The way to its Bestiary page, drawn as a key with the Bestiary's book on it: a flat line of
	## grey words read as a caption, and stood 21 points tall on the phone (playtest, November 20,
	## 2026). The kit holds it to a finger's least there.
	var foot := DeepUi.quiet_button(_right, "book", "Open its Bestiary page", _bestiary, false, 14)
	foot.focus_mode = Control.FOCUS_NONE
	foot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	resized.connect(_place)
	_window.resized.connect(_place)

func open(unit: Dictionary, fight: Dictionary, index: int = 0) -> void:
	foe = unit
	battle = fight
	die_index = clampi(index, 0, maxi(0, Look.face_dice(foe).size() - 1))
	_build()
	if not DeepUi.headless() and is_inside_tree():
		DeepAudio.play("ui_open", {"volume": 0.55})
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)

func _build() -> void:
	var dice: Array = Look.face_dice(foe)
	if dice.is_empty():
		return
	var entry: Dictionary = dice[die_index]
	var die: Dictionary = entry.die
	var label: String = str(die.get("label", ""))
	_cap.text = ("%s's %s · %s · %d faces" % [str(foe.get("name", "")), label if not label.is_empty() else "die", str(die.get("shape", "D6")).to_lower(), die.get("faces", []).size()]).to_upper()
	_view.configure(die, Tag.rest_roll(die), false, false, DeepUi.ACCENT)
	_view.enable_interaction()
	DeepUi.clear(_tabs)
	_tabs.visible = dice.size() > 1
	if dice.size() > 1:
		for at in range(dice.size()):
			var other: Dictionary = dice[at].die
			var named: String = str(other.get("label", ""))
			var words: String = ("%s %s" % [named, str(other.get("shape", "D6")).to_lower()]).strip_edges() if not named.is_empty() else "die %d · %s" % [at + 1, str(other.get("shape", "D6")).to_lower()]
			## The kit's tab: slate at rest, paper for the die being read.
			var button := DeepUi.tab_button(_tabs, "die", words, at == die_index, _pick_die.bind(at), 13)
			button.focus_mode = Control.FOCUS_NONE
	DeepUi.clear(_list)
	for move_entry in entry.moves:
		var move: Dictionary = Look.move_of(foe, str(move_entry.move))
		if move.is_empty():
			move = {"name": str(move_entry.move), "mark": str(move_entry.mark), "kind": str(move_entry.kind)}
		## The Poster ledger's row (`Look.poster_row`): its faces as small faces of the die.
		var row: Control = Look.poster_row(_list, foe, move, int(move_entry.count), "", false, false, ROWS_W)
		## Pointing at a row turns its face to the front.
		var face: int = _first_face(die, str(move_entry.move))
		row.mouse_entered.connect(func() -> void: _view.focus_face(face))
	## What its faces make together, when this die has a part in it; what the fight calls it to
	## do (as it comes up, as it dies) and what waits for a face; and what it always is.
	for move in Look.matches(foe):
		var faces: Array = Look.match_faces(move)
		if entry.moves.any(func(m: Dictionary) -> bool: return faces.has(str(m.move))):
			Look.poster_row(_list, foe, move, 0, Look.match_note(move), false, false, ROWS_W)
	for extra in Look.extras(foe):
		Look.poster_row(_list, foe, extra.move, 0, str(extra.note), false, false, ROWS_W)
	var traits: Array = Look.traits(foe)
	if not traits.is_empty():
		DeepUi.rule(_list, DeepUi.SLATE_HI).custom_minimum_size.y = 1
		for chip in traits:
			Look.trait_row(_list, foe, chip, false, ROWS_W)
	_place.call_deferred()

func _pick_die(at: int) -> void:
	die_index = at
	_build()

static func _first_face(die: Dictionary, move_name: String) -> int:
	var faces: Array = die.get("faces", [])
	for at in range(faces.size()):
		if faces[at] is Dictionary and str(faces[at].get("move", "")) == move_name:
			return at
	return 0

## What it keeps clear of, in its own space: the ledger, which reads the same moves (UI audit,
## December 9, 2026, P-m: the window's right end stood over the ledger's left edge).
var keep_clear: Rect2 = Rect2()

func _place() -> void:
	## Centred across the room, near its top; in the room the ledger leaves, where it has one
	## and the middle would stand over it.
	_window.reset_size()
	var x: float = roundf((size.x - _window.size.x) * 0.5)
	if keep_clear.size.x > 0.0 and keep_clear.intersects(Rect2(Vector2(x, 0.0), Vector2(_window.size.x, size.y))):
		var gap: float = DeepUi.pt(8) if DeepUi.phone else 16.0
		var lo: float = (DeepUi.safe_left if DeepUi.phone else 0.0) + gap
		var hi: float = size.x - (DeepUi.safe_right if DeepUi.phone else 0.0) - gap
		var left_room: float = keep_clear.position.x - gap - lo
		var right_room: float = hi - keep_clear.end.x - gap
		if right_room >= _window.size.x and right_room >= left_room:
			x = roundf(keep_clear.end.x + gap + (right_room - _window.size.x) * 0.5)
		elif left_room >= _window.size.x:
			x = roundf(lo + (left_room - _window.size.x) * 0.5)
	_window.position = Vector2(x, minf(TOP, maxf(8.0, (size.y - _window.size.y) * 0.5)))

func _process(_delta: float) -> void:
	## Rich text stands its row tall until it has its width: the window shrinks back once the
	## words are laid out.
	if _window.size.y > _window.get_combined_minimum_size().y + 0.5:
		_place()

func _gui_input(event: InputEvent) -> void:
	## A click outside the window closes it.
	if event is InputEventMouseButton and event.pressed and not _window.get_global_rect().has_point(event.global_position):
		close()
		accept_event()

func _input(event: InputEvent) -> void:
	## While it is up, Esc is its own.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	if DeepUi.headless() or not is_inside_tree():
		queue_free()
		return
	var out := create_tween()
	out.tween_property(self, "modulate:a", 0.0, 0.12)
	out.tween_callback(queue_free)

func _bestiary() -> void:
	var looked: Dictionary = foe
	var fight: Dictionary = battle
	close()
	Inspector.creature(looked, fight)

func rows() -> int:
	return _list.get_child_count()

func die_view() -> DiceView:
	return _view
