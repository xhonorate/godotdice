extends "res://view/battle/ruins.gd"
## The Quarry: the first dig, long worked out. Its set pieces, cut with the kit ruins.gd holds (which also finds each
## its place). A piece is cut in its own space: x along it with +x toward the vault's wall and
## -x toward the middle of the room, y up from its base, z toward the party.
##
## Round 2 (December 16, 2026; the owner's marks are in build/ruins/ROUND2.md): nothing is whole
## and nothing stands alone. Every wall piece is a length of the dig's own face, cut square from
## the living rock: it comes out of the vault's wall at full height and steps down in its
## lifts to nothing toward the room. A wall piece is stood with its +x end sunk in the rock, so
## what is worth seeing is cut from its open end to a little past its middle (x from -3.4 to
## about 1), and the rest only carries the face on into the wall. The quarrymen's gear (shear
## legs, a sledge on its rollers, wedges, the great saw) lies broken where they left it. Deeper, the
## face has come down on the works and the Fracture is through it.

const SET: Dictionary = {
	"column": {"half": Vector2(3.4, 1.8), "tall": 5.2, "big": 1.55, "bury": 0.6, "shadow": true, "where": "wall"},
	"bench": {"half": Vector2(3.4, 1.8), "tall": 4.6, "big": 1.6, "bury": 0.65, "shadow": true, "where": "wall"},
	"hoist": {"half": Vector2(3.4, 1.8), "tall": 5.0, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall"},
	"steps": {"half": Vector2(3.4, 2.0), "tall": 4.8, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall"},
	"guard_wall": {"half": Vector2(3.4, 1.3), "tall": 4.0, "big": 1.7, "bury": 0.6, "shadow": true, "where": "wall", "until": 1},
	"sledge": {"half": Vector2(2.1, 1.25), "tall": 2.3, "big": 1.3, "bury": 0.85, "shadow": true, "where": "floor"},
	"drums": {"half": Vector2(2.2, 1.3), "tall": 2.0, "big": 1.5, "bury": 0.85, "shadow": true, "where": "floor", "until": 1},
	"slide": {"half": Vector2(3.4, 1.9), "tall": 5.0, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall", "from": 1},
	"riven": {"half": Vector2(3.4, 1.8), "tall": 5.0, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall", "from": 1},
	"great_saw": {"half": Vector2(3.8, 1.35), "tall": 5.7, "big": 1.3, "bury": 0.6, "shadow": true, "where": "wall", "only": "warden"},
}

func _pieces() -> Dictionary:
	return SET

# --- the dig's own shapes --------------------------------------------------------------------

func _face_tone() -> Color:
	## Living rock where it was cut: a little paler than the vault's rough face.
	return _rough.lightened(0.14)

func _cut_face(from: float, to: float, z: float, deep: float, high: float, tone: Color, bite: float = 0.12) -> void:
	## A length of quarried face: living rock cut square in lifts side by side, the first at its
	## whole height and no two the same after it. It runs on into the vault's wall.
	var x: float = from
	var i: int = 0
	while x < to - 0.3:
		var long: float = minf(_rng.randf_range(1.3, 2.1), to - x)
		if to - x - long < 0.7:
			long = to - x
		var top: float = high * (1.0 if i == 0 else _rng.randf_range(0.84, 1.04))
		_stump(Vector3(x + long * 0.5, (top + _low) * 0.5, z), Vector3(long + 0.02, top - _low, deep), tone if i % 2 == 0 else tone.darkened(0.05), bite)
		x += long
		i += 1
	_wing(to, high * 0.9, deep, tone, z, 4.0)

func _benches(from: float, long: float, high: float, z: float, deep: float, tone: Color, low: float = 0.6, steps: int = 3) -> void:
	## The face stepping down toward the middle of the room, in the lifts it was cut in.
	_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(from, 0.0, z)), long, high, deep * 0.5, tone, low, steps, _low)

func _lying(x: float, z: float, radius: float, long: float, tone: Color, yaw: float, sunk: float = 0.25, sides: int = 8) -> void:
	## A drum or a log lying on the floor where it fell (its middle at x, z), a little sunk.
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, - PI * 0.5)
	var centre := Vector3(x, _drop(x, z) + radius * (1.0 - sunk), z)
	_prism(centre - turn * Vector3(0.0, long * 0.5, 0.0), sides, radius, radius, long, tone, turn, _rng.randf() * 0.7, true, true)

func _wedges(from: Vector3, to: Vector3, count: int) -> void:
	## A line of iron wedges still in the cut they were driven into.
	for i in range(count):
		var at: Vector3 = from.lerp(to, (float(i) + 0.5) / float(count))
		_box(at + Vector3(0.0, 0.04, 0.0), Vector3(0.2, 0.26, 0.22), _iron.lightened(0.3), Basis(Vector3.BACK, _rng.randf_range(-0.15, 0.15)))

func _slung(centre: Vector3, size: Vector3, tone: Color, turn: Basis) -> void:
	## A cut block with the iron sling still round it.
	_box(centre, size, tone, turn, 0.02)
	_box(centre, Vector3(0.18, size.y + 0.08, size.z + 0.08), _iron.lightened(0.25), turn)

func _channel(x: float, low: float, high: float, z: float) -> void:
	## A channel the quarrymen cut down a face to part one block from the next.
	_box(Vector3(x, (low + high) * 0.5, z), Vector3(0.14, high - low, 0.06), _dark)

# --- the pieces --------------------------------------------------------------------------------

func _build_column() -> void:
	## A column never finished: its shaft cut free on three sides and still joined at the back
	## to the face it was cut down from, the uncut block over it, and the next one marked out
	## beside it. It cracked before it was freed (0), snapped and left its head hanging from
	## the block (1), or was never more than a squared blank whose block has come down (2).
	var face: Color = _face_tone()
	var high: float = 4.9
	var at: float = -1.1
	_cut_face(-2.4, 3.4, -1.05, 1.3, high, face)
	_benches(-2.4, 1.0, high * 0.66, -1.05, 1.3, face.darkened(0.03), 1.3, 2)
	## The bench it stands on, and the niche behind it, in shadow.
	_box(Vector3(0.3, (1.0 + _low) * 0.5, 0.35), Vector3(6.2, 1.0 - _low, 1.5), face.lightened(0.05), Basis.IDENTITY, 0.02)
	_stump(Vector3(-3.0, (0.55 + _low) * 0.5, 0.45), Vector3(0.8, 0.55 - _low, 1.3), face.darkened(0.02), 0.4)
	_box(Vector3(at, 2.75, -0.385), Vector3(1.8, 3.5, 0.06), _dark)
	_channel(0.6, 1.6, 4.3, -0.385)
	_channel(1.9, 1.2, 4.0, -0.385)
	var foot := Vector3(at, 1.0, -0.15)
	var over := Vector3(at, 4.72, -0.3)
	var block := Vector3(2.0, 0.85, 1.5)
	_prism(foot, 8, 0.78, 0.74, 0.22, _stone, Basis.IDENTITY, PI / 8.0, false)
	match variant:
		0:
			_shaft(foot + Vector3(0.0, 0.22, 0.0), 8, 0.64, 0.61, 1.9, _pale, 2, Basis.IDENTITY, PI / 8.0, true)
			_shaft(foot + Vector3(-0.14, 2.16, 0.1), 8, 0.61, 0.58, 1.2, _pale.darkened(0.05), 1, Basis(Vector3.BACK, 0.05), PI / 8.0 + 0.25, false)
			_box(foot + Vector3(0.0, 2.14, 0.0), Vector3(1.0, 0.05, 1.0), _dark)
			_box(over, block, face.lightened(0.04), Basis.IDENTITY, 0.04)
			_crack(Vector3(at + 0.3, 5.1, 0.46), Vector3(at - 0.2, 4.32, 0.46), 0.06, Vector3(0, 0, 1))
		1:
			_snapped(foot + Vector3(0.0, 0.22, 0.0), 8, 0.64, 0.62, 1.75, _pale, Basis.IDENTITY, PI / 8.0, 0.55, PI * 0.8)
			_prism(Vector3(at, 3.45, -0.15), 8, 0.52, 0.58, 0.87, _pale.darkened(0.04), Basis.IDENTITY, PI / 8.0, false, true)
			_box(over, block, face.lightened(0.04), Basis.IDENTITY, 0.04)
			_lying(-2.6, 1.8, 0.6, 1.0, _pale, 0.35)
			_lying(-1.3, 2.0, 0.6, 0.8, _stone, -0.5, 0.4)
			_prism(Vector3(-2.5, 1.0, 0.5), 8, 0.6, 0.6, 0.7, _pale.darkened(0.03), Basis(Vector3.BACK, 0.12), 0.3)
		2:
			_stump(foot + Vector3(0.0, 1.5, 0.0), Vector3(1.3, 2.6, 1.3), _stone, 0.14)
			_snapped(foot + Vector3(0.0, 2.4, 0.0), 8, 0.6, 0.58, 1.2, _pale, Basis.IDENTITY, PI / 8.0, 0.5, PI * 0.75)
			## Its block, come down on the bench and broken.
			_stump(Vector3(-2.5, 1.42, 0.45), Vector3(1.5, 0.85, 1.3), face.lightened(0.04), 0.45, Basis(Vector3.UP, -0.3) * Basis(Vector3.BACK, -0.16))
			_box(Vector3(-1.4, _drop(-1.4, 1.8) + 0.3, 1.8), Vector3(0.9, 0.8, 0.8), face, Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.5), 0.03)
	_crack(Vector3(0.0, 4.4, -0.39), Vector3(0.15, 1.3, -0.39), 0.07, Vector3(0, 0, 1))
	_rubble(Vector3(-1.2, 0.0, 1.7), Vector2(1.9, 0.5), 4 + 2 * wear, _stone, 0.42)
	if wear >= 1:
		_fracture(Vector3(at - 1.3, 1.0, 0.2), 1.3 + 0.5 * float(wear), 3 + 2 * wear)
		_crack(Vector3(-2.2, 4.2, -0.39), Vector3(-2.0, 1.2, -0.39), 0.08, Vector3(0, 0, 1))
	if wear >= 2:
		_fracture(Vector3(at + 1.0, 2.2, -0.35), 1.8, 5)

