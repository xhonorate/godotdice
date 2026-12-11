extends RefCounted
## The six keystones and the blank, drawn (December 8, 2026; docs/RUN_SHAPE.md "Keystones and
## laws", the owner's pick KC2 and the blank of KM a).
##
## One key body for all of them: a collar under the bow, the shaft, a cut tip. The bow (the
## head) and the bit (the teeth) are shaped after the mine: the Drill's hex nut and flutes, the
## Tide's crests and wave edge, the Prism's triangle and shards, the Root's seed and stepped
## teeth, the Flame's tongues, the Crown's points and battlements. The blank is a key no mine
## has cut yet: a plain eight-sided bow and an uncut blade, for a place on the run whose mine is
## not chosen.
##
## Flat facets in three tones of the mine's color, lit from the top left (the right half a shade
## darker, a light edge down the shaft's left), with an ink outline round the whole key and its
## hole: the game's angular look. A socket is the same drawing filled with the recess color and
## rimmed, so it is cut to the key's own silhouette.
##
## Drawn into an image the way the gem marks are (view/gems/gem_icons.gd): sampled finer than
## it is shown and boxed down, baked at a handful of sizes and drawn down with mipmaps, so it
## is crisp from a 20 px socket on the strip to the 170 px stone on the freed keystone's card.

## The drawing's own square: the mock's 64-unit grid with a 5-unit margin all round.
const VIEW := 74.0
const MARGIN := 5.0
## How thick the ink outline is, in the drawing's units (half of it lies outside the shape).
const INK_WIDTH := 3.4
const INK := Color("10131f")
## A socket's recess, and the rim of a known mine's socket and of a blank's.
const RECESS := Color("10142a")
const RIM := Color("7d82c4")
const RIM_BLANK := Color("5d62a6")
## The rim of a socket whose keystone was left in its rock.
const RIM_LOST := Color("ff8f80")
const SUPER := 4
const BAKED_SIZES: Array = [24, 32, 48, 64, 96, 128, 192, 256]
## The blank's key: a place on the run whose mine is not chosen yet.
const BLANK := ""

## Each mine's three tones: its color, a shade darker, and its light.
const TONES: Dictionary = {
	"QUARRY": [Color("e9a94c"), Color("9a6a26"), Color("ffe0ae")],
	"SEEPS": [Color("3fd9c8"), Color("1d8c80"), Color("b4fff6")],
	"GLASS_VEINS": [Color("9483ff"), Color("4c3cb0"), Color("d8d0ff")],
	"WARRENS": [Color("97e03c"), Color("4f8a1c"), Color("dcffae")],
	"FURNACE": [Color("f2783a"), Color("9c3f18"), Color("ffcaa8")],
	"GEODE": [Color("d08cf0"), Color("7a4b92"), Color("f2d4ff")],
	"": [Color("8f88e6"), Color("5a54b0"), Color("d6d2ff")]}

const COLLAR: Array = [23, 24.5, 41, 24.5, 41, 30.5, 23, 30.5]
const SHAFT: Array = [28.5, 30.5, 35.5, 30.5, 35.5, 57, 32, 62.5, 28.5, 57]
## What is a shade darker (the bow's and the collar's right half, the shaft's right strip, the
## collar's foot) and the light edge down the shaft's left.
const SHADE: Array = [[32.2, -6, 70, -6, 70, 30.5, 32.2, 30.5], [32.2, 30.5, 35.5, 30.5, 35.5, 70, 32.2, 70], [23, 28.6, 41, 28.6, 41, 30.5, 23, 30.5]]
const EDGE: Array = [28.5, 30.5, 30.4, 30.5, 30.4, 59, 28.5, 57]

static var _cache: Dictionary = {}
## The images the textures were baked from, kept for whatever draws over one (a cracked key
## rock's crust, view/battle/vein_face.gd): read back from a texture, they would stall the GPU.
static var _images: Dictionary = {}
static var _parts: Dictionary = {}

