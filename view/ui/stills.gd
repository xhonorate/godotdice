extends CanvasLayer
## The stills (docs/SHARDS.md "The stills"; lore page rounds 11 and 12, December 17, 2026): a
## picture filling the screen with writing over it. The picture is one of the game's own halls,
## rendered once and darkened (assets/stills/, made by build/shards/home/make_stills.py), so no
## room is built while a still plays. Two kinds are built (the opening's comes with the tutorial):
##
##   waking  a delver's Birthstone over their own hall (their `home` in the pack's lore section),
##           their name and calling, and their line (`lore.stills.wakings`). At home, as they wake.
##   gate    the open Rift door and the two lines of `lore.stills.gate`: the first time this player
##           opens the door, after the door's own scene, on their own screen (`gate_once`).
##
## How one plays: it fades in from ink over FADE seconds, its writing after. A click, a tap, Space
## or Enter shows the writing at once, and once it shows, moves on. It moves on by itself after its
## reading time (READ_BASE seconds, and one more for every READ_WORDS words). Skip ends the lot:
## Escape on the desktop, a key 44 points tall on the phone (and a phone's back). Stills are played
## as a list (`play`), so the opening can be one. Nothing replays them (the owner, round 12).

const Roster = preload("res://view/home/roster.gd")

const ART: String = "res://assets/stills/"
## Seconds: the fade in from ink, the writing coming up after it, the fade out at the end.
const FADE: float = 0.6
const WRITE_IN: float = 0.45
const OUT: float = 0.25
## The reading time: this many seconds, and one more for every READ_WORDS words.
const READ_BASE: float = 4.0
const READ_WORDS: float = 4.0
## Over everything a screen puts up: the sheets (60 to 63), the menu (55); under the tooltips (120).
const LAYER: int = 90
## The still a player has seen, on their profile, so the gate's plays once.
const SEEN: String = "stills_seen"
## The veils of ink over a picture, as the approved mock laid them: [where, how dark].
const VEIL_WAKING: Array = [[0.0, 0.35], [0.34, 0.5], [0.46, 0.9], [0.62, 1.0]]
const VEIL_GATE: Array = [[0.0, 0.15], [0.48, 0.25], [0.63, 0.9], [0.76, 1.0]]
const VEIL_GATE_PHONE: Array = [[0.0, 0.15], [0.46, 0.25], [0.64, 0.9], [0.76, 1.0]]
## The desk's layout is drawn for its 1600 by 900 canvas and centred in a wider one.
const DESK := Vector2(1600, 900)

signal finished(skipped: bool)

## The one up, if any.
static var _up: CanvasLayer = null

## What plays: a list of stills (`waking`, `gate`), and which of them is up.
var stills: Array = []
var index: int = 0
## Seconds into the still that is up.
var t: float = 0.0
var done: bool = false
var skipped: bool = false
var _after: Callable = Callable()
var _closing: float = -1.0
var _root: Control = null
var _picture: TextureRect = null
var _veil: TextureRect = null
var _glow: TextureRect = null
var _stone: TextureRect = null
var _ink: ColorRect = null
var _writing: VBoxContainer = null
var _hint: Label = null
var _skip: Button = null

# --- what plays ------------------------------------------------------------------------------------

static func waking(character: String) -> Dictionary:
	return {"kind": "waking", "character": character}

static func gate() -> Dictionary:
	return {"kind": "gate"}

static func lines(spec: Dictionary) -> Array:
	## The still's writing, from the pack's lore section, a line a paragraph.
	var book: Dictionary = DeepContent.section("lore").get("stills", {})
	match str(spec.get("kind", "")):
		"waking":
			var said: String = str(book.get("wakings", {}).get(str(spec.get("character", "")), ""))
			return [said] if not said.is_empty() else []
		"gate":
			return Array(book.get("gate", [])).map(func(line: Variant) -> String: return str(line))
	return []

static func words(spec: Dictionary) -> int:
	var count: int = 0
	for line in lines(spec):
		count += str(line).split(" ", false).size()
	return count

static func reading_time(spec: Dictionary) -> float:
	## How long a still stays up when nothing is pressed: READ_BASE seconds and one for every
	## READ_WORDS words of its writing.
	return READ_BASE + float(words(spec)) / READ_WORDS

