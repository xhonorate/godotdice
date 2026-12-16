extends "res://view/battle/card_props.gd"
## The oddity rooms' own pieces (docs/ODDITIES_DEC14.md N1, December 15, 2026): each card
## stands a thing of its own where the plinth and its floating mark stood, built with the same
## kit as the Smithy's forge (card_props.gd: one mesh a material, life size inside a body the
## stage stands bigger than life, facing +z toward the party). The Wishing Well, the Gemcutter,
## the Smithy, the Carver and the Rest Stop keep theirs; a card with no piece (the Old
## Prospector, leaving the deck) keeps the plinth.
##
## How the room code reaches one: `MineStage.shrine(glyph, tone, card)` builds it and hands it
## back, and `MineStage.piece()` finds it again (null in a headless run, or in any other room).
## `MineStage.piece_moment(method, args, done)` plays a moment and calls `done` at once where
## there is no piece to play it on, so a headless sim never waits; `MineStage.piece_state(info)`
## is `set_state` where there is a piece. A moment run while another plays waits on nothing:
## call the next one from the first one's `done`.
##
## Every piece takes `set_state(info: Dictionary)`: the room as it stands now, drawn at once
## (a no-op where nothing changes). Several also play moments, each with its own dust, sparks,
## glints and light, and its sound (DeepAudio.play; a recipe not baked yet is skipped):
##
##   FOOLS_BONES   set_state({spent: [faces 0-5 that have paid], throws: int, face: int})
##                   `face` (optional): the face last thrown, so the die rests showing it.
##                 throw_to(face: int, black: bool, done: Callable)
##                   heaved up, tumbles, lands with `face` up and tipped to the party. White:
##                   a gold flare, then the face pays and goes coal black. Black: ink spreads.
##                   Sounds bones_throw, bones_white, bones_black. `done` once it has settled.
##   CRACKED_ROOF  set_state({cracked: [faces], crown: int, pile: int, fallen: bool, face: int})
##                 throw_to(face: int, done: Callable)  the die rattles in the break and
##                   settles showing `face` (roof_creak)
##                 crack(face: int)  a face cracks, the beam sags a little lower (roof_crack)
##                 crown()  a gold burst off the crowned face (crown_chime)
##                 collapse(done: Callable)  the beam gives way, rocks fall on the pile, dust
##                   fills the room (roof_fall); the piece then stands fallen. (`collapse(fx)`
##                   with the stage's burst-maker is the stage retiring the piece: it sinks.)
##                 The pile grows a stone at a time as `pile` rises.
##   STRAY         set_state({creature: key, freed: bool})
##                 release(done: Callable)  the snare springs open and it hops out (pet_free).
##                   (Not `free`: that is every Object's own, and frees the node.)
##   JEWELED_LOCK  set_state({stone: Dictionary, seats: int, turned: int, open: bool,
##                   jammed: bool, cracked: bool})
##                 open(done)  every key turns, the lid opens on a glint of pyrite
##                   (lock_key, lock_open)
##                 jam(done)  the gem is prised out and the box jams (lock_pry, lock_jam)
##                 crack_gem(done)  the gem cracks in its setting (lock_crack)
##   OATH_STONE    set_state({vows: int})  that many vows lit (a newly lit one flares)
##   DELVER_UP     set_state({character: key})  the charm on the pack in that delver's
##                   Birthstone color
##   VAT           set_state({material: key})  the vat's glow in that material's color
##   SHRINE        set_state({pattern: "pair" | "two_pair" | "three" | "straight" |
##                   "full_house"})  the pattern lit on its stone (one is drawn if none is said)
##   The rest (ACID_BATH, CRUCIBLE, GEODE, IDOL, ECHO_CHAMBER, COLLECTOR,
##   LOUPE_CABINET, TUMBLER, HOLLOW) have no state; their set_state does nothing.

const GemIcons = preload("res://view/gems/gem_icons.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")

## The cards that stand a piece of their own here.
const PIECES: Array = ["ACID_BATH", "CRUCIBLE", "GEODE", "SHRINE", "IDOL", "ECHO_CHAMBER", "COLLECTOR",
	"LOUPE_CABINET", "TUMBLER", "VAT", "HOLLOW", "FOOLS_BONES", "CRACKED_ROOF", "STRAY", "JEWELED_LOCK",
	"OATH_STONE", "DELVER_UP"]
## How much bigger than life each stands (card_props.gd SCALE).
const PIECE_SCALE: Dictionary = {"ACID_BATH": 1.6, "CRUCIBLE": 1.75, "GEODE": 1.6, "SHRINE": 1.45, "IDOL": 1.45,
	"ECHO_CHAMBER": 1.3, "COLLECTOR": 1.75, "LOUPE_CABINET": 1.9, "TUMBLER": 1.6, "VAT": 1.5, "HOLLOW": 1.5,
	"FOOLS_BONES": 1.0, "CRACKED_ROOF": 1.0, "STRAY": 1.4, "JEWELED_LOCK": 1.1, "OATH_STONE": 1.3, "DELVER_UP": 1.6}
## How far either side of the middle each reaches at life size, so the party walks round it.
const PIECE_HALF: Dictionary = {"ACID_BATH": 1.1, "CRUCIBLE": 1.2, "GEODE": 1.3, "SHRINE": 1.3, "IDOL": 1.8,
	"ECHO_CHAMBER": 2.0, "COLLECTOR": 1.2, "LOUPE_CABINET": 1.2, "TUMBLER": 1.3, "VAT": 1.6, "HOLLOW": 1.7,
	"FOOLS_BONES": 1.6, "CRACKED_ROOF": 2.4, "STRAY": 1.0, "JEWELED_LOCK": 1.3, "OATH_STONE": 0.9, "DELVER_UP": 1.3}
## Where each stands, from the room's arena (the furniture of the card rooms stands at -0.3).
## The Geode's card is a tall one (the rock pictured on it), so its sledge stands beside it.
const PIECE_AT: Dictionary = {"GEODE": Vector3(-3.3, 0, 0.5), "CRACKED_ROOF": Vector3(0, 0, -0.4), "STRAY": Vector3(0, 0, 0.3), "HOLLOW": Vector3(0, 0, 0.2),
	"ECHO_CHAMBER": Vector3(0, 0, -0.9), "IDOL": Vector3(0, 0, -1.6), "OATH_STONE": Vector3(0, 0, -0.6)}
## The phone: its row of cards covers the room's middle, so the view tips down and the piece
## stands between the room's line and the cards. One too tall for that gap, or hidden by the
## room's panels (the faces of Fool's Bones, the stray's name), stands beside the cards instead,
## nearer and smaller: left of them where the cards leave room there, and in the column over the
## way-out key where the cards fill the left (the Vat, the Oath Stone, the Dead Man's Kit, the
## Stray and the Jeweled Lock, whose name and secret-choice panels widen their rows).
## Room units from where it stands on the desk (December 15, 2026, from the phone's own cards).
const PHONE_SPOT: Dictionary = {"FOOLS_BONES": Vector3(-6.2, 0, 2.6), "CRACKED_ROOF": Vector3(-6.6, 0, 2.0),
	"HOLLOW": Vector3(-5.0, 0, 2.2), "STRAY": Vector3(5.5, 0, 2.2), "JEWELED_LOCK": Vector3(5.6, 0, 2.2),
	"VAT": Vector3(5.6, 0, 2.0), "OATH_STONE": Vector3(6.3, 0, 2.6), "LOUPE_CABINET": Vector3(5.6, 0, 2.2)}
## The phone's pieces, a share of their desk size where they stand beside the cards.
const PHONE_SCALE: Dictionary = {"FOOLS_BONES": 0.68, "CRACKED_ROOF": 0.62, "STRAY": 0.9, "JEWELED_LOCK": 0.8,
	"HOLLOW": 0.8, "VAT": 0.7, "OATH_STONE": 0.75, "LOUPE_CABINET": 0.85}

## Fool's Bones: the mark each face wears, by the face's index (0-5): white, what it pays (in
## ink); black, what it takes (red on coal). The one place this mapping lives.
const BONES_MARKS: Dictionary = {
	"good": ["split_stone", "ore", "carat", "gilded_die", "heart_plus", "void_gem"],
	"bad": ["dissolving_rock", "coin_fall", "fall", "drop_die", "nicked_heart", "negative_gem"]}
## The Cracked Roof's die: a whole face shows a pick, a cracked one a crack, the crown its crown.
const ROOF_MARKS: Dictionary = {"whole": "pick", "cracked": "crack", "crown": "crown"}

const BONE := Color("efe6d2")
const COAL_FACE := Color("17141e")
const GOLD_FACE := Color("f2c14e")
const BAD_INK := Color("ff4d5e")
const GOLD_INK := Color("6e3f00")
const INK := Color("0a0d18")
const GOLD := Color("ffc94a")

## The stage's burst-maker (BattleFx), for the moments; set by the stage when it builds the piece.
var fx: Node3D = null
var _tone: Color = Color.WHITE
var _state: Dictionary = {}
## Lights that pulse slowly (a breathing geode, an idol's eye): {light, energy, speed, depth, phase}.
var _pulses: Array = []
## Lights that go round a ring: {light, centre, radius, speed, height, energy}.
var _orbits: Array = []
## The piece's moving parts, by name.
var _parts: Dictionary = {}
## A moment running: a second one waits for it rather than fighting it for the same parts.
var _busy: bool = false

static func has_piece(key: String) -> bool:
	return PIECES.has(key)

static func piece_width(key: String) -> float:
	## Half its width in room units, for walking round it.
	return float(PIECE_HALF.get(key, 1.0)) * float(PIECE_SCALE.get(key, 1.0)) * (float(PHONE_SCALE.get(key, 1.0)) if DeepUi.phone else 1.0)

static func stand_at(key: String) -> Vector3:
	## Where it stands, from the room's arena: on the phone, a piece too tall for the gap
	## between the room's line and its cards stands left of the cards.
	var at: Vector3 = PIECE_AT.get(key, Vector3(0, 0, -0.6))
	if DeepUi.phone:
		at += PHONE_SPOT.get(key, Vector3.ZERO)
	return at

func build_piece(key: String, seed_value: int, tone: Color, ground: Callable = Callable(), info: Dictionary = {}) -> void:
	## `ground(x, z)` is the floor's height at a point of the room. Set `position` first: each
	## part stands its own feet on the floor under it.
	card = key
	_rng.seed = seed_value
	_ground = ground
	_tone = tone
	_scale = float(PIECE_SCALE.get(key, 1.0)) * (float(PHONE_SCALE.get(key, 1.0)) if DeepUi.phone else 1.0)
	body = Node3D.new()
	body.scale = Vector3.ONE * _scale
	add_child(body)
	match key:
		"FOOLS_BONES": _build_bones()
		"CRACKED_ROOF": _build_roof()
		"ACID_BATH": _build_acid()
		"CRUCIBLE": _build_crucible()
		"GEODE": _build_geode()
		"SHRINE": _build_shrine()
		"IDOL": _build_idol()
		"ECHO_CHAMBER": _build_echo()
		"COLLECTOR": _build_collector()
		"LOUPE_CABINET": _build_kit()
		"TUMBLER": _build_tumbler()
		"VAT": _build_vat()
		"HOLLOW": _build_hollow()
		"STRAY": _build_stray()
		"JEWELED_LOCK": _build_lock()
		"OATH_STONE": _build_oath()
		"DELVER_UP": _build_delver()
	_commit(body)
	set_state(info)

func set_state(info: Dictionary) -> void:
	## The room as it stands: see the top of the file for what each piece reads.
	var was: Dictionary = _state
	_state = _state.duplicate()
	_state.merge(info, true)
	match card:
		"FOOLS_BONES": _bones_state(was)
		"CRACKED_ROOF": _roof_state(was)
		"STRAY": _stray_state(was)
		"JEWELED_LOCK": _lock_state(was)
		"OATH_STONE": _oath_state(was)
		"DELVER_UP": _delver_state(was)
		"VAT": _vat_state(was)
		"SHRINE": _shrine_state(was)

func _process(delta: float) -> void:
	super._process(delta)
	for entry in _pulses:
		var light: Light3D = entry.light
		var wave: float = 0.5 + 0.5 * sin(_clock * float(entry.speed) + float(entry.get("phase", 0.0)))
		light.light_energy = float(entry.energy) * (1.0 - float(entry.depth) + float(entry.depth) * 2.0 * wave * wave)
	for entry in _orbits:
		var light: OmniLight3D = entry.light
		var angle: float = _clock * float(entry.speed)
		light.position = Vector3(entry.centre) + Vector3(cos(angle), 0.0, sin(angle)) * float(entry.radius)
		light.light_energy = float(entry.energy) * (0.55 + 0.45 * pow(0.5 + 0.5 * sin(angle * 3.0), 3.0))

# --- materials -------------------------------------------------------------------------------------

