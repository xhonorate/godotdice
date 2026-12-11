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
## mesh instead (a solid of more than MAX_FACES surfaces, which no die has since December 9, 2026:
## the d100 has 100, and the coin is found from its two faces alone, `shader_planes`). Each face is
## two vec4s, so a hundred of them stay well inside the smallest uniform block a renderer allows.
const FACES_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

const int MAX_FACES = 100;
uniform int face_count = 0;
// Each face's plane: its normal, and its distance from the middle.
uniform vec4 planes[MAX_FACES];
// Each face's color, and what it is (a move's kind, a plain face's etching): the crease runs only
// between kinds.
uniform vec4 tints[MAX_FACES];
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
			float s = dot(obj, planes[i].xyz) - planes[i].w;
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
		float hidden = 1.0 - seen(zrow, planes[f1].xyz);
		float hidden2 = 1.0 - seen(zrow, planes[f2].xyz);
		float hidden3 = 1.0 - seen(zrow, planes[f3].xyz);
		vec3 apart = planes[f1].xyz - planes[f2].xyz;
		float per_px = max(abs(dot(dFdx(obj), apart)) + abs(dot(dFdy(obj), apart)), 1e-7);
		vec3 color = mix(mix(tints[f2].rgb, tints[f1].rgb, hidden2), tints[f1].rgb, clamp(0.5 + (s1 - s2) / per_px, 0.0, 1.0));
		if (hidden > 0.0) {
			vec3 apart23 = planes[f2].xyz - planes[f3].xyz;
			float per23 = max(abs(dot(dFdx(obj), apart23)) + abs(dot(dFdy(obj), apart23)), 1e-7);
			vec3 c2 = mix(tints[f2].rgb, tints[f3].rgb, hidden2 * (1.0 - hidden3));
			vec3 c3 = mix(tints[f3].rgb, tints[f2].rgb, hidden3);
			color = mix(color, mix(c3, c2, clamp(0.5 + (s2 - s3) / per23, 0.0, 1.0)), hidden);
		}
		// The crease: how far the pixel is from the nearest face of another kind that is seen
		// (measured past any split between two faces of one kind, so it never stops in a step at a
		// corner), deepest at the join and gone `crease_w` into the face. Each face's distance is
		// worked out again rather than kept from the first pass: a hundred of them held per pixel
		// would spill out of a phone's registers.
		float g1 = tints[f1].a;
		float g2 = tints[f2].a;
		float g3 = tints[f3].a;
		float o1 = -1e6;
		float o2 = -1e6;
		float o3 = -1e6;
		for (int i = 0; i < MAX_FACES; i++) {
			if (i >= face_count) {
				break;
			}
			vec4 plane = planes[i];
			float seen_s = dot(obj, plane.xyz) - plane.w - 10.0 * (1.0 - seen(zrow, plane.xyz));
			float g = tints[i].a;
			if (abs(g - g1) > 0.5 && seen_s > o1) {
				o1 = seen_s;
			}
			if (abs(g - g2) > 0.5 && seen_s > o2) {
				o2 = seen_s;
			}
			if (abs(g - g3) > 0.5 && seen_s > o3) {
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

## The materials (the owner's picks, December 3, 2026, six review rounds on the page
## JaLX4Dq7RBw1mGTUvGmWAV, marks in its db `mat1`..`mat6`): a die made of a material is the flat die
## above with its material drawn on in flat shapes, no lamp and no gradient. Which face a pixel
## belongs to is worked out as the faces shader does; each face also knows its own frame (right,
## up, middle, inradius, sides, where its first edge points), so a gem's facets and a plate's
## rivets are drawn in the face's own outline. The noise-made materials (opal, cloud, granite,
## blood) are cut from the solid in its own space, so they run on across the edges.
## `look`: 1 gem cut, 2 diamond brilliant, 3 opal, 4 glass, 5 crystal, 6 iron, 7 copper, 8 cloud,
## 9 granite, 10 blood.
const MATERIAL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

const int MAX_FACES = 100;
uniform int face_count = 0;
// Each face's frame, packed four to a vec4 so a hundred faces fit the smallest uniform block: its
// plane (normal, distance from the middle), its right (and its inradius), its up (and how many
// sides it has, at most 12), its middle (and where its first edge points).
uniform vec4 planes[MAX_FACES];
uniform vec4 rights[MAX_FACES];
uniform vec4 ups[MAX_FACES];
uniform vec4 centres[MAX_FACES];
// An etched face keeps its tint over the material (its amount, `a`, 0 on a plain face).
uniform vec4 tints[MAX_FACES];
uniform float hide_from = 0.02;

uniform int look = 1;
uniform vec3 base_col = vec3(0.9);
uniform vec3 hi_col = vec3(1.0);
uniform vec3 lo_col = vec3(0.3);
uniform vec3 acc_col = vec3(1.0);
uniform vec3 acc2_col = vec3(0.0);

uniform vec2 light_from = vec2(-0.5, 0.866);
uniform float turn_from = 0.22;
uniform float turn_full = 0.55;
uniform float bias = 0.35;
uniform float lift = 0.45;
uniform float drop = 0.75;
// A blood die's swell as a kill's blood runs into it (blood_fx.gd): one die feeds at a time.
instance uniform float pulse = 0.0;

varying vec3 obj;

void vertex() {
	obj = VERTEX;
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return 0.55 * vnoise(p) + 0.3 * vnoise(p * 2.03 + 7.1) + 0.15 * vnoise(p * 4.1 + 3.3);
}

// The nearest cell point (3D Voronoi): distance to it and its id.
vec2 cells(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float d1 = 9.0;
	float id = 0.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 r = g + vec3(hash13(i + g), hash13(i + g + 17.0), hash13(i + g + 41.0)) - f;
				float d = dot(r, r);
				if (d < d1) {
					d1 = d;
					id = hash13(i + g + 91.0);
				}
			}
		}
	}
	return vec2(sqrt(d1), id);
}

