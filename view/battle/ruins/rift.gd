extends "res://view/battle/ruins.gd"
## The Rift: broken pieces of the halls above, tilted or hanging at wrong angles. Its set pieces,
## cut with the kit ruins.gd holds. A piece is cut in its own space: x along it with +x toward
## the vault's wall and -x toward the middle of the room, y up from its base, z toward the party.
##
## Each piece is a length of one of the six halls, torn loose and caught down here: broken on
## every side, the Fracture grown through it, its stone still a little the color of the hall it
## came from. A room shows a piece one of three ways (`_pose_of`): sunk in the heap at a hard
## tilt, hung in the air touching nothing, or adrift, its lengths coming apart along a line.
## The sunk and the adrift are found a place on the open floor behind the creatures' arc, one
## each side of the room (`_seek_sunk`), or the base's own against the wall; the hung one in the
## air over the back of the room (`_seek_air`), which the base does not give. What a hall left
## reads by what still glows in it, in that hall's accent: the Rift's lamp and its phantom lines
## (looks.gd "poster_void") take the color out of the stone.

const Biomes = preload("res://view/battle/biomes.gd")

## The biome each hall's lamp is read from (biomes.gd POSTER).
const HALLS: Dictionary = {"QUARRY": "galleries", "SEEPS": "seeps", "GLASS_VEINS": "crystal", "WARRENS": "fungal", "FURNACE": "magma", "GEODE": "geode"}
const SUNK := 0
const HUNG := 1
const ADRIFT := 2

## `size` is a piece as it stood at home (x across its middle, y up from its foot, z across its
## middle). `hung` holds the three ways it hangs, one a variant: how far it is rolled (about z),
## pitched (about x) and swung (about y). `lift` is the most of its floor size it hangs at,
## `slack` how much longer it is hung, its lengths apart, and `hangs`: false for a piece that
## does not read in the air (it is never hung).
const SET: Dictionary = {
	"stair": {"half": Vector2(3.4, 1.5), "tall": 5.8, "big": 1.15, "bury": 0.75, "shadow": true, "where": "wall", "only": "warden", "lift": 0.8,
		"size": Vector3(6.4, 5.4, 2.6), "hung": [Vector3(2.8, 0.3, 0.2), Vector3(0.5, -0.4, 0.3), Vector3(-0.4, 0.5, -0.3)]},
	"panes": {"half": Vector2(2.9, 1.3), "tall": 5.0, "big": 1.15, "bury": 0.75, "shadow": true, "where": "wall", "lift": 0.85,
		"size": Vector3(5.0, 5.3, 0.9), "hung": [Vector3(2.95, 0.2, 0.25), Vector3(0.3, 0.25, -0.3), Vector3(-1.3, -0.2, 0.25)]},
	"span": {"half": Vector2(2.9, 1.3), "tall": 5.0, "big": 1.15, "bury": 0.75, "shadow": true, "where": "wall", "lift": 0.85,
		"size": Vector3(5.8, 4.3, 1.6), "hung": [Vector3(2.9, 0.25, 0.2), Vector3(-0.3, -0.25, -0.3), Vector3(0.25, 0.3, 0.35)]},
	"hearth": {"half": Vector2(2.9, 1.3), "tall": 5.0, "big": 1.15, "bury": 0.75, "shadow": true, "where": "wall", "lift": 0.85,
		"size": Vector3(4.4, 5.3, 2.0), "hung": [Vector3(2.85, 0.3, 0.2), Vector3(-0.35, 0.25, 0.3), Vector3(1.35, -0.3, -0.35)]},
	"arbor": {"half": Vector2(2.9, 1.3), "tall": 5.0, "big": 1.15, "bury": 0.75, "shadow": true, "where": "wall", "lift": 0.85, "hangs": false,
		"size": Vector3(4.8, 5.4, 1.8), "hung": [Vector3(2.85, 0.3, 0.25), Vector3(0.6, 0.2, 0.2), Vector3(-0.5, -0.3, -0.3)]},
	"drums": {"half": Vector2(2.9, 1.3), "tall": 5.0, "big": 1.15, "bury": 0.75, "shadow": true, "where": "wall", "lift": 0.85, "slack": 0.9,
		"size": Vector3(2.0, 6.2, 2.0), "hung": [Vector3(1.35, 0.25, 0.3), Vector3(-1.2, -0.3, -0.2), Vector3(1.8, 0.45, 0.1)]},
	"pillar": {"half": Vector2(2.9, 1.3), "tall": 5.0, "big": 1.15, "bury": 0.75, "shadow": true, "where": "wall", "lift": 0.85, "slack": 0.6,
		"size": Vector3(2.4, 6.7, 2.4), "hung": [Vector3(1.75, 0.3, 0.2), Vector3(-1.4, 0.25, -0.3), Vector3(1.4, -0.4, 0.3)]},
}
## A hung piece keeps this high over the floor (over the mouths, seen from the fight's camera)
## and this far under the vault: it is as large as the air between them lets it be.
const AIR_LOW := 3.9
const AIR_ROOF := 0.5

## Where the piece being cut was stood by the placing (`_at` is turned from it, a length at a time).
var _stand := Transform3D.IDENTITY
## How the room shows it, how the whole of it is turned, and where its middle goes.
var _pose: int = SUNK
var _turn := Basis.IDENTITY
var _mid := Vector3.ZERO
var _to := Vector3.ZERO
## How far a hung piece's lengths come apart, of how far an adrift one's do.
var _slack: float = 0.0
var _accent := Color("a07aff")
var _fire: float = 1.0
## The vault's height, as `_ceiling` has read it, and what the room stands, as the air has.
var _roofs: Dictionary = {}
var _solids: Array = []
## How many floor places the piece being placed has been tried in (a step is under 3 ms), and
## the air already looked through for nothing.
var _fits: int = 0
var _airless: Dictionary = {}

func _pieces() -> Dictionary:
	return SET

# --- the hall a piece came from ------------------------------------------------------------------

func _home(hall: String, share: float = 0.8) -> void:
	## The piece's stone keeps a trace of the hall it was torn from: pale dressed stone, a
	## little the color of that hall's lamp, lighter than the Rift's own rock so it reads as
	## worked stone against it. The Rift's blue lamp takes most of the color back (a stone
	## saturated with it came out as dark as the rock); what tells the hall is what still
	## glows in it, in that hall's own accent.
	_palette()
	var look: Dictionary = Biomes.POSTER.get(str(HALLS.get(hall, "")), {})
	var lit := Color(str(look.get("lit", "ffffff")))
	_stone = _stone.lerp(Color.from_hsv(lit.h, 0.5, 1.0), share)
	_pale = _stone.lightened(0.16)
	_shade = _stone.darkened(0.2)

func _glow_tone() -> Color:
	return _accent

func _glow_energy() -> float:
	return _fire

func _hang_flow(name: String, mesh: ArrayMesh) -> void:
	## What runs is the Seeps' own water, in the colors its pools have at home.
	super(name, mesh)
	var node := room.get_child(room.get_child_count() - 1) as MeshInstance3D
	if node == null or not (node.material_override is ShaderMaterial):
		return
	var look: Dictionary = Biomes.POSTER.get("seeps", {})
	(node.material_override as ShaderMaterial).set_shader_parameter("tint", Color(str(look.get("water_tint", "10303c"))).lightened(0.12))
	(node.material_override as ShaderMaterial).set_shader_parameter("glow", Color(str(look.get("water_glow", "2ad8c0"))).lightened(0.25))

# --- finding room: the heap is the base's, the air is found here ----------------------------------

