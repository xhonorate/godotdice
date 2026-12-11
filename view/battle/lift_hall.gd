extends Node3D
## A landing, and the shaft head: four things to walk up to, spread across the room so that
## none of them stands behind another and each is turned to face where the party comes in. A
## campfire to rest by, a workbench with a lamp and a lens to read a stone at, a wishing well
## to throw something precious down, and the lift in its cage, its cable running up into a
## warm light. The cage is one of the four, not a step after them. The way down is the mouths in
## the far wall, as in any room. In a party a fifth, the trading booth, the cage's match on the
## right (`add_trade`): the owner asked for the station back on November 5, 2026, beside trading
## from a teammate's tab.
##
## In room space (it sits at the room's origin). It shows what it is told: which respite is
## taken, what is pointed at, and when the cage goes up.

const Lowpoly = preload("res://view/battle/lowpoly.gd")
const BattleFx = preload("res://view/battle/battle_fx.gd")
const WishingWell = preload("res://view/battle/wishing_well.gd")
const RoomLook = preload("res://view/battle/room_look.gd")
## The poster look (lighting B): how strong each thing's shaft from above stands against the
## room's wide light. Under that light the bench's and the well's blue-white shafts drew large
## pale ellipses on the gold floor brighter than the things themselves (the round-10 study,
## ROOMS.md): they are taken down, and each thing is found by its own lamp, its tag and its pool.
const BEAM_SCALE: Dictionary = {"up": 0.6, "appraise": 0.2, "wish": 0.2, "trade": 0.6, "rest": 1.0}

## The four things a landing offers, set out so that from where the party stands none of them
## is behind another: the fire near on the left and the well as near on the right, the bench
## between them in the middle of the room and a little deeper, and the cage furthest left and
## deepest of all. Each is a good many degrees off its neighbours across the view.
const CAGE := Vector3(-7.0, 0.0, -12.0)
const CAMPFIRE := Vector3(-3.6, 0.0, -2.0)
const BENCH := Vector3(0.0, 0.0, -4.4)
const WELL := Vector3(3.6, 0.0, -2.0)
## In a party, a fifth: the trading booth, the cage's match on the right. It stands deep in
## the room in the gap between the far side of the well and the ways down, so from where the
## party stands nothing is in front of it and it is in front of nothing.
const TRADE := Vector3(4.5, 0.0, -11.0)
## Where the party stands to look at them (the stage's home), so a far name can be drawn
## larger and read as easily as a near one.
const VIEWPOINT := Vector3(0.0, 2.1, 5.2)
const SHAFT_TOP := 9.5

## Where each thing is, to point at: name -> node.
var parts: Dictionary = {}
var cage: Node3D
var _fire_light: OmniLight3D
var _flame: GPUParticles3D
var _bench_lamp: OmniLight3D
var _booth_light: OmniLight3D
var _well: Node3D
## What the hall was built on, kept so a booth asked for later stands on the same ground.
var _ground: Callable = Callable()
var _seed: int = 0
var _sky: SpotLight3D
var _glows: Dictionary = {}
## The shaft of light over each thing that can be used, so it is never just more rock.
var _beams: Dictionary = {}
var _labels: Dictionary = {}
var _hover: String = ""
var _taken: String = ""
## What can be done here now: their names show faintly without pointing at them.
var _offered: Array = []
## What stands here with nothing in it for this player (a fire for someone whole, a bench with
## no raw stone to read, a well with nothing to throw in): dimmed, its name greyed.
var _shut: Array = []
## What stands named but closed until the landing's respite is taken (the cage, review card N4,
## December 6, 2026: its tag came only after a station was used): its tag up and greyed, with
## `_waiting_why` under its name ("After your respite").
var _waiting: Array = []
var _waiting_why: String = ""
## While a landing's page is open its own words say what the station is: the names float no more.
var names_hushed: bool = false
var _respites: bool = true
var _clock: float = 0.0
## The room's biome (for the poster look's palette and lamps) and its cel materials, one per kind.
var _biome: Dictionary = {}
var _cel: Dictionary = {}

func build(biome: Dictionary, seed_value: int, respites: bool, daylight: bool, ground: Callable, trading: bool = false) -> void:
	## `trading` stands the booth up at once; a party seen later gets it from `add_trade`.
	_respites = respites
	_ground = ground
	_seed = seed_value
	_biome = biome
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_build_cage(rng, daylight, ground)
	if respites:
		_build_campfire(rng, biome, ground)
		_build_bench(rng, ground)
		_build_well(rng, ground)
		if trading:
			add_trade()

