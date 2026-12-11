extends Control
## Resonance's number (the owner's hotbar round 3, December 1, 2026: R1's placement; the light
## round of December 4, 2026: B2 Glow edge with the X4 Flare plate): a cut-corner ink plate
## standing in the dock between the rail and the dice, the word small over the number, large.
## The light itself is the whole bar's (`resonance_aurora.gd`, which reads this: `value`,
## `damped`, `rang` each time the count climbs and `stepped` each time it reaches a new step).
##
## Under 25 the bar never changes: the plate alone climbs, its edge from slate to lavender by
## five and a faint lavender glow growing in it. Then the count climbs through nine steps
## (`STEPS`), each with its own color and a word called out over the plate (`STEP_WORDS`):
## lavender, periwinkle, hot pink at 100, crimson, tangerine; every color at 1,000, stars at
## 2,500, the aurora at 5,000, Transcendent's moving gold at 10,000. The plate glows in the
## step's colors with its frame turning, and from 100 it burns (the damage count's own fire,
## `Tally._ignite`), round its top and sides, bigger at each step. A Null Shade in the room
## damps it all: grey.

const ScreenFx = preload("res://view/battle/screen_fx.gd")
const DockLook = preload("res://view/battle/dock_look.gd")
const Motes = preload("res://view/gems/motes.gd")

## How wide the plate stands in the dock's row: the desk's pixels, the phone's points.
const WIDTH: float = 96.0
const WIDTH_PT: float = 33.0
## Lavender by five, and the first step at the rail's reach.
const FULL_COLOR: int = 5
const FULL_REACH: int = 25
const GREY := Color("59658a")
## (Kept for the callers that read it.)
const DEEP := Color("8f5bf0")
## The nine steps the count climbs (the owner, December 4, 2026: "100, 1000, and 10000 are the
## biggest breakpoints").
const STEPS: Array = [25, 50, 100, 250, 500, 1000, 2500, 5000, 10000]
## The three that change the most: a new color at 100, every color at 1,000, Transcendent at 10,000.
const BIG_STEPS: Array = [3, 6, 9]
## What is called out over the plate as each step is reached (his set W3, "Sound", with his two
## words for 25 and 5,000).
const STEP_WORDS: Array = ["Resonant", "Ringing", "Resounding!", "Echoing", "Booming!", "Thunderous!", "Deafening!", "Shattering!", "Transcendent!"]
## The first five steps' colors, bright, its own and deep (his ladder L2, "Neon").
const STEP_TONES: Array = [
	[Color("f6eeff"), Color("c8a2ff"), Color("7a45e0")],
	[Color("e6eeff"), Color("8aa6ff"), Color("3a4fd0")],
	[Color("ffe0f2"), Color("ff3fb4"), Color("a0105f")],
	[Color("ffd6da"), Color("ff3a4a"), Color("a0101e")],
	[Color("ffe2c0"), Color("ff8a2a"), Color("c2410c")]]
## The steps past the colors: every color, then stars added, then the aurora, then Transcendent.
const EVERY_COLOR: int = 6
const STARLIT: int = 7
const AURORA: int = 8
const TRANSCENDENT: int = 9

## The count rose by this much (the aurora sends a wave; the screen may do more).
signal rang(gain: int)
## A new step was reached, or the count fell back (0 for none): the light and the screen mark it.
signal stepped(step: int)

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
var _jolt: float = 0.0
var _jolt_tween: Tween = null
var _idle_for: float = 0.0
var _number_px: int = 46
## The step the plate's colors stand at, eased from one to the next.
var _shown_step: float = 0.0
## The fire (body and core) and the one-shot bursts a ring throws into it, taken in turn so that
## gems ringing together never cut each other's off; the step they were last fitted to.
var _fire: CPUParticles2D = null
var _fire_core: CPUParticles2D = null
var _bursts: Array = []
var _burst_next: int = 0
var _fire_step: int = -1
var _motes: Control = null
## A new step's ring going out from the plate (seconds left, and whether it was a big one).
var _shock: Control
var _shock_left: float = 0.0
var _shock_big: bool = false
## How often the frame is laid again while it only turns, in seconds.
const IDLE_REDRAW: float = 1.0 / 30.0