func _pose_of(index: int, name: String) -> int:
	## Which way a room shows its pieces: one sunk, one hung, one adrift, in an order of the
	## room's own. A Warden's hall's great piece is never hung.
	## (Drawn, not the seed's remainder: the seed is a string's hash, and two rooms' hashes
	## differ by a multiple of 33, so by three it is the same for nearly every room.)
	var draw := RandomNumberGenerator.new()
	draw.seed = _seed + 52361
	var first: int = draw.randi_range(0, 2)
	if name == _great:
		return SUNK if first < 2 else ADRIFT
	## A piece that does not read in the air (the garden's walk, rooted in its beds) gives the
	## hanging to the room's next piece and takes its pose.
	var count: int = maxi(_picked.size(), index + 1)
	var hung: int = posmod(HUNG - first, 3)
	var swap: int = hung
	for step in [0, 1, 2]:
		var other: int = posmod(hung + step, 3)
		var piece: String = name if other == index else (str(_picked[other]) if other < _picked.size() else "")
		if other < count and piece != _great and bool(SET.get(piece, {}).get("hangs", true)):
			swap = other
			break
	var pose: int = posmod(first + index, 3)
	if index == swap:
		return HUNG
	if index == hung:
		return posmod(first + swap, 3)
	return pose

func _seek_wall(spec: Dictionary, index: int, name: String) -> Dictionary:
	## The hung piece is found a place in the air, the others one on the open floor behind the
	## arc, on the emptier side of the room, where they are seen. A floor piece that has no place
	## on that side hangs sooner than crowd the other (two hang in a room at most), then tries the
	## other side; then the base's own place against the wall; and any takes another's kind of
	## place sooner than not be stood. A Warden's hall's great piece is the base's, and its other
	## pieces stand in the base's aisles behind the pillars or hang (the open floor behind the arc
	## is the pillars' there).
	var pose: int = _pose_of(index, name)
	var spot: Dictionary = {}
	var pillared: bool = biome.get("props", []).has("pillars")
	_fits = 0
	if name != _great:
		if pose == HUNG:
			spot = _seek_air(spec, index)
		elif not pillared:
			var side: float = _side_for(index)
			spot = _seek_sunk(spec, index, pose, [side], [1.0, 0.85])
			var hanging: int = _placed.filter(func(placed: Dictionary) -> bool: return bool(placed.get("hung", false))).size()
			if spot.is_empty() and hanging < 2 and bool(spec.get("hangs", true)):
				spot = _seek_air(spec, index, side)
				if not spot.is_empty():
					pose = HUNG
			if spot.is_empty():
				spot = _seek_sunk(spec, index, pose, [- side])
			if spot.is_empty():
				spot = _seek_sunk(spec, index, pose, [side], [0.7])
	if spot.is_empty():
		spot = super(spec, index, name)
		## (The base's places beside the arena, by the camera, stand a piece's broken top in a
		## corner the interface covers, the piece posed past its footprint: not one of these.)
		if not spot.is_empty() and name != _great and (float(spot.z) > -6.0 or _cornered(_picture(spot))):
			spot = {}
		if not spot.is_empty():
			if pose == HUNG:
				pose = SUNK
		elif name != _great and pose != HUNG and bool(spec.get("hangs", true)):
			spot = _seek_air(spec, index, _side_for(index))
			pose = HUNG
		elif name != _great and pose == HUNG and not pillared:
			spot = _seek_sunk(spec, index, SUNK, [1.0, -1.0])
			pose = SUNK
	if not spot.is_empty():
		spot.pose = pose
	return spot

## Where a piece sunk in the floor is tried, by how far from the middle and how far down the
## room: behind the creatures' arc either side of the way up to the crossroads, then the far end,
## then (for a side the Rift's arch has taken) behind the arch and before it.
## How many floor places a piece is tried in, each time it is placed (every place on both sides
## at every size, once: a step is under 3 ms).
const SUNK_LOOKS := 44
const SUNKEN: Array = [Vector2(8.0, -10.4), Vector2(8.6, -11.6), Vector2(7.6, -9.4), Vector2(8.6, -16.4), Vector2(9.2, -17.6),
	Vector2(6.8, -14.6), Vector2(6.4, -17.8)]

func _seek_sunk(spec: Dictionary, index: int, pose: int, sides: Array, sizes: Array = [1.0, 0.85, 0.7]) -> Dictionary:
	## A place on the open floor on one of `sides`, at one of `sizes` (the base's `_fit` keeps it off the arena, the
	## sight lines, the trails and the view from the crossroads), turned to the party's lamp and a
	## little more, never filling a corner the fight's interface covers and never mostly behind
	## another piece from the fight's camera. It sinks about a third of its height in the floor
	## (`_start`), so it is measured against the vault by what stands out of it; adrift, its last
	## length rises a metre or so over that.
	var swing: float = _rng.randf_range(-0.3, 0.3)
	var stood: Dictionary = spec.duplicate()
	stood.tall = float(spec.tall) * 0.8
	var more: float = 1.2 if pose == ADRIFT else 0.0
	## (A room's third piece at the far end first, for the walk up to the ways on.)
	var order: Array = SUNKEN if index != 2 else [SUNKEN[3], SUNKEN[4], SUNKEN[6], SUNKEN[5], SUNKEN[0], SUNKEN[1], SUNKEN[2]]
	for scale in sizes:
		for way in sides:
			for anchor in order:
				if _fits >= SUNK_LOOKS:
					return {}
				_fits += 1
				var spot: Dictionary = _fit(stood, float(way), anchor, (anchor as Vector2).y < -13.0, atan2(- (anchor as Vector2).x * float(way), 14.0) + swing, float(spec.big) * float(scale))
				if spot.is_empty():
					continue
				var picture: Rect2 = _picture(spot, more)
				if _cornered(picture) or _placed.any(func(other: Dictionary) -> bool: return _behind(picture, other)):
					continue
				spot.where = "floor"
				return spot
	return {}

func _side_for(index: int) -> float:
	## Which side of the room a piece is tried on first: the side with less on it so far (what
	## hangs counts for half), and where both have as much, by its place in the room.
	var weight: float = 0.0
	for placed in _placed:
		weight += signf(float(placed.x)) * (0.5 if bool(placed.get("hung", false)) else 1.0)
	if absf(weight) > 0.25:
		return - signf(weight)
	return _first_side if index % 2 == 0 else - _first_side

func _picture(spot: Dictionary, more: float = 0.0) -> Rect2:
	## Where a piece standing here is in the fight's picture (fractions of the screen), `more`
	## metres taller than it says, for lengths that rise.
	var view := Transform3D(Basis.looking_at(room.FIGHT_LOOK - room.FIGHT_EYE, Vector3.UP), room.FIGHT_EYE).affine_inverse()
	var lens := Projection.create_perspective(room.FIGHT_FOV, 16.0 / 9.0, 0.05, 200.0)
	var c: float = cos(float(spot.yaw))
	var s: float = sin(float(spot.yaw))
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var half: Vector2 = spot.half
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var lx: float = corner.x * half.x
		var lz: float = corner.y * half.y
		for y in [float(spot.base), float(spot.base) + float(spot.tall) + more]:
			var seen: Vector3 = view * Vector3(float(spot.x) + lx * c + lz * s, y, float(spot.z) - lx * s + lz * c)
			if seen.z > -0.05:
				continue
			var clip: Vector4 = lens * Vector4(seen.x, seen.y, seen.z, 1.0)
			var uv := Vector2(clip.x / clip.w * 0.5 + 0.5, 0.5 - clip.y / clip.w * 0.5)
			lo = lo.min(uv)
			hi = hi.max(uv)
	return Rect2(lo, hi - lo)

