extends Control
## The Rift's door, opened or refused (round 11, the owner's KD_A, December 9, 2026;
## docs/RUN_SHAPE.md "The Rift's door"). A scene over the last mine's final boss hall, played
## with the room's own camera and the door in its far wall (view/battle/rift_door.gd):
##
##   open    the dock goes and the bars come in; the camera goes up the hall to the door, framed
##           centred and close; each keystone leaves its socket on the strip as its drawing, flies
##           to its recess and becomes the keystone in the round: pushed in, turned home with a
##           click, a flash in its mine's color, its channel's light running to the medallion. The
##           medallion lights, the leaves grind apart along the seam, violet light pours out, a
##           flash, "THE RIFT IS OPEN", and the camera pushes into the light as the walk begins.
##   sealed  the keystones the party carries are set the same way; the recess of each one it
##           lacks flashes coral and empty; the channels stall short of the medallion and flicker
##           out; the door shudders and drops dust; SEALED is stamped over it with a line naming
##           what is missing; the keystones fly home and the camera comes back down the hall.
##
## Every frame is a function of the scene's clock (`seek`), so a click, a tap or Space lands on
## the last one at once (`skip`), as the lift's ride does. The one-off moments (a sound, a burst
## of light in the room) are beats, fired as the clock passes them and never on a skip. Fewer
## flashes (ScreenFx.calm) keeps the white flashes and the shake small; a hurried clock
## (Engine.time_scale over 2) leaves the room's bursts out. Nothing of it outlives the scene: the
## overlay frees itself, the door is put back at rest (sealed) or goes with the room (open).

const KeystoneMarks = preload("res://view/run/keystone_marks.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")
const RiftDoor = preload("res://view/battle/rift_door.gd")

signal finished

## How much of the room's height the door fills once the camera has come up to it.
const FILL := 0.7
## The bars, as shares of the room's height.
const BAR_TOP := 0.075
const BAR_BOTTOM := 0.1
const BAR_INK := Color("030208")
const CORAL := Color("ff7a6b")
const VIOLET := Color("9d7bff")

## The open scene's clock (seconds).
const TRAVEL := 1.3
const FLY_START := 1.35
const FLY_EACH := 0.45
const FLY := 0.5
## The slam (round 12, the owner's K_NOTE12: "slam into place"): the keystone lands seated, drives
## DIG into the stone and back over SLAM, and the clock holds HOLD (real time) on the impact. Its
## channel starts filling CHANNEL_AFTER the impact.
const SLAM := 0.14
const DIG := 0.06
const HOLD := 0.04
const CHANNEL_AFTER := 0.08
const CHANNEL := 0.4
const LIT_AT := 0.1
const LIT_FOR := 0.32
const OPEN_FOR := 0.95
const PUSH_IN := 1.4

var kind: String = "open"
var door: Node3D = null
var camera: Camera3D = null
var fx: Node3D = null
var screen_fx: Node = null
## World point -> this overlay's own coordinates.
var project: Callable = Callable()
## The room's rect in this overlay's coordinates: the bars and the words keep to it.
var room_rect: Rect2 = Rect2()
## One a place on the door, in route order: {rect (this overlay's coordinates), node, mine, held}.
var sockets: Array = []
## The missing keystones' names, for the sealed line.
var missing: Array = []

var t: float = 0.0
var playing: bool = false
var done: bool = false
var _skipping: bool = false
var _after: Callable = Callable()
var _beats: Array = []
var _held: Array = []
var _arrive: Array = []
var _eye0: Vector3
var _look0: Vector3
var _fov0: float = 58.0
var _eye1: Vector3
var _look1: Vector3
var _eye2: Vector3
var _look2: Vector3
var _length: float = 6.0
var _lit_at: float = 0.0
var _open_at: float = 0.0
var _miss_at: float = 0.0
var _stamp_at: float = 0.0
var _return_at: float = 0.0
var _flash: float = 0.0
var _rings: Array = []
var _textures: Dictionary = {}

var _title_box: Control = null
var _stamp: Control = null
var _line: Control = null

func _init() -> void:
	name = "RiftScene"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	set_process(false)

# --- setting up ---------------------------------------------------------------------------------

