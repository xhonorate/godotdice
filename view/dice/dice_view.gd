extends Control
## A single physical die rendered as real 3D geometry inside its own SubViewport.
##
## Face colors and numerals come from the die's face data, so engraved and
## alternative-distribution dice show their true faces. Rolling spins the solid and
## settles it with the rolled physical face turned toward the camera; the animation is
## presentation only and never chooses the result.

const Geometry = preload("res://view/dice/dice_geometry.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const FaceMarks = preload("res://view/dice/face_marks.gd")
const BloodFx = preload("res://view/dice/blood_fx.gd")
const Style = preload("res://view/dice/dice_style.gd")

static func look_of(material: String) -> Dictionary:
	## What a die of `material` is drawn as: its look in dice_style.gd's MATERIALS (empty for a
	## die made of nothing in particular).
	return Style.MATERIALS.get(material, {})

const VIEW_DIRECTION := Vector3(0.0, 0.0, 1.0)
const SPIN_SECONDS := 0.72
const TURN_PER_PIXEL := 0.011
## Past this many faces a numeral cut into one of them is too small to read at tray size, so
## the number it landed on is also written over the settled solid.
const READOUT_SIDES := 20
## A d20's numerals are cut a little larger than its faces' size alone would give them (the
## owner, November 10, 2026: they were hard to read on a phone), still clear of the face's
## edges; the phone, where the dice are smallest, gets the most.
const D20_NUMERAL := 1.14
const D20_NUMERAL_PHONE := 1.22

## A creature's action die carries one move a face instead of a number: each face is colored
## by what kind of move it is and engraved with the move's mark (face_marks.gd), ivory on
## every face but a dud's, where it is slate. Its colors are true colors (sRGB), not shades.
const MOVE_TINTS := {"attack": Color("d72d47"), "guard": Color("2c6ae8"), "meddle": Color("7f4dd1"),
	"mend": Color("3fb57a"), "ready": Color("f1bb25"), "dud": Color("4d5363")}
const MARK_INK := Color("f5e9c8")
const DUD_INK := Color("9aa3b8")
## The engraving's shadow: half-dark, a hair down and right of the mark, just under it.
const MARK_SHADOW := Color(0.0, 0.0, 0.0, 0.5)

@export var live := true
## How the solid's edges are smoothed: drawn this many times larger each way and scaled down to
## the view, not multisampled (T1, the owner, December 6, 2026). On Direct3D 12 a multisampled
## view holds at least 4 MB a buffer however small it is: a die's view cost 14.5 MB with 4x MSAA
## and 1.7 MB drawn at twice the size. Every small 3D view does the same (`supersample`).
const SUPERSAMPLE: float = 2.0

static func supersample(viewport: SubViewport) -> void:
	## A small view's 3D drawn SUPERSAMPLE times larger and scaled down, with no multisampling:
	## at exactly twice the size the bilinear scale down averages four samples a pixel.
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = SUPERSAMPLE
## How loud its tumble is: another player's dice land more quietly than the reader's own.
var hush: float = 1.0

## Interactive views are steered by the reader instead of by the roll: dragging
## turns the solid freely and focus_face() swings one face to the front.
var interactive := false
## Rest turned a little off face-on, the way the dice's pictures are drawn (thumbs.gd), so a
## die in a fight looks like the same die as the one on the dock outside it. The turn is
## slight on purpose: the rolled face looks straight out and its number is the big one, with
## only a sliver of the sides showing to say it is a solid. At a full three-quarter turn the
## side faces' numbers read as loudly as the rolled one ("m6" for a 6, "6 5" for a d8's 5).
var tilt := false
## The Poster rest (the owner's pick, November 27, 2026): a die is seen nearly square on, tipped
## only about the horizontal so a lip of the face below shows under the rolled face (the mockup's
## button-like die); a d8 and the rounder dice tip less, their rolled face a gem in the middle of
## its neighbours.
const FLAT_TILT := Vector3(-0.2, 0.0, 0.0)
const FLAT_TILT_ROUND := Vector3(-0.12, 0.0, 0.0)
## How much of its cell a die at rest fills, across its larger extent (the Poster die: 58 px of the
## dock's 100 px cell; the shipped framing, a 2.55 camera, filled about 0.52). A holder may ask for
## its own.
const FILL: float = 0.68
var fill: float = FILL
## A die that can be thrown or turned is drawn in a view half again as large as its cell all round
## the middle (ROOM), the camera widened to match, so the die is drawn the same size and its hop,
## squash and corners never run off the picture. The view's own rect, input and overlays stay the
## cell. A still picture (a thumbnail's photograph) has no room.
const ROOM: float = 1.5
## The rounded d6 (a flat die only): its corners' radius and the bands they are drawn in.
const ROUND_RADIUS: float = 0.17
const ROUND_BANDS: int = 8
## A face's numeral (and an action die's mark) fades as its face turns away from the reader, over
## FADE_BAND either side of FADE_AT of facing: only what faces the reader is written, the way the
## mockup's dice show one number. A d8's neighbours at rest face 0.39 and stay blank.
const FADE_AT: float = 0.5
const FADE_BAND: float = 0.03
## A d8's numeral is cut larger, the triangle having room for it (the mockup's d8).
const D8_NUMERAL := 1.2
var spin_seconds: float = SPIN_SECONDS
var suspense: bool = false
var suspense_scale: float = 1.0

var die: Dictionary = {}
var roll: Dictionary = {}
var selected := false
var highlighted := false
var accent := Color("e8b661")

var _viewport: SubViewport
var _environment: Environment
var _pivot: Node3D
var _body: MeshInstance3D
var _shell: MeshInstance3D
## The hard shadow (dice_style.gd): the solid again in flat ink, behind it and down and right.
var _drop: MeshInstance3D
var _edge_material: ShaderMaterial
var _drop_material: ShaderMaterial
var _camera: Camera3D
var _container: SubViewportContainer
## The room round the cell (ROOM, or 1 for a still picture), and how far the shadow is pushed
## toward its held offset (0 at rest, 1 held), eased toward `selected`.
var _room: float = 1.0
var _held: float = 0.0
## Every die is flat (dice_style.gd's faces and materials shaders); kept for the pictures that ask.
var _flat: bool = true
## The pivot's turn when the numerals were last faded to it.
var _faded_at: Quaternion = Quaternion(0.0, 0.0, 0.0, 0.0)
var _glow: Control
var _readout: Label
## What a die counts for when that is not the number on the face it shows (an exploding 6
## thrown again onto a 3 counts 9; a Doubled 3 counts 6): a gold capsule at its lower right
## corner, the face left as it is drawn, so a hand reads by what it counts (P5, the owner's
## option B, November 21, 2026).
var _total: PanelContainer
var _total_label: Label
var _labels: Array[Label3D] = []
## An action die's engraved marks (two sprites a face, the shadow first), and whether this
## die is one: built in place of the numerals.
var _marks: Array[Sprite3D] = []
var _marked := false
var _frames: Array = []
var _face_index := 0
var _signature := ""
var _roll_token := ""
var _spin_time := 99.0
var _spin_from := Quaternion.IDENTITY
var _spin_axis := Vector3.UP
var _spin_turns := 2.0
var _target := Quaternion.IDENTITY
var _clock := 0.0
var _manual := Quaternion.IDENTITY
var _goal := Quaternion.IDENTITY
var _dragging := false
var _steered := false
## An exploding face lands on its own number first, then the die is thrown again for each
## extra, and every one lands before it is added. `_chain` is the throws still to come,
## `_chain_face` the face it is showing meanwhile, `_running` what has been added up so far.
var _chain: Array = []
var _chain_face := -1
var _chain_wait := 0.0
var _running := -1

## The total so far, each time the die lands: the first face, then each extra added on.
signal chain_stepped(total: int)

## A die that bleeds (blood, `bleeds` in its look) plays blood_fx.gd's effects: "stream" when
## it is thrown again (`blood_reroll`), "thread" when it feeds on a kill (`blood_fed`). `_fx` is
## the one playing, `_fx_time` how long since it began, `_fx_seed` its seed and `_fx_point`
## its far end (the health ring, the creature) on the canvas. `_fx_layer` draws it: top level,
## so the dock does not clip it, made when an effect starts and freed when it ends.
var _bleeds := false
var _fx := ""
var _fx_time := 0.0
var _fx_seed := 0
var _fx_point := Vector2.ZERO
var _fx_layer: Control

## A die a gem counts hops where it stands and twists, a ring of light going out from it.
const POP_SECONDS := 0.42
var _pop_time := 99.0
var _pop_strength := 1.0
var _pop_axis := Vector3.RIGHT
var _pop_tint := Color.WHITE

static func headless() -> bool:
	return DisplayServer.get_name() == "headless"

func _ready() -> void:
	## A view handed to the reader before it joined the tree keeps its grip: resetting this
	## unconditionally is what made the inspector's die refuse to turn.
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	## Whatever it was told before it had anything to show it with is told to it in full again.
	_told_once = false
	_glow = Control.new()
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.draw.connect(_draw_glow.bind(_glow))
	add_child(_glow)
	## Above the solid whatever order the viewport container lands in.
	_readout = DeepUi.title(self, "", 22, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_readout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readout.z_index = 1
	_readout.visible = false
	_readout.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))
	_readout.add_theme_constant_override("outline_size", 8)
	_build_total()
	if headless():
		return
	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	_container = container
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.disable_3d = false
	supersample(_viewport)
	container.add_child(_viewport)
	_follow_visibility()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.55
	camera.position = Vector3(0, 0, 5)
	camera.near = 0.05
	camera.far = 20.0
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	## Every die is drawn unshaded in flat tones (dice_style.gd): no lamp lights it and it
	## mirrors nothing.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment = environment
	camera.environment = environment
	_viewport.add_child(camera)
	_camera = camera
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	## The ink edge (dice_style.gd): the solid's back faces pushed out across the screen by an even
	## width, so the edge is as thick at every angle (it was the solid scaled 1.055 from its middle,
	## thicker at the corners).
	_shell = MeshInstance3D.new()
	_edge_material = Style.edge_material()
	_shell.material_override = _edge_material
	_pivot.add_child(_shell)
	## The hard shadow, the solid again in flat ink behind it, turning and hopping with it.
	_drop = MeshInstance3D.new()
	_drop_material = Style.shadow_material()
	Style.set_shadow(_drop_material, 0.0)
	_drop.material_override = _drop_material
	_pivot.add_child(_drop)
	_body = MeshInstance3D.new()
	_pivot.add_child(_body)
	_apply_room()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_follow_visibility()
	elif what == NOTIFICATION_RESIZED:
		_place_total()
		_size_edges()
		_sync_readout()
		## A new size is a new texture, drawn empty: a die lying still has stopped rendering, so
		## it is rendered again, or its cell stays black (the target's panel stepping down to its
		## compact head resized its die and left a black square; November 30, 2026).
		_touch()