static func step_of(count: int) -> int:
	## Which of the nine steps a count has reached: 0 for none.
	if DeepRules.infinite(count):
		return STEPS.size() if count > 0 else 0
	var step: int = 0
	for at in STEPS:
		if count >= int(at):
			step += 1
	return step

static func level_of(count: int) -> float:
	## The count as the light reads it: 0 under the first step, then the step plus how far it is
	## (on a log scale) toward the next, so 1.0 at 25, 3.0 at 100, 9.0 at 10,000.
	if count < int(STEPS[0]):
		return 0.0
	if DeepRules.infinite(count):
		return float(STEPS.size()) + 0.999
	var i: int = 0
	while i < STEPS.size() - 1 and count >= int(STEPS[i + 1]):
		i += 1
	var low: float = float(STEPS[i])
	var high: float = float(STEPS[i + 1]) if i < STEPS.size() - 1 else low * 10.0
	return float(i + 1) + minf(0.999, log(float(count) / low) / log(high / low))

static func gold_tone(k: float, share: float, clock: float) -> Color:
	## Transcendent: the game's moving gold (`DeepUi.TRANSCENDENT_TONE`), deep to bright along
	## `k`, with a narrow band of every color sweeping through it the way the word is written.
	var s: float = fposmod(share / 1.25 - clock * 0.12, 1.0)
	var band: float = exp(-pow((s - 0.5) / 0.09, 2.0))
	var dark := Color(0.62, 0.36, 0.05)
	var mid := Color(1.0, 0.72, 0.25)
	var light: Color = DeepUi.TRANSCENDENT_TONE.lerp(Color.WHITE, 0.45)
	var g: Color = dark.lerp(mid, k * 2.0) if k < 0.5 else mid.lerp(light, k * 2.0 - 1.0)
	return g.lerp(Color.from_hsv(fposmod(s * 1.4, 1.0), lerpf(0.75, 0.4, k), lerpf(0.85, 1.0, k)), band * 0.75)

static func step_tone(step: int, k: float, clock: float = 0.0, share: float = 0.5) -> Color:
	## A step's color along `k`: 0 its deep shade, 0.5 its own, 1 its bright. Under the first
	## step, lavender; past the five colors every color, laid by `share` and drifting with
	## `clock`; at the last, Transcendent's gold.
	k = clampf(k, 0.0, 1.0)
	if step <= 0:
		return DockLook.RES_LAV
	if step >= TRANSCENDENT:
		return gold_tone(k, share, clock)
	if step >= EVERY_COLOR:
		return Color.from_hsv(fposmod(share - clock * 0.06 + k * 0.1, 1.0), lerpf(0.85, 0.3, k), lerpf(0.78, 1.0, k))
	var tones: Array = STEP_TONES[step - 1]
	return (tones[2] as Color).lerp(tones[1], k * 2.0) if k < 0.5 else (tones[1] as Color).lerp(tones[0], k * 2.0 - 1.0)

static func step_mix(shown: float, k: float, clock: float = 0.0, share: float = 0.5) -> Color:
	## `step_tone` at a step between two (a new one blending in).
	var low: int = clampi(int(floor(shown)), 0, STEPS.size())
	var high: int = mini(low + 1, STEPS.size())
	return step_tone(low, k, clock, share).lerp(step_tone(high, k, clock, share), clampf(shown - float(low), 0.0, 1.0))

func step() -> int:
	return 0 if damped else step_of(value)

static func ramp(tones: Array, strength: float) -> Gradient:
	var out := Gradient.new()
	out.set_color(0, Color(tones[0], (tones[0] as Color).a * strength))
	out.add_point(0.35, Color(tones[1], (tones[1] as Color).a * strength))
	out.set_color(1, tones[2])
	return out

static func wheel() -> Gradient:
	## Every hue, for the lights of every color: each takes its own color off it.
	var out := Gradient.new()
	out.set_color(0, Color.from_hsv(0.0, 0.65, 1.0))
	for k in range(1, 6):
		out.add_point(float(k) / 6.0, Color.from_hsv(float(k) / 6.0, 0.65, 1.0))
	out.set_color(1, Color.from_hsv(0.999, 0.65, 1.0))
	return out