func add_trade() -> bool:
	## The trading booth, for a party of two or more. Built once, and only where there are
	## respites to take: a Warden's hall has no table. True when the booth stands. The stage
	## builds the hall before it knows the party, so the landing's screen asks for it.
	if parts.has("trade"):
		return true
	if not _respites:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed + 7
	_build_trade(rng, _ground)
	return true

func _material(color: Color, roughness: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metal
	return m

func _slab(parent: Node3D, size: Vector3, color: Color, at: Vector3, material: Material, rng: RandomNumberGenerator, jitter: float = 0.02) -> MeshInstance3D:
	## A piece in one of the poster look's materials (`_cel_mat`) takes that material's palette:
	## timber the room's navy, iron a colder navy, each as light as it was built.
	match str(material.get_meta("poster", "")) if material != null else "":
		"timber": color = RoomLook.wood(_biome, color)
		"iron": color = RoomLook.iron(color)
	var node := MeshInstance3D.new()
	node.mesh = Lowpoly.slab(size, color, rng, jitter)
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node

func _cel_mat(kind: String) -> Material:
	## The poster look's materials, one per kind per hall: "timber" (navy wood), "iron" (navy
	## metal) and "stone" (rock in the room's palette, as built), all banded (Lowpoly.cel).
	if not _cel.has(kind):
		var made: Material = RoomLook.cel(_biome, "timber" if kind == "timber" else "rock")
		made.set_meta("poster", kind)
		_cel[kind] = made
	return _cel[kind]

func _label(parent: Node3D, key: String, text: String, at: Vector3, color: Color, mark: String = "") -> void:
	## Every name reads at the same size from where the party stands, over whatever is in
	## front of it, so the cage at the back is as plain as the fire at the front. The stage
	## writes it over the view in 2D (see `MineStage.NAME_GROUP`): drawn into the room, it was
	## stretched soft with the room on any window bigger than the canvas. It is a Facet tag
	## (the owner's board X-Landing): an ink plate with a block of `color` holding `mark`.
	var spot := Node3D.new()
	spot.position = at
	spot.set_meta("text", text)
	spot.set_meta("tone", color)
	spot.set_meta("mark", mark)
	## Poster (board landing.png): the kit signpost's size, its pointer down at the thing, its
	## foot standing where the name's middle stood.
	spot.set_meta("font_size", 22 if DeepUi.phone else 24)
	spot.set_meta("point", "down")
	spot.set_meta("alpha", 0.0)
	spot.add_to_group("stage_name")
	parent.add_child(spot)
	_labels[key] = spot

func _glow(parent: Node3D, key: String, color: Color, at: Vector3, reach: float = 2.4) -> void:
	## Two lights on everything that can be used: a lamp in it, and a shaft from above that
	## picks it out of the dark whether or not the pointer is anywhere near. A thing that
	## cannot be told from the rock beside it is a thing nobody knows they may use.
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.0
	light.omni_range = reach
	light.position = at
	light.shadow_enabled = false
	parent.add_child(light)
	_glows[key] = light
	## Hung in front of the thing and above it, not straight over it: a light from the ceiling
	## grazes a flat face and leaves it as black as the rock. This one is in the hall's own
	## space, so whichever way the thing under it has been turned makes no difference.
	var beam := SpotLight3D.new()
	beam.light_color = color.lerp(Color.WHITE, 0.4)
	beam.light_energy = 0.0
	beam.spot_range = 9.0
	beam.spot_angle = 27.0
	beam.spot_angle_attenuation = 1.0
	beam.light_volumetric_fog_energy = 1.2
	beam.shadow_enabled = false
	beam.position = parent.position + Vector3(0.0, 3.3, 2.7)
	beam.rotation = Vector3(-0.72, 0.0, 0.0)
	add_child(beam)
	_beams[key] = beam

# --- the lift ------------------------------------------------------------------------------------

func _build_cage(rng: RandomNumberGenerator, daylight: bool, ground: Callable) -> void:
	var foot: float = float(ground.call(CAGE.x, CAGE.z)) if ground.is_valid() else 0.0
	var iron: Material = _cel_mat("iron")
	var timber: Material = _cel_mat("timber")
	## The shaft: guide rails and cross timbers up into the dark, and the light at the top.
	var shaft := Node3D.new()
	shaft.position = Vector3(CAGE.x, foot, CAGE.z)
	add_child(shaft)
	for side in [-1.0, 1.0]:
		_slab(shaft, Vector3(0.18, SHAFT_TOP, 0.18), Color("5a3a22"), Vector3(side * 1.45, SHAFT_TOP * 0.5, -1.35), timber, rng)
		_slab(shaft, Vector3(0.18, SHAFT_TOP, 0.18), Color("5a3a22"), Vector3(side * 1.45, SHAFT_TOP * 0.5, 1.35), timber, rng)
	for y in [3.6, 6.2, 8.8]:
		_slab(shaft, Vector3(3.1, 0.16, 0.16), Color("4a3020"), Vector3(0, y, -1.35), timber, rng)
		_slab(shaft, Vector3(0.16, 0.16, 2.9), Color("4a3020"), Vector3(-1.45, y, 0), timber, rng)
	_sky = SpotLight3D.new()
	## Below ground the light down the shaft is the room's lamp color, and strong: the lift is
	## the brightest column in the room and its pool the first thing found (the round-10 study).
	_sky.light_color = Color("fff4dc") if daylight else RoomLook.lamp(_biome, Color("ffd49a"))
	_sky.light_energy = 7.0 if daylight else 6.8
	_sky.spot_range = SHAFT_TOP + 3.0
	_sky.spot_angle = 26.0
	_sky.light_volumetric_fog_energy = 5.0
	_sky.shadow_enabled = false
	_sky.position = Vector3(0, SHAFT_TOP + 0.5, 0)
	_sky.rotation = Vector3(-PI * 0.5, 0, 0)
	shaft.add_child(_sky)
	var glare := Sprite3D.new()
	glare.texture = DeepUi.glow_texture()
	glare.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glare.shaded = false
	glare.pixel_size = 3.2 / 64.0
	glare.modulate = Color(_sky.light_color, 0.75)
	glare.position = Vector3(0, SHAFT_TOP - 0.3, 0)
	shaft.add_child(glare)
	## The cage.
	cage = Node3D.new()
	cage.position = Vector3(CAGE.x, foot, CAGE.z)
	add_child(cage)
	_slab(cage, Vector3(2.5, 0.16, 2.5), Color("3a3430"), Vector3(0, 0.08, 0), iron, rng)
	_slab(cage, Vector3(2.5, 0.12, 2.5), Color("3a3430"), Vector3(0, 2.9, 0), iron, rng)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_slab(cage, Vector3(0.1, 2.85, 0.1), Color("5a5c62"), Vector3(corner.x * 1.2, 1.48, corner.y * 1.2), iron, rng, 0.0)
	## Bars on three sides; the side facing the room is the gate, open.
	for i in range(1, 6):
		var t: float = -1.2 + 2.4 * float(i) / 6.0
		_slab(cage, Vector3(0.04, 2.8, 0.04), Color("5a5c62"), Vector3(t, 1.48, -1.2), iron, rng, 0.0)
		_slab(cage, Vector3(0.04, 2.8, 0.04), Color("5a5c62"), Vector3(-1.2, 1.48, t), iron, rng, 0.0)
		_slab(cage, Vector3(0.04, 2.8, 0.04), Color("5a5c62"), Vector3(t, 1.48, 1.2), iron, rng, 0.0)
	_slab(cage, Vector3(2.5, 0.06, 0.06), Color("5a5c62"), Vector3(0, 1.4, -1.2), iron, rng, 0.0)
	_slab(cage, Vector3(0.06, 0.06, 2.5), Color("5a5c62"), Vector3(-1.2, 1.4, 0), iron, rng, 0.0)
	var cable := MeshInstance3D.new()
	var line := CylinderMesh.new()
	line.top_radius = 0.035
	line.bottom_radius = 0.035
	line.height = SHAFT_TOP
	line.radial_segments = 6
	cable.mesh = line
	cable.material_override = _material(Color("8a8f98"), 0.4, 0.8)
	cable.position = Vector3(0, 2.96 + SHAFT_TOP * 0.5, 0)
	cage.add_child(cable)
	var lamp := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.2, 0.28, 0.2)
	lamp.mesh = box
	var glass := _material(RoomLook.glow(_biome, Color("ffb060")), 0.3)
	glass.emission_enabled = true
	glass.emission = glass.albedo_color
	glass.emission_energy_multiplier = 3.0
	lamp.material_override = glass
	lamp.position = Vector3(0.9, 2.6, 0.9)
	cage.add_child(lamp)
	var inside := OmniLight3D.new()
	inside.light_color = RoomLook.lamp(_biome, Color("ffc890"))
	inside.light_energy = 2.2
	inside.omni_range = 4.0
	inside.position = Vector3(0.6, 2.3, 0.6)
	inside.shadow_enabled = false
	cage.add_child(inside)
	_glow(cage, "up", Color("ffe0a0"), Vector3(1.6, 1.6, 0.6), 4.0)
	_label(cage, "up", "Ride the lift up", Vector3(0, 3.5, 0.4), DeepUi.CHAMBER_colorS.landing, "lift")
	## Wide and at the left, its tag steps sideways out of the ways' row, its pointer kept on the
	## cage (`MineStage._clear_stations`, review card N4).
	(_labels["up"] as Node3D).set_meta("yields", true)
	parts["up"] = cage

