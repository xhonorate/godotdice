extends "res://view/battle/ruins.gd"
## The lift hall's gatehouse (December 16, 2026; the owner's pick from the ruins page: "The
## hall at the top where the lift comes down. It could be the city's old gatehouse."). The
## expedition sank its shaft where one of Paragon's gates stood: the cage comes down before the
## gate's inner face, in the mouth of its gateway, under its arch; the gate tower stands on the
## wall side of it, and the curtain wall has broken away toward the room. The gate is the city's
## and old; the cage, its shaft and its cable are the expedition's and newer.
##
## One design in every hall, in the hall's own stone, with a touch of the hall's nature: timbers
## shoring it in the Quarry, a spout still running in the Seeps, glass in the tower's window in
## the Glass Veins, growth over it in the Warrens, soot and embers in the Furnace, gilt and the
## hall's crystal in the Hollow. In the Rift it is torn apart and adrift. Three variants by the
## room's seed (how the tower and the arch have gone, where the portcullis is), and worse deeper
## down, with the Fracture through it.
##
## Cut with ruins.gd's kit in its own space, like a hall's piece: +x toward the vault's wall (it
## stands on the left of the room, so it is mirrored), -x toward the middle of the room, z toward
## the party, y up from the floor under the cage, whose middle is its origin. The cage, its shaft
## and the way the camera walks into the cage at the end of a run (MineStage.ride_lift) are kept
## clear, and so are the trails and the view from the crossroads. The hall's ruins and the room's
## props keep off its ground (`ground_plan`, read by chamber.gd `_hides_furniture`). It is built
## after the lift hall, in five steps of the room's build (`steps_for`): one stone mesh, and at
## most one that glows and one that runs.

const LiftHall = preload("res://view/battle/lift_hall.gd")
const Biomes = preload("res://view/battle/biomes.gd")

## How far it is turned from facing straight up the room, toward the middle and the party.
const TURN := 0.3
## The gate's inner face: where its front stands (behind the cage), and how thick it is. In the
## Quarry it stands farther back: the dig's pit-prop frame at z -15 (chamber.gd `_timber`) has a
## post right behind the cage, and crosses before the gate there.
const FRONT := -2.25
const FRONT_QUARRY := -3.55
const THICK := 1.4
## The gateway: its middle (on the cage as the party sees it), half its width, where its arch
## springs, the arch ring's depth and its stones. Wide and low enough that the arch stands clear
## round the cage seen from the party's place.
const GATE_X := 0.3
const WIDE := 2.45
const SPRING := 2.2
const RING := 0.55
const STONES := 7
## The gate's outer arch, before the cage (the gate passage runs from it back to the inner face,
## and the shaft came down through the passage's vault): its middle, half its width, where it
## springs, where it stands (z) and how thick its ring is, and its stones. As the party sees it
## from its place, it stands round the cage and its tag; the camera's walk into the cage at the
## end of a run passes under it, most of a metre from its pier.
const ARCH_X := -0.35
const ARCH_W := 2.85
const ARCH_SPRING := 2.35
const ARCH_Z := 2.35
const ARCH_THICK := 0.6
const ARCH_STONES := 7
## The guard walk along the gate's top.
const WALK := 5.5
## The gate tower: eight sided, its side on the gateway (x), its radius to its corners, how far
## its front stands out before the gate's face, and its string course.
const TOWER_IN := 2.75
const TOWER_R := 2.0
const TOWER_OUT := 3.6
const COURSE := 3.6
## A flat's distance from the middle of an eight-sided thing, of its radius to the corners.
const FLAT := 0.9239
## Nothing of it stands within this of the cage's middle, in its own x and z: the shaft (its
## rails, turned with it, reach 1.9).
const SHAFT := 2.0
## How near a trail its room end and what fell there may come.
const TRAIL_ROOM := 2.6
## The halls a Rift's gatehouse may have been torn from, for its stone's tint (rift.gd `_home`).
const RIFT_HALLS: Dictionary = {"QUARRY": "galleries", "SEEPS": "seeps", "GLASS_VEINS": "crystal", "WARRENS": "fungal", "FURNACE": "magma", "GEODE": "geode"}
const GOLD := Color("ffd060")
const GOLD_DEEP := Color("f0b040")

## Where it stands (`_at` is turned from it, a part at a time, in the Rift).
var _home_at := Transform3D.IDENTITY
var _front: float = FRONT
var _tower_front: float = FRONT + TOWER_OUT
## Its room end (x), cut back from the trails and the view from the crossroads.
var _end: float = -3.2
## The floor under the gate's face, at its lowest, and under the tower.
var _foot: float = -0.4
var _tower_foot: float = -0.4
## How high the tower stands (its broken top, or into the vault).
var _tower_top: float = 9.0
## The gate's face, broken, as outlines in its own x and y.
var _faces: Array = []
## Old iron: the gate's own, darker and rustier than the expedition's cage.
var _old_iron: Color
## What fell, laid as it landed (`_lay`, `_up`).
var _laid: Array = []
## The Rift's turns, one a part of it: name -> Transform3D in the gatehouse's own space.
var _drifts: Dictionary = {}
var _accent := Color.WHITE
var _cutting_gate: bool = false
var _hung_gate: bool = false
## Whether a piece of the Rift's hangs where the outer arch's room half would stand.
var _air_on_arch: bool = false

# --- where it stands -------------------------------------------------------------------------

static func ground_plan() -> PackedVector2Array:
	## Its ground in room x and z, with a margin: the gate's face across behind the cage, the
	## tower on the wall side and what lies before it. chamber.gd `_hides_furniture` keeps the
	## hall's ruins and the room's props off it (MineStage sets it on the room as "gatehouse").
	var out := PackedVector2Array()
	for p in [Vector2(-4.6, -5.6), Vector2(9.0, -5.6), Vector2(9.0, 5.4), Vector2(2.1, 5.4), Vector2(2.1, 3.5), Vector2(-4.6, 3.5)]:
		out.append(_room_xz(p))
	return out

static func _room_xz(p: Vector2) -> Vector2:
	## A point of its own floor (x, z) in the room's x and z.
	var c: float = cos(TURN)
	var s: float = sin(TURN)
	return Vector2(LiftHall.CAGE.x - p.x * c + p.y * s, LiftHall.CAGE.z + p.x * s + p.y * c)

func steps_for(chamber: Node3D) -> Array:
	## The steps that cut it and hang it in `chamber` (planned: its biome and seed are set). The
	## room keeps it alive while they run.
	room = chamber
	biome = chamber.biome
	mine = str(biome.get("mine", ""))
	chamber.set_meta("gatehouse_plan", self)
	return [_gate_begin, _gate_tower, _gate_top, _gate_hang, _gate_clear]

# --- the steps -------------------------------------------------------------------------------

func _gate_begin() -> void:
	## The first: where it stands, how it is broken, and its face cut.
	if not is_instance_valid(room):
		return
	var mix := RandomNumberGenerator.new()
	mix.seed = ("%d|gatehouse" % int(room._seed)).sha256_text().substr(0, 15).hex_to_int()
	variant = mix.randi_range(0, 2)
	_seed = mix.randi()
	_rng.seed = _seed
	stretch = stretch_of(biome)
	wear = clampi(stretch, 0, 2)
	_palette()
	_front = FRONT_QUARRY if mine == "QUARRY" else FRONT
	_tower_front = _front + TOWER_OUT
	var foot_y: float = room.ground(LiftHall.CAGE.x, LiftHall.CAGE.z)
	_home_at = Transform3D(Basis(Vector3.UP, TURN) * Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), Vector3(LiftHall.CAGE.x, foot_y, LiftHall.CAGE.z))
	_at = _home_at
	_spot = {"scale": 1.0, "name": "gatehouse"}
	_solid = Lowpoly.begin()
	_glow = null
	_wet = null
	_flow = null
	_tool = _solid
	_laid = []
	_rift_drifts()
	_air_on_arch = false
	_clear_the_air()
	## Its room end comes back, a quarter metre at a time, from the trails and from the party's
	## view of the ways down, from its place and from the crossroads.
	_end = [-3.4, -3.1, -3.6][variant]
	while _end < -1.0 and not _end_clear(_end):
		_end += 0.25
	_foot = INF
	for x in [_end, GATE_X - WIDE, GATE_X, GATE_X + WIDE, TOWER_IN]:
		for z in [_front, _front - THICK]:
			_foot = minf(_foot, _floor(float(x), float(z)))
	_foot -= 0.45
	_gate_face()
	_gate_arch()
	_cutting_gate = true

func _gate_tower() -> void:
	## The second: the gate tower, and the portcullis (or what is left of it).
	if not _cutting_gate or not is_instance_valid(room):
		return
	_rng.seed = _seed + 7919
	_tower()
	_at = _home_at
	_outer_arch()
	_at = _home_at
	_portcullis()
	_at = _home_at

func _gate_top() -> void:
	## The third: the guard walk, what fell, the hall's own touch, and the Fracture deeper down.
	if not _cutting_gate or not is_instance_valid(room):
		return
	_rng.seed = _seed + 15485
	_walk()
	_fallen()
	_at = _home_at
	match mine:
		"QUARRY": _quarry()
		"SEEPS": _seeps()
		"GLASS_VEINS": _glass()
		"WARRENS": _warrens()
		"FURNACE": _furnace()
		"GEODE": _hollow()
		"RIFT": _rift()
	_at = _home_at
	_tool = _solid
	_worn()
	_at = _home_at

func _gate_hang() -> void:
	## The fourth: what was cut hung in the room.
	if not _cutting_gate or not is_instance_valid(room):
		return
	_cutting_gate = false
	_hung_gate = true
	var node := MeshInstance3D.new()
	node.name = "Gatehouse"
	node.mesh = _solid.commit()
	node.material_override = room.rock_material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.set_meta("gatehouse", true)
	room.add_child(node)
	if _glow != null:
		var glow := MeshInstance3D.new()
		glow.name = "GatehouseGlow"
		glow.mesh = _glow.commit()
		var material: StandardMaterial3D = room._glowing(_glow_tone(), _glow_energy(), 0.35)
		## (The Furnace's seams take no vertex colors, as its ruins' glow does not.)
		material.vertex_color_use_as_albedo = mine != "FURNACE"
		glow.material_override = material
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.set_meta("gatehouse", true)
		room.add_child(glow)
	if _flow != null:
		_hang_flow("Gatehouse", _flow.commit())
		var water: Node = room.get_child(room.get_child_count() - 1)
		water.name = "GatehouseFlow"
		water.set_meta("gatehouse", true)