func _apply_room() -> void:
	## The view's room round its cell and the camera for its die's shape: a die that can be thrown
	## or turned is drawn in a view ROOM times its cell, centred on it (anchors past the cell's own,
	## so it follows the cell however the holder sizes it), and the camera widened by as much, so
	## the die is drawn the same size; at rest it fills `fill` of the cell.
	_room = ROOM if (live or interactive) else 1.0
	if _container != null and is_instance_valid(_container):
		var spread: float = (_room - 1.0) * 0.5
		_container.anchor_left = -spread
		_container.anchor_top = -spread
		_container.anchor_right = 1.0 + spread
		_container.anchor_bottom = 1.0 + spread
		_container.offset_left = 0.0
		_container.offset_top = 0.0
		_container.offset_right = 0.0
		_container.offset_bottom = 0.0
	if _camera != null and is_instance_valid(_camera):
		var shape: String = _shape()
		var turn: Vector3 = tilt_for(shape)
		_camera.size = rest_extent(shape, turn) / maxf(0.2, fill) * _room
	_size_edges()

func _size_edges() -> void:
	## The edge and the shadow's take on it: a share of the cell, at least a pixel.
	if _edge_material == null:
		return
	var cell: float = minf(size.x, size.y)
	if cell <= 1.0:
		return
	var width: float = Style.edge_width(cell, _room)
	_edge_material.set_shader_parameter("width", width)
	_drop_material.set_shader_parameter("width", width)