static func gold_wheel() -> Gradient:
	## Transcendent's flames: mostly gold, a few of every color.
	var out := Gradient.new()
	out.set_color(0, Color("ffb83a"))
	out.add_point(0.55, DeepUi.TRANSCENDENT_TONE)
	out.add_point(0.68, Color.from_hsv(0.92, 0.6, 1.0))
	out.add_point(0.8, Color.from_hsv(0.5, 0.6, 1.0))
	out.add_point(0.9, Color.from_hsv(0.75, 0.6, 1.0))
	out.set_color(1, Color("ffb83a"))
	return out

func _fire_level() -> float:
	## How hard the plate burns: not at all under 100, 0 at 100, 1 at 10,000.
	var burning: int = step()
	if burning < BIG_STEPS[0]:
		return -1.0
	return clampf((level_of(value) - float(BIG_STEPS[0])) / float(TRANSCENDENT - BIG_STEPS[0]), 0.0, 1.0)

func _flame(additive: bool) -> CPUParticles2D:
	## One layer of the fire, from behind the plate's top edge and both its sides: lights that
	## rise off the top, and lean out and up off the sides (the owner: fire "around" the plate).
	var flames := CPUParticles2D.new()
	flames.texture = DeepUi.glow_texture()
	flames.emission_shape = CPUParticles2D.EMISSION_SHAPE_DIRECTED_POINTS
	flames.direction = Vector2.RIGHT
	flames.spread = 14.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	flames.scale_amount_curve = curve
	if additive:
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		flames.material = add
	flames.show_behind_parent = true
	flames.emitting = false
	box.add_child(flames)
	return flames

func _edge_points() -> Array:
	## Where the fire comes from: along the plate's top, and down the top four fifths of each
	## side, with the way each spot sends its flame.
	var wide: float = box.size.x - _depth()
	var high: float = box.size.y - _depth()
	var cut: float = DeepUi.pt(4) if DeepUi.phone else 9.0
	var points := PackedVector2Array()
	var normals := PackedVector2Array()
	for i in range(10):
		points.append(Vector2(lerpf(cut, wide - cut, float(i) / 9.0), 3.0))
		normals.append(Vector2.UP)
	for i in range(6):
		var y: float = lerpf(cut, high * 0.85, float(i) / 5.0)
		points.append(Vector2(1.0, y))
		normals.append(Vector2(-0.62, -0.78))
		points.append(Vector2(wide - 1.0, y))
		normals.append(Vector2(0.62, -0.78))
	return [points, normals]

func _fit_flame(flames: CPUParticles2D, level: float, amount: int, core: bool) -> void:
	var small: float = 0.6 if DeepUi.phone else 1.0
	var grow: float = 0.85 + 0.6 * level
	var edges: Array = _edge_points()
	flames.emission_points = edges[0]
	flames.emission_normals = edges[1]
	if flames.amount != amount:
		flames.amount = amount
	flames.lifetime = 0.42 + 0.2 * level
	flames.gravity = Vector2(0, -80.0 * small)
	flames.initial_velocity_min = 60.0 * grow * small
	flames.initial_velocity_max = 150.0 * grow * small
	## (Twice the damage count's flame: a plate is a bigger thing to burn round than a number.)
	var size: float = (0.55 if core else 1.0) * (0.9 + 0.6 * level) * small * 2.0
	flames.scale_amount_min = 0.16 * size
	flames.scale_amount_max = 0.34 * size
	var burning: int = step()
	flames.color_initial_ramp = null
	if burning >= TRANSCENDENT and not core:
		flames.color_initial_ramp = gold_wheel()
	elif burning >= EVERY_COLOR and not core:
		flames.color_initial_ramp = wheel()
	var ramp_out := Gradient.new()
	if core:
		var bright: Color = step_tone(burning, 1.0) if burning < EVERY_COLOR else Color(1.0, 0.97, 0.9)
		ramp_out.set_color(0, Color(bright, 0.75))
		ramp_out.add_point(0.45, Color(bright, 0.0))
		ramp_out.set_color(1, Color(bright, 0.0))
	elif burning >= EVERY_COLOR:
		ramp_out.set_color(0, Color(1, 1, 1, 0.7))
		ramp_out.add_point(0.3, Color(1, 1, 1, 0.7))
		ramp_out.set_color(1, Color(0.6, 0.6, 0.6, 0.0))
	else:
		ramp_out.set_color(0, Color(step_tone(burning, 0.55), 0.7))
		ramp_out.add_point(0.3, Color(step_tone(burning, 0.55), 0.7))
		ramp_out.set_color(1, Color(step_tone(burning, 0.1), 0.0))
	flames.color_ramp = ramp_out

