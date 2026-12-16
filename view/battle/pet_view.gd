extends Node
## Pets in a fight (December 15, 2026; docs/ODDITIES_DEC14.md R3): each delver's stray stands
## on the party's side of the room, a little in front and to the left, turned toward the
## creatures, a gold ring under it and a tag over it (its name, its health, its die). After
## its delver's rail it throws its own die: a small die pops over its tag with the move, it
## lunges at the target, and what it did lands as any blow does (`_impact`). A blow on every
## delver lands on it at half: it flinches and its health drops. At 0 it falls where it
## stands and goes grey; the fight's end has a fanfare for it (DescentScreen).
##
## A child of the battle screen, which it reaches untyped (`_screen`) as the screen's parts do:
## `sync()` after the screen lays the room out, `perform(event)` for every fight event.

var _screen
## By pet id: {model: CrystalCreature, ring: MeshInstance3D, tag: PanelContainer, hp: Control,
## fill: ColorRect, words: Label, die: Label, slot: int, fell: bool}
var _pets: Dictionary = {}
var _world_seen: Node3D = null
var _chip: PanelContainer = null

const GOLD := Color("f0b44c")
const SLOTS: Array = [Vector3(-3.3, 0.0, -1.0), Vector3(-1.9, 0.0, -0.2), Vector3(-4.7, 0.0, -0.3), Vector3(-2.6, 0.0, 0.6)]
const MOVE_SOUNDS: Dictionary = {"damage": "pet_bite", "damage_all": "pet_pounce", "gnaw": "pet_bite", "grip": "pet_bite", "blink": "pet_pounce",
	"block_owner": "pet_guard", "block_both": "pet_guard", "guard_thorns": "pet_guard", "thorns_owner": "pet_guard", "heal_owner": "pet_feed",
	"cower": "pet_cower", "pyrite_after": "pet_feed", "stone_after": "pet_feed", "stun_all": "pet_bite", "poison_all": "pet_pounce", "echo": "pet_throw"}

func _init(screen) -> void:
	_screen = screen
	name = "Pets"

func _state() -> Dictionary:
	return _screen.state if _screen.state is Dictionary else {}

func _units() -> Array:
	return _state().get("pets", [])

# --- laying them out ------------------------------------------------------------------------

func sync() -> void:
	if _screen._headless or _screen._world == null:
		return
	if _world_seen != _screen._world:
		_forget()
		_world_seen = _screen._world
	var present: Dictionary = {}
	var slot: int = 0
	for unit in _units():
		var id: String = str(unit.get("id", ""))
		present[id] = true
		if not _pets.has(id):
			_make(unit, slot)
		_dress(unit)
		slot += 1
	for id in _pets.keys():
		if not present.has(id):
			_drop(str(id))
	_sync_chip()
	_sync_vow()

# --- the Oath Stone's vow, kept in view (docs/ODDITIES_DEC14.md R4) ------------------------------

var _vow_pill: Control = null
var _vow_said: String = ""

