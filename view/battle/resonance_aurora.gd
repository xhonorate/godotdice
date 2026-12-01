extends Control
## Resonance as light in the whole bar (the owner's picks of December 1, 2026: the Aurora's
## place, the ridgelines' look, "the fire's range" for its rules, and one set of waves from the
## bar's foot to over its top, not two): a range of ridges, drawn line behind line, each hiding
## the lines behind it, each with its own light hanging under it.
##
## Up to the rail's reach the range stands inside the bar, behind the rail and the dice: three
## ridges, nothing at 0, low and lavender up to five, then the whole wheel, taller with every
## point until at twenty-five their peaks touch the bar's top line.
## Past the rail's reach it burns and climbs out over the bar: the same ridges grow through the
## top line and more stand behind them over the room, in the fire's own color, white-hot just
## over the bar and its dark tone at the back. The fire changes as the count passes each of
## `ResonanceMeter.HEATS` (the owner: a thousand and ten thousand deserve their own):
##   26     Ablaze: orange, five ridges over the bar.
##   100    Blue fire: six, taller, faster, sharper, embers climbing off them.
##   1,000  Starfire: white and violet, seven.
##   10,000 Prismatic: eight, every color of the wheel laid along the bar and drifting.
## A fire catches with a surge (the whole range leaps and settles, the bar flashes). No gem owns
## a ridge: each gem that rings sends a peak of its own color running along the whole range from
## its card, bigger for a bigger gain.
##
## It is one node behind the dock's pages (the dock's first child) and one shader on one rect,
## from over the bar to the screen's foot and from edge to edge; `follow` gives it the meter of
## the page that is up, `ring` the card that rang. The damage count's glowing lights
## (`Tally._ignite`) are its embers. Anyone who asked for fewer flashes gets it standing still.
## Headless it draws nothing.

const ScreenFx = preload("res://view/battle/screen_fx.gd")
const DockLook = preload("res://view/battle/dock_look.gd")
const ResonanceMeter = preload("res://view/battle/resonance_meter.gd")

