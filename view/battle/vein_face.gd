extends Node3D
## A vein: six boulders of the rock lying on the floor of the room, each with one place to
## put a pick in it. Each shows what it gives away: a bright one sparkles hard and has gold
## crystal breaking through, a glint shows a little blue, dull rock shows almost nothing. A
## struck boulder is a hole with its finder's color lit inside it.
##
## The six lie in three uneven heaps (SPOTS; the owner's pick of December 8, 2026, "Uneven
## heaps"): on the left a big rock with two smaller ones at its feet, one rock on its own near
## the party, and on the right a big rock with a small one beside it. Big rock behind and
## small rock in front is the whole of it: the eye looks over the near rocks to the seams of
## the far ones, the floor reads full, and nothing mirrors anything. Low mounds of dark scree
## (MOUNDS) fill the gaps without being rock to strike. Until then the six lay singly across
## the floor, no two near each other, and read as scattered about rather than fallen.
##
## A motherlode has the six and a few rich seams besides, laid out again for the room (LODE):
## the six a cluster through the middle, the rich seams round about them, and every rock set
## so that the party sees its seam past every other rock and it hides none of theirs
## (`seam_clear` says so of any spot). Small rock in front and big rock behind does most of
## it: the eye looks down over the near rows to the seams of the far ones. The smaller rock
## leaning on the blocks and lying between them keeps off those lines too.
##
## It used to be one flat wall of rock standing where a fight would, six spots in a grid on
## it. A wall that appears in the middle of a room reads as a backdrop rolled in rather than
## as the place the party is standing; blocks of rock lying about the floor read as a mine.
##
## A shard rock (docs/SHARDS.md) is the key rock again in the color of the sleeping delver's stone
## whose piece it holds (its spot's `tone`): dull rock breathing that glow, cracked by its first swing
## to show the piece under a crust of rock, more of it every swing, and the piece out whole on the
## last.
##
## Stands at the arena in room space. Nobody walks round it: a spent vein sinks into the
## floor before the party goes on. Knows nothing of the rules: it is told what each boulder
## looks like, which are taken and by whom, and when one is struck.

const Lowpoly = preload("res://view/battle/lowpoly.gd")
const RoomLook = preload("res://view/battle/room_look.gd")

const WIDTH := 11.0
const HEIGHT := 3.0
## Where each boulder lies and how big it is: the left heap (a small rock, the big one
## behind it, a middling one at its other foot), the loner, then the right pair (the big one,
## and a small one at its front left). No two are the same size. Laid out against the view
## from where the party stands (VIEW): a front rock may stand before a big one's foot, never
## before its seam. A lie's `bed` and `aim` are as LODE's below: the front rocks are sunk a
## little deeper, and the two big ones carry their seams high, over the rocks at their feet.
## Fitted to the desk and the phone both: the big rocks stand deep, where the phone's
## "Put the pick down" key does not reach, and the front ones lie left of it.
const SPOTS: Array = [
	{"at": Vector3(-6.6, 0.0, 0.4), "size": 0.95, "bed": 0.52},
	{"at": Vector3(-4.6, 0.0, -3.0), "size": 1.85, "aim": 0.8},
	{"at": Vector3(-1.9, 0.0, 0.9), "size": 1.1, "bed": 0.55},
	{"at": Vector3(0.7, 0.0, 2.2), "size": 0.9, "bed": 0.52},
	{"at": Vector3(4.8, 0.0, -1.6), "size": 1.4, "aim": 0.78},
	{"at": Vector3(3.0, 0.0, 1.4), "size": 0.8, "bed": 0.5}]
## Fewer spots than six: these of the six. One is the loner; two are the big rocks; three are
## the big rocks and the loner between them; four are each big rock and a small one at its
## foot; five are everything but the left heap's outer rock.
const FEW: Dictionary = {1: [3], 2: [1, 4], 3: [1, 3, 4], 4: [1, 2, 4, 5], 5: [1, 2, 3, 4, 5]}
## How the blocks and the smaller rock about them are cut, so the six read as six at a
## glance: a block less knocked about and leaning less than a loose boulder, one small
## shoulder leaning on it, and a dozen chips on the floor. (It was 0.5 and 0.22, two
## shoulders of twice the size and sixteen bigger chips: at that a block was anything from
## 1.8 to 2.7 sizes wide, and the shoulders were the size of the small rocks.)
const JITTER := 0.34
const TILT := 0.14
const SHOULDERS: int = 1
const SHOULDER := 0.45
const CHIPS: int = 12
const CHIP := 0.9
## A plain vein's mounds: low scree in the gaps between the heaps ({at, size, n} a mound, `n`
## the pieces in it). Small, flat, dark, with no seam in it and no sparkle, so it fills the
## floor without reading as a rock to strike. One behind the middle, one in the left foreground.
const MOUNDS: Array = [
	{"at": Vector3(1.2, 0.0, -3.2), "size": 1.0, "n": 8},
	{"at": Vector3(-3.6, 0.0, 3.4), "size": 0.6, "n": 6}]
## A mound's pieces are this much of a boulder's height, and this far toward the dark rock.
const MOUND_FLAT := 0.5
const MOUND_DARK := 0.9
## A motherlode's rocks: the six first, then its five rich seams, of which it has as many as
## the rock does. Three rows: small blocks in front, the six's middle pair and the rich
## seams' flanks across the middle, and the biggest at the back, where the eye looks down
## over everything nearer to their seams. Found by search (build/lode_search.gd) and checked
## by tests/test_view.gd: every seam seen clear of every other rock, whatever the seed.
## A lie's `bed` is how deep it sits in the floor (less is deeper: the near rows are sunk, so
## nothing of them reaches the lines over them) and `aim` how high up its face the seam is
## (the big back rocks carry theirs high, up out of the way of the middle row).
const LODE: Array = [
	{"at": Vector3(-2.5, 0.0, -5.2), "size": 1.32, "aim": 0.78},
	{"at": Vector3(2.6, 0.0, -5.0), "size": 1.28, "aim": 0.78},
	{"at": Vector3(-1.9, 0.0, -0.6), "size": 0.66, "bed": 0.5},
	{"at": Vector3(2.0, 0.0, -0.4), "size": 0.64, "bed": 0.5},
	{"at": Vector3(-4.6, 0.0, 2.3), "size": 0.54, "bed": 0.42},
	{"at": Vector3(4.8, 0.0, 2.2), "size": 0.52, "bed": 0.42},
	{"at": Vector3(-8.0, 0.0, -5.4), "size": 1.45, "aim": 0.78},
	{"at": Vector3(8.0, 0.0, -5.2), "size": 1.4, "aim": 0.78},
	{"at": Vector3(-6.3, 0.0, -0.6), "size": 0.68, "bed": 0.5},
	{"at": Vector3(6.4, 0.0, -0.3), "size": 0.66, "bed": 0.5},
	{"at": Vector3(1.7, 0.0, 2.7), "size": 0.5, "bed": 0.42}]
