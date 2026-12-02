extends Control
## Resonance's number (the owner's hotbar round 3, December 1, 2026: R1's placement, the Aurora):
## a cut-corner ink plate standing in the dock between the rail and the dice, the word small
## over the number, large. The light itself is the whole bar's (`resonance_aurora.gd`, which
## reads this: `value`, `contributions`, `damped`, and `rang` each time the count climbs).
## The plate's edge says how far the count has come: slate at nothing, lavender by five, the
## turning rainbow of the Birthstone count past that; past twenty-five the number and the edge take
## the fire's colors, and the fire changes as the count passes each
## of `HEATS` (orange, then blue, then violet starfire, then every color at once).
## A Null Shade in the room damps it: grey.

const ScreenFx = preload("res://view/battle/screen_fx.gd")
const DockLook = preload("res://view/battle/dock_look.gd")

## How wide the plate stands in the dock's row: the desk's pixels, the phone's points.
const WIDTH: float = 96.0
const WIDTH_PT: float = 33.0
const FULL_COLOR: int = 5
const FULL_REACH: int = 25
const GREY := Color("59658a")
## (Kept for the callers that read it.)
const DEEP := Color("8f5bf0")
## Where the fire changes: ablaze past the rail's reach, blue fire, starfire, and the prism.
const HEATS: Array = [26, 100, 1000, 10000]
## Each fire's flames, core to tip. The prism's are every hue (`flame_tone`).
const FLAMES: Array = [
	[Color("ffd76a"), Color("ff9a3c"), Color("ff5a4a")],
	[Color("e6fbff"), Color("6fd8ff"), Color("3f7cff")],
	[Color("fff0ff"), Color("e99cff"), Color("8a4cf5")],
	[Color("ffffff"), Color("ffffff"), Color("ffffff")]]
const HEAT_NAMES: Array = ["", "Ablaze", "Blue fire", "Starfire", "Prismatic"]
## Each fire's lights, from their core through their body to nothing (the damage count's own
## fire, `Tally._ignite`, is the first): the plate's flames and the bar's embers.
const RAMPS: Array = [
	[Color(1.0, 0.97, 0.7, 1.0), Color(1.0, 0.6, 0.15, 0.95), Color(0.8, 0.15, 0.05, 0.0)],
	[Color(0.92, 0.99, 1.0, 1.0), Color(0.3, 0.72, 1.0, 0.95), Color(0.12, 0.25, 0.95, 0.0)],
	[Color(1.0, 1.0, 1.0, 1.0), Color(0.88, 0.58, 1.0, 0.95), Color(0.45, 0.2, 0.95, 0.0)],
	[Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.95), Color(1.0, 1.0, 1.0, 0.0)]]

## The count rose by this much (the aurora sends a wave; the screen may do more).
signal rang(gain: int)
## The fire changed (0 for none): the aurora and the screen mark the moment.
signal heated(heat: int)

## The plate, the mark, the word and the number: what the screen anchors its flights and marks to.
var box: Control
var icon: TextureRect
var word: Label
var number: Label
## At nothing the plate shows Resonance's own mark, dim, in the number's place (the owner's
## hotbar review C5, December 1, 2026: the display face's 0 read as a missing letter); the
## first gem that rings brings the number in.
var rest_mark: TextureRect
var value: int = 0
## What each color of gem rang this turn, by color key.
var contributions: Dictionary = {}
## A Null Shade in the room: the gems ring for half, and the light stays grey about it.
var damped: bool = false

var _clock: float = 0.0
var _hue: float = 0.0
var _jolt: float = 0.0
var _idle_for: float = 0.0
var _number_px: int = 46
## The plate's own flames, and the fire they were last fitted to.
var _fire: CPUParticles2D = null
var _fire_heat: int = -1
## How often the frame is laid again while it only turns, in seconds.
const IDLE_REDRAW: float = 1.0 / 30.0

static func heat_of(count: int) -> int:
	## Which fire a count burns with: 0 for none, then one for each of `HEATS` passed.
	if DeepRules.infinite(count):
		return HEATS.size() if count > 0 else 0
	var heat: int = 0
	for at in HEATS:
		if count >= int(at):
			heat += 1
	return heat

static func flame_tone(heat: int, part: int, clock: float, seed_share: float) -> Color:
	## One flame's color: `part` 0 its core, 1 its body, 2 its tip. The prism turns through
	## every hue, each flame from its own place on the wheel.
	if heat <= 0:
		return Color(0, 0, 0, 0)
	if heat >= FLAMES.size():
		var hue: float = fposmod(seed_share + clock * 0.35 + float(part) * 0.08, 1.0)
		return Color.from_hsv(hue, 0.25 if part == 0 else 0.7, 1.0)
	return FLAMES[heat - 1][clampi(part, 0, 2)]