func _gate_clear() -> void:
	## The last: what of the room's own stood where it stands taken up.
	if not _hung_gate or not is_instance_valid(room):
		return
	_hung_gate = false
	_take_up_gate()

func _glow_tone() -> Color:
	if mine == "RIFT":
		return _accent
	return super()

# --- its own space ---------------------------------------------------------------------------

func _palette() -> void:
	super()
	_old_iron = _iron.lerp(Color("6a3a26"), 0.3).lightened(0.12)
	match mine:
		"WARRENS":
			## (The gardens' stone warmed toward ochre, as warrens.gd has it: under the hall's
			## green light stone and growth both read green.)
			_stone = _stone.lerp(Color("c87048"), 0.8)
		"SEEPS":
			_old_iron = _old_iron.lerp(Color("4fae8f"), 0.35)
		"RIFT":
			## Pale, a little the color of the hall it was torn from (rift.gd `_home`).
			var halls: Array = RIFT_HALLS.keys()
			var look: Dictionary = Biomes.POSTER.get(str(RIFT_HALLS[halls[_seed % halls.size()]]), {})
			var lit := Color(str(look.get("lit", "ffffff")))
			_stone = _stone.lerp(Color.from_hsv(lit.h, 0.5, 1.0), 0.8)
			_accent = Color(biome.get("accent", Color("a07aff")))
	_pale = _stone.lightened(0.16)
	_shade = _stone.darkened(0.2)

func _floor(x: float, z: float) -> float:
	## The floor's height under a point of its own floor, as it stands (whatever the Rift turns).
	var world: Vector3 = _home_at * Vector3(x, 0.0, z)
	return room.ground(world.x, world.z) - _home_at.origin.y

func _clear_of_trails(p: Vector2, clear: float) -> bool:
	var at: Vector2 = _room_xz(p)
	return room.trail_distance(at.x, at.y) >= clear

func _end_clear(x: float) -> bool:
	## Whether the gate's face may run to `x`: clear of the trails, and not across the view of the
	## ways down from the crossroads (chamber.gd `_blocks_crossroads`), however high it stands.
	if not (_clear_of_trails(Vector2(x, _front), TRAIL_ROOM) and _clear_of_trails(Vector2(x, _front - THICK), TRAIL_ROOM)):
		return false
	for z in [_front, _front - THICK]:
		if _across_ways(Vector2(x, float(z)), 0.35, 3.4):
			return false
		for y in [0.0, 1.8, 3.4]:
			if room._blocks_crossroads(_home_at * Vector3(x, float(y), float(z)), 0.35):
				return false
	return true

func _across_ways(p: Vector2, reach: float, high: float) -> bool:
	## Whether a thing at this point of its own floor, reaching `reach` about it and standing
	## `high`, stands across one of the ways down as the party sees them from its place.
	var at: Vector2 = _room_xz(p)
	var eye: Vector2 = Vector2(LiftHall.VIEWPOINT.x, LiftHall.VIEWPOINT.z)
	var far: float = eye.y - float(room.Z_FAR)
	var near: float = maxf(0.5, eye.y - at.y)
	## (Under the mouths' feet as the party sees them, it hides none of them.)
	if atan2(high + _home_at.origin.y - LiftHall.VIEWPOINT.y, near) < atan2(- LiftHall.VIEWPOINT.y, far):
		return false
	var a: float = atan2(at.x - eye.x, near)
	var spread: float = reach / near
	for way in room.exits:
		var lo: float = atan2(float(way.x) - 2.4 - eye.x, far)
		var hi: float = atan2(float(way.x) + 2.4 - eye.x, far)
		if a + spread > lo and a - spread < hi:
			return true
	return false

func _in_shaft(p: Vector2, reach: float = 0.0) -> bool:
	return absf(p.x) < SHAFT + reach and absf(p.y) < SHAFT + reach

func _tower_mid() -> Vector2:
	## The middle of the tower's foot, in its own x and z.
	return Vector2(TOWER_IN + TOWER_R * FLAT, _tower_front - TOWER_R * FLAT)

func _facet(i: int, out: float = TOWER_R * FLAT) -> Transform3D:
	## One of the tower's eight sides: its middle at the floor's level, z out of it, x along it. 5
	## faces the party, 4 the party and the gateway, 3 the gateway, 6 the party and the wall.
	var c: float = deg_to_rad(45.0 + 45.0 * float(i))
	var normal := Vector3(cos(c), 0.0, - sin(c))
	var mid: Vector2 = _tower_mid()
	return Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)), Vector3(mid.x, 0.0, mid.y) + normal * out)

func _move(part: String) -> void:
	## What is cut next is cut where `part` stands: in the Rift, turned and adrift.
	_at = _home_at * (_drifts[part] as Transform3D) if _drifts.has(part) else _home_at

func _lay(place: Transform3D) -> void:
	## What is cut from here to `_up()` is cut in `place`: a thing fallen, lying as it landed.
	_laid.append(_at)
	_at = _at * place

func _up() -> void:
	_at = _laid.pop_back()

static func _about(pivot: Vector3, turn: Basis, shift: Vector3) -> Transform3D:
	## A part turned by `turn` about `pivot` and moved by `shift`.
	return Transform3D(turn, pivot + shift - turn * pivot)

static func _area(points: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(points.size()):
		var next: Vector2 = points[(i + 1) % points.size()]
		total += points[i].x * next.y - next.x * points[i].y
	return total * 0.5

func _soot() -> Color:
	return _stone.lerp(_dark, 0.55)

# --- the shapes it is cut from ----------------------------------------------------------------

func _block(points: Array, tone: Color) -> void:
	## A six-sided block from its eight corners, in `_box`'s order (x, then y, then z).
	var middle := Vector3.ZERO
	for point in points:
		middle += point
	middle /= 8.0
	for face in BOX_FACES:
		var a: Vector3 = points[face[0]]
		var b: Vector3 = points[face[1]]
		var c: Vector3 = points[face[2]]
		var d: Vector3 = points[face[3]]
		_quad(_at * a, _at * b, _at * c, _at * d, Lowpoly.shade(tone, _rng, 0.05), _at.basis * ((a + b + c + d) * 0.25 - middle))

func _skyline(steps: Array, foot: float, right: float) -> PackedVector2Array:
	## A wall's outline: up from `foot` at the first step's x, along its broken top (a level
	## length at each step's height, from its x to the next's), and down to `foot` at `right`.
	var outline := PackedVector2Array([Vector2(float(steps[0][0]), foot)])
	for i in range(steps.size()):
		var x0: float = float(steps[i][0])
		var last: bool = i == steps.size() - 1
		var x1: float = right if last else float(steps[i + 1][0])
		var y: float = float(steps[i][1])
		outline.append(Vector2(x0, y + _rng.randf_range(-0.05, 0.05)))
		outline.append(Vector2(x1 - (0.0 if last else _rng.randf_range(0.06, 0.18)), y - _rng.randf_range(0.0, 0.12)))
	outline.append(Vector2(right, foot))
	return outline

func _gateway(below: float) -> PackedVector2Array:
	## The gateway's opening, up from under the floor to its arch, cut in flats to match its stones.
	var hole := PackedVector2Array([Vector2(GATE_X + WIDE, below)])
	for k in range(STONES + 1):
		var a: float = PI * float(k) / float(STONES)
		hole.append(Vector2(GATE_X + cos(a) * WIDE, SPRING + sin(a) * WIDE))
	hole.append(Vector2(GATE_X - WIDE, below))
	return hole

func _intrados(x: float) -> float:
	## How high the gateway's arch is over a point across it.
	var dx: float = x - GATE_X
	return SPRING + sqrt(maxf(0.0, WIDE * WIDE - dx * dx))

func _rod_iron(from: Vector3, to: Vector3, thick: float) -> void:
	_rod(from, to, thick, Lowpoly.shade(_old_iron, _rng, 0.06))

func _missing_bar() -> int:
	## The bar gone from a raised portcullis.
	return [2, 6, 1][_seed % 3]

func _grille(xs: Array, bottom: Callable, top: Callable, gone: Array, bent: int, spikes: bool) -> void:
	## A portcullis in `_at`'s space (x across, y up, z through it): a bar at each of `xs`, from
	## `bottom` (x -> y) to `top` (x -> y, where it goes into the stone), rails across, spikes
	## under the bars (gilt tips on every other in the Hollow). `gone`: bars missing; `bent`: one
	## bar bent out toward +z (-1: none).
	for i in range(xs.size()):
		var x: float = xs[i]
		var y0: float = float(bottom.call(x))
		var y1: float = float(top.call(x))
		if gone.has(i) or y1 - y0 < 0.25:
			continue
		if i == bent:
			var knee := Vector3(x + 0.08, lerpf(y0, y1, 0.3), 0.3)
			_rod_iron(Vector3(x, y0 + 0.15, 0.16), knee, 0.08)
			_rod_iron(knee, Vector3(x, y1, 0.0), 0.08)
		else:
			_rod_iron(Vector3(x, y0, 0.0), Vector3(x, y1, 0.0), 0.09)
			if spikes:
				_spike(Vector3(x, y0 + 0.02, 0.0), 0.06, 0.3, _old_iron, Basis(Vector3.RIGHT, PI))
				if mine == "GEODE" and i % 2 == 0:
					_gold()
					_spike(Vector3(x, y0 - 0.16, 0.0), 0.065, 0.16, GOLD, Basis(Vector3.RIGHT, PI))
					_tool = _solid
	## The rails: across each, between the first and last bar that reach it.
	for lift in [0.3, 1.05, 1.8]:
		var spans: Array = []
		for i in range(xs.size()):
			var x: float = xs[i]
			if float(bottom.call(x)) + float(lift) < float(top.call(x)) - 0.1 and not gone.has(i):
				spans.append(x)
		if spans.size() >= 2:
			var a: float = spans[0]
			var b: float = spans[spans.size() - 1]
			_rod_iron(Vector3(a - 0.08, float(bottom.call(a)) + float(lift), 0.0), Vector3(b + 0.08, float(bottom.call(b)) + float(lift), 0.0), 0.1)

func _leaf(wide: float, high: float, planks: Array) -> void:
	## A gate leaf in `_at`'s space (its foot's middle at the origin, x across, y up): its iron
	## straps, the timber gone but for `planks` (x of each).
	for side in [-1.0, 1.0]:
		_rod_iron(Vector3(side * (wide * 0.5 - 0.06), 0.0, 0.0), Vector3(side * (wide * 0.5 - 0.06), high, 0.0), 0.12)
	for y in [0.25, high * 0.5, high - 0.2]:
		_rod_iron(Vector3(- wide * 0.5, float(y), 0.0), Vector3(wide * 0.5, float(y), 0.0), 0.11)
	_rod_iron(Vector3(- wide * 0.5 + 0.1, 0.35, 0.0), Vector3(wide * 0.5 - 0.1, high * 0.5 - 0.1, 0.0), 0.08)
	for x in planks:
		_box(Vector3(float(x), high * 0.45, -0.07), Vector3(0.34, high * _rng.randf_range(0.55, 0.9), 0.1), Lowpoly.shade(_wood.lightened(0.1), _rng, 0.08), Basis(Vector3.BACK, _rng.randf_range(-0.04, 0.04)))

func _heap(centre: Vector3, spread: Vector2, count: int, tone: Color, size: float = 0.4) -> void:
	## What fell, as `_rubble`, kept out of the shaft and off the trails.
	for i in range(count):
		var x: float = centre.x + _rng.randf_range(- spread.x, spread.x)
		var z: float = centre.z + _rng.randf_range(- spread.y, spread.y)
		var s: float = size * _rng.randf_range(0.6, 1.25)
		if _in_shaft(Vector2(x, z), s) or not _clear_of_trails(Vector2(x, z), 1.9):
			continue
		var floor_here: float = _floor(x, z)
		if i % 3 == 2:
			_lump(Vector3(x, floor_here + s * 0.25, z), s * 0.6, tone.darkened(0.08), Vector3(1.2, 0.7, 1.0), 0.25)
		else:
			var turn := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, _rng.randf_range(-0.4, 0.4))
			_box(Vector3(x, floor_here + s * 0.22, z), Vector3(s * _rng.randf_range(1.0, 1.7), s * 0.8, s), Lowpoly.shade(tone, _rng, 0.08), turn, s * 0.06)