## Where the party stands to look at the vein, in this node's space (the stage's home, seen
## from where the vein is set down in the room).
const VIEW := Vector3(0.0, 2.1, 10.5)
const TONES: Dictionary = {"rich": Color("fff1a6"), "bright": Color("ffcf5a"), "glint": Color("8fd0ff"), "dull": Color("a09080"), "key": Color("9a7bff"), "shard": Color("c9b8ff")}
const SPARKS: Dictionary = {"rich": 14, "bright": 9, "glint": 5, "dull": 2, "key": 3, "shard": 3}
const CRYSTALS: Dictionary = {"rich": 5, "bright": 3, "glint": 2, "dull": 0, "key": 0, "shard": 0}
## The rocks that glow like the key rock: a swell and a fade, then plain rock; lit steadily once
## cracked, a thing stuck fast inside (the key rock's keystone, the shard rock's piece).
const HELD: Array = ["key", "shard"]
## The key rock (docs/RUN_SHAPE.md "Keystones and laws", the owner's KT4): dull rock that
## breathes a void glow, a swell and a fade this many seconds long with so many seconds of
## plain rock between. The gold and blue glows breathe too, slower and softer (KT_ALL), so the
## violet one does not stand out by being the only one that moves.
const KEY_SWELL := 1.1
const KEY_REST := Vector2(4.0, 6.0)
const BREATH := Vector2(5.5, 8.0)
const BREATH_LOW := 0.55

var hazard: bool = false
## Whether the smaller rock is laid: a search for a layout of the blocks can do without it.
var rubble: bool = true
## The poster look: the outcrop is the room's own rock, banded (room_look.gd).
var _rock: Material
## The color of the rock a keystone's crust is drawn in: the boulders' own.
var _crust_tone: Color = Color("8a7866")
var _noise := FastNoiseLite.new()
var _spots: Array = []
## Each boulder, and where its seam was found on its near face.
var _blocks: Array = []
var _points: Array = []
## The smaller rock: the shoulders leaning on the blocks and the chips lying between them.
var _rubble: Array = []
var _clock: float = 0.0
## The places this outcrop has rocks at: the six of a vein, and a motherlode's rich seams
## after them, each {at, size}.
var _layout: Array = SPOTS
## The room's own floor, so no block of rock is left hanging in the air over a dip in it.
var _ground: Callable = Callable()

func build(biome: Dictionary, spots: Array, seed_value: int, is_hazard: bool, ground: Callable = Callable(), layout: Array = []) -> void:
	## `layout` lays the rocks out as given ({at, size} a spot) instead of as the count of
	## spots decides: the search for LODE uses it.
	hazard = is_hazard
	_ground = ground
	## A plain vein, laid as SPOTS has it (or the few of them): it has its mounds.
	var plain: bool = layout.is_empty() and spots.size() <= SPOTS.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.6
	_layout = []
	if not layout.is_empty():
		for lie in layout:
			_layout.append(lie)
	elif spots.size() < SPOTS.size():
		for at in FEW.get(spots.size(), []):
			_layout.append(SPOTS[int(at)])
	elif spots.size() == SPOTS.size():
		for lie in SPOTS:
			_layout.append(lie)
	else:
		## A motherlode: the six laid out again to leave its rich seams room, and as many of
		## those as the rock has, which of the five being the room's own choice.
		for lie in LODE.slice(0, SPOTS.size()):
			_layout.append(lie)
		var seams: Array = LODE.slice(SPOTS.size())
		for n in range(seams.size() - 1, 0, -1):
			var swap: int = rng.randi_range(0, n)
			var held: Dictionary = seams[n]
			seams[n] = seams[swap]
			seams[swap] = held
		for lie in seams.slice(0, spots.size() - SPOTS.size()):
			_layout.append(lie)
	## More spots than places (nothing digs so many): the rest against the far wall.
	while _layout.size() < spots.size():
		var nth: int = _layout.size() - LODE.size()
		_layout.append({"at": Vector3(9.0 * (1.0 if nth % 2 == 0 else -1.0), 0.0, -7.0 + float(nth) * 1.5), "size": 1.0})
	_rock = RoomLook.cel(biome, "rock")
	var rock: Color = Color(biome.rock).lightened(0.12)
	var dark: Color = Color(biome.rock_dark)
	## The keystone's crust is the boulders' own rock (`_crust_cells`).
	_crust_tone = rock.lerp(dark, 0.2)
	for lie in _layout:
		_bed(_block(rng, rock, dark, float(lie.size)), lie)
	if rubble:
		_shoulders(rock, dark, rng)
		_foot(biome, rng)
		if plain:
			_mounds(rock, dark, rng)
	## A work lamp hung over the scatter, so the rock can be read; a motherlode's reaches
	## the seams out by the walls.
	var lamp := OmniLight3D.new()
	## In the room's lamp color (it was the old warm key): a work lamp in another hue banded
	## the rock in a muddy third color.
	lamp.light_color = RoomLook.lamp(biome, Color(biome.key).lerp(Color("ffd9a8"), 0.5))
	lamp.light_energy = 2.2
	lamp.omni_range = 13.0 if _layout.size() <= SPOTS.size() else 16.0
	lamp.position = Vector3(0.0, 4.6, 2.4)
	lamp.shadow_enabled = false
	add_child(lamp)
	for index in range(_layout.size()):
		var spot: Dictionary = spots[index] if index < spots.size() else {"glint": "dull"}
		_spots.append(_nodule(index, str(spot.get("glint", "dull")), rng, spot.get("tone", null)))