# --- the respites --------------------------------------------------------------------------------

func _build_campfire(rng: RandomNumberGenerator, biome: Dictionary, ground: Callable) -> void:
	var fire := Node3D.new()
	fire.position = CAMPFIRE + Vector3(0, float(ground.call(CAMPFIRE.x, CAMPFIRE.z)) if ground.is_valid() else 0.0, 0)
	add_child(fire)
	var stone: Material = _cel_mat("stone")
	for i in range(9):
		var angle: float = TAU * float(i) / 9.0
		var rock := MeshInstance3D.new()
		rock.mesh = Lowpoly.rock(rng, Color(biome.get("rock", Color("6a625a"))).lightened(0.15), 0.3, Vector3(1.0, 0.7, 1.0))
		rock.material_override = stone
		rock.scale = Vector3.ONE * rng.randf_range(0.16, 0.22)
		rock.position = Vector3(cos(angle) * 0.62, 0.1, sin(angle) * 0.62)
		fire.add_child(rock)
	var wood: Material = _cel_mat("timber")
	for i in range(3):
		var log_node := _slab(fire, Vector3(0.12, 0.12, 0.9), Color("5a3a22"), Vector3(0, 0.12, 0), wood, rng)
		log_node.rotation = Vector3(0.25, TAU * float(i) / 3.0, 0)
	var flames: Node3D = BattleFx.fire(1.0)
	flames.position = Vector3(0, 0.22, 0)
	fire.add_child(flames)
	_flame = flames.get_child(0)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color("ff9a4a")
	_fire_light.light_energy = 2.2
	_fire_light.omni_range = 6.0
	_fire_light.light_volumetric_fog_energy = 1.2
	_fire_light.position = Vector3(0, 0.9, 0)
	_fire_light.shadow_enabled = false
	fire.add_child(_fire_light)
	_glow(fire, "rest", Color("ffb066"), Vector3(0, 0.8, 0.5), 3.0)
	## Low, on the flame tips: any higher and the near fire's word lands on the far cage, and
	## points at the lift (the smaller rect wins the pick) rather than the fire.
	_label(fire, "rest", "Rest", Vector3(0, 0.9, 0), DeepUi.GOOD, "heart")
	parts["rest"] = fire

