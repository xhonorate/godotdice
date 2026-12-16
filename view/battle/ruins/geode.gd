extends "res://view/battle/ruins.gd"
## The Hollow: the vault and the throne. Its set pieces, cut with the kit ruins.gd holds (which
## also finds each its place). A piece is cut in its own space: x along it with +x toward the
## vault's wall and -x toward the middle of the room, y up from its base, z toward the party.
##
## Round 2 (December 16, 2026, the owner's marks: "Vault looks very weird and out of place. Other
## things could use more cracks and breaks, rather than being whole. I would expect the throne to
## be missing chunks or fractured"): the vault's door and the throne are kept for a Warden's hall,
## each in a broken length of the hall it stood in. The ordinary rooms get the treasury's
## architecture, which can repeat: its niched walls, its arcade, its gate, its strongroom's
## shelving and its fallen vaulting, every length of it broken. The gold is what the strippers
## left: a length of a band, a spill of coin. A wall piece's wall end is in the rock and under the
## heap, so what a piece is about stands in its open half (x below about 0).

const SET: Dictionary = {
	"vault": {"half": Vector2(4.2, 2.0), "tall": 6.0, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall", "only": "warden"},
	"dais": {"half": Vector2(4.2, 2.3), "tall": 6.0, "big": 1.15, "bury": 0.6, "shadow": true, "where": "wall", "only": "warden"},
	"treasury": {"half": Vector2(4.0, 1.5), "tall": 5.6, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall"},
	"arcade": {"half": Vector2(4.0, 1.6), "tall": 5.6, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall"},
	"gate": {"half": Vector2(3.9, 1.6), "tall": 5.4, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall"},
	"strongroom": {"half": Vector2(3.8, 1.7), "tall": 5.0, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall"},
	"rib": {"half": Vector2(2.2, 1.2), "tall": 1.8, "big": 1.1, "bury": 0.85, "shadow": true, "where": "floor"},
	"rupture": {"half": Vector2(3.9, 1.8), "tall": 5.8, "big": 1.2, "bury": 0.6, "shadow": true, "where": "wall", "from": 1},
	"cavein": {"half": Vector2(2.3, 1.3), "tall": 2.2, "big": 1.1, "bury": 0.85, "shadow": true, "where": "floor", "from": 1},
}

## The gold that is left, in its two tones.
const GOLD := Color("ffd060")
const GOLD_DEEP := Color("f0b040")

func _pieces() -> Dictionary:
	return SET

# --- the vault's door: the Warden's hall only ------------------------------------------------------

func _build_vault() -> void:
	## The vault's door, in the face of the strongroom it closed: a wall of great blocks run on
	## into the rock, the door's frame of eight flats in it, and the opening dark. The door is off
	## its hinges: slid out and fallen back against the face (0), slumped across the opening (1),
	## or broken across, its two halves down by the opening (2).
	## Of the gold that banded it a length or two is left.
	var at := Vector2(-1.75, 2.65)
	var r: float = 1.55
	var z0: float = -0.65
	var front: float = z0 + 0.6
	var sill: float = at.y - r * 0.9239
	## The face: broken low at the room's end, high over the door, on into the rock.
	var low: float = float([2.6, 1.9, 3.4][variant]) - 0.4 * float(wear)
	var tops: Array = []
	for h in [[5.3, 5.9, 5.6, 4.6, 4.2], [5.8, 5.2, 5.0, 4.8, 4.0], [5.0, 5.6, 5.9, 5.0, 4.4]][variant]:
		tops.append(maxf(float(h) - 0.25 * float(wear), at.y + r + 0.35))
	var outline: Array = _courses(-4.2, -3.55, [low, low + 0.5]) + _courses(-3.55, 4.2, tops)
	_facade(z0, 0.6, outline, [[at.x, r, at.y, 0.0, 2]], _stone)
	_wing(4.2, 4.6, 1.2, _stone.darkened(0.05), z0, 3.0)
	_crack(Vector3(0.6, at.y + r + 0.3, front), Vector3(1.1, 1.6, front), 0.05, Vector3.BACK)
	## The opening dark behind the seat the door closed on, and the sill it stood on.
	_box(Vector3(at.x, at.y, z0 - 0.42), Vector3(r * 2.0, r * 2.0, 0.05), _dark)
	_ring(Vector3(at.x, at.y, z0 - 0.12), Basis.IDENTITY, 8, r + 0.02, r - 0.24, 0.22, _dark.lightened(0.1))
	_box(Vector3(at.x, (sill + _low) * 0.5, z0 + 0.12), Vector3(r * 0.766 + 0.02, sill - _low, 1.44), _pale, Basis.IDENTITY, 0.01)
	## The frame: eight flats of dressed stone round it, a length knocked out by the room's seed.
	var skip: Array = ([[2], [], [0]][variant] as Array).duplicate()
	if wear >= 1:
		skip.append([7, 3, 2][variant])
	_ring(Vector3(at.x, at.y, front + 0.1), Basis.IDENTITY, 8, r + 0.5, r - 0.03, 0.2, _pale, skip, _stone)
	## Its steps, heaved, and the pilasters either side, the room's one broken low.
	var step_top: float = 0.5
	_box(Vector3(at.x - 0.3, (step_top + _low) * 0.5, front + 0.75), Vector3(3.8, step_top - _low, 1.3), _stone, Basis(Vector3.BACK, 0.03 * float(wear)) * Basis(Vector3.RIGHT, -0.02 - 0.02 * float(wear)), 0.015)
	for side in [-1.0, 1.0]:
		var x: float = at.x + float(side) * (r + 0.65)
		var high: float = (low + 0.3) if float(side) < 0.0 else (5.4 - 0.3 * float(wear))
		_stump(Vector3(x, (high + _low) * 0.5, front + 0.2), Vector3(0.6, high - _low, 0.5), _pale, 0.3 if float(side) < 0.0 else 0.12)
	## The cornice over it, a length of it down; under it a band of gold, one length left.
	var y: float = at.y + r + 0.65
	var lengths: Array = [[-3.55, -2.3], [-2.3, -0.9], [-0.9, 0.5], [0.5, 1.7]]
	var fell: int = [1, 2, 0][variant]
	for i in range(lengths.size()):
		var x0: float = lengths[i][0]
		var x1: float = lengths[i][1]
		if i == fell or (wear >= 2 and i == 3 - fell):
			continue
		_box(Vector3((x0 + x1) * 0.5, y + 0.2, front + 0.18), Vector3(x1 - x0 - 0.05, 0.4, 0.36), _pale, Basis(Vector3.BACK, _rng.randf_range(-0.03, 0.03)), 0.015)
	_band(-3.55, 1.7, y - 0.08, front, 0.14, [[2], [0], [3]][variant], 4)
	var ground: float = _drop(at.x - 0.3, front + 1.9)
	var lies := Vector3(at.x - 1.9 + 1.2 * float(fell), _drop(at.x - 1.9 + 1.2 * float(fell), front + 2.3) + 0.2, front + 2.3)
	_box(lies, Vector3(1.3, 0.4, 0.36), _pale, Basis(Vector3.UP, 0.6) * Basis(Vector3.BACK, 0.25), 0.02)
	## The hinge it hung on, torn: its lugs on the frame's room side, a pin bent out of one.
	var iron: Color = _iron.lightened(0.3)
	for k in [-1.0, 1.0]:
		var lug := Vector3(at.x - r * 0.98, at.y + float(k) * 0.8, front + 0.38)
		if float(k) > 0.0:
			_box(lug, Vector3(0.36, 0.42, 0.34), iron)
			_rod(lug, lug + Vector3(-0.15, -0.55, 0.45), 0.1, iron.lightened(0.1))
		else:
			_stump(lug, Vector3(0.36, 0.42, 0.34), iron, 0.6)
	## The door.
	match variant:
		0:
			## Slid out and fallen back against the face, its foot on the floor before the steps.
			_lay(Transform3D(Basis(Vector3.UP, 0.18) * Basis(Vector3.RIGHT, -0.6) * Basis(Vector3.BACK, 0.1), Vector3(at.x - 0.3, _drop(at.x - 0.3, front + 2.2) + 1.22, front + 1.35)))
			_door(0, [5])
			_stand()
		1:
			## Slumped across the opening, on the sill and the steps, toward the room.
			_lay(Transform3D(Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, -0.14), Vector3(at.x - 0.95, step_top + 1.55, front + 0.7)))
			_door(0, [1, 6])
			_stand()
		2:
			## Broken across: the lower half stood on its edge against the face by the opening,
			## the upper down on the steps.
			_lay(Transform3D(Basis(Vector3.UP, -0.25) * Basis(Vector3.BACK, -0.1) * Basis(Vector3.RIGHT, -0.16), Vector3(at.x + 1.15, step_top + 1.42, front + 0.75)))
			_door(-1, [5])
			_stand()
			_lay(Transform3D(Basis(Vector3.UP, 0.45) * Basis(Vector3.RIGHT, -1.05), Vector3(at.x - 1.3, maxf(ground, step_top) + 0.25, front + 2.0)))
			_door(1, [1])
			_stand()
	## The rock over its wall end, and what fell.
	_lump(Vector3(2.6, 5.2, z0 - 0.2), 2.0, _rough, Vector3(1.4, 0.8, 1.0), 0.28)
	_lump(Vector3(3.8, 2.8, z0 + 0.6), 1.6, _rough.darkened(0.05), Vector3(1.0, 1.2, 0.9), 0.28)
	_rubble(Vector3(-3.2, 0.0, front + 1.5), Vector2(0.9, 0.6), 5, _stone, 0.45)
	if wear >= 1:
		_fracture(Vector3(at.x + r + 0.4, 1.1, front + 0.4), 1.5, 4 + wear)
	if wear >= 2:
		## Grown out of the dark of the opening.
		_fracture(Vector3(at.x + 0.5, at.y + 0.6, z0), 2.0, 5)

func _door(part: int, kept: Array) -> void:
	## The vault's door about its middle, its face toward +z: eight flats of iron, the bolts that
	## shot from its rim into the frame (one sheared off), the wheel that threw them, and the band
	## round its face, gold in the lengths `kept` and prised off to the iron in the rest. `part`
	## 0 is the whole door, 1 its upper half, -1 its lower, broken across.
	var rd: float = 1.62
	var iron: Color = _iron.lightened(0.3)
	var corners: Array = []
	for k in range(8):
		var angle: float = deg_to_rad(22.5 + 45.0 * float(k))
		corners.append(Vector2(cos(angle), sin(angle)) * rd)
	var seam: Array = [Vector2(- rd * 0.9239, 0.04), Vector2(- rd * 0.45, -0.16), Vector2(rd * 0.05, 0.14), Vector2(rd * 0.5, -0.12), Vector2(rd * 0.9239, 0.06)]
	var outline: Array = corners
	var lengths: Array = range(8)
	if part > 0:
		outline = corners.slice(0, 4) + seam
		lengths = [0, 1, 2]
	elif part < 0:
		var under: Array = seam.duplicate()
		under.reverse()
		outline = corners.slice(4, 8) + under
		lengths = [4, 5, 6]
	_extrude(Transform3D.IDENTITY, PackedVector2Array(outline), 0.26, iron)
	var bare: Array = []
	var gilt: Array = []
	for i in range(8):
		if not lengths.has(i) or kept.has(i):
			bare.append(i)
		if not lengths.has(i) or not kept.has(i):
			gilt.append(i)
	_ring(Vector3(0.0, 0.0, 0.28), Basis.IDENTITY, 8, rd * 0.84, rd * 0.7, 0.03, iron.darkened(0.25), bare)
	_gold()
	_ring(Vector3(0.0, 0.0, 0.3), Basis.IDENTITY, 8, rd * 0.84, rd * 0.7, 0.04, GOLD, gilt, GOLD_DEEP)
	_tool = _solid
	for k in range(8):
		var angle: float = TAU * float(k) / 8.0
		var s: float = sin(angle)
		if (part > 0 and s < 0.2) or (part < 0 and s > -0.2) or k == (variant * 3 + 1) % 8:
			continue
		_prism(Vector3(cos(angle), s, 0.0) * rd * 0.8, 6, 0.12, 0.12, rd * 0.12 + 0.3, iron.lightened(0.15), Basis(Vector3.BACK, angle - PI * 0.5), 0.0, true)
	## The wheel on its hub, a spoke snapped; a half keeps the stub of the hub.
	var hub := Vector3(0.0, 0.0, 0.26)
	_prism(hub, 6, 0.26, 0.22, 0.3, iron.darkened(0.1), Basis(Vector3.RIGHT, PI * 0.5), 0.0, true)
	if part == 0:
		for spoke in range(3):
			if spoke == 1 and variant != 1:
				continue
			_box(hub + Vector3(0.0, 0.0, 0.36), Vector3(1.5, 0.1, 0.1), iron.lightened(0.1), Basis(Vector3.BACK, PI / 3.0 * float(spoke) + 0.3))
		_ring(hub + Vector3(0.0, 0.0, 0.36), Basis.IDENTITY, 6, 0.8, 0.66, 0.05, iron.lightened(0.1), [2] if variant != 1 else [])

# --- the throne: the Warden's hall only ------------------------------------------------------------

func _build_dais() -> void:
	## Where the king held court: the throne on its three steps, before the tall pointed recess of
	## its apse between two columns. The steps have heaved and split, a block of the lowest gone;
	## the throne is split down its back and one half has come away, an arm is broken off and
	## lies on the steps, and its crest has fallen before it. The gold on it is worn to what is left.
	var cx: float = -1.9
	var z0: float = -1.85
	var face: float = z0 + 0.4
	## The apse wall, on into the rock, and the recess the throne stood in.
	var lo: Array = [[2.6], [3.6], [1.8]][variant]
	var tops: Array = []
	for h in [[5.9, 5.6, 5.8, 4.6, 4.0], [5.6, 6.0, 5.7, 4.8, 4.0], [6.1, 5.7, 5.6, 4.5, 4.0]][variant]:
		tops.append(maxf(float(h) - 0.25 * float(wear), 5.5))
	var span: float = 1.5
	_facade(z0, 0.4, _courses(-4.2, -3.75, lo) + _courses(-3.75, 4.2, tops), [[cx, span, 3.3, 1.8, 1]], _stone)
	_box(Vector3(cx, 2.6, z0 - 0.25), Vector3(span * 2.0 + 0.1, 5.0, 0.05), _dark)
	_frame(face + 0.08, cx, span, 3.3, 1.8, 0.3, 0.1, _pale, 1.0, [[], [], [0]][variant])
	_wing(4.2, 4.4, 0.8, _stone.darkened(0.05), z0, 3.0)
	_band(-0.4, 2.4, 2.9, face, 0.14, [[1], [0], []][variant], 3)
	_crack(Vector3(-0.3, 4.6, face), Vector3(0.2, 1.6, face), 0.05, Vector3.BACK)
	## The columns that flanked it: one snapped, one standing to the rock, a band at its neck.
	for side in [-1.0, 1.0]:
		var x: float = cx + float(side) * 2.0
		var foot := Vector3(x, 0.72, z0 + 0.85)
		var snapped: bool = (float(side) < 0.0) != (variant == 1)
		if snapped:
			_snapped(foot, 8, 0.34, 0.32, float([1.9, 1.3, 2.4][variant]) - 0.3 * float(wear), _pale, Basis.IDENTITY, PI / 8.0, 0.6, PI if float(side) < 0.0 else 0.0)
		else:
			_shaft(foot, 8, 0.34, 0.3, 3.4, _pale, 3, Basis.IDENTITY, PI / 8.0, false)
			_prism(foot + Vector3(0.0, 3.4, 0.0), 8, 0.3, 0.5, 0.35, _stone, Basis.IDENTITY, PI / 8.0)
			_gold()
			_prism(foot + Vector3(0.0, 3.2, 0.0), 8, 0.34, 0.34, 0.16, GOLD_DEEP, Basis.IDENTITY, PI / 8.0, false)
			_tool = _solid
	## The three steps, each split into blocks and heaved; a block of the lowest gone.
	var heave: float = 0.04 * (1.0 + 0.8 * float(wear))
	var tiers: Array = [[5.4, 3.6, 0.25], [4.6, 2.7, -0.15], [3.0, 2.0, -0.55]]
	var splits: Array = [[0.0, 0.3, 0.64, 1.0], [0.0, 0.47, 1.0], [0.0, 1.0]]
	var gap: int = [0, 2, 1][variant]
	var gap_x: float = cx
	for t in range(3):
		var wide: float = tiers[t][0]
		var deep: float = tiers[t][1]
		var zc: float = tiers[t][2]
		var top: float = 0.36 * float(t + 1)
		var cuts: Array = splits[t]
		for p in range(cuts.size() - 1):
			var x0: float = cx - wide * 0.5 + wide * float(cuts[p])
			var x1: float = cx - wide * 0.5 + wide * float(cuts[p + 1])
			if t == 0 and p == gap:
				gap_x = (x0 + x1) * 0.5
				_rubble(Vector3(gap_x, 0.0, zc + deep * 0.3), Vector2((x1 - x0) * 0.4, 0.5), 4, _pale, 0.45)
				continue
			var lift: float = 0.0 if t == 2 else _rng.randf_range(-0.05, 0.08) * (1.0 + float(wear))
			var tilt := Basis(Vector3.BACK, _rng.randf_range(- heave, heave)) * Basis(Vector3.RIGHT, _rng.randf_range(- heave, heave))
			_box(Vector3((x0 + x1) * 0.5, (top + lift + _low) * 0.5, zc), Vector3(x1 - x0 - 0.06, top + lift - _low, deep), _pale if t % 2 == 0 else _stone, tilt, 0.012)
	_crack(Vector3(cx + 0.9, 0.72, 1.2), Vector3(cx + 1.3, 0.2, 2.06), 0.05, Vector3.UP)
	## The throne, on the top step (in its own place: x across it, y up from the step, z toward
	## its front). In the third way of it the step under it has heaved and tipped it.
	var gone: float = [-1.0, 1.0, -1.0][variant]
	_lay(Transform3D(Basis(Vector3.BACK, float([0.0, 0.0, -0.08][variant])) * Basis(Vector3.RIGHT, float([0.0, 0.0, 0.06][variant])), Vector3(cx, 1.08, -0.4)))
	_stump(Vector3(0.0, 0.45, 0.05), Vector3(1.9, 0.9, 1.2), _stone, 0.2)
	_box(Vector3(0.0, 0.08, -0.25), Vector3(2.2, 0.16, 1.9), _pale)
	## Its back, split down the middle: one half stands, the other has come away from it.
	var high: float = 3.1 if variant != 2 else 2.2
	for side in [-1.0, 1.0]:
		var foot := Vector3(float(side) * 0.64, 0.0, -0.7)
		var tip := Basis.IDENTITY
		if float(side) == gone:
			tip = Basis(Vector3.BACK, - float(side) * 0.17) if variant != 1 else Basis(Vector3.RIGHT, -0.2) * Basis(Vector3.BACK, - float(side) * 0.08)
		_stump(foot + tip * Vector3(0.0, high * 0.5, 0.0), Vector3(1.2, high, 0.44), _pale, 0.14 if float(side) != gone else 0.3, tip)
		if float(side) != gone:
			_crack(Vector3(float(side) * 0.8, high - 0.2, -0.47), Vector3(float(side) * 0.38, 0.9, -0.47), 0.045, Vector3.BACK)
			## What is left of the gold that bordered it: its outer edge, and a band across.
			_gold()
			_box(Vector3(float(side) * 1.14, high * 0.42, -0.47), Vector3(0.08, high * 0.7, 0.04), GOLD_DEEP)
			_box(Vector3(float(side) * 0.78, high * 0.78, -0.47), Vector3(0.68, 0.08, 0.04), GOLD)
			_tool = _solid
	_box(Vector3(0.0, high * 0.5, -0.7), Vector3(0.05, high, 0.38), _dark)
	_gold()
	_box(Vector3(- gone * 0.35, 0.86, 0.66), Vector3(0.9, 0.06, 0.04), GOLD_DEEP)
	_tool = _solid
	## The arms: one whole, a strip of gold left on it; of the other the stub.
	for side in [-1.0, 1.0]:
		var x: float = float(side) * 1.08
		if float(side) == gone:
			_stump(Vector3(x, 0.3, 0.0), Vector3(0.4, 0.6, 1.2), _pale, 0.55)
		else:
			_stump(Vector3(x, 0.7, 0.0), Vector3(0.4, 1.4, 1.2), _pale, 0.08)
			_gold()
			_box(Vector3(x, 1.38, 0.3), Vector3(0.42, 0.05, 0.5), GOLD)
			_tool = _solid
	_stand()
	## The arm that broke off, on the steps.
	var arm_x: float = cx + gone * 1.7
	_lay(Transform3D(Basis(Vector3.UP, 0.5 * gone) * Basis(Vector3.BACK, PI * 0.5 - 0.15), Vector3(arm_x, 0.72 + 0.2, 0.75)))
	_stump(Vector3.ZERO, Vector3(0.38, 1.1, 1.1), _pale, 0.3)
	_stand()
	## The crest, fallen before the steps: a pointed gable with a corner off, its gold inlay cracked.
	var crest: Array = [Vector2(-1.15, 0.0), Vector2(0.95, 0.0), Vector2(1.05, 0.22), Vector2(0.12, 1.0), Vector2(-0.12, 0.98), Vector2(-0.35, 0.72), Vector2(-0.62, 0.62)]
	var inlay: Array = [Vector2(-0.7, 0.1), Vector2(0.62, 0.1), Vector2(0.05, 0.66), Vector2(-0.22, 0.48)]
	var lie := Vector3(cx - gone * 1.1, _drop(cx - gone * 1.1, 2.4), 2.35)
	var lean: Basis = [Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, -0.62), Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, -0.7) * Basis(Vector3.BACK, 0.3), Basis(Vector3.UP, 0.15) * Basis(Vector3.RIGHT, -1.2)][variant]
	_lay(Transform3D(lean, lie + Vector3(0.0, 0.1, 0.0)))
	_extrude(Transform3D.IDENTITY, PackedVector2Array(crest), 0.2, _pale)
	_gold()
	_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.21)), PackedVector2Array(inlay), 0.02, GOLD)
	_tool = _solid
	_crack(Vector3(0.3, 0.1, 0.24), Vector3(0.05, 0.6, 0.24), 0.04, Vector3.BACK)
	_stand()
	## What fell, and the rock over its wall end.
	_rubble(Vector3(cx - 0.3, 0.0, 2.6), Vector2(2.0, 0.4), 5, _pale, 0.4)
	_lump(Vector3(2.6, 4.6, z0), 2.0, _rough, Vector3(1.3, 0.9, 1.0), 0.28)
	_lump(Vector3(3.6, 2.2, z0 + 1.0), 1.6, _rough.darkened(0.05), Vector3(1.0, 1.1, 1.0), 0.28)
	if wear >= 1:
		_fracture(Vector3(gap_x, 0.2, 1.4), 1.4, 4 + wear)
	if wear >= 2:
		## Up through the recess behind the throne.
		_fracture(Vector3(cx + 0.7, 1.6, z0 + 0.3), 2.2, 5)