const SHADER: String = """
shader_type canvas_item;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec2 extent = vec2(1600.0, 490.0);
// How tall the bar stands from the screen's foot to its top line, in this rect's pixels.
uniform float band_tall = 190.0;
uniform float clock = 0.0;
// The range inside the bar: 0 nothing, 1 its peaks at the top line, a little more once it burns.
uniform float grow = 0.0;
uniform float power = 0.0;
uniform float wheel = 0.0;
uniform float burn = 0.0;
uniform float prism = 0.0;
// The ridges over the bar: how many, how far apart, how tall; how fast and how sharp all of them are.
uniform float over_rows = 0.0;
uniform float over_gap = 12.0;
uniform float reach = 0.0;
uniform float tempo = 1.0;
uniform float grain = 1.0;
uniform float thick = 1.0;
uniform float surge = 0.0;
uniform float flash = 0.0;
uniform vec4 lavender : source_color = vec4(0.89, 0.8, 1.0, 1.0);
uniform vec4 fire_core : source_color = vec4(1.0, 0.97, 0.7, 1.0);
uniform vec4 fire_body : source_color = vec4(1.0, 0.6, 0.15, 1.0);
uniform vec4 fire_tip : source_color = vec4(0.8, 0.15, 0.05, 1.0);
uniform vec4 wave_a = vec4(0.0);
uniform vec4 wave_b = vec4(0.0);
uniform vec4 wave_c = vec4(0.0);
uniform vec4 tone_a : source_color = vec4(1.0);
uniform vec4 tone_b : source_color = vec4(1.0);
uniform vec4 tone_c : source_color = vec4(1.0);
const vec3 INK = vec3(0.04, 0.05, 0.094);

vec3 hsv(float h, float s, float v) {
	vec3 k = clamp(abs(fract(vec3(h) + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return v * mix(vec3(1.0), k, s);
}

float swell(vec4 wave, float x) {
	// A ring's wave: a band `wave.z` wide at `wave.x`, as strong as `wave.y`.
	float d = (x - wave.x) / max(1.0, wave.z);
	return wave.y * exp(-d * d);
}

float crest(float x, float tt, float row) {
	// A ridge's height along the bar (0 to about 1): broad humps that drift, finer peaks on
	// them, a ripple running along.
	float hump = pow(clamp(texture(noise_tex, vec2(x / 520.0 + row * 0.19, tt * 0.22 + row * 0.11)).r * 1.6 - 0.3, 0.0, 1.0), 1.5);
	float fine = texture(noise_tex, vec2(x / 190.0 * grain + row * 0.37, tt * 0.7 + row * 0.5)).r;
	float ripple = 0.5 + 0.5 * sin(x * 0.07 * grain - tt * 6.0 + row * 1.7);
	return hump * (0.4 + 0.6 * fine) * (0.86 + 0.14 * ripple) + 0.02 * ripple;
}

vec3 fire_tone(float x, float k) {
	// The fire's three tones along `k` (0 its dark tip, 0.5 its own color, 1 its core); the
	// prism lays the wheel along the bar.
	float hue = fract(x / 620.0 - clock / 9.0);
	vec3 core = mix(fire_core.rgb, hsv(hue, 0.3, 1.0), prism);
	vec3 body = mix(fire_body.rgb, hsv(hue + 0.04, 0.72, 1.0), prism);
	vec3 tip = mix(fire_tip.rgb, hsv(hue + 0.14, 0.9, 0.92), prism);
	return k < 0.5 ? mix(tip, body, clamp(k * 2.0, 0.0, 1.0)) : mix(body, core, clamp(k * 2.0 - 1.0, 0.0, 1.0));
}

vec4 over(vec4 under, vec3 tone, float alpha) {
	float a = clamp(alpha, 0.0, 1.0);
	float out_a = a + under.a * (1.0 - a);
	vec3 out_c = (tone * a + under.rgb * under.a * (1.0 - a)) / max(0.0001, out_a);
	return vec4(out_c, out_a);
}

void fragment() {
	vec2 p = UV * extent;
	float x = p.x;
	// From the screen's foot up: the bar's top line is at `band_tall`.
	float y = extent.y - p.y;
	float t = clock * tempo;
	float wa = swell(wave_a, x);
	float wb = swell(wave_b, x);
	float wc = swell(wave_c, x);
	float ring = wa + wb + wc;
	float pulse = clamp(ring, 0.0, 1.0);
	vec3 pulse_tone = (tone_a.rgb * wa + tone_b.rgb * wb + tone_c.rgb * wc) / max(0.001, ring);
	float push = 1.0 + 0.6 * surge + 1.2 * ring + 0.5 * flash;
	float hue = fract(x / 620.0 - clock / 9.0);
	float hatch = 0.7 + 0.3 * step(fract(x / 6.0), 0.5);
	vec4 acc = vec4(0.0);
	// The fire's glow on the air just over the bar.
	acc = over(acc, fire_tone(x, 0.5), burn * exp(-max(y - band_tall, 0.0) / (reach * 0.5 + 1.0)) * 0.2 * step(band_tall, y));
	// The ridges, front to back: three rooted in the bar, the rest standing over it. One range:
	// each hides the lines behind it, and its light hangs down to the ridge in front of it.
	float cover = -100.0;
	for (int i = 0; i < 11; i++) {
		float fi = float(i);
		float j = fi - 3.0;
		float inside = step(fi, 2.5);
		float base = mix(band_tall + 3.0 + j * over_gap, band_tall * (0.05 + 0.3 * fi) * grow, inside);
		float tall = mix(reach * (1.0 - j * 0.05), band_tall * 0.36 * grow, inside) * push;
		float shown = mix(clamp(over_rows - j, 0.0, 1.0), 1.0, inside);
		float gap = mix(over_gap, band_tall * 0.3 * grow, inside);
		float k = mix(1.0 - 0.88 * j / max(1.0, over_rows - 1.0), 0.45 + 0.17 * fi, inside);
		if (shown > 0.0) {
			float yi = base + tall * crest(x, t, fi);
			float slope = dFdx(yi) / max(0.0001, abs(dFdx(p.x)));
			float d = abs(y - yi) / sqrt(1.0 + slope * slope);
			float near = mix(1.0 - j / max(1.0, over_rows - 1.0), 0.6, inside);
			vec3 tone = mix(mix(lavender.rgb, hsv(hue + fi * 0.1, 0.62, 1.0), wheel), fire_tone(x + fi * 60.0, k), burn);
			tone = mix(tone, pulse_tone, pulse * 0.9);
			float seen = step(cover + 3.0, y) * shown;
			float hang = step(y, yi) * step(cover, y) * shown;
			acc = over(acc, tone, hang * ((0.14 + 0.2 * burn) * inside + 0.66 * exp(-(yi - y) / (12.0 + gap * 1.2))) * hatch);
			acc = over(acc, INK, (1.0 - smoothstep((4.0 + near) * thick, (5.6 + near) * thick, d)) * 0.8 * seen);
			acc = over(acc, tone, exp(-d / (8.0 * thick)) * 0.3 * seen);
			acc = over(acc, mix(tone, vec3(1.0), 0.25 * near + 0.4 * pulse), (1.0 - smoothstep((1.8 + near * 0.9) * thick, (3.0 + near * 1.1) * thick, d)) * seen);
			cover = max(cover, yi);
		}
	}
	// It thins out toward the top of its room, and with the count's own strength.
	float room = 1.0 - smoothstep(extent.y - 36.0, extent.y - 4.0, y);
	COLOR = vec4(acc.rgb, acc.a * room * mix(0.72, 1.0, power));
}
"""

