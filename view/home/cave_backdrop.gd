extends Control
## The workshop's backdrop (K1, the owner's pick of November 27, 2026): a cave of cut paper in the
## page's color, with the floor taken out. Sheets hang from the top and lean in from the sides, the
## bottom third is two broad level slabs, and nothing pointed rises from the bottom edge. Five
## depths slide with the cursor and one slow glint crosses the largest lit facet of the ceiling.
##
## Ported from the mockup kit's `backdrop4` (build/ui_final_nov26/work/R10/shell.py): the same
## profiles, written in canvas pixels for the two shapes the workshop has (Home's wide field and a
## rail page's panel). Every sheet is drawn once into its depth's layer; the cursor only moves the
## layers (and each layer's hard shadow a little against it), so the cave costs a few moved nodes a
## frame. Only the glint redraws, one small polygon, while it crosses. On the phone and under a pad
## it rests where it is.

## How far each depth slides for the cursor at the edge of the screen (the far plane least).
const SLIDE: Array = [Vector2(-6, -4), Vector2(-14, -9), Vector2(-24, -15), Vector2(-34, -21), Vector2(-46, -28)]
## How far each depth's hard shadow falls from its sheets.
const SHADE: Array = [0.0, 8.0, 11.0, 13.0, 15.0]
## The sheets run this far past the field so a slid layer never shows its edge.
const OVER: float = 70.0
## The glint: every GLINT_EVERY seconds, after GLINT_FIRST, it takes GLINT_SHARE of that to cross.
const GLINT_FIRST: float = 2.5
const GLINT_EVERY: float = 11.0
const GLINT_SHARE: float = 0.14
## The page's field color re-inking: a band of the new color crosses the cave left to right and
## carries the old one off behind it, in the background only (the page's words and cards stay
## put over it; owner, December 2, 2026). How long, how wide the band, how far its edge leans.
const REINK: float = 0.5
const BAND: float = 14.0
const LEAN: float = 0.05
## The special fields a stone on show may stand on in the Vault (owner, December 2, 2026):
## "diamond" for a white stone (cool glass, its sheets edged in light, prismatic fire and
## twinkles), "opal" (play of color: every sheet its own pastel hue, a sheen drifting over them),
## "transcendent" (a night field in the stone's color, gold-edged sheets, an aurora, rising motes
## and stars; an opal's in every color). "" is the plain field.
const LOOKS: Array = ["diamond", "opal", "transcendent"]
const DIAMOND: Dictionary = {"field": Color("7d8fb5"), "hi": Color("9cadd0"), "lo": Color("6a7ca3"), "shadow": Color("3a4669"),
	"c1": Color("f4f8ff"), "c2": Color("d2def5"), "c3": Color("56678f"), "c4": Color("37435f"), "c5": Color("1e2540")}
const OPAL: Dictionary = {"field": Color("8c94d4"), "hi": Color("a7aee2"), "lo": Color("7880c4"), "shadow": Color("454b8a"),
	"c1": Color("fbf9ff"), "c2": Color("e0e4ff"), "c3": Color("6a70b0"), "c4": Color("3c4178"), "c5": Color("22264a")}
const GOLD := Color("ffd98a")

## The field's visible part, in this control's own coordinates (the profiles are laid on it).
var vis: Rect2 = Rect2()
## The kit's tones of the field: field, hi, lo, shadow, c1 to c5.
var tones: Dictionary = {}
## The special field on show (LOOKS), or "".
var look: String = ""
## What the look adds over the sheets (its sparkles, aurora, motes): carried off with the old cave.
var _extras: Array = []
var _fx: Control = null
var _field_color: Color = Color.BLACK
var _sheets: Array = []
var _layers: Array = []
var _glint_tri: PackedVector2Array = PackedVector2Array()
var _glint: Control = null
var _clock: float = 0.0
var _aim: Vector2 = Vector2.ZERO
var _at: Vector2 = Vector2.ZERO
var _pad: bool = false
var _old: Control = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(not DeepUi.headless())
	set_process_input(not DeepUi.headless() and not DeepUi.phone)

static func family_of(tone: Color) -> Dictionary:
	## The tones a field of this color is cut into. The kit's family when it has one (DeepUi.family),
	## else the mockup kit's own table for its six fields, else derived from the color.
	var kit: Script = load("res://view/ui_kit.gd")
	for method in kit.get_script_method_list():
		if str(method.get("name", "")) == "family":
			var got: Variant = kit.call("family", tone)
			if got is Dictionary and (got as Dictionary).has("c5"):
				return got
			break
	for row in TABLE.values():
		if (row.field as Color).is_equal_approx(tone):
			return row
	return {"field": tone, "hi": tone.lightened(0.12), "lo": tone.darkened(0.07), "shadow": tone.darkened(0.36),
		"c1": tone.lerp(Color.WHITE, 0.72), "c2": tone.lightened(0.3), "c3": tone.darkened(0.12), "c4": tone.darkened(0.42), "c5": tone.darkened(0.68)}

