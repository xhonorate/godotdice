extends MeshInstance3D
## One swappable stylization pass over the finished 3D frame: a fullscreen quad drawn last
## inside the stage's viewport, with depth and view normals in hand, so a look can draw ink
## on silhouettes, band the light, grade the palette or throw the far wall out of focus.
##
## This sits under `screen_fx.gd`, which is the gameplay feedback layer (vignette, hurt,
## flashes) and stays on whatever look is picked.
##
## The house style is `ink_crease`: every fold of the low-poly rock drawn in its own color,
## which is what makes flat shading read as a choice. The settings menu turns it off for the
## frames a second it costs. The rest are kept for the sake of being able to look at them
## again - `tools/look_gallery.gd` shoots the same room in every one of them side by side,
## and F9 walks them in a running game.

const ScreenFx = preload("res://view/battle/screen_fx.gd")

## The shared preamble: samplers, the knobs every look answers to, and the helpers.
## `amount` is how far the look is taken (0 is the raw frame); `scale` means whatever the
## look needs a size for - line width, band count, hatch spacing, focus distance.
const HEAD := """shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform float amount = 1.0;
uniform float scale = 1.0;
uniform vec4 ink : source_color = vec4(0.03, 0.03, 0.05, 1.0);
uniform vec4 paper : source_color = vec4(0.95, 0.93, 0.88, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.70, 0.35, 1.0);
uniform float clock = 0.0;

void vertex() {
	// The quad is thrown over the whole frame whatever it was built as and wherever it sits.
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

float depth_at(vec2 at, mat4 inv_proj) {
	// Metres in front of the eye. Nothing written means nothing there: read it as very far.
	float raw = texture(depth_tex, at).x;
	if (raw <= 0.0) { return 4096.0; }
	vec4 view = inv_proj * vec4(at * 2.0 - 1.0, raw, 1.0);
	return -view.z / max(view.w, 0.0001);
}

vec3 normal_at(vec2 at) {
	return normalize(texture(normal_tex, at).xyz * 2.0 - 1.0);
}

float bayer(vec2 p) {
	// 4x4 ordered dither: the cheapest way to break a band without looking like noise.
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[i] / 16.0;
}

float hatch(vec2 p, float angle, float spacing) {
	// 0 on the line, 1 halfway between two of them.
	vec2 dir = vec2(cos(angle), sin(angle));
	return abs(fract(dot(p, dir) / spacing) - 0.5) * 2.0;
}

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract(vec2((q.x + q.y) * q.z, (q.x + q.z) * q.y));
}
"""

# --- the looks -----------------------------------------------------------------------------
##
## Each body is a whole `fragment()`. They all end by writing ALBEDO and ALPHA; the ALPHA is
## what puts the quad in the transparent pass, which is where the normal buffer can be read
## and where drawing last is a promise rather than a hope.

## The ink family's own knobs, appended to the preamble only for those looks. `scale` is the
## line width in pixels; everything else is a preset in LOOKS below.
const INK_KNOBS := """
uniform float depth_gain = 5.0;
uniform float normal_gain = 1.6;
uniform float edge_lo = 0.22;
uniform float edge_hi = 0.60;
uniform int tint_mode = 1;
uniform float darken = 0.35;
uniform float accent_mix = 0.0;
uniform float fade_at = 0.0;
"""

const INK := """
void fragment() {
	vec2 px = scale / VIEWPORT_SIZE;
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	float d0 = depth_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec2 taps[4] = vec2[4](vec2(-px.x, 0.0), vec2(px.x, 0.0), vec2(0.0, -px.y), vec2(0.0, px.y));
	// Which of the neighbours is nearest the eye is which solid owns this edge: at a
	// silhouette the pixel straddles two of them, and the line belongs to the one in front.
	float d[4];
	float owner_d = d0;
	vec2 owner_uv = SCREEN_UV;
	for (int i = 0; i < 4; i++) {
		vec2 at = SCREEN_UV + taps[i];
		d[i] = depth_at(at, INV_PROJECTION_MATRIX);
		if (d[i] < owner_d) { owner_d = d[i]; owner_uv = at; }
	}
	// Relative to how far off the surface is, or a wall 30 m back is one long smear.
	float edge_d = (abs(d[0] + d[1] - 2.0 * d0) + abs(d[2] + d[3] - 2.0 * d0)) / max(d0, 0.6);
	vec3 n0 = normal_at(SCREEN_UV);
	float edge_n = (1.0 - dot(n0, normal_at(SCREEN_UV + taps[1])))
		+ (1.0 - dot(n0, normal_at(SCREEN_UV + taps[3])))
		+ (1.0 - dot(n0, normal_at(SCREEN_UV + taps[0] + taps[2])));
	float e = clamp(edge_d * depth_gain + edge_n * normal_gain, 0.0, 1.0);
	e = smoothstep(edge_lo, edge_hi, e);
	if (fade_at > 0.0) {
		// Draw what is close and leave the far end of the room to the fog.
		e *= clamp(1.0 - (min(d0, owner_d) - fade_at) / fade_at, 0.0, 1.0);
	}
	// What the line is drawn in. Only the lit color of the solid is on hand, never its
	// albedo, so a surface standing in shadow lends a nearly black line and a hot one a
	// bright line - which is mostly what you want anyway.
	vec3 owner = texture(screen_tex, owner_uv).rgb;
	vec3 line = ink.rgb * (0.25 + 0.75 * lum(col));
	if (tint_mode == 0) { line = ink.rgb; }
	else if (tint_mode == 2) { line = owner * darken; }
	else if (tint_mode == 3) { line = max(mix(vec3(lum(owner)), owner, 1.8), vec3(0.0)) * darken; }
	else if (tint_mode == 4) { line = owner + (vec3(1.0) - owner) * darken; }
	if (accent_mix > 0.0) {
		// The hue of the room's accent at the darkness the line already had: color the ink
		// without lighting it, which in a cave this dark is the whole difference.
		float keep = lum(line);
		line = mix(line, accent.rgb / max(lum(accent.rgb), 0.001) * keep, accent_mix);
	}
	ALBEDO = mix(col, line, e * amount);
	ALPHA = 1.0;
}
"""

