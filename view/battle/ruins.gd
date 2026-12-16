extends RefCounted
## What Paragon left standing in its halls (docs/LORE.md, section 3; December 15, 2026). The
## mines are not mines: they are the buried halls of one city, and each was something. A room
## cut by chamber.gd is a rock vault with scatter; this dresses it with two or three set pieces
## of the hall it is in, so the Quarry reads as the first dig (cut blocks, a column still in
## the rock, a stair to a guard post), the Seeps as the waterworks, the Glass Veins as the
## glass halls, the Warrens as the gardens, the Furnace as the forges and the Hollow as the
## vault and the throne.
##
## A room's pieces are found their places before its props are stood (`survey`), so the props
## keep off them (`holds`, `aside`), and cut and hung after (`raise`): chamber.gd `plan` runs
## both. A piece is one mesh in the room's rock material (dressed stone, timber and iron are
## vertex colors of it, timber and iron in the room's navy as room_look.gd has them), and at
## most one more each for what glows (a few panes, the gold, a hearth's embers), for still
## water and for what runs: eight meshes a room at most. No collision, no lights.
##
## Where they stand (the owner, December 15, 2026: nothing standing alone in the middle of a
## room, everything part of a larger structure). A wall piece (`where`: "wall") is a length of
## a building coming out of the vault's wall: its +x end sunk in the rock, half buried in the
## heap, its open end toward the middle of the room, facing the party. Two stand behind the
## creatures' arc, one a side, and a third at the far end for the walk up to the ways on. A
## floor piece ("floor") lies before a wall piece, never alone. Never in the arena, never
## between the fight's camera and the arc, never on a trail or at a mouth, never across the
## view from the crossroads (the chamber's own `_blocks_crossroads`), never on a landing's
## furniture (`_hides_furniture`), never through the Quarry's posts and rails. A room picks its
## pieces, their places and how each is broken by its own seed. In a Warden's hall the hall's
## great piece (`only`: "warden") takes the place of two or three pillars of one side and
## stands larger than anything else the hall has.
##
## Everything is low and angular: columns are six or eight sided, arches are cut in flats,
## nothing is rounded, nothing is a figure, and nothing carries writing.

const Lowpoly = preload("res://view/battle/lowpoly.gd")
const RoomLook = preload("res://view/battle/room_look.gd")

## Each hall's set pieces are a script of their own beside this one (view/battle/ruins/), which
## extends it: its `SET` of pieces and a `_build_<name>` for each. This file finds a piece its
## place, stands it there, and holds the kit every hall cuts with.
const HALL_SCRIPTS: Dictionary = {
	"QUARRY": "res://view/battle/ruins/quarry.gd",
	"SEEPS": "res://view/battle/ruins/seeps.gd",
	"GLASS_VEINS": "res://view/battle/ruins/glass_veins.gd",
	"WARRENS": "res://view/battle/ruins/warrens.gd",
	"FURNACE": "res://view/battle/ruins/furnace.gd",
	"GEODE": "res://view/battle/ruins/geode.gd",
	"RIFT": "res://view/battle/ruins/rift.gd",
}
## A piece's entry in its hall's `SET`. Its footprint (`half`: half its width along its own x,
## half its depth along its own z, facing +z) and how `tall` it stands, both as it is cut; how
## much larger than that it is stood (`big`: a thing at life size, seen across the room behind a
## fight, is a toy, as card_props.gd found); how much of its height the heap behind it may bury
## (`bury`); and whether it throws a `shadow` (the tall standing ones, as chamber.gd has it).
## And what the owner asked for on December 15, 2026 (the ruins page's marks):
## `only`: "warden" keeps a piece for a Warden's hall. A thing a city has one of (a throne, a
## vault's door, the great lock) is never met in two rooms of a run.
## `from`, `until`: the first and the last stretch of the mine a piece is found in (0 is the
## stretch above the first Warden; left out, every stretch). The deeper stretches have pieces of
## their own, more broken and more overgrown.
## `where`: "wall" (the default) is a length of a building, stood against the vault's wall with
## its +x end run into the rock; "floor" is what fell or was left (a drum, an anvil, a wreck),
## low, lying before a wall piece and never alone in the middle of a room. How each is read:
##   "wall": the +x end is sunk 0.6 into the vault's wall (so `_reach` from it is nothing, and
##   the heap and the vault cut the piece off: up to three quarters of its height is buried at
##   that end, and it is never refused for being taller than the vault). It faces the party,
##   turned 11 to 24 degrees to the middle of the room. Its open end comes no nearer the
##   middle than 4.8 (the trails; 7.95 on the side of the Quarry's rails): a piece longer than
##   the floor it has goes deeper into the rock, by a third of its length at most, before it
##   is stood smaller (`big` x 0.85, x 0.7). A room's first two wall pieces stand behind the
##   creatures' arc, one a side; the third past them, toward the far end.
##   "floor": placed after the room's wall pieces, at the foot of one of them (0.15 before its
##   front, or 0.8), toward that piece's open end (or just past it), turned as it is and
##   mirrored as it is. One a room, and none in a room with no wall piece. Behind the arc there
##   are about three to four metres of floor before a wall piece: a floor piece deeper than
##   that as stood is stood smaller (down to `big` x 0.55), or before the piece at the far end.
##   A room has three pieces (four in a Warden's hall), the wall pieces first; where one finds
##   no place the hall's next wall piece is tried in its stead (two such a room, each a step of
##   its own). `only`: "warden" is one piece a Warden's hall: it stands in the place of the
##   pillars it covers on one side of the nave and of those that would stand before it from
##   the fight's camera (`yields`; three at most, never the pair by the entrance), from 4.9 off
##   the middle to the wall, as much larger than `big` as fills that (x 1.5 at most), and no
##   other wall piece stands on its side nearer the party.

## The rig's switches (build/ruins/shoot.gd), never set by the game: {"off": true} builds rooms
## bare, {"pieces": [names]} picks a room's pieces by hand, {"count": n} how many, {"why": {}}
## is filled with why wall places were refused.
static var debug: Dictionary = {}

## Where a wall piece is tried, by how far down the room its middle is. A wall piece is a
## length of a building coming out of the vault's wall: its +x end is sunk in the rock, its
## open end is toward the middle of the room, and it faces the party, turned a little to the
## middle. "mid" is behind the creatures' arc, one a side, where the fight's camera sees it
## from its open end to the frame's edge; "far" is past the crossroads, for the walk up to the
## ways on; "near" is beside the arena, at the frame's edge. In a Warden's hall the hall's great
## piece takes "great", in the place of two or three of the pillars of its side, and the rest
## stand in the "aisle" behind the pillars, seen between one and the next, or past the last.
const WALL_SLOTS: Dictionary = {
	"mid": [-10.4, -11.6, -12.8],
	"far": [-15.0, -16.2, -17.4, -18.4],
	"near": [-6.0, -4.6],
	"great": [-12.0, -11.2, -12.8],
	"aisle": [-12.0, -7.0, -2.2],
}
## How far a wall piece is turned from facing straight up the room to the middle of it, in
## radians: the least and the most, by the room's seed.
const WALL_TURNS: Dictionary = {
	"mid": Vector2(0.2, 0.42), "far": Vector2(0.3, 0.55), "near": Vector2(0.1, 0.3),
	"great": Vector2(0.24, 0.4), "aisle": Vector2(0.15, 0.4),
}
## A Warden's hall has two ranks of pillars down it (chamber.gd `_pillars`), this far from the
## middle and at these depths of the room.
const PILLARS_AT := 8.2
const PILLARS_DOWN: Array = [0.5, -4.5, -9.5, -14.5]
## How many places a wall piece (and the spares tried in its stead) may be tried in before the
## room is taken to have none: the looking is one build step, and a step is under 3 ms.
const WALL_LOOKS := 40
## A room's ruins are this many meshes at most.
const MOST_NODES := 8
const CORNERS: Array = [Vector2(0, 0), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]

## The fight's eye on the floor (CameraRig's home), and the creatures' arc it looks at.
const EYE := Vector2(0.0, 5.2)
const ARC_HALF := 7.4
const BOX_FACES: Array = [[0, 1, 3, 2, Vector3(0, 0, -1)], [4, 6, 7, 5, Vector3(0, 0, 1)], [0, 4, 5, 1, Vector3(0, -1, 0)],
	[2, 3, 7, 6, Vector3(0, 1, 0)], [0, 2, 6, 4, Vector3(-1, 0, 0)], [1, 5, 7, 3, Vector3(1, 0, 0)]]

var room: Node3D
var biome: Dictionary = {}
var mine: String = ""
var grand: bool = false
## Nothing stands farther down the room than this (the Rift's door has a wall of its own there).
var back: float = -20.6
var names: Array = []
## Which stretch of its mine the room is in (0 above the first Warden, then 1, 2), and how worn
## its pieces are cut for it (0, 1, 2): deeper, more has fallen and more has grown over it.
var stretch: int = 0
var wear: int = 0
## Which way the piece being cut is broken (0, 1 or 2, by the room's seed and the piece's place
## in it), so two rooms that both have a piece do not have the same one.
var variant: int = 0

var _seed: int = 0
var _rng := RandomNumberGenerator.new()
var _first_side: float = 1.0
## What already stands in the room, as circles on the floor: {at: Vector2, r, soft, node}.
var _held: Array = []
var _gathered: bool = false
var _walls: Dictionary = {}
## The pieces given a place so far: {x, z, yaw, half, tall, base, scale, low, side, far, where,
## name, index}, and `before` (the wall piece a floor piece lies before), `pillars` (the pillars'
## places a Warden's hall's great piece took).
var _placed: Array = []
## The room's pieces in the order they are placed (the wall pieces, then what lies before them),
## the piece a Warden's hall keeps its pillars' places for, and the places it took.
var _picked: Array = []
var _great: String = ""
var _yielded: Array = []
## The wall pieces the room did not pick, to try where one it did pick finds no place, and how
## many have been tried.
var _spares: Array = []
var _spared: int = 0
## The turn whose piece `_seek` found no place, for `_seek_spare` to try a spare in (-1: none).
var _unplaced: int = -1
## How many wall places the piece being placed has been tried in (`WALL_LOOKS` at most).
var _looked: int = 0
## Whether `_cut` has cut a piece that `_hang_piece` has not hung yet, and how many meshes hang.
var _cutting: bool = false
var _hung: int = 0
## The piece being cut: where it stands, its two surfaces, and the floor's lowest point under it.
var _at := Transform3D.IDENTITY
var _spot: Dictionary = {}
var _solid: SurfaceTool
var _glow: SurfaceTool
var _wet: SurfaceTool
## Running water (`_ribbon`), a mesh of its own when a piece has any.
var _flow: SurfaceTool
var _tool: SurfaceTool
var _low: float = -0.4
## The hall's palette: dressed stone, its shadowed side, rough rock, navy timber and iron, the dark.
var _stone: Color
var _pale: Color
var _shade: Color
var _rough: Color
var _wood: Color
var _iron: Color
var _dark: Color

# --- the plan ----------------------------------------------------------------------------------

static func has_hall(mine_key: String) -> bool:
	return HALL_SCRIPTS.has(mine_key)

static func stretch_of(room_biome: Dictionary) -> int:
	## Which stretch of its mine a room's biome is: where the mine lists it (biomes.gd `band_for`).
	var bands: Array = DeepContent.mine(str(room_biome.get("mine", ""))).get("biomes", [])
	return maxi(0, bands.find(str(room_biome.get("id", ""))))

