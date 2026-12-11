extends SceneTree
## The ported visual keepers, headless: geometry is built, glyphs are known, nothing needs a screen.

const GemMesh = preload("res://view/gems/gem_mesh.gd")
const GemFlaws = preload("res://view/gems/gem_flaws.gd")
const GemView = preload("res://view/gems/gem_view.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const DiceGeometry = preload("res://view/dice/dice_geometry.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const FaceMarks = preload("res://view/dice/face_marks.gd")
const Biomes = preload("res://view/battle/biomes.gd")
const Chamber = preload("res://view/battle/chamber.gd")
const Lowpoly = preload("res://view/battle/lowpoly.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const EffectChips = preload("res://view/battle/effect_chips.gd")
const Tunnel = preload("res://view/battle/tunnel.gd")
const Mouth = preload("res://view/battle/mouth.gd")
const Rockfall = preload("res://view/battle/rockfall.gd")
const VeinFace = preload("res://view/battle/vein_face.gd")
const Stall = preload("res://view/battle/stall.gd")
const LiftHall = preload("res://view/battle/lift_hall.gd")
const Hoard = preload("res://view/battle/hoard.gd")
const GemRock = preload("res://view/gems/gem_rock.gd")
const Appraisal = preload("res://view/gems/appraisal.gd")
const Roster = preload("res://view/home/roster.gd")
const Plates = preload("res://view/ui/plates.gd")
const CutMarks = preload("res://view/gems/cut_marks.gd")

var checks: int = 0
var failures: Array = []

func _init() -> void:
	_test_gems()
	_test_rock()
	_test_appraisal_sheet()
	_test_dice()
	_test_face_marks()
	_test_pictographs()
	_test_rasteriser()
	_test_look()
	_test_effects()
	_test_plates()
	_test_cut_marks()
	_test_counts()
	_test_mine()
	_test_faces()
	print("View keepers: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _test_faces() -> void:
	## A delver has a face for every mood or for none, so no panel ever falls back to a stone
	## halfway through a fight, and each face is read from its mipmaps (drawn as small as a word).
	## The faces were switched off on November 7, 2026 (view/home/delvers_DISABLED/) until new
	## delver pictures come: every plate wears its Birthstone meanwhile.
	var drawn: Array = []
	for key in DeepContent.section("characters"):
		var faces: int = 0
		for mood in Roster.MOODS:
			var picture: Texture2D = Roster.face(str(key), str(mood))
			if picture == null:
				continue
			faces += 1
			check(picture.get_width() == picture.get_height() and picture.get_width() >= 256, "%s's %s face is square and large enough" % [key, mood])
			check(picture.get_image().has_mipmaps(), "%s's %s face is imported with mipmaps" % [key, mood])
		check(faces == 0 or faces == Roster.MOODS.size(), "%s has a face for every mood or for none (%d of %d)" % [key, faces, Roster.MOODS.size()])
		if faces > 0:
			drawn.append(str(key))
	check(Roster.face("NOBODY") == null, "a delver with no faces drawn has none")
	## What a delver's health says, as the plate wears it.
	check(Roster.resting_mood({"hp": 60, "max_hp": 60}) == "idle", "whole is idle")
	check(Roster.resting_mood({"hp": 29, "max_hp": 60}) == "bloodied", "under half is bloodied")
	check(Roster.resting_mood({"hp": 14, "max_hp": 60}) == "critical", "under a quarter is critical")
	check(Roster.resting_mood({"hp": 0, "max_hp": 60}) == "downed", "none left is down")
	check(Roster.resting_mood({"hp": 40, "max_hp": 60, "downed": true}) == "downed", "down is down whatever the bar says")
	## A plate keeps itself when its delver or mood changes: only the face is swapped.
	if drawn.size() >= 2:
		var plate = Roster.Portrait.new(drawn[0], Vector2(40, 40))
		var idle: Texture2D = plate._texture
		plate.mood = "wince"
		check(plate._texture == Roster.face(drawn[0], "wince") and plate._texture != idle, "a new mood swaps the face")
		plate.key = drawn[1]
		check(plate._texture == Roster.face(drawn[1], "wince"), "a new delver keeps the mood")
		plate.free()
	## A delver with no faces wears their Birthstone, whatever the mood.
	for key in DeepContent.section("characters"):
		if str(key) in drawn:
			continue
		var stand_in = Roster.Portrait.new(str(key), Vector2(40, 40))
		stand_in.mood = "wince"
		check(stand_in._texture == null and stand_in._thumb != null, "%s, with no faces drawn, wears their Birthstone on the plate" % key)
		stand_in.free()

func _test_gems() -> void:
	for key in ["STRIKE", "GUARD", "MEND", "HEX", "TITHE", "GLIMMER"]:
		var stone: Dictionary = DeepStone.make(key, 8, 2, 3, [], {}, key.to_lower())
		var mesh: ArrayMesh = GemMesh.build(stone)
		check(mesh != null and mesh.get_surface_count() == 1 and mesh.surface_get_array_len(0) > 30, "%s cuts to a real solid" % key)
		check(GemMesh.girdle(stone).size() >= 6, "%s has a girdle" % key)
		check(GemIcons.known(GemIcons.emblem(key)), "%s has an emblem" % key)
	for key in DeepContent.section("skills"):
		check(GemIcons.known(GemIcons.emblem(str(key))), "every skill has a known emblem: " + str(key))
	## No two skills share an emblem, and no Birthstone wears one a skill or another Birthstone
	## does: the mark is how a stone is told apart at a glance.
	var worn: Dictionary = {}
	for key in DeepContent.section("skills"):
		var mark: String = GemIcons.emblem(str(key))
		check(not worn.has(mark), "%s shares its emblem (%s) with %s" % [str(key), mark, str(worn.get(mark, ""))])
		worn[mark] = str(key)
	## Every Birthstone a delver can wear, their first and each one bought after it.
	var stones: int = 0
	for key in DeepContent.section("characters"):
		for stone_key in DeepContent.birthstone_keys(str(key)):
			var birthstone: Dictionary = DeepContent.birthstone_def(str(key), str(stone_key))
			if birthstone.is_empty():
				continue
			stones += 1
			var who: String = _stone_name(str(key), str(stone_key))
			var mark: String = str(birthstone.get("emblem", "gem"))
			check(GemIcons.known(mark), "%s's Birthstone has a known emblem (%s)" % [who, mark])
			check(not worn.has(mark), "%s's Birthstone shares its emblem (%s) with %s" % [who, mark, str(worn.get(mark, ""))])
			worn[mark] = who
	check(stones == 18, "all eighteen Birthstones were held to it: %d" % stones)
	## A delver's passive has a mark of its own too, on the tag on their slab (December 11, 2026).
	for key in DeepContent.section("characters"):
		var mark: String = str(DeepContent.character(str(key)).get("passive", {}).get("emblem", ""))
		check(not mark.is_empty() and GemIcons.known(mark), "%s's passive has a known emblem (%s)" % [str(key), mark])
		check(not worn.has(mark), "%s's passive shares its emblem (%s) with %s" % [str(key), mark, str(worn.get(mark, ""))])
		worn[mark] = "%s's passive" % str(key)
	## And a name no gem goes by: with the tag up the two can stand side by side.
	var names: Array = DeepContent.section("skills").values().map(func(skill: Variant) -> String: return str(skill.get("name", "")))
	for key in DeepContent.section("characters"):
		var named: String = str(DeepContent.character(str(key)).get("passive", {}).get("name", ""))
		check(not names.has(named), "%s's passive (%s) has no gem's name" % [str(key), named])
	## The marks those stones' ladders are drawn from: each comes as an outline for a die that
	## does not count yet and a solid for one that does, and the solid is the heavier of the two.
	for mark in ["die", "crown_die", "one_die", "even_die", "high_die", "patch"]:
		check(GemIcons.known(mark) and GemIcons.known(mark + "_solid"), "the ladder mark %s is drawn both ways" % mark)
		check(not GemIcons.hint(mark).is_empty() and not GemIcons.hint(mark + "_solid").is_empty(), "the ladder mark %s is explained both ways" % mark)
		check(_glyph_ink(mark) < _glyph_ink(mark + "_solid"), "%s is an outline and its solid is solid" % mark)
	for mark in ["scale3", "scale5", "total_window"]:
		check(GemIcons.known(mark) and not GemIcons.hint(mark).is_empty(), "the requirement mark %s is drawn and explained" % mark)
	check(_glyph_ink("scale3") != _glyph_ink("straight3") and _glyph_ink("scale5") != _glyph_ink("straight5"), "a scale is not drawn as a straight")
	for mark in ["lever", "pennant", "mask_happy", "mask_sad", "blade", "note", "moon"]:
		check(GemIcons.known(mark), "the mark %s is drawn" % mark)
	check(_glyph_ink("mask_happy") != _glyph_ink("mask_sad"), "the two masks are two drawings")
	check(GemMesh.color_key(DeepStone.make("HEX", 1, 0, 3)) == "VIOLET", "color comes from the skill")
	check(is_equal_approx(GemMesh.brilliance(5), 1.0) and is_equal_approx(GemMesh.brilliance(3), 0.6) and is_equal_approx(GemMesh.brilliance(0), 0.0), "the clarity ladder maps to brilliance")
	check(GemMesh.cut_rank(DeepStone.make("STRIKE", 1, 4, 3)) == 5 and GemMesh.cut_rank(DeepStone.make("STRIKE", 1, 0, 3)) == 1, "Cut 0..4 becomes the geometry's 1..5")
	check(GemMesh.flaw_count(DeepStone.make("STRIKE", 1, 0, 0, ["STAR", "SILK"])) == 2, "inclusions drawn are the ones carried")
	var poor: Dictionary = DeepStone.make("STRIKE", 1, 0, 3, [], {}, "a")
	var perfect: Dictionary = DeepStone.make("STRIKE", 1, 4, 3, [], {}, "a")
	check(GemMesh.girdle(poor) != GemMesh.girdle(perfect), "a Poor stone is cut differently from a Perfect one")
	var described: String = GemMesh.describe(DeepStone.make("BARRAGE", 14, 4, 5))
	check(described.contains("Perfect") and described.contains("Flawless") and described.contains("14 carats"), "describe speaks the new grades: " + described)
	check(GemView.thumbnail_key(poor) != GemView.thumbnail_key(perfect), "thumbnails are keyed by what renders")
	check(GemView.thumbnail_key(DeepStone.make("STRIKE", 1, 0, 3, ["SILK"])) != GemView.thumbnail_key(DeepStone.make("STRIKE", 1, 0, 3)), "inclusions change the thumbnail")
	## A picture smaller than glow can be drawn into never comes alive under the pointer: the
	## live view's renderer fails on every frame at that size (a Void rider, a daily socket).
	for edge in [16.0, 30.0, 32.0, 64.0]:
		var thumb = Thumbs.GemThumb.new(poor, edge)
		thumb.size = Vector2(edge, edge)
		check(thumb._roomy() == (edge >= GemView.GLOW_LEAST), "a %d px stone %s alive on hover" % [int(edge), "comes" if edge >= GemView.GLOW_LEAST else "never comes"])
		thumb.free()
	var material: StandardMaterial3D = GemMesh.body_material(perfect)
	check(material != null and material.albedo_color.a > 0.0, "a body material is made")
	check(GemMesh.fire_material(perfect) != null and GemMesh.etch_material(perfect) != null, "fire and etch materials are made")
	_test_inside()
	_test_cuts()
	_test_birthstone_finish()

func _stone_name(character_key: String, stone_key: String) -> String:
	## A Birthstone as a failure names it: the delver, and which of their stones if not the first.
	return character_key if stone_key.is_empty() else "%s (%s)" % [character_key, stone_key]

func _glyph_ink(glyph: String) -> float:
	## How much of its square a mark fills, at the size of a line of text.
	var image: Image = GemIcons.raster(glyph, 24)
	var total := 0.0
	for y in image.get_height():
		for x in image.get_width():
			total += image.get_pixel(x, y).a
	return total / float(image.get_width() * image.get_height())

func _outline_mark(shape: String) -> String:
	## An outline as three numbers: the face it covers and the box it sits in. Two cuts that
	## come out alike here are one outline under two names.
	var outline: PackedVector2Array = GemMesh.outline(shape)
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point in outline:
		low = low.min(point)
		high = high.max(point)
	return "%.2f|%.2f|%.2f" % [GemMesh.outline_area(shape), high.x - low.x, high.y - low.y]

func _test_cuts() -> void:
	## Every Birthstone is cut to a solid of its own. They used to borrow the nearest of the
	## six outlines, which put Ardor in a Red trilliant and Cadence in a Blue princess, so
	## what this guards is that no two of them — and none of them and one of the six — are
	## the same shape any more. A delver's later stones are held to it with their first.
	var shapes: Dictionary = {}
	## Every outline already spoken for: the six Colors', the opals' and the Transcendents'.
	var outlines: Dictionary = {}
	for taken in GemMesh.CUTS.values() + DeepContent.TRANSCENDENT_CUTS:
		outlines[_outline_mark(str(taken))] = str(taken)
	for pair in DeepContent.all_birthstones():
		var born: Dictionary = DeepStone.birthstone(str(pair[0]), str(pair[1]))
		if born.is_empty():
			continue
		var key: String = _stone_name(str(pair[0]), str(pair[1]))
		var shape: String = GemMesh.shape_of(born)
		check(GemMesh.STYLE_SHAPES.has(str(born.style)), "%s names a cut this can build: %s" % [key, born.style])
		check(not GemMesh.CUTS.values().has(shape), "%s is not wearing one of the six Colors' cuts" % key)
		check(not DeepContent.TRANSCENDENT_CUTS.has(shape), "%s is not wearing a Transcendent's cut" % key)
		check(not shapes.has(shape), "%s does not share its cut with %s" % [key, str(shapes.get(shape, ""))])
		shapes[shape] = key
		var mark: String = _outline_mark(shape)
		check(not outlines.has(mark), "%s's outline is not the %s under another name" % [key, str(outlines.get(mark, ""))])
		outlines[mark] = shape
		check(GemMesh.SHAPE_NAMES.has(shape) and GemMesh.EMBLEM_SPAN.has(shape), "%s's cut has a name and a size for its emblem" % key)
		var girdle: PackedVector2Array = GemMesh.girdle(born)
		check(girdle.size() >= 5, "%s has a girdle" % key)
		var reach := 0.0
		for point in girdle:
			reach = maxf(reach, point.length())
		check(reach > 0.55 and reach <= 1.0001, "%s is cut in unit space: %f" % [key, reach])
		## Every facet is drawn from the girdle towards the middle, so an outline may be
		## notched or lobed but the middle has to see all of it: a wall turned away is a fold.
		var outline: PackedVector2Array = GemMesh.outline(shape)
		var seen := true
		for index in outline.size():
			seen = seen and outline[index].cross(outline[(index + 1) % outline.size()]) > 0.0
		check(seen, "%s's outline faces the middle of the stone all the way round" % key)
		## And it is a real solid however badly it is cut: no facet without a face to it.
		for cut in [0, 4]:
			var cut_stone: Dictionary = born.duplicate(true)
			cut_stone.cut = cut
			var mesh: ArrayMesh = GemMesh.build(cut_stone)
			var sound: bool = mesh != null and mesh.get_surface_count() == 1 and mesh.surface_get_array_len(0) > 30
			if sound:
				for normal: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]:
					sound = sound and is_finite(normal.x) and is_finite(normal.y) and is_finite(normal.z) and normal.length() > 0.5
			check(sound, "%s cuts to a real solid at Cut %d" % [key, cut])
		check(GemMesh.etch_plate(born) != null and GemMesh.etch_material(born) != null, "%s has a face to carry its emblem" % key)
		check(GemMesh.describe(born).begins_with(str(born.name)), "%s is described by its own name" % key)
	check(shapes.size() == 18, "all eighteen Birthstones are cut differently")
	## Rue is a drop and Violet is a pear, and before this they were the same curve. The
	## briolette has to come to the sharper point or the two read as one stone.
	var drop: PackedVector2Array = GemMesh.outline("briolette")
	var pear: PackedVector2Array = GemMesh.outline("pear")
	check(_waist(drop) < _waist(pear), "a briolette tapers harder than a pear: %f vs %f" % [_waist(drop), _waist(pear)])
	## Both colors belong to the shell, with no internal dividing wall to cross the icon:
	## Cadence's and Puck's first stones, and every later stone that names a second hue.
	var blended: Array = []
	for pair in DeepContent.all_birthstones():
		var born: Dictionary = DeepStone.birthstone(str(pair[0]), str(pair[1]))
		if born.is_empty() or GemMesh.tint2(born).a <= 0.0:
			continue
		var key: String = _stone_name(str(pair[0]), str(pair[1]))
		blended.append(key)
		var front := GemMesh.body_material(born)
		var back := GemMesh.interior_material(born)
		## The one thing a blended stone may hold is what its cut grows in it, flake for flake.
		var flakes: int = int(GemMesh.envelope(born).get("flakes", 0))
		var held: ArrayMesh = GemMesh.inside(born)
		check(held == null if flakes == 0 else held != null and held.get_surface_count() == 1 and held.surface_get_array_len(0) == flakes * 6,
			"%s has no color wall inside its engraving" % key)
		check(front.albedo_texture is GradientTexture2D and back.albedo_texture is GradientTexture2D,
			"%s blends both shell faces" % key)
		var gradient: Gradient = front.albedo_texture.gradient
		var middle: Color = gradient.sample(0.5)
		check(not middle.is_equal_approx(gradient.sample(0.0)) and not middle.is_equal_approx(gradient.sample(1.0)),
			"%s has a blended middle, not a hard color split" % key)
		check(gradient.sample(0.25).is_equal_approx(back.albedo_texture.gradient.sample(0.25)),
			"%s keeps its color field when turned over" % key)
	check(blended.has("CADENCE") and blended.has("PUCK") and blended.size() > 2, "the two-colored Birthstones were found: %s" % str(blended))
	check(GemMesh.tint2(DeepStone.birthstone("ARDOR")).a <= 0.0, "a one-colored Birthstone names no second hue")
	## Florin's fool's gold and Vesper's pinprick flashes are both metal in the body, and two
	## of the later stones are named for what is caught in them: the pale blooms in Ill Omen's
	## snowflake obsidian and the red spots in Bloodroot's bloodstone.
	for pair in [["FLORIN", ""], ["VESPER", ""], ["VESPER", "ILL_OMEN"], ["RUE", "BLOODROOT"]]:
		var born: Dictionary = DeepStone.birthstone(str(pair[0]), str(pair[1]))
		check(str(born.get("variant", "")) == str(pair[1]) and int(GemMesh.envelope(born).get("flakes", 0)) > 0 and GemMesh.inside(born) != null,
			"%s carries what its words promise" % _stone_name(str(pair[0]), str(pair[1])))

func _test_birthstone_finish() -> void:
	## Each is drawn at its style's by-eye socket fit (GemMesh.STYLE_SCALE), never area-matched.
	var fitted: int = 0
	for pair in DeepContent.all_birthstones():
		var born := DeepStone.birthstone(str(pair[0]), str(pair[1]))
		if born.is_empty():
			continue
		fitted += 1
		var key: String = _stone_name(str(pair[0]), str(pair[1]))
		var reduction: float = float(GemMesh.STYLE_SCALE.get(str(born.get("style", "")), -1.0))
		check(int(born.carat) == 24 and reduction > 0.0 and is_equal_approx(GemMesh.span(born) / GemMesh.carat_span(24), reduction),
			"%s keeps 24 carats while fitting its socket" % key)
		check(reduction >= 0.70 and reduction <= 1.0, "%s's socket fit is in the range the sockets were set for: %f" % [key, reduction])
	check(fitted == 18, "all eighteen Birthstones have a socket fit: %d" % fitted)
	# Every front vertex has its reflected partner behind the thin girdle, at every Cut.
	for cut in 5:
		var vesper := DeepStone.birthstone("VESPER")
		vesper.cut = cut
		var vertices: PackedVector3Array = GemMesh.build(vesper).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var points := {}
		for point in vertices:
			points[point.snapped(Vector3.ONE * 0.0001)] = true
		var symmetric := true
		for point in vertices:
			var mirror := Vector3(point.x, point.y, -GemMesh.GIRDLE - point.z)
			symmetric = symmetric and points.has(mirror.snapped(Vector3.ONE * 0.0001))
		check(symmetric, "Vesper's back mirrors its front at Cut %d" % cut)
	# Flakes must remain inside the actual facets after the bodies become shallower.
	for key in ["FLORIN", "VESPER"]:
		var born := DeepStone.birthstone(key)
		var shell: Array = GemMesh.build(born).surface_get_arrays(0)
		var inside := GemMesh.inside(born)
		var contained := true
		var quadrants := [0, 0, 0, 0]
		var flakes: PackedVector3Array = inside.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point in flakes:
			var crossings := 0
			for face in range(0, shell[Mesh.ARRAY_VERTEX].size(), 3):
				if Geometry3D.ray_intersects_triangle(point, Vector3(0.391, 0.573, 0.721),
						shell[Mesh.ARRAY_VERTEX][face], shell[Mesh.ARRAY_VERTEX][face + 1], shell[Mesh.ARRAY_VERTEX][face + 2]) != null:
					crossings += 1
			contained = contained and crossings % 2 == 1
		for flake in range(0, flakes.size(), 6):
			var center := (flakes[flake] + flakes[flake + 1] + flakes[flake + 2]) / 3.0
			quadrants[(1 if center.x > 0.0 else 0) + (2 if center.y > 0.0 else 0)] += 1
		check(contained, "%s's flakes stay inside the cut solid" % key)
		if key == "FLORIN":
			check(int(quadrants.max()) - int(quadrants.min()) <= 3, "gold fills all four quarters evenly: %s" % str(quadrants))
			var metal: StandardMaterial3D = inside.surface_get_material(0)
			check(metal.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and metal.metallic > 0.5 and metal.roughness < 0.25,
				"gold flakes catch specular light")

func _waist(shape: PackedVector2Array) -> float:
	## How wide an outline still is a third of the way down from its point: the number that
	## says whether a taper is a taper.
	var widest := 0.0
	for point in shape:
		if point.y > 0.55 and point.y < 0.75:
			widest = maxf(widest, absf(point.x))
	return widest

func _test_inside() -> void:
	## What is frozen in a stone is cut as real geometry, and every inclusion is cut as the
	## thing it is named after. It was a darkened facet once, then one shape per class —
	## which still left all eight Pinpoints as one speck and all six Fractures as one
	## crack. Two inclusions with different words under them should not look alike, so the
	## test that matters is that no two KEYS in the pack come out the same.
	##
	## The stone and the slot are held fixed, so where a mark is placed and which way it
	## lies are identical for every key and the only thing that can differ is the drawing.
	var shapes: Dictionary = {}
	var zoned: int = 0
	for key in DeepContent.section("inclusions").keys():
		var stone: Dictionary = DeepStone.make("STRIKE", 8, 4, 2, [str(key)], {}, "inside")
		# Zoning is worn on the body, and a body says nothing until somebody has looked at
		# the stone — so the band only exists once it has been appraised.
		stone.appraised = true
		var mesh: ArrayMesh = GemMesh.inside(stone)
		## Zoning is the one inclusion with no geometry: it is a band of color grown
		## through the body, so it is a stop in the shell's gradient instead.
		if not GemFlaws.zone_color(str(key)).is_empty():
			zoned += 1
			check(mesh == null, "%s is worn by the body, not set inside it" % key)
			check(GemMesh.zone_colors(stone).size() == 1 and GemMesh.banded(stone),
				"%s puts a band of its color through the stone" % key)
			continue
		check(mesh != null and mesh.surface_get_array_len(0) > 0, "%s is cut into the stone" % key)
		var box: AABB = mesh.get_aabb()
		var mark := "%d|%s" % [mesh.surface_get_array_len(0), str(box.size.snapped(Vector3.ONE * 0.002))]
		check(not shapes.has(mark), "%s is not drawn as %s" % [key, str(shapes.get(mark, ""))])
		shapes[mark] = str(key)
		## And every last vertex of it stays in the crystal. A Lens used to be placed by
		## its centre with a margin that knew nothing of its radius, so half of one
		## regularly hung out through a facet; a mark now declares how far it reaches and
		## the stone says how much of that it has room for.
		var env: Dictionary = GemMesh.envelope(stone)
		var girdle: PackedVector2Array = env.outline
		var loose: Vector3 = Vector3.ZERO
		var out: int = 0
		for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if _held(girdle, env, point):
				continue
			out += 1
			loose = point
		check(out == 0, "%s stays inside the stone (%d vertices out, worst %s)" % [key, out, str(loose)])
	check(zoned == 6, "all six Zonings are worn rather than held")
	check(shapes.size() == DeepContent.section("inclusions").size() - zoned,
		"every other inclusion in the pack has a drawing of its own")
	## And a raw stone gives nothing away: no band, whatever it turns out to carry.
	var raw: Dictionary = DeepStone.make("STRIKE", 8, 4, 2, ["ZONING_RED"], {}, "raw")
	check(GemMesh.zone_colors(raw).is_empty(), "an unappraised stone shows no zoning")
	## Nothing inside a clean stone. A stone that carries no list at all — a lab preview,
	## a card built from a skill — still has to look as included as its Clarity says, so
	## there the classes come off the seed instead.
	check(GemMesh.inside(DeepStone.make("STRIKE", 8, 4, 5, [], {}, "clean")) == null, "a Flawless stone is empty inside")
	check(GemMesh.inside(DeepStone.make("STRIKE", 8, 4, 2, [], {}, "bathed")) == null, "a stone whose flaws were dissolved is empty inside")
	check(GemMesh.inside({"skill": "STRIKE", "carat": 8, "cut": 4, "clarity": 1, "id": "nolist"}) != null, "a stone with no list still looks as included as its Clarity says")
	## The six Seams are one family of emblem, so the color each replays has to be the thing
	## telling them apart — in the stone, not only in the tooltip. The whole body wears it, so
	## nothing is drawn inside for it: a Flawless Seam is as clean inside as any Flawless stone.
	var played: Dictionary = {}
	for key in DeepContent.section("skills"):
		var skill: Dictionary = DeepContent.skill(str(key))
		## The Rainbow Seam plays back every color, not one of its own: it is the Seams' Transcendent.
		if str(skill.get("color", "")) != "OPAL" or DeepContent.is_transcendent(str(key)):
			continue
		var opal: Dictionary = DeepStone.make(str(key), 14, 4, 4, [], {}, "opal")
		var color: Color = GemFlaws.seam_color(opal)
		var replays: bool = false
		for effect in skill.get("effects", []):
			replays = replays or (effect is Dictionary and str(effect.get("kind", "")) == "replay_color")
		if not replays:
			check(color.a <= 0.0, "%s is an opal but not a Seam, so it plays back no color" % key)
			continue
		check(color.a > 0.0, "%s plays back a color" % key)
		check(GemMesh.inside(DeepStone.make(str(key), 14, 4, 5, [], {}, "clean")) == null, "a Flawless %s carries no streak inside" % key)
		for other in played:
			check(not GemMesh.tint(opal).is_equal_approx(played[other]), "%s is not washed the same color as %s" % [key, other])
		played[key] = GemMesh.tint(opal)
	check(played.size() == 6, "all six Seams wear a color of their own")

func _test_rock() -> void:
	## A raw stone comes in a crust of rock, the largest chunk last, the same every time.
	var counts: Dictionary = {}
	for index in range(40):
		var stone: Dictionary = DeepStone.make("STRIKE", 8, 2, 3, [], {}, "rock%d" % index)
		var built: Array = GemRock.chunks(stone)
		counts[built.size()] = true
		check(built.size() == GemRock.chunk_count(stone), "a stone's rock has as many chunks as it says")
		var last: float = float(built[built.size() - 1].radius)
		check(built.slice(0, built.size() - 1).all(func(c: Dictionary) -> bool: return float(c.radius) < last), "the last chunk off is the largest")
		check(built.all(func(c: Dictionary) -> bool: return (c.mesh as ArrayMesh).get_surface_count() == 2), "every chunk has its rock and its seams")
		check(GemRock.reach(built) >= 1.0 and GemRock.reach(built) <= GemRock.reach(GemRock.layout(stone)) + 0.001, "the clump reaches past the stone and no further than its layout allows")
	check(counts.has(6) and counts.has(7), "some stones are crusted in six chunks and some in seven")
	var raw: Dictionary = DeepStone.make("BARRAGE", 11, 1, 2, ["STAR"], {}, "same")
	check(str(GemRock.layout(raw)) == str(GemRock.layout(raw.duplicate(true))), "the same stone always gets the same rock")
	## A raw stone looks no bigger or clearer than its class, and keeps its Star to itself.
	var view: Control = GemView.new()
	view.configure(raw)
	check(view.sealed(), "a raw stone is drawn sealed, in its rock")
	check(view.call("_carat") == DeepStone.shown_carat(raw) and view.call("_carat") != 11, "a raw stone is drawn at its class's size, not its own")
	check(is_equal_approx(view.call("_brilliance"), GemView.SEALED_BRILLIANCE), "a raw stone throws an ordinary stone's light")
	check(view.tooltip_text == GemView.UNAPPRAISED_TEXT, "a raw stone's picture says nothing about its cut or clarity")
	view.free()
	var thumb := Thumbs.GemThumb.new(raw, 64)
	check(not thumb.glint, "a raw stone with a Star does not glint")
	thumb.free()
	var known: Dictionary = raw.duplicate(true)
	known.appraised = true
	var known_thumb := Thumbs.GemThumb.new(known, 64)
	check(known_thumb.glint, "an appraised stone with a Star does")
	known_thumb.free()
	## The stone that comes alive under the pointer takes its photograph's place (December 9, 2026):
	## it stands as large as the lifted photograph and the picture keeps redrawing until it has faded
	## all the way in, so the photograph never stays drawn under it. (A stand-in for the live view:
	## headless, none is made.)
	var hovered := Thumbs.GemThumb.new(known.duplicate(true), 96)
	hovered.glint = false
	hovered.size = Vector2(96, 96)
	var stand_in := Control.new()
	stand_in.size = Vector2(96, 96)
	stand_in.modulate.a = 0.4
	hovered.add_child(stand_in)
	hovered.set("_live", stand_in)
	hovered.set("_hovering", true)
	hovered.set("_hover", 1.0)
	hovered.set("_texture", ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8)))
	hovered.set("_fade", 1.0)
	hovered.call("_process", 0.016)
	check(hovered.is_processing() and stand_in.scale.is_equal_approx(Vector2.ONE * 1.07) and stand_in.pivot_offset.is_equal_approx(Vector2(48, 48)), "a stone coming alive stands as large as its lifted photograph and is watched until it has faded in")
	stand_in.modulate.a = 1.0
	hovered.call("_process", 0.016)
	check(not hovered.is_processing(), "and once it has, the picture rests (the photograph drawn out under it)")
	hovered.free()

