extends "res://view/battle/ruins.gd"
## What the city left in the passages between its halls (December 16, 2026; the owner's pick
## after the second round of ruins: "a broken arch, a fallen lintel, or a length of channel here
## and there, so the walk reads as passing through the city").
##
## A tunnel (tunnel.gd) gets one to three pieces, by its seed, at fixed places along the stretch
## the party walks: midway between the tunnel's own timber or crystals (tunnel.gd `_accents`),
## round the bend from the room (none shows from the crossroads) and never at the far mouth. A
## piece is of the hall of that part of the tunnel (`_biome_at`): the room left behind for the
## first place, the room ahead for the others. Each is cut with the room ruins' kit in the
## tunnel's own frame at its place (x across toward one wall, y up from the floor's middle, z back
## up the tunnel toward the party), hugging the tunnel's real rock (`_wall_at`, `_drop`); a piece
## that runs along the tunnel is cut a length at a time, each in the frame where it stands, so it
## follows the bend.
##
## Nothing stands in the walk's way. The walk's eye passes down the middle at 1.95 m: the middle
## is kept clear from the floor to `CLEAR_HIGH` for `CLEAR_HALF` either side. What spans the
## tunnel stays above that; what lies on the floor lies against the walls.
##
## The plan comes from the tunnel's seed alone (`_plan`). Nothing is cut in a room's stub (its one
## place, at 11.6 m, cannot be seen from the room): the walk's build of the rest of the tunnel cuts
## every place, one piece a frame from the frame after its own, while the party is still in the
## room. A tunnel's pieces are one mesh in its rock, and one more each for what glows and for
## what runs where they have any: three at most (only the Rift has both). No lights.

## The places: every `PLACE_STEP` along the tunnel from `PLACE_FROM` on (tunnel.gd `_steps`),
## midway between its timber frames and crystals, from `FIRST` in to `LAST` short of the far end:
## 11.6, 17.1 and 22.6 m. (The one at 6.1 m showed inside the mouth from the crossroads, and the
## owner has twice not picked dressing the mouths; from 11.6 m on the bend hides a piece.)
const PLACE_STEP := 5.5
const PLACE_FROM := 3.75
const FIRST := 8.0
const LAST := 5.0
## The walk's way through: kept clear this far either side of the middle, up to this height.
const CLEAR_HALF := 1.0
const CLEAR_HIGH := 2.8

const Biomes = preload("res://view/battle/biomes.gd")

## Each hall's pieces, cut by `_cut_<name>`.
const HALLS: Dictionary = {
	"QUARRY": ["arch", "steps", "lining"],
	"SEEPS": ["channel", "aqueduct", "fountain"],
	"GLASS_VEINS": ["window", "doorway", "colonnade", "glass_arch"],
	"WARRENS": ["overgrown", "arbor", "terraces"],
	"FURNACE": ["race", "forge_door", "flue"],
	"GEODE": ["gilt_arch", "treasury", "stair"],
	"RIFT": ["adrift_arch", "adrift_wall", "adrift_window", "adrift_channel"],
}
## Pieces that need the floor to fall away under them (a flight of steps on the level reads as
## nothing): the least the floor drops across `SLOPE_SPAN` either side of the place.
const SLOPED: Array = ["steps", "stair"]
## The gardens' dressed stone, warmed (warrens.gd has the same).
const WARM_STONE := Color("c87048")
const SLOPE_SPAN := 2.0
const SLOPE_LEAST := 0.45

## The rig's switches (build/ruins/tunnels/shoot.gd), never set by the game: {"off": true}
## leaves tunnels bare, {"pieces": [names]} puts these pieces at a tunnel's places in turn,
## {"count": n} how many places get one; `usec` gathers each build's time.
static var rig: Dictionary = {}

var tunnel: Node3D
## The tunnel distance the frame `_at` stands at.
var _at_s: float = 0.0
## The tube's ring distances, and each ring as (across, up) points, kept as read.
var _ring_s: Array = []
var _rings: Dictionary = {}
## The hall whose glow, and whose running water or lava, this build's extra mesh is.
var _glow_mine: String = ""
var _flow_mine: String = ""
var _glow_biome: Dictionary = {}
var _flow_biome: Dictionary = {}
var _glow_color := Color.WHITE
var _glow_power: float = 1.0
## The build's stone and glow as plain arrays (corners, normals, colors): cut through the kit's
## own shapes, taken over below, without a SurfaceTool, whose commit cost as much as the cutting.
var _sv := PackedVector3Array()
var _sn := PackedVector3Array()
var _sc := PackedColorArray()
var _gv := PackedVector3Array()
var _gn := PackedVector3Array()
var _gc := PackedColorArray()

# --- the plan ------------------------------------------------------------------------------------

## The pieces still to cut, when they are cut one a frame (`dress` with `later`), and those cut.
var _queue: Array = []
var _done: Array = []
var _tree: SceneTree

func dress(into: Node3D, from_s: float, to_s: float, later: bool = false) -> void:
	## Cuts the pieces whose places lie between `from_s` and `to_s` into `into` (tunnel.gd `build`
	## calls this after the tube). With `later` (the walk's build, in the frame the walk begins)
	## they are cut one a frame from the next frame on and hung together after the last, while the
	## party is still in the room: the frame the walk begins in only plans them.
	if bool(rig.get("off", false)) or into == null or into.curve == null:
		return
	var began: int = Time.get_ticks_usec()
	tunnel = into
	_ring_s = Array(into.ring_distances(into.length))
	var here: Array = into._steps(from_s, to_s, PLACE_STEP, PLACE_FROM)
	_solid = Lowpoly.begin()
	_glow = null
	_flow = null
	_tool = _solid
	_queue = _plan().filter(func(piece: Dictionary) -> bool: return here.has(piece.s))
	if rig.has("usec"):
		rig["plan"] = Time.get_ticks_usec() - began
	if _queue.is_empty():
		return
	if later and into.is_inside_tree() and not bool(rig.get("now", false)):
		## Kept by the tunnel while it cuts: freed with it if the walk is over first.
		into.set_meta("ruins_cutter", self)
		_tree = into.get_tree()
		_tree.process_frame.connect(_cut_next)
		if rig.has("usec"):
			(rig.usec as Array).append(Time.get_ticks_usec() - began)
		return
	while not _queue.is_empty():
		_cut_one()
	_finish()
	if rig.has("usec"):
		(rig.usec as Array).append(Time.get_ticks_usec() - began)

func _cut_next() -> void:
	## One piece of a tunnel cut a frame at a time; the last hangs them all.
	var began: int = Time.get_ticks_usec()
	if not is_instance_valid(tunnel) or not tunnel.is_inside_tree():
		_tree.process_frame.disconnect(_cut_next)
		return
	_cut_one()
	if _queue.is_empty():
		_tree.process_frame.disconnect(_cut_next)
		_finish()
		tunnel.remove_meta("ruins_cutter")
	if rig.has("usec"):
		(rig.usec as Array).append(Time.get_ticks_usec() - began)

func _cut_one() -> void:
	var piece: Dictionary = _queue.pop_front()
	var cut_began: int = Time.get_ticks_usec()
	_cut_piece(piece)
	if rig.has("usec"):
		rig["each"] = rig.get("each", []) + ["%s %d" % [piece.name, Time.get_ticks_usec() - cut_began]]
	_done.append("%s %.1f %s v%d w%d" % [piece.name, float(piece.s), "R" if float(piece.side) > 0.0 else "L", variant, wear])

func _finish() -> void:
	if _done.is_empty():
		return
	_hang()
	tunnel.set_meta("tunnel_ruins", _done)

func planned(into: Node3D) -> Array:
	## The tunnel's pieces as [place, name] (tunnel.gd keeps its timber clear of the arches).
	if bool(rig.get("off", false)) or into == null or into.curve == null:
		return []
	tunnel = into
	return _plan().map(func(piece: Dictionary) -> Array: return [float(piece.s), str(piece.name)])

func _plan() -> Array:
	## The whole tunnel's pieces: {s, name, mine, variant, side}, by its seed alone. The places
	## are taken in order down the tunnel, and a place past the turn is of the next hall's pieces.
	var places: Array = tunnel._steps(0.0, INF, PLACE_STEP, PLACE_FROM).filter(func(s: float) -> bool: return s >= FIRST and s <= float(tunnel.length) - LAST)
	var pick := RandomNumberGenerator.new()
	pick.seed = ("%d|tunnel ruins" % int(tunnel._seed)).sha256_text().substr(0, 15).hex_to_int()
	## One to three a tunnel, two most often.
	var count: int = [1, 2, 2, 3, 2, 1, 3, 2][pick.randi() % 8]
	if rig.has("count"):
		count = int(rig.count)
	count = mini(count, places.size())
	var order: Array = places.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j: int = pick.randi_range(0, i)
		var swap: Variant = order[i]
		order[i] = order[j]
		order[j] = swap
	var chosen: Array = order.slice(0, count)
	if rig.has("places"):
		chosen = places.filter(func(s: float) -> bool: return (rig.places as Array).any(func(at: float) -> bool: return absf(at - s) < 0.5))
	chosen.sort()
	var forced: Array = rig.get("pieces", [])
	var used: Array = []
	var out: Array = []
	for index in range(chosen.size()):
		var s: float = chosen[index]
		var hall: String = str(tunnel._biome_at(s).get("mine", ""))
		var names: Array = HALLS.get(hall, []).filter(func(name: String) -> bool: return not used.has(name) and (not SLOPED.has(name) or _falls(s)))
		var name: String = ""
		if index < forced.size() and HALLS.get(hall, []).has(str(forced[index])):
			name = str(forced[index])
		elif not names.is_empty():
			name = str(names[pick.randi() % names.size()])
		var side: float = 1.0 if pick.randf() < 0.5 else -1.0
		var turn: int = pick.randi_range(0, 2)
		if name.is_empty():
			continue
		used.append(name)
		out.append({"s": s, "name": name, "mine": hall, "variant": turn, "side": side})
	## In the gardens, a place with no piece is half the time a stretch of roof overgrown.
	for s in places:
		if chosen.has(s) or str(tunnel._biome_at(s).get("mine", "")) != "WARRENS" or rig.has("places"):
			continue
		if pick.randf() < 0.5:
			out.append({"s": s, "name": "roof", "mine": "WARRENS", "variant": 0, "side": 1.0})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.s) < float(b.s))
	return out

func _falls(s: float) -> bool:
	## Whether the floor falls away enough about `s` for a flight of steps.
	return tunnel.point_at(s - SLOPE_SPAN).y - tunnel.point_at(s + SLOPE_SPAN).y >= SLOPE_LEAST

func _cut_piece(piece: Dictionary) -> void:
	var s: float = piece.s
	## The hall's palette in the rock the tube has here (it turns toward the next hall's past the
	## middle of the tunnel), so the dressed stone sits in it as it does in a room.
	biome = (tunnel._biome_at(s) as Dictionary).duplicate()
	biome.rock = tunnel._tone("rock", s)
	biome.rock_dark = tunnel._tone("rock_dark", s)
	mine = str(piece.mine)
	stretch = stretch_of(tunnel._biome_at(s))
	wear = clampi(stretch, 0, 2)
	variant = int(piece.variant)
	if rig.has("variant"):
		variant = int(rig.variant)
	if rig.has("wear"):
		wear = int(rig.wear)
	_rng.seed = int(tunnel._seed) * 7919 + int(s * 10.0) * 31 + 5
	_palette()
	if mine == "WARRENS":
		## Garden stone warmed toward a terracotta ochre, as the gardens' rooms have it
		## (warrens.gd `_palette`): under the green lamp it reads ochre and the growth green.
		_stone = _stone.lerp(Color(rig.get("warm", WARM_STONE)), float(rig.get("warm_mix", 0.8)))
		_pale = _stone.lightened(0.14)
		_shade = _stone.darkened(0.2)
	_stand(s, float(piece.side))
	_tool = _solid
	if has_method("_cut_" + str(piece.name)):
		call("_cut_" + str(piece.name))
	_tool = _solid

func _hang() -> void:
	## The build's pieces in the tunnel: the stone in its rock, what glows in a glow of the kind
	## its crystals have, what runs in the hall's own water or lava.
	if not _sv.is_empty():
		var node := MeshInstance3D.new()
		node.name = "TunnelRuins"
		node.mesh = _arrays_mesh(_sv, _sn, _sc)
		node.material_override = tunnel._rock
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_meta("tunnel_ruin", true)
		tunnel.add_child(node)
	if not _gv.is_empty():
		var lit := MeshInstance3D.new()
		lit.name = "TunnelRuinsGlow"
		lit.mesh = _arrays_mesh(_gv, _gn, _gc)
		lit.material_override = _glass_material() if _glow_mine == "GLASS_VEINS" else tunnel._glowing(_glow_color, _glow_power, _glow_biome)
		lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lit.set_meta("tunnel_ruin", true)
		tunnel.add_child(lit)
	if _flow != null:
		var run := MeshInstance3D.new()
		run.name = "TunnelRuinsFlow"
		run.mesh = _flow.commit()
		run.material_override = _flow_material()
		run.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		run.set_meta("tunnel_ruin", true)
		tunnel.add_child(run)

func _glass_material() -> StandardMaterial3D:
	## Glass that catches the light: the room's own crystal glow (chamber.gd `_glowing`: the
	## same features, so it asks for no shader the hall's rooms have not built), glossy, a rim, and
	## its glow held low so the facets' own shades show.
	var color: Color = RoomLook.glow(_glow_biome, _glow_color)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color.lightened(0.1)
	m.roughness = float(rig.get("glass_rough", 0.12))
	m.metallic = 0.2
	m.metallic_specular = 0.9
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = float(rig.get("glass_energy", 0.6)) * float(_glow_biome.get("glow_energy", 1.0))
	m.rim_enabled = true
	m.rim = 0.4
	if str(rig.get("glass", "")) == "flat":
		return tunnel._glowing(_glow_color, _glow_power, _glow_biome)
	return m

