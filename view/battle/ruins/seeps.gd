extends "res://view/battle/ruins.gd"
## The Seeps: the waterworks. Its set pieces, cut with the kit ruins.gd holds (which also finds each
## its place). A piece is cut in its own space: x along it with +x toward the vault's wall and
## -x toward the middle of the room, y up from its base, z toward the party.
##
## Round 2 (December 16, 2026; the owner's marks are in build/ruins/ROUND2.md): nothing is whole,
## nothing stands alone, and the water still runs. Every wall piece is a length of the works
## coming out of the vault's wall and broken off toward the room: it is stood with its +x end
## sunk in the rock, so what is worth seeing is cut from its open end to a little past its
## middle (x from -3.4 to about 1). Water runs out of each (`_ribbon`) and lands in a basin of
## still water (`_pool`); both are one mesh a piece, hung by this file's own `_hang_flow`, so a
## piece is two meshes and four of them fit a Warden's hall.

const SET: Dictionary = {
	"lock": {"half": Vector2(3.8, 1.5), "tall": 5.8, "big": 1.35, "bury": 0.6, "shadow": true, "where": "wall", "only": "warden"},
	"aqueduct": {"half": Vector2(3.4, 1.3), "tall": 5.0, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall"},
	"pipes": {"half": Vector2(3.4, 1.6), "tall": 4.6, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall"},
	"bath": {"half": Vector2(3.4, 1.8), "tall": 4.6, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall"},
	"moorings": {"half": Vector2(3.4, 1.9), "tall": 4.6, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall"},
	"sluice": {"half": Vector2(3.4, 1.6), "tall": 4.9, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall"},
	"outfall": {"half": Vector2(3.4, 1.8), "tall": 4.6, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall"},
	"conduit": {"half": Vector2(2.0, 1.2), "tall": 1.9, "big": 1.5, "bury": 0.85, "shadow": true, "where": "floor"},
	"cistern": {"half": Vector2(3.4, 1.8), "tall": 4.8, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall", "from": 1},
	"breach": {"half": Vector2(3.4, 1.7), "tall": 5.0, "big": 1.6, "bury": 0.6, "shadow": true, "where": "wall", "from": 1},
}

func _pieces() -> Dictionary:
	return SET

# --- the water -----------------------------------------------------------------------------------

## Running water and still water in one mesh. A vertex's red is how quick it runs there: 1 down
## a fall or along a channel (a `_ribbon`, cut white), 0 where it lies still (a `_pool`, cut
## black). What runs is flat bands sliding down four lanes out of step, over a body pale enough to
## read against the dark rock; what stands is darker, with a slow glint across it. Where it lies
## still, green is the white water where a fall lands (`_splash`), fading to the rim. Unlit, like
## the room's own pools' glow, so both read in the dark of a room.
const SEEP_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.3, 0.6, 0.7, 1.0);
uniform vec4 glow : source_color = vec4(0.7, 0.95, 1.0, 1.0);
uniform float speed = 2.0;
void fragment() {
	float quick = COLOR.r;
	float foam = COLOR.g * (1.0 - quick);
	float lane = floor(UV.x * 7.0);
	float odd = fract(sin(lane * 12.9898 + 1.7) * 43758.5453);
	float band = step(0.55, fract((UV.y - TIME * speed * (0.8 + 0.4 * odd)) * 0.45 + odd * 3.1));
	float glint = step(0.88, fract(UV.x * 0.4 + UV.y * 0.9 + sin(UV.y * 1.7 + TIME * 0.4) * 0.12 + TIME * 0.05));
	float churn = step(0.5, fract(UV.x * 1.7 + UV.y * 1.1 + TIME * 1.3));
	vec3 body = mix(tint.rgb, glow.rgb, mix(0.22, 0.42 + 0.2 * odd, quick));
	vec3 crest = mix(glow.rgb, vec3(0.9, 1.0, 0.98), 0.35 * quick);
	ALBEDO = mix(body, crest, mix(glint * 0.8, band, quick));
	ALBEDO = mix(ALBEDO, vec3(0.88, 1.0, 0.97), foam * (0.6 + 0.3 * churn));
	ALPHA = mix(0.9, 0.96, max(band * quick, foam));
}
"""
static var _seep_shader: Shader

func _hang_flow(name: String, mesh: ArrayMesh) -> void:
	## The piece's water, running and still, in the room's own water colors.
	if _seep_shader == null:
		_seep_shader = Shader.new()
		_seep_shader.code = SEEP_SHADER
	var material := ShaderMaterial.new()
	material.shader = _seep_shader
	material.set_shader_parameter("tint", biome.get("water_tint", Color(biome.fog).lightened(0.25)))
	material.set_shader_parameter("glow", Color(biome.get("water_glow", Color(biome.accent))).lightened(0.3))
	var node := MeshInstance3D.new()
	node.name = "RuinFlow_%s" % name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(node)

func _pool(x0: float, x1: float, z0: float, z1: float, level: float) -> void:
	## Still water, level, between two corners of the piece.
	if _flow == null:
		_flow = Lowpoly.begin()
	var corners: Array = [Vector3(x0, level, z0), Vector3(x1, level, z0), Vector3(x1, level, z1), Vector3(x0, level, z1)]
	var up: Vector3 = (_at.basis * Vector3.UP).normalized()
	for k in [0, 1, 2, 0, 2, 3]:
		var point: Vector3 = corners[k]
		_flow.set_normal(up)
		_flow.set_uv(Vector2(point.x, point.z))
		_flow.set_color(Color.BLACK)
		_flow.add_vertex(_at * point)

func _basin(x0: float, x1: float, z0: float, z1: float, rim: float, tone: Color) -> float:
	## A basin on the floor before a piece: a kerb along its front and across its two ends (its
	## back is whatever stands behind it), worn down at the corners, its bed dark, and still
	## water in it a hand under the rim. Where the heap before it lies lower than the water, the
	## front kerb is broken out in one place and the water runs out over what is left of it onto
	## the floor. Returns the water's level.
	var thick: float = 0.34
	var level: float = rim - 0.17
	var gap: float = 0.8
	var at: float = lerpf(x0 + 0.5, x1 - 0.5, _rng.randf_range(0.1, 0.45))
	var out := Vector3(at, 0.0, z1 + thick + 0.55)
	out.y = _drop(out.x, out.z)
	if out.y < level - 0.2 and x1 - x0 > 2.2:
		var left: float = x0 - thick
		var right: float = x1 + thick
		_stump(Vector3((left + at - gap * 0.5) * 0.5, (rim + _low) * 0.5, z1 + thick * 0.5), Vector3(at - gap * 0.5 - left, rim - _low, thick), tone, 0.1)
		_stump(Vector3((at + gap * 0.5 + right) * 0.5, (rim + _low) * 0.5, z1 + thick * 0.5), Vector3(right - at - gap * 0.5, rim - _low, thick), tone, 0.1)
		_stump(Vector3(at, (level - 0.04 + _low) * 0.5, z1 + thick * 0.5), Vector3(gap, level - 0.04 - _low, thick), tone.darkened(0.1), 0.25)
		## The stone that came out, before the gap; the water over the sill and down the heap.
		_box(Vector3(at + 0.45, _drop(at + 0.45, out.z + 0.2) + 0.16, out.z + 0.2), Vector3(0.75, 0.36, 0.34), tone, Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 0.25), 0.02)
		_ribbon([Vector3(at, level, z1 - 0.15), Vector3(at, level - 0.03, z1 + thick + 0.04), Vector3(at, lerpf(level, out.y, 0.75), z1 + thick + 0.16), Vector3(at, out.y + 0.05, out.z)], gap * 0.8)
		_wet_patch(out + Vector3(-0.1, 0.0, 0.35), 0.8)
	else:
		_stump(Vector3((x0 + x1) * 0.5, (rim + _low) * 0.5, z1 + thick * 0.5), Vector3(x1 - x0 + thick * 2.0, rim - _low, thick), tone, 0.07)
	_stump(Vector3(x0 - thick * 0.5, (rim + _low) * 0.5, (z0 + z1) * 0.5), Vector3(thick, rim - _low, z1 - z0), tone.darkened(0.06), 0.07)
	_stump(Vector3(x1 + thick * 0.5, (rim + _low) * 0.5, (z0 + z1) * 0.5), Vector3(thick, rim - _low, z1 - z0), tone.darkened(0.06), 0.07)
	_box(Vector3((x0 + x1) * 0.5, (level - 0.12 + _low) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, level - 0.12 - _low, z1 - z0), _dark.lightened(0.05))
	_pool(x0, x1, z0, z1, level)
	return level

func _fall(from: Vector3, out: Vector3, level: float, wide: float, across: Vector3) -> void:
	## Water running off an edge at `from`, thrown `out` (level, in the piece's space) and
	## falling to `level`: the run up to the edge, the lip, and the fall in two lengths, a second
	## sheet crossed through the fall so it has a width from wherever it is seen, and the white
	## water where it lands.
	var way: Vector3 = out.normalized()
	var reach: float = out.length()
	var drop: float = from.y - level
	var fall: Array = [from, from + way * reach * 0.45 + Vector3(0.0, - drop * 0.22, 0.0), from + way * reach * 0.85 + Vector3(0.0, - drop * 0.62, 0.0), from + way * reach + Vector3(0.0, - drop + 0.02, 0.0)]
	_ribbon([from - way * 0.7] + fall, wide, across)
	_ribbon(fall, minf(wide * 0.7, 0.6), way)
	_splash(from + way * reach + Vector3(0.0, - drop + 0.025, 0.0), wide * 0.65 + 0.2)

func _splash(centre: Vector3, radius: float) -> void:
	## White water where a fall lands: a flat of seven sides at `centre`'s height, white in the
	## middle and fading to the rim.
	if _flow == null:
		_flow = Lowpoly.begin()
	var up: Vector3 = (_at.basis * Vector3.UP).normalized()
	var spin: float = _rng.randf() * TAU
	var ring: Array = []
	for i in range(7):
		var angle: float = TAU * float(i) / 7.0 + spin
		ring.append(centre + Vector3(cos(angle), 0.0, sin(angle) * 0.7) * radius * _rng.randf_range(0.8, 1.15))
	for i in range(7):
		var tri: Array = [centre, ring[i], ring[(i + 1) % 7]]
		for k in range(3):
			var point: Vector3 = tri[k]
			_flow.set_normal(up)
			_flow.set_uv(Vector2(point.x, point.z) * 2.0)
			_flow.set_color(Color(0.0, 1.0 if k == 0 else 0.15, 0.0))
			_flow.add_vertex(_at * point)

func _wet_patch(centre: Vector3, radius: float) -> void:
	## Water spread thin on the heap where it ran out: a flat of seven sides lying on the floor,
	## each corner on it, a little white where it comes in.
	if _flow == null:
		_flow = Lowpoly.begin()
	var up: Vector3 = (_at.basis * Vector3.UP).normalized()
	var spin: float = _rng.randf() * TAU
	var ring: Array = []
	for i in range(7):
		var angle: float = TAU * float(i) / 7.0 + spin
		var x: float = centre.x + cos(angle) * radius * _rng.randf_range(0.8, 1.2)
		var z: float = centre.z + sin(angle) * radius * 0.7 * _rng.randf_range(0.8, 1.2)
		ring.append(Vector3(x, _drop(x, z) + 0.06, z))
	var middle := Vector3(centre.x, _drop(centre.x, centre.z) + 0.07, centre.z)
	for i in range(7):
		var tri: Array = [middle, ring[i], ring[(i + 1) % 7]]
		for k in range(3):
			var point: Vector3 = tri[k]
			_flow.set_normal(up)
			_flow.set_uv(Vector2(point.x, point.z))
			_flow.set_color(Color(0.0, 0.45 if k == 0 else 0.0, 0.0))
			_flow.add_vertex(_at * point)

func _stain(x: float, top: float, bottom: float, z: float, wide: float) -> void:
	## Where water has run down a face (at `z`, looking toward the party) for a long time: a dark
	## wet streak on it, narrowing down.
	var lift := Vector3(0.0, 0.0, 0.012)
	var tone: Color = Color(biome.moss).darkened(0.55).lerp(_dark, 0.4)
	_quad(_at * (Vector3(x - wide * 0.5, top, z) + lift), _at * (Vector3(x + wide * 0.5, top, z) + lift), _at * (Vector3(x + wide * 0.2, bottom, z) + lift), _at * (Vector3(x - wide * 0.3, bottom, z) + lift), tone, _at.basis * Vector3.BACK)

# --- the works' own shapes -----------------------------------------------------------------------

func _verdigris() -> Color:
	## Old bronze gone green: the Seeps' one accent, paler than the navy iron beside it.
	return Color("4fae8f").lerp(_stone, 0.25)

func _masonry(from: float, to: float, z: float, thick: float, high: float, tone: Color, bite: float = 0.14) -> void:
	## A length of the works' wall in lifts side by side, the first at its whole height and no
	## two the same after it, running on into the vault's wall.
	var x: float = from
	var i: int = 0
	while x < to - 0.3:
		var long: float = minf(_rng.randf_range(1.3, 2.1), to - x)
		if to - x - long < 0.7:
			long = to - x
		var top: float = high * (1.0 if i == 0 else _rng.randf_range(0.84, 1.04))
		_stump(Vector3(x + long * 0.5, (top + _low) * 0.5, z), Vector3(long + 0.02, top - _low, thick), tone if i % 2 == 0 else tone.darkened(0.05), bite)
		x += long
		i += 1
	_wing(to, high * 0.9, thick, tone, z, 4.0)

func _broken(from: float, long: float, high: float, z: float, thick: float, tone: Color, low: float = 0.6, steps: int = 3) -> void:
	## A wall's end broken down in courses toward the middle of the room.
	_ragged(Transform3D(Basis(Vector3.UP, PI), Vector3(from, 0.0, z)), long, high, thick * 0.5, tone, low, steps, _low)

func _arch(origin: Transform3D, left: float, right: float, spring: float, crown: float, top: float, half: float, tone: Color) -> void:
	## The masonry over an opening from `left` to `right`: an arch cut in five flats, springing
	## at `spring`, its crown at `crown`, filled square up to `top`.
	var rise: float = crown - spring
	var wide: float = right - left
	_extrude(origin, PackedVector2Array([Vector2(left, spring), Vector2(left, top), Vector2(right, top), Vector2(right, spring),
		Vector2(right - wide * 0.1, spring + rise * 0.62), Vector2(right - wide * 0.3, crown), Vector2(left + wide * 0.3, crown), Vector2(left + wide * 0.1, spring + rise * 0.62)]), half, tone)

func _haunch(origin: Transform3D, from: float, way: float, wide: float, spring: float, crown: float, top: float, half: float, tone: Color) -> void:
	## What is left of an arch whose crown fell: the springing from `from`, toward `way` (1 or
	## -1) for a `wide` opening, broken off before the middle.
	var rise: float = crown - spring
	_extrude(origin, PackedVector2Array([Vector2(from, spring), Vector2(from, top), Vector2(from + way * wide * 0.44, top - (top - crown) * 0.2), Vector2(from + way * wide * 0.36, crown + (top - crown) * 0.45),
		Vector2(from + way * wide * 0.3, crown), Vector2(from + way * wide * 0.1, spring + rise * 0.62)]), half, tone)

func _main(from: Vector3, long: float, radius: float, tone: Color, mouth: bool = true) -> void:
	## A great water main, eight sided, from `from` toward the middle of the room (-x), a flange
	## at each joint and (with `mouth`) the broken end open and dark.
	var along := Basis(Vector3.BACK, PI * 0.5)
	var green: Color = _verdigris()
	_prism(from, 8, radius, radius, long, tone, along, PI / 8.0, false, false)
	var joint: float = 0.9
	while joint < long - 0.5:
		_prism(from - Vector3(joint, 0.0, 0.0), 8, radius + 0.14, radius + 0.14, 0.24, green.darkened(0.15), along, PI / 8.0, true, true)
		joint += 1.7
	if mouth:
		var end: Vector3 = from - Vector3(long, 0.0, 0.0)
		_ring(end, Basis(Vector3.UP, PI * 0.5), 8, radius + 0.16, radius - 0.14, 0.09, green)
		_prism(end + Vector3(0.25, 0.0, 0.0), 8, radius - 0.14, radius - 0.14, 0.02, _dark, along, PI / 8.0, true, false)

func _trough(place: Transform3D, long: float, tone: Color) -> void:
	## A length of the stone channel the water was carried in: its floor and its two low walls.
	## `place` stands the middle of its underside (x along it).
	_box(place * Vector3(0.0, 0.11, 0.0), Vector3(long, 0.22, 1.5), _shade, place.basis, 0.02)
	for side in [-1.0, 1.0]:
		_stump(place * Vector3(0.0, 0.47, side * 0.63), Vector3(long, 0.5, 0.24), tone, 0.3, place.basis)

func _wreck(place: Transform3D, long: float, ribs: Array, tone: Color) -> void:
	## What is left of a boat: her keel, her stem, the ribs still on her, and a few strakes down
	## one side. `place` stands the middle of the keel (bow toward -x); `ribs` are where along
	## her they stand, from 0 at the bow to 1.
	var whole: Transform3D = _at * place
	_rod(place * Vector3(- long * 0.5, 0.0, 0.0), place * Vector3(long * 0.5, 0.0, 0.0), 0.17, tone.darkened(0.1))
	_rod(place * Vector3(- long * 0.5, 0.0, 0.0), place * Vector3(- long * 0.5 - 0.4, 1.0, 0.0), 0.15, tone)
	var last: Array = []
	for t in ribs:
		var x: float = (float(t) - 0.5) * long
		var beam: float = 0.72 * (1.0 - 0.75 * pow(absf(float(t) - 0.55) * 1.8, 2.0))
		var here: Array = []
		for side in [-1.0, 1.0]:
			var turn: Vector3 = Vector3(x, 0.26, side * beam * 0.78)
			var head: Vector3 = Vector3(x, 0.9, side * beam)
			_rod(place * Vector3(x, 0.0, 0.0), place * turn, 0.12, tone)
			_rod(place * turn, place * head, 0.12, tone.lightened(0.06))
			if side < 0.0:
				here = [turn, head]
		## The planking left, down her far side.
		if not last.is_empty():
			var out: Vector3 = whole.basis * Vector3(0.0, 0.3, -1.0)
			_quad(whole * (last[0] as Vector3), whole * (here[0] as Vector3), whole * (here[1] as Vector3), whole * (last[1] as Vector3), Lowpoly.shade(tone.darkened(0.12), _rng, 0.06), out)
			_quad(whole * (last[0] as Vector3), whole * (here[0] as Vector3), whole * (here[1] as Vector3), whole * (last[1] as Vector3), _dark.lightened(0.12), - out)
		last = here

# --- the pieces ----------------------------------------------------------------------------------

func _build_aqueduct() -> void:
	## A water bridge out of the rock on its arches, the channel broken off and the water still
	## running out of the end of it into the basin under the gap. It breaks past its middle
	## pier with the outer pier a stump (0), runs whole to its last pier (1), or has lost a
	## span and left the outer pier standing alone (2).
	var deck: float = 3.6
	var spring: float = 2.45
	var crown: float = 3.2
	var shift: float = [0.0, 0.7, 0.0][variant]
	var piers: Array = [-2.5 + shift, 0.0 + shift, 2.5 + shift]
	var whole: Array = [[1, 2], [0, 1, 2], [0, 1, 2]][variant]
	var spans: Array = [[1], [0, 1], [1]][variant]
	var fall: float = [piers[1] - 0.95, piers[0] - 0.95, piers[1] - 0.95][variant]
	for i in range(3):
		var x: float = piers[i]
		var tone: Color = _pale if i % 2 == 0 else _stone
		if whole.has(i):
			_box(Vector3(x, (spring + _low) * 0.5, 0.0), Vector3(0.95, spring - _low, 1.5), tone, Basis.IDENTITY, 0.02)
			_box(Vector3(x, spring + 0.08, 0.0), Vector3(1.12, 0.16, 1.66), _stone)
			_box(Vector3(x, (spring + 0.16 + deck) * 0.5, 0.0), Vector3(0.95, deck - spring - 0.16, 1.5), _stone.darkened(0.03))
		else:
			_stump(Vector3(x, (1.5 + _low) * 0.5, 0.0), Vector3(0.95, 1.5 - _low, 1.5), tone, 0.35)
	for i in spans:
		_arch(Transform3D.IDENTITY, float(piers[i]) + 0.47, float(piers[i + 1]) - 0.47, spring + 0.16, crown, deck, 0.75, _stone)
	## The springing left past the last pier that carries the channel.
	var last: float = piers[0] if variant == 1 else piers[1]
	_haunch(Transform3D.IDENTITY, last - 0.47, -1.0, 1.6, spring + 0.16, crown, deck, 0.75, _stone.darkened(0.04))
	if variant == 2:
		## The outer pier alone, a springing each side and a length of the channel still on it.
		_haunch(Transform3D.IDENTITY, float(piers[0]) + 0.47, 1.0, 1.6, spring + 0.16, crown, deck, 0.75, _stone.darkened(0.04))
		_haunch(Transform3D.IDENTITY, float(piers[0]) - 0.47, -1.0, 0.9, spring + 0.16, crown, deck, 0.75, _stone)
		_trough(Transform3D(Basis.IDENTITY, Vector3(float(piers[0]), deck, 0.0)), 1.5, _pale)
	## The channel, from its broken end into the rock.
	_trough(Transform3D(Basis.IDENTITY, Vector3((fall + 3.4) * 0.5, deck, 0.0)), 3.4 - fall, _pale)
	## The basin under the gap, and what fell into it.
	var level: float = _basin(maxf(fall - 2.3, -3.05), fall + 0.75, -0.95, 1.0, 0.5, _stone)
	_trough(Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.BACK, 0.3) * Basis(Vector3.RIGHT, 0.2), Vector3(fall - 1.1, 0.15, 0.35)), 1.5, _stone)
	_fall(Vector3(fall, deck + 0.24, 0.0), Vector3(-0.75, 0.0, 0.0), level, 0.95, Vector3.BACK)
	_crack(Vector3(float(piers[1]) + 0.1, spring - 0.1, 0.76), Vector3(float(piers[1]) - 0.15, 0.6, 0.76), 0.07, Vector3(0, 0, 1))
	_rubble(Vector3(fall - 0.6, 0.0, 1.55), Vector2(1.5, 0.2), 4 + 2 * wear, _stone, 0.4)
	if wear >= 1:
		_fracture(Vector3(float(piers[1]) - 0.4, 0.3, 0.7), 1.3 + 0.5 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(float(piers[1]) + 0.9, deck - 0.2, 0.5), 1.6, 5)

func _build_pipes() -> void:
	## Two great mains out of the rock along the works' wall, the upper one carried on piers.
	## The upper one runs out over the basin and still pours (0), is cracked along its belly and
	## sheets water down (1), or has snapped short, its outer length down across the lower (2).
	var green: Color = _verdigris()
	var iron: Color = _iron.lightened(0.3)
	_masonry(-1.6, 3.4, -1.3, 0.7, 4.2, _stone)
	_broken(-1.6, 1.7, 3.0, -1.3, 0.7, _pale, 0.7)
	var high := Vector3(3.4, 2.95, 0.5)
	var low := Vector3(3.4, 1.2, -0.45)
	var long_high: float = [6.1, 5.6, 3.9][variant]
	var long_low: float = [4.4, 6.2, 5.8][variant]
	## The piers under the upper main, and the saddles under the lower.
	for x in [-2.0, 0.2, 2.4]:
		var stands: bool = float(x) > 3.4 - long_high + 0.3
		if stands:
			_box(Vector3(float(x), (2.3 + _low) * 0.5, 0.5), Vector3(0.8, 2.3 - _low, 1.0), _pale, Basis.IDENTITY, 0.02)
			_box(Vector3(float(x), 2.36, 0.5), Vector3(1.0, 0.14, 1.2), _stone)
		else:
			_stump(Vector3(float(x), (1.3 + _low) * 0.5, 0.5), Vector3(0.8, 1.3 - _low, 1.0), _pale, 0.4)
		_box(Vector3(float(x) + 0.9, (0.56 + _low) * 0.5, -0.45), Vector3(0.6, 0.56 - _low, 1.3), _stone, Basis.IDENTITY, 0.02)
	_main(high, long_high, 0.6, iron)
	_main(low, long_low, 0.66, iron.darkened(0.08))
	var level: float = _basin(-3.05, 0.6, 0.0, 1.35, 0.5, _stone)
	var mouth: float = 3.4 - long_high
	match variant:
		0:
			_fall(Vector3(mouth + 0.05, high.y - 0.4, high.z), Vector3(-0.5, 0.0, 0.0), level, 0.85, Vector3.BACK)
			## The lower main's outer length, lying where it broke off.
			var lying := Vector3(-1.9, 0.66, -0.75)
			var turn := Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, PI * 0.5)
			_prism(lying, 8, 0.66, 0.66, 1.5, iron.darkened(0.12), turn, 0.1, false, false)
			_ring(lying + turn * Vector3(0.0, 1.5, 0.0), Basis(Vector3.UP, PI * 0.5 + 0.3), 8, 0.82, 0.52, 0.09, green)
		1:
			## A blind flange on its end, and the crack: a dark line along the belly.
			_prism(Vector3(mouth - 0.02, high.y, high.z), 8, 0.74, 0.74, 0.2, green, Basis(Vector3.BACK, PI * 0.5), PI / 8.0, true, true)
			_box(Vector3(-0.9, high.y - 0.57, high.z + 0.1), Vector3(1.5, 0.08, 0.2), _dark)
			_ribbon([Vector3(-0.9, high.y - 0.56, high.z + 0.12), Vector3(-0.9, high.y - 1.3, high.z + 0.2), Vector3(-0.9, level, high.z + 0.24)], 1.4)
		2:
			_fall(Vector3(mouth + 0.05, high.y - 0.4, high.z), Vector3(-0.45, 0.0, 0.0), level, 0.85, Vector3.BACK)
			var fell := Vector3(-1.2, 1.75, 0.1)
			var turn := Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, PI * 0.5 + 0.42)
			_prism(fell, 8, 0.6, 0.6, 2.3, iron.darkened(0.1), turn, 0.1, false, false)
			_ring(fell + turn * Vector3(0.0, 2.3, 0.0), Basis(Vector3.UP, PI * 0.5 + 0.5) * Basis(Vector3.RIGHT, 0.42), 8, 0.76, 0.46, 0.09, green)
	## A valve chest on the lower main, its wheel broken.
	_box(Vector3(0.6, low.y + 0.95, low.z), Vector3(0.7, 0.6, 0.7), green.darkened(0.12))
	_box(Vector3(0.6, low.y + 1.6, low.z), Vector3(0.14, 0.8, 0.14), iron)
	_ring(Vector3(0.6, low.y + 2.0, low.z), Basis(Vector3.RIGHT, PI * 0.5), 6, 0.55, 0.41, 0.06, green, [0, 1])
	_crack(Vector3(-0.6, 4.0, -0.94), Vector3(-0.3, 2.0, -0.94), 0.07, Vector3(0, 0, 1))
	_rubble(Vector3(-1.6, 0.0, 1.8), Vector2(1.5, 0.15), 3 + 2 * wear, _stone, 0.38)
	if wear >= 1:
		_fracture(Vector3(1.2, low.y + 0.2, 0.2), 1.3 + 0.5 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(-2.6, 0.5, -0.5), 1.6, 5)

func _build_bath() -> void:
	## A public bath: the pool, the two steps of seats along its back wall, and the spout in
	## the wall it filled from, still running. The spout runs and a column stands at the open
	## end with a length of its beam (0), the wall is breached and the water comes through the
	## breach (1), or the pool's lip is gone at the corner and it spills on the floor (2).
	var high: float = 4.2
	var back: float = -1.4
	var face: float = back + 0.35
	_broken(-2.6, 0.8, high * 0.6, back, 0.7, _pale, 1.4, 2)
	if variant == 1:
		_masonry(-2.6, -1.7, back, 0.7, high * 0.9, _stone)
		_stump(Vector3(-1.0, (1.7 + _low) * 0.5, back), Vector3(1.4, 1.7 - _low, 0.7), _shade, 0.25)
		_masonry(-0.3, 3.4, back, 0.7, high, _stone)
	else:
		_masonry(-2.6, 3.4, back, 0.7, high, _stone)
	## The seats, and the pool before them.
	_box(Vector3(0.2, (1.0 + _low) * 0.5, face + 0.25), Vector3(6.4, 1.0 - _low, 0.5), _stone, Basis.IDENTITY, 0.015)
	_box(Vector3(0.2, (0.56 + _low) * 0.5, face + 0.75), Vector3(6.4, 0.56 - _low, 0.5), _pale, Basis.IDENTITY, 0.015)
	var level: float = _basin(-2.9, 1.4, face + 1.0, 1.4, 0.56, _stone)
	var spout: float = [-1.5, -1.0, 0.1][variant]
	if variant != 1:
		## The niche, and the bronze mouth in it.
		_box(Vector3(spout, 2.7, face + 0.02), Vector3(1.0, 1.5, 0.06), _dark)
		_box(Vector3(spout, 2.05, face + 0.2), Vector3(0.6, 0.3, 0.4), _verdigris())
		_ribbon([Vector3(spout, 2.0, face + 0.38), Vector3(spout, 1.04, face + 0.42), Vector3(spout, 1.02, face + 0.52), Vector3(spout, 0.6, face + 0.54), Vector3(spout, 0.58, face + 1.02), Vector3(spout, level, face + 1.06)], 0.6 if variant == 0 else 0.4)
	else:
		_ribbon([Vector3(spout, 1.76, back - 0.3), Vector3(spout, 1.74, face + 0.02), Vector3(spout, 1.04, face + 0.1), Vector3(spout, 1.02, face + 0.52), Vector3(spout, 0.6, face + 0.54), Vector3(spout, 0.58, face + 1.02), Vector3(spout, level, face + 1.06)], 1.2)
		_stump(Vector3(0.4, 1.35, face + 0.5), Vector3(1.6, 0.6, 0.9), _stone.darkened(0.05), 0.4, Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, 0.2))
	## The columns at the pool's front corners.
	var near := Vector3(-2.9, 0.56, 1.45)
	match variant:
		0:
			## The colonnade's beam, still on the near column and down at its far end on the
			## next one, which snapped under it.
			_shaft(near, 6, 0.34, 0.3, 3.0, _pale, 3, Basis(Vector3.BACK, 0.03), 0.2, true)
			_box(near + Vector3(0.05, 3.1, 0.0), Vector3(0.78, 0.2, 0.78), _stone)
			var other := Vector3(-0.75, 0.56, 1.45)
			_snapped(other, 6, 0.34, 0.32, 1.5, _pale, Basis.IDENTITY, 0.2, 0.45, PI)
			var head := near + Vector3(0.1, 3.42, 0.0)
			var foot := other + Vector3(0.0, 1.38, 0.0)
			_box((head + foot) * 0.5, Vector3(head.distance_to(foot) + 0.5, 0.42, 0.58), _stone, Basis(Vector3.BACK, atan2(foot.y - head.y, foot.x - head.x)), 0.02)
			_prism(Vector3(-1.6, level - 0.1, 0.9), 6, 0.33, 0.33, 0.9, _pale.darkened(0.05), Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, PI * 0.5 - 0.15), 0.2, true, true)
		1:
			_snapped(near, 6, 0.34, 0.32, 1.9, _pale, Basis.IDENTITY, 0.2, 0.5, 0.6)
			_prism(Vector3(-1.2, level - 0.12, 1.0), 6, 0.33, 0.33, 1.3, _pale.darkened(0.05), Basis(Vector3.UP, -0.3) * Basis(Vector3.BACK, PI * 0.5 - 0.1), 0.2, true, true)
		2:
			_snapped(near + Vector3(0.9, 0.0, 0.0), 6, 0.34, 0.33, 0.8, _pale, Basis.IDENTITY, 0.2, 0.5, 2.0)
			## The lip gone at the corner: the water over it, and on the floor.
			_box(Vector3(-2.55, (level - 0.05 + _low) * 0.5, 1.6), Vector3(1.2, level - 0.05 - _low, 0.5), _shade, Basis.IDENTITY, 0.03)
			_ribbon([Vector3(-2.55, level, 1.3), Vector3(-2.55, level - 0.02, 1.86), Vector3(-2.55, _drop(-2.55, 2.1) + 0.03, 2.02)], 1.0)
			_shaft(Vector3(-0.3, level + 0.05, 1.1), 6, 0.33, 0.3, 2.4, _pale.darkened(0.05), 2, Basis(Vector3.UP, 0.2) * Basis(Vector3.BACK, PI * 0.5 - 0.12), 0.2, true)
	_snapped(Vector3(1.4, 0.56, 1.45), 6, 0.34, 0.32, 1.3, _pale, Basis.IDENTITY, 0.2, 0.5, 4.0)
	_crack(Vector3(-2.2, 3.9, face + 0.01), Vector3(-2.0, 1.4, face + 0.01), 0.07, Vector3(0, 0, 1))
	_rubble(Vector3(-0.8, 0.0, 2.0), Vector2(1.8, 0.2), 3 + 2 * wear, _stone, 0.38)
	if wear >= 1:
		_fracture(Vector3(0.6, level - 0.2, 0.6), 1.3 + 0.5 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(-2.2, 1.0, face + 0.3), 1.6, 5)

func _build_moorings() -> void:
	## A quay and the dock under it, a boat's wreck in the water: her ribs showing, half sunk.
	## She lies heeled toward the party under the crane's post (0), is broken in two with the
	## post down across the quay (1), or has her bow up the quay's steps (2). A drain in the
	## quay's face still runs.
	var green: Color = _verdigris()
	var timber: Color = _wood.lightened(0.3)
	var quay: float = 2.1
	_box(Vector3(0.2, (quay + _low) * 0.5, -1.25), Vector3(6.4, quay - _low, 1.2), _stone, Basis.IDENTITY, 0.02)
	_stump(Vector3(-3.1, (quay * 0.5 + _low) * 0.5, -1.25), Vector3(0.6, quay * 0.5 - _low, 1.2), _shade, 0.4)
	_box(Vector3(0.2, quay + 0.07, -0.72), Vector3(6.3, 0.14, 0.34), _pale)
	## The wall behind the quay, broken down toward the room, and the steps down to the water.
	_masonry(-1.2, 3.4, -1.75, 0.4, 4.3, _pale)
	_broken(-1.2, 1.6, 3.2, -1.75, 0.4, _stone, quay + 0.3, 2)
	for i in range(3):
		var top: float = quay - 0.36 * float(i + 1)
		_box(Vector3(-2.6 + 0.2 * float(i), (top + _low) * 0.5, -0.45 + 0.4 * float(i)), Vector3(1.2, top - _low, 0.4), _pale if i % 2 == 0 else _stone, Basis.IDENTITY, 0.012)
	var level: float = _basin(-3.0, 2.2, -0.65, 1.55, 1.0, _stone)
	## Mooring posts on the quay's edge, a ring on one.
	for x in [-1.6, 0.3, 2.0]:
		_snapped(Vector3(float(x), quay, -0.95), 6, 0.26, 0.22, 0.85 if float(x) > -1.0 else 0.6, _pale, Basis.IDENTITY, 0.2, 0.3, float(x))
	_ring(Vector3(0.3, quay - 0.45, -0.62), Basis(Vector3.RIGHT, 0.3), 6, 0.26, 0.17, 0.04, green)
	## The drain.
	var drain: float = [-1.05, -0.8, -0.95][variant]
	_box(Vector3(drain, quay - 0.42, -0.64), Vector3(1.0, 0.62, 0.05), _dark)
	_box(Vector3(drain, quay - 0.06, -0.58), Vector3(1.3, 0.16, 0.18), _pale)
	_fall(Vector3(drain, quay - 0.7, -0.66), Vector3(0.0, 0.0, 0.5), level, 0.9, Vector3.RIGHT)
	_stain(drain, quay - 0.75, level, -0.64, 1.0)
	var post := Vector3(-0.6, quay, -1.3)
	match variant:
		0:
			_wreck(Transform3D(Basis(Vector3.UP, 0.1) * Basis(Vector3.RIGHT, 0.5), Vector3(-0.9, level - 0.12, 0.55)), 3.4, [0.1, 0.3, 0.5, 0.7, 0.9], timber)
			## The crane: a post, and its jib hanging from the head by the last of its iron.
			_stump(post + Vector3(0.0, 1.55, 0.0), Vector3(0.5, 3.1, 0.5), _pale, 0.12)
			_rod(post + Vector3(0.0, 2.9, 0.1), Vector3(-1.5, quay + 0.9, 0.6), 0.2, _wood.lightened(0.14))
			_rod(post + Vector3(0.0, 3.0, 0.1), post + Vector3(0.0, 1.9, 0.9), 0.09, _iron.lightened(0.25))
		1:
			_wreck(Transform3D(Basis(Vector3.UP, -0.25) * Basis(Vector3.RIGHT, 0.3) * Basis(Vector3.BACK, 0.2), Vector3(-1.9, level - 0.05, 0.6)), 1.7, [0.15, 0.5, 0.85], timber)
			_wreck(Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -0.5), Vector3(0.6, level - 0.2, 0.7)), 1.6, [0.3, 0.7], timber.darkened(0.08))
			_stump(post + Vector3(0.0, 0.5, 0.0), Vector3(0.5, 1.0, 0.5), _pale, 0.4)
			_stump(Vector3(-1.4, quay + 0.3, -0.9), Vector3(2.2, 0.5, 0.5), _pale.darkened(0.05), 0.3, Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.08))
			_rod(Vector3(-2.2, quay + 0.5, -0.3), Vector3(-1.0, level - 0.1, 1.2), 0.2, _wood.lightened(0.14))
		2:
			_wreck(Transform3D(Basis(Vector3.UP, 0.42) * Basis(Vector3.BACK, 0.3) * Basis(Vector3.RIGHT, 0.25), Vector3(-1.3, level + 0.25, 0.45)), 3.2, [0.12, 0.32, 0.52, 0.72], timber)
			_stump(post + Vector3(0.0, 1.1, 0.0), Vector3(0.5, 2.2, 0.5), _pale, 0.3)
			_rod(Vector3(0.4, level - 0.1, 0.9), Vector3(1.9, quay + 0.1, -0.5), 0.2, _wood.lightened(0.14))
	_rubble(Vector3(-0.6, 0.0, 2.15), Vector2(1.8, 0.15), 3 + 2 * wear, _stone, 0.38)
	if wear >= 1:
		_fracture(Vector3(1.3, level - 0.2, 0.6), 1.4 + 0.5 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(-2.3, quay - 0.3, -0.9), 1.6, 5)

func _build_sluice() -> void:
	## A sluice: a weir across the channel, the piers its gates ran between and the beam they
	## were raised from. One gate is out and the water comes through its bay, the other jammed
	## askew (0); the outer pier has snapped and the beam is down in the basin (1); or both
	## gates are gone, the middle pier with them, and the water comes over the whole sill (2).
	var green: Color = _verdigris()
	var sill: float = 1.9
	var high: float = 4.5
	var back: float = -0.55
	_box(Vector3(0.05, (sill + _low) * 0.5, back), Vector3(6.7, sill - _low, 0.9), _stone, Basis.IDENTITY, 0.02)
	_box(Vector3(0.05, (sill * 0.45 + _low) * 0.5, back + 0.65), Vector3(6.7, sill * 0.45 - _low, 0.5), _shade.lightened(0.06), Basis.IDENTITY, 0.02)
	var piers: Array = [-3.0, -1.0, 1.0, 3.0]
	var stands: Array = [[true, true, true, true], [false, true, true, true], [true, false, true, true]][variant]
	for i in range(4):
		var x: float = piers[i]
		if bool(stands[i]):
			_box(Vector3(x, (high + sill) * 0.5, back), Vector3(0.7, high - sill, 1.1), _pale if i % 2 == 0 else _stone, Basis.IDENTITY, 0.02)
			_box(Vector3(x, high + 0.08, back), Vector3(0.86, 0.16, 1.26), _stone)
			_box(Vector3(x - 0.36, sill + 1.2, back), Vector3(0.03, 2.2, 0.2), _dark)
		else:
			_stump(Vector3(x, sill + 0.55, back), Vector3(0.7, 1.1, 1.1), _pale, 0.5)
	var level: float = _basin(-3.0, 1.5, back + 0.9, 1.3, 0.5, _stone)
	var gate := Vector3(1.24, 2.0, 0.14)
	var timber: Color = _wood.lightened(0.14)
	match variant:
		0:
			_fall(Vector3(-2.0, sill + 0.03, back + 0.45), Vector3(0.0, 0.0, 0.6), level, 1.2, Vector3.RIGHT)
			## The gate from that bay, down in the basin on its edge.
			_box(Vector3(-2.3, level + 0.35, back + 1.55), gate, green.darkened(0.1), Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, 1.1))
			## The other, jammed askew half way up, leaking under.
			_box(Vector3(0.0, sill + 1.5, back), gate, green, Basis(Vector3.BACK, 0.16))
			_rod(Vector3(0.1, sill + 2.4, back), Vector3(0.05, high + 0.3, back), 0.1, _iron.lightened(0.25))
			_fall(Vector3(0.25, sill + 0.03, back + 0.45), Vector3(0.0, 0.0, 0.4), level, 0.45, Vector3.RIGHT)
			_rod(Vector3(-1.2, high + 0.34, back), Vector3(1.3, high + 0.34, back), 0.36, timber)
			## (The beam's outer length, down on the heap before the basin.)
			_rod(Vector3(-3.3, _drop(-3.3, 2.0) + 0.2, 2.0), Vector3(-1.6, _drop(-1.6, 1.75) + 0.3, 1.75), 0.36, timber.darkened(0.06))
		1:
			_fall(Vector3(0.0, sill + 0.03, back + 0.45), Vector3(0.0, 0.0, 0.6), level, 1.2, Vector3.RIGHT)
			## The outer gate still in its bay, split, a little water through the split.
			_box(Vector3(-2.33, sill + 1.0, back), Vector3(0.58, 2.0, 0.14), green, Basis(Vector3.BACK, 0.05))
			_box(Vector3(-1.66, sill + 0.94, back + 0.05), Vector3(0.58, 2.0, 0.14), green.darkened(0.1), Basis(Vector3.BACK, -0.09))
			_fall(Vector3(-2.0, sill + 0.03, back + 0.45), Vector3(0.0, 0.0, 0.35), level, 0.4, Vector3.RIGHT)
			## The beam, one end still up.
			_rod(Vector3(1.2, high + 0.34, back), Vector3(-2.2, level + 0.2, back + 1.5), 0.36, timber)
			_stump(Vector3(-3.1, level + 0.3, back + 1.6), Vector3(1.6, 0.7, 0.9), _pale.darkened(0.05), 0.35, Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.2))
		2:
			_fall(Vector3(-2.0, sill + 0.03, back + 0.45), Vector3(0.0, 0.0, 0.6), level, 1.2, Vector3.RIGHT)
			_fall(Vector3(-0.2, sill + 0.03, back + 0.45), Vector3(0.0, 0.0, 0.6), level, 1.5, Vector3.RIGHT)
			_box(Vector3(-0.6, level + 0.08, back + 1.5), gate, green.darkened(0.1), Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 1.45))
			## The beam, down across the sill.
			_rod(Vector3(-3.3, high + 0.34, back), Vector3(0.9, sill + 0.3, back + 0.3), 0.36, timber)
	_crack(Vector3(-0.2, sill - 0.1, back + 0.46), Vector3(0.1, sill * 0.5, back + 0.46), 0.06, Vector3(0, 0, 1))
	_rubble(Vector3(-1.0, 0.0, 1.85), Vector2(1.8, 0.15), 3 + 2 * wear, _stone, 0.38)
	if wear >= 1:
		_fracture(Vector3(1.0, sill, back + 0.4), 1.4 + 0.5 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(-2.8, 0.5, back + 0.9), 1.6, 5)

func _build_outfall() -> void:
	## The mouth of a great drain in the works' wall, and the water still running out of it
	## down its apron into the basin. Its arch is cracked and its grating bent (0), the crown
	## of the arch is down in the basin (1), or a slab of the wall has come down across the
	## mouth and the water runs round it (2).
	var high: float = 4.3
	var back: float = -0.95
	var face: float = back + 0.4
	var mouth: float = [-1.5, -1.7, -1.3][variant]
	var spring: float = 2.2
	var crown: float = 3.0
	var apron: float = 0.9
	var left: float = mouth - 1.0
	var right: float = mouth + 1.0
	## The wall: the jamb toward the room, the arch, and the length into the rock.
	_stump(Vector3((left - 0.6), (high * 0.8 + _low) * 0.5, back), Vector3(1.2, high * 0.8 - _low, 0.8), _pale, 0.2)
	_broken(left - 1.2, 0.6, high * 0.5, back, 0.8, _stone, 0.9, 2)
	_masonry(right, 3.4, back, 0.8, high, _stone)
	if variant == 1:
		_haunch(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, back)), left, 1.0, 2.0, spring, crown, high * 0.8, 0.4, _stone)
		_haunch(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, back)), right, -1.0, 2.0, spring, crown, high, 0.4, _stone.darkened(0.04))
	else:
		_arch(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, back)), left, right, spring, crown, high * 0.92, 0.4, _stone.darkened(0.03))
	## The drain behind it, dark, and its apron.
	_box(Vector3(mouth, (crown + apron) * 0.5, back - 0.3), Vector3(2.0, crown - apron, 0.1), _dark)
	_box(Vector3(mouth, (apron + _low) * 0.5, back + 0.25), Vector3(2.6, apron - _low, 1.3), _stone, Basis.IDENTITY, 0.02)
	var level: float = _basin(-3.05, 1.2, back + 0.9, 1.45, 0.5, _stone)
	var green: Color = _verdigris()
	match variant:
		0:
			_ribbon([Vector3(mouth, apron + 0.03, back - 0.25), Vector3(mouth, apron + 0.02, back + 0.92), Vector3(mouth, level, back + 1.02)], 1.5)
			for bar in [-0.6, 0.0, 0.6]:
				if bar == 0.0:
					_rod(Vector3(mouth + bar, apron, face + 0.05), Vector3(mouth + bar + 0.3, apron + 1.2, face + 0.6), 0.1, green)
				else:
					_rod(Vector3(mouth + bar, apron, face + 0.05), Vector3(mouth + bar, crown - 0.25, face + 0.05), 0.1, green)
			_crack(Vector3(mouth + 0.2, high * 0.9, face + 0.01), Vector3(mouth - 0.1, crown + 0.05, face + 0.01), 0.07, Vector3(0, 0, 1))
		1:
			_ribbon([Vector3(mouth, apron + 0.03, back - 0.25), Vector3(mouth, apron + 0.02, back + 0.92), Vector3(mouth, level, back + 1.02)], 1.5)
			_stump(Vector3(mouth + 0.5, level + 0.2, back + 1.5), Vector3(1.1, 0.7, 0.8), _stone.darkened(0.05), 0.35, Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.25))
			_box(Vector3(mouth - 0.9, level + 0.12, back + 1.8), Vector3(0.7, 0.5, 0.6), _stone, Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, 0.3), 0.03)
			_rod(Vector3(mouth - 0.6, apron, face + 0.05), Vector3(mouth - 0.6, spring + 0.3, face + 0.05), 0.1, green)
		2:
			## The slab, leaning in the mouth.
			_stump(Vector3(mouth + 0.1, apron + 1.0, face + 0.35), Vector3(1.3, 2.2, 0.5), _pale.darkened(0.04), 0.25, Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.BACK, 0.12))
			for side in [-0.78, 0.8]:
				_ribbon([Vector3(mouth + side, apron + 0.03, back - 0.25), Vector3(mouth + side, apron + 0.02, back + 0.92), Vector3(mouth + side, level, back + 1.02)], 0.42)
			_crack(Vector3(right + 0.5, high * 0.9, face + 0.01), Vector3(right + 0.3, 1.2, face + 0.01), 0.07, Vector3(0, 0, 1))
	_rubble(Vector3(-1.2, 0.0, 2.0), Vector2(1.8, 0.15), 3 + 2 * wear, _stone, 0.38)
	if wear >= 1:
		_fracture(Vector3(right + 0.2, apron - 0.2, face + 0.6), 1.4 + 0.5 * float(wear), 3 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(left - 0.5, high * 0.6, face), 1.6, 5)

func _build_conduit() -> void:
	## On the floor before a wall piece: a length of the stone channel that came down, water
	## standing in the low end of it, and a length of main beside it. Which lies across which
	## is the variant.
	var iron: Color = _iron.lightened(0.3)
	var lie: float = [0.12, -0.2, 0.3][variant]
	var tip: float = [0.14, -0.1, 0.2][variant]
	var place := Transform3D(Basis(Vector3.UP, lie) * Basis(Vector3.BACK, tip), Vector3(-0.4, _drop(-0.4, -0.2) + 0.1, -0.2))
	_trough(place, 2.7, _pale)
	if _flow == null:
		_flow = Lowpoly.begin()
	var low_end: float = -1.0 if tip > 0.0 else 1.0
	var puddle: Array = [Vector3(low_end * 1.3, 0.34, -0.5), Vector3(low_end * 0.2, 0.34 + absf(tip) * 0.9, -0.5), Vector3(low_end * 0.2, 0.34 + absf(tip) * 0.9, 0.5), Vector3(low_end * 1.3, 0.34, 0.5)]
	for k in [0, 1, 2, 0, 2, 3]:
		var point: Vector3 = place * (puddle[k] as Vector3)
		_flow.set_normal((_at.basis * Vector3.UP).normalized())
		_flow.set_uv(Vector2(point.x, point.z))
		_flow.set_color(Color.BLACK)
		_flow.add_vertex(_at * point)
	var at := Vector3(1.0, _drop(1.0, 0.5) + 0.5, 0.5)
	var turn := Basis(Vector3.UP, [1.1, 0.5, -0.4][variant]) * Basis(Vector3.BACK, PI * 0.5 + [0.0, 0.25, 0.0][variant])
	_prism(at, 8, 0.62, 0.62, 1.5, iron, turn, 0.1, false, false)
	## (Thin flanges, and its mouth dark a little way in: a ring seen end on reads as a letter.)
	_ring(at + turn * Vector3(0.0, 1.5, 0.0), turn * Basis(Vector3.RIGHT, PI * 0.5), 8, 0.7, 0.52, 0.07, _verdigris().darkened(0.12))
	_prism(at + turn * Vector3(0.0, 1.32, 0.0), 8, 0.6, 0.6, 0.02, _dark, turn, 0.1, true, false)
	_prism(at + turn * Vector3(0.0, 0.18, 0.0), 8, 0.6, 0.6, 0.02, _dark, turn, 0.1, false, true)
	_rubble(Vector3(-0.3, 0.0, 0.85), Vector2(1.5, 0.2), 4 + 2 * wear, _stone, 0.36)
	if wear >= 1:
		_fracture(Vector3(-1.4, _drop(-1.4, 0.6), 0.6), 1.1 + 0.4 * float(wear), 3 + 2 * wear)

func _build_cistern() -> void:
	## A cistern broken open (the deeper stretches): its columns standing in black water, a
	## length of its vaulting still on two of them, a seep still falling from the broken edge,
	## and the Fracture up through the water. Which columns stand is the variant.
	var high: float = 3.3
	_masonry(-1.9, 3.4, -1.65, 0.5, 4.0, _stone)
	_broken(-1.9, 1.3, 2.8, -1.65, 0.5, _pale, 0.9, 2)
	var level: float = _basin(-3.0, 1.8, -1.4, 1.3, 0.5, _stone)
	var xs: Array = [-2.4, -0.8, 0.8]
	## Each column's height, the back row then the front: 0 is a stump.
	var tall: Array = [[1, 1, 1, 0, 0, 0.6], [1, 0.6, 1, 1, 0, 0], [1, 0, 0.5, 1, 0.4, 0]][variant]
	for row in range(2):
		var z: float = -0.75 if row == 0 else 0.7
		for i in range(3):
			var part: float = float(tall[row * 3 + i])
			var foot := Vector3(float(xs[i]), level - 0.3, z)
			if part >= 1.0:
				_shaft(foot, 6, 0.4, 0.36, high - foot.y, _pale, 3, Basis.IDENTITY, 0.2, false)
				_box(Vector3(foot.x, high + 0.13, z), Vector3(0.95, 0.26, 0.95), _stone)
			else:
				_snapped(foot, 6, 0.4, 0.38, 0.9 + part * 2.2, _pale.darkened(0.04), Basis.IDENTITY, 0.2, 0.5, float(i) * 2.0 + float(row))
	var spring: float = high + 0.26
	var seep := Vector3(-0.3, spring + 0.5, -0.75)
	match variant:
		0:
			_arch(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.75)), float(xs[0]) + 0.3, float(xs[1]) - 0.3, spring, spring + 0.55, spring + 1.0, 0.45, _stone)
			_haunch(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.75)), float(xs[1]) + 0.3, 1.0, 1.0, spring, spring + 0.55, spring + 1.0, 0.45, _stone.darkened(0.04))
		1:
			_haunch(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.75)), float(xs[0]) + 0.3, 1.0, 1.0, spring, spring + 0.55, spring + 1.0, 0.45, _stone)
			## The vault's rib from the back row to the front, at the open end.
			_arch(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(float(xs[0]), 0.0, 0.0)), -0.4, 0.45, spring, spring + 0.5, spring + 0.9, 0.45, _stone.darkened(0.04))
			seep = Vector3(float(xs[0]) + 0.75, spring + 0.5, -0.75)
		2:
			_arch(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(float(xs[0]), 0.0, 0.0)), -0.4, 0.45, spring, spring + 0.5, spring + 0.9, 0.45, _stone)
			_stump(Vector3(-0.6, level + 0.1, 0.1), Vector3(1.8, 0.6, 1.0), _stone.darkened(0.06), 0.4, Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.25))
			seep = Vector3(float(xs[0]), spring + 0.4, 0.95)
	_ribbon([seep, seep + Vector3(0.0, -1.6, 0.0), Vector3(seep.x, level, seep.z)], 0.5)
	## The Fracture, up through the water.
	var up := Vector3(-1.5 if variant != 2 else 0.6, level - 0.3, 0.1)
	for i in range(3 + wear):
		var lean := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(0.05, 0.4))
		_spike(up + Vector3(_rng.randf_range(-0.4, 0.4), 0.0, _rng.randf_range(-0.3, 0.5)), _rng.randf_range(0.3, 0.42), _rng.randf_range(2.0, 3.6), FRACTURE_BODY, lean, FRACTURE_EDGE.darkened(_rng.randf_range(0.0, 0.25)))
	_fracture(up + Vector3(0.3, 0.2, 0.4), 1.4, 4)
	_rubble(Vector3(-0.8, 0.0, 1.9), Vector2(1.8, 0.15), 4 + wear, _stone, 0.38)

func _build_breach() -> void:
	## A dam wall the Fracture has split (the deeper stretches): the dark crystal wedged in the
	## breach and the water coming through either side of it into the basin. The breach is at
	## the open end (0), at the middle (1), or nearer the rock with a second leak low in the
	## wall beside it (2).
	var high: float = 4.7
	var back: float = -0.7
	var face: float = back + 0.6
	var at: float = [-2.0, -1.2, -0.5][variant]
	var sill: float = 1.5
	var here := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, back))
	## The wall either side of the breach: a notch from its top down to the sill.
	_extrude(here, PackedVector2Array([Vector2(-3.3, _low), Vector2(-3.3, high * 0.5), Vector2(-3.0, high * 0.52), Vector2(-2.9, high * 0.72), Vector2(at - 1.0, high * 0.78), Vector2(at - 0.75, high * 0.9), Vector2(at - 0.3, sill), Vector2(at - 0.3, _low)]), 0.6, _pale)
	_extrude(here, PackedVector2Array([Vector2(at + 0.3, _low), Vector2(at + 0.3, sill), Vector2(at + 0.8, high), Vector2(at + 1.9, high * 0.96), Vector2(at + 1.9, _low)]), 0.6, _stone)
	_box(Vector3(at, (sill + _low) * 0.5, back), Vector3(0.62, sill - _low, 1.2), _shade)
	_masonry(at + 1.9, 3.4, back, 1.2, high * 0.94, _stone.darkened(0.03))
	var level: float = _basin(-3.0, 1.2, face, 1.3, 0.5, _stone)
	## The crystal in the breach.
	for i in range(3 + wear):
		var lean := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(0.04, 0.3))
		_spike(Vector3(at + _rng.randf_range(-0.15, 0.15), sill - 0.5, back - 0.3 + 0.3 * float(i)), _rng.randf_range(0.3, 0.42), high * _rng.randf_range(0.75, 1.08) - 0.25 * float(i), FRACTURE_BODY, lean, FRACTURE_EDGE.darkened(_rng.randf_range(0.0, 0.25)))
	_fracture(Vector3(at, sill, face), 1.4 + 0.3 * float(wear), 4)
	for side in [-1.0, 1.0]:
		_fall(Vector3(at + side * 0.5, sill + 0.5 + side * 0.2, face - 0.05), Vector3(side * 0.15, 0.0, 0.45), level, 0.55, Vector3.RIGHT)
	if variant == 2:
		_box(Vector3(-2.2, 2.3, face + 0.01), Vector3(0.7, 0.16, 0.04), _dark)
		_fall(Vector3(-2.2, 2.25, face), Vector3(0.0, 0.0, 0.5), level, 0.6, Vector3.RIGHT)
	## What the wall lost, in the basin.
	_stump(Vector3(at - 0.9, level + 0.15, face + 0.8), Vector3(1.3, 0.8, 0.9), _pale.darkened(0.05), 0.35, Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.2))
	_box(Vector3(at + 1.0, level + 0.1, face + 1.0), Vector3(0.9, 0.6, 0.7), _stone, Basis(Vector3.UP, -0.4) * Basis(Vector3.RIGHT, 0.3), 0.03)
	_crack(Vector3(at + 1.5, high * 0.9, face + 0.01), Vector3(at + 1.2, 1.0, face + 0.01), 0.08, Vector3(0, 0, 1))
	_rubble(Vector3(-1.0, 0.0, 1.85), Vector2(1.8, 0.15), 4 + wear, _stone, 0.4)

func _build_lock() -> void:
	## The great lock (a Warden's hall only; the works had one): its two gate piers, the sill
	## the leaves closed on and the keepers' wheel on the far pier, its rim broken. One leaf is
	## down in the lower pound and the other hangs from its top hinge (0), the leaves have burst
	## apart and the near pier has snapped (1), or the leaves are gone and the beam that crossed
	## the piers lies in the gap (2). The water comes over the sill.
	var green: Color = _verdigris()
	var timber: Color = _wood.lightened(0.14)
	var plank: Color = _wood.lightened(0.26)
	var high: float = 5.4
	var sill: float = 1.7
	var back: float = -0.55
	var near: float = -3.1
	var far: float = 0.5
	## The sill and the lock's floor behind it, the far wall on into the rock.
	_box(Vector3((near + far) * 0.5, (sill + _low) * 0.5, back), Vector3(far - near, sill - _low, 1.5), _stone, Basis.IDENTITY, 0.02)
	_masonry(far + 0.6, 3.8, back, 1.5, 4.2, _stone.darkened(0.03))
	for pier in [near, far]:
		var x: float = pier
		if variant == 1 and x == near:
			_stump(Vector3(x, (3.3 + _low) * 0.5, back), Vector3(1.15, 3.3 - _low, 1.8), _pale, 0.22)
			continue
		_taper(Vector3(x, _low, back), Vector2(1.25, 1.9), Vector3(x, high, back), Vector2(1.0, 1.6), _pale)
		_box(Vector3(x, high + 0.12, back), Vector3(1.24, 0.24, 1.84), _stone)
	var level: float = _basin(near + 0.3, far + 0.9, back + 0.75, 1.3, 0.55, _stone)
	var leaf := Vector3(1.5, 3.0, 0.24)
	var middle: float = (near + far) * 0.5
	var gap: float = 1.3
	var pour: float = middle
	match variant:
		0:
			## The near leaf, down across the sill into the pound.
			var down := Transform3D(Basis(Vector3.UP, 0.15) * Basis(Vector3.RIGHT, 1.15), Vector3(near + 1.4, sill - 0.5, back + 1.4))
			_gate_leaf(down, leaf, plank, green)
			var hung := Transform3D(Basis(Vector3.UP, -0.5) * Basis(Vector3.BACK, -0.14), Vector3(far - 1.2, sill + 1.6, back + 0.5))
			_gate_leaf(hung, leaf, plank, green)
			gap = 1.7
			pour = near + 1.5
		1:
			_gate_leaf(Transform3D(Basis(Vector3.BACK, 0.13), Vector3(middle - 0.95, sill + 1.45, back)), leaf, plank, green)
			_gate_leaf(Transform3D(Basis(Vector3.BACK, -0.1), Vector3(middle + 0.95, sill + 1.5, back)), leaf, plank, green)
			gap = 0.7
			_stump(Vector3(near + 0.9, level + 0.3, back + 1.5), Vector3(2.0, 0.9, 1.0), _pale.darkened(0.05), 0.3, Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, 0.15))
		2:
			_gate_leaf(Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, PI * 0.5 - 0.06), Vector3(middle - 0.3, level + 0.05, back + 1.5)), leaf, plank, green)
			_rod(Vector3(far - 0.2, high + 0.4, back), Vector3(near + 0.7, sill + 0.3, back + 0.5), 0.46, timber)
			gap = 2.3
			pour = middle + 0.1
	## The upper pound still stands behind the gates, and comes through where they gave way.
	var head: float = sill + [2.3, 2.7, 1.9][variant]
	_pool(near + 0.6, far - 0.6, back - 0.75, back - 0.05, head - 0.03)
	_fall(Vector3(pour, head, back + 0.1), Vector3(0.0, 0.0, 0.95), level, gap, Vector3.RIGHT)
	if variant != 2:
		_rod(Vector3(near - 0.3, high + 0.4, back), Vector3(near + 1.6, high + 0.4, back), 0.46, timber)
		_rod(Vector3(near + 1.6, high + 0.4, back), Vector3(near + 2.4, high - 0.9, back + 0.2), 0.46, timber.darkened(0.06))
	## The keepers' wheel on the far pier's face, a length of its rim on the floor under it.
	var hub := Vector3(far, 3.3, back + 1.05)
	_ring(hub, Basis.IDENTITY, 8, 1.4, 1.14, 0.11, _iron.lightened(0.25), [1, 2] if variant != 1 else [5, 6], green)
	for spoke in range(4):
		_box(hub, Vector3(2.4, 0.15, 0.15), _iron.lightened(0.15), Basis(Vector3.BACK, PI * 0.25 * float(spoke) + 0.2))
	_prism(hub - Vector3(0.0, 0.0, 0.4), 8, 0.28, 0.28, 0.62, green, Basis(Vector3.RIGHT, PI * 0.5), 0.0, true, true)
	_box(Vector3(far + 0.5, level + 0.25, back + 1.5), Vector3(1.1, 0.26, 0.24), _iron.lightened(0.25), Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.5))
	_rod(hub + Vector3(-1.0, 1.0, 0.0), Vector3(middle + 0.6, high + 0.2, back + 0.1), 0.1, _iron.lightened(0.25))
	_crack(Vector3(far + 0.1, high - 0.4, back + 0.86), Vector3(far - 0.1, sill + 0.4, back + 0.86), 0.08, Vector3(0, 0, 1))
	_rubble(Vector3(middle, 0.0, 1.9), Vector2(1.8, 0.15), 4 + 2 * wear, _stone, 0.42)
	if wear >= 1:
		_fracture(Vector3(near + 0.7, level - 0.2, back + 1.2), 1.5 + 0.5 * float(wear), 4 + 2 * wear)
	if wear >= 2:
		_fracture(Vector3(far - 0.6, sill + 0.2, back + 0.5), 1.8, 5)

func _gate_leaf(place: Transform3D, size: Vector3, plank: Color, strap: Color) -> void:
	## One leaf of the lock's gate: planks, two bronze straps across them and a brace. `place`
	## stands its middle.
	_box(place.origin, size, plank, place.basis, 0.02)
	for at in [-0.3, 0.3]:
		_box(place * Vector3(0.0, size.y * float(at), 0.0), Vector3(size.x + 0.06, 0.2, size.z + 0.08), strap, place.basis)
	_rod(place * Vector3(- size.x * 0.42, - size.y * 0.4, size.z * 0.6), place * Vector3(size.x * 0.42, size.y * 0.4, size.z * 0.6), 0.12, plank.lightened(0.15))
