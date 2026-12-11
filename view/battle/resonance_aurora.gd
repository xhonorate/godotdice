extends Control
## Resonance as light along the bar (the owner's picks of December 4, 2026: B2 "Glow edge" and
## the X4 "Flare" plate, his ladder L2, S1 at 2,500 and F3 at 5,000; review page
## https://claude.ai/artifact/D8LuScETT9fZ3GUK7jJQP8): the bar's top edge glows in the step's
## color, a short bloom stands over it, and the light hangs down from it into the bar.
##
## Under 25 the bar never changes (the plate alone climbs). From 25 the edge lights; the light
## in the bar is plain to see by 100 and colors the whole bar by 10,000, one smooth color with
## no gaps; motion stays over the bar, never behind the gems and the dice. Each step brings its
## own color (`ResonanceMeter.step_tone`): every color from 1,000, stars twinkling in it from
## 2,500, aurora rays standing over it from 5,000, and at 10,000 Transcendent's moving gold with
## motes rising off the edge. A step reached flashes the light once.
##
## Each gem that rings sends a wave of its color out both ways along the edge from its card.
## The waves are a pool: each runs on its own clock and they add up, so gems ringing together
## never cut each other off (eight live at once; only a ninth pushes the oldest out).
##
## It is one node behind the dock's pages (the dock's first child): one shader on one rect, from
## over the bar to the screen's foot and from edge to edge, and the plate's halo behind the
## cards. `follow` gives it the meter of the page that is up, `ring` the card that rang. Anyone
## who asked for fewer flashes gets it standing still. Headless it draws nothing.

const ScreenFx = preload("res://view/battle/screen_fx.gd")
const DockLook = preload("res://view/battle/dock_look.gd")
const ResonanceMeter = preload("res://view/battle/resonance_meter.gd")