# --- the gate's face --------------------------------------------------------------------------

func _stands(p: Vector2) -> bool:
	## Whether the gate's face still stands at this point of it (x, y).
	for face in _faces:
		if Geometry2D.is_point_in_polygon(p, face):
			return true
	return false

func _gate_face() -> void:
	## The gate's inner face across behind the cage: a thick wall with the gateway through it,
	## running on into the tower and the rock, its top broken in courses and its room end
	## broken away. 0: it stands to the walk over the arch, stepping down to the room. 1: the
	## arch's room half has come down, and the wall over it. 2: a gap has fallen out of it over
	## the crown, down to the arch.
	_move("face")
	var lower: float = 0.35 * float(wear)
	var right: float = _tower_mid().x + 0.6
	var steps: Array = [
		[[-4.6, 2.0 - lower], [-3.7, 3.4 - lower], [-3.0, WALK]],
		[[-4.6, 1.5 - lower], [-3.6, 2.4 - lower], [-2.9, 3.0 - lower], [-0.3, 4.9], [0.9, WALK]],
		[[-4.6, 1.3], [-3.8, 2.6 - lower], [-3.1, WALK - 0.1]],
	][variant]
	var whole: PackedVector2Array = _skyline(steps, _foot, right)
	var pieces: Array = Geometry2D.clip_polygons(whole, _gateway(_foot - 1.0))
	## What fell out of it: over the arch's room half (1), over the crown (2), and deeper, the
	## room end down to a stub.
	var bites: Array = []
	match variant:
		1: bites.append(PackedVector2Array([Vector2(-3.2, 9.0), Vector2(-3.2, 3.2), Vector2(-2.4, 2.75), Vector2(-1.5, 3.3), Vector2(-0.85, 4.25), Vector2(-0.3, 5.0), Vector2(0.5, 9.0)]))
		2: bites.append(PackedVector2Array([Vector2(-1.0, 9.0), Vector2(-0.7, 5.3), Vector2(0.0, 5.05), Vector2(0.75, 5.2), Vector2(1.2, 5.45), Vector2(1.7, 9.0)]))
	if wear >= 2:
		bites.append(PackedVector2Array([Vector2(-4.8, 9.0), Vector2(-4.8, 1.2), Vector2(-3.4, 1.7), Vector2(-2.85, 3.0), Vector2(-2.5, 9.0)]))
	for bite in bites:
		var bitten: Array = []
		for piece in pieces:
			bitten.append_array(Geometry2D.clip_polygons(piece, bite))
		pieces = bitten
	## Its room end, broken off ragged.
	var keep := PackedVector2Array([Vector2(_end, _foot - 2.0), Vector2(right + 1.0, _foot - 2.0), Vector2(right + 1.0, 20.0), Vector2(_end + 0.55, 20.0),
		Vector2(_end + 0.4, 3.3), Vector2(_end + 0.15, 2.4), Vector2(_end + 0.3, 1.4)])
	_faces = []
	for piece in pieces:
		for kept in Geometry2D.intersect_polygons(piece, keep):
			if absf(_area(kept)) > 0.05:
				_faces.append(kept)
	var middle := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, _front - THICK * 0.5))
	for face in _faces:
		if mine == "FURNACE":
			## The fire blackened its foot.
			var band := PackedVector2Array([Vector2(-9.0, _foot - 1.0), Vector2(9.0, _foot - 1.0), Vector2(9.0, 1.7), Vector2(-9.0, 2.1)])
			for low in Geometry2D.intersect_polygons(face, band):
				_extrude(middle, low, THICK * 0.5, _soot())
			for high in Geometry2D.clip_polygons(face, band):
				_extrude(middle, high, THICK * 0.5, _stone)
		else:
			_extrude(middle, face, THICK * 0.5, _stone)
	## The passage beyond the gateway, dark.
	_box(Vector3(GATE_X, (_foot + SPRING + WIDE) * 0.5, _front - THICK + 0.08), Vector3(WIDE * 2.0, SPRING + WIDE - _foot, 0.05), _dark)
	## Its run into the rock, behind the tower.
	_wing(right, 5.4, THICK, _stone.darkened(0.05), _front - THICK * 0.5, 3.0)
	if _end < -3.0:
		_crack(Vector3(-2.95, 2.6, _front + 0.01), Vector3(-2.75, 0.9, _front + 0.01), 0.05, Vector3.BACK)
	if variant != 1:
		_crack(Vector3(GATE_X + 0.5, WALK - 0.15, _front + 0.01), Vector3(GATE_X + 0.25, SPRING + WIDE + RING + 0.2, _front + 0.01), 0.05, Vector3.BACK)

func _gate_arch() -> void:
	## The inner arch's ring of dressed stones standing proud of the face. Its room half is gone
	## with the wall over it (1); deeper, its keystone has fallen out.
	var gone: Array = []
	match variant:
		1: gone = [4, 5, 6]
	if wear >= 1 and variant != 1:
		gone.append(3)
	if wear >= 2:
		gone.append(2 if variant != 1 else 1)
	for k in range(STONES):
		var a0: float = PI * float(k) / float(STONES)
		var a1: float = PI * float(k + 1) / float(STONES)
		var mid: float = (a0 + a1) * 0.5
		## (A stone the room end has cut off, or the wall behind it gone, is not there.)
		if GATE_X + cos(a1) * (WIDE + RING) < _end + 0.15 or not _stands(Vector2(GATE_X + cos(mid) * (WIDE + 0.3), SPRING + sin(mid) * (WIDE + 0.3))):
			gone.append(k)
	_arch_ring(GATE_X, WIDE, SPRING, _front - 0.25, _front + 0.18, STONES, gone, false, "stone")

func _arch_ring(cx: float, wide: float, spring: float, z_back: float, z_front: float, count: int, gone: Array, slip: bool, part: String) -> void:
	## An arch's ring of dressed stones over an opening (`cx`, `wide`, `spring`), from `z_back` to
	## `z_front`, its keystone larger and, with `slip`, slipped. `gone`: the stones fallen out.
	## Each is cut where `part` and its number stand (the Rift moves them apart).
	var key: int = (count - 1) >> 1
	## (A dark seam between one stone and the next, and every other one standing out further.)
	var seam: float = 0.035 / wide
	for k in range(count):
		if gone.has(k):
			continue
		var a0: float = PI * float(k) / float(count) + seam
		var a1: float = PI * float(k + 1) / float(count) - seam
		var out: float = wide + RING + (0.18 if k == key else (0.08 if k % 2 == 1 else 0.0))
		_move("%s%d" % [part, k])
		var shift := Vector3.ZERO
		if slip and k == key:
			shift = Vector3(0.06, -0.34, 0.08)
		elif slip and k == key - 1:
			shift = Vector3(0.0, -0.12, 0.04)
		var points: Array = []
		for z in [z_back, z_front]:
			for r in [wide, out]:
				for a in [a0, a1]:
					points.append(Vector3(cx + cos(a) * float(r), spring + sin(a) * float(r), float(z)) + shift)
		_block(points, _pale if k % 2 == 0 else _pale.darkened(0.1))
		if mine == "GEODE" and k == key:
			## The keystone was gilt.
			_gold()
			_box(Vector3(cx, spring + wide + RING * 0.55, z_front + 0.04) + shift, Vector3(0.55, 0.45, 0.06), GOLD)
			_tool = _solid
	_at = _home_at

func _arch_head(x: float) -> float:
	## How high the outer arch is over a point across it.
	var dx: float = x - ARCH_X
	return ARCH_SPRING + sqrt(maxf(0.0, ARCH_W * ARCH_W - dx * dx))

func _room_pier_stands() -> bool:
	## Whether the outer arch's pier on the room side may stand: off the trails, and not across a
	## way down as the party sees it.
	var at := Vector2(ARCH_X - ARCH_W - 0.5, ARCH_Z)
	return not _air_on_arch and _clear_of_trails(at, 1.8) and _clear_of_trails(at + Vector2(-0.5, 0.0), 1.6) and not _across_ways(at, 0.6, ARCH_SPRING + 1.5)