## How long a ring's wave runs, in seconds, and how wide it is.
const WAVE_SECONDS: float = 1.1
const WAVE_WIDTH: float = 120.0
## How far over the bar's top line the range has room to stand (the desk's pixels, the phone's
## points), and each fire's [how tall its ridges stand over the bar, how fast, how sharp, how
## many ridges, how far apart], in the desk's pixels (the phone's are `PHONE_SHARE` of them).
const OVER_TALL: float = 300.0
const OVER_TALL_PT: float = 96.0
const PHONE_SHARE: float = 0.62
const RANGES: Array = [[62.0, 1.0, 1.0, 5.0, 12.0], [84.0, 1.4, 1.3, 6.0, 14.0], [100.0, 1.2, 1.15, 7.0, 16.0], [120.0, 1.45, 1.25, 8.0, 17.5]]
## Under the rail's reach: slow and soft, nothing over the bar.
const CALM_RANGE: Array = [0.0, 0.7, 0.85, 0.0, 12.0]

## The dock this lies behind.
var dock: Control
## The meter being followed: the page that is up.
var meter: ResonanceMeter = null
## Where the delver's slab ends on the screen (kept for the callers), and the paper rule beside
## that slab, which takes the light's color while there is any (the slab keeps its delver's).
var slab_edge: Callable = Callable()
var rule: Control = null:
	set(value):
		if rule != null and is_instance_valid(rule) and rule != value:
			rule.modulate = Color.WHITE
		rule = value

var _glow: ColorRect
var _material: ShaderMaterial = null
var _noise: NoiseTexture2D = null
var _embers: CPUParticles2D = null
var _ember_fit: Array = []
var _clock: float = 0.0
var _rise: float = 0.0
var _wheel: float = 0.0
var _burn: float = 0.0
var _power: float = 0.0
var _prism: float = 0.0
var _heat: int = 0
var _heat_shown: float = 0.0
var _flash: float = 0.0
var _surge: float = 0.0
var _waves: Array = []
var _core: Color = Color.WHITE
var _body: Color = Color.WHITE
var _tip: Color = Color.WHITE

func _init(the_dock: Control) -> void:
	name = "Aurora"
	dock = the_dock
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow = ColorRect.new()
	_glow.name = "Glow"
	_glow.color = Color.WHITE
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.visible = false
	add_child(_glow)
	if not DeepUi.headless():
		var shader := Shader.new()
		shader.code = SHADER
		_material = ShaderMaterial.new()
		_material.shader = shader
		_glow.material = _material
		## The noise every ridge is drawn from: made once, tiling.
		var grain := FastNoiseLite.new()
		grain.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		grain.frequency = 0.012
		grain.fractal_octaves = 2
		grain.seed = 7
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.noise = grain
		_material.set_shader_parameter("noise_tex", _noise)
		_embers = CPUParticles2D.new()
		_embers.name = "Embers"
		_embers.texture = DeepUi.glow_texture()
		_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_embers.direction = Vector2.UP
		_embers.emitting = false
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 0.5))
		curve.add_point(Vector2(0.25, 1.0))
		curve.add_point(Vector2(1.0, 0.0))
		_embers.scale_amount_curve = curve
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_embers.material = add
		add_child(_embers)
	set_process(false)

func _ready() -> void:
	item_rect_changed.connect(_cover)
	if dock != null:
		dock.item_rect_changed.connect(_cover)
	_cover()