const SHADER: String = """
shader_type canvas_item;
render_mode blend_premul_alpha;
uniform vec2 extent = vec2(1600.0, 490.0);
// How tall the light's room over the bar's top line is, and one desk pixel in this rect's pixels.
uniform float over = 300.0;
uniform float unit = 1.0;
uniform float clock = 0.0;
// The count as the light reads it (ResonanceMeter.level_of): 0 under 25, 1 at 25, 9 at 10,000.
uniform float lvl = 0.0;
uniform float surge = 0.0;
uniform float prism = 0.0;
uniform float gold = 0.0;
uniform float starlit = 0.0;
uniform float aurora = 0.0;
uniform vec4 bright : source_color = vec4(1.0);
uniform vec4 own : source_color = vec4(1.0);
uniform vec4 deep : source_color = vec4(1.0);
uniform vec4 wave_0 = vec4(0.0); uniform vec4 wave_1 = vec4(0.0); uniform vec4 wave_2 = vec4(0.0); uniform vec4 wave_3 = vec4(0.0);
uniform vec4 wave_4 = vec4(0.0); uniform vec4 wave_5 = vec4(0.0); uniform vec4 wave_6 = vec4(0.0); uniform vec4 wave_7 = vec4(0.0);
uniform vec4 tone_0 : source_color = vec4(1.0); uniform vec4 tone_1 : source_color = vec4(1.0); uniform vec4 tone_2 : source_color = vec4(1.0); uniform vec4 tone_3 : source_color = vec4(1.0);
uniform vec4 tone_4 : source_color = vec4(1.0); uniform vec4 tone_5 : source_color = vec4(1.0); uniform vec4 tone_6 : source_color = vec4(1.0); uniform vec4 tone_7 : source_color = vec4(1.0);
const vec3 GOLD = vec3(1.0, 0.851, 0.541);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float s = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { s += a * vnoise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return s / 0.9375;
}
vec3 hsv(float h, float s, float v) {
	vec3 k = clamp(abs(fract(vec3(h) + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return v * mix(vec3(1.0), k, s);
}
// Transcendent: the game's moving gold with a narrow band of every color sweeping through it.
vec3 gold_tone(float k, float x) {
	float s = fract(x / (extent.x * 1.25) - clock * 0.12);
	float band = exp(-pow((s - 0.5) / 0.09, 2.0));
	vec3 g = k < 0.5 ? mix(vec3(0.62, 0.36, 0.05), vec3(1.0, 0.72, 0.25), k * 2.0) : mix(vec3(1.0, 0.72, 0.25), mix(GOLD, vec3(1.0), 0.45), k * 2.0 - 1.0);
	return mix(g, hsv(s * 1.4, mix(0.75, 0.4, k), mix(0.85, 1.0, k)), band * 0.75);
}
// The step's color: k 0 its deep shade, 0.5 its own, 1 its bright; every color, then gold, by place.
vec3 tone(float k, float x) {
	k = clamp(k, 0.0, 1.0);
	vec3 c = k < 0.5 ? mix(deep.rgb, own.rgb, k * 2.0) : mix(own.rgb, bright.rgb, k * 2.0 - 1.0);
	vec3 p = hsv(fract(x / (extent.x * 0.9) - clock * 0.06 + k * 0.1), mix(0.85, 0.3, k), mix(0.78, 1.0, k));
	return mix(mix(c, p, prism), gold_tone(k, x), gold);
}
float lit() { return clamp(lvl, 0.0, 1.0); }
float climb() { return clamp((lvl - 1.0) / 8.0, 0.0, 1.0); }
float room_fade(float h) { return 1.0 - smoothstep(over * 0.6, over * 0.97, h); }
vec4 lay(vec4 under, vec3 c, float a) { a = clamp(a, 0.0, 1.0); return vec4(c * a, a) + under * (1.0 - a); }
vec4 shine(vec4 under, vec3 c, float a) { a = clamp(a, 0.0, 1.0); return vec4(min(under.rgb + c * a, vec3(1.0)), clamp(under.a + a * 0.85, 0.0, 1.0)); }

// A ring's wave: [where it started, its age in seconds, how strong, live].
float swell(vec4 w, float x, float wide) {
	if (w.w < 0.5 || w.y > 1.4) return 0.0;
	float life = 1.0 - w.y / 1.4; life *= life;
	float sp = 760.0 * unit;
	float d1 = (x - w.x - sp * w.y) / wide; float d2 = (x - w.x + sp * w.y) / wide;
	float o = (x - w.x) / (wide * 0.7);
	return w.z * life * (exp(-d1 * d1) + exp(-d2 * d2) + 1.6 * exp(-w.y * 5.0) * exp(-o * o));
}
vec4 waves(float x, float wide) {
	float a0 = swell(wave_0, x, wide); float a1 = swell(wave_1, x, wide); float a2 = swell(wave_2, x, wide); float a3 = swell(wave_3, x, wide);
	float a4 = swell(wave_4, x, wide); float a5 = swell(wave_5, x, wide); float a6 = swell(wave_6, x, wide); float a7 = swell(wave_7, x, wide);
	float s = a0 + a1 + a2 + a3 + a4 + a5 + a6 + a7;
	vec3 c = tone_0.rgb * a0 + tone_1.rgb * a1 + tone_2.rgb * a2 + tone_3.rgb * a3 + tone_4.rgb * a4 + tone_5.rgb * a5 + tone_6.rgb * a6 + tone_7.rgb * a7;
	return vec4(c / max(s, 0.0001), s);
}
// The light hanging down into the bar: plain to see by 100, the whole bar by 10,000.
vec4 fall(vec4 acc, float x, float d, float bar, float k) {
	if (d < 0.0) return acc;
	float g = climb();
	float depth = bar * mix(0.2, 1.7, g);
	float a = lit() * k * exp(-d / (depth * 0.5 + 1.0)) * mix(0.52, 0.92, g) * (1.0 + 0.4 * surge);
	a = max(a, smoothstep(0.42, 1.0, g) * 0.9 * (1.0 - 0.18 * d / bar));
	vec3 col = tone(mix(0.82, 0.25, clamp(d / bar, 0.0, 1.0)) + 0.06 * sin(x / 310.0 + clock * 0.3), x);
	return lay(acc, col, a);
}
// From 2,500: four-point stars, Resonance's own mark, twinkling in the light and the bar.
float stars(vec2 p, float cell, float density) {
	vec2 id = floor(p / cell);
	float r = hash(id);
	if (r > density) return 0.0;
	vec2 off = vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5;
	vec2 q = (fract(p / cell) - 0.5 - off * 0.55) * cell;
	float tw = pow(0.5 + 0.5 * sin(clock * (2.2 + 3.0 * r) + r * 40.0), 3.0);
	float arm = 5.5 * unit * (0.6 + 0.6 * tw);
	float s = exp(-length(q) / (1.3 * unit)) + exp(-abs(q.x) / (0.7 * unit)) * exp(-abs(q.y) / arm) + exp(-abs(q.y) / (0.7 * unit)) * exp(-abs(q.x) / arm);
	return s * tw;
}
// From 5,000: aurora rays standing tall over the glow.
vec4 rays(vec4 acc, float x, float h, float reach, float amount) {
	float t = clock * 0.4;
	float drift = x + t * 55.0 * unit;
	float len = reach * (0.5 + 0.8 * fbm(vec2(drift / (48.0 * unit), t * 0.8)));
	float stri = 0.55 + 0.45 * pow(vnoise(vec2(drift / (5.5 * unit), t * 2.2)), 1.2);
	float k = clamp(1.0 - h / (len + 1.0), 0.0, 1.0);
	float up = smoothstep(len, len * 0.3, h) * stri;
	return lay(acc, tone(0.06 + 0.7 * pow(k, 1.5), x + 200.0), up * amount * room_fade(h));
}

void fragment() {
	vec2 p = UV * extent;
	float x = p.x;
	float y = p.y;
	// Over the bar's top line (h) and down into the bar (d).
	float h = over - y;
	float d = y - over;
	float bar = extent.y - over;
	vec4 acc = vec4(0.0);
	float on = lit();
	if (on > 0.002) {
		float t = clock * mix(0.3, 0.8, climb());
		vec4 rg = waves(x, 80.0 * unit);
		float period = mix(5.5, 1.8, climb());
		float sx = fract(clock / period) * (extent.x + 700.0) - 350.0;
		float sheen = exp(-pow((x - sx) / (130.0 * unit), 2.0));
		float shimmer = 0.8 + 0.2 * sin(x / 140.0 - t * 2.0) * sin(x / 53.0 + t * 1.1);
		float glow = shimmer + 0.8 * sheen + rg.a;
		vec3 col = tone(0.45 + 0.15 * sin(x / 400.0 + t * 0.5), x);
		col = mix(col, rg.rgb, clamp(rg.a, 0.0, 1.0) * 0.8);
		float reach = over * mix(0.14, 0.62, climb()) * (1.0 + 0.4 * surge);
		if (h >= 0.0 && aurora > 0.0) acc = rays(acc, x, h, over * 0.9, aurora);
		if (h >= 0.0) acc = lay(acc, mix(col, tone(0.12, x), clamp(h / (reach + 1.0), 0.0, 1.0)), on * pow(smoothstep(reach, 0.0, h), 1.6) * min(1.0, 0.72 + 0.28 * glow) * room_fade(h));
		acc = fall(acc, x, d, bar, 1.2 * (0.85 + 0.3 * glow));
		if (starlit > 0.0) {
			float st = stars(vec2(x, y), 34.0 * unit, h > 0.0 ? 0.55 * smoothstep(reach * 1.4, 0.0, h) : 0.35);
			acc = shine(acc, mix(tone(1.0, x + 300.0), vec3(1.0), 0.5), starlit * st * 0.9);
		}
		if (gold > 0.0 && h > -4.0) {
			// Transcendent's motes, gold and every color, rising off the edge.
			float cw = 30.0 * unit;
			float c0 = floor(x / cw);
			float r = hash(vec2(c0, 2.7));
			float life = fract(clock * (0.18 + 0.2 * r) + r * 5.0);
			float my = over - 4.0 * unit - life * over * 0.85;
			float mx = (c0 + 0.5) * cw + sin(clock * 1.3 + r * 9.0) * 8.0 * unit;
			float m = exp(-length(vec2(x - mx, y - my)) / (1.6 * unit)) * (1.0 - life) * smoothstep(0.0, 0.1, life);
			vec3 mc = hash(vec2(c0, 5.5)) < 0.4 ? GOLD : hsv(fract(r + clock * 0.05), 0.6, 1.0);
			acc = shine(acc, mc, gold * m * 1.2 * step(r, 0.7));
		}
		acc = shine(acc, mix(tone(1.0, x), vec3(1.0), 0.3), on * exp(-abs(h) / (1.6 * unit)) * glow * 0.7);
	}
	COLOR = vec4(min(acc.rgb, vec3(1.0)), clamp(acc.a, 0.0, 1.0));
}
"""