static func hall_of(character: String) -> String:
	## The hall a delver's waking is pictured over: their `home` in the pack's lore section.
	return str(DeepContent.section("lore").get("delvers", {}).get(character, {}).get("home", DeepProfile.shard_hall(character)))

static func picture_path(spec: Dictionary) -> String:
	if str(spec.get("kind", "")) == "gate":
		return ART + "gate_%s.jpg" % ("phone" if DeepUi.phone else "desk")
	return ART + "hall_%s.jpg" % hall_of(str(spec.get("character", ""))).to_lower()

static func stone_path(character: String) -> String:
	return ART + "stone_%s.webp" % character.to_lower()

static func showing() -> bool:
	## A still is up: a delver's word in a run waits for it.
	return _up != null and is_instance_valid(_up) and not bool(_up.get("done"))

static func current() -> CanvasLayer:
	return _up if showing() else null

static func play(list: Array, after: Callable = Callable(), host: Node = null) -> CanvasLayer:
	## Plays `list` over the screen `host` stands in (the main window with none), then calls
	## `after` once, however it ended. A still already up ends first.
	var shown: Array = list.filter(func(spec: Variant) -> bool: return spec is Dictionary and not lines(spec).is_empty())
	if shown.is_empty():
		if after.is_valid():
			after.call()
		return null
	if showing():
		_up.call("skip")
	var tree := Engine.get_main_loop() as SceneTree
	var at: Node = host.get_viewport() if host != null and host.is_inside_tree() else (tree.root if tree != null else null)
	if at == null:
		if after.is_valid():
			after.call()
		return null
	var still: CanvasLayer = load("res://view/ui/stills.gd").new()
	still.set("stills", shown)
	still.set("_after", after)
	at.add_child(still)
	_up = still
	return still

static func seen(profile: Dictionary, id: String) -> bool:
	var list: Variant = profile.get(SEEN, [])
	return list is Array and (list as Array).has(id)

static func mark_seen(profile: Dictionary, id: String) -> bool:
	## True if it was not seen before.
	if seen(profile, id):
		return false
	if not profile.get(SEEN, null) is Array:
		profile[SEEN] = []
	profile[SEEN].append(id)
	return true

static func gate_once(from: Node) -> CanvasLayer:
	## After the Rift door's own scene opens it (view/run/rift_scene.gd): the gate's still on this
	## player's screen, the first time they open it. The rest of the party is not held up; the run
	## goes on under it. Marked on the player's profile and saved as it starts, so it never plays
	## twice. The profile is the app's, found up the tree from `from`.
	var holder: Node = from.get_parent() if from != null else null
	while holder != null and not holder.get("profile") is Dictionary:
		holder = holder.get_parent()
	if holder == null:
		return null
	var profile: Dictionary = holder.get("profile")
	if not mark_seen(profile, "gate"):
		return null
	var saves: Variant = holder.get("saves")
	if saves is Object and (saves as Object).has_method("save_profile"):
		saves.save_profile(profile)
	return play([gate()], Callable(), from)

# --- the screen --------------------------------------------------------------------------------------

func _ready() -> void:
	layer = LAYER
	name = "Still"
	_root = Control.new()
	_root.name = "StillRoot"
	DeepUi.use_theme(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_root_input)
	add_child(_root)
	_root.resized.connect(_layout)
	_show(0)

func spec() -> Dictionary:
	return stills[index] if index < stills.size() else {}