func _build_bench() -> void:
	## A face half cut: the lift the quarrymen were on when they stopped, its blocks channelled
	## round and never freed. One was split along a line of iron wedges, one was taken, one has
	## come away and lies before it; which is which is the variant.
	var face: Color = _face_tone()
	var high: float = 4.5
	var lift: float = 1.4
	_cut_face(-2.0, 3.4, -1.15, 1.2, high, face)
	_benches(-2.0, 1.4, high * 0.7, -1.15, 1.2, face.darkened(0.03), lift + 0.5, 2)
	_box(Vector3(0.0, (lift + _low) * 0.5, 0.0), Vector3(6.8, lift - _low, 1.15), face.lightened(0.04), Basis.IDENTITY, 0.02)
	_stump(Vector3(0.3, (0.65 + _low) * 0.5, 1.05), Vector3(6.0, 0.65 - _low, 1.1), face.darkened(0.02), 0.3)
	var states: Array = [["joined", "split", "gone", "tall", "tall"], ["gone", "joined", "fallen", "tall", "joined"], ["split", "tall", "joined", "fallen", "tall"]][variant]
	for i in range(5):
		var x: float = -2.72 + 1.38 * float(i)
		var tone: Color = _pale if i % 2 == 0 else _stone
		var state: String = str(states[i])
		match state:
			"joined":
				_box(Vector3(x, lift + 0.5, -0.05), Vector3(1.22, 1.0, 1.0), tone, Basis.IDENTITY, 0.02)
			"tall":
				## Two lifts high, the upper one still rough.
				_box(Vector3(x, lift + 0.5, -0.05), Vector3(1.22, 1.0, 1.0), tone, Basis.IDENTITY, 0.02)
				_stump(Vector3(x, lift + 1.55, -0.1), Vector3(1.26, 1.1, 0.95), face.lightened(0.02), 0.3)
			"split":
				_box(Vector3(x - 0.36, lift + 0.47, 0.0), Vector3(0.56, 1.0, 1.0), tone.darkened(0.05), Basis(Vector3.BACK, 0.16))
				_box(Vector3(x + 0.34, lift + 0.5, -0.05), Vector3(0.56, 1.0, 1.0), tone, Basis(Vector3.BACK, -0.05))
				_box(Vector3(x, lift + 0.42, -0.05), Vector3(0.12, 0.84, 0.9), _dark)
				_wedges(Vector3(x, lift + 1.0, -0.42), Vector3(x, lift + 1.0, 0.42), 4)
			"gone":
				_box(Vector3(x, lift + 0.03, -0.05), Vector3(1.24, 0.06, 1.0), face.darkened(0.14))
			"fallen":
				_box(Vector3(x, lift + 0.03, -0.05), Vector3(1.24, 0.06, 1.0), face.darkened(0.14))
				_box(Vector3(x - 0.3, _drop(x - 0.3, 1.95) + 0.32, 1.95), Vector3(1.22, 1.0, 1.0), tone, Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.55), 0.02)
		## The channel between this block and the next.
		if i < 4 and state != "gone" and state != "fallen" and not str(states[i + 1]) in ["gone", "fallen"]:
			_box(Vector3(x + 0.69, lift + 0.42, -0.05), Vector3(0.1, 0.84, 0.9), _dark)
	_crack(Vector3(0.3, 4.3, -0.54), Vector3(0.0, 2.6, -0.54), 0.07, Vector3(0, 0, 1))
	_rubble(Vector3(-1.4, 0.0, 2.0), Vector2(1.9, 0.4), 3 + 2 * wear, _stone, 0.4)
	if wear >= 1:
		var gone: int = maxi(states.find("gone"), states.find("fallen"))
		var x: float = -2.72 + 1.38 * float(maxi(gone, 0))
		_fracture(Vector3(x, lift + 0.1, 0.0), 1.2 + 0.5 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		## A slab of the face come down on the row.
		_stump(Vector3(0.2, lift + 1.2, 0.1), Vector3(1.9, 2.6, 0.7), face.darkened(0.04), 0.3, Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, 0.12))
		_fracture(Vector3(-2.6, 0.5, 1.2), 1.3, 4)

