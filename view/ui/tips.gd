extends RefCounted
## Instant tooltips, anchored to the thing they explain. The engine's own tooltip appears
## where the pointer is, after a wait, and says one string; these appear the moment the
## pointer arrives, over (or under) the control itself, and can hold anything: a gem's
## pictograph and keyword-colored text, a die's faces, a creature's move. One plate shows at
## a time. It goes when the pointer leaves, and it is never pinned.
##
## `attach(control, build)` wires a control; `build` is called on every show and returns
## the plate's content. A plate built with `keep` stays while the pointer is on the plate
## itself, so a number inside it can be hovered for its working.

const Plate = preload("res://view/ui/tip_plate.gd")

## How long a plate takes to come and go, in seconds (the review's 90 ms in, 60 ms out).
const FADE_IN: float = 0.09
const FADE_OUT: float = 0.06
## The gap between a plate and the thing it is anchored to.
const GAP: float = 10.0

static var _plate: Plate = null
## A smaller plate beside the first, opened from something inside it (a number's working).
static var _sub: Plate = null
static var _layer: CanvasLayer = null
static var _anchor: Control = null
## Controls told to hush until the pointer leaves them (a click closed their plate).
static var _hushed: Dictionary = {}
## How long a finger rests on a thing before its plate comes up, on a touch screen.
const LONG_PRESS: float = 0.42
## A press being held, waiting to become a long-press: its control's id and a token.
static var _press_id: int = 0
static var _press_token: int = 0

## The phone's card (docs/PHONE_UI.md, board sys-touch): what a plate says, on a panel down the
## right side of the screen, its foot a Details button (what a right-click does) and Close.
static var _sheet: PanelContainer = null
static var _sheet_catch: Control = null
static var _sheet_of: Control = null
static var _sheet_sub: PanelContainer = null
## Where the card may stand, from the top and from the foot of the screen, in canvas pixels:
## a screen with a strip and a dock answers it (Vector2(top, foot)); with no answer the card
## runs the height of the screen.
static var bounds: Callable = Callable()
## The card's width, without the phone's own margin at the side (290 points).
const SHEET_WIDTH: float = 580.0

static func attach(control: Control, build: Callable, opts: Dictionary = {}) -> void:
	## Wires a control. `opts`: `tone` (the plate's outline color), `keep` (the plate takes the
	## pointer), `below` (hang it under the control instead of over it), `over` (a control whose
	## top the plate keeps over as well: a dock the thing stands on), `width` (a fixed
	## plate width). A control wired here has no engine tooltip of its own.
	if control == null:
		return
	control.tooltip_text = ""
	if control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	control.set_meta("tip_build", build)
	control.set_meta("tip_opts", opts)
	if bool(control.get_meta("tip_wired", false)):
		return
	control.set_meta("tip_wired", true)
	control.mouse_entered.connect(func() -> void: _enter(control))
	control.mouse_exited.connect(func() -> void: _leave(control))
	control.gui_input.connect(func(event: InputEvent) -> void:
		## A press closes the plate until the pointer comes back: what was clicked is now
		## more interesting than what it said. On a touch screen there is no hover: a finger
		## held on the thing brings its plate up, and lifting it puts the plate away.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _touch():
			if event.pressed:
				control.set_meta("tip_held", false)
				control.set_meta("tip_press_at", event.position)
				_long_press(control)
			else:
				_press_id = 0
				if _anchor == control:
					hide_now()
			return
		## A finger that moves on is scrolling or dragging, not holding.
		if event is InputEventMouseMotion and _press_id == control.get_instance_id() and event.position.distance_to(control.get_meta("tip_press_at", event.position)) > HOLD_SLIP:
			_press_id = 0
			return
		## The pointer moving on this control while the plate up is another's that it is not
		## over (a quick jump across rows sends the enter to the row it crossed, or the page
		## moved under a resting pointer): the plate is this control's from the first motion
		## (X10, November 13, 2026). Not once a click has hushed it.
		if event is InputEventMouseMotion and event.button_mask == 0:
			_reanchor(control, event.global_position)
			return
		if event is InputEventMouseButton and event.pressed:
			_hushed[control.get_instance_id()] = true
			if _anchor == control:
				hide_now())
	## Keyboard and gamepad: a thing with the focus shows its plate, as one under the pointer does.
	## Not the focus a click gives it: what was clicked is hushed until the pointer leaves.
	control.focus_entered.connect(func() -> void:
		if not DeepUi.headless() and not DeepUi.phone and control.is_visible_in_tree() and not _hushed.has(control.get_instance_id()):
			_show(control, true))
	control.focus_exited.connect(func() -> void:
		if _anchor == control:
			hide_now())
	control.tree_exiting.connect(func() -> void:
		if _sheet_of == control:
			close_sheet()
		if _anchor == control:
			hide_now())
	control.visibility_changed.connect(func() -> void:
		if _anchor == control and not control.is_visible_in_tree():
			hide_now())

