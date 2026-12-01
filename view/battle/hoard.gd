extends Node3D
## A Warden's hoard: three stone pedestals where it fell, a real stone turning over each under
## a beam of its grade's color. One is taken; the others go dark.
##
## In room space, at the arena, facing the party.

const Lowpoly = preload("res://view/battle/lowpoly.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const GemRock = preload("res://view/gems/gem_rock.gd")
const GemView = preload("res://view/gems/gem_view.gd")
const GeodeView = preload("res://view/gems/geode_view.gd")

const SPREAD := 2.6
## How tall a pedestal stands, to the top of its cap. Taller since review card R2 (it was 1.2):
## round 3 raised it to 2.0 / 3.35 to stand each stone in the middle of the open room, and the
## owner split the difference in round 4 (November 16, 2026). On the phone the even split puts
## the stones partly behind the cards, which the owner allowed: the cards carry the hoard there.
const RISE_DESK := 1.6
const RISE_PHONE := 2.3
## Where a stone turns over its cap, and the light just in front of it.
const STONE_OVER := 0.55
## How far below the floor a business starts as it comes up (`MineStage.set_business`): a
## taller pedestal rises that much further on its own, so its stone never shows over the
## floor before its column does.
const BURIED := 2.6

var _stands: Dictionary = {}
var _clock: float = 0.0
var _rise: float = RISE_DESK

func build(biome: Dictionary, stones: Array, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	## The poster look: the pedestals are the room's own rock, banded (room_look.gd).
	var rock: Material = load("res://view/battle/room_look.gd").cel(biome, "rock")
	_rise = RISE_PHONE if DeepUi.phone else RISE_DESK
	## What the columns stand above the old 1.2: buried that much deeper as they come up.
	var extra: float = maxf(0.0, _rise - 1.2)
	for index in range(stones.size()):
		var stone: Dictionary = stones[index]
		var x: float = (float(index) - float(stones.size() - 1) * 0.5) * SPREAD
		var stand := Node3D.new()
		stand.position = Vector3(x, 0, 0)
		add_child(stand)
		var column := MeshInstance3D.new()
		column.mesh = Lowpoly.column(rng, Color(biome.rock).lightened(0.2), 8, 0.42, _rise - 0.05)
		column.material_override = rock
		stand.add_child(column)
		var cap := MeshInstance3D.new()
		cap.mesh = Lowpoly.slab(Vector3(1.0, 0.12, 1.0), Color(biome.rock).lightened(0.3), rng, 0.02)
		cap.material_override = rock
		cap.position = Vector3(0, _rise, 0)
		stand.add_child(cap)
		## Its size class and its color, cut into the pedestal's face: all there is to see of a
		## raw stone, so it is shown without having to point at it, and the color is written out
		## rather than left to the rock's tint (an opal and a White stone look much alike, and a
		## color-blind eye gets nothing from the tint). The stage writes it over the pedestal's
		## face in 2D (see `MineStage.NAME_GROUP`), so it stays crisp on a window bigger than the
		## canvas the room is drawn at.
		var sealed_geode: bool = DeepStone.is_geode(stone)
		var size := Node3D.new()
		size.position = Vector3(0, _rise * 0.65, 0.47)
		## A read stone (every plain pedestal since November 2026) is named by its skill.
		size.set_meta("text", "Geode" if sealed_geode else (DeepUi.skill_name(stone) if bool(stone.get("appraised", false)) else DeepStone.raw_name(stone).trim_suffix(" stone")))
		size.set_meta("tone", Color("f1e6d2"))
		size.set_meta("font_size", 18)
		## Unsaid since November 2026: a card along the bottom of the room names each pedestal's
		## stone (descent_screen.gd `_hoard_card`), and the word showed through the card's glass.
		size.set_meta("alpha", 0.0)
		size.add_to_group("stage_name")
		stand.add_child(size)
		## A read stone's beam is its grade's color; the opal, still in its rock, shows only its
		## own: a grade color over an unopened stone would say what is inside it before the lens does.
		var read: bool = bool(stone.get("appraised", false))
		var tone: Color = DeepUi.tier_color(str(DeepStone.grade(stone).tier)) if read else GemMesh.tint(stone)
		if sealed_geode:
			## A Geode is a rock of its mine's, or of one color: its own glow, not a stone's.
			tone = load("res://view/gems/geode.gd").theme_tone(stone.geode)
		## Should the pedestal's name ever be said again, it is a Facet tag (MineStage.FacetTag):
		## its beam's color in the block, a gem (or a geode) for its mark.
		size.set_meta("tone", tone)
		size.set_meta("mark", "geode" if sealed_geode else "gem")
		var spinner := Node3D.new()
		spinner.position = Vector3(0, _rise + STONE_OVER, 0)
		stand.add_child(spinner)
		var gem: Node3D = null
		if sealed_geode:
			## Shut, and sealed: the workshop cracks it. In headless there is no 3D to cut.
			gem = Node3D.new() if DisplayServer.get_name() == "headless" else GeodeView.prop(stone.geode, tone)
			## As big as a stone in its rock on the next pedestal, measured the way a stone is
			## (across its box) rather than guessed: a round rock fills far more of its box.
			## A touch over, since a stone's rock is a loose clump that reads larger than its box.
			gem.scale = Vector3.ONE * 1.2 * GemView.ROCK_SPAN / _extent(gem)
			gem.position.y = 0.15
		else:
			gem = GemMesh.solid(stone)
			gem.scale = Vector3.ONE * 1.05 / float(gem.get_meta("extent", 1.0))
			gem.rotation = Vector3(deg_to_rad(-65), 0, 0)
		if not read and not sealed_geode:
			var chunks: Array = GemRock.chunks(stone)
			var rubble := GemRock.world_material()
			var seams := GemRock.world_seams(GemMesh.tint(stone))
			for chunk in chunks:
				var piece := MeshInstance3D.new()
				piece.mesh = chunk.mesh
				GemRock.dress(piece, rubble, seams)
				piece.position = chunk.position
				piece.rotation = chunk.rotation
				gem.add_child(piece)
			## The whole clump stands where the stone alone would, so the pedestals stay level.
			gem.scale *= GemView.ROCK_SPAN / GemRock.reach(chunks)
		spinner.add_child(gem)
		var beam := SpotLight3D.new()
		beam.light_color = tone
		beam.light_energy = 5.0
		beam.spot_range = 7.0
		beam.spot_angle = 14.0
		beam.light_volumetric_fog_energy = 4.0
		beam.shadow_enabled = false
		beam.position = Vector3(0, 6.0, 0.3)
		beam.rotation = Vector3(-PI * 0.5, 0, 0)
		stand.add_child(beam)
		var shine := OmniLight3D.new()
		shine.light_color = tone.lerp(Color("ffe2c4"), 0.45)
		shine.light_energy = 1.0
		shine.omni_range = 2.0
		shine.position = Vector3(0, _rise + STONE_OVER + 0.05, 0.6)
		shine.shadow_enabled = false
		stand.add_child(shine)
		_stands[str(stone.get("id", ""))] = {"stand": stand, "spinner": spinner, "beam": beam, "shine": shine, "hover": false, "phase": float(index) * 2.1, "out": false}
		if extra > 0.0 and DisplayServer.get_name() != "headless":
			## The stage brings the hoard up BURIED from under the floor in 0.75 s; each column
			## comes the rest of its way up with it.
			stand.position.y = - extra
			stand.create_tween().tween_property(stand, "position:y", 0.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

static func _extent(root: Node3D) -> float:
	## How far across a prop's meshes reach, corner to corner of the box round them all: the
	## same measure a cut stone keeps as its "extent".
	var box := AABB()
	var first: bool = true
	for child in root.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			var own: AABB = (child as MeshInstance3D).transform * (child as MeshInstance3D).mesh.get_aabb()
			box = own if first else box.merge(own)
			first = false
	return maxf(0.01, box.size.length()) if not first else 1.0

func spot(id: String) -> Node3D:
	return _stands[id].spinner if _stands.has(id) and is_instance_valid(_stands[id].spinner) else null

func set_hover(id: String, on: bool) -> void:
	if _stands.has(id):
		_stands[id].hover = on

func take(id: String) -> Node3D:
	## The chosen stone leaves its pedestal (for the stage to send to the bag); the other
	## pedestals' beams go out.
	var taken: Node3D = null
	for key in _stands:
		var entry: Dictionary = _stands[key]
		if key == id:
			var spinner: Node3D = entry.spinner
			## Where it stands in the space it is handed to, worked out locally so it holds even
			## before anything is on screen.
			var at: Transform3D = transform * entry.stand.transform * spinner.transform
			entry.stand.remove_child(spinner)
			get_parent().add_child(spinner)
			spinner.transform = at
			taken = spinner
		entry.out = true
		var beam: SpotLight3D = entry.beam
		var tween := beam.create_tween()
		tween.tween_property(beam, "light_energy", 0.0 if key != id else 0.0, 0.8)
	return taken

func collapse(fx: Node3D) -> float:
	## The hoard is taken: the pedestals sink back into the floor they rose from.
	if fx != null and is_instance_valid(fx):
		for key in _stands:
			fx.puff((_stands[key].stand as Node3D).global_position + Vector3(0, 0.6, 0.4), Color("8a7a66"), 10, 1.0, 1.6, 0.4)
	DeepAudio.play("crumble", {"volume": 0.7})
	## The names are written over the view, not cut into the stone: they go before the
	## pedestals sink, or they would be read through the floor.
	for spot in find_children("*", "Node3D", true, false):
		if spot.is_in_group("stage_name"):
			spot.set_meta("alpha", 0.0)
	var tween := create_tween()
	tween.tween_property(self, "position:y", position.y - BURIED - maxf(0.0, _rise - 1.2), 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
	return 0.8

func settle(chosen: String) -> void:
	## A hoard already chosen from, shown as it was left.
	if chosen.is_empty():
		return
	for key in _stands:
		var entry: Dictionary = _stands[key]
		entry.out = true
		(entry.beam as SpotLight3D).light_energy = 0.0
		if key == chosen and is_instance_valid(entry.spinner):
			entry.spinner.queue_free()

func _process(delta: float) -> void:
	_clock += delta
	for key in _stands:
		var entry: Dictionary = _stands[key]
		if not is_instance_valid(entry.spinner) or entry.spinner.get_parent() != entry.stand:
			continue
		var spinner: Node3D = entry.spinner
		spinner.rotation.y += delta * (1.2 if bool(entry.hover) else 0.5)
		spinner.position.y = _rise + STONE_OVER + sin(_clock * 1.4 + float(entry.phase)) * 0.06 + (0.12 if bool(entry.hover) else 0.0)
		spinner.scale = spinner.scale.lerp(Vector3.ONE * (1.2 if bool(entry.hover) else 1.0), clampf(delta * 8.0, 0.0, 1.0))
		(entry.shine as OmniLight3D).light_energy = (0.3 if bool(entry.out) else 1.0) * (2.0 if bool(entry.hover) else 1.0)
