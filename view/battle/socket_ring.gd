extends Control
## (A socket's ring, moved out of battle_screen.gd on December 2, 2026 so the workshop can draw
## one without loading the fight's screen: the owner's workshop review L2. battle_screen.gd
## keeps `SocketRing` as a name for it.)
## A character's socket: a bezel in the socket's color (six arcs for a Rainbow, two halves
## for a two-tone socket), a crown for the Birthstone, and a glow that wakes when the hand
## in the tray would fire the stone set in it. A socket showing its gem's color is lit
## (`shown` 1, a soft halo); one that does not show it is greyed (`shown` 0).
var color: String = DeepContent.SOCKET_RAINBOW:
	set(value):
		color = value
		_shown_colors = DeepContent.socket_colors(value)
		_rainbow = DeepContent.is_rainbow(value)
		_band_key = ""
var empty: bool = false
var shown: int = -1:
	set(value):
		if value != shown:
			shown = value
			queue_redraw()
			if value == 1 and _rainbow:
				set_process(true)
var birth_tint: Color = DeepUi.ACCENT
## A Void ring standing in a socket's own place (its first rider, the socket being empty):
## the socket's dark well behind the dashes, as a set gem has.
var front: bool = false
## Buried or clouded: hatched across, so a socket that cannot fire reads as one.
var blocked: bool = false:
	set(value):
		if value != blocked:
			blocked = value
			queue_redraw()
## The stone that stood here is elsewhere (a creature holds it) or gone (snuffed out): a
## dashed outline of it, and a dark ring for the gone one.
var ghost: bool = false:
	set(value):
		if value != ghost:
			ghost = value
			queue_redraw()
var dark: bool = false:
	set(value):
		if value != dark:
			dark = value
			queue_redraw()
var _ready_glow: float = 0.0
var _goal: float = 0.0
var _clock: float = 0.0
var _flash: float = 0.0
## The colors the socket shows, read once from its color (`_band_tone` asks for them at
## every corner of the band).
var _shown_colors: Array = []
var _rainbow: bool = true
## The bezel band as laid last (`_lay_band`): its corners, their colors, and what they were
## laid for, so a still ring only lays it again when it changes.
var _band_key: String = ""
var _band_points := PackedVector2Array()
var _band_tones := PackedColorArray()
static var _band_indices := PackedInt32Array()
func _init(socket_color: String, is_empty: bool) -> void:
	color = socket_color
	empty = is_empty
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(DeepUi.MARKED_GROUP)
func set_ready(on: bool) -> void:
	_goal = 1.0 if on else 0.0
	set_process(true)
func fire() -> void:
	_flash = 1.0
	set_process(true)
func _process(delta: float) -> void:
	## Only a flash (a gem firing) moves now: the card around it says awake or asleep.
	_clock += delta
	_ready_glow = move_toward(_ready_glow, _goal, delta * 4.0)
	_flash = maxf(0.0, _flash - delta * 2.2)
	queue_redraw()
	if _flash <= 0.0 and is_equal_approx(_ready_glow, _goal):
		set_process(false)
## How often a lit Rainbow's sweep was drawn again (kept for the callers that read it).
const SWEEP_REDRAW: float = 1.0 / 20.0
var _sweep_for: float = 0.0
func _draw() -> void:
	## The socket inside its card (the Poster socket cards): no ring any more. An empty socket
	## is an ink well with a slate rim; a socket that cannot fire is hatched across; a stone
	## held elsewhere is a dashed outline; a firing gem flashes white over its field.
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.47
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.45 * _flash))
	if color == "VOID":
		if front and blocked:
			_hatch(centre, radius)
		return
	if empty:
		var well: float = radius * 0.74
		draw_circle(centre, well, DeepUi.INK)
		draw_arc(centre, well - 1.5, 0, TAU, 48, Color("1b2440"), 3.0, true)
		## Settings > Comfort > Color marks: the shape of the stone it takes, at the well's
		## lower right. A set stone wears its own (Thumbs.GemThumb).
		if not _rainbow:
			DeepUi.draw_color_mark(self, centre + Vector2.from_angle(PI * 0.25) * well, clampf(radius * 0.3, 6.0, 11.0), _mark_key())
	if dark:
		draw_circle(centre, radius * 0.9, Color(0, 0, 0, 0.55))
	if ghost:
		var tone: Color = DeepUi.socket_tone(color, DeepUi.MUTED)
		var dash_tone := Color(tone, 0.3 if dark else 0.6)
		for k in range(12):
			var a: float = TAU * float(k) / 12.0
			draw_arc(centre, radius * 0.78, a, a + TAU / 30.0, 6, dash_tone, 1.5, true)
		var r: float = radius * 0.5
		var pts: Array = [centre + Vector2(0, -r), centre + Vector2(r, -r * 0.3), centre + Vector2(r * 0.62, r), centre + Vector2(-r * 0.62, r), centre + Vector2(-r, -r * 0.3)]
		for i in range(5):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % 5]
			for d in range(3):
				draw_line(a.lerp(b, float(d) / 3.0 + 0.05), a.lerp(b, float(d) / 3.0 + 0.23), dash_tone, 1.5, true)
	if blocked:
		_hatch(centre, radius)