static func _arrays_mesh(corners: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _flow_material() -> ShaderMaterial:
	## The room's own running shader for the hall (the same Shader the hall's pieces hang theirs
	## with, so the walk compiles nothing new): the Seeps' water, the Furnace's lava, the kit's
	## water anywhere else.
	var material := ShaderMaterial.new()
	match _flow_mine:
		"SEEPS":
			var Seeps: GDScript = load("res://view/battle/ruins/seeps.gd")
			if Seeps._seep_shader == null:
				var made := Shader.new()
				made.code = Seeps.SEEP_SHADER
				Seeps._seep_shader = made
			material.shader = Seeps._seep_shader
		"FURNACE":
			var Furnace: GDScript = load("res://view/battle/ruins/furnace.gd")
			if Furnace._lava_run_shader == null:
				var made := Shader.new()
				made.code = Furnace.LAVA_RUN_SHADER
				Furnace._lava_run_shader = made
			material.shader = Furnace._lava_run_shader
			return material
		_:
			if _flow_shader == null:
				_flow_shader = Shader.new()
				_flow_shader.code = FLOW_SHADER
			material.shader = _flow_shader
	var look: Dictionary = _flow_biome
	if _flow_mine == "RIFT":
		## What runs in the Rift is the Seeps' water, as the Rift's rooms have it, running
		## backwards: up out of its pool and up its channel (the owner, December 16, 2026).
		material.set_shader_parameter("speed", -1.6)
		look = {"water_tint": Color("10303c").lightened(0.12), "water_glow": Color("2ad8c0").lightened(0.05), "fog": Color("0c0618"), "accent": Color("2ad8c0")}
	material.set_shader_parameter("tint", look.get("water_tint", Color(look.get("fog", Color("0f2027"))).lightened(0.25)))
	material.set_shader_parameter("glow", Color(look.get("water_glow", Color(look.get("accent", Color("5fe0d0"))))).lightened(0.3))
	return material

func _glowing() -> void:
	## What glows (`_glow`): one mesh a build, in the first hall that glowed in it.
	if _glow == null:
		_glow_mine = mine
		_glow_biome = biome
		_glow_color = _glow_tone()
		_glow_power = _glow_energy()
	super()

# --- the kit, cut into plain arrays ---------------------------------------------------------------
##
## The kit's shapes as ruins.gd cuts them, emitting into `_sv`/`_gv` (by whether `_tool` is the
## glow) rather than a SurfaceTool: a tunnel's pieces are cut inside a room's build step and in
## the walk's first frame, where the time is short.

func _emit(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, tone: Color) -> void:
	if _glow != null and _tool == _glow:
		_gv.append(a)
		_gv.append(b)
		_gv.append(c)
		_gn.append(normal)
		_gn.append(normal)
		_gn.append(normal)
		_gc.append(tone)
		_gc.append(tone)
		_gc.append(tone)
	else:
		_sv.append(a)
		_sv.append(b)
		_sv.append(c)
		_sn.append(normal)
		_sn.append(normal)
		_sn.append(normal)
		_sc.append(tone)
		_sc.append(tone)
		_sc.append(tone)

func _tri(a: Vector3, b: Vector3, c: Vector3, tone: Color, facing: Vector3 = Vector3.ZERO) -> void:
	## Lowpoly.tri: (b - a) x (c - a) out of the solid, or turned to `facing`.
	var normal: Vector3 = (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	if facing != Vector3.ZERO and normal.dot(facing) < 0.0:
		_emit(a, b, c, - normal, tone)
	else:
		_emit(a, c, b, normal, tone)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: Color, facing: Vector3) -> void:
	var normal: Vector3 = (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		normal = (c - a).cross(d - a)
		if normal.length_squared() < 1e-12:
			return
	normal = normal.normalized()
	## (Wound as Lowpoly.tri winds: the same two triangles, one way or the other.)
	if normal.dot(facing) < 0.0:
		_emit6(a, b, c, d, - normal, tone)
	else:
		_emit6(a, d, c, b, normal, tone)

func _emit6(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, tone: Color) -> void:
	## A quad's two triangles, (a, b, c) and (a, c, d), into the stone or the glow.
	if _glow != null and _tool == _glow:
		_gv.append(a)
		_gv.append(b)
		_gv.append(c)
		_gv.append(a)
		_gv.append(c)
		_gv.append(d)
		for i in range(6):
			_gn.append(normal)
			_gc.append(tone)
	else:
		_sv.append(a)
		_sv.append(b)
		_sv.append(c)
		_sv.append(a)
		_sv.append(c)
		_sv.append(d)
		for i in range(6):
			_sn.append(normal)
			_sc.append(tone)

func _box(centre: Vector3, size: Vector3, tone: Color, turn: Basis = Basis.IDENTITY, jitter: float = 0.0) -> void:
	## The kit's box, its corners from the frame's axes and two shades drawn, not six.
	if jitter > 0.0:
		super(centre, size, tone, turn, jitter)
		return
	var b: Basis = _at.basis * turn
	var o: Vector3 = _at * centre
	var hx: Vector3 = b.x * (size.x * 0.5)
	var hy: Vector3 = b.y * (size.y * 0.5)
	var hz: Vector3 = b.z * (size.z * 0.5)
	var p000: Vector3 = o - hx - hy - hz
	var p100: Vector3 = o + hx - hy - hz
	var p010: Vector3 = o - hx + hy - hz
	var p110: Vector3 = o + hx + hy - hz
	var p001: Vector3 = o - hx - hy + hz
	var p101: Vector3 = o + hx - hy + hz
	var p011: Vector3 = o - hx + hy + hz
	var p111: Vector3 = o + hx + hy + hz
	var side: Color = Lowpoly.shade(tone, _rng, 0.05)
	var end: Color = Lowpoly.shade(tone, _rng, 0.05)
	_quad(p000, p100, p110, p010, end, - hz)
	_quad(p001, p011, p111, p101, end, hz)
	_quad(p000, p001, p101, p100, tone.darkened(0.08), - hy)
	_quad(p010, p110, p111, p011, tone.lightened(0.03), hy)
	_quad(p000, p010, p011, p001, side, - hx)
	_quad(p100, p101, p111, p110, side, hx)

func _stump(centre: Vector3, size: Vector3, tone: Color, bite: float = 0.35, turn: Basis = Basis.IDENTITY, jitter: float = 0.0) -> void:
	var h := size * 0.5
	var corners: Array = []
	var whole: int = _rng.randi_range(0, 3)
	var top: int = 0
	for z in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for x in [-1.0, 1.0]:
				var point := Vector3(x * h.x, y * h.y, z * h.z)
				if y > 0.0:
					if top != whole:
						point.y -= size.y * bite * _rng.randf_range(0.35, 1.0)
					top += 1
				if jitter > 0.0:
					point += Vector3(_rng.randf_range(-jitter, jitter), _rng.randf_range(-jitter, jitter), _rng.randf_range(-jitter, jitter))
				corners.append(_at * (centre + turn * point))
	var facing: Basis = _at.basis * turn
	for face in BOX_FACES:
		if (face[4] as Vector3).y > 0.5:
			continue
		_quad(corners[face[0]], corners[face[1]], corners[face[2]], corners[face[3]], Lowpoly.shade(tone, _rng, 0.05), facing * (face[4] as Vector3))
	var up: Vector3 = facing * Vector3.UP
	_tri(corners[2], corners[3], corners[7], Lowpoly.shade(tone.darkened(0.1), _rng, 0.05), up)
	_tri(corners[2], corners[7], corners[6], Lowpoly.shade(tone.darkened(0.17), _rng, 0.05), up)

func _extrude(origin: Transform3D, profile: PackedVector2Array, half: float, tone: Color) -> void:
	var place: Transform3D = _at * origin
	var front: Array = []
	var rear: Array = []
	for point in profile:
		front.append(place * Vector3(point.x, point.y, half))
		rear.append(place * Vector3(point.x, point.y, - half))
	var cuts: PackedInt32Array = Geometry2D.triangulate_polygon(profile)
	var forward: Vector3 = place.basis * Vector3.BACK
	for i in range(0, cuts.size(), 3):
		_tri(front[cuts[i]], front[cuts[i + 1]], front[cuts[i + 2]], Lowpoly.shade(tone, _rng, 0.04), forward)
		_tri(rear[cuts[i]], rear[cuts[i + 1]], rear[cuts[i + 2]], tone.darkened(0.08), - forward)
	var area: float = 0.0
	for i in range(profile.size()):
		var next: Vector2 = profile[(i + 1) % profile.size()]
		area += profile[i].x * next.y - next.x * profile[i].y
	var way: float = 1.0 if area > 0.0 else -1.0
	for i in range(profile.size()):
		var j: int = (i + 1) % profile.size()
		var edge: Vector2 = profile[j] - profile[i]
		_quad(front[i], front[j], rear[j], rear[i], Lowpoly.shade(tone, _rng, 0.06), place.basis * Vector3(edge.y * way, - edge.x * way, 0.0))

static var _ico_made: Array = []

func _lump(centre: Vector3, radius: float, tone: Color, squash: Vector3 = Vector3.ONE, rough: float = 0.18) -> void:
	if _ico_made.is_empty():
		_ico_made = Lowpoly._ico()
	var points: Array = []
	for point in _ico_made[0]:
		points.append(_at * (centre + (point as Vector3) * radius * squash * (1.0 + _rng.randf_range(- rough, rough))))
	var middle: Vector3 = _at * centre
	for face in _ico_made[1]:
		var a: Vector3 = points[face[0]]
		var b: Vector3 = points[face[1]]
		var c: Vector3 = points[face[2]]
		_tri(a, b, c, Lowpoly.shade(tone, _rng, 0.1), (a + b + c) / 3.0 - middle)

func _spike(at: Vector3, radius: float, length: float, tone: Color, lean: Basis = Basis.IDENTITY, edge: Color = Color(0, 0, 0, 0)) -> void:
	var tip: Vector3 = _at * (at + lean * Vector3(0.0, length, 0.0))
	var ring: Array = []
	for i in range(4):
		var angle: float = TAU * float(i) / 4.0 + 0.4
		ring.append(_at * (at + lean * Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)))
	var middle: Vector3 = _at * (at + lean * Vector3(0.0, length * 0.3, 0.0))
	for i in range(4):
		var j: int = (i + 1) % 4
		_tri(ring[i], ring[j], tip, (edge if edge.a > 0.0 and i % 2 == 0 else Lowpoly.shade(tone, _rng, 0.1)), (ring[i] + ring[j] + tip) / 3.0 - middle)

func _prism(foot: Vector3, sides: int, low: float, high: float, height: float, tone: Color, turn: Basis = Basis.IDENTITY, spin: float = 0.0,
		top: bool = true, bottom: bool = false, lid: Color = Color(0, 0, 0, 0)) -> void:
	var ring_low: Array = []
	var ring_high: Array = []
	for i in range(sides):
		var angle: float = TAU * float(i) / float(sides) + spin
		ring_low.append(_at * (foot + turn * Vector3(cos(angle) * low, 0.0, sin(angle) * low)))
		ring_high.append(_at * (foot + turn * Vector3(cos(angle) * high, height, sin(angle) * high)))
	var centre_low: Vector3 = _at * foot
	var centre_high: Vector3 = _at * (foot + turn * Vector3(0.0, height, 0.0))
	var facing: Basis = _at.basis * turn
	for i in range(sides):
		var j: int = (i + 1) % sides
		var mid: float = TAU * (float(i) + 0.5) / float(sides) + spin
		_quad(ring_low[i], ring_low[j], ring_high[j], ring_high[i], Lowpoly.shade(tone, _rng, 0.06), facing * Vector3(cos(mid), 0.0, sin(mid)))
		if top:
			_tri(ring_high[i], ring_high[j], centre_high, tone.lightened(0.1) if lid.a <= 0.0 else lid, facing * Vector3.UP)
		if bottom:
			_tri(ring_low[i], ring_low[j], centre_low, tone.darkened(0.15), facing * Vector3.DOWN)

func _snapped(foot: Vector3, sides: int, low: float, high: float, height: float, tone: Color, turn: Basis = Basis.IDENTITY, spin: float = 0.0,
		slant: float = 0.5, toward: float = 0.0) -> void:
	var ring_low: Array = []
	var ring_high: Array = []
	for i in range(sides):
		var angle: float = TAU * float(i) / float(sides) + spin
		var fall: float = slant * high * (1.0 + cos(angle - toward)) + _rng.randf_range(0.0, 0.14) * high
		ring_low.append(_at * (foot + turn * Vector3(cos(angle) * low, 0.0, sin(angle) * low)))
		ring_high.append(_at * (foot + turn * Vector3(cos(angle) * high, height - fall, sin(angle) * high)))
	var centre_high: Vector3 = _at * (foot + turn * Vector3(0.0, height - slant * high * 0.85, 0.0))
	var facing: Basis = _at.basis * turn
	for i in range(sides):
		var j: int = (i + 1) % sides
		var mid: float = TAU * (float(i) + 0.5) / float(sides) + spin
		_quad(ring_low[i], ring_low[j], ring_high[j], ring_high[i], Lowpoly.shade(tone, _rng, 0.06), facing * Vector3(cos(mid), 0.0, sin(mid)))
		_tri(ring_high[i], ring_high[j], centre_high, Lowpoly.shade(tone.darkened(0.15), _rng, 0.06), facing * Vector3.UP)

func _pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var tone: Color = _glow_tone()
	var points: Array = [_at * a, _at * b, _at * c, _at * d]
	var front: Vector3 = _at.basis * (b - a).cross(c - a)
	for side in [1.0, -1.0]:
		_tri(points[0], points[1], points[2], Lowpoly.shade(tone.lightened(0.12), _rng, 0.08), front * side)
		_tri(points[0], points[2], points[3], Lowpoly.shade(tone.darkened(0.12), _rng, 0.08), front * side)

func _crystal(at: Vector3, radius: float, length: float) -> void:
	var tone: Color = _glow_tone()
	var tip: Vector3 = _at * (at + Vector3(0.0, length, 0.0))
	var ring: Array = []
	for i in range(4):
		var angle: float = TAU * float(i) / 4.0 + 0.4
		ring.append(_at * (at + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)))
	var middle: Vector3 = _at * (at + Vector3(0.0, length * 0.3, 0.0))
	for i in range(4):
		var j: int = (i + 1) % 4
		_tri(ring[i], ring[j], tip, tone.lightened(0.2) if i % 2 == 0 else tone.darkened(0.08), (ring[i] + ring[j] + tip) / 3.0 - middle)

# --- the tunnel's frame and rock -----------------------------------------------------------------

func _frame(s: float, side: float) -> Transform3D:
	## The piece's space at tunnel distance `s`: x across toward the `side` wall (1 the right, -1
	## the left: a mirror), y up from the floor's middle, z back up the tunnel toward the party.
	var right: Vector3 = tunnel._right_at(s)
	return Transform3D(Basis(right * side, Vector3.UP, Vector3(-right.z, 0.0, right.x)), tunnel.point_at(s))

var _side: float = 1.0

func _stand(s: float, side: float = _side) -> void:
	## Cut what follows at tunnel distance `s`, toward the `side` wall.
	_side = side
	_at_s = s
	_at = _frame(s, side)

func _half(s: float) -> float:
	## Half the floor's width at `s`, as the tube lays it (tunnel.gd `_floor_spot`).
	var swell: float = tunnel._swell(s)
	return (1.0 + swell * (0.35 + 0.25 * tunnel._noise.get_noise_1d(s * 0.7 + 11.0))) * tunnel.WIDTH * 0.5

func _tall(s: float) -> float:
	## How much taller than the portals' arch the tube stands at `s` (tunnel.gd `_ring`).
	return 1.0 + tunnel._swell(s) * (0.18 + 0.2 * tunnel._noise.get_noise_1d(s * 0.6 + 40.0))

func _spring(s: float) -> float:
	## Where the tube's walls turn into its head at `s`, over the floor's middle.
	return tunnel.SPRING * _tall(s)

func _ring2d(s: float) -> PackedVector2Array:
	## One of the tube's rings, as (across, up) from the floor's middle there.
	if not _rings.has(s):
		var centre: Vector3 = tunnel.point_at(s)
		var right: Vector3 = tunnel._right_at(s)
		var out := PackedVector2Array()
		for p in tunnel._ring(s):
			var at: Vector3 = p
			out.append(Vector2((at - centre).dot(right), at.y - centre.y))
		_rings[s] = out
	return _rings[s]

var _sections: Dictionary = {}

func _section(s: float) -> PackedVector2Array:
	## The tube's rock across the tunnel at `s` as its mesh has it, between the two rings either
	## side, with across toward the right wall.
	## (Read on a grid of 5 cm, so the many reads of a piece share their sections.)
	s = snappedf(s, 0.05)
	if _sections.has(s):
		return _sections[s]
	var k: int = clampi(_ring_s.bsearch(s), 1, _ring_s.size() - 1)
	var s0: float = _ring_s[k - 1]
	var s1: float = _ring_s[k]
	var a: PackedVector2Array = _ring2d(s0)
	var b: PackedVector2Array = _ring2d(s1)
	var f: float = clampf((s - s0) / maxf(0.001, s1 - s0), 0.0, 1.0)
	var out := PackedVector2Array()
	for i in range(a.size()):
		out.append(a[i].lerp(b[i], f))
	_sections[s] = out
	return out

func _wall_at(s: float, y: float, side: float = _side) -> float:
	## How far from the middle the rock is at height `y` on the `side` wall, at `s`.
	return _ring_x(_section(s), y, side)

func _ring_x(ring: PackedVector2Array, y: float, side: float) -> float:
	var n: int = ring.size()
	var last: int = n / 2
	var chain: Array = range(n - 1, last - 1, -1) if side > 0.0 else range(0, last + 1)
	for i in range(chain.size() - 1):
		var a: Vector2 = ring[chain[i]]
		var b: Vector2 = ring[chain[i + 1]]
		if (y - a.y) * (y - b.y) <= 0.0 and absf(b.y - a.y) > 0.0001:
			return absf(lerpf(a.x, b.x, (y - a.y) / (b.y - a.y)))
	return absf(ring[chain[0]].x) if y < ring[chain[0]].y else 0.0

func _wall_least(s0: float, s1: float, y0: float, y1: float, side: float = _side) -> Vector2:
	## The nearest and the farthest the rock comes on the `side` wall between `s0` and `s1` and
	## heights `y0` and `y1`: where a length of masonry's face goes, and how deep it must run.
	var near: float = INF
	var far: float = 0.0
	for i in range(3):
		var s: float = lerpf(s0, s1, float(i) * 0.5)
		var ring: PackedVector2Array = _section(s)
		for j in range(2):
			var at: float = _ring_x(ring, lerpf(y0, y1, float(j)), side)
			near = minf(near, at)
			far = maxf(far, at)
	return Vector2(near, far)

func _hit(s: float, from: Vector2, way: Vector2) -> float:
	## How far from `from` along `way` the rock is, across the tunnel at `s` (10 if it is not met).
	var ring: PackedVector2Array = _section(s)
	var best: float = 10.0
	var d: Vector2 = way.normalized()
	var flip: float = _side
	for i in range(ring.size() - 1):
		var a := Vector2(ring[i].x * flip, ring[i].y)
		var b := Vector2(ring[i + 1].x * flip, ring[i + 1].y)
		var e: Vector2 = b - a
		var denom: float = d.cross(e)
		if absf(denom) < 1e-6:
			continue
		var t: float = (a - from).cross(e) / denom
		var u: float = (a - from).cross(d) / denom
		if t > 0.0 and u >= 0.0 and u <= 1.0:
			best = minf(best, t)
	return best

func _floor_y(s: float, across: float) -> float:
	## The floor's height (world) at `s`, `across` metres from the middle toward the right wall.
	return tunnel._floor_spot(s, across / maxf(0.5, _half(s))).y

func _drop(x: float, z: float) -> float:
	## The floor's height under a point of the piece, in the piece's frame (the kit's `_rubble`
	## and the rest ask this): read off the tube's own floor.
	var world: Vector3 = _at * Vector3(x, 0.0, z)
	var s: float = _at_s - z
	var across: float = (world - tunnel.point_at(s)).dot(tunnel._right_at(s))
	return _floor_y(s, across) - _at.origin.y

func _reach(z: float = 0.0, from: float = 0.0) -> float:
	## How far it is from `from` across the tunnel to the rock, at the frame's own depth `z`.
	return maxf(0.0, _wall_at(_at_s - z, 0.6) - from)

# --- shapes the tunnel's pieces share ------------------------------------------------------------

func _block(s0: float, s1: float, x0: float, x1: float, y0: float, y1: float, tone: Color, bite: float = 0.0) -> void:
	## A block of masonry along the tunnel from `s0` to `s1`, across from `x0` to `x1` (toward the
	## frame's wall), from `y0` up to `y1`, stood in the frame at its own middle so a run of them
	## follows the bend. `bite` breaks its top (`_stump`).
	var keep: Transform3D = _at
	var keep_s: float = _at_s
	var mid: float = (s0 + s1) * 0.5
	_stand(mid, _side)
	var centre := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0.0)
	var size := Vector3(x1 - x0, y1 - y0, absf(s1 - s0))
	if bite > 0.0:
		_stump(centre, size, tone, bite)
	else:
		_box(centre, size, tone)
	_at = keep
	_at_s = keep_s

func _masonry(s0: float, s1: float, face: float, deep: float, foot: float, lift: float, tops: Array, tone: Color, gaps: Array = [], longs: Vector2 = Vector2(0.55, 1.0), slant: float = 0.0) -> void:
	## Coursed masonry along the `side` wall from `s0` to `s1`: its face `face` from the middle,
	## `deep` into the rock, courses `lift` high from `foot` up, the joints of one course over the
	## middles of the last. `tops` is how many courses stand at points spread evenly from `s0` to
	## `s1` (read between them), so a length steps down to its broken ends; the top stone of each
	## run is broken. `gaps` are [from, to, courses] left out (a doorway). With `slant` the face
	## comes that much nearer the middle by `s1`, so the length is turned to the walk coming down
	## the tunnel (its back stays in the rock).
	var most: int = int(ceil(float(tops.max())))
	for k in range(most):
		var y0: float = foot + lift * float(k)
		var s: float = s0
		var first: bool = true
		while s < s1 - 0.1:
			var long: float = _rng.randf_range(longs.x, longs.y) * (0.5 if first and k % 2 == 1 else 1.0)
			first = false
			long = minf(long, s1 - s)
			if s1 - s - long < 0.25:
				long = s1 - s
			var mid: float = s + long * 0.5
			var high: float = _read(tops, (mid - s0) / maxf(0.01, s1 - s0))
			var open: bool = gaps.any(func(gap: Array) -> bool: return mid > float(gap[0]) and mid < float(gap[1]) and k < int(gap[2]))
			if float(k) + 0.5 < high and not open:
				var tone_k: Color = Lowpoly.shade(tone if (k + int(s * 3.0)) % 2 == 0 else tone.darkened(0.06), _rng, 0.04)
				var out: float = slant * (mid - s0) / maxf(0.01, s1 - s0)
				_block(s, s + long - 0.035, face - out, face + deep, y0, y0 + lift - 0.035, tone_k, 0.3 if float(k) + 1.5 >= high else 0.0)
			s += long

static func _read(points: Array, t: float) -> float:
	## A value read between `points` spread evenly from 0 to 1.
	var at: float = clampf(t, 0.0, 1.0) * float(points.size() - 1)
	var i: int = mini(int(at), points.size() - 2)
	return lerpf(float(points[i]), float(points[i + 1]), at - float(i))

func _fallen(s: float, x: float, size: Vector3, tone: Color) -> void:
	## A dressed block lying where it fell, at `s`, `x` across, half sunk and turned.
	var keep: Transform3D = _at
	var keep_s: float = _at_s
	_stand(s, _side)
	## Turned less the longer it is, and stood off far enough that no corner reaches the walk.
	var yaw: float = _rng.randf_range(-0.7, 0.7) * clampf(0.9 / maxf(size.z, 0.01), 0.2, 1.0)
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _rng.randf_range(-0.35, 0.35)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.25, 0.25))
	var reach: float = absf(cos(yaw)) * size.x * 0.5 + absf(sin(yaw)) * size.z * 0.5 + size.y * 0.2
	x = signf(x) * maxf(absf(x), CLEAR_HALF + 0.1 + reach)
	_box(Vector3(x, _drop(x, 0.0) + size.y * 0.3, 0.0), size, tone, turn)
	_at = keep
	_at_s = keep_s

func _closing(s: float, y: float, size: float) -> void:
	## The rock closing over a length of masonry where it goes back into the wall: a rough lump
	## against the `side` wall at `s`, `y` up.
	var keep: Transform3D = _at
	var keep_s: float = _at_s
	_stand(s, _side)
	var x: float = _wall_at(s, y) - size * 0.1
	_lump(Vector3(x, y, 0.0), size, Lowpoly.shade(_wall_tone(y).lightened(0.04), _rng, 0.04), Vector3(0.6, 1.1, 1.3), 0.25)
	_at = keep
	_at_s = keep_s

func _grown(s: float, y: float, size: float, count: int = 4) -> void:
	## The Fracture through the stone deeper down, at `s` against the `side` wall, `y` up: dark
	## crystal leaning out of the wall and up, never into the walk.
	var keep_tool: SurfaceTool = _tool
	_tool = _solid
	var keep: Transform3D = _at
	var keep_s: float = _at_s
	_stand(s, _side)
	var x: float = _wall_at(s, y) - 0.1
	for i in range(count):
		## Leaning out of the wall no more than up, and never so long it reaches the walk.
		var out: float = _rng.randf_range(0.0, 0.75)
		var lean := Basis(Vector3.BACK, out) * Basis(Vector3.RIGHT, _rng.randf_range(-0.6, 0.6))
		var long: float = minf(size * _rng.randf_range(0.6, 1.25), maxf(0.3, (x - CLEAR_HALF - 0.2) / maxf(0.05, sin(out))))
		_spike(Vector3(x, y, _rng.randf_range(-0.4, 0.4)), long * _rng.randf_range(0.16, 0.24), long, FRACTURE_BODY, lean, FRACTURE_EDGE.darkened(_rng.randf_range(0.0, 0.3)))
	_at = keep
	_at_s = keep_s
	_tool = keep_tool

func _stones(s: float, inset: float, count: int, spring: float) -> Array:
	## An arch ring's stones across the tunnel at `s`, hugging the rock: `count` over the half turn
	## from the right springing (0) to the left, each [inner, outer, outer, inner] (x, y) from
	## `inset` inside the rock to a little into it.
	var c := Vector2(0.0, spring)
	var joints: Array = []
	for i in range(count + 1):
		var angle: float = PI * float(i) / float(count)
		var way := Vector2(cos(angle), sin(angle))
		var reach: float = _hit(s, c, way)
		joints.append([c + way * (reach - inset), c + way * (reach + 0.4)])
	var out: Array = []
	for i in range(count):
		out.append(PackedVector2Array([joints[i][0], joints[i][1], joints[i + 1][1], joints[i + 1][0]]))
	return out