func setup(new_kind: String, new_door: Node3D, new_camera: Camera3D, new_project: Callable, new_sockets: Array, new_missing: Array, room: Rect2) -> void:
	kind = new_kind
	door = new_door
	camera = new_camera
	project = new_project
	sockets = new_sockets
	missing = new_missing
	room_rect = room
	_held = []
	for i in range(door.slots.size()):
		if door.held(i):
			_held.append(i)
	## Where the camera stands now, and where it goes: up the hall to the door, framed so the door
	## fills FILL of the room's height and stands in its middle (the owner: "centered, closer").
	_eye0 = camera.get("home_position") if "home_position" in camera else camera.global_position
	_look0 = camera.get("home_look") if "home_look" in camera else camera.global_position - camera.global_transform.basis.z
	_fov0 = float(camera.get("home_fov")) if "home_fov" in camera else camera.fov
	var tall: float = 6.35 * door.global_transform.basis.get_scale().y
	var middle: Vector3 = door.global_transform * Vector3(0.0, 2.85, RiftDoor.FRONT)
	var half: float = deg_to_rad(_fov0) * 0.5
	var away: float = tall / (FILL * 2.0 * tan(half))
	## The room is a little shorter than the frame where the strip stands over it: aim a touch high.
	_look1 = middle + Vector3(0.0, 0.12, 0.0)
	_eye1 = middle + Vector3(0.0, 0.18, away)
	## The open scene ends pushed in toward the light, at the walk's eye height.
	_look2 = door.global_transform * Vector3(0.0, 1.75, -6.0)
	_eye2 = door.global_transform * Vector3(0.0, 1.95, 1.1)
	_plan()
	_build_words()

func _plan() -> void:
	## The clock: when each keystone lands, and everything after it.
	_beats.clear()
	_arrive.clear()
	var at: float = FLY_START
	for k in range(_held.size()):
		var i: int = _held[k]
		var leave: float = at + FLY_EACH * float(k)
		var land: float = leave + FLY
		_arrive.append(land)
		_beat(leave, "leave", i)
		_beat(land, "slam", i)
	var last: float = (_arrive.back() if not _arrive.is_empty() else FLY_START) + CHANNEL_AFTER + CHANNEL
	_beat(0.0, "begin", -1)
	if kind == "open":
		_lit_at = last + LIT_AT
		_open_at = _lit_at + LIT_FOR + 0.12
		_beat(_lit_at, "lit", -1)
		_beat(_open_at, "grind", -1)
		_beat(_open_at + 0.35, "dust", -1)
		_beat(_open_at + OPEN_FOR * 0.85, "flash", -1)
		_length = _open_at + OPEN_FOR + 0.15 + PUSH_IN
	else:
		_miss_at = last + 0.05
		_stamp_at = _miss_at + 0.85
		_return_at = _stamp_at + 1.35
		_beat(_miss_at, "miss", -1)
		_beat(_miss_at + 0.5, "shudder", -1)
		_beat(_stamp_at, "stamp", -1)
		_beat(_return_at, "home", -1)
		_length = _return_at + 1.0
	_beats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.at) < float(b.at))

func _beat(at: float, what: String, index: int) -> void:
	_beats.append({"at": at, "what": what, "index": index, "fired": false})

func length() -> float:
	return _length

func arrivals() -> Array:
	return _arrive.duplicate()

# --- the words ------------------------------------------------------------------------------------

func _px(desk: float) -> float:
	## Desk pixels, or the phone's points at a phone's share of them.
	return DeepUi.pt(desk * 0.5) if DeepUi.phone else desk

func _text(desk: int) -> int:
	return maxi(int(round(_px(float(desk)))), DeepUi.min_text()) if DeepUi.phone else desk

