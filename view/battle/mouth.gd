extends Node3D
## A way on, seen from the room: a tunnel mouth in the far wall, lit from inside by what
## waits down it once the room's business is done.
##
## A revealed chamber spills its own color out of the dark and drifts motes into the room,
## with its mark carved on a plaque over the arch and lit from below. A dark mouth shows only
## two glints far inside. The landing glows warm. Every vote hangs in the arch as a small
## lantern in the voter's color. Sealed by a rockfall, a mouth is dark.

const Tunnel = preload("res://view/battle/tunnel.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")

var index: int = 0
var entry: Dictionary = {}
## "dark" (a hole, nothing known yet), "open" (lit by what waits), "shut" (a landing's way down
## before the respite: dark, its tag up and greyed, review card N4) or "sealed".
var state: String = "dark"
var hovered: bool = false

var _level: float = 0.0
## How far a shut way's tag has come up (it has no light of its own to follow).
var _shut_shown: float = 0.0
var _clock: float = 0.0
var _light: OmniLight3D
var _haze: MeshInstance3D
var _haze_material: StandardMaterial3D
var _motes: GPUParticles3D
var _motes_material: ParticleProcessMaterial
var _plaque: Node3D
var _glyph: Sprite3D
var _under: OmniLight3D
var _glints: Array = []
var _lamps: Node3D
## The way's name tag over its plaque (the owner's boards X-Tunnels and X-Landing): "Go this
## way" on an ink plate with a block of what waits down it holding its mark. The stage writes it
## over the view (`MineStage.NAME_GROUP`) while the ways can be chosen; pointed at, it lifts.
var _tag: Node3D

func _ready() -> void:
	_clock = randf() * 10.0
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 1.8, -3.2)
	_light.omni_range = 8.5
	_light.omni_attenuation = 1.1
	_light.light_energy = 0.0
	_light.light_volumetric_fog_energy = 2.2
	_light.shadow_enabled = false
	add_child(_light)
	## A breath of color deep in the mouth, where the light turns the bend.
	_haze = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(Tunnel.WIDTH * 1.1, Tunnel.HEIGHT)
	_haze.mesh = quad
	_haze_material = StandardMaterial3D.new()
	_haze_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_haze_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_haze_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_haze_material.albedo_texture = DeepUi.glow_texture()
	_haze_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_haze_material.albedo_color = Color(1, 1, 1, 0)
	_haze.material_override = _haze_material
	_haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haze.position = Vector3(0, Tunnel.HEIGHT * 0.45, -2.6)
	add_child(_haze)
	_motes = GPUParticles3D.new()
	_motes_material = ParticleProcessMaterial.new()
	_motes_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_motes_material.emission_box_extents = Vector3(1.1, 1.2, 1.0)
	_motes_material.direction = Vector3(0, 0.3, 1)
	_motes_material.spread = 25.0
	_motes_material.initial_velocity_min = 0.3
	_motes_material.initial_velocity_max = 0.9
	_motes_material.gravity = Vector3(0, 0.04, 0)
	_motes_material.turbulence_enabled = true
	_motes_material.turbulence_noise_strength = 0.5
	_motes_material.scale_min = 0.04
	_motes_material.scale_max = 0.09
	## A ramp from the start, recolored by `configure`. Handed over without one, the material
	## was compiled as a kind of its own on the spot, a few milliseconds a mouth, and then
	## compiled again the moment the ramp went on.
	_motes_material.color_ramp = load("res://view/battle/battle_fx.gd").fade_ramp(Color.WHITE, 0.9)
	_motes.process_material = load("res://view/battle/battle_fx.gd").keep("mouth_motes", _motes_material)
	_motes.draw_pass_1 = load("res://view/battle/battle_fx.gd").quad(true)
	_motes.amount = 18
	_motes.lifetime = 3.2
	_motes.local_coords = true
	_motes.emitting = false
	_motes.position = Vector3(0, 1.7, -2.4)
	_motes.visibility_aabb = AABB(Vector3(-3, -3, -4), Vector3(6, 6, 10))
	add_child(_motes)
	## The plaque over the arch, and the mark of what waits on it.
	_plaque = Node3D.new()
	_plaque.position = Vector3(0, Tunnel.HEIGHT + 0.95, 0.25)
	add_child(_plaque)
	var slab := MeshInstance3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	## The poster look (room_look.gd): an iron-navy slab in the room's bands, so the mark on it
	## is the brightest thing over the arch.
	var look: GDScript = load("res://view/battle/room_look.gd")
	slab.mesh = load("res://view/battle/lowpoly.gd").slab(Vector3(1.35, 1.1, 0.3), look.iron(Color("2a2622")), rng, 0.05)
	slab.material_override = look.cel(look.biome_of(self), "rock")
	_plaque.add_child(slab)
	_glyph = Sprite3D.new()
	_glyph.shaded = false
	_glyph.double_sided = false
	_glyph.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_glyph.position = Vector3(0, 0, 0.17)
	_glyph.modulate = Color(1, 1, 1, 0)
	_plaque.add_child(_glyph)
	_under = OmniLight3D.new()
	_under.position = Vector3(0, Tunnel.HEIGHT + 0.25, 0.9)
	_under.omni_range = 2.6
	_under.light_energy = 0.0
	_under.shadow_enabled = false
	add_child(_under)
	## Two glints in a dark mouth: something down there, and nothing more.
	for side in [-1.0, 1.0]:
		var glint := Sprite3D.new()
		glint.texture = DeepUi.glow_texture()
		glint.shaded = false
		glint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		glint.pixel_size = 0.14 / 64.0
		glint.modulate = Color(1.0, 0.9, 0.6, 0.0)
		glint.position = Vector3(side * 0.16, 1.75, -4.5)
		add_child(glint)
		_glints.append(glint)
	_lamps = Node3D.new()
	add_child(_lamps)
	_tag = Node3D.new()
	_tag.position = Vector3(0, Tunnel.HEIGHT + 0.95, 0.5)
	## Poster (board tunnels_chart): the tag names the room behind the way ("A fight") beside its
	## plaque; at a landing it says "A way down" over it (board landing.png). See `configure`.
	_tag.set_meta("text", "Go this way")
	_tag.set_meta("font_size", 18 if DeepUi.phone else 24)
	_tag.set_meta("beside", true)
	_tag.set_meta("alpha", 0.0)
	_tag.set_meta("mark", "arch")
	_tag.set_meta("mouth", index)
	_tag.set_meta("stagger", "mouths")
	_tag.add_to_group("stage_name")
	add_child(_tag)
	if not entry.is_empty():
		configure(entry)