func _show(at: int) -> void:
	## One still of the list, built afresh and laid out, at its first frame: all ink.
	index = at
	t = 0.0
	for child in _root.get_children():
		child.queue_free()
		_root.remove_child(child)
	var shown: Dictionary = spec()
	var kind: String = str(shown.get("kind", ""))
	var ink := Color("0a0d18")
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.color = ink
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(ground)
	_picture = TextureRect.new()
	_picture.name = "Picture"
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if kind == "waking" else TextureRect.STRETCH_SCALE
	var path: String = picture_path(shown)
	_picture.texture = load(path) if ResourceLoader.exists(path) else null
	_root.add_child(_picture)
	_veil = TextureRect.new()
	_veil.name = "Veil"
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_veil.stretch_mode = TextureRect.STRETCH_SCALE
	_root.add_child(_veil)
	_glow = null
	_stone = null
	if kind == "waking":
		var who: String = str(shown.get("character", ""))
		_glow = TextureRect.new()
		_glow.name = "Glow"
		_glow.texture = DeepUi.glow_texture()
		_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_glow.stretch_mode = TextureRect.STRETCH_SCALE
		_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glow.modulate = Color(Roster.field_tone(DeepStone.birthstone(who)), 0.25)
		_root.add_child(_glow)
		_stone = TextureRect.new()
		_stone.name = "Stone"
		var art: String = stone_path(who)
		_stone.texture = load(art) if ResourceLoader.exists(art) else null
		_stone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_stone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_stone)
	## The ink the picture fades in from.
	_ink = ColorRect.new()
	_ink.name = "Ink"
	_ink.color = ink
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_ink)
	_writing = VBoxContainer.new()
	_writing.name = "Writing"
	_writing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_writing)
	if kind == "waking":
		_write_waking(str(shown.get("character", "")))
	else:
		_write_gate()
	_hint = _text(_root, DeepUi.phone_words("Click to continue"), 17, 12, DeepUi.DIM, DeepUi.semibold_font())
	_hint.name = "Hint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip = null
	if DeepUi.phone or stills.size() > 1:
		_skip = _skip_key()
	_layout()
	_seek()
	## Once its parts have their sizes (a wrapped line knows its height a frame late).
	_layout.call_deferred()

func _px(desk: float, phone_pt: float) -> float:
	## A measure on the desk's 1600 by 900 canvas, or the phone's in points.
	return DeepUi.pt(phone_pt) if DeepUi.phone else desk

func _text(parent: Node, words_said: String, desk: int, phone_pt: int, tone: Color, font: Font) -> Label:
	## A label at the mock's size: desk canvas pixels, or phone points (never under either floor).
	var label := Label.new()
	label.text = words_said
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	var px: int = maxi(int(round(DeepUi.pt(phone_pt))), DeepUi.min_text()) if DeepUi.phone else DeepUi.readable(desk)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tone)
	parent.add_child(label)
	return label

func _spaced(label: Label, height: float) -> void:
	## Lines set `height` times their size apart, as the mock's line-height.
	var px: int = label.get_theme_font_size("font_size")
	var font: Font = label.get_theme_font("font")
	label.add_theme_constant_override("line_spacing", maxi(0, int(round(float(px) * height - font.get_height(px)))))

func _write_waking(who: String) -> void:
	## Their name large over a hard shadow, their calling on a leaning slate strip, their line.
	var character: Dictionary = DeepContent.character(who)
	_writing.add_theme_constant_override("separation", 0)
	var named := _text(_writing, str(character.get("name", who)), 116, 47, DeepUi.PAPER, DeepUi.display_font())
	named.name = "Name"
	named.uppercase = true
	DeepUi.name_look(named, 47 if DeepUi.phone else 116, DeepUi.INK_DEEP)
	var title_row := MarginContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("margin_left", int(_px(16, 7)))
	title_row.add_theme_constant_override("margin_top", int(_px(10, 5)))
	_writing.add_child(title_row)
	var strip := PanelContainer.new()
	strip.name = "Calling"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var face := DeepUi.poster_box(DeepUi.SLATE_HI, Color(0, 0, 0, 0), 0.0, _px(9, 4.5), 0.0)
	face.content_margin_left = _px(18, 9)
	face.content_margin_right = _px(18, 9)
	face.content_margin_top = _px(5, 2.5)
	face.content_margin_bottom = _px(8, 4)
	strip.add_theme_stylebox_override("panel", face)
	title_row.add_child(strip)
	var calling := _text(strip, str(character.get("title", "")), 31, 14, DeepUi.PAPER, DeepUi.display_font())
	calling.name = "Title"
	if not DeepUi.headless():
		calling.material = DeepUi.lean_material()
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size.y = _px(30, 13)
	_writing.add_child(gap)
	for line in lines(waking(who)):
		var said := _text(_writing, str(line), 32, 15, DeepUi.PAPER, DeepUi.semibold_font())
		said.name = "Line"
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_spaced(said, 1.45 if DeepUi.phone else 1.5)