func _build_hoist() -> void:
	## Shear legs at the foot of a face: two timbers footed in sockets cut in the rock and lashed
	## at the head, the block they were lifting still in its sling. One leg has snapped at the
	## foot and the frame hangs canted (0), one has snapped in the middle and the head has gone
	## over against the face (1), or it is all down (2).
	var face: Color = _face_tone()
	var timber: Color = _wood.lightened(0.14)
	var chain: Color = _iron.lightened(0.25)
	_cut_face(-1.6, 3.4, -1.25, 1.1, 4.0, face)
	_benches(-1.6, 1.6, 2.8, -1.25, 1.1, face.darkened(0.03), 1.3)
	## The ledge, and the two sockets.
	_box(Vector3(0.3, (0.9 + _low) * 0.5, -0.2), Vector3(6.2, 0.9 - _low, 1.0), face.lightened(0.04), Basis.IDENTITY, 0.02)
	var left := Vector3(-2.9, 0.5, 0.7)
	var right := Vector3(0.4, 1.2, -0.05)
	_box(Vector3(left.x, (left.y + _low) * 0.5, left.z), Vector3(0.95, left.y - _low, 0.95), _stone, Basis.IDENTITY, 0.02)
	_box(Vector3(right.x, 1.05, right.z), Vector3(0.85, 0.3, 0.85), _stone)
	var floor_here: float = _drop(-1.5, 1.2)
	match variant:
		0:
			var head := Vector3(-1.95, 4.5, 0.55)
			var slipped := Vector3(-3.3, _drop(-3.3, 0.95) - 0.1, 0.95)
			_rod(left, left + Vector3(0.12, 0.9, 0.0), 0.3, timber.darkened(0.08))
			_rod(slipped, head + Vector3(0.1, 0.35, 0.0), 0.28, timber)
			_rod(right, head + Vector3(-0.15, 0.4, 0.0), 0.28, timber.darkened(0.06))
			_rod(slipped.lerp(head, 0.55), right.lerp(head, 0.55), 0.18, timber.lightened(0.08))
			_box(head, Vector3(0.5, 0.3, 0.5), chain)
			_rod(head, Vector3(0.6, 3.8, -0.9), 0.1, chain)
			_box(head - Vector3(0.0, 0.6, 0.0), Vector3(0.36, 0.55, 0.3), chain.darkened(0.1))
			var hung := Vector3(head.x + 0.1, floor_here + 0.85, head.z + 0.25)
			_rod(head - Vector3(0.0, 0.8, 0.0), hung + Vector3(0.0, 0.5, 0.0), 0.12, chain)
			_slung(hung, Vector3(1.35, 1.0, 1.0), _pale, Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, 0.22))
		1:
			var head := Vector3(-0.3, 3.75, -0.55)
			_rod(left, head + Vector3(0.2, 0.2, 0.0), 0.28, timber)
			_rod(right, Vector3(0.2, 2.5, 0.1), 0.28, timber.darkened(0.06))
			_rod(head, Vector3(-1.1, 1.2, 0.35), 0.26, timber.darkened(0.03))
			_box(head, Vector3(0.5, 0.3, 0.5), chain)
			## The block, down and split, its chain slack over it.
			var fell := Vector3(-1.7, floor_here + 0.42, 1.25)
			_slung(fell + Vector3(-0.45, 0.0, 0.0), Vector3(0.75, 1.0, 1.0), _pale, Basis(Vector3.UP, 0.2) * Basis(Vector3.BACK, 0.28))
			_box(fell + Vector3(0.5, -0.08, 0.1), Vector3(0.7, 1.0, 1.0), _pale.darkened(0.05), Basis(Vector3.UP, 0.1) * Basis(Vector3.BACK, -0.35), 0.02)
			_rod(head - Vector3(0.0, 0.2, 0.0), fell + Vector3(-0.3, 0.6, -0.2), 0.12, chain)
			_box(fell + Vector3(-0.3, 0.72, -0.2), Vector3(0.36, 0.3, 0.5), chain.darkened(0.1), Basis(Vector3.RIGHT, 0.5))
		2:
			var head := Vector3(-1.2, floor_here + 0.3, 1.65)
			_rod(left, left + Vector3(0.1, 0.7, 0.0), 0.3, timber.darkened(0.08))
			_rod(left + Vector3(0.5, -0.15, 0.3), head, 0.28, timber)
			_rod(right + Vector3(-0.3, -0.05, 0.3), head + Vector3(0.25, 0.1, -0.1), 0.28, timber.darkened(0.06))
			_box(head, Vector3(0.5, 0.36, 0.5), chain, Basis(Vector3.UP, 0.5))
			var fell := Vector3(-2.5, _drop(-2.5, 1.5) + 0.36, 1.5)
			_slung(fell, Vector3(1.35, 1.0, 1.0), _pale, Basis(Vector3.UP, -0.3) * Basis(Vector3.RIGHT, 0.3))
			_rod(head, fell + Vector3(0.0, 0.5, 0.0), 0.12, chain)
	_rubble(Vector3(-0.4, 0.0, 1.3), Vector2(1.4, 0.5), 3 + 2 * wear, _stone, 0.4)
	_crack(Vector3(0.2, 3.7, -0.69), Vector3(-0.1, 1.2, -0.69), 0.07, Vector3(0, 0, 1))
	if wear >= 1:
		_fracture(Vector3(-0.6, 0.9, 0.1), 1.3 + 0.5 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(-2.6, floor_here + 0.1, 1.1), 1.4, 4)