func _build_bench(rng: RandomNumberGenerator, ground: Callable) -> void:
	var bench := Node3D.new()
	bench.position = BENCH + Vector3(0, float(ground.call(BENCH.x, BENCH.z)) if ground.is_valid() else 0.0, 0)
	## Turned to face where the party stands, so the lamp, the lens and the stone under them
	## are all on the side the party sees.
	bench.rotation.y = 0.0
	add_child(bench)
	var wood: Material = _cel_mat("timber")
	_slab(bench, Vector3(1.9, 0.1, 0.9), Color("8a5c36"), Vector3(0, 0.95, 0), wood, rng)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_slab(bench, Vector3(0.1, 0.92, 0.1), Color("5a3a22"), Vector3(corner.x * 0.82, 0.46, corner.y * 0.36), wood, rng)
	## A lamp on a crook, a lens on a stand, and a rough stone waiting under them.
	## Kept low: the bench stands in the lane the party walks on to the far wall, and the
	## lamp would otherwise sweep through the view as they pass over it.
	var post := _slab(bench, Vector3(0.06, 0.7, 0.06), Color("3a3430"), Vector3(-0.6, 1.35, -0.3), _cel_mat("iron"), rng, 0.0)
	post.rotation.z = 0.1
	var lamp := MeshInstance3D.new()
	var shade := CylinderMesh.new()
	shade.top_radius = 0.06
	shade.bottom_radius = 0.18
	shade.height = 0.16
	shade.radial_segments = 8
	lamp.mesh = shade
	var brass := _material(Color("c9a26b"), 0.35, 0.8)
	lamp.material_override = brass
	lamp.position = Vector3(-0.35, 1.68, -0.25)
	bench.add_child(lamp)
	_bench_lamp = OmniLight3D.new()
	_bench_lamp.light_color = Color("fff0d0")
	_bench_lamp.light_energy = 1.6
	_bench_lamp.omni_range = 3.2
	_bench_lamp.position = Vector3(-0.3, 1.5, -0.15)
	_bench_lamp.shadow_enabled = false
	bench.add_child(_bench_lamp)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.1
	torus.outer_radius = 0.13
	torus.rings = 14
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = brass
	ring.position = Vector3(0.35, 1.3, 0.05)
	ring.rotation = Vector3(PI * 0.5 - 0.4, 0, 0)
	bench.add_child(ring)
	var rough := MeshInstance3D.new()
	rough.mesh = Lowpoly.rock(rng, Color("8d8479"), 0.3)
	rough.material_override = _material(Color.WHITE, 0.6)
	(rough.material_override as StandardMaterial3D).vertex_color_use_as_albedo = true
	rough.scale = Vector3.ONE * 0.11
	rough.position = Vector3(0.35, 1.06, 0.05)
	bench.add_child(rough)
	_glow(bench, "appraise", DeepUi.INFO, Vector3(0.2, 1.6, 0.7))
	_label(bench, "appraise", "Appraise", Vector3(0, 2.0, 0), DeepUi.INFO, "loupe")
	parts["appraise"] = bench