func _write_gate() -> void:
	## The two lines centred under the door, the second quieter.
	_writing.add_theme_constant_override("separation", int(_px(14, 6)))
	var shown: Array = lines(gate())
	for at in range(shown.size()):
		var said := _text(_writing, str(shown[at]), 30, 15, DeepUi.PAPER if at == 0 else DeepUi.MUTED, DeepUi.semibold_font())
		said.name = "Line%d" % (at + 1)
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_spaced(said, 1.4)

func _skip_key() -> Button:
	## Skip: the phone's key, 44 points tall at the foot's right (and the desk's, Esc on it, when
	## a list is playing).
	var key := DeepUi.quiet_button(_root, "", "Skip", skip)
	key.name = "SkipKey"
	key.tooltip_text = "Skip (Esc)"
	key.focus_mode = Control.FOCUS_NONE
	if DeepUi.phone:
		key.custom_minimum_size = Vector2(DeepUi.pt(76), DeepUi.pt(44))
	else:
		key.text = "Skip · Esc"
		key.custom_minimum_size = Vector2(120, 44)
	return key

func _veil_texture(stops: Array, across: bool, from: float, span: float) -> GradientTexture2D:
	## Ink, darkening along the screen at the mock's stops (laid over `span` of the screen from
	## `from`, both shares of it).
	var gradient := Gradient.new()
	var ink := Color("0a0d18")
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for stop in stops:
		offsets.append(clampf(from + float(stop[0]) * span, 0.0, 1.0))
		colors.append(Color(ink, float(stop[1])))
	gradient.offsets = offsets
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(1, 0) if across else Vector2(0, 1)
	texture.width = 256 if across else 4
	texture.height = 4 if across else 256
	return texture

func _layout() -> void:
	if _root == null or _picture == null:
		return
	var canvas: Vector2 = _root.size
	if canvas.x <= 1.0 or canvas.y <= 1.0:
		return
	var phone: bool = DeepUi.phone
	var kind: String = str(spec().get("kind", ""))
	## The desk's design stands in the middle of a wider (or taller) canvas.
	var stage := Rect2(Vector2.ZERO, canvas)
	if not phone:
		stage = Rect2(((canvas - DESK) * 0.5).floor().max(Vector2.ZERO), DESK.min(canvas))
	if kind == "waking":
		_picture.position = Vector2.ZERO
		_picture.size = canvas
		_veil.texture = _veil_texture(VEIL_WAKING, true, stage.position.x / canvas.x, stage.size.x / canvas.x)
		_veil.position = Vector2.ZERO
		_veil.size = canvas
		## The stone where the mock has it, its light behind it.
		var middle: Vector2 = stage.position + (Vector2(DeepUi.pt(195), DeepUi.pt(177)) if phone else Vector2(411, 450))
		var edge: float = _px(622, 260)
		_stone.size = Vector2(edge, edge)
		_stone.position = (middle - _stone.size * 0.5).round()
		var lit: float = _px(622, 272)
		_glow.size = Vector2(lit, lit)
		_glow.position = (middle - _glow.size * 0.5).round()
		## The writing beside it, its middle level with the stone's.
		var left: float = stage.position.x + _px(742, 349)
		var right: float = stage.end.x - (maxf(DeepUi.safe_right, DeepUi.pt(18)) + DeepUi.pt(12) if phone else 64.0)
		var wide: float = minf(_px(767, 456), right - left)
		var tall: float = _measure(wide)
		_writing.position = Vector2(left, middle.y - tall * 0.5).round()
		_writing.size = Vector2(wide, tall)
	else:
		## The door across the top of the screen, as wide as it, the writing on the ink below.
		var art: Texture2D = _picture.texture
		var aspect: float = float(art.get_width()) / float(art.get_height()) if art != null else 2.46
		_picture.position = Vector2.ZERO
		_picture.size = Vector2(canvas.x, roundf(canvas.x / aspect))
		_veil.texture = _veil_texture(VEIL_GATE_PHONE if phone else VEIL_GATE, false, stage.position.y / canvas.y, stage.size.y / canvas.y)
		_veil.position = Vector2.ZERO
		_veil.size = canvas
		var wide: float = _px(1156, 651)
		var tall: float = _measure(wide)
		var foot: float = stage.end.y - _px(107, 66)
		_writing.position = Vector2(stage.get_center().x - wide * 0.5, foot - tall).round()
		_writing.size = Vector2(wide, tall)
	## "Click to continue" centred at the foot, and Skip at its right.
	_hint.size = _hint.get_combined_minimum_size()
	var hint_foot: float = stage.end.y - _px(42, 32)
	_hint.position = Vector2(stage.get_center().x - _hint.size.x * 0.5, hint_foot - _hint.size.y).round()
	if _skip != null:
		_skip.size = _skip.get_combined_minimum_size()
		var right_edge: float = stage.end.x - (maxf(DeepUi.safe_right, DeepUi.pt(18)) if phone else 62.0)
		var foot_edge: float = stage.end.y - (maxf(DeepUi.safe_bottom, DeepUi.pt(10)) + DeepUi.pt(11) if phone else 30.0)
		_skip.position = Vector2(right_edge - _skip.size.x, foot_edge - _skip.size.y).round()