## The mockup kit's fields (shell.py TONES), so the six places read exactly as they were approved.
const TABLE: Dictionary = {
	"red": {"field": Color("e4515b"), "hi": Color("f2666e"), "lo": Color("d3434f"), "shadow": Color("a82e3d"), "c1": Color("ffc6c8"), "c2": Color("fb8790"), "c3": Color("d33a4b"), "c4": Color("9a2136"), "c5": Color("5c1022")},
	"violet": {"field": Color("8f5bf0"), "hi": Color("a679f6"), "lo": Color("7643dc"), "shadow": Color("4c27a0"), "c1": Color("e4d6ff"), "c2": Color("b893fb"), "c3": Color("6c3dd0"), "c4": Color("48239a"), "c5": Color("281161")},
	"gold": {"field": Color("e2b23a"), "hi": Color("f0c457"), "lo": Color("cf9e2c"), "shadow": Color("8f6a1c"), "c1": Color("fff1c4"), "c2": Color("f7d37a"), "c3": Color("b5831f"), "c4": Color("86621a"), "c5": Color("50380b")},
	"blue": {"field": Color("3f8cff"), "hi": Color("5a9dff"), "lo": Color("2f76e6"), "shadow": Color("1f4fa8"), "c1": Color("d3e6ff"), "c2": Color("89b9ff"), "c3": Color("2a68d6"), "c4": Color("1c4aa3"), "c5": Color("0f2c69")},
	"green": {"field": Color("3fb56b"), "hi": Color("57c97f"), "lo": Color("33a05d"), "shadow": Color("1d6e40"), "c1": Color("c9f2d8"), "c2": Color("7fdca0"), "c3": Color("2c8f52"), "c4": Color("1f6b3d"), "c5": Color("103f24")},
	"slate": {"field": Color("3a4870"), "hi": Color("46578a"), "lo": Color("303c5e"), "shadow": Color("1b2440"), "c1": Color("b7c2e2"), "c2": Color("6d7fae"), "c3": Color("2c3858"), "c4": Color("1e2742"), "c5": Color("121829")},
}

func carve(field_rect: Rect2, tone: Color, reink: bool = false, look_key: String = "") -> void:
	## Lays the cave over `field_rect` (this control's coordinates) in `tone`, as the special field
	## `look_key` when it names one (LOOKS). With `reink`, a band of the new field crosses the cave
	## and carries the old one off behind it (`_carry_old`). The same shape, tone and look again
	## does nothing.
	if not look_key in LOOKS:
		look_key = ""
	if field_rect.is_equal_approx(vis) and tone.is_equal_approx(_field_color) and look_key == look and not _layers.is_empty():
		return
	var carried: bool = reink and not _layers.is_empty() and not DeepUi.headless()
	if carried:
		_carry_old()
	else:
		for layer in _layers:
			(layer.shade as Node).queue_free()
			(layer.art as Node).queue_free()
		for node in _extras:
			if is_instance_valid(node):
				(node as Node).queue_free()
	_layers = []
	_extras = []
	_fx = null
	vis = field_rect
	_field_color = tone
	look = look_key
	tones = tones_for(tone, look)
	_sheets = _cut(vis)
	_lay()
	_lay_look()
	## The old cave stays over the new one until the band has carried it off.
	if is_instance_valid(_old) and _old.get_parent() == self:
		move_child(_old, get_child_count() - 1)
		if carried:
			_sweep(_old)
	queue_redraw()

static func tones_for(tone: Color, look_key: String) -> Dictionary:
	## The tones a field is cut into: the plain family of its color, or a special look's own.
	match look_key:
		"diamond": return DIAMOND
		"opal": return OPAL
		"transcendent":
			## Night in the stone's own color; an opal's (any color at all) a violet night lit in
			## every color.
			var rainbow: bool = tone.is_equal_approx(DeepUi.OPAL_TONE)
			var base: Dictionary = family_of(DeepUi.family("violet").field if rainbow else tone)
			var deep: Color = DeepUi.INK_DEEP
			return {"field": (base.c5 as Color).lerp(deep, 0.35), "hi": (base.c4 as Color).lerp(base.c5, 0.2), "lo": (base.c5 as Color).lerp(deep, 0.12),
				"shadow": deep, "c1": Color("fff1cf"), "c2": base.c3, "c3": base.c5, "c4": deep, "c5": deep, "accent": base.field, "rainbow": rainbow}
	return family_of(tone)

static func opal_at(hue: float, value: float = 0.86) -> Color:
	## One of an opal's play-of-color pastels: mid enough that paper words with an ink shadow read on it.
	return Color.from_hsv(fposmod(hue, 1.0), 0.34, value)

func _carry_old() -> void:
	## The old cave, field, layers and looks together, moved into one holder that shows only what
	## lies right of the band's edge (it clips its children to its own drawing).
	if is_instance_valid(_old):
		_old.queue_free()
	var old := _Carried.new()
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	old.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	## Full-rect anchors give it this control's size on entering the tree: setting `size` here
	## as well only printed an engine warning every time the field was re-inked.
	old.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var under := Control.new()
	var old_tones: Dictionary = tones
	var old_look: String = look
	under.draw.connect(func() -> void: paint_field(under, Rect2(Vector2.ZERO, under.size), old_tones, old_look))
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.size = size
	old.add_child(under)
	add_child(old)
	for layer in _layers:
		for key in ["shade", "art"]:
			var node: Control = layer[key]
			node.reparent(old, false)
	for node in _extras:
		if is_instance_valid(node):
			(node as Node).reparent(old, false)
	_old = old

