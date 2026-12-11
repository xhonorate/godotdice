extends Control
## The bench: everything a player carries, laid out to be rearranged (the owner's Poster bag,
## QF-Bag, November 27, 2026). On the desk it is a drawer over the right of the dimmed room,
## from under the strip to the foot of the screen, its gold edge leaning at its left; on the
## phone a sheet inside the screen's safe edges. Two tabs: the gems (the rail on top as the
## fight's socket cards, the haul under it as tiles, the stone pressed read on its own card at
## the right, with Set, Sell and Look) and the dice.
##
## A stone is moved two ways, and both always work: dragged onto a socket (or a set stone into
## the haul), or pressed and then a socket pressed. While a stone is held, pointed at or picked,
## every socket card answers it the way the dock's cards speak: Lit (it rings there), Unlit (it
## fires there but rings nothing), Rides (a Void gem rides beside the gem set there), or
## drained and dark (it will not take it; the stone's card says why). A Void gem takes no
## socket: dropped on one it rides it, in a line of discs under the card, and fires right after
## that gem; dropped on another rider it goes into the line ahead of that one. The bench opens
## from the strip at any time; while a fight is on (or the player is down, or a twin waits to be
## settled) it only shows, and nothing moves. It never scrolls: a haul too big for the tray is
## turned a page at a time (the pager, or Page Up and Page Down).