const POSTERIZE := """
void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	float steps = max(2.0, floor(scale));
	float d = (bayer(FRAGCOORD.xy) - 0.5) / steps;
	vec3 banded = floor((col + d) * steps + 0.5) / steps;
	ALBEDO = mix(col, banded, amount);
	ALPHA = 1.0;
}
"""

const DUOTONE := """
void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	float l = clamp(lum(col) * scale, 0.0, 1.0);
	// Shadow -> the room's own accent -> lamp light: three stops, everything between mixed.
	vec3 ramp = l < 0.5 ? mix(ink.rgb, accent.rgb, l * 2.0) : mix(accent.rgb, paper.rgb, (l - 0.5) * 2.0);
	// A quarter of the frame's own color kept back, or every gem in the room turns the
	// same shade as the wall behind it.
	ramp = mix(ramp, ramp * 0.55 + col * 0.65, 0.25);
	ALBEDO = mix(col, ramp, amount);
	ALPHA = 1.0;
}
"""

const HATCH := """
void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	float l = lum(col);
	vec2 p = FRAGCOORD.xy;
	float spacing = max(2.0, scale);
	// Four passes of the burin, each laid in only where the light has fallen far enough.
	float h = 1.0;
	if (l < 0.62) { h = min(h, hatch(p, 0.79, spacing)); }
	if (l < 0.38) { h = min(h, hatch(p, -0.79, spacing)); }
	if (l < 0.20) { h = min(h, hatch(p + 3.0, 0.0, spacing)); }
	if (l < 0.09) { h = min(h, hatch(p + 7.0, 1.5708, spacing)); }
	float k = smoothstep(0.0, 0.30, h);
	vec3 drawn = mix(ink.rgb, mix(paper.rgb * 0.75, col, 0.6), k);
	ALBEDO = mix(col, drawn, amount);
	ALPHA = 1.0;
}
"""

const DIORAMA := """
void fragment() {
	// Depth of field off the real depth buffer: the chamber reads as a model on a table.
	float d = depth_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float blur = clamp(abs(d - scale) / (scale * 0.9), 0.0, 1.0);
	blur = pow(blur, 1.4);
	vec3 sharp = texture(screen_tex, SCREEN_UV).rgb;
	vec3 col = mix(sharp, textureLod(screen_tex, SCREEN_UV, blur * 4.0).rgb, amount);
	// Toys are saturated. A little more punch sells the size.
	float l = lum(col);
	ALBEDO = clamp(mix(vec3(l), col, 1.0 + 0.3 * amount), vec3(0.0), vec3(8.0));
	ALPHA = 1.0;
}
"""

const KUWAHARA := """
void fragment() {
	// Painterly: each pixel takes the flattest of the four squares around it, so shading
	// collapses into brush-shaped patches and still keeps its edges.
	vec2 px = scale / VIEWPORT_SIZE;
	vec3 raw = texture(screen_tex, SCREEN_UV).rgb;
	vec3 best = raw;
	float least = 1e9;
	for (int q = 0; q < 4; q++) {
		vec2 side = vec2(q == 0 || q == 3 ? 1.0 : -1.0, q < 2 ? 1.0 : -1.0);
		vec3 sum = vec3(0.0);
		vec3 sum2 = vec3(0.0);
		for (int y = 0; y <= 3; y++) {
			for (int x = 0; x <= 3; x++) {
				vec3 s = texture(screen_tex, SCREEN_UV + side * vec2(float(x), float(y)) * px).rgb;
				sum += s;
				sum2 += s * s;
			}
		}
		vec3 mean = sum / 16.0;
		vec3 spread = abs(sum2 / 16.0 - mean * mean);
		float v = spread.r + spread.g + spread.b;
		if (v < least) { least = v; best = mean; }
	}
	ALBEDO = mix(raw, best, amount);
	ALPHA = 1.0;
}
"""

const FACETS := """
void fragment() {
	// The whole frame seen through a cut stone: screen-space cells, each refracting a
	// little off its own centre, with light caught along the seams between them.
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	float cells = max(4.0, scale);
	vec2 grid = SCREEN_UV * aspect * cells;
	vec2 cell = floor(grid);
	vec2 within = fract(grid);
	vec2 nearest = vec2(0.0);
	float best = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 over = vec2(float(x), float(y));
			vec2 point = over + hash2(cell + over);
			float d = length(point - within);
			if (d < best) { second = best; best = d; nearest = point + cell; }
			else if (d < second) { second = d; }
		}
	}
	// Toward the facet's own centre: a flat pane bends the room behind it one way all over.
	vec2 bend = (nearest - grid) / (aspect * cells);
	vec3 col = texture(screen_tex, SCREEN_UV + bend * amount * 0.55).rgb;
	float seam = smoothstep(0.0, 0.06, second - best);
	col = mix(col + accent.rgb * 0.35, col, seam);
	col *= 0.92 + 0.16 * hash2(nearest).x;
	ALBEDO = mix(texture(screen_tex, SCREEN_UV).rgb, col, amount);
	ALPHA = 1.0;
}
"""