static func adopt_engine_tooltips(tree: SceneTree) -> void:
	## Every plain `tooltip_text` in the game gets the same instant plate: the engine's own
	## tooltip waits a beat however the delay is set. A control is taken over the first time
	## the pointer enters it, so menus and pages need no wiring of their own.
	tree.node_added.connect(func(node: Node) -> void:
		if node is Control and not bool(node.get_meta("tip_wired", false)):
			(node as Control).mouse_entered.connect(func() -> void: _adopt(node as Control), CONNECT_ONE_SHOT))

static func _adopt(control: Control) -> void:
	if not is_instance_valid(control) or control.tooltip_text.is_empty() or bool(control.get_meta("tip_wired", false)):
		return
	## A mark inside something that says the same (the strip's pyrite pill and its coin) is the
	## pill's: its plate stands off the pill, not off the mark, where it hung over the pill's own
	## foot (the UI audit, December 9, 2026).
	## The outermost that says the same, within three steps: the pill, not the row of its mark.
	var outer: Control = null
	var up: Node = control.get_parent()
	for _step in range(3):
		if up is Control and ((up as Control).tooltip_text == control.tooltip_text or str(up.get_meta("tip_said", "")) == control.tooltip_text):
			outer = up as Control
		up = up.get_parent() if up != null else null
	if outer != null:
		control.tooltip_text = ""
		if not bool(outer.get_meta("tip_wired", false)):
			attach(outer, _adopted_build(outer))
		if _anchor != outer:
			_enter(outer)
		return
	attach(control, _adopted_build(control))
	_enter(control)

static func _adopted_build(control: Control) -> Callable:
	## A plate saying the control's own `tooltip_text`, read again each time it comes up.
	var said: String = control.tooltip_text
	## Marked so the hold's ring knows whether a hold on it says anything (`_hold_says`).
	control.set_meta("tip_adopted", true)
	control.set_meta("tip_said", said)
	return func() -> Control:
		if not control.tooltip_text.is_empty():
			said = control.tooltip_text
			control.set_meta("tip_said", said)
			control.tooltip_text = ""
		if said.is_empty():
			return null
		var words: String = DeepUi.touch_words(said)
		if DeepUi.phone:
			words = _unheld(words)
			if words.is_empty():
				return null
		if bool(control.get_meta("tip_head", false)):
			return headed_plate(words)
		var Plates = load("res://view/ui/plates.gd")
		var box: Control = Plates.plate(280.0)
		var rtl: RichTextLabel = DeepUi.effect_text(box, words, 12, DeepUi.PAPER)
		## Words that do not need the plate's width get a plate as wide as they are: "The menu
		## (Esc)" stood on a slab a gem card's width, and Reroll's over half the tray's dice (the
		## UI audit, December 9, 2026). The phone's card has its own width.
		if not DeepUi.phone:
			box.custom_minimum_size.x = minf(box.custom_minimum_size.x, words_wide(rtl, words))
		return box

static func head_first(control: Control, text: Variant = null) -> Control:
	## A plain tooltip in the one plate form (the owner's I-P1 A, December 10, 2026): the first line
	## of what the control says is its plate's name, as every plate of a thing in a run has one,
	## and the rest its words. "Name: words" heads the words with the name; "Name · kind" puts the
	## kind in small capitals after it; "Name:" alone is the name. `text`, when given, is set as the
	## control's tooltip (what the plate reads, each time it comes up, as any plain tooltip).
	if control == null:
		return control
	if text is String:
		control.tooltip_text = text
	control.set_meta("tip_head", true)
	return control

static func says(control: Control, text: String) -> Control:
	## A plain tooltip on a control that takes no pointer of its own (a mark inside a plate): it
	## takes the pointer as far as passing it on, so its own plate comes up over it.
	if control == null:
		return control
	control.tooltip_text = text
	if control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	return control

static func headed_plate(words: String) -> Control:
	## The plate `head_first` asks for, from the words it says (see there).
	var lines: Array = Array(words.split("\n"))
	var first: String = str(lines.pop_front()).strip_edges()
	var title: String = first
	var small: String = ""
	var colon: int = first.find(": ")
	if colon > 0 and not first.left(colon).contains(" · "):
		title = first.left(colon)
		var after: String = first.substr(colon + 2)
		lines.push_front(after.left(1).to_upper() + after.substr(1))
	elif first.contains(" · "):
		title = first.get_slice(" · ", 0)
		small = first.substr(title.length() + 3)
	elif first.ends_with(":"):
		title = first.trim_suffix(":")
	var Plates = load("res://view/ui/plates.gd")
	var box: VBoxContainer = Plates.plate(280.0)
	Plates.head(box, title, small, DeepUi.PAPER)
	if not lines.is_empty():
		DeepUi.effect_text(box, "\n".join(lines), 12, DeepUi.PAPER)
	return box