func _test_appraisal_sheet() -> void:
	## The appraisal reads a stone out line by line: name, the three C's, anything frozen
	## inside one at a time, grade, worth, and the comparison when there is a kept stone.
	var found: Dictionary = DeepStone.make("BARRAGE", 14, 3, 1, ["STAR", "FEATHER"], {}, "found")
	found.appraised = true
	var kept: Dictionary = DeepStone.make("BARRAGE", 9, 4, 3, [], {}, "kept")
	kept.appraised = true
	var sheet = Appraisal.Sheet.new(found, kept)
	check(sheet.parts() == ["name", "carat", "cut", "clarity", "inclusions", "inclusion:0", "inclusion:1", "grade", "worth", "compare"], "the lines are read in order: %s" % str(sheet.parts()))
	sheet.free()
	var plain: Dictionary = DeepStone.make("GUARD", 3, 0, 4, [], {}, "plain")
	var alone = Appraisal.Sheet.new(plain)
	check(alone.parts() == ["name", "carat", "cut", "clarity", "grade", "worth"], "a clean stone with nothing to weigh it against has no inclusions and no comparison: %s" % str(alone.parts()))
	alone.free()

func _test_dice() -> void:
	for shape in ["D4", "D6", "D8", "D10", "D12", "D20"]:
		var solid: Dictionary = DiceGeometry.solid(shape)
		check(solid.frames.size() == int(DeepDice.SHAPES[shape]), "%s has %d faces (%d)" % [shape, int(DeepDice.SHAPES[shape]), solid.frames.size()])
		var colors := PackedColorArray()
		for _i in range(solid.frames.size()):
			colors.append(Color.WHITE)
		check(DiceGeometry.mesh(shape, colors) != null, "%s builds a mesh" % shape)
	for key in DeepContent.section("dice"):
		var palette: Dictionary = DiceIcons.palette(str(key))
		check(palette.has("body") and palette.has("edge"), "every die has a palette: " + str(key))
	check(DiceIcons.face_text(6, "wild") == "★" and DiceIcons.face_text(4, "plain") == "4" and DiceIcons.face_text(0, "blank") == "", "special faces have marks")
	## A die handed to the inspector before it joins the tree must still take the mouse.
	var turnable: Control = load("res://view/dice/dice_view.gd").new()
	turnable.enable_interaction()
	## The tree is not running yet while a test script starts, so ready it by hand.
	turnable._ready()
	check(turnable.mouse_filter == Control.MOUSE_FILTER_STOP, "an inspected die keeps the mouse after joining the tree, so it can be turned")
	turnable.free()
	var plain: Control = load("res://view/dice/dice_view.gd").new()
	plain._ready()
	check(plain.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a die in a tray lets clicks through")
	plain.free()
	var shifted_view: Control = load("res://view/dice/dice_view.gd").new()
	shifted_view._ready()
	var d8: Dictionary = DeepContent.die("D8")
	var before_shift: Dictionary = {"die_id": "puck_d8", "face": 1, "value": 2, "kind": "plain", "rerolls": 0, "turn_tag": "1"}
	shifted_view.configure(d8, before_shift, false, false, Color.WHITE)
	var shifted_roll: Dictionary = before_shift.duplicate(true)
	shifted_roll.value = 7
	shifted_roll.flipped = true
	shifted_view.configure(d8, shifted_roll, false, false, Color.WHITE)
	check(int(shifted_view._face_index) == 6 and str(shifted_view._roll_token).contains("#shift:7"), "a parity shift animates the d8 toward the updated face")
	shifted_view.free()

func _ink(image: Image, from: Vector2i = Vector2i.ZERO, to: Vector2i = Vector2i(-1, -1)) -> int:
	## How many pixels of a mask are mostly ink, inside [from, to).
	var end: Vector2i = image.get_size() if to.x < 0 else to
	var count: int = 0
	for y in range(from.y, end.y):
		for x in range(from.x, end.x):
			if image.get_pixel(x, y).a > 0.5:
				count += 1
	return count

func _test_face_marks() -> void:
	## A creature's action die wears a mark a face. Every base and every modifier draws
	## something, and a composed mark is its base with the modifier cut into the corner.
	const EDGE := 48
	var plain: Dictionary = {}
	for name in FaceMarks.BASES + FaceMarks.MODIFIERS:
		var image: Image = FaceMarks.raster(str(name), EDGE)
		plain[name] = image
		check(FaceMarks.known(str(name)), "face mark %s is drawn" % name)
		check(_ink(image) > EDGE * EDGE / 30, "face mark %s puts down ink (%d px)" % [name, _ink(image)])
	var corner := Vector2i(EDGE * 6 / 10, EDGE * 6 / 10)
	for base in FaceMarks.BASES:
		for modifier in FaceMarks.MODIFIERS:
			var mark: String = "%s__%s" % [base, modifier]
			var composed: Image = FaceMarks.raster(mark, EDGE)
			var apart: int = 0
			for y in range(EDGE):
				for x in range(EDGE):
					if absf(composed.get_pixel(x, y).a - (plain[base] as Image).get_pixel(x, y).a) > 0.5:
						apart += 1
			check(apart > EDGE * EDGE / 40, "%s differs from %s alone (%d px)" % [mark, base, apart])
			check(_ink(composed, corner) > 0, "%s has its modifier in the lower right corner" % mark)
	check(FaceMarks.parts("shield__m_kept") == ["shield", "m_kept"] and FaceMarks.parts("heart") == ["heart", ""], "a mark splits into base and modifier")
	check(not FaceMarks.known("snare_e"), "an alternative the owner passed over is not drawn")
	var baked: Texture2D = FaceMarks.texture("f_sword__m_x3")
	check(baked != null and baked.get_width() == FaceMarks.EDGE and baked.get_image().has_mipmaps(), "a face mark bakes at %d px with mipmaps" % FaceMarks.EDGE)
	check(FaceMarks.texture("f_sword__m_x3") == baked, "a face mark is baked once and kept")
	## A creature die with marks: colored by its moves, no numerals, no readout, recut when a
	## face changes move; a player's die is untouched.
	var moves: Array = [["f_sword", "attack"], ["shield__m_kept", "guard"], ["snare_d", "meddle"], ["heart__m_raise", "mend"], ["call_b", "ready"], ["hourglass", "dud"]]
	var creature: Dictionary = DeepDice.make("D6", "beast_d6")
	for index in range(6):
		creature.faces[index].move = "move_%d" % index
		creature.faces[index].mark = str(moves[index][0])
		creature.faces[index].move_kind = str(moves[index][1])
	var DiceViewScript: GDScript = load("res://view/dice/dice_view.gd")
	check(DiceViewScript.is_marked(creature) and not DiceViewScript.is_marked(DeepDice.make("D6", "mine")), "a die whose faces carry marks is an action die; a player's is not")
	check(DiceViewScript.move_tint(creature.faces[0], 0) == Color("d72d47") and DiceViewScript.move_tint(creature.faces[1], 1) == Color("2c6ae8").lightened(0.06), "an action die's faces are colored by their move's kind")
	check(DiceViewScript.mark_ink(creature.faces[5]) == Color("9aa3b8") and DiceViewScript.mark_ink(creature.faces[0]) == Color("f5e9c8"), "a dud's mark is slate, every other ivory")
	var view: Control = DiceViewScript.new()
	view._ready()
	view.configure(creature, {"die_id": "beast_d6", "face": 2, "value": 3}, false, false, Color.WHITE)
	check(bool(view._marked) and not view._readout.visible, "a creature die builds as an action die, with no number written over it")
	var cut: String = str(view._signature)
	var etched: Dictionary = creature.duplicate(true)
	etched.faces[2].mark = "f_sword__m_x2"
	etched.faces[2].move_kind = "attack"
	view.configure(etched, {"die_id": "beast_d6", "face": 2, "value": 3}, false, false, Color.WHITE)
	check(str(view._signature) != cut, "a face re-etched to another move recuts the die")
	## The engraving itself, on a stand-in for the solid the headless run does not build.
	view._pivot = Node3D.new()
	view._engrave(etched.faces)
	check(view._marks.size() == 12 and view._marks[1].texture == FaceMarks.texture("f_sword") and view._marks[0].modulate.a < 1.0, "each face gets its mark and a shadow under it")
	view._pivot.free()
	var d12: Dictionary = DeepDice.make("D12", "plain_d12")
	view.configure(d12, {"die_id": "plain_d12", "face": 0, "value": 1}, false, false, Color.WHITE)
	check(not bool(view._marked), "the same view handed a player's die goes back to numerals")
	view.free()

func _test_pictographs() -> void:
	for key in DeepContent.section("skills"):
		var trigger: Dictionary = DeepContent.skill(str(key)).get("trigger", {"kind": "always"})
		for step in range(5):
			var described: Dictionary = DeepPatterns.describe(trigger, step)
			check(GemIcons.known(DiceIcons.glyph_for(described)), "%s at step %d draws with a known glyph (%s)" % [str(key), step, DiceIcons.glyph_for(described)])
			var strip: Dictionary = DiceIcons.strip(described)
			check(strip.has("faces") and strip.has("lead"), "a strip is made for " + str(key))
	var pair: Dictionary = DiceIcons.strip(DeepPatterns.describe({"kind": "pair", "ladder": [5, 4, 3, 2, 1]}, 0))
	check(pair.faces.size() == 2 and int(pair.faces[0][0]) == 5, "a Poor pair strip shows two fives: %s" % str(pair.faces))
	var run: Dictionary = DiceIcons.strip(DeepPatterns.describe({"kind": "straight", "ladder": [5, 5, 4, 4, 3]}, 4))
	check(run.faces.size() == 3, "a Perfect straight strip shows three dice")
	var texture: ImageTexture = GemIcons.texture("pair", 32)
	check(texture != null and texture.get_width() == 32, "glyphs rasterise headless")

func _coverage_reference(glyph: String, edge: int) -> PackedFloat32Array:
	## The rasteriser as it was first written: every pixel point-tested against every shape,
	## in order. Slow, obviously right, and what the fast one must agree with. Sampled on the
	## same four-by-four grid the fast one fills, so any difference is a real one.
	var shapes: Array = GemIcons._shapes(glyph)
	var out := PackedFloat32Array()
	out.resize(edge * edge)
	var step := 1.0 / float(edge)
	for y in edge:
		for x in edge:
			var covered := 0
			for sy in 4:
				for sx in 4:
					var point := Vector2((float(x) + (float(sx) + 0.5) / 4.0) * step, (float(y) + (float(sy) + 0.5) / 4.0) * step)
					var inside := false
					for shape in shapes:
						var hit: bool
						if shape.has("circle"):
							hit = point.distance_to(Vector2(shape.circle[0], shape.circle[1])) <= float(shape.circle[2])
						else:
							hit = Geometry2D.is_point_in_polygon(point, shape.poly)
						if hit:
							inside = shape.op == "add"
					if inside:
						covered += 1
			out[y * edge + x] = float(covered) / 16.0
	return out

func _test_rasteriser() -> void:
	for glyph in ["pair", "sword", "rose", "coin", "shield", "heart", "pick", "die", "straight4", "skull"]:
		var edge := 24
		var reference := _coverage_reference(glyph, edge)
		var image: Image = GemIcons.texture(glyph, edge).get_image()
		check(image.get_width() == edge and image.get_height() == edge, "%s bakes at the size asked for" % glyph)
		var error := 0.0
		for y in edge:
			for x in edge:
				error += absf(image.get_pixel(x, y).a - reference[y * edge + x])
		error /= float(edge * edge)
		check(error < 0.01, "the fast rasteriser agrees with the reference on %s (mean error %.4f)" % [glyph, error])
	for glyph in ["ore", "loupe", "gem", "pick", "lift", "descend", "bag", "die", "person", "party", "crown", "map", "anvil", "chest",
			"book", "arch", "question", "star", "check", "cross_out", "flame", "stairs", "stun", "drop", "lock_open", "ladder", "play", "wifi", "lantern", "gear", "flag", "door"]:
		check(GemIcons.known(glyph), "the interface mark %s is drawn" % glyph)
	for kind in DeepUi.CHAMBER_GLYPHS:
		check(GemIcons.known(str(DeepUi.CHAMBER_GLYPHS[kind])), "chamber kind %s has a known mark" % kind)
	## Every oddity card has a drawn mark, and a card that is a room of its own wears that
	## room's mark, so the chart and the room never disagree.
	for key in DeepContent.section("oddities"):
		var mark: String = str(DeepUi.ODDITY_GLYPHS.get(str(key), ""))
		check(GemIcons.known(mark), "the oddity %s has a drawn mark (%s)" % [str(key), mark])
		var room: String = str(DeepContent.oddity(str(key)).get("room", ""))
		if not room.is_empty():
			check(mark == str(DeepUi.CHAMBER_GLYPHS.get(room, "")), "the %s card wears its room's mark" % str(key))
	## No two oddities share a mark, none borrows another room's, and none is one of the marks
	## the chart gives a room it cannot see yet, since an entered oddity shows its mark there.
	## (A vug and a vat are kinds only an old save still holds.)
	var glints: Array = load("res://view/run/shaft_map.gd").GLINT_GLYPHS.values()
	var marked: Dictionary = {}
	for key in DeepContent.section("oddities"):
		var mark: String = str(DeepUi.ODDITY_GLYPHS.get(str(key), ""))
		check(not marked.has(mark), "the oddities %s and %s share the mark %s" % [str(marked.get(mark, "")), str(key), mark])
		marked[mark] = str(key)
		var room: String = str(DeepContent.oddity(str(key)).get("room", ""))
		for kind in DeepUi.CHAMBER_GLYPHS:
			if kind != room and not kind in ["vug", "vat"]:
				check(mark != str(DeepUi.CHAMBER_GLYPHS[kind]), "the oddity %s does not wear the %s room's mark" % [str(key), kind])
		check(not glints.has(mark), "the oddity %s does not wear a chart glint (%s)" % [str(key), mark])
	## The daily dig's cards: each drawn, and no two of one kind with the same mark.
	var marks_by_kind: Dictionary = {}
	for key in DeepEconomy.daily_modifiers():
		var mod: Dictionary = DeepEconomy.daily_mod(str(key))
		var glyph: String = str(mod.get("glyph", ""))
		check(GemIcons.known(glyph), "the daily card %s is drawn with a known mark (%s)" % [str(key), glyph])
		var kind: String = str(mod.get("kind", ""))
		check(not marks_by_kind.get(kind, []).has(glyph), "no two %s cards share the mark %s" % [kind, glyph])
		if not marks_by_kind.has(kind):
			marks_by_kind[kind] = []
		marks_by_kind[kind].append(glyph)
	check(GemIcons.baked_size(13.0) == 16 and GemIcons.baked_size(200.0) == 128, "glyph requests snap to the baked sizes")

func _test_look() -> void:
	var seen: Dictionary = {}
	for depth in range(1, 41):
		for kind in ["fight", "elite", "warden"]:
			var biome: Dictionary = Biomes.for_depth(str(DeepContent.mines_in_order()[depth % DeepContent.mines_in_order().size()]), depth, kind)
			seen[str(biome.family)] = true
			check(Biomes.exists(str(biome.id)), "depth %d resolves to a biome" % depth)
			check(biome.rock is Color and biome.key is Color and biome.accent is Color and biome.lights is Array and not biome.lights.is_empty(), "biome colors resolve at depth %d" % depth)
			check(float(biome.fog_density) > 0.0 and float(biome.vol_density) > 0.0, "a room at depth %d has air" % depth)
			if kind == "warden":
				check(biome.props.has("pillars"), "a Warden's hall has pillars")
	check(seen.size() == Biomes.BIOMES.size(), "the mines between them pass through every biome (%d of %d)" % [seen.size(), Biomes.BIOMES.size()])
	check(Biomes.for_depth("QUARRY", 3).id == Biomes.for_depth("QUARRY", 3).id, "a depth is always the same biome")
	for key in Biomes.names():
		for particle in Biomes.written(str(key)).particles:
			check(particle in ["dust", "motes", "drips", "sparkles", "spores", "embers", "ash", "void"], "%s drifts known particles (%s)" % [key, particle])
	## Every mine deepens past each of its Wardens into a stretch of its own rock.
	for mine in DeepContent.mines_in_order():
		var stretches: Array = DeepContent.mine(str(mine)).get("biomes", [])
		check(stretches.size() == 3 and stretches.all(func(b: Variant) -> bool: return Biomes.exists(str(b))), "%s has three stretches of rock: %s" % [mine, str(stretches)])
		var families: Array = stretches.map(func(b: Variant) -> String: return str(Biomes.written(str(b)).family))
		check(families.count(families[0]) == families.size(), "%s keeps to one family of rock: %s" % [mine, str(families)])
	check(Biomes.phase_for("QUARRY", 3) == 0 and Biomes.phase_for("QUARRY", 9) == 1 and Biomes.phase_for("QUARRY", 14) == 2 and Biomes.phase_for("QUARRY", 16) == 2, "the Quarry deepens past its Wardens at 8 and 12")
	check(Biomes.phase_for("QUARRY", 9, [9, 12, 16]) == 0 and Biomes.phase_for("QUARRY", 10, [9, 12, 16]) == 1, "a run reads its own Wardens, wherever they stand")
	check(Biomes.for_depth("QUARRY", 14).id == "galleries_quartz" and Biomes.for_depth("QUARRY", 14).family == "galleries", "past the second Warden, the Quarry is the Quartz Cut")
	check(Biomes.band_for("RIFT", 9) == "rift_shattered" and Biomes.band_for("RIFT", 25) == "rift", "the Rift turns over every eight floors")
	## Every room builds without a screen, and the same seed builds the same room.
	for depth in [2, 6, 8, 10, 14, 18, 22, 24, 30]:
		var biome: Dictionary = Biomes.for_depth(DeepContent.starter_mine(), depth, "warden" if depth in [8, 24] else "fight")
		var room: Node3D = Chamber.new()
		root.add_child(room)
		room.build(biome, depth)
		check(room.get_child_count() > 10, "the %s room at depth %d has something in it (%d)" % [str(biome.id), depth, room.get_child_count()])
		check(room.environment() is Environment, "the %s room has air to breathe" % str(biome.id))
		room.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var boulder: ArrayMesh = Lowpoly.rock(rng, Color.WHITE)
	check(boulder.get_surface_count() == 1 and boulder.surface_get_array_len(0) == 60, "a boulder is twenty flat facets")
	var spike: ArrayMesh = Lowpoly.spike(rng, Color.WHITE, 5)
	var arrays: Array = spike.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var middle := Vector3.ZERO
	for v in verts:
		middle += v
	middle /= float(verts.size())
	var outward := true
	for i in range(0, verts.size(), 3):
		var centre: Vector3 = (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
		## The emitted winding must agree with the stored normal: Godot's front face is clockwise.
		var wound: Vector3 = (verts[i + 2] - verts[i]).cross(verts[i + 1] - verts[i])
		if normals[i].dot(centre - middle) < 0.0 or wound.dot(normals[i]) < 0.0:
			outward = false
	check(outward, "a spike's facets face out of it")
	check(Thumbs.gem_key(DeepStone.make("STRIKE", 3, 1, 3, [], {}, "a")) != Thumbs.gem_key(DeepStone.make("STRIKE", 3, 1, 3, [], {}, "b")), "two stones of one skill are photographed apart")
	check(Thumbs.request("x", "gem", {}, func(_t: Texture2D) -> void: pass ) == null, "with no screen there is no photographer, and asking is harmless")


func _test_cut_marks() -> void:
	## The gem sheet's review (December 2, 2026, db `gemsheet1`): only a number Cut made better
	## than a Poor stone's is marked (a cost counts when it falls), every rung of a Cut ladder
	## says its number, and every gem whose damage lands more than once is known and says per what.
	var ember: Dictionary = DeepContent.skill("EMBER")
	var poor: String = CutMarks.stone_text(DeepStone.make("EMBER", 5, 0, 2, [], {}, "e0"))
	var keen: String = CutMarks.stone_text(DeepStone.make("EMBER", 5, 3, 2, [], {}, "e3"))
	check(not poor.contains(CutMarks.OPEN), "a Poor Ember marks nothing: %s" % poor)
	check(keen.contains(CutMarks.OPEN + "hit" + CutMarks.SEP + "4" + CutMarks.CLOSE), "a Keen Ember marks its 4: %s" % keen)
	var wager: String = CutMarks.stone_text(DeepStone.make("WAGER", 5, 2, 2, [], {}, "w2"))
	check(wager.contains(CutMarks.OPEN + "cost" + CutMarks.SEP + "40"), "a Good Wager's lower cost is Cut's work: %s" % wager)
	var plain: String = CutMarks.stone_text(DeepStone.make("EMBER", 5, 3, 2, [], {}, "e3")).replace(CutMarks.OPEN + "hit" + CutMarks.SEP, "").replace(CutMarks.CLOSE, "")
	check(plain == DeepStone.text(DeepStone.make("EMBER", 5, 3, 2, [], {}, "e3")), "the marked text reads as DeepStone.text once its marks are gone: %s" % plain)
	check(CutMarks.ladder_key(ember) == "hit" and CutMarks.ladder_key(DeepContent.skill("CROSSCUT")).is_empty(), "Ember's ladder shows its damage; Crosscut's has no number to show")
	check(CutMarks.rung_words(DeepContent.skill("GRUDGE"), "share", 65) == "65%", "Grudge's rung reads as a share")
	for key in DeepContent.section("skills"):
		var skill: Dictionary = DeepContent.skill(str(key))
		var stone: Dictionary = DeepStone.make(str(key), 5, 2, 2, [], {}, "m_" + str(key))
		if CutMarks.multi_hit(stone):
			check(not str(skill.get("hit_per", "")).is_empty(), "%s hits more than once, so its content says per what (hit_per)" % str(key))
		elif skill.has("hit_per"):
			check(false, "%s carries hit_per but lands one hit" % str(key))
	check(CutMarks.multi_hit(DeepStone.make("BARRAGE", 5, 2, 2, [], {}, "b")) and not CutMarks.multi_hit(DeepStone.make("CROSSCUT", 5, 2, 2, [], {}, "c")), "Barrage hits per die; Crosscut lands one hit")
	## The pills beside the name (December 2, 2026): read from the effects, none on a plain gem.
	var named: Callable = func(key: String, clarity: int = 2) -> Array:
		return CutMarks.traits(DeepStone.make(key, 5, 2, clarity, [], {}, "t_" + key)).map(func(t: Dictionary) -> String: return str(t.name))
	check(named.call("CROSSCUT").is_empty(), "a gem that hits once, on one target, wears no pill: %s" % str(named.call("CROSSCUT")))
	check(named.call("EMBER") == ["Multi-hit"], "Ember is Multi-hit: %s" % str(named.call("EMBER")))
	check(named.call("CLEAVE") == ["Splash"], "Cleave splashes: %s" % str(named.call("CLEAVE")))
	check(named.call("STRIKE").is_empty() and named.call("STRIKE", DeepContent.clarities().size() - 1) == ["Splash"], "a Strike splashes only once its Flawless line says so: %s" % str(named.call("STRIKE", DeepContent.clarities().size() - 1)))
	for key in ["BLOODLETTING", "STAKE", "PRELUDE", "DOUBLE_DOWN"]:
		check(named.call(key).has("Next gem"), "%s works on the next gem" % key)
	check(named.call("HONE").has("Grows") and named.call("HARDENING").has("Grows"), "Hone and Hardening grow")
	check(str(CutMarks.traits(DeepStone.make("HONE", 5, 2, 2, [], {}, "h"))[0].words).contains("run"), "Hone grows for the run")

func _test_plates() -> void:
	## A gem's plate: a growth gem says how far it has come, and a hand that merely misses the
	## trigger "Fizzles" with no more words than that (its trigger is already on the plate).
	var hone: Dictionary = DeepStone.make("HONE", 3, 1, 3, [], {}, "hone")
	var strike: Dictionary = DeepStone.make("STRIKE", 3, 1, 3, [], {}, "strike")
	check(Plates.is_growth(hone) and not Plates.is_growth(strike), "Hone grows with its firings; Strike does not")
	var hand: Array = [{"die_id": "d1", "value": 4}, {"die_id": "d2", "value": 4}]
	var dice: Array = [{"id": "d1", "shape": "D6"}, {"id": "d2", "shape": "D6"}]
	var cut: int = int(DeepStone.effective(hone, {}).cut_step)
	var trigger: Dictionary = DeepStone.skill_of(hone).get("trigger", {})
	var plain: Dictionary = {"socket": 0, "active": false, "reason": DeepPatterns.words(trigger, cut), "dice": [], "trigger": DeepPatterns.describe(trigger, cut)}
	var box: Control = Plates.gem(hone, {"run_fires": 3}, hand, plain, dice)
	root.add_child(box)
	var said: Array = box.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(said.has("Fired 3 times this run."), "a growth gem's plate says how often it has fired: %s" % str(said))
	check(said.has("Fizzles") and not said.any(func(t: String) -> bool: return t.begins_with("Stays dark")), "a hand that merely misses the trigger fizzles, in one word: %s" % str(said))
	box.free()
	var buried: Dictionary = plain.duplicate()
	buried.reason = "The socket is buried."
	box = Plates.gem(strike, {"run_fires": 3}, hand, buried, dice)
	root.add_child(box)
	said = box.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(said.has("Fizzles: The socket is buried."), "a fizzle for any other reason says the reason: %s" % str(said))
	check(not said.any(func(t: String) -> bool: return t.begins_with("Fired")), "a gem that does not grow wears no count")
	box.free()

func _test_counts() -> void:
	## F8 (round 3): the figure over a socket is the plain total; the plate says how it splits.
	var three: Dictionary = {"effects": [{"kind": "damage", "amount": 8, "raw": 8}, {"kind": "damage", "amount": 8, "raw": 8}, {"kind": "damage", "amount": 8, "raw": 8}]}
	check(str(Plates.badge(three)[0]) == "24", "three blows of 8 wear the plain total over the socket: %s" % str(Plates.badge(three)[0]))
	check(str(Plates.outcome(three)[0][0]) == "24 damage (3 × 8)", "and the plate says how it lands: %s" % str(Plates.outcome(three)[0][0]))
	var mixed: Dictionary = {"effects": [{"kind": "damage", "amount": 8, "raw": 8}, {"kind": "damage", "amount": 5, "raw": 5}]}
	check(str(Plates.badge(mixed)[0]) == "13" and str(Plates.outcome(mixed)[0][0]) == "13 damage (2 blows)", "uneven blows: %s / %s" % [str(Plates.badge(mixed)[0]), str(Plates.outcome(mixed)[0][0])])
	## X11 (round 3): every Flawless multiplier is one more box of the count, not a chip flown in:
	## the carat box keeps the weight's ×2, the gold box the clarity's ×1.5 and a line's own ×2.
	var plate: Control = load("res://view/battle/tally.gd").new()
	root.add_child(plate)
	plate.show_sum({"kind": "damage", "base": 4, "link": {}, "amount": 36, "adds": [],
		"mults": [{"what": "carat", "x": 2.0, "weight": 5.0}, {"what": "clarity", "x": 1.5}, {"what": "flawless", "x": 2.0}]})
	var mult: Label = plate.get("_mult_label")
	var gold: Label = plate.get("_flawless_label")
	check(mult != null and mult.text == "2", "the carat box holds the weight alone: %s" % (mult.text if mult != null else "none"))
	check(gold != null and gold.text == "3", "the Flawless box holds the clarity's ×1.5 and the line's ×2: %s" % (gold.text if gold != null else "none"))
	plate.free()
	plate = load("res://view/battle/tally.gd").new()
	root.add_child(plate)
	plate.show_sum({"kind": "damage", "base": 4, "link": {}, "amount": 8, "adds": [], "mults": [{"what": "carat", "x": 2.0, "weight": 5.0}]})
	check(plate.get("_flawless_box") == null, "a stone that is not Flawless has no gold box")
	plate.free()

func _test_effects() -> void:
	## Every lasting effect a unit can carry is shown, and shown the right way round.
	var unit: Dictionary = {"statuses": {"poison": 3, "stun": 1, "curse": 2, "ward": 99, "retain": 5, "charged": 120, "marked": 10, "regeneration": 6, "spikes": 4, "dulled": 5}, "block": 5, "buried": [0], "clouded": [1, 2],
		"stolen_dice": 1, "granted_rerolls": 2, "amplify": 1.5, "nullify_next": true, "quality_bonus": 20, "sparkle": 3,
		"run_mods": {"shrine": "pair"}}
	var chips: Array = EffectChips.for_player(unit, {"phase": "planning"})
	var keys: Array = chips.map(func(c: Dictionary) -> String: return str(c.key))
	for key in ["block", "poison", "stun", "curse", "buried", "clouded", "stolen", "gifts", "amplify", "nullify", "quality", "sparkle", "shrine", "ward", "retain", "charged", "marked", "regeneration", "spikes", "dulled"]:
		check(keys.has(key), "a player's %s is shown" % key)
	for chip in chips:
		check(not str(chip.text).is_empty() and not str(chip.title).is_empty(), "the %s chip says what it does" % str(chip.key))
		if str(chip.key) in ["poison", "stun", "curse", "buried", "stolen", "nullify"]:
			check(not bool(chip.good), "%s counts against the player" % str(chip.key))
	var foe: Dictionary = {"statuses": {"poison": 2, "combo_breaker": 1, "ward": 1, "retain": 5, "marked": 3, "regeneration": 2, "spikes": 4}, "block": 3, "dread_turns": 1, "stolen_dice": 1, "stolen_gold": 4, "gimmick": "steal_gold"}
	var foe_chips: Array = EffectChips.for_enemy(foe)
	var foe_keys: Array = foe_chips.map(func(c: Dictionary) -> String: return str(c.key))
	for key in ["block", "poison", "combo_breaker", "dread", "bound", "gold", "ward", "retain", "marked", "regeneration", "spikes"]:
		check(foe_keys.has(key), "a creature's %s is shown" % key)
	check(foe_keys.has("trait_steal_gold"), "a creature's trick is shown as a trait chip")
	## Combo Breaker counts down (3, 2, 1): the chip says the turns left and wears them as a bar.
	for chip in foe_chips:
		if str(chip.key) == "combo_breaker":
			check(str(chip.value) == "1" and int(chip.turns) == 1 and str(chip.text).ends_with("cannot land on it this turn.") and str(chip.text).contains("broke free"), "the Combo Breaker chip says how long it holds: %s · %s" % [str(chip.value), str(chip.text)])
		if str(chip.key) == "retain":
			check(not str(chip.text).contains("Maximum"), "Retain has no cap any more: %s" % str(chip.text))
	check(EffectChips.COUNTS_DOWN.has("combo_breaker"), "Combo Breaker wears the turns bar")
	## Flawless lights up in effect text in the Peerless gold, as Resonance does in its rainbow,
	## and the Clarity words say what Flawless gives (the owner, November 5).
	check(DeepUi.EFFECT_KEYWORDS.has("flawless") and DeepUi.EFFECT_KEYWORDS.flawless.color == DeepUi.TIER_colorS.PEERLESS, "Flawless is a keyword in the Peerless gold")
	var inspector = load("res://view/inspect/inspector.gd").new()
	check(inspector._clarity_words(5) == "Rings for three times the Resonance and gains a unique Flawless ability.", "the Flawless clarity's words: %s" % inspector._clarity_words(5))
	inspector.free()
	## The deeper creatures' states have chips of their own.
	var deep: Dictionary = {"key": "THE_PRISMARCH", "statuses": {"strength": 3}, "block": 0, "burrowed": true, "absorb": ["RED", "BLUE"], "reflect": 50, "mirror": 1,
		"charging": {"turns": 1, "name": "Lance", "guard_pct": 50, "store": true, "stored": 12},
		"empowered": 100, "rally_bonus": 2, "swell": 4, "held_gems": [{}], "turns_acted": 1, "echo_of": "CAVE_TICK", "remembered": "sturdy",
		## Since the action-dice rework the Prismarch is not written Steadfast: the fight gives it the trait.
		"traits": {"steadfast": true}}
	var deep_chips: Array = EffectChips.for_enemy(deep)
	var deep_keys: Array = deep_chips.map(func(c: Dictionary) -> String: return str(c.key))
	for key in ["burrowed", "absorb", "reflect", "mirror", "strength", "charging", "empowered", "rally", "swell", "held_gems", "echo", "remembered", "trait_steadfast", "trait_shielded_by_escorts"]:
		check(deep_keys.has(key), "a deep creature's %s is shown" % key)
	check(deep_chips.any(func(c: Dictionary) -> bool: return str(c.key) == "remembered" and str(c.text).contains("Sturdy")), "a Remembered trait is named as the player reads it")
	## A Magpie now flees by a face (Snatch etches Flee); the Flee trait (leaving after so many
	## actions) is still the sim's, given here by the fight.
	var leaving: Array = EffectChips.for_enemy({"key": "GLINT_MAGPIE", "statuses": {}, "block": 0, "turns_acted": 1, "traits": {"flee": 3}}).map(func(c: Dictionary) -> String: return str(c.key))
	check(leaving.has("fleeing") and not leaving.has("trait_flee"), "a fleeing Magpie shows its countdown, once: %s" % str(leaving))
	for status in ["festering", "scorched", "burn", "dread"]:
		var afflicted: Array = EffectChips.for_player({"statuses": {status: 2}, "hand": [], "rail": []})
		check(afflicted.any(func(c: Dictionary) -> bool: return str(c.key) == status and not bool(c.good)), "%s on a player is shown and counts against them" % status)
	for chip in foe_chips:
		if str(chip.key) == "poison":
			check(bool(chip.good), "poison on a creature is good news for the party")
	for key in DeepContent.section("creatures"):
		var gimmick: String = str(DeepContent.creature(str(key)).get("gimmick", ""))
		if not gimmick.is_empty():
			check(EffectChips.GIMMICKS.has(gimmick) and GemIcons.known(str(EffectChips.GIMMICKS[gimmick][0])), "the %s trick is explained with a known mark" % gimmick)
		## Every trait a creature can carry, in any of its phases, is explained with a known mark.
		var def: Dictionary = DeepContent.creature(str(key))
		var carried: Dictionary = def.get("traits", {}).duplicate()
		for phase in def.get("phases", []):
			carried.merge(phase.get("traits", {}))
		for trait_key in carried:
			var chip: Dictionary = EffectChips.trait_entry(str(trait_key), carried[trait_key])
			check(not str(chip.text).is_empty() and GemIcons.known(str(chip.glyph)), "the %s trait of %s is explained with a known mark" % [trait_key, key])
	## Jagged wears a mark of its own (December 9, 2026): not Thorns', Spikes', Dread's, a
	## Caltrop's or any gem's.
	var jagged: String = str(EffectChips.trait_entry("jagged", 1).glyph)
	var thorns: Array = EffectChips.for_player({"statuses": {"thorns": 2}, "hand": [], "rail": []}).filter(func(c: Dictionary) -> bool: return str(c.key) == "thorns")
	var others: Array = [str(EffectChips.TRAITS.spikes[0]), "caltrop", "thorn", str(thorns[0].glyph) if not thorns.is_empty() else "thorn_wreath"]
	check(GemIcons.known(jagged) and not others.has(jagged), "Jagged's mark (%s) is none of Thorns', Spikes' or Dread's: %s" % [jagged, str(others)])
	check(not DeepContent.section("skills").keys().any(func(k: Variant) -> bool: return GemIcons.emblem(str(k)) == jagged), "and no gem wears it")
	var enrage: int = int(DeepContent.constant("enrage_turn", 7))
	check(EffectChips.for_battle({"turn": 1}).is_empty(), "a fresh fight has no fight-wide effects")
	check(EffectChips.for_battle({"turn": enrage - 1}).size() == 1 and str(EffectChips.for_battle({"turn": enrage - 1})[0].key) == "enrage_soon", "enrage is warned of before it lands")
	check(str(EffectChips.for_battle({"turn": enrage + 1})[0].key) == "enrage", "enrage shows once it has landed")

func _test_mine() -> void:
	## The rooms are joined by tunnels that fit them exactly: every mouth is cut to the
	## portal's arch, every tunnel starts on the far wall's plane and ends on the next room's
	## entrance, and a stub and the rest of its tunnel meet on one shared ring.
	var mine: String = DeepContent.starter_mine()
	check(Chamber.exit_xs(1) == [0.0] and Chamber.exit_xs(2).size() == 2 and Chamber.exit_xs(3).size() == 3, "one to three mouths stand across the far wall")
	for count in [1, 2, 3]:
		var biome: Dictionary = Biomes.for_depth(mine, 6, "fight")
		var room: Node3D = Chamber.new()
		root.add_child(room)
		room.build(biome, 60 + count, count, 2.5)
		check(room.exits.size() == count, "a room built for %d ways on has %d mouths" % [count, room.exits.size()])
		var stubs: int = 0
		for way in room.exits:
			var stub: Node3D = way.stub
			if stub != null and is_instance_valid(stub):
				stubs += 1
				check(stub.cap != null, "a stub is capped out of sight")
			var start: Vector3 = stub.point_at(Tunnel.WALL_GAP)
			check(absf(start.z - (Chamber.Z_FAR - 0.05)) < 0.02 and absf(start.x - float(way.x)) < 0.01, "a tunnel's walls begin just behind the far wall, in its mouth")
			var heading: Vector3 = stub.heading_at(Tunnel.WALL_GAP)
			check(heading.dot(Vector3.FORWARD) > 0.999, "a tunnel leaves its room square to the far wall")
			check(room.trail_distance(float(way.x), Chamber.Z_FAR + 1.0) < 0.1 and absf(room.ground(float(way.x), Chamber.Z_FAR + 1.0)) < 0.01, "a trail runs level to every mouth")
			## The rest of the tunnel, built as a walk would build it.
			var ahead: Dictionary = Biomes.for_depth(mine, 7, "fight")
			var rest: Node3D = Tunnel.new()
			root.add_child(rest)
			rest.build(biome, ahead, way.points, int(way.seed), Tunnel.STUB, INF, false)
			var entrance: Vector3 = Vector3(way.origin) + Vector3(0, 0, Chamber.Z_NEAR)
			var rings: Array = Tunnel.ring_distances(rest.length)
			var last: Vector3 = rest.point_at(float(rings.back()))
			check(last.z < entrance.z and last.distance_to(entrance) < 0.1, "a tunnel's walls run just into the next room's entrance (%s vs %s)" % [last, entrance])
			check(rest.heading_at(rest.length - Tunnel.WALL_GAP).dot(Vector3.FORWARD) > 0.999, "a tunnel enters the next room square to it")
			check(absf(float(Vector3(way.origin).y) + 2.5) < 0.001, "the next room stands lower: the shaft goes down")
			check(Tunnel.ring_distances(rest.length).has(minf(Tunnel.STUB, rest.length - Tunnel.WALL_GAP)), "the stub's last ring is one of the tunnel's own")
			check(rest.get_child_count() >= 2, "the rest of the tunnel has walls and a floor")
			rest.free()
		check(stubs == count, "every mouth holds a stub")
		## The mouths ahead are sealed and opened again.
		var fall: Node3D = Rockfall.new()
		room.add_child(fall)
		fall.build(Color(biome.rock), 5)
		fall.rest()
		check(fall.get_child_count() == Rockfall.COUNT and fall.get_children().all(func(n: Node) -> bool: return (n as Node3D).visible), "a rockfall comes to rest filling its mouth")
		var mouth: Node3D = Mouth.new()
		room.add_child(mouth)
		mouth.configure({"kind": "fight", "color": Color.RED, "glyph": "sword", "voters": [Color.WHITE, Color.BLUE], "mine": true})
		mouth.set_state("open")
		check(mouth.state == "open", "a mouth opens")
		room.free()
	## What a room is for stands in it, built from what the run says is there.
	var biome: Dictionary = Biomes.for_depth(mine, 5, "fight")
	var spots: Array = []
	for i in range(6):
		spots.append({"index": i, "glint": ["bright", "glint", "dull"][i % 3]})
	var face: Node3D = VeinFace.new()
	root.add_child(face)
	face.build(biome, spots, 3, false)
	check(range(6).all(func(i: int) -> bool: return face.spot_node(i) != null), "a vein has six spots to strike")
	face.hollow(2, Color.RED)
	check(face.is_taken(2) and not face.is_taken(1), "a struck spot is a hole, the rest are whole")
	face.free()
	## The key rock's keystone comes out of the rock a step a swing (playtest, December 9, 2026):
	## mostly under its crust at the swing that cracks it, more of it bare with every swing, and
	## what the state says waits for a pick still on its way down.
	var key_spots: Array = spots.duplicate(true)
	key_spots[4] = {"index": 4, "glint": "key"}
	var keyed: Node3D = VeinFace.new()
	root.add_child(keyed)
	keyed.build(biome, key_spots, 3, false)
	var marks: GDScript = load("res://view/run/keystone_marks.gd")
	keyed.crack(4, marks.texture("QUARRY", "held", 128), marks.image("QUARRY", "held", 128))
	var crusts: Array = [keyed.crust_left(4)]
	for share in [0.34, 0.67]:
		keyed.expose(4, share, true)
		crusts.append(keyed.crust_left(4))
	check(crusts[0] >= 10 and crusts[0] > crusts[1] and crusts[1] > crusts[2] and crusts[2] > 0, "a cracked keystone starts mostly crusted over and loses crust each swing: %s" % str(crusts))
	keyed.hold(4)
	keyed.expose(4, 0.9)
	check(keyed.crust_left(4) == crusts[2], "a swing still in the air knocks nothing off yet")
	keyed.strike(4, null, true)
	check(keyed.crust_left(4) < crusts[2] and absf(keyed.exposed(4) - 0.9) < 0.001, "and the blow that lands does")
	keyed.hold(4)
	keyed.hollow(4, Color.WHITE)
	check(not keyed.is_taken(4), "the last swing frees it only as the pick lands")
	keyed.strike(4, null, true)
	check(keyed.is_taken(4), "and then it is out of the rock")
	keyed.free()
	## The altar's drum stands behind its tipped face: no part of it comes up through the star
	## (playtest, December 9, 2026: the drum's front edge stood out of the face under the crystal).
	var altar: Node3D = load("res://view/battle/altar.gd").new()
	root.add_child(altar)
	altar.build(67, Color(biome.rock))
	var drum: MeshInstance3D = null
	for child in altar.get_children():
		if child is MeshInstance3D and drum == null:
			drum = child
	var tipped: Node3D = altar.get("_face")
	var through: int = 0
	var deepest: float = -INF
	for corner in drum.mesh.get_faces():
		var on_face: Vector3 = tipped.transform.affine_inverse() * (drum.transform * corner)
		deepest = maxf(deepest, on_face.y)
		if on_face.y > -0.22 and Vector2(on_face.x, on_face.z).length() < 1.55:
			through += 1
	check(drum != null and through == 0, "no corner of the altar's drum stands inside or in front of its face (%d did; nearest %.2f from the face, its back at -0.22)" % [through, deepest])
	altar.free()
	## A motherlode: the six and three to five rich seams besides, laid out so that the party
	## sees every seam past every other rock, whatever the seed, on the room's own floor. A
	## plain vein's six keep clear of one another the same way.
	var floor_room: Node3D = Chamber.new()
	root.add_child(floor_room)
	floor_room.build(biome, 91, 2, 2.5)
	var ground: Callable = func(x: float, z: float) -> float: return floor_room.ground(x, z)
	var hidden: Array = []
	var seams: Array = VeinFace.LODE.slice(6)
	for seed in range(1, 25):
		var lode: Array = spots.duplicate(true)
		if seed % 4 != 0:
			for _extra in range(3 + seed % 3):
				lode.append({"index": lode.size(), "glint": "rich"})
		var rich_face: Node3D = VeinFace.new()
		root.add_child(rich_face)
		rich_face.position = Chamber.ARENA + Vector3(0, 0, -0.8)
		rich_face.build(biome, lode, seed * 7 + 17, false, ground)
		var laid: Array = rich_face.layout()
		check(rich_face.spot_node(lode.size() - 1) != null and laid.size() == lode.size(), "a rock for every spot (%d)" % lode.size())
		if lode.size() > 6:
			check(laid.slice(0, 6) == VeinFace.LODE.slice(0, 6) and laid.slice(6).all(func(lie: Dictionary) -> bool: return seams.has(lie)), "a motherlode's six and its rich seams lie where LODE puts them")
		for i in range(lode.size()):
			if not rich_face.seam_clear(i):
				hidden.append("seed %d spot %d of %d" % [seed, i, lode.size()])
		if lode.size() > 6 and not rich_face.mounds().is_empty():
			hidden.append("seed %d: a motherlode with a plain vein's mounds" % seed)
		rich_face.free()
	check(hidden.is_empty(), "every seam is seen clear of every other rock: %s" % str(hidden))
	## A plain vein lies in three uneven heaps (the owner's pick of December 8, 2026): no two
	## of its six rocks the same size, and every seam seen clear whatever shapes the seed cuts
	## and however many of the six there are. Its mounds of scree are laid, and none stands
	## on the line to a seam (`seam_clear` counts them with the smaller rock).
	var sizes: Array = VeinFace.SPOTS.map(func(lie: Dictionary) -> float: return float(lie.size))
	check(VeinFace.SPOTS.size() == 6 and sizes.all(func(size: float) -> bool: return sizes.count(size) == 1), "a vein's six rocks are six sizes")
	check(range(1, 6).all(func(few: int) -> bool:
		var picked: Array = VeinFace.FEW.get(few, [])
		return picked.size() == few and picked.all(func(at: int) -> bool: return at >= 0 and at < 6 and picked.count(at) == 1)), "fewer than six spots are so many of the six, each once")
	var veiled: Array = []
	var bare: Array = []
	for seed in range(1, 25):
		var count: int = [6, 6, 5, 6, 4, 6, 3, 6, 2, 6, 1, 6][seed % 12]
		var plain_face: Node3D = VeinFace.new()
		root.add_child(plain_face)
		plain_face.position = Chamber.ARENA + Vector3(0, 0, -0.8)
		plain_face.build(biome, spots.slice(0, count), seed * 13 + 5, false, ground)
		if plain_face.layout().size() != count or plain_face.mounds().is_empty():
			bare.append("seed %d (%d spots)" % [seed, count])
		for i in range(count):
			if not plain_face.seam_clear(i):
				veiled.append("seed %d spot %d of %d" % [seed, i, count])
		plain_face.free()
	floor_room.free()
	check(veiled.is_empty(), "a plain vein's seams are seen clear, six rocks or fewer: %s" % str(veiled))
	check(bare.is_empty(), "a plain vein has a rock for every spot and its mounds of scree: %s" % str(bare))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var dig: Dictionary = DeepContent.mine(mine)
	var stock: Array = [ {"id": "i1", "kind": "stone", "stone": DeepForge.roll_stone(rng, dig, 5, 2, {}, "s1"), "price": 40, "sold": ""},
		{"id": "i2", "kind": "stone", "stone": DeepForge.roll_stone(rng, dig, 5, 2, {}, "s3"), "price": 55, "sold": ""},
		{"id": "i3", "kind": "stone", "stone": DeepForge.roll_stone(rng, dig, 5, 2, {}, "s2"), "price": 40, "sold": "p1"}]
	var counter: Node3D = Stall.new()
	root.add_child(counter)
	counter.build(biome, stock, 3)
	check(counter.has_item("i1") and counter.has_item("i2") and not counter.has_item("i3"), "a stall lays out what is unsold")
	check(counter.scales != null and counter.lens != null, "a stall has its scales and its lens")
	var goods: Node3D = counter.take("i1")
	check(goods != null and not counter.has_item("i1"), "goods bought leave the counter")
	counter.free()
	var hall: Node3D = LiftHall.new()
	root.add_child(hall)
	hall.build(biome, 3, true, false, Callable())
	check(hall.cage != null and hall.parts.has("rest") and hall.parts.has("appraise") and hall.parts.has("wish") and hall.parts.has("up"), "a landing has its cage, its fire, its bench and its well")
	## Names in the room are written over the view in 2D by the stage, never drawn into the
	## room, where a big window stretched them soft.
	var named: Array = hall.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.is_in_group("stage_name"))
	check(named.size() >= 4 and hall.find_children("*", "Label3D", true, false).is_empty(), "a landing's names are spots the stage writes over (%d)" % named.size())
	hall.free()
	var hall_only: Node3D = LiftHall.new()
	root.add_child(hall_only)
	hall_only.build(biome, 3, false, true, Callable())
	check(hall_only.cage != null and not hall_only.parts.has("rest"), "the shaft head has the lift and nothing else")
	hall_only.free()
	var pile: Node3D = Hoard.new()
	root.add_child(pile)
	pile.build(biome, [stock[0].stone, stock[2].stone], 3)
	check(pile.spot(str(stock[0].stone.id)) != null, "a hoard shows each stone on its pedestal")
	check(pile.find_children("*", "Label3D", true, false).is_empty() and pile.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.is_in_group("stage_name")).size() == 2,
		"each pedestal's size is a name the stage writes over it")
	pile.free()
	## A hole is drawn a hair inside the tunnel, so the wall always overlaps it.
	var hole: PackedVector2Array = Tunnel.outline(0.0, 30, -0.06)
	var fits: bool = true
	for p in Tunnel.arch():
		if p.y > 0.1:
			var within: Vector2 = p + (Vector2(0.0, Tunnel.SPRING) - p).normalized() * 0.15
			if Geometry2D.is_point_in_polygon(p, hole) or not Geometry2D.is_point_in_polygon(within, hole):
				fits = false
	check(hole.size() == 30 and fits, "a mouth's hole follows the tunnel's arch, a hair inside it")

func _held(outline: PackedVector2Array, env: Dictionary, point: Vector3) -> bool:
	## Whether a point is inside the solid `gem_mesh.build()` lays down: within the crown
	## above the girdle and the pavilion below it, and within the girdle outline at that
	## height. A hair of slack, because a mark is allowed to touch a facet from inside.
	var crown: float = float(env.crown)
	var depth: float = float(env.depth)
	if point.z > crown + 0.02 or point.z < -depth - 0.02:
		return false
	var span: float = GemFlaws._span(env, point.z)
	var flat := Vector2(point.x, point.y)
	if flat.length() < 0.000001:
		return true
	return flat.length() <= span * GemFlaws._reach(outline, flat.normalized()) + 0.02