func _build_well(rng: RandomNumberGenerator, ground: Callable) -> void:
	## The wishing well, the same one the shaft holds a room for: a brick ring with black
	## water in it and a bucket nobody has wound up in a while. It replaces the grinding
	## wheel that used to stand here, because a cut is not something a landing should sell.
	var frame := Node3D.new()
	frame.position = WELL + Vector3(0, float(ground.call(WELL.x, WELL.z)) if ground.is_valid() else 0.0, 0)
	## Turned only a little: the frame over the well wants to be across the view, or the two
	## posts stand one behind the other and it reads as a stick in a ring.
	frame.rotation.y = -0.18
	add_child(frame)
	_well = WishingWell.new()
	_well.build(int(rng.randi()), DeepUi.INFO, _biome)
	_well.beam_scale = 0.2
	_well.rest_light(0.4)
	_well.scale = Vector3.ONE * 0.58
	frame.add_child(_well)
	_glow(frame, "wish", DeepUi.INFO, Vector3(0, 0.9, 0.7))
	_label(frame, "wish", "The well", Vector3(0, 2.3, 0), DeepUi.INFO, "drop")
	parts["wish"] = frame

func _build_trade(rng: RandomNumberGenerator, ground: Callable) -> void:
	## A trader's booth: a trestle table with a pair of scales on it, two posts behind it
	## carrying a striped awning, and a lantern hung under the awning. Tall enough to be read
	## from the far end of the room the way the cage is, and turned to face the party.
	var booth := Node3D.new()
	booth.position = TRADE + Vector3(0, float(ground.call(TRADE.x, TRADE.z)) if ground.is_valid() else 0.0, 0)
	booth.rotation.y = atan2(VIEWPOINT.x - TRADE.x, VIEWPOINT.z - TRADE.z)
	add_child(booth)
	var wood: Material = _cel_mat("timber")
	## The table.
	_slab(booth, Vector3(2.0, 0.1, 0.9), Color("8a5c36"), Vector3(0, 0.95, 0.2), wood, rng)
	_slab(booth, Vector3(1.9, 0.5, 0.06), Color("6a4428"), Vector3(0, 0.66, 0.62), wood, rng)
	for side in [-1.0, 1.0]:
		_slab(booth, Vector3(0.1, 0.92, 0.8), Color("5a3a22"), Vector3(side * 0.85, 0.46, 0.2), wood, rng)
	## The posts, the beam and the awning, sloping down toward the party.
	for side in [-1.0, 1.0]:
		_slab(booth, Vector3(0.14, 2.9, 0.14), Color("5a3a22"), Vector3(side * 1.0, 1.45, -0.35), wood, rng)
	_slab(booth, Vector3(2.3, 0.14, 0.14), Color("4a3020"), Vector3(0, 2.86, -0.35), wood, rng)
	## The striped awning keeps its stripes (the booth's mark), banded like everything else.
	var cloth: Material = _cel_mat("stone")
	for stripe in range(5):
		var x: float = -0.92 + 0.46 * float(stripe)
		var panel := _slab(booth, Vector3(0.46, 0.04, 1.3), Color("c8452f") if stripe % 2 == 0 else Color("e8d7b0"), Vector3(x, 2.62, 0.22), cloth, rng, 0.0)
		panel.rotation.x = 0.38
	## The scales.
	var brass := _material(Color("c9a26b"), 0.35, 0.8)
	_slab(booth, Vector3(0.08, 0.7, 0.08), Color("c9a26b"), Vector3(0, 1.35, 0.2), brass, rng, 0.0)
	_slab(booth, Vector3(1.1, 0.05, 0.05), Color("c9a26b"), Vector3(0, 1.69, 0.2), brass, rng, 0.0)
	for side in [-1.0, 1.0]:
		var pan := MeshInstance3D.new()
		var dish := CylinderMesh.new()
		dish.top_radius = 0.22
		dish.bottom_radius = 0.14
		dish.height = 0.05
		dish.radial_segments = 10
		pan.mesh = dish
		pan.material_override = brass
		pan.position = Vector3(side * 0.52, 1.23, 0.2)
		booth.add_child(pan)
		for corner in [-1.0, 1.0]:
			var cord := _slab(booth, Vector3(0.012, 0.46, 0.012), Color("8a8f98"), Vector3(side * 0.52 + corner * 0.13, 1.46, 0.2), _material(Color("8a8f98"), 0.4, 0.8), rng, 0.0)
			cord.rotation.z = -corner * 0.28
		var rough := MeshInstance3D.new()
		rough.mesh = Lowpoly.rock(rng, Color("8d8479") if side < 0.0 else Color("7d8a96"), 0.3)
		rough.material_override = _material(Color.WHITE, 0.6)
		(rough.material_override as StandardMaterial3D).vertex_color_use_as_albedo = true
		rough.scale = Vector3.ONE * 0.09
		rough.position = Vector3(side * 0.52, 1.29, 0.2)
		booth.add_child(rough)
	## A lantern under the awning.
	var lamp := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 0.26, 0.18)
	lamp.mesh = box
	var glass := _material(RoomLook.glow(_biome, Color("ffb060")), 0.3)
	glass.emission_enabled = true
	glass.emission = glass.albedo_color
	glass.emission_energy_multiplier = 3.0
	lamp.material_override = glass
	lamp.position = Vector3(0.0, 2.25, 0.3)
	booth.add_child(lamp)
	_booth_light = OmniLight3D.new()
	_booth_light.light_color = RoomLook.lamp(_biome, Color("ffd49a"))
	_booth_light.light_energy = 1.6
	_booth_light.omni_range = 4.5
	_booth_light.position = Vector3(0, 2.0, 0.6)
	_booth_light.shadow_enabled = false
	booth.add_child(_booth_light)
	_glow(booth, "trade", DeepUi.ORE, Vector3(0, 1.5, 0.9), 4.0)
	_label(booth, "trade", "Trade", Vector3(0, 3.4, 0.2), DeepUi.ORE, "scales")
	parts["trade"] = booth

