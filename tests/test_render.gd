extends SceneTree
## How the mine and the Geodes are drawn, headless: the stage's viewport is cut to the
## window's pixels (`MineStage.physical_size`), FXAA goes over the room only where there is
## no multisampling or the player asked for it (`MineStage.screen_aa`), and a Geode's rind is
## a lump of flat facets, the same lump every time for the same Geode (November 6, 2026).
## Pure functions and plain arrays: nothing there draws. Last, the laws' effects in a fight
## (view/battle/law_fx.gd, December 8, 2026): a fight is stood up on the desk and on the phone
## with all six laws on it, a real turn is played through the screen, and every note the sim
## left is shown once as it lands, on the delver and on a creature, its pill pulsing with it,
## with nothing left standing afterwards.

const MineStage = preload("res://view/run/mine_stage.gd")
const GeodeMesh = preload("res://view/gems/geode_mesh.gd")

var checks: int = 0
var failures: Array = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_viewport_pixels()
	_screen_aa()
	_small_views()
	_geode_facets()
	await _laws()
	DeepUi.phone = false
	await _rift_door()
	print("Render: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func _viewport_pixels() -> void:
	## The 1600×900 canvas over the dev window (0.9), 1080p (1.2) and 1440p (1.6).
	check(MineStage.physical_size(Vector2(1600, 841), Vector2(0.9, 0.9)) == Vector2i(1440, 757), "the dev window's stage is 1440×757 pixels (got %s)" % MineStage.physical_size(Vector2(1600, 841), Vector2(0.9, 0.9)))
	check(MineStage.physical_size(Vector2(1600, 842), Vector2(1.2, 1.2)) == Vector2i(1920, 1011), "a 1080p stage is 1920×1011 pixels (got %s)" % MineStage.physical_size(Vector2(1600, 842), Vector2(1.2, 1.2)))
	check(MineStage.physical_size(Vector2(1600, 842), Vector2(1.6, 1.6)) == Vector2i(2560, 1348), "a 1440p stage is 2560×1348 pixels (got %s)" % MineStage.physical_size(Vector2(1600, 842), Vector2(1.6, 1.6)))
	## Rounded up, so the frame never falls a sliver short of the stage's edge.
	check(MineStage.physical_size(Vector2(1000.5, 500.2), Vector2.ONE) == Vector2i(1001, 501), "a part pixel is a whole one")

func _screen_aa() -> void:
	var fxaa: int = Viewport.SCREEN_SPACE_AA_FXAA
	var none: int = Viewport.SCREEN_SPACE_AA_DISABLED
	check(MineStage.screen_aa(1, false) == fxaa, "low graphics, no multisampling: FXAA over the room")
	check(MineStage.screen_aa(2, false) == none and MineStage.screen_aa(3, false) == none, "medium and high multisample, and no FXAA goes over that")
	check(MineStage.screen_aa(2, true) == fxaa and MineStage.screen_aa(3, true) == fxaa, "Soften edges puts FXAA back over the multisampling")

func _small_views() -> void:
	## T1 (the owner, December 6, 2026): every small 3D view (a die, a stone, a Geode, the
	## bestiary's creature) is drawn at twice the size and scaled down, never multisampled: on
	## Direct3D 12 a multisampled view holds 4 MB a buffer however small it is.
	var DiceView: Script = load("res://view/dice/dice_view.gd")
	var view := SubViewport.new()
	view.msaa_3d = Viewport.MSAA_4X
	DiceView.supersample(view)
	check(view.msaa_3d == Viewport.MSAA_DISABLED and view.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and is_equal_approx(view.scaling_3d_scale, 2.0),
		"a small view is drawn at twice the size, bilinear, with no multisampling")
	view.free()
	for path in ["res://view/dice/dice_view.gd", "res://view/gems/gem_view.gd", "res://view/gems/geode_view.gd", "res://view/creatures/creature_stage.gd", "res://view/battle/creature_tag.gd", "res://view/gems/thumbs.gd"]:
		var source: String = FileAccess.get_file_as_string(path)
		var asks: bool = source.contains("MSAA_2X") or source.contains("MSAA_4X") or source.contains("MSAA_8X")
		check(not asks, "%s asks for no multisampling" % path.get_file())
		if path.ends_with("gem_view.gd") or path.ends_with("geode_view.gd") or path.ends_with("creature_stage.gd"):
			check(source.contains("scaling_3d_scale = 2.0") and source.contains("SCALING_3D_MODE_BILINEAR"), "%s draws its 3D at twice the size" % path.get_file())

func _geode_facets() -> void:
	var tone := Color("c070ff")
	for mine in GeodeMesh.BY_MINE:
		var geode: Dictionary = {"mine": mine, "id": "render_" + str(mine).to_lower()}
		var made: Dictionary = GeodeMesh.cut(geode, tone)
		var rind_tris: int = 0
		var flat: bool = true
		var corners: Dictionary = {}
		for part in made.parts:
			var rind = (part as Dictionary).get("rind", null)
			if rind == null:
				continue
			var points: PackedVector3Array = rind.points
			var normals: PackedVector3Array = rind.normals
			for t in range(0, points.size(), 3):
				rind_tris += 1
				## One normal a facet, and it is the facet's own: no smoothing across corners.
				var facet: Vector3 = (points[t + 1] - points[t]).cross(points[t + 2] - points[t]).normalized()
				if not (normals[t].is_equal_approx(normals[t + 1]) and normals[t].is_equal_approx(normals[t + 2]) and absf(absf(facet.dot(normals[t])) - 1.0) < 0.001):
					flat = false
				for k in range(3):
					corners[Vector3i((points[t + k] * 1000.0).round())] = true
		check(flat, "%s: the rind is flat-shaded, one normal a facet" % mine)
		## Low poly: a few hundred facets at most, where the smooth ellipsoid had 2,300. (The
		## Warrens' fungus caps are cut into the same surface, nine sides to a cap.)
		var ceiling: int = 1000 if GeodeMesh.LOOKS[GeodeMesh.look_of(geode)].has("caps") else 400
		check(rind_tris > 60 and rind_tris < ceiling, "%s: the rind is a lump of %d facets" % [mine, rind_tris])
		check(made.seam.size() == GeodeMesh.FRONT + 1, "%s: the seam's front is sampled as before" % mine)
		## The same Geode is the same lump; another Geode is another lump.
		var again: Dictionary = GeodeMesh.cut(geode, tone)
		check((again.parts[0].rind.points as PackedVector3Array) == (made.parts[0].rind.points as PackedVector3Array), "%s: the same Geode is cut the same every time" % mine)
		var other: Dictionary = GeodeMesh.cut({"mine": mine, "id": "render_other"}, tone)
		check((other.parts[0].rind.points as PackedVector3Array) != (made.parts[0].rind.points as PackedVector3Array), "%s: another Geode is another lump" % mine)
	check(GeodeMesh.FACETS >= 8 and GeodeMesh.FACETS <= 12 and 2 * GeodeMesh.RINGS - 1 >= 5 and 2 * GeodeMesh.RINGS - 1 <= 7, "8 to 12 facets a ring, 5 to 7 rings")

# --- the laws' effects ---------------------------------------------------------------------------
##
## The headless room builds no creatures, no camera and no particle kit, so the fight's screen
## cannot land a blow here. The laws' layer is driven as the screen drives it instead, through
## a stand-in that answers what the layer asks of the screen (where a unit is, where its words
## go, its pill); the real screen is checked for holding the layer and for calling it where
## blows, ticks and echoes land.

const LawFx = preload("res://view/battle/law_fx.gd")
const Keystones = preload("res://view/run/parts/keystones.gd")
const LAWS: Array = ["MOMENTUM", "SEEP", "SHATTER", "ROT", "HOT_IRON", "FINALE"]

class LawStage extends Control:
	## What the laws' layer asks of the fight's screen.
	var _headless: bool = false
	var _covered: bool = false
	var _fx: Variant = null
	var pills: Dictionary = {}
	var spots: Dictionary = {}

	func law_spot(id: String) -> Dictionary:
		return spots.get(id, {})

	func law_word_at(id: String, _text: String, _size: int) -> Vector2:
		return spots[id].num if spots.has(id) and not _covered else Vector2.INF

	func law_pill(law: String) -> Control:
		return pills.get(law, null)

	func _later_do(seconds: float, work: Callable) -> void:
		if seconds <= 0.001:
			work.call()
			return
		get_tree().create_timer(seconds).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_inside_tree():
				work.call())

	func _is_player(id: String) -> bool:
		return id == "p"

	func _creature(_id: String) -> Variant:
		return null

	func _flourish_ok() -> bool:
		return true