func follow(the_meter: ResonanceMeter) -> void:
	## The page that is up: its count is the one the bar shows, at once (no climb played).
	if meter == the_meter:
		return
	if meter != null and is_instance_valid(meter):
		if meter.rang.is_connected(_rang):
			meter.rang.disconnect(_rang)
		if meter.heated.is_connected(_heated):
			meter.heated.disconnect(_heated)
	meter = the_meter
	_waves.clear()
	if meter != null:
		meter.rang.connect(_rang)
		meter.heated.connect(_heated)
		_heat = meter.heat()
		_heat_shown = float(_heat)
	_wake()

func value() -> int:
	return meter.value if meter != null and is_instance_valid(meter) else 0

func ring(global_x: float, tone: Color, gain: int = 1) -> void:
	## A gem rang at `global_x` on the screen: a peak of its color runs out along the range,
	## bigger for a bigger gain; into a fire, it feeds it.
	if DeepUi.headless() or ScreenFx.calm or not is_visible_in_tree():
		return
	var from: float = global_x - _glow.global_position.x
	## (A gain's size on a log scale: +1 a small peak, +8 a tall one, a hundred no taller than the room.)
	_waves.append({"at": _clock, "from": from, "tone": tone, "strength": clampf(0.55 + 0.3 * log(1.0 + float(maxi(1, gain))), 0.7, 1.6)})
	while _waves.size() > 3:
		_waves.pop_front()
	if _heat > 0:
		_surge = minf(1.0, _surge + 0.45)
	_wake()

func _rang(gain: int) -> void:
	## The count climbed with no card named (a battery emptying into it, a Birthstone): a wave
	## from the number itself.
	if _waves.is_empty() or _clock - float(_waves[_waves.size() - 1].at) > 0.25:
		var at: float = meter.get_global_rect().get_center().x if meter != null and meter.is_visible_in_tree() else _glow.global_position.x
		ring(at, meter.tone() if meter != null else DockLook.RES_LAV, gain)

func _heated(heat: int) -> void:
	## A fire started, or a hotter one: the bar flashes once and the whole range leaps.
	var was: int = _heat
	_heat = heat
	if heat > was and not DeepUi.headless() and not ScreenFx.calm and is_visible_in_tree():
		_flash = 1.0
		_surge = 1.0
	_wake()

func _over_tall() -> float:
	return DeepUi.pt(OVER_TALL_PT) if DeepUi.phone else OVER_TALL

func _cover() -> void:
	## One rect from over the bar to the screen's foot, from edge to edge of the screen.
	if dock == null or not is_instance_valid(dock) or not is_inside_tree():
		return
	var screen: Vector2 = get_viewport_rect().size
	var top: float = dock.get_global_rect().position.y
	var mine: Vector2 = global_position
	var over: float = _over_tall()
	_glow.position = Vector2(-mine.x, top - over - mine.y)
	_glow.size = Vector2(screen.x, maxf(4.0, screen.y - top + over))
	if _material != null:
		_material.set_shader_parameter("extent", _glow.size)
		_material.set_shader_parameter("band_tall", maxf(4.0, screen.y - top))
		_material.set_shader_parameter("thick", 1.25 if DeepUi.phone else 1.0)
	_ember_fit = []

func _wake() -> void:
	if DeepUi.headless() or not is_inside_tree():
		return
	set_process(true)

func _goals() -> Array:
	## [rise, wheel, burn, power, prism] for the count as it stands.
	var count: int = value()
	if count <= 0:
		## Sinking away, it keeps the colors it had.
		return [0.0, _wheel, _burn, 0.0, _prism]
	var damped: bool = meter != null and meter.damped
	var reach: float = clampf(float(count) / float(ResonanceMeter.FULL_REACH), 0.0, 1.0)
	var rise: float = 0.2 + 0.8 * reach
	var wheel: float = clampf(float(count - ResonanceMeter.FULL_COLOR + 1), 0.0, 1.0)
	var heat: int = 0 if damped else ResonanceMeter.heat_of(count)
	if heat > 0:
		rise = 1.22 + 0.03 * float(heat)
	if damped:
		wheel = 0.0
	return [rise, wheel, 1.0 if heat > 0 else 0.0, 0.35 + 0.65 * reach, 1.0 if heat >= ResonanceMeter.FLAMES.size() else 0.0]

