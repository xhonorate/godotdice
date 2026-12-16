extends "res://view/battle/ruins.gd"
## The Warrens: the gardens. Its set pieces, cut with the kit ruins.gd holds (which also finds each
## its place). A piece is cut in its own space: x along it with +x toward the vault's wall and
## -x toward the middle of the room, y up from its base, z toward the party.
##
## Every piece is a length of the gardens that runs on into the rock (a walk, beds cut in
## terraces, a basin under a wall, a gate, the wall itself), and what grew over it since is what
## the hall is known by: moss over every top, growth hanging down the faces, bushes gone wild,
## roots over the stones. All of it is cut in flats (rough lumps, sprays of flat leaves, strips),
## never round, and a flat of it is seen from both sides (`_blade`: the rock's material shows a
## face from the front only). It is the room's own moss in color, so it is green in the first
## stretch, in flower in the Bloom and sick in the Rot. Deeper, more has fallen and the Fracture
## grows through it. The great tree is the Warden's hall's alone; the strangled wall and the
## fallen tree are met only below the first Warden.

const SET: Dictionary = {
	"pergola": {"half": Vector2(4.1, 1.5), "tall": 4.6, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall"},
	"terraces": {"half": Vector2(4.0, 1.6), "tall": 4.6, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall", "until": 1},
	"basin": {"half": Vector2(4.0, 1.4), "tall": 4.4, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall", "until": 1},
	"garden_wall": {"half": Vector2(4.2, 1.4), "tall": 5.0, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall"},
	"gate": {"half": Vector2(4.0, 1.4), "tall": 4.8, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall"},
	"strangled": {"half": Vector2(4.1, 1.5), "tall": 5.4, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall", "from": 1},
	"deadfall": {"half": Vector2(4.2, 1.5), "tall": 3.6, "big": 1.15, "bury": 0.55, "shadow": true, "where": "wall", "from": 1},
	"great_tree": {"half": Vector2(4.1, 1.7), "tall": 5.0, "big": 1.1, "bury": 0.6, "shadow": true, "where": "wall", "only": "warden"},
}

func _pieces() -> Dictionary:
	return SET

func _palette() -> void:
	## The gardens' dressed stone warmed toward a terracotta ochre (the owner, December 16, 2026:
	## under the hall's green light the stone and the growth both read green): in that light it
	## reads ochre, and the leaves part from it.
	super()
	_stone = _stone.lerp(Color("c87048"), 0.8)
	_pale = _stone.lightened(0.14)
	_shade = _stone.darkened(0.2)

# --- what grows --------------------------------------------------------------------------------

func _leaf() -> Color:
	## What grows in the gardens: the room's own moss, deep and full (the pale of it is the moss
	## that glows on the floor), so it reads against the pale stone under the hall's light. (The
	## Bloom's is taken less deep: at the greens' depth its flower went brown.)
	var moss: Color = biome.moss
	var green: bool = absf(moss.h - 0.3) < 0.15
	return Color.from_hsv(moss.h, minf(1.0, moss.s * (1.35 if green else 1.15) + 0.1), moss.v * (0.48 if green else 0.72))

func _bark() -> Color:
	## Living wood, the brown of the roots the room grows itself (chamber.gd `_roots`).
	return Color("4a3a26").lerp(_shade, 0.2)

func _soil() -> Color:
	return _dark.lerp(Color("3a2a1c"), 0.5).lightened(0.1)

func _ground(x: float, z: float, lift: float = 0.0) -> Vector3:
	## The point on the floor under `x`, `z` of the piece, `lift` over it.
	return Vector3(x, _drop(x, z) + lift, z)

func _blade(a: Vector3, b: Vector3, c: Vector3, tone: Color) -> void:
	## A flat of growth seen from both sides (the rock's material shows a face from the front
	## only): a leaf, a blade, a length of hanging growth.
	var pa: Vector3 = _at * a
	var pb: Vector3 = _at * b
	var pc: Vector3 = _at * c
	var front: Vector3 = (pb - pa).cross(pc - pa)
	if front.length_squared() < 1e-10:
		return
	Lowpoly.tri(_tool, pa, pb, pc, tone, front)
	Lowpoly.tri(_tool, pa, pb, pc, tone.darkened(0.14), - front)

func _fan(at: Vector3, up: Vector3, long: float, count: int, tone: Color, spread: float = 0.9, droop: float = 0.3, wide: float = 0.2) -> void:
	## A spray of flat pointed leaves out of one point, about `up`: each splayed up to `spread`
	## from it, its tip bent down by `droop` of its length, `wide` of its length across.
	var axis: Vector3 = up.normalized()
	var side: Vector3 = axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var spin: float = _rng.randf() * TAU
	for i in range(count):
		var turn: float = spin + TAU * float(i) / float(count) + _rng.randf_range(-0.35, 0.35)
		var tilt: float = spread * _rng.randf_range(0.45, 1.0)
		var dir: Vector3 = (axis * cos(tilt) + side.rotated(axis, turn) * sin(tilt)).normalized()
		var flat: Vector3 = dir.cross(axis)
		flat = flat.normalized() if flat.length_squared() > 0.01 else side
		var l: float = long * _rng.randf_range(0.7, 1.15)
		var tip: Vector3 = at + dir * l + Vector3.DOWN * l * droop
		var waist: Vector3 = at + dir * l * 0.45 + Vector3.DOWN * l * droop * 0.3
		var tone_i: Color = Lowpoly.shade(tone, _rng, 0.1)
		_blade(at, waist + flat * l * wide, tip, tone_i)
		_blade(at, tip, waist - flat * l * wide, tone_i.darkened(0.07))

func _strand(points: Array, out: Vector3, tone: Color, wide: float = 0.24) -> void:
	## Growth along a line of points (down a face, or slung from one thing to another): a strip
	## just off the way `out` looks, narrowing a little as it goes, a leaf off either side of
	## most lengths.
	var off: Vector3 = out.normalized()
	var w: float = wide
	var n: int = points.size() - 1
	for i in range(n):
		var p: Vector3 = (points[i] as Vector3) + off * 0.05
		var q: Vector3 = (points[i + 1] as Vector3) + off * 0.05
		var across: Vector3 = off.cross(q - p)
		if across.length_squared() < 1e-6:
			continue
		across = across.normalized()
		var w2: float = wide * _rng.randf_range(0.6, 1.0) * (1.0 - 0.45 * float(i + 1) / float(n))
		var tone_i: Color = Lowpoly.shade(tone, _rng, 0.06)
		_blade(p - across * w * 0.5, p + across * w * 0.5, q + across * w2 * 0.5, tone_i)
		_blade(p - across * w * 0.5, q + across * w2 * 0.5, q - across * w2 * 0.5, tone_i)
		## A leaf off either side, most lengths, hanging.
		for way in [-1.0, 1.0]:
			if _rng.randf() < 0.45:
				var stem: Vector3 = p.lerp(q, _rng.randf_range(0.2, 0.8)) + across * w * 0.4 * float(way)
				_blade(stem, stem + across * float(way) * (0.16 + w * 0.9) + off * 0.08 + Vector3(0.0, -0.08, 0.0), stem + Vector3(0.0, -0.3, 0.0) + across * float(way) * 0.06 + off * 0.04, tone_i.lightened(0.1) if float(way) > 0.0 else tone_i.darkened(0.06))
		w = w2

func _vine(top: Vector3, long: float, out: Vector3, tone: Color, wide: float = 0.24) -> void:
	## Growth hanging from `top` down a face (`out` is the way the face looks) or into the air,
	## wandering a little as it falls.
	var across: Vector3 = out.normalized().cross(Vector3.UP)
	across = across.normalized() if across.length_squared() > 0.01 else Vector3.RIGHT
	var steps: int = clampi(int(long / 0.45), 2, 6)
	var points: Array = [top]
	for i in range(steps):
		points.append(top + Vector3(0.0, - long * float(i + 1) / float(steps), 0.0) + across * _rng.randf_range(-0.12, 0.12))
	_strand(points, out, tone, wide)

func _slung(a: Vector3, b: Vector3, sag: float, t: float) -> Vector3:
	## A point `t` of the way along growth slung from `a` to `b`, sagging `sag` at its middle.
	return a.lerp(b, t) + Vector3(0.0, - sag * 4.0 * t * (1.0 - t), 0.0)

func _swag(a: Vector3, b: Vector3, sag: float, out: Vector3, tone: Color, wide: float = 0.34) -> void:
	## Growth slung from `a` to `b`, sagging between them.
	var points: Array = []
	for i in range(5):
		points.append(_slung(a, b, sag, float(i) / 4.0))
	_strand(points, out, tone, wide)

func _curtain(from: Vector3, to: Vector3, long: float, out: Vector3, tone: Color, count: int, sag: float = 0.0) -> void:
	## Growth hanging in a row from `from` to `to` (slung, when it sags), each strand its own
	## length.
	for i in range(count):
		var t: float = (float(i) + _rng.randf_range(0.2, 0.8)) / float(count)
		_vine(_slung(from, to, sag, t), long * _rng.randf_range(0.45, 1.0), out, Lowpoly.shade(tone, _rng, 0.06), _rng.randf_range(0.18, 0.3))

func _mat(x0: float, x1: float, top: float, z: float, deep: float, tone: Color, tongues: int = 1) -> void:
	## Moss over a level top from `x0` to `x1` about `z`, `deep` across: a flat mat a little wider
	## than the top, its edges ragged, and a tongue or two of it hanging over the front.
	if x1 - x0 < 0.15:
		return
	var n: int = clampi(int((x1 - x0) / 0.75), 1, 5)
	var profile := PackedVector2Array()
	for i in range(n + 1):
		var x: float = lerpf(x0, x1, float(i) / float(n)) + (_rng.randf_range(-0.08, 0.08) if i > 0 and i < n else 0.0)
		profile.append(Vector2(x, - (z + deep * 0.5 + _rng.randf_range(0.0, 0.12))))
	for i in range(n, -1, -1):
		profile.append(Vector2(lerpf(x0, x1, float(i) / float(n)), - (z - deep * 0.5 - _rng.randf_range(0.0, 0.08))))
	## (Laid flat: the outline is drawn in x and -z, and pushed out up and down.)
	_extrude(Transform3D(Basis(Vector3.RIGHT, - PI * 0.5), Vector3(0.0, top + 0.05, 0.0)), profile, 0.06, tone)
	for i in range(tongues):
		if _rng.randf() < 0.7:
			_vine(Vector3(_rng.randf_range(x0 + 0.1, x1 - 0.1), top + 0.08, z + deep * 0.5 + 0.02), _rng.randf_range(0.35, 0.9), Vector3.BACK, tone, 0.22)

func _tuft(at: Vector3, size: float, tone: Color) -> void:
	## Moss on a broken top: a flat lump, and a spray of growth out of it now and then.
	_lump(at, size, Lowpoly.shade(tone, _rng, 0.06), Vector3(1.3, 0.42, 1.05), 0.25)
	if _rng.randf() < 0.55:
		_fan(at + Vector3(0.0, size * 0.25, 0.0), Vector3(_rng.randf_range(-0.4, 0.4), 1.0, 0.35), size * 1.4, 3, tone.lightened(0.06), 1.1, 0.45)

func _bush(at: Vector3, size: float, tone: Color, sprays: int = 2) -> void:
	## A bush gone wild, its foot at `at`: a knot of rough lumps, sprays of leaves out of it.
	_lump(at + Vector3(0.0, size * 0.4, 0.0), size * 0.62, Lowpoly.shade(tone, _rng, 0.08), Vector3(1.3, 0.85, 1.0), 0.3)
	_lump(at + Vector3(size * _rng.randf_range(-0.55, 0.55), size * 0.75, size * _rng.randf_range(-0.3, 0.2)), size * 0.46, Lowpoly.shade(tone.lightened(0.07), _rng, 0.08), Vector3(1.1, 0.9, 1.0), 0.3)
	for i in range(sprays):
		_fan(at + Vector3(size * _rng.randf_range(-0.45, 0.45), size * 0.7, size * _rng.randf_range(-0.2, 0.35)), Vector3(_rng.randf_range(-0.8, 0.8), 1.0, _rng.randf_range(0.0, 0.7)), size * 0.85, 4, tone.lightened(0.1), 0.95, 0.35)

func _limb(a: Vector3, b: Vector3, r0: float, r1: float, tone: Color, sides: int = 5) -> void:
	## A length of trunk, branch or root from `a` to `b`, flat sided, `r0` thick at `a` and `r1`
	## at `b`.
	var along: Vector3 = b - a
	var long: float = along.length()
	if long < 0.02:
		return
	var up: Vector3 = along / long
	var side: Vector3 = up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_prism(a, sides, r0, r1, long, tone, Basis(side, up, side.cross(up)), _rng.randf() * TAU, r1 > 0.05)

func _root(points: Array, r0: float, r1: float, tone: Color, sides: int = 5) -> void:
	## A root, a trunk or a branch along `points`, from `r0` thick to `r1`, each length run on a
	## little past its joint so a bend shows no gap.
	var n: int = points.size() - 1
	for i in range(n):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var r_b: float = lerpf(r0, r1, float(i + 1) / float(n))
		var past: Vector3 = (b - a).normalized() * (r_b * 0.7 if i < n - 1 else 0.0)
		_limb(a, b + past, lerpf(r0, r1, float(i) / float(n)), r_b, Lowpoly.shade(tone, _rng, 0.05), sides)

func _crown(at: Vector3, size: float, tone: Color) -> void:
	## Leaves on a branch's end: rough masses heaped one on another (never a flat cap: the room's
	## mushrooms are those), a spray hanging under them.
	_lump(at, size, Lowpoly.shade(tone, _rng, 0.06), Vector3(1.3, 0.8, 1.1), 0.32)
	_lump(at + Vector3(size * _rng.randf_range(-0.75, 0.75), size * 0.5, size * _rng.randf_range(-0.45, 0.2)), size * 0.7, Lowpoly.shade(tone.lightened(0.08), _rng, 0.06), Vector3(1.2, 0.85, 1.1), 0.32)
	_lump(at + Vector3(size * _rng.randf_range(-0.8, 0.8), - size * 0.35, size * _rng.randf_range(0.1, 0.5)), size * 0.6, Lowpoly.shade(tone.darkened(0.06), _rng, 0.06), Vector3(1.2, 0.9, 1.0), 0.32)
	_fan(at + Vector3(size * _rng.randf_range(-0.5, 0.5), - size * 0.45, size * 0.5), Vector3(_rng.randf_range(-0.5, 0.5), -0.4, 1.0), size * 0.95, 3, tone.darkened(0.05), 0.9, 0.45)

func _pear(at: Vector3, size: float) -> void:
	## A fruit hanging under a branch, lit as the hall's crystals are (what glows is being cut).
	_crystal(at, size * 0.5, - size * 1.15)
	_crystal(at, size * 0.5, size * 0.6)

# --- what is built -----------------------------------------------------------------------------

func _askew(place: Transform3D) -> Transform3D:
	## What is cut next stands askew: `place`, in the piece's space. Returns the piece's own
	## placing, to put back in `_at` when the leaning thing is cut. (`_drop` reads `_at`: ask it
	## for no floor in between.)
	var keep: Transform3D = _at
	_at = _at * place
	return keep

func _pier(x: float, foot: float, high: float, top: float, size: Vector2, tone: Color, z: float = 0.0) -> void:
	## A pier from `foot` up: whole to `top`, or broken off at `high` when that is lower.
	if high >= top:
		_box(Vector3(x, (foot + top) * 0.5, z), Vector3(size.x, top - foot, size.y), tone, Basis.IDENTITY, 0.012)
	elif high > foot + 0.2:
		_stump(Vector3(x, (foot + high) * 0.5, z), Vector3(size.x, high - foot, size.y), tone, 0.2)

func _heap(x: float, z: float, size: float = 1.0) -> void:
	## The rock that has closed over a wall where it goes into the vault's: a lump on the heap.
	_lump(Vector3(x, _drop(x, z) + size * 0.15, z), size, _rough, Vector3(1.4, 0.75, 1.0), 0.25)

func _wall_run(x0: float, x1: float, high: float, low: float, z: float, half: float, tone: Color, steps: int = 2, moss: float = 0.8) -> Array:
	## A length of garden wall from `x0` (its whole height `high`) to `x1`, broken down in courses
	## to `low`, its foot in the ground, `half` its thickness either side of `z`; moss over the
	## top of a course now and then (`moss`: how likely). Returns each course's top as
	## [from, to, height].
	var way: float = signf(x1 - x0)
	var profile := PackedVector2Array([Vector2(x0, _low - 0.2), Vector2(x0, high)])
	var tops: Array = []
	var y: float = high
	var from: float = x0
	for i in range(steps):
		var x: float = lerpf(x0, x1, (float(i) + _rng.randf_range(0.45, 0.8)) / float(steps))
		profile.append(Vector2(x, y))
		tops.append([minf(from, x), maxf(from, x), y])
		y = lerpf(high, low, float(i + 1) / float(steps)) + _rng.randf_range(-0.08, 0.08)
		from = x + way * 0.1
		profile.append(Vector2(from, y))
	profile.append(Vector2(x1, y))
	tops.append([minf(from, x1), maxf(from, x1), y])
	profile.append(Vector2(x1, _low - 0.2))
	_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), profile, half, tone)
	for top in tops:
		if _rng.randf() < moss:
			_mat(float(top[0]), float(top[1]), float(top[2]), z, half * 2.0 + 0.14, _leaf(), 1)
	return tops

func _top_at(tops: Array, x: float) -> float:
	## How high a wall `_wall_run` cut stands at `x`.
	for top in tops:
		if x >= float(top[0]) - 0.06 and x <= float(top[1]) + 0.06:
			return float(top[2])
	return float(tops[tops.size() - 1][2]) if not tops.is_empty() else 0.0

func _planter(x0: float, x1: float, z: float) -> void:
	## A low planter against a wall's foot from `x0` to `x1` (its middle `z`), its front broken
	## down toward `x0`, earth in it and growth gone wild out of it.
	var h: float = 0.6
	var mid: float = (x0 + x1) * 0.5
	var y0: float = _drop(mid, z + 0.3) - 0.12
	_box(Vector3(mid, y0 + (h - 0.5) * 0.5, z), Vector3(x1 - x0 - 0.06, h + 0.3, 0.5), _soil())
	_box(Vector3((mid + x1) * 0.5, y0 + (h - 0.4) * 0.5, z + 0.3), Vector3(x1 - mid, h + 0.4, 0.16), _pale)
	_stump(Vector3((x0 + mid) * 0.5, y0 + (h - 0.4) * 0.5, z + 0.3), Vector3(mid - x0, h + 0.4, 0.16), _pale, 0.6)
	_box(Vector3(x1 - 0.06, y0 + (h - 0.4) * 0.5, z), Vector3(0.14, h + 0.4, 0.72), _pale)
	_box(Vector3(x0 - 0.35, _drop(x0 - 0.35, z + 0.65) + 0.1, z + 0.65), Vector3(0.5, 0.24, 0.16), _pale, Basis(Vector3.UP, 0.6) * Basis(Vector3.BACK, 0.3), 0.02)
	_bush(Vector3(mid + 0.15, y0 + h - 0.15, z), 0.7, _leaf(), 1)

func _arch(origin: Transform3D, span: float, ring: float, over: float, outer: float, half: float, part: int, tone: Color) -> void:
	## The wall over a way through, its arch cut in flats (x across from the way's middle, y up
	## from where the arch springs): `span` either side, `ring` deep, the wall `over` its crown
	## and `outer` either side. Whole (part 0), or only the half on the rock's side (1), broken
	## off past the crown.
	var top: float = span + ring + over
	var n: int = 6
	var profile := PackedVector2Array([Vector2(outer, 0.0), Vector2(outer, top)])
	var arc: float = PI
	if part == 0:
		profile.append(Vector2(- outer, top))
		profile.append(Vector2(- outer, 0.0))
	else:
		arc = PI * 0.56
		profile.append(Vector2(0.35, top))
		profile.append(Vector2(0.05, top - 0.5))
		profile.append(Vector2(0.25, span + ring * 0.45))
	for i in range(n + 1):
		var a: float = arc * float(n - i) / float(n)
		profile.append(Vector2(cos(a) * span, sin(a) * span))
	_extrude(origin, profile, half, tone)

func _arch_ring(origin: Transform3D, span: float, ring: float, arc: float, tone: Color) -> void:
	## The ring of stones round an arch's opening, a little proud of its face, as far round as
	## `arc`.
	var n: int = 6
	var profile := PackedVector2Array()
	for i in range(n + 1):
		var a: float = arc * float(i) / float(n)
		profile.append(Vector2(cos(a) * (span + ring), sin(a) * (span + ring)))
	for i in range(n, -1, -1):
		var a: float = arc * float(i) / float(n)
		profile.append(Vector2(cos(a) * span, sin(a) * span))
	_extrude(origin, profile, 0.05, tone)

func _grille(place: Transform3D, wide: float, high: float) -> void:
	## A leaf of an iron gate (`place` stands its hinge's foot, x across it, y up): its rails and
	## bars, a bar or two gone.
	var keep: Transform3D = _askew(place)
	for y in [0.08, high * 0.55, high - 0.06]:
		_box(Vector3(wide * 0.5, float(y), 0.0), Vector3(wide, 0.08, 0.06), _iron)
	for i in range(6):
		if _rng.randf() < 0.2:
			continue
		_box(Vector3(wide * (float(i) + 0.5) / 6.0, high * 0.5, 0.0), Vector3(0.05, high, 0.05), _iron.lightened(0.08))
	_at = keep

# --- the pieces --------------------------------------------------------------------------------
##
## A wall piece is stood with half its length in the rock and the vault coming down over it: what
## is seen is its open end (-x) and less and less of it toward its middle. So each is composed
## from its open end inward, and stands tallest there.

func _build_pergola() -> void:
	## A garden walk's pergola coming out of the rock: a row of stone piers before the garden's
	## wall, the timber long gone, and what grew over it carrying it now: stems from the piers'
	## heads into the wall, a mat of growth over them and curtains of it hanging down. The pier
	## toward the room is snapped and the growth sags to its stump, or it lies where it fell and
	## the growth sags to the floor, or the middle one snapped and the stone beam came down
	## across the walk.
	var green: Color = _leaf()
	var bark: Color = _bark()
	var top: float = 3.3
	var front: float = 1.0
	var line: float = -1.1
	var piers: Array = [-3.5, -1.6, 0.3]
	## How high each pier stands, the one toward the room first (-1: it lies where it fell).
	var stands: Array = [[1.7, top, top], [-1.0, top, top], [top, 1.9, top]][variant].duplicate()
	if wear == 2:
		stands[0] = [1.0, -1.0, 2.5][variant]
	## The walk's kerb, and the garden's wall behind it.
	_box(Vector3(-1.0, (0.3 + _low) * 0.5, front), Vector3(6.0, 0.3 - _low, 1.0), _stone, Basis.IDENTITY, 0.012)
	var tops: Array = _wall_run(1.9, -3.4, 4.6, 3.4, line, 0.3, _stone, 3)
	var heads: Array = []
	for i in range(3):
		var h: float = float(stands[i])
		var x: float = float(piers[i])
		heads.append(minf(h, top + 0.18))
		if h < 0.0:
			continue
		_pier(x, 0.3, h, top, Vector2(0.62, 0.62), _pale, front)
		if h >= top:
			_box(Vector3(x, top + 0.09, front), Vector3(0.8, 0.18, 0.8), _stone)
			## A stem from its head into the wall, where a beam was, and growth over it.
			_root([Vector3(x, top + 0.26, front), Vector3(x + 0.15, top + 0.12, 0.0), Vector3(x + 0.25, top + 0.32, line + 0.3)], 0.1, 0.07, bark)
			_crown(Vector3(x + 0.1, top + 0.55, 0.1), 0.85, green)
		else:
			_tuft(Vector3(x, h + 0.04, front), 0.36, green)
		_vine(Vector3(x + 0.12, float(heads[i]) - 0.05, front + 0.31), float(heads[i]) - 0.7, Vector3.BACK, green.darkened(0.05), 0.2)
	## The growth over the walk between two piers that still stand: masses of it over the walk,
	## slung from one head to the next along the front and hanging down.
	for i in range(2):
		if float(stands[i]) >= top and float(stands[i + 1]) >= top:
			var a := Vector3(float(piers[i]) - 0.1, top + 0.3, front + 0.42)
			var b := Vector3(float(piers[i + 1]) + 0.1, top + 0.3, front + 0.42)
			_crown(Vector3(a.x + (b.x - a.x) * 0.5, top + 0.6, -0.4), 0.95, green.darkened(0.05))
			_swag(a, b, 0.45, Vector3.BACK, green, 0.4)
			_curtain(a + Vector3(0.0, 0.0, -0.04), b + Vector3(0.0, 0.0, -0.04), 2.0, Vector3.BACK, green, 3, 0.45)
	var head0: float = float(heads[0])
	match variant:
		0:
			## The growth the snapped pier held is slung from the next one down to its stump.
			var a := Vector3(float(piers[1]) - 0.2, top + 0.3, front + 0.42)
			var b := Vector3(float(piers[0]) + 0.15, head0 + 0.1, front + 0.35)
			_limb(a, b, 0.07, 0.05, bark, 4)
			_swag(a, b, 0.35, Vector3.BACK, green, 0.4)
			_curtain(a, b, 1.3, Vector3.BACK, green, 3, 0.35)
			_bush(_ground(-3.9, 1.1), 1.05, green)
		1:
			## The pier toward the room lies where it fell, its head beside it, and the growth it
			## held hangs from the next pier to the floor.
			_box(_ground(-3.4, 1.35, 0.28), Vector3(2.3, 0.6, 0.6), _pale, Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, 0.05), 0.02)
			_box(_ground(-4.3, 0.9, 0.12), Vector3(0.8, 0.18, 0.8), _stone, Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.25), 0.02)
			var a := Vector3(float(piers[1]) - 0.2, top + 0.3, front + 0.42)
			var b: Vector3 = _ground(-3.9, 0.5, 0.3)
			_limb(a, b, 0.07, 0.05, bark, 4)
			_swag(a, b, 0.5, Vector3.BACK, green, 0.4)
			_curtain(a, a.lerp(b, 0.6), 1.6, Vector3.BACK, green, 3, 0.3)
			_bush(b + Vector3(0.0, -0.3, 0.0), 1.1, green, 3)
		2:
			## The middle pier snapped, and the stone beam it shared with the one toward the room
			## came down across the walk, one end still on that pier's head.
			_rod(Vector3(float(piers[0]) + 0.1, head0 + 0.2, front), _ground(-1.2, 1.4, 0.2), 0.42, _stone)
			var a := Vector3(float(piers[2]) - 0.2, top + 0.3, front + 0.42)
			var b := Vector3(float(piers[1]) + 0.1, float(stands[1]) + 0.1, front + 0.35)
			_limb(a, b, 0.07, 0.05, bark, 4)
			_swag(a, b, 0.3, Vector3.BACK, green, 0.4)
			_curtain(a, b, 1.4, Vector3.BACK, green, 3, 0.3)
			_crown(Vector3(float(piers[0]), head0 + 0.4, front - 0.1), 0.8, green)
			_curtain(Vector3(float(piers[0]) - 0.5, head0 + 0.2, front + 0.4), Vector3(float(piers[0]) + 0.5, head0 + 0.2, front + 0.4), 2.0, Vector3.BACK, green, 3)
	## Growth down the wall and at its foot.
	for x in [-2.6, -0.6]:
		var y: float = _top_at(tops, float(x))
		_vine(Vector3(float(x), y - 0.05, line + 0.3), y - 1.0, Vector3.BACK, green, 0.26)
	_bush(_ground(-0.7, line + 0.7), 0.8, green)
	_wing(2.0, 4.0, 0.6, _stone, line)
	_heap(1.0, 0.9, 1.0)
	_rubble(Vector3(-2.5, 0.0, 1.4), Vector2(1.3, 0.25), 3 + 2 * wear, _stone, 0.38)
	if wear >= 1:
		_fracture(Vector3(-4.0, 0.3, 0.4), 1.2 + 0.4 * float(wear), 4)
	if wear == 2:
		_fracture(Vector3(-0.8, top + 0.4, 0.4), 1.6, 5)

func _build_terraces() -> void:
	## Beds cut in terraces into the slope the gardens stood on, coming out of the rock: three
	## walls one over another, earth behind each, all that was planted in them gone wild and
	## hanging over the walls, a high wall at the back. The lowest wall has burst and its earth
	## run out on the floor, or the terraces' end toward the room has come down, or the tree on
	## the top terrace has fallen forward over the others.
	var green: Color = _leaf()
	var bark: Color = _bark()
	var soil: Color = _soil()
	var fronts: Array = [1.15, 0.2, -0.75, -1.7]
	var tops: Array = [1.5, 2.5, 3.5]
	## Where each terrace's wall ends toward the room.
	var ends: Array = [[-3.8, -3.3, -2.8], [-2.4, -2.0, -2.8], [-3.8, -3.3, -2.8]][variant]
	for k in range(3):
		var z: float = float(fronts[k])
		var behind: float = float(fronts[k + 1])
		var h: float = float(tops[k])
		var end: float = float(ends[k])
		var tone: Color = _stone if k % 2 == 0 else _pale
		## The earth behind the wall, to the next one; where the wall's end is down it runs out.
		_box(Vector3((end + 0.5 + 1.9) * 0.5, (h - 0.1 + _low) * 0.5, (z + behind) * 0.5 - 0.05), Vector3(1.9 - end - 0.5, h - 0.1 - _low, z - behind - 0.1), soil)
		if k == 0:
			_lump(Vector3(end + 0.45, h - 0.35, (z + behind) * 0.5), 0.55, soil.darkened(0.05), Vector3(1.0, 0.6, 1.0), 0.25)
		## The wall, its end broken down (the lowest burst through, in one).
		if k == 0 and variant == 0:
			_box(Vector3(0.3, (h + _low) * 0.5, z), Vector3(3.2, h - _low, 0.38), tone, Basis.IDENTITY, 0.012)
			_wall_run(-1.3, -1.6, h, h * 0.6, z, 0.19, tone, 1, 0.0)
			_wall_run(-2.55, end, h * 0.85, 0.35, z, 0.19, tone, 2, 0.0)
		else:
			_box(Vector3((end + 0.8 + 1.9) * 0.5, (h + _low) * 0.5, z), Vector3(1.9 - end - 0.8, h - _low, 0.38), tone, Basis.IDENTITY, 0.012)
			_wall_run(end + 0.8, end, h, h * 0.4, z, 0.19, tone, 2, 0.0)
		## What was planted in it, gone wild, and hanging over its wall.
		var x: float = end + 0.9
		while x < 1.0:
			var at := Vector3(x + _rng.randf_range(-0.2, 0.2), h - 0.1, (z + behind) * 0.5 + 0.05)
			if _rng.randf() < 0.45:
				_bush(at, _rng.randf_range(0.6, 0.85), green, 1)
			else:
				_fan(at, Vector3(0.0, 1.0, 0.3), 0.85, 5, green.lightened(0.05), 0.8, 0.25)
			x += _rng.randf_range(1.4, 1.9)
		var below: float = float(tops[k - 1]) if k > 0 else 0.0
		var from: float = -1.3 if k == 0 and variant == 0 else end + 1.0
		_curtain(Vector3(from, h + 0.04, z + 0.21), Vector3(0.8, h + 0.04, z + 0.21), (h - below) * 0.85, Vector3.BACK, green, 2)
	## The tree on the top terrace, and the high wall behind it.
	var tree := Vector3(-1.4, 3.4, -1.2)
	if variant == 2:
		## It fell forward over the terraces, its roots torn up out of its bed.
		_root([tree + Vector3(0.0, 0.2, 0.0), Vector3(-1.8, 2.75, 0.2), Vector3(-2.2, 1.7, 1.15), _ground(-2.5, 1.55, 0.3)], 0.26, 0.13, bark)
		_lump(tree + Vector3(0.15, 0.35, -0.1), 0.65, soil, Vector3(1.0, 0.85, 0.7), 0.3)
		_crown(_ground(-3.0, 1.3, 0.5), 0.85, green)
		_crown(_ground(-2.4, 0.8, 0.9), 0.6, green.darkened(0.05))
	else:
		_root([tree, tree + Vector3(0.1, 0.8, 0.05), tree + Vector3(-0.2, 1.6, 0.1)], 0.22, 0.14, bark)
		_root([tree + Vector3(-0.2, 1.45, 0.1), tree + Vector3(-1.0, 1.95, 0.5)], 0.12, 0.06, bark)
		_crown(tree + Vector3(-0.2, 1.9, 0.15), 0.95, green)
		_crown(tree + Vector3(-1.1, 2.1, 0.6), 0.7, green.darkened(0.04))
	var tops_back: Array = _wall_run(1.9, -2.7, 4.8, 4.2, -1.95, 0.25, _stone, 2)
	_vine(Vector3(-2.3, _top_at(tops_back, -2.3) - 0.05, -1.7), 1.1, Vector3.BACK, green)
	match variant:
		0:
			## The earth that ran out of the burst wall, and what grows in it.
			_lump(_ground(-2.1, 1.55, 0.05), 0.75, soil, Vector3(1.4, 0.45, 1.0), 0.25)
			_bush(_ground(-2.0, 1.5, 0.12), 0.8, green, 2)
			_rubble(Vector3(-2.0, 0.0, 1.5), Vector2(0.7, 0.15), 3, _stone, 0.4)
		1:
			_rubble(Vector3(-3.0, 0.0, 0.9), Vector2(0.8, 0.5), 5, _stone, 0.45)
			_bush(_ground(-3.5, 1.2), 0.85, green, 2)
	_heap(1.1, 1.2, 1.0)
	if wear >= 1:
		_fracture(Vector3(-3.7, 0.3, 0.7), 1.2 + 0.4 * float(wear), 4)
	if wear == 2:
		_fracture(Vector3(-0.6, 2.0, 0.25), 1.6, 5)

func _build_basin() -> void:
	## A basin under a garden's wall, dry long ago: a low rim of eight flats round its front, the
	## head over its spout set in the wall, earth and moss where the water stood and growth gone
	## wild in it, more hanging down the wall into it. A length of its rim is broken out and lies
	## on the floor, or the wall over it came down into it, or a tree grew up in it and split it.
	var green: Color = _leaf()
	var line: float = -0.95
	var face: float = line + 0.3
	var mid: float = -1.8
	var rim: float = 0.85
	var r: float = 1.6
	## The wall: toward the rock; over the basin, where the spout's head is; toward the room.
	var tops: Array = _wall_run(1.9, mid + 1.0, 4.4, 3.8, line, 0.3, _stone, 2)
	var over: float = 3.0
	if variant == 1:
		over = 1.9
		_wall_run(mid + 1.0, mid - 0.95, over, 1.5, line, 0.3, _stone, 2)
	else:
		_box(Vector3(mid, (over + _low) * 0.5, line), Vector3(1.95, over - _low, 0.6), _stone, Basis.IDENTITY, 0.012)
		_mat(mid - 0.97, mid + 0.97, over, line, 0.74, green)
	_wall_run(mid - 0.95, -3.9, 2.9, 0.8, line, 0.3, _stone, 2)
	## The spout's head: a pilaster each side on a sill over the rim, a pointed head over them,
	## the niche between in shade (not open: it is no door), and the spout, the moss that grew
	## where the water ran down from it.
	var gable := PackedVector2Array([Vector2(-0.95, 0.0), Vector2(0.95, 0.0), Vector2(0.95, 0.22), Vector2(0.0, 0.8), Vector2(-0.95, 0.22)])
	var sill: float = 1.15
	_box(Vector3(mid, sill - 0.08, face + 0.12), Vector3(1.75, 0.16, 0.26), _pale)
	for side in [-1.0, 1.0]:
		var high: float = 2.65 if variant != 1 or float(side) > 0.0 else 1.5
		_box(Vector3(mid + 0.72 * float(side), (high + sill) * 0.5, face + 0.1), Vector3(0.28, high - sill, 0.2), _pale)
	_box(Vector3(mid, (minf(2.6, over - 0.1) + sill) * 0.5, face + 0.01), Vector3(1.16, minf(2.6, over - 0.1) - sill, 0.04), _shade.darkened(0.3))
	if variant != 1:
		_extrude(Transform3D(Basis.IDENTITY, Vector3(mid, 2.65, face + 0.12)), gable, 0.14, _pale)
		_tuft(Vector3(mid + 0.2, 3.42, face + 0.1), 0.3, green)
		_box(Vector3(mid, 1.75, face + 0.22), Vector3(0.3, 0.26, 0.44), _pale)
		_box(Vector3(mid, 1.7, face + 0.45), Vector3(0.14, 0.09, 0.03), _dark)
		_strand([Vector3(mid, 1.62, face + 0.44), Vector3(mid + 0.03, 1.3, face + 0.42), Vector3(mid - 0.02, sill + 0.02, face + 0.3), Vector3(mid + 0.02, sill - 0.2, face + 0.27), Vector3(mid, rim - 0.05, face + 0.27)], Vector3.BACK, green.lightened(0.05), 0.3)
	else:
		## The head lies in the basin, and the stones that came down with it.
		_extrude(Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, -1.1), Vector3(mid - 0.2, 0.55, face + 0.75)), gable, 0.14, _pale)
		for i in range(3):
			_box(Vector3(mid + _rng.randf_range(-0.8, 0.8), 0.55, face + _rng.randf_range(0.3, 1.0)), Vector3(0.6, 0.4, 0.45), _stone, Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.4, 0.4)), 0.03)
	## The basin: its rim (the lengths behind are in the wall), and the earth in it.
	var flat := Basis(Vector3.RIGHT, - PI * 0.5)
	var gap: int = [5, -1, 4][variant]
	var skip: Array = [0, 1, 2] if gap < 0 else [0, 1, 2, gap]
	_ring(Vector3(mid, (rim + _low) * 0.5, face), flat, 8, r, r - 0.26, (rim - _low) * 0.5, _pale, skip, _stone)
	_prism(Vector3(mid, _low, face), 8, r - 0.24, r - 0.24, 0.42 - _low, _soil(), Basis.IDENTITY, PI / 8.0, true, false, green.darkened(0.12))
	if gap >= 0:
		## The length of rim that was broken out, on the floor before the gap, and the earth that
		## ran out after it.
		var m: float = TAU * (float(gap) + 0.5) / 8.0 + PI / 8.0
		var out := Vector3(cos(m), 0.0, - sin(m))
		var at: Vector3 = Vector3(mid, 0.0, face) + out * (r + 0.35)
		_box(_ground(at.x, at.z, 0.2), Vector3(1.0, 0.45, 0.26), _pale, Basis(Vector3.UP, atan2(out.x, out.z) + PI * 0.5 + _rng.randf_range(-0.4, 0.4)) * Basis(Vector3.BACK, _rng.randf_range(-0.3, 0.3)), 0.03)
		_lump(Vector3(mid, 0.15, face) + out * (r - 0.1), 0.55, _soil(), Vector3(1.2, 0.45, 1.0), 0.25)
		_rubble(Vector3(at.x, 0.0, at.z), Vector2(0.5, 0.2), 2, _pale, 0.32)
	if variant == 2:
		## A tree came up in it and split it.
		var bark: Color = _bark()
		var foot := Vector3(mid - 0.3, 0.4, face + 0.5)
		_root([foot, foot + Vector3(-0.3, 1.5, 0.2), foot + Vector3(-0.9, 3.0, 0.15)], 0.3, 0.16, bark)
		_root([foot + Vector3(-0.85, 2.8, 0.15), foot + Vector3(-1.7, 3.5, 0.35)], 0.14, 0.06, bark)
		_crown(foot + Vector3(-0.9, 3.4, 0.1), 0.95, green)
		_crown(foot + Vector3(-1.8, 3.6, 0.45), 0.7, green)
		_crown(foot + Vector3(0.1, 3.75, -0.2), 0.7, green.darkened(0.05))
		_root([foot + Vector3(0.0, 0.1, 0.0), foot + Vector3(-0.6, 0.35, 0.45), foot + Vector3(-1.1, 0.25, 0.95), _ground(mid - 1.8, face + 1.6)], 0.2, 0.06, bark)
		_root([foot + Vector3(0.2, 0.1, 0.1), foot + Vector3(0.9, 0.55, 0.9), _ground(mid + 1.2, face + 1.8)], 0.16, 0.05, bark)
	else:
		_bush(Vector3(mid + 0.4, 0.42, face + 0.65), 0.85, green, 2)
		_fan(Vector3(mid - 0.6, 0.42, face + 0.5), Vector3(0.15, 1.0, 0.2), 1.2, 6, green.lightened(0.08), 0.45, 0.12, 0.09)
	## Growth down the wall.
	_vine(Vector3(mid + 0.5, over, face), 1.6, Vector3.BACK, green, 0.26)
	_vine(Vector3(mid - 0.45, over, face), 1.1, Vector3.BACK, green.darkened(0.05), 0.22)
	_vine(Vector3(-0.3, _top_at(tops, -0.3), face), 2.2, Vector3.BACK, green, 0.28)
	_bush(_ground(-3.7, 0.0), 0.85, green, 2)
	_wing(2.0, 4.0, 0.6, _stone, line)
	_heap(1.0, 0.3, 1.0)
	if wear >= 1:
		_fracture(Vector3(-3.9, 0.3, 0.3), 1.2 + 0.4 * float(wear), 4)
	if wear == 2:
		_fracture(Vector3(mid + 0.2, 0.5, face + 0.4), 1.7, 5)