func _outer_arch() -> void:
	## The gate's outer arch before the cage: its ring of stones on two piers, the pier on the
	## wall side bonded to the tower and the wall over that haunch standing, broken, to the
	## tower; the rest of the wall over it has fallen. 0: whole, its keystone slipped. 1: its room
	## half fallen, the pier a stub with the stones before it. 2: its crown fallen out between
	## its haunches. Wherever its room pier would stand on a trail or across a way down, that
	## half has fallen too.
	var standing: bool = _room_pier_stands()
	var key: int = (ARCH_STONES - 1) >> 1
	var gone: Array = []
	match variant:
		1: gone = [3, 4, 5, 6]
		2: gone = [2, 3, 4]
	if wear >= 1:
		gone.append([5, 2, 5][variant])
	if wear >= 2:
		gone.append([2, 1, 1][variant])
	if not standing:
		for k in range(key, ARCH_STONES):
			if not gone.has(k):
				gone.append(k)
	var z0: float = ARCH_Z - ARCH_THICK * 0.5
	var z1: float = ARCH_Z + ARCH_THICK * 0.5
	_move("opier")
	## The pier on the wall side, back to the tower, its impost, and the wall over the haunch.
	var wall_x := Vector2(ARCH_X + ARCH_W, ARCH_X + ARCH_W + 0.95)
	var wall_foot: float = minf(_floor(wall_x.x, z1), _floor(wall_x.y, _tower_front)) - 0.3
	_box(Vector3((wall_x.x + wall_x.y) * 0.5, (wall_foot + ARCH_SPRING) * 0.5, (_tower_front - 0.05 + z1) * 0.5), Vector3(wall_x.y - wall_x.x, ARCH_SPRING - wall_foot, z1 - _tower_front + 0.05), _stone, Basis.IDENTITY, 0.02)
	_box(Vector3((wall_x.x + wall_x.y) * 0.5 - 0.05, ARCH_SPRING + 0.1, ARCH_Z), Vector3(wall_x.y - wall_x.x + 0.2, 0.2, ARCH_THICK + 0.16), _pale)
	var haunch := PackedVector2Array([Vector2(wall_x.y, ARCH_SPRING + 0.2), Vector2(wall_x.y, [6.3, 5.3, 6.0][variant] - 0.3 * float(wear))])
	haunch.append(Vector2(wall_x.x - 0.1, [5.95, 4.9, 5.5][variant] - 0.3 * float(wear)))
	for deg in [55.0, 38.0, 20.0]:
		var a: float = deg_to_rad(float(deg))
		haunch.append(Vector2(ARCH_X + cos(a) * (ARCH_W + RING), ARCH_SPRING + sin(a) * (ARCH_W + RING)))
	haunch.append(Vector2(ARCH_X + ARCH_W + RING, ARCH_SPRING + 0.2))
	## (Only what stands over a stone still there: a haunch with its stones gone came down too.)
	if not gone.has(0) and not gone.has(1):
		_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, ARCH_Z - 0.06)), haunch, ARCH_THICK * 0.5 - 0.04, _stone.darkened(0.02))
	## The pier on the room side: whole, a stub, or only the stones it fell to.
	var room_x := Vector2(ARCH_X - ARCH_W - 0.95, ARCH_X - ARCH_W)
	var room_foot: float = minf(_floor(room_x.x, z0), _floor(room_x.y, z1)) - 0.3
	if standing:
		var mid_x: float = (room_x.x + room_x.y) * 0.5
		if variant == 1:
			_stump(Vector3(mid_x, (room_foot + 1.5) * 0.5, ARCH_Z), Vector3(room_x.y - room_x.x, 1.5 - room_foot, ARCH_THICK + 0.2), _stone, 0.4)
		else:
			## Its outer half broken away under the impost (0), or whole (2).
			var inner: float = room_x.x + (0.5 if variant == 0 else 0.0)
			_box(Vector3((inner + room_x.y) * 0.5, (room_foot + ARCH_SPRING) * 0.5, ARCH_Z), Vector3(room_x.y - inner, ARCH_SPRING - room_foot, ARCH_THICK + 0.2), _stone, Basis.IDENTITY, 0.02)
			if variant == 0:
				_stump(Vector3((room_x.x + inner) * 0.5 - 0.02, (room_foot + 1.7) * 0.5, ARCH_Z), Vector3(inner - room_x.x + 0.04, 1.7 - room_foot, ARCH_THICK + 0.14), _stone.darkened(0.04), 0.45)
			_box(Vector3((inner + room_x.y) * 0.5 + 0.05, ARCH_SPRING + 0.1, ARCH_Z), Vector3(room_x.y - inner + 0.2, 0.2, ARCH_THICK + 0.16), _pale)
		_crack(Vector3(room_x.y - 0.25, ARCH_SPRING - 0.2, ARCH_Z + ARCH_THICK * 0.5 + 0.11), Vector3(room_x.y - 0.45, 0.6, ARCH_Z + ARCH_THICK * 0.5 + 0.11), 0.05, Vector3.BACK)
	_at = _home_at
	_arch_ring(ARCH_X, ARCH_W, ARCH_SPRING, z0, z1, ARCH_STONES, gone, variant == 0 and wear == 0, "ostone")
	## The fallen stones, before where they fell from.
	var fell: int = 0
	for k in gone:
		if int(k) < key or fell >= 4:
			continue
		var x: float = ARCH_X - ARCH_W - 0.3 - 0.6 * float(fell) + _rng.randf_range(-0.2, 0.2)
		var z: float = ARCH_Z + 0.7 + _rng.randf_range(0.0, 0.8)
		fell += 1
		if not _clear_of_trails(Vector2(x, z), 1.6) or _in_shaft(Vector2(x, z), 0.5) or x > -2.9:
			continue
		_box(Vector3(x, _floor(x, z) + 0.22, z), Vector3(0.8, 0.55, 0.6), _pale.darkened(0.03), Basis(Vector3.UP, _rng.randf_range(-0.9, 0.9)) * Basis(Vector3.BACK, _rng.randf_range(-0.4, 0.4)), 0.03)

# --- the tower -----------------------------------------------------------------------------

func _tower_gaps() -> Array:
	## The tower's walls over its string course, a course at a time: [from, to, sides gone]. 0: it
	## stands into the vault, the side toward the gateway fallen out high up. 1: it has broken off
	## low, stepping down toward the gateway. 2: it has split, the wall side's half slumped away.
	var low: float = COURSE + 0.22
	match variant:
		0: return [[low, low + 1.3, []], [low + 1.3, low + 2.6, [4]], [low + 2.6, 9.5, [3, 4]]]
		1:
			var top: float = 4.8 - 0.3 * float(wear)
			return [[low, top, [3]], [top, top + 0.9, [0, 1, 2, 3, 4, 7]]]
		_: return [[low, low + 1.3, [6, 7, 0, 1]], [low + 1.3, 9.0, [6, 7, 0, 1]]]

func _tower() -> void:
	## The gate tower on the wall side of the gateway: eight sided, its front out before the
	## gate's face, battered at its foot in the heap; a guardroom's door in its front half buried,
	## a slit over it toward the gateway, a string course, and over that its walls hollow, in
	## courses, broken as the variant has them, and a corbel table where its parapet was.
	var mid: Vector2 = _tower_mid()
	var at := Vector3(mid.x, 0.0, mid.y)
	_tower_foot = INF
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		_tower_foot = minf(_tower_foot, _floor(mid.x + cos(a) * TOWER_R * 1.1, mid.y + sin(a) * TOWER_R * 1.1))
	_tower_foot -= 0.5
	var gaps: Array = _tower_gaps()
	_tower_top = float(gaps[gaps.size() - 1][1])
	var tone: Color = _stone.darkened(0.03)
	var low_tone: Color = _soot() if mine == "FURNACE" else tone.darkened(0.04)
	_move("tower")
	## Its foot, battered, and its body to the string course (blackened at the foot by the fire).
	_prism(at + Vector3(0.0, _tower_foot, 0.0), 8, TOWER_R * 1.13, TOWER_R * 1.01, 0.8 - _tower_foot, low_tone, Basis.IDENTITY, PI / 8.0, false)
	if mine == "FURNACE":
		_prism(at + Vector3(0.0, 0.8, 0.0), 8, TOWER_R, TOWER_R, 1.1, _soot(), Basis.IDENTITY, PI / 8.0, false)
		_prism(at + Vector3(0.0, 1.9, 0.0), 8, TOWER_R, TOWER_R, COURSE - 1.9, tone, Basis.IDENTITY, PI / 8.0, true)
	else:
		_prism(at + Vector3(0.0, 0.8, 0.0), 8, TOWER_R, TOWER_R, COURSE - 0.8, tone, Basis.IDENTITY, PI / 8.0, true)
	_prism(at + Vector3(0.0, COURSE, 0.0), 8, TOWER_R * 1.07, TOWER_R * 1.07, 0.22, _pale, Basis.IDENTITY, PI / 8.0)
	## Over it, its walls in courses, hollow, with what fell out of them gone.
	var upright := Basis(Vector3.RIGHT, - PI * 0.5)
	for k in range(gaps.size()):
		var y0: float = float(gaps[k][0])
		var y1: float = float(gaps[k][1])
		_ring(at + Vector3(0.0, (y0 + y1) * 0.5, 0.0), upright, 8, TOWER_R, TOWER_R - 0.55, (y1 - y0) * 0.5, tone if k % 2 == 0 else tone.darkened(0.04), gaps[k][2])
	## The slumped half (2): the wall side's walls over the string course, leaned out and down.
	if variant == 2:
		_box(at + Vector3(0.0, (COURSE + _tower_top) * 0.5, 0.0), Vector3(0.12, _tower_top - COURSE, TOWER_R * 1.6), _dark, Basis(Vector3.UP, PI * 0.125))
		_lay(_about(Vector3(mid.x + TOWER_R, COURSE, mid.y), Basis(Vector3.BACK, -0.12) * Basis(Vector3.RIGHT, 0.04), Vector3(0.15, -0.4, 0.05)))
		_ring(at + Vector3(0.0, COURSE + 0.22 + 1.6, 0.0), upright, 8, TOWER_R, TOWER_R - 0.55, 1.6, tone.darkened(0.05), [2, 3, 4, 5])
		_up()
	## Its door, the slit over it, and its corbels.
	_tower_door()
	if mine != "GLASS_VEINS":
		## (On the side toward the party and the wall: the one toward the gateway is behind the
		## outer arch's pier as the party sees it.)
		_lay(_facet(6))
		var slit: float = COURSE + 0.95 if variant != 1 else 2.4
		_box(Vector3(0.0, slit, 0.03), Vector3(0.5, 1.4, 0.08), _pale.darkened(0.03))
		_box(Vector3(0.0, slit, 0.075), Vector3(0.14, 1.1, 0.04), _dark)
		_up()
	if variant != 1:
		for i in [5, 6, 7] if variant == 0 else [3, 4, 5]:
			if wear >= 2 and i == 6:
				continue
			_lay(_facet(int(i)))
			for x in [-0.4, 0.4]:
				_stump(Vector3(float(x), COURSE + 2.35, 0.2), Vector3(0.3, 0.5, 0.42), _pale.darkened(0.04), 0.2)
			_up()
	_at = _home_at
	## Its top, come down before it (1).
	if variant == 1:
		for i in range(3):
			var x: float = mid.x - 0.9 + 1.0 * float(i) + _rng.randf_range(-0.2, 0.2)
			var z: float = _tower_front + _rng.randf_range(0.9, 2.1)
			var s: float = _rng.randf_range(0.8, 1.15)
			_stump(Vector3(x, _floor(x, z) + s * 0.15, z), Vector3(s * 1.2, s * 0.8, s), tone, 0.35, Basis(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, _rng.randf_range(-0.3, 0.3)))
	## Rock closing over its far side, and the wall it runs on into.
	_lump(Vector3(mid.x + TOWER_R * 0.8, minf(_tower_top, 5.4), mid.y - 0.4), 1.7, _rough, Vector3(1.0, 0.8, 1.4), 0.28)
	_wing(mid.x + TOWER_R * 0.8, 5.0, 2.6, _stone.darkened(0.06), mid.y, 2.5)