func _sync_vow() -> void:
	## A pill beside the turn while the reader is under a vow; the Reroll key says it would
	## break one of no rerolls.
	var me: Dictionary = DeepBattle.player(_state(), str(_screen.local_id))
	var oath: Dictionary = me.get("run_mods", {}).get("oath", {})
	var live: bool = not oath.is_empty() and not bool(oath.get("broken", false)) and not bool(oath.get("kept", false))
	var vows: Array = oath.get("vows", []) if live else []
	var said: String = ",".join(vows.map(func(v: Variant) -> String: return str(v))) + ("|" + str(me.get("oath_break", "")) if live else "")
	if said != _vow_said:
		_vow_said = said
		if _vow_pill != null and is_instance_valid(_vow_pill):
			_vow_pill.queue_free()
		_vow_pill = null
		if live and _screen._fight_pills != null:
			var names: Dictionary = DeepContent.oddity("OATH_STONE").get("vows", {})
			var short: Array = vows.map(func(v: Variant) -> String: return str(names.get(str(v), {}).get("short", v)))
			var broke: bool = not str(me.get("oath_break", "")).is_empty()
			var tone: Color = DeepUi.BAD if broke else Color("b98bff")
			_vow_pill = _screen._info_pill(_screen._fight_pills, "contract", ("Vow broken" if broke else "Vow: %s" % " · ".join(short)), tone)
			var gem: Dictionary = DeepOddities.find_stone(me, str(oath.get("stone_id", "")))
			var words: String = "Sworn at the Oath Stone: %s. Win this fight keeping it and your %s gains %s." % [DeepUi.series(short), str(DeepStone.skill_of(gem).get("name", "gem")), DeepUi.plural(vows.size(), "carat")]
			if broke:
				words = "Broken this fight: when it ends, your gem loses the %d carats the oath gave." % int(oath.get("gained", 0))
			_vow_pill.tooltip_text = words
			load("res://view/ui/tips.gd").hold(_vow_pill, func() -> bool: return false)
	var key: Variant = _screen._reroll_button
	if key is Button and is_instance_valid(key):
		var warn: bool = vows.has("no_rerolls") and str(me.get("oath_break", "")).is_empty()
		(key as Button).modulate = Color(1.0, 0.75, 0.75) if warn else Color.WHITE
		if warn:
			(key as Button).tooltip_text = "A reroll breaks your vow of no rerolls."

func _forget() -> void:
	for id in _pets.keys():
		_drop(str(id))
	_pets.clear()

func _drop(id: String) -> void:
	var entry: Dictionary = _pets.get(id, {})
	for key in ["model", "ring", "tag"]:
		var node: Variant = entry.get(key, null)
		if node != null and is_instance_valid(node):
			(node as Node).queue_free()
	_pets.erase(id)

func _spot(slot: int) -> Vector3:
	return SLOTS[slot % SLOTS.size()]

func _make(unit: Dictionary, slot: int) -> void:
	var at: Vector3 = _spot(slot)
	var model: CrystalCreature = CrystalCreature.make(str(unit.get("key", "RAIL_RAT")))
	model.scale *= 0.62
	model.position = at
	var toward: Vector3 = Vector3(0.0, 0.0, -4.4) - at
	model.rotation = Vector3(0.0, atan2(toward.x, toward.z), 0.0)
	if _screen._chamber != null:
		model.ground = _screen._chamber.ground
	_screen._world.add_child(model)
	model.spawn(0.2 + 0.1 * float(slot))
	## A gold ring under its feet: one of the party's.
	var ring := MeshInstance3D.new()
	ring.mesh = Lowpoly.ring(0.62, 0.07, 40)
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(GOLD, 0.85)
	gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold.emission_enabled = true
	gold.emission = GOLD
	ring.material_override = gold
	ring.position = at + Vector3(0, 0.03, 0)
	ring.rotation = Vector3(-PI * 0.5, 0, 0)
	_screen._world.add_child(ring)
	var tag: Dictionary = _make_tag(unit)
	_pets[str(unit.id)] = {"model": model, "ring": ring, "tag": tag.panel, "fill": tag.fill, "hp": tag.hp, "words": tag.words, "die": tag.die, "slot": slot, "fell": false, "hidden": tag.hidden}

const Lowpoly = preload("res://view/battle/lowpoly.gd")