func _pieces() -> Dictionary:
	## A hall's pieces (its script's `SET`).
	return {}

static func plan(chamber: Node3D, opts: Dictionary = {}) -> Array:
	## The steps that dress `chamber` (planned: its biome, seed, trails and exits are set), for
	## a room already built: each piece found a place, cut and hung in turn. A room that is
	## still to build its props takes the two halves apart (`survey`, then `raise`), so the
	## props can keep off the pieces' places. A piece the room has no place for is not stood.
	## `opts`: `mine` (the biome's own otherwise), `grand` (a Warden's hall), `back` (the
	## farthest z a piece may reach), `stretch`, `pieces` (names, to choose them by hand), `count`.
	var made: RefCounted = _begin(chamber, opts)
	if made == null:
		return []
	var steps: Array = []
	for index in range(made._picked.size()):
		var name: String = str(made._picked[index])
		steps.append(made._seek.bind(name, index))
		steps.append(made._seek_spare.bind(index))
		steps.append(made._seek_spare.bind(index))
		steps.append(made._cut.bind(name, index))
		steps.append(made._hang_piece.bind(name, index))
	return steps

static func survey(chamber: Node3D, opts: Dictionary = {}) -> Array:
	## The first half of `plan`, for chamber.gd: the steps that find every piece its place,
	## before the room's props are stood. The props then ask `holds` and `aside`, and the pillars
	## of a Warden's hall ask `yields`. `opts` as `plan` takes them.
	var made: RefCounted = _begin(chamber, opts)
	if made == null:
		return []
	var steps: Array = []
	for index in range(made._picked.size()):
		## (A spare tried where the piece finds no place is a step of its own: `_seek_spare`.)
		steps.append(made._seek.bind(str(made._picked[index]), index))
		steps.append(made._seek_spare.bind(index))
		steps.append(made._seek_spare.bind(index))
	return steps

static func raise(chamber: Node3D) -> Array:
	## The second half: the steps that cut the pieces the survey placed and hang them, after the
	## props, so the scatter before a piece can be taken up. Two steps a piece (the cutting,
	## then the hanging), each a step of its own to keep under three milliseconds.
	if not chamber.has_meta("ruins_plan"):
		return []
	var made: Variant = chamber.get_meta("ruins_plan")
	var steps: Array = []
	for index in range(made._picked.size()):
		var name: String = str(made._picked[index])
		steps.append(made._cut.bind(name, index))
		steps.append(made._hang_piece.bind(name, index))
	return steps

static func _begin(chamber: Node3D, opts: Dictionary) -> RefCounted:
	## A hall's script made for this room and its pieces picked (`_picked`): what `plan` and
	## `survey` start from. Null where the room gets no ruins.
	if chamber.has_meta("ruins_plan"):
		chamber.remove_meta("ruins_plan")
	var mine_key: String = str(opts.get("mine", chamber.biome.get("mine", "")))
	if not HALL_SCRIPTS.has(mine_key) or bool(debug.get("off", false)):
		return null
	var hall: GDScript = load(str(HALL_SCRIPTS[mine_key])) as GDScript
	if hall == null:
		return null
	var made: RefCounted = hall.new()
	made.room = chamber
	made.biome = chamber.biome
	made.mine = mine_key
	made.grand = bool(opts.get("grand", chamber.biome.get("warden", false)))
	made.back = float(opts.get("back", chamber.get_meta("ruins_back", chamber.Z_FAR + 3.4)))
	made.stretch = int(opts.get("stretch", stretch_of(chamber.biome)))
	made.wear = clampi(made.stretch, 0, 2)
	made._seed = ("%d|%s" % [int(chamber._seed), mine_key]).hash()
	made._rng.seed = made._seed
	made._first_side = 1.0 if made._rng.randf() > 0.5 else -1.0
	made._palette()
	var specs: Dictionary = made._pieces()
	var count: int = int(opts.get("count", debug.get("count", 4 if made.grand else 3)))
	var picked: Array = opts.get("pieces", debug.get("pieces", []))
	var listed: Array = []
	if picked.is_empty():
		## The pieces this stretch has, in the order the hall lists them; the ones kept for a
		## Warden's hall apart.
		var pool: Array = []
		var great: Array = []
		for name in specs:
			var spec: Dictionary = specs[name]
			if made.stretch < int(spec.get("from", 0)) or made.stretch > int(spec.get("until", 99)):
				continue
			if str(spec.get("only", "")) == "warden":
				if made.grand:
					great.append(name)
				continue
			pool.append(name)
		## A seeded shuffle of each; a Warden's hall leads with one of what only it has. (Drawn
		## from a seed of its own, mixed through a digest: the room's seed is a string hash, and
		## rooms of nearby seeds picked alike from it.)
		var mix := RandomNumberGenerator.new()
		mix.seed = ("%d|%s|pick" % [int(chamber._seed), mine_key]).sha256_text().substr(0, 15).hex_to_int()
		for list in [pool, great]:
			for i in range(list.size() - 1, 0, -1):
				var j: int = mix.randi_range(0, i)
				var swap: Variant = list[i]
				list[i] = list[j]
				list[j] = swap
		## (One great piece a hall: a Warden's hall has one subject.)
		listed = great.slice(0, 1) + pool
		if not great.is_empty():
			made._great = str(great[0])
	else:
		count = picked.size()
		for name in picked:
			if specs.has(str(name)):
				listed.append(str(name))
		if made.grand and not listed.is_empty() and str(specs[listed[0]].get("only", "")) == "warden":
			made._great = str(listed[0])
	## Three a room (four in a Warden's hall). The wall pieces go first, and what lies on the
	## floor after them, before one of them: one such thing a room, and none without a wall.
	var walls: Array = []
	var floors: Array = []
	for name in listed:
		if walls.size() + floors.size() >= count:
			break
		if str(specs[name].get("where", "wall")) == "floor":
			if floors.size() < (1 if picked.is_empty() else count):
				floors.append(name)
		else:
			walls.append(name)
	made._picked = walls + (floors if not walls.is_empty() else [])
	if picked.is_empty():
		made._spares = listed.filter(func(other: Variant) -> bool: return not made._picked.has(other) and str(specs[other].get("where", "wall")) != "floor")
	if made._picked.is_empty():
		return null
	## A step does not keep what it is bound to alive: the room does, for as long as it stands.
	chamber.set_meta("ruins_plan", made)
	return made

func _palette() -> void:
	## Dressed stone is the room's own rock, a little paler and cleaner than the rough face, so
	## it sits in the room's light and still reads as worked.
	var rock: Color = biome.rock
	var lifted: Color = rock.lightened(0.26)
	_stone = Color.from_hsv(lifted.h, lifted.s * 0.75, lifted.v)
	_pale = _stone.lightened(0.16)
	_shade = _stone.darkened(0.2)
	_rough = rock.lightened(0.03)
	_wood = RoomLook.wood(biome, Color("6a4428"))
	_iron = RoomLook.iron(Color("4a4c52"))
	_dark = Color(biome.rock_dark).darkened(0.45)

# --- standing a piece --------------------------------------------------------------------------

func _seek(name: String, index: int) -> void:
	## The first of a piece's steps: a place for it. A wall piece (`where`: "wall", or nothing
	## said) against the vault's wall; a floor piece ("floor") before a wall piece. Where the
	## room has no place for the piece, the next wall piece the hall has for this stretch is
	## tried in its stead, so a room is not left a piece short.
	if not is_instance_valid(room):
		return
	_rng.seed = _seed + 7919 * (index + 1)
	if not _gathered:
		_gather()
	var spec: Dictionary = _pieces()[name]
	_looked = 0
	var spot: Dictionary = _seek_floor(spec, index) if str(spec.get("where", "wall")) == "floor" else _seek_wall(spec, index, name)
	if spot.is_empty():
		## (The spares are tried in steps of their own: `_seek_spare`.)
		_unplaced = index
		return
	_unplaced = -1
	_settle(spot, name, index)

func _seek_spare(index: int) -> void:
	## Where the piece the room picked for this turn found no place, the hall's next wall piece
	## for this stretch is tried in its stead: a step of its own (two a turn, two a room in all),
	## so no step looks through more than one piece's places. It goes on from the turn's own
	## seeding, so the room is placed as if it had all been one step.
	if _unplaced != index or not is_instance_valid(room) or _spares.is_empty() or _spared >= 2:
		return
	var name: String = str(_spares.pop_front())
	_spared += 1
	## (A step of its own, so it has the looks of one: `WALL_LOOKS`.)
	_looked = 0
	var spot: Dictionary = _seek_wall(_pieces()[name], index, name)
	if not spot.is_empty():
		_unplaced = -1
		_settle(spot, name, index)

func _settle(spot: Dictionary, name: String, index: int) -> void:
	## A piece given the place found for it.
	spot.name = name
	spot.index = index
	_placed.append(spot)
	## The pillars a Warden's hall's great piece stands in the place of are not stood
	## (chamber.gd `_pillars` asks `yields`).
	for at in spot.get("pillars", []):
		_yielded.append(at)
		_held = _held.filter(func(held: Dictionary) -> bool: return not (bool(held.get("pillar", false)) and (held.at as Vector2).distance_to(at) < 0.1))
	room.set_meta("ruins_spots", _placed)

func _cut(name: String, index: int) -> void:
	## The second: the piece cut, by its hall's `_build_<name>`, into the surfaces `_hang_piece`
	## hangs. Nothing is in the room yet. (The piece is the one `_seek` placed for this turn:
	## `name` is what the plan first had there.)
	_cutting = false
	if not is_instance_valid(room):
		return
	var found: Array = _placed.filter(func(placed: Dictionary) -> bool: return int(placed.index) == index)
	## (A room's ruins are eight meshes at most: a piece that would be the ninth is left out.)
	if found.is_empty() or _hung >= MOST_NODES - 1:
		return
	var spot: Dictionary = found[0]
	_rng.seed = _seed + 104729 * (index + 1)
	variant = _rng.randi_range(0, 2)
	_spot = spot
	## A piece is cut with its +x end toward the vault's wall and its -x end toward the middle of
	## the room, whichever side of the room it stands on: on the left it is mirrored. (Every
	## flat of the kit is turned by the way it faces in the room, so a mirror cuts true.)
	var turned: Basis = Basis(Vector3.UP, float(spot.yaw)).scaled(Vector3.ONE * float(spot.scale))
	if float(spot.x) < 0.0:
		turned = turned * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	_at = Transform3D(turned, Vector3(float(spot.x), float(spot.base), float(spot.z)))
	_low = float(spot.low)
	_solid = Lowpoly.begin()
	_glow = null
	_wet = null
	_flow = null
	_tool = _solid
	call("_build_" + str(spot.name))
	_cutting = true