func _build_steps() -> void:
	## A stair cut in the living rock, up to a doorway into the face. Treads have broken out of
	## it (which is the variant), the door's piers are down or going, and its lintel lies where
	## it fell.
	var face: Color = _face_tone()
	var high: float = 4.6
	var back: float = -1.45
	_cut_face(-2.9, 3.4, back, 1.1, high, face)
	_stump(Vector3(-3.15, (1.5 + _low) * 0.5, back), Vector3(0.5, 1.5 - _low, 1.1), face.darkened(0.03), 0.4)
	## The flight, up from the party's side to the landing under the door.
	var rise: float = 0.31
	var run: float = 0.4
	var middle: float = -1.6
	var wide: float = 2.0
	var gone: Array = [[2, 3], [0, 1], [4]][variant]
	for i in range(6):
		var top: float = rise * float(i + 1)
		var z: float = 1.9 - run * (float(i) + 0.5)
		if gone.has(i):
			_stump(Vector3(middle + 0.3, (top * 0.5 + _low) * 0.5, z), Vector3(wide * 0.6, top * 0.5 - _low, run + 0.02), _shade, 0.5)
			continue
		_box(Vector3(middle, (top + _low) * 0.5, z), Vector3(wide, top - _low, run), _stone if i % 2 == 0 else _pale, Basis.IDENTITY, 0.012)
	var landing: float = rise * 6.0
	var front: float = back + 0.55
	_box(Vector3(middle + 0.3, (landing + _low) * 0.5, (front - 0.5 + run * 0.0) * 0.5 - 0.02), Vector3(wide + 0.6, landing - _low, 0.5 - front), _stone, Basis.IDENTITY, 0.012)
	## The doorway, and what is left of its piers and lintel.
	_box(Vector3(middle, landing + 1.0, front + 0.02), Vector3(1.0, 2.0, 0.06), _dark)
	var lintel := Vector3(1.9, 0.36, 0.5)
	var pier := Vector3(0.46, 2.2, 0.5)
	match variant:
		0:
			_stump(Vector3(middle - 0.74, landing + 0.7, front + 0.24), Vector3(pier.x, 1.4, pier.z), _pale, 0.4)
			_box(Vector3(middle + 0.74, landing + 1.1, front + 0.24), pier, _pale, Basis.IDENTITY, 0.015)
			_box(Vector3(middle + 0.1, landing + 1.55, front + 0.3), lintel, _stone, Basis(Vector3.BACK, 0.72), 0.02)
		1:
			_stump(Vector3(middle - 0.74, landing + 0.5, front + 0.24), Vector3(pier.x, 1.0, pier.z), _pale, 0.4)
			_stump(Vector3(middle + 0.74, landing + 0.85, front + 0.24), Vector3(pier.x, 1.7, pier.z), _pale, 0.3)
			_box(Vector3(middle - 0.3, rise * 4.0 + 0.2, 0.5), lintel, _stone, Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.5), 0.02)
		2:
			_box(Vector3(middle - 0.74, landing + 1.1, front + 0.24), pier, _pale, Basis.IDENTITY, 0.015)
			_box(Vector3(middle + 0.05, landing + 2.38, front + 0.24), lintel, _stone, Basis(Vector3.BACK, 0.04), 0.02)
			_stump(Vector3(middle + 0.74, landing + 0.4, front + 0.24), Vector3(pier.x, 0.8, pier.z), _pale, 0.4)
			## The other pier, down beside the stair.
			_box(Vector3(middle + 1.7, _drop(middle + 1.7, 1.0) + 0.3, 1.0), Vector3(pier.y * 0.7, pier.x, pier.z), _pale.darkened(0.04), Basis(Vector3.UP, 1.1) * Basis(Vector3.BACK, 0.15), 0.02)
	## The stair's side wall toward the rock, and the bench the flight was cut from.
	_ragged(Transform3D(Basis(Vector3.UP, - PI * 0.5), Vector3(middle + wide * 0.5 + 0.2, 0.0, front + 0.1)), 2.3, landing + 1.0, 0.18, _shade.lightened(0.1), 0.6, 3, _low)
	_stump(Vector3(1.6, (1.3 + _low) * 0.5, -0.3), Vector3(3.4, 1.3 - _low, 1.3), face.lightened(0.04), 0.2)
	_channel(0.6, 1.4, 4.0, front + 0.01)
	_channel(2.0, 1.4, 3.8, front + 0.01)
	_rubble(Vector3(middle + 0.2, 0.0, 2.2), Vector2(1.4, 0.3), 4 + 2 * wear, _stone, 0.42)
	_crack(Vector3(-0.3, 4.4, front + 0.01), Vector3(-0.5, 2.6, front + 0.01), 0.07, Vector3(0, 0, 1))
	if wear >= 1:
		_fracture(Vector3(middle - 0.9, rise * 2.0, 1.2), 1.2 + 0.5 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(middle + 0.2, landing + 0.1, front + 0.2), 1.7, 5)