func _mounds(rock: Color, dark: Color, rng: RandomNumberGenerator) -> void:
	## The low scree in the gaps (MOUNDS): a handful of small flat dark pieces to a mound,
	## scattered in an oval about its place. Off the line to every seam, like the chips, and
	## counted with the smaller rock, so `seam_clear` reckons with it.
	for mound in MOUNDS:
		var size: float = float(mound.size)
		for _piece in range(int(mound.n)):
			var piece := MeshInstance3D.new()
			piece.mesh = Lowpoly.rock(rng, rock.lerp(dark, MOUND_DARK), 0.3, Vector3(1.0, MOUND_FLAT, 1.0))
			piece.material_override = _rock
			var small: float = size * rng.randf_range(0.22, 0.5)
			piece.scale = Vector3.ONE * small
			piece.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
			var lying := func() -> Vector3:
				var angle: float = rng.randf() * TAU
				var out: float = size * sqrt(rng.randf())
				var at: Vector3 = Vector3(mound.at) + Vector3(cos(angle) * out, 0.0, sin(angle) * out * 0.7)
				return at + Vector3(0.0, _floor_at(at) + small * 0.2, 0.0)
			if _settle(piece, 6, lying):
				piece.set_meta("mound", true)
				add_child(piece)
				_rubble.append(piece)
			else:
				piece.free()

func mounds() -> Array:
	## The pieces of the mounds that were laid (a plain vein's; a motherlode has none).
	return _rubble.filter(func(piece: Node) -> bool: return is_instance_valid(piece) and piece.has_meta("mound"))

func layout() -> Array:
	## Where the rocks lie, each {at, size} in this node's space, in the order of the spots.
	return _layout.duplicate(true)

func _lie(index: int) -> Dictionary:
	return _layout[clampi(index, 0, _layout.size() - 1)] if not _layout.is_empty() else SPOTS[0]

func _floor_at(at: Vector3) -> float:
	## How high the room's floor is under a point, in this node's own space.
	if not _ground.is_valid():
		return 0.0
	return float(_ground.call(position.x + at.x, position.z + at.z)) - position.y

func _rest(lie: Dictionary) -> Vector3:
	## Where a block lies at its place on the floor: bedded into it rather than balanced on
	## it, because a block of rock that has fallen sits in the ground it landed in, and as
	## deep as its lie says (`bed`, in its own size).
	var at: Vector3 = lie.at
	return at + Vector3(0.0, _floor_at(at) + float(lie.size) * float(lie.get("bed", 0.64)), 0.0)

func _block(rng: RandomNumberGenerator, rock: Color, dark: Color, size: float) -> MeshInstance3D:
	## One block of rock, its own shape and size and turned its own way, not yet put anywhere.
	var block := MeshInstance3D.new()
	block.mesh = Lowpoly.rock(rng, rock.lerp(dark, rng.randf_range(0.0, 0.3)), JITTER, Vector3(1.0, 0.82, 0.95))
	block.material_override = _rock
	block.scale = Vector3.ONE * size
	block.rotation = Vector3(rng.randf_range(-TILT, TILT), rng.randf() * TAU, rng.randf_range(-TILT, TILT))
	return block

func _bed(block: MeshInstance3D, lie: Dictionary) -> void:
	## Sets a block down at its place and finds its seam.
	block.position = _rest(lie)
	add_child(block)
	_blocks.append(block)
	_points.append(_seam_of(block, lie))

func _in_face(piece: Node3D) -> Transform3D:
	## A piece's transform in this node's space, wherever it hangs under it (or nowhere yet).
	var xform: Transform3D = piece.transform
	var up: Node = piece.get_parent()
	while up != null and up != self and up is Node3D:
		xform = (up as Node3D).transform * xform
		up = up.get_parent()
	return xform

func _hit(piece: MeshInstance3D, toward: Vector3) -> float:
	## How far from the party's eye a line from it meets this rock, or INF. A rock nowhere near
	## the line is known for one by its reach, without a look at its faces.
	var xform: Transform3D = _in_face(piece)
	var reach: float = float(piece.get_meta("reach", 0.0))
	if reach <= 0.0:
		var box: AABB = piece.mesh.get_aabb()
		reach = Vector3(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.y), absf(box.end.y)),
			maxf(absf(box.position.z), absf(box.end.z))).length()
		piece.set_meta("reach", reach)
	var scale: Vector3 = xform.basis.get_scale()
	reach *= maxf(scale.x, maxf(scale.y, scale.z))
	var along: float = (xform.origin - VIEW).dot(toward)
	if along < -reach or (VIEW + toward * maxf(along, 0.0)).distance_to(xform.origin) > reach + 0.01:
		return INF
	var faces: PackedVector3Array = piece.mesh.get_faces()
	var nearest: float = INF
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(VIEW, toward, xform * faces[i], xform * faces[i + 1], xform * faces[i + 2])
		if hit != null:
			nearest = minf(nearest, VIEW.distance_to(hit))
	return nearest

func _clear(to: Vector3, rocks: Array, spheres: Array) -> bool:
	## Whether the line from the party's eye to a point meets none of these rocks and none of
	## these spheres ({at, r}) on the way there.
	var toward: Vector3 = to - VIEW
	var length: float = toward.length()
	if length <= 0.001:
		return true
	toward /= length
	for rock in rocks:
		if _hit(rock, toward) < length - 0.05:
			return false
	for sphere in spheres:
		var along: float = clampf((Vector3(sphere.at) - VIEW).dot(toward), 0.0, length - 0.05)
		if (VIEW + toward * along).distance_to(Vector3(sphere.at)) < float(sphere.r):
			return false
	return true

func seam_clear(index: int) -> bool:
	## Whether the party sees this spot's seam past every other rock on the floor: no other
	## block, no shoulder or chip, and no other seam's lump stands on the line from where
	## they look to it.
	if index < 0 or index >= _points.size():
		return false
	var rocks: Array = []
	for i in range(_blocks.size()):
		if i != index:
			rocks.append(_blocks[i])
	rocks.append_array(_rubble)
	for i in range(_spots.size()):
		if i != index and is_instance_valid(_spots[i].lump):
			rocks.append(_spots[i].lump)
	return _clear(_points[index], rocks, [])

