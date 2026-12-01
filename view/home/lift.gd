extends Control
## The lift between the workshop and the mine. For a moment the screen is the shaft: the cage
## drops past the strata of every mine (or rises past them on the way home), slows, and the
## shaft opens onto wherever it stopped. The screens behind have already changed when it
## starts; the ride only covers the change, and a click cuts it short.
##
## Drawn in the Poster look (November 27, 2026, docs/POSTER.md): every stratum is a leaning
## color field in its mine's own rock with its name set large across it, a paper sliver where
## one gives way to the next; the shaft is an ink column; and where the cage is bound is a
## banner that bangs in under it, on a field of the mine it stops at (the accent on the way
## home).

## The whole ride, and when it starts opening onto the screen behind, in seconds: a third
## quicker than it was (1.25 and 0.8; the owner approved it, November 21, 2026).
const RIDE: float = 0.85
const OPEN_AT: float = 0.55
## How far the ride's clock may lag the real one. It steps at most a frame's worth at a time
## (`_process`), so a long frame while the screen behind is built does not make the strata
## jump; but on a machine building in many long frames that stretched a 1.25 s ride to 8 or
## 10 (the playtest, November 20, 2026). Past this lag it catches up.
const LAG_MOST: float = 0.35
## How many strata pass the cage over the ride.
const PASSES: float = 5.0
## How long the banner takes to land, in seconds.
const BANG: float = 0.14

var down: bool = true
var heading: String = ""
var place: String = ""
## The mine the cage stops at; empty for the workshop at the top.
var stop: String = ""
var _clock: float = 0.0
## Real time since the ride began.
var _real: float = 0.0
var _strata: Array = []
## What each stratum is called, set across it: the workshop's own rock, then every mine's.
var _names: Array = []
var _sparks: Array = []

static func ride(host: Control, going_down: bool, mine_key: String) -> void:
	## Plays a ride over `host`. Nothing is drawn headless, where nobody would see it.
	if DisplayServer.get_name() == "headless" or not host.is_inside_tree():
		return
	var lift: Control = (load("res://view/home/lift.gd") as GDScript).new()
	lift.down = going_down
	lift.heading = "Going down" if going_down else "Coming up"
	lift.place = DeepContent.mine_name(mine_key) if going_down else "The workshop"
	lift.stop = mine_key if going_down else ""
	host.add_child(lift)
	lift.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	## The halftone over each field is one small texture, tiled.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	## The rock from the top down: the workshop's own, then every mine's.
	_strata.append(Color("6b6f80"))
	_names.append("The workshop")
	for key in DeepContent.mines_in_order():
		_strata.append(Color(str(DeepContent.mine(str(key)).get("palette", "8a96b6"))))
		_names.append(DeepContent.mine_name(str(key)))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(26):
		_sparks.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.4, 1.0)))
	DeepAudio.play("lift", {"volume": 0.9})

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_clock = maxf(_clock, OPEN_AT)
		accept_event()

func _input(event: InputEvent) -> void:
	## Space cuts it short as a click does, and is spent on the cage while it is closed, not on
	## the screen behind it (the haul's table takes Space for Crack all).
	if _clock < OPEN_AT and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_clock = OPEN_AT
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	## A frame at most: the screen behind is built while the cage is up, and that one long frame
	## made the strata jump. Never more than LAG_MOST behind the real clock, though.
	_real += delta
	_clock = maxf(_clock + minf(delta, 1.0 / 30.0), _real - LAG_MOST)
	if _clock >= RIDE:
		queue_free()
		return
	var opening: float = clampf((_clock - OPEN_AT) / (RIDE - OPEN_AT), 0.0, 1.0)
	## Once it opens onto the screen behind, a click is for that screen: one on a card
	## showing through was eaten here.
	if _clock >= OPEN_AT:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 1.0 - opening * opening * (3.0 - 2.0 * opening)
	queue_redraw()