func _tower_door() -> void:
	## The guardroom's door in the tower's front, its sill under the heap, its lintel cracked
	## through where more has fallen.
	var front_floor: float = _floor(_tower_mid().x, _tower_front + 0.4)
	var sill: float = minf(front_floor - 0.5, 0.6)
	var head: float = sill + 2.2
	_lay(_facet(5))
	_box(Vector3(0.0, (sill + head) * 0.5, 0.02), Vector3(0.95, head - sill, 0.06), _dark)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.6, (sill + head) * 0.5, 0.06), Vector3(0.24, head - sill, 0.14), _pale.darkened(0.05))
	if wear >= 2 or variant == 1:
		_box(Vector3(-0.38, head + 0.15, 0.09), Vector3(0.74, 0.32, 0.2), _pale, Basis(Vector3.BACK, -0.1))
		_box(Vector3(0.38, head + 0.13, 0.09), Vector3(0.72, 0.32, 0.2), _pale.darkened(0.04), Basis(Vector3.BACK, 0.13))
	else:
		_box(Vector3(0.0, head + 0.17, 0.09), Vector3(1.5, 0.34, 0.2), _pale)
	_up()
	_heap(Vector3(_tower_mid().x, 0.0, _tower_front + 0.5), Vector2(0.6, 0.3), 3, _rough, 0.45)

# --- the portcullis ------------------------------------------------------------------------

func _bars() -> Array:
	var xs: Array = []
	for i in range(10):
		xs.append(lerpf(GATE_X - WIDE + 0.25, GATE_X + WIDE - 0.25, float(i) / 9.0))
	return xs

func _portcullis() -> void:
	## The portcullis, in its slot in the gateway. 0: raised and jammed askew, its spikes over
	## the cage. 1: out of its slot and down on the heap before the tower. 2: dropped and jammed
	## low, a bar bent out; one of the gate's leaves leans on the tower.
	var slot: float = _front - 0.5
	var into := func(x: float) -> float: return _intrados(x) + 0.35
	match variant:
		0:
			if _room_pier_stands():
				## Jammed up in the outer arch, over the cage and its name.
				_move("ogate")
				_lay(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, ARCH_Z)))
				var xs: Array = []
				for i in range(11):
					xs.append(lerpf(ARCH_X - ARCH_W + 0.3, ARCH_X + ARCH_W - 0.3, float(i) / 10.0))
				_grille(xs, func(x: float) -> float: return 4.45 + 0.07 * (x - ARCH_X), func(x: float) -> float: return _arch_head(x) + 0.25, [[2, 7], [8], [3]][_seed % 3], [6, 4, 7][(_seed >> 2) % 3], true)
			else:
				_move("gate")
				_lay(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, slot)))
				_grille(_bars(), func(x: float) -> float: return 3.35 + 0.08 * (x - GATE_X), into, [_missing_bar()], [7, 3, 4][(_seed >> 2) % 3], true)
			_up()
		1:
			## Down on the heap before the tower, half sunk in it and bent, its bars broken short,
			## its spikes toward the party.
			var mid: Vector2 = _tower_mid()
			var at := Vector2(mid.x + 0.2, _tower_front + 2.6)
			_lay(Transform3D(Basis(Vector3.UP, -0.35) * Basis(Vector3.BACK, 0.12) * Basis(Vector3.RIGHT, - PI * 0.5 + 0.38), Vector3(at.x, _floor(at.x, at.y) - 0.35, at.y)))
			var xs: Array = []
			for i in range(7):
				xs.append(lerpf(-1.35, 1.35, float(i) / 6.0))
			var lengths: Array = [2.4, 1.3, 2.6, 2.0, 0.9, 2.5, 1.6]
			_grille(xs, func(_x: float) -> float: return 0.0, func(x: float) -> float: return float(lengths[clampi(int(round((x + 1.35) / 0.45)), 0, 6)]), [], 3, true)
			_up()
		2:
			_move("gate")
			_lay(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, slot)))
			_grille(_bars(), func(x: float) -> float: return maxf(_foot + 0.2, 1.1 - 0.12 * (x - GATE_X)), into, [8], 2, false)
			_up()
			## A leaf of the gate, torn from its lower hinge on the outer arch's pier: it hangs from
			## the upper one, swung open against the pier's face, its free corner down on the floor.
			_at = _home_at
			var hinge := Vector3(ARCH_X + ARCH_W + 0.1, ARCH_SPRING - 0.15, ARCH_Z + ARCH_THICK * 0.5 + 0.12)
			var wide: float = 1.7
			var drop: float = asin(clampf((ARCH_SPRING - 0.15 - _floor(hinge.x + wide, hinge.z + 0.3) - 0.05) / wide, 0.2, 0.9)) * 0.5
			_lay(Transform3D(Basis(Vector3.UP, -0.12) * Basis(Vector3.BACK, - drop), hinge))
			_lay(Transform3D(Basis.IDENTITY, Vector3(wide * 0.5, - (ARCH_SPRING - 0.15) + 0.2, 0.0)))
			_leaf(wide, ARCH_SPRING - 0.25, [-0.45, 0.25])
			_up()
			_up()
	_at = _home_at

# --- the guard walk -------------------------------------------------------------------------

func _walk() -> void:
	## The guard walk along the gate's top on its corbels, and its parapet: merlons, with the
	## gaps where they fell. Only where the face still stands to it.
	_move("walk")
	var states: Array = [[0, 0, 1, 0, 2, 0], [0, 1, 0, 2, 0, 0], [0, 2, 0, 1, 0, 2]][variant]
	var x: float = TOWER_IN - 0.55
	var i: int = 0
	while x > _end + 0.5 and i < 6:
		if _stands(Vector2(x, WALK - 0.25)) and _stands(Vector2(x - 0.4, WALK - 0.25)) and _stands(Vector2(x + 0.4, WALK - 0.25)):
			_box(Vector3(x, WALK + 0.1, _front + 0.1), Vector3(1.06, 0.2, 0.72), _pale, Basis.IDENTITY, 0.015)
			_box(Vector3(x, WALK - 0.2, _front + 0.2), Vector3(0.3, 0.4, 0.42), _stone.darkened(0.04))
			var state: int = int(states[i])
			if wear >= 1 and state == 0 and (i + wear) % 3 == 0:
				state = 1
			if wear >= 2 and state == 1:
				state = 2
			match state:
				0: _box(Vector3(x, WALK + 0.6, _front + 0.28), Vector3(0.66, 0.8, 0.38), _stone, Basis.IDENTITY, 0.02)
				1: _stump(Vector3(x, WALK + 0.52, _front + 0.28), Vector3(0.66, 0.64, 0.38), _stone, 0.55)
		i += 1
		x -= 1.1
	_at = _home_at

# --- what fell -----------------------------------------------------------------------------

func _fallen() -> void:
	## What came down from it: at the room end's foot, before the tower, and the arch's stones
	## where its room half fell (1).
	_heap(Vector3(_end + 0.3, 0.0, _front + 0.7), Vector2(0.55, 0.5), 4 + wear, _stone, 0.42)
	_heap(Vector3(_end - 0.4, 0.0, _front - 0.3), Vector2(0.5, 0.6), 2 + wear, _stone, 0.5)
	_heap(Vector3(_tower_mid().x, 0.0, _tower_front + 0.7), Vector2(1.6, 0.4), 3 + wear, _stone, 0.42)
	if variant == 1:
		## The arch's fallen stones, lying at the face's foot on the room side of the cage.
		for k in range(3):
			var x: float = -2.6 - 0.55 * float(k) + _rng.randf_range(-0.15, 0.15)
			var z: float = _front + 0.45 + _rng.randf_range(-0.2, 0.3)
			if x < _end - 0.6 or _in_shaft(Vector2(x, z), 0.4) or not _clear_of_trails(Vector2(x, z), 1.9):
				continue
			_box(Vector3(x, _floor(x, z) + 0.2, z), Vector3(0.75, 0.55, 0.5), _pale, Basis(Vector3.UP, _rng.randf_range(-0.8, 0.8)) * Basis(Vector3.BACK, _rng.randf_range(-0.4, 0.4)), 0.03)