func _cornered(picture: Rect2) -> bool:
	## Whether a piece would fill much of a corner the fight's interface covers: a fifth of what
	## shows of it on the screen, or more.
	var shown: Rect2 = picture.intersection(Rect2(0.0, 0.0, 1.0, 1.0))
	if shown.get_area() <= 0.0:
		return false
	for zone in [room.INTERFACE_ZONES[0], Rect2(0.66, 0.0, 0.34, float(biome.get("card_zone", 0.26)))]:
		if shown.intersection(zone).get_area() > 0.2 * shown.get_area():
			return true
	return false

func _behind(picture: Rect2, other: Dictionary) -> bool:
	## Whether a piece would be mostly hidden by one already placed nearer the fight's camera, or
	## would mostly hide it: two fifths of the smaller picture.
	if bool(other.get("hung", false)):
		return false
	var theirs: Rect2 = _picture(other)
	return picture.intersection(theirs).get_area() > 0.4 * minf(picture.get_area(), theirs.get_area())

## Where a piece may hang, by how far from the middle and how far down the room: over the back
## of the room between the interface's two corners, just past the crossroads, where the view
## from them leaves the most air. (How high is the vault's: `_seek_air`.)
const AIR: Array = [Vector2(1.6, -10.9), Vector2(3.4, -10.9), Vector2(0.4, -11.4), Vector2(2.6, -11.9), Vector2(4.4, -11.4), Vector2(2.9, -12.6)]
## A piece hung in the stead of a place on the floor hangs to one side, on `aside`, and leaves
## the middle to the room's own hung piece.
const AIR_ASIDE: Array = [Vector2(3.4, -10.9), Vector2(2.6, -11.9), Vector2(2.9, -12.6), Vector2(4.4, -11.4), Vector2(1.6, -10.9)]

func _air_at(at: Vector2, half: Vector2, yaw: float) -> Vector2:
	## The air a footprint has (half its width and depth, turned by `yaw`): the lowest a piece
	## hung over it may come and the highest, at its corners as `_fit_air` reads them.
	var c: float = cos(yaw)
	var s: float = sin(yaw)
	var air := Vector2(AIR_LOW, INF)
	for corner in CORNERS:
		var lx: float = corner.x * half.x
		var lz: float = corner.y * half.y
		var p := Vector2(at.x + lx * c + lz * s, at.y - lx * s + lz * c)
		air.x = maxf(air.x, _air_low(p.y))
		air.y = minf(air.y, _ceiling(p.x, p.y) - AIR_ROOF - 0.05)
	return air

func _air_low(z: float) -> float:
	## The lowest a hung piece may come at this depth of the room: over the mouths from the
	## fight's camera, and in the top tenth of the view from the crossroads or over it (half of it
	## farther off: chamber.gd `_blocks_crossroads`).
	var ahead: float = room.CROSSROADS_EYE.z - z
	var share: float = 0.8 if ahead < 6.0 else 0.5
	return maxf(AIR_LOW, room.CROSSROADS_EYE.y + share * 0.554 * ahead + 0.6)

static func _turned(turns: Vector3) -> Basis:
	## A roll about z, then a pitch about x, then a swing about y.
	return Basis(Vector3.UP, turns.z) * Basis(Vector3.RIGHT, turns.y) * Basis(Vector3.BACK, turns.x)

func _seek_air(spec: Dictionary, index: int, aside: float = 0.0) -> Dictionary:
	## A place in the air for a piece that hangs: each of the places above, either side, as
	## large as the air under the vault there lets it hang, then smaller. Its box is the piece's
	## own as it will be turned (the turn is the variant `_cut` will draw).
	var tried: String = "%s|%d|%d|%d" % [str(spec.size), index, _placed.size(), int(aside)]
	if _airless.has(tried):
		return {}
	var draw := RandomNumberGenerator.new()
	draw.seed = _seed + 104729 * (index + 1)
	var which: int = draw.randi_range(0, 2)
	var turn: Basis = _turned((spec.hung as Array)[which])
	var whole: Vector3 = (spec.size as Vector3) + Vector3(0.0, float(spec.get("slack", 0.0)), 0.0)
	var box := Vector3.ZERO
	for i in range(8):
		box = box.max((turn * Vector3(whole.x * (0.5 if (i & 1) == 1 else -0.5), whole.y * (0.5 if (i & 2) == 2 else -0.5), whole.z * (0.5 if (i & 4) == 4 else -0.5))).abs())
	box += Vector3(0.15, 0.15, 0.15)
	var side: float = _side_for(index) if aside == 0.0 else aside
	var first: int = _rng.randi_range(0, 2)
	var swing: float = _rng.randf_range(-0.4, 0.4)
	var anchors: Array = AIR_ASIDE if aside != 0.0 else range(AIR.size()).map(func(k: int) -> Vector2: return AIR[(k + first) % 3 if k < 3 else k])
	var most: float = float(spec.get("lift", 0.85)) * float(spec.big)
	## Each place either side, with the air it has: from over the views to under the vault at
	## the piece's corners, which depends on how large it is, so asked twice.
	var places: Array = []
	for anchor in anchors:
		for way in [side, - side]:
			var x: float = anchor.x * float(way)
			var yaw: float = atan2(- x, 14.0) + swing
			var size: float = most
			var air := Vector2(AIR_LOW, AIR_LOW)
			for _again in range(2):
				air = _air_at(Vector2(x, anchor.y), Vector2(box.x, box.z) * size, yaw)
				size = minf(most, (air.y - air.x) / (box.y * 2.0))
			places.append([Vector3(x, 0.0, anchor.y), yaw, size, air, float(way)])
	for scale in [1.0, 0.85, 0.7]:
		for place in places:
			var size: float = float(place[2]) * float(scale)
			if size < 0.4:
				continue
			var air: Vector2 = place[3]
			var at: Vector3 = place[0]
			at.y = air.x + box.y * size + maxf(0.0, air.y - air.x - box.y * 2.0 * size) * 0.4
			var spot: Dictionary = _fit_air(box * size, at, float(place[1]), size, float(place[4]))
			if not spot.is_empty():
				spot.turn = which
				return spot
	_airless[tried] = true
	return {}

