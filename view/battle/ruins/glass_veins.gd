extends "res://view/battle/ruins.gd"
## The Glass Veins: the glass halls. Its set pieces, cut with the kit ruins.gd holds (which also
## finds each its place). A piece is cut in its own space: x along it with +x toward the vault's
## wall and -x toward the middle of the room, y up from its base, z toward the party.
##
## Every piece is a length of a hall that runs on into the rock: its +x end goes into the
## vault's wall, its other end is broken down, and its glass is what the hall is known by. A
## pane is whole, cracked, half gone with its broken edge in teeth, a tooth or two in the
## lead, or gone (`_glaze`), and what fell out of it lies under it. The great window is the
## Warden's hall's alone; the breach and the wreck are met only below the first Warden.

const SET: Dictionary = {
	"windows": {"half": Vector2(4.2, 1.2), "tall": 5.6, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall"},
	"colonnade": {"half": Vector2(4.2, 1.3), "tall": 5.4, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall", "until": 1},
	"doorway": {"half": Vector2(4.0, 1.5), "tall": 5.5, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall", "until": 1},
	"ribs": {"half": Vector2(4.0, 1.7), "tall": 5.6, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall"},
	"chandelier": {"half": Vector2(1.9, 0.9), "tall": 2.6, "big": 1.15, "bury": 0.55, "shadow": true, "where": "floor"},
	"great_window": {"half": Vector2(4.1, 1.4), "tall": 5.0, "big": 1.1, "bury": 0.6, "shadow": true, "where": "wall", "only": "warden"},
	"breach": {"half": Vector2(4.2, 1.4), "tall": 5.6, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall", "from": 1},
	"wreck": {"half": Vector2(1.9, 0.9), "tall": 2.6, "big": 1.15, "bury": 0.55, "shadow": true, "where": "floor", "from": 1},
}
## A rib of a glass roof, from where it springs to its crown: the line of its underside.
const RIB: Array = [Vector2(0.0, 0.0), Vector2(-0.5, 1.3), Vector2(-1.4, 2.35), Vector2(-2.6, 3.05), Vector2(-3.9, 3.3)]

func _pieces() -> Dictionary:
	return SET

# --- what the pieces share ---------------------------------------------------------------------

func _askew(place: Transform3D) -> Transform3D:
	## What is cut next stands askew: `place`, in the piece's space. Returns the piece's own
	## placing, to put back in `_at` when the leaning thing is cut. (`_drop` reads `_at`: ask it
	## for no floor in between.)
	var keep: Transform3D = _at
	_at = _at * place
	return keep

func _mixed(fates: Array) -> Array:
	## A light's panes in another order, and deeper in the mine each a little further gone.
	var out: Array = fates.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var swap: int = out[i]
		out[i] = out[j]
		out[j] = swap
	for i in range(out.size()):
		if wear > 0 and _rng.randf() < 0.3 * float(wear):
			out[i] = mini(4, int(out[i]) + 1)
	return out

func _sliver(a: Vector3, b: Vector3, c: Vector3) -> void:
	## A tooth of glass, seen from both sides.
	var tone: Color = Lowpoly.shade(_glow_tone(), _rng, 0.12)
	var front: Vector3 = _at.basis * (b - a).cross(c - a)
	Lowpoly.tri(_tool, _at * a, _at * b, _at * c, tone.lightened(0.1), front)
	Lowpoly.tri(_tool, _at * a, _at * b, _at * c, tone.darkened(0.1), - front)

func _glaze(x0: float, x1: float, y0: float, y1: float, z: float, cols: int, rows: int, fates: Array) -> void:
	## A light of a window: the lead between its panes, and in each what is left of the glass.
	## `fates` has a number a pane, row by row from the sill: 0 whole, 1 cracked, 2 half gone
	## with its broken edge in teeth, 3 a tooth or two still in the lead, 4 gone.
	var w: float = (x1 - x0) / float(cols)
	var h: float = (y1 - y0) / float(rows)
	_tool = _solid
	for i in range(1, cols):
		_box(Vector3(x0 + w * float(i), (y0 + y1) * 0.5, z), Vector3(0.08, y1 - y0, 0.1), _iron)
	for j in range(1, rows):
		_box(Vector3((x0 + x1) * 0.5, y0 + h * float(j), z), Vector3(x1 - x0, 0.08, 0.1), _iron)
	_glowing()
	for cell in range(cols * rows):
		var left: float = x0 + w * float(cell % cols) + 0.04
		var low: float = y0 + h * float(cell / cols) + 0.04
		_cell(left, left + w - 0.08, low, low + h - 0.08, z, int(fates[cell % fates.size()]))
	_tool = _solid

func _cell(left: float, right: float, low: float, high: float, z: float, fate: int) -> void:
	## One pane of a light (the glass is being cut). What is left of a broken one holds to one
	## edge of its lead: mostly the foot, sometimes a side or the head.
	if fate >= 4:
		return
	if fate <= 1:
		_pane(Vector3(left, low, z), Vector3(right, low, z), Vector3(right, high, z), Vector3(left, high, z))
		if fate == 1:
			## Cracked: dark lines from where it was struck out to the lead.
			var w: float = right - left
			var h: float = high - low
			var hit := Vector3(left + w * _rng.randf_range(0.3, 0.7), low + h * _rng.randf_range(0.3, 0.7), z + 0.03)
			_crack(hit, Vector3(left, low + h * _rng.randf_range(0.55, 1.0), z + 0.03), 0.04, Vector3(0, 0, 1))
			_crack(hit, Vector3(right, low + h * _rng.randf_range(0.0, 0.5), z + 0.03), 0.04, Vector3(0, 0, 1))
			_crack(hit, Vector3(left + w * _rng.randf_range(0.15, 0.85), high if _rng.randf() > 0.4 else low, z + 0.03), 0.035, Vector3(0, 0, 1))
		return
	## The edge it holds to (`o`), along it (`u`) and in from it (`v`).
	var o := Vector2(left, low)
	var u := Vector2(right - left, 0.0)
	var v := Vector2(0.0, high - low)
	var edge: float = _rng.randf()
	if edge > 0.86:
		o = Vector2(left, high)
		v = Vector2(0.0, low - high)
	elif edge > 0.7:
		u = Vector2(0.0, high - low)
		v = Vector2(right - left, 0.0)
	elif edge > 0.54:
		o = Vector2(right, low)
		u = Vector2(0.0, high - low)
		v = Vector2(left - right, 0.0)
	if fate == 2:
		var foot: float = _rng.randf_range(0.12, 0.3)
		_pane(_on(o, z), _on(o + u, z), _on(o + u + v * foot, z), _on(o + v * foot, z))
		var s: float = 0.0
		while s < 0.97:
			var wide: float = minf(_rng.randf_range(0.2, 0.42), 1.0 - s)
			_sliver(_on(o + u * s + v * foot, z), _on(o + u * (s + wide) + v * foot, z), _on(o + u * (s + wide * _rng.randf_range(0.1, 0.9)) + v * (foot + _rng.randf_range(0.2, 0.62)), z))
			s += wide
	else:
		## A tooth in a corner, and one off the edge.
		_sliver(_on(o, z), _on(o + u * _rng.randf_range(0.35, 0.7), z), _on(o + v * _rng.randf_range(0.3, 0.65), z))
		if _rng.randf() > 0.4:
			var s: float = _rng.randf_range(0.55, 0.75)
			_sliver(_on(o + u * s, z), _on(o + u * minf(1.0, s + 0.3), z), _on(o + u * (s + 0.1) + v * _rng.randf_range(0.25, 0.5), z))

func _on(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)

func _spill(x0: float, x1: float, z0: float, z1: float, count: int, size: float = 0.3) -> void:
	## What fell out of the lead: splinters of glass on the floor.
	_glowing()
	for _i in range(count):
		var x: float = _rng.randf_range(x0, x1)
		var z: float = _rng.randf_range(z0, z1)
		_shard(Vector3(x, _drop(x, z) + 0.04, z), size * _rng.randf_range(0.55, 1.3))
	_tool = _solid

func _head(origin: Transform3D, wide: float, rise: float, block: float, half: float, part: int, tone: Color) -> void:
	## The course over a window with its pointed head cut out of it (x across from the middle
	## of the light, y up from where the head springs): `wide` across, the point `rise` up, the
	## course `block` high. Whole (part 0), or only the half on the rock's side (1) or on the
	## room's (3), broken off past the point.
	var w: float = wide * 0.5
	if part == 0:
		_extrude(origin, PackedVector2Array([Vector2(- w, 0.0), Vector2(- w, block), Vector2(w, block), Vector2(w, 0.0), Vector2(0.0, rise)]), half, tone)
	else:
		var way: float = 1.0 if part == 1 else -1.0
		_extrude(origin, PackedVector2Array([Vector2(w * way, 0.0), Vector2(0.0, rise), Vector2(-0.3 * way, rise + (block - rise) * 0.45), Vector2(0.2 * way, block), Vector2(w * way, block)]), half, tone)

func _bay(left: float, right: float, sill: float, spring: float, crown: float, top: float, head: int, lowest: float, fates: Array) -> void:
	## A window between two piers: the wall under its sill, its pointed head (0 whole, 1 the half
	## on the rock's side, 2 fallen, 3 the half on the room's side), and three rows of lead and
	## glass, or as many as the lower of its two piers (`lowest`) still holds.
	var mid: float = (left + right) * 0.5
	var row: float = (spring - sill) / 3.0
	_box(Vector3(mid, (0.5 + sill) * 0.5, 0.0), Vector3(right - left, sill - 0.5, 0.6), _stone)
	if head != 2:
		_head(Transform3D(Basis.IDENTITY, Vector3(mid, spring, 0.0)), right - left, crown - spring, top - spring, 0.33, head, _stone)
	var rows: int = 3 if lowest >= spring else clampi(int(floor((lowest - sill) / row)), 0, 2)
	if rows > 0:
		_glaze(left, right, sill, sill + row * float(rows), 0.0, 2, rows, fates)
	if rows == 3:
		_box(Vector3(mid, spring, 0.0), Vector3(right - left, 0.08, 0.1), _iron)
	elif rows > 0:
		## Its lead stands up out of the last row, bent over.
		var from := Vector3(mid, sill + row * float(rows), 0.0)
		_rod(from, from + Vector3(0.0, 0.5, 0.0), 0.08, _iron)
		_rod(from + Vector3(0.0, 0.5, 0.0), from + Vector3(-0.4, 0.8, 0.3), 0.08, _iron)
	if head == 0 and rows == 3:
		## The light in a whole head: a pane under each slope of it, or what is left of one.
		_box(Vector3(mid, (spring + crown) * 0.5 - 0.1, 0.0), Vector3(0.08, crown - spring - 0.2, 0.1), _iron)
		_glowing()
		if _rng.randf() > 0.25:
			_sliver(Vector3(mid + 0.05, spring + 0.05, 0.0), Vector3(right - 0.08, spring + 0.05, 0.0), Vector3(mid + 0.05, crown - 0.14, 0.0))
		if _rng.randf() > 0.4:
			_sliver(Vector3(mid - 0.05, spring + 0.05, 0.0), Vector3(left + 0.45, spring + 0.05, 0.0), Vector3(mid - 0.05, crown - 0.7, 0.0))
		_tool = _solid

func _pier(x: float, foot: float, high: float, top: float, size: Vector2, tone: Color, z: float = 0.0) -> void:
	## A pier from `foot` up: whole to `top`, or broken off at `high` when that is lower.
	if high >= top:
		_box(Vector3(x, (foot + top) * 0.5, z), Vector3(size.x, top - foot, size.y), tone, Basis.IDENTITY, 0.012)
	elif high > foot + 0.2:
		_stump(Vector3(x, (foot + high) * 0.5, z), Vector3(size.x, high - foot, size.y), tone, 0.2)

func _ground(x: float, z: float, lift: float = 0.0) -> Vector3:
	## The point on the floor under `x`, `z` of the piece, `lift` over it.
	return Vector3(x, _drop(x, z) + lift, z)

func _heap(x: float, z: float, size: float = 1.0) -> void:
	## The rock that has closed over a wall where it goes into the vault's: a lump on the heap.
	_lump(Vector3(x, _drop(x, z) + size * 0.15, z), size, _rough, Vector3(1.4, 0.75, 1.0), 0.25)

func _rib_point(i: int, out: float) -> Vector2:
	## A point of a rib's line, `out` from its underside toward its back.
	var along: Vector2 = ((RIB[mini(i + 1, RIB.size() - 1)] as Vector2) - (RIB[maxi(i - 1, 0)] as Vector2)).normalized()
	return (RIB[i] as Vector2) + Vector2(along.y, - along.x) * out

func _rib(origin: Transform3D, from: int, to: int, deep: float, half: float, tone: Color) -> void:
	## A length of a rib cut in flats (RIB's points `from` to `to`), `deep` from its underside
	## to its back, broken off on a slant where it ends (and where it starts, past its foot).
	if to <= from:
		return
	var profile := PackedVector2Array()
	for i in range(from, to + 1):
		profile.append(_rib_point(i, 0.0))
	profile[profile.size() - 1] = profile[profile.size() - 1].lerp(profile[profile.size() - 2], 0.3)
	for i in range(to, from - 1, -1):
		profile.append(_rib_point(i, deep))
	if from > 0:
		profile[profile.size() - 1] = profile[profile.size() - 1].lerp(profile[profile.size() - 2], 0.3)
	_extrude(origin, profile, half, tone)

func _roof(origin: Transform3D, from: int, rear: int, fore: int, rear_from: int = -1) -> void:
	## A length of a glass roof: two ribs a step apart (the one at -z from RIB's point
	## `rear_from`, or `from`, as far as `rear`; the one at +z from `from` to `fore`), the lead
	## between them as far as both reach, and the glass left.
	_rib(origin * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -1.0)), from if rear_from < 0 else rear_from, rear, 0.42, 0.21, _stone)
	_rib(origin * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 1.0)), from, fore, 0.42, 0.21, _pale)
	var first: int = maxi(from, rear_from)
	var both: int = mini(rear, fore)
	for i in range(first, both + 1):
		var p: Vector2 = _rib_point(i, 0.2)
		if i > first:
			_rod(origin * Vector3(p.x, p.y, -0.85), origin * Vector3(p.x, p.y, 0.85), 0.09, _iron)
		if i < both:
			var q: Vector2 = _rib_point(i + 1, 0.2)
			_rod(origin * Vector3(p.x, p.y, 0.0), origin * Vector3(q.x, q.y, 0.0), 0.08, _iron)
	_glowing()
	for i in range(first, both):
		var p: Vector2 = _rib_point(i, 0.2)
		var q: Vector2 = _rib_point(i + 1, 0.2)
		for side in [-1.0, 1.0]:
			var a: Vector3 = origin * Vector3(p.x, p.y, side * 0.06)
			var b: Vector3 = origin * Vector3(p.x, p.y, side * 0.78)
			var c: Vector3 = origin * Vector3(q.x, q.y, side * 0.78)
			var d: Vector3 = origin * Vector3(q.x, q.y, side * 0.06)
			var fate: float = _rng.randf() + 0.16 * float(wear)
			if fate < 0.5:
				_pane(a, b, c, d)
				if fate > 0.25:
					## Cracked, on the side seen from under it.
					var under: Vector3 = (b - a).cross(d - a).normalized()
					if under.y > 0.0:
						under = - under
					_crack(a.lerp(c, 0.2) + under * 0.03, a.lerp(c, 0.85) + under * 0.03, 0.04, under)
					_crack(b.lerp(d, 0.45) + under * 0.03, b.lerp(d, 0.9) + under * 0.03, 0.035, under)
			elif fate < 0.78:
				_sliver(a, b, a.lerp(d, _rng.randf_range(0.5, 0.9)))
				_sliver(b, b.lerp(c, 0.5), b.lerp(a, 0.4).lerp(d, 0.35))
			elif fate < 0.95:
				_sliver(b, b.lerp(c, _rng.randf_range(0.4, 0.7)), b.lerp(a, 0.5).lerp(d, 0.3))
	_tool = _solid

func _petals(origin: Transform3D, radius: float, gone: Array) -> void:
	## The glass of a rose: eight panes from its middle out to its rim, some of them out.
	for i in [0, 2]:
		var angle: float = PI / 8.0 + TAU * float(i) / 8.0
		var across := Vector3(cos(angle), sin(angle), 0.0) * radius
		_rod(origin * across, origin * (- across), 0.06, _iron)
	_glowing()
	for i in range(8):
		if gone.has(i):
			continue
		var a0: float = PI / 8.0 + TAU * float(i) / 8.0
		var a1: float = PI / 8.0 + TAU * float(i + 1) / 8.0
		var p0: Vector3 = Vector3(cos(a0), sin(a0), 0.0) * (radius - 0.03)
		var p1: Vector3 = Vector3(cos(a1), sin(a1), 0.0) * (radius - 0.03)
		if _rng.randf() < 0.3 + 0.2 * float(wear):
			## A tooth of it left at the rim.
			_sliver(origin * p0, origin * p1, origin * ((p0 + p1) * _rng.randf_range(0.3, 0.42)))
		else:
			_sliver(origin * p0, origin * p1, origin * Vector3.ZERO)
	_tool = _solid

# --- the pieces --------------------------------------------------------------------------------
##
## A wall piece is stood with half its length in the rock and the vault coming down over it: what
## is seen is its open end (-x) and less and less of it toward its middle. So each is composed
## from its open end inward, and stands tallest there.

func _build_windows() -> void:
	## A length of a hall's wall coming out of the rock: tall pointed windows between piers, the
	## wall broken down toward the room and broken off above, lead still in the lights, and the
	## glass whole in a few panes, cracked in some, in teeth in others, gone from the rest.
	var sill: float = 1.3
	var spring: float = 3.7
	var crown: float = 4.8
	var top: float = 5.4
	var piers: Array = [1.8, -0.7, -3.2]
	## What is left, by which way it came down: how high each pier stands (the rock's side
	## first), and each window's head (0 whole, 1 the half on the rock's side, 2 fallen, 3 the
	## half on the room's side).
	var stands: Array = [[top, top, 4.9], [top, top, 2.9], [top, 2.8, top]][variant].duplicate()
	var heads: Array = [[0, 0], [0, 1], [1, 3]][variant].duplicate()
	if wear == 2:
		match variant:
			0:
				stands[2] = 3.5
				heads[1] = 1
			1:
				stands[2] = 1.7
			2:
				stands[1] = 1.8
	_box(Vector3(-1.0, (0.5 + _low) * 0.5, 0.0), Vector3(6.5, 0.5 - _low, 1.1), _stone, Basis.IDENTITY, 0.012)
	for i in range(3):
		_pier(float(piers[i]), 0.5, float(stands[i]), top, Vector2(0.8, 0.8), _pale)
	## The wall's end toward the room: the next window's sill, stepping down to nothing.
	_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(-3.6, 0.5, 0.0)), 0.65, minf(sill, float(stands[2])) - 0.5, 0.3, _stone, 0.15, 2)
	for i in range(2):
		_bay(float(piers[i + 1]) + 0.4, float(piers[i]) - 0.4, sill, spring, crown, top, int(heads[i]), minf(float(stands[i]), float(stands[i + 1])),
			_mixed([1, 2, 2, 3, 0, 4] if i == 0 else [0, 1, 2, 2, 3, 4]))
	match variant:
		0:
			## The course over the heads, what the vault has not taken of it.
			_stump(Vector3(-1.2, top + 0.14, 0.0), Vector3(3.2, 0.28, 0.95), _pale, 0.5)
		1:
			## The room's side of the far head came down in one piece, and stands on its end.
			var at := Vector3(-3.2, _drop(-3.2, 1.25) + 0.5, 1.25)
			_head(Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.BACK, 1.2), at) * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.8, 0.0)), 1.7, crown - spring, top - spring, 0.33, 3, _stone.darkened(0.05))
		2:
			## The middle pier's top and the heads' other halves, before the wall.
			_box(Vector3(-1.0, _drop(-1.0, 1.2) + 0.4, 1.2), Vector3(1.4, 0.8, 0.8), _pale, Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.25), 0.04)
			_box(Vector3(-2.3, _drop(-2.3, 1.5) + 0.3, 1.5), Vector3(1.0, 0.65, 0.7), _stone, Basis(Vector3.UP, -0.5) * Basis(Vector3.RIGHT, 0.3), 0.04)
	_crack(Vector3(-0.65, minf(spring, float(stands[1])) - 0.2, 0.42), Vector3(-0.8, 1.5, 0.42), 0.045, Vector3(0, 0, 1))
	if float(stands[2]) > 3.4:
		_crack(Vector3(-3.1, float(stands[2]) - 0.8, 0.42), Vector3(-3.3, 2.0, 0.42), 0.045, Vector3(0, 0, 1))
	_wing(2.2, top * 0.9, 0.7, _stone)
	_heap(0.9, 0.7, 1.0)
	_rubble(Vector3(-2.4, 0.0, 1.3), Vector2(1.7, 0.5), 5 + 2 * wear, _stone, 0.42)
	_spill(-3.6, 0.4, 0.7, 2.0, 12, 0.34)
	if wear >= 1:
		_fracture(Vector3(-3.9, 0.3, 0.5), 1.2 + 0.5 * float(wear), 4)
	if wear == 2:
		_fracture(Vector3(-1.9, sill + 0.1, 0.0), 1.9, 5)