## How long a ring's wave runs, in seconds; how many may run at once.
const WAVE_SECONDS: float = 1.4
const WAVES: int = 8
## How far over the bar's top line the light has room to stand: the desk's pixels, the phone's points.
const OVER_TALL: float = 300.0
const OVER_TALL_PT: float = 96.0

## The dock this lies behind.
var dock: Control
## The meter being followed: the page that is up.
var meter: ResonanceMeter = null
## Where the delver's slab ends on the screen (kept for the callers), and the paper rule beside
## that slab, which takes the light's color from the first step (the slab keeps its delver's).
var slab_edge: Callable = Callable()
var rule: Control = null:
	set(value):
		if rule != null and is_instance_valid(rule) and rule != value:
			rule.modulate = Color.WHITE
		rule = value

var _glow: ColorRect
var _halo: TextureRect
var _material: ShaderMaterial = null
var _clock: float = 0.0
## The count as the light shows it, eased (up quickly, down slower), and the step its colors
## stand at, eased from one to the next.
var _level: float = 0.0
var _shown_step: float = 0.0
var _flash: float = 0.0
var _surge: float = 0.0
## The live waves: {at, from, tone, strength}. Each keeps its own clock.
var _waves: Array = []

func _init(the_dock: Control) -> void:
	name = "Aurora"
	dock = the_dock
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The plate's halo first, behind the light's own rect.
	_halo = TextureRect.new()
	_halo.name = "Halo"
	_halo.texture = DeepUi.glow_texture()
	_halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_halo.stretch_mode = TextureRect.STRETCH_SCALE
	_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_halo.visible = false
	add_child(_halo)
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
		if meter.stepped.is_connected(_stepped):
			meter.stepped.disconnect(_stepped)
	meter = the_meter
	_waves.clear()
	if meter != null:
		meter.rang.connect(_rang)
		meter.stepped.connect(_stepped)
		_level = _goal_level()
		_shown_step = float(meter.step())
	_wake()