// A hard edge, a pixel wide.
float hard(float edge, float x) {
	return clamp((x - edge) / max(fwidth(x), 1e-5) + 0.5, 0.0, 1.0);
}

vec3 toned(vec3 base, vec3 n) {
	float across = length(n.xy);
	float turned = smoothstep(turn_from, turn_full, across);
	float side = across > 0.0001 ? dot(n.xy / across, normalize(light_from)) : 0.0;
	float v = side - bias;
	vec3 c = mix(base, hi_col, clamp(v / (1.0 - bias), 0.0, 1.0) * turned * lift);
	return mix(c, lo_col, clamp(-v / (1.0 + bias), 0.0, 1.0) * turned * drop);
}

float seen(vec3 zrow, vec3 normal) {
	return smoothstep(hide_from - 0.02, hide_from + 0.02, dot(zrow, normal));
}

vec3 spectrum(float t) {
	int k = int(floor(fract(t) * 5.0));
	if (k == 0) return vec3(1.0, 0.45, 0.55);
	if (k == 1) return vec3(1.0, 0.82, 0.35);
	if (k == 2) return vec3(0.45, 0.92, 0.6);
	if (k == 3) return vec3(0.42, 0.72, 1.0);
	return vec3(0.75, 0.55, 1.0);
}

// The cards' four-point sparkle.
float sparkle(vec2 d, float size) {
	vec2 a = abs(d);
	float r = length(d);
	float taper = 0.11 * size * max(0.0, 1.0 - r / size);
	return max(hard(0.0, taper - min(a.x, a.y)) * hard(0.0, size - r), hard(0.0, 0.26 * size - r));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	mat3 to_view = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	vec3 zrow = vec3(to_view[0][2], to_view[1][2], to_view[2][2]);
	vec2 L = normalize(light_from);
	// The light, up and left and in front, in view space.
	vec3 Lv = normalize(vec3(L * 0.85, 0.55));
	// The face this pixel belongs to (the plane it lies nearest; a face turned away gives its
	// sliver to the next), and where the pixel lies in that face's own frame. A solid of more
	// surfaces than the shader holds draws only what needs no face.
	int f = 0;
	vec3 N = normalize(obj);
	vec2 p = vec2(0.0);
	float pr = 0.0;
	float sd = 4.0;
	float a0 = 0.0;
	float step_a = 1.5707963;
	float sector_a = 0.0;
	float half_side = 1.0;
	vec3 R = vec3(1.0, 0.0, 0.0);
	vec3 U = vec3(0.0, 1.0, 0.0);
	if (face_count > 0) {
		float s1 = -1e6;
		float s2 = -1e6;
		int f2 = 0;
		for (int i = 0; i < MAX_FACES; i++) {
			if (i >= face_count) {
				break;
			}
			float s = dot(obj, planes[i].xyz) - planes[i].w;
			if (s > s1) {
				s2 = s1; f2 = f;
				s1 = s; f = i;
			} else if (s > s2) {
				s2 = s; f2 = i;
			}
		}
		if (seen(zrow, planes[f].xyz) < 0.5) {
			f = f2;
		}
		N = planes[f].xyz;
		R = rights[f].xyz;
		U = ups[f].xyz;
		vec3 q = obj - centres[f].xyz;
		p = vec2(dot(q, R), dot(q, U)) / rights[f].w;
		sd = ups[f].w;
		a0 = centres[f].w;
		step_a = 6.2831853 / sd;
		// The regular polygon's distance (1 at an edge) and the edge the pixel lies toward.
		pr = -1e6;
		float sector = 0.0;
		for (int k = 0; k < 12; k++) {
			if (float(k) >= sd) {
				break;
			}
			float d = dot(p, vec2(cos(a0 + float(k) * step_a), sin(a0 + float(k) * step_a)));
			if (d > pr) {
				pr = d;
				sector = float(k);
			}
		}
		sector_a = a0 + sector * step_a;
		half_side = sign(cos(sector_a) * p.y - sin(sector_a) * p.x);
	}
	bool framed = face_count > 0;
	// Across the face: toward the light (g) and up the screen (h).
	vec3 Rv = to_view * R;
	vec3 Uv = to_view * U;
	vec2 g = vec2(dot(L, Rv.xy), dot(L, Uv.xy));
	g = length(g) > 0.001 ? normalize(g) : vec2(-0.7, 0.7);
	vec2 h = vec2(Rv.y, Uv.y);
	h = length(h) > 0.001 ? normalize(h) : vec2(0.0, 1.0);
	float facing = dot(zrow, N);
	vec3 c = base_col;
	bool tone_whole = true;

	if ((look == 1 || look == 2) && framed) {
		tone_whole = false;
		float table = 0.5;
		if (look == 1) {
			// A gem cut flat: a table under the numeral and a ring of facets round it, each one flat
			// tone by how its tipped plane faces the light, so they flip as the die turns.
			vec3 Ed = cos(sector_a) * R + sin(sector_a) * U;
			float lit = dot(to_view * normalize(N + 0.75 * Ed + 0.32 * half_side * cross(N, Ed)), Lv);
			vec3 facet = lit > 0.64 ? hi_col : (lit > 0.42 ? mix(base_col, hi_col, 0.5) : (lit > 0.18 ? base_col
				: (lit > -0.08 ? mix(base_col, lo_col, 0.4) : mix(base_col, lo_col, 0.65))));
			vec3 table_c = dot(to_view * N, Lv) > 0.45 ? base_col : mix(base_col, lo_col, 0.3);
			c = mix(table_c, facet, hard(table, pr));
		} else {
			// The diamond: the whole face cut into triangles from the middle, four to an edge, toned
			// alternately and by the light, round a small calm table for the numeral.
			float slices = sd * 4.0;
			float idx = floor((atan(p.y, p.x) - a0) / 6.2831853 * slices + 100.0 * slices);
			float mid_a = a0 + (idx + 0.5) * 6.2831853 / slices;
			float lit = dot(to_view * normalize(N + 0.6 * (cos(mid_a) * R + sin(mid_a) * U)), Lv) + (mod(idx, 2.0) < 0.5 ? 0.12 : -0.12);
			c = lit > 0.66 ? vec3(1.0) : (lit > 0.45 ? hi_col : (lit > 0.2 ? base_col : (lit > -0.05 ? mix(base_col, lo_col, 0.5) : lo_col)));
			c = mix(c, base_col, 1.0 - hard(0.0, pr - 0.3));
		}
		c = mix(c, vec3(1.0), sparkle(p - g * (sd < 3.5 ? 0.95 : 0.7), 0.26) * smoothstep(0.55, 0.7, facing));
	} else if (look == 3) {
		// Opal: color over the whole die, in zones of soft spectral color that darken toward their
		// rims and lift to pale cores, shifting as it turns, under a polished cabochon's glare.
		float turn = dot(to_view * N, vec3(0.7, 0.5, 0.0)) * 0.35;
		float z = (fbm(obj * vec3(0.85, 1.25, 0.85) + 2.0) * 2.1 + fbm(obj * 2.4 + 7.0) * 0.3 + turn) * 4.0;
		float mid = min(fract(z), 1.0 - fract(z));
		vec3 col = mix(spectrum(floor(z) / 5.0 + 0.001), vec3(0.66, 0.62, 0.82), 0.45);
		c = mix(col * 0.8, col, hard(0.1, mid));
		c = mix(c, mix(col, vec3(1.0), 0.3), hard(0.36, mid));
		if (framed) {
			float on = smoothstep(0.45, 0.6, facing);
			float r = length(p);
			float along = dot(normalize(p + 1e-4), g);
			float glare = max(hard(0.82, r) * (1.0 - hard(0.93, r)) * hard(0.55, along), hard(0.98, r) * (1.0 - hard(1.02, r)) * hard(0.75, along));
			c = mix(c, vec3(1.0), glare * on);
			c = mix(c, vec3(1.0), sparkle(p - (g * 0.62 + vec2(-g.y, g.x) * 0.5), 0.2) * on);
		}
	} else if ((look == 4 || look == 5) && framed) {
		// Glass and crystal: a pale tint, a lighter inset rim for the thickness, two glare bars
		// across the corner toward the light; crystal adds a spectrum band sliding as it turns.
		c = mix(base_col, hi_col, hard(0.8, pr) * (1.0 - hard(0.9, pr)) * 0.9);
		if (look == 5) {
			float b = fract(dot(obj, normalize(vec3(0.55, 1.0, 0.3))) * 1.15 + dot(to_view * N, vec3(0.5, 0.3, 0.0)) * 0.6);
			c = mix(c, mix(spectrum(b / 0.3), base_col, 0.25), hard(0.0, 0.3 - b) * (pr < 0.8 ? 1.0 : 0.0));
		}
		float w = dot(p, g);
		float bars = max(hard(0.44, w) * (1.0 - hard(0.64, w)), hard(0.72, w) * (1.0 - hard(0.81, w)));
		c = mix(c, vec3(1.0), bars * hard(0.0, 0.84 - pr) * smoothstep(0.35, 0.5, facing));
	} else if ((look == 6 || look == 7) && framed) {
		// Metal the comic way: hard bands of light and dark across each face.
		float w = dot(p, h) + 0.25 * dot(p, vec2(-h.y, h.x));
		float shift = (dot(to_view * N, Lv) - 0.55) * 0.9;
		c = mix(c, hi_col, hard(0.18 - shift, w) * (1.0 - hard(0.52 - shift, w)));
		c = mix(c, lo_col, 1.0 - hard(-0.42 - shift, w));
		if (look == 6) {
			// iron: a second thin band, an inset groove and a rivet in each corner
			c = mix(c, hi_col, hard(0.64 - shift, w) * (1.0 - hard(0.72 - shift, w)));
			c = mix(c, lo_col, hard(0.84, pr) * (1.0 - hard(0.89, pr)));
			float corner_r = 0.7 / cos(step_a * 0.5);
			for (int k = 0; k < 12; k++) {
				if (float(k) >= sd) {
					break;
				}
				float a = a0 + (float(k) + 0.5) * step_a;
				vec2 at = vec2(cos(a), sin(a)) * corner_r;
				c = mix(c, lo_col, hard(0.0, 0.1 - length(p - at)));
				c = mix(c, hi_col, hard(0.0, 0.045 - length(p - at - g * 0.035)));
			}
		} else {
			// copper: verdigris creeping in from the edges
			c = mix(c, acc_col, hard(0.64, fbm(obj * 3.0 + 5.0) + (pr - 0.6) * 0.35));
		}
	} else if (look == 8) {
		// Cloud: round puffs melted into one billowing surface through the whole die (a metaball
		// field), cel-shaded in three tones by that surface's own normal, with no outlines.
		vec3 P = obj + 7.0;
		vec3 ip = floor(P);
		vec3 grad = vec3(0.0);
		for (int z = -1; z <= 1; z++) {
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec3 cell = ip + vec3(float(x), float(y), float(z));
					vec3 d = P - (cell + vec3(hash13(cell), hash13(cell + 17.0), hash13(cell + 41.0)) * 0.6 + 0.2);
					float r = 1.05 + 0.35 * hash13(cell + 63.0);
					float q = 1.0 - dot(d, d) / (r * r);
					if (q > 0.0) {
						grad += -6.0 * q * q * d / (r * r);
					}
				}
			}
		}
		float lit = dot(normalize(to_view * normalize(-grad + N * 0.3)), Lv);
		c = lit > 0.3 ? hi_col : (lit < -0.25 ? lo_col : base_col);
	} else if (look == 9) {
		// Granite: flecks of black, cream and feldspar pink, fewer behind the numeral.
		vec2 v = cells(obj * 9.5);
		float calm = framed ? 1.0 - hard(0.0, 0.5 - pr) : 1.0;
		vec3 col = v.y < 0.3 ? acc2_col : (v.y < 0.42 ? hi_col : (v.y < 0.52 ? acc_col : base_col));
		c = mix(base_col, col, hard(0.0, 0.3 * mix(0.55, 1.0, calm) - v.x));
	} else if (look == 10) {
		// Blood: oxblood with darker pools and a hard white wet glint; it swells as it feeds.
		c = mix(base_col, acc2_col, 1.0 - hard(0.4, vnoise(obj * 2.0) * 0.8 + vnoise(obj * 5.0 + 9.0) * 0.2));
		if (framed && facing > 0.55) {
			vec2 at = g * (sd < 3.5 ? 1.0 : 0.74);
			vec2 t = vec2(-g.y, g.x);
			vec2 d = p - at;
			vec2 e = vec2(dot(d, t), dot(d, g) + 0.35 * dot(d, t) * dot(d, t));
			float wet = max(hard(0.0, 1.0 - length(e / vec2(0.3, 0.07))), hard(0.0, 0.055 - length(p - (at + t * 0.42 - g * 0.1))));
			c = mix(c, vec3(1.0, 0.94, 0.92), wet);
		}
		c = mix(c, acc_col, pulse * 0.6);
	}
	if (framed) {
		c = mix(c, tints[f].rgb, tints[f].a);
	}
	if (tone_whole) {
		c = toned(c, n);
	} else {
		// a gem's facets carry its light already: only the far side drops into shade
		float across = length(n.xy);
		float side = across > 0.0001 ? dot(n.xy / across, L) : 0.0;
		c = mix(c, lo_col, clamp(-(side - bias) / (1.0 + bias), 0.0, 1.0) * smoothstep(turn_from, turn_full, across) * drop * 0.6);
	}
	ALBEDO = to_linear(clamp(c, 0.0, 1.0));
}
"""

## Each material's look: `look` (above), its colors (sRGB: `base` the body, `hi` its lit tone, `lo`
## its shade, `acc` and `acc2` what its look draws besides), the `ink` its numerals are written in
## and, for the busiest faces, an ink `ring` round white numerals (the interface's title lettering).
## `bleeds`: blood runs from it when it is thrown again and into it on a kill (blood_fx.gd).
const MATERIALS := {
	"ruby": {"look": 1, "base": "c81f3c", "hi": "ff7a90", "lo": "520613", "ink": "fff4f0"},
	"sapphire": {"look": 1, "base": "2a5fe0", "hi": "7fb0ff", "lo": "0c1f63", "ink": "f4f7fb"},
	"emerald": {"look": 1, "base": "16a056", "hi": "6fe8a6", "lo": "05452a", "ink": "f4f7fb"},
	"amethyst": {"look": 1, "base": "8044d0", "hi": "c39bff", "lo": "2f1063", "ink": "f4f7fb"},
	"citrine": {"look": 1, "base": "b8780f", "hi": "eeb646", "lo": "4e2a03", "ink": "fff8ec"},
	"diamond": {"look": 2, "base": "b9d2ef", "hi": "e6f1ff", "lo": "6d8bb6", "ink": "f4f7fb", "ring": 20},
	"opal": {"look": 3, "base": "ece9f4", "hi": "ffffff", "lo": "6f6a9a", "ink": "f4f7fb", "ring": 20},
	"glass": {"look": 4, "base": "a6e2ec", "hi": "e9fbff", "lo": "4f8e9e", "ink": "0a0d18"},
	"crystal": {"look": 5, "base": "e2d8ff", "hi": "f8f4ff", "lo": "7a68b5", "ink": "0a0d18"},
	"iron": {"look": 6, "base": "9aa7b8", "hi": "dfe7f1", "lo": "3c4656", "ink": "0a0d18"},
	"copper": {"look": 7, "base": "c8693a", "hi": "f4a878", "lo": "6b2c12", "acc": "4fbfa0", "ink": "fff4ec"},
	"cloud": {"look": 8, "base": "d3ddef", "hi": "ffffff", "lo": "a3b2d6", "ink": "0a0d18"},
	"granite": {"look": 9, "base": "6b665f", "hi": "e8dfcc", "lo": "302c29", "acc": "c4907a", "acc2": "1c1a19", "ink": "f4efe4"},
	"blood": {"look": 10, "base": "961a2a", "hi": "c8505a", "lo": "3a0409", "acc": "c23642", "acc2": "5c0a14", "ink": "fff1ee", "bleeds": true},
}

## How many faces the faces and materials shaders find per pixel (their own MAX_FACES): every die,
## the d100 included, since December 9, 2026.
const MAX_FACES: int = 100

const Geometry = preload("res://view/dice/dice_geometry.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")

## The rounded solids (the owner's picks, December 7, 2026, over five rounds on the review page
## 3VWHQYqUjp239WDuuHzw6B, its db `shapes1`..`shapes5`): every solid is rounded like the Poster d6,
## each face plane left where it is, so numerals and rolls land as before. The d6 keeps its 0.17.
## ROUND_SHARE is how far the others go, as a share of the solid's middle-to-face distance: the d4
## and d8 as far as the d6 (0.17 of its 0.577); the d10, d12 and d16 about half as far and the d20
## less again, so their faces keep room for larger numerals. Since December 9, 2026 the rest of the
## ladder too: the d3 as far as the d6 (a share of its sides' distance; its tips stand farther out),
## the d24 and up as the d20, and the coin's rim rounded into its faces (COIN_ROUND, in its own units:
## the sharp coin's bevels reached as far).
const ROUND_RADIUS: float = 0.17
const ROUND_BANDS: int = 8
const ROUND_SHARE := {"D3": 0.2944, "D4": 0.2944, "D8": 0.2944, "D10": 0.15, "D12": 0.15, "D16": 0.15, "D20": 0.12,
	"D24": 0.12, "D30": 0.12, "D40": 0.12, "D50": 0.12, "D60": 0.12, "D100": 0.12}
const COIN_ROUND: float = 0.08
## The many-faced dice turn little from one face to the next: a rounded edge of theirs needs fewer
## bands to look round, and a d100 has three hundred of them.
const ROUND_BANDS_MANY: int = 4

static func round_radius(shape: String) -> float:
	## How far `shape` is rounded, in its own units; 0 for a solid kept sharp.
	if shape == "D6":
		return ROUND_RADIUS
	if shape == "D2":
		return COIN_ROUND
	if not ROUND_SHARE.has(shape):
		return 0.0
	return _reach(shape) * float(ROUND_SHARE[shape])

static func round_bands(shape: String) -> int:
	## How many bands each rounded edge of `shape` is drawn in.
	return ROUND_BANDS_MANY if int(DeepDice.SHAPES.get(shape, 0)) > 20 else ROUND_BANDS

static func _reach(shape: String) -> float:
	## From the solid's middle to its numbered faces' planes (every face of a solid that touches one
	## sphere is that far; the d3's tips are farther, its sides the nearest).
	var frames: Array = Geometry.solid(shape).frames
	var reach: float = INF
	for frame in frames:
		reach = minf(reach, Vector3(frame.centre).dot(Vector3(frame.normal)))
	return reach

static func solid_mesh(shape: String, colors: PackedColorArray) -> ArrayMesh:
	## The solid a die is drawn on: rounded where it can be, otherwise sharp, wearing `colors`.
	var radius: float = round_radius(shape)
	return Geometry.rounded(shape, radius, round_bands(shape)) if radius > 0.0 else Geometry.mesh(shape, colors)

static func shader_planes(shape: String) -> Array:
	## The planes a flat die's faces are found from per pixel: every surface of the solid (the d3's
	## tips too: a point must find its nearest among all of them), but only the coin's two faces,
	## so its rounded rim splits between them as a rounded edge does on every other die.
	var built: Dictionary = Geometry.solid(shape)
	return built.frames if shape == "D2" else built.surface_frames

static func rest_fill(shape: String, sharp_extent: float) -> float:
	## How much closer than its sharp outline (`sharp_extent`, DiceView.rest_extent) a die is framed:
	## rounding pulls a solid's corners in, so a rounded die is framed to stand as large as its sharp
	## solid did, and the nearly round d10 and up 3% larger. The d6 keeps the framing it was approved in;
	## the coin is as wide rounded as sharp. The d3, whose faces do not touch one sphere, is framed by
	## its farthest corner (its tips, which stand at the top and the foot at rest).
	if shape in ["D6", "D2"] or not ROUND_SHARE.has(shape):
		return 1.0
	var radius: float = round_radius(shape)
	var wider: float = 1.03 if int(DeepDice.SHAPES.get(shape, 0)) >= 10 else 1.0
	if not Geometry.tangential(shape):
		var sharp: float = 0.0
		for point in Geometry.solid(shape).vertices:
			sharp = maxf(sharp, point.length())
		var drawn: float = 0.0
		for point in Geometry.inset(shape, radius).vertices:
			drawn = maxf(drawn, point.length())
		return sharp / (drawn + radius) * wider
	var reach: float = _reach(shape)
	var rounded_extent: float = sharp_extent * (reach - radius) / reach + 2.0 * radius
	return sharp_extent / rounded_extent * wider

## Numerals (the owner's picks, December 7, 2026): every face is written (DiceView fades each by its
## face's angle), cut larger than its face alone would give it (NUMERAL_SCALE; the phone, where
## dice are smallest, a touch more where a die needs it), and every numeral on a die is one height: a
## die whose faces run to two digits cuts its single digits as tall as its double ones, so a 9 never
## towers over a 19. At these sizes a d12's and a d20's rolled numeral clear the text floor on the
## desk and the phone.
## December 9, 2026, the rest of the ladder: the coin and the d3 as the d4; the d16 and the d24 and
## up larger again, as their faces allow; a d100 cuts its numerals two digits tall, and its 100 is
## narrowed across to stand in the same room (NUMERAL_DIGITS). A die whose rolled numeral still falls
## under the text floor where it is drawn (the d40 and up in the dock) keeps the number written over
## it as well (DiceView's readout).
const NUMERAL_SCALE := {"D2": 1.0, "D3": 1.2, "D4": 1.2, "D8": 1.32, "D10": 1.3, "D12": 1.3, "D16": 1.6, "D20": 1.82,
	"D24": 1.7, "D30": 1.75, "D40": 1.8, "D50": 1.8, "D60": 1.8, "D100": 1.8}
const NUMERAL_SCALE_PHONE := {"D16": 2.05, "D20": 1.95, "D24": 1.85, "D30": 2.15}
## On the phone the d16's and the d30's numerals are cut taller still, to clear the text floor where
## the dock draws them smallest, and their two digits narrowed across so they stay clear of their
## neighbours' (the d16's kites stand side by side round its middle, the d30's rhombi close).
const NUMERAL_NARROW_PHONE := {"D16": 0.78, "D30": 0.8}
## The most digits a numeral is cut tall enough for: past it, it is narrowed instead.
const NUMERAL_DIGITS: int = 2

static func _span(digits: int) -> float:
	## How wide a numeral of `digits` digits sets, in its font's size.
	return 0.58 * float(digits) + 0.42

static func numeral_digits(text: String, faces: int) -> int:
	## How many digits a face's numeral is cut tall enough for: as many as the die's numbers run to
	## (its face count's), at most NUMERAL_DIGITS, or this one's where it runs past the die's own (a
	## Tally d6 at 12, an etched face's mark), which is cut smaller to fit.
	var own: int = str(maxi(1, faces)).length()
	var length: int = maxi(1, text.length())
	return length if length > own else mini(own, NUMERAL_DIGITS)

static func numeral_size(frame: Dictionary, text: String, shape: String, faces: int, phone: bool = false) -> float:
	## A face's numeral's pixel size (a Label3D at font size 96): fitted to the face for
	## `numeral_digits` characters.
	var span: float = _span(numeral_digits(text, faces))
	var scale: float = float(NUMERAL_SCALE.get(shape, 1.0))
	if phone:
		scale = float(NUMERAL_SCALE_PHONE.get(shape, scale))
	return float(frame.inradius) * 1.5 / (96.0 * span) * scale

static func numeral_squeeze(text: String, shape: String, faces: int, phone: bool = false) -> float:
	## How narrow a numeral is drawn across: 1, or for one longer than it is cut tall for (a d100's
	## 100) as narrow as it takes to stand in the room of the digits it is cut for; on the phone a
	## d16's and a d30's two digits narrower again (NUMERAL_NARROW_PHONE).
	var length: int = maxi(1, text.length())
	var fit: int = numeral_digits(text, faces)
	var squeeze: float = 1.0 if length <= fit else _span(fit) / _span(length)
	if phone and length >= 2:
		squeeze *= float(NUMERAL_NARROW_PHONE.get(shape, 1.0))
	return squeeze

static func numeral_place(frame: Dictionary, text: String, shape: String, faces: int, phone: bool = false) -> Transform3D:
	## Where a face's numeral stands: square on its face, in its middle, narrowed where it must be.
	return Transform3D(Basis(Vector3(frame.right) * numeral_squeeze(text, shape, faces, phone), frame.up, frame.normal), face_middle(frame))

static func face_middle(frame: Dictionary) -> Vector3:
	## Where a face's numeral or mark sits: where the face touches the sphere inside the solid, the
	## middle of the face seen square on (a d10's kite averages its corners high on the face), a hair
	## proud of it.
	var normal: Vector3 = frame.normal
	return normal * (Vector3(frame.centre).dot(normal) + 0.006)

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
	var mesh: ArrayMesh = solid_mesh(shape, colors)
	var body := MeshInstance3D.new()
	body.mesh = mesh
	var material: String = str(die.get("material", ""))
	var made_of: Dictionary = MATERIALS.get(material, {})
	if made_of.is_empty():
		body.material_override = faces_material(shape, colors, groups_of(faces, built.faces.size(), frames.size(), false), shader_planes(shape))
	else:
		body.material_override = material_faces(shape, material, etched_tints(faces, frames.size()))
	node.add_child(body)
	var shell := MeshInstance3D.new()
	shell.mesh = mesh
	var edge := edge_material()
	edge.set_shader_parameter("width", edge_share)
	shell.material_override = edge
	node.add_child(shell)
	var numeral: Color = NUMERAL_INK if Color(palette.body).get_luminance() > 0.45 else Color("f4f7fb")
	if not made_of.is_empty():
		numeral = Color(str(made_of.ink))
	for index in range(frames.size()):
		var frame: Dictionary = frames[index]
		var face: Variant = faces[index] if index < faces.size() else index + 1
		var label := Label3D.new()
		label.text = DiceIcons.face_text(int(face.get("value", index + 1)) if face is Dictionary else int(face), str(face.get("kind", "plain")) if face is Dictionary else "plain")
		label.font = DeepUi.bold_font()
		label.font_size = 96
		label.modulate = numeral
		ring_numeral(label, made_of)
		label.double_sided = false
		label.shaded = false
		label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		label.pixel_size = numeral_size(frame, label.text, shape, frames.size())
		label.transform = numeral_place(frame, label.text, shape, frames.size())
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
	## Two vec4s a face (FACES_SHADER): its plane, and its color with its kind.
	var packed_planes := PackedVector4Array()
	var tints := PackedVector4Array()
	for i in MAX_FACES:
		if i < count:
			var normal: Vector3 = Vector3(planes[i].normal)
			packed_planes.append(Vector4(normal.x, normal.y, normal.z, Vector3(planes[i].centre).dot(normal)))
			var tone: Color = colors[i % colors.size()]
			tints.append(Vector4(tone.r, tone.g, tone.b, groups[i] if i < groups.size() else 99.0))
		else:
			packed_planes.append(Vector4(0.0, 1.0, 0.0, 1e6))
			tints.append(Vector4(0.0, 0.0, 0.0, -1.0))
	material.set_shader_parameter("face_count", count)
	material.set_shader_parameter("planes", packed_planes)
	material.set_shader_parameter("tints", tints)
	material.set_shader_parameter("light_from", LIGHT_FROM)
	_faces[key] = material
	return material

static func etched_tints(faces: Array, playable: int) -> PackedColorArray:
	## The tint each face of a die made of a material keeps over it: an etching's (DiceIcons), clear
	## on a plain face.
	var out := PackedColorArray()
	for index in playable:
		var kind: String = str(faces[index].get("kind", "plain")) if index < faces.size() and faces[index] is Dictionary else "plain"
		out.append(DiceIcons.face_kind_tint(kind) if kind != "plain" else Color(0, 0, 0, 0))
	return out

static func ring_numeral(label: Label3D, look: Dictionary) -> void:
	## White numerals ringed in ink, on the busiest faces (the diamond, the opal): the interface's
	## title lettering. Drawn after the face, the numeral over its ring.
	var ring: int = int(look.get("ring", 0))
	if ring <= 0:
		return
	label.outline_size = ring
	label.outline_modulate = NUMERAL_INK
	label.outline_render_priority = 1
	label.render_priority = 2

static var _materials: Dictionary = {}

static func material_faces(shape: String, material: String, tints: PackedColorArray) -> ShaderMaterial:
	## The faces of a die made of `material` (MATERIALS): one material for each shape, material and
	## set of etched faces' tints, shared by every die that matches. `tints` has a color for each
	## face whose own color is not the material's (an etching, a raised face) and a clear color for
	## each that is plain.
	var key: String = "%s|%s|%s" % [shape, material, ",".join(Array(tints).map(func(c: Color) -> String: return c.to_html(true)))]
	if _materials.has(key):
		return _materials[key]
	var look: Dictionary = MATERIALS.get(material, {})
	var built: Dictionary = Geometry.solid(shape)
	var planes: Array = shader_planes(shape)
	var count: int = planes.size() if planes.size() <= MAX_FACES else 0
	## Five vec4s a face (MATERIAL_SHADER): its plane, right and inradius, up and sides, middle and
	## first edge's angle, tint and its amount.
	var packed_planes := PackedVector4Array()
	var rights := PackedVector4Array()
	var ups := PackedVector4Array()
	var centres := PackedVector4Array()
	var face_tints := PackedVector4Array()
	for i in MAX_FACES:
		if i < count:
			var frame: Dictionary = planes[i]
			var normal: Vector3 = frame.normal
			var right: Vector3 = frame.right
			var up: Vector3 = frame.up
			var centre: Vector3 = frame.centre
			var face: PackedInt32Array = built.faces[i]
			packed_planes.append(Vector4(normal.x, normal.y, normal.z, centre.dot(normal)))
			rights.append(Vector4(right.x, right.y, right.z, float(frame.inradius)))
			## A face of more sides than the shader walks (the coin's disc) is drawn as a twelve-gon.
			ups.append(Vector4(up.x, up.y, up.z, float(mini(face.size(), 12))))
			## Where the face's first edge lies from its middle, so its outline can be drawn in.
			var mid: Vector3 = (built.vertices[face[0]] + built.vertices[face[1]]) * 0.5 - centre
			centres.append(Vector4(centre.x, centre.y, centre.z, atan2(mid.dot(up), mid.dot(right))))
			var tint: Color = tints[i] if i < tints.size() else Color(0, 0, 0, 0)
			face_tints.append(Vector4(tint.r, tint.g, tint.b, 0.45 * tint.a))
		else:
			packed_planes.append(Vector4(0.0, 1.0, 0.0, 1e6))
			rights.append(Vector4(1.0, 0.0, 0.0, 1.0))
			ups.append(Vector4(0.0, 0.0, -1.0, 4.0))
			centres.append(Vector4(0.0, 0.0, 0.0, 0.0))
			face_tints.append(Vector4(0.0, 0.0, 0.0, 0.0))
	var made := ShaderMaterial.new()
	made.shader = _shader("material", MATERIAL_SHADER)
	for uniform in [["face_count", count], ["planes", packed_planes], ["rights", rights], ["ups", ups],
			["centres", centres], ["tints", face_tints], ["look", int(look.get("look", 1))], ["light_from", LIGHT_FROM]]:
		made.set_shader_parameter(str(uniform[0]), uniform[1])
	## Colors go in as plain numbers: the shader works in sRGB and turns its result linear itself
	## (a Color given to a vec3 arrives already linear).
	for name in ["base", "hi", "lo", "acc", "acc2"]:
		var tone := Color(str(look.get(name, "000000")))
		made.set_shader_parameter(name + "_col", Vector3(tone.r, tone.g, tone.b))
	_materials[key] = made
	return made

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