const PIXEL := """
void fragment() {
	vec2 grid = VIEWPORT_SIZE / max(2.0, scale);
	vec2 snapped = (floor(SCREEN_UV * grid) + 0.5) / grid;
	vec3 col = texture(screen_tex, snapped).rgb;
	float steps = 10.0;
	float d = (bayer(floor(SCREEN_UV * grid)) - 0.5) / steps;
	col = floor((col + d) * steps + 0.5) / steps;
	ALBEDO = mix(texture(screen_tex, SCREEN_UV).rgb, col, amount);
	ALPHA = 1.0;
}
"""

## The poster look's knobs (November 27, 2026, the owner's pick). Widths are in viewport pixels
## at a scale of 1.0, which `MineStage._fit_look` sets to the canvas's pixels per unit: the
## numbers here give 2.2 px of silhouette and 5.1 px of dot pitch on the 1440x810 window.
## The dots toned down (the owner, December 9, 2026: "the duotone dots could be toned down a bit"):
## finer (6 px to 5.1), never closing up into a solid (`dot_grow`), and printed more in the
## shadow's own darker tone than in ink (`dot_dark` 0.3 to 0.45, `dot_ink` 0.9 to 0.65), so the
## print still reads and no longer spots the room black.
const POSTER_KNOBS := """
uniform float sat = 1.0;
uniform float sil_px = 2.444;
uniform float sil_lo = 0.05;
uniform float sil_hi = 0.12;
uniform float sil_hue = 0.25;
uniform float sil_darken = 0.15;
uniform float fold_px = 1.111;
uniform float fold_lo = 0.16;
uniform float fold_hi = 0.32;
uniform float fold_amount = 0.9;
uniform float fold_mul = 0.3;
uniform float fold_sat = 1.8;
uniform float fold_ink = 0.35;
uniform vec2 fold_bright = vec2(0.2, 0.6);
uniform float line_far = 18.0;
uniform float line_floor = 0.5;
uniform float dot_pitch = 5.667;
uniform float dot_angle = 45.0;
uniform float dot_from = 0.05;
uniform float dot_full = 0.004;
uniform float dot_dark = 0.45;
uniform float dot_ink = 0.65;
uniform float dot_grow = 0.85;
"""

## The poster look, in three parts so a renderer without the normal buffer (Mobile, the phone;
## Compatibility, the web) gets the same pass without the fold lines: halftone dots in the dark,
## a heavy silhouette, and the main folds of the rock. The room's light is already in flat
## bands (Lowpoly.cel); this pass draws the print over it.
const POSTER_TOP := """
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	vec3 col = texture(screen_tex, uv).rgb;
	float d0 = depth_at(uv, INV_PROJECTION_MATRIX);
	vec3 base = max(mix(vec3(lum(col)), col, sat), vec3(0.0));
	// Halftone: round dots on a 45 degree grid carry the shadow, growing with the dark (the log of
	// the luminance between dot_from and dot_full) to `dot_grow` of the way to closing up. Lit bands
	// carry none.
	float pitch = dot_pitch * scale;
	if (pitch > 0.0) {
		float l = lum(base);
		float a = radians(dot_angle);
		vec2 p = FRAGCOORD.xy;
		vec2 q = vec2(cos(a) * p.x + sin(a) * p.y, -sin(a) * p.x + cos(a) * p.y) / pitch;
		float dist = length(fract(q) - 0.5) * pitch;
		float s = clamp(log2(dot_from / max(l, 0.00001)) / log2(dot_from / dot_full), 0.0, 1.0);
		float m = clamp(pitch * 0.7071 * dot_grow * sqrt(s) - dist + 0.5, 0.0, 1.0);
		base = mix(base, mix(base * dot_dark, ink.rgb, dot_ink * s), m);
	}
	// Silhouettes from the Laplacian of 1/depth, which is linear across any plane in screen
	// space, so a floor seen edge-on never inks itself. Outer half only: the line sits on the
	// background side, and a thin part (a magpie's wing) keeps its own color.
	float near_d = d0;
	vec2 owner_uv = uv;
	vec2 r = sil_px * scale * texel;
	vec2 dirs[4] = vec2[4](vec2(r.x, 0.0), vec2(0.0, r.y), vec2(r.x, r.y) * 0.7071, vec2(r.x, -r.y) * 0.7071);
	float w0 = 1.0 / d0;
	float e = 0.0;
	for (int k = 0; k < 4; k++) {
		float da = depth_at(uv + dirs[k], INV_PROJECTION_MATRIX);
		float db = depth_at(uv - dirs[k], INV_PROJECTION_MATRIX);
		if (da < near_d) { near_d = da; owner_uv = uv + dirs[k]; }
		if (db < near_d) { near_d = db; owner_uv = uv - dirs[k]; }
		float wa = 1.0 / da;
		float wb = 1.0 / db;
		e = max(e, (wa + wb - 2.0 * w0) / max(max(wa, wb), w0));
	}
	float sil = smoothstep(sil_lo, sil_hi, e);
	float fold = 0.0;
"""