func _build_words() -> void:
	if kind == "open":
		## THE RIFT IS OPEN, the three keystones under it, and a line.
		var box := VBoxContainer.new()
		box.name = "Opened"
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", int(_px(10)))
		add_child(box)
		var title := Label.new()
		title.name = "Title"
		title.text = "THE RIFT IS OPEN"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_override("font", DeepUi.display_font())
		title.add_theme_font_size_override("font_size", _text(76))
		title.add_theme_color_override("font_color", Color.WHITE)
		title.add_theme_color_override("font_shadow_color", Color("4b2cc0"))
		title.add_theme_constant_override("shadow_offset_x", int(_px(5)))
		title.add_theme_constant_override("shadow_offset_y", int(_px(5)))
		title.add_theme_color_override("font_outline_color", Color("120a30"))
		title.add_theme_constant_override("outline_size", int(_px(8)))
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(title)
		var row := HBoxContainer.new()
		row.name = "Keys"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", int(_px(18)))
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		for i in range(door.slots.size()):
			var mark: TextureRect = KeystoneMarks.mark(row, door.mine_of(i), _px(56))
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var line := Label.new()
		line.name = "Line"
		line.text = "Three keystones set · the way down is open" if door.slots.size() == 3 else "Every keystone set · the way down is open"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_font_override("font", DeepUi.bold_font())
		line.add_theme_font_size_override("font_size", _text(19))
		line.add_theme_color_override("font_color", Color("d9ccff"))
		line.add_theme_color_override("font_outline_color", Color("0c0820"))
		line.add_theme_constant_override("outline_size", int(_px(4)))
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(line)
		box.modulate.a = 0.0
		_title_box = box
		return
	## SEALED, stamped, and the line under the door.
	var stamp := PanelContainer.new()
	stamp.name = "Stamp"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.02, 0.04, 0.62)
	style.border_color = CORAL
	style.set_border_width_all(int(_px(6)))
	style.content_margin_left = _px(24)
	style.content_margin_right = _px(24)
	style.content_margin_top = _px(2)
	style.content_margin_bottom = _px(0)
	style.shadow_color = Color(CORAL, 0.35)
	style.shadow_size = int(_px(14))
	stamp.add_theme_stylebox_override("panel", style)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var word := Label.new()
	word.name = "Word"
	word.text = "SEALED"
	word.add_theme_font_override("font", DeepUi.display_font())
	word.add_theme_font_size_override("font_size", _text(66))
	word.add_theme_color_override("font_color", CORAL)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_child(word)
	add_child(stamp)
	stamp.modulate.a = 0.0
	_stamp = stamp
	var plate := PanelContainer.new()
	plate.name = "SealedLine"
	var back := StyleBoxFlat.new()
	back.bg_color = Color("0a0d18")
	back.border_color = CORAL
	back.border_width_left = int(_px(5))
	back.content_margin_left = _px(20)
	back.content_margin_right = _px(20)
	back.content_margin_top = _px(11)
	back.content_margin_bottom = _px(11)
	plate.add_theme_stylebox_override("panel", back)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", int(_px(4)))
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(lines)
	var first := HBoxContainer.new()
	first.alignment = BoxContainer.ALIGNMENT_CENTER
	first.add_theme_constant_override("separation", int(_px(8)))
	first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(first)
	var short: int = maxi(1, missing.size())
	var lead := _plain(first, "%s %s short:" % [str(Keystones_count(short)).capitalize(), "keystone" if short == 1 else "keystones"], CORAL, true)
	lead.name = "Short"
	for i in range(door.slots.size()):
		if not door.held(i):
			var mark: TextureRect = KeystoneMarks.mark(first, door.mine_of(i), _px(24), "lost")
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said: String = DeepUi.series(missing) if not missing.is_empty() else "a keystone"
	var what := _plain(first, "%s stayed in %s." % [said, "its rock" if short == 1 else "their rocks"], Color("e8edf9"), false)
	what.name = "Missing"
	var second := _plain(lines, "The run is won all the same. Ride the lift home.", Color("aab4d0"), false)
	second.name = "Home"
	second.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.modulate.a = 0.0
	_line = plate

static func Keystones_count(n: int) -> String:
	return load("res://view/run/parts/keystones.gd").count_words(n)

