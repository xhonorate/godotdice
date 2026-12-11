extends RefCounted
## Cached polyhedra with separate playable and decorative surfaces. Small solids use
## hull recovery; larger solids are cut by planes, avoiding a brute-force vertex hull.
## Frames place numerals and orient rolls; surface_frames also includes coin rims and
## crystal tips, which have no value and can never be selected by a roll.

const EPSILON := 0.0004

static var _solids: Dictionary = {}

static func solid(shape: String) -> Dictionary:
	var key := shape.to_upper()
	if not DeepDice.SHAPES.has(key):
		key = "D20"
	if _solids.has(key):
		return _solids[key]
	var built: Dictionary
	match key:
		"D2": built = _coin()
		"D24": built = _polar(_snub_cube())
		"D30": built = _polar(_ico_edges(false))
		"D60": built = _polar(_ico_edges(true))
		"D40", "D50", "D100": built = _polar(_sphere_normals(int(DeepDice.SHAPES[key])))
		_:
			var vertices := _vertices(key)
			var faces := _hull_faces(vertices)
			if key == "D3":
				# Three rectangular sides first, then the six unnumbered tip triangles.
				faces = faces.filter(func(f: PackedInt32Array) -> bool: return f.size() == 4) + faces.filter(func(f: PackedInt32Array) -> bool: return f.size() == 3)
			built = {"vertices": vertices, "faces": faces}
	built.shape = key
	built.surface_frames = _frames(built.vertices, built.faces)
	built.frames = built.surface_frames.slice(0, int(DeepDice.SHAPES[key]))
	_solids[key] = built
	return built

static func shape_for_sides(sides: int) -> String:
	for key in DeepDice.TIERS:
		if sides <= int(DeepDice.SHAPES[key]):
			return str(key)
	return str(DeepDice.TIERS.back())

# --- vertex sets --------------------------------------------------------------

static func _vertices(shape: String) -> PackedVector3Array:
	var points := PackedVector3Array()
	match shape:
		"D3":
			for y in [-0.52, 0.52]:
				for i in 3:
					var angle := TAU * float(i) / 3.0
					points.append(Vector3(cos(angle) * 0.72, y, sin(angle) * 0.72))
			points.append(Vector3.UP)
			points.append(Vector3.DOWN)
		"D4":
			for triple in [[1, 1, 1], [1, -1, -1], [-1, 1, -1], [-1, -1, 1]]:
				points.append(Vector3(triple[0], triple[1], triple[2]).normalized())
		"D6":
			for x in [-1.0, 1.0]:
				for y in [-1.0, 1.0]:
					for z in [-1.0, 1.0]:
						points.append(Vector3(x, y, z).normalized())
		"D8":
			for axis in 3:
				for sign in [-1.0, 1.0]:
					var v := Vector3.ZERO
					v[axis] = sign
					points.append(v)
		"D10", "D16":
			# Trapezohedra: the alternating band height keeps every kite planar.
			var count: int = int(DeepDice.SHAPES[shape]) / 2
			var apex := 1.0
			var band := apex * (1.0 - cos(PI / count)) / (1.0 + cos(PI / count))
			if shape == "D10":
				band = 0.105
				apex = band * (1.0 + cos(PI / count)) / (1.0 - cos(PI / count))
			points.append(Vector3(0.0, apex, 0.0))
			points.append(Vector3(0.0, -apex, 0.0))
			for i in count:
				var upper := TAU * float(i) / count
				points.append(Vector3(cos(upper), band, sin(upper)))
				var lower := upper + PI / count
				points.append(Vector3(cos(lower), -band, sin(lower)))
		"D12":
			var phi := (1.0 + sqrt(5.0)) * 0.5
			var inv := 1.0 / phi
			for x in [-1.0, 1.0]:
				for y in [-1.0, 1.0]:
					for z in [-1.0, 1.0]:
						points.append(Vector3(x, y, z))
			for a in [-inv, inv]:
				for b in [-phi, phi]:
					points.append(Vector3(0.0, a, b))
					points.append(Vector3(a, b, 0.0))
					points.append(Vector3(b, 0.0, a))
			var scaled := PackedVector3Array()
			for point in points:
				scaled.append(point.normalized())
			points = scaled
		_:
			var golden := (1.0 + sqrt(5.0)) * 0.5
			for a in [-1.0, 1.0]:
				for b in [-golden, golden]:
					points.append(Vector3(0.0, a, b).normalized())
					points.append(Vector3(a, b, 0.0).normalized())
					points.append(Vector3(b, 0.0, a).normalized())
	return points