# --- the treasury's wall ---------------------------------------------------------------------------

func _build_treasury() -> void:
	## A length of the treasury's wall: tall pointed niches in a row, where its treasures stood on
	## show, now empty, and a band of gold along it at their springing, prised off but for a
	## length or two. A niche has burst open with the wall over it (or, the third way, the wall's
	## top has come down before it), the wall breaks down toward the room, and the rock has its end.
	var z0: float = -0.6
	var spring: float = 2.35
	var rise: float = 1.05
	var crown: float = spring + rise
	var wide: float = 0.5
	var sill: float = 0.85
	var niches: Array = [[-2.8, -1.4, 0.0], [-2.5, -1.1, 0.3], [-2.8, -1.4, 0.0]][variant]
	## Which niche has burst, its head gone with the wall over it (none in the second way).
	var burst: int = [0, -1, 1][variant]
	## The back of the niches, a wall of its own behind the face, darker; low where it burst.
	var behind: Array = [
		_courses(-4.0, -2.3, [1.5, 2.3]) + _courses(-2.3, 4.0, [3.7, 3.9, 3.6]),
		_courses(-4.0, -3.25, [1.3]) + _courses(-3.25, 4.0, [3.8, 3.7, 3.9, 3.6]),
		_courses(-4.0, -3.4, [2.4]) + _courses(-3.4, -1.9, [3.7]) + _courses(-1.9, -0.9, [2.2]) + _courses(-0.9, 4.0, [3.8, 3.6, 3.6]),
	][variant]
	_facade(z0 - 0.2, 0.2, behind, [], _shade.darkened(0.12))
	## The face, in lengths: [from, to, its niches, where its broken end stops].
	var parts: Array = [
		[[-4.0, -3.3, [], -3.3], [-2.3, 4.0, [1, 2], -2.3]],
		[[-3.25, 4.0, [0, 1, 2], -3.25]],
		[[-4.0, -1.9, [0], -3.42], [-0.9, 4.0, [2], -0.9]],
	][variant]
	var gilt: bool = true
	for part in parts:
		var x0: float = part[0]
		var x1: float = part[1]
		var inside: Array = part[2]
		var edge: float = part[3]
		var outline: Array = []
		if edge > x0 + 0.05:
			outline = _courses(x0, edge, [maxf(_rng.randf_range(1.1, 1.8) - 0.3 * float(wear), 0.7), maxf(_rng.randf_range(1.8, 2.6) - 0.3 * float(wear), 1.0)])
		if x1 > edge + 0.05:
			var heights: Array = []
			for i in range(maxi(1, int(round((x1 - edge) / 1.4)))):
				heights.append(maxf(_rng.randf_range(3.9, 4.6) - 0.25 * float(wear), crown + 0.55))
			outline += _courses(edge, x1, heights)
		var holes: Array = []
		for n in inside:
			holes.append([float(niches[n]), wide, spring, rise, 1])
		_facade(z0 + 0.25, 0.25, outline, holes, _stone)
		for n in inside:
			_box(Vector3(float(niches[n]), (sill + _low) * 0.5, z0 + 0.25), Vector3(wide * 2.0 + 0.02, sill - _low, 0.5), _stone)
			_box(Vector3(float(niches[n]), sill + 0.05, z0 + 0.3), Vector3(wide * 2.0 + 0.16, 0.1, 0.66), _pale)
		for k in range(inside.size() - 1):
			## A pilaster on the pier between two niches.
			var x: float = (float(niches[inside[k]]) + float(niches[inside[k + 1]])) * 0.5
			_stump(Vector3(x, (0.45 + crown + 0.2) * 0.5, z0 + 0.57), Vector3(0.3, crown + 0.2 - 0.45, 0.16), _pale, 0.06)
		if not inside.is_empty():
			## The band over the niches' heads: a length of it left gold, in the first length only.
			var from: float = maxf(x0, edge) + 0.05
			var to: float = minf(x1, 3.4)
			_band(from, to, crown + 0.25, z0 + 0.5, 0.14, [1] if gilt else [], maxi(1, int(round((to - from) / 1.2))))
			gilt = false
	if burst < 0:
		## The open end, before the first niche: only the stub of the face.
		_stump(Vector3(-3.6, (1.6 + _low) * 0.5, z0 + 0.25), Vector3(0.7, 1.6 - _low, 0.5), _stone, 0.4)
	else:
		## The burst niche: its sill split, the rock behind it through the back, its head lying
		## before it.
		var x: float = float(niches[burst])
		_stump(Vector3(x, (sill + _low) * 0.5, z0 + 0.25), Vector3(wide * 2.0, sill - _low, 0.5), _stone, 0.5)
		_lump(Vector3(x + 0.2, 2.1, z0 - 0.7), 0.9, _rough, Vector3(1.0, 1.3, 0.8), 0.3)
		_lay(Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, -1.25), Vector3(x - 0.5, _drop(x - 0.5, 1.2) + 0.25, 1.2)))
		_frame(0.0, 0.0, wide, 0.0, rise, 0.32, 0.22, _stone, -0.4, [])
		_stand()
	_box(Vector3(0.0, (0.45 + _low) * 0.5, z0 + 0.62), Vector3(8.0, 0.45 - _low, 0.25), _pale, Basis.IDENTITY, 0.012)
	_crack(Vector3(float(niches[2]) + 0.7, 3.4, z0 + 0.5), Vector3(float(niches[2]) + 1.0, 1.2, z0 + 0.5), 0.05, Vector3.BACK)
	## The rock over its wall end, and what fell.
	_wing(4.0, 4.0, 0.9, _stone.darkened(0.05), z0, 3.0)
	_lump(Vector3(2.8, 4.0, z0), 1.8, _rough, Vector3(1.3, 0.9, 1.0), 0.28)
	_rubble(Vector3(-2.4, 0.0, 1.0), Vector2(1.4, 0.5), 6, _stone, 0.42)
	if variant == 2:
		## The wall's top, come down in a slab before it.
		_box(Vector3(-3.3, _drop(-3.3, 1.1) + 0.3, 1.1), Vector3(1.8, 0.5, 0.9), _stone, Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, 0.35) * Basis(Vector3.RIGHT, 0.2), 0.03)
	_coins(Vector3(-1.6, 0.0, 1.0), Vector2(1.0, 0.4), 3 + wear)
	if wear >= 1:
		var x: float = float(niches[1 if burst != 1 else 2])
		_fracture(Vector3(x, sill + 0.4, z0 + 0.1), 1.5, 4 + wear)
	if wear >= 2:
		_fracture(Vector3(-2.6, _drop(-2.6, 0.9) + 0.2, 0.9), 1.4, 4)