func heat() -> int:
	return 0 if damped else heat_of(value)

static func ramp(tones: Array, strength: float) -> Gradient:
	var out := Gradient.new()
	out.set_color(0, Color(tones[0], (tones[0] as Color).a * strength))
	out.add_point(0.35, Color(tones[1], (tones[1] as Color).a * strength))
	out.set_color(1, tones[2])
	return out

static func wheel() -> Gradient:
	## Every hue, for the prism's lights: each takes its own color off it.
	var out := Gradient.new()
	out.set_color(0, Color.from_hsv(0.0, 0.65, 1.0))
	for k in range(1, 6):
		out.add_point(float(k) / 6.0, Color.from_hsv(float(k) / 6.0, 0.65, 1.0))
	out.set_color(1, Color.from_hsv(0.999, 0.65, 1.0))
	return out

func _fit_fire() -> void:
	## Past the rail's reach the plate itself burns, the way a figure that finishes what it hits
	## does (`Tally._ignite`): lights licking up from behind its top edge, in the fire's colors.
	if DeepUi.headless() or not is_inside_tree():
		return
	var burning: int = heat()
	if burning <= 0:
		if _fire != null:
			_fire.emitting = false
		_fire_heat = 0
		return
	if _fire == null:
		_fire = CPUParticles2D.new()
		_fire.name = "Fire"
		_fire.texture = DeepUi.glow_texture()
		_fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_fire.direction = Vector2.UP
		_fire.spread = 18.0
		_fire.gravity = Vector2(0, -80)
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 0.6))
		curve.add_point(Vector2(0.3, 1.0))
		curve.add_point(Vector2(1.0, 0.0))
		_fire.scale_amount_curve = curve
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_fire.material = additive
		_fire.show_behind_parent = true
		box.add_child(_fire)
	if burning != _fire_heat:
		_fire_heat = burning
		var small: float = 0.5 if DeepUi.phone else 1.0
		_fire.amount = (14 if ScreenFx.calm else 40) + 8 * (burning - 1)
		_fire.lifetime = 0.45 + 0.04 * float(burning - 1)
		_fire.initial_velocity_min = 60.0 * small
		_fire.initial_velocity_max = (150.0 + 20.0 * float(burning - 1)) * small
		_fire.scale_amount_min = 0.14 * small
		_fire.scale_amount_max = (0.34 + 0.03 * float(burning - 1)) * small
		_fire.color_ramp = ramp(RAMPS[clampi(burning, 1, RAMPS.size()) - 1], 1.0)
		_fire.color_initial_ramp = wheel() if burning >= RAMPS.size() else null
	_fire.position = Vector2(box.size.x * 0.5, 4.0)
	_fire.emission_rect_extents = Vector2(box.size.x * 0.42, 3.0)
	_fire.emitting = true

func _init() -> void:
	_number_px = 20 if DeepUi.phone else 46
	custom_minimum_size = Vector2(DeepUi.pt(WIDTH_PT) if DeepUi.phone else WIDTH, DeepUi.pt(30) if DeepUi.phone else 80.0)
	size_flags_vertical = Control.SIZE_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	box = Control.new()
	box.name = "Head"
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.draw.connect(_draw_plate)
	add_child(box)
	icon = DeepUi.icon(box, "resonance", DeepUi.pt(9) if DeepUi.phone else 11.0, DockLook.MUTED)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word = DeepUi.label(box, "RESONANCE", 11, DockLook.MUTED)
	word.add_theme_font_override("font", DeepUi.bold_font())
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The phone keeps the mark and the number; the word goes (docs/PHONE_UI.md).
	word.visible = not DeepUi.phone
	number = Label.new()
	number.text = "0"
	number.add_theme_font_override("font", DeepUi.display_font())
	number.add_theme_color_override("font_color", DockLook.PAPER)
	number.add_theme_color_override("font_shadow_color", DockLook.INK_DEEP)
	var depth: int = 2 if DeepUi.phone else 4
	number.add_theme_constant_override("shadow_offset_x", depth)
	number.add_theme_constant_override("shadow_offset_y", depth)
	number.add_theme_constant_override("shadow_outline_size", 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not DeepUi.headless():
		number.material = DeepUi.lean_material()
	DeepUi.set_text_size(number, _number_px)
	box.add_child(number)
	rest_mark = DeepUi.icon(box, "resonance", DeepUi.pt(16) if DeepUi.phone else 40.0, GREY)
	rest_mark.name = "Rest"
	rest_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_place)
	_place()
	_paint()
	set_process(false)

func _ready() -> void:
	visibility_changed.connect(_wake)
	_wake()