func _worn() -> void:
	## Deeper down the Fracture is through it: out of the tower's foot, then out of the gate's
	## broken room end and the tower's top, and more has cracked.
	var mid: Vector2 = _tower_mid()
	if wear >= 1 or mine == "RIFT":
		var at := Vector2(mid.x - 1.2, _tower_front + 0.2)
		_fracture(Vector3(at.x, _floor(at.x, at.y) + 0.4, at.y), 1.3 + 0.4 * float(wear), 3 + 2 * wear)
		_move("tower")
		_lay(_facet(5))
		_crack(Vector3(0.3, COURSE - 0.2, 0.02), Vector3(0.6, 1.4, 0.02), 0.07, Vector3.BACK)
		_up()
		_at = _home_at
	if wear >= 2:
		var x: float = _end + 0.35
		_fracture(Vector3(x, _floor(x, _front - 0.4) + 0.9, _front - 0.4), 1.7, 5)
		_fracture(Vector3(mid.x - 0.6, minf(_tower_top, 5.6), mid.y + 0.9), 1.5, 4)

# --- each hall's own -------------------------------------------------------------------------

func _piers() -> Array:
	## The outer arch's piers as the party sees them: [x of their middle, z of their front face],
	## the wall side's first; the room side's only where it stands.
	var out: Array = [[ARCH_X + ARCH_W + 0.475, ARCH_Z + ARCH_THICK * 0.5]]
	if _room_pier_stands():
		out.append([ARCH_X - ARCH_W - 0.475, ARCH_Z + ARCH_THICK * 0.5 + 0.1])
	return out

func _quarry() -> void:
	## The dig's: timbers raked against the tower's front to shore it, one snapped, a sole plate
	## under their feet; iron dogs across the crack in the outer arch's pier, and squared blocks
	## with their lifting slots lying by it.
	var timber: Color = _wood.lightened(0.14)
	var mid: Vector2 = _tower_mid()
	var z1: float = _tower_front
	for i in range(2):
		var x: float = mid.x + 0.45 + 0.9 * float(i)
		var foot := Vector3(x + 0.1, _floor(x + 0.1, z1 + 2.1) - 0.1, z1 + 2.1)
		var head := Vector3(x, 2.6 + 0.6 * float(i), z1 - 0.05 - 0.4 * float(i))
		if i == variant % 2 and (variant == 1 or wear >= 1):
			## Snapped: its foot stands, its top lies on the heap.
			_rod(foot, foot.lerp(head, 0.35), 0.26, timber.darkened(0.06))
			var down := Vector3(x + 0.7, _floor(x + 0.7, z1 + 1.3) + 0.12, z1 + 1.3)
			_rod(down, down + Vector3(-0.4, 0.06, 1.9), 0.24, timber.darkened(0.1))
		else:
			_rod(foot, head, 0.26, timber)
	_rod(Vector3(mid.x + 0.2, _floor(mid.x + 0.2, z1 + 2.2) + 0.08, z1 + 2.2), Vector3(mid.x + 1.9, _floor(mid.x + 1.9, z1 + 2.2) + 0.08, z1 + 2.2), 0.22, timber.darkened(0.12))
	var piers: Array = _piers()
	var pier: Array = piers[piers.size() - 1]
	for y in [0.9, 1.5]:
		_box(Vector3(float(pier[0]) + (0.3 if piers.size() > 1 else -0.3), float(y), float(pier[1]) + 0.03), Vector3(0.12, 0.5, 0.06), _old_iron.lightened(0.15), Basis(Vector3.BACK, 0.2))
	for k in range(2):
		var x: float = float(pier[0]) + (-0.4 if piers.size() > 1 else 0.5) - 0.9 * float(k) * (1.0 if piers.size() > 1 else -1.0)
		var z: float = float(pier[1]) + 0.7 + 0.5 * float(k)
		if _in_shaft(Vector2(x, z), 0.6) or not _clear_of_trails(Vector2(x, z), 1.6):
			continue
		var turn := Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5))
		var at := Vector3(x, _floor(x, z) + 0.3, z)
		_box(at, Vector3(0.95, 0.65, 0.7), _rough.lightened(0.14), turn, 0.02)
		_box(at + turn * Vector3(0.0, 0.33, 0.0), Vector3(0.12, 0.03, 0.3), _dark, turn)

func _seeps() -> void:
	## The waterworks': the walk's gutter still spilling off the outer arch's haunch and down its
	## pier to the floor, the stone under it stained, and a spout from the tower's front.
	var stain: Color = _dark.lerp(Color("2a5a4c"), 0.5)
	var x: float = ARCH_X + ARCH_W + 0.65
	var top: float = [6.3, 5.3, 6.0][variant] - 0.3 * float(wear) - 0.15
	var face: float = ARCH_Z + ARCH_THICK * 0.5
	var floor_here: float = _floor(x, face + 0.9)
	_box(Vector3(x, top, face + 0.25), Vector3(0.36, 0.26, 0.7), _pale)
	_box(Vector3(x, top + 0.14, face + 0.28), Vector3(0.18, 0.04, 0.68), _dark)
	_box(Vector3(x, (top + floor_here) * 0.5, face + 0.012), Vector3(0.55, top - floor_here, 0.024), stain)
	_ribbon([Vector3(x, top + 0.08, face + 0.6), Vector3(x, top - 0.15, face + 0.82), Vector3(x, (top + floor_here) * 0.5, face + 0.95), Vector3(x, floor_here + 0.05, face + 1.0), Vector3(x + 0.3, floor_here + 0.03, face + 1.7)], 0.26, Vector3.RIGHT)
	var y: float = minf(COURSE + 1.0, _tower_top - 0.4)
	var front: Transform3D = _facet(5)
	var foot: Vector3 = front * Vector3(0.45, 0.0, 1.15)
	var low: float = _floor(foot.x, foot.z)
	_lay(front)
	_box(Vector3(0.45, y, 0.35), Vector3(0.4, 0.3, 0.8), _pale)
	_box(Vector3(0.45, y + 0.16, 0.4), Vector3(0.2, 0.04, 0.78), _dark)
	_box(Vector3(0.45, (y + low) * 0.5, 0.015), Vector3(0.55, y - low, 0.03), stain)
	_ribbon([Vector3(0.45, y + 0.1, 0.76), Vector3(0.45, y - 0.1, 0.98), Vector3(0.45, (y + low) * 0.5, 1.12), Vector3(0.45, low + 0.05, 1.18), Vector3(0.2, low + 0.03, 1.9)], 0.26, Vector3.RIGHT)
	_up()

func _glass() -> void:
	## The glass halls': a tall light in the tower's front over its door (low in its side when its
	## top has gone), a pane of it left whole and the rest gone to jags, and its glass on the heap
	## and at the arch's feet.
	var low: float = COURSE + 0.35 if variant != 1 else 1.9
	var high: float = low + 1.6
	var half: float = 0.4
	_lay(_facet(5 if variant != 1 else 6))
	_box(Vector3(0.0, (low + high) * 0.5, 0.04), Vector3(half * 2.0 + 0.36, high - low + 0.4, 0.08), _pale.darkened(0.03))
	_box(Vector3(0.0, (low + high) * 0.5, 0.085), Vector3(half * 2.0, high - low, 0.03), _dark)
	_rod(Vector3(- half, low + 0.8, 0.1), Vector3(half, low + 0.8, 0.1), 0.05, _iron)
	_glowing()
	var f: float = 0.11
	_pane(Vector3(- half, low + 0.05, f), Vector3(half, low + 0.05, f), Vector3(half, low + 0.75, f), Vector3(- half, low + 0.75, f))
	_pane(Vector3(- half, low + 0.85, f), Vector3(-0.05, low + 0.85, f), Vector3(- half + 0.1, low + 1.5, f), Vector3(- half, low + 0.85, f))
	_pane(Vector3(half, high - 0.05, f), Vector3(half, high - 0.6, f), Vector3(0.12, high - 0.05, f), Vector3(half, high - 0.05, f))
	_up()
	var mid: Vector2 = _tower_mid()
	for i in range(5):
		var sx: float = mid.x - 1.4 + _rng.randf_range(-0.8, 0.8)
		var sz: float = _tower_front + _rng.randf_range(0.2, 1.4)
		_shard(Vector3(sx, _floor(sx, sz) + 0.04, sz), _rng.randf_range(0.14, 0.26))
	for pier in _piers():
		for i in range(3):
			var sx: float = float(pier[0]) + _rng.randf_range(-0.7, 0.7)
			var sz: float = float(pier[1]) + _rng.randf_range(0.2, 1.0)
			if not _in_shaft(Vector2(sx, sz), 0.4):
				_shard(Vector3(sx, _floor(sx, sz) + 0.04, sz), _rng.randf_range(0.12, 0.22))
	_tool = _solid

func _warrens() -> void:
	## The gardens': growth hanging from the outer arch's ring either side of the cage and down
	## the inner face, sprays on the haunch and the piers, moss on the imposts, and pale caps
	## glowing at the feet of it all.
	var leaf: Color = _leaf_tone()
	var out := Vector3.BACK
	var front: float = ARCH_Z + ARCH_THICK * 0.5 + 0.05
	var ways: Array = [22.0, 40.0] + ([150.0, 162.0] if _room_pier_stands() and variant != 1 else [])
	for deg in ways:
		var a: float = deg_to_rad(float(deg))
		var top := Vector3(ARCH_X + cos(a) * (ARCH_W + RING * 0.5), ARCH_SPRING + sin(a) * (ARCH_W + RING * 0.5), front)
		## (Short on the room side: the camera walks under it into the cage at the end of a run.)
		_vine(top, _rng.randf_range(1.3, 2.3) if float(deg) < 90.0 else _rng.randf_range(0.6, 0.9), out, leaf)
	var haunch_top: float = [6.3, 5.3, 6.0][variant] - 0.3 * float(wear)
	_fan(Vector3(ARCH_X + ARCH_W + 0.5, haunch_top, ARCH_Z), Vector3(0.2, 1.0, 0.3), 1.1, 7, leaf.lightened(0.05))
	for pier in _piers():
		_lump(Vector3(float(pier[0]), ARCH_SPRING + 0.25, ARCH_Z + 0.1), 0.45, leaf.darkened(0.1), Vector3(1.4, 0.45, 1.0), 0.25)
	for x in [TOWER_IN - 0.4, GATE_X - 1.9]:
		if _stands(Vector2(float(x), WALK - 0.3)):
			_vine(Vector3(float(x), WALK - 0.05, _front + 0.22), _rng.randf_range(2.0, 3.2), out, leaf)
	var mid: Vector2 = _tower_mid()
	_fan(Vector3(mid.x - 0.9, minf(_tower_top, 6.2), mid.y + 0.9), Vector3(-0.3, 1.0, 0.5), 1.1, 7, leaf.lightened(0.06))
	_lay(_facet(4))
	_vine(Vector3(0.2, minf(_tower_top - 0.2, COURSE + 1.6), 0.05), 2.4, out, leaf)
	_up()
	_glowing()
	var cap: Color = Color(biome.get("accent", Color("d4f04a")))
	var spots: Array = []
	for pier in _piers():
		spots.append(Vector2(float(pier[0]), float(pier[1]) + 0.5))
	spots.append(Vector2(mid.x - 1.4, _tower_front + 0.6))
	for spot in spots:
		for i in range(2):
			var x: float = (spot as Vector2).x + _rng.randf_range(-0.5, 0.5)
			var z: float = (spot as Vector2).y + _rng.randf_range(-0.2, 0.4)
			if _in_shaft(Vector2(x, z), 0.3):
				continue
			var s: float = _rng.randf_range(0.12, 0.22)
			var foot := Vector3(x, _floor(x, z), z)
			_prism(foot, 5, 0.035, 0.03, s * 1.6, cap.darkened(0.2))
			_prism(foot + Vector3(0.0, s * 1.6, 0.0), 6, s, s * 0.2, s * 0.6, cap, Basis.IDENTITY, 0.0, true, true)
	_tool = _solid

