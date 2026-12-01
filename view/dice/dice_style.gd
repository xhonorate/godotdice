extends RefCounted
## The Poster dice (the owner's pick, November 27, 2026: the flat "B+C" restyle with the crease;
## the studies are build/look_study_nov26/DICE.md, DICE2.md, DICE3.md).
##
## A plain die and a creature's action die are drawn flat: every face one tone, its own color where
## it looks at the reader, toward paper as it turns to the upper left, toward its own shade as it
## turns away; no lamp, no highlight, no gradient across a flat face. Which face a pixel belongs to
## is worked out per pixel (the face whose plane it lies nearest), so two faces' colors never smear
## into each other on a rounded edge; where faces of two different kinds meet, each darkens into its
## own shade toward the join (the crease). Every die, of any material, wears an even ink edge and a
## hard offset shadow, the solid itself again in flat ink.
##
## Shaders are built here from code, as gem_cut.gd builds its cuts: one shader each, shared by every
## die; the faces' material is shared by every die of one shape and one set of face colors, and the
## edge and shadow materials are each view's own (they carry its size and whether it is held).

## The ink of the numerals on a light face, of the edge and of the shadow (the mockup's).
const NUMERAL_INK := Color("0a0d18")
const SHADOW_INK := Color("04060c")
## The edge, as a share of the die's own cell (2 px on the dock's 100 px die), and never under a
## pixel however small the die is drawn.
const EDGE_SHARE: float = 0.02
## The shadow: right and down, in the view's own units (about 4 px on the dock's die, the mockup's
## `4px 4px 0`), and further when the die is picked up and held.
const SHADOW_REST := Vector2(0.075, 0.075)
const SHADOW_HELD := Vector2(0.13, 0.17)
## Where the flat tones' light comes from, across the screen.
const LIGHT_FROM := Vector2(-0.5, 0.866)

## The faces: flat tones, a face per pixel, the crease. `face_count` 0 reads the color from the
## mesh instead (a solid of more than MAX_FACES surfaces: a d24 and up, the coin with its rim).
const FACES_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

const int MAX_FACES = 20;
uniform int face_count = 0;
uniform vec3 normals[MAX_FACES];
uniform float offsets[MAX_FACES];
uniform vec3 tints[MAX_FACES];
// What a face is (a move's kind, a plain face's etching): the crease runs only between kinds.
uniform float groups[MAX_FACES];
// A face looking less than this toward the reader hands its sliver of a rounded edge to the face
// it borders.
uniform float hide_from = 0.02;
uniform float crease_w = 0.05;
uniform float crease_amt = 0.8;

uniform vec2 light_from = vec2(-0.5, 0.866);
uniform float turn_from = 0.22;
uniform float turn_full = 0.55;
uniform float bias = 0.35;
uniform float lift = 0.6;
uniform float drop = 0.7;
uniform float shade_mul = 0.82;
uniform vec3 paper = vec3(1.0, 0.99, 0.96);

varying vec3 obj;