func _laws() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	root.add_child(viewport)
	_law_wiring()
	await _law_effects(viewport, "desk")
	await _law_screen(viewport, "desk")
	DeepUi.phone = true
	DeepUi.desk_insets()
	load("res://view/battle/battle_screen.gd").use_phone_sizes()
	viewport.size = DeepUi.PHONE_CANVAS
	await _law_effects(viewport, "phone")
	await _law_screen(viewport, "phone")
	viewport.free()

func _law_wiring() -> void:
	## Where the fight's screen hands the layer its work: a rail's blow landing on a creature,
	## a creature's on a delver, the round of ticks, the echo, and the book kept as events open.
	var source: String = FileAccess.get_file_as_string("res://view/battle/battle_screen.gd")
	check(source.contains("_law_fx.hit(hit, who, Rect2(number.position"), "a blow landing on a creature shows its laws off its number (_impact)")
	check(source.contains("_law_fx.hit(effect, target_id)"), "a creature's blow landing on a delver shows its laws (_enemy_effect)")
	check(source.contains("_law_fx.seep(seeps"), "the round's Seep ticks are played as one moment")
	check(source.contains("\"finale\":\n\t\t\t_finale(event)") and source.contains("_law_fx.finale(event"), "a Finale's event has its beat")
	check(source.contains("_law_fx.expect(event)") and not source.contains("_pulse_laws("), "nothing pulses a pill as an event opens: the layer does as each effect lands")
	check(source.contains("\"poison\", \"burn\", \"seep\":"), "a Seep tick holds its bar until it lands, as Poison's does")

func _law_stage(viewport: SubViewport) -> LawStage:
	## A delver's bar at the foot of the screen and two creatures in the room.
	var stage := LawStage.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(stage)
	stage.size = Vector2(viewport.size)
	var wide: float = stage.size.x
	var tall: float = stage.size.y
	stage.spots = {
		"p": {"at": Vector2(wide * 0.09, tall * 0.86), "reach": 60.0, "num": Vector2(wide * 0.09, tall * 0.76), "bar": Rect2(wide * 0.04, tall * 0.8, wide * 0.1, tall * 0.14), "world": Vector3.INF, "guard": Vector3.INF, "side": "hero"},
		"e0": {"at": Vector2(wide * 0.32, tall * 0.55), "reach": 70.0, "num": Vector2(wide * 0.32, tall * 0.42), "bar": Rect2(wide * 0.27, tall * 0.36, wide * 0.1, 10.0), "world": Vector3.INF, "guard": Vector3.INF, "side": "foe"},
		"e1": {"at": Vector2(wide * 0.62, tall * 0.52), "reach": 70.0, "num": Vector2(wide * 0.62, tall * 0.4), "bar": Rect2(wide * 0.57, tall * 0.34, wide * 0.1, 10.0), "world": Vector3.INF, "guard": Vector3.INF, "side": "foe"}}
	var row := HBoxContainer.new()
	stage.add_child(row)
	for law in LAWS:
		stage.pills[law] = Keystones.law_pill(row, str(law))
	var fx: Control = LawFx.new()
	fx.screen = stage
	stage.add_child(fx.water)
	stage.add_child(fx)
	return stage