func _fit_air(box: Vector3, at: Vector3, yaw: float, size: float, side: float) -> Dictionary:
	## Whether the piece's box (`box`: half its width, height and depth) can hang here. Never between the fight's camera and the arc or
	## over the arena (the room's own floating rock keeps off it too), never through the vault,
	## never in the view from the crossroads, never large in a corner the interface covers,
	## never through a pillar, an arch or another piece.
	var half := Vector2(box.x, box.z)
	var c: float = cos(yaw)
	var s: float = sin(yaw)
	var low: float = at.y - box.y
	var high: float = at.y + box.y
	for other in _placed:
		## (A piece may hang over one on the floor, clear of its top.)
		if low > float(other.base) + float(other.tall) + 0.3 or high < float(other.base) - 0.3:
			continue
		if _overlaps(at.x, at.z, yaw, half, other) or _overlaps(float(other.x), float(other.z), float(other.yaw), other.half, {"x": at.x, "z": at.z, "yaw": yaw, "half": half}):
			return _refuse("a-placed")
	var reach := Vector2.ZERO
	for corner in CORNERS:
		var lx: float = corner.x * half.x
		var lz: float = corner.y * half.y
		var p := Vector2(at.x + lx * c + lz * s, at.z - lx * s + lz * c)
		if _hides_arc(p) or (absf(p.x) < 5.0 and p.y > -9.0) or p.y < back + 0.4:
			return _refuse("a-arc")
		if high > _ceiling(p.x, p.y) - 0.5:
			return _refuse("a-roof")
		## (Never over a landing's furniture, its gatehouse, or the line to the cage.)
		if room._hides_furniture(p.x, p.y):
			return _refuse("a-furniture")
		for k in [0.0, 0.5, 1.0]:
			if room._blocks_crossroads(Vector3(p.x, lerpf(low, high, float(k)), p.y), 0.5):
				return _refuse("a-cross")
		reach = reach.max(Vector2(absf(p.x - at.x), absf(p.y - at.z)))
	## What the room stands that high: a pillar, an arch's columns and its slab, by where
	## chamber.gd puts them (they may be still to stand) and by what is there.
	var props: Array = biome.get("props", [])
	if props.has("pillars") and absf(at.x) + reach.x > PILLARS_AT - 1.0:
		return _refuse("a-pillar")
	if props.has("arches") and ((absf(at.x) < reach.x + 3.4 and absf(at.z + 16.0) < reach.y + 0.9 and low < 7.0) or (absf(at.x + 8.5) < reach.x + 2.4 and absf(at.z + 11.0) < reach.y + 3.2)):
		return _refuse("a-arch")
	if _solids.is_empty():
		## (What the room has stood so far that is not adrift, read once: a box that is nothing
		## keeps the list from being read again.)
		_solids.append(AABB())
		var adrift: Array = _adrift()
		for child in room.get_children():
			var node := child as MeshInstance3D
			if node == null or node.mesh == null or str(node.name).begins_with("Ruin") or adrift.has(node) or node.position.length_squared() < 0.01:
				continue
			_solids.append(node.transform * node.mesh.get_aabb())
	for solid in _solids:
		var shape: AABB = solid
		if shape.size == Vector3.ZERO or shape.end.y < low - 0.3 or shape.position.y > high + 0.3:
			continue
		if shape.end.x > at.x - reach.x - 0.3 and shape.position.x < at.x + reach.x + 0.3 and shape.end.z > at.z - reach.y - 0.3 and shape.position.z < at.z + reach.y + 0.3:
			return _refuse("a-mesh")
	var spot: Dictionary = {"x": at.x, "z": at.z, "yaw": yaw, "half": half, "tall": box.y * 2.0, "base": low, "scale": size, "low": 0.0, "side": side, "far": at.z < -13.0, "where": "air", "hung": true}
	if _cornered(_picture(spot)):
		return _refuse("a-zone")
	return spot

func _ceiling(x: float, z: float) -> float:
	## The vault's height over a point of the floor, kept by the half metre: the air is asked it
	## at every corner of every place it tries, and the vault's noise is slow.
	var key := Vector2i(roundi(x * 2.0), roundi(z * 2.0))
	if not _roofs.has(key):
		_roofs[key] = super(float(key.x) * 0.5, float(key.y) * 0.5)
	return _roofs[key]

func _adrift() -> Array:
	## The room's rocks adrift (chamber.gd `_floating`).
	return (room._floaters as Array).map(func(entry: Dictionary) -> Variant: return entry.node)

func _take_up(spot: Dictionary) -> void:
	## A piece in the air takes up nothing from the floor under it. Any piece hides the rock
	## adrift where it is, which would bob through it, and just before it, in the way of
	## whoever is looking.
	if not bool(spot.get("hung", false)):
		super(spot)
	var c: float = cos(float(spot.yaw))
	var s: float = sin(float(spot.yaw))
	var reach: Vector2 = (spot.half as Vector2) + Vector2(1.5, 1.5)
	## (And any rock adrift over the piece in the fight's picture, before it or behind it: it
	## would hide it, or seem to hang from it.)
	var view := Transform3D(Basis.looking_at(room.FIGHT_LOOK - room.FIGHT_EYE, Vector3.UP), room.FIGHT_EYE).affine_inverse()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for corner in CORNERS:
		var lx: float = corner.x * (spot.half as Vector2).x
		var lz: float = corner.y * (spot.half as Vector2).y
		for y in [float(spot.base), float(spot.base) + float(spot.tall)]:
			var seen: Vector3 = view * Vector3(float(spot.x) + lx * c + lz * s, y, float(spot.z) - lx * s + lz * c)
			var flat := Vector2(seen.x, seen.y) / maxf(0.1, - seen.z)
			lo = lo.min(flat)
			hi = hi.max(flat)
	for node in _adrift():
		if not is_instance_valid(node):
			continue
		var at: Vector3 = (node as Node3D).position
		var dx: float = at.x - float(spot.x)
		var dz: float = at.z - float(spot.z)
		var out: float = dx * s + dz * c
		var under: float = 99.0 if bool(spot.get("hung", false)) else 1.9
		var hidden: bool = absf(dx * c - dz * s) < reach.x and out > - reach.y and out < reach.y + 3.0 and at.y > float(spot.base) - under and at.y < float(spot.base) + float(spot.tall) + 1.9
		var seen: Vector3 = view * at
		if not hidden and - seen.z > 0.5:
			var flat := Vector2(seen.x, seen.y) / - seen.z
			var grow: float = (node as Node3D).scale.x * 1.1 / - seen.z
			hidden = flat.x > lo.x - grow and flat.x < hi.x + grow and flat.y > lo.y - grow and flat.y < hi.y + grow
		if hidden:
			(node as Node3D).visible = false

# --- posing a piece -------------------------------------------------------------------------------

func _start(hall: String, accent: Color, fire: float, sunk: Array, adrift: Array, deep: float = 0.3, shift: float = 0.0) -> void:
	## Every builder starts here: the hall's stone and what glows in it, how the room shows the
	## piece, and how the whole of it is turned for that (`sunk` and `adrift` hold three turns
	## each, one a variant, as `hung` does in `SET`). Sunk and adrift, its lowest corner is
	## `deep` of its height under the floor at its middle (which `shift` moves along it), and
	## the heap toward the wall takes more.
	var spec: Dictionary = _pieces()[_spot.name]
	var size: Vector3 = spec.size
	_home(hall)
	_accent = accent
	_fire = fire
	_slack = 0.0
	_stand = _at
	_pose = int(_spot.get("pose", SUNK))
	_mid = Vector3(0.0, size.y * 0.5, 0.0)
	if _pose == HUNG:
		_turn = _turned((spec.hung as Array)[int(_spot.get("turn", variant)) % 3])
		_to = Vector3(0.0, float(_spot.tall) / float(_spot.scale) * 0.5, 0.0)
		return
	_turn = _turned((adrift if _pose == ADRIFT else sunk)[variant % 3])
	var lowest: float = INF
	var highest: float = - INF
	for i in range(8):
		var y: float = (_turn * Vector3(size.x * (0.5 if (i & 1) == 1 else -0.5), size.y * (0.5 if (i & 2) == 2 else -0.5), size.z * (0.5 if (i & 4) == 4 else -0.5))).y
		lowest = minf(lowest, y)
		highest = maxf(highest, y)
	## (Against the wall its middle is nearer its open end: the heap has the rest.)
	var x: float = (0.5 if _pose == ADRIFT else 0.0) - (1.3 if str(_spot.get("where", "")) == "wall" else 0.0) + shift
	_to = Vector3(x, _floor_at(x, 0.0) - lowest - (highest - lowest) * deep, 0.0)

