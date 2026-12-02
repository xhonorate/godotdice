extends RefCounted
## Press and hold to act (the owner's workshop requests, December 2, 2026): a press held on the
## control fills it from the left with a leaning band of color; held to the end, the action runs.
## Let go early, slide off, or move far enough to be a drag, and the band drains away. A quick
## press is still the control's own click: the band only shows once a press has lasted a moment.
##
## `wire(control, action, opts)`. `opts`: `tone` (the band's color, green by default), `lean`
## (how far the control's edges lean, so the band follows them), `seconds` (the whole hold).
## `done(control)` says whether the press now ending finished a hold, so the release that
## follows is not taken for a click.

const Tips = preload("res://view/ui/tips.gd")

## The whole hold, from the press to the action.
const SECONDS: float = 0.7
## How long a press lasts before the band shows: a click never flashes it.
const QUIET: float = 0.12

static func wire(control: Control, action: Callable, opts: Dictionary = {}) -> Control:
	if control == null:
		return null
	var band := Band.new()
	band.name = "HoldBand"
	band.action = action
	band.tone = opts.get("tone", DeepUi.GO_HI)
	band.lean = float(opts.get("lean", 0.0))
	band.seconds = maxf(QUIET + 0.1, float(opts.get("seconds", SECONDS)))
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.add_child(band)
	## Over the control's own box, under its words and pictures.
	control.move_child(band, 0)
	band.watch(control)
	return band

static func done(control: Control) -> bool:
	return control != null and bool(control.get_meta("hold_done", false))

static func holding(control: Control) -> bool:
	## Whether a hold is filling the control now.
	var band: Node = control.get_node_or_null("HoldBand") if control != null else null
	return band != null and bool(band.get("_down"))

class Band extends Control:
	var action: Callable = Callable()
	var tone: Color = Color.WHITE
	var lean: float = 0.0
	var seconds: float = 0.7
	## Seconds the press has lasted; the band's share once it shows.
	var _held: float = 0.0
	var _share: float = 0.0
	var _down: bool = false
	var _flash: float = 0.0
	var _at: Vector2 = Vector2.ZERO
	var _owner_ref: WeakRef = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func watch(control: Control) -> void:
		_owner_ref = weakref(control)
		control.gui_input.connect(_heard)
		control.mouse_exited.connect(_let_go)
		control.visibility_changed.connect(func() -> void:
			if not control.is_visible_in_tree():
				_let_go())

	func _heard(event: InputEvent) -> void:
		var control: Control = _owner_ref.get_ref() as Control if _owner_ref != null else null
		if control == null:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				control.set_meta("hold_done", false)
				_down = true
				_held = 0.0
				_at = event.position
				set_process(true)
			else:
				_let_go()
			return
		if event is InputEventMouseMotion and _down and event.position.distance_to(_at) > Tips.HOLD_SLIP:
			## Moving on: a drag or a scroll, not a hold.
			_let_go()

	func _let_go() -> void:
		_down = false

	func _process(delta: float) -> void:
		var control: Control = _owner_ref.get_ref() as Control if _owner_ref != null else null
		if control == null:
			return
		if _down:
			_held += delta
			if _held >= QUIET:
				## The finger's own long press (its card) waits on the same press: this hold has it.
				Tips.cancel_press(control)
			_share = clampf((_held - QUIET) / (seconds - QUIET), 0.0, 1.0)
			if _share >= 1.0:
				_down = false
				_flash = 1.0
				control.set_meta("hold_done", true)
				if action.is_valid():
					## After this frame: the action may draw the page again and free the control.
					action.call_deferred()
		else:
			## Let go early: the band drains back, quickly.
			_share = maxf(0.0, _share - delta * 4.0)
			_flash = maxf(0.0, _flash - delta * 3.0)
			if _share <= 0.0 and _flash <= 0.0:
				set_process(false)
		queue_redraw()

	func _draw() -> void:
		if _share <= 0.0 and _flash <= 0.0:
			return
		var w: float = size.x
		var h: float = size.y
		var lead: float = (w - lean) * _share
		if _share > 0.0:
			var band := PackedVector2Array([Vector2(lean, 0), Vector2(lean + lead, 0), Vector2(lead, h), Vector2(0, h)])
			if lead > 1.0:
				draw_colored_polygon(band, Color(tone, 0.5))
				## Its leading edge, bright.
				draw_line(Vector2(lean + lead, 0), Vector2(lead, h), Color(DeepUi.PAPER, 0.9), 3.0, true)
		if _flash > 0.0:
			draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(w, 0), Vector2(w - lean, h), Vector2(0, h)]), Color(tone, 0.6 * _flash))