func _kinds(fx: Control) -> Dictionary:
	var seen: Dictionary = {}
	for piece in fx.pieces:
		seen[str(piece.kind)] = int(seen.get(str(piece.kind), 0)) + 1
	return seen

func _words(fx: Control) -> Array:
	var said: Array = []
	for child in fx.get_children():
		if child is Label and not child.is_queued_for_deletion():
			said.append((child as Label).text)
	return said

func _law_effects(viewport: SubViewport, layout: String) -> void:
	var stage: LawStage = _law_stage(viewport)
	var fx: Control = stage.get_node("LawFx")
	await process_frame
	check(fx.water.get_index() < fx.get_index() and int(fx.z_index) > 15, "%s: the water lies under the layer, and the layer over the HUD" % layout)
	## A sheet over the fight (or a turn hurried past the eye): the law is counted and its pill
	## pulses, and nothing is drawn. Asked again, the same note is not shown twice.
	stage._covered = true
	var hidden: Dictionary = {"laws": [{"law": "ROT", "unit": "e0", "amount": 3, "by": "p", "poison": 3}]}
	fx.hit(hidden, "e0")
	check(int(fx.fired.get("ROT", {}).get("foe", 0)) == 1 and int(fx.pulsed.get("ROT", 0)) == 1 and int(fx.live()) == 0, "%s: under a sheet a law is counted and pulsed, and draws nothing" % layout)
	fx.hit(hidden, "e0")
	check(int(fx.fired.get("ROT", {}).get("foe", 0)) == 1 and int(fx.pulsed.get("ROT", 0)) == 1, "%s: a note is shown once, whoever asks again" % layout)
	stage._covered = false
	fx.clear()
	## The pill pulses at the moment of the effect: it is still, the note lands, it swells.
	## (`Keystones.pulse` lights the pill's plate in its keystone's color on the spot.)
	var pill: Control = stage.pills["MOMENTUM"]
	var plate: DeepUi.PosterBox = pill.get_theme_stylebox("panel") as DeepUi.PosterBox
	var still: bool = plate != null and plate.fill.is_equal_approx(Keystones.PILL_FILL)
	fx.hit({"laws": [{"law": "MOMENTUM", "unit": "p", "amount": 1, "strength": 1}]}, "e0")
	check(still and not plate.fill.is_equal_approx(Keystones.PILL_FILL), "%s: a law's pill is still until its effect lands, and lights with it" % layout)
	check(not (stage.pills["SEEP"].get_theme_stylebox("panel") as DeepUi.PosterBox).fill.is_equal_approx(LawFx.tone("SEEP").darkened(0.35)), "%s: and no other law's pill does" % layout)
	fx.clear()
	## A beat of an effect still on its way when the fight is left plays nothing into the next.
	await create_timer(0.4).timeout
	check(int(fx.live()) == 0 and fx.fired.is_empty(), "%s: an effect cut short by the fight's end leaves nothing behind (%d)" % [layout, int(fx.live())])
	## Each law, once for a creature and once for the delver, with the notes the sim writes
	## (`DeepBattle._law_note`): what is drawn at once, what is said a beat later, and that the
	## same thing is drawn for both.
	var shatter_word: String = "%s ×%d" % [Keystones.law_name("SHATTER"), maxi(2, DeepContent.law_number("SHATTER", "times", 2))]
	var cases: Array = [
		{"law": "MOMENTUM", "first": ["streak"], "later": ["hex"], "word": "+1 Strength", "wait": 0.34,
			"hero": [{"law": "MOMENTUM", "unit": "p", "amount": 1, "strength": 1}, "e0"], "foe": [{"law": "MOMENTUM", "unit": "e0", "amount": 1, "strength": 1}, "p"]},
		{"law": "ROT", "first": ["spores"], "later": ["spores"], "word": "+5 Poison", "wait": 0.22,
			"hero": [{"law": "ROT", "unit": "p", "amount": 5, "by": "e0", "warded": false, "poison": 5}, "p"], "foe": [{"law": "ROT", "unit": "e0", "amount": 5, "by": "p", "warded": false, "poison": 5}, "e0"]},
		{"law": "HOT_IRON", "first": ["flare", "cinders"], "later": ["ring"], "word": "+3 Burn", "wait": 0.44,
			"hero": [{"law": "HOT_IRON", "unit": "p", "amount": 3, "by": "e0", "warded": false, "burn": 3}, "e0"], "foe": [{"law": "HOT_IRON", "unit": "e0", "amount": 3, "by": "p", "warded": false, "burn": 3}, "p"]},
		{"law": "SHATTER", "first": ["shards", "ring"], "later": ["shards"], "word": shatter_word, "wait": 0.2,
			"hero": [{"law": "SHATTER", "unit": "p", "amount": 12, "by": "e0"}, "p"], "foe": [{"law": "SHATTER", "unit": "e0", "amount": 12, "by": "p"}, "e0"]}]
	for entry in cases:
		var law: String = str(entry.law)
		var drawn: Dictionary = {}
		for side in ["hero", "foe"]:
			fx.clear()
			var note: Dictionary = (entry[side][0] as Dictionary).duplicate()
			fx.hit({"kind": "damage", "target": str(entry[side][1]), "laws": [note]}, str(entry[side][1]))
			var at_once: Dictionary = _kinds(fx)
			for kind in entry.first:
				check(at_once.has(str(kind)), "%s: %s for the %s draws its %s as the blow lands (%s)" % [layout, law, side, kind, str(at_once)])
			check(int(fx.fired.get(law, {}).get(side, 0)) == 1 and int(fx.pulsed.get(law, 0)) == 1, "%s: %s for the %s fires once and pulses once (%s, %s)" % [layout, law, side, str(fx.fired), str(fx.pulsed)])
			await create_timer(float(entry.wait)).timeout
			var later: Dictionary = _kinds(fx)
			for kind in entry.later:
				check(later.has(str(kind)), "%s: %s for the %s goes on to its %s (%s)" % [layout, law, side, kind, str(later)])
			check(_words(fx).has(str(entry.word)), "%s: %s for the %s says \"%s\" (%s)" % [layout, law, side, str(entry.word), str(_words(fx))])
			_text_floor(fx, "%s %s %s" % [layout, law, side])
			drawn[side] = [at_once.keys(), later.keys()]
		check(str(drawn.hero) == str(drawn.foe), "%s: %s draws the same on a delver as on a creature (%s, %s)" % [layout, law, str(drawn.hero), str(drawn.foe)])
	## A Ward turns Rot's Poison and the Cinders' Burn away: said so, with no number.
	fx.clear()
	fx.hit({"laws": [{"law": "ROT", "unit": "e0", "amount": 5, "by": "p", "warded": true, "poison": 0}]}, "e0")
	await create_timer(0.2).timeout
	check(_words(fx).has("Ward blocked") and not _words(fx).has("+5 Poison"), "%s: a Ward that turns Rot's share away is said, and no Poison is (%s)" % [layout, str(_words(fx))])
	## Seep: one waterline for the room, every bar drained at its crest, a drip off each.
	fx.clear()
	var landed: Array = []
	var ticks: Array = []
	for id in ["p", "e0", "e1"]:
		ticks.append({"unit": id, "kind": "seep", "amount": 25, "hp_after": 75, "laws": [{"law": "SEEP", "unit": id, "amount": 25}]})
	fx.seep(ticks, 0.15, func() -> void: landed.append(true))
	check(bool(fx.water.on) and landed.is_empty() and int(fx.pulsed.get("SEEP", 0)) == 0, "%s: Seep's water rises before anything drains" % layout)
	await create_timer(0.25).timeout
	check(landed.size() == 1, "%s: every bar drains at the crest, once (%d)" % [layout, landed.size()])
	check(int(_kinds(fx).get("drips", 0)) == 3, "%s: a drip off each of the three bars (%s)" % [layout, str(_kinds(fx))])
	check(fx.fired.get("SEEP", {}) == {"foe": 2, "hero": 1} and int(fx.pulsed.get("SEEP", 0)) == 1, "%s: Seep fires for each unit and pulses once for the room (%s, %s)" % [layout, str(fx.fired.get("SEEP", {})), str(fx.pulsed)])
	## Finale: the Crown over whoever landed the hit, a beat, then the echo under the law's name.
	for side in ["hero", "foe"]:
		fx.clear()
		var by: String = "p" if side == "hero" else "e0"
		var target: String = "e0" if side == "hero" else "p"
		var echo: Dictionary = {"kind": "damage", "target": target, "hp_loss": 20, "amount": 20,
			"laws": [{"law": "FINALE", "unit": by, "amount": 20, "target": target, "thrown": 20}, {"law": "ROT", "unit": target, "amount": 6, "by": by, "warded": false, "poison": 6}]}
		var echoed: Array = []
		fx.finale({"kind": "finale", "law": "FINALE", "side": "player" if side == "hero" else "enemy", "unit": by, "target": target, "amount": 20, "echoes": 20, "hit": echo}, func() -> void:
			echoed.append(true)
			fx.hit(echo, target))
		var opening: Dictionary = _kinds(fx)
		check(opening.has("crown") and opening.has("streak") and echoed.is_empty(), "%s: Finale by the %s opens on the Crown, the echo not yet landed (%s)" % [layout, side, str(opening)])
		check(int(fx.fired.get("FINALE", {}).get(side, 0)) == 1 and int(fx.pulsed.get("FINALE", 0)) == 1, "%s: Finale by the %s fires once and pulses once" % [layout, side])
		await create_timer(float(LawFx.FINALE_BEAT) + 0.2).timeout
		check(echoed.size() == 1, "%s: the echo lands once, after the beat (%d)" % [layout, echoed.size()])
		check(_words(fx).has(Keystones.law_name("FINALE")), "%s: the echo lands under the law's name (%s)" % [layout, str(_words(fx))])
		## The echo is a hit like any other: the other laws on it show, and Finale's own note
		## is not played a second time.
		check(int(fx.fired.get("FINALE", {}).get(side, 0)) == 1 and int(fx.fired.get("ROT", {}).get("foe" if side == "hero" else "hero", 0)) == 1, "%s: the echo carries the other laws, and Finale's note once (%s)" % [layout, str(fx.fired)])
		_text_floor(fx, "%s FINALE %s" % [layout, side])
	## Everything is over, and gone, inside two seconds.
	await create_timer(1.9).timeout
	check(int(fx.live()) == 0 and not fx.is_processing() and not fx.water.is_processing(), "%s: an effect leaves nothing standing once it has played (%d)" % [layout, int(fx.live())])
	## A real turn with every law on it: each note the sim left is shown once, by the side its
	## unit is on, and none is left for the sweep.
	fx.clear()
	var f: Dictionary = _law_fight()
	for mate in f.state.players:
		mate.locked = true
	var events: Array = [DeepBattle.start_resolution(f.state)]
	var guard: int = 0
	while DeepBattle.has_steps(f.state) and guard < 400:
		guard += 1
		var event: Dictionary = DeepBattle.step(f.state, f.rng.dice, f.rng.creatures)
		if not event.is_empty():
			events.append(event)
	var notes: Array = []
	fx._gather(events, notes)
	var want: Dictionary = {}
	for note in notes:
		var law: String = str(note.law)
		if not want.has(law):
			want[law] = {"foe": 0, "hero": 0}
		want[law]["hero" if str(note.get("unit", "")) == "p" else "foe"] += 1
	for law in LAWS:
		check(int(want.get(law, {}).get("foe", 0)) > 0 and int(want.get(law, {}).get("hero", 0)) > 0, "%s: the turn has %s acting for a creature and for the delver (%s)" % [layout, law, str(want.get(law, {}))])
	var rounds: int = 0
	for event in events:
		fx.expect(event)
		match str(event.get("kind", "")):
			"tick":
				var seeps: Array = event.get("ticks", []).filter(func(tick: Variant) -> bool: return tick is Dictionary and str(tick.get("kind", "")) == "seep")
				if not seeps.is_empty():
					rounds += 1
					fx.seep(seeps, 0.1, func() -> void: pass)
				_land(event.get("ticks", []).filter(func(tick: Variant) -> bool: return not (tick is Dictionary and str(tick.get("kind", "")) == "seep")), fx, "")
			"finale":
				var blow: Dictionary = event.hit
				fx.finale(event, func() -> void: _land(blow, fx, str(event.get("target", ""))))
			_:
				_land(event, fx, "")
	fx.expect({})
	await create_timer(float(LawFx.SWEEP) + 0.4).timeout
	for law in LAWS:
		check(fx.fired.get(law, {}) == want.get(law, {}), "%s: %s fired once a note of a real turn, for the creatures and for the delver (fired %s, the turn had %s)" % [layout, law, str(fx.fired.get(law, {})), str(want.get(law, {}))])
		var total: int = int(want.get(law, {}).get("foe", 0)) + int(want.get(law, {}).get("hero", 0))
		## Seep is one moment for the whole room: one pulse a round. Every other law pulses a note.
		var pulses: int = rounds if law == "SEEP" else total
		check(int(fx.pulsed.get(law, 0)) == pulses, "%s: %s's pill pulsed with each effect (%d, %d wanted)" % [layout, law, int(fx.pulsed.get(law, 0)), pulses])
	check(fx.missed.is_empty(), "%s: every note was shown as it landed, none left to the sweep (%s)" % [layout, str(fx.missed)])
	var unshown: int = 0
	for note in notes:
		if not fx._seen(note):
			unshown += 1
	check(unshown == 0, "%s: no note of the turn went unshown (%d of %d)" % [layout, unshown, notes.size()])
	## A note nothing lands is not lost: its pill pulses once the next event is under way.
	fx.clear()
	fx.expect({"kind": "gem_fire", "effects": [{"kind": "damage", "target": "e0", "laws": [{"law": "MOMENTUM", "unit": "p", "amount": 1, "strength": 1}]}]})
	fx.expect({"kind": "rail_end"})
	await create_timer(float(LawFx.SWEEP) + 0.2).timeout
	check(int(fx.missed.get("MOMENTUM", 0)) == 1 and int(fx.pulsed.get("MOMENTUM", 0)) == 1 and int(fx.live()) == 0, "%s: a note no landing showed still pulses its pill, and draws nothing (%s, %s)" % [layout, str(fx.missed), str(fx.pulsed)])
	await create_timer(1.6).timeout
	check(int(fx.live()) == 0 and not fx.is_processing(), "%s: nothing of the turn's effects is standing once it has played (%d)" % [layout, int(fx.live())])
	fx.clear()
	check(fx.pieces.is_empty() and fx.played.is_empty() and fx.fired.is_empty() and not fx.water.on, "%s: the fight left, nothing of its laws is kept" % layout)
	stage.queue_free()
	await process_frame