func _floor_at(x: float, z: float) -> float:
	## The floor's height under a point of where the piece stands (not of how it is turned).
	var world: Vector3 = _stand * Vector3(x, 0.0, z)
	return (room.ground(world.x, world.z) - _stand.origin.y) / float(_spot.scale)

func _put(turn: Basis, pivot: Vector3, to: Vector3) -> void:
	## What is cut from here on is turned by `turn`, the piece's own point `pivot` brought to
	## `to` of where the piece stands.
	_at = _stand * Transform3D(turn, to - turn * pivot)

func _part(k: int, centre: Vector3, drift: Vector3 = Vector3.ZERO) -> void:
	## The length of the piece cut next: `k` counts them from the wall's end, `centre` is its
	## own middle, and `drift` how far it has come away from the rest where the piece is
	## adrift (in the piece's own measure and its own turn), turning as it goes.
	var loose: float = 1.0 if _pose == ADRIFT else (_slack if _pose == HUNG else 0.0)
	if k == 0 or loose <= 0.0:
		_put(_turn, _mid, _to)
	else:
		_loose(k, centre, drift * loose)

func _loose(k: int, centre: Vector3, drift: Vector3) -> void:
	## A length come away from the rest, whichever way the room shows the piece.
	var twist := Basis(Vector3(0.3, 0.8, 0.5).normalized(), 0.16 * float(k) * (1.0 if k % 2 == 0 else -1.4))
	_put(_turn * twist, centre, _to + _turn * (centre - _mid + drift))

func _broke(centre: Vector3, size: Vector3, tone: Color, side: Vector3, bite: float = 0.35) -> void:
	## A block broken off on one side (`side`: an axis, either way), `size` as it lies.
	if absf(side.x) > 0.5:
		_stump(centre, Vector3(size.y, size.x, size.z), tone, bite, Basis(Vector3.BACK, - PI * 0.5 * signf(side.x)))
	elif absf(side.z) > 0.5:
		_stump(centre, Vector3(size.x, size.z, size.y), tone, bite, Basis(Vector3.RIGHT, PI * 0.5 * signf(side.z)))
	elif side.y < 0.0:
		_stump(centre, size, tone, bite, Basis(Vector3.BACK, PI))
	else:
		_stump(centre, size, tone, bite)

func _grown(at: Vector3, more: float = 1.0) -> void:
	## The Fracture through a break: more of it, and larger, the deeper the stretch.
	_fracture(at, (0.9 + 0.3 * float(wear)) * more, 3 + wear)

# --- the pieces -----------------------------------------------------------------------------------

func _build_panes() -> void:
	## The Glass Veins: a length of the window wall, three piers and the two tall pointed lights
	## between them, broken through both lights, the lead bent out of the breaks and a pane
	## or two still lit.
	_start("GLASS_VEINS", Color("ff5ac0"), 1.0,
		[Vector3(-0.5, -0.3, 0.0), Vector3(2.55, 0.25, 0.0), Vector3(-1.2, 0.2, 0.0)],
		[Vector3(-0.3, -0.2, 0.0), Vector3(-0.5, 0.25, 0.0), Vector3(0.2, -0.3, 0.0)])
	var piers: Array = [1.9, 0.0, -1.9]
	var drifts: Array = [Vector3.ZERO, Vector3(-0.6, 0.55, 0.25), Vector3(-1.5, 1.5, -0.2)]
	var kept: Array = [[1, 0, 0], [0, 2, 0], [0, 0, 2], [0, 1, 0]]
	var bay: int = 0
	for k in range(3):
		var x: float = piers[k]
		_part(k, Vector3(x, 2.65, 0.0), drifts[k])
		_broke(Vector3(x, -0.3, 0.0), Vector3(1.0, 0.7, 0.95), _shade, Vector3.DOWN, 0.6)
		_stump(Vector3(x, 2.65, 0.0), Vector3(0.7, 5.3, 0.72), _pale, 0.3 if k == 1 else 0.1)
		_crack(Vector3(x - 0.1, 4.4, 0.37), Vector3(x + 0.15, 1.6, 0.37), 0.05, Vector3.BACK)
		for way in [1.0, -1.0]:
			if (k == 0 and way > 0.0) or (k == 2 and way < 0.0):
				continue
			_glass_bay(x + 0.35 * float(way), float(way), kept[bay])
			bay += 1
		if k == 0:
			_broke(Vector3(2.5, 1.7, 0.0), Vector3(0.5, 3.4, 0.56), _stone, Vector3.RIGHT, 0.5)
		elif k == 2:
			_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(-2.25, 0.0, 0.0)), 1.0, 3.8, 0.28, _stone, 0.5, 3)
		if k < 2:
			_grown(Vector3(x - 0.95, 2.0 + 0.9 * float(k), 0.1))

func _glass_bay(edge: float, way: float, panes: Array) -> void:
	## Half a light, from a pier's edge out to where the wall broke: its sill, its half of the
	## pointed head and the coping over it, the lead, and what glass is left in it (a whole
	## pane, or the jag of one).
	var far: float = edge + way * 0.6
	var mid: float = (edge + far) * 0.5
	_broke(Vector3(mid, 0.6, 0.0), Vector3(0.6, 1.2, 0.56), _stone, Vector3(way, 0.0, 0.0), 0.35)
	_extrude(Transform3D.IDENTITY, PackedVector2Array([Vector2(edge, 3.7), Vector2(edge, 5.0), Vector2(far, 5.0), Vector2(far, 4.6)]), 0.3, _stone)
	_broke(Vector3(mid, 5.15, 0.0), Vector3(0.62, 0.3, 0.86), _pale, Vector3(way, 0.0, 0.0), 0.5)
	var rows: Array = [1.2, 2.05, 2.9, 3.7]
	for i in [1, 2, 3]:
		_rod(Vector3(edge, float(rows[i]), 0.0), Vector3(far + way * 0.12, float(rows[i]) + (0.18 if i == 2 else -0.1), 0.12 * float(i - 2)), 0.09, _iron)
	_glowing()
	for i in range(3):
		var y0: float = float(rows[i]) + 0.06
		var y1: float = float(rows[i + 1]) - 0.06
		if int(panes[i]) == 1:
			_pane(Vector3(edge, y0, 0.0), Vector3(far, y0, 0.0), Vector3(far, y1, 0.0), Vector3(edge, y1, 0.0))
		elif int(panes[i]) == 2:
			_pane(Vector3(edge, y0, 0.0), Vector3(edge + way * 0.5, y0, 0.0), Vector3(edge + way * 0.2, (y0 + y1) * 0.5, 0.0), Vector3(edge, y1, 0.0))
	_tool = _solid