static func _coin() -> Dictionary:
	# Bevelled 32-sided coin. Only the two broad disks are playable.
	const SEGMENTS := 32
	var points := PackedVector3Array()
	for ring in [Vector2(0.92, 0.14), Vector2(1.0, 0.08), Vector2(1.0, -0.08), Vector2(0.92, -0.14)]:
		for i in SEGMENTS:
			var angle := TAU * float(i) / SEGMENTS
			points.append(Vector3(cos(angle) * ring.x, ring.y, sin(angle) * ring.x))
	var faces: Array = []
	faces.append(_ordered(points, _indices(0, SEGMENTS), Vector3.UP))
	faces.append(_ordered(points, _indices(3 * SEGMENTS, 4 * SEGMENTS), Vector3.DOWN))
	for ring in 3:
		for i in SEGMENTS:
			var next := (i + 1) % SEGMENTS
			var members: Array[int] = [ring * SEGMENTS + i, ring * SEGMENTS + next, (ring + 1) * SEGMENTS + next, (ring + 1) * SEGMENTS + i]
			faces.append(_ordered(points, members, _centroid(points, members).normalized()))
	return {"vertices": points, "faces": faces}

static func _indices(first: int, end: int) -> Array[int]:
	var result: Array[int] = []
	for i in range(first, end):
		result.append(i)
	return result

static func _snub_cube() -> PackedVector3Array:
	# Dual of the snub cube: 24 congruent pentagons (pentagonal icositetrahedron).
	# t is the tribonacci constant, t^3 = t^2 + t + 1. Permutation parity and
	# sign parity together select one chirality, rather than both mirrored solids.
	var t := 1.839286755214161
	var base := Vector3(1.0, 1.0 / t, t)
	var points := PackedVector3Array()
	var permutations := [[0, 1, 2], [1, 2, 0], [2, 0, 1], [1, 0, 2], [0, 2, 1], [2, 1, 0]]
	for i in permutations.size():
		var p: Array = permutations[i]
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					if x * y * z == (1.0 if i < 3 else -1.0):
						points.append(Vector3(base[p[0]] * x, base[p[1]] * y, base[p[2]] * z).normalized())
	return points

static func _ico_edges(truncated: bool) -> PackedVector3Array:
	# Edge midpoints form the icosidodecahedron, whose dual is the rhombic
	# triacontahedron. Edge thirds form the truncated icosahedron; its dual is
	# the pentakis dodecahedron. Keep their common radius to get true Catalan solids.
	var ico := _vertices("D20")
	var edge := INF
	for j in range(1, ico.size()):
		edge = minf(edge, ico[0].distance_squared_to(ico[j]))
	var points := PackedVector3Array()
	for i in ico.size():
		for j in range(i + 1, ico.size()):
			if absf(ico[i].distance_squared_to(ico[j]) - edge) < EPSILON:
				if truncated:
					points.append(ico[i].lerp(ico[j], 1.0 / 3.0))
					points.append(ico[j].lerp(ico[i], 1.0 / 3.0))
				else:
					points.append((ico[i] + ico[j]) * 0.5)
	return points

static func _sphere_normals(count: int) -> PackedVector3Array:
	# Antipodal Fibonacci samples cut an approximately spherical die into exactly
	# count flat faces. Simulation chooses faces uniformly, not physical tumbling.
	var points := PackedVector3Array()
	var half: int = count / 2
	var golden_angle := PI * (3.0 - sqrt(5.0))
	for i in half:
		var y := (float(i) + 0.5) / half
		var radius := sqrt(1.0 - y * y)
		var angle := golden_angle * i
		var point := Vector3(cos(angle) * radius, y, sin(angle) * radius)
		points.append(point)
		points.append(-point)
	return points