func _settle(piece: MeshInstance3D, tries: int, place: Callable) -> bool:
	## Finds a piece of smaller rock a place off the line to every seam, trying so many that
	## `place` offers. False when none of them was.
	for _try in range(tries):
		piece.position = place.call()
		if _points.all(func(point: Vector3) -> bool: return _clear(point, [piece], [])):
			return true
	return false

func _shoulders(rock: Color, dark: Color, rng: RandomNumberGenerator) -> void:
	## A shoulder of smaller rock leaning on each block, so no block is a lone egg on the
	## floor, and small enough that it is never taken for one of the rocks to strike. Behind it or to its sides, never in front where the seam is, and never on
	## the line to anybody's seam: drawn again until it is off them all, or left out.
	for lie in _layout:
		var size: float = float(lie.size)
		for _lean in range(SHOULDERS):
			var shoulder := MeshInstance3D.new()
			shoulder.mesh = Lowpoly.rock(rng, rock.lerp(dark, 0.35), 0.46, Vector3(1.0, 0.7, 1.0))
			shoulder.material_override = _rock
			var small: float = size * rng.randf_range(0.34, 0.52) * SHOULDER
			shoulder.scale = Vector3.ONE * small
			shoulder.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
			var lean := func() -> Vector3:
				var angle: float = rng.randf_range(PI * 0.95, TAU + PI * 0.05)
				var beside := Vector3(cos(angle) * size * 0.95, 0.0, sin(angle) * size * 0.95)
				return Vector3(lie.at) + beside + Vector3(0.0, _floor_at(Vector3(lie.at) + beside) + small * 0.5, 0.0)
			if _settle(shoulder, 8, lean):
				add_child(shoulder)
				_rubble.append(shoulder)
			else:
				shoulder.free()

func _foot(biome: Dictionary, rng: RandomNumberGenerator) -> void:
	## Chips and splinters lying between the blocks, so they read as rock that came down
	## rather than props set out on the floor. Off the line to every seam, like the shoulders.
	for i in range(CHIPS if not _layout.is_empty() else 0):
		var scale: float = rng.randf_range(0.14, 0.34) * CHIP
		var chip := MeshInstance3D.new()
		chip.mesh = Lowpoly.rock(rng, Color(biome.rock).lightened(0.06), 0.42, Vector3(1.0, 0.7, 1.0))
		chip.material_override = _rock
		chip.scale = Vector3.ONE * scale
		chip.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
		var lie: Dictionary = _layout[i % _layout.size()]
		var lying := func() -> Vector3:
			var beside := Vector3(rng.randf_range(-1.5, 1.5), 0.0, rng.randf_range(-1.2, 1.5))
			return Vector3(lie.at) + beside + Vector3(0.0, _floor_at(Vector3(lie.at) + beside) + scale * 0.3, 0.0)
		if _settle(chip, 6, lying):
			add_child(chip)
			_rubble.append(chip)
		else:
			chip.free()