func _voussoirs(s: float, depth: float, inset: float, count: int, spring: float, kept: Array, tone: Color, _pointed: float = 0.0, other: Color = Color(0, 0, 0, 0)) -> Array:
	## An arch ring across the tunnel at `s` (`_stones`), `depth` along the tunnel; only the stones
	## in `kept` are cut. Returns each stone's inner middle (x, y).
	var middles: Array = []
	var stones: Array = _stones(s, inset, count, spring)
	for i in range(count):
		var stone: PackedVector2Array = stones[i]
		middles.append((stone[0] + stone[3]) * 0.5)
		if not kept.has(i):
			continue
		var profile := PackedVector2Array([_clear(stone[0]), stone[1], stone[2], _clear(stone[3])])
		_extrude(Transform3D.IDENTITY, _shrunk(profile, 0.025), depth * 0.5, Lowpoly.shade(tone if i % 2 == 0 or other.a <= 0.0 else other, _rng, 0.05))
	return middles

func _clear(p: Vector2) -> Vector2:
	## A point of something over the walk, lifted out of its way.
	if absf(p.x) < CLEAR_HALF + 0.2 and p.y < CLEAR_HIGH + 0.15:
		return Vector2(p.x, CLEAR_HIGH + 0.15)
	return p

func _shrunk(profile: PackedVector2Array, by: float) -> PackedVector2Array:
	## A stone's outline drawn in a little toward its middle, so the joints show dark.
	var middle := Vector2.ZERO
	for p in profile:
		middle += p
	middle /= float(profile.size())
	var out := PackedVector2Array()
	for p in profile:
		out.append(p + (middle - p).normalized() * by)
	return out

func _jamb(s: float, depth: float, inset: float, y0: float, y1: float, tone: Color, courses: int, broken: float = -1.0, side: float = 1.0) -> float:
	## A pier against the `side` wall (in the frame) at `s`: courses from `y0` to `y1` (or broken
	## off at `broken`), its face `inset` inside the rock. Returns where its face stands.
	var keep: float = _side
	var reach: Vector2 = _wall_least(s - depth * 0.5, s + depth * 0.5, maxf(0.2, y0), y1, side * _side)
	var face: float = maxf(CLEAR_HALF + 0.25, reach.x - inset)
	var top: float = y1 if broken < 0.0 else minf(broken, y1)
	var lift: float = (y1 - y0) / float(courses)
	var y: float = y0
	var i: int = 0
	while y < top - 0.05:
		var next: float = minf(y + lift, top)
		var bite: float = 0.4 if next >= top - 0.01 and broken >= 0.0 else 0.0
		var x0: float = face * side
		var x1: float = (reach.y + 0.35) * side
		var tone_i: Color = Lowpoly.shade(tone if i % 2 == 0 else tone.darkened(0.05), _rng, 0.04)
		var centre := Vector3((x0 + x1) * 0.5, (y + next) * 0.5, 0.0)
		var size := Vector3(absf(x1 - x0), next - y - 0.03, depth + (0.08 if i % 2 == 0 else 0.0))
		if bite > 0.0:
			_stump(centre, size, tone_i, bite)
		else:
			_box(centre, size, tone_i)
		y = next
		i += 1
	_side = keep
	return face

# --- the Quarry: the first dig, dressed stone ---------------------------------------------------

func _broken_ring(count: int, depth: float, inset: float, tone: Color, other: Color, pier: Color, plinth: bool = true) -> Dictionary:
	## An arch across the tunnel at the frame's place: piers in the rock either side, the ring
	## hugging the vault, half of it down by `variant`: the crown (0), one side and its pier (1),
	## or all but the springers (2); deeper, a stone more. What fell lies along the walls' feet.
	## Returns {right, left (the piers' faces), spring, kept, fell}.
	var s: float = _at_s
	var spring: float = _spring(s) - 0.15
	var kept: Array = range(count)
	var right_top: float = -1.0
	var left_top: float = -1.0
	var mid: int = count / 2
	match variant:
		0:
			for i in [mid - 1, mid, mid + 1]:
				kept.erase(i)
			if wear >= 1:
				kept.erase(mid - 2 if _rng.randf() < 0.5 else mid + 2)
		1:
			kept = range(0, mid + 1 - mini(wear, 1))
			left_top = _rng.randf_range(0.7, 1.3)
		2:
			## (Deepest, the right pier is down below its springing, and its springer with it.)
			kept = [0, 1, count - 1] if wear == 0 else ([0, count - 1] if wear == 1 else [count - 1])
			right_top = spring - 0.1 if wear < 2 else spring * 0.7
	var right: float = _jamb(s, depth + 0.1, inset - 0.06, -0.4, spring, pier, 3, right_top, 1.0)
	var left: float = _jamb(s, depth + 0.1, inset - 0.06, -0.4, spring, pier, 3, left_top, -1.0)
	var middles: Array = _voussoirs(s, depth, inset, count, spring, kept, tone, 0.0, other)
	if plinth:
		for side in [1.0, -1.0]:
			var at: float = right if side > 0.0 else left
			_box(Vector3(side * (at + 0.25), 0.0, 0.0), Vector3(0.7, 0.5, depth + 0.3), _shade)
	var fell: int = count - kept.size()
	for k in range(mini(fell + 1, 4)):
		var side: float = -1.0 if (variant == 1 or k % 2 == 1) else 1.0
		var at: float = (left if side < 0.0 else right) - 0.4
		_fallen(s + _rng.randf_range(-1.6, 1.6), side * maxf(CLEAR_HALF + 0.45, at), Vector3(0.5, 0.4, 0.8), tone)
	return {"right": right, "left": left, "spring": spring, "kept": kept, "fell": fell, "middles": middles}