func _build_colonnade() -> void:
	## A length of a glazed walk coming out of the rock: slender columns on their step, the beam
	## still on some of them with a band of glass under it, the rest snapped or down, and the
	## drums and the beam where they fell.
	var cols: Array = [1.2, -0.4, -2.0, -3.6]
	var step: float = 0.5
	var shaft: float = 3.5
	var cap: float = step + 0.2 + shaft + 0.42
	## Each column, the rock's side first: 0 whole, a height it is snapped off at, or -1 fallen
	## whole. And the lengths of beam still up, each between two columns (-1 is the rock).
	var stands: Array = [[0.0, 0.0, 0.0, 2.1], [0.0, 0.0, -1.0, 0.0], [0.0, 2.7, 0.0, 0.0]][variant].duplicate()
	var spans: Array = [[[-1, 2]], [[-1, 1]], [[-1, 0], [2, 3]]][variant]
	if wear == 2:
		match variant:
			0:
				stands[3] = 0.8
			1:
				stands[3] = 2.4
			2:
				stands[1] = 1.2
	_box(Vector3(-1.0, (0.28 + _low) * 0.5, 0.0), Vector3(6.5, 0.28 - _low, 1.7), _stone, Basis.IDENTITY, 0.012)
	_box(Vector3(-0.95, 0.39, 0.0), Vector3(6.2, 0.22, 1.2), _pale)
	for i in range(4):
		var x: float = float(cols[i])
		var high: float = float(stands[i])
		var foot := Vector3(x, step + 0.2, 0.0)
		_box(Vector3(x, step + 0.1, 0.0), Vector3(0.72, 0.2, 0.72), _stone)
		if high == 0.0:
			_shaft(foot, 6, 0.3, 0.24, shaft, _pale, 3, Basis.IDENTITY, PI / 6.0, false)
			_prism(foot + Vector3(0.0, shaft, 0.0), 6, 0.24, 0.4, 0.22, _stone, Basis.IDENTITY, PI / 6.0, false)
			_box(foot + Vector3(0.0, shaft + 0.32, 0.0), Vector3(0.76, 0.2, 0.76), _pale)
		elif high > 0.0:
			_snapped(foot, 6, 0.3, lerpf(0.3, 0.24, high / shaft), high, _pale, Basis.IDENTITY, PI / 6.0, 0.6, _rng.randf() * TAU)
	for span in spans:
		## A length of the beam, broken off past the last column it lies on, and the course over it.
		var near: float = 2.6 if int(span[0]) < 0 else float(cols[int(span[0])]) + 0.5
		var far: float = float(cols[int(span[1])]) - 0.45
		var long: float = near - far
		_extrude(Transform3D(Basis(Vector3.UP, PI), Vector3(near, cap, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(long, 0.0), Vector2(long + 0.35, 0.2), Vector2(long + 0.05, 0.36), Vector2(long + 0.22, 0.62), Vector2(0.0, 0.62)]), 0.31, _stone)
		_box(Vector3((near + far) * 0.5 + 0.12, cap + 0.71, 0.0), Vector3(long - 0.24, 0.18, 0.84), _pale, Basis.IDENTITY, 0.015)
		## The band of glass under it, between one column and the next.
		for k in range(maxi(0, int(span[0])), int(span[1])):
			var x0: float = float(cols[k + 1]) + 0.3
			var x1: float = float(cols[k]) - 0.3
			_box(Vector3((x0 + x1) * 0.5, cap - 1.5, 0.0), Vector3(x1 - x0, 0.08, 0.1), _iron)
			_glaze(x0, x1, cap - 1.5, cap - 0.42, 0.0, 2, 1, _mixed([1, 2] if k % 2 == 0 else [0, 3]))
	match variant:
		0:
			## The one that broke, in its drums before the step, and the beam's end.
			for i in range(2):
				var x: float = -3.9 + 1.5 * float(i) + _rng.randf_range(-0.2, 0.2)
				var z: float = 1.1 + _rng.randf_range(0.0, 0.4)
				_prism(Vector3(x, _drop(x, z) + 0.24, z), 6, 0.27, 0.25, 1.2 + 0.3 * float(i), _pale if i == 0 else _stone, Basis(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * Basis(Vector3.BACK, - PI * 0.5), 0.0, true, true)
			_box(Vector3(-3.2, step + 0.35, 0.25), Vector3(1.3, 0.6, 0.58), _stone, Basis(Vector3.UP, -0.5) * Basis(Vector3.BACK, 0.3), 0.03)
		1:
			## The third came down whole and lies along the step in two lengths, its head beside it.
			_prism(Vector3(-1.5, _drop(-1.5, 1.15) + 0.27, 1.15), 6, 0.3, 0.27, 1.9, _pale, Basis(Vector3.UP, 0.08) * Basis(Vector3.BACK, PI * 0.5), 0.0, true, true)
			_prism(Vector3(-3.6, _drop(-3.6, 1.4) + 0.22, 1.4), 6, 0.27, 0.24, 1.5, _stone, Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, PI * 0.5 + 0.1), 0.0, true, true)
			_box(Vector3(-2.0, step + 0.5, 0.2), Vector3(0.76, 0.42, 0.76), _pale, Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.35), 0.02)
		2:
			## The beam between came down at one end and leans on the column that broke.
			_box(Vector3(-1.05, 2.4, 0.5), Vector3(2.3, 0.55, 0.58), _stone, Basis(Vector3.UP, 0.15) * Basis(Vector3.BACK, 0.75), 0.03)
	_wing(2.4, cap * 0.85, 0.8, _stone)
	_heap(0.6, 0.9, 1.0)
	_rubble(Vector3(-2.8, 0.0, 1.3), Vector2(1.3, 0.5), 4 + 2 * wear, _stone, 0.4)
	_spill(-3.4, 0.2, 0.7, 1.9, 8, 0.28)
	if wear >= 1:
		_fracture(Vector3(-4.0, 0.3, 0.5), 1.2 + 0.4 * float(wear), 4)
	if wear == 2:
		_fracture(Vector3(-1.2, step, 0.4), 1.9, 5)