# --- the arcade ------------------------------------------------------------------------------------

func _build_arcade() -> void:
	## A length of the arcade round the treasury's court: pointed arches on eight sided columns,
	## the wall over them broken, a band of gold at each column's neck where it was not prised off,
	## and the aisle behind it dark. Toward the room it has fallen: the room's end column snapped
	## and the arch it carried down in pieces (0); the end column gone and the arch's ring lying
	## against its stump (1); the end of it come away from the rest and leaning out (2).
	var z0: float = -0.3
	var cols: Array = [-3.5, -1.6, 0.3, 2.2]
	var spring: float = 2.2
	var rise: float = 1.2
	var wide: float = 0.62
	## The aisle's back wall, behind, broken off where the arcade is.
	var aisle: float = -3.9 if variant == 2 else -2.4
	_facade(z0 - 1.5, 0.25, _courses(aisle, aisle + 0.7, [1.6 - 0.3 * float(wear), 2.6]) + _courses(aisle + 0.7, 4.0, [3.6, 4.0, 3.8]), [], _shade.darkened(0.2))
	## The arcade: its wall from the first column that stands, the arches cut in it.
	var start: int = 1 if variant != 2 else 0
	var x0: float = float(cols[start]) - 0.3
	var holes: Array = []
	for i in range(start, cols.size() - 1):
		holes.append([(float(cols[i]) + float(cols[i + 1])) * 0.5, wide, spring, rise, 1])
	var heights: Array = []
	for h in [[4.0, 4.5, 4.2, 3.9], [3.8, 4.3, 4.4, 3.9], [4.2, 3.9, 4.5, 4.2, 3.9]][variant]:
		heights.append(maxf(float(h) - 0.25 * float(wear), spring + rise + 0.35))
	if variant == 2:
		## (The room's end, come away: a wall of its own, leaning out from its foot.)
		_lay(Transform3D(Basis(Vector3.BACK, 0.1 + 0.04 * float(wear)) * Basis(Vector3.RIGHT, 0.05), Vector3(-2.55, _low, z0)))
		_facade(0.0, 0.2, _courses(-1.3, 0.85, [spring + rise + 0.4 - _low, spring + rise + 0.9 - _low]), [[0.0, wide, spring - _low, rise, 1]], _stone, 0.0)
		_stand()
		_box(Vector3(-1.62, 2.0, z0), Vector3(0.06, 4.0, 0.44), _dark)
		x0 = -1.6
		holes = holes.slice(1)
		heights = heights.slice(1)
	_facade(z0, 0.2, _courses(x0, 4.0, heights), holes, _stone)
	_box(Vector3(0.8, (0.3 + _low) * 0.5, z0), Vector3(6.4, 0.3 - _low, 0.9), _pale, Basis.IDENTITY, 0.012)
	## The columns before the piers, a band at each neck: gold where it is left, else its bed.
	var gilt: int = [2, 1, 1][variant]
	for i in range(cols.size()):
		var x: float = cols[i]
		var foot := Vector3(x, _drop(x, z0 + 0.1) - 0.3, z0 + 0.12)
		var shaft: float = maxf(spring - 1.06 - foot.y, 0.3)
		if i == 0 and variant != 2:
			## The room's end column, snapped (or only its base left).
			_box(Vector3(x, foot.y + 0.3, foot.z), Vector3(0.95, 0.6, 0.95), _pale, Basis.IDENTITY, 0.015)
			if variant == 0:
				_snapped(foot + Vector3(0.0, 0.6, 0.0), 8, 0.36, 0.35, 1.5 - 0.3 * float(wear), _pale, Basis.IDENTITY, PI / 8.0, 0.7, PI * 0.9)
			continue
		var tilt := Basis.IDENTITY
		var at := foot
		if i == 0:
			## (On the leaning length.)
			tilt = Basis(Vector3.BACK, 0.1 + 0.04 * float(wear))
			at = Vector3(-2.55, _low, z0) + tilt * (foot - Vector3(-2.55, _low, z0))
		_box(at + tilt * Vector3(0.0, 0.3, 0.0), Vector3(0.9, 0.6, 0.9), _pale, tilt, 0.015)
		_shaft(at + tilt * Vector3(0.0, 0.6, 0.0), 8, 0.36, 0.32, shaft, _pale, 3, tilt, PI / 8.0, false)
		_prism(at + tilt * Vector3(0.0, 0.6 + shaft, 0.0), 8, 0.32, 0.52, 0.3, _stone, tilt, PI / 8.0)
		_box(at + tilt * Vector3(0.0, 0.98 + shaft, 0.0), Vector3(1.0, 0.16, 1.0), _pale, tilt)
		if i == gilt:
			_gold()
		_prism(at + tilt * Vector3(0.0, 0.46 + shaft, 0.0), 8, 0.35, 0.35, 0.14, GOLD if i == gilt else _dark.lightened(0.1), tilt, PI / 8.0, false)
		_tool = _solid
	match variant:
		0:
			## The arch it carried: its springer left on the next column, the rest down.
			_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z0)), PackedVector2Array([Vector2(-1.9, spring - 0.1), Vector2(-2.35, spring + 0.25), Vector2(-2.3, spring + 0.75), Vector2(-1.9, spring + 1.1)]), 0.2, _stone)
			for k in range(3):
				var x: float = -3.6 + 0.85 * float(k)
				var z: float = 0.6 + 0.45 * float(k % 2)
				_prism(Vector3(x, _drop(x, z) + 0.34, z), 8, 0.35, 0.35, 0.8, _pale.darkened(0.04 * float(k)), Basis(Vector3.UP, 0.5 + 0.9 * float(k)) * Basis(Vector3.BACK, PI * 0.5), PI / 8.0, true, true)
			_rubble(Vector3(-2.6, 0.0, 1.0), Vector2(1.0, 0.5), 5, _stone, 0.42)
		1:
			## The ring of its arch, down whole against the stump.
			_lay(Transform3D(Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, -0.85), Vector3(-2.7, _drop(-2.7, 1.0) + 0.1, 1.0)))
			_frame(0.0, 0.0, wide, 0.0, rise, 0.3, 0.2, _stone, -0.2, [])
			_stand()
			_rubble(Vector3(-3.1, 0.0, 0.5), Vector2(0.8, 0.5), 4, _stone, 0.42)
		2:
			_rubble(Vector3(-3.0, 0.0, 0.9), Vector2(1.0, 0.5), 5, _stone, 0.4)
	## The rock over its wall end.
	_wing(4.0, 4.0, 0.6, _stone.darkened(0.05), z0, 3.0)
	_lump(Vector3(2.9, 3.8, z0 - 0.6), 1.9, _rough, Vector3(1.3, 0.9, 1.1), 0.28)
	if wear >= 1:
		_fracture(Vector3(-1.6, spring + 0.6, z0 + 0.3), 1.4, 4 + wear)
	if wear >= 2:
		_fracture(Vector3(-0.6, _drop(-0.6, 0.6) + 0.1, 0.6), 1.6, 5)

