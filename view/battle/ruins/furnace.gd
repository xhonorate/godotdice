extends "res://view/battle/ruins.gd"
## The Furnace: the forges. Its set pieces, cut with the kit ruins.gd holds (which also finds each
## its place). A piece is cut in its own space: x along it with +x toward the vault's wall and
## -x toward the middle of the room, y up from its base, z toward the party.
##
## Round 2 (December 16, 2026, the owner's marks: "kinda empty, forge should be more destroyed,
## double anvils look strange. I don't want to lose the flowing lava elements"): every piece is
## a broken length of the forge hall coming out of the vault's wall, and the smiths' lava still
## runs in what is left of their channels. A wall piece's wall end is in the rock and under the
## heap, so what a piece is about stands in its open half (x below about 0.5).

const SET: Dictionary = {
	"range": {"half": Vector2(4.0, 1.9), "tall": 6.2, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall"},
	"race": {"half": Vector2(4.0, 1.5), "tall": 4.8, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall"},
	"blast": {"half": Vector2(4.0, 2.2), "tall": 6.2, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall"},
	"smithy": {"half": Vector2(3.6, 1.8), "tall": 5.4, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall"},
	"casting": {"half": Vector2(2.3, 1.5), "tall": 3.0, "big": 1.15, "bury": 0.85, "shadow": true, "where": "floor"},
	"stack": {"half": Vector2(2.6, 1.3), "tall": 2.4, "big": 1.1, "bury": 0.85, "shadow": true, "where": "floor"},
	"breach": {"half": Vector2(3.9, 1.7), "tall": 5.8, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall", "from": 1},
	"slag": {"half": Vector2(2.6, 1.5), "tall": 2.6, "big": 1.1, "bury": 0.85, "shadow": true, "where": "floor", "from": 1},
	"press": {"half": Vector2(4.2, 2.1), "tall": 6.8, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall", "only": "warden"},
}

func _pieces() -> Dictionary:
	return SET

# --- the forge range -----------------------------------------------------------------------------

func _build_range() -> void:
	## A forge range: a run of hearths built into one wall, each an arched mouth over its table,
	## under a hood drawn in to a flue. The hoods have caved in, the flues are snapped, bricks
	## lie spilled down the front, and one hearth is still faintly lit.
	var brick: Color = _brick()
	var soot: Color = _soot()
	## How each bay stands, from the room's end to the wall's: 0 standing, 1 its hood caved in,
	## 2 fallen, 3 under the rock.
	var bays: Array = ([[1, 0, 3], [0, 2, 0], [2, 1, 0]][variant] as Array).duplicate()
	var lit: int = [0, 0, 1][variant]
	for i in range(3):
		if int(bays[i]) == 0 and (wear >= 2 or (wear == 1 and i != lit)):
			bays[i] = 1
	## The wall the range is built against, high where it meets the rock.
	var highs: Array = []
	for i in range(3):
		var high: float = float([5.4, 4.4, 2.3, 5.6][int(bays[i])]) - 0.3 * float(wear)
		highs.append(high + _rng.randf_range(-0.25, 0.25))
		highs.append(high + _rng.randf_range(-0.7, 0.1))
	highs.append(5.2)
	_facade(-0.95, 0.3, _courses(-4.0, 4.0, highs), [], brick.darkened(0.1))
	_wing(4.0, 4.6, 0.6, brick.darkened(0.1), -0.95, 3.0)
	var first: bool = wear == 0
	for i in range(3):
		var c: float = -2.9 + 2.2 * float(i)
		var state: int = bays[i]
		var floor_here: float = _drop(c, 1.9)
		## The hearth's table, and the ash pit under it.
		if state == 2:
			_stump(Vector3(c, (0.95 + _low) * 0.5, 0.72), Vector3(2.2, 0.95 - _low, 1.06), _shade, 0.55)
		else:
			_box(Vector3(c, (0.9 + _low) * 0.5, 0.72), Vector3(2.2, 0.9 - _low, 1.06), _shade, Basis.IDENTITY, 0.015)
			_box(Vector3(c, 0.96, 0.74), Vector3(2.24, 0.12, 1.14), _stone)
			_box(Vector3(c, 0.42, 1.26), Vector3(0.9, 0.4, 0.04), _dark)
			_crack(Vector3(c + 0.6, 0.9, 1.26), Vector3(c + 0.9, 0.05, 1.26), 0.035, Vector3.BACK)
		match state:
			0:
				_facade(0.5, 0.25, [Vector2(c - 1.1, 3.3), Vector2(c + 0.68, 3.3), Vector2(c + 0.8, 3.04), Vector2(c + 1.1, 2.98)], [[c, 0.8, 1.9, 0.6]], soot)
				_box(Vector3(c - 0.2, 3.38, 0.55), Vector3(1.8, 0.16, 0.66), _stone)
				_hood(c, 3.46, 4.7, brick, false)
				## Its flue: up into the vault's roof on the first that stands, snapped on the rest.
				if first:
					var top: float = maxf(_roof(c, -0.2) + 0.5, 5.3)
					_box(Vector3(c, (4.7 + top) * 0.5, -0.22), Vector3(0.92, top - 4.7, 0.75), brick.darkened(0.05), Basis.IDENTITY, 0.02)
				else:
					var top: float = _rng.randf_range(5.5, 6.2) - 0.4 * float(wear)
					_stump(Vector3(c, (4.7 + top) * 0.5, -0.22), Vector3(0.92, top - 4.7, 0.75), brick.darkened(0.05), 0.45, Basis(Vector3.BACK, _rng.randf_range(-0.07, 0.07)))
				first = false
				_crack(Vector3(c + 0.45, 3.3, 0.76), Vector3(c + 0.98, 1.4, 0.76), 0.04, Vector3.BACK)
			1:
				## The mouth stands, broken open over its crown. The hood's front has fallen in:
				## its back and one cheek are left on the wall, the rest leans on the table.
				_facade(0.5, 0.25, [Vector2(c - 1.1, 3.25), Vector2(c - 0.55, 3.3), Vector2(c - 0.28, 2.74), Vector2(c + 0.22, 2.86), Vector2(c + 0.46, 3.3), Vector2(c + 1.1, 3.16)], [[c, 0.8, 1.9, 0.6]], soot)
				_hood(c, 3.3, 4.6, brick, true)
				_stump(Vector3(c + 0.05, 5.05, -0.5), Vector3(0.92, 0.9, 0.45), brick.darkened(0.05), 0.7)
				_lay(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.35, 0.35)) * Basis(Vector3.RIGHT, -0.62), Vector3(c + _rng.randf_range(-0.35, 0.35), floor_here + 0.02, 2.0)))
				_extrude(Transform3D.IDENTITY, PackedVector2Array([Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.25), Vector2(-0.2, 1.05), Vector2(-0.46, 1.3)]), 0.08, brick)
				_stand()
				_rubble(Vector3(c, 0.0, 1.75), Vector2(1.0, 0.3), 4, brick, 0.3)
			2:
				## A heap where it stood: the stub of a pier, its flue lying across the heap.
				_stump(Vector3(c + 0.85, (2.0 + _low) * 0.5, 0.5), Vector3(0.5, 2.0 - _low, 0.5), soot, 0.5)
				_lump(Vector3(c - 0.1, 0.45, 0.6), 1.05, brick.darkened(0.12), Vector3(1.25, 0.7, 1.0), 0.25)
				_lay(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.3, 0.7)) * Basis(Vector3.BACK, 1.35), Vector3(c + 0.75, 1.15, 0.95)))
				_stump(Vector3(0.0, 1.1, 0.0), Vector3(0.92, 2.2, 0.75), brick, 0.3)
				_box(Vector3(0.0, -0.01, 0.0), Vector3(0.66, 0.02, 0.5), _dark)
				_stand()
				_rubble(Vector3(c - 0.2, 0.0, 1.5), Vector2(1.1, 0.6), 6, brick, 0.34)
			3:
				## The rock has it: one pier and the spring of its arch show.
				_facade(0.5, 0.25, [Vector2(c - 1.1, 3.25), Vector2(c - 0.3, 3.3), Vector2(c - 0.36, 2.5), Vector2(c - 0.8, 1.9)], [], soot)
				_lump(Vector3(c + 0.6, 2.4, 0.1), 1.9, _rough, Vector3(1.0, 1.25, 0.85), 0.28)
				_lump(Vector3(c + 1.5, 4.4, -0.4), 1.6, _rough.darkened(0.06), Vector3(1.2, 0.9, 0.8), 0.28)
		if state == 0 or state == 1:
			_box(Vector3(c, 1.75, 0.2), Vector3(1.7, 1.6, 0.08), _dark)
			## Soot up the breast over the mouth.
			_extrude(Transform3D(Basis.IDENTITY, Vector3(c, 0.0, 0.752)), PackedVector2Array([Vector2(-0.5, 2.52), Vector2(0.5, 2.52), Vector2(0.2, 3.05), Vector2(-0.12, 2.86)]), 0.004, _dark.lightened(0.12))
			if i == lit:
				## The one still alight: coals low on the table, the glow behind them.
				_glowing()
				_box(Vector3(c, 1.12, 0.26), Vector3(1.3, 0.2, 0.05), Color("ff7a2a"))
				for k in range(4):
					_lump(Vector3(c + _rng.randf_range(-0.6, 0.6), 1.08, _rng.randf_range(0.5, 1.0)), _rng.randf_range(0.1, 0.17), Color("ff8a3a"), Vector3(1.0, 0.6, 1.0), 0.2)
				_box(Vector3(c, 0.36, 1.27), Vector3(0.7, 0.14, 0.04), Color("ff7a2a"))
				_tool = _solid
	if wear >= 1:
		_fracture(Vector3(-2.9 + 2.2 * float(maxi(0, bays.find(2))) + 0.6, _drop(-2.0, 1.4) + 0.2, 1.3), 1.4, 4 + wear)
	if wear >= 2:
		_fracture(Vector3(-1.6, 3.4, 0.4), 1.8, 5)