static func _polar(planes: PackedVector3Array) -> Dictionary:
	# Intersect n.dot(p) <= 1 by clipping a small polygon shell. This also constructs
	# the polar dual of a vertex cloud, without recovering a hull of up to 196 vertices.
	var cube := _vertices("D6")
	for i in cube.size():
		cube[i] *= 8.0
	var polygons: Array = []
	for face in _hull_faces(cube):
		var polygon := PackedVector3Array()
		for index in face:
			polygon.append(cube[index])
		polygons.append(polygon)
	for normal in planes:
		var clipped: Array = []
		var cap := PackedVector3Array()
		for polygon in polygons:
			var kept := PackedVector3Array()
			for i in polygon.size():
				var a: Vector3 = polygon[i]
				var b: Vector3 = polygon[(i + 1) % polygon.size()]
				var da := normal.dot(a) - 1.0
				var db := normal.dot(b) - 1.0
				# Symmetric solids often cut exactly through an existing vertex. Include
				# those vertices in the cap, with a tighter tolerance than hull grouping.
				if absf(da) < 0.000001:
					da = 0.0
				if absf(db) < 0.000001:
					db = 0.0
				if da <= 0.0:
					_append_unique(kept, a)
				if da == 0.0:
					_append_unique(cap, a)
				if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
					var cut := a.lerp(b, da / (da - db))
					_append_unique(kept, cut)
					_append_unique(cap, cut)
			if kept.size() >= 3:
				clipped.append(kept)
		if cap.size() >= 3:
			var ordered := PackedVector3Array()
			for index in _ordered(cap, _indices(0, cap.size()), normal):
				ordered.append(cap[index])
			clipped.append(ordered)
		polygons = clipped
	var points := PackedVector3Array()
	var faces: Array = []
	var radius := 0.0
	for polygon in polygons:
		var members := PackedInt32Array()
		for point in polygon:
			members.append(_append_unique(points, point))
			radius = maxf(radius, point.length())
		faces.append(members)
	for i in points.size():
		points[i] /= radius
	return {"vertices": points, "faces": faces}

static func _append_unique(points: PackedVector3Array, point: Vector3) -> int:
	for i in points.size():
		if points[i].distance_squared_to(point) < 0.00000001:
			return i
	points.append(point)
	return points.size() - 1

# --- convex hull face recovery ------------------------------------------------

static func _hull_faces(points: PackedVector3Array) -> Array:
	var planes: Array = []
	var count := points.size()
	for i in range(count):
		for j in range(i + 1, count):
			for k in range(j + 1, count):
				var normal := (points[j] - points[i]).cross(points[k] - points[i])
				if normal.length() < 0.0001:
					continue
				normal = normal.normalized()
				var offset := normal.dot(points[i])
				if offset < 0.0:
					normal = -normal
					offset = -offset
				if offset < 0.0001:
					continue
				var outside := false
				for index in range(count):
					if normal.dot(points[index]) > offset + EPSILON:
						outside = true
						break
				if outside:
					continue
				var duplicate := false
				for plane in planes:
					if plane.normal.dot(normal) > 0.999 and absf(float(plane.offset) - offset) < 0.001:
						duplicate = true
						break
				if duplicate:
					continue
				planes.append({"normal": normal, "offset": offset})
	var faces: Array = []
	for plane in planes:
		var members: Array[int] = []
		for index in range(count):
			if absf(plane.normal.dot(points[index]) - plane.offset) <= EPSILON * 4.0:
				members.append(index)
		if members.size() < 3:
			continue
		faces.append(_ordered(points, members, plane.normal))
	faces.sort_custom(func(a, b) -> bool:
		var ca := _centroid(points, a)
		var cb := _centroid(points, b)
		if absf(ca.y - cb.y) > 0.001:
			return ca.y > cb.y
		return atan2(ca.z, ca.x) < atan2(cb.z, cb.x))
	return faces