const POSTER_FOLD := """
	// The main folds (about 30 degrees and up), drawn as 0.3 of the surface's own color at 1.8x
	// saturation: dark on rock, still bright and in hue on a glow.
	vec2 f = fold_px * scale * texel;
	vec3 n0 = normal_at(uv);
	float fn = max(max(1.0 - dot(n0, normal_at(uv + vec2(f.x, 0.0))), 1.0 - dot(n0, normal_at(uv + vec2(0.0, f.y)))),
		max(1.0 - dot(n0, normal_at(uv - vec2(f.x, 0.0))), 1.0 - dot(n0, normal_at(uv - vec2(0.0, f.y)))));
	fold = smoothstep(fold_lo, fold_hi, fn);
"""

const POSTER_END := """
	// Lines thin to half weight past line_far metres.
	float fade = mix(line_floor, 1.0, clamp(1.0 - (near_d - line_far) / (line_far * 1.5), 0.0, 1.0));
	float bright = smoothstep(fold_bright.x, fold_bright.y, lum(col));
	vec3 fold_col = mix(max(mix(vec3(lum(base)), base, fold_sat), vec3(0.0)) * fold_mul, ink.rgb, fold_ink * (1.0 - bright));
	base = mix(base, fold_col, fold * fold_amount * fade);
	vec3 owner = texture(screen_tex, owner_uv).rgb;
	vec3 sil_col = mix(ink.rgb, max(mix(vec3(lum(owner)), owner, 1.6), vec3(0.0)) * sil_darken, sil_hue);
	base = mix(base, sil_col, sil * fade);
	ALBEDO = mix(col, base, amount);
	ALPHA = 1.0;
}
"""

const POSTER := POSTER_TOP + POSTER_FOLD + POSTER_END
const POSTER_LITE := POSTER_TOP + POSTER_END

## The Rift's darkness (owner, November 27, 2026: "For the rift, I like V1's background, but V2's
## outlining effect"; the study is build/look_study_nov26/RIFT.md, D1 and D2). The poster pass with
## three things added, worn only in a room whose biome has a `void` table (`tint` picks it):
## - V1: where the room is far and unlit, the Void shows through, violet-black with a soft swell
##   behind the fight and two layers of slowly drifting stars, as a Void gem's body does;
## - V2: the room past the party's feet (not the floor, not a creature) is outlined as a phantom die
##   is, every edge and facet a pale line with a soft Void-blue glow, a slow swell running along it;
## - a creature standing against the dark is outlined pale in place of navy ink, with a patch of the
##   Void's light behind it (the boxes come from `_feed_boxes`).
## Widths are canvas pixels at a scale of 1.0, as the poster's are. Every value can be written over
## from the biome's `void` table.
const VOID_KNOBS := """
uniform float void_clock = 0.0;
uniform vec2 void_depth = vec2(15.0, 24.0);
uniform vec2 void_luma = vec2(0.02, 0.06);
uniform vec4 void_deep : source_color = vec4(0.02, 0.016, 0.059, 1.0);
uniform vec4 void_swell : source_color = vec4(0.133, 0.149, 0.369, 1.0);
uniform vec4 void_swell_at = vec4(0.5, 0.42, 0.6, 0.34);
uniform float star_cell = 11.111;
uniform float star_rate = 0.08;
uniform float star_size = 1.0;
uniform vec2 star_drift = vec2(3.333, 0.889);
uniform vec4 boxes[8];
uniform int box_count = 0;
uniform vec4 halo_color : source_color = vec4(0.18, 0.165, 0.541, 1.0);
uniform vec2 halo_shape = vec2(1.2, 1.35);
uniform float halo_gap = 1.5;
uniform vec2 halo_luma = vec2(0.03, 0.08);
uniform vec4 cre_line : source_color = vec4(0.816, 0.863, 1.0, 1.0);
uniform vec2 cre_luma = vec2(0.02, 0.06);
uniform vec2 ph_depth = vec2(4.0, 6.0);
uniform vec4 ph_line : source_color = vec4(0.659, 0.8, 1.0, 1.0);
uniform vec4 ph_glow : source_color = vec4(0.29, 0.478, 1.0, 1.0);
uniform float ph_glow_px = 3.333;
uniform float ph_glow_amount = 0.45;
uniform float ph_line_amount = 0.9;
uniform vec2 ph_fold = vec2(0.05, 0.14);
uniform float ph_facet = 0.45;
uniform float ph_wave = 0.45;
uniform float ph_wave_hz = 0.1;
uniform vec2 ph_far = vec2(12.0, 26.0);
uniform float ph_far_keep = 0.35;
uniform float ph_behind = 0.75;
uniform vec4 calm_a = vec4(0.0, 0.0, 0.34, 0.22);
uniform vec4 calm_b = vec4(0.66, 0.0, 1.0, 0.26);
uniform float calm = 0.4;

float star_at(vec2 at_px, float cell, float rate, float radius) {
	vec2 c = floor(at_px / cell);
	vec2 h = hash2(c + 17.0);
	if (h.x > rate) { return 0.0; }
	vec2 spot = (c + 0.2 + 0.6 * hash2(c + 3.1)) * cell;
	return (0.5 + 0.5 * fract(h.y * 7.3)) * clamp(radius + 0.5 - length(at_px - spot), 0.0, 1.0);
}

float in_zone(vec4 zone, vec2 at) {
	vec2 out_by = max(zone.xy - at, at - zone.zw);
	return 1.0 - smoothstep(0.0, 0.04, max(out_by.x, out_by.y));
}
"""