func _make_tag(unit: Dictionary) -> Dictionary:
	var phone: bool = DeepUi.phone
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a0d18")
	style.border_color = GOLD
	style.set_border_width_all(2)
	style.content_margin_left = DeepUi.pt(5) if phone else 9.0
	style.content_margin_right = DeepUi.pt(5) if phone else 9.0
	style.content_margin_top = DeepUi.pt(3) if phone else 5.0
	style.content_margin_bottom = DeepUi.pt(3) if phone else 6.0
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 0
	style.shadow_offset = Vector2(4, 4)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.z_index = 5
	_screen._hud.add_child(panel)
	var box := DeepUi.vbox(panel, int(DeepUi.pt(2)) if phone else 4)
	var top := DeepUi.hbox(box, int(DeepUi.pt(4)) if phone else 8)
	DeepUi.icon(top, "star", DeepUi.pt(11) if phone else 13.0, GOLD)
	var named: Label = DeepUi.title(top, str(unit.get("name", "")), 13 if phone else 19, DeepUi.PAPER)
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var die: Label = DeepUi.label(top, str(unit.get("die", "D4")).to_lower(), 11 if phone else 13, Color("1a1405"))
	var die_bg := StyleBoxFlat.new()
	die_bg.bg_color = GOLD
	die_bg.content_margin_left = 5
	die_bg.content_margin_right = 5
	die.add_theme_stylebox_override("normal", die_bg)
	var bar := DeepUi.hbox(box, int(DeepUi.pt(4)) if phone else 6)
	var track := ColorRect.new()
	track.color = Color("23170f")
	track.custom_minimum_size = Vector2(DeepUi.pt(70) if phone else 120.0, DeepUi.pt(5) if phone else 8.0)
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(track)
	var fill := ColorRect.new()
	fill.color = Color("3fd08a")
	fill.size = track.custom_minimum_size
	track.add_child(fill)
	var hp: Label = DeepUi.label(bar, "", 11 if phone else 13, DeepUi.PAPER)
	var hidden: Label = DeepUi.label(box, "hiding: nothing aims at it", 11 if phone else 12, DeepUi.MUTED)
	hidden.visible = false
	var words: String = "%s, your pet. It throws its %s after your rail, at your target. A blow on every delver lands on it at half." % [str(unit.get("name", "")), str(unit.get("die", "D4")).to_lower()]
	panel.tooltip_text = words
	## A hold on the phone shows the same words the pointer does on the desk.
	load("res://view/ui/tips.gd").hold(panel, func() -> bool: return false)
	return {"panel": panel, "fill": fill, "hp": hp, "words": words, "die": die, "hidden": hidden}

func _dress(unit: Dictionary) -> void:
	var entry: Dictionary = _pets.get(str(unit.id), {})
	if entry.is_empty():
		return
	var hp: int = maxi(0, int(unit.get("hp", 0)))
	var max_hp: int = maxi(1, int(unit.get("max_hp", 1)))
	var track: ColorRect = (entry.fill as ColorRect).get_parent()
	(entry.fill as ColorRect).size = Vector2(track.custom_minimum_size.x * float(hp) / float(max_hp), track.custom_minimum_size.y)
	(entry.hp as Label).text = "%d / %d" % [hp, max_hp] + ("  +%d" % int(unit.block) if int(unit.get("block", 0)) > 0 else "")
	(entry.die as Label).text = str(unit.get("die", "D4")).to_lower()
	(entry.hidden as Label).visible = bool(unit.get("hidden", false)) and hp > 0
	if hp <= 0 and not bool(entry.fell):
		_fall(str(unit.id), false)

func _process(_delta: float) -> void:
	if _pets.is_empty() or _screen._camera == null:
		return
	for id in _pets:
		var entry: Dictionary = _pets[id]
		var model: Variant = entry.get("model", null)
		var tag: Variant = entry.get("tag", null)
		if model == null or not is_instance_valid(model) or tag == null or not is_instance_valid(tag):
			continue
		var head: Vector3 = (model as Node3D).global_position + Vector3(0, 1.35, 0)
		if _screen._camera.is_position_behind(head):
			(tag as Control).visible = false
			continue
		var at: Vector2 = _screen._to_screen(head)
		var panel: Control = tag
		panel.visible = not _screen._covered if "_covered" in _screen else true
		panel.reset_size()
		panel.position = at - Vector2(panel.size.x * 0.5, panel.size.y)

# --- the dock's chip --------------------------------------------------------------------------