static func _ordered(points: PackedVector3Array, members: Array[int], normal: Vector3) -> PackedInt32Array:
	var centre := _centroid(points, members)
	var axis := normal.cross(Vector3.UP)
	if axis.length() < 0.05:
		axis = normal.cross(Vector3.FORWARD)
	axis = axis.normalized()
	var other := normal.cross(axis).normalized()
	var sorted := members.duplicate()
	sorted.sort_custom(func(a: int, b: int) -> bool:
		var pa := points[a] - centre
		var pb := points[b] - centre
		return atan2(pa.dot(other), pa.dot(axis)) < atan2(pb.dot(other), pb.dot(axis)))
	var result := PackedInt32Array()
	for index in sorted:
		result.append(index)
	# Wind counter-clockwise when seen from outside.
	if (points[result[1]] - points[result[0]]).cross(points[result[2]] - points[result[0]]).dot(normal) < 0.0:
		result.reverse()
	return result

static func _plane_normal(points: PackedVector3Array, face: PackedInt32Array, centre: Vector3) -> Vector3:
	## Newell's method: correct for any planar polygon, including the kite faces of a d10.
	var normal := Vector3.ZERO
	for i in range(face.size()):
		var a := points[face[i]]
		var b := points[face[(i + 1) % face.size()]]
		normal += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	if normal.length() < 0.0001:
		return centre.normalized()
	normal = normal.normalized()
	return normal if normal.dot(centre) > 0.0 else -normal

static func _centroid(points: PackedVector3Array, members: Variant) -> Vector3:
	var total := Vector3.ZERO
	for index in members:
		total += points[index]
	return total / maxf(1.0, float(members.size()))

# --- frames and mesh ----------------------------------------------------------

static func _frames(points: PackedVector3Array, faces: Array) -> Array:
	var frames: Array = []
	for face in faces:
		var centre := _centroid(points, face)
		var normal := _plane_normal(points, face, centre)
		var up := Vector3.UP
		if absf(normal.dot(up)) > 0.94:
			up = Vector3.FORWARD
		var plane_up := (up - normal * normal.dot(up)).normalized()
		var plane_right := plane_up.cross(normal).normalized()
		var inradius := INF
		for i in range(face.size()):
			var a := points[face[i]]
			var b := points[face[(i + 1) % face.size()]]
			var edge := b - a
			if edge.length() < 0.0001:
				continue
			inradius = minf(inradius, ((a - centre) - edge.normalized() * (a - centre).dot(edge.normalized())).length())
		frames.append({
			"centre": centre, "normal": normal, "right": plane_right, "up": plane_up,
			"inradius": 0.9 if is_inf(inradius) else inradius, "sides": face.size()})
	return frames

static func mesh(shape: String, colors: PackedColorArray) -> ArrayMesh:
	var built := solid(shape)
	var points: PackedVector3Array = built.vertices
	var faces: Array = built.faces
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(faces.size()):
		var face: PackedInt32Array = faces[index]
		var frame: Dictionary = built.surface_frames[index]
		var color: Color = colors[index % colors.size()] if colors.size() > 0 else Color.WHITE
		for corner in range(1, face.size() - 1):
			# Godot treats clockwise-from-the-front triangles as front facing.
			for offset in [0, corner + 1, corner]:
				surface.set_normal(frame.normal)
				surface.set_color(color)
				var point := points[face[offset]]
				surface.set_uv(Vector2((point - frame.centre).dot(frame.right), (point - frame.centre).dot(frame.up)) * 0.5 + Vector2(0.5, 0.5))
				surface.add_vertex(point)
	## Tangents along each face's own right and up, for a die with grooves cut into its faces.
	surface.generate_tangents()
	surface.index()
	return surface.commit()

# --- the rounded solid (the Poster dice, November 27, 2026) -----------------------------------

static var _rounded: Dictionary = {}