func _build_garden_wall() -> void:
	## A garden's wall coming out of the rock, and the tree that grew through it: the wall pushed
	## apart where the trunk came up, roots over its top and down its face, the crown over it, a
	## low planter at its foot broken down. The tree split the wall in its middle, or grew at its
	## end and leans out over the floor with the end thrown down, or came over the top from
	## behind and bowed the wall under it.
	var green: Color = _leaf()
	var bark: Color = _bark()
	var high: float = 2.8
	var t: float = [-1.7, -3.3, -1.1][variant]
	match variant:
		0:
			_wall_run(1.9, t + 0.75, high + 0.5, high, 0.0, 0.28, _stone, 2)
			_stump(Vector3(t, (0.7 + _low) * 0.5, 0.15), Vector3(1.3, 0.7 - _low, 0.56), _stone, 0.4)
			## The length toward the room, pushed over by the trunk.
			var keep: Transform3D = _askew(Transform3D(Basis(Vector3.BACK, 0.09) * Basis(Vector3.RIGHT, 0.05), Vector3(t - 0.75, 0.0, 0.0)))
			_wall_run(0.0, -3.9 - (t - 0.75), high, 0.9, 0.0, 0.28, _stone, 2)
			_at = keep
		1:
			_wall_run(1.9, -2.5, high + 0.5, high - 0.3, 0.0, 0.28, _stone, 3)
			_stump(Vector3(-2.75, (1.1 + _low) * 0.5, 0.0), Vector3(0.6, 1.1 - _low, 0.56), _stone, 0.35)
			_rubble(Vector3(-3.3, 0.0, 0.8), Vector2(0.7, 0.5), 6, _stone, 0.45)
		2:
			_wall_run(1.9, t - 0.6, high + 0.5, high, 0.0, 0.28, _stone, 2)
			_wall_run(t - 0.6, -3.9, high, 0.9, 0.0, 0.28, _stone, 2)
			_crack(Vector3(t + 0.1, high - 0.15, 0.3), Vector3(t - 0.2, 0.6, 0.3), 0.06, Vector3(0, 0, 1))
	## Its piers.
	for x in ([1.0] if variant == 0 else [1.0, -0.4]):
		_box(Vector3(float(x), (high + 0.5 + _low) * 0.5, 0.0), Vector3(0.7, high + 0.5 - _low, 0.72), _pale, Basis.IDENTITY, 0.012)
		_box(Vector3(float(x), high + 0.58, 0.0), Vector3(0.86, 0.16, 0.86), _stone)
		_tuft(Vector3(float(x), high + 0.7, 0.0), 0.36, green)
	## The tree: its trunk, its limbs and their crowns.
	var trunk: Array = [
		[Vector3(t, _low, -0.35), Vector3(t + 0.1, 1.4, -0.25), Vector3(t - 0.1, 2.9, -0.1)],
		[Vector3(t, _low, -0.3), Vector3(t - 0.25, 1.4, 0.0), Vector3(t - 0.65, 2.9, 0.25)],
		[Vector3(t, _low, -1.0), Vector3(t - 0.05, 2.4, -0.95), Vector3(t - 0.2, 3.3, -0.3), Vector3(t - 0.4, 3.5, 0.25)],
	][variant]
	var fork: Vector3 = trunk[trunk.size() - 1]
	_root(trunk, 0.55, 0.4, bark, 7)
	var crowns: Array = [
		[Vector3(-1.5, 1.4, 0.5), Vector3(0.8, 1.8, -0.4), Vector3(-0.3, 1.1, 1.0)],
		[Vector3(0.3, 1.3, 0.4), Vector3(1.0, 1.6, -0.4), Vector3(-0.3, 0.8, 1.0)],
		[Vector3(-1.2, 0.9, 0.5), Vector3(0.9, 1.1, -0.2), Vector3(-0.2, 0.5, 1.0)],
	][variant]
	for c in crowns:
		var at: Vector3 = fork + (c as Vector3)
		_root([fork, fork.lerp(at, 0.5) + Vector3(0.0, 0.25, 0.0), at], 0.3, 0.1, bark)
		_crown(at, 0.95, green)
	## Its roots, over the stones and down to the floor.
	var roots: Array = [
		[[Vector3(t + 0.2, 2.3, -0.25), Vector3(t + 0.9, 3.0, 0.0), Vector3(t + 1.25, 2.0, 0.4), _ground(t + 1.45, 0.95)],
			[Vector3(t - 0.3, 0.5, 0.0), Vector3(t - 0.9, 0.35, 0.65), _ground(t - 1.3, 1.2)],
			[Vector3(t + 0.25, 0.5, 0.05), Vector3(t + 0.4, 0.2, 0.7), _ground(t + 0.3, 1.25)]],
		[[Vector3(t + 0.2, 0.6, -0.1), Vector3(t + 0.6, 1.25, 0.1), Vector3(t + 0.9, 0.7, 0.45), _ground(t + 1.1, 0.9)],
			[Vector3(t - 0.2, 0.4, 0.0), Vector3(t - 0.7, 0.2, 0.6), _ground(t - 1.0, 1.0)]],
		[[Vector3(t, 2.6, -0.75), Vector3(t - 0.3, 3.0, -0.05), Vector3(t - 0.45, 2.0, 0.38), _ground(t - 0.6, 0.95)],
			[Vector3(t + 0.2, 2.6, -0.75), Vector3(t + 0.55, 3.0, 0.0), Vector3(t + 0.75, 1.5, 0.38), _ground(t + 0.85, 0.95)]],
	][variant]
	for root in roots:
		_root(root, 0.22, 0.07, bark)
	## A low planter at the wall's foot, and growth down the wall.
	var bed: Array = [[-3.7, -2.6], [-1.9, -0.8], [-3.4, -2.2]][variant]
	_planter(float(bed[0]), float(bed[1]), 0.6)
	for x in [[-0.5, -3.0], [0.3, -1.6], [0.3, -2.8]][variant]:
		_vine(Vector3(float(x), high - 0.1, 0.28), high * _rng.randf_range(0.4, 0.75), Vector3.BACK, green, 0.24)
	_bush(_ground(t - 0.9, 0.9), 0.8, green, 2)
	_wing(2.0, high + 0.4, 0.56, _stone)
	_heap(1.1, 0.7, 1.0)
	_rubble(Vector3(t, 0.0, 1.1), Vector2(1.0, 0.3), 2 + 2 * wear, _stone, 0.4)
	if wear >= 1:
		_fracture(Vector3(-3.9, 0.3, 0.5), 1.2 + 0.4 * float(wear), 4)
	if wear == 2:
		_fracture(Vector3(t + 0.3, 0.6, 0.5), 1.7, 5)