func _build_guard_wall() -> void:
	## The wall of the dig's guard post, loop holes in it: broken down toward the room with its
	## gate beyond and the lintel hanging (0), its gate at the room end and the outer pier down
	## (1), or breached through the middle (2).
	var thick: float = 0.8
	var high: float = 3.4
	var foot: float = 0.3
	var gate: float = high + 0.5
	_box(Vector3(0.0, (foot + _low) * 0.5, 0.0), Vector3(6.8, foot - _low, 1.2), _shade, Basis.IDENTITY, 0.015)
	var loops: Array = []
	var solid: float = 2.0
	match variant:
		0:
			_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(-0.75, foot, 0.0)), 2.6, high, thick * 0.5, _pale, 0.5, 4)
			_stump(Vector3(-0.35, foot + gate * 0.5, 0.0), Vector3(0.8, gate, 1.0), _stone, 0.1)
			_box(Vector3(1.55, foot + gate * 0.5, 0.0), Vector3(0.8, gate, 1.0), _stone, Basis.IDENTITY, 0.015)
			## The lintel, one end still on its pier.
			_box(Vector3(0.7, foot + 2.8, 0.05), Vector3(2.5, 0.4, 0.85), _pale, Basis(Vector3.BACK, 0.72), 0.02)
			loops = [-1.4]
			solid = 1.95
		1:
			_stump(Vector3(-3.0, foot + 0.55, 0.0), Vector3(0.8, 1.1, 1.0), _stone, 0.4)
			_box(Vector3(-2.9, _drop(-2.9, 1.2) + 0.3, 1.2), Vector3(1.6, 0.8, 0.9), _stone.darkened(0.04), Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.12), 0.02)
			_box(Vector3(-1.7, foot + gate * 0.5, 0.0), Vector3(0.8, gate, 1.0), _stone, Basis.IDENTITY, 0.015)
			_box(Vector3(-1.7, foot + gate + 0.1, 0.0), Vector3(1.0, 0.22, 1.2), _pale)
			loops = [-0.5, 1.0]
			solid = -1.3
		2:
			_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(-2.0, foot, 0.0)), 1.4, 1.7, thick * 0.5, _pale, 0.4, 3)
			_rubble(Vector3(-1.3, 0.0, 0.4), Vector2(0.7, 0.6), 5, _stone, 0.5)
			_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(-0.3, foot, 0.0)), 0.9, high * 0.85, thick * 0.5, _stone, 1.0, 2)
			loops = [0.8]
			solid = -0.3
	## The wall whole, from there into the rock.
	var x: float = solid
	var i: int = 0
	while x < 3.4:
		var long: float = minf(_rng.randf_range(1.5, 2.2), 3.4 - x)
		_stump(Vector3(x + long * 0.5, foot + high * 0.5, 0.0), Vector3(long + 0.02, high * (1.0 if i == 0 else _rng.randf_range(0.85, 1.0)), thick), _pale if i % 2 == 0 else _stone, 0.14)
		x += long
		i += 1
	_wing(3.4, high * 0.9, thick, _stone, 0.0, 4.0)
	for at in loops:
		_box(Vector3(float(at), foot + 1.9, thick * 0.5 + 0.005), Vector3(0.2, 1.0, 0.03), _dark)
	_rubble(Vector3(-2.2, 0.0, 1.0), Vector2(1.2, 0.4), 5 + 2 * wear, _stone, 0.42)
	_crack(Vector3(0.6 + solid * 0.3, foot + high * 0.95, thick * 0.5 + 0.01), Vector3(0.3 + solid * 0.3, foot + 0.9, thick * 0.5 + 0.01), 0.06, Vector3(0, 0, 1))
	if wear >= 1:
		_fracture(Vector3(-1.0, foot, 0.5), 1.5, 5)

func _build_sledge() -> void:
	## A stone sledge on its rollers on the haul road, under the low face the road ran along,
	## and the block it carried, squared at one end and rough at the other. The sledge has
	## settled on a broken runner (0), the block has run off its nose (1), or it split on the
	## way and half of it lies beside the road (2).
	var face: Color = _face_tone()
	## The road: three slabs settled out of level.
	var road: float = 0.24
	for i in range(3):
		var x: float = -1.36 + 1.36 * float(i)
		_stump(Vector3(x, (road + _low) * 0.5, 0.2), Vector3(1.32, road - _low, 1.9), _stone if i % 2 == 0 else _shade.lightened(0.12), 0.06, Basis(Vector3.BACK, _rng.randf_range(-0.035, 0.035)), 0.02)
	var along := Basis(Vector3.RIGHT, PI * 0.5)
	var bed := Transform3D(Basis(Vector3.RIGHT, 0.13) * Basis(Vector3.BACK, 0.04), Vector3(0.2, road + 0.52, 0.2))
	var rollers: Array = [-1.0, 0.2, 1.3]
	match variant:
		1:
			bed = Transform3D(Basis(Vector3.BACK, -0.07), Vector3(0.6, road + 0.5, 0.2))
			rollers = [0.0, 1.3]
			_lying(-1.5, 1.0, 0.2, 1.5, _wood, 0.6, 0.3, 6)
		2:
			bed = Transform3D(Basis(Vector3.RIGHT, 0.24) * Basis(Vector3.BACK, -0.03), Vector3(0.1, road + 0.46, 0.2))
	for x in rollers:
		_prism(Vector3(float(x), road + 0.2, -0.65), 6, 0.2, 0.2, 1.7, _wood, along, 0.3, true, true)
	## The sledge: two runners and the bars across them.
	for side in [-0.5, 0.5]:
		_box(bed * Vector3(0.0, 0.0, float(side)), Vector3(3.0, 0.26, 0.26), _wood.lightened(0.1), bed.basis, 0.01)
	for bar in [-1.1, 0.0, 1.1]:
		_box(bed * Vector3(float(bar), 0.2, 0.0), Vector3(0.24, 0.16, 1.4), _wood.lightened(0.2), bed.basis)
	var size := Vector3(1.9, 1.1, 1.15)
	var on := Vector3(0.1, 0.28 + size.y * 0.5, 0.0)
	match variant:
		0:
			_box(bed * on, size, _pale, bed.basis, 0.02)
			_lump(bed * (on + Vector3(0.95, -0.05, 0.0)), 0.6, face, Vector3(0.8, 0.95, 1.0), 0.16)
			_crack(bed * (on + Vector3(-0.3, 0.55, 0.585)), bed * (on + Vector3(-0.25, -0.2, 0.585)), 0.06, bed.basis * Vector3(0, 0, 1))
		1:
			var nose := Vector3(-1.1, _drop(-1.1, 0.25) + 0.55, 0.25)
			var tip := Basis(Vector3.UP, 0.12) * Basis(Vector3.BACK, 0.42)
			_box(nose, size, _pale, tip, 0.02)
			_lump(nose + tip * Vector3(0.95, -0.05, 0.0), 0.6, face, Vector3(0.8, 0.95, 1.0), 0.16)
		2:
			_box(bed * (on + Vector3(0.5, 0.0, -0.05)), Vector3(1.0, size.y, size.z), _pale, bed.basis, 0.02)
			_lump(bed * (on + Vector3(1.0, -0.05, -0.05)), 0.6, face, Vector3(0.8, 0.95, 1.0), 0.16)
			_wedges(bed * (on + Vector3(-0.02, 0.5, -0.4)), bed * (on + Vector3(-0.02, 0.5, 0.4)), 3)
			_box(Vector3(-0.9, _drop(-0.9, 1.05) + 0.36, 1.05), Vector3(0.9, size.y, size.z), _pale.darkened(0.05), Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 1.2), 0.02)
	_rubble(Vector3(1.2, 0.0, 1.05), Vector2(0.8, 0.2), 3 + 2 * wear, _stone, 0.36)
	if wear >= 1:
		_fracture(Vector3(1.7, road, 0.8), 1.1 + 0.4 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(-1.6, road, -0.6), 1.4, 4)