## Room kept beside words measured by `words_wide`, for the face's rounding.
const WORDS_SLACK: float = 6.0

static func words_wide(rtl: RichTextLabel, words: String) -> float:
	## How wide `words` stand in `rtl`'s face, the widest line, with the Resonance mark the kit
	## sets after the word (DeepUi.push_effect_text).
	var face: Font = rtl.get_theme_font("normal_font")
	var px: int = rtl.get_theme_font_size("normal_font_size")
	if face == null or px <= 0:
		return INF
	var mark: float = 13.0 + face.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var widest: float = 0.0
	for line in words.split("\n"):
		var marks: int = line.to_lower().count("resonan")
		widest = maxf(widest, face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + marks * mark)
	return ceilf(widest + WORDS_SLACK)

static func _unheld(text: String) -> String:
	## A desk's tooltip as the phone's card: the card is what a hold opens, so a line telling the
	## finger to hold ("Hold for details", "· hold for its close look") is dropped; the card's
	## own Details is that (December 5, 2026). Nothing left: the hold goes straight to its action.
	var lines: Array = []
	for line in text.split("\n"):
		var parts: Array = []
		for part in str(line).split(" · "):
			if not str(part).strip_edges().to_lower().begins_with("hold for"):
				parts.append(part)
		var kept: String = " · ".join(parts).strip_edges()
		if not kept.is_empty():
			lines.append(kept)
	return "\n".join(lines)

## How far a held finger may drift, in canvas pixels, before the hold is a drag instead.
const HOLD_SLIP: float = 14.0

static func hold(control: Control, action: Callable) -> void:
	## On a touch screen a finger held on the control does what a right-click does on a desk:
	## `action`, usually the close look, in place of the plate the hold would otherwise bring
	## up (the close look says everything the plate does, and a phone has no right button).
	## An action that returns false has declined, and the plate comes up instead. A control
	## wired for nothing else is wired here, with a plate for its `tooltip_text` if it has one.
	## The action may read where the finger came down from the control's `tip_press_at` meta.
	if control == null:
		return
	control.set_meta("tip_hold", action)
	if not bool(control.get_meta("tip_wired", false)):
		attach(control, _adopted_build(control))

static func cancel_press(control: Control) -> void:
	## A press on the control that something else has taken (a hold that fills it, HoldPress):
	## its long press brings nothing up.
	if control != null and _press_id == control.get_instance_id():
		_press_id = 0

static func held(control: Control) -> bool:
	## Whether the press on the control now ending (or the last one) was held long enough to
	## become its hold action: the release that follows one is not a click.
	return bool(control.get_meta("tip_held", false))

static func _touch() -> bool:
	## The phone layout is held to a finger's rules wherever it runs (a desk window started with
	## `--phone` too, where holds were dead: no hover, and no touch screen to start a hold), as
	## creature_look, home_parts, the inspector and the kit already ask (November 20, 2026).
	return DeepUi.phone or DisplayServer.is_touchscreen_available()

static func _long_press(control: Control) -> void:
	## Starts the wait; the plate comes up if the finger is still down on the thing after it.
	_press_token += 1
	var token: int = _press_token
	var id: int = control.get_instance_id()
	_press_id = id
	if not control.is_inside_tree():
		return
	## A tap often frees the control (its screen closes) before the wait is up. It is held by a
	## weak reference: a lambda that captured it outright printed "Lambda capture was freed"
	## every time (November 20, 2026), and a release export does not check for freed objects.
	var held_ref: WeakRef = weakref(control)
	_ring_for(control, token, id)
	control.get_tree().create_timer(LONG_PRESS).timeout.connect(func() -> void:
		var pressed: Control = held_ref.get_ref() as Control
		if token != _press_token or _press_id != id or pressed == null or not pressed.is_visible_in_tree():
			## A press whose control was freed or hidden (a list built again under a drag) is over:
			## left standing, its ring stayed on screen for good (December 5, 2026).
			if token == _press_token and _press_id == id:
				_press_id = 0
			return
		var action: Callable = pressed.get_meta("tip_hold", Callable())
		if DeepUi.phone:
			_press_id = 0
			if open_sheet(pressed):
				pressed.set_meta("tip_held", true)
				return
			if action.is_valid():
				var said: Variant = action.call()
				if not (said is bool and not said):
					pressed.set_meta("tip_held", true)
			return
		if action.is_valid():
			var answer: Variant = action.call()
			if not (answer is bool and not answer):
				_press_id = 0
				pressed.set_meta("tip_held", true)
				hide_now()
				return
		_show(pressed))