func _hood(c: float, low: float, high: float, tone: Color, caved: bool) -> void:
	## A hearth's hood: four flats drawn in from the breast to the flue. Caved in, its front and
	## its room-side cheek are gone and the black inside of it shows.
	var a: Array = [Vector3(c - 1.05, low, -0.62), Vector3(c + 1.05, low, -0.62), Vector3(c + 1.05, low, 0.85), Vector3(c - 1.05, low, 0.85)]
	var b: Array = [Vector3(c - 0.46, high, -0.6), Vector3(c + 0.46, high, -0.6), Vector3(c + 0.46, high, 0.16), Vector3(c - 0.46, high, 0.16)]
	var middle := Vector3(c, (low + high) * 0.5, 0.0)
	for i in range(4):
		var j: int = (i + 1) % 4
		var out: Vector3 = ((a[i] as Vector3) + (a[j] as Vector3) + (b[i] as Vector3) + (b[j] as Vector3)) * 0.25 - middle
		if caved and i >= 2:
			continue
		_quad(_at * a[i], _at * a[j], _at * b[j], _at * b[i], Lowpoly.shade(tone, _rng, 0.06), _at.basis * out)
		if caved:
			_quad(_at * a[i], _at * a[j], _at * b[j], _at * b[i], _dark.lightened(0.1), _at.basis * (- out))
	if caved:
		## A shard of the front, still on the wall-side cheek.
		var from: Vector3 = a[2]
		var along: Vector3 = (a[3] as Vector3) - from
		var up: Vector3 = (b[2] as Vector3) - from
		for facing in [Vector3.BACK, Vector3.FORWARD]:
			Lowpoly.tri(_tool, _at * from, _at * (from + along * 0.5), _at * (from + up * 0.7 + along * 0.1), tone.darkened(0.05) if (facing as Vector3).z > 0.0 else _dark.lightened(0.1), _at.basis * (facing as Vector3))
	else:
		_quad(_at * b[0], _at * b[1], _at * b[2], _at * b[3], tone.lightened(0.08), _at.basis * Vector3.UP)

# --- the lava race -------------------------------------------------------------------------------

func _build_race() -> void:
	## A lava race: the stone channel the smiths ran lava down to the hearths, carried out of the
	## vault's wall on an arcade. A span has fallen; the run still glows in the length that is
	## left, and pours off its broken end.
	var end: float = 4.0 + minf(_reach(0.0, 4.0), 3.0) + 0.9
	var top: float = 4.1
	## Where the length that still stands out of the wall breaks off, by which span fell.
	var broke: float = [-1.75, -3.95, -1.75][variant]
	var holes: Array = []
	var c: float = [-0.3, -2.5, -0.3][variant]
	while c + 1.1 < end:
		holes.append([c, 0.75, 2.9, 0.75])
		c += 2.2
	_facade(0.0, 0.5, [Vector2(broke, 3.3), Vector2(broke + 0.25, top), Vector2(end, top)], holes, _stone)
	_trough(broke + 0.25, end, top)
	_molten([Vector3(end, top + 0.27, 0.0), Vector3(broke + 0.2, top + 0.27, 0.0)], 0.6, Vector3.BACK)
	var floor_here: float = _drop(broke - 0.6, 0.3)
	_fall(Vector3(broke + 0.2, top + 0.27, 0.0), Vector3(broke - 0.45, floor_here + 0.08, 0.2))
	_pool(Vector3(broke - 0.6, floor_here + 0.1, 0.35), 1.1)
	## The kerb of the basin it fell to, what is left of it.
	for k in range(4):
		var angle: float = 0.5 + 1.25 * float(k)
		_box(Vector3(broke - 0.6 + cos(angle) * 1.3, floor_here + 0.12, 0.35 + sin(angle) * 1.05), Vector3(0.9, 0.42, 0.34), _shade, Basis(Vector3.UP, 1.57 - angle) * Basis(Vector3.BACK, _rng.randf_range(-0.2, 0.2)), 0.03)
	match variant:
		0:
			## The span toward the room is down: the stump of its pier, the span in two lengths.
			_stump(Vector3(-3.6, (1.9 + _low) * 0.5, 0.0), Vector3(0.7, 1.9 - _low, 1.0), _stone, 0.5)
			_lay(Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, -0.3), Vector3(-3.1, _drop(-3.1, 0.9) + 0.3, 1.0)))
			_stump(Vector3.ZERO, Vector3(1.5, 0.7, 1.0), _stone.darkened(0.05), 0.4)
			_box(Vector3(0.0, 0.5, -0.42), Vector3(1.4, 0.36, 0.22), _shade)
			_stand()
		1:
			## It stands its whole length, and leaks through the crown of an arch.
			var under: float = _drop(-0.3, 0.3)
			_fall(Vector3(-0.3, 3.66, 0.2), Vector3(-0.4, under + 0.08, 0.4), 0.3)
			_pool(Vector3(-0.4, under + 0.1, 0.5), 0.6)
			_crack(Vector3(-0.2, 4.1, 0.51), Vector3(-0.32, 3.66, 0.51), 0.05, Vector3.BACK)
		2:
			## The span toward the room is down, but its far pier stands alone, the spring of the
			## arch and a length of the channel still on its head.
			if wear == 0:
				_facade(0.0, 0.5, [Vector2(-3.95, top - 0.3), Vector2(-3.7, top), Vector2(-2.85, top), Vector2(-3.0, 3.62), Vector2(-3.25, 2.9)], [], _stone.darkened(0.04))
				_trough(-3.7, -2.9, top)
			else:
				_stump(Vector3(-3.6, (3.0 + _low) * 0.5, 0.0), Vector3(0.7, 3.0 - _low, 1.0), _stone, 0.4)
			_rubble(Vector3(-2.7, 0.0, 0.6), Vector2(0.6, 0.6), 4, _stone, 0.5)
	_rubble(Vector3(broke - 1.2, 0.0, 0.9), Vector2(1.2, 0.5), 5, _stone, 0.42)
	if wear >= 1:
		_fracture(Vector3(broke - 1.5, floor_here + 0.2, 0.7), 1.4, 4 + wear)
	if wear >= 2:
		_fracture(Vector3(broke + 1.3, top, 0.1), 1.7, 5)