func _land(found: Variant, fx: Control, target: String, deep: int = 0) -> void:
	## Every blow inside an event lands, as the screen lands them one by one.
	if deep > 6:
		return
	if found is Dictionary:
		if found.get("laws", null) is Array and str(found.get("kind", "")) != "seep":
			fx.hit(found, str(found.get("target", found.get("unit", target))))
		for key in found:
			if key != "laws" and (found[key] is Dictionary or found[key] is Array):
				_land(found[key], fx, str(found.get("target", target)), deep + 1)
	elif found is Array:
		for item in found:
			if item is Dictionary or item is Array:
				_land(item, fx, target, deep + 1)

func _text_floor(fx: Control, said: String) -> void:
	## On the phone no word of an effect is under the text floor.
	if not DeepUi.phone:
		return
	for child in fx.get_children():
		if child is Label:
			var size: int = (child as Label).get_theme_font_size("font_size")
			check(size >= DeepUi.min_text(), "%s: \"%s\" keeps the phone's text floor (%d px, %d the least)" % [said, (child as Label).text, size, DeepUi.min_text()])

func _law_fight() -> Dictionary:
	## One delver with a Strike against two Cave Ticks that can only Bite, every law in force,
	## and a little Block on the first creature and on the delver for a blow to break.
	var bowl: Array = []
	var wanted: Array = DeepContent.character("ARDOR").dice
	for index in range(wanted.size()):
		bowl.append(DeepForge.die_from(wanted[index], "p%d" % index))
	var stone: Dictionary = DeepStone.make("STRIKE", 6, 4, 3, [], {}, "p_s0")
	stone.appraised = true
	stone.inclusions_revealed = true
	var unit: Dictionary = DeepBattle.make_player("p", "Player", "ARDOR", [stone], bowl)
	unit.sockets = unit.sockets.map(func(_socket: Variant) -> String: return "RAINBOW")
	unit.hp = 500
	unit.max_hp = 500
	var rng: Dictionary = DeepRng.streams(23, ["dice", "creatures"])
	var state: Dictionary = DeepBattle.begin([unit], ["CAVE_TICK", "CAVE_TICK"], {"depth": 1}, rng.dice, rng.creatures)
	state.laws = LAWS.duplicate()
	for foe in state.enemies:
		foe.max_hp = 3000
		foe.hp = 3000
		foe.damage_mult = 6.0
		var bite: Dictionary = DeepCreatures.move_in(DeepCreatures.moves_for(foe), "Bite")
		for die in foe.dice:
			for face in die.faces:
				DeepCreatures.dress_face(face, bite)
	state.enemies[0].block = 5
	var me: Dictionary = DeepBattle.player(state, "p")
	me.block = 4
	var hand: Array = []
	var numbers: Array = [4, 4, 4, 2, 5]
	for index in range(numbers.size()):
		var die: Dictionary = me.dice[index % me.dice.size()]
		hand.append({"die_id": str(die.id), "shape": str(die.shape), "material": str(die.get("material", "")), "value": int(numbers[index]), "face": 0, "kind": "plain",
			"top": DeepDice.top(die), "held": false, "rerolls": 0, "locked": false, "explosions": 0, "phantom": false})
	me.hand = hand
	return {"state": state, "rng": rng}