func value() -> int:
	return meter.value if meter != null and is_instance_valid(meter) else 0

func live_waves() -> int:
	return _waves.size()

func ring(global_x: float, tone: Color, gain: int = 1) -> void:
	## A gem rang at `global_x` on the screen: a wave of its color runs out both ways along the
	## edge from there, stronger for a bigger gain. It joins the waves already running.
	if ScreenFx.calm or not is_visible_in_tree():
		return
	var from: float = global_x - _glow.global_position.x
	## (A gain's size on a log scale: +1 a small wave, +8 a strong one, a hundred no stronger than the room.)
	_waves = _waves.filter(func(wave: Dictionary) -> bool: return _clock - float(wave.at) < WAVE_SECONDS)
	_waves.append({"at": _clock, "from": from, "tone": tone, "strength": clampf(0.55 + 0.3 * log(1.0 + float(maxi(1, gain))), 0.7, 1.6)})
	while _waves.size() > WAVES:
		_waves.pop_front()
	_wake()

func _rang(gain: int) -> void:
	## The count climbed with no card named (a battery emptying into it, a Birthstone): a wave
	## from the number itself.
	if _waves.is_empty() or _clock - float(_waves[_waves.size() - 1].at) > 0.25:
		var at: float = meter.get_global_rect().get_center().x if meter != null and meter.is_visible_in_tree() else _glow.global_position.x
		ring(at, meter.tone() if meter != null else DockLook.RES_LAV, gain)