func _trough(from: float, to: float, at: float) -> void:
	## A channel's two kerbs along x on top of what carries it, in lengths, one here and there gone.
	for side in [-1.0, 1.0]:
		var x: float = from
		while x < to - 0.3:
			var long: float = minf(_rng.randf_range(1.4, 2.6), to - x)
			if _rng.randf() > 0.25 or side < 0.0:
				_box(Vector3(x + long * 0.5, at + 0.2, side * 0.42), Vector3(long - 0.04, 0.4, 0.24), _pale if side > 0.0 else _shade, Basis.IDENTITY, 0.012)
			x += long

# --- the great furnace ---------------------------------------------------------------------------

func _build_blast() -> void:
	## The great furnace: an eight sided stack in its iron bands, on its plinth, the tapping
	## hearth at its foot still faintly lit. The stack is split down its face and broken off (or
	## gone up into the vault's roof); what is left of its bellows lies at its flank.
	var brick: Color = _brick()
	var at := Vector3(-1.2, 0.0, -0.4)
	var spin: float = PI / 8.0
	_prism(Vector3(at.x, _low, at.z), 8, 1.95, 1.95, 0.8 - _low, _stone, Basis.IDENTITY, spin)
	var whole: bool = variant == 1 and wear == 0
	var high: float = (_roof(at.x, at.z) + 0.6) if whole else float([4.7, 4.2, 3.0][variant]) - 0.4 * float(wear)
	if whole:
		_prism(Vector3(at.x, 0.8, at.z), 8, 1.7, _girth(high), high - 0.8, brick, Basis.IDENTITY, spin, false)
	else:
		_snapped(Vector3(at.x, 0.8, at.z), 8, 1.7, _girth(high), high - 0.8, brick, Basis.IDENTITY, spin, 0.4, PI * 0.8)
	for y in [2.3, 3.7]:
		if float(y) < high - 0.5:
			_prism(Vector3(at.x, float(y), at.z), 8, _girth(float(y)) + 0.06, _girth(float(y) + 0.16) + 0.06, 0.16, _iron.lightened(0.3), Basis.IDENTITY, spin, false)
	## Split down the face that looks at the party, and again toward the room.
	var face: float = cos(PI / 8.0)
	_crack(Vector3(at.x + 0.25, high - 0.5, at.z + face * _girth(high - 0.5)), Vector3(at.x - 0.2, 1.8, at.z + face * _girth(1.8)), 0.07, Vector3(0.0, 0.1, 1.0))
	var slant := Vector3(-0.7071, 0.0, 0.7071)
	_crack(Vector3(at.x, 0.0, at.z) + slant * face * _girth(3.2) + Vector3(0.0, 3.2, 0.0), Vector3(at.x, 0.0, at.z) + slant * face * _girth(1.2) + Vector3(0.0, 1.2, 0.0), 0.05, slant)
	## The tapping hearth: a block built out from the face, its mouth dark, coals in it.
	var front: float = at.z + face * 1.7
	_box(Vector3(at.x, (1.75 + _low) * 0.5, front + 0.35), Vector3(1.8, 1.75 - _low, 0.9), _shade, Basis.IDENTITY, 0.015)
	_box(Vector3(at.x, 1.82, front + 0.38), Vector3(1.9, 0.14, 0.96), _stone)
	_extrude(Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, front + 0.8)), PackedVector2Array([Vector2(-0.55, 0.45), Vector2(0.55, 0.45), Vector2(0.55, 1.15), Vector2(0.28, 1.5), Vector2(-0.28, 1.5), Vector2(-0.55, 1.15)]), 0.01, _dark)
	_glowing()
	_box(Vector3(at.x, 0.58, front + 0.82), Vector3(0.9, 0.2, 0.03), Color("ff7a2a"))
	for k in range(3):
		_lump(Vector3(at.x + _rng.randf_range(-0.45, 0.45), _drop(at.x, front + 1.1) + 0.1, front + _rng.randf_range(0.95, 1.2)), _rng.randf_range(0.1, 0.16), Color("ff8a3a"), Vector3(1.0, 0.6, 1.0), 0.2)
	_tool = _solid
	## The wall it is built against, on into the rock.
	_facade(-1.9, 0.3, _courses(0.4, 4.0, [5.2, 4.5, 5.0]), [], brick.darkened(0.1))
	_wing(4.0, 4.4, 0.6, brick.darkened(0.1), -1.9, 3.0)
	## What fell from the stack.
	var lies := Vector3(-3.1, _drop(-3.1, 0.9), 0.9)
	if variant == 2:
		## A drum of it, whole, on the wreck of the bellows.
		_lay(Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, PI * 0.5 - 0.12), lies + Vector3(0.6, 1.1, 0.2)))
		_prism(Vector3(0.0, -0.8, 0.0), 8, 1.4, 1.28, 1.7, brick.darkened(0.04), Basis.IDENTITY, spin, true, true, _dark)
		_stand()
		_rubble(Vector3(-2.6, 0.0, 1.7), Vector2(1.2, 0.4), 6, brick, 0.4)
	else:
		if not whole:
			for k in range(2):
				_stump(Vector3(-2.9 + 1.5 * float(k), _drop(-2.9 + 1.5 * float(k), 1.7) + 0.3, 1.7 - 0.5 * float(k)), Vector3(1.2, 1.1, 0.9), brick.darkened(0.05), 0.5, Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.BACK, _rng.randf_range(0.4, 1.1)))
		_rubble(Vector3(-2.2, 0.0, 1.8), Vector2(1.5, 0.3), 5, brick, 0.34)
		## The bellows: its two boards, the hide long gone, and a post of its frame.
		var board := PackedVector2Array([Vector2(0.0, -0.14), Vector2(2.0, -0.7), Vector2(2.0, 0.7), Vector2(0.0, 0.14)])
		var flat := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, - PI * 0.5)
		_extrude(Transform3D(Basis(Vector3.UP, 0.12) * flat, Vector3(-2.15, lies.y + 0.3, 0.75)), board, 0.04, _wood.lightened(0.2))
		if variant == 0:
			_extrude(Transform3D(Basis(Vector3.UP, -0.2) * Basis(Vector3.BACK, 0.2) * flat, Vector3(-2.2, lies.y + 0.62, 0.9)), board, 0.04, _wood.lightened(0.3))
		else:
			_extrude(Transform3D(Basis(Vector3.BACK, -1.0) * flat, Vector3(-2.75, lies.y + 0.3, 0.3)), board, 0.04, _wood.lightened(0.3))
		_box(Vector3(-3.0, lies.y + 0.12, 0.75), Vector3(0.3, 0.3, 1.5), _stone)
		_rod(Vector3(-3.7, _drop(-3.7, 1.5) + 0.1, 1.5), Vector3(-2.6, lies.y + 1.3, 0.2), 0.16, _wood)
	if wear >= 1:
		_fracture(Vector3(at.x + 1.0, 1.5, front + 0.5), 1.5, 4 + wear)
	if wear >= 2:
		_fracture(Vector3(at.x - 0.6, high - 0.4, at.z + 0.8), 1.8, 5)