const VOID_A := """
	// ---- The Rift: the Void (V1) and the phantom outlines (V2).
	vec2 pp = FRAGCOORD.xy;
	float lit_l = lum(col);
	float vraw = texture(depth_tex, uv).x;
	vec4 vvp = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, vraw, 1.0);
	vec3 wp = (INV_VIEW_MATRIX * vec4(vvp.xyz / max(vvp.w, 0.0001), 1.0)).xyz;
	// The creatures' boxes (centre and half height in pixels, distance in metres): which pixels are
	// a creature's own, which silhouette a creature owns, and what lies behind one.
	float own = 0.0;
	float c_own = 0.0;
	float halo = 0.0;
	vec2 op = owner_uv * VIEWPORT_SIZE;
	for (int i = 0; i < 8; i++) {
		if (i >= box_count) { break; }
		vec4 bx = boxes[i];
		vec2 span = bx.z * vec2(0.9, 1.15);
		if (abs(d0 - bx.w) < 1.6) { own = max(own, 1.0 - smoothstep(0.85, 1.0, length((pp - bx.xy) / span))); }
		if (abs(near_d - bx.w) < 1.6) { c_own = max(c_own, 1.0 - smoothstep(0.85, 1.0, length((op - bx.xy) / span))); }
		if (d0 > bx.w + halo_gap) {
			float hk = clamp(1.0 - length((pp - bx.xy) / (bx.z * halo_shape)), 0.0, 1.0);
			halo = max(halo, hk * hk * (3.0 - 2.0 * hk));
		}
	}
	// A wider ring of depth reads, for the soft glow beside a phantom line.
	vec2 gq = ph_glow_px * scale * texel;
	float ew = 0.0;
	vec2 gd[2] = vec2[2](vec2(gq.x, 0.0), vec2(0.0, gq.y));
	for (int j = 0; j < 2; j++) {
		float wa2 = 1.0 / depth_at(uv + gd[j], INV_PROJECTION_MATRIX);
		float wb2 = 1.0 / depth_at(uv - gd[j], INV_PROJECTION_MATRIX);
		ew = max(ew, abs(wa2 + wb2 - 2.0 * w0) / max(max(wa2, wb2), w0));
	}
"""

## With the normal buffer (Forward+): the floor known from the normal, the gentler facets drawn
## faintly, the glow beside folds as well as silhouettes.
const VOID_FACET := """
	float up = (INV_VIEW_MATRIX * vec4(n0, 0.0)).y;
	float facet = smoothstep(ph_fold.x, ph_fold.y, fn) * ph_facet;
	float fw = max(max(1.0 - dot(n0, normal_at(uv + vec2(gq.x, 0.0))), 1.0 - dot(n0, normal_at(uv + vec2(0.0, gq.y)))),
		max(1.0 - dot(n0, normal_at(uv - vec2(gq.x, 0.0))), 1.0 - dot(n0, normal_at(uv - vec2(0.0, gq.y)))));
	float wide = max(smoothstep(fold_lo, fold_hi, fw), smoothstep(sil_lo, sil_hi, ew));
"""

## Without it (Mobile, Compatibility): the floor known from the depth's slope, silhouettes only.
const VOID_FACET_LITE := """
	vec3 nd = normalize(cross(dFdx(wp), dFdy(wp)) + vec3(0.0, 0.000001, 0.0));
	if (dot(nd, INV_VIEW_MATRIX[3].xyz - wp) < 0.0) { nd = -nd; }
	float up = nd.y;
	float facet = 0.0;
	float wide = smoothstep(sil_lo, sil_hi, ew);
"""

const VOID_B := """
	// V1: far and unlit, the Void shows through.
	float vm = smoothstep(void_depth.x, void_depth.y, d0) * (1.0 - smoothstep(void_luma.x, void_luma.y, lit_l));
	if (vm > 0.0) {
		vec2 sg = (uv - void_swell_at.xy) / void_swell_at.zw;
		float sw = clamp(1.0 - length(sg), 0.0, 1.0);
		vec3 space = mix(void_deep.rgb, void_swell.rgb, sw * sw);
		float cell = star_cell * scale;
		vec2 drift = star_drift * scale * void_clock;
		float st = star_at(pp + drift, cell, star_rate, star_size * scale)
			+ 0.7 * star_at(pp + drift * 0.4 + vec2(531.0, 207.0), cell * 0.75, star_rate, star_size * scale * 0.75);
		space = mix(space, vec3(1.0), clamp(st, 0.0, 1.0));
		base = mix(base, space, vm);
	}
	// A patch of the Void's light behind each creature, only where what lies behind it is dark.
	base += halo_color.rgb * halo * (1.0 - smoothstep(halo_luma.x, halo_luma.y, lit_l));
	// V2: everything past the party's feet that is not the floor and not a creature.
	float pm = smoothstep(ph_depth.x, ph_depth.y, d0) * (1.0 - smoothstep(0.6, 0.85, up)) * (1.0 - own);
"""