func _build_gate() -> void:
	## A gate of the gardens in a length of their wall, grown over: a pier each side and an arch
	## cut in flats over the way through, growth hanging off the arch in a curtain, the gate's
	## iron leaf fallen, the wall running into the rock on one side and broken down on the other.
	## The arch stands, or its half toward the room has fallen, or it is down and its stones lie
	## before the gate.
	var green: Color = _leaf()
	var line: float = -0.3
	var left: float = -2.95
	var right: float = -1.25
	var mid: float = (left + right) * 0.5
	var span: float = (right - left) * 0.5
	var spring: float = 2.4
	var over: float = 1.0
	var half: float = 0.42
	var outer: float = span + 0.85
	var crown: float = spring + span + 0.5 + over
	## How high each pier stands (the room's, the rock's).
	var stands: Array = [[spring, spring], [1.7, spring], [2.1, 1.6]][variant]
	_pier(left - 0.42, _low, float(stands[0]), spring, Vector2(0.84, 0.96), _pale, line)
	_pier(right + 0.42, _low, float(stands[1]), spring, Vector2(0.84, 0.96), _pale, line)
	var tops: Array = _wall_run(1.9, right + 0.84, 3.8, 3.3, line, 0.3, _stone, 2)
	_wall_run(left - 0.84, -3.95, 2.5, 0.6, line, 0.3, _stone, 2)
	if variant < 2:
		var arc: float = PI if variant == 0 else PI * 0.56
		_arch(Transform3D(Basis.IDENTITY, Vector3(mid, spring, line)), span, 0.5, over, outer, half, variant, _stone)
		_arch_ring(Transform3D(Basis.IDENTITY, Vector3(mid, spring, line + half + 0.02)), span, 0.42, arc, _pale)
		_mat(mid + (- outer if variant == 0 else 0.3), mid + outer, crown, line, half * 2.0 + 0.16, green, 2)
		## The curtain off it.
		for i in range(7):
			var a: float = arc * (float(i) + _rng.randf_range(0.25, 0.75)) / 7.0
			var at := Vector3(mid + cos(a) * span, spring + sin(a) * span, line + half - 0.05)
			_vine(at, (at.y - 0.3) * _rng.randf_range(0.3, 0.75), Vector3.BACK, green, _rng.randf_range(0.18, 0.28))
		for i in range(3):
			var x: float = mid + (_rng.randf_range(- outer + 0.2, outer - 0.2) if variant == 0 else _rng.randf_range(0.4, outer - 0.2))
			_vine(Vector3(x, crown, line + half), _rng.randf_range(0.8, 1.6), Vector3.BACK, green, 0.26)
		if variant == 1:
			## The half that fell, before the gate.
			_box(_ground(mid - 1.0, 0.8, 0.3), Vector3(1.1, 0.6, 0.8), _stone, Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.3), 0.04)
			_box(_ground(mid - 0.1, 1.1, 0.25), Vector3(0.8, 0.5, 0.7), _pale, Basis(Vector3.UP, -0.3) * Basis(Vector3.RIGHT, 0.35), 0.04)
	else:
		## The arch is down: its stones before the gate, grown over.
		for i in range(3):
			var x: float = mid + _rng.randf_range(-1.2, 1.0)
			var z: float = _rng.randf_range(0.5, 1.2)
			_box(_ground(x, z, 0.3), Vector3(_rng.randf_range(0.8, 1.2), 0.6, 0.7), _stone, Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.BACK, _rng.randf_range(-0.3, 0.3)), 0.04)
		_tuft(_ground(mid - 0.3, 0.9, 0.6), 0.45, green)
	## Moss on the piers' heads, and growth down them.
	for i in range(2):
		var x: float = left - 0.42 if i == 0 else right + 0.42
		var h: float = minf(float(stands[i]), spring)
		if variant == 2 or (variant == 1 and i == 0):
			_tuft(Vector3(x, h + 0.04, line), 0.42, green)
			_vine(Vector3(x - 0.1, h - 0.05, line + 0.49), h * 0.6, Vector3.BACK, green, 0.24)
	## The gate's iron leaf, flat in the growth before the way through where it fell (gone, where
	## the arch's half came down).
	if variant != 1:
		_grille(Transform3D(Basis(Vector3.UP, 0.15 if variant == 0 else -0.25) * Basis(Vector3.RIGHT, PI * 0.5 - 0.1), _ground(mid - 0.75, line + 0.3, 0.05)), 1.5, 1.45)
		_fan(_ground(mid + 0.3, line + 1.1), Vector3(0.2, 1.0, 0.3), 0.8, 4, green, 0.9, 0.3)
	## Growth at the gate's feet, in the way through, and down the wall.
	_bush(_ground(right + 0.6, line + 0.8), 0.85, green)
	_fan(_ground(mid, line + 0.2), Vector3(0.0, 1.0, 0.3), 0.9, 5, green, 0.9, 0.25)
	_bush(_ground(-3.9, 0.6), 0.9, green, 2)
	_vine(Vector3(0.2, _top_at(tops, 0.2), line + 0.3), 2.0, Vector3.BACK, green, 0.26)
	_wing(2.0, 3.6, 0.6, _stone, line)
	_heap(1.0, 0.6, 1.0)
	_rubble(Vector3(-3.4, 0.0, 0.9), Vector2(0.6, 0.4), 2 + 2 * wear, _stone, 0.4)
	if wear >= 1:
		_fracture(Vector3(-3.9, 0.3, 0.3), 1.2 + 0.4 * float(wear), 4)
	if wear == 2:
		_fracture(Vector3(mid, _drop(mid, line + 0.3) + 0.2, line + 0.3), 1.8, 6)