func _build_doorway() -> void:
	## A door of the glass halls in a length of its wall: steps up to it, two jambs, a pointed
	## head with what is left of its light, a narrow light beside it, the wall running into the
	## rock on one side and broken down on the other. Its leaf lies where it fell, or its head
	## has come down, or the door is choked with a fall of rock.
	var line: float = -0.6
	var sill: float = 0.5
	var spring: float = 3.6
	var top: float = 5.4
	var left: float = -2.75
	var right: float = -1.05
	var mid: float = (left + right) * 0.5
	_box(Vector3(-1.0, (sill + _low) * 0.5, line), Vector3(6.0, sill - _low, 1.2), _stone, Basis.IDENTITY, 0.012)
	## Three steps, the lowest broken off short.
	for i in range(3):
		var high: float = sill * float(i + 1) / 3.0
		var short: float = 0.8 if i == 0 else 0.0
		_box(Vector3(mid - short * 0.5, (high + _low) * 0.5, line + 0.83 + 0.46 * float(2 - i)), Vector3(3.5 - 0.45 * float(i) - short, high - _low, 0.47), _pale if i % 2 == 0 else _stone, Basis.IDENTITY, 0.015)
	## The jambs (the one toward the room broke with the head), and the head.
	var part: int = [0, 1, 0][variant]
	_pier(right + 0.3, sill, top, top, Vector2(0.6, 0.85), _pale, line)
	_pier(left - 0.3, sill, 2.7 if variant == 1 else top - 0.4, top, Vector2(0.6, 0.85), _pale, line)
	_head(Transform3D(Basis.IDENTITY, Vector3(mid, spring, line)), right - left, 1.15, top - spring, 0.42, part, _stone)
	## The wall toward the rock, a narrow light in it; and what is left of it toward the room.
	_box(Vector3(-0.2, (sill + 4.9) * 0.5, line), Vector3(0.5, 4.9 - sill, 0.62), _stone, Basis.IDENTITY, 0.012)
	_box(Vector3(0.4, (sill + 1.9) * 0.5, line), Vector3(0.7, 1.9 - sill, 0.62), _stone)
	_box(Vector3(0.4, 4.25, line), Vector3(0.7, 1.3, 0.62), _stone)
	_stump(Vector3(1.35, (sill + 4.9) * 0.5, line), Vector3(1.2, 4.9 - sill, 0.62), _stone, 0.12)
	_glaze(0.05, 0.75, 1.9, 3.6, line, 1, 2, _mixed([1, 2]))
	_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(left - 0.6, sill, line)), 0.65, 1.6 if variant == 1 else 2.6, 0.3, _stone, 0.3, 2)
	## The light in the head: one pane cracked, one in teeth.
	_box(Vector3(mid, spring, line), Vector3(right - left, 0.08, 0.1), _iron)
	_glowing()
	_sliver(Vector3(mid + 0.05, spring + 0.06, line), Vector3(right - 0.1, spring + 0.06, line), Vector3(mid + 0.05, spring + 1.0, line))
	if part == 0:
		_sliver(Vector3(left + 0.08, spring + 0.06, line), Vector3(left + 0.6, spring + 0.06, line), Vector3(left + 0.3, spring + 0.5, line))
		_sliver(Vector3(mid - 0.05, spring + 0.45, line), Vector3(mid - 0.05, spring + 0.95, line), Vector3(mid - 0.4, spring + 0.55, line))
	_tool = _solid
	_crack(Vector3(right - 0.2, spring + 0.1, line + 0.03), Vector3(mid + 0.25, spring + 0.6, line + 0.03), 0.035, Vector3(0, 0, 1))
	if part == 0:
		_box(Vector3(mid, spring + 0.5, line), Vector3(0.08, 1.0, 0.1), _iron)
	match variant:
		0:
			## The leaf, where it fell out across the steps: two boards of it are left.
			_box(Vector3(mid - 0.2, sill - 0.08, 0.75), Vector3(0.78, 0.12, 2.3), _wood.lightened(0.14), Basis(Vector3.UP, 0.2) * Basis(Vector3.RIGHT, 0.36), 0.02)
			_box(Vector3(mid + 0.62, sill, 0.5), Vector3(0.7, 0.12, 1.5), _wood.lightened(0.05), Basis(Vector3.UP, 0.32) * Basis(Vector3.RIGHT, 0.36), 0.02)
		1:
			## The head's other half and the jamb's top, on the steps.
			_box(Vector3(mid - 0.7, sill + 0.35, 0.5), Vector3(1.3, 0.85, 0.8), _stone, Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.3), 0.04)
			_box(Vector3(mid + 0.5, sill + 0.15, 0.9), Vector3(0.9, 0.6, 0.7), _pale, Basis(Vector3.UP, -0.4) * Basis(Vector3.RIGHT, 0.3), 0.04)
			_rubble(Vector3(mid - 0.2, 0.0, 1.6), Vector2(1.3, 0.3), 4, _stone, 0.45)
		2:
			## A fall of rock through the door, out onto the steps, and a board of the leaf in it.
			_lump(Vector3(mid, sill + 1.0, line + 0.1), 1.2, _rough, Vector3(0.8, 1.2, 0.9), 0.2)
			_lump(Vector3(mid + 0.15, sill + 2.4, line - 0.1), 0.9, _rough.darkened(0.06), Vector3(0.9, 1.0, 0.8), 0.22)
			_lump(Vector3(mid - 0.3, sill, 0.55), 1.0, _rough.lightened(0.03), Vector3(1.3, 0.6, 1.0), 0.25)
			_box(Vector3(mid + 0.75, sill + 0.7, 0.3), Vector3(0.3, 2.3, 0.1), _wood.lightened(0.1), Basis(Vector3.BACK, -0.35) * Basis(Vector3.RIGHT, 0.5), 0.02)
	_crack(Vector3(right + 0.35, top - 0.9, line + 0.45), Vector3(right + 0.2, 1.9, line + 0.45), 0.05, Vector3(0, 0, 1))
	_crack(Vector3(left - 0.25, 2.4, line + 0.45), Vector3(left - 0.4, 0.9, line + 0.45), 0.045, Vector3(0, 0, 1))
	_wing(1.95, 4.6, 0.7, _stone, line)
	_heap(0.8, 0.3, 1.0)
	_rubble(Vector3(-3.6, 0.0, 0.4), Vector2(0.6, 0.8), 4 + 2 * wear, _stone, 0.45)
	_spill(-3.4, 0.6, 0.3, 1.8, 8, 0.26)
	if wear >= 1:
		_fracture(Vector3(-3.8, 0.3, 0.4), 1.3 + 0.4 * float(wear), 4)
	if wear == 2:
		_fracture(Vector3(mid, sill + (2.8 if variant == 2 else 0.1), line + 0.25), 2.0, 6)

