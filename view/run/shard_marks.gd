extends RefCounted
## A sleeping delver's Birthstone in pieces, drawn (December 17, 2026; docs/SHARDS.md, the lore page's
## rounds 11 and 12, mocks build/lore/page11/img/shards_*.jpg). Three drawings, each in the stone's own
## color (`tones`: the delver's field tone, as their page at home has it, and a shade and a light of it):
##
## - `Pips`: three small crystals, one a source (the boss's, the vein's, the elite's, in
##   `DeepProfile.SHARD_SOURCES` order, as the workshop's `Roster.ShardPips` light them), the found
##   ones lit, the missing ones a dashed outline (the card's row, the run's end, the fork's map).
## - `piece_texture` / `piece_image`: one piece on its own, flat facets with an ink outline, baked the
##   way the keystones are (view/run/keystone_marks.gd): it stands in the shard rock in a vein under its
##   crust (view/battle/vein_face.gd) and rings out when it is found (`Ring`).
##
## The stone in its three pieces on the piece's card is the workshop's own drawing (view/home/roster.gd
## `ShardStone`: the boss's piece the top, the vein's the foot left, the elite's the foot right), so a
## player sees the same stone in the run and at home.
##
## (An inner class reaches its outer script's constants but not its functions: what the drawings share
## lives in `Draw`, and the outer functions hand over to it.)

const KeystoneMarks = preload("res://view/run/keystone_marks.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")

const PIECES: int = 3
## A piece's outline in the keystones' 64-unit grid (KeystoneMarks.VIEW, its margin round it): a tall
## jagged shard, its top a point, its foot broken off.
const PIECE: Array = [31, 1, 44, 15, 41, 33, 47, 48, 36, 63, 22, 56, 18, 33, 23, 12]
## Its lit facet down the left and its shaded one down the right, and a glint near the top.
const PIECE_LIGHT: Array = [31, 1, 23, 12, 18, 33, 29, 36, 30, 14]
const PIECE_SHADE: Array = [31, 1, 44, 15, 41, 33, 47, 48, 36, 63, 33, 40, 30, 14]
const PIECE_GLINT: Array = [29, 9, 31, 13, 29, 17, 27, 13]
const INK := Color("10131f")
const BAKED_SIZES: Array = [32, 64, 128, 256]

static func tone(character: String) -> Color:
	## The delver's color as their page at home has it: their Birthstone's tint brought to a field
	## (a near-black Thousand Cuts as a dusk violet).
	return Draw.tone(character)

static func tones(character: String) -> Array:
	## [face, shade, light].
	return Draw.tones(character)

static func piece_raster(character: String, edge: int) -> Image:
	return Draw.raster(character, edge)

static func piece_texture(character: String, edge: int = 128) -> ImageTexture:
	## Baked once a size, and shared.
	return Draw.texture(character, edge)

static func piece_image(character: String, edge: int = 128) -> Image:
	## The picture `piece_texture` bakes (shared: copy it before drawing on it).
	return Draw.image(character, edge)

static func piece(parent: Node, character: String, edge: float) -> TextureRect:
	## One piece placed `edge` px square, baked a size up and drawn down with mipmaps.
	return Draw.piece(parent, character, edge)

static func baked_size(edge: float) -> int:
	return Draw.baked_size(edge)

static func release() -> void:
	Draw.release()

static func pips(parent: Node, character: String, found: Array, height: float, fresh: Array = []) -> Pips:
	## The three pips, `height` px tall: a pip a source, the sources `found` lit, the rest dashed; the
	## sources `fresh` (just found) glow.
	var row := Pips.new()
	row.name = "Pips"
	row.character = character
	row.lit = DeepProfile.SHARD_SOURCES.map(func(s: String) -> bool: return found.has(s))
	row.glow = DeepProfile.SHARD_SOURCES.map(func(s: String) -> bool: return fresh.has(s) and found.has(s))
	row.found = row.lit.count(true)
	row.tones = tones(character)
	row.pip_height = height
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.fit()
	if parent != null:
		parent.add_child(row)
	return row