func _plain(parent: Node, text: String, tone: Color, bold: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", DeepUi.bold_font() if bold else DeepUi.body_font())
	label.add_theme_font_size_override("font_size", _text(18))
	label.add_theme_color_override("font_color", tone)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label

# --- playing ----------------------------------------------------------------------------------------

func play(after: Callable = Callable()) -> void:
	_after = after
	playing = true
	t = 0.0
	seek(0.0)
	set_process(true)

func _process(delta: float) -> void:
	if not playing:
		return
	var was: float = t
	t = minf(_length, t + delta)
	_fire(was, t)
	seek(t)
	if t >= _length:
		_finish()

func _gui_input(event: InputEvent) -> void:
	## A click or a tap anywhere lands on the last frame.
	if playing and event is InputEventMouseButton and event.pressed:
		accept_event()
		skip()

func _input(event: InputEvent) -> void:
	if playing and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		skip()

func skip() -> void:
	## Straight to the last frame: nothing on the way is played or heard.
	if not playing:
		return
	_skipping = true
	for beat in _beats:
		beat.fired = true
	t = _length
	_rings.clear()
	seek(t)
	_finish()

func _finish() -> void:
	if done:
		return
	done = true
	playing = false
	set_process(false)
	if kind == "sealed" and door != null and is_instance_valid(door):
		door.rest()
	finished.emit()
	if kind == "open":
		## The gate's still, the first time this player opens the door (docs/SHARDS.md).
		load("res://view/ui/stills.gd").gate_once(self)
	if _after.is_valid():
		_after.call()
	queue_free()

func _fire(from: float, to: float) -> void:
	for beat in _beats:
		if bool(beat.fired) or float(beat.at) > to:
			continue
		if float(beat.at) < from - 0.0001 and from > 0.0:
			beat.fired = true
			continue
		beat.fired = true
		_play_beat(str(beat.what), int(beat.index))

func _busy() -> bool:
	## The room's bursts are left out of a hurried clock, as the fight's are.
	return Engine.time_scale > 2.0 or fx == null or not is_instance_valid(fx)

func _play_beat(what: String, index: int) -> void:
	var tone: Color = KeystoneMarks.tone(door.mine_of(index)) if index >= 0 else VIOLET
	match what:
		"begin":
			DeepAudio.play("depth_card", {"volume": 0.6})
		"leave":
			DeepAudio.play("gleam", {"volume": 0.6, "pitch": 0.9 + 0.08 * float(index)})
			if index < sockets.size() and (sockets[index].get("node", null) is TextureRect) and is_instance_valid(sockets[index].node):
				## The socket it left stands empty for the rest of the scene.
				var node: TextureRect = sockets[index].node
				sockets[index].was = node.texture
				node.texture = KeystoneMarks.texture(door.mine_of(index), "socket", node.size.y)
		"slam":
			## Home in one blow: the heavy slam, stone cracking under it, the mine's chord over it.
			DeepAudio.play("hit_slam", {"volume": 1.0, "pitch": 0.8 - 0.04 * float(_held.find(index)), "gap": 0.0})
			DeepAudio.play("rock_break", {"volume": 0.5, "pitch": 1.15, "gap": 0.0})
			DeepAudio.play("resonance", {"volume": 0.45, "pitch": 1.0 + 0.12 * float(_held.find(index)), "delay": 0.08})
			_rings.append({"at": t, "index": index, "tone": tone})
			if not _busy():
				var spot: Vector3 = door.recess_global(index)
				var out: Vector3 = door.global_transform.basis.z.normalized()
				var stone: Color = Color(door.biome.get("rock", Color("4a4460"))).lightened(0.35)
				## Dust and chips knocked out of the recess, the mine's light flashing off it.
				## The dust bursts from the recess's foot and edges, not over the keystone's face.
				var foot: Vector3 = door.global_transform * (door.recess_point(index) + Vector3(0.0, -RiftDoor.KEY_TALL * 0.55, 0.15))
				for side in [-1.0, 1.0]:
					var edge: Vector3 = door.global_transform * (door.recess_point(index) + Vector3(side * 0.42, -0.1, 0.15))
					fx.puff(edge, stone, 3 if ScreenFx.calm else 8, 0.42, 0.5, 0.15)
				fx.puff(foot, stone, 3 if ScreenFx.calm else 8, 0.45, 0.55, -0.2)
				fx.shards(spot + out * 0.2, stone.darkened(0.15), 4 if ScreenFx.calm else 14, 3.6, 0.08, 0.7)
				fx.sparks(spot + out * 0.15, tone.lightened(0.3), 8 if ScreenFx.calm else 24, 4.0, 0.4, 0.05)
				fx.flash(spot + out * 0.6, tone, 4.0, 3.0, 0.22, 0.0)
			if not ScreenFx.calm:
				## The kick and the held beat: the blow is felt (fewer flashes leaves both out).
				if camera.has_method("add_trauma"):
					camera.call("add_trauma", 0.45)
				## The frame jolts with it, as a creature's heavy blow jolts it.
				if screen_fx != null and is_instance_valid(screen_fx) and screen_fx.has_method("kick"):
					screen_fx.call("kick", 0.9)
				ScreenFx.hold(HOLD, 0.05)
		"lit":
			DeepAudio.play("infinity", {"volume": 0.8})
			if not _busy():
				var at: Vector3 = door.global_transform * Vector3(RiftDoor.MEDALLION.x, RiftDoor.MEDALLION.y, RiftDoor.FRONT + 0.2)
				fx.flash(at, VIOLET, 5.0, 5.0, 0.5, 0.5)
				fx.ring_wave(at, VIOLET, 1.6, 0.5, 0.12)
		"grind":
			DeepAudio.play("cave_rumble", {"volume": 0.9})
			DeepAudio.play("rockfall", {"volume": 0.5, "delay": 0.2})
			if camera.has_method("add_trauma"):
				camera.call("add_trauma", 0.08 if ScreenFx.calm else 0.3)
			if not _busy():
				for y in [0.3, 1.6, 2.9]:
					fx.puff(door.global_transform * Vector3(0.0, y, RiftDoor.LEAF_FRONT + 0.3), Color(0.55, 0.5, 0.6), 10, 0.9, 1.2, 0.5)
		"dust":
			if not _busy():
				fx.dust_fall(24 if ScreenFx.calm else 50)
				fx.rise(door.global_transform * Vector3(0.0, 1.6, RiftDoor.LEAF_FRONT + 0.6), VIOLET.lightened(0.3), 18 if ScreenFx.calm else 40, 1.6, 1.6)
				fx.sparks(door.global_transform * Vector3(0.0, 1.7, RiftDoor.LEAF_FRONT + 0.4), Color("e6dcff"), 14 if ScreenFx.calm else 36, 4.0, 1.0, 0.05)
		"flash":
			DeepAudio.play("unlock", {"volume": 0.9})
			DeepAudio.play("reveal", {"volume": 0.6, "delay": 0.1})
			if not _busy():
				fx.flash(door.global_transform * Vector3(0.0, 1.8, 1.0), Color("e6dcff"), 10.0, 12.0, 0.6, 2.0)
		"miss":
			DeepAudio.play("altar_fizzle", {"volume": 0.8})
			DeepAudio.play("ui_deny", {"volume": 0.5, "delay": 0.25})
		"shudder":
			DeepAudio.play("rock_break", {"volume": 0.7})
			DeepAudio.play("crumble", {"volume": 0.5, "delay": 0.15})
			if camera.has_method("add_trauma"):
				camera.call("add_trauma", 0.1 if ScreenFx.calm else 0.38)
			if not _busy():
				fx.dust_fall(20 if ScreenFx.calm else 46)
				for x in [-2.2, 0.0, 2.2]:
					fx.puff(door.global_transform * Vector3(x, RiftDoor.LINTEL_TOP - 0.2, RiftDoor.FRONT + 0.4), Color(0.5, 0.46, 0.56), 8, 0.7, 1.3, -0.4)
		"stamp":
			DeepAudio.play("contract_seal", {"volume": 0.9})
			if camera.has_method("add_trauma") and not ScreenFx.calm:
				camera.call("add_trauma", 0.18)
		"home":
			DeepAudio.play("gleam", {"volume": 0.45, "pitch": 0.8})

# --- one frame --------------------------------------------------------------------------------------

static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

static func _out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)

