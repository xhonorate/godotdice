extends SceneTree
## The dice's looks and blood's effects (November 10, 2026): every material resolves to a
## shipped look with no review switch left in the code, only blood bleeds, and a blood effect's
## layer is made when it plays and freed when it is done, for a reroll and for a kill alike.
## Headless: the dice draw nothing, but their effects keep their clocks.

const DiceView = preload("res://view/dice/dice_view.gd")
const BloodFx = preload("res://view/dice/blood_fx.gd")
const Style = preload("res://view/dice/dice_style.gd")
const Geometry = preload("res://view/dice/dice_geometry.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")

var checks: int = 0
var failures: Array = []

func _init() -> void:
	DeepSaveStore.override_directory = "user://test_dice_looks"
	_looks()
	_poster()
	await _blood_layers()
	_totals()
	print("Dice looks: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func _looks() -> void:
	for material in DeepDice.MATERIALS:
		var look: Dictionary = DiceView.look_of(str(material))
		check(not look.is_empty(), "%s has a shipped look" % material)
		check(bool(look.get("bleeds", false)) == (material == "blood"), "only blood bleeds (%s)" % material)
		check(int(look.get("look", 0)) >= 1 and int(look.get("look", 0)) <= 10 and Color(str(look.get("ink", ""))).a > 0.0, "%s names its drawing and its numerals' ink" % material)
	check(DiceView.look_of("").is_empty(), "a die made of nothing in particular keeps the plain look")
	## The owner's picks (December 3, 2026): white numerals ringed in ink on the diamond and the
	## opal only; Copper took Fool's Gold's place, and a save naming Fool's Gold reads as Copper.
	for material in Style.MATERIALS:
		check(Style.MATERIALS[material].has("ring") == (material in ["diamond", "opal"]), "only the diamond and the opal ring their numerals (%s)" % material)
	check(not DeepDice.MATERIALS.has("fools_gold") and DeepDice.MATERIALS.has("copper") and not DeepContent.material("copper").is_empty(), "Copper is a material and Fool's Gold is gone")
	var old_save: Dictionary = {"bowl": [{"id": "d", "material": "fools_gold"}], "run": {"players": [{"dice": [{"material": "fools_gold"}, {"material": "ruby"}]}]}}
	DeepSaveStore._rename_materials(old_save)
	check(old_save.bowl[0].material == "copper" and old_save.run.players[0].dice[0].material == "copper" and old_save.run.players[0].dice[1].material == "ruby", "a save's Fool's Gold dice read as Copper, wherever they lie")
	var shader: ShaderMaterial = Style.material_faces("D6", "ruby", Style.etched_tints(DeepDice.make("D6", "looks_ruby").faces, 6))
	check(int(shader.get_shader_parameter("face_count")) == 6 and int(shader.get_shader_parameter("look")) == 1, "a ruby d6 is drawn by the materials shader from its six planes")
	check(Style.material_faces("D6", "ruby", Style.etched_tints(DeepDice.make("D6", "looks_ruby2").faces, 6)) == shader, "and every plain ruby d6 shares that material")
	check(not shader.shader.code.contains("dFdxFine"), "nothing the Compatibility renderer lacks in the materials shader")
	var etched: Array = Style.etched_tints(DeepDice.make("D6", "looks_etch", {"etches": {0: "exploding"}}).faces, 6)
	check(etched[0].a > 0.0 and etched[1].a == 0.0, "an etched face keeps its tint over the material, a plain one shows the material")
	check(BloodFx.active("stream", 0.0) and BloodFx.active("thread", 0.0), "a reroll and a kill each have an effect")
	check(not BloodFx.active("stream", 10.0) and not BloodFx.active("thread", 10.0), "and both end")
	check(is_zero_approx(BloodFx.pulse("thread", float(BloodFx.SECONDS.thread))), "the vein pulse is back to nothing when the thread ends")

func _poster() -> void:
	## The Poster dice (the owner's pick, November 27, 2026): a plain die and a creature's are drawn
	## flat and rest square on, and since December 3, 2026 so does a die of a material; the d6 is rounded;
	## a face is colored per pixel from its plane with the crease between kinds; the throw has room.
	check(DiceView.tilt_for("D6") == DiceView.FLAT_TILT and DiceView.tilt_for("D8") == DiceView.FLAT_TILT_ROUND, "a flat die rests square on, tipped only about the horizontal")
	check(is_zero_approx(DiceView.FLAT_TILT.y) and is_zero_approx(DiceView.FLAT_TILT.z) and DiceView.FLAT_TILT.x < 0.0, "so a lip of the face below shows under the rolled face, and no side face")
	check(DiceView.tilt_for("D6", "ruby") == DiceView.FLAT_TILT and DiceView.tilt_for("D8", "glass") == DiceView.FLAT_TILT_ROUND, "a die of a material rests as a plain one does")
	var cube: float = DiceView.rest_extent("D6", DiceView.FLAT_TILT)
	check(cube > 1.3 and cube < 1.42, "a d6 at rest stands about 1.36 tall (%.3f)" % cube)
	check(DiceView.ROOM >= 1.5 and DiceView.FILL > 0.6 and DiceView.FILL < 0.75, "the throw has half a cell of room and a die at rest fills about two thirds of its cell")
	## The tumble's reach: a cube's corner (1) plus its hop (0.34), squashed 1.16 wide, inside the
	## half of the view its room gives it.
	var half: float = cube / DiceView.FILL * DiceView.ROOM * 0.5
	check(half > 1.16 + 0.34, "a thrown d6 never runs off its picture (%.2f of room for 1.50 of reach)" % half)
	check(DiceIcons.DIE_PALETTE.D6[0] == "f2ead8" and DiceIcons.DIE_PALETTE.D8[0] == "7fd6cf", "the d6 is the mockup's paper and the d8 its teal")
	## The rounded d6: every point inside the cube's planes, its faces still touching them.
	var rounded: ArrayMesh = Geometry.rounded("D6", DiceView.ROUND_RADIUS, DiceView.ROUND_BANDS)
	var points: PackedVector3Array = rounded.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var frames: Array = Geometry.solid("D6").surface_frames
	var inside: bool = true
	var touching: int = 0
	for frame in frames:
		var normal: Vector3 = frame.normal
		var offset: float = Vector3(frame.centre).dot(normal)
		var reach: float = -INF
		for point in points:
			reach = maxf(reach, point.dot(normal))
		inside = inside and reach <= offset + 0.001
		touching += 1 if absf(reach - offset) < 0.001 else 0
	check(inside and touching == 6, "the rounded d6 lies inside the cube and still touches every face's plane (%d)" % touching)
	check(rounded.surface_get_array_len(0) < 12000, "and stays a light mesh (%d vertices)" % rounded.surface_get_array_len(0))
	check(Geometry.rounded("D6", DiceView.ROUND_RADIUS, DiceView.ROUND_BANDS) == rounded, "it is made once and shared")
	_other_shapes()
	## The kinds the crease runs between.
	var magpie: Dictionary = DeepCreatures.make("MAGPIE", "looks_magpie", 1, 1).dice[0]
	var kinds: PackedFloat32Array = Style.groups_of(magpie.faces, 6, 6, true)
	check(kinds[0] != kinds[1] and kinds[0] == kinds[2], "an action die's faces are grouped by their move's kind (%s)" % str(kinds))
	var etched: Dictionary = DeepDice.make("D6", "looks_etched", {"etches": {0: "exploding"}})
	var plain_kinds: PackedFloat32Array = Style.groups_of(etched.faces, 6, 6, false)
	check(plain_kinds[0] != plain_kinds[1] and plain_kinds[1] == plain_kinds[2], "a plain die's etched face is a kind of its own, its plain faces one")
	check(Style.groups_of(DeepDice.make("D3", "looks_d3").faces, 9, 3, false)[5] == 99.0, "a d3's tips are a kind of their own")
	var faces: ShaderMaterial = Style.faces_material("D6", PackedColorArray([Color("f2ead8")]), PackedFloat32Array([0, 0, 0, 0, 0, 0]), frames)
	check(int(faces.get_shader_parameter("face_count")) == 6 and faces.shader.code.contains("crease"), "a d6's faces are found per pixel from its six planes, with the crease")
	var many: Array = Geometry.solid("D24").surface_frames
	check(int(Style.faces_material("D24", PackedColorArray([Color.WHITE]), PackedFloat32Array(), many).get_shader_parameter("face_count")) == 0, "a solid of more surfaces than the shader holds takes its colors from the mesh")
	check(not faces.shader.code.contains("dFdxFine"), "nothing the Compatibility renderer lacks")
	check(is_equal_approx(Style.edge_width(100.0, 1.5), 2.0 / 150.0) and is_equal_approx(Style.edge_width(20.0, 1.0), 1.0 / 20.0), "the edge is 2 px on the dock's die and never under a pixel")
	## A view knows which dice are flat.
	for case in [["", "D6", true], ["ruby", "D6", true], ["glass", "D8", true]]:
		var view := DiceView.new()
		view.configure(DeepDice.make(str(case[1]), "looks_flat", {"material": str(case[0])}), {}, false, false, Color.WHITE)
		check(bool(view.get("_flat")) == bool(case[2]), "a %s %s is %s" % [case[0] if not str(case[0]).is_empty() else "plain", case[1], "drawn flat" if case[2] else "drawn in its material"])
		view.free()
	var action := DiceView.new()
	action.configure(magpie, {}, false, false, Color.WHITE)
	check(bool(action.get("_flat")), "a creature's action die is drawn flat")
	action.free()

func _other_shapes() -> void:
	## The other dice in the Poster style (the owner's picks, December 7, 2026: A, 2A, 3A, 4B, 5A on
	## the review page 3VWHQYqUjp239WDuuHzw6B): every solid whose faces touch one sphere is rounded,
	## every face is written and fades by its angle, every numeral on a die is one height.
	for shape in ["D4", "D8", "D10", "D12", "D16", "D20"]:
		var radius: float = Style.round_radius(shape)
		var mesh: ArrayMesh = Style.solid_mesh(shape, PackedColorArray([Color.WHITE]))
		check(radius > 0.0 and mesh == Geometry.rounded(shape, radius, DiceView.ROUND_BANDS), "a %s is drawn rounded (%.3f) and its solid is shared" % [shape, radius])
		var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var frames: Array = Geometry.solid(shape).surface_frames
		var inside: bool = true
		var touching: int = 0
		for frame in frames:
			var normal: Vector3 = frame.normal
			var offset: float = Vector3(frame.centre).dot(normal)
			var reach: float = -INF
			for point in points:
				reach = maxf(reach, point.dot(normal))
			inside = inside and reach <= offset + 0.001
			touching += 1 if absf(reach - offset) < 0.001 else 0
		check(inside and touching == frames.size(), "the rounded %s lies inside its planes and touches all %d (%d)" % [shape, frames.size(), touching])
		check(points.size() < 20000, "and stays a light mesh (%s: %d vertices)" % [shape, points.size()])
		## Framed closer to stand as large as its sharp solid, and still clear of its picture's edge
		## mid-throw: its farthest corner, squashed 1.16 wide, plus the hop.
		var turn: Vector3 = DiceView.tilt_for(shape)
		var extent: float = DiceView.rest_extent(shape, turn)
		var closer: float = Style.rest_fill(shape, extent)
		var corner: float = 0.0
		for point in Geometry.solid(shape).vertices:
			corner = maxf(corner, point.length())
		var reach_all: float = corner * (1.0 - radius / Style._reach(shape)) + radius
		var half: float = extent / (DiceView.FILL * closer) * DiceView.ROOM * 0.5
		check(closer >= 1.0 and half > reach_all * 1.16 + 0.34, "a thrown %s stays on its picture (%.2f of room for %.2f of reach)" % [shape, half, reach_all * 1.16 + 0.34])
	for shape in ["D2", "D3", "D24", "D100"]:
		check(is_zero_approx(Style.round_radius(shape)) and is_equal_approx(Style.rest_fill(shape, 2.0), 1.0), "a %s stays sharp and framed as before" % shape)
	check(absf(Style.round_radius("D8") - DiceView.ROUND_RADIUS) < 0.001 and is_equal_approx(Style.rest_fill("D6", 1.36), 1.0), "the d8 rounds as far as the d6, and the d6 keeps its framing")
	check(Style.round_radius("D20") / Style._reach("D20") < Style.round_radius("D12") / Style._reach("D12") and Style.round_radius("D12") / Style._reach("D12") < Style.round_radius("D4") / Style._reach("D4"), "the d10 to d20 round less, leaving their faces room for larger numerals")
	## One height a die: a 9 as tall as a 19 on a d20, larger than its face alone gave it.
	var d20: Dictionary = Geometry.solid("D20").frames[0]
	check(is_equal_approx(Style.numeral_size(d20, "9", "D20", 20), Style.numeral_size(d20, "19", "D20", 20)), "a d20's 9 is cut as tall as its 19")
	var d6: Dictionary = Geometry.solid("D6").frames[0]
	check(Style.numeral_size(d6, "6", "D6", 6) > Style.numeral_size(d6, "12", "D6", 6), "a d6's numerals are sized one digit wide, a face worked past 9 smaller to fit")
	check(Style.numeral_size(d20, "17", "D20", 20, true) > Style.numeral_size(d20, "17", "D20", 20) and Style.numeral_size(d20, "17", "D20", 20) > float(d20.inradius) * 1.5 / (96.0 * 1.58), "a d20's numerals are cut larger than its face alone gives them, the phone's a touch more")
	## Every face written, fading by its angle.
	check(is_equal_approx(DiceView.numeral_strength(cos(-DiceView.FLAT_TILT.x)), 1.0) and is_equal_approx(DiceView.numeral_strength(cos(-DiceView.FLAT_TILT_ROUND.x)), 1.0), "the rolled face is written in full at rest")
	check(is_zero_approx(DiceView.numeral_strength(0.2)), "the d6's lip at rest (facing 0.2) is blank, as approved")
	var neighbour: float = DiceView.numeral_strength(0.78)
	check(neighbour > 0.75 and neighbour < 0.9, "a d20's neighbour at rest is written at about 80%% (%.2f)" % neighbour)
	var smooth: bool = true
	for step in range(1, 101):
		smooth = smooth and DiceView.numeral_strength(step / 100.0) >= DiceView.numeral_strength((step - 1) / 100.0) and DiceView.numeral_strength(step / 100.0) - DiceView.numeral_strength((step - 1) / 100.0) < 0.15
	check(smooth, "a numeral fades smoothly as its face turns, with nothing popping")
	## The d10's numeral in the middle of its face seen square on.
	var kite: Dictionary = Geometry.solid("D10").frames[0]
	var middle: Vector3 = Style.face_middle(kite)
	check(middle.normalized().is_equal_approx(Vector3(kite.normal)) and middle.distance_to(Vector3(kite.centre)) > 0.05, "a d10's numeral sits where its kite faces the middle, not at its corners' average")

func _die(material: String) -> Control:
	var view := DiceView.new()
	view.live = false
	view.size = Vector2(88, 88)
	root.add_child(view)
	var faces: Array = []
	for i in range(20):
		faces.append({"value": i + 1, "kind": "plain"})
	view.configure({"id": "b", "shape": "D20", "material": material, "faces": faces}, {"die_id": "b", "face": 19, "value": 20}, false, false, Color.WHITE)
	view.settle_immediately()
	return view

func _blood_layers() -> void:
	var blood: Control = _die("blood")
	var ruby: Control = _die("ruby")
	await process_frame
	var before: int = blood.get_child_count()
	blood.blood_reroll(Vector2(10, 10))
	check(blood.bleeding() and blood.get_child_count() == before + 1, "a rerolled blood die puts up its effect's layer")
	blood.blood_fed(Vector2(400, 20))
	check(blood.get_child_count() == before + 1, "a kill during a reroll's effect takes its place on the same layer")
	await create_timer(float(BloodFx.SECONDS.thread) + 0.4).timeout
	await process_frame
	check(not blood.bleeding() and blood.get_child_count() == before, "the layer is freed once the effect is done (%d children, %d before)" % [blood.get_child_count(), before])
	var ruby_before: int = ruby.get_child_count()
	ruby.blood_reroll(Vector2(10, 10))
	ruby.blood_fed(Vector2(10, 10))
	check(not ruby.bleeding() and ruby.get_child_count() == ruby_before, "a die that does not bleed plays nothing")
	blood.visible = false
	blood.blood_fed(Vector2(10, 10))
	check(not blood.bleeding(), "a blood die nobody can see (another seat's page) plays nothing")
	blood.visible = true
	blood.blood_fed(Vector2(10, 10))
	blood.queue_free()
	await process_frame
	check(not is_instance_valid(blood), "a die freed mid-effect takes its layer with it")
	ruby.queue_free()

func _totals() -> void:
	## P5 (November 21, 2026): a die whose count is not the number on the face it lies on keeps
	## that face and wears the count in a gold capsule; a plain roll and a Tally face wear none.
	var faces: Array = []
	for i in range(6):
		faces.append({"value": i + 1, "kind": "exploding" if i == 5 else "plain"})
	var die: Dictionary = {"id": "x", "shape": "D6", "faces": faces}
	var view := DiceView.new()
	view.live = false
	view.size = Vector2(100, 100)
	root.add_child(view)
	view.configure(die, {"die_id": "x", "face": 5, "value": 9, "kind": "exploding", "base": 6, "chain": [{"face": 2, "value": 3}]}, false, false, Color.WHITE)
	check(view.total_shown() == 9, "a 6 that went off onto a 3 wears its count, 9 (%d)" % view.total_shown())
	view.configure(die, {"die_id": "x", "face": 3, "value": 4, "kind": "plain", "rerolls": 1}, false, false, Color.WHITE)
	check(view.total_shown() == -1, "a plain 4 wears none")
	var doubled: Dictionary = die.duplicate(true)
	doubled.faces[2].kind = "doubled"
	view.configure(doubled, {"die_id": "x", "face": 2, "value": 6, "kind": "doubled", "rerolls": 2}, false, false, Color.WHITE)
	check(view.total_shown() == 6, "a Doubled 3 wears 6 (%d)" % view.total_shown())
	var tally: Dictionary = die.duplicate(true)
	tally.faces[1].kind = "tally"
	view.configure(tally, {"die_id": "x", "face": 1, "value": 5, "kind": "tally", "rerolls": 3}, false, false, Color.WHITE)
	check(view.total_shown() == -1, "a Tally face, recut to its count, wears none")
	view.free()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