func _build_strangled() -> void:
	## A high wall of the gardens coming out of the rock, below the first Warden, and the roots
	## that have it: roots out of the rock over its top and down its face, splitting it and
	## gripping it to the floor, the Fracture grown where they went into the stone. A window in it
	## stands empty under them, or its end toward the room has been levered off and lies in the
	## roots, or its top has come down before it and the roots hold the stones.
	var green: Color = _leaf()
	var bark: Color = _bark().darkened(0.3)
	var line: float = 0.0
	var face: float = line + 0.36
	var high: float = [5.0, 5.0, 3.6][variant]
	var s: float = high / 5.0
	var end: float = -2.6 if variant == 1 else -3.7
	## The wall, a window's opening in it from its sill up (its head is gone).
	var profile := PackedVector2Array([Vector2(1.9, _low - 0.2), Vector2(1.9, high), Vector2(0.8, high - 0.1), Vector2(0.7, high - 0.35),
		Vector2(-0.4, high - 0.3), Vector2(-0.5, high - 0.6), Vector2(-1.55, high - 0.65), Vector2(-1.55, 1.4), Vector2(-2.55, 1.4)])
	if variant == 1:
		profile.append(Vector2(end, 1.25))
	else:
		profile.append_array(PackedVector2Array([Vector2(-2.55, high - 1.2), Vector2(-3.0, high - 1.3), Vector2(-3.1, high - 1.9), Vector2(end, high - 2.0)]))
	profile.append(Vector2(end, _low - 0.2))
	_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, line)), profile, 0.36, _stone)
	## Moss over its tops.
	_mat(0.8, 1.9, high, line, 0.86, green)
	_mat(-0.4, 0.7, high - 0.3, line, 0.86, green)
	_mat(-1.55, -0.5, high - 0.65, line, 0.86, green)
	_mat(-2.55, -1.55, 1.4, line, 0.86, green, 0)
	if variant != 1:
		_mat(-3.0, -2.55, high - 1.2, line, 0.86, green)
	## The roots, out of the rock over the wall's top and down its face to the floor.
	var roots: Array = [
		[Vector3(1.0, high + 0.4, -0.3), Vector3(-0.2, high + 0.15, 0.25), Vector3(-0.65, high - 1.2 * s, face + 0.18), Vector3(-0.9, 2.6 * s, face + 0.22), Vector3(-0.7, 1.0 * s, face + 0.25), _ground(-0.3, 1.2)],
		[Vector3(1.3, high + 0.2, 0.2), Vector3(0.6, high - 0.5, face + 0.15), Vector3(0.3, 2.4 * s, face + 0.2), _ground(0.6, 1.0)],
		[Vector3(-0.2, high + 0.15, 0.25), Vector3(-1.3, high - 0.75, face + 0.1), Vector3(-1.6, 2.6 * s, face + 0.12), Vector3(-1.9, 1.5, face - 0.05), Vector3(-2.3, 1.45, face + 0.25), _ground(-2.8, 1.3)],
		[Vector3(1.9, 3.3 * s, face - 0.1), Vector3(0.9, 3.0 * s, face + 0.28), Vector3(-0.2, 3.35 * s, face + 0.32), Vector3(-1.2, 3.0 * s, face + 0.22), Vector3(-1.5, 2.2 * s, face + 0.15)],
	]
	var thick: Array = [[0.55, 0.16], [0.42, 0.12], [0.34, 0.09], [0.3, 0.08]]
	for i in range(roots.size()):
		_root(roots[i], float(thick[i][0]), float(thick[i][1]), bark)
	## Rootlets into its joints, and the cracks they opened.
	_limb(Vector3(-0.8, 3.4 * s, face + 0.2), Vector3(-1.2, 2.7 * s, face + 0.02), 0.09, 0.02, bark, 4)
	_limb(Vector3(0.45, 3.2 * s, face + 0.15), Vector3(0.0, 2.6 * s, face + 0.02), 0.08, 0.02, bark, 4)
	_crack(Vector3(-0.6, high - 0.8, face + 0.01), Vector3(-0.25, 1.1, face + 0.01), 0.07, Vector3(0, 0, 1))
	_crack(Vector3(0.5, high - 1.0, face + 0.01), Vector3(0.15, 1.5, face + 0.01), 0.06, Vector3(0, 0, 1))
	match variant:
		1:
			## The end it levered off, lying in the roots before it.
			_box(_ground(-3.4, 0.7, 0.55), Vector3(1.0, 2.6, 0.72), _stone, Basis(Vector3.UP, 0.35) * Basis(Vector3.BACK, 1.15), 0.03)
			_root([Vector3(-1.6, high - 0.7, face), Vector3(-2.7, 2.6, face + 0.3), Vector3(-3.3, 1.5, 0.95), _ground(-3.9, 1.2)], 0.22, 0.07, bark)
			_rubble(Vector3(-3.0, 0.0, 1.1), Vector2(0.8, 0.3), 3, _stone, 0.42)
		2:
			## Its top, come down before it in blocks, and the roots over them.
			_box(_ground(-0.9, 1.2, 0.42), Vector3(1.4, 0.85, 0.72), _stone, Basis(Vector3.UP, 0.2) * Basis(Vector3.BACK, 0.12), 0.03)
			_box(_ground(-2.6, 1.05, 0.38), Vector3(1.2, 0.75, 0.72), _stone, Basis(Vector3.UP, -0.4) * Basis(Vector3.RIGHT, 0.2), 0.03)
			_root([Vector3(-0.9, 1.6, 0.5), Vector3(-1.6, 1.3, 1.1), _ground(-2.2, 1.5)], 0.18, 0.06, bark)
			_rubble(Vector3(-1.8, 0.0, 1.3), Vector2(1.4, 0.2), 4, _stone, 0.42)
	## What still grows on it.
	_vine(Vector3(-3.2, high - 1.95, face) if variant != 1 else Vector3(-2.5, 1.4, face), 1.2, Vector3.BACK, green, 0.24)
	_vine(Vector3(1.2, high - 0.1, face), high * 0.5, Vector3.BACK, green, 0.28)
	_bush(_ground(0.0, 0.9), 0.75, green, 1)
	_wing(2.0, 4.6, 0.7, _stone, line)
	_heap(1.1, 0.8, 1.1)
	## The Fracture, grown where the roots went in.
	_fracture(Vector3(-0.75, 2.0 * s, face + 0.2), 1.3 + 0.3 * float(wear), 5)
	_fracture(Vector3(-2.0, 1.45, face - 0.1), 1.1, 4)
	if wear == 2:
		_fracture(Vector3(0.4, 1.0 * s, face + 0.25), 1.8, 6)
		_fracture(_ground(-3.7, 0.9, 0.2), 1.4, 4)