## The hold's ring (the phone pass, H4, December 3, 2026): from this long into a finger's press
## a small ring fills around it, full when the card opens, so a hold can be found.
const RING_FROM: float = 0.15

static func _ring_for(control: Control, token: int, id: int) -> void:
	## A ring around the finger, on the plates' layer, for a press that a hold would answer.
	if DeepUi.headless() or not _hold_says(control):
		return
	var at: Vector2 = control.get_global_transform_with_canvas() * Vector2(control.get_meta("tip_press_at", control.size * 0.5))
	var ring := HoldRing.new()
	var pressed_ref: WeakRef = weakref(control)
	ring.alive = func() -> bool:
		## A drag that starts takes the press (its moves no longer reach the control, so the
		## slip never ends it), and a control freed or hidden ends it: the ring goes with either
		## (December 5, 2026: it stayed stuck after a stone was dragged into a socket).
		var pressed: Control = pressed_ref.get_ref() as Control
		if _press_id == id and (pressed == null or not pressed.is_visible_in_tree() or (pressed.is_inside_tree() and pressed.get_viewport().gui_is_dragging())):
			_press_id = 0
		return token == _press_token and _press_id == id
	ring.radius = DeepUi.pt(30.0) if DeepUi.phone else 34.0
	ring.width = DeepUi.pt(3.5) if DeepUi.phone else 5.0
	ring.centre = at
	_layer_for(control).add_child(ring)

static func _hold_says(control: Control) -> bool:
	## Whether a hold on it opens anything: an action of its own, a plate of its own, or a
	## tooltip taken over that says something (one with nothing to say gets no ring).
	if (control.get_meta("tip_hold", Callable()) as Callable).is_valid():
		return true
	if not bool(control.get_meta("tip_adopted", false)):
		return true
	return not control.tooltip_text.is_empty() or not str(control.get_meta("tip_said", "")).is_empty()