func _girth(y: float) -> float:
	## The great stack's width at a height: drawn in as it rises.
	return lerpf(1.7, 1.15, clampf((y - 0.8) / 6.0, 0.0, 1.0))

# --- the smithy ----------------------------------------------------------------------------------

const ANVIL := [Vector2(-0.28, 0.0), Vector2(0.24, 0.0), Vector2(0.17, 0.08), Vector2(0.1, 0.13),
	Vector2(0.17, 0.24), Vector2(0.32, 0.29), Vector2(0.6, 0.37), Vector2(0.27, 0.44), Vector2(-0.38, 0.44),
	Vector2(-0.38, 0.34), Vector2(-0.21, 0.27), Vector2(-0.13, 0.13), Vector2(-0.21, 0.08)]

func _build_smithy() -> void:
	## A smith's bay: its back wall with the doorway through to the next, a cross wall at the
	## rock, and in their lee the one anvil on its block, the quench trough split, a roof beam
	## come down across it all.
	var brick: Color = _brick()
	var door: float = [-2.2, -2.4, -1.0][variant]
	var highs: Array = [[4.6, 5.3, 4.2, 2.6, 4.4, 5.0], [5.3, 5.0, 1.6, 3.4, 4.8, 5.0], [2.6, 4.9, 5.2, 3.0, 4.4, 5.0]][variant]
	_box(Vector3(door, 1.4, -1.5), Vector3(1.6, 3.0, 0.06), _dark)
	_facade(-1.1, 0.3, _courses(-3.6, 3.6, highs), [[door, 0.7, 2.3, 0.6]], brick)
	_wing(3.6, 4.6, 0.6, brick, -1.1, 3.0)
	_ragged(Transform3D(Basis(Vector3.UP, - PI * 0.5), Vector3(0.3, _low, -0.8)), 2.5, 4.4 - _low, 0.3, brick.darkened(0.08), 0.8 - _low, 3)
	_crack(Vector3(door + 1.3, 3.4, -0.79), Vector3(door + 1.0, 1.2, -0.79), 0.05, Vector3.BACK)
	## The anvil's block, and the anvil: on it, off it, or under what fell.
	var block := Vector3(-1.7 if variant != 1 else 0.0, 0.0, 0.35)
	var foot: float = _drop(block.x, block.z) - 0.25
	_box(Vector3(block.x, (0.72 + foot) * 0.5, block.z), Vector3(1.0, 0.72 - foot, 0.86), _stone, Basis(Vector3.UP, 0.2), 0.015)
	var iron: Color = _iron.lightened(0.4)
	match variant:
		0:
			_extrude(Transform3D(Basis(Vector3.UP, 0.2).scaled(Vector3.ONE * 1.85), Vector3(block.x - 0.1, 0.72, block.z)), PackedVector2Array(ANVIL), 0.14, iron)
		1:
			_extrude(Transform3D((Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 1.42)).scaled(Vector3.ONE * 1.85), Vector3(block.x - 1.2, _drop(block.x - 1.2, 1.0) + 0.22, 1.0)), PackedVector2Array(ANVIL), 0.14, iron)
		2:
			_extrude(Transform3D((Basis(Vector3.UP, -0.3) * Basis(Vector3.BACK, -0.5)).scaled(Vector3.ONE * 1.85), Vector3(block.x + 1.0, _drop(block.x + 1.0, 0.9) - 0.1, 0.9)), PackedVector2Array(ANVIL), 0.14, iron)
			_rubble(Vector3(block.x + 1.3, 0.0, 0.8), Vector2(0.7, 0.5), 4, brick, 0.4)
	## The quench trough along the wall, split in two, dark where the water stood.
	var trough: float = [-0.9, -0.4, -3.2][variant]
	for part in range(2):
		var x: float = trough + 1.25 * float(part)
		var under: float = _drop(x, -0.4) - 0.2
		var tip := Basis(Vector3.BACK, 0.12 if part == 0 else -0.08)
		_box(Vector3(x, (0.62 + under) * 0.5, -0.4), Vector3(1.15, 0.62 - under, 0.7), _pale, tip, 0.02)
		_box(Vector3(x, 0.61, -0.4) + tip * Vector3(0.0, 0.02, 0.0), Vector3(0.9, 0.05, 0.44), _dark, tip)
	## The beam, down from the wall head to the floor at the room's end, and a slab of the roof.
	_rod(Vector3(-3.3, _drop(-3.3, 1.2) + 0.1, 1.2), Vector3(0.8, 4.0, -0.7), 0.24, _wood)
	_box(Vector3(-0.2, 1.1, -0.62), Vector3(1.5, 0.12, 1.9), _stone.darkened(0.08), Basis(Vector3.RIGHT, -1.05) * Basis(Vector3.BACK, 0.1), 0.02)
	## An iron bar on the wall with what still hangs from it, and bars of metal spilled.
	_box(Vector3(trough + 0.6, 2.4, -0.76), Vector3(1.7, 0.08, 0.08), iron)
	_box(Vector3(trough + 0.9, 1.9, -0.72), Vector3(0.07, 1.0, 0.07), iron, Basis(Vector3.BACK, 0.12))
	_strew(Vector3(block.x - 0.6, 0.0, 1.2), Vector2(1.0, 0.4), 5, Vector3(0.9, 0.17, 0.25), _coin())
	_rubble(Vector3(-2.6, 0.0, 0.0), Vector2(0.9, 0.9), 4, brick, 0.38)
	if wear >= 1:
		_fracture(Vector3(door, 0.6, -0.9), 1.5 + 0.4 * float(wear), 4 + wear)
	if wear >= 2:
		_fracture(Vector3(-2.8, _drop(-2.8, 0.8) + 0.2, 0.8), 1.4, 4)

# --- the casting floor ---------------------------------------------------------------------------