func _cut_arch() -> void:
	## A dressed arch the gallery was carried through, broken as `_broken_ring` has it.
	var s: float = _at_s
	var ring: Dictionary = _broken_ring(9, 0.85, 0.48, _pale, _stone, _stone)
	var spring: float = ring.spring
	_rubble(Vector3(float(ring.right) - 0.35, 0.0, 0.6), Vector2(0.2, 0.9), 2, _stone, 0.3)
	_rubble(Vector3(- float(ring.left) + 0.35, 0.0, -0.4), Vector2(0.2, 0.9), 2, _stone, 0.3)
	if wear >= 1:
		_crack(Vector3(float(ring.right), spring - 0.2, 0.48), Vector3(float(ring.right), spring - 1.3, 0.48), 0.04, Vector3.LEFT)
		_grown(s + 0.6, 0.4, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_side = - _side
		_grown(s - 0.5, spring * 0.8, 0.9, 4)
		_side = - _side

func _cut_steps(walls: bool = true) -> void:
	## A flight of steps cut down the fall of the floor, the gallery's string walls at either
	## side. Whole but chipped (0); its middle treads gone to rubble (1); half its width under a
	## fall of rock from one wall (2).
	var s: float = _at_s
	var count: int = 5
	var long: float = 0.85
	var from: float = s - long * float(count) * 0.5
	var lost: Array = []
	match variant:
		1:
			lost = [2] if wear == 0 else [1, 2]
		_:
			if wear >= 1:
				lost = [_rng.randi_range(1, count - 2)]
	var buried: bool = variant == 2
	for k in range(count):
		var s0: float = from + long * float(k)
		var s1: float = s0 + long
		var top: float = maxf(_floor_y(s0, -0.3), _floor_y(s0, 0.3)) + 0.05
		var under: float = minf(_floor_y(s1, -0.3), _floor_y(s1, 0.3)) - 0.3
		_stand(s0 + long * 0.5, _side)
		var y0: float = under - _at.origin.y
		var y1: float = top - _at.origin.y
		var reach: float = _wall_at(s0 + long * 0.5, 0.3, _side) + 0.2
		var left: float = - (_wall_at(s0 + long * 0.5, 0.3, - _side) + 0.2)
		if lost.has(k):
			## Gone: what is left is its broken ends in the heaps.
			_stump(Vector3(reach - 0.45, (y0 + y1) * 0.5, 0.0), Vector3(0.9, y1 - y0, long - 0.05), _stone, 0.5)
			_stump(Vector3(left + 0.35, (y0 + y1) * 0.5, 0.0), Vector3(0.7, y1 - y0, long - 0.05), _stone, 0.5)
			_rubble(Vector3(0.0, 0.0, 0.0), Vector2(0.8, 0.3), 2, _stone, 0.2)
			continue
		var x0: float = left
		if buried:
			## Broken off short of the left wall, its broken slab sunk at the edge.
			x0 = -0.2 + _rng.randf_range(-0.25, 0.25)
			_box(Vector3(x0 - 0.45, y1 - 0.2, 0.0), Vector3(0.8, 0.2, long - 0.15), _stone.darkened(0.08), Basis(Vector3.BACK, 0.22) * Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)))
		_box(Vector3((x0 + reach) * 0.5, (y0 + y1) * 0.5, 0.0), Vector3(reach - x0, y1 - y0, long - 0.04), Lowpoly.shade(_pale if k % 2 == 0 else _stone, _rng, 0.04))
		## The nosing worn and chipped: a darker lip along the step's edge.
		_box(Vector3((x0 + reach) * 0.5, y1 - 0.01, - long * 0.5 + 0.06), Vector3(reach - x0 - 0.1, 0.08, 0.14), _shade)
		if k == count / 2 and wear >= 1:
			_crack(Vector3(0.6, y1 + 0.005, -0.3), Vector3(-0.3, y1 + 0.005, 0.35), 0.035, Vector3.UP)
	_stand(s, _side)
	## The string walls, stepping down with the flight, broken along their tops.
	for side in [1.0, -1.0]:
		if not walls:
			break
		if buried and side < 0.0:
			continue
		for k in range(0, count, 2):
			if (variant == 1 and (lost.has(k) or lost.has(k + 1))) or _rng.randf() < 0.15 * float(wear):
				continue
			var s0: float = from + long * float(k)
			var s1: float = minf(from + long * float(count), s0 + long * 2.0)
			var wall: Vector2 = _wall_least(s0, s1, 0.2, 1.2, side * _side)
			var face: float = wall.x - 0.3
			_stand((s0 + s1) * 0.5, _side)
			var y0: float = _floor_y(s1, side * _side * face) - _at.origin.y - 0.3
			var y1: float = _floor_y(s0, 0.0) - _at.origin.y + _rng.randf_range(0.65, 0.95)
			_stump(Vector3(side * (face + (wall.y + 0.3 - face) * 0.5), (y0 + y1) * 0.5, 0.0), Vector3(wall.y + 0.3 - face, y1 - y0, s1 - s0 - 0.03), Lowpoly.shade(_stone, _rng, 0.05), 0.12)
	_stand(s, _side)
	if buried:
		## The fall of rock that took the left half, heaped against the left wall.
		for k in range(4):
			var at_s: float = from + long * (float(k) + 0.6)
			_stand(at_s, _side)
			var x: float = - (_wall_at(at_s, 0.5, - _side) - 0.35)
			var r: float = _rng.randf_range(0.5, 0.7)
			_lump(Vector3(minf(x + r * 0.6, - CLEAR_HALF - r * 1.35), _drop(x, 0.0) + 0.15, 0.0), r, Lowpoly.shade(_rough, _rng, 0.06), Vector3(1.0, 0.8, 1.3), 0.28)
		_stand(s, _side)
	if wear >= 1:
		_grown(from + 0.6, 0.3, 0.8 + 0.25 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(from + long * float(count) - 0.5, 0.4, 1.0, 4)

func _cut_lining() -> void:
	## A length of the gallery's dressed lining along one wall, coursed ashlar on a plinth, broken
	## off where the rock comes over it, its far end a pier: turned a little to the walk coming
	## down the tunnel (its far end nearer the middle) and standing tall there, so its face and its
	## buttresses' sides are seen (the owner's pick, December 16, 2026). It rises from a broken near
	## end to its whole height (0), runs lower with a blocked doorway in it (1), or has spilled its
	## middle courses onto the floor and stands at its two ends (2). A prop of the gallery's timber
	## lies fallen against it.
	var s: float = _at_s
	var s0: float = s - 2.3
	var s1: float = s + 2.3
	var reach: Vector2 = _wall_least(s0, s1, 0.2, 2.4)
	var face: float = reach.x - 0.2
	var deep: float = reach.y + 0.35 - face
	var slant: float = clampf(face - CLEAR_HALF - 0.5, 0.0, 0.6)
	var tops: Array = [[1.8, 3.4, 4.6, 5.0, 5.0], [1.6, 3.0, 3.8, 4.2, 4.2], [4.0, 2.4, 1.4, 3.6, 5.0]][variant]
	if wear >= 1:
		tops = tops.map(func(t: float) -> float: return t - _rng.randf_range(0.3, 0.9) * float(wear))
	var gaps: Array = []
	var door: float = s0 + 1.3
	if variant == 1:
		gaps = [[door, door + 1.1, 9]]
	_masonry(s0, s1, face - 0.12, deep + 0.12, -0.4, 0.45, [1.0, 1.0], _shade, [], Vector2(1.0, 1.6), slant)
	_masonry(s0, s1, face, deep, 0.05, 0.5, tops, _stone, gaps, Vector2(0.75, 1.25), slant)
	## Buttresses proud of it, broken at its broken height: their sides face the walk.
	for at in [s0 + 0.9, s + 0.5]:
		if variant == 1 and absf(at - (door + 0.55)) < 0.9:
			continue
		var here: float = face - slant * (at - s0) / (s1 - s0)
		var high: float = 0.05 + 0.5 * floor(_read(tops, (at - s0) / (s1 - s0)) + 0.3)
		if high > 0.6:
			_block(at - 0.24, at + 0.24, here - 0.3, here + 0.2, -0.4, high + 0.1, _pale, 0.25)
	## The pier its far end stands on, a little above it.
	var end: float = face - slant
	var end_high: float = 0.05 + 0.5 * ceil(float(tops.back())) + 0.25
	_block(s1 - 0.6, s1 + 0.05, end - 0.3, end + deep, -0.4, end_high, _pale, 0.15)
	if variant == 1:
		## The doorway: its jambs, a dark fill of rubble behind, the lintel fallen at its foot.
		var here: float = face - slant * (door + 0.55 - s0) / (s1 - s0)
		_block(door - 0.3, door, here - 0.06, here + deep, 0.05, 1.95, _pale)
		_block(door + 1.1, door + 1.4, here - 0.06, here + deep, 0.05, 1.55, _pale, 0.3)
		_block(door, door + 1.1, here + 0.4, here + deep, 0.05, 1.7, _dark.lightened(0.06))
		_fallen(door + 0.55, maxf(CLEAR_HALF + 0.4, here - 0.45), Vector3(0.42, 0.4, 1.5), _pale)
	if variant == 2:
		## The spilled courses at the foot of the gap.
		for k in range(3 + wear):
			_fallen(s + _rng.randf_range(-1.0, 1.0), maxf(CLEAR_HALF + 0.35, face - slant * 0.5 - _rng.randf_range(0.3, 0.7)), Vector3(0.6, 0.45, 0.85), _stone)
	## The rock over its near end.
	_closing(s0 + 0.05, 0.7, 0.85)
	_timber_prop(s + (0.9 if variant != 1 else -1.0), face - slant * (0.5 + (0.9 if variant != 1 else -1.0) / 4.6), 1.35 if variant != 2 else 0.9)
	if wear >= 1:
		_crack(Vector3(face - slant * 0.5 - 0.01, 1.5, 0.3), Vector3(face - slant * 0.5 - 0.01, 0.4, -0.2), 0.04, Vector3.LEFT)
		_grown(s - 0.8, 0.5, 0.8 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(s + 1.4, 1.3, 1.0, 4)

func _timber_prop(s: float, face: float, high: float) -> void:
	## A prop of the gallery's timber, fallen against a face `face` from the middle at `s`.
	var keep: float = _at_s
	_stand(s, _side)
	var x: float = maxf(CLEAR_HALF + 0.3, face - 0.7)
	_rod(Vector3(x, _drop(x, 0.6) + 0.1, 0.6), Vector3(face - 0.08, high, -0.5), 0.2, _wood)
	_stand(keep, _side)

# --- water, lava, growth, gold, glass -------------------------------------------------------------

func _running(points: Array, wide: float, across: Vector3, quick: float = 1.0) -> void:
	## What runs down a line of points in the frame, a band `wide` across (`across` the way its
	## width lies): the hall's water or lava, one mesh a build.
	if _flow == null:
		_flow = Lowpoly.begin()
		_flow_mine = mine
		_flow_biome = biome
	var side: Vector3 = across.normalized() * wide * 0.5
	var run: float = 0.0
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var long: float = (b - a).length()
		var corners: Array = [_at * (a - side), _at * (a + side), _at * (b + side), _at * (b - side)]
		var uvs: Array = [Vector2(0.0, run), Vector2(1.0, run), Vector2(1.0, run + long), Vector2(0.0, run + long)]
		var normal: Vector3 = ((corners[1] as Vector3) - (corners[0] as Vector3)).cross((corners[3] as Vector3) - (corners[0] as Vector3)).normalized()
		for k in [0, 1, 2, 0, 2, 3]:
			_flow.set_normal(normal)
			_flow.set_uv(uvs[k])
			_flow.set_color(Color(quick, 0.0, 0.0))
			_flow.add_vertex(corners[k])
		run += long

func _still(centre: Vector3, radius: Vector2, foam: float = 0.0, sides: int = 7) -> void:
	## Water (or lava) lying still where it landed: a flat of seven sides at `centre`'s height,
	## white water in its middle by `foam` (the Seeps' shader reads green as foam).
	if _flow == null:
		_flow = Lowpoly.begin()
		_flow_mine = mine
		_flow_biome = biome
	var up: Vector3 = (_at.basis * Vector3.UP).normalized()
	var spin: float = _rng.randf() * TAU
	var ring: Array = []
	for i in range(sides):
		var angle: float = TAU * float(i) / float(sides) + spin
		ring.append(centre + Vector3(cos(angle) * radius.x, 0.0, sin(angle) * radius.y) * _rng.randf_range(0.8, 1.15))
	var slow: float = 0.2 if mine == "FURNACE" else 0.0
	for i in range(sides):
		var tri: Array = [centre, ring[i], ring[(i + 1) % sides]]
		for k in range(3):
			var point: Vector3 = tri[k]
			_flow.set_normal(up)
			_flow.set_uv(Vector2(point.x, point.z))
			_flow.set_color(Color(slow, foam if k == 0 else foam * 0.15, 0.0))
			_flow.add_vertex(_at * point)

func _along(s0: float, s1: float, x: float, y: float, step: float = 0.9) -> Array:
	## Points along the `side` wall from `s0` to `s1`, `x` across and `y` up at each, in the frame
	## the piece stands in: a channel's water follows the bend.
	var inverse: Transform3D = _at.affine_inverse()
	var out: Array = []
	var count: int = maxi(1, int(ceil(absf(s1 - s0) / step)))
	for i in range(count + 1):
		var s: float = lerpf(s0, s1, float(i) / float(count))
		out.append(inverse * (_frame(s, _side) * Vector3(x, y, 0.0)))
	return out

func _puddle(s: float, x: float, size: float) -> void:
	## Where water ran out over the floor: a still flat on it, a little white where it comes in.
	var keep: float = _at_s
	_stand(s, _side)
	_still(Vector3(x, _drop(x, 0.0) + 0.05, 0.0), Vector2(size * 0.7, size), 0.45)
	_stand(keep, _side)

func _leaf() -> Color:
	## What grows in the gardens, in the room's own moss (warrens.gd `_leaf`).
	var moss: Color = biome.get("moss", Color("8fe07a"))
	var green: bool = absf(moss.h - 0.3) < 0.15
	return Color.from_hsv(moss.h, minf(1.0, moss.s * (1.35 if green else 1.15) + 0.1), moss.v * (0.36 if green else 0.6))

func _blade(a: Vector3, b: Vector3, c: Vector3, tone: Color) -> void:
	## A flat of growth seen from both sides.
	var pa: Vector3 = _at * a
	var pb: Vector3 = _at * b
	var pc: Vector3 = _at * c
	var front: Vector3 = (pb - pa).cross(pc - pa)
	if front.length_squared() < 1e-10:
		return
	_tri(pa, pb, pc, tone, front)
	_tri(pa, pb, pc, tone.darkened(0.14), - front)

func _vine(top: Vector3, long: float, _tone: Color, wide: float = 0.32) -> void:
	## A vine hanging from `top` down the frame's +x wall (it looks toward the middle): a thin
	## stem with leaves along it.
	var tones: Array = _vine_tones()
	var steps: int = clampi(int(long / 0.4), 2, 4)
	var p: Vector3 = top
	_leaves(top, Vector3(-0.7, -0.6, 0.0), 1, wide * 0.75, tones, Vector2(0.45, 1.1))
	for i in range(steps):
		var q: Vector3 = top + Vector3(_rng.randf_range(-0.05, 0.02), - long * float(i + 1) / float(steps), _rng.randf_range(-0.1, 0.1))
		_stem(p, q, Vector3.LEFT, 0.06, tones[3])
		_leaves(q, Vector3(-0.7, -0.6, 0.0), 2 if i == 0 else 1, wide * 0.75, tones, Vector2(0.45, 1.1))
		p = q

func _vine_tones() -> Array:
	## The vines' colors, to part from the room's green light: the leaves' tops lighter and
	## yellower than the moss, their undersides much darker, a second green for some, and the
	## stems in the room's root brown (warrens.gd `_bark`).
	var leaf: Color = _leaf()
	var top := Color.from_hsv(wrapf(leaf.h - 0.07, 0.0, 1.0), minf(1.0, leaf.s * 0.95), minf(0.85, leaf.v * 2.2))
	var under := Color.from_hsv(wrapf(leaf.h + 0.02, 0.0, 1.0), minf(1.0, leaf.s * 1.05), leaf.v * 0.42)
	var other := Color.from_hsv(wrapf(leaf.h + 0.05, 0.0, 1.0), minf(1.0, leaf.s * 0.8), minf(0.75, leaf.v * 1.5))
	return [top, under, other, Color("4a3a26").lerp(_shade, 0.2)]

func _card(a: Vector3, b: Vector3, c: Vector3, top: Color, under: Color, up: Vector3) -> void:
	## A leaf, a flat seen from both sides: its top (the face toward `up`) in `top`, its
	## underside in `under`.
	var pa: Vector3 = _at * a
	var pb: Vector3 = _at * b
	var pc: Vector3 = _at * c
	var front: Vector3 = (pb - pa).cross(pc - pa)
	if front.length_squared() < 1e-10:
		return
	if front.dot(_at.basis * up) < 0.0:
		front = - front
	_tri(pa, pb, pc, top, front)
	_tri(pa, pb, pc, under, - front)

func _leaves(at: Vector3, axis: Vector3, count: int, size: float, tones: Array, spread: Vector2 = Vector2(0.6, 1.25)) -> void:
	## A fan of `count` leaves out of a stem at `at`, opening about `axis` (the way off the rock),
	## each an angular blade turned its own way, its top toward `axis`.
	axis = axis.normalized()
	var e1: Vector3 = axis.cross(Vector3.BACK)
	if e1.length_squared() < 0.01:
		e1 = Vector3.RIGHT
	e1 = e1.normalized()
	var e2: Vector3 = axis.cross(e1).normalized()
	var spin: float = _rng.randf() * TAU
	for i in range(count):
		var angle: float = spin + TAU * (float(i) + _rng.randf_range(-0.25, 0.25)) / float(count)
		var tilt: float = _rng.randf_range(spread.x, spread.y)
		var way: Vector3 = (axis * cos(tilt) + (e1 * cos(angle) + e2 * sin(angle)) * sin(tilt)).normalized()
		var flat: Vector3 = way.cross(axis).normalized().rotated(way, _rng.randf_range(-0.8, 0.8))
		var long: float = size * _rng.randf_range(0.75, 1.25)
		var wide: float = long * _rng.randf_range(0.5, 0.7) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var top: Color = tones[2] if _rng.randf() < 0.22 else tones[0]
		_card(at, at + way * long * 0.42 + flat * wide, at + way * long, Lowpoly.shade(top, _rng, 0.08), Lowpoly.shade(tones[1], _rng, 0.05), axis)

func _stem(a: Vector3, b: Vector3, toward: Vector3, wide: float, tone: Color) -> void:
	## A length of stem from `a` to `b`: a narrow strip, its face toward `toward`.
	var across: Vector3 = (b - a).cross(toward)
	if across.length_squared() < 1e-8:
		return
	across = across.normalized() * wide * 0.5
	_quad(_at * (a - across), _at * (a + across), _at * (b + across), _at * (b - across), Lowpoly.shade(tone, _rng, 0.06), _at.basis * toward)

func _tuft(at: Vector3, size: float, tone: Color) -> void:
	## Moss over a broken top: a flat lump and a spray of blades out of it.
	_lump(at, size, Lowpoly.shade(tone, _rng, 0.06), Vector3(1.3, 0.42, 1.1), 0.25)
	var spin: float = _rng.randf() * TAU
	for i in range(3):
		var angle: float = spin + TAU * float(i) / 3.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var tip: Vector3 = at + out * size * 1.3 + Vector3(0.0, size * _rng.randf_range(0.5, 1.0), 0.0)
		_blade(at + out.cross(Vector3.UP) * size * 0.2, at - out.cross(Vector3.UP) * size * 0.2, tip, tone.lightened(0.08))

func _gild(centre: Vector3, size: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	## A strip of gilding (it glows, in the hall's gold).
	_glowing()
	_box(centre, size, Color("ffd76a"), turn)
	_tool = _solid

func _wall_tone(y: float) -> Color:
	## The tube's own rock at height `y` (tunnel.gd `_tube`), for rock that closes over a piece.
	var rock: Color = tunnel._tone("rock", _at_s)
	return rock.lerp(tunnel._tone("rock_dark", _at_s), 0.25 + clampf(y / tunnel.HEIGHT, 0.0, 1.0) * 0.6)

# --- the Seeps: the waterworks --------------------------------------------------------------------

func _verdigris() -> Color:
	## Old bronze gone green (seeps.gd).
	return Color("4fae8f").lerp(_stone, 0.25)

func _conduit(high: float, tone: Color, kerb: Color, quick: float) -> void:
	## A length of the works' conduit along the `side` wall: a bench of masonry against the rock,
	## the channel cut in its top (or, at `high` over a man's waist, the channel alone on corbels),
	## and what still runs in it, down the fall of the tunnel toward the far end. It breaks by
	## `variant`: its kerb broken out and the run spilling down the face (0); a length of it gone
	## and the run pouring off the broken end (1); the high channel's broken end pouring (2).
	var s: float = _at_s
	var s0: float = s - 2.4
	var s1: float = s + 2.4
	var reach: Vector2 = _wall_least(s0, s1, maxf(0.2, high - 0.9), high + 0.3)
	var face: float = maxf(CLEAR_HALF + 0.3, reach.x - 1.0)
	var back: float = reach.y + 0.3
	var bed: float = high - 0.32
	var level: float = high - 0.12
	var lane: float = face + 0.22 + 0.32
	var broke: float = s + [0.5, -0.4, 0.2][variant] + _rng.randf_range(-0.3, 0.3)
	var gone: float = broke + 1.5
	var on_floor: bool = variant != 2
	var x: float = s0
	var i: int = 0
	while x < s1 - 0.2:
		var long: float = minf(_rng.randf_range(1.0, 1.4), s1 - x)
		var mid: float = x + long * 0.5
		var lost: bool = variant == 1 and mid > broke and mid < gone
		var past: bool = variant == 2 and mid > broke
		if on_floor and not lost:
			## The bench, its top the channel's bed (lower where it is lost past the break).
			var top: float = bed if not (variant == 1 and mid > gone) else bed - 0.35
			_block(x, x + long - 0.03, face, back, -0.4, top, Lowpoly.shade(tone if i % 2 == 0 else tone.darkened(0.06), _rng, 0.04), 0.0 if top == bed else 0.35)
		if not on_floor:
			## A corbel out of the rock under each length.
			_block(mid - 0.2, mid + 0.2, face + 0.15, back, bed - 0.55, bed, tone.darkened(0.08), 0.0)
		if not lost and not past and not (variant == 1 and mid > gone):
			## The channel: its bed (on corbels) and its two kerbs, the inner one broken out at the
			## break in the first case.
			if not on_floor:
				_block(x, x + long - 0.03, face, back, bed - 0.12, bed, kerb.darkened(0.05))
			var breach: bool = variant == 0 and absf(mid - broke) < long * 0.5
			if not breach:
				_block(x, x + long - 0.03, face, face + 0.22, bed, high, Lowpoly.shade(kerb, _rng, 0.04), 0.25 if _rng.randf() < 0.3 + 0.2 * float(wear) else 0.0)
			_block(x, x + long - 0.03, lane + 0.32, back, bed, high + 0.06, Lowpoly.shade(kerb.darkened(0.04), _rng, 0.04))
		x += long
		i += 1
	## What runs: along the channel from its start to where it ends or spills.
	var end: float = s1 if variant == 0 else broke
	_running(_along(s0, end, lane, level), 0.6, Vector3.RIGHT, quick)
	var floor_out: float = face - 0.35
	if variant == 0:
		## Over the broken kerb and down the bench's face, out across the floor.
		var z: float = s - broke
		var down: float = _drop(floor_out, z)
		_running([Vector3(lane, level, z), Vector3(face - 0.02, level - 0.04, z), Vector3(face - 0.1, lerpf(level, down, 0.6), z), Vector3(floor_out, down + 0.04, z - 0.1)], 0.55, Vector3.BACK, quick * 1.6)
		_still(Vector3(floor_out - 0.05, down + 0.05, z - 0.4), Vector2(0.45, 0.7), 0.5)
	else:
		## Off the broken end to the floor below it, and away along the wall's foot.
		var z: float = s - broke
		var down: float = _drop(lane - 0.1, z - 0.4)
		_running([Vector3(lane, level, z + 0.05), Vector3(lane, level - 0.04, z - 0.12), Vector3(lane - 0.05, lerpf(level, down, 0.55), z - 0.3), Vector3(lane - 0.1, down + 0.05, z - 0.45)], 0.5, Vector3.RIGHT, quick * 1.8)
		_running(_across_ground(broke + 0.45, minf(s1 + 0.6, broke + 2.6), lane - 0.15), 0.42, Vector3.RIGHT, quick * 0.8)
		_still(Vector3(lane - 0.12, down + 0.05, z - 0.5), Vector2(0.5, 0.5), 0.8)
	## What fell: the lost length's blocks along the wall's foot.
	if variant >= 1:
		for k in range(2 + wear):
			_fallen(broke + 0.3 + float(k) * 0.6, maxf(CLEAR_HALF + 0.4, face - 0.1), Vector3(0.7, 0.4, 0.5), kerb)
	_closing(s0 + 0.1, high * 0.6, 0.7)
	if wear >= 1:
		_crack(Vector3(face - 0.01, bed - 0.05, 0.6), Vector3(face - 0.01, 0.1, 0.2), 0.035, Vector3.LEFT)
		_grown(s1 - 0.4, 0.3, 0.8 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(s0 + 0.9, high + 0.3, 0.9, 3)

func _across_ground(s0: float, s1: float, x: float) -> Array:
	## Points along the floor by the `side` wall from `s0` to `s1`, `x` across: where run-off goes.
	var inverse: Transform3D = _at.affine_inverse()
	var out: Array = []
	for i in range(4):
		var s: float = lerpf(s0, s1, float(i) / 3.0)
		var frame: Transform3D = _frame(s, _side)
		var ground: float = _floor_y(s, x * _side) - frame.origin.y + 0.05
		out.append(inverse * (frame * Vector3(x, ground, 0.0)))
	return out

func _cut_channel() -> void:
	## The waterworks' conduit along one wall, water still running in it (`_conduit`).
	_conduit(0.95 if variant != 2 else 1.75, _stone, _pale, 1.0)

func _cut_aqueduct() -> void:
	## An arch of the works across the tunnel, a bronze main still in one pier: water pours out of
	## its broken mouth into a basin at the pier's foot and over the basin's broken lip.
	var s: float = _at_s
	var ring: Dictionary = _broken_ring(7, 1.05, 0.55, _pale, _stone, _stone)
	var right: float = ring.right
	var green: Color = _verdigris()
	## The main, out of the rock beside the pier toward the party, its mouth broken and dark.
	var z: float = 1.3
	var wall: float = _wall_at(s - z, 1.45)
	var mouth: float = maxf(CLEAR_HALF + 0.5, wall - 0.5)
	_prism(Vector3(wall + 0.3, 1.45, z), 8, 0.2, 0.2, wall + 0.3 - mouth, green, Basis(Vector3.BACK, PI * 0.5), PI / 8.0, false)
	_prism(Vector3(mouth + 0.06, 1.45, z), 8, 0.26, 0.24, 0.12, green.darkened(0.1), Basis(Vector3.BACK, PI * 0.5), PI / 8.0, true)
	## The basin under it against the wall, its front kerb broken and the water over it.
	var inner: float = maxf(CLEAR_HALF + 0.15, wall - 1.05)
	var down: float = _drop(inner + 0.3, z)
	var rim: float = down + 0.5
	var foot: float = down - 0.3
	var z0: float = 0.68
	var z1: float = 1.95
	_box(Vector3((inner + wall + 0.2) * 0.5, (rim + foot) * 0.5, z1), Vector3(wall + 0.2 - inner, rim - foot, 0.24), _shade)
	_box(Vector3((inner + wall + 0.2) * 0.5, (rim + foot) * 0.5, z0), Vector3(wall + 0.2 - inner, rim - foot, 0.24), _shade)
	_box(Vector3(inner + 0.12, (rim + foot) * 0.5, (z0 + z1) * 0.5 + 0.35), Vector3(0.24, rim - foot, z1 - z0 - 0.7), _shade)
	_stump(Vector3(inner + 0.12, (rim + foot) * 0.5 - 0.1, z0 + 0.2), Vector3(0.24, rim - foot - 0.2, 0.3), _shade.darkened(0.06), 0.5)
	var level: float = rim - 0.12
	_still(Vector3((inner + wall) * 0.5 + 0.1, level, (z0 + z1) * 0.5), Vector2(0.4, 0.5), 0.0)
	var under: float = mouth - 0.15
	_running([Vector3(mouth, 1.45, z), Vector3(mouth - 0.1, 1.38, z), Vector3(under, lerpf(1.45, level, 0.6), z), Vector3(under, level + 0.02, z)], 0.3, Vector3.BACK, 1.6)
	_still(Vector3(under, level + 0.01, z), Vector2(0.25, 0.25), 1.0)
	## Over the broken kerb by the pier, and out on the floor.
	var spill: float = maxf(CLEAR_HALF + 0.35, inner - 0.25)
	_running([Vector3(inner + 0.3, level, z0 + 0.45), Vector3(inner + 0.05, level - 0.05, z0 + 0.42), Vector3(spill, _drop(spill, z0 + 0.3) + 0.05, z0 + 0.3)], 0.4, Vector3.BACK, 1.4)
	_puddle(s - z0 - 0.1, spill, 0.5)
	if wear >= 1:
		_crack(Vector3(right, ring.spring - 0.2, 0.6), Vector3(right, 0.5, 0.6), 0.04, Vector3.LEFT)
		_grown(s - 0.7, 0.3, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_side = - _side
		_grown(s + 0.4, float(ring.spring) * 0.7, 0.9, 4)
		_side = - _side

func _cut_fountain() -> void:
	## A fountain in the wall: a framed niche with a spout in its back, the water falling into a
	## basin at its foot and running out over the basin's broken lip (0); the basin smashed and the
	## water straight out across the floor (1); or the spout gone and the water out of a crack in
	## the niche's back in a wider sheet, its head fallen into the basin (2).
	var s: float = _at_s
	var reach: Vector2 = _wall_least(s - 0.9, s + 0.9, 0.3, 2.4)
	var back: float = reach.y + 0.3
	var face: float = maxf(CLEAR_HALF + 0.9, reach.x - 0.45)
	var niche: float = reach.x - 0.05
	## The jambs and the head over the niche.
	_block(s - 1.05, s - 0.65, face, back, -0.4, 2.35, _pale)
	_block(s + 0.65, s + 1.05, face, back, -0.4, 2.2 if variant != 2 else 1.6, _pale, 0.0 if variant != 2 else 0.4)
	if variant != 2:
		_extrude(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(face + 0.25, 0.0, 0.0)), PackedVector2Array([Vector2(-1.05, 2.35), Vector2(1.05, 2.35), Vector2(1.05, 2.75), Vector2(-1.05, 2.75)]) if wear >= 2 else
			PackedVector2Array([Vector2(-0.65, 2.0), Vector2(-0.4, 2.3), Vector2(0.0, 2.42), Vector2(0.4, 2.3), Vector2(0.65, 2.0), Vector2(1.05, 2.0), Vector2(1.05, 2.8), Vector2(-1.05, 2.8), Vector2(-1.05, 2.0)]), 0.28, _stone)
	## Its back, dark and wet.
	_block(s - 0.66, s + 0.66, niche, back, -0.3, 2.2, Color(biome.moss).darkened(0.6).lerp(_dark, 0.5))
	## The basin before it, as deep as the wall leaves before the walk.
	var deep: float = clampf(face - CLEAR_HALF - 0.4, 0.45, 1.0)
	var front: float = face - deep
	var down: float = _drop(front + 0.3, 0.0)
	var rim: float = down + 0.55
	var level: float = rim - 0.13
	var lip: Color = _shade
	_box(Vector3(face - deep * 0.5, (rim + down - 0.3) * 0.5, -0.82), Vector3(deep + 0.1, rim - down + 0.3, 0.24), lip)
	_box(Vector3(face - deep * 0.5, (rim + down - 0.3) * 0.5, 0.82), Vector3(deep + 0.1, rim - down + 0.3, 0.24), lip)
	if variant == 1:
		_fallen(s + 0.2, front - 0.2, Vector3(0.8, 0.35, 0.3), lip)
		_fallen(s - 0.5, front - 0.1, Vector3(0.5, 0.35, 0.3), lip)
	else:
		_stump(Vector3(front - 0.05, (rim + down - 0.3) * 0.5, 0.35), Vector3(0.24, rim - down + 0.3, 0.9), lip, 0.15)
		_stump(Vector3(front - 0.05, (rim + down - 0.3) * 0.5 - 0.12, -0.5), Vector3(0.24, rim - down + 0.06, 0.6), lip.darkened(0.06), 0.4)
		_still(Vector3(face - deep * 0.5, level, 0.0), Vector2(deep * 0.45, 0.65), 0.0)
	## The water: out of the spout (or the crack), into the basin, out over its lip.
	var from := Vector3(niche - 0.35, 1.55, 0.0)
	if variant != 2:
		_prism(Vector3(niche + 0.05, 1.55, 0.0), 6, 0.09, 0.08, 0.45, _verdigris(), Basis(Vector3.BACK, PI * 0.5), 0.0, true)
	else:
		from = Vector3(niche - 0.06, 1.9, 0.0)
	var pool: float = level if variant != 1 else down + 0.05
	var land: float = maxf(front + 0.2, minf(from.x - 0.3, face - deep * 0.5))
	_running([from, from + Vector3(-0.15, -0.06, 0.0), Vector3(land, lerpf(from.y, pool, 0.55), 0.0), Vector3(land, pool + 0.02, 0.0)], 0.22 if variant != 2 else 0.6, Vector3.BACK, 1.8)
	_still(Vector3(land, pool + 0.01, 0.0), Vector2(0.28, 0.28), 1.0)
	## Over the broken lip, then down the tunnel along the floor by the wall.
	var out_z: float = 0.35 if variant == 0 else 0.0
	var run_x: float = maxf(CLEAR_HALF + 0.25, front - 0.25)
	_running([Vector3(front + 0.15, pool, out_z), Vector3(front - 0.05, pool - 0.04, out_z), Vector3(run_x, down + 0.06, out_z - 0.25), Vector3(run_x, _drop(run_x, out_z - 1.2) + 0.05, out_z - 1.2)], 0.4, Vector3.BACK, 1.3)
	_puddle(s + 1.2, maxf(CLEAR_HALF + 0.45, front - 0.1), 0.5)
	if variant == 2:
		## The head, fallen into the basin.
		_box(Vector3(face - deep * 0.5, rim + 0.05, 0.15), Vector3(0.5, 0.4, 1.7), _stone, Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, 0.2))
	_closing(s - 1.35, 0.9, 0.6)
	if wear >= 1:
		_crack(Vector3(face - 0.01, 2.0, 0.85), Vector3(face - 0.01, 0.6, 0.95), 0.035, Vector3.LEFT)
		_grown(s + 1.4, 0.4, 0.8 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(s - 1.4, 1.4, 0.9, 3)

# --- the Glass Veins: the glass halls -------------------------------------------------------------

func _glint(base: Color, k: int) -> Color:
	## A facet of glass: lighter or darker by turns, one in five catching the light near white.
	match k % 5:
		0:
			return base.lerp(Color(1.0, 0.95, 1.0), 0.6)
		1:
			return base.lightened(0.2)
		2:
			return base
		3:
			return base.darkened(0.25)
	return base.lightened(0.07)

func _sheet(place: Transform3D, outline: PackedVector2Array) -> void:
	## A sheet of glass, its outline drawn in the plane of `place` (x, y; in the frame), cut as a
	## fan from a point inside it so its facets catch the light by turns, a bright sliver along
	## each edge on its top. It glows in the hall's glass, and is cut on the side the walk sees it
	## from (toward the middle, or toward the party): nobody looks back at it.
	_glowing()
	var base: Color = _glow_tone()
	var middle := Vector2.ZERO
	for p in outline:
		middle += p
	middle = middle / float(outline.size()) + Vector2(_rng.randf_range(-0.06, 0.06), _rng.randf_range(-0.08, 0.08))
	var whole: Transform3D = _at * place
	var hub: Vector3 = whole * Vector3(middle.x, middle.y, 0.0)
	var normal: Vector3 = place.basis.z
	var out: Vector3 = _at.basis * (normal if normal.dot(Vector3(-1.0, 0.0, 1.0)) > 0.0 else - normal)
	var n: int = outline.size()
	var turn: int = _rng.randi() % 5
	var mixed: bool = str(rig.get("glass", "mixed")) == "mixed"
	var glow_tool: SurfaceTool = _tool
	for i in range(n):
		var a2: Vector2 = outline[i]
		var b2: Vector2 = outline[(i + 1) % n]
		var a: Vector3 = whole * Vector3(a2.x, a2.y, 0.0)
		var b: Vector3 = whole * Vector3(b2.x, b2.y, 0.0)
		var k: int = (turn + i) % 5
		var tone: Color = _glint(base, k)
		## (The facet that catches the light and the one that holds a dark reflection are lit
		## like the stone, so they keep their own shades; the rest glow.)
		if mixed and (k == 0 or k == 3):
			_tool = _solid
			tone = base.lerp(Color.WHITE, 0.9) if k == 0 else base.darkened(0.55)
		_tri(hub, a, b, tone, out)
		_tool = glow_tool
		if a2.y > middle.y and b2.y > middle.y:
			## The edge on top catches the light.
			var c: Vector3 = whole * Vector3(lerpf(a2.x, middle.x, 0.14), lerpf((a2.y + b2.y) * 0.5, middle.y, 0.14), 0.0)
			if mixed:
				_tool = _solid
			_tri(a, b, c, base.lerp(Color.WHITE, 0.85), out)
			_tool = glow_tool
	_tool = _solid

func _broken_pane(u0: float, u1: float, v0: float, v1: float, keep: float) -> PackedVector2Array:
	## What is left of a pane from its sill up: about `keep` of its height, broken off in teeth.
	var out := PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0)])
	var teeth: int = 2
	for i in range(teeth * 2 + 1):
		var t: float = 1.0 - float(i) / float(teeth * 2)
		var up: float = keep * (v1 - v0) * (_rng.randf_range(0.55, 1.0) if i % 2 == 0 else _rng.randf_range(0.12, 0.4))
		out.append(Vector2(lerpf(u0, u1, t), v0 + up))
	return out

func _in_wall(plane: float) -> Transform3D:
	## The plane of a wall `plane` across, drawn in (along the tunnel, up) as `_extrude` draws.
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(plane, 0.0, 0.0))