class Draw:
	static var _cache: Dictionary = {}
	static var _images: Dictionary = {}

	static func tone(character: String) -> Color:
		## As Roster.field_tone has it (the delver page's field: HomeParts.birth_tone brought to the
		## kit's flat level), worked out here so the run does not compile the workshop's pages.
		var stone: Dictionary = DeepStone.birthstone(character)
		if stone.is_empty():
			return DeepUi.GOLD
		var tint: Color = GemMesh.tint(stone)
		var second: String = str(stone.get("hue2", ""))
		if tint.get_luminance() < 0.25 and second.is_valid_html_color() and Color(second).get_luminance() > tint.get_luminance():
			tint = Color(second)
		return Color.from_hsv(tint.h, clampf(tint.s, 0.22, 0.68), clampf(tint.v + 0.3, 0.78, 0.89))

	static func tones(character: String) -> Array:
		var face: Color = tone(character)
		return [face, face.darkened(0.42), face.lightened(0.5)]

	static func poly(flat: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			out.append(Vector2(float(flat[i]), float(flat[i + 1])))
		return out

	static func raster(character: String, edge: int) -> Image:
		## One piece drawn into a bare image `edge` px square: its ink outline, its face in the
		## stone's color, the left facet lit, the right shaded, a glint.
		var span: int = maxi(8, edge) * KeystoneMarks.SUPER
		var image := Image.create(span, span, false, Image.FORMAT_RGBA8)
		image.fill(Color(INK.r, INK.g, INK.b, 0.0))
		var shape: PackedVector2Array = poly(PIECE)
		var shades: Array = tones(character)
		for grown in KeystoneMarks._grown(shape, KeystoneMarks.INK_WIDTH * 0.5):
			KeystoneMarks._fill(image, span, [grown], INK)
		KeystoneMarks._fill(image, span, [shape], shades[0])
		for cut in Geometry2D.intersect_polygons(shape, poly(PIECE_SHADE)):
			KeystoneMarks._fill(image, span, [cut], shades[1])
		for cut in Geometry2D.intersect_polygons(shape, poly(PIECE_LIGHT)):
			KeystoneMarks._fill(image, span, [cut], shades[2])
		KeystoneMarks._fill(image, span, [poly(PIECE_GLINT)], Color(1, 1, 1, 0.95))
		return KeystoneMarks._boxed(image)

	static func baked_size(edge: float) -> int:
		for candidate in BAKED_SIZES:
			if float(candidate) >= edge:
				return int(candidate)
		return 256

	static func texture(character: String, edge: int) -> ImageTexture:
		edge = clampi(edge, 8, 256)
		var tag: String = "%s|%d" % [character, edge]
		var cached: ImageTexture = _cache.get(tag, null)
		if cached != null:
			return cached
		var image: Image = raster(character, edge)
		image.generate_mipmaps()
		var built := ImageTexture.create_from_image(image)
		_cache[tag] = built
		_images[tag] = image
		return built

	static func image(character: String, edge: int) -> Image:
		texture(character, edge)
		return _images.get("%s|%d" % [character, clampi(edge, 8, 256)], null)

	static func piece(parent: Node, character: String, edge: float) -> TextureRect:
		var shown := TextureRect.new()
		shown.texture = texture(character, baked_size(edge * 1.5))
		shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		shown.custom_minimum_size = Vector2(edge, edge)
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if parent != null:
			parent.add_child(shown)
		return shown

	static func release() -> void:
		_cache.clear()
		_images.clear()


# --- the pips ----------------------------------------------------------------------------------------

class Pips extends Control:
	## Three crystals in a row, a source each: a long hexagon each, pointed top and foot. A found one
	## is the stone's color with a lit left facet, a shaded right one and an ink edge; a missing one is
	## its outline dashed in the stone's light, faint. One just found wears a glow.
	var character: String = ""
	var lit: Array = [false, false, false]
	var glow: Array = [false, false, false]
	## How many are lit.
	var found: int = 0
	var tones: Array = [Color.WHITE, Color.GRAY, Color.WHITE]
	var pip_height: float = 20.0

	func pip_width() -> float:
		return roundf(pip_height * 0.66)

	func gap() -> float:
		return maxf(2.0, roundf(pip_height * 0.22))

	func fit() -> void:
		custom_minimum_size = Vector2(pip_width() * PIECES + gap() * (PIECES - 1), pip_height)
		queue_redraw()

	func shape(at: Vector2) -> PackedVector2Array:
		var w: float = pip_width()
		var h: float = pip_height
		return PackedVector2Array([at + Vector2(w * 0.5, 0.0), at + Vector2(w, h * 0.24), at + Vector2(w, h * 0.74), at + Vector2(w * 0.5, h),
			at + Vector2(0.0, h * 0.74), at + Vector2(0.0, h * 0.24)])

	func _draw() -> void:
		var top: float = maxf(0.0, (size.y - pip_height) * 0.5)
		var line: float = maxf(1.0, pip_height * 0.075)
		for index in range(PIECES):
			var at := Vector2(float(index) * (pip_width() + gap()), top)
			var outline: PackedVector2Array = shape(at)
			var w: float = pip_width()
			var h: float = pip_height
			if bool(lit[index]):
				if bool(glow[index]):
					draw_texture_rect(DeepUi.glow_texture(), Rect2(at - Vector2(w, h) * 0.45, Vector2(w, h) * 1.9), false, Color(tones[2], 0.55))
				draw_colored_polygon(outline, tones[0])
				draw_colored_polygon(PackedVector2Array([at + Vector2(w * 0.5, 0.0), at + Vector2(0.0, h * 0.24), at + Vector2(0.0, h * 0.74), at + Vector2(w * 0.5, h * 0.6)]), tones[2])
				draw_colored_polygon(PackedVector2Array([at + Vector2(w * 0.5, h * 0.6), at + Vector2(w, h * 0.74), at + Vector2(w * 0.5, h)]), tones[1])
				var loop: PackedVector2Array = outline.duplicate()
				loop.append(outline[0])
				draw_polyline(loop, INK, line, true)
			else:
				## A dashed edge: every side of it in short strokes.
				for side in range(outline.size()):
					draw_dashed_line(outline[side], outline[(side + 1) % outline.size()], Color(tones[2], 0.62), line, maxf(2.0, pip_height * 0.14), true, true)

# --- the ring: a piece found ---------------------------------------------------------------------

class Ring extends Control:
	## The moment a piece is found (the mock shards_ring): the piece hangs where it came out, in its
	## stone's light, rings of light going out from it, and under it a tag: "A piece of Vesper's
	## stone". It takes no press, and goes by itself after `HOLD` seconds.
	const HOLD: float = 2.6
	var character: String = ""
	var words: String = ""
	var centre: Vector2 = Vector2.ZERO
	var edge: float = 120.0
	## What the tag must not stand on (the room's way-out key), in the ring's own space: it steps
	## over the piece instead.
	var avoid: Array = []
	var _clock: float = 0.0
	var _tones: Array = []
	var _piece: TextureRect = null
	var _tag: PanelContainer = null

	func _init(who: String, said: String, at: Vector2, size_px: float) -> void:
		name = "ShardRing"
		character = who
		words = said
		centre = at
		edge = size_px
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 12
		_tones = Draw.tones(who)

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_piece = Draw.piece(self, character, edge)
		_piece.name = "Piece"
		_piece.size = Vector2(edge, edge)
		_piece.pivot_offset = _piece.size * 0.5
		_piece.position = centre - _piece.size * 0.5
		var phone: bool = DeepUi.phone
		_tag = PanelContainer.new()
		_tag.name = "Tag"
		var style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3) if phone else 6.0, 0.0)
		style.line = Color(_tones[2], 0.7)
		style.line_width = DeepUi.pt(1) if phone else 2.0
		style.content_margin_left = DeepUi.pt(10) if phone else 22.0
		style.content_margin_right = DeepUi.pt(10) if phone else 22.0
		style.content_margin_top = DeepUi.pt(4) if phone else 8.0
		style.content_margin_bottom = DeepUi.pt(4) if phone else 8.0
		_tag.add_theme_stylebox_override("panel", style)
		_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_tag)
		var said := DeepUi.label(_tag, words.to_upper(), 12 if phone else 15, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		said.name = "Words"
		said.add_theme_font_override("font", DeepUi.caps_font())
		_tag.reset_size()
		_tag.position = Vector2(centre.x - _tag.size.x * 0.5, centre.y + edge * 0.62).round()
		var under := Rect2(_tag.position, _tag.size)
		if avoid.any(func(box: Variant) -> bool: return box is Rect2 and (box as Rect2).intersects(under.grow(4.0))):
			_tag.position = Vector2(centre.x - _tag.size.x * 0.5, centre.y - edge * 0.62 - _tag.size.y).round()
		if DeepUi.headless():
			return
		modulate.a = 0.0
		_piece.scale = Vector2.ONE * 0.4
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 1.0, 0.18)
		tween.parallel().tween_property(_piece, "scale", Vector2.ONE * 1.12, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(_piece, "scale", Vector2.ONE, 0.25)
		tween.tween_interval(maxf(0.2, HOLD - 0.95))
		tween.tween_property(self, "modulate:a", 0.0, 0.45)
		tween.tween_callback(queue_free)
		DeepUi.burst(self, centre, _tones[2], 36, 260.0, 0.9, 6.0)
		DeepUi.burst(self, centre, Color.WHITE, 16, 160.0, 0.7, 4.0)

	func _process(delta: float) -> void:
		_clock += delta
		if _piece != null and is_instance_valid(_piece):
			_piece.position = centre - _piece.size * 0.5 + Vector2(0.0, sin(_clock * 2.2) * edge * 0.03)
		queue_redraw()

	func _draw() -> void:
		var light: Color = _tones[2]
		var glow: float = edge * (2.4 + 0.15 * sin(_clock * 3.0))
		draw_texture_rect(DeepUi.glow_texture(), Rect2(centre - Vector2(glow, glow) * 0.5, Vector2(glow, glow)), false, Color(_tones[0], 0.45))
		## Two rings standing about it, and a third going out from it, again and again.
		var width: float = maxf(1.5, edge * 0.022)
		draw_arc(centre, edge * 0.62, 0.0, TAU, 72, Color(light, 0.55), width, true)
		draw_arc(centre, edge * 1.05, 0.0, TAU, 96, Color(light, 0.3), width, true)
		var out: float = fmod(_clock * 0.9, 1.0)
		draw_arc(centre, edge * lerpf(0.5, 1.6, out), 0.0, TAU, 96, Color(light, 0.5 * (1.0 - out)), width, true)