func _fit_fire() -> void:
	## Past 100 the plate burns, the way a figure that finishes what it hits does
	## (`Tally._ignite`), round its top and sides in the step's colors, harder at each step.
	if DeepUi.headless() or not is_inside_tree():
		return
	var level: float = _fire_level()
	if level < 0.0:
		for flames in [_fire, _fire_core]:
			if flames != null:
				flames.emitting = false
		_fire_step = 0
		_fit_motes()
		return
	if _fire == null:
		_fire = _flame(false)
		_fire.name = "Fire"
		_fire_core = _flame(true)
		_fire_core.name = "FireCore"
	var burning: int = step()
	if burning != _fire_step:
		_fire_step = burning
		var calm: float = 0.35 if ScreenFx.calm else 1.0
		var share: float = 0.6 if DeepUi.phone else 1.0
		_fit_flame(_fire, level, maxi(12, int((64.0 + 120.0 * level) * calm * share)), false)
		_fit_flame(_fire_core, level, maxi(8, int((30.0 + 60.0 * level) * calm * share)), true)
		for flames in _bursts:
			_fit_flame(flames, level, (flames as CPUParticles2D).amount, false)
	for flames in [_fire, _fire_core]:
		(flames as CPUParticles2D).emitting = true
	_fit_motes()

func _fit_motes() -> void:
	## Transcendent's ring of motes, going round the plate (the ring a Transcendent stone wears).
	var wanted: bool = step() >= TRANSCENDENT and not DeepUi.headless()
	if wanted and _motes == null:
		_motes = Motes.new()
		_motes.name = "Motes"
		_motes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(_motes)
	if _motes != null:
		_motes.visible = wanted
		var wide: float = box.size.x - _depth()
		_motes.position = Vector2(-wide * 0.5, 0.0)
		_motes.size = Vector2(wide * 2.0, box.size.y - _depth())

func burst(gain: int) -> void:
	## A ring landing on a burning plate throws a puff of flame. Three in turn, so rings close
	## together each keep theirs.
	if _fire == null or _fire_level() < 0.0 or ScreenFx.calm or DeepUi.headless():
		return
	if _bursts.size() < 3:
		var flames := _flame(false)
		flames.name = "Burst%d" % _bursts.size()
		flames.one_shot = true
		flames.explosiveness = 0.85
		flames.amount = 14
		_fit_flame(flames, _fire_level(), 14, false)
		_bursts.append(flames)
	var puff: CPUParticles2D = _bursts[_burst_next % _bursts.size()]
	_burst_next += 1
	puff.amount = clampi(8 + 3 * int(log(1.0 + float(maxi(1, gain))) * 3.0), 8, 30)
	puff.restart()
	puff.emitting = true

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
	## A new step's ring, drawn over the plate and out past it.
	_shock = Control.new()
	_shock.name = "Shock"
	_shock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shock.draw.connect(_draw_shock)
	box.add_child(_shock)
	resized.connect(_place)
	_place()
	_paint()
	set_process(false)

func _ready() -> void:
	visibility_changed.connect(_wake)
	_wake()

func _depth() -> float:
	## The plate's hard shadow, at the right and the foot.
	return DeepUi.pt(1.5) if DeepUi.phone else 4.0