func _splinter(at: Vector3, size: float) -> void:
	## A splinter of glass lying on the floor, a facet of it catching the light (cut it while the
	## glow is the tool).
	var turn := Basis(Vector3.UP, _rng.randf() * TAU)
	var a: Vector3 = _at * (at + turn * Vector3(size, 0.0, 0.0))
	var b: Vector3 = _at * (at + turn * Vector3(- size * 0.6, 0.02, size * 0.5))
	var c: Vector3 = _at * (at + turn * Vector3(- size * 0.4, size * 0.4, - size * 0.5))
	var tone: Color = _glint(_glow_tone(), _rng.randi())
	_tri(a, b, c, tone, _at.basis * Vector3.UP)
	_tri(a, b, c, tone.darkened(0.1), _at.basis * Vector3.DOWN)

func _shard_up(at: Vector3, size: float) -> void:
	## A sheet of glass broken off and stood on its edge against what it fell from: a long sliver
	## leaning to the wall, two facets, one catching the light.
	var lean: float = _rng.randf_range(0.15, 0.45)
	var turn := Basis(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * Basis(Vector3.BACK, - lean)
	var a: Vector3 = _at * (at + turn * Vector3(0.0, 0.0, - size * 0.3))
	var b: Vector3 = _at * (at + turn * Vector3(0.0, 0.0, size * 0.32))
	var tip: Vector3 = _at * (at + turn * Vector3(0.0, size, _rng.randf_range(-0.12, 0.12) * size))
	var knee: Vector3 = _at * (at + turn * Vector3(0.0, size * 0.45, size * 0.3))
	var base: Color = _glow_tone()
	var out: Vector3 = _at.basis * (turn * Vector3.RIGHT)
	for side in [1.0, -1.0]:
		_tri(a, b, knee, _glint(base, 1 if side > 0.0 else 3), out * side)
		_tri(a, knee, tip, base.lerp(Color.WHITE, 0.55) if side > 0.0 else base.darkened(0.15), out * side)

func _lights(plane: float, cells: Array, fates: Array) -> void:
	## Panes of glass in the plane `plane` across (they face the middle): each cell [from, to,
	## low, high] along the tunnel from the frame's place and up; a fate a cell: 0 whole, 1 broken
	## to a jagged edge with a sliver still in its head, 2 gone to the teeth along its sill.
	var place: Transform3D = _in_wall(plane)
	for i in range(cells.size()):
		var c: Array = cells[i]
		var u0: float = float(c[0])
		var u1: float = float(c[1])
		var v0: float = float(c[2])
		var v1: float = float(c[3])
		match int(fates[i % fates.size()]):
			0:
				_sheet(place, PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]))
			1:
				_sheet(place, _broken_pane(u0, u1, v0, v1, _rng.randf_range(0.45, 0.75)))
				var w: float = (u1 - u0) * _rng.randf_range(0.3, 0.5)
				var corner: float = u0 if _rng.randf() < 0.5 else u1
				var inward: float = 1.0 if corner == u0 else -1.0
				_sheet(place, PackedVector2Array([Vector2(corner, v1), Vector2(corner + inward * w, v1), Vector2(corner, v1 - (v1 - v0) * _rng.randf_range(0.25, 0.45))]))
			2:
				_sheet(place, _broken_pane(u0, u1, v0, v1, 0.16))

func _shards(u0: float, u1: float, x_from: float, x_to: float, flat: int, standing: int) -> void:
	## Glass at a wall's foot from `u0` to `u1` along the tunnel from the frame's place, `x_from`
	## to `x_to` across: flat splinters and sheets stood on their edges, none of it in the walk.
	_glowing()
	for k in range(flat + standing):
		var x: float = maxf(CLEAR_HALF + 0.3, _rng.randf_range(x_from, x_to))
		var z: float = - _rng.randf_range(u0, u1)
		if k < flat:
			_splinter(Vector3(x, _drop(x, z) + 0.04, z), _rng.randf_range(0.12, 0.26))
		else:
			_shard_up(Vector3(x, _drop(x, z) - 0.02, z), _rng.randf_range(0.35, 0.6))
	_tool = _solid

func _cut_window() -> void:
	## A window of the glass halls in the wall: a tall frame of pale stone with a pointed head, a
	## mullion and a transom, its lights glazed in sheets that catch the light; some whole, some
	## broken to jagged teeth with a sliver still in the head, their glass at its foot in
	## splinters and in sheets stood on their edges. Whole but for a few lights (0); a jamb snapped
	## and the head fallen at its foot (1); the transom down and only teeth left in it (2).
	var s: float = _at_s
	var reach: Vector2 = _wall_least(s - 1.0, s + 1.0, 0.4, 2.6)
	var face: float = reach.x - 0.34
	## The glass a hand behind the frame's front, so it shows from along the tunnel.
	var plane: float = face + 0.09
	var back: float = reach.y + 0.25
	var sill: float = 0.55
	var spring: float = 2.3
	var crown: float = 3.05
	var half: float = 0.8
	_block(s - half - 0.3, s + half + 0.3, face - 0.06, back, sill - 0.35, sill, _stone)
	_block(s - half - 0.24, s - half, face, back, sill, spring if variant != 1 else 1.3, _pale, 0.0 if variant != 1 else 0.4)
	_block(s + half, s + half + 0.24, face, back, sill, spring, _pale)
	var head: PackedVector2Array = PackedVector2Array([Vector2(- half - 0.24, spring), Vector2(- half, spring), Vector2(0.0, crown - 0.18), Vector2(half, spring), Vector2(half + 0.24, spring), Vector2(half + 0.24, spring + 0.3), Vector2(0.0, crown + 0.12), Vector2(- half - 0.24, spring + 0.3)])
	if variant != 1:
		_extrude(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3((face + plane) * 0.5 + 0.06, 0.0, 0.0)), head, 0.2, _stone)
	else:
		_fallen(s - 0.3, face - 0.4, Vector3(0.35, 0.4, 1.9), _stone)
	_block(s - 0.06, s + 0.06, face + 0.06, plane + 0.05, sill, spring - 0.05 if variant == 0 else 1.6, _pale, 0.0 if variant == 0 else 0.4)
	if variant != 2:
		## The transom (only its half on the standing jamb, where the other is snapped).
		_block(s - half if variant == 0 else s - 0.06, s + half, face + 0.06, plane + 0.05, 1.42, 1.54, _pale)
	## The lights: low left, low right, high left, high right (left is toward the party).
	var cells: Array = [[- half, 0.0, sill, 1.42], [0.0, half, sill, 1.42], [- half, 0.0, 1.54, spring], [0.0, half, 1.54, spring]]
	var fates: Array = [[0, 1, 0, 2], [1, 0, 2, 2], [1, 2, 2, 1]][variant]
	if wear >= 1:
		fates = fates.map(func(f: int) -> int: return mini(2, f + (1 if _rng.randf() < 0.5 else 0)))
	_lights(plane, cells, fates)
	if variant != 1:
		## The head's two lights.
		var place: Transform3D = _in_wall(plane)
		if variant == 0:
			_sheet(place, PackedVector2Array([Vector2(0.05, spring + 0.05), Vector2(half - 0.1, spring + 0.05), Vector2(0.02, crown - 0.3)]))
		_sheet(place, PackedVector2Array([Vector2(- half + 0.1, spring + 0.05), Vector2(-0.05, spring + 0.05), Vector2(-0.02, crown - 0.32)]))
	_shards(- half - 0.5, half + 0.5, face - 0.8, face - 0.1, 2 + variant, 2 + variant)
	if wear >= 1:
		_crack(Vector3(face - 0.01, spring - 0.1, half + 0.12), Vector3(face - 0.01, sill + 0.2, half + 0.05), 0.03, Vector3.LEFT)
		_grown(s - half - 0.7, 0.6, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(s + half + 0.5, 2.2, 0.9, 3)

static func _pointed(half: float, spring: float, lean: float, count: int = 6) -> Array:
	## The right half of a pointed arch's opening, `half` its half width, from its springing up to
	## its point: two centred, the centres `lean` of the half width either side of the middle.
	var c: float = lean * half
	var r: float = half + c
	var top: float = acos(c / r)
	var out: Array = []
	for i in range(count + 1):
		var a: float = top * float(i) / float(count)
		out.append(Vector2(- c + r * cos(a), spring + r * sin(a)))
	return out

func _cut_doorway() -> void:
	## A doorway of the glass halls across the tunnel: slender jambs against both walls with a
	## light of glass let into each, the pointed head over them broken. The lintel lies fallen
	## along one wall's foot (0); a jamb is snapped and its upper length lies along its wall (1);
	## both stand to the head with half the head still on one (2). Glass at their feet. (The
	## owner kept this one over the stepped, glazed doorway of the fourth round.)
	var s: float = _at_s
	var crown: float = _hit(s, Vector2(0.0, 2.0), Vector2.UP) + 2.0
	var tops: Array = [[3.0, 2.2], [3.0, 1.1], [3.05, 3.0]][variant]
	var faces: Array = []
	for k in range(2):
		var side: float = 1.0 if k == 0 else -1.0
		var reach: Vector2 = _wall_least(s - 0.35, s + 0.35, 0.3, 2.9, side * _side)
		var face: float = maxf(CLEAR_HALF + 0.3, reach.x - 0.5)
		faces.append(face)
		var top: float = float(tops[k]) - 0.25 * float(wear)
		var deep: float = reach.y + 0.3 - face
		## The jamb in two lengths, the upper broken when it is the top.
		_box(Vector3(side * (face + deep * 0.5), 0.6, 0.0), Vector3(deep, 2.0, 0.7), _pale)
		if top > 1.65:
			_stump(Vector3(side * (face + deep * 0.5), (1.62 + top) * 0.5, 0.0), Vector3(deep, top - 1.62, 0.66), _stone, 0.25 if top < 2.9 else 0.08)
		_box(Vector3(side * (face + 0.2), 0.05, 0.0), Vector3(0.75, 0.5, 0.95), _shade)
		## Its light of glass, down the face toward the walk.
		var lit_top: float = minf(top - 0.2, 2.5)
		if lit_top > 1.0:
			var plane := Transform3D(Basis(Vector3.UP, PI * 0.5 * side), Vector3(side * (face - 0.015), 0.0, 0.0))
			_sheet(plane, PackedVector2Array([Vector2(-0.12, 0.75), Vector2(0.12, 0.75), Vector2(0.12, lit_top), Vector2(-0.12, lit_top)]))
	if variant == 2:
		## Half the head, on the right jamb, its broken end over the walk and well above it.
		var f: float = faces[0]
		_extrude(Transform3D.IDENTITY, PackedVector2Array([Vector2(f + 0.5, 3.0), Vector2(f, 3.0), Vector2(f * 0.45, maxf(3.15, crown - 0.75)), Vector2(f * 0.4, maxf(3.4, crown - 0.4)), Vector2(f + 0.5, minf(crown - 0.1, 3.6))]), 0.3, _stone)
	## The lintel, fallen along a wall's foot (or the snapped jamb's upper length).
	var lie: float = -1.0 if variant == 1 else 1.0
	var at: float = float(faces[0 if lie > 0.0 else 1])
	var x: float = maxf(CLEAR_HALF + 0.45, at - 0.25)
	if variant == 1:
		_box(Vector3(- x, _drop(- x, -0.9) + 0.22, -0.9), Vector3(0.62, 0.5, 1.6), _stone, Basis(Vector3.UP, 0.12) * Basis(Vector3.BACK, 0.15))
	else:
		_box(Vector3(lie * x, _drop(lie * x, -1.2) + 0.2, -1.2), Vector3(0.4, 0.38, 2.6), _stone, Basis(Vector3.UP, lie * 0.1) * Basis(Vector3.BACK, 0.2))
	_shards(-1.2, 1.2, float(faces[0]) - 0.7, float(faces[0]) - 0.1, 2 + wear, 1)
	_side = - _side
	_stand(s, _side)
	_shards(-1.2, 1.2, float(faces[1]) - 0.7, float(faces[1]) - 0.1, 2 + wear, 1)
	_side = - _side
	_stand(s, _side)
	if wear >= 1:
		_grown(s + 0.8, 0.4, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_side = - _side
		_grown(s - 0.6, 1.8, 0.9, 3)
		_side = - _side

func _clear_all(outline: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in outline:
		out.append(_clear(p))
	return out

func _cut_glass_arch() -> void:
	## An arch of the glass halls across the tunnel: a pointed opening over the walk in a screen of
	## pale stone that fills the tunnel to its rock, a tall lancet glazed in each side of it. The
	## screen's top broken away over one side (0); one side down to a ragged stump, its stones
	## along its wall, the other standing to the point (1); both broken, only part of the point's
	## ring standing (2). Deeper, its glass is more broken.
	var s: float = _at_s
	var crown: float = _hit(s, Vector2(0.0, 2.0), Vector2.UP) + 2.0
	var half: float = 1.3
	var spring: float = 2.0
	var lean: float = 0.55
	var arc: Array = _pointed(half, spring, lean)
	while (arc.back() as Vector2).y > crown - 0.3 and lean > 0.0:
		lean = maxf(0.0, lean - 0.1)
		arc = _pointed(half, spring, lean)
	## The screen's edge in the rock: rays from low in the middle, a hand into the rock.
	var hub := Vector2(0.0, 1.2)
	var outer: Array = []
	for i in range(9):
		var angle: float = lerpf(-0.25, PI * 0.5, float(i) / 8.0)
		var way := Vector2(cos(angle), sin(angle))
		outer.append(hub + way * (_hit(s, hub, way) + 0.35))
	var cut_at: Array = [[8, 5], [8, 2], [6, 3]][variant]
	for k in range(2):
		## (The right half, then the left mirrored: `cut_at` is how far up each is left standing.)
		var keep: int = int(cut_at[k])
		var profile := PackedVector2Array([Vector2(half, -0.4), Vector2((outer[0] as Vector2).x, -0.4)])
		for i in range(keep + 1):
			profile.append(outer[i])
		if keep >= 8:
			profile.append(Vector2(0.0, (outer[8] as Vector2).y))
			for i in range(arc.size() - 1, -1, -1):
				profile.append(_clear(arc[i]))
		else:
			## Broken off: a ragged line from the rock down to the arch (or to the jamb).
			var last: Vector2 = outer[keep]
			var to: int = clampi(keep - 2, 0, arc.size() - 1)
			var land: Vector2 = arc[to] if keep >= 4 else Vector2(half, spring * float(keep) / 4.0 + 0.4)
			for j in range(1, 4):
				var t: float = float(j) / 4.0
				profile.append(last.lerp(land, t) + Vector2(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.2, 0.15)))
			if keep >= 4:
				for i in range(to, -1, -1):
					profile.append(_clear(arc[i]))
			else:
				profile.append(land)
		if k == 1:
			var mirrored := PackedVector2Array()
			for p in profile:
				mirrored.append(Vector2(- p.x, p.y))
			profile = mirrored
		_extrude(Transform3D.IDENTITY, _cleaned(profile), 0.24, _pale if k == 0 else _stone)
		## Its lancet, glazed, on the face toward the party.
		var side: float = 1.0 if k == 0 else -1.0
		var mid: float = (half + _wall_at(s, 1.4, side * _side)) * 0.5
		var lancet_top: float = 1.95 if keep >= 3 else 1.3
		if _wall_at(s, 1.4, side * _side) - half > 0.55:
			var x0: float = side * (mid - 0.17)
			var x1: float = side * (mid + 0.17)
			var place := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.26))
			var fate: int = [0, 1, 1][mini(2, wear + (1 if k == 1 else 0))]
			if fate == 0:
				_sheet(place, PackedVector2Array([Vector2(x0, 0.85), Vector2(x1, 0.85), Vector2(x1, lancet_top - 0.2), Vector2(side * mid, lancet_top), Vector2(x0, lancet_top - 0.2)]))
			else:
				_sheet(place, _broken_pane(minf(x0, x1), maxf(x0, x1), 0.85, lancet_top, 0.55))
			## Its frame of stone, a little proud.
			_box(Vector3(side * mid, 0.78, 0.27), Vector3(0.5, 0.14, 0.08), _shade)
			_box(Vector3(x0 - side * 0.05, (0.85 + lancet_top) * 0.5, 0.27), Vector3(0.08, lancet_top - 0.85, 0.08), _shade)
			_box(Vector3(x1 + side * 0.05, (0.85 + lancet_top) * 0.5, 0.27), Vector3(0.08, lancet_top - 0.85, 0.08), _shade)
	## What fell, along the walls' feet, and the glass.
	for k in range(1 + 2 * variant):
		var side: float = -1.0 if k % 2 == 0 else 1.0
		_fallen(s + _rng.randf_range(-1.5, 1.5), side * maxf(CLEAR_HALF + 0.5, _wall_at(s, 0.4, side * _side) - 0.55), Vector3(0.6, 0.4, 0.7), _pale)
	_shards(-1.5, 1.5, _wall_at(s, 0.4) - 0.8, _wall_at(s, 0.4) - 0.2, 3, 1 + variant)
	if wear >= 1:
		_crack(Vector3(half + 0.2, 1.7, 0.25), Vector3(half + 0.35, 0.5, 0.25), 0.04, Vector3.BACK)
		_grown(s + 0.7, 0.4, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_side = - _side
		_grown(s - 0.6, 1.5, 0.9, 4)
		_side = - _side

static func _cleaned(profile: PackedVector2Array) -> PackedVector2Array:
	## An outline with its points that sit on the one before left out (triangulation fails on them).
	var out := PackedVector2Array()
	for p in profile:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.01:
			out.append(p)
	if out.size() > 2 and out[0].distance_to(out[out.size() - 1]) < 0.01:
		out.remove_at(out.size() - 1)
	return out

func _cut_colonnade() -> void:
	## A colonnade of the glass halls along one wall: slender eight sided columns on square bases
	## just off the rock, panes of glass between them against it. Two stand to their capitals with
	## a length of the beam still on them, the rest snapped (0); the middle one fallen in its drums
	## along the wall's foot (1); all snapped low, leaning back into the rock, the beam down (2).
	var s: float = _at_s
	var offs: Array = [-1.8, -0.6, 0.6, 1.8]
	var tops: Array = [[2.6, 2.6, 1.3, 0.8], [2.6, 0.5, 2.0, 1.1], [1.4, 0.9, 1.7, 0.6]][variant]
	var xs: Array = []
	for i in range(offs.size()):
		var at: float = s + float(offs[i])
		var x: float = maxf(CLEAR_HALF + 0.45, _wall_at(at, 1.2) - 0.55)
		xs.append(x)
		_stand(at, _side)
		_box(Vector3(x, 0.0, 0.0), Vector3(0.62, 0.55, 0.62), _shade)
		var top: float = float(tops[i]) - (0.3 * float(wear) if float(tops[i]) < 2.5 else 0.0)
		var lean: Basis = Basis(Vector3.BACK, -0.12) if variant == 2 else Basis.IDENTITY
		if top >= 2.5:
			_prism(Vector3(x, 0.27, 0.0), 8, 0.21, 0.18, top - 0.27, _pale, lean, PI / 8.0, false)
			_box(Vector3(x, top + 0.08, 0.0), Vector3(0.5, 0.16, 0.5), _stone)
		else:
			_snapped(Vector3(x, 0.27, 0.0), 8, 0.21, 0.19, top, _pale, lean, PI / 8.0, 0.6, _rng.randf() * TAU)
	_stand(s, _side)
	if variant == 0:
		## The beam on the two that stand.
		_block(s + float(offs[0]) - 0.3, s + float(offs[1]) + 0.3, float(xs[0]) - 0.25, float(xs[0]) + 0.3, 2.76, 3.05, _stone)
	## The panes against the rock between the columns.
	var cells: Array = []
	for i in range(offs.size() - 1):
		cells.append([float(offs[i]) + 0.2, float(offs[i + 1]) - 0.2, 0.65, 2.3 if variant != 2 else 1.6])
	var plane: float = _wall_least(s - 1.8, s + 1.8, 0.6, 2.3).x - 0.06
	var fates: Array = [[0, 1, 2], [1, 2, 0], [2, 1, 1]][variant]
	_lights(plane, cells, fates)
	## What fell: drums along the wall's foot.
	for k in range(1 + variant + wear):
		var at: float = s + _rng.randf_range(-1.5, 1.5)
		_stand(at, _side)
		var x: float = maxf(CLEAR_HALF + 0.4, float(xs[1]) - 0.35)
		_prism(Vector3(x, _drop(x, 0.0) + 0.17, 0.4), 8, 0.2, 0.2, 0.75, _pale, Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)) * Basis(Vector3.RIGHT, PI * 0.5), PI / 8.0, true, true)
	_stand(s, _side)
	_glowing()
	for k in range(3 + wear):
		var x: float = maxf(CLEAR_HALF + 0.3, float(xs[0]) - _rng.randf_range(0.2, 0.7))
		var z: float = _rng.randf_range(-2.0, 2.0)
		_splinter(Vector3(x, _drop(x, z) + 0.04, z), _rng.randf_range(0.1, 0.2))
	_tool = _solid
	_closing(s - 2.4, 1.2, 0.7)
	if wear >= 1:
		_grown(s + 1.2, 0.5, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(s - 1.0, 2.0, 0.9, 3)

# --- the Warrens: the gardens ---------------------------------------------------------------------

func _bush(at: Vector3, size: float, tone: Color) -> void:
	## A bush gone wild: a knot of rough lumps, blades out of it.
	_lump(at + Vector3(0.0, size * 0.4, 0.0), size * 0.62, Lowpoly.shade(tone, _rng, 0.08), Vector3(1.0, 0.85, 1.3), 0.3)
	_lump(at + Vector3(size * _rng.randf_range(-0.3, 0.1), size * 0.8, size * _rng.randf_range(-0.5, 0.5)), size * 0.46, Lowpoly.shade(tone.lightened(0.07), _rng, 0.08), Vector3(1.0, 0.9, 1.1), 0.3)
	_tuft(at + Vector3(0.0, size * 1.05, 0.0), size * 0.3, tone.lightened(0.1))

func _cut_overgrown() -> void:
	## A length of the gardens' wall along one side, the growth come over it: moss on its tops,
	## growth hanging down its face and down the rock over it, a bush gone wild against it, the
	## roof over it grown over. It stands at both ends with a gap at its middle where the bush has
	## pushed through (0); it runs low, its foot lost in growth (1); it is tall at one end and
	## broken down to the ground toward the other (2).
	var s: float = _at_s
	var s0: float = s - 2.2
	var s1: float = s + 2.2
	var reach: Vector2 = _wall_least(s0, s1, 0.2, 2.2)
	var face: float = reach.x - 0.22
	var deep: float = reach.y + 0.35 - face
	var lift: float = 0.55
	var tops: Array = [[2.8, 3.4, 0.6, 3.0, 2.2], [1.6, 2.0, 2.2, 1.8, 1.2], [4.0, 3.6, 2.4, 1.2, 0.4]][variant]
	if wear >= 1:
		tops = tops.map(func(t: float) -> float: return maxf(0.3, t - _rng.randf_range(0.2, 0.8) * float(wear)))
	_masonry(s0, s1, face, deep, -0.35, lift, tops, _stone, [], Vector2(0.75, 1.2))
	var leaf: Color = _leaf()
	## Moss over its tops and growth down its face, at points along it.
	for k in range(4):
		var t: float = (float(k) + 0.5) / 4.0
		var at: float = lerpf(s0, s1, t)
		var high: float = floor(_read(tops, t) - 0.5 + 0.0001) + 1.0
		var y: float = -0.35 + lift * maxf(0.0, high)
		if y < 0.3:
			continue
		_stand(at, _side)
		_tuft(Vector3(face + deep * 0.3, y + 0.02, 0.0), 0.32, leaf)
		if _rng.randf() < 0.55:
			_vine(Vector3(face - 0.03, y + 0.05, _rng.randf_range(-0.2, 0.2)), minf(y - 0.1, _rng.randf_range(0.7, 1.6)), leaf)
	_stand(s, _side)
	## The bush: through the gap (0), at the low end (2), or at one end.
	var bush_s: float = [s + 0.05, s - 1.5, s + 1.6][variant]
	_stand(bush_s, _side)
	_bush(Vector3(maxf(CLEAR_HALF + 0.95, face - 0.2), _drop(face - 0.2, 0.0) - 0.1, 0.0), 0.95, leaf)
	_stand(s, _side)
	if variant == 1:
		## Its foot lost in growth: low mounds along it.
		for k in range(3):
			_stand(lerpf(s0 + 0.6, s1 - 0.6, float(k) / 2.0), _side)
			_lump(Vector3(maxf(CLEAR_HALF + 0.5, face - 0.15), _drop(face - 0.2, 0.0) + 0.05, 0.0), 0.45, Lowpoly.shade(leaf.darkened(0.1), _rng, 0.06), Vector3(1.0, 0.55, 1.6), 0.3)
		_stand(s, _side)
	_roof_growth(s0 + 0.6, s1 - 0.6, 1)
	_closing(s0 + 0.05, 0.8, 0.8)
	if wear >= 1:
		_grown(s + 0.9, 0.4, 0.8 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(s - 1.2, 1.4, 0.9, 3)

func _roof_growth(s0: float, s1: float, strands: int) -> void:
	## Vines over the roof of the tunnel (the owner, December 16, 2026: "draping over the roof").
	## Each holds the rock at one shoulder, near the crown and at the other shoulder, crossing on
	## a slant, and sags between: a thin root-brown stem with fans of leaves strung along it,
	## fuller where it sags, and leaves trailing down the walls from the shoulders. All of it
	## kept above the walk.
	var keep_s: float = _at_s
	var keep_side: float = _side
	var tones: Array = _vine_tones()
	var hub := Vector3(0.0, 1.4, 0.0)
	for k in range(strands):
		var at: float = lerpf(s0, s1, (float(k) + _rng.randf_range(0.3, 0.7)) / float(strands))
		_stand(at, 1.0)
		var ring: PackedVector2Array = _section(at)
		var z0: float = _rng.randf_range(-0.8, 0.8)
		var z1: float = - z0 + _rng.randf_range(-0.3, 0.3)
		var on_rock: Array = [ring[2].lerp(ring[3], _rng.randf_range(0.3, 1.0)), ring[_rng.randi_range(5, 7)], ring[10].lerp(ring[9], _rng.randf_range(0.3, 1.0))]
		var holds: Array = []
		for i in range(3):
			var p: Vector2 = on_rock[i]
			var q: Vector2 = p + (Vector2(hub.x, hub.y) - p).normalized() * 0.06
			holds.append(Vector3(q.x, q.y, lerpf(z0, z1, float(i) * 0.5) + _rng.randf_range(-0.15, 0.15)))
		## Each span sags to its middle.
		var line: Array = [holds[0]]
		var full: Array = [0.0]
		for h in range(2):
			var a: Vector3 = holds[h]
			var b: Vector3 = holds[h + 1]
			var p: Vector3 = a.lerp(b, _rng.randf_range(0.42, 0.58)) + Vector3(0.0, - a.distance_to(b) * _rng.randf_range(0.2, 0.3), _rng.randf_range(-0.1, 0.1))
			## (Over the walk it sags no lower than leaves its fan room to hang.)
			if absf(p.x) < CLEAR_HALF + 0.6:
				p.y = maxf(p.y, CLEAR_HIGH + 0.75)
			line.append_array([p, b])
			full.append_array([1.0, 0.0])
		for i in range(line.size() - 1):
			var a: Vector3 = line[i]
			_stem(a, line[i + 1], hub - a, 0.075, tones[3])
		## Fans of leaves strung along it, at its points and between them, thickest where it sags:
		## none where it holds a shoulder, a small one where it holds near the crown. Each fan
		## opens its own way.
		for i in range(line.size() - 1):
			for half in range(2):
				var p: Vector3 = line[i] if half == 0 else (line[i] as Vector3).lerp(line[i + 1], 0.5)
				var bow: float = float(full[i]) if half == 0 else 0.6
				var count: int = 2 if i == 2 and half == 0 else int(round(5.0 * bow))
				## (No leaf reaches the walk: within it they keep above, beside it they keep out, with
				## room for the tunnel turning and falling under the strand's slant.)
				var size: float = minf((0.22 + 0.2 * bow) * _rng.randf_range(0.9, 1.1), maxf(p.y - CLEAR_HIGH - 0.2, absf(p.x) - CLEAR_HALF - 0.25) / 1.25)
				if count > 0 and size > 0.1:
					var out: Vector3 = Vector3(hub.x - p.x, hub.y - p.y, 0.0).normalized()
					var lean := Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.5, -0.1), _rng.randf_range(-0.45, 0.45))
					_leaves(p, out + lean, count, size, tones, Vector2(0.5, 1.45))
		_trail(ring, line[0 if _rng.randf() < 0.5 else line.size() - 1], _rng.randf_range(0.5, 0.9), tones)
	_stand(keep_s, keep_side)