func _travel() -> float:
	## How far the cage has come, 0 to 1: quick off the mark, slowing into the stop.
	var t: float = clampf(_clock / OPEN_AT, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 2.4)

func _speed() -> float:
	var t: float = clampf(_clock / OPEN_AT, 0.0, 1.0)
	return pow(1.0 - t, 1.4)

func _word(text: String, at: Vector2, px: int, ink: Color, shade: Color, grow: float = 1.0) -> void:
	## A leaning display-face word over a hard shadow, the left end of its baseline at `at`.
	var font: Font = DeepUi.display_font()
	var depth: float = maxf(2.0, float(px) * 0.085)
	draw_set_transform_matrix(Transform2D(Vector2(grow, 0.0), Vector2(-DeepUi.LEAN_NAME * grow, grow), at))
	if shade.a > 0.0:
		draw_string(font, Vector2(depth, depth), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, shade)
	draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _field(points: PackedVector2Array, tone: Color, dots_from: Vector2 = Vector2.ZERO) -> void:
	## A Poster color field over `points` (four corners, clockwise from the top left): flat, no
	## shading, with the halftone over it.
	draw_colored_polygon(points, tone)
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append((point - dots_from) / 16.0)
	draw_polygon(points, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, DeepUi.halftone())

func _stratum(index: int, top: float, band: float, w: float, tone: Color, label: String, rise: float) -> void:
	## One stratum: a leaning field of its mine's rock from edge to edge (its seams run up to
	## the right by `rise`), one lighter facet across a corner, its name set large across it,
	## and a paper sliver over an ink line where the rock above gives way to it.
	## Bold, as the Poster's fields are: the mine's own lit color, a step down so its name reads.
	var rock: Color = tone.darkened(0.3)
	var corners := PackedVector2Array([Vector2(0, top + rise), Vector2(w, top), Vector2(w, top + band), Vector2(0, top + band + rise)])
	_field(corners, rock, Vector2(0, top))
	var lit := Color(tone.lightened(0.1), 0.16)
	if posmod(index, 2) == 0:
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.58, top + rise * 0.42), Vector2(w, top), Vector2(w, top + band * 0.7)]), lit)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(0, top + rise), Vector2(w * 0.44, top + rise * 0.56), Vector2(0, top + rise + band * 0.66)]), lit)
	## The stratum's name, large and quiet, to one side of the shaft and then the other.
	var px: int = int(clampf(band * 0.2, 48.0, 150.0))
	var font: Font = DeepUi.display_font()
	var word: String = label.to_upper()
	var word_w: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var shaft_w: float = minf(w * 0.34, 520.0)
	var room: float = (w - shaft_w) * 0.5
	## A long name is set smaller, so it stands whole beside the shaft and never under it.
	var most: float = room - 64.0
	if word_w > most:
		px = int(float(px) * most / word_w)
		word_w = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x: float = maxf(24.0, (room - word_w) * 0.5) if posmod(index, 2) == 0 else w - room + maxf(24.0, (room - word_w) * 0.5)
	_word(word, Vector2(x, top + band * 0.58 + rise * (1.0 - x / w)), px, Color(tone.lightened(0.12), 0.5), Color(DeepUi.INK, 0.35))
	draw_line(Vector2(0, top + rise + 5.0), Vector2(w, top + 5.0), DeepUi.INK, 6.0, true)
	draw_line(Vector2(0, top + rise), Vector2(w, top), Color(DeepUi.PAPER, 0.92), 4.0, true)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var s: float = clampf(h / 900.0, 0.7, 1.4)
	draw_rect(Rect2(Vector2.ZERO, size), DeepUi.INK)
	## The strata, scrolling up past a cage going down and down past one coming up, and
	## lined up so the cage stops in the middle of a band rather than on its floor.
	var cage_mid: float = h * 0.5 - 60.0 * s
	var band: float = h * 0.62
	var rise: float = w * 0.07
	var offset: float = _travel() * PASSES * band
	var scroll: float = cage_mid - band * 0.5 - rise * 0.5 + (-offset if down else offset)
	var count: int = _strata.size()
	## The band at the cage when it stops is the stop's own rock; those above are shallower.
	var full: float = PASSES * band
	var end_band: int = int(floor((band * 0.5 + (full if down else -full)) / band))
	var stop_index: int = 0 if stop.is_empty() else DeepContent.mines_in_order().find(stop) + 1
	var first: int = int(floor(-scroll / band)) - 2
	for i in range(first, first + int(ceil(h / band)) + 4):
		var top: float = float(i) * band + scroll
		var at: int = posmod(stop_index + i - end_band, count)
		_stratum(i, top, band, w, _strata[at], str(_names[at]), rise)
	## The shaft: an ink column where the cage runs, a paper sliver down each edge.
	var shaft_w: float = minf(w * 0.34, 520.0)
	var left: float = (w - shaft_w) * 0.5
	draw_rect(Rect2(left, 0, shaft_w, h), Color(DeepUi.INK, 0.86))
	for x in [left, left + shaft_w]:
		draw_rect(Rect2(x - 2, 0, 4, h), Color(DeepUi.PAPER, 0.85))
	## Rock dust streaking past, as hard leaning shards, longer the faster the cage goes.
	var speed: float = _speed()
	for spark in _sparks:
		var x: float = spark.x * w
		if x > left - 20.0 and x < left + shaft_w + 20.0:
			x = left - 30.0 - spark.x * 120.0 if spark.x < 0.5 else left + shaft_w + 30.0 + spark.x * 120.0
		var y: float = fposmod(spark.y * h + (-1.0 if down else 1.0) * offset * spark.z * 1.6, h)
		var length: float = 8.0 + 150.0 * speed * spark.z
		var y0: float = y - (0.0 if down else length)
		draw_colored_polygon(PackedVector2Array([Vector2(x + 3.0, y0), Vector2(x + 7.0, y0), Vector2(x + 4.0, y0 + length), Vector2(x, y0 + length)]), Color(DeepUi.PAPER, 0.3 * spark.z))
	## The cables and the cage, swaying a little at speed: an ink plate in a frame of the
	## accent, a bar of it along the top, and the lantern a diamond.
	var sway: float = sin(_clock * 37.0) * 2.5 * speed
	var cage := Rect2(Vector2(w * 0.5 - 110.0 * s + sway, cage_mid - 120.0 * s), Vector2(220.0, 240.0) * s)
	var gold: Color = DeepUi.ACCENT
	for cx in [cage.position.x + 60.0 * s, cage.end.x - 60.0 * s]:
		draw_line(Vector2(cx, 0), Vector2(cx, cage.position.y), DeepUi.ACCENT_DIM, 4.0, true)
	draw_rect(Rect2(cage.position + Vector2(12.0, 12.0) * s, cage.size), Color("05070e"))
	draw_rect(cage, DeepUi.INK)
	draw_texture_rect(DeepUi.glow_texture(), Rect2(cage.get_center() - Vector2(100, 120) * s, Vector2(200, 180) * s), false, Color(DeepUi.ACCENT_HI, 0.22))
	for i in range(1, 5):
		var bx: float = cage.position.x + cage.size.x * float(i) / 5.0
		draw_line(Vector2(bx, cage.position.y), Vector2(bx, cage.end.y), Color(gold, 0.45), 3.0)
	draw_rect(cage, gold, false, 5.0)
	draw_rect(Rect2(cage.position, Vector2(cage.size.x, 14.0 * s)), gold)
	draw_rect(Rect2(cage.position.x, cage.end.y - 8.0 * s, cage.size.x, 8.0 * s), gold)
	var lamp: Vector2 = cage.position + Vector2(cage.size.x * 0.5, 44.0 * s)
	var r: float = 13.0 * s
	draw_colored_polygon(PackedVector2Array([lamp + Vector2(0, -r), lamp + Vector2(r, 0), lamp + Vector2(0, r), lamp + Vector2(-r, 0)]), DeepUi.ACCENT_HI)
	draw_colored_polygon(PackedVector2Array([lamp + Vector2(0, -r * 0.45), lamp + Vector2(r * 0.45, 0), lamp + Vector2(0, r * 0.45), lamp + Vector2(-r * 0.45, 0)]), DeepUi.PAPER)
	## Where it is bound: the heading on a field of the mine it stops at (the accent on the way
	## home), banged in under the cage, and the place on an ink strip under that.
	var font: Font = DeepUi.display_font()
	var tone: Color = _strata[stop_index] if down else DeepUi.ACCENT
	var ink: Color = DeepUi.on_field(tone)
	var grow: float = 1.0 + 0.5 * pow(1.0 - clampf(_clock / BANG, 0.0, 1.0), 3.0)
	var px: int = int(64.0 * s)
	var word: String = heading.to_upper()
	var word_w: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var lean_by: float = 26.0 * s
	var field_w: float = word_w + 88.0 * s
	var field_h: float = 84.0 * s
	var centre := Vector2(w * 0.5, cage.end.y + 26.0 * s + field_h * 0.5)
	draw_set_transform(centre, 0.0, Vector2(grow, grow))
	var corners := PackedVector2Array([Vector2(-field_w * 0.5 + lean_by, -field_h * 0.5), Vector2(field_w * 0.5 + lean_by, -field_h * 0.5),
		Vector2(field_w * 0.5 - lean_by, field_h * 0.5), Vector2(-field_w * 0.5 - lean_by, field_h * 0.5)])
	## The banner's hard shadow, set down and right in the field's own shade.
	var cast := PackedVector2Array()
	for corner in corners:
		cast.append(corner + Vector2(9.0, 9.0) * s)
	draw_colored_polygon(cast, tone.darkened(0.55))
	_field(corners, tone)
	## A paper sliver standing off the field's right edge.
	draw_colored_polygon(PackedVector2Array([corners[1] + Vector2(10.0 * s, 0), corners[1] + Vector2(16.0 * s, 0), corners[2] + Vector2(16.0 * s, 0), corners[2] + Vector2(10.0 * s, 0)]), DeepUi.PAPER)
	draw_set_transform(Vector2.ZERO)
	_word(word, centre + Vector2(-word_w * 0.5, float(px) * 0.36) * grow, px, ink, Color(DeepUi.PAPER, 0.55) if ink == DeepUi.INK else Color(DeepUi.INK, 0.7), grow)
	var place_px: int = int(30.0 * s)
	var place_word: String = place.to_upper()
	var place_w: float = font.get_string_size(place_word, HORIZONTAL_ALIGNMENT_LEFT, -1, place_px).x
	var strip_w: float = place_w + 44.0 * s
	var strip_h: float = 44.0 * s
	var strip_mid := Vector2(w * 0.5, centre.y + field_h * 0.5 + 12.0 * s + strip_h * 0.5)
	var slant: float = 8.0 * s
	draw_colored_polygon(PackedVector2Array([strip_mid + Vector2(-strip_w * 0.5 + slant, -strip_h * 0.5), strip_mid + Vector2(strip_w * 0.5 + slant, -strip_h * 0.5),
		strip_mid + Vector2(strip_w * 0.5 - slant, strip_h * 0.5), strip_mid + Vector2(-strip_w * 0.5 - slant, strip_h * 0.5)]), DeepUi.INK)
	_word(place_word, strip_mid + Vector2(-place_w * 0.5, float(place_px) * 0.36), place_px, DeepUi.PAPER, Color(tone, 0.9) if down else Color(DeepUi.ACCENT, 0.9))