## The rest silhouette's larger extent, by shape and turn, worked out once each.
static var _extents: Dictionary = {}

static func rest_extent(shape: String, turn: Vector3) -> float:
	## How wide or tall (the larger) a die of `shape` stands at rest under `turn`, its first face
	## to the reader: what the camera frames.
	var key: String = "%s|%s" % [shape, str(turn)]
	if _extents.has(key):
		return float(_extents[key])
	var built: Dictionary = Geometry.solid(shape)
	var reach: float = 0.5
	if not built.frames.is_empty():
		var rest: Quaternion = Quaternion.from_euler(turn) * _aim(built.frames[0])
		reach = 0.0
		for point in built.vertices:
			var at: Vector3 = rest * point
			reach = maxf(reach, maxf(absf(at.x), absf(at.y)))
	_extents[key] = reach * 2.0
	return reach * 2.0

func _follow_visibility() -> void:
	## A die nobody can see draws nothing: a fight keeps every player's tray built and shows
	## one at a time, and a hidden tray's solids would otherwise each render a frame apiece.
	_seen = is_visible_in_tree()
	if _viewport != null and is_instance_valid(_viewport):
		if _seen:
			_touch()
		else:
			_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

## Whether the view is on screen (`_follow_visibility`), and how many more frames the solid
## renders because something about it was just changed (`_touch`).
var _seen: bool = true
var _render_frames: int = 0
var _render_for: float = 0.0
## How often a solid that only sways at rest is rendered again, in seconds.
const SWAY_RENDER: float = 1.0 / 30.0

func _touch(frames: int = 2) -> void:
	## Something about the solid changed (its faces, its material, where it lies): it is
	## rendered for the next few frames whatever else it is doing.
	_render_frames = maxi(_render_frames, frames)
	if _seen and _viewport != null and is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _busy() -> bool:
	## Whether the solid is being moved by anything other than its sway at rest.
	return interactive or _spin_time <= spin_seconds or _running >= 0 or _pop_time < POP_SECONDS

func _steer_viewport(delta: float) -> void:
	## When the solid is rendered. Every die is a 3D pass of its own (five in the tray, one on
	## each creature's tag), which a phone feels, so one that is turning, popping or steered
	## renders every frame; one only swaying at rest renders thirty times a second, its sway
	## too slow for the difference to show; and one lying still renders once more and then
	## not at all, until something about it changes (`_touch`).
	if not _seen or _viewport == null or not is_instance_valid(_viewport):
		return
	if _busy() or _render_frames > 0:
		_render_frames = maxi(0, _render_frames - 1)
		_render_for = 0.0
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		return
	if live:
		_render_for += delta
		if _render_for >= SWAY_RENDER:
			_render_for = fmod(_render_for, SWAY_RENDER)
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			return
	## Rendering once more turns the viewport off by itself once it has.
	if _viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

## What `configure` was last told, as copies (December 5, 2026): a fight tells every die on the
## dock and on the creatures' tags again with every step it plays, and each one used to read its
## faces through, write its number again and render its solid for two more frames whether or not
## anything about it had changed. The die and the roll are the fight's own dictionaries, changed
## in place, so copies are what is compared.
var _told_die: Dictionary = {}
var _told_roll: Dictionary = {}
var _told_once: bool = false

func configure(new_die: Dictionary, new_roll: Dictionary, is_selected: bool, is_highlighted: bool, tint: Color) -> void:
	if _told_once and not interactive and is_selected == selected and is_highlighted == highlighted and tint == accent \
			and new_roll == _told_roll and new_die == _told_die:
		## Told exactly what it shows already: the same solid on the same face, picked or not as it
		## was. Only what the rest of this would still do is done: the number over a die that has
		## stopped is fully written.
		die = new_die
		roll = new_roll
		if is_instance_valid(_readout) and _readout.visible:
			_readout.modulate.a = 1.0 if _spin_time > spin_seconds else 0.0
		if _total != null and is_instance_valid(_total) and _total.visible:
			_total.modulate.a = 1.0 if _spin_time > spin_seconds else 0.0
		return
	_told_once = true
	_told_die = new_die.duplicate(true)
	_told_roll = new_roll.duplicate(true)
	die = new_die
	roll = new_roll
	selected = is_selected
	highlighted = is_highlighted
	accent = tint
	var signature := "%s|%s|%s|%s" % [str(die.get("shape", "D6")), str(die.get("material", "")), _face_values(), str(die.get("pattern", ""))]
	if signature != _signature:
		_signature = signature
		_rebuild()
	_face_index = clampi(int(roll.get("face", 0)), 0, maxi(0, _frames.size() - 1))
	if bool(roll.get("flipped", false)) and _value_at(_face_index) != int(roll.get("value", 0)):
		## A shift lands on a real face and says which; an older one only said the number.
		var shifted_value: int = int(roll.get("value", 0))
		for index in range(_frames.size()):
			if _value_at(index) == shifted_value and _kind_at(index) == "plain":
				_face_index = index
				break
	var resting: int = _face_index
	var thrown: Array = roll.get("chain", []) if str(roll.get("kind", "plain")) == "exploding" else []
	if not thrown.is_empty():
		resting = clampi(int(thrown[thrown.size() - 1].get("face", resting)), 0, maxi(0, _frames.size() - 1))
	if _running >= 0 and _chain_face >= 0:
		_face_index = _chain_face
	else:
		_face_index = resting
	_target = _rest(_face_index)
	var token := "%s#%s#%s#%s" % [str(roll.get("die_id", "")), str(roll.get("rerolls", -1)), str(roll.get("face", -1)), str(roll.get("turn_tag", ""))]
	if bool(roll.get("flipped", false)):
		token += "#shift:%d" % int(roll.get("value", 0))
	if str(roll.get("kind", "plain")) == "tally":
		## A Tally face climbs as it is landed on, so the numeral cut into it is recut and the
		## solid turns over onto the new number rather than changing where it lies.
		token += "#" + str(roll.get("value", 0))
		_relabel(_face_index, DiceIcons.face_text(int(roll.get("value", 0)), "tally"))
	if interactive:
		if not _steered:
			_manual = _target
			_goal = _target
			_steered = true
		_roll_token = token
	elif token != _roll_token:
		_roll_token = token
		_chain = []
		_chain_face = -1
		_running = -1
		if not roll.is_empty():
			if not thrown.is_empty() and is_instance_valid(_pivot):
				## It lands on the face it was thrown onto, and the rest follow.
				_chain = thrown.duplicate()
				_chain_face = clampi(int(roll.get("face", 0)), 0, maxi(0, _frames.size() - 1))
				_running = int(roll.get("base", _value_at(_chain_face)))
				_face_index = _chain_face
				_target = _rest(_face_index)
			_start_spin()
		elif is_instance_valid(_pivot):
			_pivot.quaternion = _target
	elif _spin_time > spin_seconds and is_instance_valid(_pivot):
		_pivot.quaternion = _target
	_sync_readout()
	_sync_total()
	if is_instance_valid(_glow):
		_glow.queue_redraw()
	_touch()