func _measure(wide: float) -> float:
	## The writing set `wide`: each wrapped line given that width before it is measured (a
	## wrapped label is as tall as its width makes it). Returns how tall it all stands.
	for line in _writing.find_children("*", "Label", true, false):
		if (line as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			(line as Label).custom_minimum_size.x = wide
			(line as Label).size = Vector2(wide, (line as Label).size.y)
	_writing.custom_minimum_size.x = wide
	return _writing.get_combined_minimum_size().y

# --- playing -----------------------------------------------------------------------------------------

func written() -> bool:
	## The writing is up in full.
	return t >= FADE + WRITE_IN

func _seek() -> void:
	## Everything as it stands `t` seconds in: the ink lifting off the picture, then the writing.
	if _ink == null:
		return
	_ink.color.a = 1.0 - clampf(t / FADE, 0.0, 1.0)
	var k: float = clampf((t - FADE) / WRITE_IN, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	_writing.modulate.a = k
	_hint.modulate.a = k
	if _skip != null:
		_skip.modulate.a = maxf(0.6, k)

func _process(delta: float) -> void:
	## The still's own clock runs in real time: a hurried fight under the gate's still does not
	## hurry it.
	var real: float = delta / maxf(Engine.time_scale, 0.001)
	if _closing >= 0.0:
		_closing += real
		if _root != null:
			_root.modulate.a = clampf(1.0 - _closing / OUT, 0.0, 1.0)
		if _closing >= OUT:
			queue_free()
		return
	if not done:
		advance(real)

func advance(seconds: float) -> void:
	## The clock, `seconds` on: the still moves on by itself after its reading time.
	if done or stills.is_empty():
		return
	t += seconds
	_seek()
	if t >= reading_time(spec()):
		_next()

func press() -> void:
	## A click, a tap, Space or Enter: the writing at once if it is still coming up, else on.
	if done:
		return
	if not written():
		t = FADE + WRITE_IN
		_seek()
		return
	_next()

func skip() -> void:
	## Skip: every still of the list, at once.
	_end(true)

func _next() -> void:
	if index + 1 < stills.size():
		_show(index + 1)
	else:
		_end(false)

func _end(was_skipped: bool) -> void:
	if done:
		return
	done = true
	skipped = was_skipped
	if _up == self:
		_up = null
	if _root != null:
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for node in _root.find_children("*", "Control", true, false):
			(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	finished.emit(skipped)
	var after: Callable = _after
	_after = Callable()
	if after.is_valid():
		after.call()
	if DeepUi.headless() or not is_inside_tree():
		queue_free()
	else:
		_closing = 0.0

func _root_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_root.accept_event()
		press()

func _input(event: InputEvent) -> void:
	## While a still is up the keyboard is its own.
	if not is_inside_tree():
		return
	if done:
		if event is InputEventKey and _closing >= 0.0:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			press()
		elif event.keycode in [KEY_ESCAPE, KEY_BACK]:
			skip()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_B:
			skip()
		else:
			press()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not done:
		skip()
	elif what == NOTIFICATION_PREDELETE and _up == self:
		_up = null
