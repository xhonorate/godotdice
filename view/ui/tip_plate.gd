extends PanelContainer
## The plate an instant tooltip is drawn on (see tips.gd): a Ledger panel that keeps itself
## next to the control it explains, inside the screen, and lets go of itself when that
## control is gone, hidden, or no longer under the pointer.

signal closed

var anchor: Control = null
var keep: bool = false
var gap: float = 10.0
var below: bool = false
## Something the anchor stands on whose top the plate keeps over as well (a dock): a tag low on a
## slab would otherwise have its plate across the face beside it.
var over: Control = null
## Stood beside the anchor (to its right, or its left when there is no room), level with
## the pointer: the working opened from inside another plate.
var beside: bool = false
## The pointer has left the anchor: unless it is on the plate by the next frame, the plate goes.
var leaving: bool = false
## Brought up by the keyboard's or a gamepad's focus, not the pointer: it stays wherever the
## pointer is.
var by_focus: bool = false
## Where the pointer is on the canvas, as the last mouse event said (kept by tips.gd's watch).
static var pointer: Vector2 = Vector2.ZERO
static var pointer_known: bool = false
var _tone: Color = DeepUi.LEDGER_LINE
var _fading: Tween = null
var _gone: bool = false
var _arrow: Control = null
## How far what is drawn inside the anchor stands out past its top and its foot (`overhang`).
var _over: Vector2 = Vector2.ZERO

