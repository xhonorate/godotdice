extends Node3D
## The Rift's door (round 11, the owner's KD_A, December 9, 2026; docs/RUN_SHAPE.md "The Rift's
## door"): a grand doorway in the far wall of the last mine's final boss hall, standing where
## the way into the Rift would be. Two pillars and a lintel in the hall's own stone; two leaves
## of dark stone meeting at a jagged seam; the Rift's mark as a medallion in the lintel; three
## bevelled recesses, each cut to its keystone's silhouette and lit faintly in its mine's color,
## in the order the run met them: the first in the left pillar, the second in the lintel over
## the medallion, the third in the right pillar; and a carved channel from each down or across
## to the medallion, which fills with that mine's light as its keystone is set.
##
## Everything is built once, with the room (MineStage `_build_door`), in the poster look: the
## stone is the room's cel material in the room's palette, the glow is unshaded, the ink is the
## post pass's. The scene that opens it (or is refused by it) drives it through the setters at
## the bottom (`view/run/rift_scene.gd`); `rest()` puts it back as it stood.
##
## Door space: the foot of the opening's middle is the origin, the door faces +z (into the
## hall), metres.

const Lowpoly = preload("res://view/battle/lowpoly.gd")
const RoomLook = preload("res://view/battle/room_look.gd")
const KeystoneMarks = preload("res://view/run/keystone_marks.gd")

## The opening the leaves fill, and the frame round it.
const OPEN_W := 3.6
const OPEN_H := 3.4
const PILLAR_IN := 1.8
const PILLAR_OUT := 3.2
const LINTEL_HALF := 3.5
const LINTEL_TOP := 4.55
## The plane the pillars' and the lintel's faces stand in, and how deep the frame goes back.
const FRONT := 0.5
const BACK := -0.6
## The leaves: their faces stand back from the frame's.
const LEAF_FRONT := 0.08
const LEAF_BACK := -0.24
const SEAM_GAP := 0.03
## How far the leaves part, each, when the door opens.
const PART := 1.3
## The medallion: the Rift's mark, in the lintel.
const MEDALLION := Vector2(0.0, 3.98)
const MEDALLION_R := 0.44
## A keystone, and the plaque its recess is cut in: how tall, how deep, how proud.
const KEY_TALL := 0.66
const KEY_THICK := 0.11
const PLAQUE_DEPTH := 0.09
## The recesses' middles on the door's face, in route order.
const RECESS: Array = [Vector2(-2.5, 2.0), Vector2(0.0, 5.14), Vector2(2.5, 2.0)]
## How far each recess's plaque stands out: the second sits on the crest, which stands proud.
const RECESS_Z: Array = [FRONT, FRONT + 0.1, FRONT]
## How far over the face each channel runs: over the capitals, and the crest's own over its
## recess's plaque, from the pocket's foot down across the crest to the medallion (round 12, the
## owner's DOOR_OPEN: the top keystone's light runs to the mark as the other two do).
const CHANNEL_Z: Array = [FRONT + 0.05, FRONT + 0.1 + PLAQUE_DEPTH + 0.012, FRONT + 0.05]
## The channels, from each recess's plaque to the medallion's rim.
const CHANNELS: Array = [
	[Vector2(-2.5, 2.62), Vector2(-2.5, 3.58), Vector2(-1.25, 3.8), Vector2(-0.44, 3.94)],
	[Vector2(0.0, 4.79), Vector2(0.0, 4.3)],
	[Vector2(2.5, 2.62), Vector2(2.5, 3.58), Vector2(1.25, 3.8), Vector2(0.44, 3.94)]]
const CHANNEL_W := 0.13
## The seam, top to bottom, as the left leaf's right edge.
const SEAM: Array = [Vector2(0.0, 3.4), Vector2(0.14, 2.95), Vector2(-0.12, 2.42), Vector2(0.16, 1.84),
	Vector2(-0.11, 1.26), Vector2(0.12, 0.7), Vector2(-0.07, 0.26), Vector2(0.0, 0.0)]
## The Rift's own violet, and the coral a missing keystone's recess flashes.
const RIFT := Color("a28cff")
const RIFT_HOT := Color("e6dcff")
const CORAL := Color("ff7a6b")
const RECESS_FLOOR := Color("0d1024")

var biome: Dictionary = {}
## The door's places, in route order: {mine, state} (`DeepDescent.keystone_slots`).
var slots: Array = []
var sealed: bool = false

var _rng := RandomNumberGenerator.new()
var _stone: Material = null
var _leaf_stone: Material = null
var _leaves: Array = []
var _channel_mats: Array = []
var _floor_mats: Array = []
var _key_mats: Array = []
var _keys: Array = [null, null, null]
var _mark_mat: StandardMaterial3D = null
var _halo_mat: StandardMaterial3D = null
var _light_mat: StandardMaterial3D = null
var _seam_mat: StandardMaterial3D = null
var _seam_line_mat: StandardMaterial3D = null
var _seam_node: MeshInstance3D = null
var _light: OmniLight3D = null
var _medallion: Node3D = null
var _tag: Node3D = null
var _shake: Node3D = null

## Where it stands now (the scene's setters).
var opened: float = 0.0
var lit: float = 0.0
var fills: Array = [0.0, 0.0, 0.0]
var miss: float = 0.0
var hint: float = 1.0
var hovered: bool = false
var _clock: float = 0.0

func build(new_biome: Dictionary, new_slots: Array, seed_value: int, ground: Callable = Callable()) -> void:
	biome = new_biome
	slots = new_slots
	sealed = slots.any(func(s: Dictionary) -> bool: return str(s.get("state", "")) != "taken")
	_rng.seed = seed_value
	_stone = RoomLook.cel(biome, "rock")
	_leaf_stone = RoomLook.cel(biome, "rock")
	## Everything that shakes when the door refuses hangs from one node.
	_shake = Node3D.new()
	_shake.name = "Body"
	add_child(_shake)
	_frame(ground)
	_build_leaves()
	_build_medallion()
	for i in range(RECESS.size()):
		_build_recess(i)
		_build_channel(i)
	_build_light()
	_build_crystals(ground)
	_build_wall(ground)
	_build_tag()
	rest()

# --- the stone ------------------------------------------------------------------------------------

func _tone(base: Color, swing: float = 0.06) -> Color:
	return Lowpoly.shade(base, _rng, swing)

func _stone_tone() -> Color:
	## The frame: the hall's rock, a little lighter, so the door reads against the wall it is set in.
	return Color(biome.get("rock", Color("4a4460"))).lightened(0.12)

func _leaf_tone() -> Color:
	## The leaves: dark stone, the room's navy in it, so the light and the keystones stand out.
	return Color(biome.get("rock_dark", Color("262236"))).lerp(Color(biome.get("timber", RoomLook.TIMBER)), 0.35)