func _build_casting() -> void:
	## A casting floor, heaved: its flags, the crucible on its side and cracked with what it
	## held gone cold where it ran, a leg of its gantry and the beam, bars of metal spilled.
	var metal: Color = _coin()
	var iron: Color = _iron.lightened(0.35)
	var gone: int = [1, 4, 2][variant]
	for k in range(6):
		if k == gone:
			continue
		var x: float = -1.55 + 1.55 * float(k / 2)
		var z: float = -0.7 + 1.35 * float(k % 2)
		var heave := Basis(Vector3.RIGHT, _rng.randf_range(-0.14, 0.14) * (1.0 + 0.6 * float(wear))) * Basis(Vector3.BACK, _rng.randf_range(-0.14, 0.14) * (1.0 + 0.6 * float(wear)))
		_box(Vector3(x, _drop(x, z) + 0.1 + _rng.randf_range(0.0, 0.12), z), Vector3(1.5, 0.36, 1.35), _stone if k % 3 != 0 else _shade, heave, 0.02)
	_rubble(Vector3(-1.55 + 1.55 * float(gone / 2), 0.0, -0.7 + 1.35 * float(gone % 2)), Vector2(0.5, 0.5), 4, _stone, 0.36)
	var pot := Vector3(-0.3, _drop(-0.3, 0.1) + 1.15, 0.1)
	match variant:
		0:
			## On its side, its mouth to the room, the spill gone cold before it.
			var turn := Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, PI * 0.5 + 0.1)
			_pot(pot, turn)
			_lump(Vector3(pot.x - 1.5, pot.y - 0.8, pot.z + 0.6), 0.85, metal.darkened(0.3), Vector3(1.3, 0.16, 0.9), 0.22)
			_lump(Vector3(pot.x - 1.8, pot.y - 0.95, pot.z + 1.0), 0.5, metal.darkened(0.2), Vector3(1.3, 0.16, 0.9), 0.22)
			_rod(Vector3(1.7, 2.8, 0.0), Vector3(-2.3, _drop(-2.3, -0.5) + 0.3, -0.5), 0.2, iron)
		1:
			## Still on its foot, split, what ran down its side gone cold; the gantry is down on it.
			var turn := Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.3)
			_pot(pot + Vector3(0.0, -0.25, 0.0), turn)
			_box(pot + Vector3(-0.75, -0.45, 0.45), Vector3(0.3, 1.0, 0.12), metal.darkened(0.25), Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.32), 0.02)
			_lump(Vector3(pot.x - 1.2, pot.y - 0.9, pot.z + 0.7), 0.7, metal.darkened(0.3), Vector3(1.3, 0.16, 0.9), 0.22)
			_rod(Vector3(2.0, _drop(2.0, 0.6) + 0.2, 0.6), Vector3(-0.2, pot.y + 0.6, 0.0), 0.2, iron)
		2:
			## Over on its mouth, and the mould tray by it with three bars still in it.
			_pot(pot + Vector3(0.0, -0.3, 0.0), Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, 2.75))
			var tray := Vector3(-1.6, _drop(-1.6, 0.9) + 0.42, 0.9)
			_box(tray, Vector3(1.3, 0.3, 0.9), _shade, Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.2), 0.015)
			for i in range(3):
				_box(tray + Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.2) * Vector3(-0.4 + 0.4 * float(i), 0.16, 0.0), Vector3(0.26, 0.06, 0.66), metal, Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.2))
			_rod(Vector3(1.7, 2.8, 0.0), Vector3(-1.4, 2.5, 0.3), 0.2, iron)
	## The leg of the gantry that stands.
	if variant != 1:
		for leg in [-0.9, 0.9]:
			_rod(Vector3(1.9, _drop(1.9, float(leg)) - 0.1, float(leg)), Vector3(1.7, 2.9, 0.0), 0.2, iron.darkened(0.1))
	else:
		_rod(Vector3(2.1, _drop(2.1, -0.9) + 0.1, -0.9), Vector3(0.4, _drop(0.4, -1.2) + 0.15, -1.2), 0.2, iron.darkened(0.1))
	_strew(Vector3(-0.9, 0.0, 1.25), Vector2(1.2, 0.2), 5, Vector3(0.9, 0.17, 0.25), metal)
	if wear >= 1:
		_fracture(Vector3(0.6, _drop(0.6, -0.2) + 0.1, -0.2), 1.2 + 0.3 * float(wear), 4 + wear)

func _pot(at: Vector3, turn: Basis) -> void:
	## A pouring crucible, eight sided, a band at its lip, a crack down the side that shows.
	var iron: Color = _iron.lightened(0.45)
	_prism(at + turn * Vector3(0.0, -0.7, 0.0), 8, 0.55, 0.92, 1.4, iron, turn, PI / 8.0, false, true)
	_prism(at + turn * Vector3(0.0, 0.66, 0.0), 8, 0.84, 0.84, 0.02, _dark, turn, PI / 8.0, true, false)
	_ring(at + turn * Vector3(0.0, 0.66, 0.0), turn * Basis(Vector3.RIGHT, - PI * 0.5), 8, 1.0, 0.86, 0.08, iron.darkened(0.25))
	var side := Vector3(0.7071, 0.0, 0.7071)
	var face: float = cos(PI / 8.0)
	_crack(at + turn * (side * face * 0.9 + Vector3(0.0, 0.6, 0.0)), at + turn * (side * face * 0.62 + Vector3(0.0, -0.5, 0.0)), 0.06, turn * side)

# --- the fallen flue -----------------------------------------------------------------------------

func _build_stack() -> void:
	## A flue, fallen its length across the floor and broken where it hit: the stub it snapped
	## from at the wall's end, its lengths lying one after the next, bricks between them.
	var brick: Color = _brick()
	var stub := Vector3(1.9, 0.0, -0.4)
	var under: float = minf(_low, _drop(stub.x, stub.z) - 0.4)
	var high: float = float([1.7, 2.3, 1.3][variant])
	_stump(Vector3(stub.x, (high + under) * 0.5, stub.z), Vector3(1.25, high - under, 1.25), brick, 0.4)
	## Each length: where its middle lies, how it is turned and tipped, how long it is.
	var lengths: Array = [
		[[0.3, -0.2, 0.08, 0.1, 1.8], [-1.3, 0.15, -0.15, -0.06, 1.3], [-2.1, 0.5, 0.45, 0.2, 0.8]],
		[[0.4, 0.3, 0.5, 0.28, 1.6], [-1.0, -0.3, -0.3, 0.0, 1.4], [-2.0, 0.5, 1.1, 0.1, 0.9]],
		[[0.2, 0.3, -0.35, 0.3, 2.0], [-1.6, -0.1, 0.2, -0.1, 1.3]],
	][variant]
	for i in range(lengths.size()):
		var lies: Array = lengths[i]
		var long: float = lies[4]
		_lay(Transform3D(Basis(Vector3.UP, float(lies[2])) * Basis(Vector3.BACK, float(lies[3])), Vector3(float(lies[0]), _drop(float(lies[0]), float(lies[1])) + 0.36, float(lies[1]))))
		_box(Vector3.ZERO, Vector3(long, 1.05, 1.05), brick if i % 2 == 0 else brick.darkened(0.07), Basis.IDENTITY, 0.03)
		for end in [-1.0, 1.0]:
			_box(Vector3(float(end) * (long * 0.5 + 0.005), 0.0, 0.0), Vector3(0.02, 0.74, 0.74), _dark)
		if i == 0:
			_box(Vector3(0.25, 0.0, 0.0), Vector3(0.14, 1.12, 1.12), _iron.lightened(0.3))
		_stand()
	if variant == 2:
		## Its cap, where the far end of it landed.
		var cap := Vector3(-2.2, _drop(-2.2, 0.6) + 0.5, 0.6)
		_lay(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 1.9), cap))
		_taper(Vector3.ZERO, Vector2(1.3, 1.3), Vector3(0.0, 0.9, 0.0), Vector2(0.6, 0.6), brick.lightened(0.05))
		_stand()
	_rubble(Vector3(-0.5, 0.0, 0.8), Vector2(1.9, 0.3), 7, brick, 0.32)
	if wear >= 1:
		_fracture(Vector3(-0.6, _drop(-0.6, 0.0) + 0.2, 0.0), 1.3 + 0.3 * float(wear), 4 + wear)