func _sweep(old: Control) -> void:
	## The band of the new field crossing over the old cave, the old one going with it.
	var band := _Band.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size = size
	band.tone = tones.get("c1", tones.field) if look in LOOKS else tones.hi
	band.rainbow = look == "opal" or bool(tones.get("rainbow", false))
	if look == "transcendent" and not band.rainbow:
		band.tone = GOLD
	old.add_child(band)
	var tween := old.create_tween()
	tween.tween_method(func(t: float) -> void:
		old.set("progress", t)
		old.queue_redraw()
		band.queue_redraw(), 0.0, 1.0, REINK).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(old.queue_free)

func _draw() -> void:
	## The field under every sheet, over the whole box: the menu column narrowing or widening
	## over it shows field, never bare ground, where the sheets do not reach.
	if vis.size.x > 1.0:
		paint_field(self, Rect2(Vector2.ZERO, size), tones, look)

static func paint_field(item: CanvasItem, area: Rect2, t: Dictionary, look_key: String) -> void:
	## A plain field is flat; an opal's runs through the pastels; glass is lit from the top; a
	## Transcendent's night glows from below, where its motes rise.
	var top: float = area.position.y
	var bottom: float = area.end.y
	match look_key:
		"opal":
			var steps: int = 8
			for i in range(steps):
				var x0: float = area.position.x + area.size.x * float(i) / steps
				var x1: float = area.position.x + area.size.x * float(i + 1) / steps
				var a: Color = opal_at(0.52 + 0.62 * float(i) / steps, 0.8)
				var b: Color = opal_at(0.52 + 0.62 * float(i + 1) / steps, 0.8)
				item.draw_polygon(PackedVector2Array([Vector2(x0, top), Vector2(x1, top), Vector2(x1, bottom), Vector2(x0, bottom)]), PackedColorArray([a, b, b, a]))
		"diamond", "transcendent":
			var up: Color = t.hi if look_key == "diamond" else t.field
			var down: Color = t.lo if look_key == "diamond" else (t.field as Color).lerp(t.get("accent", t.hi), 0.22)
			item.draw_polygon(PackedVector2Array([Vector2(area.position.x, top), Vector2(area.end.x, top), Vector2(area.end.x, bottom), Vector2(area.position.x, bottom)]),
				PackedColorArray([up, up, down, down]))
		_:
			item.draw_rect(area, t.get("field", Color.BLACK))