func _hang_piece(_planned: String, _index: int) -> void:
	## The third: what `_cut` cut is hung in the room (the stone, and what glows, stands or runs
	## as meshes of their own), and the scatter before the piece taken up.
	if not _cutting or not is_instance_valid(room):
		return
	_cutting = false
	var name: String = str(_spot.name)
	var spec: Dictionary = _pieces()[name]
	var node := MeshInstance3D.new()
	node.name = "Ruin_%s" % name
	node.mesh = _solid.commit()
	node.material_override = room.rock_material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(spec.shadow) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var before: int = room.get_child_count()
	room.add_child(node, true)
	if _glow != null:
		_hang_glow(name, _glow.commit())
	if _wet != null:
		_hang_water(name, _wet.commit())
	if _flow != null:
		_hang_flow(name, _flow.commit())
	## (Every mesh of a piece is marked, whatever it was named: two pieces of one name in a room
	## are told apart by the engine's own renaming. A mesh the engine renamed past its "Ruin"
	## name, "@MeshInstance3D@36", is named again: a set name is made readable and unique.)
	for i in range(before, room.get_child_count()):
		var part: Node = room.get_child(i)
		part.set_meta("ruin", name)
		if not str(part.name).begins_with("Ruin"):
			part.name = "RuinPart_%s" % name
		_hung += 1
	names.append(name)
	room.set_meta("ruins", names)
	room.set_meta("ruins_spots", _placed)
	_take_up(_spot)

func _hang_glow(name: String, mesh: ArrayMesh) -> void:
	## What glows is a mesh of its own in the room's glowing material, so the chamber and the
	## stage treat it as they treat a crystal (dimmed for a stall, hidden behind a tag). One that
	## would be large in a corner the fight's interface covers is hung all the same, in the
	## room's rock material: the pane or the gold keeps its color and gives no light.
	var view := Transform3D(Basis.looking_at(room.FIGHT_LOOK - room.FIGHT_EYE, Vector3.UP), room.FIGHT_EYE).affine_inverse()
	var lens := Projection.create_perspective(room.FIGHT_FOV, 16.0 / 9.0, 0.05, 200.0)
	var zones: Array = room.INTERFACE_ZONES.duplicate()
	zones[1] = Rect2(0.66, 0.0, 0.34, float(biome.get("card_zone", 0.26)))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if room._in_zone(view, lens, Transform3D.IDENTITY, mesh.get_aabb(), zones):
		node.name = "RuinTrim_%s" % name
		node.material_override = room.rock_material()
	else:
		node.name = "RuinGlow_%s" % name
		var material: StandardMaterial3D = room._glowing(_glow_tone(), _glow_energy(), 0.35)
		## The same kind of material the room has made already (a crystal's in the Glass Veins
		## and the Hollow, a lava seam's in the Furnace, which takes no vertex colors), so
		## hanging it asks for no shader the room has not got.
		material.vertex_color_use_as_albedo = mine != "FURNACE"
		node.material_override = material
	room.add_child(node)

func _glow_tone() -> Color:
	## The one accent a hall has.
	match mine:
		## (Rose, as the hall's own crystals glow: a pane in the room's violet was one more
		## flat of the pale wall it stood in.)
		"GLASS_VEINS": return Color("ff5ac0")
		"FURNACE": return Color("ff6a1a")
		"GEODE": return Color("ffc84a")
	return biome.accent

func _glow_energy() -> float:
	## Low: a pane or a coin is a color, not a lamp, and stays under the bloom. (Violet is a
	## dark color: a pane at gold's strength read as a hole in the wall.)
	match mine:
		"FURNACE": return 1.5
		"GEODE": return 0.55
	return 1.0

func _hang_water(name: String, mesh: ArrayMesh) -> void:
	## Still water in a basin: the room's own pool shader (chamber.gd WATER_SHADER, the one
	## its pools have compiled), its fade at the rim left out by a mesh whose every corner
	## reads the middle of the texture.
	var shader: Shader = room._water_shader
	if shader == null:
		shader = Shader.new()
		shader.code = room.WATER_SHADER
		room.get_script().set("_water_shader", shader)
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tint", biome.get("water_tint", Color(biome.fog).lightened(0.1)))
	material.set_shader_parameter("glow", biome.get("water_glow", Color(biome.accent)))
	var node := MeshInstance3D.new()
	node.name = "RuinWater_%s" % name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(node)

