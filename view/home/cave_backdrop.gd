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
## The page's field color re-inking: how long the old cave takes to give way to the new one.
const REINK: float = 0.45

## The field's visible part, in this control's own coordinates (the profiles are laid on it).
var vis: Rect2 = Rect2()
## The kit's tones of the field: field, hi, lo, shadow, c1 to c5.
var tones: Dictionary = {}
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

func carve(field_rect: Rect2, tone: Color, reink: bool = false) -> void:
	## Lays the cave over `field_rect` (this control's coordinates) in `tone`. With `reink`, the cave
	## that stood gives way to the new one over a short fade (the page's re-inking; the kit's wipe
	## sweeps over it). The same shape and tone again does nothing.
	if field_rect.is_equal_approx(vis) and tone.is_equal_approx(_field_color) and not _layers.is_empty():
		return
	if reink and not _layers.is_empty() and not DeepUi.headless():
		_fade_old()
	else:
		for layer in _layers:
			(layer.shade as Node).queue_free()
			(layer.art as Node).queue_free()
	_layers = []
	vis = field_rect
	_field_color = tone
	tones = family_of(tone)
	_sheets = _cut(vis)
	_lay()
	## The old cave fades out over the new one.
	if is_instance_valid(_old) and _old.get_parent() == self:
		move_child(_old, get_child_count() - 1)
	queue_redraw()

func _fade_old() -> void:
	## The old cave, layers and field together, fades out over the new one.
	if is_instance_valid(_old):
		_old.queue_free()
	var old := Control.new()
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	old.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var under := ColorRect.new()
	under.color = _field_color
	under.position = Vector2.ZERO
	under.size = size
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	old.add_child(under)
	add_child(old)
	for layer in _layers:
		for key in ["shade", "art"]:
			var node: Control = layer[key]
			node.reparent(old, false)
	_old = old
	var tween := old.create_tween()
	tween.tween_property(old, "modulate:a", 0.0, REINK).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(old.queue_free)

func _draw() -> void:
	## The flat field under every sheet, over the whole box: the menu column narrowing or widening
	## over it shows field, never bare ground, where the sheets do not reach.
	if vis.size.x > 1.0:
		draw_rect(Rect2(Vector2.ZERO, size), tones.get("field", _field_color))

func _lay() -> void:
	## One shade layer and one art layer a depth, each drawing its sheets once.
	var shade_tone := Color(DeepUi.INK, 0.3)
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
			var st: Color = _tone(str(sheet.tone))
			art.polys.append([sheet.poly, st])
			for face in sheet.faces:
				art.polys.append([face[0], st.lerp(tones.c2, 0.26) if str(face[1]) == "l" else st.lerp(tones.c4, 0.2)])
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
	if _glint != null and _glint_tri.size() >= 3:
		var t: float = fmod(maxf(0.0, _clock - GLINT_FIRST), GLINT_EVERY) / GLINT_EVERY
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

func _draw_glint(glint: Control) -> void:
	## A band of the lightest tone crossing the ceiling's largest lit facet, clipped to it. Only the
	## standing cave's glint draws; an old one fading out draws nothing.
	if glint != _glint or _glint_tri.size() < 3:
		return
	var t: float = fmod(maxf(0.0, _clock - GLINT_FIRST), GLINT_EVERY) / GLINT_EVERY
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
	if cut.size() >= 3:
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
	## One depth of the cave: its polygons, drawn once.
	var polys: Array = []
	func _draw() -> void:
		for entry in polys:
			var poly: PackedVector2Array = entry[0]
			if poly.size() >= 3:
				draw_colored_polygon(poly, entry[1])