func _trail(ring: PackedVector2Array, from: Vector3, long: float, tones: Array) -> void:
	## Leaves trailing down the wall from a vine's hold at `from`, a hand off the rock.
	var side: float = signf(from.x)
	var p: Vector3 = from
	for i in range(2):
		var y: float = from.y - long * float(i + 1) / 2.0
		var q := Vector3(side * (_ring_x(ring, y, side) - 0.08), y, from.z + _rng.randf_range(-0.08, 0.08))
		_stem(p, q, Vector3(- side, 0.0, 0.0), 0.06, tones[3])
		_leaves(q, Vector3(- side * 0.6, -0.8, 0.0), i + 1, 0.22, tones, Vector2(0.4, 1.0))
		p = q

func _cut_roof() -> void:
	## A stretch of the gardens' tunnel with nothing left standing but the roof grown over.
	_roof_growth(_at_s - 2.0, _at_s + 2.0, 5)

func _cut_arbor() -> void:
	## A garden arch over the walk, slender stones hung with growth: moss along it, growth hanging
	## from it down both sides (never into the walk), broken as the other arches are.
	var s: float = _at_s
	var ring: Dictionary = _broken_ring(9, 0.55, 0.42, _pale, _stone, _stone, false)
	var leaf: Color = _leaf()
	var spring: float = ring.spring
	## Growth down the piers, from the springing.
	for side in [1.0, -1.0]:
		var face: float = float(ring.right if side > 0.0 else ring.left)
		if variant == 1 and side < 0.0:
			continue
		if variant == 2 and wear >= 2 and side > 0.0:
			continue
		var keep: float = _side
		_stand(s, keep * side)
		_vine(Vector3(face - 0.03, spring - 0.05, _rng.randf_range(-0.2, 0.2)), _rng.randf_range(1.1, 1.8), leaf)
		_tuft(Vector3(face + 0.2, spring + 0.05, 0.0), 0.3, leaf)
		_stand(s, keep)
	## Moss and growth along the stones that stand, hanging only where it clears the walk.
	var middles: Array = ring.middles
	for i in ring.kept:
		var m: Vector2 = middles[int(i)]
		if absf(m.x) < CLEAR_HALF + 0.3 and m.y < CLEAR_HIGH + 0.9:
			continue
		var hang: float = minf(0.9, m.y - (CLEAR_HIGH + 0.5) if absf(m.x) < CLEAR_HALF + 0.3 else m.y - 0.6)
		if hang > 0.25 and _rng.randf() < 0.6:
			var keep: float = _side
			_stand(s, keep * (-1.0 if m.x < 0.0 else 1.0))
			_vine(Vector3(absf(m.x) - 0.02, m.y, _rng.randf_range(-0.15, 0.15)), hang, leaf, 0.22)
			_stand(s, keep)
	## A bush at a pier's foot, and the roof grown over to one side of it.
	_bush(Vector3(maxf(CLEAR_HALF + 0.7, float(ring.right) - 0.3), _drop(float(ring.right) - 0.3, 0.9) - 0.1, 0.9), 0.8, leaf)
	if _rng.randf() < 0.5:
		_roof_growth(s - 1.8, s - 0.6, 1)
	else:
		_roof_growth(s + 0.6, s + 1.8, 1)
	if wear >= 1:
		_grown(s - 0.7, 0.4, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_side = - _side
		_grown(s + 0.6, spring * 0.7, 0.9, 3)
		_side = - _side

func _cut_terraces() -> void:
	## Beds of the gardens in terraces against one wall: two retaining walls, one behind and above
	## the other, earth in them and growth out of it, and an end wall closing the beds at the far
	## end that faces the walk coming down the tunnel. Stood higher than they once were laid (the
	## owner's pick, December 16, 2026), broken lowest at their near end. The front wall broken
	## out and its earth spilled on the floor (0); the upper bed's wall fallen in (1); the front wall
	## all but gone, its stones along the foot (2).
	var s: float = _at_s
	var s0: float = s - 2.1
	var s1: float = s + 2.1
	var reach: Vector2 = _wall_least(s0, s1, 0.2, 1.8)
	var x1: float = maxf(CLEAR_HALF + 0.35, reach.x - 1.25)
	var x2: float = x1 + 0.62
	var back: float = reach.y + 0.3
	var leaf: Color = _leaf()
	var soil: Color = _dark.lerp(Color("3a2a1c"), 0.5).lightened(0.1)
	var lift: float = 0.45
	var front_tops: Array = [[1.6, 2.8, 1.0, 3.0, 3.0], [1.8, 2.6, 2.8, 3.0, 3.0], [0.8, 0.5, 0.8, 0.6, 1.4]][variant]
	var back_tops: Array = [[2.4, 3.4, 3.8, 3.8], [2.6, 1.2, 1.0, 3.6], [3.0, 3.6, 3.4, 3.8]][variant]
	if wear >= 1:
		front_tops = front_tops.map(func(t: float) -> float: return maxf(0.3, t - _rng.randf_range(0.2, 0.7) * float(wear)))
	## The lower bed: its wall and the earth behind it.
	_masonry(s0, s1, x1, 0.3, -0.35, lift, front_tops, _stone, [], Vector2(0.9, 1.4))
	_block(s0 + 0.2, s1 - 0.4, x1 + 0.3, x2, -0.35, 0.75, soil)
	## The upper bed.
	_masonry(s0 + 0.1, s1 - 0.1, x2, 0.3, 0.3, lift, back_tops, _stone, [], Vector2(0.9, 1.4))
	_block(s0 + 0.3, s1 - 0.4, x2 + 0.3, back, 0.3, 1.55, soil)
	## The end wall across both beds, toward the party at their far end.
	_block(s1 - 0.4, s1, x1, back, -0.4, 1.85 - 0.25 * float(wear), _pale, 0.2)
	## Growth out of the earth, standing over the walls.
	for k in range(3):
		var at: float = lerpf(s0 + 0.6, s1 - 0.8, float(k) / 2.0)
		_stand(at, _side)
		if k % 2 == 0:
			_bush(Vector3(x2 + 0.55, 1.5, 0.0), 0.75, leaf)
		else:
			_tuft(Vector3(x1 + 0.45, 0.78, 0.0), 0.34, leaf)
			_vine(Vector3(x1 - 0.03, 1.0, 0.1), 0.8, leaf, 0.24)
	_stand(s1 - 0.2, _side)
	_vine(Vector3(x1 - 0.03, 1.8, 0.25), 1.2, leaf, 0.3)
	_stand(s, _side)
	_roof_growth(s0 + 0.6, s1 - 0.6, 1)
	if variant != 1:
		## The earth spilled where the front wall is broken.
		var at: float = [s - 0.3, s, s + 0.5][variant]
		_stand(at, _side)
		_lump(Vector3(maxf(CLEAR_HALF + 0.45, x1 - 0.3), _drop(x1 - 0.3, 0.0) + 0.02, 0.0), 0.5, soil, Vector3(1.0, 0.4, 1.5), 0.3)
		_fallen(at + 0.8, maxf(CLEAR_HALF + 0.4, x1 - 0.4), Vector3(0.5, 0.36, 0.7), _stone)
		_stand(s, _side)
	_closing(s0 + 0.1, 0.9, 0.85)
	if wear >= 1:
		_grown(s - 1.3, 0.3, 0.8 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(s + 1.1, 1.6, 0.8, 3)

# --- the Furnace: the forges ----------------------------------------------------------------------

func _brick() -> Color:
	## Fired brick in the tunnel's rock (furnace.gd), and brick the fire has blackened.
	return _shade.lerp(Color("6a3a2a"), 0.3)

func _soot() -> Color:
	return _brick().lerp(_dark, 0.35)

func _cut_race() -> void:
	## A lava race along one wall: the smiths' channel on its bench of brick, the lava still running
	## in it and spilling where it is broken (`_conduit`).
	_conduit(0.95 if variant != 2 else 1.75, _brick(), _soot().lightened(0.1), 0.6)

func _cut_forge_door() -> void:
	## A forge's door across the tunnel: heavy piers of brick in iron straps against both walls,
	## blackened. Its lintel, an iron bound beam, lies fallen along one wall's foot; a seam of
	## the fire still glows in the floor at a pier's foot. The left pier is broken low (0); both
	## stand under the brick arch that carried the wall over the door, half fallen (1); both are
	## burnt down low with their brick heaped round them (2).
	var s: float = _at_s
	var brick: Color = _brick()
	var soot: Color = _soot()
	var tops: Array = [[2.7, 1.4], [_spring(s) - 0.15, _spring(s) - 0.15], [1.5, 1.0]][variant]
	var faces: Array = []
	for k in range(2):
		var side: float = 1.0 if k == 0 else -1.0
		var top: float = float(tops[k]) - 0.25 * float(wear) * float(variant != 1)
		var face: float = _jamb(s, 1.15, 0.6, -0.4, top, brick if k == 0 else soot, 5, top - 0.01 if variant != 1 else -1.0, side)
		faces.append(face)
		## Iron straps round it.
		for y in [0.6, 1.6]:
			if y < top - 0.2:
				_box(Vector3(side * (face + 0.3), y, 0.0), Vector3(0.66, 0.12, 1.22), _iron)
	if variant == 1:
		## The arch over the door, of brick, half of it down.
		var count: int = 9
		var kept: Array = range(0, 6 - mini(wear, 1))
		_voussoirs(s, 1.0, 0.6, count, _spring(s) - 0.15, kept, soot, 0.0, brick)
	## The lintel, fallen along a wall's foot: a beam in its iron bands.
	var lie: float = 1.0 if variant != 0 else -1.0
	var at: float = float(faces[0 if lie > 0.0 else 1])
	var x: float = maxf(CLEAR_HALF + 0.45, at - 0.2)
	var turn := Basis(Vector3.UP, lie * 0.12) * Basis(Vector3.BACK, 0.12 * lie)
	var keep: float = _side
	_stand(s, keep * lie)
	_box(Vector3(x, _drop(x, -1.3) + 0.25, -1.3), Vector3(0.45, 0.45, 2.6), _wood.lerp(soot, 0.3), turn)
	for z in [-2.2, -0.4]:
		_box(Vector3(x, _drop(x, z) + 0.25, z) + turn * Vector3(0, 0, 0), Vector3(0.5, 0.5, 0.1), _iron, turn)
	_stand(s, keep)
	if variant == 2:
		for k in range(4):
			var side: float = 1.0 if k % 2 == 0 else -1.0
			_fallen(s + _rng.randf_range(-1.2, 1.2), side * maxf(CLEAR_HALF + 0.4, float(faces[k % 2]) - 0.4), Vector3(0.5, 0.25, 0.3), brick)
	## The fire's seam at a pier's foot.
	var seam: float = - float(faces[1]) + 0.1 if variant != 1 else float(faces[0]) - 0.1
	var dir: float = signf(seam)
	_still(Vector3(seam - dir * 0.15, _drop(seam - dir * 0.15, 0.7) + 0.05, 0.7), Vector2(0.22, 0.55), 0.0, 6)
	_crack(Vector3(dir * float(faces[0 if dir > 0.0 else 1]), 1.0, 0.58), Vector3(dir * float(faces[0 if dir > 0.0 else 1]), 0.1, 0.4), 0.05, Vector3.LEFT * dir)
	if wear >= 1:
		_grown(s - 0.9, 0.4, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_side = - _side
		_grown(s + 0.8, 1.2, 0.9, 3)
		_side = - _side

func _cut_flue() -> void:
	## A furnace's mouth in the wall: a sooted hood of brick over a low arched opening, the fire
	## still glowing on its hearth and up its back, the iron door fallen against it. Whole (0);
	## its head fallen in and the embers spilled out onto the floor (1); two mouths side by side,
	## the second caved in (2).
	var s: float = _at_s
	var brick: Color = _brick()
	var soot: Color = _soot()
	var mouths: Array = [[0.0]] if variant != 2 else [[-0.75], [0.85]]
	var reach: Vector2 = _wall_least(s - 1.4, s + 1.4, 0.3, 2.6)
	var face: float = maxf(CLEAR_HALF + 0.9, reach.x - 0.75)
	var back: float = reach.y + 0.3
	var hood_top: float = 2.6 - 0.3 * float(wear)
	for m in range(mouths.size()):
		var at: float = s + float(mouths[m][0])
		var caved: bool = (variant == 1) or (variant == 2 and m == 1)
		## The two cheeks and the back.
		_block(at - 0.85, at - 0.45, face, back, -0.4, 1.35, brick)
		_block(at + 0.45, at + 0.85, face, back, -0.4, 1.35 if not caved else 0.9, brick, 0.0 if not caved else 0.4)
		_block(at - 0.46, at + 0.46, reach.x - 0.15, back, -0.4, 1.3, _dark.lightened(0.05))
		## The hearth's sill and its embers.
		_block(at - 0.46, at + 0.46, face - 0.1, reach.x - 0.15, -0.4, 0.42, soot)
		if not caved:
			## The arched head over the opening, and the hood stepping back over it to the rock.
			_extrude(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(face + 0.2, 0.0, 0.0)), _shifted(PackedVector2Array([Vector2(-0.85, 1.35), Vector2(-0.45, 1.35), Vector2(-0.3, 1.55), Vector2(0.0, 1.62), Vector2(0.3, 1.55), Vector2(0.45, 1.35), Vector2(0.85, 1.35), Vector2(0.85, 1.95), Vector2(-0.85, 1.95)]), at - s), 0.2, soot)
			_taper(Vector3(face + 0.45, 1.95, s - at), Vector2(0.6, 1.9), Vector3(face + 0.65, hood_top, s - at), Vector2(0.25, 1.4), soot.darkened(0.1))
			_still(Vector3(face + 0.25, 0.44, s - at), Vector2(0.3, 0.35), 0.0, 6)
			## The fire still at the back of the mouth, up its back wall.
			var back_x: float = reach.x - 0.17
			_running([Vector3(back_x, 0.43, s - at), Vector3(back_x, 0.95, s - at), Vector3(back_x, 1.25, s - at)], 0.8, Vector3.BACK, 0.25)
		else:
			## Its head fallen in: the bricks across the sill, the embers out on the floor.
			_box(Vector3(face - 0.1, 0.62, s - at), Vector3(0.6, 0.35, 0.9), soot, Basis(Vector3.RIGHT, 0.3) * Basis(Vector3.UP, 0.2))
			var x: float = maxf(CLEAR_HALF + 0.35, face - 0.55)
			_still(Vector3(x, _drop(x, s - at - 0.2) + 0.05, s - at - 0.2), Vector2(0.3, 0.5), 0.0, 6)
			_fallen(at + 0.5, maxf(CLEAR_HALF + 0.4, face - 0.4), Vector3(0.45, 0.3, 0.35), brick)
	## The iron door, fallen against the hood's cheek.
	var door_s: float = s + 1.15 if variant != 2 else s - 1.7
	_stand(door_s, _side)
	_box(Vector3(maxf(CLEAR_HALF + 0.45, face - 0.25), 0.55, 0.0), Vector3(0.08, 1.0, 0.85), _iron, Basis(Vector3.BACK, 0.35) * Basis(Vector3.UP, 0.15))
	_stand(s, _side)
	if wear >= 1:
		_crack(Vector3(face - 0.01, 1.3, 0.8), Vector3(face - 0.01, 0.2, 0.7), 0.04, Vector3.LEFT)
		_grown(s + 1.6, 0.4, 0.8 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(s - 1.5, 1.6, 0.9, 3)

static func _shifted(profile: PackedVector2Array, by: float) -> PackedVector2Array:
	## An outline moved `by` along its x.
	var out := PackedVector2Array()
	for p in profile:
		out.append(p + Vector2(by, 0.0))
	return out

# --- the Hollow: the vault and the throne ---------------------------------------------------------

func _coins(centre: Vector3, spread: Vector2, count: int) -> void:
	## Coin spilled on the floor about `centre`: flat lozenges lying every way (they glow, in the
	## hall's gold).
	_glowing()
	var gold := Color("ffd76a")
	for i in range(count):
		var x: float = centre.x + _rng.randf_range(- spread.x, spread.x)
		var z: float = centre.z + _rng.randf_range(- spread.y, spread.y)
		var at := Vector3(x, _drop(x, z) + 0.03, z)
		var turn: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(0.07, 0.11)
		var corners: Array = []
		for k in range(4):
			var angle: float = turn + TAU * float(k) / 4.0
			corners.append(_at * (at + Vector3(cos(angle) * r, _rng.randf_range(-0.02, 0.02), sin(angle) * r)))
		var up: Vector3 = _at.basis * Vector3.UP
		_quad(corners[0], corners[1], corners[2], corners[3], Lowpoly.shade(gold, _rng, 0.12), up)
	_tool = _solid

func _polished() -> Color:
	## The vault's dark stone, polished: a deep violet black that takes the light in a sheen.
	return Color(0.2, 0.13, 0.24).lerp(_shade, 0.25)

func _cloth() -> Color:
	## The king's hangings: a deep crimson gone dark.
	return Color("7a1838")

func _hanging(at: float, x: float, top: float, low: float, wide: float, torn: float) -> void:
	## A hanging against the `side` wall at `at` along the tunnel (from the frame's place), `x`
	## across, from `top` down to about `low`, `wide` along the wall: three angular folds, torn
	## ragged along its foot (`torn` of its height gone at the worst), on a gilt rod.
	var cloth: Color = _cloth()
	var folds: int = 3
	for k in range(folds):
		var u0: float = at - wide * 0.5 + wide * float(k) / float(folds)
		var u1: float = u0 + wide / float(folds)
		var d0: float = low + (top - low) * torn * _rng.randf_range(0.0, 1.0)
		var d1: float = low + (top - low) * torn * _rng.randf_range(0.0, 1.0)
		var out: float = 0.06 if k % 2 == 0 else 0.0
		var tone: Color = cloth if k % 2 == 0 else cloth.darkened(0.3)
		_blade(Vector3(x - out, top, - u0), Vector3(x - out, top, - u1), Vector3(x - out * 0.5, d1, - u1), tone)
		_blade(Vector3(x - out, top, - u0), Vector3(x - out * 0.5, d1, - u1), Vector3(x - out, d0, - u0), tone.lightened(0.05))
		## A tongue torn and hanging lower at one fold.
		if k == 1 and torn < 0.5:
			_blade(Vector3(x, minf(d0, d1) + 0.02, - u0 - 0.05), Vector3(x, minf(d0, d1) + 0.02, - u1 + 0.05), Vector3(x - 0.02, minf(d0, d1) - 0.35, - (u0 + u1) * 0.5), cloth.darkened(0.15))
	_gild(Vector3(x - 0.08, top + 0.03, - at), Vector3(0.06, 0.06, wide + 0.25))

func _fallen_cloth(at: float, x: float, wide: float) -> void:
	## A hanging fallen on the step, lying in angular folds.
	var cloth: Color = _cloth()
	var y: float = _drop(x, - at) + 0.05
	for k in range(3):
		var u: float = at + (float(k) - 1.0) * wide * 0.32
		var lift: float = 0.04 + 0.12 * float(k % 2)
		_blade(Vector3(x - 0.35, y, - u + 0.2), Vector3(x + 0.3, y + lift, - u + 0.25), Vector3(x - 0.05, y + lift * 0.5, - u - 0.3), cloth if k % 2 == 0 else cloth.darkened(0.3))

func _crest(at: float, x: float, low: float, size: float, place: Transform3D = Transform3D.IDENTITY) -> void:
	## A plain crest over a niche: a pointed shield cut in stone with a gilt rim behind it (no
	## device on it).
	var shield := PackedVector2Array([Vector2(-0.32, 0.68), Vector2(-0.18, 0.62), Vector2(0.0, 0.7), Vector2(0.18, 0.62), Vector2(0.32, 0.68), Vector2(0.32, 0.3), Vector2(0.2, 0.1), Vector2(0.0, 0.0), Vector2(-0.2, 0.1), Vector2(-0.32, 0.3)])
	var scaled := PackedVector2Array()
	var rim := PackedVector2Array()
	for p in shield:
		scaled.append(Vector2(p.x * size + at, low + p.y * size))
		rim.append(Vector2(p.x * size * 1.14 + at, low - 0.04 * size + p.y * size * 1.1))
	_extrude(place * _in_wall(x - 0.08), scaled, 0.06, _pale)
	_glowing()
	_extrude(place * _in_wall(x - 0.02), rim, 0.03, Color("ffd76a"))
	_tool = _solid

func _cut_gilt_arch() -> void:
	## An arch of the vaults over the walk, its stones polished dark and pale by turns, gilt bands
	## round its piers and on its keystone if it stands, a torn hanging still on one pier; broken
	## as the other arches are, coin among what fell.
	var s: float = _at_s
	var ring: Dictionary = _broken_ring(9, 1.0, 0.55, _pale, _polished(), _stone)
	var spring: float = ring.spring
	for side in [1.0, -1.0]:
		var face: float = float(ring.right if side > 0.0 else ring.left)
		var top: float = spring if not (variant == 1 and side < 0.0) else 0.9
		for y in [0.75, spring - 0.25]:
			if y < top - 0.1:
				_gild(Vector3(side * (face + 0.08), y, 0.0), Vector3(0.2, 0.1, 1.17))
	if (ring.kept as Array).has(4):
		var key: Vector2 = (ring.middles as Array)[4]
		_gild(Vector3(key.x, key.y + 0.12, 0.0), Vector3(0.3, 0.12, 1.04))
	## A hanging on the right pier's face, toward the party, torn short.
	var face: float = float(ring.right)
	_blade(Vector3(face - 0.03, spring - 0.3, 0.62), Vector3(face + 0.45, spring - 0.3, 0.62), Vector3(face + 0.3, spring - 1.6 + 0.4 * float(wear), 0.63), _cloth())
	_blade(Vector3(face - 0.03, spring - 0.3, 0.62), Vector3(face + 0.3, spring - 1.6 + 0.4 * float(wear), 0.63), Vector3(face - 0.02, spring - 1.2, 0.63), _cloth().darkened(0.3))
	_gild(Vector3(face + 0.2, spring - 0.27, 0.63), Vector3(0.6, 0.05, 0.05))
	_coins(Vector3(float(ring.right) - 0.45, 0.0, 0.0), Vector2(0.25, 1.0), 6 + 2 * wear)
	if wear >= 1:
		_crack(Vector3(float(ring.right), spring - 0.3, 0.56), Vector3(float(ring.right), 0.4, 0.56), 0.04, Vector3.LEFT)
		_grown(s - 0.7, 0.4, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_side = - _side
		_grown(s + 0.6, spring * 0.7, 0.9, 4)
		_side = - _side

func _cut_treasury() -> void:
	## Where the king kept his state, along one wall, fallen: a low step of polished stone gilt
	## along its edge, and over it the wall in bands of dark and pale stone with a pilaster and its
	## gilt capital, a niche framed in gilt under a plain crest, a hanging of a deep cloth torn on
	## its rod, an inlaid floor before the step, and what fell of it at its foot. It stands close
	## to the rock (the owner, December 16, 2026: it stood out too far and carried too much).
	## Stones out of its courses and its top broken (0); broken down past its middle, the hanging
	## fallen across the step (1); the crest fallen onto the step and the hanging in rags (2).
	var s: float = _at_s
	var s0: float = s - 2.0
	var s1: float = s + 2.0
	var reach: Vector2 = _wall_least(s0, s1, 0.3, 2.8)
	var face: float = maxf(CLEAR_HALF + 0.75, reach.x - 0.15)
	var back: float = reach.y + 0.3
	var front: float = face - 0.45
	var dark: Color = _polished()
	var lift: float = 0.55
	var tops: Array = [[2.4, 4.0, 4.6, 3.4, 1.4], [3.6, 4.4, 2.2, 1.0, 0.6], [2.2, 3.8, 4.4, 2.8, 1.6]][variant]
	if wear >= 1:
		tops = tops.map(func(t: float) -> float: return t - _rng.randf_range(0.2, 0.8) * float(wear))
	## The step, and what is left of its gilt nosing.
	_block(s0 - 0.1, s1 + 0.1, front, back, -0.4, 0.25, dark)
	for k in range(2):
		if variant != 0 and k == 1:
			continue
		_stand(lerpf(s0 + 1.0, s1 - 1.0, float(k)), _side)
		_gild(Vector3(front - 0.01, 0.22, 0.0), Vector3(0.06, 0.07, 1.6))
	_stand(s, _side)
	## The wall in bands, dark and pale by turns, stones out of its upper courses.
	for k in range(5):
		var band: Array = tops.map(func(t: float) -> float: return clampf(t - float(k), 0.0, 1.0))
		var gaps: Array = [[s - 0.45, s + 0.45, 9]] if k < 3 else []
		if k >= 2:
			var out_at: float = lerpf(s0 + 0.3, s1 - 0.9, _rng.randf())
			if absf(out_at + 0.35 - s) > 0.8:
				gaps.append([out_at, out_at + 0.7, 9])
		_masonry(s0, s1, face, back - face, 0.25 + lift * float(k), lift, band, dark if k % 2 == 0 else _pale, gaps, Vector2(0.9, 1.4))
	_stand(lerpf(s0, s1, 0.35), _side)
	if _read(tops, 0.35) > 2.6:
		_gild(Vector3(face - 0.01, 0.25 + lift * 2.0, 0.0), Vector3(0.05, 0.06, 1.2))
	_stand(s, _side)
	## Its one pilaster, and its gilt capital where it stands whole.
	var pier: float = s + 1.35
	var pier_high: float = 0.25 + lift * floor(_read(tops, (pier - s0) / (s1 - s0)) + 0.2)
	if pier_high > 0.9:
		var whole: bool = pier_high >= 0.25 + lift * 4.5
		_block(pier - 0.2, pier + 0.2, face - 0.18, face + 0.1, 0.25, pier_high, _pale, 0.0 if whole else 0.3)
		if whole:
			_stand(pier, _side)
			_gild(Vector3(face - 0.1, pier_high + 0.05, 0.0), Vector3(0.4, 0.1, 0.52))
			_stand(s, _side)
	## The niche: its dark back, its head, a gilt frame, and the crest over it.
	_block(s - 0.45, s + 0.45, face + 0.4, back, 0.25, 1.9, _dark.lightened(0.04))
	_extrude(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(face, 0.0, 0.0)), PackedVector2Array([Vector2(-0.45, 1.75), Vector2(-0.3, 1.98), Vector2(0.0, 2.08), Vector2(0.3, 1.98), Vector2(0.45, 1.75), Vector2(0.6, 1.75), Vector2(0.6, 2.25), Vector2(-0.6, 2.25), Vector2(-0.6, 1.75)]), 0.15, _pale)
	for edge in [-1.0, 1.0]:
		_block(s + edge * 0.45, s + edge * 0.6, face - 0.12, face + 0.2, 0.25, 1.75, _pale)
		_gild(Vector3(face - 0.13, 1.0, - edge * 0.47), Vector3(0.03, 1.45, 0.05))
	if variant != 2:
		_crest(0.0, face - 0.05, 2.3, 0.7)
	else:
		## Fallen onto the step, face up and askew.
		var lie := Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, - PI * 0.42), Vector3(front + 0.25, 0.3, 0.4))
		_crest(0.0, 0.0, -0.3, 0.65, lie * Transform3D(Basis.IDENTITY, Vector3(0.08, 0.0, 0.0)))
	## The hanging, torn on its rod (or down across the step).
	if variant == 1:
		_fallen_cloth(-0.9, front + 0.3, 0.8)
	else:
		_hanging(-0.95, face - 0.04, 2.55, 0.8, 0.7, [0.45, 0.45, 0.7][variant] + 0.1 * float(wear))
	## What fell of it: stones at its foot along the step, rubble.
	for k in range(3 + variant + wear):
		_fallen(s + _rng.randf_range(-1.8, 1.8), front - 0.15, Vector3(0.55, 0.4, 0.7), dark if k % 2 == 0 else _pale)
	_rubble(Vector3(front + 0.1, 0.0, 0.0), Vector2(0.15, 1.6), 3 + wear, _stone, 0.28)
	## The inlaid floor before the step, a lozenge or two broken out.
	var up: Vector3 = _at.basis * Vector3.UP
	for i in range(5):
		if (i + variant) % 3 == 1:
			continue
		var u: float = -1.3 + 0.65 * float(i)
		var x: float = front - 0.35
		var ground: float = _drop(x, - u) + 0.04
		var corners: Array = []
		for k in range(4):
			var angle: float = PI * 0.5 * float(k)
			corners.append(_at * Vector3(x + cos(angle) * 0.27, ground, - u + sin(angle) * 0.3))
		_quad(corners[0], corners[1], corners[2], corners[3], dark if i % 2 == 0 else _pale.lightened(0.05), up)
	_coins(Vector3(front + 0.15, 0.0, 0.0), Vector2(0.1, 1.4), 4 + 2 * wear)
	_closing(s1 + 0.05, 1.4, 0.75)
	if wear >= 1:
		_crack(Vector3(face - 0.01, 2.3, 1.2), Vector3(face - 0.01, 0.9, 1.4), 0.04, Vector3.LEFT)
		_grown(s0 + 0.2, 0.6, 0.9 + 0.3 * float(wear), 3 + wear)
	if wear >= 2:
		_grown(s + 1.7, 2.3, 0.9, 3)

func _cut_stair() -> void:
	## A grand stair of the vaults down the fall of the floor: broad pale treads with gilt on their
	## noses, posts of a balustrade along both sides. Whole but cracked (0); its middle treads gone
	## (1); half its width under a fall of rock from one wall (2).
	## (The treads polished pale and dark by turns.)
	var keep: Color = _stone
	_stone = _polished()
	_cut_steps(false)
	_stone = keep
	var s: float = _at_s
	var count: int = 5
	var long: float = 0.85
	var from: float = s - long * float(count) * 0.5
	for k in range(count):
		if variant == 1 and (k == 2 or (wear >= 1 and k == 1)):
			continue
		if _rng.randf() < 0.25 + 0.2 * float(wear):
			continue
		var s0: float = from + long * float(k)
		_stand(s0 + long * 0.5, _side)
		var top: float = maxf(_floor_y(s0, -0.3), _floor_y(s0, 0.3)) + 0.05 - _at.origin.y
		var reach: float = _wall_at(s0 + long * 0.5, 0.3, _side) - 0.1
		var x0: float = - (_wall_at(s0 + long * 0.5, 0.3, - _side) - 0.1) if variant != 2 else 0.0
		_gild(Vector3((x0 + reach) * 0.5, top + 0.035, - long * 0.5 + 0.08), Vector3((reach - x0) * 0.9, 0.05, 0.1))
	_stand(s, _side)
	## Posts of the balustrade, snapped, along both walls.
	for side in [1.0, -1.0]:
		if variant == 2 and side < 0.0:
			continue
		for k in range(0, count, 2):
			if _rng.randf() < 0.25:
				continue
			var s0: float = from + long * (float(k) + 0.5)
			_stand(s0, _side)
			var x: float = side * maxf(CLEAR_HALF + 0.35, _wall_at(s0, 0.6, _side * side) - 0.6)
			var ground: float = _drop(x, 0.0)
			_snapped(Vector3(x, ground - 0.1, 0.0), 6, 0.12, 0.1, _rng.randf_range(0.6, 1.1), _pale, Basis.IDENTITY, 0.0, 0.5, _rng.randf() * TAU)
	_stand(s, _side)
	_coins(Vector3(maxf(CLEAR_HALF + 0.4, _wall_at(s, 0.3) - 0.6), 0.0, 0.0), Vector2(0.2, 1.5), 5 + 2 * wear)

# --- the Rift: the halls above, torn loose ---------------------------------------------------------

## The hall a Rift piece was torn from: the biome its stone keeps a trace of (rift.gd `HALLS`), and
## what still glows in it, in that hall's accent (ruins.gd `_glow_tone` for each hall).
const TORN_LOOKS: Dictionary = {"QUARRY": "galleries", "SEEPS": "seeps", "GLASS_VEINS": "crystal", "WARRENS": "fungal", "FURNACE": "magma", "GEODE": "geode"}
const TORN_GLOWS: Dictionary = {"QUARRY": Color("ffae55"), "SEEPS": Color("5fe0d0"), "GLASS_VEINS": Color("ff5ac0"), "WARRENS": Color("a6ff7a"), "FURNACE": Color("ff6a1a"), "GEODE": Color("ffc84a")}
var _torn: String = ""

func _torn_from(hall: String = "") -> void:
	## A Rift piece's hall (by its seed, unless named): pale dressed stone a little the color of
	## that hall's lamp (rift.gd `_home`).
	## (One hall a tunnel, by its seed: all its pieces were torn from the same place, and glow
	## in the one color its glow is hung in.)
	var halls: Array = TORN_LOOKS.keys()
	_torn = hall if not hall.is_empty() else str(halls[absi(("%d|torn" % int(tunnel._seed)).hash()) % halls.size()])
	var look: Dictionary = Biomes.POSTER.get(str(TORN_LOOKS[_torn]), {})
	var lit := Color(str(look.get("lit", "ffffff")))
	_stone = _stone.lerp(Color.from_hsv(lit.h, 0.5, 1.0), 0.8)
	_pale = _stone.lightened(0.16)
	_shade = _stone.darkened(0.2)

func _glow_tone() -> Color:
	if mine == "RIFT" and not _torn.is_empty():
		return TORN_GLOWS[_torn]
	return super()

func _seam(a: Vector3, b: Vector3, thick: float) -> void:
	## A thread of the torn hall's glow from `a` to `b` (between stones come apart).
	_glowing()
	_rod(a, b, thick, _glow_tone())
	_tool = _solid

func _cut_adrift_arch() -> void:
	## An arch torn from one of the halls above, come apart in the Rift: its piers standing in
	## lengths with air between them, its ring's stones drifting off the line they were laid on and
	## turned, the crown's highest of all, a thread of the hall's glow where they parted. It drifts
	## a little (0), far (1), or its stones hang twisted with half of them gone (2).
	_torn_from()
	var s: float = _at_s
	var spring: float = _spring(s) - 0.2
	var count: int = 9
	var spread: float = [0.6, 1.0, 1.3][variant] + 0.2 * float(wear)
	var turn_most: float = [0.12, 0.22, 0.45][variant]
	for side in [1.0, -1.0]:
		var reach: Vector2 = _wall_least(s - 0.45, s + 0.45, 0.3, spring, side * _side)
		var face: float = reach.x - 0.45
		var lift: float = (spring + 0.4) / 3.0
		for k in range(3):
			var gap: float = (0.12 + 0.12 * float(variant)) * float(k) * spread
			var y0: float = -0.4 + lift * float(k) + gap
			var x0: float = face + _rng.randf_range(0.0, 0.12)
			var size := Vector3(reach.y + 0.35 - x0, lift - 0.05, 0.9)
			var turn := Basis(Vector3.UP, _rng.randf_range(- turn_most, turn_most) * 0.6) * Basis(Vector3.BACK, _rng.randf_range(- turn_most, turn_most) * 0.3 * side)
			_box(Vector3(side * (x0 + size.x * 0.5), y0 + size.y * 0.5, _rng.randf_range(-0.15, 0.15) * spread), size, _pale if k % 2 == 0 else _stone, turn)
			if k > 0 and _rng.randf() < 0.7:
				_seam(Vector3(side * (face + 0.05), y0 - gap * 0.5, -0.3), Vector3(side * (face + 0.05), y0 - gap * 0.5, 0.3), 0.05)
	var stones: Array = _stones(s, 0.5, count, spring)
	for i in range(count):
		if variant == 2 and i % 2 == 1:
			continue
		if variant == 1 and (i == 3 or i == 6):
			continue
		var stone: PackedVector2Array = stones[i]
		var middle: Vector2 = (stone[0] + stone[1] + stone[2] + stone[3]) * 0.25
		## Out along its own line from the ring's middle, turned about its middle, the crown most.
		var out: Vector2 = (middle - Vector2(0.0, spring)).normalized()
		var rise: float = (0.1 + 0.35 * sin(PI * float(i) / float(count - 1))) * spread
		var twist: float = _rng.randf_range(- turn_most, turn_most) * 1.6
		var moved := PackedVector2Array()
		for p in stone:
			var d: Vector2 = (p - middle).rotated(twist)
			moved.append(_clear(middle + d + out * rise * 0.4 + Vector2(0.0, rise * 0.25)))
		var z: float = _rng.randf_range(-0.35, 0.35) * spread
		_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), _shrunk(moved, 0.03), 0.4, Lowpoly.shade(_pale if i % 2 == 0 else _stone, _rng, 0.05))
		if i > 0 and i < count - 1 and _rng.randf() < 0.45:
			var at: Vector2 = _clear(stone[0].lerp(stone[1], 0.3))
			_seam(Vector3(at.x, at.y, z - 0.25), Vector3(at.x, at.y, z + 0.25), 0.045)
	_grown(s + 0.5, 0.3, 1.0 + 0.2 * float(wear), 4 + wear)
	_side = - _side
	_grown(s - 0.4, 0.5, 0.9, 3)
	_side = - _side
	if wear >= 1:
		_grown(s + 0.2, spring + 0.4, 0.8, 3)