## Running water: flat bands sliding down a ribbon, in three lanes out of step with each other.
## Unlit, like the pools' glow, so it reads in the dark end of a room.
const FLOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.3, 0.6, 0.7, 1.0);
uniform vec4 glow : source_color = vec4(0.7, 0.95, 1.0, 1.0);
uniform float speed = 1.8;
void fragment() {
	float lane = floor(UV.x * 3.0);
	float band = step(0.6, fract((UV.y - TIME * speed) * 0.55 + lane * 0.37));
	ALBEDO = mix(tint.rgb, glow.rgb, band);
	ALPHA = mix(0.5, 0.9, band);
}
"""
static var _flow_shader: Shader

func _hang_flow(name: String, mesh: ArrayMesh) -> void:
	## What runs (the `_ribbon`s a piece cut): water in the room's own water colors. A hall may
	## hang its own (the Furnace's lava) by writing this again in its script.
	if _flow_shader == null:
		_flow_shader = Shader.new()
		_flow_shader.code = FLOW_SHADER
	var material := ShaderMaterial.new()
	material.shader = _flow_shader
	material.set_shader_parameter("tint", biome.get("water_tint", Color(biome.fog).lightened(0.25)))
	material.set_shader_parameter("glow", Color(biome.get("water_glow", Color(biome.accent))).lightened(0.3))
	var node := MeshInstance3D.new()
	node.name = "RuinFlow_%s" % name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(node)

# --- what the room's props ask ------------------------------------------------------------------
##
## The pieces are found their places before the room's props are stood (chamber.gd `plan`), and
## the props keep off them: a boulder or a crystal is tried somewhere else (`holds`), a pool
## or a lava pool with a place of its own is moved aside (`aside`), never dropped.

func holds(x: float, z: float, reach: float = 0.0, y: float = 0.0, before: float = 2.0) -> bool:
	## Whether a prop at this point of the floor (reaching `reach` about it, `y` up) would stand
	## in a piece's place, or within `before` of its front, in the way of whoever looks at it.
	for spot in _placed:
		if y > float(spot.base) + float(spot.tall) + 0.6:
			continue
		var c: float = cos(float(spot.yaw))
		var s: float = sin(float(spot.yaw))
		var dx: float = x - float(spot.x)
		var dz: float = z - float(spot.z)
		var half: Vector2 = spot.half
		var out: float = dx * s + dz * c
		if absf(dx * c - dz * s) < half.x + reach + 0.5 and out > - half.y - reach - 0.5 and out < half.y + reach + before:
			return true
		## A great thing (a lit crystal's cluster, a tall mushroom, by its reach) does not stand on
		## the sight line from the fight's camera to a piece either: the ruin is the room's subject.
		if reach >= 1.2 and before > 1.0 and not bool(spot.far):
			var to := Vector2(float(spot.x), float(spot.z)) - EYE
			var along: float = (Vector2(x, z) - EYE).dot(to) / to.length_squared()
			if along > 0.3 and along < 1.0 and Vector2(x, z).distance_to(EYE + to * along) < half.x * 0.6 + reach:
				return true
		## Nor between the camera and any part of a Warden's hall's great piece that shows.
		if reach >= 1.0 and before > 1.0 and y <= 0.0 and str(spot.get("name", "")) == _great and signf(x) == signf(float(spot.x)) \
				and _stands_before(Vector2(x, z), reach, float(spot.x), float(spot.z), float(spot.yaw), half):
			return true
	return false

func aside(at: Vector2, reach: float = 1.0, clear: float = 2.8, hot: bool = false) -> Vector2:
	## Where a prop with a place of its own stands when a piece has that place: the nearest
	## floor that no piece has, in the room, off the arena and `clear` of the trails. (Where
	## there is none it keeps its place: it is never dropped.) A pool may lie at a piece's foot.
	## A `hot` one (lava) is not moved where the interface covers the fight's frame, where the
	## room would take it out again (chamber.gd `_in_corner`).
	if not holds(at.x, at.y, reach, 0.0, 0.4):
		return at
	for ring in range(1, 6):
		var far_out: float = (reach + 1.2) * float(ring)
		for k in range(8):
			## (Toward the party first: before the piece, where it is seen.)
			var angle: float = TAU * float(k) / 8.0 * (1.0 if k % 2 == 0 else -1.0)
			var p := at + Vector2(sin(angle), cos(angle)) * far_out
			if p.y > 3.0 or p.y < back or absf(p.x) > _wall(p.x, p.y) - reach - 0.6:
				continue
			if (absf(p.x) < 4.7 + reach and p.y > -7.6 - reach and p.y < -1.4 + reach) or holds(p.x, p.y, reach, 0.0, 0.4):
				continue
			if room.trail_distance(p.x, p.y) < clear + 0.2:
				continue
			if hot and room._in_corner(Transform3D(Basis.IDENTITY, Vector3(p.x, room.ground(p.x, p.y), p.y)), AABB(Vector3(- reach, 0.0, - reach), Vector3(reach * 2.0, 0.2, reach * 2.0))):
				continue
			return p
	return at

func off_great(at: Vector2, reach: float = 0.6) -> Vector2:
	## Where a Warden's hall's fixed prop (a brazier by the arena) stands when its place is
	## between the fight's camera and the hall's great piece: the nearest floor on its side, off
	## the arena and the pieces, that is not. (Where there is none it keeps its place.)
	var great: Array = _placed.filter(func(spot: Dictionary) -> bool: return str(spot.get("name", "")) == _great)
	if great.is_empty():
		return at
	var g: Dictionary = great[0]
	if signf(at.x) != signf(float(g.x)) or not _stands_before(at, reach, float(g.x), float(g.z), float(g.yaw), g.half):
		return at
	for ring in range(1, 6):
		for k in range(8):
			## (Toward the party first, then round.)
			var angle: float = TAU * float(k) / 8.0 * (1.0 if k % 2 == 0 else -1.0)
			var p := at + Vector2(sin(angle), cos(angle)) * 1.1 * float(ring)
			if signf(p.x) != signf(at.x) or p.y > 2.0 or absf(p.x) > _wall(p.x, p.y) - 1.0:
				continue
			if (absf(p.x) < 5.2 and p.y > -8.2 and p.y < -0.8) or holds(p.x, p.y, reach, 0.0, 0.4):
				continue
			if not _stands_before(p, reach, float(g.x), float(g.z), float(g.yaw), g.half):
				return p
	return at

func _corner_share(spot: Dictionary) -> float:
	## How much of what shows of a piece standing at `spot` falls in a top corner the fight's
	## interface covers (the strip at the top left, the target card at the top right), as a
	## share of the screen it takes: strips up its height at nine places along it (across its
	## footprint, out of the rock, from its base to its top or the vault, whichever is lower),
	## each as wide as its share of the picture.
	var view := Transform3D(Basis.looking_at(room.FIGHT_LOOK - room.FIGHT_EYE, Vector3.UP), room.FIGHT_EYE).affine_inverse()
	var lens := Projection.create_perspective(room.FIGHT_FOV, 16.0 / 9.0, 0.05, 200.0)
	var c: float = cos(float(spot.yaw))
	var s: float = sin(float(spot.yaw))
	var half: Vector2 = spot.half
	var strips: Array = []
	for i in range(9):
		var lx: float = (float(i) / 4.0 - 1.0) * half.x
		var u: float = 0.0
		var seen_count: int = 0
		var top: float = INF
		var bottom: float = -INF
		for lz in [- half.y, half.y]:
			var p := Vector2(float(spot.x) + lx * c + lz * s, float(spot.z) - lx * s + lz * c)
			if absf(p.x) > _wall(p.x, p.y) - 0.3:
				continue
			for y in [float(spot.base), minf(float(spot.base) + float(spot.tall), _ceiling(p.x, p.y))]:
				var seen: Vector3 = view * Vector3(p.x, y, p.y)
				if seen.z > -0.05:
					continue
				var clip: Vector4 = lens * Vector4(seen.x, seen.y, seen.z, 1.0)
				u += clip.x / clip.w * 0.5 + 0.5
				seen_count += 1
				top = minf(top, 0.5 - clip.y / clip.w * 0.5)
				bottom = maxf(bottom, 0.5 - clip.y / clip.w * 0.5)
		if seen_count > 0:
			strips.append(Vector3(u / float(seen_count), top, bottom))
	if strips.size() < 2:
		return 0.0
	strips.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var zones: Array = [room.INTERFACE_ZONES[0], Rect2(0.66, 0.0, 0.34, float(biome.get("card_zone", 0.26)))]
	var total: float = 0.0
	var cornered: float = 0.0
	for i in range(strips.size()):
		var strip: Vector3 = strips[i]
		var wide: float = ((strips[mini(i + 1, strips.size() - 1)] as Vector3).x - (strips[maxi(i - 1, 0)] as Vector3).x) * 0.5
		var top: float = clampf(strip.y, 0.0, 1.0)
		var bottom: float = clampf(strip.z, 0.0, 1.0)
		if strip.x < 0.0 or strip.x > 1.0 or bottom <= top:
			continue
		total += wide * (bottom - top)
		for zone in zones:
			var area: Rect2 = zone
			if strip.x >= area.position.x and strip.x <= area.end.x:
				cornered += wide * maxf(0.0, minf(bottom, area.end.y) - maxf(top, area.position.y))
	return cornered / total if total > 0.0 else 0.0

func _tops_a_corner(spot: Dictionary) -> bool:
	## Whether a piece standing at `spot` would fill much of a top corner the fight's interface
	## covers: a fifth of what shows of it, or more (as rift.gd has it for what hangs).
	return _corner_share(spot) > 0.2

func yields(x: float, z: float) -> bool:
	## Whether the pillar of a Warden's hall at this place gave it to the hall's great piece.
	var here := Vector2(x, z)
	return _yielded.any(func(at: Vector2) -> bool: return at.distance_to(here) < 0.2)

# --- finding room ------------------------------------------------------------------------------

func _gather() -> void:
	## What the room already stands on its floor, read once: the single props (a crystal, a
	## cap, a pillar, a brazier, a lava pool) as circles, and the Quarry's posts by where
	## chamber.gd puts them. A small prop with no lamp of its own is `soft`: a piece may stand
	## where it is, and it is taken up with the scatter.
	_gathered = true
	var lamps: Array = []
	for child in room.get_children():
		if child is OmniLight3D:
			lamps.append(Vector2((child as OmniLight3D).position.x, (child as OmniLight3D).position.z))
	## (A rock adrift is not on the floor, and the room turns it every frame: never taken up.)
	var adrift: Array = []
	for entry in (room.get("_floaters") if room.get("_floaters") is Array else []):
		adrift.append(entry.get("node"))
	for child in room.get_children():
		var node := child as MeshInstance3D
		if node == null or node.mesh == null or str(node.name).begins_with("Ruin") or adrift.has(node):
			continue
		var at: Vector3 = node.position
		if at.length_squared() < 0.01 or at.y > 3.5:
			continue
		## (An ArrayMesh keeps its box; a primitive would be built to answer, so its size is read.)
		var wide: float = 1.0
		var soft: bool = false
		var grow: float = node.transform.basis.get_scale().x
		if node.mesh is ArrayMesh:
			var box: AABB = node.mesh.get_aabb()
			wide = maxf(box.size.x, box.size.z)
			var here := Vector2(at.x, at.z)
			soft = box.size.y * grow <= 3.2 and not lamps.any(func(lamp: Vector2) -> bool: return lamp.distance_to(here) < 1.6)
		elif node.mesh is PlaneMesh:
			if (node.mesh as PlaneMesh).subdivide_width > 0:
				## (A pool of the Seeps: the waterworks may stand in its water.)
				continue
			wide = maxf((node.mesh as PlaneMesh).size.x, (node.mesh as PlaneMesh).size.y) * 0.8
		elif node.mesh is BoxMesh:
			wide = maxf((node.mesh as BoxMesh).size.x, (node.mesh as BoxMesh).size.z)
			if wide > 6.0:
				## (The Quarry's rails: a strip of the floor, kept off in `_fit`.)
				continue
		elif node.mesh is CylinderMesh:
			wide = (node.mesh as CylinderMesh).bottom_radius * 2.0
		_held.append({"at": Vector2(at.x, at.z), "r": clampf(wide * 0.5 * grow, 0.4, 2.4), "soft": soft, "node": node})
	var props: Array = biome.get("props", [])
	if props.has("timber"):
		for z in [1.5, -7.0, -15.0, -21.5]:
			for side in [-1.0, 1.0]:
				_held.append({"at": Vector2(side * 7.4, z), "r": 0.25, "soft": false, "node": null})
	if props.has("rails"):
		## (The cart on them stays.)
		for held in _held:
			if absf(held.at.x - 6.8) < 1.1:
				held.soft = false
	## A Warden's hall's pillars and braziers, and the Rift's arch, are still to be stood when
	## the places are found: by where chamber.gd stands them.
	if props.has("pillars"):
		for z in PILLARS_DOWN:
			for side in [-1.0, 1.0]:
				_held.append({"at": Vector2(side * PILLARS_AT, float(z)), "r": 0.85, "soft": false, "node": null, "pillar": true})
	if props.has("braziers"):
		for side in [-1.0, 1.0]:
			_held.append({"at": Vector2(side * 5.6, -6.5), "r": 0.6, "soft": false, "node": null})
	if props.has("arches"):
		for at in [Vector2(-7.4, -13.1), Vector2(-8.5, -11.0), Vector2(-9.6, -8.9)]:
			_held.append({"at": at, "r": 1.1, "soft": false, "node": null})

func _seek_wall(spec: Dictionary, index: int, name: String) -> Dictionary:
	## A place against the vault's wall. The first two wall pieces stand behind the arc, one a
	## side, where the fight's camera sees them; the third past them toward the far end, for the
	## walk up to the ways on; a fourth beside the arena. In a Warden's hall the rest stand in
	## the aisles behind the pillars (the great piece: `_seek_great`). The first two are tried
	## at their full size in every place before they are tried smaller; the third is tried
	## smaller at the far end before it is stood anywhere else. The looking is counted.
	var props: Array = biome.get("props", [])
	var pillared: bool = props.has("pillars")
	if pillared and name == _great:
		return _seek_great(spec)
	var side: float = _first_side if index % 2 == 0 else - _first_side
	var order: Array = [["mid", 1.0], ["mid", -1.0], ["far", 1.0], ["far", -1.0], ["near", 1.0], ["near", -1.0]]
	if pillared:
		## (The great piece has one side at the pillars: the next stands across the nave from it,
		## seen between two pillars; the one after past the last of them.)
		order = [["aisle", 1.0], ["aisle", -1.0], ["far", 1.0], ["far", -1.0]] if index != 2 else [["far", 1.0], ["far", -1.0], ["aisle", 1.0], ["aisle", -1.0]]
	elif index == 2:
		if _rng.randf() > 0.5:
			side = - side
		order = [["far", 1.0], ["far", -1.0], ["mid", 1.0], ["mid", -1.0], ["near", 1.0], ["near", -1.0]]
	elif index > 2:
		order = [["near", 1.0], ["near", -1.0], ["far", 1.0], ["far", -1.0], ["mid", 1.0], ["mid", -1.0]]
	var swing: float = _rng.randf()
	## (Every size in each place, or every place at each size.)
	var tries: Array = []
	if index == 2 and not pillared:
		for entry in order:
			for scale in [1.0, 0.85, 0.7]:
				tries.append([entry, scale])
	else:
		for scale in [1.0, 0.85, 0.7]:
			for entry in order:
				tries.append([entry, scale])
	## What lies on the floor lies before a wall piece, behind the arc: with such a piece to
	## come, the wall pieces stand back for it.
	var floor_to_come: bool = _picked.any(func(other: Variant) -> bool: return str(_pieces()[str(other)].get("where", "wall")) == "floor")
	for attempt in tries:
		var group: String = attempt[0][0]
		var way: float = side * float(attempt[0][1])
		var size: float = float(spec.big) * float(attempt[1])
		var turns: Vector2 = WALL_TURNS[group]
		var least: float = PILLARS_AT + 1.0 if group == "aisle" else (7.95 if props.has("rails") and way > 0.0 else 4.8)
		var slots: Array = WALL_SLOTS[group]
		if group == "mid" and floor_to_come:
			slots = slots.duplicate()
			slots.reverse()
		var kept: Dictionary = {}
		for slot in slots:
			_looked += 1
			if _looked > WALL_LOOKS:
				return kept
			var z: float = float(slot) + (swing - 0.5) * 0.8
			## (Past the crossroads the open end keeps out of the view from them to the mouths:
			## the piece goes deeper into the rock for it.)
			var inward: float = maxf(least, 0.55 * (room.CROSSROADS_EYE.z - z) + 1.0)
			var spot: Dictionary = _fit_wall(spec, way, z, lerpf(turns.x, turns.y, swing), size, inward)
			if spot.is_empty():
				continue
			## Behind the arc the slots run from the nearest back, where the room narrows: a
			## short piece is stood at the first where its open end is well into the fight's
			## frame (half way out from the middle, or less), or the last that had room.
			kept = spot
			var open_end: float = absf(float(spot.x)) - (spot.half as Vector2).x * cos(float(spot.yaw))
			if group != "mid" or floor_to_come or open_end <= 0.5 * 0.985 * (EYE.y - float(spot.z)):
				return spot
		if not kept.is_empty():
			return kept
	return {}

func _seek_great(spec: Dictionary) -> Dictionary:
	## The great piece of a Warden's hall (`only`: "warden"): on one side of the nave, in the
	## place of the pillars it covers (`yields`), from the edge of the trail to the vault's wall.
	## It is stood as much larger than its full size as fills that (by half again at most), so
	## it is the hall's subject; where the room has not the place, smaller. Grown, it is grown
	## no further than keeps its top out of the top corners the fight's interface covers
	## (`_tops_a_corner`), and never for that below its full size.
	var swing: float = _rng.randf()
	var turns: Vector2 = WALL_TURNS["great"]
	var turn: float = lerpf(turns.x, turns.y, swing)
	var least: float = 4.9
	for shrink in [1.0, 0.85, 0.7]:
		for way in [_first_side, - _first_side]:
			for slot in WALL_SLOTS["great"]:
				var z: float = float(slot)
				var half: Vector2 = (spec.half as Vector2) * float(spec.big)
				var room_for: float = _wall(way, z + half.x * sin(turn)) + 0.6 - least - half.y * sin(turn)
				var grow: float = clampf(room_for / (2.0 * half.x * cos(turn)), 1.0, 1.5)
				var spot: Dictionary = _fit_wall(spec, way, z, turn, float(spec.big) * grow * float(shrink), least, true)
				if spot.is_empty():
					continue
				if not _tops_a_corner(spot) or grow * float(shrink) <= 1.0:
					return spot
				## (Grown into a corner: a little less, down to its full size, where it stands.)
				var steps: int = int(ceil((grow * float(shrink) - 1.0) / 0.1))
				for k in range(1, steps + 1):
					var less: Dictionary = _fit_wall(spec, way, z, turn, float(spec.big) * maxf(1.0, grow * float(shrink) - 0.1 * float(k)), least, true)
					if not less.is_empty() and (not _tops_a_corner(less) or k == steps):
						return less
				return spot
	return {}

func _fit_wall(spec: Dictionary, side: float, z: float, turn: float, size: float, least: float, great: bool = false) -> Dictionary:
	## Whether a wall piece can stand at this depth of the room on this side: its +x end sunk in
	## the vault's wall, its open end no nearer the middle than `least`, facing the party and
	## turned `turn` to the middle. A piece wider than the floor it has goes deeper into the
	## rock, by a third of its length at most. The heap buries its wall end and the vault cuts
	## off its top: neither refuses it.
	var half: Vector2 = (spec.half as Vector2) * size
	var tc: float = cos(turn)
	var ts: float = sin(turn)
	var end_x: float = _wall(side, z + half.x * ts) + 0.6 + half.y * ts
	var open_x: float = end_x - 2.0 * half.x * tc - half.y * ts
	if open_x < least:
		if least - open_x > half.x * tc * 0.7:
			return _refuse("wide")
		end_x += least - open_x
	var x: float = side * (end_x - half.x * tc)
	var yaw: float = - side * turn
	var c: float = cos(yaw)
	var s: float = sin(yaw)
	## What already stands there: a post, a brazier. (The great piece of a Warden's hall takes
	## the places of the pillars it covers, three at most and never the first by the entrance.)
	var taken: Array = []
	for held in _held:
		if bool(held.soft):
			continue
		var dx: float = held.at.x - x
		var dz: float = held.at.y - z
		var r: float = float(held.r) + 0.2
		if absf(dx * c - dz * s) < half.x + r and absf(dx * s + dz * c) < half.y + r:
			if great and bool(held.get("pillar", false)) and held.at.y < -2.0 and taken.size() < 3:
				taken.append(held.at)
				continue
			return _refuse("held")
	for other in _placed:
		if _overlaps(x, z, yaw, half, other) or _overlaps(float(other.x), float(other.z), float(other.yaw), other.half, {"x": x, "z": z, "yaw": yaw, "half": half}):
			return _refuse("placed")
		## (A Warden's hall's great piece is its subject: nothing stands on its side nearer the
		## party than it, in front of it.)
		if not great and not _great.is_empty() and str(other.get("name", "")) == _great and signf(float(other.x)) == signf(x) and z > float(other.z):
			return _refuse("great")
	var rails: bool = biome.get("props", []).has("rails")
	var landing: bool = not (room.keep_clear as Array).is_empty()
	var lowest: float = INF
	var highest: float = -INF
	var inside: Array = []
	for corner in CORNERS:
		var lx: float = corner.x * half.x
		var lz: float = corner.y * half.y
		var p := Vector2(x + lx * c + lz * s, z - lx * s + lz * c)
		if p.y > 0.6 or p.y < back:
			return _refuse("depth")
		## (A corner in the rock is where it should be.)
		if absf(p.x) > _wall(p.x, p.y) - 0.3:
			continue
		if (absf(p.x) < 4.7 and p.y > -7.6 and p.y < -1.4) or _hides_arc(p):
			return _refuse("arena")
		if rails and absf(p.x - 6.8) < 1.1:
			return _refuse("rails")
		if (absf(p.x) < 7.6 and room.trail_distance(p.x, p.y) < 2.7) or (landing and room._hides_furniture(p.x, p.y)):
			return _refuse("trail")
		var g: float = room.ground(p.x, p.y)
		lowest = minf(lowest, g)
		highest = maxf(highest, g)
		inside.append(p)
	if inside.size() < 3:
		return _refuse("few")
	## It stands a little over the lowest of the floor under it, on a footing down to that. The
	## heap buries its wall end, by three quarters of its height at most: a low piece is stood
	## higher for it.
	var tall: float = float(spec.tall) * size
	var base: float = minf(lowest + (highest - lowest) * 0.3, lowest + 0.7) - 0.04
	base = maxf(base, highest - tall * maxf(float(spec.bury), 0.75))
	for point in inside:
		var p: Vector2 = point
		var roof: float = _ceiling(p.x, p.y)
		## (Its open end shows half its height under the vault, or more.)
		if absf(p.x) < absf(x) - half.x * 0.6 and base + tall * 0.5 > roof - 0.2:
			return _refuse("roof")
		if p.y < room.CROSSROADS_EYE.z - 0.4:
			for k in [0.0, 0.5, 1.0]:
				if room._blocks_crossroads(Vector3(p.x, lerpf(base, minf(base + tall, roof), float(k)), p.y), 0.5):
					return _refuse("cross")
	## The great piece also takes the places of the pillars of its side that stand between the
	## fight's camera and what shows of it (three in all at most, never the pair by the
	## entrance, which the frame does not take in): no pillar stands before the hall's subject.
	if great:
		for held in _held:
			if taken.size() >= 3:
				break
			var at: Vector2 = held.at
			if not bool(held.get("pillar", false)) or at.y > -2.0 or signf(at.x) != signf(side) or taken.has(at):
				continue
			if _stands_before(at, float(held.r) + 0.2, x, z, yaw, half):
				taken.append(at)
	var spot: Dictionary = {"x": x, "z": z, "yaw": yaw, "half": half, "tall": tall, "base": base, "scale": size, "low": (lowest - base) / size - 0.35, "side": side, "far": z < -13.0, "where": "wall"}
	## (Nor, by the fight's camera or grown as a Warden's hall's great piece, where its broken
	## top would fill a top corner the fight's interface covers. Behind the arc a piece's top
	## behind the target card is the vault's own business: the card stands over it.)
	if not great and z > -8.0 and _tops_a_corner(spot):
		return _refuse("corner")
	if not taken.is_empty():
		spot.pillars = taken
	return spot

func _stands_before(at: Vector2, reach: float, x: float, z: float, yaw: float, half: Vector2) -> bool:
	## Whether a thing standing at `at` on the floor (reaching `reach` about it) is between the
	## fight's camera and the part of a footprint (at `x`, `z`, turned `yaw`, `half` its size)
	## that is out of the rock: sight lines from the camera past its middle and both its edges
	## are followed into the footprint, and one that meets it beyond the thing is hidden by it.
	var c: float = cos(yaw)
	var s: float = sin(yaw)
	var near: float = EYE.distance_to(at)
	var to: Vector2 = (at - EYE) / maxf(near, 0.01)
	var o := Vector2((EYE.x - x) * c - (EYE.y - z) * s, (EYE.x - x) * s + (EYE.y - z) * c)
	for k in [-0.9, 0.0, 0.9]:
		var aim: Vector2 = (at + Vector2(- to.y, to.x) * reach * float(k) - EYE).normalized()
		var d := Vector2(aim.x * c - aim.y * s, aim.x * s + aim.y * c)
		var enter: float = 0.0
		var leave: float = INF
		var missed: bool = false
		for axis in [0, 1]:
			if absf(d[axis]) < 0.000001:
				missed = missed or absf(o[axis]) > half[axis]
				continue
			var t1: float = (- half[axis] - o[axis]) / d[axis]
			var t2: float = (half[axis] - o[axis]) / d[axis]
			enter = maxf(enter, minf(t1, t2))
			leave = minf(leave, maxf(t1, t2))
		if missed or leave < enter or leave <= near:
			continue
		## (Where the sight line runs through the footprint beyond the thing, out of the rock.)
		for t in [maxf(enter, near), (maxf(enter, near) + leave) * 0.5]:
			var p: Vector2 = EYE + aim * float(t)
			if absf(p.x) < _wall(p.x, p.y) - 0.3:
				return true
	return false

func _refuse(why: String) -> Dictionary:
	## No place here. (The rig may count why: `debug.why`, a Dictionary it gives.)
	if debug.has("why"):
		(debug.why as Dictionary)[why] = int((debug.why as Dictionary).get(why, 0)) + 1
	return {}

## Where a floor piece is tried before its wall piece: along the wall piece from its middle, in
## its own half lengths (less than nothing is toward its open end), and how far out from its
## front, in metres (the footprints a step apart, so the thing lies at the wall's foot). Past
## the open end (-1 along) it lies level with the wall piece's front.
const FLOOR_PLACES: Array = [Vector2(-0.35, 0.15), Vector2(-0.6, 0.15), Vector2(-0.1, 0.15), Vector2(-0.85, 0.15),
	Vector2(0.15, 0.15), Vector2(-0.35, 0.8), Vector2(-0.6, 0.8), Vector2(-1.0, 0.0)]
## How many places a floor piece (every size, before every wall piece) may be tried in.
const FLOOR_LOOKS := 64

func _seek_floor(spec: Dictionary, index: int) -> Dictionary:
	## What fell or was left lies before a wall piece already placed, at its foot, toward that
	## piece's open end and turned much as it is: never alone on bare floor. With no wall piece in
	## the room, or no floor before any, it is not stood. (Behind the arc there are about three
	## to four metres of floor between a wall piece's front and the creatures: a deep floor piece
	## is stood smaller for it, or before the piece at the far end.) Every place at full size,
	## before every wall piece, is tried before any is tried smaller.
	var walls: Array = _placed.filter(func(placed: Dictionary) -> bool: return str(placed.get("where", "wall")) == "wall")
	## (Before the one with nothing lying before it yet; of those, the one the fight sees best.)
	walls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.get("littered", false)) != bool(b.get("littered", false)):
			return not bool(a.get("littered", false))
		return absf(float(a.z) + 10.6) < absf(float(b.z) + 10.6))
	var swing: float = _rng.randf_range(-0.12, 0.12)
	var looked: int = 0
	for scale in [1.0, 0.85, 0.7, 0.55]:
		var size: float = float(spec.big) * float(scale)
		var half: Vector2 = (spec.half as Vector2) * size
		for wall in walls:
			var c: float = cos(float(wall.yaw))
			var s: float = sin(float(wall.yaw))
			var reach: Vector2 = wall.half
			for place in FLOOR_PLACES:
				## (Turned off the wall piece a little, then square to it: a turned piece lies out
				## from the wall's front by as much as its turn swings a corner in.)
				for turn in ([swing, 0.0] if absf(swing) > 0.03 else [0.0]):
					looked += 1
					if looked > FLOOR_LOOKS:
						return {}
					var lx: float = float(wall.side) * place.x * reach.x
					var lz: float = reach.y + half.y + place.y + (half.x + absf(lx)) * absf(sin(float(turn)))
					if place.x <= -0.99:
						lx = float(wall.side) * - (reach.x + half.x + 0.4 + half.y * absf(sin(float(turn))))
						lz = reach.y - half.y
					var x: float = float(wall.x) + lx * c + lz * s
					if x * float(wall.side) <= 0.0:
						continue
					var spot: Dictionary = _fit_floor(spec, wall, Vector2(absf(x), float(wall.z) - lx * s + lz * c), float(wall.yaw) + float(turn) * float(wall.side), size)
					if not spot.is_empty():
						spot.where = "floor"
						spot.before = int(wall.index)
						wall.littered = true
						return spot
	return {}

func _fit_floor(spec: Dictionary, wall: Dictionary, at: Vector2, yaw: float, size: float) -> Dictionary:
	## Whether a floor piece can lie here, at the foot of `wall` (a placed wall piece): `_fit`,
	## with the wall piece it lies before kept off by a hand's breadth rather than a step.
	var others: Array = _placed
	_placed = others.filter(func(placed: Dictionary) -> bool: return int(placed.get("index", -1)) != int(wall.get("index", -2)))
	var spot: Dictionary = _fit(spec, float(wall.side), at, bool(wall.far), yaw, size)
	_placed = others
	if spot.is_empty():
		return spot
	if _overlaps_by(float(spot.x), float(spot.z), yaw, spot.half, wall, 0.1) or _overlaps_by(float(wall.x), float(wall.z), float(wall.yaw), wall.half, spot, 0.1):
		return _refuse("f-placed")
	return spot

static func _overlaps_by(x: float, z: float, yaw: float, half: Vector2, other: Dictionary, step: float) -> bool:
	## `_overlaps`, with `step` between the two in place of half a metre.
	var turned := Basis(Vector3.UP, yaw)
	var back_turn := Basis(Vector3.UP, - float(other.yaw))
	var reach: Vector2 = (other.half as Vector2) + Vector2(step, step)
	for corner in CORNERS:
		var p: Vector3 = turned * Vector3(corner.x * half.x, 0.0, corner.y * half.y) + Vector3(x - float(other.x), 0.0, z - float(other.z))
		var seen: Vector3 = back_turn * p
		if absf(seen.x) < reach.x and absf(seen.z) < reach.y:
			return true
	return false

func _fit(spec: Dictionary, side: float, at: Vector2, far: bool, yaw: float, size: float) -> Dictionary:
	## Whether a piece can stand here on the open floor, turned by `yaw`: a floor piece, before
	## its wall piece (`_seek_floor`). The cheap refusals come first.
	var x: float = at.x * side
	var z: float = at.y
	var half: Vector2 = (spec.half as Vector2) * size
	var c: float = cos(yaw)
	var s: float = sin(yaw)
	## What already stands there: a post or a crystal inside the footprint, or near its edge.
	for held in _held:
		if bool(held.soft):
			continue
		var dx: float = held.at.x - x
		var dz: float = held.at.y - z
		var r: float = float(held.r) + 0.2
		if absf(dx * c - dz * s) < half.x + r and absf(dx * s + dz * c) < half.y + r:
			return _refuse("f-held")
	var rails: bool = biome.get("props", []).has("rails")
	var points: Array = []
	for corner in CORNERS:
		var lx: float = corner.x * half.x
		var lz: float = corner.y * half.y
		var p := Vector2(x + lx * c + lz * s, z - lx * s + lz * c)
		if _hides_arc(p):
			return _refuse("f-arc")
		if rails and absf(p.x - 6.8) < 1.1:
			return _refuse("f-rails")
		points.append(p)
	for other in _placed:
		if _overlaps(x, z, yaw, half, other) or _overlaps(float(other.x), float(other.z), float(other.yaw), other.half, {"x": x, "z": z, "yaw": yaw, "half": half}):
			return _refuse("f-placed")
	for i in [1, 2, 3, 4]:
		var p: Vector2 = points[i]
		if absf(p.x) > _wall(p.x, p.y) - 0.3:
			return _refuse("f-wall")
	var lowest: float = INF
	var highest: float = -INF
	var landing: bool = not (room.keep_clear as Array).is_empty()
	for i in range(points.size()):
		var p: Vector2 = points[i]
		if (absf(p.x) < 7.6 and room.trail_distance(p.x, p.y) < 2.7) or (landing and room._hides_furniture(p.x, p.y)):
			return _refuse("f-trail")
		if i < 5:
			var g: float = room.ground(p.x, p.y)
			lowest = minf(lowest, g)
			highest = maxf(highest, g)
	## The floor heaves up toward the wall, and a piece is as wide as the heave: it stands a
	## little over the lowest of the floor under it, on a footing down to that, and the heap
	## may bury the far side of it so far and no more.
	var base: float = minf(lowest + (highest - lowest) * 0.3, lowest + 0.7) - 0.04
	var tall: float = float(spec.tall) * size
	if highest - base > tall * maxf(float(spec.bury), 0.5):
		return _refuse("f-bury")
	for i in [0, 1, 2, 3, 4]:
		var p: Vector2 = points[i]
		if base + tall > _ceiling(p.x, p.y) - 0.3:
			return _refuse("f-roof")
		if p.y < room.CROSSROADS_EYE.z - 0.4:
			for k in [0.0, 0.5, 1.0]:
				if room._blocks_crossroads(Vector3(p.x, base + tall * float(k), p.y), 0.5):
					return _refuse("f-cross")
	return {"x": x, "z": z, "yaw": yaw, "half": half, "tall": tall, "base": base, "scale": size, "low": (lowest - base) / size - 0.35, "side": side, "far": far}

static func _overlaps(x: float, z: float, yaw: float, half: Vector2, other: Dictionary) -> bool:
	## Whether a corner or the middle of this footprint lies in the other's, with a step between.
	var turned := Basis(Vector3.UP, yaw)
	var back_turn := Basis(Vector3.UP, - float(other.yaw))
	var reach: Vector2 = (other.half as Vector2) + Vector2(0.5, 0.5)
	for corner in CORNERS:
		var p: Vector3 = turned * Vector3(corner.x * half.x, 0.0, corner.y * half.y) + Vector3(x - float(other.x), 0.0, z - float(other.z))
		var seen: Vector3 = back_turn * p
		if absf(seen.x) < reach.x and absf(seen.z) < reach.y:
			return true
	return false

func _hides_arc(p: Vector2) -> bool:
	## Whether a point of the floor is between the fight's camera and the creatures' arc
	## (z = -4.4 - 0.28 |x|, out to 7.4 either side and a creature's width more), or on it: the
	## sight line through the point is followed to the arc.
	var px: float = absf(p.x)
	var pz: float = p.y + 1.0
	var along: float = EYE.y - pz - 0.28 * px
	if along <= 0.01:
		return true
	var t: float = (EYE.y + 4.4) / along
	return t >= 1.0 and t * px <= ARC_HALF + 0.9

func _wall(x: float, z: float) -> float:
	## How far from the middle the vault's wall stands at the floor, on this side (kept by the
	## half metre: the vault's noise is slow, and this is asked a great many times).
	var key: int = int(round(z * 2.0)) * 2 + (1 if x > 0.0 else 0)
	if not _walls.has(key):
		_walls[key] = absf(room._shell_point(0.12 if x > 0.0 else PI - 0.12, z).x)
	return _walls[key]

func _ceiling(x: float, z: float) -> float:
	## The vault's height over a point of the floor.
	var wide: float = maxf(1.0, absf(room._shell_point(0.0 if x > 0.0 else PI, z).x))
	var high: float = room._shell_point(PI * 0.5, z).y
	return high * sqrt(maxf(0.0, 1.0 - pow(x / wide, 2.0)))

func _take_up(spot: Dictionary) -> void:
	## Loose scatter standing in a piece's footprint (boulders, spikes, basalt, shards, moss) is
	## taken up, so nothing grows through a wall, and so is what stands just before it, in the
	## way of whoever is looking; and the small props a piece was let stand over.
	var c: float = cos(float(spot.yaw))
	var s: float = sin(float(spot.yaw))
	var reach: Vector2 = (spot.half as Vector2) + Vector2(0.4, 0.4)
	var top: float = float(spot.base) + float(spot.tall) + 0.4
	for child in room.get_children():
		var node := child as MultiMeshInstance3D
		if node == null or node.multimesh == null:
			continue
		var multi: MultiMesh = node.multimesh
		## (A lava seam or a patch of moss lies flat and hides nothing: before a piece it stays.)
		var before: float = 0.0 if (multi.mesh is BoxMesh or multi.mesh is CylinderMesh) else 3.4
		var kept: Array = []
		for i in range(multi.instance_count):
			var at: Transform3D = multi.get_instance_transform(i)
			var dx: float = at.origin.x - float(spot.x)
			var dz: float = at.origin.z - float(spot.z)
			var along: float = dx * c - dz * s
			var out: float = dx * s + dz * c
			if absf(along) < reach.x and out > - reach.y and out < reach.y + before and at.origin.y < top:
				continue
			kept.append(at)
		if kept.size() < multi.instance_count:
			multi.instance_count = kept.size()
			for i in range(kept.size()):
				multi.set_instance_transform(i, kept[i])
	var gone: Array = []
	for held in _held:
		if not bool(held.soft) or held.node == null or not is_instance_valid(held.node):
			continue
		var dx: float = held.at.x - float(spot.x)
		var dz: float = held.at.y - float(spot.z)
		var r: float = float(held.r)
		if absf(dx * c - dz * s) < reach.x + r and absf(dx * s + dz * c) < reach.y + r:
			gone.append(held)
	for held in _held:
		## A cap goes with its stem.
		if bool(held.soft) and not gone.has(held) and gone.any(func(other: Dictionary) -> bool: return (other.at as Vector2).distance_to(held.at) < 1.2):
			gone.append(held)
	for held in gone:
		if held.node != null and is_instance_valid(held.node):
			(held.node as Node).queue_free()
		_held.erase(held)

func _notice(at: Vector3, turn: float) -> void:
	## A post with a board on it, where a notice was posted. The board is bare.
	var foot := Vector3(at.x, _drop(at.x, at.z) - 0.2, at.z)
	_box(foot + Vector3(0, 1.1, 0), Vector3(0.14, 2.2, 0.14), _wood)
	var facing := Basis(Vector3.UP, turn)
	_box(foot + Vector3(0, 1.75, 0) + facing * Vector3(0, 0, 0.1), Vector3(0.95, 0.66, 0.07), _wood.lightened(0.35), facing)
	_box(foot + Vector3(0, 1.75, 0) + facing * Vector3(0, 0, 0.145), Vector3(0.7, 0.44, 0.02), _pale.lightened(0.25), facing)

func _shaft(foot: Vector3, sides: int, low: float, high: float, height: float, tone: Color, drums: int, turn: Basis = Basis.IDENTITY, spin: float = 0.0, top: bool = true) -> void:
	## A column's shaft in its drums: flat sides, a dark joint between one drum and the next.
	for i in range(drums):
		var t0: float = float(i) / float(drums)
		var t1: float = float(i + 1) / float(drums)
		var r0: float = lerpf(low, high, t0)
		var r1: float = lerpf(low, high, t1)
		var gap: float = 0.04 if i < drums - 1 else 0.0
		_prism(foot + turn * Vector3(0.0, height * t0, 0.0), sides, r0, r1, height * (t1 - t0) - gap, tone if i % 2 == 0 else tone.darkened(0.05), turn, spin, top and i == drums - 1)
		if gap > 0.0:
			_prism(foot + turn * Vector3(0.0, height * t1 - gap, 0.0), sides, r1 * 0.9, r1 * 0.9, gap, _dark, turn, spin, false)

func _boat(place: Transform3D, long: float, tone: Color) -> void:
	## An open racing boat on its keel: two flat sides from the keel to the rail, drawn to a
	## stem at the bow and cut off square at the stern, dark inside, two thwarts across it.
	## `place` stands the middle of its keel (x along it, bow toward -x).
	var stations: Array = [[-0.5, 0.0, 0.3, 1.0], [-0.3, 0.36, 0.06, 0.72], [0.0, 0.52, 0.0, 0.6], [0.3, 0.46, 0.02, 0.62], [0.5, 0.3, 0.12, 0.7]]
	var whole: Transform3D = _at * place
	for i in range(stations.size() - 1):
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		for side in [-1.0, 1.0]:
			var k0: Vector3 = whole * Vector3(float(a[0]) * long, float(a[2]), 0.0)
			var k1: Vector3 = whole * Vector3(float(b[0]) * long, float(b[2]), 0.0)
			var r0: Vector3 = whole * Vector3(float(a[0]) * long, float(a[3]), side * float(a[1]))
			var r1: Vector3 = whole * Vector3(float(b[0]) * long, float(b[3]), side * float(b[1]))
			var out: Vector3 = whole.basis * Vector3(0, -0.5, side)
			_quad(k0, k1, r1, r0, Lowpoly.shade(tone if side > 0.0 else tone.darkened(0.12), _rng, 0.05), out)
			_quad(k0, k1, r1, r0, _dark.lightened(0.12), - out)
	var stern: Array = stations[stations.size() - 1]
	var x: float = float(stern[0]) * long
	for way in [1.0, -1.0]:
		Lowpoly.tri(_tool, whole * Vector3(x, float(stern[2]), 0.0), whole * Vector3(x, float(stern[3]), float(stern[1])), whole * Vector3(x, float(stern[3]), - float(stern[1])), tone.darkened(0.1) if way > 0.0 else _dark, whole.basis * Vector3(way, 0, 0))
	for thwart in [-0.12, 0.2]:
		var from: Vector3 = place * Vector3(thwart * long, 0.5, -0.42)
		var to: Vector3 = place * Vector3(thwart * long, 0.5, 0.42)
		_rod(from, to, 0.1, tone.lightened(0.1))

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: Color, facing: Vector3) -> void:
	## Lowpoly.quad for this file's many flats: one normal for both halves, turned to `facing`.
	var normal: Vector3 = (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		normal = (c - a).cross(d - a)
		if normal.length_squared() < 1e-12:
			return
	normal = normal.normalized()
	var order: Array = [a, c, b, a, d, c]
	if normal.dot(facing) < 0.0:
		normal = - normal
		order = [a, b, c, a, c, d]
	for point in order:
		_tool.set_normal(normal)
		_tool.set_color(tone)
		_tool.add_vertex(point)

# --- the kit: shapes, each cut into the piece's one mesh -----------------------------------------
##
## All in the piece's own space (x along it, y up from its base, z toward its front), placed by
## `_at`. `_tool` is the surface being cut: the stone, or what glows.

func _glowing() -> void:
	## What is cut from here on glows (until `_tool` is set back to `_solid`).
	if _glow == null:
		_glow = Lowpoly.begin()
	_tool = _glow

func _gold() -> void:
	_glowing()

func _drop(x: float, z: float) -> float:
	## The floor's height under a point of the piece, in the piece's own measure.
	var world: Vector3 = _at * Vector3(x, 0.0, z)
	return (room.ground(world.x, world.z) - _at.origin.y) / float(_spot.scale)

func _box(centre: Vector3, size: Vector3, tone: Color, turn: Basis = Basis.IDENTITY, jitter: float = 0.0) -> void:
	## A box about `centre`, turned about its own middle, its corners pushed about by `jitter`.
	var h := size * 0.5
	var corners: Array = []
	for z in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for x in [-1.0, 1.0]:
				var point := Vector3(x * h.x, y * h.y, z * h.z)
				if jitter > 0.0:
					point += Vector3(_rng.randf_range(-jitter, jitter), _rng.randf_range(-jitter, jitter), _rng.randf_range(-jitter, jitter))
				corners.append(_at * (centre + turn * point))
	var facing: Basis = _at.basis * turn
	for face in BOX_FACES:
		_quad(corners[face[0]], corners[face[1]], corners[face[2]], corners[face[3]], Lowpoly.shade(tone, _rng, 0.05), facing * (face[4] as Vector3))

func _taper(low: Vector3, low_size: Vector2, high: Vector3, high_size: Vector2, tone: Color) -> void:
	## A hood: a rectangle at `low` drawn in to a smaller one at `high` (both level), its
	## four sides and its top.
	var a: Array = []
	var b: Array = []
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		a.append(_at * (low + Vector3(corner.x * low_size.x * 0.5, 0.0, corner.y * low_size.y * 0.5)))
		b.append(_at * (high + Vector3(corner.x * high_size.x * 0.5, 0.0, corner.y * high_size.y * 0.5)))
	var middle: Vector3 = _at * ((low + high) * 0.5)
	for i in range(4):
		var j: int = (i + 1) % 4
		_quad(a[i], a[j], b[j], b[i], Lowpoly.shade(tone, _rng, 0.06), (a[i] + a[j] + b[i] + b[j]) * 0.25 - middle)
	_quad(b[0], b[1], b[2], b[3], tone.lightened(0.1), _at.basis * Vector3.UP)

func _taper_along(nose: Vector3, nose_size: Vector2, tail: Vector3, tail_size: Vector2, tone: Color) -> void:
	## A wedge along x from a small end to a large one (sizes are height, depth): a bellows.
	var a: Array = []
	var b: Array = []
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		a.append(_at * (nose + Vector3(0.0, corner.x * nose_size.x * 0.5, corner.y * nose_size.y * 0.5)))
		b.append(_at * (tail + Vector3(0.0, corner.x * tail_size.x * 0.5, corner.y * tail_size.y * 0.5)))
	var middle: Vector3 = _at * ((nose + tail) * 0.5)
	for i in range(4):
		var j: int = (i + 1) % 4
		_quad(a[i], a[j], b[j], b[i], Lowpoly.shade(tone, _rng, 0.08), (a[i] + a[j] + b[i] + b[j]) * 0.25 - middle)
	_quad(b[0], b[1], b[2], b[3], tone.darkened(0.1), _at.basis * (tail - nose))
	_quad(a[0], a[1], a[2], a[3], tone.darkened(0.2), _at.basis * (nose - tail))

func _prism(foot: Vector3, sides: int, low: float, high: float, height: float, tone: Color, turn: Basis = Basis.IDENTITY, spin: float = 0.0,
		top: bool = true, bottom: bool = false, lid: Color = Color(0, 0, 0, 0)) -> void:
	## Flat sides round an axis (`turn`'s up) from radius `low` at `foot` to `high` at
	## `height`: a column, a drum, a pipe, a bowl. `lid` colors the top when it is not the sides'.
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
			Lowpoly.tri(_tool, ring_high[i], ring_high[j], centre_high, tone.lightened(0.1) if lid.a <= 0.0 else lid, facing * Vector3.UP)
		if bottom:
			Lowpoly.tri(_tool, ring_low[i], ring_low[j], centre_low, tone.darkened(0.15), facing * Vector3.DOWN)

func _ring(centre: Vector3, turn: Basis, sides: int, outer: float, inner: float, half: float, tone: Color, skip: Array = [], other: Color = Color(0, 0, 0, 0)) -> void:
	## A rim of flat lengths round `turn`'s z axis, `half` thick either side of `centre`: a
	## wheel, a flange, a basin's wall, a door's frame. `skip` leaves lengths out (a break);
	## `other` colors every second length.
	var facing: Basis = _at.basis * turn
	for i in range(sides):
		if skip.has(i):
			continue
		var a0: float = TAU * float(i) / float(sides) + PI / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides) + PI / float(sides)
		var d0 := Vector3(cos(a0), sin(a0), 0.0)
		var d1 := Vector3(cos(a1), sin(a1), 0.0)
		var shade: Color = other if other.a > 0.0 and i % 2 == 1 else tone
		var of: Array = [_at * (centre + turn * (d0 * outer + Vector3(0, 0, half))), _at * (centre + turn * (d1 * outer + Vector3(0, 0, half)))]
		var ob: Array = [_at * (centre + turn * (d0 * outer - Vector3(0, 0, half))), _at * (centre + turn * (d1 * outer - Vector3(0, 0, half)))]
		var nf: Array = [_at * (centre + turn * (d0 * inner + Vector3(0, 0, half))), _at * (centre + turn * (d1 * inner + Vector3(0, 0, half)))]
		var nb: Array = [_at * (centre + turn * (d0 * inner - Vector3(0, 0, half))), _at * (centre + turn * (d1 * inner - Vector3(0, 0, half)))]
		var out: Vector3 = facing * ((d0 + d1) * 0.5)
		_quad(of[0], of[1], ob[1], ob[0], Lowpoly.shade(shade, _rng, 0.05), out)
		_quad(nf[0], nf[1], nb[1], nb[0], shade.darkened(0.2), - out)
		_quad(nf[0], of[0], of[1], nf[1], Lowpoly.shade(shade.lightened(0.06), _rng, 0.04), facing * Vector3(0, 0, 1))
		_quad(nb[0], ob[0], ob[1], nb[1], shade.darkened(0.1), facing * Vector3(0, 0, -1))
		if skip.has((i + 1) % sides) or skip.has((i + sides - 1) % sides):
			## The broken ends of a rim with a length out of it.
			_quad(nf[0], of[0], ob[0], nb[0], shade.darkened(0.12), facing * Vector3(sin(a0), - cos(a0), 0))
			_quad(nf[1], of[1], ob[1], nb[1], shade.darkened(0.12), facing * Vector3(- sin(a1), cos(a1), 0))

func _extrude(origin: Transform3D, profile: PackedVector2Array, half: float, tone: Color) -> void:
	## A flat outline (x along, y up) pushed out `half` either side of the plane it is drawn
	## in: an arch's span, a gable, an anvil.
	var place: Transform3D = _at * origin
	var front: Array = []
	var rear: Array = []
	for point in profile:
		front.append(place * Vector3(point.x, point.y, half))
		rear.append(place * Vector3(point.x, point.y, - half))
	var cuts: PackedInt32Array = Geometry2D.triangulate_polygon(profile)
	for i in range(0, cuts.size(), 3):
		Lowpoly.tri(_tool, front[cuts[i]], front[cuts[i + 1]], front[cuts[i + 2]], Lowpoly.shade(tone, _rng, 0.04), place.basis * Vector3.BACK)
		Lowpoly.tri(_tool, rear[cuts[i]], rear[cuts[i + 1]], rear[cuts[i + 2]], tone.darkened(0.08), place.basis * Vector3.FORWARD)
	## Which way round the outline runs decides which side of an edge is out.
	var area: float = 0.0
	for i in range(profile.size()):
		var next: Vector2 = profile[(i + 1) % profile.size()]
		area += profile[i].x * next.y - next.x * profile[i].y
	var way: float = 1.0 if area > 0.0 else -1.0
	for i in range(profile.size()):
		var j: int = (i + 1) % profile.size()
		var edge: Vector2 = profile[j] - profile[i]
		_quad(front[i], front[j], rear[j], rear[i], Lowpoly.shade(tone, _rng, 0.06), place.basis * Vector3(edge.y * way, - edge.x * way, 0.0))

func _rod(from: Vector3, to: Vector3, thick: float, tone: Color) -> void:
	## A square stick from one point to another.
	var along: Vector3 = to - from
	if along.length_squared() < 0.0001:
		return
	var up: Vector3 = Vector3.UP if absf(along.normalized().y) < 0.95 else Vector3.BACK
	_box((from + to) * 0.5, Vector3(thick, thick, along.length()), tone, Basis.looking_at(along, up))

func _lump(centre: Vector3, radius: float, tone: Color, squash: Vector3 = Vector3.ONE, rough: float = 0.18) -> void:
	## A knocked-about icosahedron: living rock, rubble, a bush, a coal.
	var built: Array = Lowpoly._ico()
	var points: Array = []
	for point in built[0]:
		var p: Vector3 = point
		points.append(_at * (centre + p * radius * squash * (1.0 + _rng.randf_range(- rough, rough))))
	var middle: Vector3 = _at * centre
	for face in built[1]:
		var a: Vector3 = points[face[0]]
		var b: Vector3 = points[face[1]]
		var c: Vector3 = points[face[2]]
		Lowpoly.tri(_tool, a, b, c, Lowpoly.shade(tone, _rng, 0.1), (a + b + c) / 3.0 - middle)

func _pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	## A pane of crystal glass seen from both sides, cut in two facets (three corners make a
	## pane of one: pass the first again as the last).
	var tone: Color = _glow_tone()
	var points: Array = [_at * a, _at * b, _at * c, _at * d]
	var front: Vector3 = _at.basis * (b - a).cross(c - a)
	for side in [1.0, -1.0]:
		Lowpoly.tri(_tool, points[0], points[1], points[2], Lowpoly.shade(tone.lightened(0.12), _rng, 0.08), front * side)
		Lowpoly.tri(_tool, points[0], points[2], points[3], Lowpoly.shade(tone.darkened(0.12), _rng, 0.08), front * side)

func _shard(at: Vector3, size: float) -> void:
	## A splinter of glass lying on the floor.
	var tone: Color = _glow_tone()
	var turn := Basis(Vector3.UP, _rng.randf() * TAU)
	var a: Vector3 = _at * (at + turn * Vector3(size, 0.0, 0.0))
	var b: Vector3 = _at * (at + turn * Vector3(- size * 0.6, 0.0, size * 0.5))
	var c: Vector3 = _at * (at + turn * Vector3(- size * 0.4, size * 0.5, - size * 0.5))
	Lowpoly.tri(_tool, a, b, c, tone.lightened(0.15), Vector3.UP)
	Lowpoly.tri(_tool, a, b, c, tone.darkened(0.1), Vector3.DOWN)

func _crystal(at: Vector3, radius: float, length: float) -> void:
	## A drop of cut crystal: four flats to a point, up or (a negative length) down.
	var tone: Color = _glow_tone()
	var tip: Vector3 = _at * (at + Vector3(0.0, length, 0.0))
	var ring: Array = []
	for i in range(4):
		var angle: float = TAU * float(i) / 4.0 + 0.4
		ring.append(_at * (at + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)))
	var middle: Vector3 = _at * (at + Vector3(0.0, length * 0.3, 0.0))
	for i in range(4):
		var j: int = (i + 1) % 4
		Lowpoly.tri(_tool, ring[i], ring[j], tip, tone.lightened(0.2) if i % 2 == 0 else tone.darkened(0.08), (ring[i] + ring[j] + tip) / 3.0 - middle)

# --- the kit: what is broken ---------------------------------------------------------------------
##
## The owner's marks on the first pass (December 15, 2026): nothing whole, and nothing standing
## alone in the middle of a room. A piece is a length of something larger. Its wall runs on into
## the rock (`_wing`), its top is broken (`_stump`, `_ragged`, `_snapped`), what fell from it
## lies at its foot (`_rubble`), its faces are cracked (`_crack`), and deeper in the mine the
## Fracture grows through it (`_fracture`). All in the piece's own space, like the shapes above.

## The Fracture's own color, in every hall: the Rift's dark crystal and its violet edge.
const FRACTURE_BODY := Color("2a2040")
const FRACTURE_EDGE := Color("8a5aff")

func _reach(z: float = 0.0, from: float = 0.0) -> float:
	## How far it is from `from` along the piece's +x to the vault's wall, at the piece's own
	## depth `z`, in the piece's measure (10 when the wall is farther than that).
	var x: float = from
	while x < from + 10.0:
		var world: Vector3 = _at * Vector3(x, 0.0, z)
		if absf(world.x) >= _wall(world.x, world.z) - 0.1:
			return x - from
		x += 0.4
	return 10.0

func _stump(centre: Vector3, size: Vector3, tone: Color, bite: float = 0.35, turn: Basis = Basis.IDENTITY, jitter: float = 0.015) -> void:
	## A box broken off at the top: `centre` and `size` are the whole box's, and each of its four
	## top corners is down by up to `bite` of its height (one is always left whole). The break is
	## cut in two facets, a little darker than the faces.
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
	Lowpoly.tri(_tool, corners[2], corners[3], corners[7], Lowpoly.shade(tone.darkened(0.1), _rng, 0.05), up)
	Lowpoly.tri(_tool, corners[2], corners[7], corners[6], Lowpoly.shade(tone.darkened(0.17), _rng, 0.05), up)

func _ragged(origin: Transform3D, long: float, high: float, half: float, tone: Color, low: float = 0.4, steps: int = 4, foot: float = 0.0) -> void:
	## A wall broken down along its length: its whole height at its start (x = 0 of `origin`),
	## stepping down in broken courses to `low` at `long`. `half` is half its thickness; `foot`
	## is its underside (below 0 to go on into the ground).
	var profile := PackedVector2Array([Vector2(0.0, foot), Vector2(0.0, high)])
	var y: float = high
	var slip: float = minf(0.16, long * 0.15 / float(steps))
	for i in range(steps):
		var x: float = long * (float(i) + _rng.randf_range(0.45, 0.8)) / float(steps)
		profile.append(Vector2(x, y - _rng.randf_range(0.0, 0.1)))
		y = lerpf(high, low, float(i + 1) / float(steps)) + _rng.randf_range(-0.1, 0.1) * (high - low) / float(steps)
		profile.append(Vector2(x + slip, y))
	profile.append(Vector2(long, y - 0.04))
	profile.append(Vector2(long, foot))
	_extrude(origin, profile, half, tone)

func _snapped(foot: Vector3, sides: int, low: float, high: float, height: float, tone: Color, turn: Basis = Basis.IDENTITY, spin: float = 0.0,
		slant: float = 0.5, toward: float = 0.0) -> void:
	## A shaft snapped off: flat sides like `_prism` to `height` at its highest, the break
	## falling away by `slant` (of its width) toward the angle `toward`, and darker.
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
		Lowpoly.tri(_tool, ring_high[i], ring_high[j], centre_high, Lowpoly.shade(tone.darkened(0.15), _rng, 0.06), facing * Vector3.UP)

func _rubble(centre: Vector3, spread: Vector2, count: int, tone: Color, size: float = 0.4) -> void:
	## What fell: broken blocks on the floor about `centre` (its height is not read), within
	## `spread` either way, half sunk and lying every way; one in three is a rough lump.
	for i in range(count):
		var x: float = centre.x + _rng.randf_range(- spread.x, spread.x)
		var z: float = centre.z + _rng.randf_range(- spread.y, spread.y)
		var s: float = size * _rng.randf_range(0.6, 1.25)
		var floor_here: float = _drop(x, z)
		if i % 3 == 2:
			_lump(Vector3(x, floor_here + s * 0.25, z), s * 0.6, tone.darkened(0.08), Vector3(1.2, 0.7, 1.0), 0.25)
		else:
			var turn := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, _rng.randf_range(-0.4, 0.4))
			_box(Vector3(x, floor_here + s * 0.22, z), Vector3(s * _rng.randf_range(1.0, 1.7), s * 0.8, s), Lowpoly.shade(tone, _rng, 0.08), turn, s * 0.06)

func _crack(a: Vector3, b: Vector3, wide: float, facing: Vector3) -> void:
	## A crack down a face from `a` to `b` (both on it; `facing` is the way the face looks, in
	## the piece's space): three dark slivers in the stone, widest where it starts.
	var along: Vector3 = b - a
	var side: Vector3 = facing.cross(along)
	if side.length_squared() < 1e-8:
		return
	side = side.normalized()
	var lift: Vector3 = facing.normalized() * 0.015
	var points: Array = [a, a.lerp(b, 0.36) + side * wide * 2.4, a.lerp(b, 0.66) - side * wide * 1.6, b]
	var widths: Array = [wide, wide * 0.8, wide * 0.5, 0.0]
	var keep: SurfaceTool = _tool
	_tool = _solid
	for i in range(3):
		var p0: Vector3 = (points[i] as Vector3) + lift
		var p1: Vector3 = (points[i + 1] as Vector3) + lift
		var w0: Vector3 = side * float(widths[i])
		var w1: Vector3 = side * float(widths[i + 1])
		_quad(_at * (p0 - w0), _at * (p0 + w0), _at * (p1 + w1), _at * (p1 - w1), _dark, _at.basis * facing)
	_tool = keep

func _wing(from: float, high: float, thick: float, tone: Color, z: float = 0.0, most: float = 8.0) -> float:
	## The wall a piece is a length of, running on from its +x end into the rock: lengths of
	## masonry from `from` out to the vault's wall and a little into it, each broken at the top,
	## their feet following the heap. Returns how far it ran.
	var reach: float = minf(_reach(z, from), most) + 0.9
	var x: float = from
	var i: int = 0
	while x < from + reach - 0.2:
		var long: float = minf(_rng.randf_range(1.2, 2.0), from + reach - x)
		var floor_here: float = minf(_drop(x, z), _drop(x + long, z)) - 0.35
		var top: float = maxf(high * _rng.randf_range(0.6, 1.0), floor_here + 0.9)
		_stump(Vector3(x + long * 0.5, (top + floor_here) * 0.5, z), Vector3(long + 0.02, top - floor_here, thick), tone if i % 2 == 0 else tone.darkened(0.06), 0.3)
		x += long
		i += 1
	return reach

func _spike(at: Vector3, radius: float, length: float, tone: Color, lean: Basis = Basis.IDENTITY, edge: Color = Color(0, 0, 0, 0)) -> void:
	## A crystal in the stone's own mesh (it gives no light): four flats to a point along
	## `lean`'s up, every second one in `edge` when that is given.
	var tip: Vector3 = _at * (at + lean * Vector3(0.0, length, 0.0))
	var ring: Array = []
	for i in range(4):
		var angle: float = TAU * float(i) / 4.0 + 0.4
		ring.append(_at * (at + lean * Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)))
	var middle: Vector3 = _at * (at + lean * Vector3(0.0, length * 0.3, 0.0))
	for i in range(4):
		var j: int = (i + 1) % 4
		Lowpoly.tri(_tool, ring[i], ring[j], tip, (edge if edge.a > 0.0 and i % 2 == 0 else Lowpoly.shade(tone, _rng, 0.1)), (ring[i] + ring[j] + tip) / 3.0 - middle)

func _fracture(at: Vector3, size: float, count: int = 4) -> void:
	## The Fracture through the stone: a burst of dark crystal out of `at`, leaning every way,
	## the same in every hall. For the deeper stretches (`wear` 1 and 2).
	var keep: SurfaceTool = _tool
	_tool = _solid
	for i in range(count):
		var lean := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(0.15, 0.95))
		var long: float = size * _rng.randf_range(0.6, 1.3)
		_spike(at + lean * Vector3(0.0, - long * 0.15, 0.0), long * _rng.randf_range(0.16, 0.24), long, FRACTURE_BODY, lean, FRACTURE_EDGE.darkened(_rng.randf_range(0.0, 0.3)))
	_tool = keep

func _ribbon(points: Array, wide: float, across: Vector3 = Vector3.RIGHT) -> void:
	## Running water down a line of points, from where it comes to where it lands: a band `wide`
	## across (`across` is the way its width lies, in the piece's space). It is cut into the
	## piece's running surface whatever `_tool` is, and hung by `_hang_flow`.
	if _flow == null:
		_flow = Lowpoly.begin()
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
			_flow.set_color(Color.WHITE)
			_flow.add_vertex(corners[k])
		run += long