static func _poly(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		out.append(Vector2(float(flat[i]), float(flat[i + 1])))
	return out

static func _ring(cx: float, cy: float, r: float, n: int, turn: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(n):
		var a: float = deg_to_rad(turn + float(i) * 360.0 / float(n))
		out.append(Vector2(cx + r * cos(a), cy + r * sin(a)))
	return out

static func known(mine: String) -> bool:
	return TONES.has(mine)

static func tone(mine: String) -> Color:
	return TONES.get(mine, TONES[BLANK])[0]

static func dark(mine: String) -> Color:
	return TONES.get(mine, TONES[BLANK])[1]

static func light(mine: String) -> Color:
	return TONES.get(mine, TONES[BLANK])[2]

static func parts(mine: String) -> Dictionary:
	## A keystone's drawing: {bow: [{outer, holes}], bit: [polygons], marks: [{poly | circle, tone}]}.
	## The bow's pieces may overlap (the Root's rootlets); each is filled on its own.
	if _parts.has(mine):
		return _parts[mine]
	var bow: Array = []
	var bit: Array = []
	var marks: Array = []
	match mine:
		"QUARRY":
			## A hex nut with two cutter spurs, like the Drill's head; three slanted flutes.
			bow = [{"outer": _ring(32, 12.5, 12.5, 6, -90), "holes": [_ring(32, 12.5, 5.2, 6, -90)]},
				{"outer": _poly([16.5, 5.5, 21.2, 6.6, 19.6, 11.4]), "holes": []}, {"outer": _poly([47.5, 5.5, 44.4, 11.4, 42.8, 6.6]), "holes": []}]
			bit = [_poly([35.5, 38, 46.5, 35.5, 46.5, 40.2, 35.5, 42.7]), _poly([35.5, 45.4, 44.5, 43, 44.5, 47.6, 35.5, 50]), _poly([35.5, 52.6, 42, 50.6, 42, 54.6, 35.5, 56.6])]
			marks = [{"circle": [32.0, 2.4, 1.4], "tone": 2}, {"circle": [32.0, 22.6, 1.4], "tone": 1}]
		"SEEPS":
			## A band of three crests with a drop cut through it; a wave edge.
			bow = [{"outer": _poly([13, 24.5, 13, 14, 19, 6, 25, 11.5, 32, 3, 39, 11.5, 45, 6, 51, 14, 51, 24.5]), "holes": [_poly([32, 9.5, 36.8, 15.5, 35.4, 20, 28.6, 20, 27.2, 15.5])]}]
			bit = [_poly([35.5, 37, 41, 37, 45, 40.5, 41, 44, 45.5, 47.5, 41.5, 51, 45, 54.5, 41, 57, 35.5, 57])]
			marks = [{"poly": _poly([15, 13.5, 19, 8.4, 23.6, 12.6, 19.4, 10.4]), "tone": 2}]
		"GLASS_VEINS":
			## A prism with a smaller one cut out of it; two sharp shards.
			bow = [{"outer": _poly([32, 0, 53.5, 25, 10.5, 25]), "holes": [_poly([32, 9.6, 42.6, 21.4, 21.4, 21.4])]}]
			bit = [_poly([35.5, 37.5, 48, 42, 35.5, 46.5]), _poly([35.5, 48, 44.5, 51.8, 35.5, 55.6])]
			marks = [{"poly": _poly([32, 0, 10.5, 25, 14.6, 25, 32, 4.6]), "tone": 2}]
		"WARRENS":
			## A seed with roots reaching out of its sides; stepped root teeth with a rootlet.
			bow = [{"outer": _poly([32, 0, 46, 12.5, 32, 25, 18, 12.5]), "holes": [_poly([32, 7.2, 38.6, 12.5, 32, 17.8, 25.4, 12.5])]},
				{"outer": _poly([18.6, 12, 10, 8, 5.6, 11.4, 4, 16.4, 6.6, 16.4, 8, 12.8, 10.6, 11.8, 19.8, 15.4]), "holes": []},
				{"outer": _poly([45.4, 12, 54, 8, 58.4, 11.4, 60, 16.4, 57.4, 16.4, 56, 12.8, 53.4, 11.8, 44.2, 15.4]), "holes": []},
				{"outer": _poly([24, 4.6, 20.4, 0.6, 23, 0, 26.6, 3.4]), "holes": []}, {"outer": _poly([40, 4.6, 43.6, 0.6, 41, 0, 37.4, 3.4]), "holes": []}]
			bit = [_poly([35.5, 38, 43, 38, 43, 41.4, 39.4, 41.4, 39.4, 44.2, 46, 44.2, 46, 47.6, 35.5, 47.6]), _poly([35.5, 50, 41.6, 50, 41.6, 53, 47, 56.4, 45.4, 58.2, 40.6, 55.2, 35.5, 55.2])]
		"FURNACE":
			## Three tongues of flame round a diamond; flame teeth licking upward.
			bow = [{"outer": _poly([32, 0, 39.4, 8.4, 45.4, 3, 49.4, 15, 44.4, 25, 19.6, 25, 14.6, 15, 18.6, 3, 24.6, 8.4]), "holes": [_poly([32, 10.6, 37, 17.4, 32, 22.4, 27, 17.4])]}]
			bit = [_poly([35.5, 56.5, 35.5, 40, 39.4, 45.6, 42, 37, 44.4, 46.4, 47.6, 41.4, 46.4, 56.5])]
			marks = [{"poly": _poly([32, 0, 24.6, 8.4, 18.6, 3, 21, 10.6, 26.6, 11.6]), "tone": 2}]
		"GEODE":
			## A crown of three points with a slot through its band; a crenellated bit.
			bow = [{"outer": _poly([12.5, 25, 12.5, 6.4, 21, 14.6, 32, 1, 43, 14.6, 51.5, 6.4, 51.5, 25]), "holes": [_poly([20, 18.4, 44, 18.4, 44, 21.8, 20, 21.8])]}]
			bit = [_poly([35.5, 37.5, 47, 37.5, 47, 42, 43.4, 42, 43.4, 46, 47, 46, 47, 50.5, 43.4, 50.5, 43.4, 54.5, 47, 54.5, 47, 57, 35.5, 57])]
			marks = [{"poly": _poly([12.5, 4.2, 14.6, 6.4, 12.5, 8.6, 10.4, 6.4]), "tone": 2}, {"poly": _poly([32, -1.4, 34.2, 1, 32, 3.4, 29.8, 1]), "tone": 2},
				{"poly": _poly([51.5, 4.2, 53.6, 6.4, 51.5, 8.6, 49.4, 6.4]), "tone": 2}]
		_:
			## The blank: a plain eight-sided bow and an uncut blade.
			bow = [{"outer": _ring(32, 12.5, 12.5, 8, -67.5), "holes": [_ring(32, 12.5, 5.0, 8, -67.5)]}]
			bit = [_poly([35.5, 38, 46, 38, 46, 56.5, 35.5, 56.5])]
	var out: Dictionary = {"bow": bow, "bit": bit, "marks": marks}
	_parts[mine] = out
	return out

static func silhouette(mine: String) -> Array:
	## Every outline of a keystone ({outer, holes} a piece): its bow, the collar, the shaft, its bit.
	var drawn: Dictionary = parts(mine)
	var out: Array = []
	for piece in drawn.bow:
		out.append(piece)
	out.append({"outer": _poly(COLLAR), "holes": []})
	out.append({"outer": _poly(SHAFT), "holes": []})
	for tooth in drawn.bit:
		out.append({"outer": tooth, "holes": []})
	return out

static func baked_size(edge: float) -> int:
	for candidate in BAKED_SIZES:
		if float(candidate) >= edge:
			return int(candidate)
	return 256

static func _area(poly: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		sum += a.x * b.y - b.x * a.y
	return absf(sum) * 0.5

static func _grown(poly: PackedVector2Array, by: float) -> Array:
	## A polygon pushed out by so much (in, for a negative), whichever way round it was drawn.
	## A hole pushed in past its own middle is gone: [].
	if is_zero_approx(by):
		return [poly]
	var was: float = _area(poly)
	for sign in [1.0, -1.0]:
		var out: Array = Geometry2D.offset_polygon(poly, by * sign, Geometry2D.JOIN_MITER)
		var now: float = 0.0
		for piece in out:
			now += _area(piece)
		if out.is_empty():
			if by < 0.0:
				return []
			continue
		if (by > 0.0 and now > was) or (by < 0.0 and now < was):
			return out
	return []

static func _fill(image: Image, span: int, contours: Array, ink: Color) -> void:
	## Even-odd scanlines over several outlines at once (a shape and its holes), in the
	## drawing's units; each row is filled in whole runs.
	var scale: float = float(span) / VIEW
	var rows: Dictionary = {}
	for poly in contours:
		var count: int = poly.size()
		if count < 3:
			continue
		for index in range(count):
			var a: Vector2 = (poly[index] + Vector2(MARGIN, MARGIN)) * scale
			var b: Vector2 = (poly[(index + 1) % count] + Vector2(MARGIN, MARGIN)) * scale
			if is_equal_approx(a.y, b.y):
				continue
			var low: Vector2 = a if a.y < b.y else b
			var high: Vector2 = b if a.y < b.y else a
			var y0: int = maxi(0, int(ceil(low.y - 0.5)))
			var y1: int = mini(span - 1, int(ceil(high.y - 0.5)) - 1)
			var slope: float = (high.x - low.x) / (high.y - low.y)
			for y in range(y0, y1 + 1):
				if not rows.has(y):
					rows[y] = []
				rows[y].append(low.x + (float(y) + 0.5 - low.y) * slope)
	for y in rows:
		var crossings: Array = rows[y]
		crossings.sort()
		var pair: int = 0
		while pair + 1 < crossings.size():
			var x0: int = maxi(0, int(ceil(float(crossings[pair]) - 0.5)))
			var x1: int = mini(span - 1, int(floor(float(crossings[pair + 1]) - 0.5)))
			if x1 >= x0:
				image.fill_rect(Rect2i(x0, int(y), x1 - x0 + 1, 1), ink)
			pair += 2

static func _disc(center: Vector2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(20):
		var a: float = TAU * float(i) / 20.0
		out.append(center + Vector2(cos(a), sin(a)) * radius)
	return out

static func _clipped(piece: Dictionary, zone: PackedVector2Array) -> Array:
	## The part of a piece (its holes left out) that lies inside a zone, as outlines to fill
	## even-odd together.
	var out: Array = Geometry2D.intersect_polygons(piece.outer, zone)
	if out.is_empty():
		return []
	for hole in piece.holes:
		out.append_array(Geometry2D.intersect_polygons(hole, zone))
	return out

static func raster(mine: String, state: String, edge: int, flat: Color = Color(0, 0, 0, 0)) -> Image:
	## One keystone drawn into a bare image `edge` px square. `state`: "held" (its colors),
	## "socket" (a recess cut to its silhouette, rimmed), "lost" (the socket rimmed in coral: its
	## keystone was left in the rock), "flat" (one color, for a mark on a colored key).
	var span: int = maxi(8, edge) * SUPER
	var image := Image.create(span, span, false, Image.FORMAT_RGBA8)
	var outline: Array = silhouette(mine)
	var tones: Array = TONES.get(mine, TONES[BLANK])
	var socket: bool = state in ["socket", "lost"]
	## A rim a little over a pixel at the size it is shown, said in the drawing's units.
	var rim: float = maxf(1.2, float(edge) * 0.03) * VIEW / float(maxi(8, edge))
	var edge_ink: Color = (RIM_LOST if state == "lost" else (RIM_BLANK if mine == BLANK else RIM)) if socket else (flat if state == "flat" else INK)
	image.fill(Color(edge_ink.r, edge_ink.g, edge_ink.b, 0.0))
	var half: float = INK_WIDTH * 0.5
	var reach: float = half + (rim if socket else 0.0)
	if state != "flat":
		## The outline first: every piece pushed out by half the ink's width (and by the rim, for
		## a socket), with each hole pushed in by as much left open.
		for piece in outline:
			for grown in _grown(piece.outer, reach):
				_fill(image, span, [grown], edge_ink)
		if socket:
			for piece in outline:
				for grown in _grown(piece.outer, half):
					_fill(image, span, [grown], RECESS)
		for piece in outline:
			for hole in piece.holes:
				if socket:
					for shrunk in _grown(hole, -half):
						_fill(image, span, [shrunk], edge_ink)
				for shrunk in _grown(hole, -reach):
					_fill(image, span, [shrunk], Color(edge_ink.r, edge_ink.g, edge_ink.b, 0.0))
	if socket:
		return _boxed(image)
	## The faces: the key in its tone, the right half a shade darker, a light edge down the
	## shaft's left, and its marks.
	var face: Color = flat if state == "flat" else tones[0]
	for piece in outline:
		var contours: Array = [piece.outer]
		contours.append_array(piece.holes)
		_fill(image, span, contours, face)
	if state != "flat":
		for zone in SHADE:
			for piece in outline:
				var cut: Array = _clipped(piece, _poly(zone))
				if not cut.is_empty():
					_fill(image, span, cut, tones[1])
		_fill(image, span, [_poly(EDGE)], tones[2])
		for mark in parts(mine).marks:
			var shape: PackedVector2Array = _disc(Vector2(mark.circle[0], mark.circle[1]), float(mark.circle[2])) if mark.has("circle") else mark.poly
			_fill(image, span, [shape], tones[int(mark.tone)])
	return _boxed(image)

static func _boxed(image: Image) -> Image:
	image.shrink_x2()
	image.shrink_x2()
	return image

static func texture(mine: String, state: String = "held", edge: int = 64, flat: Color = Color(0, 0, 0, 0)) -> ImageTexture:
	## Baked once a size and state, and shared.
	edge = clampi(edge, 8, 256)
	var tag: String = "%s|%s|%d|%s" % [mine, state, edge, flat.to_html() if state == "flat" else ""]
	var cached: ImageTexture = _cache.get(tag, null)
	if cached != null:
		return cached
	var image: Image = raster(mine, state, edge, flat)
	image.generate_mipmaps()
	var built := ImageTexture.create_from_image(image)
	_cache[tag] = built
	_images[tag] = image
	return built

static func image(mine: String, state: String = "held", edge: int = 64) -> Image:
	## The picture `texture` bakes, as an image (shared: copy it before drawing on it).
	texture(mine, state, edge)
	return _images.get("%s|%s|%d|%s" % [mine, state, clampi(edge, 8, 256), ""], null)

static func mark(parent: Node, mine: String, edge: float, state: String = "held", flat: Color = Color(0, 0, 0, 0)) -> TextureRect:
	## Places one keystone, `edge` px square: baked a size up and drawn down with mipmaps, so a
	## scaled-up window stays crisp.
	var image := TextureRect.new()
	image.texture = texture(mine, state, baked_size(edge * 1.5), flat)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.custom_minimum_size = Vector2(edge, edge)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(image)
	return image

static func release() -> void:
	## Drops the baked textures so nothing outlives the interface.
	_cache.clear()
	_images.clear()