## How many facets the bezel band is drawn in: enough that a gradient reads as a sweep.
const BAND_STEPS: int = 72
func _band_tone(angle: float) -> Color:
	## The bezel's color at an angle round the ring (0 at the right, going clockwise).
	## A Rainbow sweeps the whole wheel round, turning slowly while the ring is awake, with
	## the seam closed so no two hues meet hard; a two-tone socket melts its pair into each
	## other, one at the top and one at the bottom; a plain socket is its own color, and
	## the Birthstone its tint.
	if _rainbow:
		var t: float = fposmod((angle + PI * 0.5) / TAU - _clock * 0.05, 1.0)
		return Color.from_hsv(t, 0.62, 1.0)
	if _shown_colors.size() == 2:
		var a: Color = DeepUi.color(str(_shown_colors[0]))
		var b: Color = DeepUi.color(str(_shown_colors[1]))
		## 0 at the top (the first color), 1 at the bottom (the second), easing between.
		var w: float = 0.5 - 0.5 * cos(angle + PI * 0.5)
		w = clampf((w - 0.3) / 0.4, 0.0, 1.0)
		return a.lerp(b, smoothstep(0.0, 1.0, w))
	if color == "BIRTHSTONE":
		return birth_tint.lightened(0.15)
	return DeepUi.socket_tone(color, DeepUi.MUTED)
func _fill_tone(tone: Color) -> Color:
	## What pools in the well: a Rainbow's pale shimmer, a two-tone's two colors mixed, a
	## plain socket's own tint.
	if _rainbow:
		return Color.from_hsv(fposmod(0.6 - _clock * 0.05, 1.0), 0.35, 1.0)
	if _shown_colors.size() == 2:
		return DeepUi.color(str(_shown_colors[0])).lerp(DeepUi.color(str(_shown_colors[1])), 0.5)
	return tone
func _bezel(centre: Vector2, inner: float, outer: float, strength: float) -> void:
	## The band, as BAND_STEPS facets with their colors blended across the corners, so the
	## sweep is smooth. Each facet is shaded as turned metal: lighter toward the inner edge
	## and under the light (top-left), darker toward the outer edge and in the shadow
	## (bottom-right), so a plain Red socket reads as a ring of red metal rather than a
	## flat line.
	## Neighbouring facets share their corners, so each corner's color is worked out once and
	## the band goes to the renderer as one strip of triangles: drawn facet by facet it cost a
	## few milliseconds a frame for every ring awake in the dock (October 30). A still ring
	## lays it again only when it changes; a Rainbow's turns every frame it is awake.
	var key: String = "%s|%s|%s|%s|%s" % [centre, inner, outer, strength, birth_tint]
	if _rainbow or key != _band_key:
		_band_key = key
		_lay_band(centre, inner, outer, strength)
	if _band_indices.is_empty():
		for step in range(BAND_STEPS):
			var next: int = (step + 1) % BAND_STEPS
			## Corners 2k on the outer edge and 2k + 1 on the inner: a facet is the quad
			## outer k, outer k+1, inner k+1, inner k.
			for corner in [step * 2, next * 2, next * 2 + 1, step * 2, next * 2 + 1, step * 2 + 1]:
				_band_indices.append(corner)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _band_indices, _band_points, _band_tones)
func _lay_band(centre: Vector2, inner: float, outer: float, strength: float) -> void:
	var light_from: float = -PI * 0.75
	_band_points.resize(BAND_STEPS * 2)
	_band_tones.resize(BAND_STEPS * 2)
	for step in range(BAND_STEPS):
		var angle: float = TAU * float(step) / float(BAND_STEPS)
		var along := Vector2.from_angle(angle)
		var base: Color = _band_tone(angle)
		var sheen: float = 0.5 + 0.5 * cos(angle - light_from)
		_band_points[step * 2] = centre + along * outer
		_band_points[step * 2 + 1] = centre + along * inner
		_band_tones[step * 2] = Color(base.lightened(0.05).lerp(base.darkened(0.35), 1.0 - sheen), strength)
		_band_tones[step * 2 + 1] = Color(base.lightened(0.35).lerp(base.darkened(0.05), 1.0 - sheen), strength)
func _halo_tone(tone: Color) -> Color:
	## A lit Rainbow socket glows pale and shifting; a lit colored one in its color, a
	## two-tone in the mix of its two.
	return _fill_tone(tone)
func _mark_key() -> String:
	## The color mark an empty socket wears: its color, the first of a two-tone pair, and
	## none for a Rainbow (every stone fits it).
	return str(_shown_colors[0]) if _shown_colors.size() == 2 else color
func _wake_glow(centre: Vector2, radius: float, tone: Color) -> void:
	if _ready_glow > 0.01 or _flash > 0.0:
		var pulse: float = 0.75 + 0.25 * sin(_clock * 5.0)
		var reach: float = radius * (2.4 + _flash * 1.2)
		draw_texture_rect(DeepUi.glow_texture(), Rect2(centre - Vector2(reach, reach) * 0.5, Vector2(reach, reach)), false, Color(tone.lerp(Color.WHITE, _flash * 0.5), 0.35 * _ready_glow * pulse + 0.8 * _flash))
func _hatch(centre: Vector2, radius: float) -> void:
	var step: float = 7.0
	var x: float = -radius
	while x < radius * 2.0:
		var a: Vector2 = centre + Vector2(x - radius, radius)
		var b: Vector2 = centre + Vector2(x, -radius)
		draw_line(a, b, Color(0.9, 0.9, 1.0, 0.22), 2.0, true)
		x += step