func _build_span() -> void:
	## The Seeps: a span of the water bridge, two piers and the arch between them broken either
	## side of its crown, the channel on top, and the water still running in it and falling
	## from its broken end the way it fell at home, whichever way that now is.
	_start("SEEPS", Color("2ad8c0"), 1.0,
		[Vector3(-0.55, 0.3, 0.0), Vector3(2.7, -0.2, 0.0), Vector3(0.5, -0.35, 0.25)],
		[Vector3(-0.3, 0.2, 0.0), Vector3(0.25, -0.25, 0.0), Vector3(-0.5, -0.2, 0.0)])
	var drifts: Array = [Vector3.ZERO, Vector3(-0.5, 0.75, 0.2), Vector3(-1.3, 1.3, -0.25)]
	for k in range(3):
		_part(k, Vector3(2.2 - 2.2 * float(k), 2.8, 0.0), drifts[k])
		if k == 1:
			## The crown of the arch, and the channel over it.
			_extrude(Transform3D.IDENTITY, PackedVector2Array([Vector2(-0.7, 3.3), Vector2(-0.8, 3.6), Vector2(0.8, 3.6), Vector2(0.7, 3.3)]), 0.64, _stone)
			_channel(0.8, -0.8)
			if _pose == ADRIFT:
				_ribbon([Vector3(-0.8, 3.84, 0.0), Vector3(-0.95, 3.4, 0.0), Vector3(-1.0, 1.9, 0.0)], 1.0, Vector3.BACK)
			continue
		var way: float = 1.0 if k == 0 else -1.0
		_broke(Vector3(way * 2.2, -0.3, 0.0), Vector3(1.2, 0.7, 1.55), _shade, Vector3.DOWN, 0.6)
		_box(Vector3(way * 2.2, 1.3, 0.0), Vector3(0.96, 2.6, 1.4), _pale, Basis.IDENTITY, 0.02)
		_box(Vector3(way * 2.2, 2.69, 0.0), Vector3(1.12, 0.18, 1.56), _stone)
		_extrude(Transform3D.IDENTITY, PackedVector2Array([Vector2(way * 1.72, 2.78), Vector2(way * 1.5, 3.1), Vector2(way * 0.86, 3.32), Vector2(way * 0.8, 3.6), Vector2(way * 2.9, 3.6), Vector2(way * 2.68, 2.78)]), 0.64, _stone)
		_crack(Vector3(way * 2.3, 2.4, 0.71), Vector3(way * 2.05, 0.5, 0.71), 0.05, Vector3.BACK)
		_channel(way * 0.8, way * 2.9)
		if k == 0:
			if _pose == ADRIFT:
				_ribbon([Vector3(0.8, 3.84, 0.0), Vector3(0.65, 3.4, 0.0), Vector3(0.6, 2.2, 0.0)], 1.0, Vector3.BACK)
			_grown(Vector3(0.9, 3.2, 0.2))
		else:
			_ribbon([Vector3(-2.9, 3.84, 0.0), Vector3(-3.08, 3.4, 0.0), Vector3(-3.14, 0.3, 0.0)], 1.0, Vector3.BACK)
			_grown(Vector3(-2.3, 1.2, 0.6))

func _channel(from: float, to: float) -> void:
	## A length of the channel along x: its floor, its two low walls broken at their ends, and
	## the water in it, running from `from` to `to`.
	var mid: float = (from + to) * 0.5
	var long: float = absf(to - from)
	_box(Vector3(mid, 3.7, 0.0), Vector3(long, 0.2, 1.64), _shade)
	for wall in [-0.7, 0.7]:
		_broke(Vector3(mid, 4.03, float(wall)), Vector3(long - 0.1, 0.46, 0.24), _pale, Vector3(1.0 if float(wall) > 0.0 else -1.0, 0.0, 0.0), 0.3)
	_ribbon([Vector3(maxf(from, to), 3.84, 0.0), Vector3(minf(from, to), 3.84, 0.0)], 1.1, Vector3.BACK)

func _build_hearth() -> void:
	## The Furnace: a forge's hearth, two jambs and the arch of its mouth split at the crown,
	## the hood and the stub of its flue above, and the coals still hot in the firebox.
	_start("FURNACE", Color("ff6a1a"), 1.5,
		[Vector3(-0.6, -0.25, 0.0), Vector3(2.5, 0.3, 0.0), Vector3(0.3, -1.0, 0.0)],
		[Vector3(-0.3, -0.2, 0.0), Vector3(0.3, 0.2, 0.0), Vector3(-0.5, 0.3, 0.0)])
	var brick: Color = _shade.lerp(Color("6a3a2a"), 0.35)
	var drifts: Array = [Vector3.ZERO, Vector3(-0.9, 0.5, 0.2), Vector3(-0.5, 1.5, -0.2)]
	for k in range(2):
		var way: float = 1.0 if k == 0 else -1.0
		_part(k, Vector3(way * 1.2, 1.3, 0.0), drifts[k])
		_broke(Vector3(way * 1.45, -0.3, 0.0), Vector3(1.3, 0.7, 2.0), _shade, Vector3.DOWN, 0.6)
		_box(Vector3(way * 1.45, 1.3, 0.0), Vector3(1.1, 2.6, 1.9), _stone, Basis.IDENTITY, 0.02)
		_extrude(Transform3D.IDENTITY, PackedVector2Array([Vector2(way * 0.9, 1.5), Vector2(way * 0.75, 1.95), Vector2(way * 0.38, 2.25), Vector2(way * 0.04, 2.32), Vector2(way * 0.04, 2.6), Vector2(way * 0.9, 2.6)]), 0.95, _pale)
		_box(Vector3(way * 0.47, 0.25, -0.1), Vector3(0.86, 0.5, 1.6), brick)
		_box(Vector3(way * 0.47, 1.4, -0.8), Vector3(0.86, 1.8, 0.2), _dark)
		## The coals heaped in the firebox, their light on its back, and the heat still in a
		## crack down the jamb.
		_glowing()
		for i in range(3):
			_lump(Vector3(way * _rng.randf_range(0.18, 0.7), 0.72, _rng.randf_range(-0.3, 0.6)), _rng.randf_range(0.24, 0.36), Color("ff8a3a"), Vector3(1.0, 0.7, 1.0), 0.2)
		_box(Vector3(way * 0.47, 0.52, 0.1), Vector3(0.8, 0.05, 1.1), Color("ff7a2a"))
		_box(Vector3(way * 0.47, 1.05, -0.68), Vector3(0.84, 1.0, 0.03), Color("ff6a1a"))
		_box(Vector3(way * 1.42, 1.75, 0.96), Vector3(0.08, 1.2, 0.03), Color("ff7a2a"), Basis(Vector3.BACK, way * 0.14))
		_box(Vector3(way * 1.5, 0.75, 0.96), Vector3(0.06, 0.9, 0.03), Color("ff8a3a"), Basis(Vector3.BACK, - way * 0.2))
		_tool = _solid
	_part(2, Vector3(0.0, 3.9, -0.2), drifts[2])
	_taper(Vector3(0.0, 2.62, 0.0), Vector2(4.0, 1.95), Vector3(0.0, 4.0, -0.3), Vector2(1.2, 0.95), brick.lightened(0.08))
	_box(Vector3(0.0, 2.68, 0.0), Vector3(4.1, 0.14, 2.05), _iron.lightened(0.3))
	_stump(Vector3(0.0, 4.6, -0.3), Vector3(0.95, 1.3, 0.85), brick, 0.55)
	_grown(Vector3(-0.9, 2.9, 0.7))
	_grown(Vector3(1.6, 1.0, 0.8), 0.8)