static func tangential(shape: String) -> bool:
	## Whether every face of the solid touches one sphere (its planes all one distance from the
	## middle): every die but the d3, whose tips stand farther out than its sides, and the coin.
	var frames: Array = solid(shape).surface_frames
	var reach: float = Vector3(frames[0].centre).dot(Vector3(frames[0].normal))
	for frame in frames:
		if absf(Vector3(frame.centre).dot(Vector3(frame.normal)) - reach) > 0.0005:
			return false
	return true

static var _insets: Dictionary = {}

static func inset(shape: String, radius: float) -> Dictionary:
	## The solid with every face plane moved `radius` in (December 9, 2026: the d3): the solid a
	## rounded die is that solid grown by a ball of `radius`. For a solid whose faces touch one
	## sphere this is the solid scaled about its middle; for any other (the d3) the planes are cut
	## in turn from a large cube, as `_polar` cuts the many-faced dice, so a corner where four
	## faces meet comes out right. {vertices, faces, normals}, each face on its own plane.
	var key: String = "%s|%.4f" % [shape, radius]
	if _insets.has(key):
		return _insets[key]
	var built := solid(shape)
	var frames: Array = built.surface_frames
	var out: Dictionary
	if tangential(shape):
		var reach: float = Vector3(frames[0].centre).dot(Vector3(frames[0].normal))
		var shrink: float = (reach - radius) / reach
		var points := PackedVector3Array()
		for point in built.vertices:
			points.append(point * shrink)
		var normals: Array = []
		for f in built.faces.size():
			normals.append(Vector3(frames[f].normal))
		out = {"vertices": points, "faces": built.faces, "normals": normals}
	else:
		var cube := _vertices("D6")
		for i in cube.size():
			cube[i] *= 8.0
		var polygons: Array = []
		var owners: Array = []
		for face in _hull_faces(cube):
			var polygon := PackedVector3Array()
			for index in face:
				polygon.append(cube[index])
			polygons.append(polygon)
			owners.append(-1)
		for f in frames.size():
			var normal: Vector3 = Vector3(frames[f].normal)
			var offset: float = Vector3(frames[f].centre).dot(normal) - radius
			var clipped: Array = []
			var kept_owners: Array = []
			var cap := PackedVector3Array()
			for p in polygons.size():
				var polygon: PackedVector3Array = polygons[p]
				var kept := PackedVector3Array()
				for i in polygon.size():
					var a: Vector3 = polygon[i]
					var b: Vector3 = polygon[(i + 1) % polygon.size()]
					var da := normal.dot(a) - offset
					var db := normal.dot(b) - offset
					if absf(da) < 0.000001:
						da = 0.0
					if absf(db) < 0.000001:
						db = 0.0
					if da <= 0.0:
						_append_unique(kept, a)
					if da == 0.0:
						_append_unique(cap, a)
					if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
						var cut := a.lerp(b, da / (da - db))
						_append_unique(kept, cut)
						_append_unique(cap, cut)
				if kept.size() >= 3:
					clipped.append(kept)
					kept_owners.append(owners[p])
			if cap.size() >= 3:
				var ordered := PackedVector3Array()
				for index in _ordered(cap, _indices(0, cap.size()), normal):
					ordered.append(cap[index])
				clipped.append(ordered)
				kept_owners.append(f)
			polygons = clipped
			owners = kept_owners
		var points := PackedVector3Array()
		var faces: Array = []
		var normals: Array = []
		for p in polygons.size():
			if int(owners[p]) < 0:
				continue
			var members := PackedInt32Array()
			for point in polygons[p]:
				var at: int = _append_unique(points, point)
				if not members.has(at):
					members.append(at)
			if members.size() >= 3:
				faces.append(members)
				normals.append(Vector3(frames[int(owners[p])].normal))
		out = {"vertices": points, "faces": faces, "normals": normals}
	_insets[key] = out
	return out