func _furnace() -> void:
	## The forges': the piers blackened at their feet like the gate's face and the tower, a seam
	## burning up the wall pier, and embers among what fell.
	for pier in _piers():
		var x: float = float(pier[0])
		var z: float = float(pier[1])
		var foot: float = _floor(x, z) - 0.2
		_box(Vector3(x, (foot + 1.8) * 0.5, z + 0.012), Vector3(0.97, 1.8 - foot, 0.024), _soot())
	_glowing()
	var pier: Array = _piers()[0]
	var px: float = float(pier[0])
	var pz: float = float(pier[1]) + 0.03
	var points: Array = [Vector3(px + 0.2, 0.4, pz), Vector3(px - 0.05, 1.0, pz), Vector3(px + 0.15, 1.6, pz), Vector3(px - 0.1, 2.2, pz)]
	for i in range(points.size() - 1):
		_rod(points[i], points[i + 1], 0.07, Color("ff6a1a"))
	_lay(_facet(5))
	_rod(Vector3(0.4, 0.8, 0.03), Vector3(0.2, 1.7, 0.03), 0.07, Color("ff6a1a"))
	_rod(Vector3(0.2, 1.7, 0.03), Vector3(0.45, 2.5, 0.03), 0.07, Color("ff6a1a"))
	_up()
	var mid: Vector2 = _tower_mid()
	var spots: Array = [Vector2(mid.x - 1.0, _tower_front + 0.8)]
	for each in _piers():
		spots.append(Vector2(float(each[0]), float(each[1]) + 0.6))
	for spot in spots:
		for i in range(3):
			var x: float = (spot as Vector2).x + _rng.randf_range(-0.8, 0.8)
			var z: float = (spot as Vector2).y + _rng.randf_range(-0.2, 0.5)
			if _in_shaft(Vector2(x, z), 0.3) or not _clear_of_trails(Vector2(x, z), 1.6):
				continue
			_lump(Vector3(x, _floor(x, z) + 0.06, z), _rng.randf_range(0.08, 0.14), Color("ff7a2a"), Vector3(1.2, 0.6, 1.0), 0.25)
	_tool = _solid

func _hollow() -> void:
	## The vault's: gilt along the tower's string course, lengths of it prised off, coin among
	## what fell, and the hall's crystal out of a crack (the keystones and the portcullis's spikes
	## are gilt as they are cut).
	for i in [3, 4, 5, 6]:
		_lay(_facet(int(i), TOWER_R * 1.07 * FLAT + 0.02))
		if (int(i) + variant) % 3 == 1:
			_box(Vector3(0.0, COURSE + 0.11, 0.0), Vector3(1.4, 0.12, 0.03), _dark.lightened(0.1))
		else:
			_gold()
			_box(Vector3(0.0, COURSE + 0.11, 0.01), Vector3(1.45, 0.14, 0.04), GOLD if int(i) % 2 == 0 else GOLD_DEEP)
			_tool = _solid
		_up()
	_gold()
	for pier in _piers():
		## The imposts' gilt band, a length of it prised off.
		_box(Vector3(float(pier[0]) - 0.22, ARCH_SPRING + 0.1, float(pier[1]) + 0.1), Vector3(0.55, 0.12, 0.04), GOLD)
	var mid: Vector2 = _tower_mid()
	var spots: Array = [Vector2(mid.x - 0.8, _tower_front + 0.9)]
	for pier in _piers():
		spots.append(Vector2(float(pier[0]), float(pier[1]) + 0.7))
	for spot in spots:
		for i in range(4):
			var x: float = (spot as Vector2).x + _rng.randf_range(-0.9, 0.9)
			var z: float = (spot as Vector2).y + _rng.randf_range(-0.3, 0.6)
			if _in_shaft(Vector2(x, z), 0.3):
				continue
			var tip := Basis(Vector3.RIGHT, _rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, _rng.randf_range(-0.5, 0.5))
			_prism(Vector3(x, _floor(x, z) + 0.03, z), 6, 0.17, 0.17, 0.06, GOLD if i % 3 != 0 else GOLD_DEEP, tip, _rng.randf() * TAU)
	_tool = _solid
	## The hall's own crystal, out of the crack in the tower's side.
	var violet := Color("8a4ad8")
	_lay(_facet(6))
	for i in range(3):
		var lean := Basis(Vector3.BACK, _rng.randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, _rng.randf_range(0.5, 1.0))
		_spike(Vector3(_rng.randf_range(-0.3, 0.3), 1.5 + 0.35 * float(i), 0.0), 0.16, _rng.randf_range(0.6, 1.0), violet, lean, violet.lightened(0.3))
	_up()

func _rift() -> void:
	## The Rift's: what still glows of the hall it was torn from, in the breaks, each moving with
	## the part it grows from.
	_glowing()
	var mid: Vector2 = _tower_mid()
	var breaks: Array = [["tower", Vector3(mid.x - 1.2, minf(_tower_top, 6.0), mid.y + 0.6)], ["face", Vector3(_end + 0.3, 2.0, _front)], ["walk", Vector3(GATE_X + 0.4, WALK, _front - 0.3)]]
	for entry in breaks:
		_move(str(entry[0]))
		for k in range(2):
			var lean := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(0.2, 0.8))
			_spike(entry[1] as Vector3, 0.09, _rng.randf_range(0.5, 0.9), _accent, lean)
	_at = _home_at
	_tool = _solid

func _rift_drifts() -> void:
	## In the Rift the gatehouse has come apart: the face tilted back and lifted, the arch's
	## stones drifting up off it (the crown's most), the tower leaning away from the shaft and
	## clear of its heap, the walk hung over the face, the portcullis canted in its slot. Each
	## moves away from the cage, never toward it.
	_drifts = {}
	if mine != "RIFT":
		return
	var lift: float = 1.0 + 0.25 * float(wear)
	var face_pivot := Vector3(0.0, 0.0, _front - THICK * 0.5)
	_drifts["face"] = _about(face_pivot, Basis(Vector3.RIGHT, -0.07) * Basis(Vector3.BACK, [0.04, -0.05, 0.03][variant]), Vector3(0.0, 0.35, -0.25))
	for k in range(STONES):
		var a: float = PI * (float(k) + 0.5) / float(STONES)
		var near_crown: float = 1.0 - absf(float(k) - 3.0) / 3.0
		var at := Vector3(GATE_X + cos(a) * (WIDE + RING * 0.5), SPRING + sin(a) * (WIDE + RING * 0.5), _front)
		var twist := Basis(Vector3(0.3, 0.5, 1.0).normalized(), 0.22 * (float(k) - 3.0) * (1.0 if variant != 1 else -1.0))
		_drifts["stone%d" % k] = (_drifts["face"] as Transform3D) * _about(at, twist, Vector3(cos(a) * 0.35 * lift, (0.25 + 0.9 * near_crown) * lift, -0.3 * near_crown))
	for k in range(ARCH_STONES):
		var a: float = PI * (float(k) + 0.5) / float(ARCH_STONES)
		var near_crown: float = 1.0 - absf(float(k) - 4.0) / 4.0
		var at := Vector3(ARCH_X + cos(a) * (ARCH_W + RING * 0.5), ARCH_SPRING + sin(a) * (ARCH_W + RING * 0.5), ARCH_Z)
		var twist := Basis(Vector3(0.2, 0.6, 1.0).normalized(), 0.18 * (float(k) - 4.0) * (1.0 if variant != 2 else -1.0))
		## (Up and back off the cage: never toward it.)
		_drifts["ostone%d" % k] = _about(at, twist, Vector3(cos(a) * 0.3 * lift, (0.2 + 0.8 * near_crown) * lift, 0.25 + 0.2 * near_crown))
	_drifts["opier"] = _about(Vector3(ARCH_X + ARCH_W, 0.0, ARCH_Z), Basis(Vector3.RIGHT, 0.05), Vector3(0.0, 0.3, 0.1))
	_drifts["ogate"] = _about(Vector3(ARCH_X, ARCH_SPRING + ARCH_W, ARCH_Z), Basis(Vector3.RIGHT, 0.14) * Basis(Vector3.BACK, -0.06), Vector3(0.0, 0.7 * lift, 0.3))
	var mid: Vector2 = _tower_mid()
	_drifts["tower"] = _about(Vector3(mid.x + TOWER_R, _floor(mid.x + TOWER_R, mid.y) - 0.5, mid.y), Basis(Vector3.BACK, -0.11) * Basis(Vector3.RIGHT, -0.05), Vector3(0.25, 0.55, -0.1))
	_drifts["walk"] = _about(Vector3(GATE_X, WALK, _front), Basis(Vector3.BACK, 0.12) * Basis(Vector3.RIGHT, -0.1), Vector3(0.1, 1.1 * lift, -0.45))
	_drifts["gate"] = (_drifts["face"] as Transform3D) * _about(Vector3(GATE_X, SPRING + WIDE, _front - 0.5), Basis(Vector3.RIGHT, -0.16) * Basis(Vector3.BACK, 0.08), Vector3(0.0, 0.3, -0.2))