# --- the treasury's gate ---------------------------------------------------------------------------

func _build_gate() -> void:
	## The treasury's gate: a pointed doorway through a thick wall, its dressed surround standing
	## proud, the passage beyond dark, and in it the iron grille that barred it, its tips gilt. The
	## grille's bars are bent apart in the middle (0); its leaf is torn from its lower hinge and
	## hangs askew to the floor (1); or the leaf is down on the rubble before the door (2).
	var cx: float = -1.85
	var wide: float = 1.0
	var spring: float = 2.3
	var rise: float = 1.5
	var z0: float = -0.5
	var front: float = z0 + 0.55
	var tops: Array = []
	for h in [[4.6, 4.2, 4.5, 3.9, 3.6], [4.3, 4.7, 4.0, 3.8, 3.6], [4.5, 4.4, 4.6, 3.7, 3.6]][variant]:
		tops.append(maxf(float(h) - 0.25 * float(wear), spring + rise + 0.5))
	var lo: Array = [[2.2], [3.0], [1.5]][variant]
	_facade(z0, 0.55, _courses(-3.9, -3.3, lo) + _courses(-3.3, 3.9, tops), [[cx, wide, spring, rise, 1]], _stone)
	_box(Vector3(cx, 1.8, z0 - 0.48), Vector3(wide * 2.0 + 0.1, 4.2, 0.05), _dark)
	_frame(front + 0.1, cx, wide, spring, rise, 0.36, 0.12, _pale, _low, [[], [0], []][variant])
	_wing(3.9, 4.0, 1.1, _stone.darkened(0.05), z0, 3.0)
	_crack(Vector3(cx + 0.15, spring + rise + 0.4, front + 0.2), Vector3(cx + 0.4, spring + rise + 1.2, front + 0.2), 0.05, Vector3.BACK)
	_crack(Vector3(0.4, 3.7, front), Vector3(0.1, 1.5, front), 0.05, Vector3.BACK)
	var iron: Color = _iron.lightened(0.32)
	## The fixed grille in the head of the arch, over the leaf: bars, some bent, one gone.
	var bars: int = 7
	for i in range(bars):
		var dx: float = lerpf(- wide + 0.15, wide - 0.15, float(i) / float(bars - 1))
		var head: float = spring + _head(dx, wide, rise) - 0.05
		if i == [2, 5, 4][variant]:
			continue
		_rod(Vector3(cx + dx, spring, z0), Vector3(cx + dx, head, z0), 0.08, iron)
	_rod(Vector3(cx - wide, spring, z0), Vector3(cx + wide, spring, z0), 0.12, iron)
	## The leaf.
	var floor_in: float = _drop(cx, front + 0.2)
	match variant:
		0:
			## In its place, its middle bars bent apart and out, its lower rail broken through.
			_leaf(Transform3D(Basis.IDENTITY, Vector3(cx, floor_in, z0)), wide, spring - floor_in, true, iron)
		1:
			## Torn from its lower hinge: it hangs from the upper by one corner, swung out, its
			## free corner down on the floor.
			_lay(Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.BACK, -0.42), Vector3(cx + wide, spring - 0.1, z0 + 0.2)))
			_leaf(Transform3D(Basis.IDENTITY, Vector3(- wide, - spring + 0.1 + floor_in * 0.4, 0.0)), wide, spring - floor_in, false, iron)
			_stand()
		2:
			## Down on the rubble before the door, face up.
			var ground: float = _drop(cx - 0.4, front + 1.6)
			_lay(Transform3D(Basis(Vector3.UP, -0.3) * Basis(Vector3.RIGHT, -1.25), Vector3(cx - 0.4, ground + 0.35, front + 2.6)))
			_leaf(Transform3D.IDENTITY, wide, spring - 0.2, false, iron)
			_stand()
			_rubble(Vector3(cx - 0.4, 0.0, front + 1.6), Vector2(1.0, 0.5), 4, _stone, 0.4)
	## Its hinges on the wall side, one torn.
	for k in [0.4, spring - 0.4]:
		var lug := Vector3(cx + wide + 0.08, floor_in + float(k) if float(k) < 1.0 else float(k), z0 + 0.1)
		if float(k) < 1.0 and variant == 1:
			_stump(lug, Vector3(0.24, 0.3, 0.3), iron, 0.6)
		else:
			_box(lug, Vector3(0.24, 0.3, 0.3), iron)
	## What fell, and the rock over its wall end.
	_rubble(Vector3(-3.2, 0.0, front + 0.9), Vector2(0.8, 0.5), 5, _stone, 0.42)
	_lump(Vector3(2.7, 4.2, z0), 1.9, _rough, Vector3(1.3, 0.9, 1.0), 0.28)
	if wear >= 1:
		_fracture(Vector3(cx + wide + 0.5, 0.8, front + 0.2), 1.5, 4 + wear)
	if wear >= 2:
		_fracture(Vector3(cx - 0.2, spring + 0.5, z0 - 0.3), 1.8, 5)