const StoneCard = preload("res://view/gems/stone_card.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const BattleScreen = preload("res://view/battle/battle_screen.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const Plates = preload("res://view/ui/plates.gd")
const Inspector = preload("res://view/inspect/inspector.gd")
const Tips = preload("res://view/ui/tips.gd")
const DockLook = preload("res://view/battle/dock_look.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const StoneBrowser = preload("res://view/home/stone_browser.gd")

signal command(cmd: Dictionary)
signal closed

## The haul's first guess at a page, before the tray is measured (`_fit_haul_page`), and the
## gap between its tiles (one gap both ways, so a page always fills its tray evenly).
const HAUL_PAGE: int = 10
const HAUL_GAP: int = 12
## The drawer on the desk's 1600 x 900 canvas (QF-Bag): its left edge and its top (under the
## strip), the reading pane's width and the gap to it, the room kept inside the drawer past its
## gold edge and at its right, a rail slot's width, a socket card's height and a haul tile.
const DRAWER_LEFT: float = 344.0
const DRAWER_TOP: float = 80.0
const PANE: float = 344.0
const PANE_GAP: int = 22
const PAD_LEFT: int = 58
const PAD_RIGHT: int = 28
const SLOT: float = 97.0
const CARD_TALL: float = 164.0
const TILE := Vector2(148, 128)
## How far the drawer's gold edge leans over its height, and how wide it is.
const EDGE_LEAN: float = 33.0
const EDGE: float = 8.0
## Words set upright on the sheet, a step brighter than a muted label.
const WORDS := Color("c9d3ea")
## A Void gem riding a socket, under the socket's card.
const RIDER: float = 22.0

var local_id: String = ""
var run: Dictionary = {}
var tab: String = "gems"
## The id of the stone or die picked (read on the pane; pressed again, put down).
var _pick: String = ""
## The stone the pointer is on, and the one being dragged: the sockets answer whichever is
## held first (the drag, then the pointer, then the pick).
var _hover: String = ""
var _drag_id: String = ""
## The drawer, its drawn back, and the page inside it.
var _panel: PanelContainer
var _back: Control
var _content: VBoxContainer
var _head: HBoxContainer
var _pad: MarginContainer
var _dim: ColorRect
## Every drop target on the page, so a drag can light the ones that would take it.
var _targets: Array = []
## The rail's slots as drawn: {index, card, label, birth}, for the answers.
var _slots: Array = []
var _haul_page: int = 0
## How many tiles a page of the haul holds: as many as the tray has room for, measured once it
## is laid out (`_fit_haul_page`).
var _per_page: int = HAUL_PAGE
var _fit_token: int = 0
var _fit_seen: String = ""
var _fit_tries: int = 0
## What the haul shows: appraised stones and raw ones by default, Geodes when asked (the bag's
## three switches); its sort (the stone browser's, kept here: `browse`, `_pages`).
var show_appraised: bool = true
var show_raw: bool = true
var show_geodes: bool = false
var browse: Dictionary = {}
var _pages: Dictionary = {}
## One part of the haul shown alone ("gems" is the switches at rest: appraised and raw), for
## whoever asks for a part by name (the fit tests).
var _haul_tab: String = "gems":
	set(value):
		_haul_tab = value
		show_appraised = value == "gems"
		show_raw = value in ["gems", "raw"]
		show_geodes = value == "geodes"
## What the page was last drawn from (`_shown_key`).
var _key: String = ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 15
	visible = false
	StoneBrowser.settings(self, "bench")
	## The room and the dock dimmed under the drawer; a click on them puts the bench away.
	_dim = ColorRect.new()
	_dim.color = Color(DeepUi.INK, 0.72)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(_dim)
	## Past 21:9 the dim reaches the room under the sides too (card E3, December 6, 2026).
	DeepUi.bleed(_dim)
	_panel = PanelContainer.new()
	_panel.name = "Drawer"
	_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_back = DrawerBack.new()
	_panel.add_child(_back)
	var frame := DeepUi.vbox(_panel, 0)
	var top := MarginContainer.new()
	top.name = "Top"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(top)
	_head = DeepUi.hbox(top, 14)
	_pad = MarginContainer.new()
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_pad)
	_content = DeepUi.vbox(_pad, 10)

func is_open() -> bool:
	return visible

func open(state: Dictionary, which: String = "", pick: String = "") -> void:
	## `pick`: a stone to open with picked (a Void rider tapped in the dock's popout, on the
	## phone, comes here to be moved by taps).
	run = state
	if not which.is_empty():
		tab = which
	if not pick.is_empty():
		_pick = pick
	var was_open: bool = visible
	if not was_open:
		## Open on what the haul holds: an early run often carries only raw stones, and a haul of
		## nothing but Geodes shows them.
		var everything: Array = me().get("haul", [])
		if not everything.is_empty() and everything.all(func(s: Dictionary) -> bool: return DeepStone.is_geode(s)):
			show_geodes = true
	visible = true
	_render()
	if not was_open:
		DeepAudio.play("ui_open")
		if not DeepUi.headless():
			if DeepUi.phone:
				DeepUi.pop_in(_panel, 0.0, 0.97, 0.2)
			else:
				## Slides in from the right, the way a drawer comes out.
				var goal: float = _panel.position.x
				_panel.position.x = goal + 60.0
				_panel.modulate.a = 0.0
				var slide := _panel.create_tween().set_parallel(true)
				slide.tween_property(_panel, "position:x", goal, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				slide.tween_property(_panel, "modulate:a", 1.0, 0.16)

func refresh(state: Dictionary) -> void:
	## Rebuilt only when something it shows has changed: a fight sends a state with every step
	## it plays, and an ally's vote another, and each would pull a drag out from under the pointer.
	run = state
	if visible and _shown_key() != _key:
		_render()

func _shown_key() -> String:
	## Everything the page draws, as one string (the same marks the run dock keys on).
	var unit: Dictionary = me()
	var ids: Array = []
	for stone in unit.get("rail", []):
		ids.append(DeepUi.stone_marks(stone) + ("v" if bool(stone.get("voided", false)) else "") if stone is Dictionary else "-")
	for line in unit.get("riders", []):
		ids.append("|")
		for rider in line:
			ids.append(DeepUi.stone_marks(rider) + ("v" if bool(rider.get("voided", false)) else ""))
	for group in ["dice", "haul"]:
		ids.append("|")
		for item in unit.get(group, []):
			ids.append(DeepUi.stone_marks(item) + ("v" if bool(item.get("voided", false)) else ""))
	var room: Vector2 = DeepUi.page_size(self) if is_inside_tree() else Vector2(1280, 720)
	return "%s#%s#%s#%s#%s#%s|%s|%s#%s#%d#%s#%s#%s#%s#%d" % [",".join(ids), str(unit.get("sockets", [])), str(unit.get("character", "")), tab, _pick, str(show_appraised), str(show_raw), str(show_geodes),
		str(StoneBrowser.settings(self, "bench").sort), _haul_page, str(editable()), str(unit.is_empty()), str(room), str(DeepDescent.at_stall(run)), int(unit.get("ore", 0))]

func close() -> void:
	if not visible:
		return
	visible = false
	_pick = ""
	_hover = ""
	DeepAudio.play("ui_back")
	closed.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	## Esc closes the close look first, if one is open over the bench, and the bench after; Page
	## Up and Page Down turn the haul's pages.
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE and not Inspector.is_open():
		close()
		get_viewport().set_input_as_handled()
	elif event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN] and tab == "gems":
		var pages: int = DeepUi.pages(_shown_haul(me()).size(), _per_page)
		var to: int = clampi(_haul_page + (1 if event.keycode == KEY_PAGEDOWN else -1), 0, pages - 1)
		if to != _haul_page:
			_haul_page = to
			DeepAudio.play("ui_tap", {"volume": 0.6})
			_render()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	## While something is being dragged, the sockets answer it and the places it could go are lit.
	if not visible:
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		var data: Variant = get_viewport().gui_get_drag_data()
		_drag_id = str(data.get("stone_id", "")) if data is Dictionary and str(data.get("kind", "")) == "stone" else ""
		for target in _targets:
			if not is_instance_valid(target.node) or target.get("card") != null:
				continue
			var takes: bool = data is Dictionary and bool(target.accepts.call(data))
			target.node.modulate = Color(1.15, 1.12, 1.0) if takes else Color(1, 1, 1, 0.5)
		_answer()
	elif what == NOTIFICATION_DRAG_END:
		_drag_id = ""
		for target in _targets:
			if is_instance_valid(target.node):
				target.node.modulate = Color.WHITE
		_answer()

func me() -> Dictionary:
	return DeepDescent.player(run, local_id)

func editable() -> bool:
	var unit: Dictionary = me()
	return DeepDescent.bench_open(run) and not bool(unit.get("downed", false)) and unit.get("twin", {}).is_empty()

func _readonly_words() -> String:
	## Why nothing moves, said where the help line stands.
	var unit: Dictionary = me()
	if bool(unit.get("downed", false)):
		return "You are down. You can look, but nothing moves until you are back on your feet."
	if not unit.get("twin", {}).is_empty():
		return "You carry two of one gem: keep one of the two first. Until then nothing here moves."
	return "A fight is on. You can look, but nothing moves until it is over."

# --- the page ----------------------------------------------------------------------------------

func _render() -> void:
	_key = _shown_key()
	DeepUi.clear(_content)
	DeepUi.clear(_head)
	_targets = []
	_slots = []
	var unit: Dictionary = me()
	var room: Vector2 = DeepUi.page_size(self) if is_inside_tree() else Vector2(1600, 900)
	var top := _head.get_parent() as MarginContainer
	var phone: bool = DeepUi.phone
	if phone:
		## The phone's bench: the whole screen inside its safe edges.
		var edge: float = DeepUi.safe_bottom + DeepUi.pt(4)
		_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_panel.offset_left = DeepUi.safe_left
		_panel.offset_right = -DeepUi.safe_right
		_panel.offset_top = DeepUi.pt(4)
		_panel.offset_bottom = -edge
		_content.add_theme_constant_override("separation", int(DeepUi.pt(4)))
		_pad.add_theme_constant_override("margin_left", int(DeepUi.pt(12)))
		_pad.add_theme_constant_override("margin_right", int(DeepUi.pt(8)))
		_pad.add_theme_constant_override("margin_top", int(DeepUi.pt(3)))
		_pad.add_theme_constant_override("margin_bottom", int(DeepUi.pt(5)))
		top.add_theme_constant_override("margin_left", int(DeepUi.pt(12)))
		top.add_theme_constant_override("margin_right", int(DeepUi.pt(6)))
		top.add_theme_constant_override("margin_top", int(DeepUi.pt(4)))
		top.add_theme_constant_override("margin_bottom", 0)
		_head.add_theme_constant_override("separation", int(DeepUi.pt(6)))
	else:
		## From under the strip to the foot of the screen, over the right of the room.
		_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		_panel.offset_left = - (room.x - DRAWER_LEFT)
		_panel.offset_right = 0.0
		_panel.offset_top = DRAWER_TOP
		_panel.offset_bottom = 0.0
		_pad.add_theme_constant_override("margin_left", PAD_LEFT)
		_pad.add_theme_constant_override("margin_right", PAD_RIGHT)
		_pad.add_theme_constant_override("margin_top", 6)
		_pad.add_theme_constant_override("margin_bottom", 18)
		top.add_theme_constant_override("margin_left", PAD_LEFT - 2)
		top.add_theme_constant_override("margin_right", PAD_RIGHT)
		top.add_theme_constant_override("margin_top", 18)
		top.add_theme_constant_override("margin_bottom", 0)
		_head.add_theme_constant_override("separation", 14)
	_back.queue_redraw()
	_build_head(unit)
	var columns := DeepUi.hbox(_content, PANE_GAP)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := DeepUi.vbox(columns, int(DeepUi.pt(4)) if phone else 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## What the page is for, over the page itself (on the phone only when nothing moves).
	var note: String = ""
	if not editable():
		note = _readonly_words()
	elif tab == "gems":
		note = "Drag a stone onto a socket to set it, or drag a set stone into the haul to take it out. A Void gem dropped on a socket rides it and fires right after its gem. Click a stone to look at it, then a socket to set it there."
	else:
		note = "Drag a die onto another slot to change their places. A smithy or a carver reworks a die, and a merchant may trade one of theirs for one of yours. Click a die to look at it."
	if not phone or not editable():
		var line := DeepUi.wrap(left, DeepUi.touch_words(note), 13 if phone else 15, WORDS if editable() else DeepUi.DANGER, HORIZONTAL_ALIGNMENT_LEFT)
		line.name = "Help"
		line.custom_minimum_size.x = 200
	if unit.is_empty():
		DeepUi.label(left, "Nothing to show.", 14, DeepUi.DIM)
		return
	if tab == "dice":
		_dice_tab(left, unit)
	else:
		_gems_tab(left, unit)
	if not phone:
		var side := DeepUi.vbox(columns, 0)
		side.name = "Lamp"
		side.custom_minimum_size.x = PANE
		side.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_lamp(side, unit)
	_answer()

func _build_head(unit: Dictionary) -> void:
	## The bench's mark on a gold diamond, its name large and leaning, the two tabs, and Close.
	var phone: bool = DeepUi.phone
	var badge := Diamond.new(DeepUi.pt(26) if phone else 46.0, "bag")
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_head.add_child(badge)
	var said := _display(_head, "The bench", 26 if phone else 52, DeepUi.PAPER, DeepUi.INK_DEEP)
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.gap(_head, DeepUi.pt(4) if phone else 12.0)
	var gems := DeepUi.tab_button(_head, "gem", "Gems", tab == "gems", func() -> void:
		tab = "gems"
		_pick = ""
		_render(), 15, unit.get("haul", []).size())
	gems.name = "GemsTab"
	var dice := DeepUi.tab_button(_head, "die", "Dice", tab == "dice", func() -> void:
		tab = "dice"
		_pick = ""
		_render(), 15)
	dice.name = "DiceTab"
	## The tabs, the sorts and Close say what they do: no plate on them (the owner, December 10,
	## 2026, review I-P2 B); Close wears its key, Esc, on its face.
	for b in [gems, dice]:
		(b as Button).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not phone:
			(b as Button).custom_minimum_size.y = 46
	DeepUi.spacer(_head)
	if phone:
		## What a tap does next, while a stone is picked (the desk's long line is gone).
		var hint: String = _phone_hint(unit)
		if not hint.is_empty():
			var said_hint := DeepUi.label(_head, hint, 12, DeepUi.GOLD_HI)
			said_hint.add_theme_font_override("font", DeepUi.bold_font())
			said_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var shut := DeepUi.quiet_button(_head, "cross_out", "Close", close, false, 15)
	shut.name = "Close"
	shut.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.voice(shut, "ui_back")
	if phone:
		shut.custom_minimum_size = Vector2(DeepUi.pt(80), DeepUi.pt(DeepUi.FINGER_LEAST + 2))
	else:
		## The key that does the same, on a chip at its right end (the words step left for it).
		var key := Label.new()
		key.text = "Esc"
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.set_text_size(key, 12)
		key.add_theme_font_override("font", DeepUi.bold_font())
		key.add_theme_color_override("font_color", DeepUi.INK)
		var chip := DeepUi.poster_box(DeepUi.PAPER, Color(0, 0, 0, 0), 0.0, 0.0, 0.0)
		chip.content_margin_left = 6
		chip.content_margin_right = 6
		key.add_theme_stylebox_override("normal", chip)
		shut.add_child(key)
		var chip_w: float = key.get_combined_minimum_size().x
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var worn: StyleBox = shut.get_theme_stylebox(state)
			if worn != null:
				var room_for := worn.duplicate() as StyleBox
				room_for.content_margin_right += chip_w + 12.0
				shut.add_theme_stylebox_override(state, room_for)
		shut.custom_minimum_size = Vector2(0, 46)
		key.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)
		key.offset_left -= 12.0
		key.offset_right -= 12.0

func _phone_hint(unit: Dictionary) -> String:
	## The phone's word on the next tap, while a stone is picked.
	if _pick.is_empty() or tab != "gems" or not editable():
		return ""
	if _loose(unit, _pick):
		return "Tap a lit socket to set it"
	if not DeepStone.rider_place(unit, _pick).is_empty():
		return "Tap a socket or a rider to move it, the haul to take it out"
	for stone in unit.get("rail", []):
		if stone is Dictionary and str(stone.id) == _pick and not DeepStone.is_locked(stone):
			return "Tap the haul to take it out"
	return ""

func _rider_moving(unit: Dictionary, socket: int) -> bool:
	## The stone picked is a Void gem riding some other socket, free to move to this one.
	var place: Dictionary = DeepStone.rider_place(unit, _pick)
	return not place.is_empty() and int(place.socket) != socket and not DeepStone.is_locked(DeepOddities.find_stone(unit, _pick))

func _loose(unit: Dictionary, id: String) -> bool:
	## In the haul, appraised: neither set nor riding a socket.
	return unit.get("haul", []).any(func(s: Dictionary) -> bool: return str(s.get("id", "")) == id and bool(s.get("appraised", false)) and not DeepStone.is_geode(s))

func _set_index(unit: Dictionary, id: String) -> int:
	## The socket a stone is set in, or -1.
	var rail: Array = unit.get("rail", [])
	for index in range(rail.size()):
		if rail[index] is Dictionary and str(rail[index].id) == id:
			return index
	return -1

func _display(parent: Node, text: String, size: int, color: Color, shade: Color) -> Label:
	## A name in the display face, leaning over a hard shadow, as written (not capitals).
	var l := DeepUi.label(parent, text, size, color)
	l.add_theme_font_override("font", DeepUi.display_font())
	return DeepUi.name_look(l, size, shade)

# --- the answers ------------------------------------------------------------------------------

func _held() -> Dictionary:
	## The stone the sockets answer: the one dragged, else the one pointed at, else the one picked.
	var unit: Dictionary = me()
	for id in [_drag_id, _hover, _pick]:
		if not str(id).is_empty():
			var found: Dictionary = DeepOddities.find_stone(unit, str(id))
			if not found.is_empty():
				return found
			for stone in unit.get("haul", []):
				if str(stone.get("id", "")) == str(id):
					return stone
	return {}

func answer_for(unit: Dictionary, stone: Dictionary, index: int) -> String:
	## What a socket says to a stone: "lit", "unlit", "rides", "here" (it is set here) or "no".
	if stone.is_empty():
		return ""
	var id: String = str(stone.get("id", ""))
	if _set_index(unit, id) == index:
		return "here"
	var place: Dictionary = DeepStone.rider_place(unit, id)
	if not place.is_empty() and int(place.socket) == index:
		return "here"
	if not editable() or DeepStone.is_geode(stone):
		return "no"
	if not DeepDescent.socket_refusal(unit, stone, index).is_empty():
		return "no"
	if DeepStone.is_slotless(stone):
		return "rides"
	var sockets: Array = unit.get("sockets", [])
	var color: String = str(sockets[index]) if index < sockets.size() else DeepContent.SOCKET_RAINBOW
	return "lit" if DeepStone.shows(stone, color) else "unlit"

func _answer() -> void:
	## Every socket card answers the stone held (or rests when none is).
	var unit: Dictionary = me()
	var stone: Dictionary = _held() if tab == "gems" else {}
	for slot in _slots:
		var card: SocketCard = slot.card
		if not is_instance_valid(card):
			continue
		var said: String = "" if stone.is_empty() else ("no" if bool(slot.birth) else answer_for(unit, stone, int(slot.index)))
		card.set_answer(said)
		var label: Label = slot.label
		if is_instance_valid(label):
			label.add_theme_color_override("font_color", {"lit": DeepUi.GO_HI, "rides": DockLook.VOID_HI, "here": DeepUi.GOLD_HI, "no": Color(DeepUi.DIM, 0.45)}.get(said, DeepUi.PAPER if not bool(slot.birth) else DeepUi.DIM))

# --- gems --------------------------------------------------------------------------------------

func _gems_tab(parent: VBoxContainer, unit: Dictionary) -> void:
	var phone: bool = DeepUi.phone
	if not phone:
		DeepUi.small_label(parent, "Your rail", DeepUi.DIM, DeepUi.GOLD)
	var rail_row := DeepUi.hbox(parent, int(DeepUi.pt(3)) if phone else 6)
	rail_row.name = "Rail"
	var count: int = unit.get("rail", []).size() + 1
	## As wide as the left column lets each slot be, never past the mockup's.
	var room: Vector2 = DeepUi.page_size(self) if is_inside_tree() else Vector2(1600, 900)
	var wide: float = (room.x - DRAWER_LEFT) - PAD_LEFT - PAD_RIGHT - PANE - PANE_GAP
	var slot_w: float = DeepUi.pt(66) if phone else minf(SLOT, floor((wide - float(count - 1) * 6.0) / float(count)))
	if phone:
		var phone_wide: float = room.x - DeepUi.safe_left - DeepUi.safe_right - DeepUi.pt(20)
		slot_w = minf(DeepUi.pt(70), floor((phone_wide - float(count - 1) * DeepUi.pt(3)) / float(count)))
	for index in range(unit.get("rail", []).size()):
		_socket_card(rail_row, unit, index, slot_w)
	_birth_card(rail_row, unit, slot_w)
	var everything: Array = unit.get("haul", [])
	var haul: Array = _shown_haul(unit)
	## The haul's name, and its pager at the right of that line when it runs past a page.
	var haul_head := DeepUi.hbox(parent, 10)
	haul_head.name = "HaulHead"
	if not phone:
		DeepUi.small_label(haul_head, "Your haul (%d)" % everything.size(), DeepUi.DIM, DeepUi.GOLD).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.spacer(haul_head)
	var bar := DeepUi.hbox(parent, int(DeepUi.pt(4)) if phone else 6)
	bar.name = "HaulBar"
	var appraised_count: int = everything.filter(func(s: Dictionary) -> bool: return bool(s.get("appraised", false)) and not DeepStone.is_geode(s)).size()
	var geode_count: int = everything.filter(func(s: Dictionary) -> bool: return DeepStone.is_geode(s)).size()
	var raw_count: int = everything.size() - appraised_count - geode_count
	_switch(bar, "Appraised", appraised_count, show_appraised, func() -> void: show_appraised = not show_appraised).tooltip_text = "%s, ready to set" % DeepUi.plural(appraised_count, "appraised stone")
	_switch(bar, "Raw", raw_count, show_raw, func() -> void: show_raw = not show_raw).tooltip_text = "%s, still in the rock: appraise at a merchant or a landing before setting" % DeepUi.plural(raw_count, "raw stone")
	_switch(bar, "Geodes", geode_count, show_geodes, func() -> void: show_geodes = not show_geodes).tooltip_text = "%s: carried up sealed, the workshop cracks them" % DeepUi.plural(geode_count, "Geode")
	DeepUi.spacer(bar)
	var sorts := DeepUi.hbox(bar, int(DeepUi.pt(3)) if phone else 6)
	sorts.name = "Sorts"
	var sorting := DeepUi.small_label(sorts, "Sort", DeepUi.DIM, Color(0, 0, 0, 0), 12 if phone else 13)
	sorting.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var by: String = str(StoneBrowser.settings(self, "bench").sort)
	for entry in [["color", "Color"], ["carat", "Carat"], ["grade", "Grade"]]:
		var key: String = str(entry[0])
		var seg := _segment(sorts, str(entry[1]), by == key, func() -> void:
			browse["_sort"].sort = key
			browse["_sort"].desc = true
			_haul_page = 0
			DeepAudio.play("ui_toggle", {"volume": 0.6})
			_render())
		seg.name = "Sort_" + key
	var pages: int = DeepUi.pages(haul.size(), _per_page)
	_haul_page = clampi(_haul_page, 0, pages - 1)
	if pages > 1:
		var pager := DeepUi.pager(haul_head if not phone else bar, _haul_page, pages, func(to: int) -> void:
			_haul_page = to
			DeepAudio.play("ui_tap", {"volume": 0.6})
			_render(), 13)
		pager.name = "Pager"
		pager.tooltip_text = "Page Up and Page Down turn the pages too"
	elif not phone:
		## One page: the line keeps a pager's height all the same, so switching the haul's parts
		## never moves the switches under the pointer (UI audit, December 9, 2026: Geodes alone
		## took the pager away and the bar jumped up 18 pixels under the click).
		var gauge := DeepUi.pager(haul_head, 0, 2, func(_to: int) -> void: pass, 13)
		haul_head.custom_minimum_size.y = gauge.get_combined_minimum_size().y
		haul_head.remove_child(gauge)
		gauge.free()
	if haul_head.get_child_count() <= 1:
		haul_head.visible = false
	## Too wide for one line (the smallest window's larger words): the sort takes a line of its own.
	var room_x: float = DeepUi.pt(700) if phone else (DeepUi.page_size(self).x if is_inside_tree() else 1600.0) - DRAWER_LEFT - PAD_LEFT - PAD_RIGHT - PANE - PANE_GAP
	if bar.get_combined_minimum_size().x > room_x:
		var second := DeepUi.hbox(parent, int(DeepUi.pt(4)) if phone else 6)
		second.name = "SortBar"
		parent.move_child(second, bar.get_index() + 1)
		sorts.reparent(second)
	## The tray: the tiles stand in a holder that asks for no room of its own, so the tray is as
	## big as the drawer leaves it whatever is on the page, and a page holds as many tiles as the
	## tray does (`_fit_haul_page`); the places left on a page are drawn hatched.
	var tray := PanelContainer.new()
	tray.name = "Tray"
	tray.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tray.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(tray)
	tray.custom_minimum_size.y = DeepUi.pt(60) if phone else TILE.y
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.tooltip_text = DeepUi.touch_words("Drop a set stone here to take it out of its socket") if editable() else ""
	## A press on the haul with a set stone (or a rider) picked takes it out, as a drop does.
	tray.gui_input.connect(func(event: InputEvent) -> void:
		if not (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or not editable() or _pick.is_empty():
			return
		var at: int = _set_index(unit, _pick)
		if at >= 0 and not DeepStone.is_locked(unit.rail[at]):
			_pick = ""
			tray.accept_event()
			_send({"kind": "unsocket", "index": at}, "ui_back")
			return
		var riding: Dictionary = DeepOddities.find_stone(unit, _pick)
		if not DeepStone.rider_place(unit, _pick).is_empty() and not DeepStone.is_locked(riding):
			var id: String = _pick
			_pick = ""
			tray.accept_event()
			_send({"kind": "unsocket", "stone_id": id}, "ui_back"))
	var holder := Control.new()
	holder.name = "HaulRoom"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_child(holder)
	var flow := HFlowContainer.new()
	flow.name = "HaulTiles"
	flow.add_theme_constant_override("h_separation", HAUL_GAP)
	flow.add_theme_constant_override("v_separation", HAUL_GAP)
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(flow)
	var shown: Array = DeepUi.page_of(haul, _haul_page, _per_page)
	## The hatched places a page has left.
	holder.draw.connect(func() -> void: _draw_places(holder, flow, shown.size()))
	if not haul.is_empty():
		var total: int = haul.size()
		holder.resized.connect(func() -> void:
			holder.queue_redraw()
			_fit_soon(holder, flow, total))
	_wire(tray, {}, Callable(), func(data: Dictionary) -> bool:
		return editable() and str(data.get("kind", "")) == "stone" and int(data.get("from_socket", -1)) >= 0,
		func(data: Dictionary) -> void:
			_send({"kind": "unsocket", "index": int(data.from_socket), "stone_id": str(data.get("stone_id", ""))}, "ui_back"))
	if haul.is_empty():
		var why: String = "No stones in the haul yet. Stones you find wait here, in their rock, until they are appraised."
		if not everything.is_empty():
			why = "Nothing in the haul is shown: turn a switch on."
		var empty := DeepUi.wrap(flow, why, 13 if phone else 15, DeepUi.MUTED)
		empty.custom_minimum_size.x = DeepUi.pt(300) if phone else 420.0
	for stone in shown:
		_haul_tile(flow, unit, stone)

func _shown_haul(unit: Dictionary) -> Array:
	## The stones the switches let through, in the sort.
	var out: Array = []
	for stone in unit.get("haul", []):
		if DeepStone.is_geode(stone):
			if show_geodes:
				out.append(stone)
		elif bool(stone.get("appraised", false)):
			if show_appraised:
				out.append(stone)
		elif show_raw:
			out.append(stone)
	return StoneBrowser.sorted(self, out, "bench")

func _draw_places(holder: Control, flow: HFlowContainer, filled: int) -> void:
	## The page's empty places, hatched slate, where the next stones would stand.
	if flow.get_child_count() == 0 or not flow.get_child(0) is HaulTile:
		return
	var tile: Vector2 = (flow.get_child(0) as Control).size
	if tile.x < 4.0:
		return
	var step: Vector2 = tile + Vector2(HAUL_GAP, HAUL_GAP)
	var across: int = maxi(1, int(floor((holder.size.x + HAUL_GAP) / step.x)))
	var down: int = maxi(1, int(floor((holder.size.y + HAUL_GAP) / step.y)))
	var hatch: Color = Color(DeepUi.SLATE_HI, 0.55)
	for at in range(filled, mini(_per_page, across * down)):
		var cell := Rect2(Vector2(float(at % across) * step.x, float(at / across) * step.y), tile - Vector2(HaulTile.DEPTH, HaulTile.DEPTH))
		holder.draw_rect(cell, Color(DeepUi.SLATE_LO, 0.6))
		var x: float = cell.position.x - cell.size.y
		while x < cell.end.x:
			var a := Vector2(maxf(x, cell.position.x), cell.end.y - maxf(0.0, cell.position.x - x))
			var b := Vector2(minf(x + cell.size.y, cell.end.x), cell.position.y + maxf(0.0, x + cell.size.y - cell.end.x))
			holder.draw_line(a, b, hatch, 1.0)
			x += 9.0

func _switch(parent: Node, words: String, count: int, on: bool, flip: Callable) -> Button:
	## A switch on the haul's bar: a track (gold, its knob at the right, when on), its words and
	## its count.
	var phone: bool = DeepUi.phone
	var b := Button.new()
	b.name = "Switch_" + words
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.toggle_mode = true
	b.button_pressed = on
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := DeepUi.poster_box(DeepUi.LINE if state.begins_with("hover") else DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, 6.0, 0.0)
		b.add_theme_stylebox_override(state, box)
	b.add_theme_stylebox_override("focus", DeepUi.focus_box(6.0, 3.0))
	var row := DeepUi.hbox(b, int(DeepUi.pt(4)) if phone else 9)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = DeepUi.pt(6) if phone else 10.0
	row.offset_right = - (DeepUi.pt(6) if phone else 12.0)
	var track := Track.new(on)
	row.add_child(track)
	var said := DeepUi.label(row, words, 12 if phone else 15, DeepUi.PAPER if on else DeepUi.MUTED)
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if count > 0:
		var number := DeepUi.label(row, str(count), 12 if phone else 15, DeepUi.GOLD_HI if on else DeepUi.DIM)
		number.add_theme_font_override("font", DeepUi.bold_font())
		number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fit := func() -> void:
		b.custom_minimum_size = Vector2(row.get_combined_minimum_size().x + row.offset_left - row.offset_right, DeepUi.pt(DeepUi.FINGER_LEAST) if phone else 44.0)
	row.minimum_size_changed.connect(fit)
	fit.call()
	b.pressed.connect(func() -> void:
		flip.call()
		_haul_page = 0
		DeepAudio.play("ui_toggle", {"volume": 0.6})
		_render())
	parent.add_child(b)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

func _segment(parent: Node, words: String, on: bool, choose: Callable) -> Button:
	## One of the sort's three words: paper with ink words when it is the sort, slate otherwise.
	var phone: bool = DeepUi.phone
	var b := DeepUi.button(parent, words, choose, 12 if phone else 15)
	b.add_theme_font_override("font", DeepUi.bold_font())
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fill: Color = DeepUi.PAPER if on else (DeepUi.LINE if state.begins_with("hover") else DeepUi.SLATE)
		var box := DeepUi.poster_box(fill, Color(0, 0, 0, 0), 0.0, 6.0, 0.0)
		box.content_margin_left = DeepUi.pt(7) if phone else 12.0
		box.content_margin_right = DeepUi.pt(7) if phone else 12.0
		b.add_theme_stylebox_override(state, box)
	b.add_theme_stylebox_override("focus", DeepUi.focus_box(6.0, 3.0))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, DeepUi.INK if on else DeepUi.PAPER)
	b.custom_minimum_size.y = DeepUi.pt(DeepUi.FINGER_LEAST) if phone else 44.0
	if phone:
		b.custom_minimum_size.x = DeepUi.pt(DeepUi.FINGER_LEAST)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

func _fit_soon(holder: Variant, flow: Variant, count: int) -> void:
	## The tray is measured a frame after its size last changed, never inside the layout pass
	## that changed it (a page drawn again from there would be laid out in the same pass).
	_fit_token += 1
	var token: int = _fit_token
	if not is_inside_tree():
		return
	await get_tree().process_frame
	## The page may have been drawn again (or the bench shut) meanwhile: its tray is gone.
	if token == _fit_token and is_instance_valid(holder) and is_instance_valid(flow) and is_inside_tree():
		_fit_haul_page(holder, flow, count)

func _fit_haul_page(holder: Control, flow: HFlowContainer, count: int) -> void:
	## Once the drawer is laid out: how many tiles the tray holds, rows times columns. A page that
	## holds a different number is drawn again with that many, turned so the first stone shown
	## stays on it. Should the count swing back and forth (a pager that comes and goes changes
	## the tray's height), it settles on the smaller after a few goes, so the page always fits.
	if not is_instance_valid(holder) or not is_instance_valid(flow) or not visible or flow.get_child_count() == 0:
		return
	var tile: Control = flow.get_child(0)
	var step: Vector2 = tile.get_combined_minimum_size() + Vector2(HAUL_GAP, HAUL_GAP)
	var room: Vector2 = holder.size + Vector2(HAUL_GAP, HAUL_GAP)
	if step.x <= HAUL_GAP or step.y <= HAUL_GAP or room.x <= HAUL_GAP or room.y <= HAUL_GAP:
		return
	## At least one whole row, should the tray be shorter than a tile (a phone with a long rail).
	var holds: int = maxi(1, int(floor(room.x / step.x))) * maxi(1, int(floor(room.y / step.y)))
	if holds == _per_page:
		return
	var seen: String = "%s#%d#%s" % [str(DeepUi.page_size(self)), count, _haul_tab]
	if seen != _fit_seen:
		_fit_seen = seen
		_fit_tries = 0
	_fit_tries += 1
	if _fit_tries > 3:
		if holds > _per_page:
			return
	var first: int = _haul_page * _per_page
	_per_page = holds
	_haul_page = clampi(first / holds, 0, DeepUi.pages(count, holds) - 1)
	_render()

# --- the rail ----------------------------------------------------------------------------------

func _slot_column(parent: Node, heading: String, wide: float) -> VBoxContainer:
	## A rail slot: its label over the card, the card, and the line under it.
	var column := DeepUi.vbox(parent, int(DeepUi.pt(2)) if DeepUi.phone else 6)
	column.custom_minimum_size.x = wide
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not DeepUi.phone:
		var said := DeepUi.small_label(column, heading, DeepUi.PAPER, Color(0, 0, 0, 0), 12)
		said.name = "SocketLabel"
		said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		said.clip_text = true
		said.custom_minimum_size.x = 0
		## Narrower than its words (an eight-card rail at the smallest window): the letters close up.
		var px: int = said.get_theme_font_size("font_size")
		if said.get_theme_font("font").get_string_size(heading.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide - 2.0:
			said.add_theme_font_override("font", DeepUi.bold_font())
	return column

func _card_size(wide: float) -> Vector2:
	return Vector2(wide, DeepUi.pt(92) if DeepUi.phone else CARD_TALL)

func _birth_card(parent: Node, unit: Dictionary, wide: float) -> void:
	## The Birthstone at the end of the rail, as the dock's card shows it: the one this delver wears
	## this run (a variant of their own, or one the day lent from another delver). Always set.
	var birth: Dictionary = DeepStone.birthstone_for(unit)
	var column := _slot_column(parent, "Birthstone", wide)
	column.name = "BirthCard"
	if birth.is_empty():
		return
	var tint: Color = GemMesh.tint(birth)
	var card := SocketCard.new({"socket": "BIRTHSTONE", "tint": tint, "gem": "", "state": "rest"}, _card_size(wide))
	column.add_child(card)
	var picture := Thumbs.GemThumb.new(birth, DeepUi.pt(34) if DeepUi.phone else 62.0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.middle.add_child(picture)
	var named := _card_name(card.words, str(birth.get("name", "")), DeepUi.PAPER, wide)
	named.name = "BirthName"
	var tiers := BattleScreen.trigger_row(card.words)
	tiers.custom_minimum_size.y = DeepUi.pt(12) if DeepUi.phone else 20.0
	## The card's width is the room its tiers fit in (`BattleScreen.fit_line` reads the row's
	## parent otherwise, here the words' column, not yet as wide as the card): Rue's three tiers
	## ran past both edges (UI audit, December 9, 2026, lane I).
	tiers.set_meta("room", wide - (DeepUi.pt(4) if DeepUi.phone else 8.0))
	BattleScreen.lay_tiers(tiers, unit.get("birthstone", {}).get("tiers", []), [], false)
	if not DeepUi.phone:
		var under := DeepUi.label(column, "Always set", 12, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		under.name = "Under"
		under.clip_text = true
		under.custom_minimum_size.x = 0
	_slots.append({"index": -1, "card": card, "label": column.get_node_or_null("SocketLabel"), "birth": true})
	## What it has come to this run (a Renown's Trophies, a Bloodroot's growth) is said on its tip
	## and on its sheet, which opens knowing who wears it.
	var more: Array = [Plates.birth_count(unit), Plates.birth_opened(unit)].filter(func(line: String) -> bool: return not line.is_empty())
	var text: String = "%s\n%s\nYour Birthstone. It always stays in this socket." % [str(birth.get("name", "")), str(birth.get("text", ""))]
	if not more.is_empty():
		text += "\n" + "\n".join(more)
	card.tooltip_text = DeepUi.touch_words(text + "\nRight-click for details")
	var look := func() -> void: Inspector.stone(birth, {"unit": unit})
	_lookable(card, look)

func _card_name(parent: Node, text: String, color: Color, wide: float) -> Label:
	## A socket card's name: the display face, shrunk to the card's width (to a floor, then cut).
	var size: int = 12 if DeepUi.phone else 20
	var named := _display(parent, text, size, color, DeepUi.INK_DEEP)
	named.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.custom_minimum_size.x = 0
	var room: float = wide - (DeepUi.pt(8) if DeepUi.phone else 14.0)
	var font: Font = DeepUi.display_font()
	var floor_px: int = DeepUi.min_text()
	var px: int = DeepUi.readable(size)
	while px > floor_px and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	named.add_theme_font_size_override("font_size", px)
	return named

func _socket_card(parent: Node, unit: Dictionary, index: int, wide: float) -> void:
	var phone: bool = DeepUi.phone
	var sockets: Array = unit.get("sockets", [])
	var socket_color: String = str(sockets[index]) if index < sockets.size() else DeepContent.SOCKET_RAINBOW
	var stone: Variant = unit.rail[index]
	var set_here: bool = stone is Dictionary
	var riders: Array = DeepStone.riders_of(unit, index)
	## A socket with no gem of its own wears its first rider in front, on the Void's field.
	var lead: Dictionary = riders[0] if not set_here and not riders.is_empty() else {}
	var column := _slot_column(parent, "Socket %d" % (index + 1), wide)
	column.name = "Slot_%d" % index
	var look: Dictionary = {"socket": socket_color, "state": "empty"}
	if set_here:
		look = {"socket": socket_color, "gem": DeepStone.color(stone), "state": "rest", "unlit": not DeepStone.shows(stone, socket_color)}
	elif not lead.is_empty():
		look = {"socket": socket_color, "gem": DeepStone.color(lead), "state": "hollow"}
	var card := SocketCard.new(look, _card_size(wide))
	card.name = "Card"
	card.picked = set_here and str(stone.id) == _pick
	column.add_child(card)
	_slots.append({"index": index, "card": card, "label": column.get_node_or_null("SocketLabel"), "birth": false})
	var shown: Dictionary = stone if set_here else lead
	var data: Dictionary = {}
	if not shown.is_empty():
		var picture := Thumbs.GemThumb.new(shown, DeepUi.pt(34) if phone else 62.0)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.middle.add_child(picture)
		_card_name(card.words, DeepUi.skill_name(shown), DeepUi.PAPER if set_here else DockLook.VOID_HI, wide)
		var trigger_row := DeepUi.hbox(card.words, 0)
		trigger_row.alignment = BoxContainer.ALIGNMENT_CENTER
		trigger_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DiceIcons.build(trigger_row, DeepPatterns.describe(DeepStone.skill_of(shown).get("trigger", {"kind": "always"}), int(DeepStone.effective(shown, {}).cut_step)), DeepUi.pt(11) if phone else 18.0, DeepUi.MUTED)
		if DeepStone.is_locked(shown):
			DeepUi.stat(card.words, "knot", "knotted", DeepUi.DIM, 11).alignment = BoxContainer.ALIGNMENT_CENTER
		elif editable():
			data = {"kind": "stone", "stone_id": str(shown.id), "from_socket": index}
			if not lead.is_empty():
				data["rider"] = 0
		if set_here:
			## An opal beside or behind a gem it cannot touch says so on the bench as in the fight.
			var warn: Dictionary = RailWarnings.run_blocks(unit).get(index, {})
			if not warn.get("lines", []).is_empty():
				RailWarnings.opal_warn(card.spot, stone, warn.lines, [], true)
		card.tooltip_text = DeepUi.touch_words("%s\n%s\nRight-click for details" % [DeepStone.name(shown), DeepStone.text(shown)])
	else:
		_card_name(card.words, DeepContent.socket_name(socket_color), DeepUi.MUTED, wide)
		DeepUi.label(card.words, "empty", 11 if phone else 13, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		card.tooltip_text = "An empty %s socket. A stone rings Resonance only from a socket that shows its color; any other socket holds it unlit." % DeepContent.socket_name(socket_color)
	if not phone:
		var under := DeepUi.label(column, ("%s · %d ct" % [DeepContent.cut_name(int(shown.get("cut", 0))), int(shown.get("carat", 1))]) if not shown.is_empty() else "", 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		under.name = "Under"
		under.clip_text = true
		under.custom_minimum_size.x = 0
	var shown_riders: Array = riders.slice(1) if not lead.is_empty() else riders
	if not shown_riders.is_empty():
		## The Void gems riding this socket, in the order they fire after its gem.
		var line := HFlowContainer.new()
		line.name = "Riders"
		line.alignment = FlowContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("h_separation", 3)
		line.add_theme_constant_override("v_separation", 3)
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		line.tooltip_text = "Riding this socket: Void gems that fire right after its gem, in this order."
		column.add_child(line)
		var offset: int = 1 if not lead.is_empty() else 0
		## The phone's slot holds one row of finger-wide discs: past one rider it shows the one
		## picked (else the first) and a "+N" that, tapped, picks the next rider of this socket.
		var shown_at: Array = range(shown_riders.size())
		if phone and shown_riders.size() > 1:
			var picked_at: int = 0
			for at in range(shown_riders.size()):
				if str(shown_riders[at].get("id", "")) == _pick:
					picked_at = at
			shown_at = [picked_at]
		elif not phone and shown_riders.size() > 3:
			shown_at = range(3)
		for at in shown_at:
			_rider_chip(line, unit, index, int(at) + offset, riders[int(at) + offset])
		if shown_at.size() < shown_riders.size():
			_rider_more(line, riders, int(shown_at[0]) + offset)
	var socket_index: int = index
	_wire(card, data, func() -> Control: return Thumbs.GemThumb.new(shown, 64) if not shown.is_empty() else Control.new(),
		func(incoming: Dictionary) -> bool:
			## Its own socket is no move: a set stone stays set, a rider stays in its line.
			if not editable() or str(incoming.get("kind", "")) != "stone" or int(incoming.get("from_socket", -1)) == socket_index:
				return false
			return DeepDescent.socket_refusal(unit, DeepOddities.find_stone(unit, str(incoming.get("stone_id", ""))), socket_index).is_empty(),
		func(incoming: Dictionary) -> void:
			_send({"kind": "socket", "stone_id": str(incoming.stone_id), "index": socket_index}, "dice_lock"), card)
	if set_here or not lead.is_empty():
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	## Pressed: a stone picked (loose, or a rider of another socket, or set in another socket)
	## goes here if the socket takes it; otherwise the stone set here is picked, or put down.
	card.pressed_by = func() -> void:
		var picked: Dictionary = DeepOddities.find_stone(unit, _pick) if not _pick.is_empty() else {}
		if picked.is_empty():
			for loose in unit.get("haul", []):
				if str(loose.get("id", "")) == _pick:
					picked = loose
		if editable() and not picked.is_empty() and str(picked.get("id", "")) != str(shown.get("id", "__")):
			var said: String = answer_for(unit, picked, socket_index)
			if said in ["lit", "unlit", "rides"]:
				_pick = ""
				_send({"kind": "socket", "stone_id": str(picked.id), "index": socket_index}, "dice_lock")
			else:
				DeepAudio.play("ui_deny", {"volume": 0.5})
				## The pane already says why; a stone that cannot be set at all is not swapped for the one here.
			return
		if shown.is_empty():
			return
		_pick = "" if _pick == str(shown.id) else str(shown.id)
		DeepAudio.play("ui_tap", {"volume": 0.6})
		_render.call_deferred()
	if not shown.is_empty():
		var context: Dictionary = {}
		var look_at := func() -> void: Inspector.stone(shown, {"context": context} if not context.is_empty() else {})
		_lookable(card, look_at)

func _lookable(control: Control, look: Callable) -> void:
	## The close look: a right-click on the desk, a finger held on the phone.
	control.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			look.call()
			control.accept_event())
	Tips.hold(control, func() -> Variant:
		look.call()
		return true)

func _rider_chip(parent: Node, unit: Dictionary, socket: int, at: int, stone: Dictionary) -> void:
	## A Void gem riding this socket, as the fight and the dock draw one: its Hollow picture in a
	## dashed Void disc (VoidMarks). Its tip on hover, the close look on a right-click or a hold;
	## dragged to move it, and another Void gem dropped on it goes into the line ahead. A press
	## picks it (then a press on a socket, a rider or the haul moves it), and a press on it with
	## another Void gem picked puts that one in the line ahead of it.
	var edge: float = DeepUi.pt(30) if DeepUi.phone else RIDER
	var chip := VoidMarks.VoidDisc.new(edge * 0.5)
	chip.lit = true
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.tooltip_text = "%s\n%s\nVoid · rides socket %d and fires right after its gem. Fragile: shatters when the run ends; cannot be sold or kept." % [DeepStone.name(stone), DeepStone.text(stone), socket + 1]
	parent.add_child(chip)
	chip.hold(VoidMarks.hollow_gem(stone, edge * 0.95), edge * 0.95)
	var id: String = str(stone.id)
	if id == _pick:
		## Picked: a gold ring round the disc.
		var mark := Control.new()
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.draw.connect(func() -> void: mark.draw_arc(mark.size * 0.5, mark.size.x * 0.5 - 1.0, 0.0, TAU, 32, DeepUi.GOLD_HI, 2.0, true))
		chip.add_child(mark)
	var data: Dictionary = {}
	if editable() and not DeepStone.is_locked(stone):
		data = {"kind": "stone", "stone_id": id, "from_socket": socket, "rider": at}
	var takes := func(incoming: Dictionary) -> bool:
		if not editable() or str(incoming.get("kind", "")) != "stone":
			return false
		var other: Dictionary = DeepOddities.find_stone(unit, str(incoming.get("stone_id", "")))
		if other.is_empty() or not DeepStone.is_slotless(other) or str(other.id) == id or DeepStone.is_locked(other):
			return false
		return DeepDescent.socket_refusal(unit, other, socket).is_empty()
	_wire(chip, data, func() -> Control: return VoidMarks.hollow_gem(stone, 64), takes,
		func(incoming: Dictionary) -> void:
			_send({"kind": "socket", "stone_id": str(incoming.stone_id), "index": socket, "at": at}, "dice_lock"))
	_lookable(chip, func() -> void: Inspector.stone(stone))
	chip.gui_input.connect(func(event: InputEvent) -> void:
		if not (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or Tips.held(chip):
			return
		chip.accept_event()
		if not _pick.is_empty() and _pick != id and bool(takes.call({"kind": "stone", "stone_id": _pick})):
			var moving: String = _pick
			_pick = ""
			_send({"kind": "socket", "stone_id": moving, "index": socket, "at": at}, "dice_lock")
			return
		_pick = "" if _pick == id else id
		DeepAudio.play("ui_tap", {"volume": 0.6})
		_render.call_deferred())

func _rider_more(parent: Node, riders: Array, showing: int) -> void:
	## "+N" after a socket's riders shown: a press picks the next rider in the line (round to the
	## first again), so every rider can be reached and moved by presses.
	var more := VoidMarks.CountMark.new(riders.size() - 1, DeepUi.pt(15) if DeepUi.phone else 11.0, int(DeepUi.pt(12)) if DeepUi.phone else 12, int(DeepUi.pt(11)) if DeepUi.phone else 12)
	more.mouse_filter = Control.MOUSE_FILTER_STOP
	more.tooltip_text = DeepUi.touch_words("%d more riding this socket. Click to pick the next." % (riders.size() - 1))
	parent.add_child(more)
	var next_id: String = str(riders[(showing + 1) % riders.size()].get("id", ""))
	more.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			more.accept_event()
			_pick = next_id
			DeepAudio.play("ui_tap", {"volume": 0.6})
			_render.call_deferred())

# --- the haul ----------------------------------------------------------------------------------

func _haul_tile(parent: Node, _unit: Dictionary, stone: Dictionary) -> void:
	var phone: bool = DeepUi.phone
	var id: String = str(stone.id)
	var appraised: bool = bool(stone.get("appraised", false)) and not DeepStone.is_geode(stone)
	var geode: bool = DeepStone.is_geode(stone)
	var key: String = DeepStone.color(stone)
	var tone: Color = DockLook.TRAIT if geode else (DockLook.tones(key)[1] if DockLook.GEM_TONES.has(key) else DeepUi.color(key))
	var tile := HaulTile.new(tone, DockLook.tones(key)[3] if DockLook.GEM_TONES.has(key) else tone.darkened(0.45), Vector2(DeepUi.pt(80), DeepUi.pt(70)) if phone else TILE)
	tile.name = "Tile"
	tile.picked = id == _pick
	parent.add_child(tile)
	## Its weight at the top left (or what it still is: raw, a sealed Geode), its picture, its name.
	var kicker: String = ("%d ct" % int(stone.get("carat", 1))) if appraised else ("Geode" if geode else "Raw")
	## Picked, the tile is its color: words on a pale one (a white stone, an opal) go ink.
	var pale: bool = tile.picked and tone.get_luminance() > 0.55
	var top := DeepUi.label(tile, kicker if appraised else kicker.to_upper(), 11 if phone else 13, DeepUi.INK if pale else (DeepUi.PAPER if appraised else DeepUi.MUTED))
	top.add_theme_font_override("font", DeepUi.bold_font())
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.position = Vector2(DeepUi.pt(6), DeepUi.pt(3)) if phone else Vector2(14, 8)
	## The picture centred over the name, in a frame of its own.
	var frame := CenterContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	frame.offset_right = -HaulTile.DEPTH
	frame.offset_top = DeepUi.pt(4) if phone else 8.0
	frame.offset_bottom = frame.offset_top + (DeepUi.pt(40) if phone else 80.0)
	var picture := Thumbs.GemThumb.new(stone, DeepUi.pt(38) if phone else 80.0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	var name_text: String = DeepUi.skill_name(stone) if appraised else ("Geode" if geode else DeepStone.size_name(int(stone.get("carat", 1))))
	var named := _display(tile, name_text, 13 if phone else 23, DeepUi.INK if pale else DeepUi.PAPER, Color(DeepUi.PAPER, 0.6) if pale else DeepUi.INK_DEEP)
	named.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.mouse_filter = Control.MOUSE_FILTER_IGNORE
	named.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE)
	named.offset_left = 4.0
	named.offset_right = -HaulTile.DEPTH - 4.0
	named.offset_bottom = -HaulTile.DEPTH - (DeepUi.pt(4) if phone else 9.0)
	named.offset_top = named.offset_bottom - named.get_combined_minimum_size().y
	## A copy of a stone the vault keeps, taken off the rail: marked, so it is never mistaken for
	## a find that will come home.
	if bool(run.get("marks_lent", false)) and DeepDescent.is_lent(run, stone):
		var mark := DeepUi.icon(tile, "chest", DeepUi.pt(11) if phone else 16.0, DeepUi.MUTED, "Lent from the vault: it goes back when the run ends")
		mark.position = Vector2(tile.custom_minimum_size.x - HaulTile.DEPTH - (DeepUi.pt(14) if phone else 24.0), DeepUi.pt(3) if phone else 8.0)
	if geode:
		tile.tooltip_text = DeepUi.touch_words("%s\nSealed: only the workshop can crack it open.\nRight-click for its odds." % DeepStone.raw_name(stone))
	elif not appraised:
		tile.tooltip_text = DeepUi.touch_words("%s\nRaw: appraise it at a merchant or a landing before it can be set.\nRight-click for details." % DeepStone.raw_name(stone))
	else:
		tile.tooltip_text = DeepUi.touch_words("%s\n%s\nDrag it onto a socket, or click it and then a socket. Right-click for details." % [DeepStone.name(stone), DeepStone.text(stone)])
	var data: Dictionary = {"kind": "stone", "stone_id": id, "from_socket": - 1} if appraised and editable() else {}
	tile.mouse_default_cursor_shape = Control.CURSOR_DRAG if not data.is_empty() else Control.CURSOR_POINTING_HAND
	_wire(tile, data, func() -> Control: return Thumbs.GemThumb.new(stone, 64), Callable(), Callable())
	## Pointed at: the sockets answer it. Pressed: picked (read on the pane), pressed again, put down.
	tile.mouse_entered.connect(func() -> void:
		_hover = id
		_answer())
	tile.mouse_exited.connect(func() -> void:
		if _hover == id:
			_hover = ""
			_answer())
	tile.pressed_by = func() -> void:
		_pick = "" if _pick == id else id
		DeepAudio.play("ui_tap", {"volume": 0.6})
		_render.call_deferred()
	_lookable(tile, func() -> void: Inspector.stone(stone))

# --- dice --------------------------------------------------------------------------------------

## The most faces a slot card draws as chips; a bigger die says its range in words instead.
const SLOT_FACES_DRAWN: int = 30

func _dice_tab(parent: VBoxContainer, unit: Dictionary) -> void:
	if not DeepUi.phone:
		DeepUi.small_label(parent, "Your dice", DeepUi.DIM, DeepUi.GOLD)
	## The slots stand the drawer's whole height: each die big enough to see, and its faces big
	## enough to read without a right-click.
	var tray_row := DeepUi.hbox(parent, int(DeepUi.pt(3)) if DeepUi.phone else 10)
	tray_row.name = "DiceRow"
	tray_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var dice: Array = unit.get("dice", [])
	## Each slot as wide as the column lets it be: the die and its faces sized to it.
	var room_x: float = (DeepUi.page_size(self).x if is_inside_tree() else 1600.0) - DRAWER_LEFT - PAD_LEFT - PAD_RIGHT - PANE - PANE_GAP
	var inner: float = floor((room_x - float(maxi(0, dice.size() - 1)) * 10.0) / float(maxi(1, dice.size()))) - 26.0
	if DeepUi.phone:
		inner = 0.0
	var tallest: float = 0.0
	for die in dice:
		tallest = maxf(tallest, _faces_height(die, inner))
	for index in range(dice.size()):
		_slot_card(tray_row, unit, index, tallest, inner)
	_face_legend(parent, dice)

func _slot_card(parent: Node, unit: Dictionary, index: int, tallest: float, inner: float = 0.0) -> void:
	var phone: bool = DeepUi.phone
	var die: Dictionary = unit.dice[index]
	var id: String = str(die.get("id", ""))
	var picked: bool = id == _pick
	## A slot (QF-Bag's dice): the die large on the drawer's ink, its name and faces under it; a
	## slate ground edged in gold when it is picked.
	var card := PanelContainer.new()
	card.name = "DieSlot_%d" % index
	var plate := DeepUi.poster_box(DeepUi.SLATE if picked else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 8.0, DeepUi.pt(5) if phone else 12.0)
	if picked:
		plate.line = DeepUi.GOLD_HI
		plate.line_width = 3.0
	card.add_theme_stylebox_override("panel", plate)
	card.mouse_entered.connect(func() -> void:
		if not picked:
			plate.fill = Color(DeepUi.SLATE, 0.6)
			plate.emit_changed())
	card.mouse_exited.connect(func() -> void:
		if not picked:
			plate.fill = Color(0, 0, 0, 0)
			plate.emit_changed())
	card.custom_minimum_size = Vector2(DeepUi.pt(60) if phone else 100.0, 0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.focus_mode = Control.FOCUS_ALL
	card.add_theme_stylebox_override("focus", DeepUi.focus_box(10.0, 3.0))
	parent.add_child(card)
	var box := DeepUi.vbox(card, int(DeepUi.pt(3)) if phone else 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(box, "Slot %d" % (index + 1), DeepUi.DIM, Color(0, 0, 0, 0), 11 if phone else 12).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	## The die and its name stand in the middle of the room the faces leave above them.
	DeepUi.spacer(box, false)
	var thumb := Thumbs.DieThumb.new(die, DeepUi.pt(84) if phone else (minf(150.0, inner) if inner > 0.0 else 150.0))
	thumb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(thumb)
	var named := _display(box, DeepDice.describe(die), 13 if phone else 26, DeepUi.PAPER, DeepUi.INK_DEEP)
	named.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	## A long name ("Even d8 · sticky") steps its size down to fit the slot, to two thirds at the
	## least, before it is trimmed: it read "Even d8 · …" (UI audit, December 9, 2026, lane P, P-t).
	if inner > 0.0:
		var face: Font = named.get_theme_font("font")
		var px: int = named.get_theme_font_size("font_size")
		var least: int = maxi(DeepUi.min_text(), int(round(float(px) * 0.66)))
		while px > least and face.get_string_size(named.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > inner:
			px -= 1
		named.add_theme_font_size_override("font_size", px)
	var range_line := DeepUi.label(box, _range_words(die), 11 if phone else 13, WORDS, HORIZONTAL_ALIGNMENT_CENTER)
	range_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	range_line.custom_minimum_size.x = 0
	## The faces right under the die's name, the room the slot has to spare above and below them
	## together: a spacer between them left wide empty bands down every slot (P-t).
	if not phone:
		_face_grid(box, die, tallest, inner)
	DeepUi.spacer(box, false)
	var slot_index: int = index
	var data: Dictionary = {"kind": "die", "die_id": id, "from_slot": index} if editable() else {}
	_wire(card, data, func() -> Control: return Thumbs.DieThumb.new(die, 60),
		func(incoming: Dictionary) -> bool:
			return editable() and str(incoming.get("kind", "")) == "die" and str(incoming.get("die_id", "")) != id,
		func(incoming: Dictionary) -> void:
			_send({"kind": "swap_die", "index": slot_index, "die_id": str(incoming.die_id)}, "die_settle"))
	card.tooltip_text = DeepUi.touch_words("%s · %s\nDrag it onto another slot to change their places. Right-click for details." % [DeepDice.describe(die), _range_words(die)]) if editable() else ""
	## Pressed: with another die picked the two change places; else it is picked (or put down).
	var press := func() -> void:
		var other: Dictionary = DeepOddities.find_die(unit, _pick) if not _pick.is_empty() else {}
		if editable() and not other.is_empty() and str(other.get("id", "")) != id:
			_pick = ""
			_send({"kind": "swap_die", "index": slot_index, "die_id": str(other.id)}, "die_settle")
			return
		_pick = "" if _pick == id else id
		DeepAudio.play("ui_tap", {"volume": 0.6})
		_render.call_deferred()
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not Tips.held(card):
			card.accept_event()
			press.call()
		elif event.is_action_pressed("ui_accept"):
			card.accept_event()
			press.call())
	_lookable(card, func() -> void: Inspector.die(die))

static func _range_words(die: Dictionary) -> String:
	## "1 to 6 · average 3.5": what the die's faces are worth, read off them.
	var values: Array = die.get("faces", []).map(func(f: Dictionary) -> int: return DeepDice.face_value(f))
	if values.is_empty():
		return ""
	var sum: int = 0
	for value in values:
		sum += int(value)
	var average: float = float(sum) / float(values.size())
	return "%d to %d · average %s" % [int(values.min()), int(values.max()), String.num(snappedf(average, 0.1))]

static func _face_layout(count: int) -> Vector2:
	## How a slot card sets out this many faces: chips across a row, and each chip's edge. Two
	## rows for a d6 or a d8; more and smaller for a bigger die.
	if count <= 8:
		return Vector2(maxi(1, ceili(count / 2.0)), 30.0)
	if count <= 12:
		return Vector2(4, 27.0)
	return Vector2(5, 23.0) if count <= 20 else Vector2(6, 19.0)

static func _fitted_layout(count: int, wide: float) -> Vector2:
	## The face layout, its chips made smaller to stand in `wide` (0: as laid out).
	var layout: Vector2 = _face_layout(count)
	if wide > 0.0:
		layout.y = minf(layout.y, floor((wide - (layout.x - 1.0) * 4.0) / layout.x))
	return layout

static func _faces_height(die: Dictionary, wide: float = 0.0) -> float:
	## How tall a slot card's faces stand, so every card's faces sit level.
	var count: int = die.get("faces", []).size()
	if count > SLOT_FACES_DRAWN:
		return 20.0
	var layout: Vector2 = _fitted_layout(count, wide)
	var rows: int = ceili(float(count) / layout.x)
	return float(rows) * layout.y + float(maxi(0, rows - 1)) * 4.0

static func _face_grid(parent: Node, die: Dictionary, tallest: float = 0.0, wide: float = 0.0) -> void:
	## A die's faces as chips in even rows, each tinted by what it is, and in words past what
	## still reads as chips. `tallest` is the slot row's tallest, which every card stands to.
	var faces: Array = die.get("faces", [])
	var rows := DeepUi.vbox(parent, 4)
	rows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.custom_minimum_size.y = tallest
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if faces.size() > SLOT_FACES_DRAWN:
		DeepUi.label(rows, "%d faces" % faces.size(), 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var count: int = faces.size()
	var layout: Vector2 = _fitted_layout(count, wide)
	var across: int = int(layout.x)
	var edge: float = layout.y
	var tone: Color = DiceIcons.die_palette(die).body
	var row: HBoxContainer = null
	for index in range(count):
		if index % maxi(1, across) == 0:
			row = DeepUi.hbox(rows, 4)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var f: Dictionary = faces[index]
		var kind: String = str(f.get("kind", "plain"))
		row.add_child(DiceIcons.face(edge, int(f.get("value", 0)), tone if kind == "plain" else DiceIcons.face_kind_tint(kind), str(die.get("shape", "D6")), false, DiceIcons.face_text(int(f.get("value", 0)), kind)))

func _face_legend(parent: VBoxContainer, dice: Array) -> void:
	## One line under the slots: each kind of face these dice have, its chip and what it does.
	var kinds: Array = ["plain"]
	for die in dice:
		for entry in DeepDice.etchings(die):
			if not kinds.has(str(entry.kind)):
				kinds.append(str(entry.kind))
	var band := PanelContainer.new()
	band.name = "FaceKinds"
	var style := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, 8.0, 0.0)
	style.content_margin_left = DeepUi.pt(8) if DeepUi.phone else 18.0
	style.content_margin_right = style.content_margin_left
	style.content_margin_top = DeepUi.pt(3) if DeepUi.phone else 8.0
	style.content_margin_bottom = style.content_margin_top
	band.add_theme_stylebox_override("panel", style)
	band.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(band)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 18)
	flow.add_theme_constant_override("v_separation", 6)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(flow)
	DeepUi.small_label(flow, "Face kinds", DeepUi.DIM, DeepUi.GOLD, 12).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plain_tone: Color = DiceIcons.die_palette(dice[0]).body if not dice.is_empty() else DeepUi.PAPER
	for kind in kinds:
		var item := DeepUi.hbox(flow, 6)
		var tint: Color = plain_tone if kind == "plain" else DiceIcons.face_kind_tint(kind)
		var chip := DiceIcons.face(20, 3, tint, "D6", false, DiceIcons.face_text(3, kind))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(chip)
		if kind == "plain":
			DeepUi.label(item, "Plain", 12, DeepUi.PAPER)
			continue
		DeepUi.label(item, DeepDice.etching_name(kind), 12, tint.lightened(0.2)).add_theme_font_override("font", DeepUi.bold_font())
		DeepUi.label(item, str(DeepContent.etching(kind).get("text", "")).trim_suffix("."), 12, DeepUi.MUTED)

static func faces_row(parent: Node, die: Dictionary, edge: float) -> HBoxContainer:
	var row := DeepUi.hbox(parent, 2)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var tone: Color = DiceIcons.die_palette(die).body
	for f in die.get("faces", []):
		row.add_child(DiceIcons.face(edge, int(f.value), tone if str(f.kind) == "plain" else DiceIcons.face_kind_tint(str(f.kind)), str(die.get("shape", "D6")), false, DiceIcons.face_text(int(f.value), str(f.kind))))
	return row

# --- the pane ----------------------------------------------------------------------------------

func _lamp(parent: VBoxContainer, unit: Dictionary) -> void:
	## The thing picked as its own card (QF-Bag's pane): a field of its color across the top with
	## its weight, its picture and its name large; under it what it is, when it fires, what it
	## does and where it would go; at its foot the one green action and the quiet ones. With
	## nothing picked, it says how to look.
	var stone: Dictionary = {}
	var die: Dictionary = {}
	if tab == "gems" and not _pick.is_empty():
		stone = DeepOddities.find_stone(unit, _pick)
		if stone.is_empty():
			for loose in unit.get("haul", []):
				if str(loose.get("id", "")) == _pick:
					stone = loose
	elif tab == "dice" and not _pick.is_empty():
		die = DeepOddities.find_die(unit, _pick)
	if stone.is_empty() and die.is_empty():
		var empty := PanelContainer.new()
		empty.name = "Pane"
		empty.add_theme_stylebox_override("panel", DeepUi.plate_style(null, 24.0, 8.0, DeepUi.SLATE))
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		parent.add_child(empty)
		var box := DeepUi.vbox(empty, 16)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		DeepUi.icon(box, "gem" if tab == "gems" else "die", 46, DeepUi.DIM).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		DeepUi.wrap(box, DeepUi.touch_words("Click a %s to look at it here. Right-click anything for its full story." % ("stone" if tab == "gems" else "die")), 15, WORDS, HORIZONTAL_ALIGNMENT_CENTER, PANE - 60.0)
		return
	var key: String = DeepStone.color(stone) if not stone.is_empty() else ""
	var tone: Color
	var shade: Color
	if not die.is_empty():
		tone = DiceIcons.die_palette(die).body
		shade = tone.darkened(0.5)
	elif DeepStone.is_geode(stone):
		tone = DockLook.TRAIT.darkened(0.25)
		shade = DockLook.TRAIT.darkened(0.6)
	elif DockLook.GEM_TONES.has(key):
		tone = DockLook.tones(key)[1]
		shade = DockLook.tones(key)[3]
	else:
		tone = DeepUi.color(key)
		shade = tone.darkened(0.5)
	var pane := PanelContainer.new()
	pane.name = "Pane"
	var margins := StyleBoxEmpty.new()
	margins.content_margin_right = 8.0
	margins.content_margin_bottom = 8.0
	pane.add_theme_stylebox_override("panel", margins)
	pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pane.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(pane)
	var back := PaneBack.new(tone, shade)
	pane.add_child(back)
	var column := DeepUi.vbox(pane, 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The head: the field, its weight at the top left, the picture at the right, the name.
	var head := Control.new()
	head.name = "PaneHead"
	head.custom_minimum_size.y = 196.0
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.clip_contents = true
	column.add_child(head)
	back.head = 196.0
	var title: String
	var kicker: String
	if not die.is_empty():
		title = DeepDice.describe(die)
		kicker = "Slot %d" % (unit.get("dice", []).find(die) + 1)
		var picture := Thumbs.DieThumb.new(die, 132)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(picture)
		picture.position = Vector2(PANE - 8.0 - 150.0, 16.0)
	else:
		var appraised: bool = bool(stone.get("appraised", false)) and not DeepStone.is_geode(stone)
		title = DeepUi.skill_name(stone) if appraised else ("Geode" if DeepStone.is_geode(stone) else DeepStone.size_name(int(stone.get("carat", 1))))
		kicker = ("%d ct" % int(stone.get("carat", 1))) if appraised else ("Sealed" if DeepStone.is_geode(stone) else "Raw")
		var picture := Thumbs.GemThumb.new(stone, 132)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(picture)
		picture.position = Vector2(PANE - 8.0 - 156.0, 14.0)
	var badge := DeepUi.label(head, kicker, 14, DeepUi.PAPER)
	badge.add_theme_font_override("font", DeepUi.bold_font())
	var ink := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 4.0, 0.0)
	ink.content_margin_left = 8
	ink.content_margin_right = 8
	ink.content_margin_top = 2
	ink.content_margin_bottom = 2
	badge.add_theme_stylebox_override("normal", ink)
	badge.position = Vector2(18, 18)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var named := _display(head, title, 54, DeepUi.PAPER, DeepUi.INK)
	named.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## As large as its width allows, down to a floor, then cut.
	var room: float = PANE - 8.0 - 36.0
	var font: Font = DeepUi.display_font()
	var px: int = DeepUi.readable(54)
	while px > 26 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 2
	named.add_theme_font_size_override("font_size", px)
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.size = Vector2(room, named.get_combined_minimum_size().y)
	named.position = Vector2(16, 196.0 - 14.0 - named.size.y)
	## The body: what it is, when it fires, what it does, where it would go; then what to do.
	var body_pad := MarginContainer.new()
	body_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		body_pad.add_theme_constant_override("margin_" + side, 18)
	body_pad.add_theme_constant_override("margin_top", 14)
	body_pad.add_theme_constant_override("margin_bottom", 14)
	column.add_child(body_pad)
	var body := DeepUi.vbox(body_pad, 8)
	body.name = "PaneBody"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hl: Color = tone.lightened(0.35) if tone.get_luminance() < 0.6 else tone
	var words_wide: float = PANE - 8.0 - 36.0
	if not die.is_empty():
		_die_body(body, unit, die, hl, words_wide)
	else:
		_stone_body(body, unit, stone, hl, words_wide)

func _grade_line(stone: Dictionary) -> String:
	## "Fair · 3 ct · Green"; a raw stone its size and color; a Geode what it is.
	var color_name: String = str(DeepContent.color(DeepStone.color(stone)).get("name", ""))
	if DeepStone.is_geode(stone):
		return DeepStone.raw_name(stone)
	if not bool(stone.get("appraised", false)):
		return "Raw · %s · %s" % [DeepStone.size_name(int(stone.get("carat", 1))), color_name]
	return "%s · %d ct · %s" % [DeepContent.cut_name(int(stone.get("cut", 0))), int(stone.get("carat", 1)), color_name]

func _block(parent: Node, heading: String, hl: Color) -> VBoxContainer:
	var block := DeepUi.vbox(parent, 5)
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(block, heading, DeepUi.DIM, hl, 12)
	return block

func _stone_body(body: VBoxContainer, unit: Dictionary, stone: Dictionary, hl: Color, wide: float) -> void:
	var id: String = str(stone.get("id", ""))
	var appraised: bool = bool(stone.get("appraised", false)) and not DeepStone.is_geode(stone)
	var grade := DeepUi.label(body, _grade_line(stone), 17, hl)
	grade.name = "GradeLine"
	grade.add_theme_font_override("font", DeepUi.bold_font())
	grade.clip_text = true
	grade.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	grade.custom_minimum_size.x = 0
	var place: Dictionary = DeepStone.rider_place(unit, id)
	var socket: int = _set_index(unit, id)
	if appraised:
		var skill: Dictionary = DeepStone.skill_of(stone)
		var trigger: Dictionary = skill.get("trigger", {"kind": "always"})
		var step: int = int(DeepStone.effective(stone, {}).cut_step)
		var fires := _block(body, "Fires on", hl)
		var row := DeepUi.hbox(fires, 10)
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", DeepUi.chip_style(DeepUi.SLATE_HI, 8.0, 3.0))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(chip)
		var marks := DeepUi.hbox(chip, 0)
		marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DiceIcons.build(marks, DeepPatterns.describe(trigger, step), 18.0, DeepUi.PAPER)
		DeepUi.wrap(fires, DeepPatterns.words(trigger, step), 14, WORDS, HORIZONTAL_ALIGNMENT_LEFT, wide)
		var does := _block(body, "Does", hl)
		DeepUi.effect_text(does, DeepStone.text(stone), 15, DeepUi.PAPER, true, wide)
	elif DeepStone.is_geode(stone):
		DeepUi.wrap(body, "Sealed. Nothing down here can open it: carry it up and the workshop cracks it for a stone better than the rock gives. It can be traded at a landing.", 14, WORDS, HORIZONTAL_ALIGNMENT_LEFT, wide)
	else:
		DeepUi.wrap(body, "Raw: not appraised yet. A merchant does it for pyrite, a landing for free; until then it cannot be set.", 14, WORDS, HORIZONTAL_ALIGNMENT_LEFT, wide)
	## Where it would go: a pip a socket (lit, unlit, no), and the words.
	var where := _block(body, "Sockets", hl)
	var line := DeepUi.hbox(where, 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var answers: Array = []
	for index in range(unit.get("rail", []).size()):
		answers.append(answer_for(unit, stone, index) if editable() else ("here" if socket == index or (not place.is_empty() and int(place.socket) == index) else "no"))
	var pips := Pips.new(answers)
	line.add_child(pips)
	DeepUi.wrap(line, _sockets_words(unit, stone, answers, socket, place), 14, WORDS, HORIZONTAL_ALIGNMENT_LEFT, wide - pips.custom_minimum_size.x - 12.0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## A rider: its place in the line, and moving it about.
	if not place.is_empty() and editable() and not DeepStone.is_locked(stone):
		var host: int = int(place.socket)
		var at: int = int(place.at)
		var riders: Array = DeepStone.riders_of(unit, host)
		if riders.size() > 1:
			var order := DeepUi.hbox(body, 6)
			DeepUi.label(order, "%d of %d in line" % [at + 1, riders.size()], 13, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if at > 0:
				DeepUi.quiet_button(order, "lift", "Earlier", func() -> void: _send({"kind": "socket", "stone_id": id, "index": host, "at": at - 1}, "dice_lock"), false, 13).custom_minimum_size.y = 36
			if at < riders.size() - 1:
				DeepUi.quiet_button(order, "descend", "Later", func() -> void: _send({"kind": "socket", "stone_id": id, "index": host, "at": at + 2}, "dice_lock"), false, 13).custom_minimum_size.y = 36
	DeepUi.spacer(body, false)
	## The one green action: set it where it would do best (or ride, or nothing).
	if editable():
		var target: int = _best_socket(unit, stone)
		if target >= 0 and socket < 0 and place.is_empty():
			var to: int = target
			## Where the socket would not light it, the key says so (December 5, 2026).
			var unlit: String = " · unlit" if not DeepStone.is_slotless(stone) and answer_for(unit, stone, to) == "unlit" else ""
			var go := DeepUi.go_button(body, "descend", ("Ride socket %d" if DeepStone.is_slotless(stone) else "Set in socket %d" + unlit) % (to + 1), func() -> void:
				_pick = ""
				_send({"kind": "socket", "stone_id": id, "index": to}, "dice_lock"))
			go.name = "Set"
			go.tooltip_text = "%s socket %d (or press a lit socket on the rail, or drag the stone onto it)" % ["Rides" if DeepStone.is_slotless(stone) else "Sets it in", to + 1]
			go.mouse_entered.connect(func() -> void: _flash_slot(to, true))
			go.mouse_exited.connect(func() -> void: _flash_slot(to, false))
	var quiet := DeepUi.hbox(body, 10)
	quiet.name = "PaneActions"
	if editable() and (socket >= 0 or not place.is_empty()) and not DeepStone.is_locked(stone):
		var out := DeepUi.quiet_button(quiet, "cross_out", "Take it out", func() -> void:
			_pick = ""
			if socket >= 0:
				_send({"kind": "unsocket", "index": socket}, "ui_back")
			else:
				_send({"kind": "unsocket", "stone_id": id}, "ui_back"), true, 14)
		out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		out.tooltip_text = "Back into the haul"
	## Sell: only at a stall, only a stone in the haul the scales would buy.
	var loose: bool = socket < 0 and place.is_empty()
	if loose and DeepDescent.at_stall(run) and not DeepStone.is_geode(stone) and not DeepStone.known_fragile(stone) and not bool(unit.get("downed", false)):
		## A stall pays in pyrite: the purse's nugget on it, not the workshop's coin (December 5, 2026).
		var sell := DeepUi.price_button(quiet, "Sell", DeepStone.sell_value(stone), func() -> void:
			_pick = ""
			_send({"kind": "sell", "stone_id": id}, "sell"), true, "ore")
		sell.name = "Sell"
		## On ink, as the pane's other quiet buttons stand.
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var worn: StyleBox = sell.get_theme_stylebox(state)
			if worn is DeepUi.PosterBox:
				var inked := worn.duplicate() as DeepUi.PosterBox
				inked.fill = DeepUi.SLATE_HI if state.begins_with("hover") or state == "pressed" else DeepUi.INK
				sell.add_theme_stylebox_override(state, inked)
		sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell.tooltip_text = "Sell it on the merchant's scales for %d pyrite" % DeepStone.sell_value(stone)
	var look := DeepUi.quiet_button(quiet, "loupe", "Its odds" if DeepStone.is_geode(stone) else "Look", func() -> void: Inspector.stone(stone), true, 14)
	look.name = "Look"
	look.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	look.tooltip_text = DeepUi.touch_words("Its full story (right-click any stone)")

func _sockets_words(unit: Dictionary, stone: Dictionary, answers: Array, socket: int, place: Dictionary) -> String:
	## What the pips say, in words.
	if socket >= 0:
		var sockets: Array = unit.get("sockets", [])
		var lit: bool = DeepStone.shows(stone, str(sockets[socket]) if socket < sockets.size() else DeepContent.SOCKET_RAINBOW)
		return "Set in socket %d%s." % [socket + 1, "" if lit else ", unlit: it fires but rings nothing"]
	if not place.is_empty():
		return "Riding socket %d: it fires right after its gem." % (int(place.socket) + 1)
	if DeepStone.is_geode(stone):
		return "A Geode is never set."
	if not bool(stone.get("appraised", false)):
		return "Appraise it before it can be set."
	if not editable():
		return _readonly_words()
	var lit: Array = []
	var unlit: Array = []
	var rides: Array = []
	for index in range(answers.size()):
		match str(answers[index]):
			"lit": lit.append(index + 1)
			"unlit": unlit.append(index + 1)
			"rides": rides.append(index + 1)
	if not rides.is_empty():
		return "Rides %s, firing right after its gem." % _socket_list(rides)
	if lit.is_empty() and unlit.is_empty():
		var reasons: Dictionary = {}
		for index in range(answers.size()):
			var why: String = DeepDescent.socket_refusal(unit, stone, index)
			if not why.is_empty():
				reasons[why] = true
		return "It fits no socket: %s." % ", ".join(reasons.keys()) if not reasons.is_empty() else "It fits no socket."
	var out: String = ""
	if not lit.is_empty():
		out = "Lit in %s." % _socket_list(lit)
	if not unlit.is_empty():
		out += (" " if not out.is_empty() else "") + "In %s it fires but rings nothing." % _socket_list(unlit, false)
	var dup: String = DeepDescent.rail_duplicate(unit, stone)
	if not dup.is_empty():
		out += " Only in place of the one on the rail: %s." % dup
	return out

static func _socket_list(numbers: Array, named: bool = true) -> String:
	## "sockets 3 to 6", "socket 2", "1 and 2", "sockets 1, 3, and 5".
	var lead: String = ("socket " if numbers.size() == 1 else "sockets ") if named else ""
	if numbers.size() == 1:
		return lead + str(numbers[0])
	var run_of: bool = true
	for k in range(1, numbers.size()):
		if int(numbers[k]) != int(numbers[k - 1]) + 1:
			run_of = false
	if run_of and numbers.size() > 2:
		return "%s%d to %d" % [lead, int(numbers[0]), int(numbers[-1])]
	return lead + DeepUi.series(numbers.map(func(n: Variant) -> String: return str(int(n))))

func _best_socket(unit: Dictionary, stone: Dictionary) -> int:
	## Where Set puts a stone: an empty socket that lights it, else any empty one, else in place of
	## the stone of its own skill on the rail; a Void gem rides the first socket that takes it.
	var rail: Array = unit.get("rail", [])
	if DeepStone.is_geode(stone) or not bool(stone.get("appraised", false)):
		return -1
	var best: int = -1
	var rank: int = 0
	for index in range(rail.size()):
		var said: String = answer_for(unit, stone, index)
		var here: int = 0
		if said == "rides":
			here = 4
		elif said == "lit" and rail[index] == null:
			here = 3
		elif said == "unlit" and rail[index] == null:
			here = 2
		elif said in ["lit", "unlit"] and rail[index] is Dictionary and str(rail[index].get("skill", "")) == str(stone.get("skill", "")):
			here = 1
		if here > rank:
			rank = here
			best = index
		if rank == 4:
			break
	return best

func _flash_slot(index: int, on: bool) -> void:
	## The socket the green action names lifts while it is pointed at.
	for slot in _slots:
		if int(slot.index) == index and is_instance_valid(slot.card):
			(slot.card as SocketCard).hot = on
			(slot.card as SocketCard).queue_redraw()

func _die_body(body: VBoxContainer, unit: Dictionary, die: Dictionary, hl: Color, wide: float) -> void:
	var line := DeepUi.label(body, _range_words(die), 17, hl)
	line.add_theme_font_override("font", DeepUi.bold_font())
	var faces := _block(body, "Faces", hl)
	faces_row(faces, die, 22)
	var said: Array = []
	var pattern: String = str(die.get("pattern", ""))
	if not pattern.is_empty():
		said.append(["pick", "%s: %s" % [DeepDice.pattern_name(pattern), str(DeepContent.pattern(pattern).get("text", ""))], DeepUi.INFO])
	var material: String = str(die.get("material", ""))
	if not material.is_empty():
		said.append(["spark", "%s: %s" % [DeepDice.material_name(material), str(DeepContent.material(material).get("text", ""))], DiceIcons.die_palette(die).body])
	for entry in DeepDice.etchings(die):
		var kind: String = str(entry.kind)
		said.append(["spark", "%s: %s" % [DeepDice.etching_name(kind), str(DeepContent.etching(kind).get("text", ""))], DiceIcons.face_kind_tint(kind)])
	if not said.is_empty():
		var made := _block(body, "Worked", hl)
		for entry in said:
			var row := DeepUi.stat(made, str(entry[0]), str(entry[1]), entry[2], 13)
			var words: Label = row.get_node_or_null("Value")
			if words != null:
				words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				words.custom_minimum_size.x = wide - 30.0
	var at: int = unit.get("dice", []).find(die)
	if at >= 0:
		DeepUi.stat(body, "check", "Rolling in slot %d" % (at + 1), DeepUi.GO_HI, 14)
	DeepUi.spacer(body, false)
	var quiet := DeepUi.hbox(body, 10)
	quiet.name = "PaneActions"
	var look := DeepUi.quiet_button(quiet, "loupe", "Look", func() -> void: Inspector.die(die), true)
	look.name = "Look"
	look.size_flags_horizontal = Control.SIZE_EXPAND_FILL

# --- wiring ------------------------------------------------------------------------------------

func _send(cmd: Dictionary, sound: String) -> void:
	DeepAudio.play(sound, {"volume": 0.8})
	command.emit(cmd)

func _wire(control: Control, data: Dictionary, preview: Callable, accepts: Callable, drop: Callable, card: Control = null) -> void:
	## Make a control something that can be dragged (when `data` is given) and something that
	## can be dropped on (when `accepts` is given). A socket card answers a drag itself.
	var drag_func: Callable = Callable()
	if not data.is_empty():
		drag_func = func(_at: Vector2) -> Variant:
			var shown: Control = preview.call()
			shown.modulate = Color(1, 1, 1, 0.85)
			control.set_drag_preview(DeepUi.held(shown))
			DeepAudio.play("die_pick", {"gap": 0.0, "volume": 0.7})
			return data
	var can_func: Callable = Callable()
	var drop_func: Callable = Callable()
	if accepts.is_valid():
		can_func = func(_at: Vector2, incoming: Variant) -> bool: return incoming is Dictionary and bool(accepts.call(incoming))
		drop_func = func(_at: Vector2, incoming: Variant) -> void: drop.call(incoming)
		_targets.append({"node": control, "accepts": accepts, "card": card})
	control.set_drag_forwarding(drag_func, can_func, drop_func)

# --- drawn pieces ------------------------------------------------------------------------------

class DrawerBack extends Control:
	## The drawer's ground: ink, its left end leaning, a gold edge along it (on the phone a sheet
	## of ink with a thin gold edge).
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if DeepUi.phone:
			draw_rect(Rect2(Vector2.ZERO, size), DeepUi.INK)
			draw_rect(Rect2(Vector2.ZERO, Vector2(DeepUi.pt(3), h)), DeepUi.GOLD)
			return
		var lean: float = EDGE_LEAN * h / 820.0
		draw_colored_polygon(PackedVector2Array([Vector2(lean + EDGE, 0), Vector2(w, 0), Vector2(w, h), Vector2(EDGE, h)]), DeepUi.INK)
		draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(lean + EDGE, 0), Vector2(EDGE, h), Vector2(0, h)]), DeepUi.GOLD)

class Diamond extends CenterContainer:
	## A badge: a gold diamond with an ink edge and the place's mark in ink.
	var glyph: String = ""
	func _init(edge: float, mark: String) -> void:
		custom_minimum_size = Vector2(edge, edge)
		glyph = mark
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := DeepUi.icon(self, mark, edge * 0.42, DeepUi.INK)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = size.x * 0.5
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), DeepUi.INK)
		r -= maxf(2.0, size.x * 0.06)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), DeepUi.GOLD)

class Track extends Control:
	## A switch's track: gold with an ink knob at its right when on, slate with a pale knob at its
	## left when off.
	var on: bool = false
	func _init(lit: bool) -> void:
		on = lit
		custom_minimum_size = Vector2(DeepUi.pt(22), DeepUi.pt(14)) if DeepUi.phone else Vector2(30, 18)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var h: float = size.y
		var r: float = h * 0.5
		var tone: Color = DeepUi.GOLD if on else DeepUi.LINE
		draw_circle(Vector2(r, r), r, tone, true, -1.0, true)
		draw_circle(Vector2(size.x - r, r), r, tone, true, -1.0, true)
		draw_rect(Rect2(r, 0, size.x - h, h), tone)
		var knob: float = r - maxf(2.0, h * 0.17)
		draw_circle(Vector2(size.x - r if on else r, r), knob, DeepUi.INK if on else DeepUi.MUTED, true, -1.0, true)

class Pips extends Control:
	## A pip a socket: green where the stone would be lit, an outline where it would be unlit,
	## the Void's blue where it would ride, gold where it is now, dark where it will not go.
	var answers: Array = []
	func _init(said: Array) -> void:
		answers = said
		var step: float = DeepUi.pt(7) if DeepUi.phone else 12.0
		custom_minimum_size = Vector2(maxf(step, float(answers.size()) * step), DeepUi.pt(14) if DeepUi.phone else 22.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var step: float = size.x / maxf(1.0, float(answers.size()))
		var w: float = step - 3.0
		for k in range(answers.size()):
			var x: float = float(k) * step
			var quad := PackedVector2Array([Vector2(x + 2.0, 0), Vector2(x + w, 0), Vector2(x + w - 2.0, size.y), Vector2(x, size.y)])
			match str(answers[k]):
				"lit":
					draw_colored_polygon(quad, DeepUi.GO_HI)
				"rides":
					draw_colored_polygon(quad, Color("b9d2ff"))
				"here":
					draw_colored_polygon(quad, DeepUi.GOLD_HI)
				"unlit":
					var closed := PackedVector2Array(quad)
					closed.append(quad[0])
					draw_polyline(closed, DeepUi.MUTED, 1.5, true)
				_:
					draw_colored_polygon(quad, DeepUi.LINE)

class PaneBack extends Control:
	## The reading pane's ground: a leaning plate with a hard shadow in the stone's own shade,
	## the stone's color across its head with halftone dots, ink under it.
	var tone: Color
	var shade: Color
	var head: float = 196.0
	func _init(field: Color, dark: Color) -> void:
		tone = field
		shade = dark
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	func _draw() -> void:
		var lean: float = 9.0
		var r := Rect2(Vector2.ZERO, size - Vector2(8, 8))
		var plate: PackedVector2Array = DockLook.lean_quad(r, lean)
		draw_colored_polygon(DockLook.shifted(plate, Vector2(8, 8)), shade)
		draw_colored_polygon(plate, DeepUi.SLATE)
		var cut: float = lean * (1.0 - head / maxf(1.0, r.size.y))
		var top := PackedVector2Array([Vector2(lean, 0), Vector2(r.end.x, 0), Vector2(r.end.x - lean + cut, head), Vector2(cut, head)])
		draw_colored_polygon(top, tone)
		DockLook.dots(self, top, 0.9)
		var closed := PackedVector2Array(plate)
		closed.append(plate[0])
		draw_polyline(closed, tone, 3.0, true)

class HaulTile extends Control:
	## A stone in the haul (QF-Bag's tile): slate, its foot a bar of its color; picked, the whole
	## tile in its color with dots and a hard shadow of its shade. Pressed (a click, Enter or a
	## tap), it calls `pressed_by`.
	const DEPTH: float = 6.0
	var tone: Color
	var shade: Color
	var picked: bool = false
	var hot: bool = false
	var pressed_by: Callable = Callable()
	func _init(field: Color, dark: Color, edge: Vector2) -> void:
		tone = field
		shade = dark
		custom_minimum_size = edge
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		mouse_entered.connect(func() -> void:
			hot = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			hot = false
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Rect2(Vector2.ZERO, size).has_point(event.position):
			if not Tips.held(self) and pressed_by.is_valid():
				accept_event()
				pressed_by.call()
		elif event.is_action_pressed("ui_accept") and pressed_by.is_valid():
			accept_event()
			pressed_by.call()
	func _draw() -> void:
		var lean: float = DeepUi.pt(3) if DeepUi.phone else 6.0
		var r := Rect2(Vector2.ZERO, size - Vector2(DEPTH, DEPTH))
		var quad: PackedVector2Array = DockLook.lean_quad(r, lean)
		if picked:
			draw_colored_polygon(DockLook.shifted(quad, Vector2(DEPTH, DEPTH)), shade)
			draw_colored_polygon(quad, tone)
			DockLook.dots(self, quad, 0.9)
		else:
			draw_colored_polygon(quad, DeepUi.SLATE_HI if hot else DeepUi.SLATE)
			var bar: float = DeepUi.pt(2) if DeepUi.phone else 4.0
			draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + lean * bar / r.size.y, r.end.y - bar), Vector2(r.end.x - lean + lean * bar / r.size.y, r.end.y - bar), Vector2(r.end.x - lean, r.end.y), Vector2(r.position.x, r.end.y)]), tone)
		if has_focus():
			var ring: PackedVector2Array = DockLook.lean_quad(r.grow(3.0), lean)
			var closed := PackedVector2Array(ring)
			closed.append(ring[0])
			draw_polyline(closed, DeepUi.PAPER, 2.0, true)