func _drifted(centre: Vector3, offset: Vector3, turn: Vector3) -> Transform3D:
	## A part of a piece come loose: turned by `turn` (pitch, yaw, roll) about `centre` (in the
	## frame) and moved by `offset`.
	var basis := Basis.from_euler(turn)
	return Transform3D(basis, centre + offset - basis * centre)

func _cut_adrift_wall() -> void:
	## A length of lining torn from one of the halls above: its courses come away from the rock and
	## from each other, each block a little off the wall and turned, the upper courses higher than
	## they were laid, many of its stones broken (chipped, split, half gone), the torn hall's glow
	## in the gaps and the Fracture through them. A little apart (0), farther apart and tilted (1),
	## or a few blocks only, hung high on the wall (2).
	_torn_from()
	var s: float = _at_s
	var s0: float = s - 2.1
	var s1: float = s + 2.1
	var reach: Vector2 = _wall_least(s0, s1, 0.2, 2.4)
	var face: float = reach.x - 0.2
	var lift: float = 0.5
	var apart: float = [0.1, 0.2, 0.26][variant] + 0.04 * float(wear)
	var tops: Array = [[2.6, 3.6, 4.2, 3.2, 2.2], [3.4, 4.2, 3.6, 2.4, 1.6], [1.0, 4.0, 4.2, 4.0, 1.0]][variant]
	var off_most: float = maxf(0.0, face - CLEAR_HALF - 0.45)
	var deep: float = reach.y + 0.3 - face
	for k in range(5):
		var y0: float = -0.3 + (lift + apart) * float(k)
		var at: float = s0 + (0.35 if k % 2 == 1 else 0.0)
		while at < s1 - 0.2:
			var long: float = minf(_rng.randf_range(0.6, 1.0), s1 - at)
			var mid: float = at + long * 0.5
			var high: float = _read(tops, (mid - s0) / (s1 - s0))
			var floating: bool = variant == 2 and k < 2
			if float(k) + 0.5 < high and not floating:
				_stand(mid, _side)
				## A hand off the rock at most, more the higher it hangs.
				var off: float = minf(off_most, _rng.randf_range(0.0, 0.08) + apart * float(k) * 0.22)
				var turn := Basis(Vector3.UP, _rng.randf_range(-0.08, 0.08) * (1.0 + float(variant))) * Basis(Vector3.BACK, _rng.randf_range(-0.04, 0.07) * (1.0 + float(variant)))
				var centre := Vector3(face - off + deep * 0.5, y0 + lift * 0.5, _rng.randf_range(-0.04, 0.04))
				var size := Vector3(deep, lift - 0.04, long - 0.05)
				var tone: Color = Lowpoly.shade(_pale if (k + int(at * 3.0)) % 2 == 0 else _stone, _rng, 0.05)
				var fate: float = _rng.randf()
				if fate < 0.3:
					_box(centre, size, tone, turn)
				elif fate < 0.6:
					## Chipped: broken across its top.
					_stump(centre, size, tone, 0.45, turn)
				elif fate < 0.8:
					## Half of it gone.
					var keep_end: float = 1.0 if _rng.randf() < 0.5 else -1.0
					_stump(centre + turn * Vector3(0.0, 0.0, keep_end * size.z * 0.25), Vector3(size.x, size.y, size.z * 0.5), tone, 0.3, turn)
				else:
					## Split in two along a crack, the halves parted.
					for half in [-1.0, 1.0]:
						var piece := Basis(Vector3.UP, half * 0.06) * turn
						_stump(centre + turn * Vector3(0.0, half * 0.03, half * (size.z * 0.25 + 0.05)), Vector3(size.x, size.y, size.z * 0.48), tone if half > 0.0 else tone.darkened(0.06), 0.2, piece)
				if k > 0 and _rng.randf() < 0.35:
					_seam(Vector3(face + 0.02, y0 - apart * 0.5, - long * 0.4), Vector3(face + 0.02, y0 - apart * 0.5, long * 0.4), 0.04)
			at += long
	_stand(s, _side)
	_rubble(Vector3(face - 0.25, 0.0, 0.0), Vector2(0.15, 1.6), 3, _stone, 0.25)
	_grown(s - 0.9, 0.4, 1.0 + 0.2 * float(wear), 4 + wear)
	_grown(s + 1.2, 1.5, 0.8, 3)
	_closing(s1 + 0.1, 1.0, 0.8)