func _prism(surface: SurfaceTool, outline: PackedVector2Array, z0: float, z1: float, tone: Color, bevel: float = 0.0, skip_back: bool = true) -> void:
	## A solid standing on `outline` (door XY) from z0 (back) to z1 (front): its face, a chamfer
	## round the face, and its sides. Every facet takes its own shade.
	if Geometry2D.is_polygon_clockwise(outline):
		outline = outline.duplicate()
		outline.reverse()
	var face: PackedVector2Array = outline if bevel <= 0.0 else _offset(outline, bevel)
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(face)
	for i in range(0, tris.size(), 3):
		Lowpoly.tri(surface, Vector3(face[tris[i]].x, face[tris[i]].y, z1), Vector3(face[tris[i + 1]].x, face[tris[i + 1]].y, z1),
			Vector3(face[tris[i + 2]].x, face[tris[i + 2]].y, z1), _tone(tone, 0.03), Vector3(0, 0, 1))
	var n: int = outline.size()
	for i in range(n):
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % n]
		if a.distance_squared_to(b) < 1e-10:
			continue
		var along: Vector2 = (b - a).normalized()
		var out_dir := Vector3(along.y, -along.x, 0.0)
		var lit_side: float = clampf(Vector2(out_dir.x, out_dir.y).dot(Vector2(-0.55, 0.85)), -1.0, 1.0)
		var side_tone: Color = tone.lightened(0.1 * lit_side) if lit_side > 0.0 else tone.darkened(-0.2 * lit_side)
		var front_z: float = z1
		if bevel > 0.0:
			var fa: Vector2 = face[i]
			var fb: Vector2 = face[(i + 1) % n]
			front_z = z1 - bevel
			Lowpoly.quad(surface, Vector3(a.x, a.y, front_z), Vector3(b.x, b.y, front_z), Vector3(fb.x, fb.y, z1), Vector3(fa.x, fa.y, z1),
				_tone(tone.lightened(0.08 * lit_side) if lit_side > 0.0 else tone.darkened(-0.12 * lit_side), 0.03), out_dir + Vector3(0, 0, 1))
		Lowpoly.quad(surface, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, front_z), Vector3(a.x, a.y, front_z), _tone(side_tone, 0.03), out_dir)
	if not skip_back:
		for i in range(0, tris.size(), 3):
			Lowpoly.tri(surface, Vector3(face[tris[i]].x, face[tris[i]].y, z0), Vector3(face[tris[i + 1]].x, face[tris[i + 1]].y, z0),
				Vector3(face[tris[i + 2]].x, face[tris[i + 2]].y, z0), tone.darkened(0.3), Vector3(0, 0, -1))