void vertex() {
	obj = VERTEX;
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// A face is its own color looking at the reader; turned toward the light it goes toward paper,
// turned away toward its own shade (its color squared, darker without going grey).
vec3 toned(vec3 base, vec3 n) {
	float across = length(n.xy);
	float turned = smoothstep(turn_from, turn_full, across);
	float side = across > 0.0001 ? dot(n.xy / across, normalize(light_from)) : 0.0;
	float v = side - bias;
	float toward = clamp(v / (1.0 - bias), 0.0, 1.0) * turned;
	float away = clamp(-v / (1.0 + bias), 0.0, 1.0) * turned;
	vec3 c = mix(base, paper, toward * lift);
	return mix(c, base * base * shade_mul, away * drop);
}

float seen(vec3 zrow, vec3 normal) {
	return smoothstep(hide_from - 0.02, hide_from + 0.02, dot(zrow, normal));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 base = COLOR.rgb;
	float crease = 0.0;
	if (face_count > 0) {
		// The face this pixel belongs to: the plane it lies nearest. On a flat face that is the
		// face; on a rounded edge the split runs down the middle of the bevel; at a corner the
		// three splits meet in a Y. `s` is linear in the point, so the split is clean across every
		// triangle of the mesh.
		float sv[MAX_FACES];
		float s1 = -1e6;
		float s2 = -1e6;
		float s3 = -1e6;
		int f1 = 0;
		int f2 = 0;
		int f3 = 0;
		for (int i = 0; i < MAX_FACES; i++) {
			if (i >= face_count) {
				break;
			}
			float s = dot(obj, normals[i]) - offsets[i];
			sv[i] = s;
			if (s > s1) {
				s3 = s2; f3 = f2;
				s2 = s1; f2 = f1;
				s1 = s; f1 = i;
			} else if (s > s2) {
				s3 = s2; f3 = f2;
				s2 = s; f2 = i;
			} else if (s > s3) {
				s3 = s; f3 = i;
			}
		}
		mat3 to_view = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
		vec3 zrow = vec3(to_view[0][2], to_view[1][2], to_view[2][2]);
		// A face turned away shows only a sliver past the silhouette: it is given to the face it
		// borders, so the outline is never fringed with a hairline of another color.
		float hidden = 1.0 - seen(zrow, normals[f1]);
		float hidden2 = 1.0 - seen(zrow, normals[f2]);
		float hidden3 = 1.0 - seen(zrow, normals[f3]);
		vec3 apart = normals[f1] - normals[f2];
		float per_px = max(abs(dot(dFdx(obj), apart)) + abs(dot(dFdy(obj), apart)), 1e-7);
		vec3 color = mix(mix(tints[f2], tints[f1], hidden2), tints[f1], clamp(0.5 + (s1 - s2) / per_px, 0.0, 1.0));
		if (hidden > 0.0) {
			vec3 apart23 = normals[f2] - normals[f3];
			float per23 = max(abs(dot(dFdx(obj), apart23)) + abs(dot(dFdy(obj), apart23)), 1e-7);
			vec3 c2 = mix(tints[f2], tints[f3], hidden2 * (1.0 - hidden3));
			vec3 c3 = mix(tints[f3], tints[f2], hidden3);
			color = mix(color, mix(c3, c2, clamp(0.5 + (s2 - s3) / per23, 0.0, 1.0)), hidden);
		}
		// The crease: how far the pixel is from the nearest face of another kind that is seen
		// (measured past any split between two faces of one kind, so it never stops in a step at a
		// corner), deepest at the join and gone `crease_w` into the face.
		float o1 = -1e6;
		float o2 = -1e6;
		float o3 = -1e6;
		for (int i = 0; i < MAX_FACES; i++) {
			if (i >= face_count) {
				break;
			}
			float seen_s = sv[i] - 10.0 * (1.0 - seen(zrow, normals[i]));
			if (abs(groups[i] - groups[f1]) > 0.5 && seen_s > o1) {
				o1 = seen_s;
			}
			if (abs(groups[i] - groups[f2]) > 0.5 && seen_s > o2) {
				o2 = seen_s;
			}
			if (abs(groups[i] - groups[f3]) > 0.5 && seen_s > o3) {
				o3 = seen_s;
			}
		}
		float fold1 = pow(1.0 - smoothstep(0.0, crease_w, s1 - o1), 2.0);
		float fold2 = pow(1.0 - smoothstep(0.0, crease_w, s2 - o2), 2.0);
		float fold3 = pow(1.0 - smoothstep(0.0, crease_w, s3 - o3), 2.0);
		crease = mix(fold1, mix(fold2, fold3, hidden2), hidden) * crease_amt;
		base = color;
	}
	vec3 c = toned(base, n);
	c = mix(c, base * base * shade_mul, crease);
	ALBEDO = to_linear(clamp(c, 0.0, 1.0));
}
"""

## The edge: the shell (the same solid, its back faces) pushed out across the screen by a fixed
## share of the view, along the direction out from the solid's middle, so it is as thick at every
## angle and a flat-faced solid's split normals never open cracks in it.
const EDGE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, skip_vertex_transform, depth_draw_opaque;

uniform vec4 ink : source_color = vec4(0.016, 0.024, 0.047, 1.0);
uniform float width = 0.0133;

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 out_dir = normalize((MODELVIEW_MATRIX * vec4(normalize(VERTEX), 0.0)).xyz);
	VERTEX = at.xyz;
	NORMAL = out_dir;
	vec4 clip = PROJECTION_MATRIX * at;
	// Through the projection, so the push follows the screen whichever way clip space faces.
	vec2 push = (PROJECTION_MATRIX * vec4(out_dir, 0.0)).xy;
	float reach = length(push);
	push = reach > 0.0001 ? push / reach : vec2(0.0);
	clip.xy += push * width * 2.0 * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = ink.rgb;
}
"""

## The shadow: the solid again in flat ink, pushed right and down across the screen and far
## behind it, grown by the edge's width so it takes the edge in. It turns and hops with the die.
const SHADOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, skip_vertex_transform, depth_draw_opaque;

uniform vec4 ink : source_color = vec4(0.016, 0.024, 0.047, 1.0);
uniform vec2 offset = vec2(0.075, -0.075);
uniform float width = 0.0;

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 out_dir = normalize((MODELVIEW_MATRIX * vec4(normalize(VERTEX), 0.0)).xyz);
	at.xy += offset;
	at.z -= 3.0;
	VERTEX = at.xyz;
	vec4 clip = PROJECTION_MATRIX * at;
	vec2 push = (PROJECTION_MATRIX * vec4(out_dir, 0.0)).xy;
	float reach = length(push);
	push = reach > 0.0001 ? push / reach : vec2(0.0);
	clip.xy += push * width * 2.0 * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = ink.rgb;
}
"""

const MAX_FACES: int = 20

const Geometry = preload("res://view/dice/dice_geometry.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")

static func prop(die: Dictionary, edge_share: float = 0.0016) -> Node3D:
	## A die as a prop in a room (the merchant's counter, the anvil, the carver's bench): the same
	## flat solid as a DiceView draws, with its numerals on every face (a prop is looked at, not
	## rolled) and an even ink edge `edge_share` of the room's view wide, no shadow (the room casts
	## its own). One unit from its middle to a corner, as `DiceGeometry.solid` builds it.
	var node := Node3D.new()
	var shape: String = str(die.get("shape", "D6")).to_upper()
	var built: Dictionary = Geometry.solid(shape)
	var frames: Array = built.frames
	var palette: Dictionary = DiceIcons.die_palette(die)
	var faces: Array = die.get("faces", [])
	var colors := PackedColorArray()
	for index in range(frames.size()):
		var tone: Color = Color(palette.body)
		var kind: String = str(faces[index].get("kind", "plain")) if index < faces.size() and faces[index] is Dictionary else "plain"
		if kind != "plain":
			tone = tone.lerp(DiceIcons.face_kind_tint(kind), 0.55)
		colors.append(tone)
	for _i in range(frames.size(), built.faces.size()):
		colors.append(Color(palette.edge).lightened(0.12))
	var mesh: ArrayMesh = Geometry.rounded(shape, 0.17, 8) if shape == "D6" else Geometry.mesh(shape, colors)
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = faces_material(shape, colors, groups_of(faces, built.faces.size(), frames.size(), false), built.surface_frames)
	node.add_child(body)
	var shell := MeshInstance3D.new()
	shell.mesh = mesh
	var edge := edge_material()
	edge.set_shader_parameter("width", edge_share)
	shell.material_override = edge
	node.add_child(shell)
	var numeral: Color = NUMERAL_INK if Color(palette.body).get_luminance() > 0.45 else Color("f4f7fb")
	for index in range(frames.size()):
		var frame: Dictionary = frames[index]
		var face: Variant = faces[index] if index < faces.size() else index + 1
		var label := Label3D.new()
		label.text = DiceIcons.face_text(int(face.get("value", index + 1)) if face is Dictionary else int(face), str(face.get("kind", "plain")) if face is Dictionary else "plain")
		label.font = DeepUi.bold_font()
		label.font_size = 96
		label.modulate = numeral
		label.double_sided = false
		label.shaded = false
		label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		label.pixel_size = float(frame.inradius) * 1.5 / (96.0 * (0.58 * float(maxi(1, label.text.length())) + 0.42)) * (1.2 if shape == "D8" else 1.0)
		label.transform = Transform3D(Basis(frame.right, frame.up, frame.normal), frame.centre + frame.normal * 0.006)
		node.add_child(label)
	return node

static var _shaders: Dictionary = {}
static var _faces: Dictionary = {}

static func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var shader := Shader.new()
		shader.code = code
		_shaders[key] = shader
	return _shaders[key]

static func faces_material(shape: String, colors: PackedColorArray, groups: PackedFloat32Array, planes: Array) -> ShaderMaterial:
	## The faces of a flat die: one material for each shape and set of face colors and kinds,
	## shared by every die that matches. `planes` are the solid's surface frames (all of them, the
	## decorative ones too: a point must find its nearest among every surface). A solid of more
	## surfaces than MAX_FACES takes its colors from the mesh.
	var key: String = "%s|%s|%s" % [shape, ",".join(Array(colors).map(func(c: Color) -> String: return c.to_html(false))), ",".join(Array(groups).map(func(g: float) -> String: return str(int(g))))]
	if _faces.has(key):
		return _faces[key]
	var material := ShaderMaterial.new()
	material.shader = _shader("faces", FACES_SHADER)
	var count: int = planes.size() if planes.size() <= MAX_FACES else 0
	var normals := PackedVector3Array()
	var offsets := PackedFloat32Array()
	var tints := PackedVector3Array()
	var kinds := PackedFloat32Array()
	for i in MAX_FACES:
		if i < count:
			var normal: Vector3 = Vector3(planes[i].normal)
			normals.append(normal)
			offsets.append(Vector3(planes[i].centre).dot(normal))
			var tone: Color = colors[i % colors.size()]
			tints.append(Vector3(tone.r, tone.g, tone.b))
			kinds.append(groups[i] if i < groups.size() else 99.0)
		else:
			normals.append(Vector3.UP)
			offsets.append(1e6)
			tints.append(Vector3.ZERO)
			kinds.append(-1.0)
	material.set_shader_parameter("face_count", count)
	material.set_shader_parameter("normals", normals)
	material.set_shader_parameter("offsets", offsets)
	material.set_shader_parameter("tints", tints)
	material.set_shader_parameter("groups", kinds)
	material.set_shader_parameter("light_from", LIGHT_FROM)
	_faces[key] = material
	return material

static func edge_material() -> ShaderMaterial:
	## A view's own: its width follows the view's size.
	var material := ShaderMaterial.new()
	material.shader = _shader("edge", EDGE_SHADER)
	material.set_shader_parameter("ink", SHADOW_INK)
	return material

static func shadow_material() -> ShaderMaterial:
	## A view's own: its offset follows whether the die is held, its width the view's size.
	var material := ShaderMaterial.new()
	material.shader = _shader("shadow", SHADOW_SHADER)
	material.set_shader_parameter("ink", SHADOW_INK)
	material.render_priority = -2
	return material

static func set_shadow(material: ShaderMaterial, held: float) -> void:
	## `held` from 0 (at rest) to 1 (picked up), as the view's y runs up (the shader's offset is in
	## view space, y up).
	var at: Vector2 = SHADOW_REST.lerp(SHADOW_HELD, clampf(held, 0.0, 1.0))
	material.set_shader_parameter("offset", Vector2(at.x, -at.y))

static func edge_width(cell: float, room: float) -> float:
	## The edge's share of the whole view (the cell and the room round it), at least a pixel.
	var px: float = maxf(cell * EDGE_SHARE, 1.0)
	return px / maxf(1.0, cell * room)

static func groups_of(faces: Array, surfaces: int, playable: int, marked: bool) -> PackedFloat32Array:
	## What each surface is, for the crease: a creature's move kind, a plain face's etching, and a
	## decorative surface (a d3's tips, a coin's rim) a kind of its own.
	const KINDS := ["plain", "attack", "guard", "meddle", "mend", "ready", "dud"]
	var out := PackedFloat32Array()
	for index in surfaces:
		if index >= playable:
			out.append(99.0)
			continue
		var face: Variant = faces[index] if index < faces.size() else null
		if marked:
			var kind: String = str(face.get("move_kind", "dud")) if face is Dictionary else "dud"
			out.append(float(KINDS.find(kind)) if kind in KINDS else 6.0)
		else:
			var etched: String = str(face.get("kind", "plain")) if face is Dictionary else "plain"
			out.append(0.0 if etched == "plain" else float(10 + absi(hash(etched)) % 80))
	return out