func _build_drums() -> void:
	## A column that was cut, stood on its plinth and fell: the foot of it, and its drums lying
	## where they went, in a line toward the room (0), thrown forward with the capital on them
	## (1), or two only, one split, and the socket bare (2). The dig's low face runs behind.
	var plinth := Vector3(1.25, 0.34, -0.3)
	_box(Vector3(plinth.x, (plinth.y + _low) * 0.5, plinth.z), Vector3(1.8, plinth.y - _low, 1.8), _stone, Basis.IDENTITY, 0.02)
	var cap := Vector3(-0.3, 0.0, 0.8)
	match variant:
		0:
			_snapped(plinth, 8, 0.68, 0.64, 1.5, _pale, Basis.IDENTITY, PI / 8.0, 0.5, PI)
			_lying(0.0, -0.1, 0.62, 0.95, _pale, 0.1)
			_lying(-1.1, 0.15, 0.6, 0.95, _stone, -0.15, 0.35)
			_lying(-2.05, -0.2, 0.58, 0.7, _pale, 0.5, 0.45)
		1:
			_snapped(plinth, 8, 0.68, 0.66, 0.9, _pale, Basis.IDENTITY, PI / 8.0, 0.5, PI * 0.5)
			_lying(0.9, 0.75, 0.62, 0.95, _pale, 1.3)
			_lying(-0.2, 0.2, 0.6, 0.95, _stone, 0.9, 0.35)
			_lying(-1.6, 0.6, 0.58, 0.9, _pale, 0.3, 0.4)
			cap = Vector3(-1.5, 0.0, -0.6)
		2:
			_box(plinth + Vector3(0.0, 0.02, 0.0), Vector3(1.1, 0.04, 1.1), _dark)
			_lying(-0.2, 0.0, 0.62, 0.95, _pale, 0.2, 0.3)
			## One split down its length: two halves lying open.
			_box(Vector3(-1.6, _drop(-1.6, 0.4) + 0.2, 0.4), Vector3(1.0, 0.5, 1.1), _stone, Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.2), 0.03)
			_box(Vector3(-1.7, _drop(-1.7, 0.9) + 0.16, 0.9), Vector3(1.0, 0.5, 1.1), _stone.darkened(0.05), Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, -0.3), 0.03)
	## The capital, half sunk.
	var at := Vector3(cap.x, _drop(cap.x, cap.z) + 0.1, cap.z)
	var tilt := Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.35)
	_prism(at, 8, 0.56, 0.76, 0.3, _stone, tilt, 0.0, false, true)
	_stump(at + tilt * Vector3(0.0, 0.44, 0.0), Vector3(1.45, 0.28, 1.45), _pale, 0.5, tilt)
	_rubble(Vector3(0.6, 0.0, 1.0), Vector2(1.4, 0.25), 3 + 2 * wear, _stone, 0.36)
	if wear >= 1:
		_fracture(Vector3(0.3, 0.1, -0.8), 1.3, 5)