# --- deeper: the breach, and the hearth the lava took ---------------------------------------------

func _build_breach() -> void:
	## A forge wall the lava broke through: the wall burst in a cleft, lava pouring out of it to
	## a pool among the blocks it threw down, and the Fracture grown round the wound.
	var brick: Color = _brick()
	var gap: float = [-1.7, -3.0, -0.9][variant]
	var floor_here: float = _drop(gap, 1.3)
	## The wall, in two lengths either side of the cleft. (At the room's end only a stub is left.)
	if variant == 1:
		_stump(Vector3(-3.7, (1.2 + _low) * 0.5, -0.3), Vector3(0.6, 1.2 - _low, 1.1), brick, 0.5)
	else:
		var left: float = 3.0 if variant == 0 else 4.9
		_facade(-0.3, 0.55, [Vector2(-3.9, left - 1.0), Vector2(-3.4, left), Vector2(gap - 1.3, left + 0.6), Vector2(gap - 1.15, 3.2), Vector2(gap - 0.8, 2.6), Vector2(gap - 0.45, 0.9)], [], brick)
		_crack(Vector3(gap - 1.5, left + 0.2, 0.26), Vector3(gap - 2.0, 1.2, 0.26), 0.05, Vector3.BACK)
	var lip: Array = [Vector2(gap + 0.4, 1.0), Vector2(gap + 0.75, 2.4), Vector2(gap + 0.6, 3.5)]
	lip.append_array(_courses(gap + 1.2, 4.0, [5.0, 5.5, 5.1]))
	_facade(-0.3, 0.55, lip, [[gap + 2.7, 0.8, 1.9, 0.6]], brick)
	_box(Vector3(gap + 2.7, 1.3, -0.5), Vector3(1.7, 2.6, 0.08), _dark)
	_wing(4.0, 4.6, 1.1, brick, -0.3, 3.0)
	## The lava: the cleft full of it, the pour, the pool, and a seam of it down the face.
	_molten([Vector3(gap, 3.0, -0.7), Vector3(gap, 0.2, -0.7)], 1.7, Vector3.RIGHT, 1.5)
	_fall(Vector3(gap, 2.2, -0.3), Vector3(gap - 0.1, floor_here + 0.08, 0.95), 0.8)
	_pool(Vector3(gap - 0.1, floor_here + 0.1, 1.2), 1.3)
	_molten([Vector3(gap + 1.6, 3.9, 0.262), Vector3(gap + 1.85, 2.9, 0.262), Vector3(gap + 1.55, 1.9, 0.262)], 0.14, Vector3.RIGHT, 0.6)
	_rubble(Vector3(gap - 0.2, 0.0, 1.7), Vector2(1.7, 0.4), 7, brick, 0.5)
	_fracture(Vector3(gap + 0.95, 2.3, 0.3), 1.6, 5)
	_fracture(Vector3(gap - 1.1, floor_here + 0.3, 0.8), 1.3, 4)
	if wear >= 2:
		_fracture(Vector3(gap + 1.7, 4.8, 0.0), 2.0, 5)
		_fracture(Vector3(gap + 2.7, 1.2, 0.2), 1.5, 4)

func _build_slag() -> void:
	## A hearth the lava took: the flow went cold round it and over it, and what stood highest
	## still sticks out of the crust. The seams of the crust are hot yet, and the Fracture is
	## up through it.
	var brick: Color = _brick()
	var crust: Color = _dark.lightened(0.24)
	var slabs: Array = []
	for i in range(7):
		var x: float = lerpf(2.1, -2.1, float(i) / 6.0) + _rng.randf_range(-0.25, 0.25)
		var z: float = _rng.randf_range(-0.7, 0.8)
		var at := Vector3(x, _drop(x, z) + 0.2, z)
		slabs.append(at)
		_lump(at, _rng.randf_range(0.95, 1.35), crust if i % 2 == 0 else crust.lightened(0.06), Vector3(1.3, 0.4, 1.0), 0.28)
	var middle: float = _drop(-0.4, 0.0)
	match variant:
		0:
			## The crown of a hearth's mouth, canted.
			_lay(Transform3D(Basis(Vector3.BACK, 0.14) * Basis(Vector3.RIGHT, -0.1), Vector3(-0.4, middle - 0.5, -0.1)))
			_facade(0.0, 0.25, [Vector2(-1.3, 1.5), Vector2(-1.1, 2.2), Vector2(0.4, 2.35), Vector2(0.9, 1.9), Vector2(1.1, 1.0)], [[-0.1, 0.75, 0.6, 0.75]], _soot(), 0.0)
			_box(Vector3(-0.1, 0.8, -0.3), Vector3(1.6, 1.4, 0.06), _dark)
			_stand()
		1:
			## A hearth's table and its hood, lifted and tipped by what ran under them.
			_lay(Transform3D(Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, -0.28) * Basis(Vector3.RIGHT, 0.12), Vector3(-0.5, middle + 0.2, 0.0)))
			_box(Vector3(0.0, 0.3, 0.0), Vector3(2.2, 0.9, 1.1), _shade, Basis.IDENTITY, 0.02)
			_box(Vector3(0.0, 0.8, 0.0), Vector3(2.3, 0.12, 1.2), _stone)
			_taper(Vector3(0.2, 1.5, -0.2), Vector2(1.9, 1.0), Vector3(0.2, 2.5, -0.3), Vector2(0.9, 0.7), brick)
			_stump(Vector3(-0.6, 1.2, -0.45), Vector3(0.4, 0.7, 0.3), _soot(), 0.5)
			_stump(Vector3(1.0, 1.2, -0.45), Vector3(0.4, 0.7, 0.3), _soot(), 0.5)
			_stand()
		2:
			## Two lengths of a flue, frozen in it as they fell.
			for k in range(2):
				_lay(Transform3D(Basis(Vector3.UP, 0.4 - 0.9 * float(k)) * Basis(Vector3.BACK, 0.5 + 0.5 * float(k)), Vector3(-1.3 + 1.7 * float(k), middle + 0.5 + 0.3 * float(k), 0.1 - 0.3 * float(k))))
				_stump(Vector3.ZERO, Vector3(0.95, 2.2 - 0.5 * float(k), 0.95), brick if k == 0 else brick.darkened(0.07), 0.3)
				_stand()
	## The seams still hot, on the side of the crust that faces the party.
	_glowing()
	for i in range(5):
		var at: Vector3 = slabs[i + 1]
		_box(at + Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.0, 0.2), 0.75 + _rng.randf_range(0.0, 0.3)), Vector3(_rng.randf_range(0.5, 1.0), 0.07, 0.06), Color("ff7a2a"), Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, _rng.randf_range(-0.3, 0.3)))
	_tool = _solid
	_fracture(Vector3(0.9, _drop(0.9, 0.3) + 0.3, 0.3), 1.5 + 0.3 * float(wear), 5)
	if wear >= 2:
		_fracture(Vector3(-1.8, _drop(-1.8, 0.5) + 0.3, 0.5), 1.4, 4)