# --- what the room is told -----------------------------------------------------------------------

func set_hover(key: String) -> void:
	_hover = key

func set_offered(keys: Array) -> void:
	_offered = keys

func set_shut(keys: Array) -> void:
	## The stations with nothing for this player go dim and grey (the owner, November 17, 2026);
	## the screen says why when one is clicked.
	_shut = keys
	_relabel()

func set_waiting(keys: Array, why: String = "") -> void:
	## Stations shown before they open, greyed, `why` under their names (`_waiting`).
	_waiting = keys
	_waiting_why = why
	_relabel()

func _relabel() -> void:
	for key in _labels:
		## Its tag's block greys and its word dims (MineStage.FacetTag); a waiting one says when.
		var spot: Node3D = _labels[key]
		spot.set_meta("shut", _greyed(key))
		spot.set_meta("sub", _waiting_why if _waiting.has(key) else "")

func _greyed(key: String) -> bool:
	return _shut.has(key) or _waiting.has(key)

func is_shut(key: String) -> bool:
	return _shut.has(key)

func set_taken(choice: String) -> void:
	## The respite taken: that one stays warm; the others go quiet.
	_taken = choice

func name_spot(key: String) -> Node3D:
	## Where a thing's floating name hangs ("up", "wish", ...), so a tag about it can sit just
	## under its name rather than over it. Null for a thing this hall does not have.
	var spot: Variant = _labels.get(key, null)
	return spot if spot is Node3D and is_instance_valid(spot) else null