func _lay() -> void:
	## One shade layer and one art layer a depth, each drawing its sheets once.
	var shade_tone := Color(DeepUi.INK, 0.3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4271 + int(vis.size.x)
	var rainbow: bool = bool(tones.get("rainbow", false))
	for depth in range(5):
		var mine: Array = _sheets.filter(func(s: Dictionary) -> bool: return int(s.layer) == depth)
		var shade := _Layer.new()
		shade.polys = []
		for sheet in mine:
			if bool(sheet.shadow):
				shade.polys.append([sheet.poly, shade_tone])
		var art := _Layer.new()
		art.polys = []
		for sheet in mine:
			var st: Color = _sheet_tone(sheet)
			art.polys.append([sheet.poly, st])
			for face in sheet.faces:
				var lit: bool = str(face[1]) == "l"
				var face_tone: Color = st.lerp(tones.c2, 0.26) if lit else st.lerp(tones.c4, 0.2)
				if look == "opal":
					## Play of color: each facet flashes a hue of its own.
					face_tone = opal_at(_hue_of(face[0]) + (0.16 if lit else -0.1), 0.9 if lit else 0.62)
				art.polys.append([face[0], face_tone])
				if lit and look in ["diamond", "opal"]:
					## Fire: a smaller facet inside the lit one, in a color of the spectrum.
					var fire: Color = Color.from_hsv(rng.randf(), 0.55, 1.0, 0.42 if look == "diamond" else 0.4)
					art.polys.append([_shrunk(face[0], 0.42 + rng.randf() * 0.18, rng), fire])
				if look in LOOKS:
					art.lines.append([_closed(face[0]), Color(tones.c1, 0.3 if lit else 0.12), 1.0])
			## The sheet's own edge: light along glass, gold (or every color) along a Transcendent's.
			match look:
				"diamond": art.lines.append([_closed(sheet.poly), Color(tones.c1, 0.55), 1.6])
				"opal": art.lines.append([_closed(sheet.poly), Color(tones.c1, 0.3), 1.2])
				"transcendent": art.lines.append([_closed(sheet.poly), Color(GOLD, 0.6) if not rainbow else Color(1, 1, 1, 0.5), 2.0, rainbow])
		for node in [shade, art]:
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			node.size = size
			add_child(node)
		_layers.append({"shade": shade, "art": art, "depth": depth})
	## The glint rides the ceiling's layer.
	_glint = Control.new()
	_glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## Bound to its own node: on a re-ink the old cave's glint fades out with its layer and may
	## still be asked to draw, and it must draw on itself, never on the new cave's glint (the
	## "Drawing is only allowed inside _draw" error every re-ink printed; verify-a, November 30).
	_glint.draw.connect(_draw_glint.bind(_glint))
	(_layers[1].art as Control).add_child(_glint)
	_place()

func _sheet_tone(sheet: Dictionary) -> Color:
	## A sheet's color: its depth's tone; an opal's sheets each a pastel of their own, deeper with depth.
	if look != "opal":
		return _tone(str(sheet.tone))
	var value: float = {"1": 0.86, "2": 0.78, "3": 0.7, "4": 0.62, "5": 0.52}.get(str(sheet.tone), 0.78)
	return opal_at(_hue_of(sheet.poly) + 0.07 * float(sheet.layer), value)

func _hue_of(poly: PackedVector2Array) -> float:
	## Where on the opal's sweep a shape sits: by its middle (held inside the field), across then down.
	var mid := Vector2.ZERO
	for p in poly:
		mid += Vector2(clampf(p.x, vis.position.x, vis.end.x), clampf(p.y, vis.position.y, vis.end.y))
	mid /= maxf(1.0, float(poly.size()))
	var u: Vector2 = (mid - vis.position) / Vector2(maxf(1.0, vis.size.x), maxf(1.0, vis.size.y))
	return 0.52 + 0.5 * u.x + 0.2 * u.y

static func _shrunk(poly: PackedVector2Array, by: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	## The shape drawn toward its middle, the middle nudged a little so no two fires sit alike.
	var mid := Vector2.ZERO
	for p in poly:
		mid += p
	mid /= maxf(1.0, float(poly.size()))
	var out := PackedVector2Array()
	for p in poly:
		var toward: Vector2 = mid.lerp(p, 0.15 + rng.randf() * 0.2)
		out.append(p.lerp(toward, 1.0 - by))
	return out

static func _closed(poly: PackedVector2Array) -> PackedVector2Array:
	var out := poly.duplicate()
	if out.size() > 0:
		out.append(out[0])
	return out

func _lay_look() -> void:
	## What a special field adds over its sheets: twinkles on glass and opal, an opal's drifting
	## sheen, a Transcendent's aurora and stars, and its motes rising from the foot.
	if not look in LOOKS:
		return
	var k: float = clampf(vis.size.y / 900.0, 0.45, 1.3)
	var fx := _Fx.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.size = size
	fx.look = look
	fx.tones = tones
	fx.area = vis
	fx.k = k
	fx.seed_stars({"diamond": 16, "opal": 9, "transcendent": 26}[look])
	add_child(fx)
	_fx = fx
	_extras.append(fx)
	if look != "transcendent":
		return
	var rainbow: bool = bool(tones.get("rainbow", false))
	var accent: Color = tones.get("accent", GOLD)
	## Gold motes (diamonds, turned a quarter) drifting up from the foot, and quicker small sparks.
	for spec in [{"amount": 34, "life": 7.5, "speed": [22.0, 48.0], "size": [2.5, 5.5], "from": GOLD, "to": accent.lerp(GOLD, 0.4), "hue": 0.0},
			{"amount": 22, "life": 4.5, "speed": [50.0, 95.0], "size": [1.5, 3.0], "from": Color("fff6dd"), "to": accent.lightened(0.3), "hue": 1.0 if rainbow else 0.06}]:
		var motes := CPUParticles2D.new()
		motes.amount = int(spec.amount)
		motes.lifetime = float(spec.life)
		motes.preprocess = float(spec.life)
		motes.position = Vector2(vis.get_center().x, vis.end.y + 6.0)
		motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		motes.emission_rect_extents = Vector2(vis.size.x * 0.5, 8.0)
		motes.direction = Vector2(0, -1)
		motes.spread = 14.0
		motes.gravity = Vector2(0, -5.0 * k)
		motes.initial_velocity_min = float(spec.speed[0]) * k
		motes.initial_velocity_max = float(spec.speed[1]) * k
		motes.angle_min = 45.0
		motes.angle_max = 45.0
		motes.scale_amount_min = float(spec.size[0]) * k
		motes.scale_amount_max = float(spec.size[1]) * k
		motes.hue_variation_min = -float(spec.hue)
		motes.hue_variation_max = float(spec.hue)
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.7, 1.0])
		ramp.colors = PackedColorArray([Color(spec.from, 0.0), Color(spec.from, 0.95), Color(spec.to, 0.7), Color(spec.to, 0.0)])
		motes.color_ramp = ramp
		add_child(motes)
		_extras.append(motes)

func _tone(key: String) -> Color:
	## The sheet tones (shell.py's bd-1 .. bd-5), each a step deeper toward the field's shadow.
	var hi: Color = tones.hi
	var lo: Color = tones.lo
	var shadow: Color = tones.shadow
	match key:
		"1": return hi
		"2": return lo
		"3": return shadow.lerp(lo, 0.62)
		"4": return shadow.lerp(lo, 0.3)
		"5": return (tones.c5 as Color).lerp(shadow, 0.82)
	return tones.field