func _place() -> void:
	## The plate fills the meter; the word small along its top, the number in what is left.
	box.position = Vector2.ZERO
	box.size = size
	box.pivot_offset = size * 0.5
	var pad: float = DeepUi.pt(3) if DeepUi.phone else 7.0
	var mark: float = icon.custom_minimum_size.x
	## (The plate is the box less its hard shadow at the right and the foot.)
	var depth: float = DeepUi.pt(1.5) if DeepUi.phone else 4.0
	var wide: float = size.x - depth
	var head: float
	if DeepUi.phone:
		icon.position = Vector2((wide - mark) * 0.5, pad).round()
		head = pad + mark
	else:
		var said: Vector2 = word.get_combined_minimum_size()
		## The mark and the word together, centred; the word alone if both will not fit, and
		## the mark alone if the word will not.
		var room: float = wide - 10.0
		word.visible = said.x <= room
		icon.visible = not word.visible or mark + 3.0 + said.x <= room
		var across: float = (mark if icon.visible else 0.0) + ((3.0 if icon.visible else 0.0) + said.x if word.visible else 0.0)
		icon.position = Vector2((wide - across) * 0.5, pad + (said.y - mark) * 0.5).round()
		word.position = Vector2((wide - across) * 0.5 + ((mark + 3.0) if icon.visible else 0.0), pad).round()
		word.size = said
		head = pad + said.y
	_fit_number()
	var num: Vector2 = number.get_combined_minimum_size()
	number.size = Vector2(wide, num.y)
	number.position = Vector2(0, head + maxf(0.0, (size.y - depth - head - pad - num.y) * 0.5)).round()
	number.pivot_offset = number.size * 0.5
	var edge: Vector2 = rest_mark.custom_minimum_size
	rest_mark.size = edge
	rest_mark.position = Vector2((wide - edge.x) * 0.5, head + maxf(0.0, (size.y - depth - head - pad - edge.y) * 0.5)).round()
	box.queue_redraw()

static func compact(count: int) -> String:
	## A count too long for the plate at the text floor: 2,500 as "2.5k", 125,000 as "125k" (a
	## million and more is already short: `DeepUi.number`).
	if absi(count) < 1000 or absi(count) >= 1000000 or DeepRules.infinite(count):
		return DeepUi.number(count)
	if absi(count) < 10000:
		return "%.1fk" % (float(count) / 1000.0)
	return "%dk" % int(float(count) / 1000.0)

func _fit_number() -> void:
	## A long count steps down until it fits the plate; one that will not fit even at the text
	## floor is written short (the plate's hover says it in full).
	var font: Font = number.get_theme_font(&"font")
	## (The number leans, and its hard shadow stands out to the right of it.)
	var room: float = size.x - (DeepUi.pt(10) if DeepUi.phone else 24.0)
	var full: String = DeepUi.number(value)
	for said in [full, compact(value)]:
		number.text = said
		var asked: int = _number_px
		while asked > 8 and font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x > room:
			asked -= 2
		if int(number.get_meta(&"text_asked", -1)) != asked:
			DeepUi.set_text_size(number, asked)
		if font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x <= room:
			break