static func rounded(shape: String, radius: float, segments: int) -> ArrayMesh:
	## The solid with its edges and corners rounded at `radius`: each face plane stays where it is
	## (so the numerals' frames still sit on them and a roll still lands on the same face), each
	## face shrinks by the radius, each edge becomes a strip of `segments` bands bending from one
	## face's normal to the next, and each corner a patch of sphere: the solid moved in by the
	## radius (`inset`) and grown out again by a ball of it. The coin is turned on a lathe instead
	## (`_rounded_coin`). Its colors are white: a flat die's faces are colored per pixel by
	## dice_style.gd from the faces' planes, never from the mesh, so two colors never blend across
	## a rounded edge. Made once a shape and shared.
	var key: String = "%s|%.3f|%d" % [shape, radius, segments]
	if _rounded.has(key):
		return _rounded[key]
	if shape == "D2":
		_rounded[key] = _rounded_coin(radius, segments)
		return _rounded[key]
	var round_kept: bool = tangential(shape)
	var shrunk: Dictionary = inset(shape, radius)
	var points: PackedVector3Array = shrunk.vertices
	var faces: Array = shrunk.faces
	var normals: Array = shrunk.normals
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	## The faces, flat.
	for f in faces.size():
		var poly: PackedInt32Array = faces[f]
		var n: Vector3 = normals[f]
		for i in range(1, poly.size() - 1):
			_rounded_tri(surface, [points[poly[0]] + n * radius, points[poly[i]] + n * radius, points[poly[i + 1]] + n * radius], [n, n, n])
	## The edges: a strip between each pair of faces, bending from one normal to the other.
	var owner: Dictionary = {}
	for f in faces.size():
		var poly: PackedInt32Array = faces[f]
		for i in poly.size():
			var a: int = poly[i]
			var b: int = poly[(i + 1) % poly.size()]
			var edge_key: String = "%d_%d" % [mini(a, b), maxi(a, b)]
			if not owner.has(edge_key):
				owner[edge_key] = f
				continue
			var g: int = owner[edge_key]
			var pa: Vector3 = points[a]
			var pb: Vector3 = points[b]
			for step in segments:
				var n0: Vector3 = (normals[g] as Vector3).lerp(normals[f], float(step) / float(segments)).normalized()
				var n1: Vector3 = (normals[g] as Vector3).lerp(normals[f], float(step + 1) / float(segments)).normalized()
				_rounded_tri(surface, [pa + n0 * radius, pb + n0 * radius, pb + n1 * radius], [n0, n0, n1])
				_rounded_tri(surface, [pa + n0 * radius, pb + n1 * radius, pa + n1 * radius], [n0, n1, n1])
	## The corners: a patch of sphere round each vertex, fanned from its middle direction between
	## each pair of the faces that meet there, in the same bands as the edges so nothing cracks.
	var meeting: Array = []
	meeting.resize(points.size())
	for v in points.size():
		meeting[v] = []
	for f in faces.size():
		for v in faces[f]:
			meeting[v].append(f)
	for v in points.size():
		var around: Array = meeting[v]
		if around.size() < 3:
			continue
		var middle := Vector3.ZERO
		for f in around:
			middle += normals[f]
		middle = middle.normalized()
		## Turned about the corner's own direction (a solid off one sphere: about its faces' middle).
		var axis: Vector3 = points[v].normalized() if round_kept else middle
		var u: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
		var w: Vector3 = axis.cross(u)
		around.sort_custom(func(p: int, q: int) -> bool:
			return atan2((normals[p] as Vector3).dot(w), (normals[p] as Vector3).dot(u)) < atan2((normals[q] as Vector3).dot(w), (normals[q] as Vector3).dot(u)))
		var at: Vector3 = points[v]
		for j in around.size():
			var na: Vector3 = normals[around[j]]
			var nb: Vector3 = normals[around[(j + 1) % around.size()]]
			var grid: Dictionary = {}
			for i in range(segments + 1):
				for k in range(segments + 1 - i):
					grid[Vector2i(i, k)] = (middle * float(segments - i - k) + na * float(i) + nb * float(k)).normalized()
			for i in range(segments):
				for k in range(segments - i):
					var d0: Vector3 = grid[Vector2i(i, k)]
					var d1: Vector3 = grid[Vector2i(i + 1, k)]
					var d2: Vector3 = grid[Vector2i(i, k + 1)]
					_rounded_tri(surface, [at + d0 * radius, at + d1 * radius, at + d2 * radius], [d0, d1, d2])
					if i + k < segments - 1:
						var d3: Vector3 = grid[Vector2i(i + 1, k + 1)]
						_rounded_tri(surface, [at + d1 * radius, at + d3 * radius, at + d2 * radius], [d1, d3, d2])
	## Shared corners shared once: the many-faced dice's corners would otherwise be most of the mesh.
	surface.index()
	var mesh: ArrayMesh = surface.commit()
	_rounded[key] = mesh
	return mesh