func _process(delta: float) -> void:
	_clock += delta
	if not is_visible_in_tree():
		return
	var aim: Vector2 = Vector2.ZERO if (DeepUi.phone or _pad) else _aim
	if not _at.is_equal_approx(aim):
		## Eased toward the cursor the way the mockups' 0.35 s transition is.
		_at = _at.lerp(aim, clampf(delta * 9.0, 0.0, 1.0))
		if _at.distance_to(aim) < 0.0005:
			_at = aim
		_place()
	if is_instance_valid(_fx):
		_fx.set("clock", _clock)
		_fx.queue_redraw()
	if _glint != null and _glint_tri.size() >= 3:
		var t: float = fmod(maxf(0.0, _clock - GLINT_FIRST), _glint_every()) / _glint_every()
		if _clock >= GLINT_FIRST and (t < GLINT_SHARE or _glint.has_meta("lit")):
			_glint.queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pad = false
		var view: Rect2 = get_viewport_rect()
		if view.size.x > 1.0 and view.size.y > 1.0:
			var at: Vector2 = (event as InputEventMouseMotion).position
			_aim = Vector2(clampf(at.x / view.size.x - 0.5, -0.5, 0.5), clampf(at.y / view.size.y - 0.5, -0.5, 0.5))
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_pad = true

func rest() -> void:
	## Back to the middle at once (the cursor left the window, a page came in under a pad).
	_aim = Vector2.ZERO
	_at = Vector2.ZERO
	_place()

func _place() -> void:
	for layer in _layers:
		var depth: int = int(layer.depth)
		var slide: Vector2 = SLIDE[depth]
		var at := Vector2(_at.x * slide.x, _at.y * slide.y)
		(layer.art as Control).position = at
		var sd: float = SHADE[depth]
		(layer.shade as Control).position = at + Vector2(sd * (0.7 - _at.x), sd * (0.8 - _at.y * 0.8))

func _glint_every() -> float:
	## Glass and a Transcendent catch the light more often than a plain field.
	return 5.0 if look in ["diamond", "transcendent"] else GLINT_EVERY

func _draw_glint(glint: Control) -> void:
	## A band of the lightest tone crossing the ceiling's largest lit facet, clipped to it. Only the
	## standing cave's glint draws; an old one fading out draws nothing.
	if glint != _glint or _glint_tri.size() < 3:
		return
	var t: float = fmod(maxf(0.0, _clock - GLINT_FIRST), _glint_every()) / _glint_every()
	if t >= GLINT_SHARE:
		glint.remove_meta("lit")
		return
	glint.set_meta("lit", true)
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for p in _glint_tri:
		low = Vector2(minf(low.x, p.x), minf(low.y, p.y))
		high = Vector2(maxf(high.x, p.x), maxf(high.y, p.y))
	var span: Vector2 = high - low
	## Eased like the mockup's cubic-bezier(.45,0,.3,1): slow in, quick through, slow out.
	var u: float = t / GLINT_SHARE
	u = u * u * (3.0 - 2.0 * u)
	var centre: float = low.x + span.x * lerpf(-1.1, 1.1, u) + span.x * 0.52
	var half: float = span.x * 0.08
	var lean_by: float = tan(deg_to_rad(22.0)) * span.y
	var band := PackedVector2Array([Vector2(centre - half + lean_by * 0.5, low.y), Vector2(centre + half + lean_by * 0.5, low.y),
		Vector2(centre + half - lean_by * 0.5, high.y), Vector2(centre - half - lean_by * 0.5, high.y)])
	var cut: PackedVector2Array = _clip_to(band, _glint_tri)
	## A sliver the band only grazes has no area to fill, and failed to triangulate (logged).
	if cut.size() >= 3 and absf(_area(cut)) > 1.0:
		glint.draw_colored_polygon(cut, Color(tones.c1, 0.55))

static func _clip_to(subject: PackedVector2Array, clipper: PackedVector2Array) -> PackedVector2Array:
	var got: Array = Geometry2D.intersect_polygons(subject, clipper)
	return got[0] if not got.is_empty() else PackedVector2Array()

# --- the sheets (backdrop4) -----------------------------------------------------------------------