const VOID_END := """
	float fade = mix(line_floor, 1.0, clamp(1.0 - (near_d - line_far) / (line_far * 1.5), 0.0, 1.0));
	float bright = smoothstep(fold_bright.x, fold_bright.y, lum(col));
	vec3 fold_col = mix(max(mix(vec3(lum(base)), base, fold_sat), vec3(0.0)) * fold_mul, ink.rgb, fold_ink * (1.0 - bright));
	base = mix(base, fold_col, fold * fold_amount * fade * (1.0 - pm));
	vec3 owner = texture(screen_tex, owner_uv).rgb;
	vec3 sil_col = mix(ink.rgb, max(mix(vec3(lum(owner)), owner, 1.6), vec3(0.0)) * sil_darken, sil_hue);
	float edge_ok = step(3.0, min(min(pp.x, pp.y), min(VIEWPORT_SIZE.x - pp.x, VIEWPORT_SIZE.y - pp.y)));
	float sky = d0 > 1000.0 ? 1.0 : 0.0;
	// A creature standing against the dark is outlined pale in place of navy ink.
	float cl = c_own * (1.0 - own) * (1.0 - smoothstep(cre_luma.x, cre_luma.y, lit_l)) * edge_ok;
	sil_col = mix(sil_col, cre_line.rgb, cl);
	base = mix(base, sil_col, sil * mix(fade, 1.0, cl) * (1.0 - pm * (1.0 - c_own)));
	if (pm > 0.0) {
		// The phantom lines, a slow crest of light running along them (one every 1 / ph_wave_hz s),
		// quieter behind the interface's strip and target card, sinking into the Void with distance,
		// and quiet right behind a creature so it stands against calm light, not a tangle.
		float crest = 0.5 + 0.5 * sin(-wp.z * 0.35 + wp.x * 0.12 - void_clock * 6.2831 * ph_wave_hz);
		float hush = mix(1.0, calm, max(in_zone(calm_a, uv), in_zone(calm_b, uv)));
		hush *= mix(1.0, ph_far_keep, smoothstep(ph_far.x, ph_far.y, d0)) * (1.0 - ph_behind * halo);
		float keep = (1.0 - ph_wave + ph_wave * crest * crest) * hush * edge_ok;
		float core = max(max(fold, facet), sil * (1.0 - sky * (1.0 - c_own))) * keep;
		base += ph_glow.rgb * wide * ph_glow_amount * pm * keep * (1.0 - sky);
		base = mix(base, ph_line.rgb, core * ph_line_amount * pm);
	}
	ALBEDO = mix(col, base, amount);
	ALPHA = 1.0;
}
"""

const POSTER_VOID := POSTER_TOP + POSTER_FOLD + VOID_A + VOID_FACET + VOID_B + VOID_END
const POSTER_VOID_LITE := POSTER_TOP + VOID_A + VOID_FACET_LITE + VOID_B + VOID_END

## Every look, in the order the cycle key walks them. `amount` and `scale` are the defaults
## the gallery shoots at; both are meant to be dialled.
const LOOKS: Dictionary = {
	"off": {"name": "No pass", "body": "", "amount": 0.0, "scale": 1.0, "note": "the frame as the renderer leaves it"},
	## The house look since November 27, 2026. `lite` is the body for a renderer with no normal
	## buffer; its own `ink` is the interface's navy, never the room's dark.
	"poster": {"name": "Poster · dots and ink", "body": POSTER, "lite": POSTER_LITE, "knobs": POSTER_KNOBS, "amount": 1.0, "scale": 1.0,
		"uniforms": {"ink": Color("0a0d18")},
		"note": "halftone dots in the dark bands, a heavy outer silhouette, the main folds in the surface's own color"},
	## The poster in the Rift (any room whose biome has a `void` table): not in ORDER, `tint` puts
	## it on in place of "poster" and takes it off again.
	"poster_void": {"name": "Poster · the Rift's Void", "body": POSTER_VOID, "lite": POSTER_VOID_LITE, "knobs": POSTER_KNOBS + VOID_KNOBS, "amount": 1.0, "scale": 1.0,
		"uniforms": {"ink": Color("0a0d18")},
		"note": "the poster, with the Void behind the room, phantom outlines on its rock and pale outlines on its creatures"},
	## The ink family: one shader, nine settings of it. `tint_mode` is what the line is
	## drawn in - 0 flat, 1 the room's dark, 2 the solid's own lit color, 3 the solid's hue
	## at a darkness of our choosing, 4 chalk (light lines).
	"ink": {"name": "Ink · baseline", "body": INK, "knobs": INK_KNOBS, "amount": 0.85, "scale": 1.2,
		"note": "depth and normal edges, drawn in the room's own dark"},
	"ink_fine": {"name": "Ink · fine silhouette", "body": INK, "knobs": INK_KNOBS, "amount": 0.9, "scale": 1.0,
		"uniforms": {"depth_gain": 7.0, "normal_gain": 0.45, "edge_lo": 0.30, "edge_hi": 0.52},
		"note": "one clean line where the solid ends; creases left alone"},
	"ink_bold": {"name": "Ink · bold", "body": INK, "knobs": INK_KNOBS, "amount": 1.0, "scale": 2.2,
		"uniforms": {"depth_gain": 5.0, "normal_gain": 1.2, "edge_lo": 0.16, "edge_hi": 0.44, "tint_mode": 0},
		"note": "thick and flat, the same near-black everywhere"},
	"ink_own": {"name": "Ink · the solid's color", "body": INK, "knobs": INK_KNOBS, "amount": 0.9, "scale": 1.2,
		"uniforms": {"tint_mode": 2, "darken": 0.35},
		"note": "the line is the lit color of whatever it is drawn around, taken down a third"},
	"ink_hue": {"name": "Ink · the solid's hue", "body": INK, "knobs": INK_KNOBS, "amount": 0.9, "scale": 1.2,
		"uniforms": {"tint_mode": 3, "darken": 0.30},
		"note": "same hue as the solid but our darkness, so a shadowed face still gets a line"},
	"ink_chalk": {"name": "Ink · chalk", "body": INK, "knobs": INK_KNOBS, "amount": 0.7, "scale": 1.2,
		"uniforms": {"tint_mode": 4, "darken": 0.55},
		"note": "light lines instead of dark: the room drawn on slate"},
	"ink_crease": {"name": "Ink · every facet", "body": INK, "knobs": INK_KNOBS, "amount": 0.8, "scale": 1.1,
		"uniforms": {"depth_gain": 2.0, "normal_gain": 3.2, "edge_lo": 0.14, "edge_hi": 0.55, "tint_mode": 3, "darken": 0.30},
		"note": "normals lead: every fold of the low-poly rock is drawn, not only its edge"},
	"ink_near": {"name": "Ink · near only", "body": INK, "knobs": INK_KNOBS, "amount": 0.95, "scale": 1.4,
		"uniforms": {"tint_mode": 2, "darken": 0.35, "fade_at": 14.0},
		"note": "the arc and the creatures inked, the far wall left to the fog"},
	"ink_accent": {"name": "Ink · colored", "body": INK, "knobs": INK_KNOBS, "amount": 0.85, "scale": 1.2,
		"uniforms": {"tint_mode": 3, "darken": 0.34, "accent_mix": 0.6},
		"note": "the solid's hue pulled most of the way to the biome's accent"},
	"posterize": {"name": "Banded + dither", "body": POSTERIZE, "amount": 0.9, "scale": 6.0, "note": "light quantised to a few stops, seams broken with a 4x4 dither"},
	"duotone": {"name": "Biome gradient map", "body": DUOTONE, "amount": 0.7, "scale": 1.15, "note": "luminance remapped onto shadow -> biome accent -> lamp light"},
	"hatch": {"name": "Cross-hatch", "body": HATCH, "amount": 0.8, "scale": 5.0, "note": "woodcut: four burin passes laid into the dark"},
	"diorama": {"name": "Diorama focus", "body": DIORAMA, "amount": 0.9, "scale": 9.0, "note": "depth of field around the arc, saturation up: the room reads as a model"},
	"kuwahara": {"name": "Painterly", "body": KUWAHARA, "amount": 0.85, "scale": 2.0, "note": "shading flattened into brush patches, edges kept; the dear one"},
	"facets": {"name": "Cut stone", "body": FACETS, "amount": 0.5, "scale": 14.0, "note": "the frame seen through a gem: cell refraction, light on the seams"},
	"pixel": {"name": "Pixelate", "body": PIXEL, "amount": 1.0, "scale": 3.0, "note": "downsampled and palette-stepped"},
}