class HoldRing extends Control:
	## Drawn from RING_FROM to LONG_PRESS on the real clock: an ink ring with a gold arc filling it
	## from the top, clockwise. It goes the moment the press does (lifted, slid off, taken by
	## something else); at full it swells and fades as the card comes up.
	var alive: Callable = Callable()
	var radius: float = 34.0
	var width: float = 5.0
	var centre: Vector2 = Vector2.ZERO
	var _born: int = 0
	var _popped: float = -1.0

	func _ready() -> void:
		_born = Time.get_ticks_msec()
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var side: float = (radius + width) * 2.0 + 8.0
		size = Vector2(side, side)
		position = centre - size * 0.5
		pivot_offset = size * 0.5
		modulate.a = 0.0

	func _process(delta: float) -> void:
		var held: float = float(Time.get_ticks_msec() - _born) / 1000.0
		if _popped >= 0.0:
			_popped += delta
			scale = Vector2.ONE * (1.0 + _popped * 1.6)
			modulate.a = maxf(0.0, 1.0 - _popped / 0.14)
			if _popped >= 0.14:
				queue_free()
			return
		var on: bool = alive.is_valid() and bool(alive.call())
		if not on:
			## Let go at (or a frame from) full: the card is coming up, the ring pops.
			if held >= LONG_PRESS - 0.05:
				_popped = 0.0
				queue_redraw()
			else:
				queue_free()
			return
		modulate.a = clampf((held - RING_FROM) / 0.06, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		var held: float = float(Time.get_ticks_msec() - _born) / 1000.0
		var fill: float = 1.0 if _popped >= 0.0 else clampf((held - RING_FROM) / (LONG_PRESS - RING_FROM), 0.0, 1.0)
		var mid: Vector2 = size * 0.5
		draw_arc(mid, radius, 0.0, TAU, 48, Color(DeepUi.INK, 0.6), width + 3.0, true)
		draw_arc(mid, radius, 0.0, TAU, 48, Color(DeepUi.PAPER, 0.22), width, true)
		if fill > 0.0:
			draw_arc(mid, radius, -PI * 0.5, -PI * 0.5 + TAU * fill, maxi(4, int(48.0 * fill)), DeepUi.ACCENT_HI, width, true)

static func refresh(control: Control) -> void:
	## A control whose plate is up has something new to say: it is built again in place.
	if _sheet_of == control and _sheet != null and is_instance_valid(_sheet):
		open_sheet(control)
		return
	if _anchor == control and _plate != null and is_instance_valid(_plate):
		_show(control)

static func showing(control: Control) -> bool:
	if _sheet_of == control and _sheet != null and is_instance_valid(_sheet):
		return true
	return _anchor == control and _plate != null and is_instance_valid(_plate) and _plate.visible

# --- the phone's card ----------------------------------------------------------------------------

static func open_sheet(control: Control) -> bool:
	## Brings up the card for `control` (what its plate says), or builds it again in place.
	## False, with nothing shown, when it has nothing to say.
	var build: Callable = control.get_meta("tip_build", Callable())
	var content: Variant = build.call() if build.is_valid() else null
	if not content is Control:
		return false
	close_sheet()
	var layer: CanvasLayer = _layer_for(control)
	## A tap anywhere off the card puts it away (and does nothing else).
	var catch := Control.new()
	catch.name = "SheetCatch"
	catch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catch.mouse_filter = Control.MOUSE_FILTER_STOP
	catch.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close_sheet())
	layer.add_child(catch)
	_sheet_catch = catch
	var room: Vector2 = Vector2.ZERO
	if bounds.is_valid():
		var asked: Variant = bounds.call()
		if asked is Vector2:
			room = asked
	var sheet := PanelContainer.new()
	sheet.name = "Sheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	## On the side of the screen away from the thing held (the owner's I-P3 A, December 10, 2026):
	## down the right it stood over the very die or key a finger held on the right half.
	var left: bool = _sheet_left(control, layer)
	sheet.set_meta("left", left)
	## An ink card in the Facet look, a bar of the accent down the edge it stands out from.
	var style := StyleBoxFlat.new()
	style.bg_color = DeepUi.INK
	style.border_color = DeepUi.ACCENT
	style.shadow_color = Color(DeepUi.LEDGER_SHADOW, 0.9)
	style.shadow_size = 0
	if left:
		style.border_width_right = int(DeepUi.pt(3))
		style.shadow_offset = Vector2(DeepUi.pt(3), 0)
		style.content_margin_left = DeepUi.safe_left + DeepUi.pt(8)
		style.content_margin_right = DeepUi.pt(8)
	else:
		style.border_width_left = int(DeepUi.pt(3))
		style.shadow_offset = Vector2(-DeepUi.pt(3), 0)
		style.content_margin_left = DeepUi.pt(8)
		style.content_margin_right = DeepUi.safe_right + DeepUi.pt(8)
	style.content_margin_top = DeepUi.pt(6)
	style.content_margin_bottom = DeepUi.pt(6) + (DeepUi.safe_bottom if room.y <= 0.0 else 0.0)
	sheet.add_theme_stylebox_override("panel", style)
	sheet.anchor_left = 0.0 if left else 1.0
	sheet.anchor_right = 0.0 if left else 1.0
	sheet.anchor_top = 0.0
	sheet.anchor_bottom = 1.0
	sheet.offset_left = 0.0 if left else -(SHEET_WIDTH + DeepUi.safe_right)
	sheet.offset_right = SHEET_WIDTH + DeepUi.safe_left if left else 0.0
	sheet.offset_top = room.x
	sheet.offset_bottom = -room.y
	layer.add_child(sheet)
	_sheet = sheet
	_sheet_of = control
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(DeepUi.pt(6)))
	sheet.add_child(column)
	## What it says scrolls when it says more than the card holds (the phone may scroll).
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	column.add_child(scroll)
	var said := content as Control
	said.custom_minimum_size.x = 0.0
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(said)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", int(DeepUi.pt(6)))
	column.add_child(foot)
	var action: Callable = control.get_meta("tip_hold", Callable())
	if action.is_valid():
		var details := DeepUi.icon_button(foot, "eye", "Details", func() -> void:
			close_sheet()
			if is_instance_valid(control):
				action.call(), 13, DeepUi.PAPER)
		DeepUi.ledger_button(details, DeepUi.SLATE_HI, DeepUi.LEDGER_LINE, 9)
		details.custom_minimum_size.y = DeepUi.pt(34)
	var shut := DeepUi.icon_button(foot, "cross_out", "Close", close_sheet, 13, DeepUi.PAPER)
	DeepUi.ledger_button(shut, DeepUi.SLATE_HI, DeepUi.LEDGER_LINE, 9)
	shut.custom_minimum_size.y = DeepUi.pt(34)
	## Unseen until it has been sized to what it says (`_fit_sheet`), then faded in.
	sheet.modulate.a = 0.0
	_fit_sheet(sheet, said, foot, control, room)
	return true

static func _sheet_left(control: Control, layer: CanvasLayer) -> bool:
	## Whether the card stands down the left: when what was held is right of the screen's middle.
	if control == null or not is_instance_valid(control) or not control.is_inside_tree():
		return false
	var wide: float = layer.get_viewport().get_visible_rect().size.x if layer != null and layer.get_viewport() != null else float(DeepUi.PHONE_CANVAS.x)
	return control.get_global_rect().get_center().x > wide * 0.5