func _head(dx: float, wide: float, rise: float) -> float:
	## How high a pointed arch stands over its spring at `dx` from its middle.
	var a: float = absf(dx)
	if a < wide * 0.74:
		return lerpf(rise, rise * 0.58, a / (wide * 0.74))
	return lerpf(rise * 0.58, 0.0, clampf((a - wide * 0.74) / (wide * 0.26), 0.0, 1.0))

func _leaf(place: Transform3D, wide: float, high: float, forced: bool, iron: Color) -> void:
	## A grille's leaf, about the middle of its foot in `place`: two stiles, three rails, bars
	## between them with gilt tips, one tip in two left. `forced`: the middle bars bent apart and
	## out toward +z, the lower rail broken between them.
	var keep: Transform3D = _at
	_at = _at * place
	for side in [-1.0, 1.0]:
		_rod(Vector3(float(side) * (wide - 0.06), 0.0, 0.0), Vector3(float(side) * (wide - 0.06), high, 0.0), 0.12, iron.darkened(0.08))
	for k in range(3):
		var y: float = [0.35, high * 0.5, high - 0.12][k]
		if forced and k == 0:
			_rod(Vector3(- wide, y, 0.0), Vector3(-0.3, y, 0.15), 0.1, iron)
			_rod(Vector3(0.25, y, 0.2), Vector3(wide, y, 0.0), 0.1, iron)
		else:
			_rod(Vector3(- wide, y, 0.0), Vector3(wide, y, 0.0), 0.1, iron)
	var count: int = 6
	for i in range(count):
		var x: float = lerpf(- wide + 0.3, wide - 0.3, float(i) / float(count - 1))
		if forced and absf(x) < 0.5:
			var way: float = signf(x)
			_rod(Vector3(x, 0.0, 0.0), Vector3(x + way * 0.12, high * 0.28, 0.2), 0.08, iron)
			_rod(Vector3(x + way * 0.12, high * 0.28, 0.2), Vector3(x + way * 0.32, high * 0.48, 0.42), 0.08, iron)
			_rod(Vector3(x + way * 0.32, high * 0.48, 0.42), Vector3(x + way * 0.08, high * 0.74, 0.12), 0.08, iron)
			_rod(Vector3(x + way * 0.08, high * 0.74, 0.12), Vector3(x, high, 0.0), 0.08, iron)
		else:
			_rod(Vector3(x, 0.0, 0.0), Vector3(x, high, 0.0), 0.08, iron)
		if i % 2 == 0:
			_gold()
			_spike(Vector3(x, high, 0.0), 0.08, 0.28, GOLD)
			_tool = _solid
	_at = keep