func _build_slide() -> void:
	## Where the face came down (the deeper stretches): a slab the height of it sheared off and
	## fell on the works, the scar dark behind it and the Fracture grown out of the scar. The
	## slab leans back on the face it left (0), lies broken across the ledge (1), or has gone
	## over sideways onto a block (2). The timbers under it were a hoist.
	var face: Color = _face_tone()
	var high: float = 4.8
	var timber: Color = _wood.lightened(0.14)
	_cut_face(-2.2, 3.4, -1.25, 1.1, high, face)
	_benches(-2.2, 1.2, high * 0.62, -1.25, 1.1, face.darkened(0.03), 1.3, 2)
	_box(Vector3(0.2, (0.8 + _low) * 0.5, -0.2), Vector3(6.4, 0.8 - _low, 1.0), face.lightened(0.04), Basis.IDENTITY, 0.02)
	## The scar.
	var scar := Vector3(-0.6, 2.9, -0.685)
	_box(scar, Vector3(2.4, 3.6, 0.06), _dark.lightened(0.1))
	var slab: Color = face.lightened(0.06)
	match variant:
		0:
			var lean := Basis(Vector3.RIGHT, -0.36) * Basis(Vector3.BACK, 0.05)
			_stump(Vector3(-0.7, 1.75, 0.35), Vector3(2.3, 2.3, 0.7), slab, 0.2, lean)
			_stump(Vector3(-0.5, 3.35, -0.2), Vector3(2.0, 1.2, 0.7), slab.darkened(0.05), 0.5, lean * Basis(Vector3.BACK, -0.08))
			_rod(Vector3(-2.2, 0.8, 0.2), Vector3(-3.1, 2.3, 0.9), 0.26, timber)
			_rod(Vector3(-1.2, 0.75, 0.9), Vector3(-2.9, _drop(-2.9, 1.7) + 0.1, 1.7), 0.26, timber.darkened(0.06))
		1:
			_stump(Vector3(-1.4, 1.0, 0.5), Vector3(2.3, 0.7, 2.0), slab, 0.3, Basis(Vector3.RIGHT, 0.28) * Basis(Vector3.BACK, 0.1))
			_stump(Vector3(0.4, 0.75, 0.9), Vector3(1.5, 0.7, 1.7), slab.darkened(0.05), 0.4, Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.45) * Basis(Vector3.BACK, -0.2))
			_rod(Vector3(-2.2, 0.9, 0.7), Vector3(-3.3, 2.0, 1.2), 0.26, timber)
			_rod(Vector3(-0.8, _drop(-0.8, 1.8) + 0.1, 1.8), Vector3(-2.7, _drop(-2.7, 1.9) + 0.2, 1.9), 0.26, timber.darkened(0.06))
		2:
			var lean := Basis(Vector3.BACK, 0.62) * Basis(Vector3.RIGHT, -0.12)
			_stump(Vector3(-1.4, 1.9, 0.3), Vector3(2.2, 3.2, 0.75), slab, 0.25, lean)
			_slung(Vector3(-2.85, _drop(-2.85, 0.5) + 0.45, 0.5), Vector3(1.0, 1.0, 1.0), _pale, Basis(Vector3.UP, 0.2))
			_rod(Vector3(-0.4, 0.8, 0.6), Vector3(0.8, 2.4, 0.9), 0.26, timber)
	_fracture(scar + Vector3(0.2, -0.7, 0.2), 2.0 + 0.4 * float(wear), 6)
	_fracture(Vector3(0.9, 0.8, 0.2), 1.2, 3)
	_crack(Vector3(-1.9, 4.6, -0.69), Vector3(-2.0, 2.4, -0.69), 0.08, Vector3(0, 0, 1))
	_rubble(Vector3(-1.0, 0.0, 1.7), Vector2(2.0, 0.5), 7 + wear, face, 0.5)

func _build_riven() -> void:
	## A half-cut face the Fracture has come up through (the deeper stretches): the lift and
	## its uncut blocks parted either side of a cleft, each half leaning away, and the dark
	## crystal standing out of it higher than the face. Where the cleft runs is the variant.
	var face: Color = _face_tone()
	var high: float = 4.3
	var lift: float = 1.3
	var cleft: float = [-2.2, -1.4, -0.6][variant]
	var gap: float = 0.5
	for side in [-1.0, 1.0]:
		var near: float = cleft + side * gap
		var far: float = 3.4 if side > 0.0 else -3.3
		var long: float = absf(far - near)
		if long < 0.5:
			continue
		var middle: float = (near + far) * 0.5
		var lean := Basis(Vector3.BACK, -0.1 * side)
		var top: float = high * (1.0 if side > 0.0 else 0.7)
		_stump(Vector3(middle, (top + _low) * 0.5, -1.1), Vector3(long, top - _low, 1.2), face if side > 0.0 else face.darkened(0.04), 0.22, lean)
		_stump(Vector3(middle, (lift + _low) * 0.5, 0.0), Vector3(long, lift - _low, 1.1), face.lightened(0.04), 0.1, lean)
		## The blocks it carries, gone over with it.
		var count: int = mini(int(long / 1.35), 3)
		for i in range(count):
			var x: float = near + side * (0.7 + 1.35 * float(i))
			var slip: float = (x - middle) * tan(0.1 * side)
			_box(Vector3(x, lift + 0.48 + slip, -0.05), Vector3(1.2, 1.0, 1.0), _pale if i % 2 == 0 else _stone, lean * Basis(Vector3.BACK, _rng.randf_range(-0.05, 0.05)), 0.02)
	## The lowest step, and what came up.
	_stump(Vector3(0.2, (0.5 + _low) * 0.5, 1.0), Vector3(6.0, 0.5 - _low, 1.0), face.darkened(0.03), 0.35)
	_box(Vector3(cleft, (lift + _low) * 0.5, -0.4), Vector3(gap * 1.6, lift - _low, 2.0), _dark)
	for i in range(3 + wear):
		var lean := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(0.03, 0.3))
		var at := Vector3(cleft + _rng.randf_range(-0.3, 0.3), 0.3, -0.9 + 0.5 * float(i))
		_spike(at, _rng.randf_range(0.36, 0.5), high * _rng.randf_range(0.75, 1.15) - 0.3 * float(i), FRACTURE_BODY, lean, FRACTURE_EDGE.darkened(_rng.randf_range(0.0, 0.25)))
	_fracture(Vector3(cleft, lift * 0.6, 0.5), 1.6 + 0.3 * float(wear), 5)
	## A block lifted off the lift on the crystal's shoulder.
	_box(Vector3(cleft + 0.3, lift + 1.55, 0.25), Vector3(1.15, 0.95, 0.95), _pale, Basis(Vector3.BACK, -0.5) * Basis(Vector3.RIGHT, 0.3), 0.02)
	_rubble(Vector3(cleft, 0.0, 1.8), Vector2(1.7, 0.4), 6 + wear, face, 0.45)