func _sync_readout() -> void:
	## A d24 and up carries its numerals on faces too small to read, so the number it landed
	## on is written over the solid as well. It is not shown while the solid is still turning,
	## and never on a view the reader steers: there the face under the eye is the answer.
	if not is_instance_valid(_readout):
		return
	## An action die has no number to write: its faces carry moves. A die whose rolled numeral
	## comes out under the text floor at the size it is drawn (a d20's two digits on the phone's
	## dock) is written over as well.
	var wanted: bool = (_frames.size() > READOUT_SIDES or _numeral_px() < float(DeepUi.min_text())) and not interactive and not _marked
	_readout.visible = wanted
	if not wanted:
		return
	var value: int = int(roll.get("value", _value_at(_face_index))) if not roll.is_empty() else _value_at(_face_index)
	if _running >= 0:
		value = _running
	_readout.text = str(value)
	_readout.add_theme_font_size_override("font_size", maxi(14, int(minf(size.x, size.y) * 0.42)))
	_readout.modulate.a = 1.0 if _spin_time > spin_seconds else 0.0

func _numeral_px() -> float:
	## How large the rolled face's numeral is set on screen, in canvas pixels (its font size, as a
	## label's is counted against the text floor), or INF when nothing is drawn (headless).
	if _camera == null or not is_instance_valid(_camera) or _face_index < 0 or _face_index >= _labels.size():
		return INF
	var label: Label3D = _labels[_face_index]
	var cell: float = minf(size.x, size.y)
	if not is_instance_valid(label) or cell <= 1.0 or _camera.size <= 0.0:
		return INF
	return label.pixel_size * float(label.font_size) * cell * _room / _camera.size

const TOTAL_GOLD := Color("f2c14e")
const TOTAL_INK := Color("1c1406")