func _arc(x: float, k: int, out: float, spring: float, front: float) -> Vector3:
	## A point of a walk's rib that springs from a pier's head at (x, spring, front) and curves
	## up and back to the hall's wall: RIB's point `k`, `out` from its underside toward its back.
	var p: Vector2 = _rib_point(k, out)
	return Vector3(x, spring + p.y * 0.7, front + p.x * 0.6)

func _build_ribs() -> void:
	## The end of a glazed walk coming out of the rock: a row of piers along its front and from
	## each a rib of its glass roof curving up and back onto the hall's wall, the lead and the
	## glass between the ribs, whole in a pane or two, cracked, in teeth or gone. The rib toward
	## the room is broken off, or its pier lies where it fell and the rib hangs from the wall, or
	## every pier is snapped and the roof hangs from the wall over where they stood.
	var spring: float = 2.4
	var front: float = 1.0
	var wall: float = -1.65
	var piers: Array = [-3.6, -1.8, 0.0]
	## Each rib's lengths, of RIB's points (from, to), the room's first; and how high each pier
	## stands (-1: it lies where it fell).
	var ribs: Array = [[Vector2i(0, 2), Vector2i(0, 4), Vector2i(0, 4)], [Vector2i(2, 4), Vector2i(0, 4), Vector2i(0, 4)], [Vector2i(2, 4), Vector2i(3, 4), Vector2i(2, 4)]][variant]
	var stands: Array = [[spring, spring, spring], [-1.0, spring, spring], [1.3, 1.6, 1.1]][variant].duplicate()
	if wear == 2 and variant == 0:
		ribs = [Vector2i(0, 1), Vector2i(0, 4), Vector2i(0, 4)]
		stands[0] = 1.7
	## The walk's kerb, and the hall's wall the roof leant on.
	_box(Vector3(-1.4, (0.3 + _low) * 0.5, front), Vector3(5.6, 0.3 - _low, 0.9), _stone, Basis.IDENTITY, 0.012)
	_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(1.9, 0.0, wall)), 6.0, 5.0, 0.3, _stone, 4.2, 2, _low)
	## Two lights in the wall under the roof, their heads pointed, their glass going.
	for i in range(2):
		var x0: float = float(piers[i]) + 0.3
		var x1: float = float(piers[i + 1]) - 0.3
		_box(Vector3((x0 + x1) * 0.5, 1.05, wall + 0.36), Vector3(x1 - x0 + 0.2, 0.14, 0.14), _pale)
		_head(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, 3.4, wall + 0.34)), x1 - x0, 0.75, 0.9, 0.06, 0, _pale)
		_glaze(x0, x1, 1.12, 3.4, wall + 0.34, 2, 3, _mixed([1, 2, 0, 3, 4, 2] if variant < 2 else [2, 3, 3, 4, 4, 1]))
	for i in range(3):
		var x: float = float(piers[i])
		var h: float = float(stands[i])
		if h > 0.0:
			_pier(x, 0.3, h, spring, Vector2(0.62, 0.7), _pale, front)
			if h >= spring:
				_box(Vector3(x, spring + 0.1, front), Vector3(0.78, 0.2, 0.85), _stone)
			_crack(Vector3(x + 0.08, minf(h, spring) - 0.25, front + 0.36), Vector3(x - 0.1, 0.7, front + 0.36), 0.04, Vector3(0, 0, 1))
		## Its rib, and the corbel on the wall it lands on.
		var r: Vector2i = ribs[i]
		_rib(Transform3D(Basis(Vector3.UP, - PI * 0.5) * Basis.from_scale(Vector3(0.6, 0.7, 1.0)), Vector3(x, spring + 0.2, front)), r.x, r.y, 0.6, 0.17, _pale if i % 2 == 0 else _stone)
		_box(Vector3(x, spring + 2.1, wall + 0.42), Vector3(0.5, 0.4, 0.3), _stone)
	## The lead between each two ribs as far as both reach, and the glass left in it.
	for i in range(2):
		var a: Vector2i = ribs[i]
		var b: Vector2i = ribs[i + 1]
		var x0: float = float(piers[i]) + 0.17
		var x1: float = float(piers[i + 1]) - 0.17
		var first: int = maxi(a.x, b.x)
		var last: int = mini(a.y, b.y)
		for k in range(first, last + 1):
			if k > 0 and k < 4:
				_rod(_arc(x0, k, 0.25, spring + 0.2, front), _arc(x1, k, 0.25, spring + 0.2, front), 0.07, _iron)
		_glowing()
		for k in range(first, last):
			var p0: Vector3 = _arc(x0 + 0.04, k, 0.25, spring + 0.2, front)
			var p1: Vector3 = _arc(x1 - 0.04, k, 0.25, spring + 0.2, front)
			var q1: Vector3 = _arc(x1 - 0.04, k + 1, 0.25, spring + 0.2, front)
			var q0: Vector3 = _arc(x0 + 0.04, k + 1, 0.25, spring + 0.2, front)
			var fate: float = _rng.randf() + 0.16 * float(wear)
			if fate < 0.45:
				_pane(p0, p1, q1, q0)
				if fate > 0.22:
					## Cracked, on the side the party sees.
					var face: Vector3 = (p1 - p0).cross(q0 - p0).normalized()
					if face.z < 0.0:
						face = - face
					_crack(p0.lerp(q1, 0.2) + face * 0.03, p0.lerp(q1, 0.8) + face * 0.03, 0.04, face)
					_crack(p1.lerp(q0, 0.4) + face * 0.03, p1.lerp(q0, 0.9) + face * 0.03, 0.035, face)
			elif fate < 0.75:
				## Half gone, its edge in teeth, holding to the lead below it.
				var s: float = 0.0
				while s < 0.97:
					var wide: float = minf(_rng.randf_range(0.18, 0.34), 1.0 - s)
					_sliver(p0.lerp(p1, s), p0.lerp(p1, s + wide), p0.lerp(p1, s + wide * 0.5).lerp(q0.lerp(q1, s + wide * 0.5), _rng.randf_range(0.3, 0.8)))
					s += wide
			elif fate < 0.95:
				_sliver(p1, p1.lerp(p0, _rng.randf_range(0.3, 0.55)), p1.lerp(q1, _rng.randf_range(0.4, 0.8)))
		_tool = _solid
	## What came down of it.
	var fell := Transform3D(Basis.IDENTITY, Vector3(2.6, -3.05, 0.0))
	match variant:
		0:
			## The room's rib's upper length, flat on the floor before its pier.
			_rib(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI * 0.5 - 0.12), _ground(-3.0, 1.5, 0.28)) * Transform3D(Basis.from_scale(Vector3(0.6, 0.7, 1.0)), Vector3.ZERO) * fell, 2, 4, 0.6, 0.17, _stone.darkened(0.05))
		1:
			## The pier toward the room lies where it fell, its head beside it.
			_box(_ground(-3.4, 1.45, 0.3), Vector3(2.0, 0.62, 0.7), _pale, Basis(Vector3.UP, 0.35) * Basis(Vector3.BACK, 0.05), 0.02)
			_box(_ground(-4.2, 0.9, 0.12), Vector3(0.78, 0.2, 0.85), _stone, Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, 0.3), 0.02)
		2:
			## The ribs' feet and the piers' heads, where they fell.
			_rib(Transform3D(Basis(Vector3.UP, -0.4) * Basis(Vector3.RIGHT, PI * 0.5 - 0.1), _ground(-2.6, 1.5, 0.28)) * Transform3D(Basis.from_scale(Vector3(0.6, 0.7, 1.0)), Vector3(0.2, -0.5, 0.0)), 0, 2, 0.6, 0.17, _pale)
			_box(_ground(-0.9, 1.5, 0.12), Vector3(0.78, 0.2, 0.85), _stone, Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.35), 0.02)
			_box(_ground(-4.0, 1.2, 0.3), Vector3(0.62, 0.9, 0.7), _pale, Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 1.2), 0.03)
	_wing(2.0, 4.6, 0.7, _stone, wall)
	_heap(1.0, 0.4, 1.0)
	_rubble(Vector3(-2.4, 0.0, 1.45), Vector2(1.6, 0.15), 3 + 2 * wear, _stone, 0.4)
	_spill(-4.0, 0.4, 0.4, 1.6, 14, 0.34)
	if wear >= 1:
		_fracture(Vector3(-4.1, 0.3, 0.4), 1.3 + 0.4 * float(wear), 4)
	if wear == 2:
		_fracture(Vector3(-1.4, _drop(-1.4, 0.2) + 0.2, 0.2), 2.0, 6)