func _build_great_saw() -> void:
	## The great saw (a Warden's hall only; a dig has one): two pylons cut from the living rock,
	## the beam across them, and the saw that hung from it in its frame, over the last block it
	## was set to, the cut half way down. A pylon has snapped and the beam's end is down on the
	## block (0), the beam has broken in the middle and the saw lies before the block (1), or the
	## far pylon is down, the beam with it, and the blade is bent over the block (2).
	var face: Color = _face_tone()
	var timber: Color = _wood.lightened(0.14)
	var chain: Color = _iron.lightened(0.25)
	var blade: Color = _iron.lightened(0.4)
	var high: float = 5.5
	var bed: float = 0.5
	var near := -2.95
	var far := -0.1
	_cut_face(0.7, 3.8, -0.55, 1.2, 4.6, face)
	_stump(Vector3(-1.5, (bed + _low) * 0.5, 0.0), Vector3(4.3, bed - _low, 2.3), face.lightened(0.04), 0.08)
	## The block, and the cut in it, along the saw.
	var block := Vector3(1.7, 2.5, 1.5)
	var middle: float = (near + far) * 0.5
	var cut: float = 1.3
	_box(Vector3(middle, bed + (block.y - cut) * 0.5, 0.0), Vector3(block.x, block.y - cut, block.z), _pale, Basis.IDENTITY, 0.02)
	_box(Vector3(middle, bed + block.y - cut * 0.5, -0.42), Vector3(block.x, cut, block.z * 0.5 - 0.09), _pale.darkened(0.04), Basis.IDENTITY, 0.02)
	_box(Vector3(near + 0.67, bed + block.y - cut * 0.5, 0.0), Vector3(0.05, cut, 0.2), _dark)
	var top: float = bed + block.y
	match variant:
		0:
			_stump(Vector3(near, bed + 1.6, 0.0), Vector3(1.0, 3.2, 1.1), _stone, 0.25)
			_taper(Vector3(far, bed, 0.0), Vector2(1.05, 1.15), Vector3(far, high, 0.0), Vector2(0.8, 0.9), _stone)
			_box(Vector3(middle, top - cut * 0.5, 0.42), Vector3(block.x, cut, block.z * 0.5 - 0.09), _pale, Basis.IDENTITY, 0.02)
			## The beam, its near end down on the broken pylon.
			_rod(Vector3(far + 0.3, high + 0.2, 0.0), Vector3(near - 0.2, bed + 3.3, 0.1), 0.42, timber)
			## The saw in its frame, hanging by the one chain left, the blade's end in the cut.
			var hang := Vector3(middle + 0.5, 4.7, 0.05)
			_rod(hang, hang + Vector3(-0.15, -0.9, 0.0), 0.1, chain)
			var skew := Basis(Vector3.BACK, 0.22)
			var frame := Transform3D(skew, Vector3(middle, top + 0.75, 0.02))
			_box(frame * Vector3(0.0, 0.55, 0.0), Vector3(2.5, 0.2, 0.2), timber.lightened(0.1), skew)
			for side in [-1.0, 1.0]:
				_box(frame * Vector3(side * 1.2, -0.05, 0.0), Vector3(0.18, 1.2, 0.18), timber, skew)
			_box(frame * Vector3(0.0, -0.6, 0.0), Vector3(2.4, 0.5, 0.07), blade, skew)
		1:
			_taper(Vector3(near, bed, 0.0), Vector2(1.05, 1.15), Vector3(near, high * 0.92, 0.0), Vector2(0.82, 0.92), _stone)
			_taper(Vector3(far, bed, 0.0), Vector2(1.05, 1.15), Vector3(far, high, 0.0), Vector2(0.8, 0.9), _stone)
			_rod(Vector3(near - 0.3, high * 0.92 + 0.2, 0.0), Vector3(middle - 0.15, 3.9, 0.15), 0.42, timber)
			_rod(Vector3(far + 0.3, high + 0.2, 0.0), Vector3(middle + 0.25, 4.3, -0.1), 0.42, timber.darkened(0.06))
			_rod(Vector3(middle + 0.25, 4.3, -0.1), Vector3(middle + 0.3, 3.3, -0.1), 0.1, chain)
			## The front of the block, sawn free, has gone over; the saw lies against it.
			var fell := Vector3(middle + 0.1, _drop(middle, 1.5) + 0.3, 1.5)
			_box(fell, Vector3(block.x, cut, block.z * 0.5 - 0.09), _pale, Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, 1.25), 0.02)
			var lean := Basis(Vector3.UP, -0.1) * Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, 0.08)
			var frame := Transform3D(lean, Vector3(middle - 0.2, bed + 0.75, 1.15))
			_box(frame * Vector3(0.0, 0.55, 0.0), Vector3(2.5, 0.2, 0.2), timber.lightened(0.1), lean)
			for side in [-1.0, 1.0]:
				_box(frame * Vector3(side * 1.2, -0.05, 0.0), Vector3(0.18, 1.2, 0.18), timber, lean)
			_box(frame * Vector3(0.0, -0.6, 0.0), Vector3(2.4, 0.5, 0.07), blade, lean)
		2:
			_taper(Vector3(near, bed, 0.0), Vector2(1.05, 1.15), Vector3(near, high, 0.0), Vector2(0.8, 0.9), _stone)
			_stump(Vector3(far, bed + 1.2, 0.0), Vector3(1.0, 2.4, 1.1), _stone, 0.3)
			_box(Vector3(middle, top - cut * 0.5, 0.42), Vector3(block.x, cut, block.z * 0.5 - 0.09), _pale, Basis.IDENTITY, 0.02)
			## The far pylon's head, down behind the block, and the beam gone with it.
			_stump(Vector3(far + 0.5, bed + 0.5, 0.95), Vector3(2.2, 0.9, 0.85), _stone.darkened(0.04), 0.3, Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, 0.1))
			_rod(Vector3(near + 0.2, high + 0.2, 0.0), Vector3(far - 0.1, top + 0.25, 0.3), 0.42, timber)
			## The blade, bent over the block where the beam drove it.
			_box(Vector3(middle - 0.55, top + 0.3, 0.02), Vector3(1.3, 0.5, 0.07), blade, Basis(Vector3.BACK, 0.3))
			_box(Vector3(middle + 0.5, top + 0.22, 0.02), Vector3(1.2, 0.5, 0.07), blade.darkened(0.08), Basis(Vector3.BACK, -0.45))
			_rod(Vector3(near + 0.3, high - 0.3, 0.05), Vector3(middle - 1.1, top + 0.6, 0.02), 0.1, chain)
	## The slot the saw's frame ran in, down the far pylon's face.
	_box(Vector3(far - 0.5, bed + 1.6, 0.0), Vector3(0.05, 2.0, 0.24), _dark)
	_crack(Vector3(middle + 0.4, top - cut - 0.1, block.z * 0.5 + 0.01), Vector3(middle + 0.2, bed + 0.1, block.z * 0.5 + 0.01), 0.07, Vector3(0, 0, 1))
	_rubble(Vector3(near + 0.4, 0.0, 1.5), Vector2(1.3, 0.3), 5 + 2 * wear, _stone, 0.45)
	if wear >= 1:
		_fracture(Vector3(near + 0.6, bed, 0.8), 1.5 + 0.5 * float(wear), 4 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(far + 0.2, bed + 2.2, 0.5), 1.6, 5)