func _law_screen(viewport: SubViewport, layout: String) -> void:
	## The fight's own screen: it holds the layer, the water under its tags, a pill a law, and
	## leaving the fight shuts the layer's book.
	var f: Dictionary = _law_fight()
	var battle: Control = load("res://view/battle/battle_screen.gd").new()
	viewport.add_child(battle)
	battle.local_id = "p"
	battle.show_state(f.state, 1, DeepBattle.forecast(f.state, "p"))
	await process_frame
	await process_frame
	var fx: Control = battle._law_fx
	check(fx != null and fx.get_parent() == battle and fx.water.get_parent() == battle and fx.screen == battle, "%s: the laws' layer and its water stand on the fight's screen" % layout)
	check(fx.water.get_index() < battle._plates_layer.get_index(), "%s: the water stands under the tags and the dock" % layout)
	for law in LAWS:
		check(battle.law_pill(str(law)) != null, "%s: %s has its pill" % [layout, law])
	var spot: Dictionary = battle.law_spot("p")
	check(not spot.is_empty() and (spot.at as Vector2).is_finite() and float(spot.reach) > 0.0 and Rect2(Vector2.ZERO, Vector2(viewport.size)).grow(2.0).has_point(spot.at), "%s: the delver's effects have their place on the screen (%s)" % [layout, str(spot.get("at", ""))])
	check(battle.law_spot("nobody").is_empty(), "%s: a unit that is nowhere has no place" % layout)
	## No window: a law is counted and its pill pulses, and nothing is drawn or left behind.
	fx.hit({"laws": [{"law": "SHATTER", "unit": "p", "amount": 4, "by": "e0"}]}, "p")
	check(int(fx.fired.get("SHATTER", {}).get("hero", 0)) == 1 and int(fx.pulsed.get("SHATTER", 0)) == 1 and int(fx.live()) == 0, "%s: with no window a law is counted and pulsed, and draws nothing" % layout)
	battle.leave()
	await process_frame
	check(fx.pieces.is_empty() and fx.played.is_empty() and fx.fired.is_empty() and fx.get_child_count() == 0 and not fx.water.on, "%s: leaving the fight leaves nothing of its laws' effects" % layout)
	battle.queue_free()
	await process_frame