const ORDER: Array = ["off", "poster", "ink", "ink_fine", "ink_bold", "ink_own", "ink_hue", "ink_chalk", "ink_crease",
	"ink_near", "ink_accent", "posterize", "duotone", "hatch", "diorama", "kuwahara", "facets", "pixel"]

## What every stage built from now on wears, and what `apply_look()` puts on the one already
## standing. The settings menu, the gallery and the cycle key all write this.
static var pref: String = "poster"
## The look the outline setting turns back on, so the switch never lands on someone else's
## experiment left behind by F9.
const HOUSE: String = "poster"

var look: String = "off"
var amount: float = 1.0
var size: float = 1.0

## One material per look. Uniform values live on the material and outlast a shader swap, so
## a shared one would have every preset wearing the leftovers of the last preset that set a
## knob it does not mention itself.
var _material: ShaderMaterial = null
var _materials: Dictionary = {}
## The current preset's own settings, and anything `tune()` has written over them since.
var _knobs: Dictionary = {}
var _biome: Dictionary = {}
var _clock: float = 0.0
## The Rift's look: its own clock (it stands still under "Fewer flashes" and at the lowest
## quality, which `MineStage._set_quality` writes here), and the creatures it outlines.
var quality: int = 3
var _void_clock: float = 0.0
var _beasts: Array = []
var _watching: bool = false
const VOID_BOXES: int = 8

func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	mesh = quad
	## The quad covers whatever the camera points at, so it must never be culled for sitting
	## behind the eye.
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_look(pref)

func _process(delta: float) -> void:
	if _material == null or look == "off":
		return
	_clock += delta
	_material.set_shader_parameter("clock", _clock)
	if look == "poster_void":
		if not (ScreenFx.calm or quality <= 1):
			_void_clock += delta
		_material.set_shader_parameter("void_clock", _void_clock)
		_feed_boxes()

func _watch_creatures(on: bool) -> void:
	## The Rift's look keeps the creatures in its viewport in a list (the ones standing now, and
	## each one added after) so it can give the pass their boxes every frame.
	if on == _watching or not is_inside_tree():
		return
	_watching = on
	_beasts.clear()
	if on:
		get_tree().node_added.connect(_on_node_added)
		for node in get_viewport().find_children("*", "Node3D", true, false):
			if node is CrystalCreature:
				_beasts.append(node)
	else:
		get_tree().node_added.disconnect(_on_node_added)

func _on_node_added(node: Node) -> void:
	if node is CrystalCreature and node.get_viewport() == get_viewport():
		_beasts.append(node)