# --- the mint's press: the Warden's hall only -----------------------------------------------------

func _build_press() -> void:
	## Where the kingdom's coin was struck: a great screw press in its stone housing, two cheeks
	## and a head across them, the screw down through the head to the platen over the die. The
	## head is broken and half down, the arm that turned the screw has fallen with its weights,
	## and the blanks it was fed lie spilled down the steps.
	var metal: Color = _coin()
	var iron: Color = _iron.lightened(0.35)
	var mid: float = -1.3
	## The wall behind it, on into the rock, and its two steps.
	_facade(-1.6, 0.35, _courses(-4.2, 4.2, [3.4, 4.9, 6.3, 6.6, 6.0, 5.4, 5.0]), [], _shade)
	_wing(4.2, 4.8, 0.7, _shade, -1.6, 3.0)
	_box(Vector3(mid, (0.3 + _low) * 0.5, 0.75), Vector3(5.8, 0.3 - _low, 2.5), _shade, Basis.IDENTITY, 0.015)
	_stump(Vector3(mid, (0.62 + _low) * 0.5, 0.35), Vector3(4.9, 0.62 - _low, 1.9), _stone, 0.1)
	_crack(Vector3(mid + 0.9, 0.3, 2.01), Vector3(mid + 1.2, - 0.2, 2.01), 0.04, Vector3.BACK)
	## The two cheeks. (One is split and leans out, by the room's seed.)
	for side in [-1.0, 1.0]:
		var x: float = mid + float(side) * 1.75
		_box(Vector3(x, 1.0, -0.45), Vector3(1.45, 0.8, 1.75), _pale, Basis.IDENTITY, 0.015)
		if variant == 1 and float(side) < 0.0:
			_stump(Vector3(x, 2.5, -0.5), Vector3(1.15, 2.4, 1.5), _stone, 0.3)
			_stump(Vector3(x - 0.35, 4.6, -0.5), Vector3(1.15, 2.2, 1.5), _stone, 0.25, Basis(Vector3.BACK, 0.2))
		else:
			_box(Vector3(x, 3.5, -0.5), Vector3(1.15, 4.4, 1.5), _stone, Basis.IDENTITY, 0.02)
			_crack(Vector3(x + 0.2, 5.6, 0.26), Vector3(x - 0.2, 3.1, 0.26), 0.05, Vector3.BACK)
	## The bed, the die on it, and the platen jammed over the die.
	_box(Vector3(mid, 1.15, -0.4), Vector3(2.0, 0.9, 1.5), _shade, Basis.IDENTITY, 0.015)
	_prism(Vector3(mid, 1.6, -0.4), 8, 0.5, 0.44, 0.3, iron.lightened(0.15), Basis.IDENTITY, PI / 8.0)
	_box(Vector3(mid, 2.25, -0.4), Vector3(1.9, 0.42, 1.2), iron, Basis(Vector3.BACK, 0.1))
	var head := Vector3(mid, 6.15, -0.5)
	match variant:
		0:
			## The head broke over the screw: the wall-side half holds, the other is down in the gap.
			_stump(head + Vector3(1.3, 0.0, 0.0), Vector3(2.2, 0.9, 1.6), _pale, 0.2)
			_lay(Transform3D(Basis(Vector3.BACK, -0.62), Vector3(mid - 1.0, 5.0, -0.45)))
			_stump(Vector3.ZERO, Vector3(2.3, 0.9, 1.6), _pale, 0.2)
			_stand()
			_prism(Vector3(mid + 0.1, 2.4, -0.4), 6, 0.2, 0.2, 3.0, iron.lightened(0.2), Basis(Vector3.BACK, -0.2) * Basis(Vector3.RIGHT, 0.22))
			_arm(Vector3(mid - 3.0, _drop(mid - 3.0, 1.7) + 0.15, 1.7), Vector3(mid + 1.3, 4.1, 0.35), iron)
		1:
			## The head has gone down at the split cheek and hangs across; the screw is bent under it.
			_lay(Transform3D(Basis(Vector3.BACK, 0.24), head + Vector3(0.0, -0.55, 0.0)))
			_box(Vector3.ZERO, Vector3(4.6, 0.9, 1.6), _pale, Basis.IDENTITY, 0.02)
			_box(Vector3(0.0, -0.3, 0.6), Vector3(0.9, 0.5, 0.5), iron.darkened(0.1))
			_stand()
			_prism(Vector3(mid, 2.4, -0.4), 6, 0.2, 0.2, 3.2, iron.lightened(0.2), Basis(Vector3.BACK, 0.14))
			_arm(Vector3(mid + 2.6, _drop(mid + 2.6, 1.6) + 0.15, 1.6), Vector3(mid - 1.9, 2.6, 0.5), iron)
		2:
			## The head is off and lies on the steps in two; the screw stands bare, the arm still on it.
			_stump(Vector3(mid - 1.2, 1.0, 1.3), Vector3(2.2, 0.9, 1.5), _pale, 0.25, Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.5))
			_stump(Vector3(mid + 1.1, 0.75, 1.7), Vector3(2.0, 0.9, 1.5), _pale, 0.3, Basis(Vector3.UP, -0.25) * Basis(Vector3.BACK, 0.2))
			_prism(Vector3(mid, 2.4, -0.4), 6, 0.2, 0.2, 3.9, iron.lightened(0.2), Basis(Vector3.BACK, -0.06))
			_box(Vector3(mid + 0.2, 6.0, -0.4), Vector3(0.8, 0.5, 0.8), iron.darkened(0.1))
			_arm(Vector3(mid - 2.0, 5.4, 0.1), Vector3(mid + 2.4, 6.7, -0.8), iron)
	## The blanks: a mound of them where their bin went over, and the rest down the steps.
	_box(Vector3(mid + 1.9, 0.95, 0.9), Vector3(1.0, 0.6, 0.8), _shade, Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, 1.2), 0.02)
	_lump(Vector3(mid + 1.2, 0.72, 1.0), 0.5, metal.darkened(0.12), Vector3(1.5, 0.5, 1.1), 0.18)
	for i in range(9):
		var x: float = mid + 1.0 + _rng.randf_range(-2.4, 0.9)
		var z: float = _rng.randf_range(0.5, 2.7)
		var y: float = 0.63 if z < 1.25 else (0.31 if z < 1.95 else _drop(x, z) + 0.02)
		_prism(Vector3(x, y, z), 6, 0.17, 0.17, 0.05, metal if i % 3 != 0 else metal.lightened(0.15), Basis(Vector3.RIGHT, _rng.randf_range(-0.2, 0.2)), _rng.randf() * TAU)
	_rubble(Vector3(mid - 2.6, 0.0, 2.3), Vector2(0.9, 0.3), 4, _stone, 0.45)
	if wear >= 1:
		_fracture(Vector3(mid - 2.9, 1.2, 0.6), 1.6, 4 + wear)
	if wear >= 2:
		_fracture(Vector3(mid + 0.6, 4.0, 0.2), 2.0, 5)