static func _fit_sheet(sheet: PanelContainer, said: Control, foot: Control, control: Control, room: Vector2) -> void:
	## The card is as tall as what it says (November 10, 2026: a gem's two lines stood in a panel
	## the screen's height), and stands level with the thing held, inside the room the screen
	## leaves it; only words that run past the room scroll. Its words wrap at the card's width,
	## so it is measured once the containers have laid them out.
	var tree: SceneTree = sheet.get_tree()
	if tree == null:
		return
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(sheet) or _sheet != sheet or not is_instance_valid(said):
		return
	var view: Vector2 = sheet.get_viewport_rect().size
	var top: float = maxf(room.x, DeepUi.safe_top) + DeepUi.pt(4)
	var bottom: float = view.y - (room.y if room.y > 0.0 else DeepUi.safe_bottom) - DeepUi.pt(4)
	var style := sheet.get_theme_stylebox("panel") as StyleBoxFlat
	style.content_margin_bottom = DeepUi.pt(6)
	var column := said.get_parent().get_parent() as Control
	var need: float = said.get_combined_minimum_size().y + foot.get_combined_minimum_size().y \
		+ float(column.get_theme_constant("separation")) + style.content_margin_top + style.content_margin_bottom
	var tall: float = minf(ceilf(need), bottom - top)
	var middle: float = view.y * 0.5
	if is_instance_valid(control) and control.is_inside_tree():
		middle = control.get_global_rect().get_center().y
	var y: float = clampf(middle - tall * 0.5, top, bottom - tall)
	sheet.anchor_bottom = 0.0
	sheet.offset_top = y
	sheet.offset_bottom = y + tall
	## A card that no longer runs from edge to edge is a card: a bar of the accent along its top
	## as well, square corners.
	style.border_width_top = int(DeepUi.pt(3))
	if DeepUi.headless():
		sheet.modulate.a = 1.0
		return
	sheet.create_tween().tween_property(sheet, "modulate:a", 1.0, FADE_IN)

static func close_sheet() -> void:
	## Puts the phone's card away.
	close_word()
	_sheet_of = null
	for node in [_sheet_sub, _sheet, _sheet_catch]:
		if node != null and is_instance_valid(node):
			(node as Node).queue_free()
	_sheet = null
	_sheet_catch = null
	_sheet_sub = null

static func sheet_open() -> bool:
	return _sheet != null and is_instance_valid(_sheet)

# --- a keyword's meaning, held -----------------------------------------------------------------

## A keyword's meaning held up over the words it is in (Poison, Resonance, Retain...), and the
## catch behind it that puts it away again.
static var _word: PanelContainer = null
static var _word_catch: Control = null
## The press on a keyword being waited on: a token, so a release or a drift cancels it.
static var _word_token: int = 0

static func word_hold(rtl: RichTextLabel) -> void:
	## A finger held on a keyword picked out in `rtl` (DeepUi.push_effect_text's hints) brings up
	## what the word means, as resting the pointer on it does on a desk. Only a press on such a
	## word waits; a press anywhere else in the words is the control's under them, as before.
	if rtl == null or bool(rtl.get_meta("word_hold", false)):
		return
	rtl.set_meta("word_hold", true)
	rtl.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_word_token += 1
			if not event.pressed:
				return
			var meaning: String = rtl.get_tooltip(event.position)
			if meaning.is_empty() or meaning == rtl.tooltip_text or not rtl.is_inside_tree():
				return
			var token: int = _word_token
			var at: Vector2 = event.position
			rtl.set_meta("word_at", at)
			## A touch shorter than the hold of the thing the words sit on, so the word answers first.
			rtl.get_tree().create_timer(LONG_PRESS * 0.8).timeout.connect(func() -> void:
				if token != _word_token or not is_instance_valid(rtl) or not rtl.is_visible_in_tree():
					return
				_word_token += 1
				_press_id = 0
				## Whatever the words sit on takes the lift that follows for the end of a hold, not a tap.
				var up: Node = rtl
				while up != null:
					if up is Control and up.has_meta("tip_wired"):
						up.set_meta("tip_held", true)
					up = up.get_parent()
				show_word(rtl, rtl.get_global_transform_with_canvas() * at, meaning))
		elif event is InputEventMouseMotion and rtl.has_meta("word_at") and event.position.distance_to(rtl.get_meta("word_at")) > HOLD_SLIP:
			_word_token += 1)