func _glowing(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color.lightened(0.1)
	m.roughness = 0.15
	m.metallic = 0.3
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func spot_point(index: int) -> Vector3:
	## The seam in a boulder's near face, in this node's space: where the pick goes in.
	if index >= 0 and index < _points.size():
		return _points[index]
	var lie: Dictionary = _lie(index)
	var size: float = float(lie.size)
	return Vector3(lie.at) + Vector3(0.0, _floor_at(lie.at) + size * 0.78, size * 0.78)

func _seam_of(block: MeshInstance3D, lie: Dictionary) -> Vector3:
	## Where a line from the party's eye to the middle of a boulder first meets that boulder:
	## the seam sits on the face actually turned to them, a hand's width proud of it, so no
	## bulge of its own rock can stand in front of it.
	var size: float = float(lie.size)
	var aim: Vector3 = Vector3(lie.at) + Vector3(0.0, _floor_at(lie.at) + size * float(lie.get("aim", 0.72)), 0.0)
	var toward: Vector3 = (aim - VIEW).normalized()
	var nearest: float = _hit(block, toward)
	if nearest == INF:
		return Vector3(lie.at) + Vector3(0.0, _floor_at(lie.at) + size * 0.78, size * 0.78)
	return VIEW + toward * (nearest - 0.12)

func _nodule(index: int, glint: String, rng: RandomNumberGenerator, own_tone: Variant = null) -> Dictionary:
	var holder := Node3D.new()
	holder.position = spot_point(index)
	add_child(holder)
	var tone: Color = TONES.get(glint, TONES.dull)
	## A shard rock glows in its own stone's color.
	if glint == "shard" and own_tone is Color:
		tone = own_tone
	var rich: bool = glint == "rich"
	## The lump and its crystal keep in proportion to the rock they are in: a motherlode's
	## near rocks are small.
	var fit: float = clampf(float(_lie(index).size) / 0.86, 0.6, 1.0)
	var lump := MeshInstance3D.new()
	lump.mesh = Lowpoly.rock(rng, Color("6a5a4a").lerp(tone, 0.3 if rich else 0.15), 0.32, Vector3(1.0, 0.85, 0.6))
	lump.material_override = _rock
	lump.scale = Vector3.ONE * 0.46 * fit
	holder.add_child(lump)
	var crystals: Array = []
	## The crystal breaking through: a rich seam's is bigger, more of it, and lit harder.
	for c in range(int(CRYSTALS.get(glint, 0))):
		var shard := MeshInstance3D.new()
		shard.mesh = Lowpoly.crystal(rng, tone, (0.09 if rich else 0.07) * fit, (rng.randf_range(0.4, 0.62) if rich else rng.randf_range(0.3, 0.5)) * fit)
		shard.material_override = _glowing(tone, 2.4 if rich else (1.6 if glint == "bright" else 1.0))
		var spread: float = (0.24 if rich else 0.2) * fit
		shard.position = Vector3(rng.randf_range(-spread, spread), rng.randf_range(-0.12, 0.2) * fit, 0.18 * fit)
		shard.rotation = Vector3(PI * 0.5 + rng.randf_range(-0.6, 0.3), 0, rng.randf_range(-0.8, 0.8))
		holder.add_child(shard)
		crystals.append(shard)
	var sparks: Array = []
	for s in range(int(SPARKS.get(glint, 2))):
		var spark := Sprite3D.new()
		spark.texture = DeepUi.glow_texture()
		spark.shaded = false
		spark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spark.pixel_size = (0.26 if rich else (0.22 if glint != "dull" else 0.12)) / 64.0
		spark.modulate = Color(tone.lightened(0.4), 0.0)
		var wide: float = 0.5 if rich else 0.45
		spark.position = Vector3(rng.randf_range(-wide, wide), rng.randf_range(-0.35, 0.4), 0.3)
		holder.add_child(spark)
		sparks.append({"node": spark, "phase": rng.randf() * TAU, "rate": rng.randf_range(1.5, 3.5)})
	var light := OmniLight3D.new()
	light.light_color = tone
	light.light_energy = 1.5 if rich else (0.9 if glint == "bright" else (0.45 if glint == "glint" else (1.5 if glint in HELD else 0.0)))
	light.omni_range = 2.6 if rich or glint in HELD else 1.8
	light.position = Vector3(0, 0, 0.6)
	light.shadow_enabled = false
	holder.add_child(light)
	## The key rock's glow hangs in the air round it as the rich rocks' does, in the Rift's violet;
	## the shard rock's in its stone's color.
	var halo: Sprite3D = null
	if glint in HELD:
		halo = Sprite3D.new()
		halo.texture = DeepUi.glow_texture()
		halo.shaded = false
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.pixel_size = 2.3 * fit / 64.0
		halo.modulate = Color(tone, 0.0)
		halo.position = Vector3(0, 0.05, 0.34)
		holder.add_child(halo)
	return {"holder": holder, "lump": lump, "crystals": crystals, "sparks": sparks, "light": light, "glint": glint, "base": light.light_energy, "tone": tone,
		"hover": false, "open": true, "taken": false, "hole": null, "halo": halo, "cracked": false, "key": null,
		"crust": {}, "shown": -1.0, "target": 0.0, "held": 0, "due_key": null, "due_hollow": null, "picture": null,
		"breath": rng.randf() * TAU, "period": rng.randf_range(BREATH.x, BREATH.y), "began": -100.0, "next": 1.4, "rest": rng.randf_range(KEY_REST.x, KEY_REST.y)}

func spot_node(index: int) -> Node3D:
	return _spots[index].holder if index >= 0 and index < _spots.size() else null

func collapse(fx: Node3D) -> float:
	## The rock is spent: it settles into the floor in its own dust and the way on is clear.
	## Returns how long it takes.
	var seconds: float = 1.1
	if fx != null and is_instance_valid(fx):
		for lie in _layout:
			fx.puff(global_position + Vector3(lie.at) + Vector3(0, 0.8, 0.6), Color("8a7a66"), 10, 1.4, 2.0, 0.5)
		fx.shards(global_position + Vector3(0, 1.4, 0.8), Color("8d8479"), 14, 3.5, 0.16, 1.2)
	DeepAudio.play("crumble", {"volume": 0.9})
	DeepAudio.play("cave_rumble", {"volume": 0.5})
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position:y", position.y - HEIGHT - 0.6, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "rotation:x", -0.12, seconds)
	tween.chain().tween_callback(queue_free)
	return seconds * 0.8

func set_open(index: int, open: bool) -> void:
	## Whether the party's pick can still go in here: a closed spot's sparkle goes dim.
	if index >= 0 and index < _spots.size():
		_spots[index].open = open

func set_hover(index: int) -> void:
	for i in range(_spots.size()):
		_spots[i].hover = i == index

func is_taken(index: int) -> bool:
	return index >= 0 and index < _spots.size() and bool(_spots[index].taken)

func hollow(index: int, finder: Color) -> void:
	## A struck spot: the lump is gone, and a dark hole with a trace of the finder's color in it.
	if index < 0 or index >= _spots.size() or bool(_spots[index].taken):
		return
	var spot: Dictionary = _spots[index]
	if int(spot.get("held", 0)) > 0:
		## A pick is still on its way down to this rock: it opens when the blow lands (`strike`).
		spot.due_hollow = finder
		return
	spot.taken = true
	## A keystone freed by the last swing comes out of the rock whole, toward the party, and is
	## gone into the card that asks the party about it.
	var key: Variant = spot.get("key", null)
	if key != null and is_instance_valid(key):
		_free_key(spot, key)
		key = null
	for part in [spot.lump, key, spot.get("halo", null), spot.get("hole", null)] + spot.crystals:
		if part != null and is_instance_valid(part):
			part.queue_free()
	spot.halo = null
	spot.key = null
	for spark in spot.sparks:
		if is_instance_valid(spark.node):
			spark.node.queue_free()
	spot.sparks = []
	var holder: Node3D = spot.holder
	var hole := MeshInstance3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = index * 31 + 7
	hole.mesh = Lowpoly.rock(rng, Color("0c0a09"), 0.25, Vector3(1.0, 0.8, 0.35))
	var dark := StandardMaterial3D.new()
	dark.vertex_color_use_as_albedo = true
	## The hole's rock is near black only when read as sRGB; otherwise it comes out a washed brown.
	dark.vertex_color_is_srgb = true
	dark.roughness = 1.0
	dark.emission_enabled = true
	## Only a trace of the finder's color: any brighter and a spent hole read as a gold or blue
	## lump, the legend's "bright" and "glint", and looked like the best spot left to strike.
	dark.emission = finder.lerp(Color("2a2622"), 0.5)
	dark.emission_energy_multiplier = 0.08
	hole.material_override = dark
	hole.scale = Vector3.ONE * 0.4
	hole.position = Vector3(0, 0, -0.12)
	holder.add_child(hole)
	spot.hole = hole
	var light: OmniLight3D = spot.light
	light.light_color = finder
	spot.base = 0.15
	spot.glint = "taken"

func key_spot() -> int:
	## Which rock is the key rock, or -1.
	for i in range(_spots.size()):
		if str(_spots[i].glint) == "key":
			return i
	return -1

func glow_now(index: int) -> void:
	## The key rock's glow, begun this moment (a screenshot's handle on it).
	if index >= 0 and index < _spots.size():
		_spots[index].began = _clock
		_spots[index].next = _clock + float(_spots[index].rest)

func glint_of(index: int) -> String:
	## How a rock shows itself ("shard", "key", "taken"...): a suite's handle on it.
	return str(_spots[index].glint) if index >= 0 and index < _spots.size() else ""

func tone_of(index: int) -> Color:
	## The color a rock glows in (a shard rock's is its stone's): a suite's handle on it.
	return Color(_spots[index].get("tone", TONES.dull)) if index >= 0 and index < _spots.size() else Color.BLACK

func is_cracked(index: int) -> bool:
	return index >= 0 and index < _spots.size() and bool(_spots[index].get("cracked", false))

## The keystone in its cracked rock (playtest, December 9, 2026: "it should start out more
## engrained in the rock, and it should become progressively more exposed as each hit lands"):
## it comes out of the rock under a crust of the rock's own facets, a glimpse of it through a
## crack at the swing that cracks it, a few more facets knocked off by every swing after, and
## all of it on the last, which frees it (`hollow`). CRUST_CELLS facets over it; the share of
## them gone at the first swing; their colors; how far it starts sunk into the dark of the rock.
const CRUST_CELLS := 14
const CRUST_GLIMPSE := 0.18
const CRUST_ROCK := Color("6c5f57")
const CRUST_TINT := Color("4d4366")
const CRUST_INK := Color("17121c")
const KEY_SUNK := 0.08
const KEY_SMALL := 0.9
## How open the dark round it is at the first swing (0.5 once it is out).
const HOLE_SHUT := 0.22

func hold(index: int) -> void:
	## A pick is on its way down to this rock: what the state says happened to it waits for the
	## blow to land (`strike`), so a crack, a chunk knocked away or a keystone freed is seen to
	## be the pick's doing and not the rock's.
	if index >= 0 and index < _spots.size():
		_spots[index].held = int(_spots[index].get("held", 0)) + 1

func crack(index: int, stone: Texture2D, picture: Image = null) -> void:
	## The key rock cracked open (its first swing): the lump is gone, and the keystone stands in
	## the dark of the rock, lit from then on, still held fast under its crust (`expose`).
	## `stone` is its drawing (view/run/keystone_marks.gd), `picture` the image it was baked from.
	if index < 0 or index >= _spots.size() or bool(_spots[index].taken) or bool(_spots[index].get("cracked", false)):
		return
	var spot: Dictionary = _spots[index]
	spot.cracked = true
	spot.picture = picture
	if int(spot.get("held", 0)) > 0:
		spot.due_key = stone
		return
	_open_crack(index, stone)

func expose(index: int, share: float, at_once: bool = false) -> void:
	## How much of the keystone the swings have knocked free, 0 just cracked to 1 all but out.
	## Played as chunks falling off it, unless `at_once` (a room built again round a rock
	## already worked) or a pick still on its way down (it lands first).
	if index < 0 or index >= _spots.size() or bool(_spots[index].taken):
		return
	var spot: Dictionary = _spots[index]
	spot.target = maxf(float(spot.get("target", 0.0)), clampf(share, 0.0, 1.0))
	if int(spot.get("held", 0)) == 0 and spot.get("key", null) != null:
		_uncover(spot, not at_once)

func exposed(index: int) -> float:
	## How much of the keystone shows now (-1 before it has cracked): a screenshot's handle on it.
	return float(_spots[index].get("shown", -1.0)) if index >= 0 and index < _spots.size() else -1.0

func crust_left(index: int) -> int:
	## How many of the keystone's crust facets are still on it (a screenshot's handle on it).
	if index < 0 or index >= _spots.size():
		return 0
	var crust: Dictionary = _spots[index].get("crust", {})
	var shown: float = float(_spots[index].get("shown", -1.0))
	if crust.is_empty() or shown < 0.0 or shown >= 1.0:
		return 0
	var cells: int = crust.order.size()
	return cells - clampi(int(round(lerpf(CRUST_GLIMPSE, 1.0, shown) * float(cells))), 1, cells)

func _open_crack(index: int, stone: Texture2D) -> void:
	var spot: Dictionary = _spots[index]
	for part in [spot.lump] + spot.crystals:
		if is_instance_valid(part):
			part.queue_free()
	var holder: Node3D = spot.holder
	var fit: float = clampf(float(_lie(index).size) / 0.86, 0.6, 1.0)
	var hole := MeshInstance3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = index * 31 + 11
	hole.mesh = Lowpoly.rock(rng, Color("0c0a09"), 0.25, Vector3(1.0, 0.9, 0.35))
	var dark := StandardMaterial3D.new()
	dark.vertex_color_use_as_albedo = true
	dark.vertex_color_is_srgb = true
	dark.roughness = 1.0
	dark.emission_enabled = true
	dark.emission = Color(spot.get("tone", TONES.key)).lerp(Color("14101f"), 0.6)
	dark.emission_energy_multiplier = 0.12
	hole.material_override = dark
	hole.scale = Vector3.ONE * 0.5 * fit
	hole.position = Vector3(0, 0, -0.1)
	holder.add_child(hole)
	spot.hole = hole
	if stone != null:
		## Turned to where the party stands and leaning, as a thing wedged in rock lies.
		var key := Sprite3D.new()
		key.texture = stone
		key.shaded = false
		key.pixel_size = 1.0 * fit / float(maxi(1, stone.get_width()))
		key.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var home := Vector3(0, 0.04, 0.2)
		holder.add_child(key)
		var toward: Vector3 = (VIEW - (holder.position + home)).normalized()
		key.basis = Basis.looking_at(-toward, Vector3.UP).rotated(toward, -0.42)
		key.set_meta("home", home)
		key.set_meta("toward", toward)
		key.set_meta("fit", fit)
		spot.key = key
		## Its crust: facets of rock drawn over it, cracked open as the swings land.
		spot.crust = _crust_cells(spot.get("picture", null), stone, index, _crust_tone)
		spot.shown = -1.0
		_uncover(spot, false)

func _uncover(spot: Dictionary, played: bool) -> void:
	## Brings the keystone to `spot.target`: as many of its crust's facets knocked off as the
	## swings have earned, and the keystone a little nearer the light.
	var key: Variant = spot.get("key", null)
	if key == null or not is_instance_valid(key):
		return
	var share: float = clampf(float(spot.get("target", 0.0)), 0.0, 1.0)
	if share <= float(spot.get("shown", -1.0)) + 0.0001:
		return
	spot.shown = share
	var sprite: Sprite3D = key
	var home: Vector3 = sprite.get_meta("home", sprite.position)
	var toward: Vector3 = sprite.get_meta("toward", Vector3.BACK)
	var fit: float = float(sprite.get_meta("fit", 1.0))
	sprite.texture = _crusted(spot.get("crust", {}), share)
	var place: Vector3 = home - toward * KEY_SUNK * fit * (1.0 - share)
	var size: float = lerpf(KEY_SMALL, 1.0, share)
	## The dark of the rock opens round it as it comes out: just a crack behind it at first.
	var hole: Variant = spot.get("hole", null)
	var opening: Vector3 = Vector3.ONE * lerpf(HOLE_SHUT, 0.5, share) * fit
	if not played:
		sprite.position = place
		sprite.scale = Vector3.ONE * size
		if hole != null and is_instance_valid(hole):
			(hole as Node3D).scale = opening
		return
	if hole != null and is_instance_valid(hole):
		(hole as Node3D).create_tween().tween_property(hole, "scale", opening, 0.3)
	## A knock: it jolts as the facets come off and settles a little further out.
	sprite.scale = Vector3.ONE * size * 1.1
	var tween := sprite.create_tween().set_parallel(true)
	tween.tween_property(sprite, "position", place, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", Vector3.ONE * size, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _free_key(spot: Dictionary, key: Sprite3D) -> void:
	## The last swing: the crust is gone and the keystone comes out of the rock whole, up and
	## toward the party, bright, and fades into the card that asks about it.
	var toward: Vector3 = key.get_meta("toward", Vector3.BACK)
	var home: Vector3 = key.get_meta("home", key.position)
	var crust: Dictionary = spot.get("crust", {})
	if crust.has("plain"):
		key.texture = crust.plain
	spot.shown = 1.0
	var tween := key.create_tween().set_parallel(true)
	tween.tween_property(key, "position", home + toward * 0.5 + Vector3.UP * 0.35, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(key, "scale", Vector3.ONE * 1.2, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(key, "modulate", Color(1.4, 1.35, 1.6, 1.0), 0.2)
	tween.chain().tween_property(key, "modulate:a", 0.0, 0.45).set_delay(0.25)
	tween.chain().tween_callback(key.queue_free)

static func _crust_cells(picture: Image, stone: Texture2D, index: int, tone: Color = CRUST_ROCK) -> Dictionary:
	## The crust laid over a keystone's drawing: its pixels shared out among CRUST_CELLS facets
	## (the nearest of so many points strewn over it), each facet's own shade of rock, the ink
	## between them, and the order they come off in: first a crack across the keystone, then
	## outward from it. Worked out once a rock; each swing only paints it again (`_crusted`).
	## The image the drawing was baked from; read back from the texture only when there is none.
	var source: Image = picture if picture != null else (stone.get_image() if stone != null else null)
	if source == null or source.is_empty():
		return {}
	var base: Image = source.duplicate()
	if base.is_compressed():
		base.decompress()
	base.clear_mipmaps()
	base.convert(Image.FORMAT_RGBA8)
	var w: int = base.get_width()
	var h: int = base.get_height()
	var rng := RandomNumberGenerator.new()
	rng.seed = index * 97 + 13
	## Where the drawing is: the facets are strewn over it, not over the empty corners.
	var lo := Vector2(w, h)
	var hi := Vector2.ZERO
	for y in range(h):
		for x in range(w):
			if base.get_pixel(x, y).a > 0.1:
				lo = Vector2(minf(lo.x, x), minf(lo.y, y))
				hi = Vector2(maxf(hi.x, x), maxf(hi.y, y))
	if hi.x <= lo.x or hi.y <= lo.y:
		return {}
	var points: Array = []
	var across: int = 4
	var down: int = int(ceil(float(CRUST_CELLS) / float(across)))
	for row in range(down):
		for col in range(across):
			if points.size() >= CRUST_CELLS:
				break
			var cell := Vector2((float(col) + rng.randf_range(0.2, 0.8)) / float(across), (float(row) + rng.randf_range(0.2, 0.8)) / float(down))
			points.append(lo + (hi - lo) * cell)
	## The crack the first swing opens: a line through the middle, leaning as the keystone does.
	var middle: Vector2 = (lo + hi) * 0.5
	var along := Vector2(cos(-0.7), sin(-0.7))
	var order: Array = range(points.size())
	var off: Dictionary = {}
	for i in order:
		var v: Vector2 = Vector2(points[i]) - middle
		off[i] = absf(v.x * along.y - v.y * along.x) + rng.randf_range(0.0, float(w) * 0.06)
	order.sort_custom(func(a: int, b: int) -> bool: return float(off[a]) < float(off[b]))
	var owner := PackedInt32Array()
	owner.resize(w * h)
	var seam := PackedByteArray()
	seam.resize(w * h)
	for y in range(h):
		for x in range(w):
			var at: int = y * w + x
			if base.get_pixel(x, y).a <= 0.02:
				owner[at] = -1
				continue
			var best: float = INF
			var next: float = INF
			var who: int = 0
			for i in range(points.size()):
				var d: float = Vector2(x, y).distance_to(points[i])
				if d < best:
					next = best
					best = d
					who = i
				elif d < next:
					next = d
			owner[at] = who
			seam[at] = 1 if next - best < 1.6 else 0
			## The keystone's own outline (a pixel or two in from its edge) stays: the crust lies
			## inside it, so its shape still reads.
			for step in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
				var nx: int = clampi(x + step.x, 0, w - 1)
				var ny: int = clampi(y + step.y, 0, h - 1)
				if base.get_pixel(nx, ny).a <= 0.02:
					seam[at] = 2
					break
	var shades: Array = []
	for i in range(points.size()):
		## Each facet its own shade, lit from the top left as the boulders' faces are.
		var lit: float = 0.12 - 0.22 * ((Vector2(points[i]) - lo).dot(Vector2(0.6, 0.8)) / maxf(1.0, (hi - lo).length()))
		shades.append(tone.lerp(CRUST_TINT, 0.12).lightened(clampf(lit + rng.randf_range(-0.06, 0.06), -0.3, 0.3)))
	var plain := ImageTexture.create_from_image(base)
	return {"base": base, "w": w, "h": h, "owner": owner, "seam": seam, "order": order, "shades": shades, "plain": plain, "made": {}}

static func _crusted(crust: Dictionary, share: float) -> Texture2D:
	## The keystone with as much of its crust still on it as `share` leaves (0 just cracked:
	## a glimpse through the crack; 1: none).
	if crust.is_empty():
		return null
	var order: Array = crust.order
	var gone: int = clampi(int(round(lerpf(CRUST_GLIMPSE, 1.0, share) * float(order.size()))), 1, order.size())
	if gone >= order.size():
		return crust.plain
	var made: Dictionary = crust.made
	if made.has(gone):
		return made[gone]
	var open: Dictionary = {}
	for n in range(gone):
		open[int(order[n])] = true
	var base: Image = crust.base
	var image: Image = base.duplicate()
	var w: int = int(crust.w)
	var owner: PackedInt32Array = crust.owner
	var seam: PackedByteArray = crust.seam
	var shades: Array = crust.shades
	for y in range(int(crust.h)):
		for x in range(w):
			var at: int = y * w + x
			var who: int = owner[at]
			if who < 0:
				continue
			var was: Color = base.get_pixel(x, y)
			if open.has(who) or seam[at] == 2:
				## The keystone itself, and its outline; where its crust still stands next to it,
				## the broken edge.
				if seam[at] == 1 and _crust_beside(owner, open, x, y, w, int(crust.h)):
					image.set_pixel(x, y, Color(CRUST_INK, was.a))
				continue
			var rock: Color = CRUST_INK if seam[at] == 1 else shades[who]
			image.set_pixel(x, y, Color(rock, was.a))
	image.generate_mipmaps()
	var built := ImageTexture.create_from_image(image)
	made[gone] = built
	return built

static func _crust_beside(owner: PackedInt32Array, open: Dictionary, x: int, y: int, w: int, h: int) -> bool:
	## Whether a pixel on a seam has a facet still on beside it.
	for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + step.x
		var ny: int = y + step.y
		if nx < 0 or ny < 0 or nx >= w or ny >= h:
			continue
		var other: int = owner[ny * w + nx]
		if other >= 0 and not open.has(other):
			return true
	return false

func strike(index: int, fx: Node3D, heavy: bool) -> Vector3:
	## The pick goes in: the rock bursts, the lump is gone. Returns where the find comes out,
	## in world space. What waited for the blow (`hold`) happens now: the key rock's crack, the
	## chunks the swing knocked off its keystone, or the rock opened.
	if index < 0 or index >= _spots.size():
		return global_position
	var spot: Dictionary = _spots[index]
	var holder: Node3D = spot.holder
	## Out of the tree (a headless check) there is no world to burst in: the spot's own place.
	var at: Vector3 = holder.global_position + global_transform.basis.z * 0.3 if is_inside_tree() else holder.position
	var tone: Color = spot.get("tone", TONES.get(str(spot.glint), TONES.dull)) if str(spot.glint) != "taken" else TONES.get(str(spot.glint), TONES.dull)
	if fx != null and is_instance_valid(fx):
		fx.sparks(at, tone.lightened(0.3) if spot.glint != "dull" else Color("ffd8a0"), 40 if heavy else 22, 6.0, 0.6, 0.06)
		fx.shards(at, Color("8d8479"), 10 if heavy else 6, 3.2, 0.12, 1.0)
		fx.puff(at, Color("8a7a66"), 10, 0.9, 1.4, 0.4)
		fx.flash(at, tone, 5.0, 5.0, 0.3, 0.8)
	var tween := holder.create_tween()
	tween.tween_property(holder, "scale", Vector3.ONE * 1.25, 0.06)
	tween.tween_property(holder, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	if int(spot.get("held", 0)) > 0:
		spot.held = int(spot.held) - 1
	if int(spot.get("held", 0)) == 0:
		var due: Variant = spot.get("due_key", null)
		if due != null and not bool(spot.taken):
			spot.due_key = null
			_open_crack(index, due)
		elif spot.get("key", null) != null:
			_uncover(spot, true)
		var opened: Variant = spot.get("due_hollow", null)
		if opened != null:
			spot.due_hollow = null
			hollow(index, opened)
	return at

func _process(delta: float) -> void:
	_clock += delta
	for spot in _spots:
		var lit: float = 1.0 if bool(spot.open) else 0.35
		var hover: float = 1.0 if bool(spot.hover) else 0.0
		var holder: Node3D = spot.holder
		holder.scale = holder.scale.lerp(Vector3.ONE * (1.0 + 0.12 * hover), clampf(delta * 10.0, 0.0, 1.0))
		var light: OmniLight3D = spot.light
		var glint: String = str(spot.glint)
		## How far through its breath each glow is: the key rock a swell and a fade and then plain
		## rock for a few seconds (lit steadily once it has cracked); the gold and the blue a slow
		## rise and fall that never goes out; dull rock and a spent hole as they were.
		var breath: float = 0.85 + 0.15 * sin(_clock * 2.0)
		var height: float = 1.0
		if glint in HELD:
			if bool(spot.cracked):
				breath = 0.78 + 0.22 * sin(_clock * 2.4)
				height = 0.5
			else:
				if _clock >= float(spot.next):
					spot.began = _clock
					spot.next = _clock + KEY_SWELL + float(spot.rest)
				var through: float = (_clock - float(spot.began)) / KEY_SWELL
				breath = pow(sin(PI * through), 2.0) if through >= 0.0 and through <= 1.0 else 0.0
				height = breath
		elif glint in ["rich", "bright", "glint"]:
			breath = BREATH_LOW + (1.0 - BREATH_LOW) * (0.5 + 0.5 * sin(_clock * TAU / float(spot.period) + float(spot.breath)))
		light.light_energy = float(spot.base) * lit * (1.0 + 0.8 * hover) * breath
		var halo: Variant = spot.get("halo", null)
		if halo != null and is_instance_valid(halo):
			(halo as Sprite3D).modulate.a = 0.5 * breath * lit * (1.0 + 0.3 * hover)
		for spark in spot.sparks:
			var twinkle: float = maxf(0.0, sin(_clock * float(spark.rate) + float(spark.phase)))
			var shown: float = twinkle * lit * (0.55 if glint == "dull" else 1.0) * (1.0 + hover * 0.5)
			if glint in HELD:
				## A few pale glints, at the glow's height only.
				shown = (0.35 + 0.65 * twinkle) * lit * height * height
			elif glint != "dull" and glint != "taken":
				shown *= 0.5 + 0.5 * breath
			(spark.node as Sprite3D).modulate.a = shown