## A surface lit from inside in its own vertex colors, many colors to one draw: the glow of a
## rune, a pile of found stones, a crystal. `glow` takes it from a lit surface (0) to a lamp.
const GLOW_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform float glow = 1.0;
uniform float rough = 0.45;
uniform vec4 tint : source_color = vec4(1.0);
vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void fragment() {
	vec3 c = to_linear(COLOR.rgb) * tint.rgb;
	ALBEDO = c;
	EMISSION = c * glow;
	ROUGHNESS = rough;
}
"""
static var _glow_shader: Shader = null

static func glow_material(glow: float, rough: float = 0.45) -> ShaderMaterial:
	if _glow_shader == null:
		_glow_shader = Shader.new()
		_glow_shader.code = GLOW_SHADER
	var m := ShaderMaterial.new()
	m.shader = _glow_shader
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("rough", rough)
	return m

func _material(key: String) -> Material:
	match key:
		"glow":
			return glow_material(1.8, 0.4)
		"tinted":
			## Lit from inside in a color set later (the Vat's molten, a delver's charm).
			return glow_material(1.6, 0.3)
		"ember":
			return glow_material(0.9, 0.5)
		"crystal":
			return glow_material(0.55, 0.2)
		"dim":
			## Carved and dark until something lights it: a vow not sworn, a rune asleep.
			return glow_material(0.12, 0.8)
		"void":
			var hole := StandardMaterial3D.new()
			hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			hole.albedo_color = Color("040309")
			return hole
		"paper", "bone", "velvet":
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.roughness = 1.0 if key != "velvet" else 0.85
			return m
	return super._material(key)

# --- a die whose faces wear marks ------------------------------------------------------------------

## The marks the faced dice can wear, cut once into one sheet: each face's quad points into it.
const MARK_GLYPHS: Array = ["split_stone", "ore", "carat", "gilded_die", "heart_plus", "void_gem",
	"dissolving_rock", "coin_fall", "fall", "drop_die", "nicked_heart", "negative_gem", "pick", "crack", "crown"]
const MARK_CELL: int = 128
const MARK_COLUMNS: int = 4
static var _mark_sheet: ImageTexture = null

static func mark_sheet() -> ImageTexture:
	if _mark_sheet != null:
		return _mark_sheet
	var rows: int = ceili(float(MARK_GLYPHS.size()) / float(MARK_COLUMNS))
	var sheet := Image.create(MARK_CELL * MARK_COLUMNS, MARK_CELL * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(1, 1, 1, 0))
	for index in range(MARK_GLYPHS.size()):
		var glyph: String = MARK_GLYPHS[index]
		var cell: Image = _crack_image() if glyph == "crack" else GemIcons.texture(glyph, MARK_CELL).get_image()
		cell = cell.duplicate()
		cell.clear_mipmaps()
		if cell.get_format() != Image.FORMAT_RGBA8:
			cell.convert(Image.FORMAT_RGBA8)
		if cell.get_width() != MARK_CELL:
			cell.resize(MARK_CELL, MARK_CELL, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(cell, Rect2i(0, 0, MARK_CELL, MARK_CELL), Vector2i((index % MARK_COLUMNS) * MARK_CELL, (index / MARK_COLUMNS) * MARK_CELL))
	sheet.generate_mipmaps()
	_mark_sheet = ImageTexture.create_from_image(sheet)
	return _mark_sheet

static func _crack_image() -> Image:
	## A split across a face: a jagged run from edge to edge with two forks off it, cut thick.
	var image := Image.create(MARK_CELL, MARK_CELL, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	var runs: Array = [
		[Vector2(0.1, 0.18), Vector2(0.3, 0.34), Vector2(0.26, 0.47), Vector2(0.48, 0.55), Vector2(0.44, 0.68), Vector2(0.66, 0.76), Vector2(0.9, 0.86)],
		[Vector2(0.48, 0.55), Vector2(0.64, 0.46), Vector2(0.8, 0.5)],
		[Vector2(0.44, 0.68), Vector2(0.32, 0.82), Vector2(0.34, 0.92)]]
	var widths: Array = [0.085, 0.05, 0.045]
	for r in range(runs.size()):
		var run: Array = runs[r]
		for k in range(run.size() - 1):
			var a: Vector2 = run[k] * float(MARK_CELL)
			var b: Vector2 = run[k + 1] * float(MARK_CELL)
			var steps: int = ceili(a.distance_to(b))
			for s in range(steps + 1):
				var p: Vector2 = a.lerp(b, float(s) / float(maxi(1, steps)))
				## Thinner toward the run's far end, the way a crack dies out.
				var w: float = float(widths[r]) * float(MARK_CELL) * (1.0 - 0.45 * float(k) / float(run.size()))
				image.fill_rect(Rect2i(int(p.x - w * 0.5), int(p.y - w * 0.5), maxi(2, int(w)), maxi(2, int(w))), Color(1, 1, 1, 1))
	return image

static var _marks_material: StandardMaterial3D = null

static func marks_material() -> StandardMaterial3D:
	if _marks_material == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_texture = mark_sheet()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_marks_material = m
	return _marks_material

func _faced_die(at: Vector3, edge: float) -> Node3D:
	## A six-sided die as every die in the game is drawn (dice_style.gd: flat tones, an even ink
	## edge), its faces wearing marks instead of numerals: the body, its edge and its marks, three
	## draws. `at` and `edge` in the body's units; the faces are dressed by `_dress_die`.
	var node := Node3D.new()
	node.position = at
	node.scale = Vector3.ONE * edge / 1.1547
	var mesh: ArrayMesh = DiceStyle.solid_mesh("D6", PackedColorArray())
	var shell := MeshInstance3D.new()
	shell.mesh = mesh
	var ink := DiceStyle.edge_material()
	ink.set_shader_parameter("width", 0.0024)
	shell.material_override = ink
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(shell)
	var solid := MeshInstance3D.new()
	solid.name = "Solid"
	solid.mesh = mesh
	node.add_child(solid)
	var marks := MeshInstance3D.new()
	marks.name = "Marks"
	marks.material_override = marks_material()
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(marks)
	body.add_child(node)
	return node

func _dress_die(node: Node3D, faces: Array) -> void:
	## `faces`: six {glyph, tone (the face), ink (the mark)}, by the solid's frame order.
	var built: Dictionary = DiceGeometry.solid("D6")
	var frames: Array = built.frames
	var colors := PackedColorArray()
	var kinds: Array = []
	for index in range(frames.size()):
		var face: Dictionary = faces[index] if index < faces.size() else {}
		colors.append(face.get("tone", BONE))
		kinds.append({"kind": "plain" if Color(face.get("tone", BONE)) == BONE else "etched_%s" % Color(face.get("tone", BONE)).to_html(false)})
	for _i in range(frames.size(), built.faces.size()):
		colors.append(BONE.darkened(0.2))
	var solid: MeshInstance3D = node.get_node("Solid")
	var paint: ShaderMaterial = DiceStyle.faces_material("D6", colors, DiceStyle.groups_of(kinds, built.faces.size(), frames.size(), false), DiceStyle.shader_planes("D6"))
	solid.material_override = paint
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = ceili(float(MARK_GLYPHS.size()) / float(MARK_COLUMNS))
	var half: float = 0.4
	for index in range(frames.size()):
		var face: Dictionary = faces[index] if index < faces.size() else {}
		var cell: int = MARK_GLYPHS.find(str(face.get("glyph", "")))
		if cell < 0:
			continue
		var frame: Dictionary = frames[index]
		var normal: Vector3 = frame.normal
		var up: Vector3 = frame.up
		var right: Vector3 = up.cross(normal)
		var middle: Vector3 = DiceStyle.face_middle(frame) + normal * 0.004
		var u0: float = float(cell % MARK_COLUMNS) / float(MARK_COLUMNS)
		var v0: float = float(cell / MARK_COLUMNS) / float(rows)
		var du: float = 1.0 / float(MARK_COLUMNS)
		var dv: float = 1.0 / float(rows)
		var ink: Color = face.get("ink", INK)
		var corners: Array = [middle + (- right + up) * half, middle + (right + up) * half, middle + (right - up) * half, middle + (- right - up) * half]
		var uvs: Array = [Vector2(u0, v0), Vector2(u0 + du, v0), Vector2(u0 + du, v0 + dv), Vector2(u0, v0 + dv)]
		for k in [0, 1, 2, 0, 2, 3]:
			surface.set_normal(normal)
			surface.set_color(ink)
			surface.set_uv(uvs[k])
			surface.add_vertex(corners[k])
	var marks: MeshInstance3D = node.get_node("Marks")
	marks.mesh = surface.commit()

static func face_basis(face: int, toward: Vector3) -> Basis:
	## The turn that shows `face` of a d6 along `toward` (the body's space), its mark upright.
	var frame: Dictionary = DiceGeometry.solid("D6").frames[face]
	var n: Vector3 = Vector3(frame.normal).normalized()
	var u: Vector3 = (Vector3(frame.up) - n * Vector3(frame.up).dot(n)).normalized()
	var local := Basis(u.cross(n), u, n)
	var want_n: Vector3 = toward.normalized()
	var want_u: Vector3 = (Vector3.UP - want_n * Vector3.UP.dot(want_n))
	want_u = want_u.normalized() if want_u.length() > 0.01 else Vector3.FORWARD
	var want := Basis(want_u.cross(want_n), want_u, want_n)
	return (want * local.transposed()).orthonormalized()

static func die_floor(turn: Basis) -> float:
	## How far under its middle a turned die reaches, for a unit-cornered d6 (its corners a unit
	## out), rounded a little in as the game's dice are.
	return 0.5774 * (absf(turn.x.y) + absf(turn.y.y) + absf(turn.z.y)) * 0.97

func _fx() -> Node3D:
	return fx if fx != null and is_instance_valid(fx) and fx.is_inside_tree() else null

func _at(point: Vector3) -> Vector3:
	## A point of the body, where it is in the world (for a burst).
	return body.global_transform * point if body.is_inside_tree() else point

func _live() -> bool:
	## Whether a moment can be played out (in the tree, not headless): else it jumps to its end.
	return is_inside_tree() and DisplayServer.get_name() != "headless"

func _finish(done: Callable) -> void:
	_busy = false
	if done.is_valid():
		done.call()

# --- Fool's Bones ----------------------------------------------------------------------------------

## How tall the bone die stands (an edge, metres at life size: as tall as a delver).
const BONES_EDGE: float = 1.85
## How far the shown face is tipped up from facing the party straight on, and turned aside.
const BONES_SHOW_TILT: float = 0.6
const BONES_SHOW_YAW: float = -0.2

func _build_bones() -> void:
	## A low slab of rock with a hollow worn in its top where the die comes down, its rim scored
	## with old tallies in five-bar gates (fresh ones, this run's throws, cut pale on its front),
	## the bones of old dice about its foot, and the die itself, as tall as a delver.
	var at := Transform3D()
	var rock := Color("6d655c")
	_frustum("stone", at, 9, 1.55, 1.38, 0.36, rock, 0.15, true, false, rock.lightened(0.12))
	_frustum("stone", at * Transform3D(Basis(), Vector3(0, 0.36, 0)), 9, 1.0, 0.85, 0.02, rock.darkened(0.25), 0.15, true, false, rock.darkened(0.3))
	## Old tallies on the top, worn dark: gates of four and a stroke across.
	for gate in range(7):
		var angle: float = -PI * 0.5 + (float(gate) - 3.0) * 0.42 + PI
		var spot := Vector3(cos(angle) * 1.2, 0.365, sin(angle) * 1.05)
		var gate_at := at * Transform3D(Basis(Vector3.UP, - angle + PI * 0.5), spot)
		for k in range(4):
			_box("stone", gate_at, Vector3(-0.09 + 0.06 * float(k), 0.0, 0.0), Vector3(0.018, 0.012, 0.2), rock.darkened(0.45))
		_box("stone", gate_at * Transform3D(Basis(Vector3.UP, 0.9), Vector3.ZERO), Vector3.ZERO, Vector3(0.018, 0.014, 0.3), rock.darkened(0.45))
	## The bones of old throwers' dice about its foot.
	for index in range(7):
		var angle: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(1.75, 2.3)
		_lump("bone", at, Vector3(cos(angle) * r, 0.06, sin(angle) * r * 0.8), _rng.randf_range(0.08, 0.14), BONE.darkened(_rng.randf_range(0.05, 0.25)), Vector3(1.4, 0.55, 0.9))
	_box("bone", at * Transform3D(Basis(Vector3.UP, 0.6), Vector3(1.9, 0.09, 0.9)), Vector3.ZERO, Vector3(0.18, 0.18, 0.18), BONE.darkened(0.15), 0.02)
	_box("bone", at * Transform3D(Basis(Vector3.UP, -0.3) * Basis(Vector3.BACK, 0.4), Vector3(-2.0, 0.1, 0.5)), Vector3.ZERO, Vector3(0.16, 0.16, 0.16), BONE.darkened(0.2), 0.02)
	var die: Node3D = _faced_die(Vector3(0, 1.5, 0), BONES_EDGE)
	_parts.die = die
	var scratches := Node3D.new()
	body.add_child(scratches)
	_parts.scratches = scratches
	var glow := OmniLight3D.new()
	glow.light_color = Color("fff1d8")
	glow.light_energy = 0.0
	glow.omni_range = 4.5
	glow.shadow_enabled = false
	add_child(glow)
	_parts.flare_light = glow
	_work_light(_tone, Vector3(0, 1.3, 0), 0.15, 3.0)
	_rest_bones(-1)

func _bones_faces() -> Array:
	var spent: Array = (_state.get("spent", []) as Array).map(func(v: Variant) -> int: return int(v))
	var out: Array = []
	for index in range(6):
		if spent.has(index):
			out.append({"glyph": BONES_MARKS.bad[index], "tone": COAL_FACE, "ink": BAD_INK})
		else:
			out.append({"glyph": BONES_MARKS.good[index], "tone": BONE, "ink": INK})
	return out

func _bones_state(was: Dictionary) -> void:
	_dress_die(_parts.die, _bones_faces())
	var throws: int = int(_state.get("throws", 0))
	if throws != int(was.get("throws", -1)):
		_scratch(throws, throws > int(was.get("throws", 0)) and was.has("throws") and _live())
	if not _busy and int(_state.get("face", -1)) != int(was.get("face", -1)):
		_rest_bones(int(_state.get("face", -1)))

func _scratch(count: int, fresh: bool) -> void:
	## This run's throws, cut pale into the slab's front in gates of five: a new one scored in a
	## puff of grit.
	var holder: Node3D = _parts.scratches
	for child in holder.get_children():
		child.queue_free()
	if count <= 0:
		return
	var rock := Color("6d655c")
	for index in range(count):
		var gate: int = index / 5
		var k: int = index % 5
		var x: float = -0.55 + 0.42 * float(gate) + 0.075 * float(k)
		var lean: float = 0.0 if k < 4 else 1.05
		var mark := Transform3D(Basis(Vector3.BACK, lean), Vector3(x if k < 4 else -0.55 + 0.42 * float(gate) + 0.11, 0.19, 1.43 + 0.02))
		_box("bone", mark, Vector3.ZERO, Vector3(0.026, 0.22 if k < 4 else 0.34, 0.02), Color("f3ead6"))
	_commit(holder)
	if fresh and _fx() != null:
		var x: float = -0.55 + 0.42 * float((count - 1) / 5) + 0.075 * float((count - 1) % 5)
		_fx().puff(_at(Vector3(x, 0.2, 1.5)), rock.lightened(0.3), 6, 0.25, 0.6, 0.3)

func _bones_rest_turn(face: int) -> Basis:
	if face < 0:
		## Not thrown yet: stood square on its slab, turned so two of its faces and its top show.
		return Basis(Vector3.UP, 0.62)
	var toward := Vector3(sin(BONES_SHOW_YAW) * cos(BONES_SHOW_TILT), sin(BONES_SHOW_TILT), cos(BONES_SHOW_YAW) * cos(BONES_SHOW_TILT))
	return face_basis(face, toward)

func _bones_rest_at(turn: Basis) -> Vector3:
	var reach: float = die_floor(turn) * BONES_EDGE / 1.1547
	return Vector3(0, 0.36 + reach - 0.04, 0.0)

func _rest_bones(face: int) -> void:
	var die: Node3D = _parts.die
	var turn: Basis = _bones_rest_turn(face)
	die.basis = turn.scaled(Vector3.ONE * BONES_EDGE / 1.1547)
	die.position = _bones_rest_at(turn)

func throw_to(face: int, black: Variant = false, done: Callable = Callable()) -> void:
	## Fool's Bones: (face, black, done). The Cracked Roof: (face, done).
	if black is Callable:
		done = black
		black = false
	match card:
		"FOOLS_BONES": _throw_bones(face, bool(black), done)
		"CRACKED_ROOF": _rattle_roof(face, done)
		_:
			if done.is_valid():
				done.call()

func _throw_bones(face: int, black: bool, done: Callable) -> void:
	var die: Node3D = _parts.die
	var size: float = BONES_EDGE / 1.1547
	var end_turn: Basis = _bones_rest_turn(face)
	var end_at: Vector3 = _bones_rest_at(end_turn)
	_state.face = face
	if not _live():
		_rest_bones(face)
		_bones_after(face, black, false)
		_finish(done)
		return
	_busy = true
	DeepAudio.play("bones_throw")
	var start_at: Vector3 = die.position
	var start_q: Quaternion = die.basis.orthonormalized().get_rotation_quaternion()
	var end_q: Quaternion = end_turn.get_rotation_quaternion()
	## It tumbles end over end toward the party, a little across: two turns and some.
	var axis: Vector3 = Vector3(1.0, 0.0, _rng.randf_range(-0.35, 0.35)).normalized()
	var spin: float = TAU * 2.0 + _rng.randf_range(-0.4, 0.4)
	var lift: float = 1.45
	var heave: float = 0.3
	var flight: float = 0.62
	if _fx() != null:
		_fx().puff(_at(Vector3(0, 0.4, 0.6)), Color("8a7a66"), 10, 0.6, 0.8, 0.5)
	var tween := create_tween()
	## Heaved: up off the slab, already turning over.
	tween.tween_method(func(t: float) -> void:
		var e: float = 1.0 - pow(1.0 - t, 2.0)
		die.position = start_at.lerp(start_at + Vector3(0, lift, 0.25), e)
		var q: Quaternion = start_q.slerp(end_q * Quaternion(axis, spin), e * 0.25)
		die.basis = Basis(q).scaled(Vector3.ONE * size), 0.0, 1.0, heave)
	## Over the top and down, tumbling, to land on the face.
	var high: Vector3 = start_at + Vector3(0, lift, 0.25)
	var from_q: Quaternion = start_q.slerp(end_q * Quaternion(axis, spin), 0.25)
	tween.tween_method(func(t: float) -> void:
		var arc: float = sin(t * PI * 0.5)
		var drop: float = t * t
		die.position = Vector3(lerpf(high.x, end_at.x, t), lerpf(high.y + 0.35 * arc, end_at.y, drop), lerpf(high.z, end_at.z, t))
		var unwind: float = spin * (1.0 - (1.0 - pow(1.0 - t, 1.6)))
		var q: Quaternion = from_q.slerp(end_q * Quaternion(axis, unwind), clampf(t * 3.0, 0.0, 1.0))
		if t >= 0.34:
			q = end_q * Quaternion(axis, unwind)
		die.basis = Basis(q).scaled(Vector3.ONE * size), 0.0, 1.0, flight)
	## The thud: dust off the slab, grit off the roof, and one small hop before it is still.
	tween.tween_callback(func() -> void:
		_land_bones())
	tween.tween_method(func(t: float) -> void:
		var hop: float = sin(t * PI) * 0.16 * (1.0 - t * 0.3)
		die.position = end_at + Vector3(0, hop, 0)
		var wobble: float = sin(t * PI * 2.0) * 0.06 * (1.0 - t)
		die.basis = (end_turn * Basis(Vector3.RIGHT, wobble)).scaled(Vector3.ONE * size), 0.0, 1.0, 0.28)
	tween.tween_callback(func() -> void:
		die.basis = end_turn.scaled(Vector3.ONE * size)
		die.position = end_at
		_bones_after(face, black, true))
	tween.tween_interval(1.15 if not black else 0.9)
	tween.tween_callback(_finish.bind(done))

func _land_bones() -> void:
	var f: Node3D = _fx()
	if f == null:
		return
	var foot: Vector3 = _at(Vector3(0, 0.4, 0))
	f.puff(foot + Vector3(0, 0.1, 0.8), Color("8a7a66"), 22, 1.2, 1.3, 0.5)
	f.puff(foot + Vector3(-1.1, 0.0, 0.3), Color("8a7a66"), 10, 0.9, 1.1, 0.3)
	f.puff(foot + Vector3(1.1, 0.0, 0.3), Color("8a7a66"), 10, 0.9, 1.1, 0.3)
	f.ring_wave(foot - Vector3(0, 0.3, 0), Color("c9b48a"), 3.4, 0.5, 0.3)
	f.dust_fall(50, 4.0)
	DeepAudio.thud()

func _bones_after(face: int, black: bool, animate: bool) -> void:
	## What the face does once it is up: a white one flares gold and pays, then goes coal black;
	## a black one spreads its ink.
	var die: Node3D = _parts.die
	var face_at: Vector3 = die.transform * (Vector3(DiceGeometry.solid("D6").frames[face].normal) * 0.62)
	var light: OmniLight3D = _parts.flare_light
	light.position = _scaled(face_at) + Vector3(0, 0.2, 0.9)
	if black:
		if animate:
			DeepAudio.play("bones_black")
			var f: Node3D = _fx()
			if f != null:
				f.puff(_at(face_at), INK, 16, 0.9, 1.4, 0.2)
				f.puff(_at(face_at) + Vector3(0, -0.4, 0.4), Color("2a0d16"), 10, 0.7, 1.6, 0.05)
				f.sparks(_at(face_at), BAD_INK, 18, 2.5, 0.7, 0.05)
			light.light_color = BAD_INK
			var t := create_tween()
			t.tween_property(light, "light_energy", 3.0, 0.08)
			t.tween_property(light, "light_energy", 0.0, 0.8).set_ease(Tween.EASE_IN)
		return
	if animate:
		DeepAudio.play("bones_white")
		var f: Node3D = _fx()
		if f != null:
			f.glow_burst(_at(face_at), GOLD, 3.4, 0.6)
			f.flash(_at(face_at) + Vector3(0, 0, 0.6), GOLD, 7.0, 7.0, 0.7, 1.6)
			f.sparks(_at(face_at), Color("ffe08a"), 30, 4.0, 0.7, 0.06)
			f.stars(_at(face_at) + Vector3(0, 0.3, 0.3), GOLD, 1.2, 0.7)
			f.rise(_at(face_at) - Vector3(0, 0.4, 0), GOLD, 30, 0.7, 1.4)
		light.light_color = GOLD
		var t := create_tween()
		t.tween_property(light, "light_energy", 4.0, 0.1)
		t.tween_property(light, "light_energy", 0.0, 1.0).set_ease(Tween.EASE_IN)
		## Paid: the face goes black under the gold, a beat later.
		t.parallel().tween_callback(func() -> void:
			_pay_face(face, true)).set_delay(0.55)
	else:
		_pay_face(face, false)

func _pay_face(face: int, animate: bool) -> void:
	var spent: Array = (_state.get("spent", []) as Array).duplicate()
	if not spent.has(face):
		spent.append(face)
	_state.spent = spent
	_dress_die(_parts.die, _bones_faces())
	if animate and _fx() != null:
		var die: Node3D = _parts.die
		var face_at: Vector3 = die.transform * (Vector3(DiceGeometry.solid("D6").frames[face].normal) * 0.62)
		_fx().puff(_at(face_at), INK, 10, 0.6, 0.9, 0.1)

# --- Under the Cracked Roof -----------------------------------------------------------------------

const ROOF_DIE: float = 0.95
const ROOF_HEAP: float = 0.55
## The posts' height, the beam's, and how far each crack lets the beam down onto its die.
const ROOF_POST: float = 2.55
const ROOF_SAG: float = 0.035
const PILE_TONES: Array = [Color("e0463c"), Color("3d7bff"), Color("2fbf71"), Color("ffc94a"), Color("b46bff"), Color("f2f2f2")]

func _build_roof() -> void:
	## Two posts and a beam broken in the middle, its halves sagging onto the die wedged in the
	## break, the die on a heap of rubble, rock already down round its foot, and the pile of
	## what has been dug out in front of it. The halves, the die and the pile move; the rest
	## is one mesh a material.
	var at := Transform3D()
	for side in [-1.0, 1.0]:
		_box("wood", at, Vector3(side * 2.2, ROOF_POST * 0.5, 0), Vector3(0.34, ROOF_POST, 0.34), WOOD.darkened(0.1), 0.02)
		## A cap block on each post and a wedge of rock it holds up.
		_box("wood", at, Vector3(side * 2.2, ROOF_POST + 0.06, 0), Vector3(0.5, 0.12, 0.46), WOOD_LIGHT.darkened(0.1), 0.01)
		## Rubble and grit about each post's foot.
		for index in range(3):
			_lump("stone", at, Vector3(side * (2.2 + _rng.randf_range(-0.5, 0.5)), 0.1, _rng.randf_range(-0.3, 0.6)), _rng.randf_range(0.12, 0.22), Color("6d655c"), Vector3(1.2, 0.6, 1.0))
	## The heap the die stands on, and rubble already down round it.
	for index in range(7):
		var angle: float = TAU * float(index) / 7.0
		_lump("stone", at, Vector3(cos(angle) * 0.42, ROOF_HEAP * 0.5, sin(angle) * 0.36), 0.34, Color("6d655c"), Vector3(1.0, 0.9, 1.0))
	_lump("stone", at, Vector3(0, ROOF_HEAP * 0.6, 0), 0.42, Color("625a52"), Vector3(1.1, 0.8, 1.1))
	for index in range(9):
		var angle: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(0.9, 1.9)
		_lump("stone", at, Vector3(cos(angle) * r, 0.1, sin(angle) * r * 0.5 - 0.2), _rng.randf_range(0.12, 0.24), Color("6d655c"), Vector3(1.2, 0.6, 1.0))
	_commit(body)
	## The halves of the beam, each hinged on its post's cap so it can sag and fall.
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(side * 2.2, ROOF_POST + 0.12, 0)
		body.add_child(hinge)
		_parts["half_%d" % int(side)] = hinge
		var length: float = 2.35
		var beam := Transform3D(Basis(), Vector3(- side * length * 0.5, -0.15, 0))
		_box("wood", beam, Vector3(side * 0.12, 0, 0), Vector3(length - 0.24, 0.3, 0.38), WOOD.lightened(0.1), 0.02)
		## Its broken end: splinters pushed out ragged where it snapped.
		for k in range(5):
			var y: float = -0.12 + 0.06 * float(k)
			var reach: float = _rng.randf_range(0.12, 0.34)
			_box("wood", beam, Vector3(- side * (length * 0.5 - 0.12 - reach * 0.5) , y, _rng.randf_range(-0.12, 0.12)), Vector3(reach + 0.2, 0.05, 0.07), WOOD_LIGHT.lightened(0.05), 0.012)
		## What it carries: a slab of the roof's rock on its top.
		_lump("stone", beam, Vector3(side * 0.35, 0.32, -0.05), 0.3, Color("6d655c"), Vector3(1.6, 0.6, 1.0))
		_commit(hinge)
	var die: Node3D = _faced_die(Vector3(0, ROOF_HEAP + ROOF_DIE * 0.5 + 0.06, 0.0), ROOF_DIE)
	_parts.die = die
	var pile := Node3D.new()
	pile.position = Vector3(0.0, 0.0, 1.15)
	body.add_child(pile)
	_parts.pile = pile
	## Grit sifting out of the break now and then.
	var grit: GPUParticles3D = BattleFx.haze("drip", Color("b9a88a"), 1.0)
	if grit != null:
		grit.position = Vector3(0, ROOF_POST - 0.2, 0) * _scale
		add_child(grit)
	_work_light(_tone, Vector3(0, 1.3, 0.3), 0.15, 3.2)
	var glow := OmniLight3D.new()
	glow.light_color = GOLD
	glow.light_energy = 0.0
	glow.omni_range = 4.0
	glow.shadow_enabled = false
	glow.position = Vector3(0, ROOF_HEAP + ROOF_DIE, 0.9) * _scale
	add_child(glow)
	_parts.flare_light = glow
	_roof_beams(0.0)
	_turn_roof_die(-1)

func _roof_faces() -> Array:
	var cracked: Array = (_state.get("cracked", []) as Array).map(func(v: Variant) -> int: return int(v))
	var crown: int = int(_state.get("crown", -1))
	var out: Array = []
	for index in range(6):
		if index == crown:
			out.append({"glyph": ROOF_MARKS.crown, "tone": GOLD_FACE, "ink": GOLD_INK})
		elif cracked.has(index):
			out.append({"glyph": ROOF_MARKS.cracked, "tone": COAL_FACE, "ink": BAD_INK})
		else:
			out.append({"glyph": ROOF_MARKS.whole, "tone": BONE, "ink": INK})
	return out

func _roof_beams(extra: float) -> void:
	## The halves sag onto the die: lower with every crack, `extra` on top for a rattle.
	var cracks: int = (_state.get("cracked", []) as Array).size()
	var meet: float = ROOF_HEAP + ROOF_DIE + 0.1 - ROOF_SAG * float(cracks) - extra
	for side in [-1, 1]:
		var hinge: Node3D = _parts["half_%d" % side]
		var drop: float = atan2(hinge.position.y - meet - 0.15, 2.2)
		hinge.rotation = Vector3(0, 0, float(side) * drop)

func _turn_roof_die(face: int) -> void:
	var die: Node3D = _parts.die
	var turn: Basis
	if face < 0:
		turn = Basis(Vector3.UP, 0.6) * Basis(Vector3.BACK, -0.05)
	else:
		## Shown to the party, a little turned, held where it stuck in the break.
		turn = face_basis(face, Vector3(sin(-0.25), 0.18, cos(-0.25)))
	die.basis = turn.scaled(Vector3.ONE * ROOF_DIE / 1.1547)

func _roof_state(was: Dictionary) -> void:
	_dress_die(_parts.die, _roof_faces())
	if not _busy and not bool(_state.get("fallen", false)):
		_roof_beams(0.0)
		if int(_state.get("face", -1)) != int(was.get("face", -1)):
			_turn_roof_die(int(_state.get("face", -1)))
	_lay_pile(int(_state.get("pile", 0)), was.has("pile") and _live())
	if bool(_state.get("fallen", false)) and not _busy:
		_bury_pile()
	if bool(_state.get("fallen", false)) and not bool(was.get("fallen", false)) and not _busy:
		_fallen_roof()

func _lay_pile(count: int, grow: bool) -> void:
	## The stones dug out so far, in a heap in front of the die, one mesh: a new one drops on
	## with a glint, on its own until it lands.
	var pile: Node3D = _parts.pile
	if count == int(_parts.get("pile_count", 0)):
		return
	_parts.pile_count = count
	for child in pile.get_children():
		child.queue_free()
	var settled: int = count - 1 if grow and count > 0 else count
	if settled > 0:
		var heap := MeshInstance3D.new()
		heap.mesh = _pile_mesh(0, settled)
		heap.material_override = _shared_glow("pile", 0.6)
		pile.add_child(heap)
	if settled == count:
		return
	var dropped := MeshInstance3D.new()
	dropped.mesh = _pile_mesh(count - 1, count)
	dropped.material_override = _shared_glow("pile", 0.6)
	pile.add_child(dropped)
	var tone: Color = PILE_TONES[(count - 1) % PILE_TONES.size()]
	dropped.position = Vector3(0, 1.2, 0.2)
	var t := dropped.create_tween()
	t.tween_property(dropped, "position", Vector3.ZERO, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		if _fx() != null and is_instance_valid(dropped):
			_fx().sparks(dropped.global_position + _pile_spot(count - 1) * _scale + Vector3(0, 0.2, 0), tone.lightened(0.4), 10, 2.0, 0.4, 0.04))

static func _pile_spot(index: int) -> Vector3:
	var ring: int = index / 6
	return Vector3(-0.55 + 0.22 * float(index % 6) + 0.11 * float(ring), 0.04 + 0.12 * float(ring), 0.08 * float(index % 2) - 0.08 * float(ring))

func _pile_mesh(from: int, to: int) -> ArrayMesh:
	## Stones `from` to `to` of the pile, each its own color and lean, in one mesh.
	var surface := Lowpoly.begin()
	for index in range(from, to):
		var rng := RandomNumberGenerator.new()
		rng.seed = 911 + index * 37
		var part: ArrayMesh = Lowpoly.crystal(rng, PILE_TONES[index % PILE_TONES.size()], 0.14, 0.5)
		var turn := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))), _pile_spot(index))
		var arrays: Array = part.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for k in range(points.size()):
			surface.set_normal(turn.basis * normals[k])
			surface.set_color(colors[k])
			surface.add_vertex(turn * points[k])
	return surface.commit()

var _glows: Dictionary = {}

func _shared_glow(key: String, glow: float) -> ShaderMaterial:
	if not _glows.has(key):
		_glows[key] = glow_material(glow, 0.25)
	return _glows[key]

func _rattle_roof(face: int, done: Callable) -> void:
	## The die rattles in the break, the halves jumping on it and grit pouring off, and settles
	## showing `face`.
	_state.face = face
	if not _live() or bool(_state.get("fallen", false)):
		_turn_roof_die(face)
		_finish(done)
		return
	_busy = true
	DeepAudio.play("roof_creak")
	var die: Node3D = _parts.die
	var size: float = ROOF_DIE / 1.1547
	var rest_at: Vector3 = die.position
	var from_q: Quaternion = die.basis.orthonormalized().get_rotation_quaternion()
	_turn_roof_die(face)
	var end_q: Quaternion = die.basis.orthonormalized().get_rotation_quaternion()
	die.basis = Basis(from_q).scaled(Vector3.ONE * size)
	var axis: Vector3 = Vector3(_rng.randf_range(-1, 1), 1.0, _rng.randf_range(-1, 1)).normalized()
	var turns: float = TAU * 1.25
	var f: Node3D = _fx()
	if f != null:
		f.puff(_at(Vector3(0, ROOF_HEAP + ROOF_DIE + 0.1, 0.2)), Color("8a7a66"), 12, 0.5, 1.0, -0.2)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var shake: float = sin(t * 46.0) * (1.0 - t) * 0.06
		die.position = rest_at + Vector3(shake, absf(sin(t * 23.0)) * 0.09 * (1.0 - t), 0)
		var spin: float = turns * (1.0 - pow(1.0 - t, 2.2))
		var q: Quaternion = from_q.slerp(end_q, smoothstep(0.55, 1.0, t)) if t > 0.55 else from_q
		die.basis = (Basis(Quaternion(axis, spin * (1.0 - smoothstep(0.6, 1.0, t)))) * Basis(q)).scaled(Vector3.ONE * size)
		_roof_beams(absf(sin(t * 23.0)) * 0.05 * (1.0 - t)), 0.0, 1.0, 1.0)
	tween.tween_callback(func() -> void:
		die.position = rest_at
		die.basis = Basis(end_q).scaled(Vector3.ONE * size)
		_roof_beams(0.0)
		if _fx() != null:
			_fx().puff(_at(Vector3(0, ROOF_HEAP + 0.1, 0.4)), Color("8a7a66"), 10, 0.6, 1.0, 0.3)
			_fx().dust_fall(24, 3.0))
	tween.tween_interval(0.25)
	tween.tween_callback(_finish.bind(done))

func crack(face: int) -> void:
	## A face of the beam's die cracks: a red split across coal, the beam sags a little lower.
	if card != "CRACKED_ROOF":
		return
	var cracked: Array = (_state.get("cracked", []) as Array).duplicate()
	if not cracked.has(face):
		cracked.append(face)
	_state.cracked = cracked
	_dress_die(_parts.die, _roof_faces())
	if not _live():
		_roof_beams(0.0)
		return
	DeepAudio.play("roof_crack")
	var die: Node3D = _parts.die
	var face_at: Vector3 = die.transform * (Vector3(DiceGeometry.solid("D6").frames[face].normal) * 0.62)
	var f: Node3D = _fx()
	if f != null:
		f.sparks(_at(face_at), BAD_INK, 20, 3.0, 0.5, 0.05)
		f.shards(_at(face_at), COAL_FACE.lightened(0.2), 8, 2.5, 0.08, 0.9)
		f.puff(_at(Vector3(0, ROOF_HEAP + ROOF_DIE + 0.15, 0)), Color("8a7a66"), 10, 0.5, 1.0, -0.1)
	var light: OmniLight3D = _parts.flare_light
	light.light_color = BAD_INK
	var t := create_tween()
	t.tween_property(light, "light_energy", 2.5, 0.06)
	t.tween_property(light, "light_energy", 0.0, 0.6)
	## The halves drop onto it with a jolt.
	t.parallel().tween_method(func(k: float) -> void:
		_roof_beams(sin(k * PI) * 0.06), 0.0, 1.0, 0.3)

func crown() -> void:
	## The crown comes up: a burst of gold off the die.
	if card != "CRACKED_ROOF":
		return
	if not _live():
		return
	DeepAudio.play("crown_chime")
	var die: Node3D = _parts.die
	var at: Vector3 = _at(die.position)
	var f: Node3D = _fx()
	if f != null:
		f.glow_burst(at, GOLD, 2.4, 0.5)
		f.flash(at + Vector3(0, 0.3, 0.8), GOLD, 6.0, 7.0, 0.7, 1.4)
		f.stars(at + Vector3(0, 0.5, 0), GOLD, 1.3, 0.7)
		f.rise(at - Vector3(0, 0.3, 0), GOLD, 30, 0.7, 1.4)
		f.ring_wave(_at(Vector3(0, 0.05, 0.4)), GOLD, 3.0, 0.6, 0.3)
	var light: OmniLight3D = _parts.flare_light
	light.light_color = GOLD
	var t := create_tween()
	t.tween_property(light, "light_energy", 4.0, 0.1)
	t.tween_property(light, "light_energy", 0.0, 1.2).set_ease(Tween.EASE_IN)

func collapse(arg: Variant = null) -> float:
	## Two callers. The room's moment, `collapse(done)`: the Cracked Roof comes down. And the
	## stage, `collapse(fx)`, as the room is left (MineStage._retire asks any business that has a
	## collapse of its own): every piece sinks into the floor in its dust, as a card's furniture
	## does, and says how long to wait.
	if arg is Callable or arg == null:
		_fall_roof(arg if arg is Callable else Callable())
		return 0.0
	return _sink_away(arg as Node3D)

func _sink_away(burst: Node3D) -> float:
	## As MineStage._sink: down into the floor in a puff of dust, then gone.
	var seconds: float = 0.9
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		queue_free()
		return 0.0
	if burst != null and is_instance_valid(burst) and burst.has_method("puff"):
		burst.puff(global_position + Vector3(0, 0.3, 0.6), Color("8a7a66"), 16, 1.6, 1.8, 0.4)
	DeepAudio.play("cave_rumble", {"volume": 0.4})
	var tween := create_tween()
	tween.tween_property(self, "position:y", position.y - 4.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
	return seconds * 0.8

func _fall_roof(done: Callable) -> void:
	## The roof comes down: the halves give way onto the die, rock falls from above onto the
	## pile, and the dust fills the room. It stands fallen from then on.
	if card != "CRACKED_ROOF":
		if done.is_valid():
			done.call()
		return
	_state.fallen = true
	if not _live():
		_fallen_roof()
		_finish(done)
		return
	_busy = true
	DeepAudio.play("roof_fall")
	var f: Node3D = _fx()
	var halves: Array = [_parts.half_1, _parts["half_-1"]]
	var tween := create_tween().set_parallel(true)
	for hinge in halves:
		var side: float = signf((hinge as Node3D).position.x)
		tween.tween_property(hinge, "rotation:z", side * 0.95, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var die: Node3D = _parts.die
	tween.tween_property(die, "position:y", ROOF_HEAP * 0.4, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.15)
	tween.tween_property(die, "rotation:z", 0.5, 0.45).set_delay(0.15)
	## Rock from above, onto the pile and round it.
	var falls := Node3D.new()
	body.add_child(falls)
	_parts.falls = falls
	for index in range(9):
		var rock := MeshInstance3D.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 4401 + index * 13
		rock.mesh = Lowpoly.rock(rng, Color("6d655c"), 0.3, Vector3(1.2, 0.8, 1.0))
		rock.material_override = RoomLook.cel({}, "rock")
		var size: float = rng.randf_range(0.22, 0.42)
		rock.scale = Vector3.ONE * size
		var land := Vector3(rng.randf_range(-0.9, 0.9), size * 0.6, 1.1 + rng.randf_range(-0.35, 0.3)) if index < 6 else Vector3(rng.randf_range(-0.5, 0.5), ROOF_HEAP + size * 0.5, rng.randf_range(-0.3, 0.3))
		rock.position = land + Vector3(rng.randf_range(-0.3, 0.3), 4.5 + rng.randf() * 1.5, 0)
		rock.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
		falls.add_child(rock)
		var delay: float = 0.25 + 0.09 * float(index)
		tween.tween_property(rock, "position", land, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(delay)
		tween.tween_property(rock, "rotation", rock.rotation + Vector3(1.4, 0.6, 0), 0.42).set_delay(delay)
		tween.tween_callback(func() -> void:
			if _fx() != null and is_instance_valid(rock):
				_fx().puff(rock.global_position, Color("8a7a66"), 8, 0.9, 1.4, 0.4)).set_delay(delay + 0.42)
	tween.tween_callback(func() -> void:
		_bury_pile()).set_delay(0.95)
	if f != null:
		f.dust_fall(160, 6.0)
		f.puff(_at(Vector3(0, ROOF_POST, 0)), Color("8a7a66"), 20, 1.6, 1.8, -0.4)
	tween.tween_callback(func() -> void:
		if _fx() != null:
			## The dust fills the room.
			for k in range(5):
				_fx().puff(_at(Vector3(-2.0 + float(k), 0.6, 1.0 + 0.3 * float(k % 2))), Color("9a8a74"), 18, 2.2, 2.6, 0.6)
			_fx().flash(_at(Vector3(0, 1.0, 1.5)), Color("ffd9a0"), 2.0, 8.0, 0.3, 0.0)
		DeepAudio.boom()).set_delay(0.5)
	tween.chain().tween_interval(0.9)
	tween.chain().tween_callback(_finish.bind(done))

func _bury_pile() -> void:
	var pile: Node3D = _parts.pile
	for child in pile.get_children():
		(child as Node3D).visible = false

func _fallen_roof() -> void:
	## Drawn as it lies once the roof is down: halves on the heap, the die half buried, the pile
	## under rock.
	for side in [-1, 1]:
		(_parts["half_%d" % side] as Node3D).rotation.z = float(side) * 0.95
	var die: Node3D = _parts.die
	die.position.y = ROOF_HEAP * 0.4
	die.rotation.z = 0.5
	_bury_pile()
	if not _parts.has("falls"):
		var falls := Node3D.new()
		body.add_child(falls)
		_parts.falls = falls
		for index in range(9):
			var rng := RandomNumberGenerator.new()
			rng.seed = 4401 + index * 13
			var size: float = rng.randf_range(0.22, 0.42)
			var land := Vector3(rng.randf_range(-0.9, 0.9), size * 0.6, 1.1 + rng.randf_range(-0.35, 0.3)) if index < 6 else Vector3(rng.randf_range(-0.5, 0.5), ROOF_HEAP + size * 0.5, rng.randf_range(-0.3, 0.3))
			_lump("stone", Transform3D(), land, size, Color("6d655c"), Vector3(1.2, 0.8, 1.0))
		_commit(falls)

# --- shared shapes ---------------------------------------------------------------------------------

func _crystal(key: String, at: Transform3D, radius: float, height: float, tone: Color, sides: int = 6) -> void:
	## A prism with a pyramid tip standing up `at`'s y: a crystal, cut into the `key` mesh.
	var surface := _st(key)
	var shoulder: float = height * 0.74
	var low: Array = []
	var high: Array = []
	for i in range(sides):
		var angle: float = TAU * float(i) / float(sides)
		var r: float = radius * _rng.randf_range(0.9, 1.1)
		low.append(at * Vector3(cos(angle) * r, 0.0, sin(angle) * r))
		high.append(at * Vector3(cos(angle) * r * 0.92, shoulder, sin(angle) * r * 0.92))
	var tip: Vector3 = at * Vector3(0, height, 0)
	var middle: Vector3 = at * Vector3(0, height * 0.5, 0)
	for i in range(sides):
		var j: int = (i + 1) % sides
		var facet: Color = tone.lightened(0.18) if i % 2 == 0 else tone.darkened(0.08)
		Lowpoly.quad(surface, low[i], low[j], high[j], high[i], facet, (low[i] + low[j]) * 0.5 - middle)
		Lowpoly.tri(surface, high[i], high[j], tip, tone.lightened(0.3 if i % 2 == 0 else 0.05), (high[i] + high[j]) * 0.5 - middle + (tip - middle) * 0.3)

func _gem(key: String, at: Transform3D, size: float, tone: Color) -> void:
	## A cut stone, table up: a crown over a pointed pavilion.
	_frustum(key, at, 8, size, size * 0.62, size * 0.32, tone.lightened(0.12), PI / 8.0, true, false, tone.lightened(0.45))
	_frustum(key, at * Transform3D(Basis(), Vector3(0, - size * 0.6, 0)), 8, 0.001, size, size * 0.6, tone.darkened(0.12), PI / 8.0, false, false)

func _lamp(at: Vector3, color: Color, energy: float, reach: float, depth: float = 0.08, speed: float = 0.6) -> OmniLight3D:
	## A light at a point of the body, breathing a little.
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	light.position = _scaled(at)
	add_child(light)
	if depth > 0.0:
		_flickers.append({"light": light, "energy": energy, "speed": speed, "depth": depth})
	return light

func _lantern(at: Transform3D, energy: float = 1.8) -> OmniLight3D:
	## A miner's lantern, lit: an iron foot, the glass burning, a peaked cap and a bail over it.
	_box("iron", at, Vector3(0.0, 0.025, 0.0), Vector3(0.17, 0.05, 0.17), IRON)
	_box("bulb", at, Vector3(0.0, 0.15, 0.0), Vector3(0.12, 0.2, 0.12), Color("ffcf80"))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_box("iron", at, Vector3(corner.x * 0.07, 0.15, corner.y * 0.07), Vector3(0.018, 0.22, 0.018), IRON)
	_frustum("iron", at * Transform3D(Basis(), Vector3(0.0, 0.25, 0.0)), 4, 0.12, 0.03, 0.08, IRON, PI * 0.25, true, true)
	_rod("iron", at, Vector3(-0.06, 0.33, 0.0), Vector3(0.0, 0.4, 0.0), 0.014, IRON)
	_rod("iron", at, Vector3(0.06, 0.33, 0.0), Vector3(0.0, 0.4, 0.0), 0.014, IRON)
	return _lamp(at * Vector3(0.0, 0.2, 0.22), Color("ffc070"), energy, 4.0, 0.08, 0.6)

func _haze(kind: String, color: Color, at: Vector3, size: float) -> GPUParticles3D:
	var p: GPUParticles3D = BattleFx.haze(kind, color, size)
	if p != null:
		p.position = _scaled(at)
		add_child(p)
	return p

func _tinted_node(name_of: String) -> Node3D:
	## Everything cut into "tinted" so far, in a node of its own whose color is set later.
	var node := Node3D.new()
	node.name = name_of
	body.add_child(node)
	var keep: Dictionary = _surfaces.duplicate()
	keep.erase("tinted")
	if _surfaces.has("tinted"):
		_surfaces = {"tinted": _surfaces.tinted}
		_commit(node)
	_surfaces = keep
	return node

func _tint(node: Node3D, color: Color) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).material_override is ShaderMaterial:
			((child as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("tint", color)

# --- Acid Bath -------------------------------------------------------------------------------------

func _build_acid() -> void:
	## A squat stone vat bound in iron on two blocks, brim full of green acid that smokes and
	## spits; a rock half eaten floats in it, tongs lean on the rim, acid has run down its side
	## into a puddle, and the stones about its foot are pitted where it slopped over.
	var at := Transform3D()
	var rock := Color("6d655c")
	var acid := Color("8dff3a")
	for x in [-0.5, 0.5]:
		_box("stone", at, Vector3(x, 0.11, 0.0), Vector3(0.36, 0.22, 1.25), rock.darkened(0.15), 0.02)
	var vat := at * Transform3D(Basis(), Vector3(0, 0.22, 0))
	var high: float = 0.78
	_frustum("stone", vat, 8, 0.74, 0.86, high, rock.lightened(0.04), PI / 8.0, false, true)
	_frustum("stone", vat * Transform3D(Basis(), Vector3(0, high, 0)), 8, 0.9, 0.9, 0.08, rock.lightened(0.18), PI / 8.0, false, false)
	for lift in [0.12, 0.5]:
		var r: float = 0.74 + 0.12 * lift / high + 0.02
		_frustum("iron", vat * Transform3D(Basis(), Vector3(0, lift, 0)), 8, r, r + 0.008, 0.07, IRON.lightened(0.1), PI / 8.0, false, false)
	## The acid, at the brim, and the rock floating in it.
	_frustum("glow", vat * Transform3D(Basis(), Vector3(0, high + 0.05, 0)), 8, 0.88, 0.88, 0.01, acid, PI / 8.0, true, false)
	_lump("stone", vat, Vector3(0.22, high + 0.1, 0.1), 0.17, rock.lightened(0.1), Vector3(1.2, 0.55, 1.0))
	## Runs down its front and the puddle at its foot.
	for k in range(3):
		var x: float = -0.32 + 0.3 * float(k)
		var run: float = [0.5, 0.32, 0.6][k]
		_box("glow", vat, Vector3(x, high - run * 0.5 + 0.06, 0.86 - 0.12 * run / high + 0.01), Vector3(0.05, run, 0.02), acid.darkened(0.15))
	_frustum("glow", at * Transform3D(Basis(), Vector3(-0.1, 0.005, 0.95)), 9, 0.42, 0.42, 0.008, acid.darkened(0.3), 0.3, true, false)
	## The tongs leaning on the rim, out over the party's side.
	for side in [-1.0, 1.0]:
		_rod("iron", at, Vector3(-0.95 + side * 0.03, 0.0, 0.55), Vector3(-0.55 + side * 0.03, high + 0.55, 0.25), 0.03, IRON.lightened(0.1))
	## Pitted stones where it slopped over.
	for index in range(6):
		var angle: float = PI * 0.15 + _rng.randf() * PI * 0.7
		var r: float = _rng.randf_range(1.1, 1.6)
		_lump("stone", at, Vector3(cos(angle) * r * 1.2, 0.07, sin(angle) * r * 0.7), _rng.randf_range(0.08, 0.15), rock.lightened(0.1), Vector3(1.2, 0.6, 1.0))
		if index % 2 == 0:
			_lump("glow", at, Vector3(cos(angle) * r * 1.2, 0.11, sin(angle) * r * 0.7), 0.04, acid, Vector3(1.0, 0.4, 1.0))
	_haze("smoke", Color("c8ff9a"), Vector3(0.0, high + 0.35, 0.0), 3.2)
	_haze("smoke", Color("a8f070"), Vector3(-0.3, high + 0.3, -0.2), 2.6)
	_haze("bubbling", acid, Vector3(0.1, high + 0.25, 0.0), 1.2)
	_lamp(Vector3(0, high + 0.7, 0.3), Color("9cff50"), 2.4, 4.5, 0.12, 1.2)
	_work_light(_tone, Vector3(0, 0.6, 0), 0.1, 2.6)

# --- The Crucible ----------------------------------------------------------------------------------

func _build_crucible() -> void:
	## A ring of stones round a bed of coals, an iron trivet over them and the crucible on it,
	## its melt glowing white-gold at the rim; tongs propped on the ring, a pair of bellows
	## nosed into the fire, and two stones waiting their turn on a flat rock.
	var at := Transform3D()
	var rock := Color("6d655c")
	for index in range(10):
		var angle: float = TAU * float(index) / 10.0
		_lump("stone", at, Vector3(cos(angle) * 0.62, 0.1, sin(angle) * 0.55), _rng.randf_range(0.13, 0.17), rock.darkened(0.3), Vector3(1.1, 0.7, 1.0))
	for index in range(18):
		var lit: bool = index % 3 != 0
		var spot := Vector3(_rng.randf_range(-0.42, 0.42), 0.08, _rng.randf_range(-0.36, 0.36))
		_lump("coal" if lit else "stone", at, spot, _rng.randf_range(0.07, 0.11), COAL if lit else Color("2a2420"), Vector3(1.0, 0.6, 1.0))
	var flames: Node3D = BattleFx.fire(0.55, true)
	flames.position = _scaled(Vector3(0, 0.12, 0))
	add_child(flames)
	## The trivet: three legs and a ring.
	var top: float = 0.5
	for index in range(3):
		var angle: float = TAU * float(index) / 3.0 + 0.4
		_rod("iron", at, Vector3(cos(angle) * 0.42, 0.0, sin(angle) * 0.38), Vector3(cos(angle) * 0.3, top, sin(angle) * 0.27), 0.035, IRON)
	_frustum("iron", at * Transform3D(Basis(), Vector3(0, top - 0.02, 0)), 10, 0.33, 0.33, 0.04, IRON.lightened(0.1), 0.0, false, false)
	## The crucible: a heavy clay cup, wider at its lip, a spout on its front, the melt in it.
	## Tipped toward the party on the trivet, so the melt shows over its lip.
	var cup := at * Transform3D(Basis(Vector3.RIGHT, 0.32) * Basis(Vector3.UP, 0.3), Vector3(0, top - 0.04, 0.04))
	var clay := Color("8a4a30")
	_frustum("brick", cup, 10, 0.2, 0.32, 0.52, clay, 0.0, false, true)
	_frustum("brick", cup * Transform3D(Basis(), Vector3(0, 0.52, 0)), 10, 0.33, 0.33, 0.05, clay.lightened(0.12), 0.0, false, false)
	_frustum("coal", cup * Transform3D(Basis(), Vector3(0, 0.52, 0)), 10, 0.31, 0.31, 0.01, COAL, 0.0, true, false)
	_lump("glow", cup, Vector3(0, 0.55, 0), 0.16, Color("fff0b0"), Vector3(1.3, 0.25, 1.3))
	var spout := PackedVector2Array([Vector2(-0.07, 0.0), Vector2(0.07, 0.0), Vector2(0.03, 0.16), Vector2(-0.03, 0.16)])
	_extrude("brick", cup * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.35), Vector3(0, 0.52, 0.3)), spout, _even(4, 0.03), clay.lightened(0.06))
	## Tongs propped on the ring, and the bellows nosed into the coals.
	for side in [-1.0, 1.0]:
		_rod("iron", at, Vector3(-0.95 + side * 0.03, 0.0, 0.25), Vector3(-0.5 + side * 0.03, 0.62, 0.05), 0.03, IRON.lightened(0.15))
	var bellows := at * Transform3D(Basis(Vector3.UP, -2.6) * Basis(Vector3.BACK, 0.12), Vector3(1.05, 0.18, -0.25))
	var board := PackedVector2Array([Vector2(0.0, -0.17), Vector2(0.42, -0.24), Vector2(0.58, 0.0), Vector2(0.42, 0.24), Vector2(0.0, 0.17)])
	_extrude("wood", bellows * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.1, 0)), board, _even(5, 0.02), WOOD_LIGHT)
	_extrude("wood", bellows * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.06, 0)), board, _even(5, 0.02), WOOD)
	_box("cloth", bellows, Vector3(0.28, 0.02, 0.0), Vector3(0.46, 0.14, 0.36), Color("5a3a28"))
	_rod("iron", bellows, Vector3(0.0, 0.02, 0.0), Vector3(-0.32, 0.0, 0.0), 0.05, IRON)
	_rod("wood", bellows, Vector3(0.58, 0.1, 0.0), Vector3(0.8, 0.12, 0.0), 0.04, WOOD_LIGHT)
	## Two stones waiting on a flat rock.
	_box("stone", at * Transform3D(Basis(Vector3.UP, 0.4), Vector3(-0.95, 0.07, 0.55)), Vector3.ZERO, Vector3(0.5, 0.14, 0.36), rock.lightened(0.1), 0.02)
	_gem("crystal", at * Transform3D(Basis(Vector3.BACK, 0.2), Vector3(-1.05, 0.22, 0.52)), 0.08, Color("5aa8ff"))
	_gem("crystal", at * Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(-0.85, 0.21, 0.6)), 0.07, Color("ff6a8a"))
	_haze("embers", Color("ffb050"), Vector3(0, 0.9, 0), 2.4)
	var glow: OmniLight3D = _lamp(Vector3(0, 0.95, 0.4), Color("ff9a48"), 2.8, 5.0, 0.15, 0.9)
	glow.light_volumetric_fog_energy = 0.8
	_work_light(_tone, Vector3(0, 0.5, 0), 0.1, 2.4)

# --- Geode -----------------------------------------------------------------------------------------

func _build_geode() -> void:
	## A rough round rock lashed on a wooden sledge, its tow rope run out along the floor, a
	## split in its face with violet crystal showing through, and its light breathing. Turned in
	## toward the middle of the room, where it stands to one side of its card.
	var at := Transform3D(Basis(Vector3.UP, 0.5), Vector3.ZERO)
	var rock := Color("7a6f66")
	var runner := PackedVector2Array([Vector2(-0.85, 0.0), Vector2(0.62, 0.0), Vector2(0.8, 0.06), Vector2(0.92, 0.2), Vector2(0.96, 0.32),
		Vector2(0.88, 0.3), Vector2(0.8, 0.16), Vector2(0.62, 0.09), Vector2(-0.85, 0.09)])
	for x in [-0.42, 0.42]:
		_extrude("wood", at * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x, 0.0, 0.0)), runner, _even(runner.size(), 0.045), WOOD_DARK)
	for k in range(5):
		_box("wood", at, Vector3(0.0, 0.12, -0.7 + 0.32 * float(k)), Vector3(1.05, 0.05, 0.2), Lowpoly.shade(WOOD_LIGHT, _rng, 0.1), 0.008)
	## The tow rope, from the runners' noses out along the floor toward the party.
	var rope := Color("b8a27a")
	_rod("cloth", at, Vector3(-0.42, 0.28, 0.9), Vector3(0.0, 0.1, 1.35), 0.035, rope)
	_rod("cloth", at, Vector3(0.42, 0.28, 0.9), Vector3(0.0, 0.1, 1.35), 0.035, rope)
	_rod("cloth", at, Vector3(0.0, 0.1, 1.35), Vector3(0.35, 0.02, 2.1), 0.035, rope)
	_rod("cloth", at, Vector3(0.35, 0.02, 2.1), Vector3(0.1, 0.02, 2.6), 0.035, rope)
	## The rock, and the split in its face.
	var centre := Vector3(0.0, 0.72, -0.05)
	_lump("stone", at, centre, 0.62, rock, Vector3(1.12, 0.95, 1.0))
	_lump("stone", at, centre + Vector3(-0.3, 0.25, 0.2), 0.3, rock.lightened(0.08), Vector3(1.0, 0.8, 0.9))
	_lump("stone", at, centre + Vector3(0.35, -0.2, 0.25), 0.28, rock.darkened(0.08), Vector3(1.0, 0.8, 0.9))
	var split := PackedVector2Array([Vector2(-0.08, -0.36), Vector2(0.06, -0.18), Vector2(0.0, 0.0), Vector2(0.12, 0.2), Vector2(0.02, 0.38),
		Vector2(-0.06, 0.2), Vector2(-0.14, 0.02), Vector2(-0.04, -0.16)])
	var face := at * Transform3D(Basis(Vector3.UP, 0.25), centre + Vector3(0.1, 0.0, 0.6))
	_extrude("void", face, split, _even(split.size(), 0.04), Color.BLACK)
	var violet := Color("b07aff")
	for k in range(7):
		var y: float = -0.28 + 0.1 * float(k)
		var lean := Basis(Vector3.RIGHT, PI * 0.5 - 0.3) * Basis(Vector3.BACK, _rng.randf_range(-0.5, 0.5))
		_crystal("glow", face * Transform3D(lean, Vector3(_rng.randf_range(-0.05, 0.05), y, 0.0)), 0.035, _rng.randf_range(0.12, 0.2), violet.lightened(_rng.randf_range(0.0, 0.3)), 5)
	## The lashing over its top.
	for x in [-0.25, 0.28]:
		var arc: Array = [Vector3(x, 0.15, 0.62), Vector3(x, 0.75, 0.68), Vector3(x * 1.05, 1.22, 0.32), Vector3(x * 1.05, 1.32, -0.15), Vector3(x, 1.1, -0.6), Vector3(x, 0.15, -0.66)]
		for k in range(arc.size() - 1):
			_rod("cloth", at, arc[k], arc[k + 1], 0.04, rope.darkened(0.1))
	var breath: OmniLight3D = _lamp(centre + Vector3(0.1, 0.0, 1.0), violet, 1.6, 3.6, 0.0)
	_pulses.append({"light": breath, "energy": 1.6, "speed": 1.4, "depth": 0.7})
	_haze("spores", violet.lightened(0.3), centre + Vector3(0.1, 0.0, 0.7), 1.0)
	_work_light(_tone, Vector3(0, 0.6, 0), 0.1, 2.8)

# --- Shrine of the Pattern -------------------------------------------------------------------------

## The patterns the shrine's stone can light, the shapes a hand of dice makes: pips on a three
## by three grid (0 top left, 8 bottom right), and the runs of light joining them.
const SHRINE_PATTERNS: Dictionary = {
	"pair": {"pips": [3, 5], "runs": [[3, 5]]},
	"two_pair": {"pips": [0, 2, 6, 8], "runs": [[0, 2], [6, 8]]},
	"three": {"pips": [0, 4, 8], "runs": [[0, 4, 8]]},
	"straight": {"pips": [6, 7, 8, 5, 2], "runs": [[6, 7, 8, 5, 2]]},
	"full_house": {"pips": [0, 1, 2, 6, 8], "runs": [[0, 1, 2], [6, 8]]}}

func _build_shrine() -> void:
	## A broad rough stone set upright in a bed of rubble, a ring of runes cut round a field of
	## nine pips, and the pattern the shrine shows today lit across the pips in the card's color.
	var at := Transform3D()
	var rock := Color("3c3848")
	for index in range(8):
		var angle: float = TAU * float(index) / 8.0
		_lump("stone", at, Vector3(cos(angle) * 1.0, 0.1, sin(angle) * 0.45), _rng.randf_range(0.16, 0.26), rock.darkened(0.1), Vector3(1.3, 0.7, 1.0))
	var slab := PackedVector2Array([Vector2(-1.0, 0.0), Vector2(0.95, 0.0), Vector2(1.1, 0.55), Vector2(0.98, 1.25), Vector2(0.7, 1.62),
		Vector2(0.25, 1.78), Vector2(-0.3, 1.7), Vector2(-0.82, 1.42), Vector2(-1.08, 0.8)])
	var stone := at * Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0, 0.0, -0.05))
	_extrude("stone", stone, slab, _even(slab.size(), 0.2), rock)
	var face := stone * Transform3D(Basis(), Vector3(0, 0.9, 0.205))
	## The ring of runes: short cuts and crossed strokes, faintly lit.
	var rune: Color = _tone.lerp(Color.WHITE, 0.3).darkened(0.25)
	var count: int = 14
	for k in range(count):
		var angle: float = TAU * float(k) / float(count)
		var cut := face * Transform3D(Basis(Vector3.BACK, angle + PI * 0.5), Vector3(cos(angle) * 0.68, sin(angle) * 0.6, 0.0))
		_box("ember", cut, Vector3.ZERO, Vector3(0.026, 0.15, 0.015), rune)
		if k % 2 == 0:
			_box("ember", cut * Transform3D(Basis(Vector3.BACK, 0.8), Vector3.ZERO), Vector3(0, 0.02, 0), Vector3(0.022, 0.09, 0.015), rune)
		else:
			_box("ember", cut, Vector3(0, 0.07, 0), Vector3(0.075, 0.022, 0.015), rune)
	_commit(body)
	var pips := Node3D.new()
	body.add_child(pips)
	_parts.pips = pips
	_parts.shrine_face = face
	var names: Array = SHRINE_PATTERNS.keys()
	_state.pattern = names[_rng.randi() % names.size()]
	var glow: OmniLight3D = _lamp(Vector3(0, 1.2, 0.9), _tone.lerp(Color.WHITE, 0.4), 0.9, 3.0, 0.0)
	_pulses.append({"light": glow, "energy": 0.9, "speed": 1.1, "depth": 0.35})
	_haze("spores", _tone.lerp(Color.WHITE, 0.4), Vector3(0, 1.0, 0.4), 1.6)
	_work_light(_tone, Vector3(0, 0.9, 0), 0.2, 1.8)

func _shrine_state(was: Dictionary) -> void:
	## The pattern lit: its pips and the runs of light joining them; the other pips cut dark.
	var name_of: String = str(_state.get("pattern", ""))
	if name_of == str(was.get("pattern", "")) and _parts.pips.get_child_count() > 0:
		return
	var shape: Dictionary = SHRINE_PATTERNS.get(name_of, SHRINE_PATTERNS.pair)
	var holder: Node3D = _parts.pips
	for child in holder.get_children():
		child.queue_free()
	var keep: Dictionary = _surfaces
	_surfaces = {}
	var front: Transform3D = (_parts.shrine_face as Transform3D) * Transform3D(Basis(), Vector3(0, 0, 0.012))
	var tone: Color = _tone.lerp(Color.WHITE, 0.15)
	for k in range(9):
		var lit: bool = (shape.pips as Array).has(k)
		_frustum("glow" if lit else "dim", front * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), _pip(k)), 8, 0.085 if lit else 0.065, 0.085 if lit else 0.065, 0.014,
			tone.lightened(0.25) if lit else Color("1e1b26"), PI / 8.0, true, false)
	for run in shape.runs:
		for k in range((run as Array).size() - 1):
			_rod("glow", front, _pip(int(run[k])), _pip(int(run[k + 1])), 0.06, tone)
	_commit(holder)
	_surfaces = keep

static func _pip(index: int) -> Vector3:
	return Vector3(-0.27 + 0.27 * float(index % 3), 0.27 - 0.27 * float(index / 3), 0.0)

# --- The Idol --------------------------------------------------------------------------------------

func _build_idol() -> void:
	## A face of rock, craggy and dark, with an idol cut into it: an angular mask of paler stone
	## under a crown of crystal spikes, a heavy brow, eyes cut as slanted diamonds, a ridge of a
	## nose and a slot of a mouth. One socket is empty; the other holds a red stone, cracked across
	## and still glowing. Candle stubs and a few stones left at its foot.
	var at := Transform3D()
	var rock := Color("3e3934")
	## The rock face: a back wall and boulders heaped against it, higher behind the mask.
	var wall := PackedVector2Array([Vector2(-1.7, 0.0), Vector2(1.7, 0.0), Vector2(1.85, 0.9), Vector2(1.5, 1.9), Vector2(0.9, 2.6),
		Vector2(0.0, 2.85), Vector2(-0.95, 2.55), Vector2(-1.55, 1.8), Vector2(-1.9, 0.8)])
	_extrude("stone", at * Transform3D(Basis(), Vector3(0, 0, -0.55)), wall, _even(wall.size(), 0.3), rock.darkened(0.15))
	var heap: Array = [[-1.45, 0.35, 0.45], [-1.2, 1.05, 0.4], [-1.35, 1.75, 0.35], [-0.8, 2.3, 0.38], [0.0, 2.55, 0.34], [0.8, 2.3, 0.4],
		[1.3, 1.7, 0.38], [1.2, 1.0, 0.42], [1.45, 0.35, 0.45], [-0.75, 0.2, 0.3], [0.8, 0.2, 0.32]]
	for spot in heap:
		_lump("stone", at, Vector3(float(spot[0]), float(spot[1]), -0.15), float(spot[2]), rock.lightened(_rng.randf_range(-0.04, 0.1)), Vector3(1.15, 1.0, 0.75))
	## The mask: a long angular shield of paler stone, standing proud.
	var mask := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.42, 0.28), Vector2(0.58, 0.95), Vector2(0.5, 1.45), Vector2(0.0, 1.62),
		Vector2(-0.5, 1.45), Vector2(-0.58, 0.95), Vector2(-0.42, 0.28)])
	var face := at * Transform3D(Basis(), Vector3(0, 0.42, 0.05))
	var carved := Color("8a7f70")
	_extrude("stone", face, mask, PackedFloat32Array([0.16, 0.14, 0.12, 0.12, 0.14, 0.12, 0.12, 0.14]), carved)
	var front := face * Transform3D(Basis(), Vector3(0, 0, 0.13))
	## Its brow: two slabs meeting in a point over the nose.
	_box("stone", front * Transform3D(Basis(Vector3.BACK, 0.22), Vector3(-0.25, 1.17, 0.04)), Vector3.ZERO, Vector3(0.52, 0.1, 0.1), carved.darkened(0.12), 0.01)
	_box("stone", front * Transform3D(Basis(Vector3.BACK, -0.22), Vector3(0.25, 1.17, 0.04)), Vector3.ZERO, Vector3(0.52, 0.1, 0.1), carved.darkened(0.12), 0.01)
	var nose := PackedVector2Array([Vector2(-0.09, 0.0), Vector2(0.09, 0.0), Vector2(0.0, 0.5)])
	_extrude("stone", front * Transform3D(Basis(), Vector3(0, 0.55, 0.03)), nose, PackedFloat32Array([0.09, 0.09, 0.02]), carved.lightened(0.06))
	_extrude("void", front * Transform3D(Basis(), Vector3(0, 0.36, 0.0)), PackedVector2Array([Vector2(-0.22, 0.0), Vector2(0.22, 0.0), Vector2(0.15, 0.07), Vector2(-0.15, 0.07)]), _even(4, 0.012), Color.BLACK)
	## Cheek cuts under the eyes.
	for side in [-1.0, 1.0]:
		_box("void", front * Transform3D(Basis(Vector3.BACK, side * 0.2), Vector3(side * 0.34, 0.6, 0.0)), Vector3.ZERO, Vector3(0.025, 0.32, 0.012), Color.BLACK)
	## The eyes: slanted diamonds, one dark and one set with the cracked stone.
	var eye := PackedVector2Array([Vector2(-0.18, -0.02), Vector2(0.0, -0.09), Vector2(0.18, 0.04), Vector2(0.0, 0.1)])
	for side in [-1.0, 1.0]:
		var socket := front * Transform3D(Basis(Vector3.UP, 0.0).scaled(Vector3(side, 1, 1)), Vector3(side * 0.24, 0.96, 0.0))
		_extrude("void", socket, eye, _even(4, 0.012), Color.BLACK)
	var red := Color("ff2a3c")
	_gem("glow", front * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.24, 0.96, 0.025)), 0.11, red)
	_box("void", front * Transform3D(Basis(Vector3.BACK, 0.75), Vector3(0.24, 0.96, 0.07)), Vector3.ZERO, Vector3(0.24, 0.02, 0.012), Color.BLACK)
	## The crown of crystal spikes over its head.
	for k in range(5):
		var spread: float = -0.5 + 0.25 * float(k)
		var tall: float = [0.38, 0.55, 0.7, 0.55, 0.38][k]
		_crystal("crystal", face * Transform3D(Basis(Vector3.BACK, - spread * 0.9), Vector3(spread * 0.9, 1.5 - absf(spread) * 0.25, 0.02)), 0.07, tall, Color("ffd0d8").lerp(red, 0.25), 5)
	## Candle stubs and offered stones at its foot.
	for k in range(3):
		var spot := Vector3(-0.55 + 0.5 * float(k), 0.0, 0.55 + 0.1 * float(k % 2))
		var h: float = [0.18, 0.12, 0.22][k]
		_frustum("paper", at * Transform3D(Basis(), spot), 6, 0.045, 0.04, h, Color("e8dcc0"), 0.0, true, false)
		_lump("bulb", at, spot + Vector3(0, h + 0.04, 0), 0.025, Color("ffd890"), Vector3(0.8, 1.6, 0.8))
	_gem("crystal", at * Transform3D(Basis(Vector3.BACK, 0.4), Vector3(0.75, 0.06, 0.65)), 0.06, Color("5aa8ff"))
	_lump("stone", at, Vector3(-0.85, 0.06, 0.7), 0.08, Color("c2a46a"), Vector3(1.0, 0.7, 1.0))
	var eye_light: OmniLight3D = _lamp(Vector3(0.24, 1.38, 0.5), red, 1.2, 1.4, 0.0)
	_pulses.append({"light": eye_light, "energy": 1.2, "speed": 0.9, "depth": 0.5})
	_lamp(Vector3(0.0, 0.35, 0.9), Color("ffc070"), 0.8, 2.2, 0.12, 1.1)
	_work_light(_tone, Vector3(0, 1.3, 0), 0.1, 1.6)

# --- Echo Chamber ----------------------------------------------------------------------------------

func _build_echo() -> void:
	## A ring of standing crystals, open at the front, round a low stone where a stone is held
	## up; a light goes round the ring the way a sound goes round the walls.
	var at := Transform3D()
	var tones: Array = [Color("bfe9ff"), Color("d8c8ff"), Color("a8f0e8"), Color("f0f4ff")]
	var count: int = 9
	var radius: float = 1.75
	for k in range(count):
		## From the front left, round the back, to the front right.
		var angle: float = PI * 0.75 + PI * 1.5 * float(k) / float(count - 1)
		var spot := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius * 0.8 - 0.2)
		var tall: float = [1.4, 1.9, 2.3, 1.7, 2.5, 1.8, 2.2, 1.6, 1.3][k]
		var lean := Basis(Vector3(sin(angle), 0, - cos(angle)).normalized(), -0.12) * Basis(Vector3.UP, _rng.randf() * TAU)
		_crystal("crystal", at * Transform3D(lean, spot), 0.16 + 0.03 * tall, tall, tones[k % tones.size()], 6)
		_crystal("crystal", at * Transform3D(lean * Basis(Vector3.BACK, 0.5), spot + Vector3(0.12, 0, 0.08)), 0.07, tall * 0.4, tones[(k + 1) % tones.size()], 5)
		_box("stone", at * Transform3D(Basis(Vector3.UP, - angle), spot), Vector3(0, 0.04, 0), Vector3(0.5, 0.08, 0.42), Color("5e5866"), 0.02)
	_frustum("stone", at * Transform3D(Basis(), Vector3(0, 0, -0.15)), 7, 0.32, 0.26, 0.45, Color("6a6372"), 0.2, true, false)
	_gem("crystal", at * Transform3D(Basis(), Vector3(0, 0.55, -0.15)), 0.09, Color("ffe7a0"))
	var ring := OmniLight3D.new()
	ring.light_color = Color("bfe9ff")
	ring.light_energy = 2.0
	ring.omni_range = 3.2
	ring.shadow_enabled = false
	add_child(ring)
	_orbits.append({"light": ring, "centre": _scaled(Vector3(0, 1.3, -0.2)), "radius": radius * 0.9 * _scale, "speed": 1.5, "energy": 2.2})
	_lamp(Vector3(0, 1.0, 0.6), Color("d8e8ff"), 1.0, 4.0, 0.0)
	_work_light(_tone, Vector3(0, 1.0, -0.2), 0.15, 2.6)

# --- The Collector ---------------------------------------------------------------------------------

func _build_collector() -> void:
	## Her case open on a trestle under a velvet drape: two rows of cut stones in their slots,
	## a few slots empty, the lid stood up behind lined in velvet; a little balance at one end
	## and her lamp at the other.
	var at := Transform3D()
	var top: float = 0.86
	for side in [-1.0, 1.0]:
		for lean in [-1.0, 1.0]:
			_rod("wood", at, Vector3(side * 0.78, 0.0, lean * 0.32), Vector3(side * 0.72, top - 0.04, 0.0), 0.06, WOOD)
		_box("wood", at, Vector3(side * 0.72, top - 0.07, 0.0), Vector3(0.08, 0.06, 0.72), WOOD_DARK)
	_box("wood", at, Vector3(0, top - 0.02, 0), Vector3(1.9, 0.05, 0.8), WOOD_LIGHT.darkened(0.08), 0.008)
	var velvet := Color("5a1638")
	_box("velvet", at, Vector3(0, top + 0.005, 0.02), Vector3(1.94, 0.012, 0.86), velvet)
	_box("velvet", at, Vector3(0, top - 0.2, 0.43), Vector3(1.94, 0.4, 0.015), velvet.darkened(0.1))
	for k in range(6):
		_box("steel", at, Vector3(-0.9 + 0.36 * float(k), top - 0.41, 0.445), Vector3(0.05, 0.04, 0.02), Color("d8b45a"))
	## The case: a wooden tray lined in velvet, its stones in two rows.
	var case := at * Transform3D(Basis(Vector3.UP, -0.08), Vector3(-0.1, top + 0.01, 0.0))
	_box("wood", case, Vector3(0, 0.06, 0), Vector3(1.0, 0.12, 0.55), WOOD_LIGHT, 0.004)
	_box("velvet", case, Vector3(0, 0.121, 0.0), Vector3(0.92, 0.01, 0.47), velvet.lightened(0.1))
	var stones: Array = [Color("ff4a5a"), Color("4a8aff"), Color("3ad07a"), Color(0, 0, 0, 0), Color("ffd04a"), Color("c070ff"), Color(0, 0, 0, 0), Color("f4f4ff")]
	for k in range(8):
		var spot := Vector3(-0.33 + 0.22 * float(k % 4), 0.14, -0.1 + 0.2 * float(k / 4))
		_box("velvet", case, spot - Vector3(0, 0.012, 0), Vector3(0.14, 0.008, 0.14), velvet.darkened(0.35))
		if (stones[k] as Color).a > 0.0:
			_gem("crystal", case * Transform3D(Basis(Vector3.RIGHT, 0.5), spot + Vector3(0, 0.05, 0)), 0.065, stones[k])
	## The lid stood up behind, its velvet to the party, a brass plate on it.
	var lid := case * Transform3D(Basis(Vector3.RIGHT, -1.75), Vector3(0, 0.12, -0.28))
	_box("wood", lid, Vector3(0, 0.0, 0.275), Vector3(1.0, 0.04, 0.55), WOOD_LIGHT.darkened(0.1), 0.004)
	_box("velvet", lid, Vector3(0, -0.022, 0.275), Vector3(0.92, 0.008, 0.47), velvet.lightened(0.05))
	_box("steel", lid, Vector3(0, -0.03, 0.42), Vector3(0.24, 0.008, 0.06), Color("d8b45a"))
	## A small balance at the right end.
	var scale_at := at * Transform3D(Basis(), Vector3(0.72, top + 0.01, 0.05))
	_frustum("steel", scale_at, 8, 0.08, 0.06, 0.03, Color("c9a26b"), 0.0, true, false)
	_box("steel", scale_at, Vector3(0, 0.17, 0), Vector3(0.02, 0.32, 0.02), Color("c9a26b"))
	_box("steel", scale_at * Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0, 0.33, 0)), Vector3.ZERO, Vector3(0.34, 0.016, 0.016), Color("c9a26b"))
	for side in [-1.0, 1.0]:
		var hang: Vector3 = scale_at * Vector3(side * 0.16, 0.33 + side * 0.02, 0)
		_frustum("steel", Transform3D(Basis(), hang - Vector3(0, 0.15, 0)), 8, 0.05, 0.075, 0.025, Color("c9a26b"), 0.0, true, true)
		_rod("steel", Transform3D(), hang, hang - Vector3(0, 0.13, 0), 0.006, Color("c9a26b"))
	_lantern(at * Transform3D(Basis(), Vector3(-0.78, top + 0.01, -0.15)), 1.6)
	_lamp(Vector3(-0.1, top + 0.6, 0.6), Color("ffe6c0"), 1.2, 3.0, 0.0)
	_work_light(_tone, Vector3(0, top, 0), 0.15, 2.8)

# --- The Dead Man's Kit ----------------------------------------------------------------------------

func _build_kit() -> void:
	## A rockfall, a pick's handle standing out of it, and a crate dragged clear with his kit
	## open on it: a loupe and his tools in the tray, a purse, the map folded in the lid, and his
	## lantern still lit beside it.
	var at := Transform3D()
	var rock := Color("6d655c")
	for index in range(11):
		var spot := Vector3(_rng.randf_range(-1.3, -0.2), 0.0, _rng.randf_range(-0.9, -0.2))
		var size: float = _rng.randf_range(0.18, 0.36)
		spot.y = size * 0.55 + (0.25 if index > 7 else 0.0)
		_lump("stone", at, spot, size, rock.lightened(_rng.randf_range(-0.06, 0.08)), Vector3(1.2, 0.8, 1.0))
	_rod("wood", at, Vector3(-0.75, 0.35, -0.4), Vector3(-0.35, 1.05, -0.15), 0.06, WOOD_LIGHT)
	_box("iron", at * Transform3D(Basis(Vector3.BACK, -0.6), Vector3(-0.33, 1.07, -0.14)), Vector3.ZERO, Vector3(0.5, 0.06, 0.06), IRON.lightened(0.1))
	## The crate.
	var crate := at * Transform3D(Basis(Vector3.UP, -0.12), Vector3(0.25, 0.0, 0.15))
	var height: float = 0.5
	_box("wood", crate, Vector3(0, height * 0.5, 0), Vector3(0.86, height, 0.58), WOOD.darkened(0.1))
	for slat in range(3):
		_box("wood", crate, Vector3(0, 0.09 + float(slat) * 0.16, 0.3), Vector3(0.84, 0.12, 0.025), Lowpoly.shade(WOOD_LIGHT, _rng, 0.1), 0.006)
	for side in [-1.0, 1.0]:
		_box("wood", crate, Vector3(side * 0.42, height * 0.5, 0.3), Vector3(0.06, height + 0.02, 0.04), WOOD_DARK)
	## The kit open on it: the tray, what is in it, the lid stood up with the map tucked in it.
	var kit := crate * Transform3D(Basis(Vector3.UP, 0.08), Vector3(-0.02, height, 0.0))
	_box("wood", kit, Vector3(0, 0.06, 0), Vector3(0.66, 0.12, 0.4), WOOD_LIGHT.darkened(0.05), 0.004)
	_box("cloth", kit, Vector3(0, 0.115, 0), Vector3(0.6, 0.01, 0.34), Color("3e3a48"))
	## The loupe: a brass ring round pale glass, tipped up so the glass shows.
	var loupe := kit * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.6), Vector3(-0.15, 0.17, 0.04))
	_frustum("steel", loupe, 12, 0.08, 0.08, 0.03, Color("c9a26b"), 0.0, true, true, Color("cfeaff"))
	_frustum("steel", loupe * Transform3D(Basis(), Vector3(0, -0.05, 0)), 10, 0.055, 0.065, 0.05, Color("a8823f"), 0.0, false, false)
	for k in range(3):
		_box("steel", kit * Transform3D(Basis(Vector3.UP, 0.1 * float(k)), Vector3(0.08 + 0.05 * float(k), 0.13, 0.05)), Vector3.ZERO, Vector3(0.018, 0.018, 0.24), STEEL.lightened(0.15))
	_lump("cloth", kit, Vector3(0.22, 0.16, -0.05), 0.07, Color("7a5a38"), Vector3(1.0, 0.8, 1.0))
	for k in range(3):
		_frustum("glow", kit * Transform3D(Basis(Vector3.RIGHT, 0.2 * float(k)), Vector3(0.24 + 0.05 * float(k), 0.13, 0.08)), 8, 0.025, 0.025, 0.008, Color("ffcf5a"), 0.0, true, false)
	var lid := kit * Transform3D(Basis(Vector3.RIGHT, -1.85), Vector3(0, 0.12, -0.2))
	_box("wood", lid, Vector3(0, 0.0, 0.2), Vector3(0.66, 0.035, 0.4), WOOD_LIGHT.darkened(0.12), 0.004)
	## The map: two leaves of paper folded at a crease, a route inked red across them.
	var paper := Color("eadfc4")
	var leaf := lid * Transform3D(Basis(Vector3.BACK, PI), Vector3(0, -0.025, 0.2))
	_box("paper", leaf * Transform3D(Basis(Vector3.FORWARD, 0.06), Vector3(-0.13, 0.0, 0.0)), Vector3.ZERO, Vector3(0.26, 0.006, 0.32), paper)
	_box("paper", leaf * Transform3D(Basis(Vector3.FORWARD, -0.06), Vector3(0.13, 0.006, 0.0)), Vector3.ZERO, Vector3(0.26, 0.006, 0.32), paper.darkened(0.06))
	var route: Array = [Vector3(-0.22, 0.012, 0.1), Vector3(-0.1, 0.012, 0.02), Vector3(0.0, 0.014, 0.08), Vector3(0.12, 0.014, -0.04), Vector3(0.2, 0.014, -0.1)]
	for k in range(route.size() - 1):
		_rod("paper", leaf, route[k], route[k + 1], 0.012, Color("c0302a"))
	_box("paper", leaf, Vector3(0.2, 0.014, -0.1), Vector3(0.04, 0.004, 0.04), Color("c0302a"))
	for k in range(4):
		_box("paper", leaf, Vector3(-0.2 + 0.13 * float(k), 0.012, -0.08 + 0.03 * float(k % 2)), Vector3(0.08, 0.003, 0.008), Color("6a5a40"))
	_lantern(crate * Transform3D(Basis(), Vector3(0.36, height, 0.15)), 2.0)
	_work_light(_tone, Vector3(0, 0.6, 0), 0.15, 2.8)

# --- The Tumbler -----------------------------------------------------------------------------------

func _build_tumbler() -> void:
	## A drum of iron-bound staves on an axle between two A-frames, turning slowly, a crank on
	## its end and a hatch in its side; a trough of grit under it with a few stones come out bright.
	## Turned a little, so the drum's eight sides show at its end.
	var at := Transform3D(Basis(Vector3.UP, 0.55), Vector3.ZERO)
	var axle: float = 0.95
	for side in [-1.0, 1.0]:
		for lean in [-1.0, 1.0]:
			_rod("wood", at, Vector3(side * 0.82, 0.0, lean * 0.42), Vector3(side * 0.78, axle + 0.08, 0.0), 0.08, WOOD)
		_box("wood", at, Vector3(side * 0.8, 0.35, 0.0), Vector3(0.06, 0.06, 0.62), WOOD_DARK)
		_box("iron", at, Vector3(side * 0.78, axle, 0.0), Vector3(0.12, 0.14, 0.14), IRON)
	_box("iron", at, Vector3(0, axle, 0), Vector3(1.75, 0.05, 0.05), IRON.lightened(0.1))
	## The trough under it, and what has come out into it.
	_box("wood", at, Vector3(0, 0.18, 0.05), Vector3(1.1, 0.16, 0.42), WOOD.darkened(0.05), 0.006)
	_box("stone", at, Vector3(0, 0.265, 0.05), Vector3(1.02, 0.01, 0.34), Color("b8a27a"))
	for k in range(5):
		_lump("stone", at, Vector3(-0.4 + 0.2 * float(k), 0.28, 0.05 + 0.06 * float(k % 2)), 0.05, Color("c8b48a"), Vector3(1.4, 0.4, 1.0))
	_gem("crystal", at * Transform3D(Basis(Vector3.BACK, 0.3), Vector3(-0.2, 0.32, 0.12)), 0.05, Color("5aa8ff"))
	_gem("crystal", at * Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(0.25, 0.31, 0.02)), 0.045, Color("ff6a8a"))
	_commit(body)
	## The drum, turning.
	var drum := Node3D.new()
	drum.transform = Transform3D(at.basis, at * Vector3(0, axle, 0))
	body.add_child(drum)
	var length: float = 1.2
	_frustum("wood", Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(- length * 0.5, 0, 0)), 8, 0.48, 0.48, length, WOOD_LIGHT.darkened(0.05), PI / 8.0, true, true, WOOD_DARK)
	for x in [0.04, 0.5, 0.96]:
		_frustum("iron", Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(- length * 0.5 + length * x - 0.035, 0, 0)), 8, 0.5, 0.5, 0.07, IRON.lightened(0.1), PI / 8.0, false, false)
	## Its hatch, on one face of the eight.
	_box("iron", Transform3D(), Vector3(-0.22, 0.0, 0.455), Vector3(0.34, 0.3, 0.03), IRON.darkened(0.1))
	_box("steel", Transform3D(), Vector3(-0.22, 0.0, 0.48), Vector3(0.12, 0.03, 0.03), STEEL)
	## The crank on its right end.
	_box("iron", Transform3D(), Vector3(length * 0.5 + 0.18, 0, 0), Vector3(0.36, 0.05, 0.05), IRON)
	_box("iron", Transform3D(), Vector3(length * 0.5 + 0.34, -0.15, 0), Vector3(0.04, 0.34, 0.04), IRON.lightened(0.1))
	_box("wood", Transform3D(), Vector3(length * 0.5 + 0.42, -0.3, 0), Vector3(0.16, 0.05, 0.05), WOOD_LIGHT)
	_commit(drum)
	_spinners.append({"node": drum, "axis": Vector3.RIGHT, "speed": -0.55})
	_lamp(Vector3(0, 1.6, 0.8), Color("ffe0b0"), 0.9, 3.0, 0.0)
	_work_light(_tone, Vector3(0, 0.8, 0), 0.15, 2.8)

# --- The Vat ---------------------------------------------------------------------------------------

const VAT_GLOW := Color("b9e769")

func _build_vat() -> void:
	## A vat sunk in the floor, ringed by heavy blocks, its molten surface glowing just under the
	## rim and steaming; over it a gantry with a pulley, its chain down to an iron cage with a die
	## in it, about to go in.
	var at := Transform3D()
	var rock := Color("625a52")
	var count: int = 10
	for k in range(count):
		var angle: float = TAU * float(k) / float(count)
		var spot := Vector3(cos(angle) * 1.05, 0.12, sin(angle) * 0.95)
		_box("stone", at * Transform3D(Basis(Vector3.UP, - angle), spot), Vector3.ZERO, Vector3(0.36, 0.3, 0.68), rock.lightened(_rng.randf_range(-0.04, 0.08)), 0.03)
	_frustum("tinted", at * Transform3D(Basis(), Vector3(0, 0.08, 0)), 12, 0.92, 0.92, 0.01, Color(0.85, 0.85, 0.85), 0.0, true, false)
	for k in range(6):
		_lump("tinted", at, Vector3(_rng.randf_range(-0.55, 0.55), 0.1, _rng.randf_range(-0.45, 0.45)), _rng.randf_range(0.07, 0.13), Color.WHITE, Vector3(1.0, 0.3, 1.0))
	var molten: Node3D = _tinted_node("Molten")
	_parts.molten = molten
	## The gantry, the pulley, the chain and the cage.
	for side in [-1.0, 1.0]:
		_box("wood", at, Vector3(side * 1.45, 1.15, -0.2), Vector3(0.18, 2.3, 0.18), WOOD.darkened(0.08), 0.012)
		_rod("wood", at, Vector3(side * 1.45, 1.7, -0.2), Vector3(side * 1.0, 2.25, -0.2), 0.1, WOOD)
	_box("wood", at, Vector3(0, 2.3, -0.2), Vector3(3.1, 0.18, 0.2), WOOD_LIGHT.darkened(0.1), 0.012)
	_frustum("iron", at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 2.12, -0.24)), 10, 0.12, 0.12, 0.08, IRON.lightened(0.1), 0.0, true, true)
	for k in range(9):
		_box("iron", at * Transform3D(Basis(Vector3.UP, PI * 0.5 * float(k % 2)), Vector3(0.0, 2.02 - 0.1 * float(k), -0.2)), Vector3.ZERO, Vector3(0.03, 0.09, 0.06), STEEL.darkened(0.3))
	var cage := at * Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.0, 0.85, -0.2))
	for k in range(4):
		var angle: float = TAU * float(k) / 4.0
		_rod("iron", cage, Vector3(0, 0.3, 0), Vector3(cos(angle) * 0.16, 0.16, sin(angle) * 0.16), 0.02, IRON.lightened(0.15))
		_box("iron", cage, Vector3(cos(angle) * 0.16, 0.0, sin(angle) * 0.16), Vector3(0.02, 0.32, 0.02), IRON.lightened(0.15))
	_frustum("iron", cage * Transform3D(Basis(), Vector3(0, -0.16, 0)), 8, 0.17, 0.17, 0.02, IRON, 0.0, true, true)
	## A die in the cage, too small to read its numerals at this distance: the solid and its edge.
	var caged: Node3D = DiceStyle.prop({"shape": "D6"})
	for label in caged.find_children("*", "Label3D", true, false):
		label.free()
	caged.scale = Vector3.ONE * 0.16 * _scale / 1.1547
	caged.rotation = Vector3(0.3, 0.5, 0.0)
	caged.position = _scaled(cage * Vector3(0, -0.03, 0))
	add_child(caged)
	_haze("smoke", Color("e0f0c8"), Vector3(0.2, 0.4, 0.0), 3.0)
	_haze("bubbling", VAT_GLOW, Vector3(-0.2, 0.15, 0.1), 1.4)
	var glow: OmniLight3D = _lamp(Vector3(0, 0.6, 0.4), VAT_GLOW, 2.6, 5.0, 0.12, 0.8)
	_parts.glow = glow
	_tint(molten, VAT_GLOW)
	_work_light(_tone, Vector3(0, 0.8, 0), 0.1, 2.6)

func _vat_state(_was: Dictionary) -> void:
	## The vat's glow in the color of the material in it tonight, where it is told.
	var tone: Color = VAT_GLOW
	var material: String = str(_state.get("material", ""))
	if not material.is_empty():
		var made: Dictionary = DiceIcons.material_palette(material)
		if made.has("body"):
			tone = Color(made.body).lightened(0.15)
	_tint(_parts.molten, tone)
	(_parts.glow as OmniLight3D).light_color = tone

# --- The Hollow ------------------------------------------------------------------------------------

func _build_hollow() -> void:
	## A hole with no bottom, rimmed by tilted stones taller at the back, a thin violet light at
	## its lip and motes rising out of the dark.
	var at := Transform3D()
	var rock := Color("3a3548")
	var violet := Color("8b7dff")
	_frustum("void", at * Transform3D(Basis(), Vector3(0, 0.01, 0)), 14, 1.05, 1.05, 0.01, Color.BLACK, 0.0, true, false)
	var count: int = 13
	for k in range(count):
		var angle: float = TAU * float(k) / float(count)
		var back: float = clampf(- sin(angle), 0.0, 1.0)
		var tall: float = 0.25 + 0.55 * back + _rng.randf_range(0.0, 0.15)
		var spot := Vector3(cos(angle) * 1.28, tall * 0.4, sin(angle) * 1.18)
		var tilt := Basis(Vector3(- sin(angle), 0.0, cos(angle)).normalized(), -0.22)
		_box("stone", at * Transform3D(tilt * Basis(Vector3.UP, - angle), spot), Vector3.ZERO, Vector3(0.32, tall, 0.42), rock.lightened(_rng.randf_range(-0.06, 0.1)), 0.04)
	for k in range(28):
		var angle: float = TAU * float(k) / 28.0
		var a := Vector3(cos(angle) * 1.06, 0.03, sin(angle) * 1.06)
		var b := Vector3(cos(angle + TAU / 28.0) * 1.06, 0.03, sin(angle + TAU / 28.0) * 1.06)
		_rod("glow", at, a, b, 0.05, violet)
	_haze("spores", violet.lightened(0.3), Vector3(0, 0.3, 0), 2.6)
	_haze("spores", Color("c8b8ff"), Vector3(0.3, 0.6, -0.2), 2.0)
	var deep: OmniLight3D = _lamp(Vector3(0, 0.3, 0.4), violet, 1.6, 4.0, 0.0)
	_pulses.append({"light": deep, "energy": 1.6, "speed": 0.7, "depth": 0.5})
	_work_light(_tone, Vector3(0, 0.3, 0), 0.25, 1.8)

# --- A Stray ---------------------------------------------------------------------------------------

## How big each stray stands, by its scene's own size (a fight stands it bigger and nearer).
const STRAY_SIZE: Dictionary = {"RAIL_RAT": 1.7, "CAVE_CRAYFISH": 1.6, "ECHO_SPRITE": 1.1, "PUFFBALL": 1.3,
	"SLAG_HOUND": 1.3, "GILDED_MAGPIE": 1.4, "RIFTLING_SWARM": 1.05}
## Where it stands caught (in the body's units), and where it lands once it is free.
const STRAY_AT := Vector3(-0.15, 0.0, 0.05)
const STRAY_FREE := Vector3(-0.95, 0.0, 0.75)

func _build_stray() -> void:
	## An old snare: a stake driven into the floor, its wire run to a noose round the stray's
	## leg, the bait stone it went for just out of reach, and the floor scuffed where it pulled.
	var at := Transform3D()
	var stake := at * Transform3D(Basis(Vector3.BACK, -0.12), Vector3(0.62, 0.0, -0.3))
	_box("wood", stake, Vector3(0, 0.28, 0), Vector3(0.09, 0.56, 0.09), WOOD_LIGHT.darkened(0.1), 0.006)
	_frustum("wood", stake * Transform3D(Basis(), Vector3(0, -0.12, 0)), 4, 0.001, 0.07, 0.14, WOOD_DARK, PI * 0.25, false, false)
	_box("iron", stake, Vector3(0, 0.46, 0), Vector3(0.11, 0.04, 0.11), IRON.lightened(0.1))
	for index in range(7):
		var angle: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(0.25, 0.6)
		_box("stone", at * Transform3D(Basis(Vector3.UP, angle), STRAY_AT + Vector3(cos(angle) * r, 0.005, sin(angle) * r * 0.7)), Vector3.ZERO, Vector3(0.22, 0.01, 0.05), Color("3a322c"))
	_lump("stone", at, Vector3(0.25, 0.07, 0.55), 0.09, Color("8a7fb0"), Vector3(1.1, 0.8, 1.0))
	_lump("glow", at, Vector3(0.27, 0.12, 0.58), 0.03, Color("c8b8ff"), Vector3(1.0, 0.6, 1.0))
	_commit(body)
	## The noose, round the leg, and the wire to the stake, in a node of its own to spring open.
	var loop := Node3D.new()
	loop.position = STRAY_AT + Vector3(0.18, 0.05, 0.05)
	body.add_child(loop)
	var wire := Color("a8b0ba")
	var points: Array = []
	for k in range(11):
		var angle: float = TAU * float(k) / 10.0
		points.append(Vector3(cos(angle) * 0.16, 0.04 * sin(angle * 2.0), sin(angle) * 0.11))
	for k in range(10):
		_rod("steel", Transform3D(), points[k], points[k + 1], 0.022, wire)
	_rod("steel", Transform3D(), points[0], Vector3(0.36, 0.0, -0.2), 0.02, wire)
	_commit(loop)
	_parts.loop = loop
	_box("steel", at, Vector3(0.55, 0.04, -0.27), Vector3(0.3, 0.018, 0.018), wire)
	_rod("steel", at, Vector3(STRAY_AT.x + 0.54, 0.05, STRAY_AT.z - 0.15), Vector3(0.6, 0.42, -0.3), 0.02, wire)
	_work_light(_tone, Vector3(-0.2, 0.4, 0.1), 0.12, 2.8)

func _stray_state(was: Dictionary) -> void:
	var key: String = str(_state.get("creature", ""))
	if key.is_empty():
		key = _mine_stray(str(_state.get("mine", "")))
	if key != str(_parts.get("creature_key", "")):
		_place_stray(key)
	if bool(_state.get("freed", false)) and not bool(was.get("freed", false)) and not _busy:
		_stray_freed_pose()

static func _mine_stray(mine: String) -> String:
	## The stray a mine has (content `pets.roster`), the Rail Rat where none is said.
	var roster: Variant = DeepContent.section("pets").get("roster", {})
	if roster is Dictionary:
		for key in roster:
			if str((roster[key] as Dictionary).get("mine", "")) == mine:
				return str(key)
	return "RAIL_RAT"

func _place_stray(key: String) -> void:
	var old: Variant = _parts.get("creature", null)
	if old is Node and is_instance_valid(old):
		(old as Node).queue_free()
	var creature: CrystalCreature = CrystalCreature.make(key)
	creature.scale *= float(STRAY_SIZE.get(key, 0.9))
	var freed: bool = bool(_state.get("freed", false))
	creature.position = _scaled(STRAY_FREE if freed else STRAY_AT)
	## Its floor is the room's, asked where it stands in the room (it stands in this node).
	var me: Node3D = self
	creature.ground = func(x: float, z: float) -> float:
		return float(_ground.call(x + me.position.x, z + me.position.z)) if _ground.is_valid() else me.position.y
	add_child(creature)
	creature.rest_position = creature.position
	_parts.creature = creature
	_parts.creature_key = key

func _stray_freed_pose() -> void:
	var loop: Node3D = _parts.loop
	loop.scale = Vector3(1.9, 0.6, 1.9)
	loop.rotation = Vector3(0, 0.6, 0)
	var creature: Variant = _parts.get("creature", null)
	if creature is CrystalCreature and is_instance_valid(creature):
		(creature as CrystalCreature).rest_position = _scaled(STRAY_FREE)

func release(done: Callable = Callable()) -> void:
	## The stray goes free: the snare springs open and it hops out of it, toward the party.
	if card != "STRAY":
		if done.is_valid():
			done.call()
		return
	_state.freed = true
	if not _live():
		_stray_freed_pose()
		_finish(done)
		return
	_busy = true
	DeepAudio.play("pet_free")
	var loop: Node3D = _parts.loop
	var creature: Variant = _parts.get("creature", null)
	var f: Node3D = _fx()
	if f != null:
		f.sparks(_at(loop.position), Color("d8e0ea"), 16, 3.0, 0.45, 0.04)
		f.puff(_at(loop.position), Color("8a7a66"), 8, 0.5, 0.8, 0.3)
	var tween := create_tween()
	tween.tween_property(loop, "scale", Vector3(1.9, 0.6, 1.9), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(loop, "rotation", Vector3(0, 0.6, 0), 0.18)
	if creature is CrystalCreature and is_instance_valid(creature):
		var pet: CrystalCreature = creature
		var from: Vector3 = pet.rest_position
		var to: Vector3 = _scaled(STRAY_FREE)
		var mid: Vector3 = from.lerp(to, 0.62)
		pet.flash(2.2)
		## Two hops: a long one out of the snare, and a short one to stand and look at you.
		tween.tween_method(func(t: float) -> void:
			if is_instance_valid(pet):
				pet.rest_position = from.lerp(mid, t) + Vector3(0, sin(t * PI) * 1.2, 0), 0.0, 1.0, 0.5).set_delay(0.05)
		tween.tween_callback(func() -> void:
			if _fx() != null and is_instance_valid(pet):
				_fx().puff(pet.global_position + Vector3(0, 0.1, 0), Color("8a7a66"), 8, 0.6, 0.8, 0.3))
		tween.tween_method(func(t: float) -> void:
			if is_instance_valid(pet):
				pet.rest_position = mid.lerp(to, t) + Vector3(0, sin(t * PI) * 0.35, 0), 0.0, 1.0, 0.26)
		tween.tween_callback(func() -> void:
			if _fx() != null and is_instance_valid(pet):
				_fx().rise(pet.global_position + Vector3(0, 0.3, 0), GOLD, 22, 0.5, 1.2)
				_fx().stars(pet.global_position + Vector3(0, pet._own_height() * pet.scale.y + 0.2, 0), GOLD, 1.0, 0.4))
	tween.tween_interval(0.5)
	tween.tween_callback(_finish.bind(done))

# --- The Jeweled Lock ------------------------------------------------------------------------------

const LOCK_W: float = 1.7
const LOCK_H: float = 0.88
const LOCK_D: float = 1.0
const LOCK_RISE: float = 0.38
const BRASS := Color("a8823a")

func _build_lock() -> void:
	## An iron-banded strongbox on a shelf of rock: a brass plate on its front with a keyhole for
	## each seat in a row, and over them the gem, set in the lock in its bezel. The lid is hinged
	## at the back, to open; the keys stand in their holes once they are turned.
	var at := Transform3D()
	var rock := Color("625a52")
	_box("stone", at, Vector3(0, LOCK_RISE * 0.5, 0), Vector3(2.3, LOCK_RISE, 1.4), rock, 0.05)
	for index in range(6):
		var angle: float = TAU * float(index) / 6.0 + 0.3
		_lump("stone", at, Vector3(cos(angle) * 1.05, LOCK_RISE * 0.35, sin(angle) * 0.62), 0.32, rock.lightened(0.06), Vector3(1.3, 0.9, 1.0))
	var box := at * Transform3D(Basis(Vector3.UP, -0.12), Vector3(0, LOCK_RISE, 0))
	_box("wood", box, Vector3(0, LOCK_H * 0.5, 0), Vector3(LOCK_W, LOCK_H, LOCK_D), WOOD_LIGHT.darkened(0.05), 0.008)
	for k in range(3):
		_box("wood", box, Vector3(0, 0.14 + 0.28 * float(k), LOCK_D * 0.5 + 0.005), Vector3(LOCK_W - 0.04, 0.02, 0.01), WOOD_DARK)
	for x in [-0.62, 0.62]:
		_box("iron", box, Vector3(x, LOCK_H * 0.5, 0), Vector3(0.14, LOCK_H + 0.02, LOCK_D + 0.04), IRON.lightened(0.15))
		for y in [0.12, LOCK_H - 0.12]:
			_lump("steel", box, Vector3(x, y, LOCK_D * 0.5 + 0.03), 0.025, STEEL)
	_box("iron", box, Vector3(0, 0.05, 0), Vector3(LOCK_W + 0.04, 0.1, LOCK_D + 0.04), IRON.lightened(0.1))
	## The lock plate, the bezel the gem sits in, and the hasp over it from the lid.
	_box("steel", box, Vector3(0, LOCK_H * 0.48, LOCK_D * 0.5 + 0.02), Vector3(0.78, 0.66, 0.04), BRASS.darkened(0.1), 0.004)
	_frustum("steel", box * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, LOCK_H * 0.6, LOCK_D * 0.5 + 0.04)), 10, 0.19, 0.16, 0.06, BRASS, 0.0, true, false, BRASS.darkened(0.4))
	_commit(body)
	_parts.box = box
	## The lid, hinged along the back of the box.
	var hinge := Node3D.new()
	hinge.transform = Transform3D(box.basis, box * Vector3(0, LOCK_H, - LOCK_D * 0.5))
	body.add_child(hinge)
	var lid := Transform3D(Basis(), Vector3(0, 0, LOCK_D * 0.5))
	_box("wood", lid, Vector3(0, 0.15, 0), Vector3(LOCK_W + 0.06, 0.3, LOCK_D + 0.06), WOOD_LIGHT.darkened(0.15), 0.008)
	_box("wood", lid, Vector3(0, 0.31, 0), Vector3(LOCK_W - 0.1, 0.04, LOCK_D - 0.16), WOOD.darkened(0.05))
	for x in [-0.62, 0.62]:
		_box("iron", lid, Vector3(x, 0.15, 0), Vector3(0.14, 0.33, LOCK_D + 0.1), IRON.lightened(0.15))
	_box("iron", lid, Vector3(0, -0.02, LOCK_D * 0.5 + 0.05), Vector3(0.2, 0.28, 0.04), IRON.lightened(0.2))
	_commit(hinge)
	_parts.lid = hinge
	var holes := Node3D.new()
	body.add_child(holes)
	_parts.holes = holes
	var glint := OmniLight3D.new()
	glint.light_color = GOLD
	glint.light_energy = 0.0
	glint.omni_range = 4.0
	glint.shadow_enabled = false
	glint.position = _scaled(box * Vector3(0, LOCK_H + 0.4, 0.2))
	add_child(glint)
	_parts.inside = glint
	_lamp(box * Vector3(0, LOCK_H * 0.7, LOCK_D * 0.5 + 0.8), Color("ffe6c0"), 0.9, 2.6, 0.0)
	_work_light(_tone, Vector3(0, LOCK_RISE + 0.5, 0), 0.12, 2.8)

func _lock_state(was: Dictionary) -> void:
	var stone: Dictionary = _state.get("stone", {})
	if stone != was.get("stone", {}) or not _parts.has("gem"):
		_set_lock_gem(stone)
	var seats: int = clampi(int(_state.get("seats", 2)), 1, 4)
	var turned: int = clampi(int(_state.get("turned", 0)), 0, seats)
	if seats != int(was.get("seats", -1)) or turned != int(was.get("turned", -1)):
		_lay_keys(seats, turned)
	if not _busy:
		(_parts.lid as Node3D).rotation.x = -1.95 if bool(_state.get("open", false)) else 0.0
		(_parts.inside as OmniLight3D).light_energy = 1.4 if bool(_state.get("open", false)) else 0.0
		var gem: Variant = _parts.get("gem", null)
		if gem is Node3D and is_instance_valid(gem):
			(gem as Node3D).visible = not bool(_state.get("jammed", false))
			if bool(_state.get("cracked", false)) and not bool((gem as Node3D).get_meta("cracked", false)):
				_dull_gem(gem)

func _set_lock_gem(stone: Dictionary) -> void:
	var old: Variant = _parts.get("gem", null)
	if old is Node and is_instance_valid(old):
		(old as Node).queue_free()
	_parts.erase("gem")
	if stone.is_empty():
		return
	var gem: Node3D = GemMesh.solid(stone)
	var box: Transform3D = _parts.box
	gem.scale = Vector3.ONE * 0.46 / float(gem.get_meta("extent", 1.0))
	gem.transform = Transform3D(box.basis * Basis(Vector3.RIGHT, PI * 0.5 - 0.15), box * Vector3(0, LOCK_H * 0.6, LOCK_D * 0.5 + 0.12)).scaled_local(gem.scale)
	body.add_child(gem)
	_parts.gem = gem
	_parts.gem_rest = gem.transform

func _dull_gem(gem: Node3D) -> void:
	## Cracked in its setting: its fire out, gone grey, a split across its face.
	gem.set_meta("cracked", true)
	for child in gem.get_children():
		if child is MeshInstance3D:
			var shape: MeshInstance3D = child
			if shape.material_override is StandardMaterial3D:
				var dull: StandardMaterial3D = (shape.material_override as StandardMaterial3D).duplicate()
				dull.albedo_color = dull.albedo_color.darkened(0.55).lerp(Color(0.3, 0.3, 0.34, dull.albedo_color.a), 0.5)
				dull.emission_energy_multiplier *= 0.12
				shape.material_override = dull
			shape.material_overlay = null
		elif child is Light3D:
			(child as Light3D).light_energy = 0.0
	var crack := MeshInstance3D.new()
	var surface := Lowpoly.begin()
	var split: Array = [Vector3(-0.5, 0.05, 0.3), Vector3(-0.15, 0.05, 0.05), Vector3(0.05, 0.05, 0.25), Vector3(0.5, 0.05, -0.2)]
	for k in range(split.size() - 1):
		var a: Vector3 = split[k]
		var b: Vector3 = split[k + 1]
		var side: Vector3 = (b - a).cross(Vector3.UP).normalized() * 0.04
		Lowpoly.quad(surface, a - side, b - side, b + side, a + side, Color("0a0a10"), Vector3.UP)
	crack.mesh = surface.commit()
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	crack.material_override = ink
	crack.scale = Vector3.ONE * float(gem.get_meta("extent", 1.0)) * 0.9
	gem.add_child(crack)

func _key_mesh() -> ArrayMesh:
	## A key seen from its bow: a ring and its shank, pointing into the lock.
	if _parts.has("key_mesh"):
		return _parts.key_mesh
	var keep: Dictionary = _surfaces
	_surfaces = {}
	_frustum("steel", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.2)), 8, 0.085, 0.085, 0.03, Color("dfe6ee"), 0.0, true, true, Color("3a3f48"))
	_box("steel", Transform3D(), Vector3(0, 0, 0.09), Vector3(0.03, 0.03, 0.2), Color("c8d0da"))
	_box("steel", Transform3D(), Vector3(0.0, 0.06, 0.02), Vector3(0.035, 0.06, 0.035), Color("c8d0da"))
	var mesh: ArrayMesh = (_surfaces.steel as SurfaceTool).commit()
	_surfaces = keep
	_parts.key_mesh = mesh
	_parts.key_material = _material("steel")
	return mesh

func _lay_keys(seats: int, turned: int) -> void:
	## A keyhole a seat in a row under the gem; a key stands in each one already turned.
	var holes: Node3D = _parts.holes
	for child in holes.get_children():
		child.queue_free()
	var box: Transform3D = _parts.box
	var keep: Dictionary = _surfaces
	_surfaces = {}
	var keys: Array = []
	for k in range(seats):
		var x: float = lerpf(-0.24, 0.24, float(k) / maxf(1.0, float(seats - 1))) if seats > 1 else 0.0
		var spot: Vector3 = Vector3(x, LOCK_H * 0.27, LOCK_D * 0.5 + 0.045)
		_frustum("void", box * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), spot), 8, 0.035, 0.035, 0.006, Color.BLACK, 0.0, true, false)
		_box("void", box, spot + Vector3(0, -0.05, 0.003), Vector3(0.025, 0.08, 0.006), Color.BLACK)
		var key := MeshInstance3D.new()
		key.mesh = _key_mesh()
		key.material_override = _parts.key_material
		key.transform = Transform3D(box.basis, box * (spot + Vector3(0, 0, 0.005)))
		key.visible = k < turned
		if k < turned:
			key.rotate_object_local(Vector3.BACK, PI * 0.5)
		key.set_meta("turned", k < turned)
		keys.append(key)
	_commit(holes)
	for key in keys:
		holes.add_child(key)
	_surfaces = keep
	_parts.keys = keys

func open(done: Callable = Callable()) -> void:
	## Every key turns, one after another, and the lid comes up on a glint of pyrite.
	if card != "JEWELED_LOCK":
		if done.is_valid():
			done.call()
		return
	_state.open = true
	_state.turned = int(_state.get("seats", 2))
	if not _live():
		_lay_keys(int(_state.get("seats", 2)), int(_state.turned))
		(_parts.lid as Node3D).rotation.x = -1.95
		_finish(done)
		return
	_busy = true
	var tween := create_tween()
	var keys: Array = _parts.get("keys", [])
	for index in range(keys.size()):
		var key: MeshInstance3D = keys[index]
		if bool(key.get_meta("turned", false)):
			continue
		var rest: Transform3D = key.transform
		tween.tween_callback(func() -> void:
			key.visible = true
			key.transform = rest.translated_local(Vector3(0, 0, 0.12)))
		tween.tween_property(key, "transform", rest, 0.12).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void:
			DeepAudio.play("lock_key", {"pitch": 1.0 + 0.06 * float(index), "gap": 0.0})
			if _fx() != null:
				_fx().sparks(key.global_position, BRASS.lightened(0.3), 6, 1.5, 0.25, 0.03))
		tween.tween_method(func(a: float) -> void:
			key.transform = rest.rotated_local(Vector3.BACK, a), 0.0, PI * 0.5, 0.16)
		tween.tween_interval(0.1)
	tween.tween_callback(func() -> void:
		DeepAudio.play("lock_open")
		var f: Node3D = _fx()
		var box: Transform3D = _parts.box
		if f != null:
			var mouth: Vector3 = _at(box * Vector3(0, LOCK_H + 0.2, 0.1))
			f.glow_burst(mouth, GOLD, 2.6, 0.6)
			f.rise(mouth, GOLD, 34, 0.6, 1.4)
			f.sparks(mouth, Color("ffe08a"), 26, 3.0, 0.7, 0.05)
			f.stars(mouth + Vector3(0, 0.4, 0), GOLD, 1.3, 0.6))
	tween.tween_property(_parts.lid, "rotation:x", -1.95, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_parts.inside, "light_energy", 3.2, 0.2)
	tween.tween_property(_parts.inside, "light_energy", 1.4, 0.6)
	tween.tween_callback(_finish.bind(done))

func jam(done: Callable = Callable()) -> void:
	## One pried: the gem is worked out of its setting and goes, and the box jams on the rest.
	if card != "JEWELED_LOCK":
		if done.is_valid():
			done.call()
		return
	_state.jammed = true
	var gem: Variant = _parts.get("gem", null)
	if not _live() or not (gem is Node3D and is_instance_valid(gem)):
		if gem is Node3D and is_instance_valid(gem):
			(gem as Node3D).visible = false
		_finish(done)
		return
	_busy = true
	var stone: Node3D = gem
	var rest: Transform3D = _parts.gem_rest
	var tone: Color = GemMesh.tint(_state.get("stone", {}))
	DeepAudio.play("lock_pry")
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		stone.transform = rest.translated(Vector3(sin(t * 60.0) * 0.015, 0, 0) * (1.0 - t * 0.3)), 0.0, 1.0, 0.45)
	tween.tween_callback(func() -> void:
		if _fx() != null:
			_fx().sparks(stone.global_position, tone.lightened(0.3), 18, 3.0, 0.5, 0.05)
			_fx().glow_burst(stone.global_position, tone, 1.6, 0.4))
	## Out of its setting and up toward whoever pried it, dwindling as it goes.
	tween.tween_method(func(t: float) -> void:
		var out: float = 1.0 - pow(1.0 - t, 2.0)
		var moved: Transform3D = rest.translated(Vector3(0.25, 0.9, 1.1) * out)
		stone.transform = Transform3D(moved.basis.scaled(Vector3.ONE * maxf(0.001, 1.0 - t * t)), moved.origin), 0.0, 1.0, 0.4)
	tween.tween_callback(func() -> void:
		stone.visible = false
		DeepAudio.play("lock_jam")
		if _fx() != null:
			var box: Transform3D = _parts.box
			_fx().puff(_at(box * Vector3(0, 0.2, LOCK_D * 0.6)), Color("8a7a66"), 12, 0.8, 1.0, 0.3)
			_fx().sparks(_at(box * Vector3(0, LOCK_H * 0.3, LOCK_D * 0.55)), STEEL, 10, 2.0, 0.3, 0.04))
	## The lid jumps on its hasp and slams back, held fast.
	tween.tween_method(func(t: float) -> void:
		(_parts.lid as Node3D).rotation.x = - sin(t * PI) * 0.09
		body.position.x = sin(t * 50.0) * 0.012 * (1.0 - t), 0.0, 1.0, 0.4)
	tween.tween_callback(func() -> void:
		body.position.x = 0.0)
	tween.tween_interval(0.3)
	tween.tween_callback(_finish.bind(done))

func crack_gem(done: Callable = Callable()) -> void:
	## Two or more pried: the gem cracks in its setting, its light going out.
	if card != "JEWELED_LOCK":
		if done.is_valid():
			done.call()
		return
	_state.cracked = true
	var gem: Variant = _parts.get("gem", null)
	if not (gem is Node3D and is_instance_valid(gem)):
		_finish(done)
		return
	if not _live():
		_dull_gem(gem)
		_finish(done)
		return
	_busy = true
	var stone: Node3D = gem
	var tone: Color = GemMesh.tint(_state.get("stone", {}))
	DeepAudio.play("lock_crack")
	var f: Node3D = _fx()
	if f != null:
		f.glow_burst(stone.global_position, Color.WHITE, 1.8, 0.3)
		f.shards(stone.global_position, tone, 10, 2.5, 0.07, 0.9)
		f.flash(stone.global_position + Vector3(0, 0, 0.5), tone, 3.0, 4.0, 0.3, 0.8)
	_dull_gem(stone)
	var rest: Transform3D = _parts.gem_rest
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		stone.transform = rest.translated(Vector3(sin(t * 70.0) * 0.012 * (1.0 - t), 0, 0)), 0.0, 1.0, 0.35)
	tween.tween_interval(0.5)
	tween.tween_callback(_finish.bind(done))

# --- The Oath Stone --------------------------------------------------------------------------------

const OATH_ROWS: int = 5
const OATH_GOLD := Color("ffcf6a")

func _build_oath() -> void:
	## A standing stone, taller than a delver and leaning a little, its face cut with lines of
	## old promises; the vows sworn here burn gold in it, and one old kept one still glows.
	var at := Transform3D()
	var rock := Color("48434f")
	for index in range(7):
		var angle: float = TAU * float(index) / 7.0
		_lump("stone", at, Vector3(cos(angle) * 0.6, 0.1, sin(angle) * 0.4), _rng.randf_range(0.14, 0.24), rock.darkened(0.05), Vector3(1.2, 0.7, 1.0))
	var outline := PackedVector2Array([Vector2(-0.48, 0.0), Vector2(0.5, 0.0), Vector2(0.56, 1.1), Vector2(0.44, 2.1), Vector2(0.18, 2.62),
		Vector2(-0.22, 2.5), Vector2(-0.46, 1.9), Vector2(-0.54, 0.9)])
	var stone := at * Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, -0.05), Vector3(0, 0.0, 0))
	_extrude("stone", stone, outline, PackedFloat32Array([0.22, 0.22, 0.22, 0.2, 0.15, 0.16, 0.2, 0.22]), rock)
	_commit(body)
	_parts.oath_face = stone
	var vows := Node3D.new()
	body.add_child(vows)
	_parts.vows = vows
	var light: OmniLight3D = _lamp(stone * Vector3(0, 1.6, 0.9), OATH_GOLD, 0.6, 3.6, 0.0)
	_parts.oath_light = light
	_work_light(_tone, Vector3(0, 1.3, 0), 0.12, 1.9)

func _oath_state(was: Dictionary) -> void:
	var sworn: int = clampi(int(_state.get("vows", 0)), 0, OATH_ROWS)
	var had: int = int(was.get("vows", -1))
	if sworn == had:
		return
	var holder: Node3D = _parts.vows
	for child in holder.get_children():
		child.queue_free()
	var face: Transform3D = _parts.oath_face
	var keep: Dictionary = _surfaces
	_surfaces = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	for row in range(OATH_ROWS):
		var y: float = 2.02 - 0.27 * float(row)
		var width: float = [0.42, 0.62, 0.7, 0.64, 0.56][row]
		var lit: bool = row < sworn
		var kept: bool = row == OATH_ROWS - 1 and not lit
		var key: String = "glow" if lit else ("ember" if kept else "dim")
		var tone: Color = OATH_GOLD if lit else (OATH_GOLD.darkened(0.35) if kept else Color("2a2630"))
		var line := face * Transform3D(Basis(), Vector3(- width * 0.5, y, 0.0))
		var x: float = 0.0
		while x < width:
			var z: float = _oath_depth(y) + 0.006
			var tall: float = rng.randf_range(0.1, 0.15)
			_box(key, line, Vector3(x, 0, z), Vector3(0.026, tall, 0.012), tone)
			match rng.randi() % 3:
				0: _box(key, line * Transform3D(Basis(Vector3.BACK, 0.8), Vector3(x + 0.03, 0.0, z)), Vector3.ZERO, Vector3(0.02, 0.09, 0.012), tone)
				1: _box(key, line, Vector3(x + 0.03, tall * 0.35, z), Vector3(0.07, 0.02, 0.012), tone)
			x += rng.randf_range(0.07, 0.11)
	_commit(holder)
	_surfaces = keep
	var light: OmniLight3D = _parts.oath_light
	light.light_energy = 0.6 + 1.1 * float(sworn)
	if had >= 0 and sworn > had and _live() and _fx() != null:
		var spot: Vector3 = _at(face * Vector3(0, 2.02 - 0.27 * float(sworn - 1), 0.4))
		_fx().glow_burst(spot, OATH_GOLD, 2.0, 0.5)
		_fx().rise(spot, OATH_GOLD, 24, 0.5, 1.3)
		var t := create_tween()
		t.tween_property(light, "light_energy", 4.0, 0.12)
		t.tween_property(light, "light_energy", light.light_energy, 0.8)

static func _oath_depth(_y: float) -> float:
	## How far out the stone's face stands where the vows are cut: a hair proud of it.
	return 0.222

# --- A Delver Coming Up ----------------------------------------------------------------------------

func _build_delver() -> void:
	## By a run of rail on its sleepers, a delver's pack set down against a rock: a bedroll on
	## top, a pick lashed to its side, the charm on its strap in their Birthstone's color, and
	## their lantern lit on the ground beside it. The delver is off the page: a portrait, not here.
	var at := Transform3D()
	var rail := at * Transform3D(Basis(Vector3.UP, 0.45), Vector3(0.2, 0.0, -0.75))
	for k in range(6):
		_box("wood", rail, Vector3(-1.5 + 0.6 * float(k), 0.04, 0), Vector3(0.16, 0.08, 0.9), Lowpoly.shade(WOOD, _rng, 0.12), 0.01)
	for z in [-0.3, 0.3]:
		_box("iron", rail, Vector3(0, 0.11, z), Vector3(3.4, 0.07, 0.06), IRON.lightened(0.25))
	_lump("stone", at, Vector3(-0.6, 0.22, -0.2), 0.32, Color("6d655c"), Vector3(1.2, 0.8, 1.0))
	## The pack, leaning back on the rock.
	var pack := at * Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, -0.28), Vector3(-0.45, 0.0, 0.12))
	var canvas := Color("5e4630")
	_box("cloth", pack, Vector3(0, 0.33, 0), Vector3(0.52, 0.64, 0.3), canvas, 0.04)
	_frustum("cloth", pack * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.26, 0.64, 0.0)), 6, 0.15, 0.15, 0.52, canvas.lightened(0.05), 0.0, false, false)
	_box("cloth", pack, Vector3(0, 0.56, 0.13), Vector3(0.54, 0.24, 0.08), canvas.darkened(0.15), 0.025)
	for side in [-1.0, 1.0]:
		_box("cloth", pack, Vector3(side * 0.3, 0.24, 0.02), Vector3(0.1, 0.26, 0.22), canvas.lightened(0.06), 0.01)
		_box("cloth", pack, Vector3(side * 0.14, 0.38, 0.16), Vector3(0.05, 0.56, 0.02), Color("3e2c1e"))
	_frustum("cloth", pack * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.34, 0.76, -0.02)), 8, 0.12, 0.12, 0.68, Color("55705a"), PI / 8.0, true, true, Color("6d8a6f"))
	_box("cloth", pack, Vector3(0, 0.76, -0.02), Vector3(0.04, 0.26, 0.26), Color("3e2c1e"))
	## A pick lashed to its side.
	_rod("wood", pack, Vector3(0.36, 0.05, -0.05), Vector3(0.36, 0.95, -0.05), 0.04, WOOD_LIGHT)
	_box("iron", pack * Transform3D(Basis(Vector3.FORWARD, 0.1), Vector3(0.36, 0.95, -0.05)), Vector3.ZERO, Vector3(0.06, 0.06, 0.42), IRON.lightened(0.15))
	## The charm on its strap, in the delver's color (set by `set_state`).
	_rod("cloth", pack, Vector3(0.14, 0.52, 0.18), Vector3(0.12, 0.36, 0.24), 0.012, Color("2a2018"))
	_gem("tinted", pack * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.3), Vector3(0.12, 0.33, 0.25)), 0.075, Color.WHITE)
	var charm: Node3D = _tinted_node("Charm")
	_parts.charm = charm
	_parts.charm_light = _lamp(pack * Vector3(0.12, 0.33, 0.5), Color.WHITE, 0.9, 1.8, 0.0)
	_lantern(at * Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.45, 0.0, 0.4)), 2.0)
	_lump("cloth", at, Vector3(0.05, 0.06, 0.55), 0.09, Color("6a6a70"), Vector3(1.0, 0.7, 1.4))
	_work_light(_tone, Vector3(-0.2, 0.5, 0), 0.12, 2.6)
	_delver_state({})

func _delver_state(_was: Dictionary) -> void:
	var tone: Color = Color("ffd27a")
	var key: String = str(_state.get("character", ""))
	if not key.is_empty():
		var hue: String = str(DeepContent.character(key).get("birthstone", {}).get("hue", ""))
		if hue.is_valid_html_color():
			tone = Color(hue).lightened(0.25)
	if _parts.has("charm"):
		_tint(_parts.charm, tone)
		(_parts.charm_light as OmniLight3D).light_color = tone