func _init() -> void:
	set_meta("tip_plate", true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	modulate.a = 0.0
	top_level = true
	mouse_exited.connect(func() -> void:
		if keep and (anchor == null or not is_instance_valid(anchor) or not anchor.get_global_rect().has_point(anchor.get_global_mouse_position())):
			dismiss(0.06))

func fill(content: Control, tone: Color, width: float) -> void:
	_tone = tone
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_stylebox_override("panel", facet_style(tone))
	add_child(content)
	if width > 0.0:
		custom_minimum_size.x = width
	mouse_filter = Control.MOUSE_FILTER_STOP if keep else Control.MOUSE_FILTER_IGNORE
	## A plate the pointer may rest on passes nothing through to what is under it.
	_over = overhang(anchor)
	reset_size()
	place()

## The most a mark inside an anchor may stand out past its edge and still count as part of it.
const OVERHANG_MOST: float = 40.0

static func overhang(control: Control) -> Vector2:
	## How far what is drawn inside `control` stands out over its top (x) and under its foot (y):
	## a lit socket's figure sits on the card's top corner, and a plate hung 10 pixels over the
	## card's own rect covered the very number it explains (the UI audit, December 9, 2026).
	## Only what stands over or under the control counts, nothing a clipping parent hides, and
	## never more than OVERHANG_MOST.
	if control == null or not is_instance_valid(control) or not control.is_inside_tree() or control.clip_contents:
		return Vector2.ZERO
	var at: Rect2 = control.get_global_rect()
	var top: float = 0.0
	var foot: float = 0.0
	for node in control.find_children("*", "Control", true, false):
		var c: Control = node
		if c.top_level or not c.is_visible_in_tree() or c.size.x < 2.0 or c.size.y < 2.0 or c.modulate.a < 0.05:
			continue
		var r: Rect2 = c.get_global_rect()
		if r.end.x <= at.position.x or r.position.x >= at.end.x or (r.position.y >= at.position.y and r.end.y <= at.end.y):
			continue
		var hidden: bool = false
		var up: Node = c.get_parent()
		while up != null and up != control:
			if up is Control and (up as Control).clip_contents:
				hidden = true
				break
			up = up.get_parent()
		if hidden:
			continue
		top = maxf(top, at.position.y - r.position.y)
		foot = maxf(foot, r.end.y - at.end.y)
	return Vector2(clampf(top, 0.0, OVERHANG_MOST), clampf(foot, 0.0, OVERHANG_MOST))

static func facet_style(tone: Color, pad: float = 12.0) -> StyleBoxFlat:
	## A hover card in the Facet look: an opaque ink plate, leaning, a bar of its subject's color
	## along its top (a quiet slate where it has none of its own) and a hard shadow under it.
	var style := StyleBoxFlat.new()
	style.bg_color = DeepUi.INK
	style.border_color = tone if DeepUi.is_loud(tone) else DeepUi.LINE_HI
	style.border_width_top = 4
	style.set_corner_radius_all(0)
	style.set_content_margin_all(pad)
	style.content_margin_left = pad + 2.0
	style.content_margin_top = pad + 2.0
	style.anti_aliasing = true
	## The Poster look (November 27, 2026): the hard shadow in its subject's own shade, as the
	## mockups' socket pop-up (`ZZ-pop`), deeper than before.
	style.shadow_color = (DeepUi.family(tone).shadow as Color) if DeepUi.is_loud(tone) else Color(DeepUi.INK_DEEP, 0.9)
	style.shadow_size = 1
	style.shadow_offset = Vector2(7, 7)
	return DeepUi.lean(style)

func appear(seconds: float) -> void:
	visible = true
	if _fading != null and _fading.is_valid():
		_fading.kill()
	if DeepUi.headless():
		modulate.a = 1.0
		return
	modulate.a = 0.0
	_fading = create_tween()
	_fading.tween_property(self, "modulate:a", 1.0, seconds)
	set_process(true)

func dismiss(seconds: float) -> void:
	if _gone:
		return
	_gone = true
	set_process(false)
	closed.emit()
	if _fading != null and _fading.is_valid():
		_fading.kill()
	if seconds <= 0.0 or DeepUi.headless() or not is_inside_tree():
		queue_free()
		return
	_fading = create_tween()
	_fading.tween_property(self, "modulate:a", 0.0, seconds)
	_fading.tween_callback(queue_free)

func place() -> void:
	## Centred over the anchor (or under it), kept inside the screen. The size it needs is
	## what its content asks for; a plate wider than the screen is as wide as the screen.
	if anchor == null or not is_instance_valid(anchor) or not anchor.is_inside_tree():
		return
	var screen: Rect2 = get_viewport().get_visible_rect() if get_viewport() != null else Rect2(Vector2.ZERO, Vector2(1600, 900))
	var want: Vector2 = get_combined_minimum_size()
	want.x = minf(want.x, screen.size.x - 16.0)
	size = want
	var at: Rect2 = anchor.get_global_rect()
	if beside:
		var bx: float = at.end.x + gap
		if bx + size.x > screen.end.x - 8.0:
			bx = at.position.x - size.x - gap
		var by: float = clampf(get_global_mouse_position().y - 24.0, screen.position.y + 8.0, maxf(screen.position.y + 8.0, screen.end.y - size.y - 8.0))
		global_position = Vector2(clampf(bx, screen.position.x + 8.0, screen.end.x - size.x - 8.0), by).round()
		return
	var x: float = at.position.x + (at.size.x - size.x) * 0.5
	## Over (or under) the anchor as drawn, with whatever stands out past its edges (`_over`).
	var over_top: float = at.position.y - _over.x
	if over != null and is_instance_valid(over) and over.is_inside_tree():
		over_top = minf(over_top, over.get_global_rect().position.y)
	var under_foot: float = at.end.y + _over.y
	var y: float = over_top - size.y - gap
	var hang: bool = below or y < screen.position.y + 8.0
	if hang:
		y = under_foot + gap
		if y + size.y > screen.end.y - 8.0:
			## No room under it either: over it, as high as it goes.
			y = maxf(screen.position.y + 8.0, over_top - size.y - gap)
	x = clampf(x, screen.position.x + 8.0, maxf(screen.position.x + 8.0, screen.end.x - size.x - 8.0))
	global_position = Vector2(x, y).round()

func _process(_delta: float) -> void:
	if anchor == null or not is_instance_valid(anchor) or not anchor.is_visible_in_tree():
		dismiss(0.0)
		return
	if beside:
		return
	## A plate the pointer brought up goes the moment the pointer is not on its anchor any
	## more, however that came about: the page moved or changed under a resting pointer, or
	## something (the lift's cage, a card) now stands between them (X10, November 13, 2026).
	## A plate that takes the pointer keeps its own rule below.
	if not keep and not by_focus and not DeepUi.phone:
		var at: Vector2 = pointer if pointer_known else get_global_mouse_position()
		var over: Control = get_viewport().gui_get_hovered_control() if get_viewport() != null else null
		if not anchor.get_global_rect().has_point(at) or (over != null and over != anchor and not anchor.is_ancestor_of(over) and not over.is_ancestor_of(anchor)):
			dismiss(0.06)
			return
	if leaving:
		leaving = false
		var pointer: Vector2 = get_global_mouse_position()
		if not get_global_rect().grow(2.0).has_point(pointer) and not anchor.get_global_rect().has_point(pointer):
			dismiss(0.06)
			return
	## The anchor may move (a die lifting, a dock sliding): the plate follows it.
	place()