static func _span(x: float, a: float, b: float) -> float:
	return clampf((x - a) / maxf(0.0001, b - a), 0.0, 1.0)

func seek(at: float) -> void:
	## Everything as it stands `at` seconds in: the camera, the door, the words, the bars.
	t = at
	if door == null or not is_instance_valid(door):
		return
	_seek_camera(at)
	_seek_door(at)
	_seek_words(at)
	if kind == "open":
		## The flash as the leaves come apart, and the light filling the frame as the camera goes in.
		var peak: float = _open_at + OPEN_FOR * 0.85
		_flash = (0.2 if ScreenFx.calm else 0.55) * clampf(1.0 - absf(at - peak) / 0.28, 0.0, 1.0)
		if screen_fx != null and is_instance_valid(screen_fx) and "flash" in screen_fx:
			var into: float = _span(at, _length - PUSH_IN * 0.55, _length)
			screen_fx.set("flash_color", Color("efe8ff"))
			screen_fx.set("flash", (0.55 if ScreenFx.calm else 0.92) * into * into)
	queue_redraw()

func _seek_camera(at: float) -> void:
	var eye: Vector3 = _eye0
	var look: Vector3 = _look0
	var go: float = _ease(_span(at, 0.0, TRAVEL))
	eye = _eye0.lerp(_eye1, go)
	look = _look0.lerp(_look1, _ease(_span(at, 0.0, TRAVEL * 0.8)))
	if kind == "open":
		var into: float = _span(at, _length - PUSH_IN, _length)
		var k: float = into * into * (3.0 - 2.0 * into)
		eye = eye.lerp(_eye2, k)
		look = look.lerp(_look2, k)
	else:
		var back: float = _ease(_span(at, _return_at, _length))
		eye = eye.lerp(_eye0, back)
		look = look.lerp(_look0, back)
	if "home_position" in camera:
		camera.set("home_position", eye)
		camera.set("home_look", look)
		camera.set("bob", 0.0)
	else:
		camera.look_at_from_position(eye, look, Vector3.UP)