# --- the Rift's door (round 11, the owner's KD_A, December 9, 2026) --------------------------------
##
## The door model (view/battle/rift_door.gd) and its scene (view/run/rift_scene.gd), built and
## played here over a camera of their own: three recesses in route order cut to their keystones,
## the seam, the tag in each state, the keystones in the round the same shape as their drawings,
## the scene's clock (each keystone home, the light, the leaves, or the coral and the stamp), a
## skip landing on the last frame and calling on once, and nothing left after it. Where the fight's
## screen hands it its work is checked in its source (the headless screen builds no room).

const RiftDoor = preload("res://view/battle/rift_door.gd")
const RiftScene = preload("res://view/run/rift_scene.gd")
const ROUTE: Array = ["QUARRY", "SEEPS", "GLASS_VEINS"]

func _rift_door() -> void:
	_rift_wiring()
	_keystones_round()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	root.add_child(viewport)
	var biome: Dictionary = load("res://view/battle/biomes.gd").for_depth("GLASS_VEINS", 22, "warden", -1)
	for sealed in [false, true]:
		await _door_case(viewport, biome, sealed)
	viewport.free()

func _rift_wiring() -> void:
	var stage: String = FileAccess.get_file_as_string("res://view/run/mine_stage.gd")
	var screen: String = FileAccess.get_file_as_string("res://view/run/descent_screen.gd")
	var rooms: String = FileAccess.get_file_as_string("res://view/run/parts/rooms.gd")
	check(stage.contains("_build_door.bind(made, p.door") and stage.contains("mouth.visible = false"), "the last boss hall builds the door with the room, over the mouth it stands for")
	check(screen.contains("made.door = {\"slots\"") and screen.contains("DeepDescent.run_slot(state) >= DeepDescent.run_mines()"), "the door stands in the last mine's final boss hall only, in a run with keystones")
	check(screen.contains("_play_rift(\"open\"") and screen.contains("walk_down.call()"), "going into the Rift by the door plays the open scene before the walk down")
	check(screen.contains("_play_rift(\"sealed\", Callable())") and screen.contains("\"door\":\n\t\t\t## The Rift's door"), "a press on the sealed door plays its refusal and sends nothing")
	## The slam's blow (round 12): a heavy sound of the kit's, the kick and the held beat only with
	## flashes on.
	var scene_src: String = FileAccess.get_file_as_string("res://view/run/rift_scene.gd")
	check(scene_src.contains("DeepAudio.play(\"hit_slam\"") and scene_src.contains("if not ScreenFx.calm:\n\t\t\t\t## The kick and the held beat") and scene_src.contains("ScreenFx.hold(HOLD"),
		"the slam is heavy, and fewer flashes leaves out its kick and its held beat")
	rooms = rooms.replace("\r\n", "\n")
	check(stage.contains("func rest_by_door()") and rooms.contains("if not boss_hall:\n\t\t_set_head_right()") and rooms.contains("_stage.ways_may_drop = boss_hall"),
		"a boss hall's head stands in the middle, its ways may step down under it, and the door's hall rests nearer the door")
	check(rooms.contains("_screen._stage.add_pick(\"door\"") and rooms.contains("door.show_tag(idle)"), "the hall makes the door pressable and shows its tag")