func _build_chandelier() -> void:
	## A great ring of lights that came down long ago and lies before the wall it hung by: bent,
	## lengths of it gone, half under the floor and the rock, a few drops still on it and the
	## rest spilled. It leans on a block that fell with it, or lies broken in two, or stands
	## sunk to its middle.
	var floor_here: float = _drop(0.0, 0.0)
	## How it lies: its middle, how far it leans back from standing, how far its upper half is
	## bent out of true, and which lengths of its two halves are gone.
	var centre := Vector3([0.1, -0.5, 0.3][variant], floor_here + float([0.95, 0.5, 0.15][variant]), [0.1, 0.0, 0.0][variant])
	var turn: Basis = Basis(Vector3.UP, [0.12, -0.2, 0.3][variant]) * Basis(Vector3.RIGHT, [-0.55, -0.35, -0.15][variant])
	var hinge := Vector3(cos(PI / 10.0), sin(PI / 10.0), 0.0)
	var bent: Basis = turn * Basis(hinge, [-0.45, 0.0, -0.75][variant])
	var tone: Color = _iron.lightened(0.34)
	var low_gone: Array = [[0, 1, 2, 3, 4, 7], [0, 1, 2, 3, 4], [0, 1, 2, 3, 4, 6]][variant]
	var high_gone: Array = [[5, 6, 7, 8, 9, 2], [5, 6, 7, 8, 9, 0, 1, 2, 3, 4], [5, 6, 7, 8, 9, 3]][variant]
	_ring(centre, turn, 10, 1.5, 1.27, 0.11, tone, low_gone, _iron.lightened(0.16))
	_ring(centre, bent, 10, 1.5, 1.27, 0.11, tone, high_gone, _iron.lightened(0.16))
	_ring(centre, turn, 6, 0.45, 0.3, 0.09, _iron.lightened(0.24))
	for spoke in [0, 1, 3, 4]:
		if variant == 1 and spoke < 2:
			continue
		var angle: float = PI / 10.0 + TAU * (float(spoke) + 0.5) / 5.0
		var way: Basis = bent if spoke < 2 else turn
		var out := Vector3(cos(angle), sin(angle), 0.0)
		_rod(centre + way * (out * 0.38), centre + way * (out * 1.32), 0.09, _iron.lightened(0.22))
	if variant == 1:
		## Broken in two: the other half of it flat on the floor beside.
		var flat: Basis = Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, - PI * 0.5 + 0.12)
		_ring(Vector3(1.0, floor_here + 0.16, 0.2), flat, 10, 1.5, 1.27, 0.11, tone, [5, 6, 7, 8, 9, 1], _iron.lightened(0.16))
	## The block it fell with, and the rock over its foot.
	_box(Vector3(centre.x - 0.2, floor_here + 0.55, -0.55), Vector3(1.5, 1.2, 0.6), _stone, Basis(Vector3.UP, 0.15) * Basis(Vector3.BACK, 0.12), 0.04)
	_lump(Vector3(centre.x - 1.0, floor_here + 0.1, 0.45), 0.7, _rough, Vector3(1.4, 0.6, 0.8), 0.25)
	## Its chain, slack on the floor.
	var link := Vector3(centre.x + 1.3, _drop(centre.x + 1.3, 0.6) + 0.06, 0.6)
	_rod(centre, link, 0.07, _iron.lightened(0.1))
	_rod(link, Vector3(link.x + 0.5, _drop(link.x + 0.5, 0.2) + 0.06, 0.2), 0.07, _iron.lightened(0.1))
	## The drops still on it.
	_glowing()
	for drop in range(10):
		var angle: float = PI / 10.0 + TAU * float(drop) / 10.0
		var way: Basis = bent if drop >= 1 and drop <= 5 else turn
		var at: Vector3 = centre + way * Vector3(cos(angle) * 1.4, sin(angle) * 1.4, 0.0)
		if at.y > floor_here + 0.9 and _rng.randf() > 0.25 + 0.3 * float(wear) and not (variant == 1 and drop >= 1 and drop <= 5):
			_crystal(at - Vector3(0.0, 0.1, 0.0), 0.12, - minf(0.6, at.y - floor_here - 0.25))
	_tool = _solid
	_rubble(Vector3(1.2, 0.0, -0.3), Vector2(0.6, 0.4), 3 + wear, _stone, 0.4)
	_spill(-1.8, 1.8, -0.2, 1.1, 10, 0.3)
	if wear >= 1:
		_fracture(Vector3(-1.5, floor_here + 0.2, -0.3), 1.2 + 0.4 * float(wear), 4)
	if wear == 2:
		_fracture(centre + Vector3(0.5, -0.3, -0.2), 1.8, 5)