func _mesh(parent: Node3D, surface: SurfaceTool, material: Material, at: Vector3 = Vector3.ZERO, shadows: bool = false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	node.material_override = material
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _frame(ground: Callable) -> void:
	## Two pillars on stepped plinths, capitals, the lintel and its cornice, and a crest over the
	## middle recess. Faces chamfered, corners cut: no round edge anywhere.
	var surface := Lowpoly.begin()
	var stone: Color = _stone_tone()
	for side in [-1.0, 1.0]:
		var x0: float = PILLAR_IN * side
		var x1: float = PILLAR_OUT * side
		var lo: float = minf(x0, x1)
		var hi: float = maxf(x0, x1)
		var foot: float = -0.6
		if ground.is_valid():
			foot = minf(foot, float(ground.call((lo + hi) * 0.5)) - 0.4)
		## The shaft: a chamfered box, its faces split in two tones down the middle.
		var cut: float = 0.16
		_prism(surface, PackedVector2Array([Vector2(lo, foot), Vector2(hi, foot), Vector2(hi, OPEN_H - 0.2), Vector2(lo, OPEN_H - 0.2)]), BACK, FRONT, stone, 0.07)
		## The plinth: two steps, the lower wider.
		_prism(surface, PackedVector2Array([Vector2(lo - 0.22, foot), Vector2(hi + 0.22, foot), Vector2(hi + 0.22, 0.22), Vector2(hi + 0.12, 0.34), Vector2(lo - 0.12, 0.34), Vector2(lo - 0.22, 0.22)]),
			BACK - 0.1, FRONT + 0.2, stone.darkened(0.08), 0.06)
		_prism(surface, PackedVector2Array([Vector2(lo - 0.1, 0.3), Vector2(hi + 0.1, 0.3), Vector2(hi + 0.1, 0.62), Vector2(lo - 0.1, 0.62)]), BACK - 0.05, FRONT + 0.1, stone.darkened(0.03), 0.05)
		## The capital: wider at the top, its foot cut.
		_prism(surface, PackedVector2Array([Vector2(lo + cut * 0.5, OPEN_H - 0.32), Vector2(hi - cut * 0.5, OPEN_H - 0.32), Vector2(hi + 0.14, OPEN_H - 0.12), Vector2(hi + 0.14, OPEN_H), Vector2(lo - 0.14, OPEN_H), Vector2(lo - 0.14, OPEN_H - 0.12)]),
			BACK - 0.05, FRONT + 0.04, stone.lightened(0.04), 0.05)
	## The lintel: a deep beam with its lower edge cut, then the cornice.
	_prism(surface, PackedVector2Array([Vector2(-LINTEL_HALF + 0.2, OPEN_H), Vector2(LINTEL_HALF - 0.2, OPEN_H), Vector2(LINTEL_HALF, OPEN_H + 0.2), Vector2(LINTEL_HALF, LINTEL_TOP - 0.2), Vector2(-LINTEL_HALF, LINTEL_TOP - 0.2), Vector2(-LINTEL_HALF, OPEN_H + 0.2)]),
		BACK, FRONT, stone, 0.07)
	_prism(surface, PackedVector2Array([Vector2(-LINTEL_HALF - 0.15, LINTEL_TOP - 0.22), Vector2(LINTEL_HALF + 0.15, LINTEL_TOP - 0.22), Vector2(LINTEL_HALF + 0.28, LINTEL_TOP - 0.06), Vector2(LINTEL_HALF + 0.28, LINTEL_TOP), Vector2(-LINTEL_HALF - 0.28, LINTEL_TOP), Vector2(-LINTEL_HALF - 0.28, LINTEL_TOP - 0.06)]),
		BACK - 0.05, FRONT + 0.06, stone.lightened(0.05), 0.05)
	## The crest over the lintel's middle, the second recess's: a tall hexagon on a stepped foot,
	## standing proud of the lintel so its recess is in front of the cornice.
	var crest := PackedVector2Array([Vector2(-0.62, LINTEL_TOP - 0.25), Vector2(0.62, LINTEL_TOP - 0.25), Vector2(0.62, 5.52), Vector2(0.0, 5.98), Vector2(-0.62, 5.52)])
	_prism(surface, crest, BACK + 0.2, FRONT + 0.1, stone.lightened(0.02), 0.06)
	for side in [-1.0, 1.0]:
		_prism(surface, PackedVector2Array([Vector2(0.62 * side, LINTEL_TOP), Vector2(1.1 * side, LINTEL_TOP), Vector2(0.62 * side, 5.0)]) if side > 0.0 else
			PackedVector2Array([Vector2(-1.1, LINTEL_TOP), Vector2(-0.62, LINTEL_TOP), Vector2(-0.62, 5.0)]), BACK + 0.3, FRONT - 0.12, stone.darkened(0.06), 0.04)
	## Dentils under the cornice: a row of small cut blocks along the lintel's top.
	var count: int = 14
	for k in range(count):
		var x: float = lerpf(-LINTEL_HALF + 0.3, LINTEL_HALF - 0.3, float(k) / float(count - 1))
		if absf(x) < 0.75:
			continue
		_prism(surface, PackedVector2Array([Vector2(x - 0.11, LINTEL_TOP - 0.42), Vector2(x + 0.11, LINTEL_TOP - 0.42), Vector2(x + 0.11, LINTEL_TOP - 0.24), Vector2(x - 0.11, LINTEL_TOP - 0.24)]),
			FRONT - 0.1, FRONT + 0.07, stone.darkened(0.05), 0.03)
	## A cut band across each pillar under its capital, and a chevron of the same over its plinth.
	for side in [-1.0, 1.0]:
		var lo: float = minf(PILLAR_IN * side, PILLAR_OUT * side)
		var hi: float = maxf(PILLAR_IN * side, PILLAR_OUT * side)
		_prism(surface, PackedVector2Array([Vector2(lo + 0.12, OPEN_H - 0.62), Vector2(hi - 0.12, OPEN_H - 0.62), Vector2(hi - 0.12, OPEN_H - 0.5), Vector2(lo + 0.12, OPEN_H - 0.5)]),
			FRONT - 0.1, FRONT + 0.035, stone.darkened(0.12), 0.0)
		var mid: float = (lo + hi) * 0.5
		var chev := PackedVector2Array([Vector2(lo + 0.14, 1.12), Vector2(mid, 0.86), Vector2(hi - 0.14, 1.12), Vector2(hi - 0.14, 1.26), Vector2(mid, 1.0), Vector2(lo + 0.14, 1.26)])
		_prism(surface, chev, FRONT - 0.1, FRONT + 0.035, stone.darkened(0.12), 0.0)
	## The carved border round the opening: a step back from the frame's face to the leaves.
	for side in [-1.0, 1.0]:
		var x: float = PILLAR_IN * side
		var band := PackedVector2Array([Vector2(x - 0.1 * side, 0.0), Vector2(x, 0.0), Vector2(x, OPEN_H), Vector2(x - 0.1 * side, OPEN_H - 0.1)])
		if side < 0.0:
			band.reverse()
		_prism(surface, band, LEAF_BACK, FRONT - 0.18, stone.darkened(0.2), 0.0)
	_mesh(_shake, surface, _stone, Vector3.ZERO, true)

func _build_leaves() -> void:
	## Two leaves of dark stone, meeting at the jagged seam: each a slab with a raised panel and a
	## crystal stud, its seam edge left rough.
	var tone: Color = _leaf_tone()
	for side in [-1.0, 1.0]:
		var outline := PackedVector2Array()
		var seam: Array = SEAM.duplicate()
		if side < 0.0:
			outline.append(Vector2(-OPEN_W * 0.5, 0.0))
			outline.append(Vector2(-OPEN_W * 0.5, OPEN_H))
			for point in seam:
				outline.append(Vector2((point as Vector2).x - SEAM_GAP * 0.5, (point as Vector2).y))
		else:
			outline.append(Vector2(OPEN_W * 0.5, OPEN_H))
			outline.append(Vector2(OPEN_W * 0.5, 0.0))
			seam.reverse()
			for point in seam:
				outline.append(Vector2((point as Vector2).x + SEAM_GAP * 0.5, (point as Vector2).y))
		if Geometry2D.is_polygon_clockwise(outline):
			outline.reverse()
		var leaf := Node3D.new()
		leaf.name = "Leaf" + ("L" if side < 0.0 else "R")
		_shake.add_child(leaf)
		var surface := Lowpoly.begin()
		_prism(surface, outline, LEAF_BACK, LEAF_FRONT, tone, 0.045)
		## The raised panel: the leaf drawn again inside itself, its seam edge following the seam.
		var panel: PackedVector2Array = _offset(outline, 0.24)
		_prism(surface, panel, LEAF_FRONT - 0.02, LEAF_FRONT + 0.05, tone.lightened(0.1), 0.03)
		## Two chevrons cut across the panel, pointing at the seam.
		for row in [1.05, 2.25]:
			var x0: float = side * (OPEN_W * 0.5 - 0.42)
			var x1: float = side * 0.42
			var chev := PackedVector2Array([Vector2(x0, row + 0.3), Vector2(x1, row), Vector2(x0, row - 0.3), Vector2(x0, row - 0.18), Vector2(x1 + side * 0.18, row), Vector2(x0, row + 0.18)])
			if Geometry2D.is_polygon_clockwise(chev):
				chev.reverse()
			_prism(surface, chev, LEAF_FRONT, LEAF_FRONT + 0.08, tone.darkened(0.12), 0.0)
		_mesh(leaf, surface, _leaf_stone)
		## A crystal stud on each leaf, high near the seam, of the hall's own crystal.
		var stud := MeshInstance3D.new()
		stud.mesh = Lowpoly.crystal(_rng, _crystal_tone(0), 0.09, 0.32, 5)
		stud.material_override = _glowing(_crystal_tone(0), 0.9)
		stud.position = Vector3(side * 0.95, 3.0, LEAF_FRONT + 0.06)
		stud.rotation = Vector3(PI * 0.5, 0.0, side * 0.3)
		leaf.add_child(stud)
		_leaves.append(leaf)

func _build_medallion() -> void:
	## The Rift's mark in the lintel: an eight-sided boss with the angular ∞ cut into it, dark
	## until the keystones are set, then lit white-violet.
	_medallion = Node3D.new()
	_medallion.name = "Medallion"
	_medallion.position = Vector3(MEDALLION.x, MEDALLION.y, FRONT)
	_shake.add_child(_medallion)
	var surface := Lowpoly.begin()
	var ring := PackedVector2Array()
	for i in range(8):
		var a: float = TAU * (float(i) + 0.5) / 8.0
		ring.append(Vector2(cos(a), sin(a)) * MEDALLION_R)
	_prism(surface, ring, -0.1, 0.06, _stone_tone().lightened(0.08), 0.06)
	var inner := PackedVector2Array()
	for i in range(8):
		var a: float = TAU * (float(i) + 0.5) / 8.0
		inner.append(Vector2(cos(a), sin(a)) * MEDALLION_R * 0.76)
	_prism(surface, inner, 0.02, 0.085, _stone_tone().darkened(0.3), 0.02)
	_mesh(_medallion, surface, _stone)
	## The mark: an angular figure of eight, a ribbon over the boss's dark face.
	var mark := Lowpoly.begin()
	var loop: Array = [Vector2(0.0, 0.0), Vector2(0.11, 0.105), Vector2(0.24, 0.105), Vector2(0.33, 0.0), Vector2(0.24, -0.105), Vector2(0.11, -0.105)]
	var path: Array = []
	for point in loop:
		path.append(point)
	path.append(Vector2.ZERO)
	for point in loop:
		path.append(Vector2(-(point as Vector2).x, (point as Vector2).y))
	path.append(Vector2.ZERO)
	_ribbon(mark, path, 0.055, 0.095, Color.WHITE)
	_mark_mat = StandardMaterial3D.new()
	_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mat.vertex_color_use_as_albedo = true
	_mark_mat.vertex_color_is_srgb = true
	_mark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.name = "Mark"
	node.mesh = mark.commit()
	node.material_override = _mark_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_medallion.add_child(node)
	## Its halo, a soft glow in front of it once lit.
	_halo_mat = _additive(RIFT)
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var quad := QuadMesh.new()
	quad.size = Vector2(2.4, 2.4)
	halo.mesh = quad
	halo.material_override = _halo_mat
	halo.position = Vector3(0, 0, 0.2)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_medallion.add_child(halo)

func _ribbon(surface: SurfaceTool, path: Array, wide: float, z: float, tone: Color) -> void:
	## A flat band of `wide` along a path, facing +z: segment by segment, mitred joins left open.
	for i in range(path.size() - 1):
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var across: Vector2 = (b - a).orthogonal().normalized() * wide * 0.5
		var ext: Vector2 = (b - a).normalized() * wide * 0.5
		var p0: Vector2 = a - ext
		var p1: Vector2 = b + ext
		Lowpoly.quad(surface, Vector3(p0.x - across.x, p0.y - across.y, z), Vector3(p1.x - across.x, p1.y - across.y, z),
			Vector3(p1.x + across.x, p1.y + across.y, z), Vector3(p0.x + across.x, p0.y + across.y, z), tone, Vector3(0, 0, 1))

# --- the recesses ---------------------------------------------------------------------------------

func recess_point(index: int) -> Vector3:
	## The middle of a recess's floor, in door space: where its keystone's back stands once set.
	var i: int = clampi(index, 0, RECESS.size() - 1)
	var at: Vector2 = RECESS[i]
	return Vector3(at.x, at.y, float(RECESS_Z[i]) + 0.004)

func recess_global(index: int) -> Vector3:
	return global_transform * (recess_point(index) + Vector3(0, 0, KEY_THICK * 0.5))

func recess_top_global(index: int) -> Vector3:
	return global_transform * (recess_point(index) + Vector3(0, KEY_TALL * 0.5, KEY_THICK * 0.5))

func mine_of(index: int) -> String:
	return str(slots[index].get("mine", "")) if index >= 0 and index < slots.size() else ""

func held(index: int) -> bool:
	return index >= 0 and index < slots.size() and str(slots[index].get("state", "")) == "taken"

func _build_recess(index: int) -> void:
	## A plaque raised from the face with the keystone's silhouette cut into it, bevelled; the
	## pocket's floor glows faintly in its mine's color.
	var mine: String = mine_of(index)
	var node := Node3D.new()
	node.name = "Recess%d" % index
	node.position = recess_point(index) - Vector3(0, 0, 0.004)
	_shake.add_child(node)
	var scale: float = KEY_TALL / 62.5
	var to_door := func(p: Vector2) -> Vector2: return Vector2((p.x - 32.0) * scale, -(p.y - 31.25) * scale)
	## The pocket: the keystone's pieces grown by a margin and merged.
	var grown: Array = []
	var bow_holes: Array = []
	for piece in KeystoneMarks.silhouette(mine):
		grown.append_array(_grow(piece.outer, 1.9))
		for hole in piece.holes:
			bow_holes.append(hole)
	var union: Dictionary = _union(grown)
	## What a hole in the keystone's bow leaves standing: the hole, less the margin.
	for hole in bow_holes:
		var left: PackedVector2Array = _offset(_solid(hole), 1.9)
		if left.size() >= 3 and _area(left) > 4.0:
			union.holes.append(left)
	var stone: Color = _stone_tone().lightened(0.06)
	var surface := Lowpoly.begin()
	## The plaque: a tall hexagon, cut corners, in drawing units round the key.
	var plaque := PackedVector2Array([Vector2(32, -26.0), Vector2(70.5, -8.0), Vector2(70.5, 70.5), Vector2(32, 88.5), Vector2(-6.5, 70.5), Vector2(-6.5, -8.0)])
	var bevel: float = 1.6
	var mouth_outers: Array = []
	for outer in union.outers:
		mouth_outers.append(_offset(outer, -bevel))
	## The plaque's face, the pocket's mouth cut out of it: in two halves, so every piece is simple.
	for half in _halves(plaque, mouth_outers, 32.2):
		var tris: PackedInt32Array = Geometry2D.triangulate_polygon(half)
		for i in range(0, tris.size(), 3):
			var a: Vector2 = to_door.call(half[tris[i]])
			var b: Vector2 = to_door.call(half[tris[i + 1]])
			var c: Vector2 = to_door.call(half[tris[i + 2]])
			Lowpoly.tri(surface, Vector3(a.x, a.y, PLAQUE_DEPTH), Vector3(b.x, b.y, PLAQUE_DEPTH), Vector3(c.x, c.y, PLAQUE_DEPTH), _tone(stone, 0.02), Vector3(0, 0, 1))
	## Its sides, down to the door's face.
	var n: int = plaque.size()
	for i in range(n):
		var a: Vector2 = to_door.call(plaque[i])
		var b: Vector2 = to_door.call(plaque[(i + 1) % n])
		var out_dir := Vector3(((a + b) * 0.5).x, ((a + b) * 0.5).y, 0.0).normalized()
		var lit_side: float = Vector2(out_dir.x, out_dir.y).dot(Vector2(-0.55, 0.85))
		Lowpoly.quad(surface, Vector3(a.x, a.y, -0.02), Vector3(b.x, b.y, -0.02), Vector3(b.x, b.y, PLAQUE_DEPTH), Vector3(a.x, a.y, PLAQUE_DEPTH),
			stone.lightened(0.1 * lit_side) if lit_side > 0.0 else stone.darkened(-0.25 * lit_side), out_dir)
	## The pocket's walls: from its floor up to its bevelled mouth.
	var wall: Color = Color(biome.get("rock_dark", Color("262236"))).darkened(0.35)
	for k in range(union.outers.size()):
		_walls(surface, _door_poly(union.outers[k], to_door), _door_poly(mouth_outers[k], to_door), wall, true)
	## The islands a hole in the keystone's bow leaves standing in the pocket.
	for hole in union.holes:
		var top: PackedVector2Array = _offset(hole, bevel)
		if top.size() < 3:
			continue
		_walls(surface, _door_poly(hole, to_door), _door_poly(top, to_door), wall, false)
		var tris: PackedInt32Array = Geometry2D.triangulate_polygon(top)
		for i in range(0, tris.size(), 3):
			var a: Vector2 = to_door.call(top[tris[i]])
			var b: Vector2 = to_door.call(top[tris[i + 1]])
			var c: Vector2 = to_door.call(top[tris[i + 2]])
			Lowpoly.tri(surface, Vector3(a.x, a.y, PLAQUE_DEPTH), Vector3(b.x, b.y, PLAQUE_DEPTH), Vector3(c.x, c.y, PLAQUE_DEPTH), _tone(stone, 0.02), Vector3(0, 0, 1))
	_mesh(node, surface, _stone)
	## The pocket's floor: under the plaque's face, seen only through the pocket.
	var floor_mat := StandardMaterial3D.new()
	floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	floor_mat.albedo_color = RECESS_FLOOR
	## Cut to the plaque's own outline, so none of it shows round the plaque's corners.
	var floor_surface := Lowpoly.begin()
	var outline: PackedVector2Array = _door_poly(_offset(plaque, 2.0), to_door)
	var floor_tris: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	for i in range(0, floor_tris.size(), 3):
		Lowpoly.tri(floor_surface, Vector3(outline[floor_tris[i]].x, outline[floor_tris[i]].y, 0.003), Vector3(outline[floor_tris[i + 1]].x, outline[floor_tris[i + 1]].y, 0.003),
			Vector3(outline[floor_tris[i + 2]].x, outline[floor_tris[i + 2]].y, 0.003), Color.WHITE, Vector3(0, 0, 1))
	var plate := MeshInstance3D.new()
	plate.name = "Floor"
	plate.mesh = floor_surface.commit()
	plate.material_override = floor_mat
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(plate)
	_floor_mats.append(floor_mat)

static func _door_poly(poly: PackedVector2Array, to_door: Callable) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(to_door.call(p))
	return out

func _walls(surface: SurfaceTool, low: PackedVector2Array, high: PackedVector2Array, tone: Color, inward: bool) -> void:
	## The bevelled wall between a pocket's floor contour and its mouth (door space), facet by
	## facet: facing into the pocket, or out of an island standing in it.
	var n: int = mini(low.size(), high.size())
	var cw: bool = Geometry2D.is_polygon_clockwise(low)
	for i in range(n):
		var a: Vector2 = low[i]
		var b: Vector2 = low[(i + 1) % n]
		var c: Vector2 = high[(i + 1) % n]
		var d: Vector2 = high[i]
		if a.distance_squared_to(b) < 1e-12:
			continue
		var along: Vector2 = (b - a).normalized()
		var out2: Vector2 = Vector2(-along.y, along.x) if cw else Vector2(along.y, -along.x)
		var face := Vector3(-out2.x, -out2.y, 0.6) if inward else Vector3(out2.x, out2.y, 0.6)
		var lit_side: float = Vector2(face.x, face.y).dot(Vector2(-0.55, 0.85))
		Lowpoly.quad(surface, Vector3(a.x, a.y, 0.004), Vector3(b.x, b.y, 0.004), Vector3(c.x, c.y, PLAQUE_DEPTH), Vector3(d.x, d.y, PLAQUE_DEPTH),
			tone.lightened(0.25 * lit_side) if lit_side > 0.0 else tone.darkened(-0.2 * lit_side), face)

# --- the channels ---------------------------------------------------------------------------------

const CHANNEL_SHADER := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 tone : source_color = vec4(1.0);
uniform vec4 groove : source_color = vec4(0.03, 0.03, 0.08, 1.0);
uniform vec4 lip : source_color = vec4(0.5, 0.45, 0.7, 1.0);
uniform float fill = 0.0;
uniform float energy = 1.0;
void fragment() {
	// UV.x runs along the channel, 0 at its keystone, 1 at the medallion; UV.y across it. Its
	// outer edges are the cut's lip, lit on one side and in shadow on the other; inside, the
	// groove, dark until the light runs along it.
	float across = abs(UV.y - 0.5);
	float edge = step(0.34, across);
	float lit = step(UV.x, fill) * (1.0 - edge);
	float head = smoothstep(fill - 0.08, fill, UV.x) * lit;
	float core = 1.0 - smoothstep(0.1, 0.3, across);
	vec3 light = mix(tone.rgb, vec3(1.0), head * 0.75 + core * 0.3) * energy;
	vec3 cut = mix(groove.rgb, lip.rgb * (UV.y < 0.5 ? 1.0 : 0.55), edge);
	ALBEDO = mix(cut, light, lit);
}
"""
static var _channel_shader: Shader = null

func _build_channel(index: int) -> void:
	## A groove cut from the recess to the medallion: dark until its keystone is set, then filled
	## from the keystone's end with its mine's light (`set_fill`).
	if _channel_shader == null:
		_channel_shader = Shader.new()
		_channel_shader.code = CHANNEL_SHADER
	var path: Array = CHANNELS[index]
	var total: float = 0.0
	for i in range(path.size() - 1):
		total += (path[i] as Vector2).distance_to(path[i + 1])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run: float = 0.0
	var wide: float = CHANNEL_W * 0.5
	for i in range(path.size() - 1):
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var across: Vector2 = (b - a).orthogonal().normalized() * wide
		var ext: Vector2 = (b - a).normalized() * wide
		var u0: float = run / total
		run += a.distance_to(b)
		var u1: float = run / total
		var p0: Vector2 = a - (ext if i > 0 else Vector2.ZERO)
		var p1: Vector2 = b + ext
		var corners: Array = [[p0 - across, Vector2(u0, 0.0)], [p1 - across, Vector2(u1, 0.0)], [p1 + across, Vector2(u1, 1.0)], [p0 + across, Vector2(u0, 1.0)]]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for k in [tri[0], tri[2], tri[1]]:
				surface.set_normal(Vector3(0, 0, 1))
				surface.set_uv(corners[k][1])
				surface.add_vertex(Vector3(corners[k][0].x, corners[k][0].y, float(CHANNEL_Z[index])))
	var material := ShaderMaterial.new()
	material.shader = _channel_shader
	var mine: String = mine_of(index)
	material.set_shader_parameter("tone", KeystoneMarks.tone(mine).lightened(0.15))
	material.set_shader_parameter("groove", _stone_tone().darkened(0.55))
	material.set_shader_parameter("lip", _stone_tone().lightened(0.18))
	material.set_shader_parameter("fill", 0.0)
	material.set_shader_parameter("energy", 1.6)
	var node := MeshInstance3D.new()
	node.name = "Channel%d" % index
	node.mesh = surface.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shake.add_child(node)
	_channel_mats.append(material)

# --- the light behind it, and its crystals --------------------------------------------------------

func _build_light() -> void:
	## Behind the leaves: the Rift's light, a breath of it through the seam at rest, pouring out
	## once they part; and the lamp that lights the hall violet as it does.
	_light_mat = _additive(RIFT_HOT)
	var glow := MeshInstance3D.new()
	glow.name = "RiftLight"
	var quad := QuadMesh.new()
	quad.size = Vector2(OPEN_W + 0.6, OPEN_H + 0.8)
	glow.mesh = quad
	glow.material_override = _light_mat
	glow.position = Vector3(0, OPEN_H * 0.5, LEAF_BACK - 0.08)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shake.add_child(glow)
	## The seam itself lit from behind: a ribbon of the Rift's violet down the jag, between the
	## leaves, fading as they part.
	var ribbon := Lowpoly.begin()
	_ribbon(ribbon, SEAM, 0.07, LEAF_FRONT - 0.06, Color.WHITE)
	_seam_line_mat = StandardMaterial3D.new()
	_seam_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_seam_line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_seam_line_mat.albedo_color = RIFT
	var seam_node := MeshInstance3D.new()
	seam_node.name = "Seam"
	seam_node.mesh = ribbon.commit()
	seam_node.material_override = _seam_line_mat
	seam_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shake.add_child(seam_node)
	_seam_node = seam_node
	## A thin bright line down the seam, behind it: what shows through the gap at rest.
	_seam_mat = _additive(RIFT)
	var line := MeshInstance3D.new()
	line.name = "SeamLight"
	var strip := QuadMesh.new()
	strip.size = Vector2(0.5, OPEN_H)
	line.mesh = strip
	line.material_override = _seam_mat
	line.position = Vector3(0, OPEN_H * 0.5, LEAF_BACK - 0.04)
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shake.add_child(line)
	## The door's own lamp: hung high in front of it, in the room's lamp color, so its stone reads in
	## bands as the room's does, from the far end of the hall as close up.
	var lamp := SpotLight3D.new()
	lamp.name = "DoorLamp"
	lamp.light_color = RoomLook.lamp(biome, Color(biome.get("lit", RIFT))).lerp(Color.WHITE, 0.2)
	lamp.light_energy = 7.0 * RoomLook.lamp_energy(biome)
	lamp.spot_range = 17.0
	lamp.spot_angle = 30.0
	lamp.spot_angle_attenuation = 1.2
	lamp.spot_attenuation = 0.6
	lamp.shadow_enabled = false
	lamp.light_volumetric_fog_energy = 0.3
	var from := Vector3(0.0, 6.4, 7.5)
	lamp.transform = Transform3D(Basis.looking_at(Vector3(0.0, 2.6, 0.0) - from, Vector3.UP), from)
	add_child(lamp)
	_light = OmniLight3D.new()
	_light.name = "RiftLamp"
	_light.light_color = RIFT
	_light.omni_range = 13.0
	_light.omni_attenuation = 1.1
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 2.0, 1.6)
	add_child(_light)

func _crystal_tone(index: int) -> Color:
	var lights: Array = biome.get("lights", [biome.get("accent", RIFT)])
	return Color(lights[index % lights.size()]) if not lights.is_empty() else RIFT

func _glowing(color: Color, energy: float) -> StandardMaterial3D:
	## As the chamber's own crystals glow (chamber.gd `_glowing`): the poster map, the room's glow.
	color = RoomLook.glow(biome, color)
	energy *= float(biome.get("glow_energy", 1.0))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color.lightened(0.1)
	m.roughness = 0.15
	m.metallic = 0.2
	m.metallic_specular = 0.9
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.rim_enabled = true
	m.rim = 0.4
	return m

func _build_crystals(ground: Callable) -> void:
	## Two shards of it either side of the crest, leaning out.
	for side in [-1.0, 1.0]:
		var shard := MeshInstance3D.new()
		shard.mesh = Lowpoly.crystal(_rng, _crystal_tone(1), 0.1, 0.62, 5)
		shard.material_override = _glowing(_crystal_tone(1), 1.0)
		shard.position = Vector3(side * 0.95, LINTEL_TOP - 0.02, FRONT - 0.15)
		shard.rotation = Vector3(0.0, 0.0, -side * 0.45)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shake.add_child(shard)
	## The hall's own crystals heaped at the pillars' feet, the big ones outermost.
	for side in [-1.0, 1.0]:
		for k in range(3):
			var color: Color = _crystal_tone(k + (0 if side < 0.0 else 1))
			var x: float = side * (PILLAR_OUT + 0.15 + 0.55 * float(k))
			var z: float = FRONT + 0.35 - 0.3 * float(k)
			var y: float = float(ground.call(x)) if ground.is_valid() else 0.0
			var node := MeshInstance3D.new()
			node.mesh = Lowpoly.cluster(_rng, color, 5 if k == 0 else 4, 0.85 - 0.2 * float(k))
			node.material_override = _glowing(color, 1.1 - 0.2 * float(k))
			node.position = Vector3(x, y - 0.05, z)
			node.rotation = Vector3(0.0, _rng.randf() * TAU, side * 0.18)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)

static func _additive(color: Color) -> StandardMaterial3D:
	## The mouth's own haze material (mouth.gd), so it is a kind already compiled.
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = DeepUi.glow_texture()
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = Color(color, 0.0)
	return m

# --- the wall it is set in ------------------------------------------------------------------------

## How far the wall the door is set in reaches either side, and how high: past the vault's own
## rock, which hides whatever of it stands outside the room.
const WALL_HALF := 15.0
const WALL_TOP := 10.0

func _build_wall(ground: Callable) -> void:
	## The door stands forward of the hall's far wall (the owner's "closer, and a larger door"),
	## so the hall is closed off at its back by a wall of its own rock with the door set in it: a
	## scatter of points over a broad face, pushed about and pushed back toward the sides,
	## triangulated round the door's own outline, every facet in the room's rock tones.
	var noise := FastNoiseLite.new()
	noise.seed = _rng.seed + 3
	noise.frequency = 0.18
	var hole := PackedVector2Array([Vector2(-PILLAR_OUT - 0.05, -2.0), Vector2(PILLAR_OUT + 0.05, -2.0), Vector2(PILLAR_OUT + 0.05, OPEN_H - 0.1),
		Vector2(LINTEL_HALF + 0.05, OPEN_H), Vector2(LINTEL_HALF + 0.05, LINTEL_TOP - 0.25), Vector2(0.66, LINTEL_TOP - 0.2), Vector2(0.66, 5.5),
		Vector2(0.0, 5.95), Vector2(-0.66, 5.5), Vector2(-0.66, LINTEL_TOP - 0.2), Vector2(-LINTEL_HALF - 0.05, LINTEL_TOP - 0.25),
		Vector2(-LINTEL_HALF - 0.05, OPEN_H), Vector2(-PILLAR_OUT - 0.05, OPEN_H - 0.1)])
	var flat := PackedVector2Array()
	for q in hole:
		flat.append(q)
	var outer := PackedVector2Array([Vector2(-WALL_HALF, -2.0), Vector2(WALL_HALF, -2.0), Vector2(WALL_HALF, WALL_TOP), Vector2(-WALL_HALF, WALL_TOP)])
	for q in outer:
		flat.append(q)
	var step: float = 1.15
	var y: float = -1.6
	while y < WALL_TOP:
		var x: float = -WALL_HALF + 0.4
		while x < WALL_HALF:
			var q := Vector2(x + _rng.randf_range(-0.35, 0.35), y + _rng.randf_range(-0.35, 0.35))
			x += step
			if Geometry2D.is_point_in_polygon(q, hole) or _edge_gap(q, hole) < 0.35:
				continue
			flat.append(q)
		y += step
	var depth := func(q: Vector2) -> float:
		## Flush with the door's frame at its edge, falling back toward the sides and the top.
		var away: float = maxf(0.0, absf(q.x) - PILLAR_OUT) + maxf(0.0, q.y - LINTEL_TOP) * 0.6
		return -0.25 - smoothstep(0.0, 9.0, away) * 2.4 + noise.get_noise_2d(q.x, q.y) * 0.35 * smoothstep(0.0, 1.2, away)
	var surface := Lowpoly.begin()
	var tris: PackedInt32Array = Geometry2D.triangulate_delaunay(flat)
	var rock: Color = Color(biome.get("rock", Color("4a4460")))
	var dark: Color = Color(biome.get("rock_dark", Color("262236")))
	for i in range(0, tris.size(), 3):
		var a: Vector2 = flat[tris[i]]
		var b: Vector2 = flat[tris[i + 1]]
		var c: Vector2 = flat[tris[i + 2]]
		var centre: Vector2 = (a + b + c) / 3.0
		if Geometry2D.is_point_in_polygon(centre, hole) or not Geometry2D.is_point_in_polygon(centre, outer):
			continue
		var height: float = clampf(centre.y / 7.0, 0.0, 1.0)
		var tone: Color = Lowpoly.shade(rock.lerp(dark, 0.35 + height * 0.5), _rng, 0.07)
		var floor_y: float = float(ground.call(centre.x)) if ground.is_valid() else 0.0
		var pa := Vector3(a.x, a.y if a.y > -1.9 else floor_y - 1.5, depth.call(a))
		var pb := Vector3(b.x, b.y if b.y > -1.9 else floor_y - 1.5, depth.call(b))
		var pc := Vector3(c.x, c.y if c.y > -1.9 else floor_y - 1.5, depth.call(c))
		Lowpoly.tri(surface, pa, pb, pc, tone, Vector3(0, 0, 1))
	var node := _mesh(self, surface, _stone, Vector3.ZERO, false)
	node.name = "Wall"

static func _edge_gap(q: Vector2, poly: PackedVector2Array) -> float:
	var best: float = INF
	for i in range(poly.size()):
		best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()])))
	return best

# --- its tag --------------------------------------------------------------------------------------

func _build_tag() -> void:
	## A way on's tag (MineStage `_sync_names`): "The Rift" (the owner, round 12), and how many
	## keystones the door holds.
	_tag = Node3D.new()
	_tag.name = "Tag"
	## Under the door, on the floor in front of it, pointing up at it: over it, the room's banner
	## and its line pushed the tag down onto the door's own face.
	_tag.position = Vector3(0.0, -0.45, FRONT + 2.6)
	_tag.set_meta("text", "The Rift")
	_tag.set_meta("mark", "infinity")
	_tag.set_meta("point", "up")
	if DeepUi.phone:
		## On the phone the hall's head and its pills come down over the door's top, and a tag
		## under it covers its leaves: it stands beside the door instead, pointing at it.
		_tag.position = Vector3(PILLAR_OUT + 3.6, 1.6, FRONT + 0.5)
		_tag.set_meta("point", "left")
	_tag.set_meta("font_size", 18 if DeepUi.phone else 24)
	_tag.set_meta("alpha", 0.0)
	_tag.add_to_group("stage_name")
	add_child(_tag)
	_tag.set_meta("sub", tag_sub())
	_tag.set_meta("tone", CORAL if sealed else RIFT)

func tag_sub() -> String:
	var count: int = slots.filter(func(s: Dictionary) -> bool: return str(s.get("state", "")) == "taken").size()
	if sealed:
		return "Sealed · %d of %d" % [count, slots.size()]
	return "%d of %d keystones" % [count, slots.size()]

func tag_spot() -> Node3D:
	return _tag

func show_tag(on: bool) -> void:
	if _tag != null:
		_tag.set_meta("alpha", 1.0 if on else 0.0)
		_tag.set_meta("hot", on and hovered)

func set_hover(on: bool) -> void:
	hovered = on
	if _tag != null:
		_tag.set_meta("hot", on and float(_tag.get_meta("alpha", 0.0)) > 0.5)

# --- the keystones --------------------------------------------------------------------------------

func key_node(index: int) -> Node3D:
	## This recess's keystone in the round, made the first time it is asked for, standing out of
	## its recess until `set_key` pushes it home.
	if _keys[index] != null and is_instance_valid(_keys[index]):
		return _keys[index]
	var mine: String = mine_of(index)
	var holder := Node3D.new()
	holder.name = "Keystone%d" % index
	holder.position = recess_point(index)
	_shake.add_child(holder)
	var node := MeshInstance3D.new()
	node.mesh = keystone_mesh(mine, KEY_TALL)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	## The medallion's mark is this kind of material, and stands in the hall from the start: so its
	## shader is ready before the first keystone lands.
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(0, 0, KEY_THICK * 0.5 + 0.004)
	holder.add_child(node)
	while _key_mats.size() <= index:
		_key_mats.append(null)
	_key_mats[index] = material
	_keys[index] = holder
	return holder

func set_key(index: int, shown: bool, out: float = 0.0, turn: float = 0.0, flash: float = 0.0) -> void:
	## A keystone at its recess: `out` how far it stands out of it (metres), `turn` how far it is
	## turned about its face (radians), `flash` how bright its mine's light is on it.
	if not shown and (_keys[index] == null or not is_instance_valid(_keys[index])):
		return
	var holder: Node3D = key_node(index)
	holder.visible = shown
	holder.position = recess_point(index) + Vector3(0, 0, out)
	holder.rotation = Vector3(0, 0, turn)
	var material: StandardMaterial3D = _key_mats[index]
	if material != null:
		material.albedo_color = Color(1, 1, 1).lerp(Color(2.2, 2.2, 2.2), clampf(flash, 0.0, 1.0))

func has_key(index: int) -> bool:
	return _keys[index] != null and is_instance_valid(_keys[index]) and (_keys[index] as Node3D).visible

# --- the scene's setters --------------------------------------------------------------------------

func set_fill(index: int, amount: float, flicker: float = 1.0) -> void:
	fills[index] = amount
	var material: ShaderMaterial = _channel_mats[index]
	material.set_shader_parameter("fill", clampf(amount, 0.0, 1.0))
	material.set_shader_parameter("energy", 1.6 * flicker)

func _sync_seam(breath: float) -> void:
	## The seam's light: the Rift's violet, white-hot once the medallion is lit.
	if _seam_line_mat != null:
		var base: Color = RIFT.darkened(0.15).lerp(RIFT_HOT * 2.2, clampf(lit, 0.0, 1.0))
		_seam_line_mat.albedo_color = Color(base * (0.75 + 0.25 * breath) * (1.3 if hovered else 1.0), 1.0)

func set_lit(amount: float) -> void:
	## The medallion: dark violet to white-violet, with its halo and the lamp.
	lit = amount
	_sync_seam(1.0)
	var cold: Color = RIFT.darkened(0.3)
	var hot: Color = RIFT_HOT * 1.8
	_mark_mat.albedo_color = cold.lerp(hot, clampf(amount, 0.0, 1.0))
	_halo_mat.albedo_color = Color(RIFT, 0.85 * clampf(amount, 0.0, 1.0))
	_sync_light()

func set_open(amount: float) -> void:
	## The leaves apart, `amount` of the way; the light behind them pours out as they go.
	opened = amount
	for i in range(_leaves.size()):
		var side: float = -1.0 if i == 0 else 1.0
		(_leaves[i] as Node3D).position = Vector3(side * PART * amount, 0.0, -0.06 * amount)
	_light_mat.albedo_color = Color(RIFT_HOT, clampf(0.12 + 1.6 * amount, 0.0, 1.0) * 0.95)
	_seam_mat.albedo_color = Color(RIFT, clampf(0.55 + amount, 0.0, 1.0))
	## The seam's ribbon is between the leaves: it splits with them, so it goes as they part.
	_seam_node.visible = amount < 0.04
	_sync_seam(1.0)
	_sync_light()

func set_miss(amount: float) -> void:
	## A missing keystone's recess flashing coral: every recess whose keystone the party lacks.
	miss = amount
	for i in range(_floor_mats.size()):
		var material: StandardMaterial3D = _floor_mats[i]
		if held(i):
			material.albedo_color = RECESS_FLOOR.lerp(KeystoneMarks.tone(mine_of(i)), 0.45 * hint)
		else:
			material.albedo_color = RECESS_FLOOR.lerp(KeystoneMarks.tone(mine_of(i)), 0.18 * hint).lerp(CORAL * 1.6, clampf(amount, 0.0, 1.0))

func set_hint(amount: float) -> void:
	hint = amount
	set_miss(miss)

func set_shudder(offset: Vector3) -> void:
	if _shake != null:
		_shake.position = offset

func _sync_light() -> void:
	if _light != null:
		_light.light_energy = 2.4 * lit + 9.0 * opened

func rest() -> void:
	## The door as it stands in the hall: shut, its channels dark, its keystones in the party's
	## pockets, every recess faintly lit.
	set_open(0.0)
	set_lit(0.0)
	for i in range(RECESS.size()):
		set_fill(i, 0.0)
		if _keys[i] != null and is_instance_valid(_keys[i]):
			(_keys[i] as Node3D).visible = false
	set_shudder(Vector3.ZERO)
	hint = 1.0
	set_miss(0.0)

func fade_light(seconds: float) -> void:
	## The light it let out goes as the party walks through it, so nothing is left hanging in the
	## tunnel's mouth.
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_light_mat, "albedo_color:a", 0.0, seconds)
	tween.tween_property(_seam_mat, "albedo_color:a", 0.0, seconds)
	tween.tween_property(_halo_mat, "albedo_color:a", 0.0, seconds)
	tween.tween_property(_light, "light_energy", 0.0, seconds)

func _process(delta: float) -> void:
	## At rest the recesses breathe their hint, and the seam's light with them.
	_clock += delta
	if opened <= 0.001 and miss <= 0.001:
		var breath: float = 0.75 + 0.25 * sin(_clock * 1.6)
		for i in range(_floor_mats.size()):
			var tone: Color = KeystoneMarks.tone(mine_of(i))
			var share: float = (0.5 if held(i) else 0.2) * hint * breath * (1.25 if hovered else 1.0)
			(_floor_mats[i] as StandardMaterial3D).albedo_color = RECESS_FLOOR.lerp(tone, share)
		_seam_mat.albedo_color = Color(RIFT, (0.45 + 0.15 * sin(_clock * 1.1)) * (1.3 if hovered else 1.0))
		_sync_seam(0.5 + 0.5 * sin(_clock * 1.1))

# --- the keystone in the round --------------------------------------------------------------------

static var _meshes: Dictionary = {}

static func keystone_mesh(mine: String, tall: float) -> ArrayMesh:
	## The keystone's drawing (KeystoneMarks) cut out of a thick slab: its face in the drawing's
	## tones (the right half a shade darker), a bevel round every edge lit from the top left, its
	## sides in ink, its marks raised on the face. The 2D drawing and this are the same shape.
	var key: String = "%s|%.3f" % [mine, tall]
	if _meshes.has(key):
		return _meshes[key]
	var scale: float = tall / 62.5
	var thick: float = KEY_THICK
	var bevel_units: float = 1.15
	var bevel: float = bevel_units * scale
	var front: float = thick * 0.5
	var tones: Array = KeystoneMarks.TONES.get(mine, KeystoneMarks.TONES[KeystoneMarks.BLANK])
	var base: Color = tones[0]
	var dark: Color = tones[1]
	var light: Color = tones[2]
	var ink: Color = KeystoneMarks.INK.lightened(0.08)
	var to3 := func(p: Vector2, z: float) -> Vector3: return Vector3((p.x - 32.0) * scale, -(p.y - 31.25) * scale, z)
	var surface := Lowpoly.begin()
	for piece in KeystoneMarks.silhouette(mine):
		var outer: PackedVector2Array = piece.outer
		if Geometry2D.is_polygon_clockwise(outer):
			outer = outer.duplicate()
			outer.reverse()
		var face_outer: PackedVector2Array = _offset(outer, bevel_units)
		var holes: Array = []
		var face_holes: Array = []
		for hole in piece.holes:
			var h: PackedVector2Array = hole
			if Geometry2D.is_polygon_clockwise(h):
				h = h.duplicate()
				h.reverse()
			holes.append(h)
			face_holes.append(_offset(h, -bevel_units))
		## The face, in two tones about the key's middle.
		var halves: Array = _halves_split(face_outer, face_holes, 32.2)
		for side in range(2):
			for half in halves[side]:
				var tris: PackedInt32Array = Geometry2D.triangulate_polygon(half)
				for i in range(0, tris.size(), 3):
					Lowpoly.tri(surface, to3.call(half[tris[i]], front), to3.call(half[tris[i + 1]], front), to3.call(half[tris[i + 2]], front),
						base if side == 0 else dark, Vector3(0, 0, 1))
		## The bevel round its outline and round each hole, and the sides.
		_key_rim(surface, outer, face_outer, to3, front, bevel, thick, base, dark, light, ink, false)
		for k in range(holes.size()):
			_key_rim(surface, holes[k], face_holes[k], to3, front, bevel, thick, base, dark, light, ink, true)
	## The light edge down the shaft, and the marks, a hair proud of the face.
	var marks: Array = [{"poly": KeystoneMarks._poly(KeystoneMarks.EDGE), "tone": 2}]
	marks.append_array(KeystoneMarks.parts(mine).get("marks", []))
	for mark in marks:
		var poly := PackedVector2Array()
		if (mark as Dictionary).has("circle"):
			var c: Array = mark.circle
			poly = KeystoneMarks._ring(float(c[0]), float(c[1]), float(c[2]), 6, 0.0)
		else:
			poly = mark.poly
		if Geometry2D.is_polygon_clockwise(poly):
			poly = poly.duplicate()
			poly.reverse()
		var tone: Color = [base, dark, light][clampi(int(mark.get("tone", 2)), 0, 2)]
		var tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
		for i in range(0, tris.size(), 3):
			Lowpoly.tri(surface, to3.call(poly[tris[i]], front + 0.003), to3.call(poly[tris[i + 1]], front + 0.003), to3.call(poly[tris[i + 2]], front + 0.003), tone, Vector3(0, 0, 1))
	var mesh: ArrayMesh = surface.commit()
	_meshes[key] = mesh
	return mesh

static func _key_rim(surface: SurfaceTool, edge: PackedVector2Array, face: PackedVector2Array, to3: Callable, front: float, bevel: float, thick: float,
		base: Color, dark: Color, light: Color, ink: Color, hole: bool) -> void:
	var n: int = mini(edge.size(), face.size())
	for i in range(n):
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[(i + 1) % n]
		var fa: Vector2 = face[i]
		var fb: Vector2 = face[(i + 1) % n]
		## Which way this stretch of edge faces, in the drawing (y down): its outward normal.
		var along: Vector2 = (b - a).normalized()
		var normal := Vector2(along.y, -along.x)
		if hole:
			normal = -normal
		## Lit from the top left: up (y negative in the drawing) and left are the light side.
		var lit_side: float = normal.dot(Vector2(-0.55, -0.85))
		var tone: Color = light.lerp(base, 0.35) if lit_side > 0.35 else (base if lit_side > -0.35 else dark.darkened(0.2))
		var out3 := Vector3(normal.x, -normal.y, 0.8)
		Lowpoly.quad(surface, to3.call(a, front - bevel), to3.call(b, front - bevel), to3.call(fb, front), to3.call(fa, front), tone, out3)
		Lowpoly.quad(surface, to3.call(a, -thick * 0.5), to3.call(b, -thick * 0.5), to3.call(b, front - bevel), to3.call(a, front - bevel), ink, Vector3(normal.x, -normal.y, 0.0))

# --- 2D helpers -----------------------------------------------------------------------------------

static func _area(poly: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		sum += a.x * b.y - b.x * a.y
	return absf(sum) * 0.5

static func _centre(poly: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p in poly:
		sum += p
	return sum / float(maxi(1, poly.size()))

static func _miter(poly: PackedVector2Array, by: float) -> PackedVector2Array:
	var n: int = poly.size()
	var out := PackedVector2Array()
	for i in range(n):
		var a: Vector2 = poly[(i + n - 1) % n]
		var p: Vector2 = poly[i]
		var c: Vector2 = poly[(i + 1) % n]
		var e1: Vector2 = (p - a).normalized()
		var e2: Vector2 = (c - p).normalized()
		var n1 := Vector2(-e1.y, e1.x)
		var n2 := Vector2(-e2.y, e2.x)
		var bis: Vector2 = n1 + n2
		if bis.length_squared() < 1e-8:
			bis = n1 if n1.length_squared() > 0.0 else n2
		bis = bis.normalized()
		var k: float = maxf(0.45, bis.dot(n1) if n1.length_squared() > 0.0 else 1.0)
		out.append(p + bis * (by / k))
	return out

static func _offset(poly: PackedVector2Array, by: float) -> PackedVector2Array:
	## The outline moved in by `by` (out, for a negative), point for point, so a bevel can join the
	## two: each corner along its bisector, mitred and clamped.
	if is_zero_approx(by):
		return poly
	var one: PackedVector2Array = _miter(poly, absf(by))
	var other: PackedVector2Array = _miter(poly, -absf(by))
	var smaller: bool = _area(one) < _area(other)
	if by > 0.0:
		return one if smaller else other
	return other if smaller else one

static func _solid(poly: PackedVector2Array) -> PackedVector2Array:
	## The outline wound as a solid is (not clockwise).
	if not Geometry2D.is_polygon_clockwise(poly):
		return poly
	var out: PackedVector2Array = poly.duplicate()
	out.reverse()
	return out

static func _grow(poly: PackedVector2Array, by: float) -> Array:
	## The outline pushed out by `by`, whichever way it was wound: the solid pieces of it.
	var best: Array = []
	var best_area: float = -1.0
	for sign in [1.0, -1.0]:
		var pieces: Array = Geometry2D.offset_polygon(poly, by * sign, Geometry2D.JOIN_MITER).filter(func(p: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(p))
		var total: float = 0.0
		for piece in pieces:
			total += _area(piece)
		if total > best_area:
			best_area = total
			best = pieces
	return best

static func _union(polys: Array) -> Dictionary:
	## Overlapping outlines merged: {outers, holes}, outers counter-clockwise, holes clockwise.
	var outers: Array = []
	var holes: Array = []
	for poly in polys:
		var current: PackedVector2Array = poly
		var merged: bool = true
		while merged:
			merged = false
			for i in range(outers.size()):
				var result: Array = Geometry2D.merge_polygons(outers[i], current)
				var solids: Array = result.filter(func(p: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(p))
				if solids.size() == 1:
					current = solids[0]
					for p in result:
						if Geometry2D.is_polygon_clockwise(p):
							holes.append(p)
					outers.remove_at(i)
					merged = true
					break
		outers.append(current)
	## A hole the outlines left that a later piece filled is no hole.
	var kept: Array = []
	for hole in holes:
		var inside: bool = false
		for outer in outers:
			if Geometry2D.is_point_in_polygon(_centre(hole), outer):
				inside = true
		var filled: bool = false
		for poly in polys:
			if Geometry2D.is_point_in_polygon(_centre(hole), poly):
				filled = true
		if inside and not filled:
			var reversed: PackedVector2Array = hole.duplicate()
			reversed.reverse()
			kept.append(reversed)
	return {"outers": outers, "holes": kept}

static func _halves_split(outer: PackedVector2Array, holes: Array, cut: float) -> Array:
	## `outer` less its holes, in two lists of simple pieces either side of x = cut.
	var big: float = 10000.0
	var sides: Array = [PackedVector2Array([Vector2(-big, -big), Vector2(cut, -big), Vector2(cut, big), Vector2(-big, big)]),
		PackedVector2Array([Vector2(cut, -big), Vector2(big, -big), Vector2(big, big), Vector2(cut, big)])]
	var out: Array = [[], []]
	for side in range(2):
		var pieces: Array = Geometry2D.intersect_polygons(outer, sides[side]).filter(func(p: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(p))
		for hole in holes:
			var next: Array = []
			for piece in pieces:
				for part in Geometry2D.clip_polygons(piece, hole):
					if not Geometry2D.is_polygon_clockwise(part):
						next.append(part)
			pieces = next
		out[side] = pieces
	return out

static func _halves(outer: PackedVector2Array, holes: Array, cut: float) -> Array:
	var split: Array = _halves_split(outer, holes, cut)
	return split[0] + split[1]