# --- the strongroom's shelving ----------------------------------------------------------------------

func _build_strongroom() -> void:
	## A strongroom's shelving, come down: its back wall broken off at the top, stone uprights
	## standing out from it, stone shelves between them and a slab across their heads. The room's
	## end has fallen: its upright snapped and lying out across the floor, its shelves down with
	## it (0); the next upright slumped and the shelves either side sagged in to it (1); or the
	## end gone to a heap of shelves (2). Iron coffers stand on what shelves are left; those that
	## fell have burst, and a little of their coin is spilled.
	var z0: float = -1.4
	var face: float = z0 + 0.3
	var tops: Array = []
	for h in [[4.4, 4.2, 3.8, 3.5], [4.0, 4.4, 3.9, 3.5], [4.2, 4.5, 3.8, 3.5]][variant]:
		tops.append(float(h) - 0.25 * float(wear))
	## (Broken low at the room's end, where the shelving came down.)
	var low: Array = [[1.6, 2.4], [2.4, 3.6], [1.2, 2.0]][variant]
	_facade(z0, 0.3, _courses(-3.8, -2.3, low) + _courses(-2.3, 3.8, tops), [], _stone)
	_wing(3.8, 4.0, 0.6, _stone, z0, 3.0)
	var ups: Array = [-3.5, -2.0, -0.5, 1.0, 2.5]
	var shelf_y: Array = [0.9, 1.9, 2.9]
	var deep: float = 1.1
	var zc: float = face + deep * 0.5
	var head: float = 3.45
	## The uprights.
	for i in range(ups.size()):
		var x: float = ups[i]
		if i == 0:
			match variant:
				0:
					## Snapped, its length lying out across the floor toward the party.
					_stump(Vector3(x, (0.7 + _low) * 0.5, zc), Vector3(0.4, 0.7 - _low, deep), _pale, 0.6)
					_lay(Transform3D(Basis(Vector3.UP, 1.25) * Basis(Vector3.BACK, PI * 0.5), Vector3(x - 0.2, _drop(x - 0.2, zc + 0.3) + 0.2, zc + 0.3)))
					_stump(Vector3(0.0, 1.0, 0.0), Vector3(0.4, 2.0, deep - 0.1), _pale, 0.3)
					_stand()
				1:
					_stump(Vector3(x, (2.3 + _low) * 0.5, zc), Vector3(0.4, 2.3 - _low, deep), _pale, 0.3)
				2:
					_stump(Vector3(x, (0.9 + _low) * 0.5, zc), Vector3(0.4, 0.9 - _low, deep), _pale, 0.5)
			continue
		if i == 1 and variant == 1:
			## Slumped toward the room, cracked through.
			var tip := Basis(Vector3.BACK, 0.16)
			_stump(Vector3(x, _low, zc) + tip * Vector3(0.0, (3.1 - _low) * 0.5, 0.0), Vector3(0.4, 3.1 - _low, deep), _pale, 0.25, tip)
			_crack(Vector3(x - 0.05, 2.4, zc + deep * 0.5), Vector3(x + 0.05, 1.0, zc + deep * 0.5), 0.04, Vector3.BACK)
			continue
		_stump(Vector3(x, (head + _low) * 0.5, zc), Vector3(0.4, head - _low, deep), _pale, 0.06)
	## The slab across their heads, from the first that stands to the rock, a length of it down.
	var cap_from: float = float(ups[1]) - 0.2 if variant != 1 else float(ups[2]) - 0.2
	_stump(Vector3((cap_from + 3.8) * 0.5, head + 0.16, zc + 0.05), Vector3(3.8 - cap_from, 0.32, deep + 0.2), _stone, 0.3)
	## The shelves between them: standing, or down at one end, or sagged. (Those that stand are
	## kept, for the coffers.)
	var level: Dictionary = {}
	for bay in range(ups.size() - 1):
		var a: float = float(ups[bay]) + 0.2
		var b: float = float(ups[bay + 1]) - 0.2
		for k in range(3):
			var y: float = shelf_y[k]
			var left := Vector3(a, y, zc)
			var right := Vector3(b, y, zc)
			if bay == 0:
				match variant:
					0:
						if k == 2:
							continue
						left = Vector3(a + 0.2, _drop(a + 0.2, zc) + 0.15 + 0.3 * float(k), zc + 0.25 * float(k))
					1:
						left.y -= 0.6 if k < 2 else 0.9
						right.y -= 0.45
					2:
						continue
			elif bay == 1 and variant == 1:
				left.y -= 0.45
				if k == 2:
					continue
			elif bay == 1 and variant == 2 and k != 1:
				continue
			if left.y == right.y:
				level[Vector2i(bay, k)] = true
			var along: Vector3 = right - left
			var turn := Basis(Vector3.BACK, atan2(along.y, along.x))
			_box((left + right) * 0.5, Vector3(along.length(), 0.18, deep - 0.08), _stone, turn, 0.012)
	## The coffers still on them, one of them burst where it stands.
	var stood: Array = [[1, 0, 0.5], [1, 1, 1.0], [2, 1, 0.45], [2, 2, 0.95], [1, 2, 0.6]]
	for i in range(stood.size()):
		var at: Array = stood[i]
		if not level.has(Vector2i(int(at[0]), int(at[1]))) or i == variant + 2:
			continue
		_coffer(Vector3(float(ups[at[0]]) + float(at[2]), float(shelf_y[at[1]]) + 0.09, zc - 0.05), Basis(Vector3.UP, _rng.randf_range(-0.25, 0.25)), i == 2)
	## What fell from them: shelves heaped, coffers burst on the floor, their coin.
	if variant == 2:
		for k in range(3):
			var x: float = -3.1 + 0.7 * float(k)
			_box(Vector3(x, _drop(x, 0.9) + 0.2 + 0.18 * float(k), 0.9 - 0.2 * float(k)), Vector3(1.6, 0.16, 0.95), _stone, Basis(Vector3.UP, 0.4 - 0.5 * float(k)) * Basis(Vector3.BACK, 0.3 - 0.25 * float(k)), 0.02)
	var spill := Vector3(float([-2.0, -2.4, -2.0][variant]), 0.0, 1.1)
	_coffer(Vector3(spill.x, _drop(spill.x, spill.z), spill.z), Basis(Vector3.UP, 0.6) * Basis(Vector3.BACK, 0.25), true)
	_coffer(Vector3(spill.x - 1.1, _drop(spill.x - 1.1, spill.z + 0.4) + 0.1, spill.z + 0.4), Basis(Vector3.UP, -0.7) * Basis(Vector3.RIGHT, 1.4), true)
	_gold()
	_lump(Vector3(spill.x + 0.4, _drop(spill.x + 0.4, spill.z + 0.6) + 0.05, spill.z + 0.6), 0.42, GOLD_DEEP, Vector3(1.5, 0.35, 1.1), 0.2)
	_tool = _solid
	_coins(Vector3(spill.x + 0.2, 0.0, spill.z + 0.8), Vector2(0.9, 0.3), 4 + wear)
	_rubble(Vector3(-0.8, 0.0, 1.0), Vector2(1.2, 0.4), 4, _stone, 0.36)
	_lump(Vector3(2.8, 3.6, z0), 1.8, _rough, Vector3(1.3, 0.9, 1.0), 0.28)
	if wear >= 1:
		_fracture(Vector3(-0.6, 0.4, face + 0.2), 1.5, 4 + wear)
	if wear >= 2:
		_fracture(Vector3(float(ups[2]) + 0.9, 2.4, face), 1.6, 5)