func _seek_door(at: float) -> void:
	## Each keystone home in its recess in turn, its channel lit; then the medallion and the leaves,
	## or the coral recess, the stalled light and the shudder.
	for i in range(door.slots.size()):
		var k: int = _held.find(i)
		if k < 0:
			continue
		var land: float = _arrive[k]
		var shown: bool = at >= land
		if kind == "sealed" and at >= _return_at:
			shown = at < _return_at + 0.05
		## Landed seated: driven DIG into the stone and straight back, lit by the blow.
		var dig: float = -DIG * sin(PI * _span(at, land, land + SLAM)) if at < land + SLAM else 0.0
		var flash: float = clampf(1.0 - (at - land) / 0.4, 0.0, 1.0) if at >= land else 0.0
		door.set_key(i, shown, dig, 0.0, flash)
		var run: float = _span(at, land + CHANNEL_AFTER, land + CHANNEL_AFTER + CHANNEL)
		if kind == "sealed":
			## The light runs most of the way and stops short of the medallion, then sputters out.
			var fill: float = 0.72 * _out(run)
			var flicker: float = 1.0
			if at >= _miss_at + 0.5:
				var dying: float = _span(at, _miss_at + 0.5, _miss_at + 0.95)
				flicker = (0.25 if sin(at * 47.0 + float(i)) > 0.0 else 1.0) * (1.0 - dying)
				if dying >= 1.0:
					fill = 0.0
			door.set_fill(i, fill, flicker)
		else:
			door.set_fill(i, _out(run))
	if kind == "open":
		door.set_lit(_ease(_span(at, _lit_at, _lit_at + LIT_FOR)))
		door.set_open(_ease(_span(at, _open_at, _open_at + OPEN_FOR)))
		door.set_hint(1.0)
	else:
		## The missing recess flashes coral, then stays lit coral until the door is let be.
		var flashing: float = _span(at, _miss_at, _miss_at + 0.5)
		var coral: float = 0.0
		if at >= _miss_at:
			coral = 0.55 + 0.45 * sin((at - _miss_at) * 24.0) if flashing < 1.0 else 0.8
		if at >= _return_at:
			coral = 0.8 * (1.0 - _span(at, _return_at, _return_at + 0.5))
		door.set_miss(coral)
		var shake: float = 1.0 - _span(at, _miss_at + 0.5, _miss_at + 0.95)
		if at >= _miss_at + 0.5 and shake > 0.0:
			var strength: float = (0.025 if ScreenFx.calm else 0.06) * shake
			door.set_shudder(Vector3(sin(at * 91.0) * strength, cos(at * 77.0) * strength * 0.5, 0.0))
		else:
			door.set_shudder(Vector3.ZERO)

func _seek_words(at: float) -> void:
	if _title_box != null:
		var k: float = _ease(_span(at, _open_at + OPEN_FOR * 0.95, _open_at + OPEN_FOR * 0.95 + 0.3))
		var gone: float = _span(at, _length - 0.35, _length)
		_title_box.modulate.a = k * (1.0 - gone)
		_title_box.size = _title_box.get_combined_minimum_size()
		var mid: Vector2 = room_rect.get_center()
		_title_box.position = Vector2(mid.x - _title_box.size.x * 0.5, mid.y - _title_box.size.y * 0.5 + (1.0 - k) * _px(20)).round()
	if _stamp != null:
		var s: float = _span(at, _stamp_at, _stamp_at + 0.15)
		var gone: float = _span(at, _return_at, _return_at + 0.3)
		_stamp.size = _stamp.get_combined_minimum_size()
		_stamp.pivot_offset = _stamp.size * 0.5
		var centre: Vector2 = _door_point(Vector3(0.0, 1.95, RiftDoor.FRONT))
		_stamp.position = (centre - _stamp.size * 0.5).round()
		_stamp.rotation = deg_to_rad(-8.0)
		_stamp.scale = Vector2.ONE * lerpf(1.7, 1.0, _out(s))
		_stamp.modulate.a = minf(1.0, s * 2.0) * (1.0 - gone)
	if _line != null:
		var k: float = _ease(_span(at, _stamp_at + 0.25, _stamp_at + 0.55))
		var gone: float = _span(at, _return_at, _return_at + 0.3)
		_line.size = _line.get_combined_minimum_size()
		var bottom: float = room_rect.end.y - room_rect.size.y * BAR_BOTTOM - _px(16)
		_line.position = Vector2(room_rect.get_center().x - _line.size.x * 0.5, bottom - _line.size.y + (1.0 - k) * _px(12)).round()
		_line.modulate.a = k * (1.0 - gone)