func _keystones_round() -> void:
	## The keystone in the round is the drawing cut out of a slab: the same width to height.
	var Marks: Script = load("res://view/run/keystone_marks.gd")
	for mine in ROUTE + ["WARRENS", "FURNACE", "GEODE"]:
		var bounds := Rect2()
		var first: bool = true
		for piece in Marks.silhouette(str(mine)):
			for p in piece.outer:
				bounds = Rect2(p, Vector2.ZERO) if first else bounds.expand(p)
				first = false
		var mesh: ArrayMesh = RiftDoor.keystone_mesh(str(mine), RiftDoor.KEY_TALL)
		var box: AABB = mesh.get_aabb()
		var drawn: float = bounds.size.x / bounds.size.y
		var round_ratio: float = box.size.x / box.size.y
		check(absf(drawn - round_ratio) < 0.08 * drawn, "%s: the keystone in the round is its drawing's shape (%.2f wide a unit tall, drawn %.2f)" % [mine, round_ratio, drawn])
		check(box.size.z > RiftDoor.KEY_THICK * 0.9, "%s: the keystone in the round is a thick slab (%.3f)" % [mine, box.size.z])

func _door_case(viewport: SubViewport, biome: Dictionary, sealed: bool) -> void:
	var what: String = "sealed" if sealed else "open"
	var slots: Array = ROUTE.map(func(m: String) -> Dictionary: return {"mine": m, "state": "left" if sealed and m == "GLASS_VEINS" else "taken"})
	var door: Node3D = RiftDoor.new()
	viewport.add_child(door)
	door.position = Vector3(0, 0, -19.0)
	door.build(biome, slots, 7)
	## Three recesses, in route order, left to right, each cut to its keystone.
	var recesses: int = 0
	for i in range(3):
		if door.get_node_or_null("Body/Recess%d" % i) != null:
			recesses += 1
	check(recesses == 3 and door.get_node_or_null("Body/Recess3") == null, "%s: the door has three recesses (%d)" % [what, recesses])
	check(door.mine_of(0) == "QUARRY" and door.mine_of(1) == "SEEPS" and door.mine_of(2) == "GLASS_VEINS", "%s: its recesses stand in route order" % what)
	check(door.recess_point(0).x < door.recess_point(1).x and door.recess_point(1).x < door.recess_point(2).x, "%s: the first recess at the left, the third at the right" % what)
	## The seam: two leaves, meeting at a jag down the middle.
	var turns: int = 0
	for i in range(1, RiftDoor.SEAM.size() - 1):
		if signf((RiftDoor.SEAM[i] as Vector2).x) != signf((RiftDoor.SEAM[i + 1] as Vector2).x) and absf((RiftDoor.SEAM[i + 1] as Vector2).x) > 0.01:
			turns += 1
	check(door.get_node_or_null("Body/LeafL") != null and door.get_node_or_null("Body/LeafR") != null and turns >= 4, "%s: two leaves meet at a jagged seam (%d turns)" % [what, turns])
	check(door.get_node_or_null("Body/Medallion") != null and door.get_node_or_null("Body/Channel2") != null, "%s: the medallion, and a channel from each recess" % what)
	## The crest's keystone has its own channel down to the medallion, out in front of the crest's
	## face and its plaque so it is seen, as long as a channel needs to be to show its light run
	## (round 12, the owner's DOOR_OPEN).
	var crest: Array = RiftDoor.CHANNELS[1]
	var reach: float = 0.0
	for k in range(crest.size() - 1):
		reach += (crest[k] as Vector2).distance_to(crest[k + 1])
	var rim: float = RiftDoor.MEDALLION.y + RiftDoor.MEDALLION_R
	check(float(RiftDoor.CHANNEL_Z[1]) > RiftDoor.FRONT + 0.1 + RiftDoor.PLAQUE_DEPTH and reach >= 0.4 and (crest.back() as Vector2).y <= rim
		and (crest[0] as Vector2).y >= float((RiftDoor.RECESS[1] as Vector2).y) - RiftDoor.KEY_TALL * 0.5 - 0.05,
		"%s: the crest's keystone has its own channel, from its pocket's foot to the medallion, in front of the crest (%.2f long)" % [what, reach])
	## The tag.
	var tag: Node3D = door.tag_spot()
	check(str(tag.get_meta("text", "")) == "The Rift" and str(tag.get_meta("sub", "")) == ("Sealed · 2 of 3" if sealed else "3 of 3 keystones"), "%s: its tag reads %s · %s" % [what, str(tag.get_meta("text", "")), str(tag.get_meta("sub", ""))])
	check(tag.is_in_group("stage_name") and door.sealed == sealed, "%s: the tag is the room's to draw, and the door knows it is %s" % [what, what])
	## The scene, over a camera of its own.
	var cam := Camera3D.new()
	viewport.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 2.4, 6.0), Vector3(0.0, 2.0, -19.0), Vector3.UP)
	var room := Rect2(Vector2(0, 58), Vector2(1600, 842))
	var sockets: Array = []
	for i in range(3):
		sockets.append({"rect": Rect2(Vector2(520 + 36 * i, 14), Vector2(30, 30)), "node": null})
	var scene: Control = RiftScene.new()
	viewport.add_child(scene)
	var missing: Array = ["The Prism Keystone"] if sealed else []
	scene.setup(what, door, cam, func(p: Vector3) -> Vector2: return cam.unproject_position(p), sockets, missing, room)
	var landed: Array = scene.arrivals()
	check(landed.size() == (2 if sealed else 3) and (landed.size() < 2 or float(landed[0]) < float(landed[1])), "%s: %d keystones fly home, one after another (%s)" % [what, 2 if sealed else 3, str(landed)])
	check(scene.length() > float(landed.back()) + 1.0 and scene.length() < 9.0, "%s: the scene runs %.1f s" % [what, scene.length()])
	## The slam (round 12, K_NOTE12): no keystone before it lands; on landing it is in its recess
	## at once, driven in past its seat and back; its channel fills only after the blow.
	scene.seek(float(landed[0]) - 0.02)
	check(not door.has_key(0), "%s: a keystone in flight is not yet in its recess" % what)
	scene.seek(float(landed[0]) + RiftScene.SLAM * 0.5)
	var slammed: Node3D = door.get_node("Body/Keystone0")
	check(door.has_key(0) and slammed.position.z < door.recess_point(0).z - RiftScene.DIG * 0.5 and is_zero_approx(slammed.rotation.z) and float(door.fills[0]) <= 0.0,
		"%s: it lands seated and upright, driven into the stone, before any light runs (%.3f)" % [what, slammed.position.z - door.recess_point(0).z])
	scene.seek(float(landed[0]) + RiftScene.SLAM + 0.01)
	check(is_equal_approx(slammed.position.z, door.recess_point(0).z), "%s: and comes back to its seat" % what)
	## Each keystone in its recess after it lands, its channel lit after the blow.
	scene.seek(float(landed[0]) + RiftScene.CHANNEL_AFTER + RiftScene.CHANNEL * 0.5)
	check(door.has_key(0) and float(door.fills[0]) > 0.2 and float(door.fills[0]) < 1.0, "%s: the first keystone is set and its channel filling (%.2f)" % [what, float(door.fills[0])])
	check(not door.has_key(2), "%s: the third keystone is not in yet" % what)
	## The crest's keystone fills its own channel as the other two do.
	scene.seek(float(landed[1]) + RiftScene.CHANNEL_AFTER + RiftScene.CHANNEL + 0.05)
	check(float(door.fills[1]) >= (0.7 if sealed else 1.0), "%s: the crest's channel fills after its slam (%.2f)" % [what, float(door.fills[1])])
	## One slam a keystone, and nothing of the old push and turn is left in the scene.
	var slams: int = scene._beats.filter(func(b: Dictionary) -> bool: return str(b.what) == "slam").size()
	check(slams == landed.size() and scene._beats.all(func(b: Dictionary) -> bool: return not str(b.what) in ["push", "click", "land"]), "%s: a slam for each keystone (%d)" % [what, slams])
	if not sealed:
		scene.seek(scene._open_at + RiftScene.OPEN_FOR * 0.5)
		check(float(door.lit) >= 1.0 and float(door.opened) > 0.2 and float(door.opened) < 1.0, "%s: the medallion lit, the leaves grinding apart (%.2f)" % [what, float(door.opened)])
		scene.seek(scene._open_at + RiftScene.OPEN_FOR + 0.4)
		check(scene._title_box != null and scene._title_box.modulate.a > 0.9 and _said(scene._title_box).contains("THE RIFT IS OPEN"), "%s: THE RIFT IS OPEN, once the leaves are apart" % what)
	else:
		scene.seek(scene._miss_at + 0.2)
		check(float(door.miss) > 0.0 and float(door.lit) <= 0.0 and float(door.opened) <= 0.0, "%s: the missing recess flashes coral; nothing lights, nothing opens" % what)
		check(float(door.fills[0]) <= 0.75, "%s: the channels stop short of the medallion (%.2f)" % [what, float(door.fills[0])])
		scene.seek(scene._stamp_at + 0.7)
		check(float(door.fills[0]) <= 0.0 and float(door.fills[1]) <= 0.0, "%s: the channels have flickered out" % what)
		check(scene._stamp.modulate.a > 0.9 and _said(scene._stamp).contains("SEALED"), "%s: SEALED is stamped over the door" % what)
		var line: String = _said(scene._line)
		check(scene._line.modulate.a > 0.9 and line.contains("One keystone short") and line.contains("The Prism Keystone stayed in its rock") and line.contains("Ride the lift home"), "%s: the line names what is missing: %s" % [what, line])
	## Played and skipped: the last frame at once, what comes after called once, nothing left.
	scene.seek(0.0)
	var after: Array = []
	scene.play(func() -> void: after.append(true))
	await process_frame
	await process_frame
	check(scene.playing and float(scene.t) > 0.0, "%s: pressed, the scene plays (%.3f s in)" % [what, float(scene.t)])
	scene.skip()
	check(after.size() == 1 and bool(scene.done), "%s: a skip lands on the last frame and goes on once (%d)" % [what, after.size()])
	scene.skip()
	check(after.size() == 1, "%s: a second skip does nothing more" % what)
	if sealed:
		check(float(door.opened) <= 0.0 and float(door.miss) <= 0.0 and not door.has_key(0) and float(door.fills[0]) <= 0.0, "%s: the door is at rest again, its keystones gone home" % what)
	else:
		check(float(door.opened) >= 1.0 and float(door.lit) >= 1.0 and door.has_key(2) and float(door.fills[2]) >= 1.0, "%s: the door stands open, every keystone in, every channel lit" % what)
	await process_frame
	check(not is_instance_valid(scene), "%s: the scene's overlay is gone once it ends" % what)
	cam.free()
	door.free()

func _said(node: Node) -> String:
	var parts: PackedStringArray = []
	if node is Label:
		parts.append((node as Label).text)
	for child in node.get_children():
		var more: String = _said(child)
		if not more.is_empty():
			parts.append(more)
	return " ".join(parts)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