func _stepped(step: int) -> void:
	## A new step: the light flashes once and leaps, and its colors blend over to the step's.
	if step > int(round(_shown_step)) and not DeepUi.headless() and not ScreenFx.calm and is_visible_in_tree():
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
	var room: float = _over_tall()
	_glow.position = Vector2(-mine.x, top - room - mine.y)
	_glow.size = Vector2(screen.x, maxf(4.0, screen.y - top + room))
	if _material != null:
		_material.set_shader_parameter("extent", _glow.size)
		_material.set_shader_parameter("over", room)
		_material.set_shader_parameter("unit", DeepUi.pt(0.6) if DeepUi.phone else 1.0)

func _wake() -> void:
	if DeepUi.headless() or not is_inside_tree():
		return
	set_process(true)

func _goal_level() -> float:
	## Where the light stands for the count: nothing under 25.
	if meter == null or not is_instance_valid(meter):
		return 0.0
	return ResonanceMeter.level_of(meter.value)

func _process(delta: float) -> void:
	if not ScreenFx.calm:
		_clock += delta
	var moving: bool = false
	var goal: float = _goal_level()
	if not is_equal_approx(_level, goal):
		_level = lerpf(_level, goal, minf(1.0, delta * (5.0 if goal > _level else 2.5)))
		if absf(_level - goal) < 0.002:
			_level = goal
		moving = true
	var step_goal: float = float(meter.step()) if meter != null and is_instance_valid(meter) else 0.0
	if not is_equal_approx(_shown_step, step_goal):
		## A step or two blends over in about a third of a second; a great leap does not crawl
		## through every color on its way.
		_shown_step = move_toward(_shown_step, step_goal, delta * maxf(3.5 if step_goal > _shown_step else 2.0, absf(step_goal - _shown_step) * 4.0))
		moving = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 1.6)
		moving = true
	if _surge > 0.0:
		_surge = maxf(0.0, _surge - delta * 1.4)
		moving = true
	_waves = _waves.filter(func(wave: Dictionary) -> bool: return _clock - float(wave.at) < WAVE_SECONDS)
	var lit: bool = _show()
	## Nothing lit and nothing easing: nothing to turn.
	var count: int = value()
	if not lit and not moving and count <= 0:
		set_process(false)
	elif ScreenFx.calm and not moving:
		set_process(false)

func settle() -> void:
	## A turn or a fight opens: the light stands where the count does at once (nothing, as a
	## rule), with no wave still running and no flash, so last turn's glow is never seen easing
	## away over the new turn's dice (playtest, December 9, 2026).
	_waves.clear()
	_flash = 0.0
	_surge = 0.0
	_level = _goal_level()
	_shown_step = float(meter.step()) if meter != null and is_instance_valid(meter) else 0.0
	_show()
	_wake()

func _show() -> bool:
	## Lays the light as it stands; whether any of it is lit.
	var lit: bool = _level > 0.002
	_glow.visible = lit and _material != null
	if rule != null and is_instance_valid(rule):
		rule.modulate = DockLook.PAPER.lerp(light_tone(0.0), clampf(_level, 0.0, 0.85)).lerp(Color.WHITE, 0.25) if lit else Color.WHITE
	if lit:
		_paint()
	_place_halo()
	return lit

func _damped() -> bool:
	return meter != null and is_instance_valid(meter) and meter.damped

func _tone_at(k: float, share: float) -> Color:
	## The step's color the light stands at; a Null Shade's grey while it is damped.
	if _damped():
		return ResonanceMeter.GREY.lightened(0.15 + 0.4 * k)
	return ResonanceMeter.step_mix(maxf(_shown_step, 1.0), k, _clock, share)