func _door_point(local: Vector3) -> Vector2:
	if not project.is_valid():
		return room_rect.get_center()
	return project.call(door.global_transform * local)

# --- the drawing ------------------------------------------------------------------------------------

func _bars() -> float:
	## How far in the bars are, 0..1.
	var k: float = _ease(_span(t, 0.0, 0.4))
	if kind == "sealed":
		k *= 1.0 - _ease(_span(t, _length - 0.4, _length))
	return k

func _texture(mine: String, edge: float) -> Texture2D:
	var key: String = "%s|%d" % [mine, KeystoneMarks.baked_size(edge)]
	if not _textures.has(key):
		_textures[key] = KeystoneMarks.texture(mine, "held", edge)
	return _textures[key]

func _draw() -> void:
	if door == null or not is_instance_valid(door):
		return
	var k: float = _bars()
	if k > 0.0:
		draw_rect(Rect2(room_rect.position, Vector2(room_rect.size.x, room_rect.size.y * BAR_TOP * k)), BAR_INK)
		var low: float = room_rect.size.y * BAR_BOTTOM * k
		draw_rect(Rect2(Vector2(room_rect.position.x, room_rect.end.y - low), Vector2(room_rect.size.x, low)), BAR_INK)
	## The keystones in flight, out of the strip and home again.
	for k2 in range(_held.size()):
		var i: int = _held[k2]
		var land: float = _arrive[k2]
		var f: float = _span(t, land - FLY, land)
		if f > 0.0 and f < 1.0:
			_draw_flight(i, f, false)
		if kind == "sealed" and t >= _return_at:
			var back: float = _span(t, _return_at + 0.05 * float(k2), _return_at + 0.05 * float(k2) + 0.55)
			if back > 0.0 and back < 1.0:
				_draw_flight(i, 1.0 - back, true)
	## The landings' rings.
	for ring in _rings:
		var p: float = (t - float(ring.at)) / 0.42
		if p < 0.0 or p >= 1.0:
			continue
		var at: Vector2 = _door_point(door.recess_point(int(ring.index)) + Vector3(0, 0, RiftDoor.KEY_THICK))
		var size: float = _recess_px(int(ring.index), 0.0)
		var fade: float = 1.0 - p
		## The flash at the blow's heart, gone in a tenth of a second.
		var burst: float = clampf(1.0 - p / 0.28, 0.0, 1.0)
		if burst > 0.0:
			draw_texture_rect(DeepUi.glow_texture(), Rect2(at - Vector2(size, size) * 1.3, Vector2(size, size) * 2.6), false, Color((ring.tone as Color).lightened(0.4), (0.55 if ScreenFx.calm else 0.95) * burst))
		## The shockwave, thick and fast, then a thin second one behind it.
		var r: float = lerpf(size * 0.45, size * 2.3, _out(p))
		draw_arc(at, r, 0.0, TAU, 48, Color(ring.tone, fade), maxf(1.5, _px(10) * fade + 1.0), true)
		var r2: float = lerpf(size * 0.3, size * 1.5, _out(clampf(p * 1.3 - 0.15, 0.0, 1.0)))
		draw_arc(at, r2, 0.0, TAU, 40, Color(1, 1, 1, fade * 0.8), maxf(1.0, _px(4) * fade), true)
		for j in range(10):
			var a: float = float(j) * TAU / 10.0 + 0.3
			var dir := Vector2(cos(a), sin(a))
			draw_line(at + dir * r * (0.55 + 0.25 * p), at + dir * r * (1.05 + 0.25 * p), Color(1, 1, 1, fade), maxf(1.0, _px(4) * fade), true)
	if _title_box != null and _title_box.modulate.a > 0.0:
		## A dark band behind the words, fading out at its top and bottom, so they hold over the light.
		var band: Rect2 = Rect2(Vector2(room_rect.position.x, _title_box.position.y - _px(26)), Vector2(room_rect.size.x, _title_box.size.y + _px(52)))
		var ink := Color(0.03, 0.016, 0.1, 0.84 * _title_box.modulate.a)
		var soft: float = _px(30)
		draw_rect(Rect2(band.position + Vector2(0, soft), Vector2(band.size.x, band.size.y - soft * 2.0)), ink)
		draw_polygon(PackedVector2Array([band.position, Vector2(band.end.x, band.position.y), Vector2(band.end.x, band.position.y + soft), Vector2(band.position.x, band.position.y + soft)]),
			PackedColorArray([Color(ink, 0.0), Color(ink, 0.0), ink, ink]))
		draw_polygon(PackedVector2Array([Vector2(band.position.x, band.end.y - soft), Vector2(band.end.x, band.end.y - soft), band.end, Vector2(band.position.x, band.end.y)]),
			PackedColorArray([ink, ink, Color(ink, 0.0), Color(ink, 0.0)]))
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.94, 0.92, 1.0, _flash))