func _arm(from: Vector3, to: Vector3, iron: Color) -> void:
	## The press's arm, an iron bar, and the weight at the end of it that is down.
	_rod(from, to, 0.2, iron)
	_prism(from + Vector3(0.0, -0.1, 0.0), 6, 0.44, 0.36, 0.6, iron.darkened(0.12), Basis(Vector3.BACK, 0.5), 0.0, true, true)

# --- this hall's own shapes ----------------------------------------------------------------------

var _lain: Array = []

func _lay(place: Transform3D) -> void:
	## What is cut from here to `_stand()` is cut in `place`: a thing fallen, lying as it landed.
	## (The floor is not read in between: `_drop` and `_rubble` are for what stands.)
	_lain.append(_at)
	_at = _at * place

func _stand() -> void:
	_at = _lain.pop_back()

func _roof(x: float, z: float) -> float:
	## The vault's height over a point of the piece, in the piece's own measure.
	var world: Vector3 = _at * Vector3(x, 0.0, z)
	return (_ceiling(world.x, world.z) - _at.origin.y) / float(_spot.scale)

func _courses(from: float, to: float, heights: Array) -> Array:
	## A wall's broken top from `from` to `to`: a level length at each of `heights`, a ragged
	## step from one to the next.
	var points: Array = []
	var step: float = (to - from) / float(heights.size())
	var x: float = from
	for i in range(heights.size()):
		var last: bool = i == heights.size() - 1
		var next: float = to if last else from + step * (float(i) + _rng.randf_range(0.75, 1.2))
		points.append(Vector2(x, float(heights[i])))
		points.append(Vector2(next - (0.0 if last else 0.1), float(heights[i]) - _rng.randf_range(0.0, 0.12)))
		x = next
	return points

func _facade(z: float, half: float, outline: Array, holes: Array, tone: Color, foot: float = 99.0) -> void:
	## A wall's face in one cut. `outline` is its top, from over its -x foot round to over its +x
	## foot (broken courses, a springer left hanging); `holes` are its openings up from the
	## ground, from -x to +x: [middle, half width, spring, rise], each an arch in three flats.
	if foot > 90.0:
		foot = _low
	var profile := PackedVector2Array()
	profile.append(Vector2((outline[0] as Vector2).x, foot))
	for point in outline:
		profile.append(point)
	profile.append(Vector2((outline[outline.size() - 1] as Vector2).x, foot))
	for i in range(holes.size() - 1, -1, -1):
		var hole: Array = holes[i]
		var x: float = hole[0]
		var wide: float = hole[1]
		var spring: float = hole[2]
		var crown: float = spring + float(hole[3])
		for point in [Vector2(x + wide, foot), Vector2(x + wide, spring), Vector2(x + wide * 0.5, crown), Vector2(x - wide * 0.5, crown), Vector2(x - wide, spring), Vector2(x - wide, foot)]:
			profile.append(point)
	_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), profile, half, tone)

func _strew(centre: Vector3, spread: Vector2, count: int, size: Vector3, tone: Color) -> void:
	## Small things spilled on the floor about `centre`, each lying its own way: bars of metal.
	for i in range(count):
		var x: float = centre.x + _rng.randf_range(- spread.x, spread.x)
		var z: float = centre.z + _rng.randf_range(- spread.y, spread.y)
		_box(Vector3(x, _drop(x, z) + size.y * 0.4, z), size, tone if i % 2 == 0 else tone.darkened(0.12), Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.BACK, _rng.randf_range(-0.25, 0.25)), 0.008)

func _brick() -> Color:
	## Fired brick, in the room's own rock.
	return _shade.lerp(Color("6a3a2a"), 0.3)

func _soot() -> Color:
	## Brick the fire has blackened.
	return _brick().lerp(_dark, 0.35)

func _coin() -> Color:
	## Coin metal, cold: a copper that takes the Furnace's own light.
	return Color("b8794a")

# --- the lava ------------------------------------------------------------------------------------

## The smiths' lava, still running in a broken length of channel: the room's own molten crust
## (chamber.gd LAVA_SHADER), drawn along the run. A vertex's red is how quick it runs there.
const LAVA_RUN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float speed = 0.5;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
	vec2 p = vec2(UV.x * 1.3, UV.y * 0.9 - TIME * speed * COLOR.r);
	float n = noise(p) * 0.6 + noise(p * 2.3 + vec2(0.0, TIME * 0.15)) * 0.3 + noise(p * 5.0) * 0.1;
	float crust = smoothstep(0.5, 0.62, n);
	vec3 hot = mix(vec3(1.0, 0.85, 0.35), vec3(1.0, 0.35, 0.05), n);
	ALBEDO = mix(hot * 4.0, vec3(0.08, 0.03, 0.02), crust);
}
"""
static var _lava_run_shader: Shader

func _hang_flow(name: String, mesh: ArrayMesh) -> void:
	## What runs in the Furnace is lava (`_molten`, `_fall`, `_pool`), not water.
	if _lava_run_shader == null:
		_lava_run_shader = Shader.new()
		_lava_run_shader.code = LAVA_RUN_SHADER
	var material := ShaderMaterial.new()
	material.shader = _lava_run_shader
	var node := MeshInstance3D.new()
	node.name = "RuinFlow_%s" % name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(node)

func _molten(points: Array, wide: float, across: Vector3 = Vector3.BACK, quick: float = 1.0) -> void:
	## Lava running down a line of points, a band `wide` across (`across` is the way its width
	## lies), cut into the piece's running surface like the kit's `_ribbon`.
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
			_flow.set_color(Color(quick, 0.0, 0.0))
			_flow.add_vertex(corners[k])
		run += long

func _fall(from: Vector3, to: Vector3, wide: float = 0.55) -> void:
	## Lava pouring from a broken end to the floor: two bands crossed, so it has a width from
	## wherever it is seen.
	var lip: Vector3 = from.lerp(to, 0.12) + Vector3(0.0, (from.y - to.y) * 0.06, 0.0)
	var line: Array = [from, lip, Vector3(lerpf(from.x, to.x, 0.8), lerpf(from.y, to.y, 0.6), lerpf(from.z, to.z, 0.8)), to]
	_molten(line, wide, Vector3.BACK, 3.0)
	_molten(line, wide * 0.8, Vector3.RIGHT, 3.0)

func _pool(centre: Vector3, radius: float, sides: int = 7) -> void:
	## Lava lying where it landed: a flat of seven sides, barely moving.
	if _flow == null:
		_flow = Lowpoly.begin()
	var spin: float = _rng.randf() * TAU
	var ring: Array = []
	for i in range(sides):
		var angle: float = TAU * float(i) / float(sides) + spin
		ring.append(centre + Vector3(cos(angle), 0.0, sin(angle) * 0.8) * radius * _rng.randf_range(0.8, 1.15))
	for i in range(sides):
		for point in [centre, ring[i], ring[(i + 1) % sides]]:
			_flow.set_normal(_at.basis * Vector3.UP)
			_flow.set_uv(Vector2((point as Vector3).x, (point as Vector3).z))
			_flow.set_color(Color(0.2, 0.0, 0.0))
			_flow.add_vertex(_at * (point as Vector3))