func wish_drawn(fx: Node3D, tier: int) -> float:
	## Something has gone down the well: the bucket goes down after it and comes back up with
	## the answer, as loud as it is. Returns how long until it breaks over the rim.
	if _well != null and is_instance_valid(_well):
		return _well.draw_up(fx, tier)
	return 0.0

func _process(delta: float) -> void:
	_clock += delta
	if _fire_light != null:
		## Slow and shallow (December 9, 2026, as the fight room's lights in chamber.gd).
		var flicker: float = sin(_clock * 2.3) * 0.6 + sin(_clock * 3.9 + 1.1) * 0.3 + sin(_clock * 6.1) * 0.1
		_fire_light.light_energy = (0.9 if _shut.has("rest") else (2.2 if _taken in ["", "rest"] else 1.4)) * (1.0 + 0.07 * flicker) * (1.3 if _hover == "rest" else 1.0)
	if _bench_lamp != null:
		_bench_lamp.light_energy = (2.4 if _hover == "appraise" else 1.6) * (1.0 if _taken in ["", "appraise"] else 0.5) * (0.35 if _shut.has("appraise") else 1.0)
	if _booth_light != null:
		## The booth is open whatever respite was taken: a trade is not the landing's action.
		_booth_light.light_energy = 2.4 if _hover == "trade" else (1.6 if _offered.has("trade") else 0.9)
	if _well != null and is_instance_valid(_well):
		_well.rest_light((0.3 if _shut.has("wish") else 0.9) if _hover == "wish" else (0.4 if _taken in ["", "wish"] and not _shut.has("wish") else 0.12))
	for key in _glows:
		var light: OmniLight3D = _glows[key]
		var on: bool = key == _hover and not _greyed(key)
		light.light_energy = move_toward(light.light_energy, 2.4 if on else (0.9 if _offered.has(key) else 0.15), delta * 10.0)
	for key in _beams:
		var beam: SpotLight3D = _beams[key]
		var lit: float = ((1.4 if _greyed(key) else 7.0) if key == _hover else (4.2 if _offered.has(key) else 0.8)) * float(BEAM_SCALE.get(key, 1.0))
		## A breath in it, so a thing waiting to be used is never quite still.
		beam.light_energy = move_toward(beam.light_energy, lit * (1.0 + 0.06 * sin(_clock * 1.7 + float(key.length()))), delta * 6.0)
	for key in _labels:
		var spot: Node3D = _labels[key]
		## Facet tags are opaque: one standing at rest is whole, not see-through, and the one
		## pointed at lifts and lights instead of only coming up a shade.
		## A station with nothing in it for this player stands named and greyed (the owner,
		## November 17, 2026: "stands dim"), not unnamed until pointed at: at full health the
		## fire had no tag while the other stations did (UI audit, December 9, 2026, lane P, P-q).
		var shown: float = 0.0 if names_hushed else (1.0 if key == _hover or _offered.has(key) or _waiting.has(key) or _shut.has(key) else 0.0)
		spot.set_meta("alpha", move_toward(float(spot.get_meta("alpha", 0.0)), shown, delta * 6.0))
		spot.set_meta("hot", key == _hover and not _greyed(key))