func _coffer(at: Vector3, turn: Basis, burst: bool) -> void:
	## An iron coffer, strapped in iron, `at` the middle of its foot. Burst: its lid gone and its
	## front sprung out on its foot, dark inside.
	var iron: Color = _iron.lightened(0.6)
	if burst:
		_box(at + turn * Vector3(0.0, 0.26, -0.05), Vector3(0.82, 0.52, 0.52), iron, turn)
		_box(at + turn * Vector3(0.0, 0.5, -0.05), Vector3(0.7, 0.04, 0.42), _dark, turn)
		var sprung: Basis = turn * Basis(Vector3.RIGHT, 1.1)
		_box(at + turn * Vector3(0.0, 0.0, 0.24) + sprung * Vector3(0.0, 0.26, 0.0), Vector3(0.82, 0.52, 0.05), iron.darkened(0.1), sprung)
	else:
		_box(at + turn * Vector3(0.0, 0.26, 0.0), Vector3(0.82, 0.52, 0.62), iron, turn)
		_box(at + turn * Vector3(0.0, 0.56, 0.0), Vector3(0.86, 0.08, 0.66), iron.darkened(0.15), turn)
	for side in [-0.3, 0.3]:
		_box(at + turn * Vector3(float(side), 0.27, 0.0), Vector3(0.08, 0.56, 0.64), _iron.darkened(0.2), turn)

# --- the fallen rib --------------------------------------------------------------------------------

func _build_rib() -> void:
	## A rib of the vaulting, fallen: a curved length of it broken in two where it hit, one length
	## propped on the other, and the boss the ribs met at, a stub of each rib on it and its gold
	## worn to a length of its rim.
	var lie: Array = [[0.0, 0.25, -0.25], [0.3, -0.4, 0.35], [-0.2, 0.5, -0.1]][variant]
	## The first length, on the floor on its side, humped.
	var a := Vector3(-0.5, _drop(-0.5, 0.0) + 0.42, 0.0)
	_rib(Transform3D(Basis(Vector3.UP, float(lie[0])) * Basis(Vector3.RIGHT, -0.35), a), PI * 0.5 - 0.42, PI * 0.5 + 0.42, _pale)
	## The second, its room's end up on the first.
	var b := Vector3(1.0, _drop(1.0, 0.4) + 0.75, 0.4)
	_rib(Transform3D(Basis(Vector3.UP, float(lie[1]) + 0.5) * Basis(Vector3.BACK, -0.35) * Basis(Vector3.RIGHT, 0.3), b), PI * 0.5 - 0.35, PI * 0.5 + 0.3, _stone)
	## The boss, tipped against them, its face to the room.
	var at := Vector3(-1.6, _drop(-1.6, 0.5) + 0.55, 0.5)
	var turn: Basis = Basis(Vector3.UP, float(lie[2])) * Basis(Vector3.RIGHT, PI * 0.5 - 0.55)
	_prism(at - turn * Vector3(0.0, 0.25, 0.0), 8, 0.62, 0.55, 0.5, _pale, turn, PI / 8.0, true, true)
	for k in range(4):
		if k == variant or k == (variant + 2) % 4 and wear >= 1:
			continue
		var out: Vector3 = turn * (Basis(Vector3.UP, PI * 0.5 * float(k) + 0.4) * Vector3(0.75, 0.0, 0.0))
		_box(at + out, Vector3(0.55, 0.36, 0.4), _stone, turn * Basis(Vector3.UP, PI * 0.5 * float(k) + 0.4), 0.02)
	_gold()
	_ring(at + turn * Vector3(0.0, 0.27, 0.0), turn * Basis(Vector3.RIGHT, - PI * 0.5), 8, 0.5, 0.36, 0.03, GOLD, [[0, 1, 2, 3, 5], [1, 2, 3, 4, 6], [0, 3, 4, 5, 6, 7]][variant], GOLD_DEEP)
	_tool = _solid
	_rubble(Vector3(0.2, 0.0, 0.7), Vector2(1.4, 0.4), 5, _stone, 0.32)
	if wear >= 1:
		_fracture(Vector3(0.4, _drop(0.4, -0.3) + 0.1, -0.3), 1.2 + 0.2 * float(wear), 4 + wear)

func _rib(place: Transform3D, a0: float, a1: float, tone: Color) -> void:
	## A length of a vault's rib: its curve from angle `a0` to `a1` about `place`'s origin (3.2 to
	## its back, 2.75 to its face), 0.44 thick, in four flats.
	## (Drawn about the middle of its section at the top of the curve, so `place` stands that.)
	var middle := Vector2(0.0, 2.975)
	var profile := PackedVector2Array()
	for i in range(5):
		var a: float = lerpf(a0, a1, float(i) / 4.0)
		profile.append(Vector2(cos(a), sin(a)) * 3.2 - middle)
	for i in range(4, -1, -1):
		var a: float = lerpf(a0, a1, float(i) / 4.0)
		profile.append(Vector2(cos(a), sin(a)) * 2.75 - middle)
	_extrude(place, profile, 0.22, tone)

# --- deeper: the rupture, and the cave-in ------------------------------------------------------------

func _build_rupture() -> void:
	## Deeper: a length of the treasury's wall the Fracture has burst. Its dark crystal has grown up
	## through the wall and split it, the two lengths thrust apart, the room's end leaning out to
	## fall (or fallen); and through the split the coin of the room behind has run out.
	var z0: float = -0.5
	var split: float = [-1.6, -2.1, -1.1][variant]
	var gap: float = 1.0
	## The wall side, on into the rock: a niche or two still in it.
	var x0: float = split + gap * 0.5
	var heights: Array = []
	for h in [[3.4, 4.6, 4.3, 3.8], [4.4, 3.9, 4.5, 3.8], [3.0, 4.4, 4.0, 3.8]][variant]:
		heights.append(maxf(float(h) - 0.25 * float(wear), 3.6))
	var holes: Array = [[x0 + 1.15, 0.48, 2.2, 1.0, 1]]
	_facade(z0, 0.45, [Vector2(x0, 1.6), Vector2(x0 + 0.3, 2.8)] + _courses(x0 + 0.5, 4.0, heights), holes, _stone)
	_box(Vector3(x0 + 1.15, 1.4, z0 - 0.3), Vector3(1.0, 3.8, 0.05), _shade.darkened(0.3))
	_box(Vector3(x0 + 1.15, (0.8 + _low) * 0.5, z0), Vector3(0.98, 0.8 - _low, 0.9), _stone)
	_band(x0 + 0.5, 3.6, 3.38, z0 + 0.45, 0.13, [[0], [], [1]][variant], 3)
	_wing(4.0, 4.0, 0.9, _stone.darkened(0.05), z0, 3.0)
	## The room's end, thrust out: leaning from its foot, or down on its face.
	var lean: Basis = [Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, 0.12), Basis(Vector3.BACK, 0.12) * Basis(Vector3.RIGHT, 0.25), Basis(Vector3.BACK, 0.34) * Basis(Vector3.RIGHT, 0.3)][variant]
	var pivot := Vector3(split - gap * 0.5, _low, z0 + 0.4)
	_lay(Transform3D(lean, pivot))
	var long: float = [2.2, 1.8, 2.6][variant]
	## (A niche of the row in it, its back gone with the wall behind.)
	var niche: float = - long * 0.55
	_facade(-0.4, 0.4, [Vector2(- long, 2.2), Vector2(- long + 0.4, 3.0)] + _courses(- long + 0.6, 0.0, [3.6, 3.2]) + [Vector2(0.0, 2.4), Vector2(-0.25, 1.4)], [[niche, 0.4, 1.9, 0.8, 1]], _stone, 0.0)
	_box(Vector3(niche, 0.6, -0.4), Vector3(0.82, 1.2, 0.8), _stone)
	_box(Vector3(niche, 1.9, -0.75), Vector3(0.82, 1.8, 0.05), _shade.darkened(0.3))
	_crack(Vector3(-0.3, 3.0, 0.01), Vector3(-0.5, 0.5, 0.01), 0.06, Vector3.BACK)
	_stand()
	## The Fracture's crystal, grown up through the split.
	var size: float = 1.0 + 0.2 * float(wear)
	for k in range(5):
		var up := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(0.05, 0.45))
		var foot := Vector3(split + _rng.randf_range(-0.5, 0.4), _drop(split, z0 + 0.4) - 0.3 + _rng.randf_range(0.0, 1.6) * float(k % 2), z0 + _rng.randf_range(-0.2, 0.7))
		var length: float = size * _rng.randf_range(2.2, 3.8)
		_spike(foot, length * 0.15, length, FRACTURE_BODY, up, FRACTURE_EDGE.darkened(_rng.randf_range(0.0, 0.3)))
	_fracture(Vector3(split + 0.6, 2.6, z0 + 0.4), 1.6 * size, 5)
	## The coin run out through the split.
	var ground: float = _drop(split, 1.4)
	_gold()
	_lump(Vector3(split - 0.1, ground + 0.05, 1.2), 0.6, GOLD_DEEP, Vector3(1.6, 0.3, 1.2), 0.2)
	_tool = _solid
	_coins(Vector3(split - 0.4, 0.0, 1.6), Vector2(1.2, 0.5), 6)
	_rubble(Vector3(split - 1.2, 0.0, 1.2), Vector2(1.2, 0.5), 6, _stone, 0.45)
	_lump(Vector3(2.8, 4.0, z0), 1.9, _rough, Vector3(1.3, 0.9, 1.0), 0.28)
	if wear >= 2:
		_fracture(Vector3(x0 + 2.2, 0.8, z0 + 0.5), 1.5, 4)