func _feed_boxes() -> void:
	## Each creature on screen as its centre and half height in the viewport's pixels and its
	## distance from the eye in metres, for its pale outline and the patch of light behind it.
	var boxes := PackedVector4Array()
	boxes.resize(VOID_BOXES)
	var count: int = 0
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		var view: Transform3D = cam.global_transform.affine_inverse()
		var gone: bool = false
		for beast in _beasts:
			if not is_instance_valid(beast):
				gone = true
				continue
			var body := beast as CrystalCreature
			if count >= VOID_BOXES or not body.is_visible_in_tree():
				continue
			var height: float = maxf(0.6, body.anchor.y)
			var mid: Vector3 = body.global_position + Vector3(0, height * 0.5, 0)
			if cam.is_position_behind(mid):
				continue
			var at: Vector2 = cam.unproject_position(mid)
			var half: float = at.distance_to(cam.unproject_position(mid + Vector3(0, height * 0.55, 0)))
			boxes[count] = Vector4(at.x, at.y, maxf(half, 6.0), -(view * mid).z)
			count += 1
		if gone:
			_beasts = _beasts.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	_material.set_shader_parameter("boxes", boxes)
	_material.set_shader_parameter("box_count", count)

func set_look(id: String) -> void:
	## Swap the pass. Each shader is compiled once and kept, so cycling is instant after the
	## first look at each.
	## Every pass reads the normal-roughness buffer, which Forward+ alone draws. Under Mobile (the
	## phone) and Compatibility (the web) a look with a `lite` body takes that (no normals, no fold
	## lines); any other look leaves the frame as rendered.
	var full: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	look = id if LOOKS.has(id) and (full or (LOOKS[id] as Dictionary).has("lite")) else "off"
	var entry: Dictionary = LOOKS[look]
	amount = float(entry.amount)
	size = float(entry.scale)
	visible = look != "off"
	_watch_creatures(look == "poster_void")
	if look == "off":
		_material = null
		material_override = null
		return
	_knobs = (entry.get("uniforms", {}) as Dictionary).duplicate()
	if not _materials.has(look):
		var shader := Shader.new()
		shader.code = (HEAD if full else head_lite()) + str(entry.get("knobs", "")) + str(entry.body if full else entry.lite)
		var made := ShaderMaterial.new()
		made.shader = shader
		## First of the transparent queue, not last. The pass rebuilds the frame out of depth
		## and normals, and nothing transparent writes either: drawn last it painted over
		## every stone on a counter, every price over it and every mark above a tunnel mouth
		## and left them gone. Drawn first it inks the rock, and everything that stands in
		## the room is drawn over the top of that, crisp.
		made.render_priority = -128
		_materials[look] = made
	_material = _materials[look]
	material_override = _material
	_apply()

func dial(new_amount: float = -1.0, new_size: float = -1.0) -> void:
	## Turn the two knobs without changing look, for a gallery shooting a sweep.
	if new_amount >= 0.0:
		amount = new_amount
	if new_size >= 0.0:
		size = new_size
	_apply()

func cycle(by: int = 1) -> String:
	var at: int = ORDER.find(look)
	set_look(str(ORDER[posmod(at + by, ORDER.size())]))
	return look

func tint(biome: Dictionary) -> void:
	## The three colors a look grades with, taken from the room it stands in, so the same
	## pass reads as the Galleries down one shaft and the Rift down another.
	_biome = biome
	## The Rift wears the poster with its Void (a biome with a `void` table); every other room the
	## poster itself. The fitted size is kept across the swap.
	var want: String = look
	if look == "poster" and biome.get("void", null) is Dictionary:
		want = "poster_void"
	elif look == "poster_void" and not (biome.get("void", null) is Dictionary):
		want = "poster"
	if want != look:
		var fitted: float = size
		set_look(want)
		size = fitted
	_apply()

func tune(knobs: Dictionary) -> void:
	## One knob of the current preset moved, for a gallery shooting a sweep of a look.
	for key in knobs:
		_knobs[key] = knobs[key]
	_apply()

func _apply() -> void:
	if _material == null or _material.shader == null:
		return
	_material.set_shader_parameter("amount", amount)
	_material.set_shader_parameter("scale", size)
	for key in _knobs:
		_material.set_shader_parameter(str(key), _knobs[key])
	## A look that names its own ink keeps it (the poster's is the interface's navy in every room).
	if not _knobs.has("ink"):
		_material.set_shader_parameter("ink", _color("rock_dark", Color(0.03, 0.03, 0.05)).darkened(0.45))
	_material.set_shader_parameter("accent", _color("accent", Color(1.0, 0.70, 0.35)))
	_material.set_shader_parameter("paper", _color("key", Color(0.95, 0.93, 0.88)).lightened(0.15))
	if look == "poster_void" and _biome.get("void", null) is Dictionary:
		## The Rift's own values over the shader's (colors written as hex).
		var table: Dictionary = _biome.void
		for key in table:
			var value: Variant = table[key]
			_material.set_shader_parameter(str(key), Color(str(value)) if value is String else value)

static func head_lite() -> String:
	## The preamble without the normal-roughness buffer, which only Forward+ has.
	var out: String = HEAD.replace("uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;", "")
	var cut: int = out.find("vec3 normal_at(vec2 at) {")
	if cut >= 0:
		var stop: int = out.find("}", cut)
		out = out.substr(0, cut) + out.substr(stop + 1)
	return out

func _color(field: String, fallback: Color) -> Color:
	var value: Variant = _biome.get(field, null)
	if value is Color:
		return value
	if value is String:
		return Color(str(value))
	return fallback