func _build_total() -> void:
	_total = PanelContainer.new()
	_total.name = "Total"
	_total.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_total.z_index = 2
	_total.visible = false
	var pad_x: int = int(round(DeepUi.pt(4))) if DeepUi.phone else 8
	_total.add_theme_stylebox_override("panel", DeepUi.capsule(_total, TOTAL_GOLD, TOTAL_INK.lerp(TOTAL_GOLD, 0.3), 2, pad_x, 0))
	_total_label = DeepUi.label(_total, "", 12 if DeepUi.phone else 20, TOTAL_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_total_label.add_theme_font_override("font", DeepUi.bold_font())
	add_child(_total)
	## A view told its roll before it joined the tree.
	_sync_total()

func total_shown() -> int:
	## The count the gold capsule says, or -1 while it is not up.
	return int(_total_label.text) if _total != null and is_instance_valid(_total) and _total.visible else -1

func _total_value() -> int:
	## What the capsule says, or -1 for none: the die's count when the face it lies on says
	## another number. A Tally face is recut to its count and a blank shows none; a d24 and up
	## writes its count over the solid already; a steered die and an action die carry none.
	if roll.is_empty() or not roll.has("value") or interactive or _marked or _frames.is_empty():
		return -1
	if bool(roll.get("blanked", false)) or _kind_at(_face_index) in ["tally", "blank"]:
		return -1
	if is_instance_valid(_readout) and _readout.visible:
		return -1
	var value: int = _running if _running >= 0 else int(roll.get("value", 0))
	return value if value != _value_at(_face_index) else -1

func _sync_total() -> void:
	if _total == null or not is_instance_valid(_total):
		return
	var value: int = _total_value()
	_total.visible = value >= 0
	if value < 0:
		return
	if _total_label.text != str(value):
		_total_label.text = str(value)
		## Desk pixels by the die's size; on the phone the text floor, in points.
		DeepUi.set_text_size(_total_label, 12 if DeepUi.phone else clampi(int(minf(size.x, size.y) * 0.21), 14, 24))
	_place_total()
	## Never over a die still tumbling: the count would give the throw away before it lands.
	_total.modulate.a = 1.0 if _spin_time > spin_seconds else 0.0

func _place_total() -> void:
	if _total == null or not is_instance_valid(_total) or not _total.visible:
		return
	var box: Vector2 = _total.get_combined_minimum_size()
	_total.size = box
	## Over the solid's lower right corner (the solid fills about the middle 60% of the view),
	## clear of the numeral on its face.
	_total.position = (size * 0.5 + size * Vector2(0.3, 0.27) - box * 0.5).round()

func settle_immediately() -> void:
	## Restored state already knows this face; do not replay a roll on reconnect.
	_spin_time = spin_seconds + 1.0
	_chain = []
	_chain_face = -1
	_running = -1
	if is_instance_valid(_pivot):
		_pivot.quaternion = _target
		_pivot.position = Vector3.ZERO
		_pivot.scale = Vector3.ONE
	_sync_total()
	_touch()

func enable_interaction() -> void:
	## Hands the solid to the reader: the roll no longer drives its orientation.
	interactive = true
	live = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_MOVE
	_spin_time = 99.0
	_sync_readout()
	_sync_total()
	_apply_room()
	_touch()

func running_total() -> int:
	## What the die has added up to so far while an exploding face is still being thrown
	## again, or -1 when it is not.
	return _running

func face_count() -> int:
	return _frames.size()

func face_value(index: int) -> int:
	return _value_at(index)

func orientation() -> Quaternion:
	## Where the reader has turned the solid. Interactive views only.
	return _manual

func focus_face(index: int) -> void:
	## Swings one physical face to the front. Ignored while the reader is dragging.
	if index < 0 or index >= _frames.size() or _dragging:
		return
	_goal = _orientation(index)

func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_goal = _manual
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		# Screen-space turn: pre-multiplying rotates about the camera's own axes.
		var yaw := Quaternion(Vector3.UP, event.relative.x * TURN_PER_PIXEL)
		var pitch := Quaternion(Vector3.RIGHT, event.relative.y * TURN_PER_PIXEL)
		_manual = (yaw * pitch * _manual).normalized()
		_goal = _manual
		accept_event()

func aims_at(index: int) -> bool:
	## True when the settled orientation turns that physical face toward the camera.
	if index < 0 or index >= _frames.size():
		return false
	var facing: Vector3 = _orientation(index) * Vector3(_frames[index].normal)
	return facing.normalized().dot(VIEW_DIRECTION.normalized()) > 0.999

func pop(strength: float = 1.0, tint: Color = Color.WHITE) -> void:
	## Counted: the solid hops and twists on the spot, a little larger for a moment, and a ring
	## of `tint` goes out from under it. Only a die at rest answers; one still in the air is
	## left to land.
	_pop_time = 0.0
	_pop_strength = clampf(strength, 0.2, 2.0)
	_pop_axis = Vector3(randf_range(-1.0, 1.0), randf_range(-0.35, 0.35), randf_range(-0.6, 0.6))
	_pop_axis = _pop_axis.normalized() if _pop_axis.length() > 0.1 else Vector3.RIGHT
	_pop_tint = tint
	if is_instance_valid(_glow):
		_glow.queue_redraw()

func set_highlight(on: bool) -> void:
	if highlighted == on:
		return
	highlighted = on
	if is_instance_valid(_glow):
		_glow.queue_redraw()

func _fade_faces() -> void:
	## Each numeral and mark fades as its face turns away from the reader (FADE_AT, FADE_BAND), so
	## only what faces the reader is written: at rest the rolled face alone, in a throw whatever
	## faces out. Worked out again only when the solid has turned.
	if not is_instance_valid(_pivot):
		return
	var turn: Quaternion = _pivot.quaternion
	if turn.is_equal_approx(_faded_at):
		return
	_faded_at = turn
	for index in range(mini(_labels.size(), _frames.size())):
		var label: Label3D = _labels[index]
		if not is_instance_valid(label):
			continue
		var fade: float = smoothstep(FADE_AT - FADE_BAND, FADE_AT + FADE_BAND, (turn * Vector3(_frames[index].normal)).z)
		label.modulate.a = fade
		label.outline_modulate.a = fade * float(label.get_meta("ring_alpha", 1.0))
		label.visible = fade > 0.001
	for sprite in _marks:
		if not is_instance_valid(sprite):
			continue
		var facing: float = (turn * (sprite as Sprite3D).transform.basis.z.normalized()).z
		var fade: float = smoothstep(FADE_AT - FADE_BAND, FADE_AT + FADE_BAND, facing)
		(sprite as Sprite3D).modulate.a = fade * float(sprite.get_meta("alpha", 1.0))
		sprite.visible = fade > 0.001

func _face_values() -> String:
	## Every face's number and its etching: a face etched where it stands (a carver's needle,
	## a creature's brand) keeps its number, and the solid still has to be recut to show it.
	## An action die's face also says its move's mark and kind: a face re-etched to another
	## move mid-fight is recut too.
	var values: Array = []
	for face in die.get("faces", []):
		var entry: String = ("%s:%s" % [str(face.get("value", 0)), str(face.get("kind", "plain"))]) if face is Dictionary else str(face)
		if face is Dictionary and face.has("mark"):
			entry += ":%s:%s" % [str(face.get("mark", "")), str(face.get("move_kind", ""))]
		values.append(entry)
	return ",".join(values)

static func is_marked(of_die: Dictionary) -> bool:
	## A creature's action die: its faces carry moves (each a mark) instead of numbers.
	for face in of_die.get("faces", []):
		if face is Dictionary and not str(face.get("mark", "")).is_empty():
			return true
	return false

static func _move_kind(face: Variant) -> String:
	## The kind of move a face makes ("kind" on a face is already its etching); a face that
	## does not say counts as a dud.
	var kind: String = str(face.get("move_kind", "dud")) if face is Dictionary else "dud"
	return kind if MOVE_TINTS.has(kind) else "dud"

static func move_tint(face: Variant, index: int) -> Color:
	## An action die's face color: its move's kind, every other face a shade lighter in turn
	## so neighbours of one kind still part at the edge.
	return (MOVE_TINTS[_move_kind(face)] as Color).lightened(0.06 * float(index % 3))

static func mark_ink(face: Variant) -> Color:
	return DUD_INK if _move_kind(face) == "dud" else MARK_INK

func _shape() -> String:
	var declared := str(die.get("shape", "")).to_upper()
	if declared.begins_with("D") and declared.substr(1).is_valid_int():
		return declared
	return Geometry.shape_for_sides(die.get("faces", []).size())

func _palette() -> Dictionary:
	return DiceIcons.die_palette(die)

func _rebuild() -> void:
	var shape := _shape()
	var built := Geometry.solid(shape)
	_frames = built.frames
	var palette := _palette()
	var worn: Dictionary = look_of(str(die.get("material", "")))
	var faces: Array = die.get("faces", [])
	_marked = is_marked(die)
	## Every die is drawn flat (dice_style.gd): a plain die and a creature's action die in their
	## faces' colors, a die made of a material with its material drawn on (December 3, 2026).
	_flat = true
	## Whether it bleeds is the die's, not the renderer's: a headless fight keeps it too.
	_bleeds = bool(worn.get("bleeds", false)) and not _marked
	var colors := PackedColorArray()
	for index in range(_frames.size()):
		if _marked:
			colors.append(move_tint(faces[index] if index < faces.size() else null, index))
			continue
		var value := _value_at(index)
		## A flat die's faces are one color: their tones come from how each is turned.
		var tone: Color = palette.body
		if faces.size() > 0 and value != _nominal(index):
			tone = tone.lerp(Color("ffd166"), 0.35)
		var kind: String = _kind_at(index)
		if kind != "plain":
			tone = tone.lerp(DiceIcons.face_kind_tint(kind), 0.55)
		colors.append(tone)
	# Rims and crystal tips are part of the mesh, but never carry a face value.
	for _i in range(_frames.size(), built.faces.size()):
		colors.append(palette.edge.lightened(0.12))
	if headless():
		return
	## Drawn flat (dice_style.gd): a face per pixel from the solid's planes, the crease between
	## kinds, the rounded d6. Nothing mirrors a studio and no lamp glints on it.
	_touch()
	var flat_mesh: ArrayMesh = Geometry.rounded(shape, ROUND_RADIUS, ROUND_BANDS) if shape == "D6" else Geometry.mesh(shape, colors)
	if worn.is_empty() or _marked:
		_body.material_override = Style.faces_material(shape, colors, Style.groups_of(faces, built.faces.size(), _frames.size(), _marked), built.surface_frames)
	else:
		_body.material_override = Style.material_faces(shape, str(die.get("material", "")), Style.etched_tints(faces, _frames.size()))
	_shell.mesh = flat_mesh
	_body.mesh = flat_mesh
	_drop.mesh = flat_mesh
	_apply_room()
	## Faded afresh to wherever the solid lies, on the next frame.
	_faded_at = Quaternion(0.0, 0.0, 0.0, 0.0)
	for label in _labels:
		if is_instance_valid(label):
			label.queue_free()
	_labels.clear()
	for sprite in _marks:
		if is_instance_valid(sprite):
			sprite.queue_free()
	_marks.clear()
	if _marked:
		_engrave(faces)
		return
	## A material writes its numerals in its own ink (white, ringed in ink, on the busiest faces).
	var numeral: Color = Style.NUMERAL_INK if palette.body.get_luminance() > 0.45 else Color("f4f7fb")
	if not worn.is_empty():
		numeral = Color(str(worn.ink))
	for index in range(_frames.size()):
		var frame: Dictionary = _frames[index]
		var label := Label3D.new()
		label.text = DiceIcons.face_text(_value_at(index), _kind_at(index))
		## Barlow Bold, the Poster dice's numerals (the mockup's `font-weight: 700`).
		label.font = DeepUi.bold_font()
		label.font_size = 96
		label.outline_size = 0
		label.modulate = numeral
		Style.ring_numeral(label, worn)
		label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		label.double_sided = false
		label.shaded = false
		label.no_depth_test = false
		## Blended, not cut, so a numeral fades as its face turns away (`_fade_faces`).
		label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
		label.set_meta("ring_alpha", label.outline_modulate.a)
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_fit_label(label, frame)
		label.transform = Transform3D(Basis(frame.right, frame.up, frame.normal), frame.centre + frame.normal * 0.006)
		_pivot.add_child(label)
		_labels.append(label)

func _engrave(faces: Array) -> void:
	## Each face's mark cut into it where a numeral would be: the mark in ivory (slate on a dud)
	## over a half-dark copy a hair down and right, so it reads as sunk into the face. A
	## triangle has less room round its middle than a square, so its mark is a little smaller.
	for index in range(mini(_frames.size(), faces.size())):
		var face: Variant = faces[index]
		if not face is Dictionary or str(face.get("mark", "")).is_empty():
			continue
		var texture: Texture2D = FaceMarks.texture(str(face.mark))
		var frame: Dictionary = _frames[index]
		var reach: float = float(frame.inradius)
		var across: float = reach * (1.55 if int(frame.get("sides", 4)) == 3 else 1.7)
		var centre: Vector3 = frame.centre
		var shadow_at: Vector3 = centre + Vector3(frame.normal) * 0.006 - Vector3(frame.up) * reach * 0.05 + Vector3(frame.right) * reach * 0.04
		_marks.append(_mark_sprite(texture, MARK_SHADOW, across, frame, shadow_at))
		_marks.append(_mark_sprite(texture, mark_ink(face), across, frame, centre + Vector3(frame.normal) * 0.008))

func _mark_sprite(texture: Texture2D, tint: Color, across: float, frame: Dictionary, at: Vector3) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.modulate = tint
	sprite.pixel_size = across / float(texture.get_width())
	sprite.shaded = false
	sprite.double_sided = false
	## Both blended, so a mark fades as its face turns away (`_fade_faces`); the mark is drawn after
	## its shadow, or the half-dark shadow sorts over it and greys it.
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.render_priority = 2 if tint.a >= 1.0 else 1
	sprite.set_meta("alpha", tint.a)
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.transform = Transform3D(Basis(frame.right, frame.up, frame.normal), at)
	_pivot.add_child(sprite)
	return sprite

func _fit_label(label: Label3D, frame: Dictionary) -> void:
	## Sized to its face for however many characters it shows.
	var digits := maxi(1, label.text.length())
	var span := 0.58 * float(digits) + 0.42
	var shape: String = _shape()
	var grow: float = (D20_NUMERAL_PHONE if DeepUi.phone else D20_NUMERAL) if shape == "D20" else (D8_NUMERAL if shape == "D8" else 1.0)
	label.pixel_size = float(frame.inradius) * 1.5 / (96.0 * span) * grow

func _relabel(index: int, text: String) -> void:
	## One face's text changed after the solid was built (a mirror copying a new number).
	if index < 0 or index >= _labels.size() or index >= _frames.size():
		return
	var label: Label3D = _labels[index]
	if not is_instance_valid(label) or label.text == text:
		return
	label.text = text
	_fit_label(label, _frames[index])
	_touch()

func _kind_at(index: int) -> String:
	var faces: Array = die.get("faces", [])
	if index < faces.size() and faces[index] is Dictionary:
		return str(faces[index].get("kind", "plain"))
	return "plain"

func _value_at(index: int) -> int:
	var faces: Array = die.get("faces", [])
	if index < faces.size():
		var face: Variant = faces[index]
		return int(face.get("value", index + 1)) if face is Dictionary else int(face)
	return index + 1

func _nominal(index: int) -> int:
	return index + 1

static func tilt_for(shape: String, _material: String = "") -> Vector3:
	## The slight turn a die of `shape` rests at in the tray and in its picture: the Poster rest,
	## for every die since its materials are drawn flat too (December 3, 2026).
	return FLAT_TILT if shape == "D6" else FLAT_TILT_ROUND

func _rest(index: int) -> Quaternion:
	return Quaternion.from_euler(tilt_for(_shape())) * _orientation(index) if tilt else _orientation(index)

func _orientation(index: int) -> Quaternion:
	if index < 0 or index >= _frames.size():
		return Quaternion.IDENTITY
	return _aim(_frames[index])

static func _aim(frame: Dictionary) -> Quaternion:
	## The turn that puts `frame`'s face square to the reader, its numeral upright.
	var aim := VIEW_DIRECTION.normalized()
	var swing := Quaternion(Vector3(frame.normal).normalized(), aim)
	var desired := (Vector3.UP - aim * aim.dot(Vector3.UP)).normalized()
	var current := (swing * Vector3(frame.up)).normalized()
	var angle := atan2(current.cross(desired).dot(aim), current.dot(desired))
	return Quaternion(aim, angle) * swing

func _start_spin() -> void:
	if not is_instance_valid(_pivot) or interactive:
		return
	_spin_time = 0.0
	## Each solid tumbles and lands on its own, a little apart from its neighbours, so five
	## dice sound like five dice and not one. A tray out of sight lands in silence.
	if is_visible_in_tree() and hush > 0.0:
		DeepAudio.play("die_tumble", {"volume": 0.45 * hush, "gap": 0.0, "delay": randf() * 0.05})
		DeepAudio.play("die_settle", {"volume": 0.55 * hush, "gap": 0.0, "delay": spin_seconds * randf_range(0.82, 0.98)})
	_spin_from = Quaternion(Vector3(0.4, 1.0, 0.25).normalized(), randf() * TAU)
	_spin_axis = Vector3(randf_range(-1.0, 1.0), randf_range(0.4, 1.0), randf_range(-1.0, 1.0)).normalized()
	_spin_turns = randf_range(1.6, 2.6)

func _process(delta: float) -> void:
	_clock += delta
	if _fx_layer != null:
		## A blood effect plays out on its own layer, on the fight's clock (hurrying the turn
		## hurries it), and the layer goes when it is done.
		_fx_time += delta
		if not BloodFx.active(_fx, _fx_time):
			_end_fx()
		else:
			_fx_layer.queue_redraw()
			if is_instance_valid(_body) and _body.mesh != null:
				_body.set_instance_shader_parameter("pulse", BloodFx.pulse(_fx, _fx_time))
				_touch()
	if not is_instance_valid(_pivot):
		return
	if interactive:
		if not _dragging:
			_manual = _manual.slerp(_goal, clampf(delta * 9.0, 0.0, 1.0)).normalized()
		_pivot.quaternion = _manual
		_pivot.position = Vector3.ZERO
		_pivot.scale = Vector3.ONE
		_fade_faces()
		return
	if is_instance_valid(_readout) and _readout.visible:
		## Written on only once the solid has stopped: a number over a tumbling die would give
		## the roll away before it landed.
		var want: float = 1.0 if _spin_time > spin_seconds else 0.0
		_readout.modulate.a = move_toward(_readout.modulate.a, want, delta * 7.0)
	if _total != null and _total.visible:
		_total.modulate.a = move_toward(_total.modulate.a, 1.0 if _spin_time > spin_seconds else 0.0, delta * 7.0)
	if _spin_time <= spin_seconds:
		_spin_time += delta
		var t := clampf(_spin_time / spin_seconds, 0.0, 1.0)
		var eased := smoothstep(0.55, 1.0, t) if suspense else 1.0 - pow(1.0 - t, 3.0)
		var settled := _spin_from.slerp(_target, eased)
		_pivot.quaternion = Quaternion(_spin_axis, _spin_turns * TAU * (1.0 - eased) + (TAU * 3.0 * t * (1.0 - eased) if suspense else 0.0)) * settled
		_pivot.position = Vector3(0, sin(PI * t) * 0.34, 0)
		var squash := 1.0 + 0.16 * sin(PI * clampf((t - 0.82) / 0.18, 0.0, 1.0))
		_pivot.scale = Vector3(squash, 2.0 - squash, squash) * (1.0 + 0.16 * suspense_scale * sin(PI * t * 0.9) if suspense else 1.0)
		if t >= 1.0:
			_pivot.position = Vector3.ZERO
			_pivot.scale = Vector3.ONE
			_pivot.quaternion = _target
			if _running >= 0:
				chain_stepped.emit(_running)
				_sync_readout()
				_sync_total()
				_chain_wait = 0.22
	elif _running >= 0:
		_throw_again(delta)
	elif live:
		var hop: float = 0.0
		var twist := Quaternion.IDENTITY
		var swell: float = 1.0
		if _pop_time < POP_SECONDS:
			## Up and down again in the first half, a twist that swings back through rest and
			## dies away, and a swell that rings the same way: a die nudged by a finger.
			_pop_time += delta
			var t: float = clampf(_pop_time / POP_SECONDS, 0.0, 1.0)
			var ring: float = exp(-4.0 * t)
			hop = sin(PI * clampf(t * 2.2, 0.0, 1.0)) * 0.3 * _pop_strength
			twist = Quaternion(_pop_axis, sin(t * TAU * 1.6) * ring * 0.55 * _pop_strength)
			swell = 1.0 + 0.2 * _pop_strength * ring * cos(t * TAU * 2.0)
			## Done: one last redraw takes the ring away.
			if _pop_time >= POP_SECONDS and is_instance_valid(_glow):
				_glow.queue_redraw()
		_pivot.position = Vector3(0, sin(_clock * 1.7) * 0.045 + hop, 0)
		_pivot.quaternion = twist * Quaternion(Vector3.UP, sin(_clock * 0.9) * 0.07) * _target
		_pivot.scale = Vector3.ONE * swell
	if is_instance_valid(_glow) and (selected or highlighted or _pop_time < POP_SECONDS):
		_glow.queue_redraw()
	## Picked up, the die stands off its shadow (the holder lifts the die; the shadow is pushed
	## further down and right), eased over a sixth of a second.
	var held_goal: float = 1.0 if selected else 0.0
	if _drop_material != null and not is_equal_approx(_held, held_goal):
		_held = move_toward(_held, held_goal, delta * 6.0)
		Style.set_shadow(_drop_material, _held)
		_touch()
	_fade_faces()
	_steer_viewport(delta)

func _throw_again(delta: float) -> void:
	## The die has landed with throws still owed: after a beat it is picked up and thrown onto
	## the next face, and what it shows is added to the total once it has stopped.
	_chain_wait -= delta
	if _chain_wait > 0.0:
		return
	if _chain.is_empty():
		_running = -1
		_chain_face = -1
		_sync_total()
		return
	var next: Dictionary = _chain.pop_front()
	_chain_face = clampi(int(next.get("face", 0)), 0, maxi(0, _frames.size() - 1))
	_running += int(next.get("value", 0))
	if _chain.is_empty():
		## The last landing reports the figure the rules settled on, which a cap may have trimmed.
		_running = int(roll.get("value", _running))
	_face_index = _chain_face
	_target = _rest(_face_index)
	_start_spin()

func blood_reroll(target: Vector2) -> void:
	## This die bleeds and was thrown again, its owner paying for it in health: blood runs from
	## it to `target` (their health ring, on the canvas). Only a die on screen plays it.
	if _bleeds and is_visible_in_tree():
		_play_fx("stream", target)

func blood_fed(source: Vector2) -> void:
	## Something died and this die fed on it (its face climbs): a thread of blood runs from
	## `source` (where the creature fell, on the canvas) into it. Only a die on screen plays it.
	if _bleeds and is_visible_in_tree():
		_play_fx("thread", source)

func bleeding() -> bool:
	## Whether a blood effect is playing (its layer is up).
	return _fx_layer != null

func _play_fx(kind: String, point: Vector2) -> void:
	## A second effect while one plays takes its place on the same layer.
	_fx = kind
	_fx_time = 0.0
	_fx_seed = randi()
	_fx_point = point
	if _fx_layer == null:
		_fx_layer = Control.new()
		_fx_layer.top_level = true
		_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fx_layer.z_index = 2
		_fx_layer.draw.connect(func() -> void:
			if BloodFx.active(_fx, _fx_time):
				BloodFx.draw_travel(_fx_layer, _fx, _fx_time, _fx_seed, get_global_rect(), _fx_point))
		add_child(_fx_layer)
	_fx_layer.position = Vector2.ZERO
	_fx_layer.size = get_viewport_rect().size

func _end_fx() -> void:
	_fx = ""
	if _fx_layer != null:
		_fx_layer.queue_free()
		_fx_layer = null
	if is_instance_valid(_body) and _body.mesh != null:
		_body.set_instance_shader_parameter("pulse", 0.0)
		_touch()

func _draw_glow(target: Control) -> void:
	var centre := target.size * 0.5
	var radius := minf(target.size.x, target.size.y) * 0.46
	if headless():
		# Fallback presentation when no renderer is available.
		var silhouette := PackedVector2Array()
		var sides := clampi(die.get("faces", []).size(), 3, 12)
		for i in sides:
			silhouette.append(centre + Vector2.from_angle(-PI * 0.5 + TAU * float(i) / float(sides)) * radius)
		target.draw_colored_polygon(silhouette, _palette().body)
	if highlighted and not selected:
		## Lit, not shadowed: a 16% fill of the accent over the dock's near-black panel came out
		## a muddy olive disc that read as a shadow under the dice; a crisp ring of the accent
		## over a barely-there fill points the die out instead. Only a hair of a ring, so the
		## pointer resting on a die is never mistaken for the die being picked (F7, Nov 13).
		target.draw_circle(centre, radius * 1.16, Color(accent, 0.04))
		target.draw_arc(centre, radius * 1.16, 0.0, TAU, 48, Color(accent, 0.45), 1.5, true)
	if _pop_time < POP_SECONDS:
		var t: float = clampf(_pop_time / POP_SECONDS, 0.0, 1.0)
		var fade: float = 1.0 - t
		target.draw_circle(centre, radius * 1.05, Color(_pop_tint, 0.2 * fade * fade))
		target.draw_arc(centre, radius * lerpf(0.95, 1.3, sqrt(t)), 0.0, TAU, 48, Color(_pop_tint, 0.85 * fade), 1.0 + 2.5 * fade, true)
	if selected:
		## Picked to be thrown again: four corner marks that hug the die's own seat (the owner's
		## hotbar review J4, December 1, 2026: the double ring was wider than the gap between dice,
		## so picked dice linked like a chain and ran over the marks under the tray). A hard ink
		## shadow under each, and a slow breath along them. Inside the die's own box, whatever its
		## shape, so it never touches a neighbour.
		var pulse := 0.5 + 0.5 * sin(_clock * 4.2)
		var bright: Color = accent.lightened(0.22 + 0.1 * pulse)
		var side: float = minf(target.size.x, target.size.y)
		var inset: float = side * 0.08
		var box := Rect2(centre - Vector2(side, side) * 0.5 + Vector2(inset, inset), Vector2(side, side) - Vector2(inset, inset) * 2.0)
		var arm: float = side * 0.2
		var width: float = maxf(2.5, side * 0.045)
		var drop: Vector2 = Vector2(width, width) * 0.6
		var corners: Array = [[box.position, Vector2(1, 1)], [Vector2(box.end.x, box.position.y), Vector2(-1, 1)], [box.end, Vector2(-1, -1)], [Vector2(box.position.x, box.end.y), Vector2(1, -1)]]
		for shade in [true, false]:
			for corner in corners:
				var at: Vector2 = Vector2(corner[0]) + (drop if shade else Vector2.ZERO)
				var way: Vector2 = corner[1]
				var tone: Color = Color(0.02, 0.03, 0.06, 0.85) if shade else bright
				target.draw_polyline(PackedVector2Array([at + Vector2(arm * way.x, 0), at, at + Vector2(0, arm * way.y)]), tone, width, true)