func _sync_chip() -> void:
	## The reader's own pet, as a chip over their plate in the dock.
	var mine: Dictionary = DeepBattle.pet_of(_state(), str(_screen.local_id))
	if mine.is_empty():
		if _chip != null and is_instance_valid(_chip):
			_chip.queue_free()
		_chip = null
		return
	if _chip == null or not is_instance_valid(_chip):
		_chip = PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("0a0d18")
		style.border_color = GOLD
		style.set_border_width_all(2)
		style.border_width_bottom = 0
		style.content_margin_left = 6
		style.content_margin_right = 8
		_chip.add_theme_stylebox_override("panel", style)
		_chip.name = "PetChip"
		_screen._hud.add_child(_chip)
	DeepUi.clear(_chip)
	var line := DeepUi.hbox(_chip, int(DeepUi.pt(4)) if DeepUi.phone else 7)
	var portrait := TextureRect.new()
	var path: String = "res://view/creatures/portraits/%s.png" % str(mine.get("key", "")).to_lower()
	if ResourceLoader.exists(path):
		portrait.texture = load(path)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2.ONE * (DeepUi.pt(22) if DeepUi.phone else 30.0)
	portrait.flip_h = true
	line.add_child(portrait)
	var fell: bool = int(mine.get("hp", 0)) <= 0
	DeepUi.title(line, str(mine.get("name", "")), 13 if DeepUi.phone else 17, DeepUi.MUTED if fell else DeepUi.PAPER)
	DeepUi.label(line, "fell" if fell else "%d" % int(mine.get("hp", 0)), 12 if DeepUi.phone else 14, DeepUi.BAD if fell else Color("3fd08a"))
	DeepUi.label(line, str(mine.get("die", "D4")).to_lower(), 12 if DeepUi.phone else 14, GOLD)
	_chip.reset_size()
	var bar: Control = _screen._hp_bar
	if bar != null and is_instance_valid(bar):
		var plate: Control = bar.get_parent() if bar.get_parent() is Control else bar
		var top_left: Vector2 = plate.global_position - _screen._hud.global_position
		_chip.position = Vector2(maxf(DeepUi.safe_left, top_left.x), top_left.y - _chip.size.y - 2.0)

# --- what happens to them ---------------------------------------------------------------------

func perform(event: Dictionary) -> void:
	if _screen._headless:
		return
	var kind: String = str(event.get("kind", ""))
	if kind == "pet_move":
		_move(event)
	elif kind in ["enemy_move", "enemy_ability", "tick", "finale"]:
		for hit in event.get("effects", []):
			_took(hit)
	_sync_after()

func _sync_after() -> void:
	for unit in _units():
		_dress(unit)
	_sync_chip()