func _build_deadfall() -> void:
	## A great tree of the gardens, dead, below the first Warden: it came down out of the rock
	## with its roots torn up and the earth still in them, and lies broken over the garden wall
	## it crushed, its limbs snapped and bare, and the Fracture has come up through it where it
	## split. It broke in two, or lies whole with its crown end up on the wall, or broke and its
	## upper length swung back.
	var dead: Color = _bark().lerp(_rough, 0.45)
	var soil: Color = _soil()
	## The root plate, on its edge where the tree came out of the rock, facing the room.
	var plate := Vector3(0.4, [1.7, 1.25, 1.5][variant], 0.1)
	var stand: Basis = Basis(Vector3.BACK, PI * 0.5) if variant != 2 else Basis(Vector3.UP, 0.35) * Basis(Vector3.BACK, PI * 0.5 - 0.3)
	_prism(plate + Vector3(0.35, 0.0, 0.0), 7, 1.75, 1.45, 0.75, soil, stand, 0.2, true, true, soil.darkened(0.12))
	for i in range(8):
		var a: float = TAU * float(i) / 8.0 + _rng.randf_range(-0.2, 0.2)
		var from: Vector3 = plate + Vector3(-0.3, sin(a) * 1.4, cos(a) * 1.4)
		if from.y < 0.1:
			continue
		var to: Vector3 = from + Vector3(_rng.randf_range(-0.9, -0.2), sin(a) * _rng.randf_range(0.5, 1.0), cos(a) * _rng.randf_range(0.4, 0.8))
		_root([from, from.lerp(to, 0.5) + Vector3(0.0, -0.1, 0.0), to], 0.16, 0.03, dead.darkened(0.1), 4)
	## Earth and stones still in it.
	_lump(plate + Vector3(-0.4, 0.4, 0.5), 0.6, soil.lightened(0.06), Vector3(0.6, 1.0, 1.0), 0.3)
	_lump(plate + Vector3(-0.35, -0.5, -0.6), 0.5, _rough, Vector3(0.7, 1.0, 1.0), 0.3)
	## The trunk, and its limbs snapped and bare.
	var base: Vector3 = plate + Vector3(-0.5, -0.25, 0.0)
	match variant:
		0:
			var brk := Vector3(-2.0, 1.0, 0.35)
			_root([base, brk], 0.62, 0.5, dead, 7)
			_root([Vector3(-2.3, 0.72, 0.55), _ground(-4.3, 1.1, 0.35)], 0.46, 0.3, dead, 7)
			_root([Vector3(-1.0, 1.4, 0.2), Vector3(-1.3, 2.4, -0.1), Vector3(-1.5, 3.1, -0.3)], 0.22, 0.11, dead)
			_root([Vector3(-3.3, 0.7, 0.8), Vector3(-3.2, 1.7, 1.2), Vector3(-2.9, 2.4, 1.3)], 0.18, 0.08, dead)
			_root([Vector3(-3.8, 0.55, 0.95), Vector3(-4.4, 1.2, 0.5)], 0.15, 0.06, dead)
			_fracture(Vector3(-2.15, 0.9, 0.45), 1.6 + 0.3 * float(wear), 6)
		1:
			var tip := Vector3(-4.1, 1.5, 0.9)
			_root([base, Vector3(-1.8, 1.0, 0.4), tip], 0.62, 0.34, dead, 7)
			_stump(Vector3(-3.6, (0.95 + _low) * 0.5, 0.8), Vector3(0.6, 0.95 - _low, 1.5), _stone, 0.3)
			_root([Vector3(-2.6, 1.15, 0.6), Vector3(-2.4, 2.4, 0.1), Vector3(-2.5, 3.0, -0.2)], 0.22, 0.1, dead)
			_root([Vector3(-3.6, 1.4, 0.8), Vector3(-4.2, 2.6, 0.6), Vector3(-4.4, 3.1, 0.3)], 0.18, 0.07, dead)
			_fracture(Vector3(-1.9, 1.2, 0.5), 1.4 + 0.3 * float(wear), 5)
		2:
			var brk := Vector3(-1.8, 1.0, 0.3)
			_root([base, brk], 0.62, 0.5, dead, 7)
			_root([Vector3(-2.1, 0.7, 0.1), _ground(-3.8, -0.9, 0.35)], 0.46, 0.3, dead, 7)
			_root([Vector3(-0.9, 1.45, 0.2), Vector3(-1.0, 2.5, 0.6), Vector3(-1.3, 3.0, 0.8)], 0.22, 0.1, dead)
			_root([Vector3(-3.0, 0.65, -0.5), Vector3(-3.2, 1.8, -0.2)], 0.18, 0.07, dead)
			_fracture(Vector3(-1.95, 0.9, 0.3), 1.6 + 0.3 * float(wear), 6)
	## Splinters where it broke off from its stump, the wall it crushed, moss on it.
	for i in range(3):
		var lean := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(0.3, 0.9))
		_spike(_ground(-1.6 + _rng.randf_range(-0.4, 0.4), -0.4 + _rng.randf_range(-0.3, 0.3)), 0.09, _rng.randf_range(0.5, 0.9), dead.lightened(0.1), lean)
	_stump(Vector3(-1.5, 0.3, -0.95), Vector3(0.5, 1.0, 0.9), _stone, 0.45)
	_stump(Vector3(-1.6, 0.25, 1.3), Vector3(0.5, 0.8, 0.5), _stone, 0.5)
	_rubble(Vector3(-1.6, 0.0, 0.3), Vector2(0.6, 1.0), 3 + wear, _stone, 0.42)
	_tuft(Vector3(-1.0, [1.62, 1.55, 1.6][variant], 0.25), 0.38, _leaf())
	_tuft(plate + Vector3(-0.3, 1.3, -0.2), 0.42, _leaf())
	_wing(1.2, 2.4, 0.6, _stone, -1.1)
	_heap(1.2, 0.5, 1.2)
	_fracture(plate + Vector3(-0.4, 0.2, 0.3), 1.0 + 0.3 * float(wear), 4)
	if wear == 2:
		_fracture(_ground(-3.6, 0.5, 0.2), 1.5, 5)