func configure(new_entry: Dictionary) -> void:
	## {kind, color, glyph, hidden, voters: [Color], mine}
	entry = new_entry
	if _glyph == null:
		return
	var glyph: String = str(entry.get("glyph", "arch"))
	var texture: Texture2D = GemIcons.texture(glyph, 128)
	_glyph.texture = texture
	_glyph.pixel_size = 0.78 / float(maxi(1, texture.get_width()))
	var color: Color = entry.get("color", Color.WHITE)
	_tag.set_meta("tone", color)
	_tag.set_meta("mark", glyph)
	_tag.set_meta("mouth", index)
	## What waits behind it, by name; a kicker over that where the way is one choice of several
	## (a landing's "A way down"), and then it stands over its plaque rather than beside it.
	_tag.set_meta("text", str(entry.get("name", "Go this way")))
	_tag.set_meta("kicker", str(entry.get("kicker", "")))
	## A line under the name: when a shut way opens ("After your respite").
	_tag.set_meta("sub", str(entry.get("sub", "")))
	## A smaller tag where the room is crowded (the phone's landing camp, among the stations').
	_tag.set_meta("font_size", int(entry.get("font", 18 if DeepUi.phone else 24)))
	_tag.set_meta("beside", str(entry.get("kicker", "")).is_empty())
	_tag.set_meta("picked", bool(entry.get("mine", false)))
	_light.light_color = entry.get("light", color)
	_under.light_color = color
	_haze_material.albedo_color = Color(color, _haze_material.albedo_color.a)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(color.lightened(0.4), 0.0))
	ramp.set_color(1, Color(color, 0.0))
	ramp.add_point(0.2, Color(color.lightened(0.3), 0.9))
	var texture_ramp := GradientTexture1D.new()
	texture_ramp.gradient = ramp
	_motes_material.color_ramp = texture_ramp
	for child in _lamps.get_children():
		child.queue_free()
	var voters: Array = entry.get("voters", [])
	for i in range(voters.size()):
		var lamp := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.1
		ball.height = 0.2
		ball.radial_segments = 8
		ball.rings = 4
		lamp.mesh = ball
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(voters[i]) * 2.2
		lamp.material_override = glow
		var spread: float = (float(i) - float(voters.size() - 1) * 0.5) * 0.36
		lamp.position = Vector3(spread, Tunnel.HEIGHT - 0.45 - 0.08 * absf(spread), 0.05)
		_lamps.add_child(lamp)

func set_state(new_state: String) -> void:
	state = new_state
	if _motes != null:
		_motes.emitting = state == "open" and not bool(entry.get("hidden", false))