static func show_word(from: Control, at: Vector2, meaning: String) -> void:
	## The meaning in a small card over the point held, inside the screen; the next tap anywhere
	## puts it away and does nothing else.
	close_word()
	var layer: CanvasLayer = _layer_for(from)
	var catch := Control.new()
	catch.name = "WordCatch"
	catch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catch.mouse_filter = Control.MOUSE_FILTER_STOP
	catch.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			catch.accept_event()
			close_word())
	layer.add_child(catch)
	_word_catch = catch
	var card := PanelContainer.new()
	card.name = "Word"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", Plate.facet_style(DeepUi.INFO, DeepUi.pt(7)))
	layer.add_child(card)
	var words := DeepUi.wrap(card, meaning, 12, DeepUi.PAPER)
	words.custom_minimum_size.x = DeepUi.pt(240) if DeepUi.phone else 280.0
	_word = card
	card.reset_size()
	_place_word(card, at)
	if not DeepUi.headless():
		card.modulate.a = 0.0
		card.create_tween().tween_property(card, "modulate:a", 1.0, FADE_IN)
		## The wrapped words take their height a frame later: placed again once they have it.
		card.get_tree().process_frame.connect(func() -> void:
			if is_instance_valid(card):
				card.reset_size()
				_place_word(card, at), CONNECT_ONE_SHOT)

static func _place_word(card: Control, at: Vector2) -> void:
	## Over the finger (which covers what is under it), else under it; never past an edge.
	var view: Vector2 = card.get_viewport_rect().size
	var gap: float = DeepUi.pt(14)
	var y: float = at.y - gap - card.size.y
	if y < DeepUi.safe_top + DeepUi.pt(4):
		y = at.y + gap * 2.0
	card.position = Vector2(clampf(at.x - card.size.x * 0.5, DeepUi.safe_left + DeepUi.pt(4), view.x - DeepUi.safe_right - card.size.x - DeepUi.pt(4)),
		clampf(y, DeepUi.safe_top + DeepUi.pt(4), maxf(0.0, view.y - DeepUi.safe_bottom - card.size.y - DeepUi.pt(4))))

static func close_word() -> void:
	for node in [_word, _word_catch]:
		if node != null and is_instance_valid(node):
			(node as Node).queue_free()
	_word = null
	_word_catch = null

static func word_open() -> bool:
	return _word != null and is_instance_valid(_word)

static func hide_now() -> void:
	_anchor = null
	hide_sub()
	if _plate != null and is_instance_valid(_plate):
		_plate.dismiss(FADE_OUT)
	_plate = null

static func show_sub(from: Control, build: Callable) -> void:
	## Opens the working beside the plate `from` sits in, level with the pointer.
	if DeepUi.phone and sheet_open() and not DeepUi.headless():
		if _sheet_sub != null and is_instance_valid(_sheet_sub):
			_sheet_sub.queue_free()
		var made: Variant = build.call()
		if not made is Control:
			return
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", Plate.facet_style(DeepUi.LINE_HI))
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		_sheet.get_parent().add_child(panel)
		panel.add_child(made as Control)
		panel.reset_size()
		var view: Vector2 = panel.get_viewport_rect().size
		## Beside the card, on the side away from the screen's edge it stands on.
		var beside_x: float = _sheet.global_position.x + _sheet.size.x + DeepUi.pt(6) if bool(_sheet.get_meta("left", false)) else _sheet.global_position.x - panel.size.x - DeepUi.pt(6)
		panel.position = Vector2(beside_x,
			clampf(from.global_position.y, DeepUi.safe_top + DeepUi.pt(4), maxf(DeepUi.safe_top, view.y - DeepUi.safe_bottom - panel.size.y - DeepUi.pt(4))))
		_sheet_sub = panel
		return
	if DeepUi.headless() or _plate == null or not is_instance_valid(_plate):
		return
	hide_sub()
	var content: Variant = build.call()
	if not content is Control:
		return
	_sub = Plate.new()
	_sub.anchor = _plate
	_sub.beside = true
	_sub.gap = 8.0
	_layer_for(from).add_child(_sub)
	_sub.fill(content as Control, DeepUi.LEDGER_LINE, 0.0)
	_sub.appear(FADE_IN)

static func hide_sub() -> void:
	if _sheet_sub != null and is_instance_valid(_sheet_sub):
		_sheet_sub.queue_free()
	_sheet_sub = null
	if _sub != null and is_instance_valid(_sub):
		_sub.dismiss(FADE_OUT)
	_sub = null

static func _enter(control: Control) -> void:
	if DeepUi.headless() or DeepUi.phone or not control.is_visible_in_tree():
		return
	## Nothing shows while something is being dragged: the pointer is busy.
	if control.get_viewport() != null and control.get_viewport().gui_is_dragging():
		return
	_hushed.erase(control.get_instance_id())
	_show(control)

static func _leave(control: Control) -> void:
	_hushed.erase(control.get_instance_id())
	if _anchor != control:
		return
	var opts: Dictionary = control.get_meta("tip_opts", {})
	if bool(opts.get("keep", false)) and _plate != null and is_instance_valid(_plate):
		## The pointer may be on its way onto the plate: the plate decides next frame.
		_plate.leaving = true
		return
	hide_now()