func _build_arbor() -> void:
	## The Warrens: a walk of the gardens, two piers of a pergola and the beam they carried, a
	## raised bed at the foot of each, and what grew there, dead: a bare tree, a dry shrub, and
	## the vines still hanging from the beam.
	_start("WARRENS", Color("a8f040"), 1.0,
		[Vector3(-0.5, 0.25, 0.0), Vector3(0.6, -0.3, 0.0), Vector3(2.6, 0.2, 0.0)],
		[Vector3(-0.25, 0.2, 0.0), Vector3(0.3, -0.25, 0.0), Vector3(-0.45, -0.2, 0.0)])
	var dead: Color = _pale.lerp(Color("a09a84"), 0.55)
	var leaf: Color = _stone.lerp(Color("5a6a34"), 0.55)
	var drifts: Array = [Vector3.ZERO, Vector3(-0.3, 1.1, 0.2), Vector3(-1.2, 0.6, -0.25)]
	_part(0, Vector3(1.7, 1.6, 0.0))
	_bed(1.45, leaf)
	_stump(Vector3(1.7, 2.0, 0.0), Vector3(0.52, 2.4, 0.52), _pale, 0.12)
	_box(Vector3(1.7, 3.27, 0.0), Vector3(0.7, 0.14, 0.7), _stone)
	_grown(Vector3(1.2, 1.0, 0.5))
	## The beam, its rafters' ends, and the vines.
	_part(1, Vector3(0.0, 3.5, 0.0), drifts[1])
	_broke(Vector3(0.0, 3.52, 0.0), Vector3(4.4, 0.36, 0.5), _stone, Vector3.LEFT, 0.4)
	for i in range(4):
		_box(Vector3(-1.5 + 1.0 * float(i), 3.79, 0.0), Vector3(0.16, 0.16, 1.9 - 0.3 * float(i % 2)), dead.darkened(0.2), Basis(Vector3.UP, _rng.randf_range(-0.12, 0.12)))
	for i in range(5):
		var x: float = -1.8 + 0.85 * float(i)
		var z: float = 0.3 if i % 2 == 0 else -0.3
		var long: float = _rng.randf_range(0.9, 2.1)
		var knee := Vector3(x + _rng.randf_range(-0.2, 0.2), 3.4 - long * 0.5, z)
		_rod(Vector3(x, 3.5, z), knee, 0.11, dead)
		_rod(knee, Vector3(x + _rng.randf_range(-0.3, 0.3), 3.4 - long, z * 0.5), 0.08, dead.darkened(0.1))
		if i % 2 == 0:
			_glowing()
			_lump(knee, 0.13, Color("a8f040"), Vector3(1.0, 1.5, 1.0), 0.2)
			_tool = _solid
	## The other pier, snapped, and the tree in its bed.
	_part(2, Vector3(-1.7, 2.2, 0.0), drifts[2])
	_bed(-1.45, leaf)
	_stump(Vector3(-1.7, 1.75, 0.0), Vector3(0.52, 1.9, 0.52), _pale, 0.5)
	var lean := Basis(Vector3.BACK, 0.16)
	var foot := Vector3(-1.0, 0.8, 0.25)
	_prism(foot, 6, 0.32, 0.2, 2.3, dead, lean, 0.0, true, false)
	var boughs: Array = [[1.2, Vector3(-1.5, 1.5, 0.2)], [1.6, Vector3(1.1, 1.7, -0.2)], [2.0, Vector3(-0.9, 2.2, -0.5)], [2.3, Vector3(0.5, 2.3, 0.4)], [2.3, Vector3(-0.3, 2.7, 0.0)]]
	for bough in boughs:
		var from: Vector3 = foot + lean * Vector3(0.0, float(bough[0]), 0.0)
		var tip: Vector3 = from + (bough[1] as Vector3)
		var fork: Vector3 = from.lerp(tip, 0.55)
		_rod(from, fork, 0.2, dead)
		_rod(fork, tip, 0.13, dead.lightened(0.05))
		_rod(fork, fork + Vector3(- (bough[1] as Vector3).x * 0.3, 0.7, 0.3), 0.1, dead.lightened(0.05))
	_grown(Vector3(-2.2, 0.9, 0.3), 0.8)

func _bed(x: float, leaf: Color) -> void:
	## A raised bed torn out of its walk: its stone rim, the soil in it, and a dry shrub.
	_broke(Vector3(x, -0.3, 0.0), Vector3(2.0, 0.6, 1.7), _shade, Vector3.DOWN, 0.6)
	_box(Vector3(x, 0.4, 0.0), Vector3(1.9, 0.8, 1.6), _stone, Basis.IDENTITY, 0.02)
	_box(Vector3(x, 0.82, 0.0), Vector3(1.6, 0.06, 1.3), _dark.lightened(0.15))
	_lump(Vector3(x + 0.45 * signf(x), 1.05, 0.4), 0.42, leaf, Vector3(1.2, 0.7, 1.0), 0.25)
	## The gardens' glowing moss, still alive in the soil and over the rim.
	_glowing()
	for i in range(3):
		_lump(Vector3(x - 0.5 * signf(x) + 0.35 * float(i - 1), 0.86 if i != 2 else 0.6, -0.2 + 0.35 * float(i) - (0.0 if i != 2 else -0.15)), 0.13 + 0.03 * float(i), Color("a8f040"), Vector3(1.4, 0.55, 1.1), 0.2)
	_tool = _solid

func _build_drums() -> void:
	## The Quarry: a column of the first dig, never finished: its plinth and five drums, the
	## lifting bosses still on them, each drum slipped on the next, the top one snapped.
	_start("QUARRY", Color("ffc830"), 1.0,
		[Vector3(0.95, 0.2, 0.0), Vector3(0.5, -0.5, 0.0), Vector3(2.3, 0.2, 0.0)],
		[Vector3(0.75, 0.15, 0.0), Vector3(0.55, -0.3, 0.0), Vector3(0.95, 0.3, 0.0)], 0.2)
	_slack = 0.4
	_part(0, Vector3(0.0, 0.8, 0.0))
	_broke(Vector3(0.0, -0.2, 0.0), Vector3(1.7, 0.7, 1.7), _shade, Vector3.DOWN, 0.6)
	_box(Vector3(0.0, 0.3, 0.0), Vector3(1.9, 0.6, 1.9), _stone, Basis.IDENTITY, 0.02)
	for k in range(4):
		var y: float = 0.6 + 1.2 * float(k)
		_part(k, Vector3(0.0, y + 0.57, 0.0), Vector3(0.0, 0.45 * float(k) + 0.07 * float(k * k), 0.0))
		var slip := Vector3(0.08 * float(k % 2) - 0.03, 0.0, 0.06 * float((k + 1) % 2))
		var spin: float = PI / 8.0 + 0.2 * float(k)
		if k < 3:
			_prism(Vector3(0.0, y, 0.0) + slip, 8, 0.8, 0.77, 1.14, _pale if k % 2 == 0 else _stone, Basis.IDENTITY, spin, true, true)
			_box(Vector3(0.0, y + 1.15, 0.0) + slip, Vector3(0.3, 0.06, 0.3), _dark)
		else:
			_snapped(Vector3(0.0, y, 0.0) + slip, 8, 0.77, 0.75, 1.3, _pale, Basis.IDENTITY, spin, 0.5, 0.8)
			_prism(Vector3(0.0, y, 0.0) + slip, 8, 0.77, 0.77, 0.03, _shade, Basis.IDENTITY, spin, false, true)
		for boss in [0.0, PI]:
			var a: float = float(boss) + 0.5 * float(k)
			_box(Vector3(cos(a) * 0.8, y + 0.57, sin(a) * 0.8) + slip, Vector3(0.2, 0.32, 0.32), _stone.lightened(0.06), Basis(Vector3.UP, - a))
		## A vein of the Quarry's gold across a face toward the party, as the first dig cut it.
		_glowing()
		var face: float = roundf((PI * 0.5 + float([-0.7, 0.4, 0.9, -0.2][k]) - spin) / (TAU / 8.0) - 0.5)
		var m: float = spin + TAU * (face + 0.5) / 8.0
		_box(Vector3(cos(m) * 0.75, y + 0.55, sin(m) * 0.75) + slip, Vector3(0.05, 0.8, 0.1), Color("ffc830"), Basis(Vector3.UP, - m) * Basis(Vector3.RIGHT, 0.55 if k % 2 == 0 else -0.45))
		_tool = _solid
		if k == 0 or k == 2:
			_grown(Vector3(0.35, y + 1.1, 0.35), 0.8)