class SocketCard extends PanelContainer:
	## A socket on the bench, drawn as the dock's own card (DockLook.draw_card): `spot` is its
	## picture field (the stone stands in `middle`), `words` the foot under it. `answer` is what it
	## says to the stone held: "lit" (awake, a green edge, a Lit tab), "unlit" (an Unlit tab),
	## "rides" (a Rides tab in the Void's blue), "here" (a gold edge) or "no" (drained, dark).
	var look: Dictionary = {}
	var answer: String = ""
	var picked: bool = false
	var hot: bool = false
	var spot: Control = null
	var middle: CenterContainer = null
	var words: VBoxContainer = null
	var tab_half: float = 10.0
	var pressed_by: Callable = Callable()
	func _init(card_look: Dictionary, edge: Vector2) -> void:
		look = card_look
		var phone: bool = DeepUi.phone
		tab_half = DeepUi.pt(6) if phone else 10.0
		custom_minimum_size = edge + Vector2(0, tab_half)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		var inset: float = DeepUi.pt(3) if phone else 6.0
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = inset
		empty.content_margin_right = inset + DockLook.CARD_SHADOW_AWAKE
		empty.content_margin_top = inset
		empty.content_margin_bottom = inset + DockLook.CARD_SHADOW_AWAKE + tab_half
		add_theme_stylebox_override("panel", empty)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(column)
		spot = Control.new()
		spot.name = "Spot"
		spot.custom_minimum_size = Vector2(0, DeepUi.pt(40) if phone else 80.0)
		spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(spot)
		middle = CenterContainer.new()
		middle.name = "Middle"
		middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		spot.add_child(middle)
		words = VBoxContainer.new()
		words.add_theme_constant_override("separation", 2)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_vertical = Control.SIZE_EXPAND_FILL
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(words)
		mouse_entered.connect(func() -> void:
			hot = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			hot = false
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
	func set_answer(said: String) -> void:
		if said == answer:
			return
		answer = said
		words.modulate = Color(1, 1, 1, 0.42) if said == "no" else Color.WHITE
		middle.modulate = Color(1, 1, 1, 0.5) if said == "no" else Color.WHITE
		queue_redraw()
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Rect2(Vector2.ZERO, size).has_point(event.position):
			if not Tips.held(self) and pressed_by.is_valid():
				accept_event()
				pressed_by.call()
		elif event.is_action_pressed("ui_accept") and pressed_by.is_valid():
			accept_event()
			pressed_by.call()
	func face() -> Rect2:
		return Rect2(Vector2(3, 3), size - Vector2(6, 6) - Vector2(DockLook.CARD_SHADOW_AWAKE, DockLook.CARD_SHADOW_AWAKE + tab_half))
	func _draw() -> void:
		var rect: Rect2 = face()
		var drawn: Dictionary = look.duplicate()
		drawn["field"] = spot.position.y + spot.size.y - rect.position.y + (DeepUi.pt(2) if DeepUi.phone else 4.0)
		drawn["hot"] = hot
		drawn["focus"] = has_focus()
		match answer:
			"lit", "rides":
				drawn["state"] = "awake" if str(look.get("state", "")) != "empty" else "empty"
				drawn["unlit"] = false
			"unlit":
				drawn["unlit"] = false
			"no":
				drawn["state"] = "asleep"
				drawn["unlit"] = false
		## A gem set unlit says so on the bench's own tab across the card's foot, where an answer's
		## stands, not on the dock's tab inside the foot: there it stood over the gem's trigger
		## (December 5, 2026: "Unlit" over Strike's "⊟↑×3").
		var set_unlit: bool = bool(drawn.get("unlit", false)) and answer in ["", "here"]
		if set_unlit:
			drawn["unlit"] = false
		DockLook.draw_card(self, rect, drawn)
		var ring: Color = Color(0, 0, 0, 0)
		match answer:
			"lit": ring = DeepUi.GO_HI
			"rides": ring = Color("b9d2ff")
			"here": ring = DeepUi.GOLD_HI
		if picked and answer == "":
			ring = DeepUi.GOLD_HI
		if ring.a > 0.0:
			DockLook.outline(self, DockLook.cut_rect(rect.grow(4.0), 0.0), ring, 3.0)
		match answer:
			"lit": _tab(rect, "Lit", DeepUi.GO_HI, DeepUi.INK, Color(0, 0, 0, 0))
			"unlit": _tab(rect, "Unlit", DeepUi.INK, DeepUi.MUTED, DeepUi.DIM)
			"rides": _tab(rect, "Rides", Color("b9d2ff"), DeepUi.INK, Color(0, 0, 0, 0))
		if set_unlit:
			_tab(rect, "Unlit", DeepUi.INK, DeepUi.MUTED, DeepUi.DIM)
	func _tab(rect: Rect2, said: String, fill: Color, ink: Color, edge: Color) -> void:
		## The answer on a tab across the card's foot.
		var font: Font = DeepUi.bold_font()
		var px: int = DeepUi.readable(11 if DeepUi.phone else 13)
		var text_w: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var wide: float = text_w + (DeepUi.pt(10) if DeepUi.phone else 22.0)
		var tall: float = float(px) + (DeepUi.pt(3) if DeepUi.phone else 6.0)
		var box := Rect2(Vector2(rect.get_center().x - wide * 0.5, rect.end.y - tall * 0.5), Vector2(wide, tall))
		var capsule := StyleBoxFlat.new()
		capsule.bg_color = fill
		capsule.border_color = edge
		capsule.set_border_width_all(1 if edge.a > 0.0 else 0)
		capsule.set_corner_radius_all(int(tall * 0.5))
		draw_style_box(capsule, box)
		draw_string(font, Vector2(box.position.x + (wide - text_w) * 0.5, box.position.y + (tall + font.get_ascent(px) - font.get_descent(px)) * 0.5), said, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