static func _reanchor(control: Control, at: Vector2) -> void:
	## See the motion in `attach`: a control the pointer is moving on (`at`, on the canvas) takes
	## the plate from one whose rect the pointer is not in.
	if DeepUi.headless() or DeepUi.phone or _anchor == control or _hushed.has(control.get_instance_id()) or not control.is_visible_in_tree():
		return
	if control.get_viewport() != null and control.get_viewport().gui_is_dragging():
		return
	if _anchor != null and is_instance_valid(_anchor) and _anchor.is_inside_tree() and _anchor.is_visible_in_tree() \
			and _anchor.get_global_rect().has_point(at):
		return
	_show(control)

static func hide_all() -> void:
	## Everything a plate, a card or a word put up goes, and nothing stays hushed: the screen
	## is changing (a room, the lift) and what was pointed at is gone (X10, November 13, 2026).
	hide_now()
	close_sheet()
	close_word()
	_hushed.clear()
	_press_id = 0

static func _pressed(event: InputEventMouseButton) -> void:
	## Any press of a button anywhere puts the plate up away (X10): a click lands on what the
	## plate was about, or on something else, and either way the plate has said its piece. One
	## that takes the pointer keeps it while the press is on it (a number hovered for its
	## working). What was under the pointer stays hushed until the pointer leaves it.
	if DeepUi.phone or not event.pressed or not event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		return
	if _plate == null or not is_instance_valid(_plate):
		return
	var pointer: Vector2 = event.position
	for held in [_plate, _sub]:
		if held != null and is_instance_valid(held) and (held as Plate).keep and (held as Control).get_global_rect().has_point(pointer):
			return
	if _sub != null and is_instance_valid(_sub) and _sub.get_global_rect().has_point(pointer):
		return
	var under: Node = _plate.get_viewport().gui_get_hovered_control() if _plate.get_viewport() != null else null
	while under != null:
		if under is Control and bool(under.get_meta("tip_wired", false)):
			_hushed[under.get_instance_id()] = true
		under = under.get_parent()
	hide_now()

class PressWatch extends Node:
	## Hears every press before the controls do, for `_pressed`, and keeps where the pointer is on
	## the canvas for the plates (`Plate.pointer`): the events' own position, which is what the
	## controls answer to (a pushed event, a finger), not the system cursor's.
	var on_press: Callable = Callable()

	func _input(event: InputEvent) -> void:
		if event is InputEventMouse:
			Plate.pointer = (event as InputEventMouse).position
			Plate.pointer_known = true
		if event is InputEventMouseButton and on_press.is_valid():
			on_press.call(event)

static func _show(control: Control, by_focus: bool = false) -> void:
	var build: Callable = control.get_meta("tip_build", Callable())
	if not build.is_valid():
		return
	var content: Variant = build.call()
	if not content is Control:
		## Nothing to say: its own plate goes, and another control's is left alone (a control
		## wired for a hold alone, or whose tooltip is empty, must not take down the plate the
		## pointer is on its way to).
		if _anchor == control:
			hide_now()
		return
	var opts: Dictionary = control.get_meta("tip_opts", {})
	var fresh: bool = _plate == null or not is_instance_valid(_plate) or _anchor != control
	if _plate != null and is_instance_valid(_plate) and _anchor != control:
		_plate.dismiss(0.0)
		_plate = null
	_anchor = control
	if _plate == null or not is_instance_valid(_plate):
		_plate = Plate.new()
		_plate.anchor = control
		_plate.keep = bool(opts.get("keep", false))
		_plate.gap = GAP
		_plate.below = bool(opts.get("below", false))
		_plate.closed.connect(func() -> void:
			if _anchor == control:
				_anchor = null)
		_layer_for(control).add_child(_plate)
	_plate.anchor = control
	var stands: Variant = opts.get("over", null)
	_plate.over = stands as Control if is_instance_valid(stands) and stands is Control else null
	## A plate the focus brought up is not the pointer's: it does not go when the pointer is elsewhere.
	_plate.by_focus = by_focus
	_plate.fill(content as Control, Color(opts.get("tone", DeepUi.LEDGER_LINE)), float(opts.get("width", 0.0)))
	if fresh:
		_plate.appear(FADE_IN)
	else:
		_plate.place()

static func _layer_for(control: Control) -> CanvasLayer:
	## One layer over everything, made the first time a plate is wanted and kept.
	if _layer != null and is_instance_valid(_layer) and _layer.is_inside_tree():
		return _layer
	var root: Node = control.get_tree().root if control.is_inside_tree() else null
	if root == null:
		root = Engine.get_main_loop().root
	_layer = CanvasLayer.new()
	_layer.name = "DeepTips"
	_layer.layer = 120
	root.add_child(_layer)
	var watch := PressWatch.new()
	watch.name = "PressWatch"
	watch.on_press = func(event: InputEvent) -> void: _pressed(event as InputEventMouseButton)
	_layer.add_child(watch)
	return _layer