func _build_great_window() -> void:
	## The great window of the glass halls, the Warden's hall's alone: two tall lights and a rose
	## over them under one pointed head, between two buttresses at the end of the hall's wall,
	## with more of its lead and its glass still in it than anything else in the mine. Its head
	## is broken off past the point, or one light is knocked out of it, or the head is down and
	## the rose lies at its foot. A lesser light stands beside it, going into the rock.
	var sill: float = 1.0
	var spring: float = 2.7
	var apex: float = 4.5
	var top: float = 4.9
	var axis: float = -1.9
	var rose := Vector3(axis, 3.74, 0.0)
	var head: int = [3, 0, 2][variant]
	## The buttresses (the rock's side, the room's side).
	var stands: Array = [[3.6, top], [top, top], [4.0, 3.5]][variant]
	_box(Vector3(-1.0, (0.5 + _low) * 0.5, 0.0), Vector3(6.2, 0.5 - _low, 1.6), _stone, Basis.IDENTITY, 0.012)
	for i in range(2):
		var x: float = axis + (1.75 if i == 0 else -1.75)
		_pier(x, 0.5, float(stands[i]), top, Vector2(0.9, 1.0), _pale)
		_stump(Vector3(x, 1.45, 0.6), Vector3(0.9, 1.9, 0.6), _stone, 0.25)
		_crack(Vector3(x + 0.1, float(stands[i]) - 0.4, 0.52), Vector3(x - 0.15, 2.5, 0.52), 0.045, Vector3(0, 0, 1))
	_box(Vector3(axis, (0.5 + sill) * 0.5, 0.0), Vector3(2.6, sill - 0.5, 0.8), _stone)
	## The stone between the two lights, and the head over each. (In one the light toward the
	## room is knocked out, head and all.)
	_pier(axis, sill, spring + 0.75, spring + 0.75, Vector2(0.22, 0.4), _pale)
	for side in [1.0, -1.0]:
		var c: float = axis + float(side) * 0.705
		if variant == 1 and side < 0.0:
			_glowing()
			_sliver(Vector3(c - 0.58, sill + 0.05, 0.0), Vector3(c + 0.1, sill + 0.05, 0.0), Vector3(c - 0.4, sill + 0.8, 0.0))
			_sliver(Vector3(c + 0.58, sill + 0.05, 0.0), Vector3(c + 0.58, sill + 1.0, 0.0), Vector3(c + 0.15, sill + 0.05, 0.0))
			_sliver(Vector3(c - 0.58, sill + 1.2, 0.0), Vector3(c - 0.58, sill + 1.7, 0.0), Vector3(c - 0.2, sill + 1.35, 0.0))
			_tool = _solid
			_rod(Vector3(c, sill, 0.0), Vector3(c + 0.08, sill + 0.9, 0.0), 0.08, _iron)
			_rod(Vector3(c + 0.08, sill + 0.9, 0.0), Vector3(c - 0.35, sill + 1.35, 0.35), 0.08, _iron)
			continue
		_head(Transform3D(Basis.IDENTITY, Vector3(c, spring, 0.0)), 1.19, 0.6, 0.75, 0.16, 0, _pale)
		_glaze(c - 0.59, c + 0.59, sill, spring, 0.0, 2, 3, _mixed([0, 1, 0, 2, 1, 3] if side > 0.0 else [1, 0, 2, 0, 4, 1]))
		_box(Vector3(c, spring, 0.0), Vector3(1.18, 0.07, 0.1), _iron)
		_glowing()
		_sliver(Vector3(c + 0.04, spring + 0.05, 0.0), Vector3(c + 0.5, spring + 0.05, 0.0), Vector3(c + 0.04, spring + 0.5, 0.0))
		if _rng.randf() > 0.4:
			_sliver(Vector3(c - 0.04, spring + 0.05, 0.0), Vector3(c - 0.5, spring + 0.05, 0.0), Vector3(c - 0.04, spring + 0.5, 0.0))
		_tool = _solid
	## The great head, and the rose in it.
	if head != 2:
		_head(Transform3D(Basis.IDENTITY, Vector3(axis, spring, 0.0)), 2.6, apex - spring, top - spring, 0.45, head, _stone)
		_ring(rose, Basis.IDENTITY, 8, 0.5, 0.37, 0.16, _pale, [7, 0] if head == 3 else [])
		_petals(Transform3D(Basis.IDENTITY, rose), 0.36, [7, 0] if head == 3 else [])
	else:
		## The head is down: the rose lies leaning on the sill, and blocks of the head about it.
		var keep: Transform3D = _askew(Transform3D(Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, -0.45), Vector3(axis - 0.3, _drop(axis - 0.3, 1.0) + 0.5, 1.0)))
		_ring(Vector3.ZERO, Basis.IDENTITY, 8, 0.5, 0.37, 0.16, _pale, [1])
		_petals(Transform3D.IDENTITY, 0.36, [0, 1, 5])
		_at = keep
		_box(Vector3(axis + 1.1, _drop(axis + 1.1, 1.2) + 0.35, 1.2), Vector3(1.1, 0.7, 0.7), _stone, Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.25), 0.04)
		_box(Vector3(axis - 1.6, _drop(axis - 1.6, 1.4) + 0.3, 1.4), Vector3(0.9, 0.6, 0.7), _stone.darkened(0.05), Basis(Vector3.UP, -0.5) * Basis(Vector3.RIGHT, 0.3), 0.04)
	## The lesser light beside it, and the wall on into the rock.
	_bay(axis + 2.2, 1.5, 1.4, 3.2, 3.9, 4.4, 0, 4.4, _mixed([1, 0, 2, 3, 1, 4]))
	_pier(1.9, 0.5, 4.4, 4.4, Vector2(0.8, 0.8), _pale)
	_wing(2.3, 4.0, 0.8, _stone)
	_heap(1.0, 0.8, 1.1)
	_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(axis - 2.2, 0.5, 0.0)), 0.4, 1.2, 0.35, _stone, 0.2, 2)
	_rubble(Vector3(axis - 0.6, 0.0, 1.5), Vector2(1.9, 0.4), 5 + 2 * wear, _stone, 0.45)
	_spill(-4.0, 0.6, 0.9, 2.2, 16, 0.36)
	if wear >= 1:
		_fracture(Vector3(axis - 2.3, 0.3, 0.7), 1.2 + 0.4 * float(wear), 5)
	if wear == 2:
		_fracture(Vector3(axis + 0.7, sill - 0.2, 0.3), 1.6, 5)