func set_value(new_value: int, animate: bool = true) -> void:
	## The count as it stands. A rise jolts the number and tells the light (`rang`).
	var was: int = value
	var was_heat: int = heat()
	value = new_value
	_place()
	_paint()
	var lively: bool = animate and not DeepUi.headless() and is_visible_in_tree()
	if value > was and lively:
		_jolt = 1.0
		number.scale = Vector2(1.45, 1.45)
		number.create_tween().tween_property(number, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		## A soft chime, a step higher with every point up to the end of the rail.
		DeepAudio.from(box, "resonance", {"volume": 0.28, "pitch": 1.0 + 0.035 * float(mini(value, FULL_REACH)), "gap": 0.04, "vary": 0.0})
	if value > was:
		rang.emit(value - was)
	if heat() != was_heat:
		heated.emit(heat())
	_wake()

func set_contributions(by_color: Dictionary) -> void:
	contributions = by_color
	box.queue_redraw()

func set_damped(on: bool) -> void:
	if on == damped:
		return
	var was_heat: int = heat()
	damped = on
	_paint()
	if heat() != was_heat:
		heated.emit(heat())
	_wake()

func tone() -> Color:
	## The count's own color: grey at nothing, lavender by five, gold past it; damped, greyer.
	var lit: Color = GREY.lerp(DockLook.RES_LAV, clampf(float(value) / float(FULL_COLOR), 0.0, 1.0))
	if value > FULL_COLOR:
		lit = DockLook.GOLD_HI
	return lit.lerp(GREY, 0.55) if damped else lit

func _paint() -> void:
	## The number: a quiet paper at nothing, paper once the count is anything, the fire's core
	## past the rail's reach. The word and the mark follow the count's color up to lavender.
	var ink: Color = DockLook.PAPER if value > 0 else DockLook.PAPER.lerp(GREY, 0.5)
	var burning: int = heat()
	if burning > 0 and burning < FLAMES.size():
		ink = (FLAMES[burning - 1][0] as Color).lerp(Color.WHITE, 0.25)
	number.add_theme_color_override("font_color", ink)
	var mark_tone: Color = GREY.lightened(0.25).lerp(DockLook.RES_LAV, clampf(float(value) / float(FULL_COLOR), 0.0, 1.0))
	if damped:
		mark_tone = GREY.lightened(0.25)
	icon.modulate = mark_tone
	word.add_theme_color_override("font_color", mark_tone)
	var resting: bool = value == 0
	rest_mark.visible = resting
	rest_mark.modulate = GREY.lightened(0.15)
	number.modulate.a = 0.0 if resting else 1.0
	## The phone's plate is its mark and its number: at nothing the one large mark says both.
	if DeepUi.phone:
		icon.visible = not resting

func _wake() -> void:
	box.queue_redraw()
	_fit_fire()
	## Only a turning frame or a fire needs the clock.
	set_process(not DeepUi.headless() and is_inside_tree() and (value > FULL_COLOR or _jolt > 0.0))

func _process(delta: float) -> void:
	_clock += delta
	_hue = fposmod(_hue + delta / 3.0, 1.0)
	if _jolt > 0.0:
		_jolt = maxf(0.0, _jolt - delta * 2.5)
		box.queue_redraw()
	elif ScreenFx.calm or not is_visible_in_tree():
		box.queue_redraw()
		set_process(false)
		return
	else:
		_idle_for += delta
		if _idle_for >= IDLE_REDRAW:
			_idle_for = fmod(_idle_for, IDLE_REDRAW)
			box.queue_redraw()
	## The prism's number turns through the colors with its flames.
	if heat() >= FLAMES.size():
		number.add_theme_color_override("font_color", Color.from_hsv(fposmod(_clock * 0.35, 1.0), 0.28, 1.0))
	if value <= FULL_COLOR and _jolt <= 0.0:
		set_process(false)

func _outline(rect: Rect2, cut: float) -> PackedVector2Array:
	var points: PackedVector2Array = DockLook.cut_rect(rect, cut)
	points.append(points[0])
	return points

func _draw_plate() -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	if w < 8.0 or h < 8.0:
		return
	var cut: float = DeepUi.pt(4) if DeepUi.phone else 9.0
	var depth: float = DeepUi.pt(1.5) if DeepUi.phone else 4.0
	var line: float = DeepUi.pt(1.2) if DeepUi.phone else 3.0
	var plate := Rect2(Vector2.ZERO, Vector2(w - depth, h - depth))
	box.draw_colored_polygon(DockLook.cut_rect(Rect2(plate.position + Vector2(depth, depth), plate.size), cut), DockLook.INK_DEEP)
	box.draw_colored_polygon(DockLook.cut_rect(plate, cut), DockLook.SLATE.lerp(DockLook.INK, 0.45))
	var burning: int = heat()
	var edge: Rect2 = plate.grow(-line * 0.5)
	var points: PackedVector2Array = _outline(edge, cut - line * 0.3)
	if value <= FULL_COLOR or damped:
		var lit: Color = DockLook.LINE.lerp(DockLook.RES_LAV, clampf(float(value) / float(FULL_COLOR), 0.0, 1.0))
		if damped:
			lit = GREY
		box.draw_polyline(points, lit, line, true)
	else:
		## The wheel laid along the edge and turning (the Birthstone count's frame): a soft wide
		## pass under a sharp one. Past the rail's reach the fire's own colors run round instead.
		var dense := PackedVector2Array()
		for k in range(points.size() - 1):
			for step in range(4):
				dense.append(points[k].lerp(points[k + 1], float(step) / 4.0))
		dense.append(points[0])
		var colors := PackedColorArray()
		var soft := PackedColorArray()
		for k in range(dense.size()):
			var share: float = float(k) / float(dense.size() - 1)
			var lit: Color
			if burning > 0 and burning < FLAMES.size():
				var wave: float = 0.5 + 0.5 * sin(TAU * (share * 2.0 + _hue * 2.0))
				lit = (FLAMES[burning - 1][2] as Color).lerp(FLAMES[burning - 1][0], wave)
			else:
				lit = Color.from_hsv(fposmod(_hue + share, 1.0), 0.62, 1.0)
			colors.append(lit)
			soft.append(Color(lit, 0.3 + 0.3 * _jolt))
		box.draw_polyline_colors(dense, soft, line * 2.6, true)
		box.draw_polyline_colors(dense, colors, line, true)