func _paint() -> void:
	if _material == null:
		return
	var calm: bool = _damped()
	var shown: float = 0.0 if calm else _shown_step
	_material.set_shader_parameter("clock", _clock)
	_material.set_shader_parameter("lvl", _level)
	_material.set_shader_parameter("surge", _surge * _surge * (3.0 - 2.0 * _surge) + 0.5 * _flash * _flash)
	_material.set_shader_parameter("prism", clampf(shown - float(ResonanceMeter.EVERY_COLOR - 1), 0.0, 1.0))
	_material.set_shader_parameter("gold", clampf(shown - float(ResonanceMeter.TRANSCENDENT - 1), 0.0, 1.0))
	_material.set_shader_parameter("starlit", clampf(shown - float(ResonanceMeter.STARLIT - 1), 0.0, 1.0))
	_material.set_shader_parameter("aurora", clampf(shown - float(ResonanceMeter.AURORA - 1), 0.0, 1.0))
	## The colors of the step itself (the shader lays every color and the gold over them).
	var held: float = clampf(shown, 1.0, float(ResonanceMeter.EVERY_COLOR - 1))
	_material.set_shader_parameter("bright", _tone_at(1.0, 0.5) if calm else ResonanceMeter.step_mix(held, 1.0))
	_material.set_shader_parameter("own", _tone_at(0.5, 0.5) if calm else ResonanceMeter.step_mix(held, 0.5))
	_material.set_shader_parameter("deep", _tone_at(0.0, 0.5) if calm else ResonanceMeter.step_mix(held, 0.0))
	for k in range(WAVES):
		var packed := Vector4.ZERO
		var tone := Color.WHITE
		if k < _waves.size():
			var wave: Dictionary = _waves[k]
			packed = Vector4(float(wave.from), _clock - float(wave.at), float(wave.strength), 1.0)
			tone = wave.tone
		_material.set_shader_parameter("wave_%d" % k, packed)
		_material.set_shader_parameter("tone_%d" % k, tone)

func _place_halo() -> void:
	## The plate's halo, behind the cards and the dice: a faint lavender as the count climbs to
	## 25, then the step's own color, wider and brighter each step, breathing.
	var count: int = value()
	if meter == null or not is_instance_valid(meter) or not meter.box.is_visible_in_tree() or count <= 0 or DeepUi.headless():
		_halo.visible = false
		return
	var level01: float = clampf((_level - 1.0) / 8.0, 0.0, 1.0)
	var under: bool = meter.step() <= 0
	var beat: float = 0.5 + 0.5 * sin(_clock * lerpf(2.0, 5.0, level01))
	var unit: float = DeepUi.pt(0.6) if DeepUi.phone else 1.0
	var reach: float = (40.0 + 30.0 * clampf(float(count) / float(ResonanceMeter.FULL_REACH), 0.0, 1.0) if under else 80.0 + 130.0 * level01) * unit * (1.0 + 0.08 * beat + 0.3 * _surge)
	var strength: float = 0.28 * clampf(float(count) / float(ResonanceMeter.FULL_REACH), 0.0, 1.0) if under else 0.4 + 0.3 * level01
	var centre: Vector2 = meter.box.get_global_rect().get_center() - global_position
	_halo.position = centre - Vector2(reach, reach)
	_halo.size = Vector2(reach, reach) * 2.0
	var tone: Color = DockLook.RES_LAV if under else _tone_at(0.75, 0.5)
	if _damped():
		tone = ResonanceMeter.GREY.lightened(0.3)
	_halo.modulate = Color(tone, strength)
	_halo.visible = true

func light_tone(share: float = 0.5) -> Color:
	## The light's color at a place along the bar right now (0 its left end, 1 its right): what
	## something lit by it takes (the slab's rule, a spark).
	var count: int = value()
	if count <= 0 or (meter != null and is_instance_valid(meter) and meter.step() <= 0 and not _damped()):
		return DockLook.PAPER
	return _tone_at(0.6, share)