func _build_breach() -> void:
	## A length of a hall's wall the Fracture came up through, below the first Warden: its dark
	## crystal stands in the gap it made, the wall either side of it leans or is thrown down,
	## and no pane is whole.
	var sill: float = 1.3
	var spring: float = 3.7
	var crown: float = 4.8
	var top: float = 5.4
	var piers: Array = [1.8, -0.7, -3.2]
	## Where the crystal came up (along the wall), each pier's height (-1 thrown down), and
	## each window's head.
	var gap: float = [-1.9, -3.5, 0.4][variant]
	var stands: Array = [[top, 4.6, -1.0], [top, top, -1.0], [-1.0, 3.0, top]][variant]
	var heads: Array = [[0, 2], [0, 1], [2, 3]][variant]
	_box(Vector3(-1.0, (0.5 + _low) * 0.5, 0.0), Vector3(6.5, 0.5 - _low, 1.1), _stone, Basis.IDENTITY, 0.012)
	for i in range(3):
		_pier(float(piers[i]), 0.5, float(stands[i]), top, Vector2(0.8, 0.8), _pale)
	for i in range(2):
		if int(heads[i]) == 2 and (float(stands[i]) < 0.0 or float(stands[i + 1]) < 0.0):
			continue
		_bay(float(piers[i + 1]) + 0.4, float(piers[i]) - 0.4, sill, spring, crown, top, int(heads[i]), maxf(0.0, minf(float(stands[i]), float(stands[i + 1]))),
			_mixed([1, 2, 2, 3, 3, 4] if i == 0 else [2, 3, 3, 1, 4, 4]))
	match variant:
		0:
			## The far pier and its sill, pushed out and leaning over the floor.
			var keep: Transform3D = _askew(Transform3D(Basis(Vector3.RIGHT, 0.34) * Basis(Vector3.BACK, 0.12), Vector3(-3.5, 0.1, 0.3)))
			_stump(Vector3(0.0, 2.0, 0.0), Vector3(0.8, 4.0, 0.8), _pale, 0.25)
			_box(Vector3(0.85, 0.6, 0.0), Vector3(0.9, 1.2, 0.6), _stone, Basis.IDENTITY, 0.03)
			_at = keep
		1:
			## A block of the far pier the crystal lifted and holds.
			_box(Vector3(-3.6, 2.9, 0.25), Vector3(1.4, 1.0, 0.8), _pale, Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, 0.5) * Basis(Vector3.RIGHT, 0.2), 0.04)
		2:
			_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(-3.6, 0.5, 0.0)), 0.6, 0.8, 0.3, _stone, 0.15, 2)
	## The Fracture in the gap: tall crystal leaning out over the floor, and a burst at its foot.
	var foot: float = maxf(0.0, _drop(gap, 0.0))
	for i in range(6):
		var lean: Basis = Basis(Vector3.UP, _rng.randf_range(-0.7, 0.7)) * Basis(Vector3.RIGHT, _rng.randf_range(0.05, 0.7)) * Basis(Vector3.BACK, _rng.randf_range(-0.45, 0.45) + (0.6 if variant == 2 else 0.0))
		var long: float = _rng.randf_range(2.2, 3.8) + (0.7 if i == 0 else 0.0) + 0.4 * float(wear - 1)
		_spike(Vector3(gap + _rng.randf_range(-0.7, 0.7), foot, _rng.randf_range(-0.35, 0.45)), long * 0.16, long, FRACTURE_BODY, lean, FRACTURE_EDGE.darkened(_rng.randf_range(0.0, 0.3)))
	_fracture(Vector3(gap + 0.3, foot + 0.4, 0.7), 1.4, 5)
	if float(stands[1]) > 2.0:
		_crack(Vector3(-0.6, minf(3.6, float(stands[1]) - 0.3), 0.42), Vector3(-0.8, 1.4, 0.42), 0.055, Vector3(0, 0, 1))
	_wing(2.2, top * 0.85, 0.7, _stone)
	_heap(1.0, 0.7, 1.0)
	_rubble(Vector3(gap, 0.0, 1.5), Vector2(1.6, 0.6), 8, _stone, 0.5)
	_spill(-3.8, 0.6, 0.7, 2.2, 12, 0.34)
	if wear == 2:
		_fracture(Vector3(-0.6 if variant == 0 else -1.9, sill + 0.3, 0.2), 1.7, 5)