## The coin's lathe: how many steps round its rim.
const COIN_ROUND_STEPS := 48

static func _rounded_coin(radius: float, segments: int) -> ArrayMesh:
	## The coin rounded (December 9, 2026): its two faces flat on the planes the sharp coin's lie
	## on, its rim a band rounded into each face at `radius`, a ball of `radius` rolled round a
	## disk, as the other dice are rounded. The same reach as the sharp coin (1 across its middle),
	## so it is framed as before.
	var built := solid("D2")
	var top: float = Vector3(built.surface_frames[0].centre).dot(Vector3(built.surface_frames[0].normal))
	var rim: float = 1.0
	## The profile from the top face's middle round the rim to the bottom's, as (out, up) with
	## its normal.
	var profile: Array = [[Vector2(0.0, top), Vector2(0.0, 1.0)]]
	for step in range(segments + 1):
		var angle: float = PI * 0.5 * (1.0 - float(step) / float(segments))
		var n := Vector2(cos(angle), sin(angle))
		profile.append([Vector2(rim - radius, top - radius) + n * radius, n])
	for step in range(segments + 1):
		var angle: float = -PI * 0.5 * float(step) / float(segments)
		var n := Vector2(cos(angle), sin(angle))
		profile.append([Vector2(rim - radius, -top + radius) + n * radius, n])
	profile.append([Vector2(0.0, -top), Vector2(0.0, -1.0)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in COIN_ROUND_STEPS:
		var a0: float = TAU * float(i) / COIN_ROUND_STEPS
		var a1: float = TAU * float(i + 1) / COIN_ROUND_STEPS
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		for k in range(profile.size() - 1):
			var p: Vector2 = profile[k][0]
			var q: Vector2 = profile[k + 1][0]
			var np: Vector2 = profile[k][1]
			var nq: Vector2 = profile[k + 1][1]
			var p0: Vector3 = d0 * p.x + Vector3.UP * p.y
			var p1: Vector3 = d1 * p.x + Vector3.UP * p.y
			var q0: Vector3 = d0 * q.x + Vector3.UP * q.y
			var q1: Vector3 = d1 * q.x + Vector3.UP * q.y
			var n_p0: Vector3 = (d0 * np.x + Vector3.UP * np.y).normalized()
			var n_p1: Vector3 = (d1 * np.x + Vector3.UP * np.y).normalized()
			var n_q0: Vector3 = (d0 * nq.x + Vector3.UP * nq.y).normalized()
			var n_q1: Vector3 = (d1 * nq.x + Vector3.UP * nq.y).normalized()
			if p.distance_to(q) < 0.000001:
				continue
			## The faces' middles are one point each: a fan there, not a strip.
			if p.x > 0.000001:
				_rounded_tri(surface, [p0, p1, q1], [n_p0, n_p1, n_q1])
			if q.x > 0.000001:
				_rounded_tri(surface, [p0, q1, q0], [n_p0, n_q1, n_q0])
	surface.index()
	return surface.commit()

static func _rounded_tri(surface: SurfaceTool, p: Array, n: Array) -> void:
	var across: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if across.length() < 0.0000001:
		return
	var outward: Vector3 = n[0] + n[1] + n[2]
	## Godot draws a triangle wound clockwise, seen from outside, as its front.
	var order: Array = [0, 2, 1] if across.dot(outward) > 0.0 else [0, 1, 2]
	for i in order:
		surface.set_normal(n[i])
		surface.set_color(Color.WHITE)
		surface.add_vertex(p[i])