func _process(delta: float) -> void:
	if not ScreenFx.calm:
		_clock += delta
	var goals: Array = _goals()
	var moving: bool = false
	var now: Array = [_rise, _wheel, _burn, _power, _prism]
	for k in range(now.size()):
		var goal: float = float(goals[k])
		if not is_equal_approx(float(now[k]), goal):
			## Up quickly, down a little slower: the range climbs with the count and sinks after it.
			var pace: float = 5.0 if goal > float(now[k]) else 2.6
			now[k] = lerpf(float(now[k]), goal, minf(1.0, delta * pace))
			if absf(float(now[k]) - goal) < 0.003:
				now[k] = goal
			moving = true
	_rise = now[0]
	_wheel = now[1]
	_burn = now[2]
	_power = now[3]
	_prism = now[4]
	## The fire's shape eases from one heat to the next, and sinks away with the count.
	var heat_goal: float = float(_heat) if value() > 0 else 0.0
	if not is_equal_approx(_heat_shown, heat_goal):
		_heat_shown = move_toward(_heat_shown, heat_goal, delta * 3.0)
		moving = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 1.6)
		moving = true
	if _surge > 0.0:
		_surge = maxf(0.0, _surge - delta * 1.5)
		moving = true
	var kept: Array = []
	for wave in _waves:
		if _clock - float(wave.at) < WAVE_SECONDS:
			kept.append(wave)
	_waves = kept
	var lit: bool = _rise > 0.002 or _flash > 0.0 or not _waves.is_empty() or _heat_shown > 0.0
	_glow.visible = lit and _material != null
	if not lit and value() <= 0:
		_wheel = 0.0
		_burn = 0.0
		_prism = 0.0
	if rule != null and is_instance_valid(rule):
		rule.modulate = DockLook.PAPER.lerp(light_tone(0.0), clampf(_rise * 2.0, 0.0, 0.85)).lerp(Color.WHITE, 0.25) if lit else Color.WHITE
	if lit:
		_paint()
	_burn_embers()
	## At rest with nothing lit there is nothing to turn.
	if not lit and not moving:
		set_process(false)
	elif ScreenFx.calm and not moving:
		set_process(false)

func _fire_tones() -> void:
	## The fire's three colors, eased from one heat to the next.
	var low: int = clampi(int(floor(_heat_shown)), 1, ResonanceMeter.FLAMES.size())
	var high: int = clampi(low + 1, 1, ResonanceMeter.FLAMES.size())
	var share: float = clampf(_heat_shown - float(low), 0.0, 1.0)
	_core = (ResonanceMeter.FLAMES[low - 1][0] as Color).lerp(ResonanceMeter.FLAMES[high - 1][0], share)
	_body = (ResonanceMeter.FLAMES[low - 1][1] as Color).lerp(ResonanceMeter.FLAMES[high - 1][1], share)
	_tip = (ResonanceMeter.FLAMES[low - 1][2] as Color).lerp(ResonanceMeter.FLAMES[high - 1][2], share).darkened(0.12)

func range_shape() -> Array:
	## [how tall the ridges over the bar stand, how fast, how sharp, how many, how far apart]
	## right now: nothing over the bar under the rail's reach, each fire's own past it.
	var shape: Array = []
	if _heat_shown < 1.0:
		for k in range(5):
			shape.append(lerpf(float(CALM_RANGE[k]), float(RANGES[0][k]), clampf(_heat_shown, 0.0, 1.0)))
	else:
		var low: int = clampi(int(floor(_heat_shown)), 1, RANGES.size())
		var high: int = clampi(low + 1, 1, RANGES.size())
		var share: float = clampf(_heat_shown - float(low), 0.0, 1.0)
		for k in range(5):
			shape.append(lerpf(float(RANGES[low - 1][k]), float(RANGES[high - 1][k]), share))
	if DeepUi.phone:
		shape[0] = float(shape[0]) * PHONE_SHARE * DeepUi.PT
		shape[4] = float(shape[4]) * PHONE_SHARE * DeepUi.PT
	return shape

func _wave_packed(index: int) -> Vector4:
	## A ring's wave as the shader reads it: [where it is along the bar, how strong, how wide, 0].
	if index >= _waves.size():
		return Vector4.ZERO
	var wave: Dictionary = _waves[index]
	var age: float = clampf((_clock - float(wave.at)) / WAVE_SECONDS, 0.0, 1.0)
	## It runs out to the right, easing, and fades as it goes.
	var eased: float = 1.0 - pow(1.0 - age, 2.2)
	var reach: float = _glow.size.x - float(wave.from)
	var width: float = (DeepUi.pt(WAVE_WIDTH * 0.5) if DeepUi.phone else WAVE_WIDTH) * (0.6 + 0.8 * age)
	return Vector4(float(wave.from) + reach * eased, float(wave.strength) * (1.0 - age) * (1.0 - age), width, 0.0)