func _build_wreck() -> void:
	## Where a glass roof came down in one fall, below the first Warden, and the Fracture grew
	## up through the heap: lengths of its ribs across each other, a slab on end, a light of
	## the roof leaning in it with teeth of glass in its lead. It lies before the wall it fell
	## from.
	var floor_here: float = _drop(0.0, 0.0)
	_lump(Vector3(0.0, floor_here + 0.2, -0.1), 1.25, _rough, Vector3(1.4, 0.5, 0.65), 0.22)
	## The ribs (the middle of a fallen length is RIB's fourth point), by which way they fell.
	var fell := Transform3D(Basis.IDENTITY, Vector3(2.6, -3.05, 0.0))
	var lies: Array = [[[0.15, -0.5, 0.2], [2.9, 0.7, -0.2]], [[-0.2, 0.5, 0.1], [3.3, -0.6, 0.3]], [[0.1, 0.2, -0.3], [-0.25, -0.3, 0.45]]][variant]
	for k in range(2):
		var lie: Array = lies[k]
		var turn: Basis = Basis(Vector3.UP, float(lie[0])) * Basis(Vector3.RIGHT, PI * 0.5 - 0.15 - 0.3 * float(k))
		_rib(Transform3D(turn, Vector3(float(lie[1]), floor_here + 0.4 + 0.3 * float(k), float(lie[2]))) * fell, 1 + k, 4, 0.42, 0.21, _stone if k == 0 else _pale)
	## A slab of the wall on end in it.
	var at: float = [-1.3, 1.2, -0.3][variant]
	_stump(Vector3(at, floor_here + 0.95, -0.35), Vector3(1.3, 2.3, 0.4), _stone, 0.35, Basis(Vector3.UP, 0.3 - at * 0.3) * Basis(Vector3.RIGHT, -0.25))
	## A light of the roof, leaning in the heap.
	var keep: Transform3D = _askew(Transform3D(Basis(Vector3.UP, [-0.3, 0.3, 0.4][variant]) * Basis(Vector3.RIGHT, -0.4) * Basis(Vector3.BACK, [0.12, -0.15, 0.1][variant]), Vector3([0.8, -0.9, 1.1][variant], floor_here + 0.2, 0.45)))
	for bar in [-0.75, 0.75]:
		_box(Vector3(bar, 0.9, 0.0), Vector3(0.09, 1.8, 0.1), _iron)
	_box(Vector3(0.0, 0.02, 0.0), Vector3(1.58, 0.09, 0.1), _iron)
	_glaze(-0.7, 0.7, 0.06, 1.76, 0.0, 2, 2, _mixed([2, 1, 3, 2]))
	_at = keep
	_fracture(Vector3(-0.3, floor_here + 0.4, 0.0), 1.9 + 0.3 * float(wear), 6)
	_fracture(Vector3(1.4, floor_here + 0.2, 0.3), 1.1, 4)
	_rubble(Vector3(-0.2, 0.0, 0.7), Vector2(1.7, 0.3), 5, _stone, 0.4)
	_spill(-1.8, 1.8, 0.0, 1.2, 12, 0.32)
	if wear == 2:
		_fracture(Vector3(-1.6, floor_here + 0.2, 0.3), 1.5, 5)