# --- growth (the Warrens) ----------------------------------------------------------------------

func _leaf_tone() -> Color:
	## The room's own moss, deep and full (warrens.gd `_leaf`).
	var moss: Color = biome.get("moss", Color("4a8a3a"))
	var green: bool = absf(moss.h - 0.3) < 0.15
	return Color.from_hsv(moss.h, minf(1.0, moss.s * (1.35 if green else 1.15) + 0.1), moss.v * (0.48 if green else 0.72))

func _blade(a: Vector3, b: Vector3, c: Vector3, tone: Color) -> void:
	## A flat of growth seen from both sides.
	var pa: Vector3 = _at * a
	var pb: Vector3 = _at * b
	var pc: Vector3 = _at * c
	var front: Vector3 = (pb - pa).cross(pc - pa)
	if front.length_squared() < 1e-10:
		return
	Lowpoly.tri(_tool, pa, pb, pc, tone, front)
	Lowpoly.tri(_tool, pa, pb, pc, tone.darkened(0.14), - front)

func _fan(at: Vector3, up: Vector3, long: float, count: int, tone: Color) -> void:
	## A spray of flat pointed leaves out of one point, about `up`, their tips bent down.
	var axis: Vector3 = up.normalized()
	var side: Vector3 = axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var spin: float = _rng.randf() * TAU
	for i in range(count):
		var turn: float = spin + TAU * float(i) / float(count) + _rng.randf_range(-0.35, 0.35)
		var tilt: float = 0.9 * _rng.randf_range(0.45, 1.0)
		var dir: Vector3 = (axis * cos(tilt) + side.rotated(axis, turn) * sin(tilt)).normalized()
		var flat: Vector3 = dir.cross(axis)
		flat = flat.normalized() if flat.length_squared() > 0.01 else side
		var l: float = long * _rng.randf_range(0.7, 1.15)
		var tip: Vector3 = at + dir * l + Vector3.DOWN * l * 0.3
		var waist: Vector3 = at + dir * l * 0.45 + Vector3.DOWN * l * 0.09
		var tone_i: Color = Lowpoly.shade(tone, _rng, 0.1)
		_blade(at, waist + flat * l * 0.2, tip, tone_i)
		_blade(at, tip, waist - flat * l * 0.2, tone_i.darkened(0.07))

func _vine(top: Vector3, long: float, out: Vector3, tone: Color) -> void:
	## Growth hanging from `top` down a face (`out` is the way the face looks), narrowing as it
	## falls, a leaf off it here and there.
	var across: Vector3 = out.normalized().cross(Vector3.UP).normalized()
	var steps: int = clampi(int(long / 0.5), 2, 6)
	var wide: float = 0.3
	var p: Vector3 = top + out * 0.05
	for i in range(steps):
		var q: Vector3 = top + Vector3(0.0, - long * float(i + 1) / float(steps), 0.0) + across * _rng.randf_range(-0.14, 0.14) + out * 0.05
		var next_wide: float = wide * _rng.randf_range(0.65, 0.95)
		var tone_i: Color = Lowpoly.shade(tone, _rng, 0.06)
		_blade(p - across * wide * 0.5, p + across * wide * 0.5, q + across * next_wide * 0.5, tone_i)
		_blade(p - across * wide * 0.5, q + across * next_wide * 0.5, q - across * next_wide * 0.5, tone_i)
		if _rng.randf() < 0.6:
			var way: float = 1.0 if _rng.randf() < 0.5 else -1.0
			var stem: Vector3 = p.lerp(q, 0.5) + across * wide * 0.4 * way
			_blade(stem, stem + across * way * 0.32 + out * 0.08 + Vector3(0.0, -0.08, 0.0), stem + Vector3(0.0, -0.3, 0.0) + out * 0.04, tone_i.lightened(0.08))
		p = q
		wide = next_wide

# --- taking up what stood there --------------------------------------------------------------

func _box_spot(from: Vector2, to: Vector2) -> Dictionary:
	## A box of its own floor, from one corner to the other, as ruins.gd's footprints are kept.
	var mid: Vector2 = _room_xz((from + to) * 0.5)
	return {"x": mid.x, "z": mid.y, "yaw": TURN, "half": ((to - from) * 0.5).abs()}

func _clear_the_air() -> void:
	## A piece of the hall's ruins hung in the air (the Rift's) is placed without asking where the
	## lift hall stands (rift.gd `_fit_air`). One hanging where the outer arch's room half would
	## stand has it: that half has fallen. One hanging into the shaft or the tower is taken down.
	var shaft: Dictionary = _box_spot(Vector2(- SHAFT, - SHAFT), Vector2(SHAFT, SHAFT))
	var mid: Vector2 = _tower_mid()
	var tower: Dictionary = _box_spot(mid - Vector2(TOWER_R, TOWER_R), mid + Vector2(TOWER_R, TOWER_R))
	var arch: Dictionary = _box_spot(Vector2(ARCH_X - ARCH_W - 1.1, ARCH_Z - 0.7), Vector2(ARCH_X - 0.6, ARCH_Z + 0.7))
	for spot in room.get_meta("ruins_spots", []):
		if not bool(spot.get("hung", false)):
			continue
		if _meets(spot, shaft) or _meets(spot, tower):
			for child in room.get_children():
				if str(child.get_meta("ruin", "")) == str(spot.get("name", "")) and child is Node3D:
					(child as Node3D).visible = false
		elif _meets(spot, arch):
			_air_on_arch = true

static func _meets(a: Dictionary, b: Dictionary) -> bool:
	return _overlaps(float(a.x), float(a.z), float(a.yaw), a.half, b) or _overlaps(float(b.x), float(b.z), float(b.yaw), b.half, a)

func _holds_gate(p: Vector3, reach: float) -> bool:
	## Whether a point (in its own space) is in the shaft, in the gate's face or the tower, or low
	## on the heap before the tower where what fell lies.
	if _in_shaft(Vector2(p.x, p.z), reach) and p.y < 12.0:
		return true
	if p.x > _end - reach and p.x < TOWER_IN + 0.5 and p.z > _front - THICK - reach and p.z < _front + 0.3 + reach and p.y < 8.0:
		return true
	if p.z > ARCH_Z - ARCH_THICK * 0.5 - 0.3 - reach and p.z < ARCH_Z + ARCH_THICK * 0.5 + 0.3 + reach and p.y < 7.0:
		if (p.x > ARCH_X - ARCH_W - 1.0 - reach and p.x < ARCH_X - ARCH_W + reach) or (p.x > ARCH_X + ARCH_W - reach and p.x < ARCH_X + ARCH_W + 1.0 + reach):
			return true
	var mid: Vector2 = _tower_mid()
	var off := Vector2(p.x, p.z) - mid
	if off.length() < TOWER_R * 1.15 + reach and p.y < 10.0:
		return true
	return absf(off.x) < TOWER_R * 1.2 and p.z > _tower_front and p.z < _tower_front + 2.6 and p.y < 2.5

func _take_up_gate() -> void:
	## What of the room's own stands where it stands is taken up: scatter in the gate, the tower
	## or before it (not the Quarry's pit props: they cross before it), anything standing in the
	## shaft (the Rift's arch stood a column in the cage), and a rock adrift there is hidden.
	var inverse: Transform3D = _home_at.affine_inverse()
	for child in room.get_children():
		if child.has_meta("gatehouse") or child.has_meta("ruin"):
			continue
		if child is MultiMeshInstance3D:
			var multi: MultiMesh = (child as MultiMeshInstance3D).multimesh
			if multi == null or multi.mesh == null:
				continue
			var box: AABB = multi.mesh.get_aabb()
			if maxf(box.size.x, maxf(box.size.y, box.size.z)) > 3.0:
				continue
			var kept: Array = []
			for i in range(multi.instance_count):
				var placed: Transform3D = multi.get_instance_transform(i)
				if not _holds_gate(inverse * placed.origin, 0.3):
					kept.append(placed)
			if kept.size() < multi.instance_count:
				multi.instance_count = kept.size()
				for i in range(kept.size()):
					multi.set_instance_transform(i, kept[i])
		elif child is MeshInstance3D and (child as MeshInstance3D).mesh is ArrayMesh:
			var node := child as MeshInstance3D
			if node.position.length_squared() > 0.01 and _holds_gate(inverse * node.position, 0.3):
				node.queue_free()
		elif child is MeshInstance3D and ((child as MeshInstance3D).mesh is QuadMesh or (child as MeshInstance3D).mesh is PlaneMesh):
			## A lavafall coming down through it, or lava pooled under it (the Furnace's props ask
			## only the hall's ruins where to stand): gone, and its lamp with it, as chamber.gd
			## `_clear_interface` takes a prop out.
			var sheet := child as MeshInstance3D
			var lava: bool = sheet.material_override is ShaderMaterial and (sheet.material_override as ShaderMaterial).shader != null \
				and (sheet.material_override as ShaderMaterial).shader in [room.get("_lava_shader"), room.get("_lavafall_shader")]
			var foot: Vector3 = inverse * Vector3(sheet.position.x, _home_at.origin.y, sheet.position.z)
			if lava and _holds_gate(foot, 0.8):
				sheet.queue_free()
				for f in (room.flares as Array).duplicate():
					var lamp: Node3D = f.node
					if is_instance_valid(lamp) and lamp.position.distance_to(sheet.position) < 5.0 and _holds_gate(inverse * Vector3(lamp.position.x, _home_at.origin.y, lamp.position.z), 2.0):
						room.flares.erase(f)
						room._optional_lights.erase(lamp)
						room._flickers = (room._flickers as Array).filter(func(entry: Dictionary) -> bool: return entry.light != lamp)
						lamp.queue_free()
	for entry in (room.get("_floaters") if room.get("_floaters") is Array else []):
		var rock: Variant = entry.get("node")
		if rock == null or not is_instance_valid(rock):
			continue
		var at: Vector3 = inverse * (rock as Node3D).position
		if _holds_gate(at, 1.2) or (at.x > _end - 1.0 and at.x < TOWER_IN + 0.5 and at.z > _front - THICK - 1.0 and at.z < _front + 1.0):
			(rock as Node3D).visible = false