func _place() -> void:
	## The plate fills the meter; the word small along its top, the number in what is left. Put
	## away on the phone (no room taken, `_paint`), the plate keeps its size, hidden, standing
	## where it will come in: what flies to the count still has somewhere to go.
	var s: Vector2 = size
	if DeepUi.phone:
		s.x = maxf(s.x, DeepUi.pt(WIDTH_PT))
	box.position = Vector2(size.x - s.x, 0.0)
	box.size = s
	box.pivot_offset = s * 0.5
	var pad: float = DeepUi.pt(3) if DeepUi.phone else 7.0
	var mark: float = icon.custom_minimum_size.x
	var depth: float = _depth()
	var wide: float = s.x - depth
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
	number.position = Vector2(0, head + maxf(0.0, (s.y - depth - head - pad - num.y) * 0.5)).round()
	number.pivot_offset = number.size * 0.5
	var edge: Vector2 = rest_mark.custom_minimum_size
	rest_mark.size = edge
	rest_mark.position = Vector2((wide - edge.x) * 0.5, head + maxf(0.0, (s.y - depth - head - pad - edge.y) * 0.5)).round()
	_shock.position = Vector2.ZERO
	_shock.size = Vector2(wide, s.y - depth)
	if _fire != null:
		var edges: Array = _edge_points()
		for flames in [_fire, _fire_core] + _bursts:
			(flames as CPUParticles2D).emission_points = edges[0]
			(flames as CPUParticles2D).emission_normals = edges[1]
	_fit_motes()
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
	var room: float = box.size.x - (DeepUi.pt(10) if DeepUi.phone else 24.0)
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
	## The count as it stands. A rise jolts the number (rises close together add to the jolt
	## rather than start it again), puffs the fire and tells the light (`rang`).
	var was: int = value
	var was_step: int = step()
	value = new_value
	_place()
	_paint()
	var lively: bool = animate and not DeepUi.headless() and is_visible_in_tree()
	if value > was and lively:
		_jolt = minf(1.0, _jolt + 0.6)
		var from: float = minf(1.5, maxf(number.scale.x, 1.0) + 0.3)
		if _jolt_tween != null and _jolt_tween.is_valid():
			_jolt_tween.kill()
		number.scale = Vector2(from, from)
		_jolt_tween = number.create_tween()
		_jolt_tween.tween_property(number, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		## A soft chime, a step higher with every point up to the first step.
		DeepAudio.from(box, "resonance", {"volume": 0.28, "pitch": 1.0 + 0.035 * float(mini(value, FULL_REACH)), "gap": 0.04, "vary": 0.0})
	if value > was:
		rang.emit(value - was)
		if lively:
			burst(value - was)
	var now_step: int = step()
	if now_step != was_step:
		if now_step > was_step and lively and not ScreenFx.calm:
			_shock_left = 1.2 if BIG_STEPS.any(func(at: int) -> bool: return at > was_step and at <= now_step) else 0.9
			_shock_big = _shock_left > 1.0
		stepped.emit(now_step)
	_wake()

func settle() -> void:
	## A turn or a fight opens: the plate's colors stand at its count's step at once, with no
	## step's ring going out and no fire left burning from last turn's count (playtest,
	## December 9, 2026: last turn's glow was seen again as the next turn opened).
	_shown_step = float(step())
	_shock_left = 0.0
	_jolt = 0.0
	if _jolt_tween != null and _jolt_tween.is_valid():
		_jolt_tween.kill()
	number.scale = Vector2.ONE
	## Every flame already in the air goes out with the count, not over its lifetime: the fire
	## is let go and lit again (`_fit_fire`) if the count still burns.
	for flames in [_fire, _fire_core] + _bursts:
		if flames != null and is_instance_valid(flames):
			flames.queue_free()
	_fire = null
	_fire_core = null
	_bursts.clear()
	_burst_next = 0
	_fire_step = -1
	if _shock != null:
		_shock.queue_redraw()
	_paint()
	_wake()

func set_contributions(by_color: Dictionary) -> void:
	contributions = by_color
	box.queue_redraw()

func set_damped(on: bool) -> void:
	if on == damped:
		return
	var was_step: int = step()
	damped = on
	_paint()
	if step() != was_step:
		stepped.emit(step())
	_wake()

func tone() -> Color:
	## The count's own color: grey at nothing, lavender by five, its step's own color past 25;
	## damped, greyer.
	var lit: Color = GREY.lerp(DockLook.RES_LAV, clampf(float(value) / float(FULL_COLOR), 0.0, 1.0))
	if step_of(value) > 0:
		lit = step_tone(step_of(value), 0.6, _clock, 0.5)
	return lit.lerp(GREY, 0.55) if damped else lit

func _number_tone() -> Color:
	if value <= 0:
		return DockLook.PAPER.lerp(GREY, 0.5)
	if damped or step() <= 0:
		return DockLook.PAPER
	return step_mix(_shown_step, 1.0, _clock, 0.4).lerp(Color.WHITE, 0.3)

func _paint() -> void:
	## The number: a quiet paper at nothing, paper once the count is anything, its step's bright
	## tone past 25. The word and the mark follow the count's color up to lavender, then the step's.
	number.add_theme_color_override("font_color", _number_tone())
	var mark_tone: Color = GREY.lightened(0.25).lerp(DockLook.RES_LAV, clampf(float(value) / float(FULL_COLOR), 0.0, 1.0))
	if step() > 0:
		mark_tone = step_mix(_shown_step, 1.0, _clock, 0.5)
	if damped:
		mark_tone = GREY.lightened(0.25)
	icon.modulate = mark_tone
	word.add_theme_color_override("font_color", mark_tone)
	var resting: bool = value == 0
	rest_mark.visible = resting
	rest_mark.modulate = GREY.lightened(0.15)
	number.modulate.a = 0.0 if resting else 1.0
	## The phone's plate is its mark and its number, and at nothing it is put away and takes no
	## room in the dock's row (the phone pass D1, December 3, 2026: an empty plate read as an
	## empty slot). The rail keeps to the left and the dice to the right, so it comes in between
	## them with the first gem that rings and nothing moves.
	if DeepUi.phone:
		icon.visible = not resting
		var tucked: bool = resting and not damped
		box.visible = not tucked
		var wide: float = 0.0 if tucked else DeepUi.pt(WIDTH_PT)
		if not is_equal_approx(custom_minimum_size.x, wide):
			custom_minimum_size.x = wide

func _wake() -> void:
	box.queue_redraw()
	_fit_fire()
	## A turning frame, a step's colors easing in, a fire or a shock needs the clock.
	set_process(not DeepUi.headless() and is_inside_tree() and (step() > 0 or value > FULL_COLOR or _jolt > 0.0 or _shock_left > 0.0 or not is_equal_approx(_shown_step, float(step()))))

func _process(delta: float) -> void:
	if not ScreenFx.calm:
		_clock += delta
	var goal: float = float(step())
	if not is_equal_approx(_shown_step, goal):
		## Up quickly, down slower: a new step's colors blend in over a quarter second or so.
		_shown_step = move_toward(_shown_step, goal, delta * maxf(3.5 if goal > _shown_step else 2.0, absf(goal - _shown_step) * 4.0))
		_paint()
	if _shock_left > 0.0:
		_shock_left = maxf(0.0, _shock_left - delta)
		_shock.queue_redraw()
	if _jolt > 0.0:
		_jolt = maxf(0.0, _jolt - delta * 2.4)
		box.queue_redraw()
	elif ScreenFx.calm or not is_visible_in_tree():
		box.queue_redraw()
		if _shock_left <= 0.0 and is_equal_approx(_shown_step, goal):
			set_process(false)
		return
	else:
		_idle_for += delta
		if _idle_for >= IDLE_REDRAW:
			_idle_for = fmod(_idle_for, IDLE_REDRAW)
			box.queue_redraw()
	## Every color and Transcendent's gold move along the number with the frame.
	if step() >= EVERY_COLOR:
		number.add_theme_color_override("font_color", _number_tone())
	if value <= FULL_COLOR and step() <= 0 and _jolt <= 0.0 and _shock_left <= 0.0 and is_equal_approx(_shown_step, goal):
		set_process(false)

func _outline(rect: Rect2, cut: float) -> PackedVector2Array:
	var points: PackedVector2Array = DockLook.cut_rect(rect, cut)
	points.append(points[0])
	return points

func _level01() -> float:
	return 0.0 if step() <= 0 else clampf((level_of(value) - 1.0) / 8.0, 0.0, 1.0)

func _draw_plate() -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	if w < 8.0 or h < 8.0:
		return
	var cut: float = DeepUi.pt(4) if DeepUi.phone else 9.0
	var depth: float = _depth()
	var line: float = DeepUi.pt(1.2) if DeepUi.phone else 3.0
	var plate := Rect2(Vector2.ZERO, Vector2(w - depth, h - depth))
	box.draw_colored_polygon(DockLook.cut_rect(Rect2(plate.position + Vector2(depth, depth), plate.size), cut), DockLook.INK_DEEP)
	box.draw_colored_polygon(DockLook.cut_rect(plate, cut), DockLook.SLATE.lerp(DockLook.INK, 0.45))
	var stepping: int = step()
	var lit_level: float = _level01()
	## A glow inside the plate in the step's color: faint lavender as the count climbs to 25.
	if value > 0:
		var glow_a: float = 0.18 * clampf(float(value) / float(FULL_REACH), 0.0, 1.0) if stepping <= 0 else 0.25 + 0.25 * lit_level
		var inner: Color = GREY.lightened(0.3) if damped else (DockLook.RES_LAV if stepping <= 0 else step_mix(_shown_step, 0.6, _clock, 0.5))
		var glow_rect := Rect2(plate.size * Vector2(0.03, 0.12), plate.size * Vector2(0.94, 0.86))
		box.draw_texture_rect(DeepUi.glow_texture(), glow_rect, false, Color(inner, glow_a))
	var edge: Rect2 = plate.grow(-line * 0.5)
	var points: PackedVector2Array = _outline(edge, cut - line * 0.3)
	if stepping <= 0:
		var lit: Color = DockLook.LINE.lerp(DockLook.RES_LAV, clampf(float(value) / float(FULL_COLOR), 0.0, 1.0))
		if damped:
			lit = GREY
		box.draw_polyline(points, lit, line, true)
	else:
		## The step's colors running round the frame, a soft wide pass under a sharp one,
		## turning quicker and glowing wider as the count climbs.
		var dense := PackedVector2Array()
		for k in range(points.size() - 1):
			for sub in range(6):
				dense.append(points[k].lerp(points[k + 1], float(sub) / 6.0))
		dense.append(points[0])
		var turn: float = _clock * (0.25 + 0.6 * lit_level)
		var colors := PackedColorArray()
		var soft := PackedColorArray()
		for k in range(dense.size()):
			var share: float = float(k) / float(dense.size() - 1)
			var wave: float = 0.5 + 0.5 * sin(TAU * (share * 2.0 + turn))
			var lit: Color = step_mix(_shown_step, 0.35 + 0.65 * wave, _clock, share)
			colors.append(lit)
			soft.append(Color(lit, 0.28 + 0.25 * _jolt))
		box.draw_polyline_colors(dense, soft, line * (2.6 + 2.0 * lit_level), true)
		box.draw_polyline_colors(dense, colors, line * 1.25, true)

func _draw_shock() -> void:
	## A new step's ring going out from the plate: wider and heavier at 100, 1,000 and 10,000.
	if _shock_left <= 0.0:
		return
	var life: float = 1.2 if _shock_big else 0.9
	var k: float = 1.0 - _shock_left / life
	var reach: float = (20.0 + k * (360.0 if _shock_big else 220.0)) * (0.6 if DeepUi.phone else 1.0)
	var centre: Vector2 = _shock.size * 0.5
	var tone_now: Color = step_mix(_shown_step, 0.95, _clock, 0.5)
	var width: float = ((3.0 if DeepUi.phone else 5.0) * (1.6 if _shock_big else 1.0) * (1.0 - k) + 1.0)
	_shock.draw_set_transform(centre, 0.0, Vector2(1.0, 0.8))
	_shock.draw_arc(Vector2.ZERO, reach, 0.0, TAU, 64, Color(tone_now, (1.0 - k) * 0.9), width, true)
	_shock.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