func _build_pillar() -> void:
	## The Hollow: a pillar of the throne hall, two steps of base, its eight-sided shaft in three
	## lengths, gold let into it and banded under the capital, the capital and its slab, and a
	## stub of the vault it carried.
	_start("GEODE", Color("ffc84a"), 0.55,
		[Vector3(2.7, 0.2, 0.0), Vector3(0.85, -0.3, 0.0), Vector3(-0.9, 0.3, 0.0)],
		[Vector3(0.7, -0.2, 0.0), Vector3(0.5, 0.3, 0.0), Vector3(0.9, 0.1, 0.0)], 0.2)
	_slack = 0.3
	_part(0, Vector3(0.0, 1.2, 0.0))
	_broke(Vector3(0.0, -0.25, 0.0), Vector3(1.7, 0.7, 1.7), _shade, Vector3.DOWN, 0.6)
	_box(Vector3(0.0, 0.2, 0.0), Vector3(1.9, 0.4, 1.9), _stone, Basis.IDENTITY, 0.012)
	_box(Vector3(0.0, 0.55, 0.0), Vector3(1.5, 0.3, 1.5), _pale)
	_snapped(Vector3(0.0, 0.7, 0.0), 8, 0.64, 0.62, 1.9, _pale, Basis.IDENTITY, PI / 8.0, 0.3, 0.5)
	_grown(Vector3(0.4, 0.9, 0.5), 0.8)
	_part(1, Vector3(0.0, 3.3, 0.0), Vector3(0.0, 0.7, 0.0))
	_prism(Vector3(0.0, 2.4, 0.0), 8, 0.62, 0.6, 0.03, _shade, Basis.IDENTITY, PI / 8.0, false, true)
	_snapped(Vector3(0.0, 2.4, 0.0), 8, 0.62, 0.6, 1.9, _pale.darkened(0.05), Basis.IDENTITY, PI / 8.0, 0.3, 2.5)
	_gold()
	for i in range(4):
		var a: float = PI * 0.5 * float(i)
		_box(Vector3(cos(a) * 0.585, 3.2, sin(a) * 0.585), Vector3(0.05, 1.3, 0.18), Color("f0b040"), Basis(Vector3.UP, - a))
	_tool = _solid
	_grown(Vector3(-0.3, 4.2, 0.2), 0.8)
	_part(2, Vector3(0.0, 5.4, 0.0), Vector3(0.0, 1.7, 0.0))
	_prism(Vector3(0.0, 4.3, 0.0), 8, 0.6, 0.58, 0.8, _pale, Basis.IDENTITY, PI / 8.0, false, true)
	_prism(Vector3(0.0, 5.1, 0.0), 8, 0.58, 0.96, 0.5, _stone, Basis.IDENTITY, PI / 8.0, false, true)
	_box(Vector3(0.0, 5.77, 0.0), Vector3(2.0, 0.34, 2.0), _pale)
	_broke(Vector3(-0.45, 6.3, 0.0), Vector3(1.1, 0.75, 1.3), _stone, Vector3.UP, 0.6)
	_broke(Vector3(0.6, 6.15, 0.0), Vector3(0.7, 0.45, 1.0), _shade, Vector3.RIGHT, 0.6)
	_gold()
	_prism(Vector3(0.0, 4.88, 0.0), 8, 0.65, 0.65, 0.22, Color("ffd060"), Basis.IDENTITY, PI / 8.0, false, false)
	_box(Vector3(0.0, 5.77, 1.01), Vector3(1.6, 0.1, 0.03), Color("f0b040"))
	_tool = _solid

func _build_stair() -> void:
	## The Hollow, for a Warden's hall: the palace stair, climbing to nothing. Six steps of the
	## flight on the broken pier that carried it, a parapet down one side, the gold runner still
	## on the treads, and its top three steps come away, going on up the line of it.
	## (Never upside down: the Warden's hall's one great piece has to read as a stair, and an
	## upturned flight read as a row of teeth. And tipped flatter, never steeper: stood as large
	## as the hall's great piece is, a steeper flight put its top in the target card's corner.)
	_start("GEODE", Color("ffc84a"), 0.55,
		[Vector3(0.1, -0.12, 0.0), Vector3(0.25, 0.1, 0.0), Vector3(0.4, -0.15, 0.0)],
		[Vector3(0.05, 0.1, 0.0), Vector3(0.2, -0.1, 0.0), Vector3(0.35, 0.2, 0.0)], 0.24, 0.5)
	_part(0, Vector3.ZERO)
	var profile := PackedVector2Array([Vector2(3.2, 0.0), Vector2(3.2, 0.5)])
	for i in range(6):
		profile.append(Vector2(3.0 - 0.62 * float(i), 0.5 + 0.42 * float(i)))
		profile.append(Vector2(3.0 - 0.62 * float(i), 0.92 + 0.42 * float(i)))
	profile.append_array(PackedVector2Array([Vector2(-0.72, 3.02), Vector2(-0.6, 2.5), Vector2(-0.86, 2.2), Vector2(-0.55, 1.85), Vector2(2.0, 0.0)]))
	_extrude(Transform3D.IDENTITY, profile, 1.2, _stone)
	_broke(Vector3(0.9, -0.3, 0.0), Vector3(1.3, 1.4, 2.1), _shade, Vector3.DOWN, 0.5)
	_broke(Vector3(2.9, -0.3, 0.0), Vector3(1.0, 0.7, 2.5), _shade, Vector3.DOWN, 0.6)
	## The parapet, on the far side: broken off half way up.
	_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -1.33)), PackedVector2Array([Vector2(3.2, 0.5), Vector2(3.2, 1.6), Vector2(1.3, 2.9), Vector2(1.0, 2.5), Vector2(0.8, 2.75), Vector2(0.6, 2.05)]), 0.14, _pale)
	_box(Vector3(3.15, 1.25, -1.33), Vector3(0.5, 1.5, 0.5), _pale, Basis.IDENTITY, 0.02)
	_crack(Vector3(1.6, 2.0, 1.21), Vector3(1.9, 0.5, 1.21), 0.06, Vector3.BACK)
	_gold()
	for i in range(6):
		_box(Vector3(2.69 - 0.62 * float(i), 0.94 + 0.42 * float(i), 0.0), Vector3(0.6, 0.04, 1.2), Color("f0b040") if i % 2 == 0 else Color("ffd060"))
	_tool = _solid
	_grown(Vector3(-0.4, 2.3, 0.6), 1.2)
	_grown(Vector3(1.8, 0.6, 1.0))
	## The steps that came away, going on up the flight's own line, farther apart each.
	for j in range(3):
		var at := Vector3(-1.03 - 0.62 * float(j), 3.0 + 0.42 * float(j), 0.0)
		_loose(j + 1, at, Vector3(-0.17, 0.07, 0.0) * (float(j + 1) + 0.3 * float(j * j)))
		_broke(at, Vector3(0.62, 0.5, 2.4 - 0.3 * float(j)), _stone if j % 2 == 0 else _pale, Vector3.BACK if j % 2 == 0 else Vector3.FORWARD, 0.4)
		_gold()
		_box(at + Vector3(0.0, 0.27, 0.0), Vector3(0.6, 0.04, 1.2 - 0.2 * float(j)), Color("f0b040"))
		_tool = _solid