func _build_great_tree() -> void:
	## The great tree of the gardens, the Warden's hall's alone: it burst the raised bed it was
	## planted in and the terrace wall behind it, its roots run over the stones to the floor, its
	## crown fills the vault, and fruit still hangs in it, lit as the hall's crystals are. A limb
	## of it has come down before it, or it leans out of the side of the bed it broke, or its
	## crown is thinned and its fruit lies under it.
	var green: Color = _leaf()
	var bark: Color = _bark()
	var axis: float = -1.9
	var bed: float = -0.2
	var r: float = 1.75
	var rim: float = 0.8
	## The terrace wall behind it, broken where it pushed out of it, and on into the rock.
	_wall_run(1.9, axis + 1.0, 4.4, 4.0, -1.55, 0.3, _stone, 2)
	_wall_run(axis - 1.1, -4.0, 3.0, 1.0, -1.55, 0.3, _stone, 2)
	_wing(2.0, 4.0, 0.7, _stone, -1.55)
	## The raised bed round its foot, burst where its roots came over.
	var skip: Array = [[5, 7], [3, 4], [6, 2]][variant]
	_ring(Vector3(axis, (rim + _low) * 0.5, bed), Basis(Vector3.RIGHT, - PI * 0.5), 8, r, r - 0.28, (rim - _low) * 0.5, _pale, skip, _stone)
	_prism(Vector3(axis, _low, bed), 8, r - 0.26, r - 0.26, rim - 0.1 - _low, _soil(), Basis.IDENTITY, PI / 8.0, true, false, green.darkened(0.15))
	for i in skip:
		var m: float = TAU * (float(i) + 0.5) / 8.0 + PI / 8.0
		var at: Vector3 = Vector3(axis, 0.0, bed) + Vector3(cos(m), 0.0, - sin(m)) * (r + 0.3)
		_box(_ground(at.x, at.z, 0.2), Vector3(1.1, 0.5, 0.3), _pale, Basis(Vector3.UP, m + _rng.randf_range(-0.4, 0.4)) * Basis(Vector3.BACK, _rng.randf_range(-0.35, 0.35)), 0.03)
	## The trunk, its limbs and their crowns.
	var lean: Vector3 = [Vector3(0.0, 1.0, 0.0), Vector3(-0.3, 1.0, 0.12), Vector3(0.05, 1.0, -0.05)][variant]
	var fork: Vector3 = Vector3(axis, 0.7, bed) + lean.normalized() * 2.0
	_root([Vector3(axis, _low, bed), Vector3(axis, 0.8, bed) + lean.normalized() * 0.2, fork], 0.95, 0.72, bark, 8)
	var limbs: Array = [Vector3(-1.7, 1.6, 0.5), Vector3(-0.7, 2.1, -0.6), Vector3(0.9, 1.5, 0.4), Vector3(1.6, 0.9, -0.3), Vector3(-1.0, 1.0, 1.3)]
	if variant == 2:
		limbs = limbs.slice(0, 3)
	for i in range(limbs.size()):
		if variant == 0 and i == 4:
			continue
		var at: Vector3 = fork + (limbs[i] as Vector3)
		_root([fork + Vector3(0.0, -0.2, 0.0), fork.lerp(at, 0.5) + Vector3(0.0, 0.35, 0.0), at], 0.42, 0.16, bark, 6)
		_crown(at, 1.3, green)
		if i == 0:
			_crown(at + Vector3(_rng.randf_range(-0.9, 0.9), -0.45, _rng.randf_range(-0.2, 0.6)), 0.85, green.darkened(0.05))
	## Its roots, over the bed's rim and down to the floor.
	for i in range(4):
		var a: float = float([-0.2, 0.75, 1.75, 2.7][i]) + _rng.randf_range(-0.15, 0.15)
		var out := Vector3(cos(a), 0.0, sin(a))
		var p0: Vector3 = Vector3(axis, 0.9, bed) + out * 0.7
		var p1: Vector3 = Vector3(axis, rim + 0.15, bed) + out * (r - 0.1)
		var p2: Vector3 = Vector3(axis, 0.0, bed) + out * (r + 0.45)
		_root([p0, p1, _ground(p2.x, p2.z, 0.05)], 0.34, 0.1, bark)
	match variant:
		0:
			## A limb that came down, its crown on the floor before the bed.
			_root([fork + Vector3(-0.6, 0.3, 0.5), fork + Vector3(-0.9, 0.6, 0.8)], 0.3, 0.26, bark)
			_root([_ground(axis - 1.2, 1.5, 0.3), _ground(axis - 2.4, 1.45, 0.3)], 0.32, 0.2, bark)
			_crown(_ground(axis - 2.5, 1.3, 0.45), 0.9, green)
		2:
			## A limb dead and bare.
			_root([fork + Vector3(0.3, 0.2, 0.3), fork + Vector3(1.1, 1.2, 0.9), fork + Vector3(1.3, 1.9, 1.1)], 0.24, 0.08, bark.lerp(_rough, 0.4))
	## Fruit, still on it, or fallen under it.
	_glowing()
	for i in range(10):
		var c: Vector3 = fork + (limbs[i % limbs.size()] as Vector3)
		if variant == 2 and i % 2 == 1:
			var x: float = axis + _rng.randf_range(-2.0, 1.0)
			var z: float = _rng.randf_range(0.9, 1.5)
			_pear(_ground(x, z, 0.14), 0.22)
		else:
			_pear(c + Vector3(_rng.randf_range(-1.1, 1.1), - _rng.randf_range(0.8, 1.3), _rng.randf_range(0.0, 1.0)), 0.22)
	_tool = _solid
	_bush(_ground(axis - 2.3, 0.4), 0.9, green, 2)
	_heap(1.0, 0.6, 1.1)
	_rubble(Vector3(axis - 1.0, 0.0, 1.3), Vector2(1.4, 0.25), 2 + 2 * wear, _stone, 0.4)
	if wear >= 1:
		_fracture(Vector3(axis - 1.4, 0.6, 1.0), 1.3 + 0.3 * float(wear), 5)
	if wear == 2:
		_fracture(fork + Vector3(0.2, 0.1, 0.3), 1.6, 5)