func _cut(field: Rect2) -> Array:
	var vx: float = field.position.x
	var vy: float = field.position.y
	var vw: float = field.size.x
	var vh: float = field.size.y
	var x1: float = vx + vw
	var y1: float = vy + vh
	var wide: bool = vw > vh
	var sheets: Array = []
	## The canvas x of the mockups' profiles, as a share of the field's width. Home's field starts
	## at canvas 460, a rail page's panel at 120: the profiles were written in canvas pixels.
	var origin: float = 460.0 if wide else 120.0
	var sx := func(x: float) -> float: return (x - origin) / (1140.0 if wide else 692.0)
	## The far plane, one broad lighter sheet across the back wall.
	if wide:
		sheets.append(_sheet(0, [Vector2(vx + 0.38 * vw, vy - OVER), Vector2(vx + 0.72 * vw, vy - OVER), Vector2(vx + 0.5 * vw, y1 + OVER), Vector2(vx + 0.12 * vw, y1 + OVER)], "1", [], false))
	else:
		sheets.append(_sheet(0, [Vector2(vx + 0.46 * vw, vy - OVER), Vector2(x1 + OVER, vy - OVER), Vector2(x1 + OVER, vy + 0.3 * vh), Vector2(vx + 0.2 * vw, y1 + OVER),
			Vector2(vx - OVER, y1 + OVER), Vector2(vx - OVER, vy + 0.86 * vh)], "1", [], false))
	## The ceiling, hanging from the top, its lower edge cut in long facets with one great broken point.
	var ceiling: Array = []
	var ceiling_px: Array = [[390, 70], [512, 300], [566, 76], [690, 100], [830, 52], [950, 92], [1090, 58], [1215, 104], [1310, 66], [1420, 120], [1497, 336], [1560, 130], [1680, 80]] if wide \
		else [[40, 60], [250, 84], [340, 56], [440, 104], [540, 62], [612, 118], [676, 318], [730, 120], [780, 70], [900, 90]]
	for pair in ceiling_px:
		ceiling.append(Vector2(sx.call(float(pair[0])), float(pair[1])))
	var top_edge: Array = []
	for p in ceiling:
		top_edge.append(Vector2(vx + p.x * vw, vy + p.y))
	var teeth: Array = _teeth(top_edge, "top", field)
	sheets.append(_sheet(1, top_edge + [Vector2(x1 + OVER, vy - OVER), Vector2(vx - OVER, vy - OVER)], "2", teeth))
	## The right wall, thin, so the field's edge reads as stone too.
	var wall: Array = [[-0.06, 34], [0.3, 56], [0.5, 40], [0.62, 70], [0.8, 44], [1.06, 58]] if wide else [[-0.06, 30], [0.28, 64], [0.36, 118], [0.44, 58], [0.7, 40], [1.06, 50]]
	var wall_edge: Array = []
	for pair in wall:
		wall_edge.append(Vector2(x1 - float(pair[1]), vy + float(pair[0]) * vh))
	sheets.append(_sheet(2, wall_edge + [Vector2(x1 + OVER, y1 + OVER), Vector2(x1 + OVER, vy - OVER)], "3", _teeth(wall_edge, "right", field)))
	## The bottom third: two broad slabs, their edges nearly level, a thin lit bevel on each.
	var s1: Array
	var s2: Array
	if wide:
		s1 = [Vector2(vx - OVER, 676), Vector2(vx + 0.26 * vw, 688), Vector2(vx + 0.62 * vw, 664), Vector2(x1 + OVER, 652)]
		s2 = [Vector2(vx - OVER, 808), Vector2(vx + 0.3 * vw, 796), Vector2(vx + 0.7 * vw, 816), Vector2(x1 + OVER, 800)]
	else:
		s1 = [Vector2(vx - OVER, 742), Vector2(vx + 0.4 * vw, 754), Vector2(x1 + OVER, 732)]
		s2 = [Vector2(vx - OVER, 846), Vector2(vx + 0.55 * vw, 838), Vector2(x1 + OVER, 852)]
	## The slabs are written for a 900 tall field; a field of another height takes them with it.
	for row in [s1, s2]:
		for i in range(row.size()):
			row[i] = Vector2(row[i].x, vy + (row[i].y / 900.0) * vh)
	sheets.append(_sheet(2, s1 + [Vector2(x1 + OVER, y1 + OVER), Vector2(vx - OVER, y1 + OVER)], "2", _bevel(s1, 12.0)))
	sheets.append(_sheet(3, s2 + [Vector2(x1 + OVER, y1 + OVER), Vector2(vx - OVER, y1 + OVER)], "3", _bevel(s2, 10.0)))
	## The nearest: a sheet leaning in from the left side, high up (never at the bottom).
	var near: Array = [Vector2(vx - OVER, vy - OVER), Vector2(vx + (64.0 if wide else 40.0), vy - OVER), Vector2(vx + (34.0 if wide else 22.0), vy + 0.3 * vh), Vector2(vx - OVER, vy + 0.38 * vh)]
	sheets.append(_sheet(4, near, "4", [[PackedVector2Array([near[1], near[2], Vector2(vx + 4.0, vy + 0.1 * vh)]), "l"]]))
	## The glint's facet: the ceiling's largest lit tooth.
	_glint_tri = PackedVector2Array()
	var best: float = 0.0
	for face in teeth:
		if str(face[1]) != "l":
			continue
		var area: float = absf(_area(face[0]))
		if area > best:
			best = area
			_glint_tri = face[0]
	return sheets

func _sheet(layer: int, points: Array, tone: String, faces: Array, shadow: bool = true) -> Dictionary:
	return {"layer": layer, "poly": PackedVector2Array(points), "tone": tone, "faces": faces, "shadow": shadow}