func set_hover(on: bool) -> void:
	hovered = on

func brighten() -> void:
	## Lit at once, without the slow swell: the room was built lit.
	_level = 1.0

func _process(delta: float) -> void:
	_clock += delta
	var hidden: bool = bool(entry.get("hidden", false))
	var goal: float = 0.0
	if state == "open":
		goal = 1.0 + (0.45 if hovered else 0.0) + (0.25 if bool(entry.get("mine", false)) else 0.0)
	_level = move_toward(_level, goal, delta * (3.0 if goal > _level else 5.0))
	## Slow and shallow (December 9, 2026, as the fight room's lights in chamber.gd).
	var flicker: float = 0.95 + 0.05 * sin(_clock * 2.1) * sin(_clock * 0.9 + 1.0)
	## Walked into, the breath of color deep in the mouth filled the whole view, and its light
	## lit the fog round the eye into an orange wall: both give way as the eye comes up to them.
	var eye: Camera3D = get_viewport().get_camera_3d()
	var near: float = 1.0
	if eye != null:
		near = smoothstep(1.5, 7.0, eye.global_position.distance_to(_haze.global_position))
	## Under the poster look's wide light a mouth's own color has to outshine the lit floor in
	## front of it (the round-11 study: x1.5 to x1.9 of its old 2.8).
	## Walked into, it goes out before the eye reaches it: its color laid over the walk's lantern
	## banded the tunnel's walls a muddy green (the poster look: one lamp color a surface).
	var into: float = smoothstep(3.0, 10.0, eye.global_position.distance_to(_haze.global_position)) if eye != null else 1.0
	_light.light_energy = (0.0 if hidden else 4.4) * _level * flicker * into
	_light.light_volumetric_fog_energy = 2.2 * near
	_haze_material.albedo_color.a = (0.05 if hidden else 0.22) * _level * flicker * near
	_under.light_energy = 1.6 * _level
	var color: Color = entry.get("color", Color.WHITE)
	var lit: float = clampf(_level, 0.0, 1.5)
	var plain: bool = bool(entry.get("plain", false))
	_glyph.modulate = Color(color.lightened(0.1) * (0.7 + 0.5 * lit), 0.0 if plain else clampf(0.15 + 0.85 * lit, 0.0, 1.0) * (0.45 if hidden else 1.0))
	var swell: float = 1.0 + (0.12 if hovered and state == "open" else 0.0) + (0.04 * sin(_clock * 3.0) if bool(entry.get("mine", false)) and state == "open" else 0.0)
	_plaque.scale = _plaque.scale.lerp(Vector3.ONE * swell, clampf(delta * 10.0, 0.0, 1.0))
	## Its tag up over the view carries the same mark: the plaque steps out meanwhile (the phone
	## pass, W2: one mark a way, the tag's). The stage says when the tag is shown (`_sync_names`).
	_plaque.visible = not bool(_tag.get_meta("tag_shown", false))
	for i in range(_glints.size()):
		var blink: float = clampf(sin(_clock * 0.9 + float(i) * 1.7) * 4.0, 0.0, 1.0)
		(_glints[i] as Sprite3D).modulate.a = (0.9 * blink * _level) if hidden else 0.0
	_lamps.visible = state == "open"
	## Its tag comes up with its light: an open way that is more than the plain lit arch a room
	## about to be sealed shows. The one pointed at, or picked, lifts. A shut way's tag comes up
	## by itself, greyed, and never lifts (as a landing's shut station does not).
	_shut_shown = move_toward(_shut_shown, 1.0 if state == "shut" else 0.0, delta * 3.0)
	## (A shut way that opens hands its tag on to its light without a blink.)
	_tag.set_meta("alpha", maxf(clampf(_level, 0.0, 1.0) if state == "open" and not plain else 0.0, _shut_shown))
	_tag.set_meta("shut", state == "shut")
	_tag.set_meta("hot", state == "open" and (hovered or bool(entry.get("mine", false))))
	## Another way pointed at, or chosen while this one is not, dims this one (tunnels_picked).
	_tag.set_meta("dim", state == "open" and not hovered and not bool(entry.get("mine", false)) and (_others_hot() or (_any_mine() and not bool(entry.get("mine", false)))))

func _others_hot() -> bool:
	for other in get_parent().get_children() if get_parent() != null else []:
		if other != self and other.get_script() == get_script() and bool(other.get("hovered")):
			return true
	return false

func _any_mine() -> bool:
	for other in get_parent().get_children() if get_parent() != null else []:
		if other != self and other.get_script() == get_script() and bool((other.get("entry") as Dictionary).get("mine", false)) and str(other.get("state")) == "open":
			return true
	return false