func _build_cavein() -> void:
	## Deeper, where the vault came in: a slab of its roof, a length of rib still on it, come down
	## on the coffers that stood under it and crushed them flat, their coin pressed out from
	## under; the slab broke where it hit, and the Fracture is up through the crack.
	var iron: Color = _iron.lightened(0.35)
	## The coffers under its low end, crushed, their fronts out from under it.
	for k in range(3):
		var x: float = -1.4 + 0.62 * float(k) + (0.3 if variant == 1 else 0.0)
		var z: float = 0.75 - 0.3 * float(k % 2)
		_box(Vector3(x, _drop(x, z) + 0.1, z), Vector3(0.9, 0.24, 0.7), iron if k % 2 == 0 else iron.darkened(0.1), Basis(Vector3.UP, 0.3 * float(k) - 0.2) * Basis(Vector3.BACK, 0.12), 0.04)
	## The slab: its two pieces, the bigger with its high end on a block on the heap.
	var tilt: float = float([0.32, 0.26, 0.4][variant])
	var foot := Vector3(-1.9, _drop(-1.9, 0.0), 0.0)
	var prop: float = 1.1
	var top: float = foot.y + (prop - foot.x) * tan(tilt) - 0.2
	var under: float = _drop(prop, 0.0) - 0.2
	if top > under + 0.1:
		_box(Vector3(prop, (top + under) * 0.5, 0.0), Vector3(0.8, top - under, 1.0), _stone, Basis(Vector3.UP, 0.3), 0.03)
	_lay(Transform3D(Basis(Vector3.UP, float([0.1, -0.15, 0.25][variant])) * Basis(Vector3.BACK, tilt), foot))
	_box(Vector3(1.55, 0.22, 0.0), Vector3(3.1, 0.44, 2.1), _stone, Basis.IDENTITY, 0.03)
	_box(Vector3(1.55, 0.6, -0.2), Vector3(3.0, 0.36, 0.42), _pale, Basis.IDENTITY, 0.02)
	_crack(Vector3(0.6, 0.441, -0.9), Vector3(1.0, 0.441, 0.9), 0.06, Vector3.UP)
	_stand()
	_lay(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.5) * Basis(Vector3.RIGHT, -0.2), foot + Vector3(-0.4, 0.2, 0.6)))
	_stump(Vector3(-0.5, 0.2, 0.0), Vector3(1.2, 0.4, 1.6), _stone, 0.3)
	_stand()
	## The coin pressed out from under it.
	_gold()
	_lump(Vector3(0.7, _drop(0.7, 0.9) + 0.04, 0.9), 0.45, GOLD_DEEP, Vector3(1.7, 0.28, 1.0), 0.2)
	_tool = _solid
	_coins(Vector3(0.3, 0.0, 1.0), Vector2(0.9, 0.3), 5)
	_rubble(Vector3(-0.6, 0.0, 0.9), Vector2(1.3, 0.3), 5, _stone, 0.34)
	_fracture(Vector3(-0.3, _drop(-0.3, 0.0) + 0.4, 0.0), 1.3 + 0.3 * float(wear), 5)
	if wear >= 2:
		_fracture(Vector3(1.6, _drop(1.6, -0.6) + 0.2, -0.6), 1.3, 4)

# --- this hall's own shapes --------------------------------------------------------------------------

var _lain: Array = []

func _lay(place: Transform3D) -> void:
	## What is cut from here to `_stand()` is cut in `place`: a thing fallen, lying as it landed.
	## (The floor is not read in between: `_drop` and `_rubble` are for what stands.)
	_lain.append(_at)
	_at = _at * place

func _stand() -> void:
	_at = _lain.pop_back()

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

func _arch(x: float, wide: float, spring: float, rise: float, pointed: bool) -> Array:
	## An opening's head, from its +x spring over to its -x: three flats, or four to a point.
	if pointed:
		return [Vector2(x + wide, spring), Vector2(x + wide * 0.74, spring + rise * 0.58), Vector2(x, spring + rise), Vector2(x - wide * 0.74, spring + rise * 0.58), Vector2(x - wide, spring)]
	return [Vector2(x + wide, spring), Vector2(x + wide * 0.5, spring + rise), Vector2(x - wide * 0.5, spring + rise), Vector2(x - wide, spring)]

func _facade(z: float, half: float, outline: Array, holes: Array, tone: Color, foot: float = 99.0) -> void:
	## A wall's face in one cut. `outline` is its top, from over its -x foot round to over its +x
	## foot; `holes` are its openings up from the foot, from -x to +x: [middle, half width, spring,
	## rise, shape], shape 0 a flat head in three flats, 1 pointed, 2 eight sided (the vault's door:
	## `spring` is its middle, the half width its radius, and it stands on a sill).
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
		var shape: int = int(hole[4]) if hole.size() > 4 else 0
		if shape == 2:
			profile.append(Vector2(x + wide * 0.3827, foot))
			for k in range(8):
				var angle: float = deg_to_rad(292.5 + 45.0 * float(k))
				profile.append(Vector2(x + cos(angle) * wide, float(hole[2]) + sin(angle) * wide))
			profile.append(Vector2(x - wide * 0.3827, foot))
			continue
		profile.append(Vector2(x + wide, foot))
		for point in _arch(x, wide, float(hole[2]), float(hole[3]), shape == 1):
			profile.append(point)
		profile.append(Vector2(x - wide, foot))
	_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), profile, half, tone)

func _frame(z: float, x: float, wide: float, spring: float, rise: float, width: float, half: float, tone: Color, foot: float, gone: Array) -> void:
	## A pointed opening's dressed surround, standing proud of its wall: its jambs up from `foot`
	## and its head, `width` wide round an opening `wide` either side of `x`. `gone`: 0 its head
	## broken off at the crown on the room's side (the rest stands).
	var outer: Array = _arch(x, wide + width, spring, rise + width * 1.3, true)
	var inner: Array = _arch(x, wide, spring, rise, true)
	if gone.has(0):
		## (The room's half of its head gone: the -x jamb stands to the spring, broken.)
		var right := PackedVector2Array([Vector2(x + wide + width, foot), outer[0], outer[1], outer[2], Vector2(x + 0.1, spring + rise - 0.2), inner[1], inner[0], Vector2(x + wide, foot)])
		_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), right, half, tone)
		var left := PackedVector2Array([Vector2(x - wide - width, foot), Vector2(x - wide - width, spring + 0.3), Vector2(x - wide - 0.1, spring - 0.1), Vector2(x - wide, foot)])
		_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), left, half, tone)
		return
	inner.reverse()
	var profile := PackedVector2Array([Vector2(x + wide + width, foot)])
	for point in outer:
		profile.append(point)
	profile.append(Vector2(x - wide - width, foot))
	profile.append(Vector2(x - wide, foot))
	for point in inner:
		profile.append(point)
	profile.append(Vector2(x + wide, foot))
	_extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), profile, half, tone)

func _band(from: float, to: float, y: float, z: float, high: float, kept: Array, pieces: int) -> void:
	## A band of gold along a face (`z` is the face), in `pieces` lengths from `from` to `to` at
	## height `y`: those `kept` (by index) still gold, the rest prised off, their bed dark.
	var long: float = (to - from) / float(pieces)
	for i in range(pieces):
		var x: float = from + long * (float(i) + 0.5)
		if kept.has(i):
			_gold()
			_box(Vector3(x, y, z + 0.05), Vector3(long - 0.06, high, 0.1), GOLD if i % 2 == 0 else GOLD_DEEP)
			_tool = _solid
		else:
			_box(Vector3(x, y, z + 0.015), Vector3(long - 0.06, high * 0.8, 0.04), _dark.lightened(0.1))

func _coins(centre: Vector3, spread: Vector2, count: int) -> void:
	## Coin spilled on the floor about `centre` (its height is not read), each lying its own way.
	_gold()
	for i in range(count):
		var x: float = centre.x + _rng.randf_range(- spread.x, spread.x)
		var z: float = centre.z + _rng.randf_range(- spread.y, spread.y)
		var tip := Basis(Vector3.RIGHT, _rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, _rng.randf_range(-0.5, 0.5))
		_prism(Vector3(x, _drop(x, z) + 0.03, z), 6, 0.19, 0.19, 0.06, GOLD if i % 3 != 0 else GOLD_DEEP, tip, _rng.randf() * TAU)
	_tool = _solid