func _move(event: Dictionary) -> void:
	var id: String = str(event.get("unit", ""))
	var entry: Dictionary = _pets.get(id, {})
	if entry.is_empty():
		return
	var model: CrystalCreature = entry.model
	var mine: bool = str(event.get("owner", "")) == str(_screen.local_id)
	var head: Vector3 = model.global_position + Vector3(0, 1.6, 0)
	_screen._sound_at(head, "pet_throw", 0.7)
	## Its die, thrown: the face and what it does, over its tag.
	var said: String = "%s · %s" % [str(event.get("move", "")), str(event.get("words", ""))]
	_screen._float_world(head + Vector3(0, 0.3, 0), said, GOLD, 16 if DeepUi.phone else 20)
	var hostile: bool = str(event.get("move_kind", "")) in ["damage", "damage_all", "gnaw", "grip", "blink", "stun_all", "poison_all"]
	var target_pos: Vector3 = Vector3(0, 0, -4.4)
	for hit in event.get("effects", []):
		var creature: Variant = _screen._creature(str(hit.get("target", "")))
		if creature != null and is_instance_valid(creature):
			target_pos = (creature as CrystalCreature).global_position
			break
	if hostile:
		model.lunge(target_pos, 0.45, 0.05)
	_screen._later_do(0.25, func() -> void:
		_screen._sound_at(head, str(MOVE_SOUNDS.get(str(event.get("move_kind", "")), "pet_bite")), 0.75)
		for hit in event.get("effects", []):
			var target: String = str(hit.get("target", ""))
			var hit_kind: String = str(hit.get("kind", ""))
			if _screen._creature(target) != null and hit_kind == "damage":
				_screen._impact(target, hit, GOLD, mine, str(event.get("owner", "")))
			elif _screen._creature(target) != null:
				var c: CrystalCreature = _screen._creature(target)
				_screen._float_world(c.centre() + Vector3(0, 0.7, 0), _effect_words(hit), _effect_tone(hit_kind), 18)
			elif target == str(_screen.local_id) or _screen._is_player(target):
				if target == str(_screen.local_id):
					_screen._float_at(_screen._hp_bar, _effect_words(hit), _effect_tone(hit_kind), 18)
			elif _pets.has(target):
				_screen._float_world((_pets[target].model as Node3D).global_position + Vector3(0, 1.2, 0), _effect_words(hit), _effect_tone(hit_kind), 16))
	if bool(event.get("hidden", false)):
		var tween: Tween = model.create_tween()
		tween.tween_property(model, "scale", model.scale * Vector3(1.1, 0.7, 1.1), 0.18)
		tween.tween_property(model, "scale", model.scale, 0.35).set_delay(0.6)
	if event.has("fetched") or event.has("dug"):
		_screen._fx.sparks(head, Color("ffd76a"), 14, 2.5, 0.5, 0.05)

func _effect_words(hit: Dictionary) -> String:
	var amount: int = int(hit.get("amount", hit.get("hp_loss", 0)))
	match str(hit.get("kind", "")):
		"block": return "+%d Block" % amount
		"heal": return "+%d" % int(hit.get("healed", amount))
		"poison": return "%d Poison" % amount
		"stun": return "Stunned"
		"thorns": return "+%d Thorns" % amount
		"remove_block": return "−%d Block" % amount
	return str(amount)

func _effect_tone(kind: String) -> Color:
	match kind:
		"block": return DeepUi.BLOCK
		"heal": return Color("3fd08a")
		"poison": return Color("b46bff")
		"thorns": return Color("ff9d5c")
	return DeepUi.PAPER

func _took(hit: Dictionary) -> void:
	var id: String = str(hit.get("target", ""))
	if not _pets.has(id):
		return
	var entry: Dictionary = _pets[id]
	var model: CrystalCreature = entry.model
	var loss: int = int(hit.get("hp_loss", 0)) + int(hit.get("absorbed", 0))
	if str(hit.get("kind", "")) in ["damage", "lose_hp"] and loss > 0:
		model.hit(0.6)
		_screen._sound_at(model.global_position, "pet_hurt", 0.8)
		_screen._float_world(model.global_position + Vector3(0, 1.1, 0), "-%d" % loss, DeepUi.BAD, 18)
		_screen._fx.sparks(model.global_position + Vector3(0, 0.5, 0), DeepUi.BAD, 10, 2.0, 0.4, 0.05)
	if bool(hit.get("pet_fell", false)):
		_fall(id, true)

func _fall(id: String, animate: bool) -> void:
	var entry: Dictionary = _pets.get(id, {})
	if entry.is_empty() or bool(entry.fell):
		return
	entry.fell = true
	var model: CrystalCreature = entry.model
	var ring: Node3D = entry.ring
	if animate:
		_screen._sound_at(model.global_position, "pet_fall", 0.9)
		var tween: Tween = model.create_tween().set_parallel(true)
		tween.tween_property(model, "rotation:z", deg_to_rad(80.0), 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_property(model, "position:y", model.position.y - 0.15, 0.7)
	else:
		model.rotation.z = deg_to_rad(80.0)
	model.set_process(false)
	ring.visible = false
	var tag: Control = entry.tag
	tag.modulate = Color(0.55, 0.55, 0.6, 0.85)