func _cut_adrift_channel() -> void:
	## A length of the waterworks' channel torn loose and hung in the Rift along one wall, tilted,
	## the Fracture out of the rock holding it, and its water running the wrong way: up out of a
	## pool on the floor to its low end, up the channel, and up off its high end into the air,
	## where it spreads as if it had landed on a floor overhead. Low toward the party (0), low
	## toward the far end (1), or in two lengths at odds with a gap between (2).
	_torn_from("SEEPS")
	var s: float = _at_s
	var reach: Vector2 = _wall_least(s - 1.8, s + 1.8, 1.0, 2.6)
	var x: float = maxf(CLEAR_HALF + 0.8, reach.x - 0.6)
	var frame: Transform3D = _at
	var lengths: Array = [[0.0, 3.4, 0.2]] if variant != 2 else [[-1.2, 1.8, 0.24], [1.3, 1.6, -0.3]]
	var pitch_way: float = 1.0 if variant == 0 else -1.0
	for part in lengths:
		var long: float = float(part[1])
		var pitch: float = float(part[2]) * pitch_way * (1.0 + 0.25 * float(wear))
		var place := Transform3D(Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, 0.22), Vector3(x, 1.5, float(part[0])))
		_at = frame * place
		_box(Vector3(0.0, 0.0, 0.0), Vector3(0.9, 0.16, long), _shade)
		_box(Vector3(-0.38, 0.22, 0.0), Vector3(0.15, 0.36, long), _pale)
		_box(Vector3(0.38, 0.24, 0.0), Vector3(0.15, 0.4, long - 0.1), _stone)
		## Its broken ends, a little ragged.
		_stump(Vector3(-0.38, 0.22, long * 0.5 + 0.12), Vector3(0.15, 0.36, 0.24), _pale, 0.5)
		var low_end: float = long * 0.5 * signf(pitch)
		var lip_low := Vector3(0.0, 0.12, low_end + signf(low_end) * 0.12)
		var lip_high := Vector3(0.0, 0.16, - low_end - signf(low_end) * 0.1)
		## (Drawn the way water would fall; the Rift's water runs it backwards, `_flow_material`.)
		_running([lip_high, Vector3(0.0, 0.14, - low_end), Vector3(0.0, 0.14, low_end), lip_low], 0.62, Vector3.RIGHT, 1.0)
		var pour_from: Vector3 = place * lip_low
		var spill: Vector3 = place * lip_high
		_at = frame
		var ground: float = _drop(pour_from.x - 0.1, pour_from.z)
		var way: float = signf(low_end)
		## Up out of the pool on the floor to the low end...
		_running([pour_from, pour_from + Vector3(-0.05, -0.3, way * 0.12), Vector3(pour_from.x - 0.12, lerpf(pour_from.y, ground, 0.7), pour_from.z + way * 0.25), Vector3(pour_from.x - 0.15, ground + 0.05, pour_from.z + way * 0.3)], 0.45, Vector3.BACK, 1.6)
		_still(Vector3(pour_from.x - 0.15, ground + 0.05, pour_from.z + way * 0.3), Vector2(0.35, 0.45), 0.0)
		## ...and up off the high end, spreading where it meets the air above.
		var top: float = minf(spill.y + 1.0, 3.2)
		_running([Vector3(spill.x + 0.05, top, spill.z - way * 0.2), spill + Vector3(0.02, 0.35, - way * 0.1), spill], 0.4, Vector3.BACK, 1.8)
		_still(Vector3(spill.x + 0.05, top, spill.z - way * 0.2), Vector2(0.4, 0.45), 1.0)
	_at = frame
	_grown(s - 0.6, 1.4, 1.0, 4 + wear)
	_grown(s + 0.9, 1.6, 0.9, 3)
	if wear >= 1:
		_grown(s, 0.3, 0.9, 3)

func _cut_adrift_window() -> void:
	## A window torn from one of the halls above, hanging in the Rift against the rock: its sill,
	## jambs, mullion and pointed head come apart and turned, each broken off at its ends, its
	## lights in the torn hall's glow, cracked to jagged teeth. Barely parted (0), far apart with
	## its head twisted (1), or its left half gone and the rest scattered (2).
	_torn_from()
	var s: float = _at_s
	var reach: Vector2 = _wall_least(s - 1.1, s + 1.1, 0.5, 3.0)
	var face: float = maxf(CLEAR_HALF + 0.6, reach.x - 0.45)
	var apart: float = [0.25, 0.7, 0.9][variant] + 0.15 * float(wear)
	var frame: Transform3D = _at
	var half: float = 0.85
	var sill: float = 0.75
	var spring: float = 2.25
	var crown: float = 2.95
	## The whole leans back to the rock and hangs a little off the floor.
	var hang: Transform3D = _drifted(Vector3(face, 1.6, 0.0), Vector3(0.0, 0.15 * apart, 0.0), Vector3(0.0, 0.0, -0.06))
	var parts: Array = [
		["sill", Vector3(face + 0.1, sill - 0.15, 0.0), Vector3(0.0, -0.25, 0.0), Vector3(0.0, 0.1, 0.12)],
		["left", Vector3(face + 0.1, (sill + spring) * 0.5, half + 0.12), Vector3(0.0, 0.05, 0.22), Vector3(0.12, 0.0, 0.06)],
		["right", Vector3(face + 0.1, (sill + spring) * 0.5, - half - 0.12), Vector3(0.0, -0.05, -0.22), Vector3(-0.1, 0.0, -0.08)],
		["mullion", Vector3(face + 0.12, (sill + spring) * 0.5, 0.0), Vector3(-0.08, 0.1, 0.05), Vector3(0.0, 0.0, 0.1)],
		["head", Vector3(face + 0.1, spring + 0.35, 0.0), Vector3(-0.05, 0.4, 0.0), Vector3(0.15, 0.25, -0.18)],
	]
	for part in parts:
		var name: String = part[0]
		if variant == 2 and (name == "left" or name == "mullion"):
			continue
		var centre: Vector3 = part[1]
		var offset: Vector3 = (part[2] as Vector3) * apart
		var turn: Vector3 = (part[3] as Vector3) * apart * (1.6 if variant == 1 and name == "head" else 1.0)
		_at = frame * hang * _drifted(centre, offset, turn)
		match name:
			"sill":
				_stump(Vector3(face + 0.1, sill - 0.15, 0.0), Vector3(0.5, 0.3, half * 2.0 + 0.5), _stone, 0.25, Basis(Vector3.BACK, PI))
			"left", "right":
				var z: float = (half + 0.12) * (1.0 if name == "left" else -1.0)
				_stump(Vector3(face + 0.1, (sill + spring) * 0.5, z), Vector3(0.42, spring - sill, 0.24), _pale, 0.18)
			"mullion":
				_stump(Vector3(face + 0.12, (sill + spring) * 0.5, 0.0), Vector3(0.18, spring - sill - 0.1, 0.12), _pale, 0.3)
			"head":
				_extrude(_in_wall(face + 0.1), PackedVector2Array([Vector2(- half - 0.24, spring), Vector2(- half, spring), Vector2(-0.3, crown - 0.3), Vector2(0.0, crown - 0.2), Vector2(0.3, crown - 0.3), Vector2(half, spring), Vector2(half + 0.24, spring), Vector2(half + 0.15, spring + 0.38), Vector2(0.25, crown + 0.08), Vector2(0.05, crown + 0.2), Vector2(-0.2, crown + 0.05), Vector2(- half - 0.1, spring + 0.42)]), 0.2, _stone)
	## The lights, cracked, hanging with the frame.
	_at = frame * hang
	var plane: float = face + 0.14
	var cells: Array = [[- half + 0.05, -0.1, sill + 0.05, spring - 0.05], [0.1, half - 0.05, sill + 0.05, spring - 0.05]]
	var fates: Array = [[0, 1], [1, 1], [1, 2]][variant]
	if variant != 2:
		_lights(plane, cells, fates)
	else:
		_lights(plane, [cells[1]], [1])
	_at = frame
	_grown(s - 0.4, 0.4, 1.0 + 0.2 * float(wear), 4 + wear)
	_grown(s + 0.8, 1.2, 0.8, 3)
	if wear >= 1:
		_grown(s, 2.8, 0.8, 3)