func _paint() -> void:
	if _material == null:
		return
	_fire_tones()
	var shape: Array = range_shape()
	_material.set_shader_parameter("grow", _rise)
	_material.set_shader_parameter("wheel", _wheel)
	_material.set_shader_parameter("burn", _burn)
	_material.set_shader_parameter("power", _power)
	_material.set_shader_parameter("prism", _prism)
	_material.set_shader_parameter("clock", _clock)
	_material.set_shader_parameter("flash", _flash * _flash)
	_material.set_shader_parameter("surge", _surge * _surge * (3.0 - 2.0 * _surge))
	_material.set_shader_parameter("reach", float(shape[0]))
	_material.set_shader_parameter("tempo", float(shape[1]))
	_material.set_shader_parameter("grain", float(shape[2]))
	_material.set_shader_parameter("over_rows", float(shape[3]))
	_material.set_shader_parameter("over_gap", float(shape[4]))
	_material.set_shader_parameter("fire_core", _core)
	_material.set_shader_parameter("fire_body", _body)
	_material.set_shader_parameter("fire_tip", _tip)
	_material.set_shader_parameter("lavender", ResonanceMeter.GREY.lightened(0.35) if meter != null and meter.damped else DockLook.RES_LAV)
	var names: Array = ["a", "b", "c"]
	for k in range(3):
		_material.set_shader_parameter("wave_" + str(names[k]), _wave_packed(k))
		_material.set_shader_parameter("tone_" + str(names[k]), (_waves[k].tone as Color) if k < _waves.size() else Color.WHITE)

func light_tone(share: float = 0.5) -> Color:
	## The light's color at a place along the bar right now (0 its left end, 1 its right): what
	## something lit by it takes (the slab's rule, a spark).
	var count: int = value()
	if count <= 0:
		return DockLook.PAPER
	if meter != null and meter.damped:
		return ResonanceMeter.GREY.lightened(0.35)
	if _burn > 0.5:
		return ResonanceMeter.flame_tone(maxi(1, _heat), 1, _clock, share)
	if count <= ResonanceMeter.FULL_COLOR:
		return DockLook.PAPER.lerp(DockLook.RES_LAV, clampf(float(count) / float(ResonanceMeter.FULL_COLOR), 0.0, 1.0))
	return Color.from_hsv(fposmod(share * (_glow.size.x / 620.0) - _clock / 9.0, 1.0), 0.62, 1.0)

func _burn_embers() -> void:
	## From blue fire up, a scatter of embers climbs out of the ridges over the bar (the count's
	## own glowing lights). Fitted again only when the fire, the room or the calm setting changes.
	if _embers == null:
		return
	var heat: int = _heat if _burn > 0.5 and value() > 0 else 0
	if heat < 2:
		_embers.emitting = false
		return
	var across: float = _glow.size.x
	var fit: Array = [heat, roundf(across), ScreenFx.calm]
	if fit != _ember_fit:
		_ember_fit = fit
		var hotter: float = float(heat - 1)
		var tall: float = float(range_shape()[0])
		var tones: Array = ResonanceMeter.RAMPS[clampi(heat, 1, ResonanceMeter.RAMPS.size()) - 1]
		_embers.position = Vector2(_glow.position.x + across * 0.5, _glow.position.y + _over_tall() - tall * 0.6)
		_embers.emission_rect_extents = Vector2(across * 0.5, tall * 0.5)
		_embers.color_initial_ramp = ResonanceMeter.wheel() if heat >= ResonanceMeter.RAMPS.size() else null
		_embers.color_ramp = ResonanceMeter.ramp(tones, 1.0)
		_embers.amount = maxi(4, int(across / 100.0 * (2.4 + 1.0 * hotter) * (0.35 if ScreenFx.calm else 1.0)))
		_embers.lifetime = 1.0 + 0.15 * hotter
		_embers.spread = 20.0
		_embers.initial_velocity_min = 70.0 + 12.0 * hotter
		_embers.initial_velocity_max = 150.0 + 28.0 * hotter
		_embers.gravity = Vector2(0, -30)
		_embers.scale_amount_min = 0.05
		_embers.scale_amount_max = 0.12
	_embers.emitting = true