static func _area(poly: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		sum += a.x * b.y - b.x * a.y
	return sum * 0.5

func _teeth(edge: Array, side: String, field: Rect2) -> Array:
	## Every point of a cut edge that juts out past both its neighbours gets a ridge back into the
	## sheet, splitting the jut into a lit flank and a shaded one (the light from the upper left).
	var inward: Vector2 = {"top": Vector2(0, -1), "bottom": Vector2(0, 1), "right": Vector2(1, 0), "left": Vector2(-1, 0)}[side]
	var light := Vector2(-0.62, -0.78)
	var out: Array = []
	var depth := func(p: Vector2) -> float:
		match side:
			"top": return p.y - field.position.y
			"bottom": return field.end.y - p.y
			"right": return field.end.x - p.x
		return p.x - field.position.x
	for i in range(1, edge.size() - 1):
		var a: Vector2 = edge[i - 1]
		var p: Vector2 = edge[i]
		var b: Vector2 = edge[i + 1]
		var dp: float = depth.call(p)
		var da: float = depth.call(a)
		var db: float = depth.call(b)
		if dp > da + 18.0 and dp > db + 18.0:
			var run: float = (dp - minf(da, db)) * 0.92 + 8.0
			var vertical: bool = side in ["top", "bottom"]
			var lean_by: float = 0.16 * (p.x - (a.x + b.x) * 0.5) if vertical else 0.16 * (p.y - (a.y + b.y) * 0.5)
			var r := Vector2(p.x + inward.x * run + (lean_by if vertical else 0.0), p.y + inward.y * run + (0.0 if vertical else lean_by))
			for tri in [[a, p, r], [p, b, r]]:
				var from: Vector2 = tri[0]
				var to: Vector2 = tri[1]
				var length: float = maxf(0.001, from.distance_to(to))
				var normal := Vector2((to.y - from.y) / length, -(to.x - from.x) / length)
				if normal.dot(inward) > 0.0:
					normal = -normal
				out.append([PackedVector2Array(tri), "l" if normal.dot(light) > 0.1 else "d"])
	return out

func _bevel(edge: Array, width: float) -> Array:
	## A thin lit strip along a slab's long top edge, one quad a run.
	var out: Array = []
	for i in range(edge.size() - 1):
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[i + 1]
		out.append([PackedVector2Array([a, b, b + Vector2(0, width), a + Vector2(0, width)]), "l"])
	return out

class _Layer extends Control:
	## One depth of the cave: its polygons, then the edges a special field draws along them
	## ([points, color, width, rainbow]), drawn once.
	var polys: Array = []
	var lines: Array = []
	func _draw() -> void:
		for entry in polys:
			var poly: PackedVector2Array = entry[0]
			if poly.size() >= 3:
				draw_colored_polygon(poly, entry[1])
		for entry in lines:
			var points: PackedVector2Array = entry[0]
			if points.size() < 2:
				continue
			if entry.size() > 3 and bool(entry[3]):
				## Every color along the edge, a step of the wheel a segment.
				var tint: Color = entry[1]
				var colors := PackedColorArray()
				for i in range(points.size()):
					colors.append(Color(Color.from_hsv(fposmod(float(i) * 0.13 + points[i].x * 0.0007, 1.0), 0.55, 1.0), tint.a))
				draw_polyline_colors(points, colors, float(entry[2]), true)
			else:
				draw_polyline(points, entry[1], float(entry[2]), true)

class _Carried extends Control:
	## The old cave on its way out: it clips what it holds to the part right of the band's
	## leaning edge (its own drawing is only the clip).
	var progress: float = 0.0
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var lean: float = h * LEAN
		var edge: float = progress * (w + lean + BAND)
		draw_colored_polygon(PackedVector2Array([Vector2(edge - BAND, 0), Vector2(w + lean + BAND, 0), Vector2(w + lean + BAND, h), Vector2(edge - BAND - lean, h)]), Color.WHITE)

class _Band extends Control:
	## The band of the new field at the edge (its top ahead of its foot, as the menu column leans);
	## an opal's (or a rainbow Transcendent's) runs through every color down its length.
	var tone: Color = Color.WHITE
	var rainbow: bool = false
	func _draw() -> void:
		var holder: Control = get_parent() as Control
		var progress: float = float(holder.get("progress")) if holder != null else 0.0
		var w: float = size.x
		var h: float = size.y
		var lean: float = h * LEAN
		var edge: float = progress * (w + lean + BAND)
		var band := PackedVector2Array([Vector2(edge - BAND, 0), Vector2(edge, 0), Vector2(edge - lean, h), Vector2(edge - lean - BAND, h)])
		if not rainbow:
			draw_colored_polygon(band, tone)
			return
		var steps: int = 8
		for i in range(steps):
			var a: float = float(i) / steps
			var b: float = float(i + 1) / steps
			var ca: Color = Color.from_hsv(0.02 + 0.8 * a, 0.42, 1.0)
			var cb: Color = Color.from_hsv(0.02 + 0.8 * b, 0.42, 1.0)
			draw_polygon(PackedVector2Array([band[0].lerp(band[3], a), band[1].lerp(band[2], a), band[1].lerp(band[2], b), band[0].lerp(band[3], b)]), PackedColorArray([ca, ca, cb, cb]))

class _Fx extends Control:
	## What moves over a special field: twinkling stars (four-pointed, a brief flash each on its
	## own beat), an opal's sheen drifting across, a Transcendent's aurora rippling over the top.
	var look: String = ""
	var tones: Dictionary = {}
	var area: Rect2 = Rect2()
	var k: float = 1.0
	var clock: float = 0.0
	var stars: Array = []

	func seed_stars(count: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 90210 + count
		stars = []
		for i in range(count):
			## Mostly in the upper two thirds, where the ceiling's facets are.
			var at := Vector2(area.position.x + rng.randf() * area.size.x, area.position.y + pow(rng.randf(), 1.4) * area.size.y * 0.9)
			stars.append({"at": at, "r": rng.randf_range(4.0, 11.0) * k, "every": rng.randf_range(2.4, 5.5), "phase": rng.randf(), "hue": rng.randf()})

	func _draw() -> void:
		match look:
			"opal": _sheen()
			"transcendent": _aurora()
		for star in stars:
			var t: float = fposmod(clock / float(star.every) + float(star.phase), 1.0)
			## A quick swell and fade in the first fifth of its beat; dark the rest.
			if t > 0.2:
				continue
			var a: float = sin(t / 0.2 * PI)
			var r: float = float(star.r) * (0.6 + 0.4 * a)
			var tint: Color = Color("fffaf0")
			if look == "diamond" or look == "opal" or bool(tones.get("rainbow", false)):
				tint = Color.WHITE.lerp(Color.from_hsv(float(star.hue), 1.0, 1.0), 0.35)
			elif look == "transcendent":
				tint = Color("fff1cf") if int(float(star.hue) * 3.0) != 0 else GOLD
			_star(star.at, r, Color(tint, a))

	func _star(at: Vector2, r: float, color: Color) -> void:
		var w: float = r * 0.16
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(w, -w), at + Vector2(r, 0), at + Vector2(w, w),
			at + Vector2(0, r), at + Vector2(-w, w), at + Vector2(-r, 0), at + Vector2(-w, -w)]), color)

	func _sheen() -> void:
		## A broad soft band leaning across the field, every color down it, drifting right and round.
		var span: float = area.size.x + area.size.y * 0.5
		var x: float = area.position.x - area.size.y * 0.5 + fposmod(clock * 0.045, 1.0) * (span + area.size.x * 0.6) - area.size.x * 0.3
		var half: float = area.size.x * 0.16
		var lean: float = area.size.y * 0.45
		var top: float = area.position.y
		var bottom: float = area.end.y
		var hue: float = clock * 0.02
		var a_top: Color = Color.from_hsv(fposmod(hue, 1.0), 0.42, 1.0)
		var a_foot: Color = Color.from_hsv(fposmod(hue + 0.4, 1.0), 0.42, 1.0)
		var clear_top := Color(a_top, 0.0)
		var clear_foot := Color(a_foot, 0.0)
		var mid_top := Color(a_top, 0.3)
		var mid_foot := Color(a_foot, 0.3)
		draw_polygon(PackedVector2Array([Vector2(x - half + lean, top), Vector2(x + lean, top), Vector2(x, bottom), Vector2(x - half, bottom)]),
			PackedColorArray([clear_top, mid_top, mid_foot, clear_foot]))
		draw_polygon(PackedVector2Array([Vector2(x + lean, top), Vector2(x + half + lean, top), Vector2(x + half, bottom), Vector2(x, bottom)]),
			PackedColorArray([mid_top, clear_top, clear_foot, mid_foot]))

	func _aurora() -> void:
		## Two ribbons rippling across the upper field, fading out above and below their bright line.
		var rainbow: bool = bool(tones.get("rainbow", false))
		var accent: Color = tones.get("accent", GOLD)
		var steps: int = 28
		for ribbon in range(2):
			var base_y: float = area.position.y + area.size.y * (0.2 + 0.16 * ribbon)
			var amp: float = area.size.y * 0.05
			var thick: float = area.size.y * (0.11 - 0.03 * ribbon)
			var tone: Color = GOLD if ribbon == 0 else accent.lightened(0.35)
			var prev_x: float = 0.0
			var prev_y: float = 0.0
			var prev_c := Color()
			for i in range(steps + 1):
				var u: float = float(i) / steps
				var x: float = area.position.x - 20.0 + u * (area.size.x + 40.0)
				var y: float = base_y + amp * sin(u * 5.2 + clock * (0.55 + 0.2 * ribbon) + ribbon * 1.7) + amp * 0.5 * sin(u * 11.0 - clock * 0.9)
				var c: Color = Color.from_hsv(fposmod(u * 0.7 + clock * 0.03 + ribbon * 0.3, 1.0), 0.6, 1.0) if rainbow else tone
				## Brighter where the ribbon folds toward the viewer.
				c.a = 0.16 + 0.12 * (0.5 + 0.5 * sin(u * 7.0 + clock * 0.8 + ribbon))
				if i > 0:
					var clear_a := Color(prev_c, 0.0)
					var clear_b := Color(c, 0.0)
					draw_polygon(PackedVector2Array([Vector2(prev_x, prev_y - thick), Vector2(x, y - thick), Vector2(x, y), Vector2(prev_x, prev_y)]),
						PackedColorArray([clear_a, clear_b, c, prev_c]))
					draw_polygon(PackedVector2Array([Vector2(prev_x, prev_y), Vector2(x, y), Vector2(x, y + thick * 0.35), Vector2(prev_x, prev_y + thick * 0.35)]),
						PackedColorArray([prev_c, c, clear_b, clear_a]))
				prev_x = x
				prev_y = y
				prev_c = c