func _recess_px(index: int, out: float) -> float:
	## How tall a keystone `out` in front of its recess stands on screen.
	var top: Vector2 = _door_point(door.recess_point(index) + Vector3(0, RiftDoor.KEY_TALL * 0.5, RiftDoor.KEY_THICK + out))
	var low: Vector2 = _door_point(door.recess_point(index) + Vector3(0, -RiftDoor.KEY_TALL * 0.5, RiftDoor.KEY_THICK + out))
	return maxf(8.0, absf(low.y - top.y))

func _draw_flight(index: int, f: float, home: bool) -> void:
	## One keystone between its socket on the strip and its recess: along a swung arc, growing to
	## the size it lands at, turning once and settling at the angle the round keystone takes up.
	var socket: Rect2 = sockets[index].rect if index < sockets.size() else Rect2(room_rect.get_center(), Vector2(24, 24))
	var from: Vector2 = socket.get_center()
	var to: Vector2 = _door_point(door.recess_point(index) + Vector3(0, 0, RiftDoor.KEY_THICK * 0.5))
	var swing: float = [-1.0, 0.0, 1.0][clampi(index, 0, 2)] * _px(120.0)
	var bend: Vector2 = Vector2((from.x + to.x) * 0.5 + swing, minf(from.y, to.y) + _px(60))
	var s0: float = socket.size.y
	var s1: float = _recess_px(index, 0.0)
	var tone: Color = KeystoneMarks.tone(door.mine_of(index))
	var glow: Texture2D = DeepUi.glow_texture()
	## Thrown, not floated: it gathers speed all the way and arrives at full tilt, upright and the
	## size it is seated at, its wake stretching out behind it. Going home it leaves fast and slows.
	var along := func(x: float) -> float: return 1.0 - pow(1.0 - x, 2.0) if home else pow(x, 2.4)
	for ghost in [0.15, 0.1, 0.05, 0.0]:
		var g: float = along.call(clampf(f - ghost, 0.0, 1.0))
		var at: Vector2 = from.lerp(bend, g).lerp(bend.lerp(to, g), g)
		var edge: float = lerpf(s0, s1, g) * (1.0 + 0.3 * sin(PI * g))
		if ghost > 0.0:
			draw_texture_rect(glow, Rect2(at - Vector2(edge, edge) * 0.65, Vector2(edge, edge) * 1.3), false, Color(tone.lightened(0.3), 0.55 - ghost * 2.5))
			continue
		draw_texture_rect(glow, Rect2(at - Vector2(edge, edge) * 1.1, Vector2(edge, edge) * 2.2), false, Color(tone, 0.6))
		draw_texture_rect(_texture(door.mine_of(index), edge), Rect2(at - Vector2(edge, edge) * 0.5, Vector2(edge, edge)), false)

func restore_sockets() -> void:
	## The strip's sockets as they were (a sealed scene's keystones are home again).
	for socket in sockets:
		if socket.has("was") and socket.get("node", null) is TextureRect and is_instance_valid(socket.node):
			(socket.node as TextureRect).texture = socket.was

func _exit_tree() -> void:
	if kind == "sealed":
		restore_sockets()
