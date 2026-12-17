extends Control
## The mine as the party sees it, for the whole run: one World3D holding the room the party
## stands in, and while it walks, the tunnel and the room ahead.
##
## The beats: a room is shown (built at once, or walked into); its business happens (a
## fight, a vein, a stall) while the camera stands at its mark; then the party walks up to
## the crossroads at the far end, where the mouths light with what waits down them; a mouth
## is chosen and the party walks down its tunnel into the next room. A fight seals the
## mouths with a rockfall as it begins and crumbles them when it is won.
##
## The walk is a dolly with a stride. The room ahead is built a slice a frame on the way,
## the air turns from one biome to the next inside the tunnel, and on arrival everything is
## moved back so the new room sits at the origin, which is where every screen that draws on
## the stage expects it. A click on the way jumps straight there.
##
## The stage decides nothing and knows nothing of the rules: it is told which room, which
## way, when to seal the mouths and when to open them.

const Chamber = preload("res://view/battle/chamber.gd")
const Tunnel = preload("res://view/battle/tunnel.gd")
const Mouth = preload("res://view/battle/mouth.gd")
const Rockfall = preload("res://view/battle/rockfall.gd")
const Biomes = preload("res://view/battle/biomes.gd")
const BattleFx = preload("res://view/battle/battle_fx.gd")
const CameraRig = preload("res://view/battle/camera_rig.gd")
const LensFlare = preload("res://view/battle/lens_flare.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")
const Looks = preload("res://view/battle/looks.gd")
const Lowpoly = preload("res://view/battle/lowpoly.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const GemRock = preload("res://view/gems/gem_rock.gd")
const GemView = preload("res://view/gems/gem_view.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const VeinFace = preload("res://view/battle/vein_face.gd")
const ShardMarks = preload("res://view/run/shard_marks.gd")
const KeystoneMarks = preload("res://view/run/keystone_marks.gd")
const Stall = preload("res://view/battle/stall.gd")
const WishingWell = preload("res://view/battle/wishing_well.gd")
const LiftHall = preload("res://view/battle/lift_hall.gd")
const Gatehouse = preload("res://view/battle/gatehouse.gd")
const Hoard = preload("res://view/battle/hoard.gd")
const Altar = preload("res://view/battle/altar.gd")
const CardProps = preload("res://view/battle/card_props.gd")
const OddityProps = preload("res://view/battle/oddity_props.gd")
const DiceGeometry = preload("res://view/dice/dice_geometry.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const RoomLook = preload("res://view/battle/room_look.gd")
const RiftDoor = preload("res://view/battle/rift_door.gd")
## The poster look (lighting B) at the merchant's (the round-11 study, ROOMS11.md): while a stall
## stands, the room's wide lamp and its hanging lamps are taken down, so the goods on the counter,
## each lit by its own light, are the brightest things in the room. Put back when it goes.
## The counter's front faces the lamp: at 0.43 (the study's number) it sat right on the cel
## material's top step and drew as a bright tan slab; at 0.34 it is the middle band.
## Back to full (November 30, 2026: the owner's approved frame has the room lit round the stall,
## and a dimmed room left the stall a dark hole): the goods outshine it by their own light, and the
## counter is a mid-tone of its own (stall.gd). 1.0 leaves the room's lamps alone.
const STALL_KEY: float = 1.0
const STALL_LAMPS: float = 1.0
## The poster look at the crossroads and a landing's ways down: the room's wide lamp is aimed at
## the arena, behind the party once it stands at the forks, so in a mine with no lanterns of its
## own the far wall round the mouths fell to black. A second lamp in the mine's own color washes
## that wall in the lowest lit band (a share of the wide lamp's strength), the mouths glowing
## their own colors over it; the vault over it still falls dark.
const WAYS_LAMP: float = 0.42
## The band of the merchant's view the goods stand in (fractions of the frame), kept clear of
## glowing props.
const STALL_GOODS_ZONE := Rect2(0.08, 0.12, 0.84, 0.42)
const WAYS_LAMP_LANDING: float = 0.3

signal mouth_hovered(index: int)
signal mouth_pressed(index: int)
## A finger held on a mouth (the phone): show where it leads, choose nothing.
signal mouth_held(index: int)
## A way shown but not open yet pressed (a landing's ways down before the respite): say why.
signal mouth_refused(index: int)
signal pick_hovered(id: String)
signal pick_pressed(id: String)
signal pick_inspected(id: String)

const HOME := Vector3(0.0, 2.1, 5.2)
const HOME_LOOK := Vector3(0.0, 1.2, -3.5)
## Where the eye rests in a card room: lower than in a fight, so the forge, the bench or the
## plinth stands clear above the row of cards along the bottom instead of behind it.
const CARD_LOOK := Vector3(0.0, 0.6, -3.0)
## The phone's (December 15, 2026, docs/ODDITIES_DEC14.md N1): its row of cards stands over the
## room's middle, so the eye tips lower still, and the piece stands between the room's line and
## the cards instead of behind them.
const PHONE_CARD_LOOK := Vector3(0.0, -0.6, -3.0)
## Where the party stands at a merchant's counter: a step nearer and a little lower than home,
## along the same line of sight, so the goods read larger (review card R3, November 16, 2026).
const STALL_EYE := Vector3(0.0, 1.85, 3.6)
## Where the party stands to choose a way on: near enough that the mouths are plain.
const CROSSROADS := Vector3(0.0, 2.05, -9.0)
const CROSSROADS_LOOK := Vector3(0.0, 2.1, Chamber.Z_FAR - 2.0)
const EYE := 1.95
const WALK_SECONDS := 3.9
const BASE_FOV := 58.0
## How long each frame of a walk may spend building the room ahead, in microseconds. At
## least one slice is always built; a fixed two a frame put the floor and the vault, the two
## heaviest, into the same frame.
const SLICE_USEC := 3000
## The rockfall that seals a fight: how far across the far wall it reaches, how high it
## stands, and how long from the first block falling to the last one landing.
const SEAL_HALF := 9.6
const SEAL_TALL := 7.2
const SEAL_SECONDS := 1.05
const ENV_FIELDS: Array = ["background_color", "ambient_light_color", "ambient_light_energy", "fog_light_color", "glow_intensity",
	"volumetric_fog_density", "volumetric_fog_albedo", "volumetric_fog_emission", "adjustment_saturation", "adjustment_contrast"]

## The graphics setting: 0 lets the governor decide, 1-3 fixes low, medium or high.
static var quality_pref: int = 0
## Where Auto starts: Medium (4x multisampling), climbing to High (8x) once the machine has
## held 55 frames a second for a while (`_govern`). Starting at High made a weak machine pay
## for 8x buffers (about 350 MB at 1080p) before it could ease off (owner, December 5, 2026).
const AUTO_START: int = 2

## The "Soften edges" setting: FXAA over the room on top of the multisampling (`screen_aa`).
static var soften_pref: bool = false
## How long after the last change of size the viewport waits before it is cut to the new
## pixels, in milliseconds: a drag at the window's corner is not a new render target a frame.
const REFIT_MSEC := 250
## Shared by every stage: the spoils' metal by [color, glow] (`_metal`), the salvage dice by
## their sides (`_die_mesh`). Let go of in `release`.
static var _metals: Dictionary = {}
static var _die_meshes: Dictionary = {}

var camera: Camera3D = null
var fx: Node3D = null
var world: Node3D = null
var viewport: SubViewport = null
var frame: SubViewportContainer = null
var screen_fx: ColorRect = null
## The stylization pass over the 3D frame, under the feedback layer. Off unless picked.
var look: MeshInstance3D = null
var flare: Control = null
var room: Node3D = null
var env: Environment = null
## The place the room was built for: {key, mine, depth, kind, exits, drop}.
var place: Dictionary = {}
## Whether the party walked into the room it stands in; a fight then needs no sweep in.
var arrived_by_walk: bool = false
var quality: int = 3
## A walk held still where it is, for a tool that pictures it.
var frozen: bool = false

var _headless: bool = false
var _warmed: bool = false
var _warmed_in_view: bool = false
## True while `warm_up` draws the hidden room: it is drawn with the room's own multisampling,
## so the shaders it pays for are the ones the shown room uses (`_apply_msaa`).
var _warming: bool = false
var _lantern: SpotLight3D = null
var _lantern_fill: OmniLight3D = null
var _lantern_level: float = 0.0
var _lantern_goal: float = 0.0
var _mouths: Array = []
var _entries: Array = []
var _hovered: int = -1
## "home", "crossroads", "moving" (a stroll inside the room) or "walking" (to the next room).
var _at: String = "home"
## A mouth clicked while the party was still settling in front of the ways on: chosen the
## moment it stands at the crossroads, so the click is not lost to the camera.
var _queued_mouth: int = -1
## The phone takes a mouth on the finger's lift, not its press: a finger held on it instead
## reads where it leads (`mouth_held`). The mouth the finger came down on, or -1.
var _mouth_down: int = -1
## The salvage dice thrown on the floor and their numbers, faded out once the summary opens.
var _salvage_nodes: Array = []
var _falls: Array = []
var _spoils: Array = []
var _travel: Dictionary = {}
var _pending: Array = []
var _crumble_timer: SceneTreeTimer = null
var _picks: Dictionary = {}
var _pick_hover: String = ""
var _business: Node3D = null
var _business_key: String = ""
## Half the width of what stands at the arena, for walking round it; nothing, nothing to round.
var _obstacle: float = 0.0
## The mouths can be clicked from where the party stands (a landing), not only at the crossroads.
var _mouths_live: bool = false
## A landing's ways down stand named but shut until the respite is taken (`shut_ways`): their
## tags are up and greyed, a hover or a hold reads where they lead, a press says why.
var _ways_shut: bool = false
## When the last block of a rockfall lands, in engine milliseconds. A fight waits for it:
## the way out is shut first, and what is waiting in the room rises after.
var _seal_until: int = 0
var _footfall: int = 0
var _slow: float = 0.0
## Seconds over 55 frames a second, how many of them win a step of quality back, and how
## long since the last step back (`_govern`).
var _fast: float = 0.0
var _climb_after: float = 6.0
var _since_climb: float = INF
var _ambient_clock: float = 0.0
var _next_rumble: float = 7.0
## Names in the room (a landing's "Rest", a hoard pedestal's "Small") as 2D words over the
## view: the room is drawn at the canvas's size and stretched to the window, and words drawn
## inside it went soft with everything else. By the instance id of the spot they name.
var _names_layer: Control = null
## Where the room's tags stood last frame and what each names (`_note_tag_hits`).
var _tag_hits: Array = []
## The ways' tags stand over their plaques in this room (`_lay_mouth_tags`).
var _mouth_tags_over: bool = false
var _mouth_tags_room: int = 0
var _names: Dictionary = {}
## When the viewport is next cut to the stage's pixels (`_fit_frame`), in engine
## milliseconds; 0 when nothing is waiting.
var _refit_due: int = 0
## What `_dim_room` took down while a stall stands, to put back: {entry, base} or {light, energy}.
var _dimmed: Array = []
## What `_hide_glow_for` hid while a business stands, to show again: {node} or {multi, index, transform}.
var _hidden_glow: Array = []

func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _headless:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	## A finger held on something in the room opens its close look, as a right-click does.
	load("res://view/ui/tips.gd").hold(self, _hold_look)
	frame = SubViewportContainer.new()
	frame.stretch = true
	## Not anchored to the stage: `_fit_frame` sizes it in the window's pixels and scales it
	## back to the stage, so the room is drawn one texel to one pixel. Nearest, so a texel
	## is never smeared over its neighbours by the filter.
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.positional_shadow_atlas_size = 2048
	frame.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	camera = CameraRig.new()
	viewport.add_child(camera)
	fx = BattleFx.new()
	world.add_child(fx)
	## The party's own lantern, carried: it lights the tunnels, and hands over to each
	## room's lantern mark on arrival.
	_lantern = SpotLight3D.new()
	_lantern.position = Vector3(0.35, -0.2, 0.1)
	_lantern.spot_range = 24.0
	_lantern.spot_angle = 40.0
	_lantern.spot_angle_attenuation = 1.3
	_lantern.light_energy = 0.0
	## The poster look: a low haze only. At 1.3 the lantern lit the tunnel's navy air into a
	## pale wash that hid the bands, the dots and the ink of the walls.
	_lantern.light_volumetric_fog_energy = 0.3
	_lantern.shadow_enabled = false
	camera.add_child(_lantern)
	_lantern_fill = OmniLight3D.new()
	_lantern_fill.position = Vector3(0.3, -0.3, 0.2)
	_lantern_fill.omni_range = 5.5
	_lantern_fill.light_energy = 0.0
	_lantern_fill.shadow_enabled = false
	camera.add_child(_lantern_fill)
	## The stylization pass rides the camera so it is never culled, and draws over the room
	## before the feedback layer paints the vignette and the blows on top of it.
	look = Looks.new()
	camera.add_child(look)
	screen_fx = ScreenFx.new()
	add_child(screen_fx)
	flare = LensFlare.new()
	flare.camera = camera
	flare.viewport = viewport
	flare.transient = fx.flares
	add_child(flare)
	_names_layer = Control.new()
	_names_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_names_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_names_layer)
	visibility_changed.connect(_on_visibility)
	resized.connect(_frame_resized)
	## The window's pixels per canvas unit change with its size (a 1600×900 canvas stretched
	## over it) even when the stage's own size in canvas units does not.
	get_window().size_changed.connect(_frame_resized)
	_set_quality(AUTO_START if quality_pref <= 0 else clampi(quality_pref, 1, 3))
	_fit_frame()

func _on_visibility() -> void:
	## A hidden stage costs nothing: its world stops rendering and stops moving.
	if viewport == null:
		return
	var shown := is_visible_in_tree()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_DISABLED
	world.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	_apply_msaa()
	if shown:
		_fit_frame()

func _wanted_msaa() -> Viewport.MSAA:
	return Viewport.MSAA_8X if quality >= 3 else (Viewport.MSAA_4X if quality == 2 else Viewport.MSAA_DISABLED)

func _apply_msaa() -> void:
	## The room's multisampling, only while the room is on show (or being warmed up). Its
	## buffers are the largest thing the game holds on the graphics card: 196 MB at 8x in a
	## 1440x810 window, more with every pixel of a larger one, and they were held all the while
	## the workshop was up with no room drawn at all (measured December 5, 2026). A hidden stage
	## lets them go; they are made again in the frame the stage is shown.
	if viewport == null:
		return
	var want: Viewport.MSAA = _wanted_msaa() if (is_visible_in_tree() or _warming) else Viewport.MSAA_DISABLED
	if viewport.msaa_3d != want:
		viewport.msaa_3d = want

# --- the frame's pixels ------------------------------------------------------------------------
##
## The room is drawn at the window's own pixels (November 6, 2026). The frame used to fill the
## stage and its viewport took the stage's size in canvas units, 1600×900 on every window, and
## the canvas's stretch then scaled that picture to the window: upscaled and soft on a 1080p or
## 1440p screen, minified without mipmaps on the 1440×810 dev window. Now the viewport has as
## many pixels as the stage covers on screen, and the frame is scaled back to the stage by the
## same ratio, so each texel lands on one pixel. Everything the HUD pins to a place in the room
## goes through `view_scale`, from viewport pixels to stage units.

func _canvas_scale() -> Vector2:
	## Window pixels per unit of the stage: the canvas's stretch, and whatever the stage's
	## ancestors scale it by.
	var scale: Vector2 = (get_viewport().get_screen_transform() * get_global_transform_with_canvas()).get_scale()
	return scale if scale.x > 0.001 and scale.y > 0.001 else Vector2.ONE

static func physical_size(logical: Vector2, scale: Vector2) -> Vector2i:
	## The pixels a box of `logical` canvas units covers on screen: rounded up, so the frame
	## never falls a sliver short of the stage's edge.
	return Vector2i(int(ceil(logical.x * scale.x - 0.001)), int(ceil(logical.y * scale.y - 0.001)))

func _fit_frame() -> void:
	## Cuts the viewport to the stage's pixels and scales the frame back to the stage. A stage
	## not laid out yet (hidden under the workshop, where `warm_up` draws it) takes the window's
	## own pixels, the size it will be shown at.
	if frame == null or viewport == null:
		return
	_refit_due = 0
	var scale: Vector2 = _canvas_scale()
	var pixels: Vector2i = physical_size(size, scale)
	if pixels.x < 64 or pixels.y < 64:
		pixels = get_window().size
	frame.position = Vector2.ZERO
	frame.scale = Vector2.ONE / scale
	if Vector2i(frame.size) != pixels:
		## `stretch` hands the frame's size on to the viewport.
		frame.size = Vector2(pixels)
	if viewport.size != pixels:
		viewport.size = pixels
	_fit_look()

func _fit_look() -> void:
	## The look's widths (the ink's line, a hatch's spacing) are in the viewport's pixels and
	## were set for a viewport of the canvas's size: scaled with the canvas, a line is as thick
	## on a 1440p screen as it was, only sharp.
	if look == null or not Looks.LOOKS.has(look.look):
		return
	var preset: float = float(Looks.LOOKS[look.look].scale)
	var want: float = preset * maxf(0.5, _canvas_scale().y)
	if not is_equal_approx(look.size, want):
		look.dial(-1.0, want)

func _frame_resized() -> void:
	## The stage or the window changed size: the picture already drawn is stretched over the
	## new size at once, and the viewport is cut to the new pixels once the size has held for
	## `REFIT_MSEC`, so a drag at the window's corner is not a new render target a frame.
	if frame == null or viewport == null or not is_inside_tree():
		return
	if viewport.size.x < 64 or viewport.size.y < 64:
		_fit_frame()
		return
	if size.x >= 1.0 and size.y >= 1.0 and frame.size.x >= 1.0 and frame.size.y >= 1.0:
		frame.scale = size / frame.size
	_refit_due = Time.get_ticks_msec() + REFIT_MSEC

func view_scale() -> Vector2:
	## Stage units per viewport pixel.
	if frame == null or viewport == null or viewport.size.x < 1 or viewport.size.y < 1:
		return Vector2.ONE
	return frame.size * frame.scale / Vector2(viewport.size)

static func release() -> void:
	## Drops the shared metal and dice so nothing outlives the renderer on the way out.
	_metals.clear()
	_die_meshes.clear()

func has_room() -> bool:
	return room != null and is_instance_valid(room)

func walking() -> bool:
	return _at == "walking"

func strolling() -> bool:
	## On its feet inside the room, between the mark and the crossroads.
	return _at == "moving"

func at_crossroads() -> bool:
	return _at == "crossroads"

# --- rooms -------------------------------------------------------------------------------------

static func biome_kind(kind: String) -> String:
	## Fights dress their rooms; every other room is the plain biome.
	return kind if kind in ["fight", "elite", "warden"] else "fight"

static func room_seed(p: Dictionary) -> int:
	## A fight room is the room it always was for its mine and depth; other rooms at the same
	## depth (a landing and its Warden's hall) are told apart by what they are.
	var kind: String = str(p.get("kind", "fight"))
	if kind in ["fight", "elite", "warden"]:
		return ("%s|%d" % [str(p.get("mine", "")), int(p.get("depth", 0))]).hash()
	return str(p.get("key", "")).hash()

func _new_room(p: Dictionary, origin: Vector3) -> Dictionary:
	var biome: Dictionary = Biomes.for_depth(str(p.get("mine", DeepContent.starter_mine())), maxi(1, int(p.get("depth", 1))), biome_kind(str(p.get("kind", "fight"))), int(p.get("phase", -1)))
	var made: Node3D = Chamber.new()
	made.quality = quality
	if str(p.get("kind", "")) in ["landing", "head"] or bool(p.get("cage", false)):
		## The room's dressing is planned before the lift hall is built: tell it where the cage
		## will stand, so no crystal hides it.
		made.keep_clear = [Vector2(LiftHall.CAGE.x, LiftHall.CAGE.z)]
		if int(p.get("party", 1)) > 1:
			## And where a party's trading booth will stand.
			made.keep_clear.append(Vector2(LiftHall.TRADE.x, LiftHall.TRADE.z))
		if str(p.get("kind", "")) in ["landing", "head"]:
			## And the old gatehouse the cage comes down in (gatehouse.gd): its ground.
			made.set_meta("gatehouse", Gatehouse.ground_plan())
	if p.get("door", null) is Dictionary:
		## The Rift's door stands in a wall of its own in front of the far wall: the hall's ruins
		## keep this side of it.
		made.set_meta("ruins_back", Chamber.Z_FAR + DOOR_FORWARD + 1.5)
	made.position = origin
	world.add_child(made)
	var steps: Array = made.plan(biome, room_seed(p), int(p.get("exits", 2)), float(p.get("drop", 2.5)))
	steps.append(_dress_mouths.bind(made, bool(p.get("seal", false))))
	if bool(p.get("seal", false)):
		steps.append(_cut_seal.bind(made, room_seed(p)))
	if str(p.get("kind", "")) in ["landing", "head"] or bool(p.get("cage", false)):
		steps.append(_build_hall.bind(made, str(p.kind), room_seed(p), int(p.get("party", 1)) > 1))
		if made.has_meta("gatehouse"):
			steps.append_array(Gatehouse.new().steps_for(made))
	if p.get("door", null) is Dictionary:
		steps.append(_build_door.bind(made, p.door, room_seed(p)))
	return {"room": made, "steps": steps}

# --- the Rift's door (round 11, the owner's KD_A, December 9, 2026) -------------------------------
##
## The last mine's final boss hall in a run with keystones has the Rift's door in its far wall,
## where the way into the Rift would be (view/battle/rift_door.gd): it stands over the one mouth
## the hall has (into the Rift when the door is open, a dark one when it is sealed), and that
## mouth's arch, plaque and tag step out for it. The walk into the Rift still goes down that
## mouth's tunnel, through the door once the scene has opened it (view/run/rift_scene.gd).

## How far in front of the far wall the door's foot stands, set in a wall of its own (the owner's
## "closer, and a larger door"), and how much larger than its own measure it is drawn.
const DOOR_FORWARD := 5.0
const DOOR_SCALE := 1.12

func _build_door(made: Node3D, info: Dictionary, seed_value: int) -> void:
	var door: Node3D = RiftDoor.new()
	door.name = "RiftDoor"
	var foot: Vector3 = made.mouth(0) + Vector3(0.0, 0.0, DOOR_FORWARD)
	foot.y = made.ground(foot.x, foot.z)
	door.position = foot
	door.scale = Vector3.ONE * DOOR_SCALE
	made.add_child(door)
	door.build(made.biome, info.get("slots", []), seed_value + 97, func(x: float) -> float: return (made.ground(foot.x + x * DOOR_SCALE, foot.z + RiftDoor.FRONT * DOOR_SCALE) - foot.y) / DOOR_SCALE)
	made.set_meta("rift_door", door)
	for mouth in made.get_meta("mouths", []):
		if int(mouth.index) == 0:
			mouth.visible = false

func rift_door() -> Node3D:
	## The Rift's door in this room, or null.
	if not has_room() or not room.has_meta("rift_door"):
		return null
	var found: Variant = room.get_meta("rift_door")
	return found if found != null and is_instance_valid(found) else null

## The last boss hall's resting view (round 12, the owner's DOOR_HALL: "a lot of empty floor
## towards the bottom of the screen"): nearer the door and looking a little higher, so the door
## and the cage stand larger and lower and less floor is seen. Every other hall keeps HOME.
const DOOR_HALL_EYE := Vector3(0.0, 2.25, -0.6)
const DOOR_HALL_LOOK := Vector3(0.0, 2.65, -12.0)
## The phone's head (its banner, line and pills) stands taller over the room: the door a little
## lower still, so its crest clears them.
const DOOR_HALL_LOOK_PHONE := Vector3(0.0, 2.95, -12.0)

func rest_by_door() -> void:
	## Comes up to the door hall's resting view: walked there the first time it is shown, in
	## place afterwards. Nothing while anything else has the camera.
	if _headless or rift_door() == null or _at != "home" or not _travel.is_empty():
		return
	var look: Vector3 = DOOR_HALL_LOOK_PHONE if DeepUi.phone else DOOR_HALL_LOOK
	if camera.home_position.distance_to(DOOR_HALL_EYE) < 0.05 and camera.home_look.distance_to(look) < 0.05:
		return
	_stroll(DOOR_HALL_EYE, look, 0.9, "home")

func begin_scene() -> void:
	## A scene has the room (the Rift's door opening or refusing): nothing in it is pointed at,
	## named or walked to until `end_scene`.
	_stop_travel()
	close_ways()
	_hover_pick("")
	_set_hover(-1)
	hush_business_words()
	_at = "scene"

func end_scene() -> void:
	if _at == "scene":
		_at = "home"

func in_scene() -> bool:
	return _at == "scene"

func fade_flash(seconds: float) -> void:
	## The light a scene left over the frame (the Rift's door opening) clears as the walk begins.
	if screen_fx == null:
		return
	var tween := create_tween()
	tween.tween_property(screen_fx, "flash", 0.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _dress_mouths(made: Node3D, bright: bool) -> void:
	## Every way on gets its mouth. A room about to be sealed shows its mouths lit and plain
	## as the party comes in, so the rock that comes down is seen to put the light out.
	var mouths: Array = []
	for way in made.exits:
		var mouth: Node3D = Mouth.new()
		mouth.index = int(way.index)
		mouth.position = made.mouth(int(way.index))
		made.add_child(mouth)
		if bright:
			mouth.configure({"kind": "fight", "color": Color("ffc98a"), "glyph": "arch", "plain": true})
			mouth.set_state("open")
			mouth.brighten()
		mouths.append(mouth)
	made.set_meta("mouths", mouths)

func show_room(p: Dictionary, force: bool = false) -> bool:
	## Puts the party in a room at once, with no walk: a run begun or picked up again, a
	## gallery shot. Returns whether anything was built.
	if _headless:
		place = p
		return false
	if not force and has_room() and str(p.get("key", "")) == str(place.get("key", "")):
		return false
	_stop_travel()
	_clear_room()
	place = p
	var made: Dictionary = _new_room(p, Vector3.ZERO)
	room = made.room
	for step in made.steps:
		(step as Callable).call()
	_settle_in()
	camera.home_position = room_eye(str(p.get("kind", "")))
	camera.home_look = room_look(str(p.get("kind", "")))
	camera.home_fov = BASE_FOV
	camera.bob = 0.0
	camera.reset()
	arrived_by_walk = false
	_at = "home"
	return true

func _clear_room() -> void:
	_dimmed.clear()
	_hidden_glow.clear()
	_clear_spoils()
	clear_picks()
	_business = null
	_business_key = ""
	_obstacle = 0.0
	_mouths_live = false
	_ways_shut = false
	_falls.clear()
	_mouths.clear()
	_entries = []
	_set_hover(-1)
	if has_room():
		room.queue_free()
	room = null

func _lead_eye(look: Vector3, seconds: float = 0.7) -> void:
	## Where a room wants the eye, taken up over a moment rather than snapped to. A room that
	## re-aimed the camera the instant it was arrived in read as a cut in the middle of a
	## step, which is what the jump on walking into a stall or a vein was.
	if camera == null:
		return
	if _headless:
		camera.home_look = look
		return
	var tween := camera.create_tween()
	tween.tween_property(camera, "home_look", look, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

static func room_look(kind: String) -> Vector3:
	## Where the eye settles in a room of this kind: the one value its builder leads the eye
	## to and the walk in aims at, so arriving is not a step and then a pan down (November 5,
	## 2026). The stall sits low and near; an altar's face is read a little higher; a card
	## room's plinth or furniture stands clear above the row of cards; a vein's blocks are
	## looked at closer in. Everything else (a fight, a landing, the shaft head) rests at home.
	if kind == "merchant":
		return Vector3(0.0, 0.85, -3.0)
	if kind == "altar":
		return Vector3(0.0, 1.1, -3.0)
	if kind == "oddity" or kind in DeepDescent.CARD_ROOMS:
		return PHONE_CARD_LOOK if DeepUi.phone else CARD_LOOK
	if kind in DeepDescent.ROCK_ROOMS:
		return HOME_LOOK + Vector3(0, 0.55, -1.0)
	return HOME_LOOK

static func room_eye(kind: String) -> Vector3:
	## Where the party stands in a room of this kind, the partner of `room_look`: the walk in
	## ends here, so the step in and the settle are one move. Only the merchant's counter is
	## stood nearer; every other room keeps home.
	if kind == "merchant":
		return STALL_EYE
	return HOME

func _settle_in() -> void:
	## The room the party now stands in, at the origin: its air, its flares, its mouths. (Its
	## lamps are aimed in its own space by chamber.gd, so moving it here leaves them where meant.)
	env = room.environment()
	camera.environment = env
	room.set_quality(quality, env)
	flare.sources = room.flares
	screen_fx.vignette = 0.42 + 0.12 * float(room.biome.intensity)
	screen_fx.vignette_color = Color(room.biome.background).darkened(0.5)
	screen_fx.desaturate = 0.0
	look.tint(room.biome)
	_mouths = room.get_meta("mouths", []).duplicate()
	_entries = []
	_hovered = -1
	_next_rumble = 5.0

# --- the crossroads ----------------------------------------------------------------------------

func crossroads(entries: Array) -> void:
	## The room's business is done: the way on opens and the party walks up to the forks.
	## `entries` dress the mouths, one per way on: {kind, color, light, glyph, hidden,
	## voters: [Color], mine}.
	if _headless or not has_room():
		return
	_entries = entries
	_ways_shut = false
	_light_ways(WAYS_LAMP)
	for mouth in _mouths:
		var index: int = int(mouth.index)
		if index < entries.size():
			mouth.configure(entries[index])
	if _at == "crossroads":
		_open_mouths()
		return
	if _at == "walking" or (_at == "moving" and str(_travel.get("to", "")) == "crossroads") or _crumble_timer != null:
		return
	var wait: float = _crumble() if not _falls.is_empty() else 0.0
	var spent: Node3D = business()
	if spent != null:
		## A vein that is done sinks into the floor and lets the party through, and so does
		## anything else done with (a stall, a card's furniture, the well): the stroll up to
		## the forks is then a straight walk, not a swerve round the counter.
		wait = maxf(wait, _retire(spent))
	if wait > 0.0:
		_at = "moving"
		_crumble_timer = get_tree().create_timer(wait)
		_crumble_timer.timeout.connect(func() -> void:
			_crumble_timer = null
			if _at == "moving" and _travel.is_empty():
				_open_mouths()
				_clear_forks()
				_stroll(CROSSROADS, CROSSROADS_LOOK, 1.8, "crossroads"))
		return
	_open_mouths()
	_clear_forks()
	_stroll(CROSSROADS, CROSSROADS_LOOK, 1.8, "crossroads")

func _clear_forks() -> void:
	## The forks are looked at from nearer the far wall than the fight: what would glow in the
	## interface's corners from there goes too, once the room's business has gone (once a room;
	## forgotten with the room).
	if has_room() and not room.has_meta("ways_clear"):
		room.set_meta("ways_clear", true)
		_hide_glow_for(CROSSROADS, CROSSROADS_LOOK, [], "ways")

func _open_mouths() -> void:
	for mouth in _mouths:
		mouth.set_state("open" if int(mouth.index) < _entries.size() else "dark")

func mouth_rect(index: int) -> Rect2:
	## Where a mouth (and its plaque) is on the screen, in the stage's own coordinates.
	if not has_room() or index < 0 or index >= room.exits.size() or not _laid_out():
		return Rect2()
	var foot: Vector3 = room.global_transform * room.mouth(index)
	var half: float = Tunnel.WIDTH * 0.5 + 0.2
	var box := Rect2(to_screen(foot + Vector3(-half, 0.0, 0.0)), Vector2.ZERO)
	for corner in [Vector3(half, 0.0, 0.0), Vector3(-half, Tunnel.HEIGHT + 1.6, 0.0), Vector3(half, Tunnel.HEIGHT + 1.6, 0.0)]:
		box = box.expand(to_screen(foot + corner))
	return box

func _mouths_open() -> bool:
	## Whether the ways on can be chosen now: standing at them, or at a landing whose mouths
	## are live.
	return _at == "crossroads" or (_mouths_live and _at == "home")

func _ways_shown() -> bool:
	## Whether the ways on stand named for the party to read: whenever they can be chosen, and at
	## a landing from the moment the party arrives, shut until the respite is taken (review card
	## N4, December 6, 2026: the ways down never had tags, the lift's came only after a station).
	return _mouths_open() or (_ways_shut and _at == "home")

func _mouth_at(local: Vector2) -> int:
	## A way's tag is the way, as its mouth is.
	for hit in _tag_hits:
		if int(hit.mouth) >= 0 and int(hit.mouth) < _entries.size() and (hit.rect as Rect2).has_point(local):
			return int(hit.mouth)
	for mouth in _mouths:
		var index: int = int(mouth.index)
		## A mouth the Rift's door stands over is the door's to press (`rift_door`).
		if not mouth.visible:
			continue
		if index < _entries.size() and mouth_rect(index).grow(12.0).has_point(local):
			return index
	return -1

func _set_hover(index: int) -> void:
	if index == _hovered:
		return
	_hovered = index
	for mouth in _mouths:
		mouth.set_hover(int(mouth.index) == index)
	if camera != null and has_room():
		if index >= 0:
			DeepAudio.play("ui_hover", {"volume": 0.5})
			camera.lean(room.global_transform * (room.mouth(index) + Vector3(0, 1.8, 0)), 0.14)
		else:
			camera.lean(CROSSROADS_LOOK, 0.0)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if index >= 0 else Control.CURSOR_ARROW
	mouth_hovered.emit(index)

func _hold_look() -> Variant:
	## A finger held on something standing in the room opens its close look, as a right-click
	## does; held on nothing, it brings up nothing.
	if _headless or not _at in ["home", "crossroads"]:
		return false
	var looked: String = _pick_under(get_meta("tip_press_at", Vector2(-1000, -1000)))
	if looked.is_empty():
		## Held on a way on: what waits down it, in place of the desk's hover. The lift that
		## follows is not a tap, so nothing is chosen.
		var mouth: int = _mouth_at(get_meta("tip_press_at", Vector2(-1000, -1000))) if _ways_shown() else -1
		if mouth < 0:
			return false
		_mouth_down = -1
		DeepAudio.play("ui_tap", {"volume": 0.6})
		## The way held lights as a pointed-at one does (a finger's touch no longer hovers it).
		_set_hover(mouth)
		mouth_held.emit(mouth)
		return true
	pick_inspected.emit(looked)
	return true

func _press_way(index: int) -> void:
	## A way on pressed (a click, or a finger's tap as it lifts): taken while the ways can be
	## chosen; while they stand shut, the screen says why instead of nothing happening.
	if _mouths_open():
		DeepAudio.play("ui_confirm", {"volume": 0.7})
		mouth_pressed.emit(index)
	else:
		DeepAudio.play("ui_back", {"volume": 0.6})
		mouth_refused.emit(index)

func _gui_input(event: InputEvent) -> void:
	if _headless:
		return
	var still: bool = _at in ["home", "crossroads"]
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and still:
		## Things are clicked on the release, so a press that becomes a drag is not a click.
		## A click on nothing in particular is reported too: it puts down whatever was picked up.
		## A finger held for the close look (`_hold_look`) is not a click either.
		var down_on: int = _mouth_down
		_mouth_down = -1
		if load("res://view/ui/tips.gd").held(self):
			accept_event()
			return
		var picked: String = _pick_under(event.position)
		pick_pressed.emit(picked)
		if not picked.is_empty():
			accept_event()
		elif down_on >= 0 and _ways_shown() and _mouth_at(event.position) == down_on:
			## The phone's tap on a way on, taken as the finger lifts from it; on a way not open
			## yet, the tap asks why.
			_press_way(down_on)
			accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and still:
		## Right-click anything standing in the room for the close look, the same as a stone
		## on the rail: a stall's goods and a Warden's hoard are read before they are bought
		## or taken, not after.
		var looked: String = _pick_under(event.position)
		if not looked.is_empty():
			pick_inspected.emit(looked)
			accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _at == "walking":
			hurry()
			accept_event()
		elif _ways_shown() and _pick_under(event.position).is_empty():
			var index: int = _mouth_at(event.position)
			if index >= 0:
				if DeepUi.phone:
					## On the phone the lift takes it (above), so a hold can read it instead.
					_mouth_down = index
				else:
					_press_way(index)
				accept_event()
		elif _at == "moving" and str(_travel.get("to", "")) == "crossroads" and _pick_under(event.position).is_empty():
			var index: int = _mouth_at(event.position)
			if index >= 0:
				_queued_mouth = index
				DeepAudio.play("ui_confirm", {"volume": 0.7})
				accept_event()
	elif event is InputEventMouseMotion:
		var over: String = _pick_under(event.position) if still else ""
		_hover_pick(over)
		var way: int = _mouth_at(event.position) if _ways_shown() and over.is_empty() else -1
		## On the phone a finger coming down on a way (or moving on it while held) is not a hover:
		## a tap takes the way and a hold reads where it leads (`_hold_look`). Hovered, the vein's
		## card opened over its own tag and the finger's lift landed on the card, not the way
		## (December 5, 2026). Off every way, the card still goes.
		if DeepUi.phone and way >= 0:
			way = _hovered
		_set_hover(way)
		if not over.is_empty():
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and is_visible_in_tree()):
		return
	if _at == "walking" and event.keycode in [KEY_SPACE, KEY_ENTER]:
		hurry()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_F9 and look != null:
		## Walks the stylization passes while the game is running, so a look can be judged
		## against the room it has to live in rather than against a still.
		Looks.pref = look.cycle(-1 if event.shift_pressed else 1)
		_fit_look()
		print("look: %s - %s" % [Looks.pref, str(Looks.LOOKS[Looks.pref].name)])
		get_viewport().set_input_as_handled()

# --- things to point at --------------------------------------------------------------------------
##
## What a room's business is done with: a spot on a vein, an item on a stall's counter, the
## campfire at a landing. Each is registered with a node and the size of the box it fills,
## and the stage reports when one is pointed at or clicked. One can also be dragged from
## (a stall's goods) or dropped on (the scales, the lens), with what that means left to
## whoever registered it.

func add_pick(id: String, node: Node3D, half: Vector3, options: Dictionary = {}) -> void:
	## options: hover (Callable(bool)), drag (Callable() -> data or null), preview (Callable() ->
	## Control), accepts (Callable(data) -> bool), drop (Callable(data)), enabled (bool).
	var entry: Dictionary = {"node": node, "half": half, "enabled": bool(options.get("enabled", true))}
	entry.merge(options, true)
	_picks[id] = entry

func enable_pick(id: String, on: bool) -> void:
	if _picks.has(id):
		_picks[id].enabled = on
		if not on and _pick_hover == id:
			_hover_pick("")

func remove_pick(id: String) -> void:
	if _pick_hover == id:
		_hover_pick("")
	_picks.erase(id)

func has_pick(id: String) -> bool:
	return _picks.has(id)

func pick_ids() -> Array:
	## Every registered thing's id, for whoever lays a button over the room and would not
	## stand it on one.
	return _picks.keys()

func clear_picks() -> void:
	_hover_pick("")
	_picks.clear()

func pick_rect(id: String) -> Rect2:
	## Where a registered thing is on the screen, in the stage's own coordinates.
	var entry: Dictionary = _picks.get(id, {})
	if entry.is_empty() or not is_instance_valid(entry.node) or not _laid_out():
		return Rect2()
	var node: Node3D = entry.node
	var half: Vector3 = entry.half
	var offset: Vector3 = entry.get("offset", Vector3.ZERO)
	var corners: Array = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var corner: Vector3 = node.global_transform * (offset + Vector3(half.x * sx, half.y * sy, half.z * sz))
				if not camera.is_position_behind(corner):
					corners.append(corner)
	if corners.is_empty():
		return Rect2()
	## All the corners through the steady view in one go, rather than the camera moved and
	## put back for each.
	var project := func() -> Variant:
		var seen: Array = []
		for corner in corners:
			seen.append(camera.unproject_position(corner))
		return seen
	var points: Array = _steady(project)
	var stretch: Vector2 = view_scale()
	var box := Rect2()
	var first: bool = true
	for point in points:
		var at: Vector2 = (point as Vector2) * stretch + frame.position
		box = Rect2(at, Vector2.ZERO) if first else box.expand(at)
		first = false
	return box

func _pick_under(local: Vector2, wanted: Callable = Callable()) -> String:
	## The smallest registered thing under a point, of those `wanted` allows. A thing's tag is
	## the thing (a stall's Sell takes a stone dropped on it as its scales do).
	for hit in _tag_hits:
		var named: String = str(hit.pick)
		if named.is_empty() or not _picks.has(named) or not (hit.rect as Rect2).has_point(local):
			continue
		var held: Dictionary = _picks[named]
		if not bool(held.enabled) or not is_instance_valid(held.node) or (wanted.is_valid() and not bool(wanted.call(held))):
			continue
		return named
	var best: String = ""
	var best_area: float = INF
	for id in _picks:
		var entry: Dictionary = _picks[id]
		if not bool(entry.enabled) or not is_instance_valid(entry.node):
			continue
		if wanted.is_valid() and not bool(wanted.call(entry)):
			continue
		var box: Rect2 = pick_rect(str(id))
		if box.size == Vector2.ZERO or not box.grow(6.0).has_point(local):
			continue
		var area: float = box.size.x * box.size.y
		if area < best_area:
			best_area = area
			best = str(id)
	return best

func _hover_pick(id: String) -> void:
	if id == _pick_hover:
		return
	var old: Dictionary = _picks.get(_pick_hover, {})
	if not old.is_empty() and (old.get("hover", Callable()) as Callable).is_valid():
		(old.hover as Callable).call(false)
	_pick_hover = id
	var entry: Dictionary = _picks.get(id, {})
	if not entry.is_empty():
		if (entry.get("hover", Callable()) as Callable).is_valid():
			(entry.hover as Callable).call(true)
		DeepAudio.play("ui_hover", {"volume": 0.4})
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not id.is_empty() else Control.CURSOR_ARROW
	pick_hovered.emit(id)

func _get_drag_data(at: Vector2) -> Variant:
	if _at in ["walking", "moving"]:
		return null
	var id: String = _pick_under(at, func(entry: Dictionary) -> bool: return (entry.get("drag", Callable()) as Callable).is_valid())
	if id.is_empty():
		return null
	var entry: Dictionary = _picks[id]
	var data: Variant = (entry.drag as Callable).call()
	if data == null:
		return null
	if (entry.get("preview", Callable()) as Callable).is_valid():
		var shown: Control = (entry.preview as Callable).call()
		shown.modulate = Color(1, 1, 1, 0.85)
		set_drag_preview(DeepUi.held(shown))
	DeepAudio.play("die_pick", {"gap": 0.0, "volume": 0.7})
	return data

func _drop_target(at: Vector2, data: Variant) -> String:
	if not data is Dictionary:
		return ""
	return _pick_under(at, func(entry: Dictionary) -> bool:
		var accepts: Callable = entry.get("accepts", Callable())
		return accepts.is_valid() and bool(accepts.call(data)))

func _can_drop_data(at: Vector2, data: Variant) -> bool:
	var id: String = _drop_target(at, data)
	_hover_pick(id)
	return not id.is_empty()

func _drop_data(at: Vector2, data: Variant) -> void:
	var id: String = _drop_target(at, data)
	if not id.is_empty():
		(_picks[id].drop as Callable).call(data)

func _notification(what: int) -> void:
	## While something is being dragged, whatever would take it glows.
	if what == NOTIFICATION_DRAG_BEGIN or what == NOTIFICATION_DRAG_END:
		var data: Variant = get_viewport().gui_get_drag_data() if what == NOTIFICATION_DRAG_BEGIN else null
		for id in _picks:
			var entry: Dictionary = _picks[id]
			var accepts: Callable = entry.get("accepts", Callable())
			var hover: Callable = entry.get("hover", Callable())
			if accepts.is_valid() and hover.is_valid() and is_instance_valid(entry.node):
				hover.call(data is Dictionary and bool(accepts.call(data)))

# --- a room's business -----------------------------------------------------------------------------
##
## The thing a room is for stands where a fight would: an outcrop of vein, a stall's counter,
## the hoard's pedestals. The party strolls round it on the way to the crossroads.

func business() -> Node3D:
	return _business if _business != null and is_instance_valid(_business) else null

func set_business(key: String, node: Node3D, half_width: float) -> void:
	## Stands `node` at the arena of the room the party is in, in place of whatever stood there.
	## It is not simply there: it comes up out of the floor in its own dust as the party walks
	## in, because a counter that blinks into an empty room reads as a bug rather than a room.
	if _business != null and is_instance_valid(_business):
		_business.queue_free()
	_business = node
	_business_key = key
	_obstacle = half_width
	if node != null and has_room():
		if node.get_parent() == null:
			room.add_child(node)
		if not _headless:
			var rest: Vector3 = node.position
			node.position = rest - Vector3(0.0, 2.6, 0.0)
			var lift := node.create_tween()
			lift.tween_property(node, "position", rest, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			lift.parallel().tween_callback(func() -> void:
				if is_instance_valid(fx):
					fx.puff(room.global_transform * (rest + Vector3(0, 0.2, 0.6)), Color("8a7a66"), 18, 1.8, 1.6, 0.4)
				DeepAudio.play("cave_rumble", {"volume": 0.35}))

func retire_business() -> float:
	## Whatever stood at the arena and is done with goes.
	var done: Node3D = business()
	if done == null:
		return 0.0
	return _retire(done)

func hush_business_words() -> void:
	## The words drawn over the room's business (a stall's tags and price plates) go out, the
	## business itself left standing: the run is ending in this room (a salvage, the lift, a
	## fall), and they are not for pressing any more.
	var done: Node3D = business()
	if done == null or not is_inside_tree():
		return
	for spot in get_tree().get_nodes_in_group(NAME_GROUP):
		if done.is_ancestor_of(spot):
			(spot as Node).set_meta("alpha", 0.0)

func _dim_room(key: float, lamps: float) -> void:
	## The poster look: takes the room's wide lamp down to `key` and its hanging lamps to `lamps`
	## of their strength, or puts them back (1.0, 1.0). The chamber animates their flicker from a
	## base (chamber.gd `_flickers`), so it is the base that is scaled; a lamp with no flicker is
	## scaled itself. (A chamber.gd method for this would be cleaner: a core candidate.)
	for was in _dimmed:
		if was.has("entry"):
			(was.entry as Dictionary).base = was.base
		elif was.has("mask"):
			if is_instance_valid(was.light):
				(was.light as Light3D).light_cull_mask = int(was.mask)
		elif is_instance_valid(was.light):
			(was.light as Light3D).light_energy = float(was.energy)
	_dimmed.clear()
	if not has_room() or (key >= 1.0 and lamps >= 1.0):
		return
	var lamp_nodes: Array = room.flares.map(func(f: Dictionary) -> Node: return f.node)
	var flickering: Array = []
	for f in room._flickers:
		var light: Variant = f.light
		if not is_instance_valid(light):
			continue
		flickering.append(light)
		var factor: float = key if light == room._key_light else (lamps if lamp_nodes.has(light) else 1.0)
		if factor < 1.0:
			_dimmed.append({"entry": f, "base": f.base})
			f.base = float(f.base) * factor
	for light in lamp_nodes:
		if is_instance_valid(light) and not flickering.has(light):
			_dimmed.append({"light": light, "energy": (light as Light3D).light_energy})
			(light as Light3D).light_energy *= lamps

func _hide_glow_for(eye: Vector3, look: Vector3, more: Array = [], why: String = "business") -> void:
	## The chamber keeps glowing props (lava, crystals, caps) out of the interface's corners and
	## from under the dock as the fight's camera sees the room (chamber.gd `_clear_interface`). A
	## business that stands the camera elsewhere (the merchant's counter, nearer) hides what
	## would sit there from its own eye, with the lamps at them. Hidden, not freed: the party
	## walks on from the room's home once the business has gone (`_unhide_glow`).
	if not has_room():
		return
	var view := Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye).affine_inverse()
	var lens := Projection.create_perspective(Chamber.FIGHT_FOV, 16.0 / 9.0, 0.05, 200.0)
	var zones: Array = Chamber.INTERFACE_ZONES.duplicate()
	zones[1] = Rect2(0.66, 0.0, 0.34, float(room.biome.get("card_zone", 0.26)))
	zones.append_array(more)
	var gone: Array = []
	for child in room.get_children():
		var node := child as GeometryInstance3D
		if node == null or not node.visible:
			continue
		var paint: Material = node.material_override
		var hot: bool = paint is ShaderMaterial and (paint as ShaderMaterial).shader != null and (paint as ShaderMaterial).shader in [Chamber._lava_shader, Chamber._lavafall_shader]
		if not hot and not (paint is StandardMaterial3D and (paint as StandardMaterial3D).emission_enabled):
			continue
		if node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
			var multi: MultiMesh = (node as MultiMeshInstance3D).multimesh
			var box: AABB = multi.mesh.get_aabb()
			for i in range(multi.instance_count):
				var at: Transform3D = node.transform * multi.get_instance_transform(i)
				if Chamber._in_zone(view, lens, at, box, zones):
					gone.append(at.origin)
					_hidden_glow.append({"multi": multi, "index": i, "transform": multi.get_instance_transform(i), "why": why})
					multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), multi.get_instance_transform(i).origin))
		elif node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			if Chamber._in_zone(view, lens, node.transform, (node as MeshInstance3D).mesh.get_aabb(), zones):
				gone.append(node.position)
				_hidden_glow.append({"node": node, "why": why})
				node.visible = false
	for f in room.flares:
		var light: Variant = f.node
		if is_instance_valid(light) and (light as Node3D).visible and gone.any(func(at: Vector3) -> bool: return (light as Node3D).position.distance_to(at) < 5.0):
			_hidden_glow.append({"node": light, "why": why})
			(light as Node3D).visible = false

func _unhide_glow(why: String = "business") -> void:
	## Shows again what was hidden for `why` (a business gone); what the forks hid stays hidden.
	var kept: Array = []
	for was in _hidden_glow:
		if str(was.get("why", "business")) != why:
			kept.append(was)
		elif was.has("multi"):
			(was.multi as MultiMesh).set_instance_transform(int(was.index), was.transform)
		elif is_instance_valid(was.node):
			(was.node as Node3D).visible = true
	_hidden_glow = kept

func _retire(done: Node3D) -> float:
	## The business goes its own way down (a vein, a hoard, an altar know how to `collapse`),
	## or sinks; either way nothing stands at the arena any more. Returns how long to wait.
	_dim_room(1.0, 1.0)
	_unhide_glow()
	## Its words go at once: drawn flat over the room, they would sink with it and float over
	## the floor (a stall's "Sell" and "Appraise" did, review card X15).
	for spot in get_tree().get_nodes_in_group(NAME_GROUP) if is_inside_tree() else []:
		if done.is_ancestor_of(spot):
			(spot as Node).set_meta("alpha", 0.0)
	var wait: float = done.collapse(fx) if done.has_method("collapse") else _sink(done)
	_business = null
	_business_key = ""
	_obstacle = 0.0
	clear_picks()
	return wait

func _sink(node: Node3D) -> float:
	## A business with no collapse of its own (a stall, a card's furniture, the well's frame)
	## sinks into the floor in its own dust, the way a spent vein does. Returns how long it
	## takes, short of the end so the stroll starts while it is still going.
	var seconds: float = 0.9
	if _headless or not node.is_inside_tree():
		node.queue_free()
		return 0.0
	if fx != null and is_instance_valid(fx):
		fx.puff(node.global_position + Vector3(0, 0.3, 0.6), Color("8a7a66"), 16, 1.6, 1.8, 0.4)
	DeepAudio.play("cave_rumble", {"volume": 0.4})
	var tween := node.create_tween()
	tween.tween_property(node, "position:y", node.position.y - 4.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(node.queue_free)
	return seconds * 0.8

func business_key() -> String:
	return _business_key if business() != null else ""

func _round_business(from: Vector3, to: Vector3) -> Array:
	## The way past whatever stands at the arena, if it stands in the way: round its nearer end.
	if _obstacle <= 0.0 or business() == null:
		return []
	var z: float = business().position.z
	if not (from.z > z + 1.0 and to.z < z - 1.0):
		return []
	var side: float = 1.0 if from.x >= 0.0 else -1.0
	return [Vector3(side * (_obstacle + 1.7), EYE + 0.1, z + 1.5), Vector3(side * (_obstacle + 1.4), EYE + 0.1, z - 2.5)]

# --- the lift hall ------------------------------------------------------------------------------
##
## A landing and the shaft head have the lift in them: the cage in its shaft off to one side,
## with (at a landing) the campfire, the workbench and the wheel. It is built with the room, so
## it is there as the party walks in. A Warden's hall has none of it — no cage was ever sunk
## that deep — so `hall()` is null there and the only way out of it is down. The hall at the
## bottom of a mine is the exception: its final boss's hall has the cage and nothing else.

func _build_hall(made: Node3D, kind: String, seed_value: int, party: bool = false) -> void:
	var hall: Node3D = LiftHall.new()
	made.add_child(hall)
	hall.build(made.biome, seed_value + 41, kind == "landing", kind == "head", made.ground, party)
	made.set_meta("hall", hall)

func hall() -> Node3D:
	if not has_room():
		return null
	if not room.has_meta("hall"):
		return null
	var found: Variant = room.get_meta("hall")
	return found if found != null and is_instance_valid(found) else null

func open_ways(entries: Array) -> void:
	## The mouths lit and clickable from where the party stands, without walking up to them:
	## a landing's ways down, chosen from beside the lift.
	if _headless or not has_room():
		return
	_entries = entries
	for mouth in _mouths:
		var index: int = int(mouth.index)
		if index < entries.size():
			mouth.configure(entries[index])
	_open_mouths()
	_mouths_live = true
	_ways_shut = false
	_light_ways(WAYS_LAMP_LANDING)

func shut_ways(entries: Array) -> void:
	## A landing's ways down before its respite is taken (review card N4, December 6, 2026): each
	## named on its tag from the moment the party arrives, as the crossroads names its tunnels,
	## and greyed (`Mouth` "shut": the tag up, the arch still dark). `entries` as `crossroads`
	## takes them, their `sub` saying when they open. A press on one says why (`mouth_refused`).
	if _headless or not has_room():
		return
	_entries = entries
	_mouths_live = false
	_ways_shut = true
	for mouth in _mouths:
		var index: int = int(mouth.index)
		if index < entries.size():
			mouth.configure(entries[index])
		mouth.set_state("shut" if index < entries.size() else "dark")

func _light_ways(share: float) -> void:
	## The far wall's lamp (see WAYS_LAMP), made once for the room and brought up over a moment.
	if not has_room():
		return
	var lamp: Variant = room.get_meta("ways_lamp") if room.has_meta("ways_lamp") else null
	if lamp == null or not is_instance_valid(lamp):
		var made := SpotLight3D.new()
		made.light_color = room.biome.get("lit", room.biome.key)
		made.light_energy = 0.0
		made.spot_range = 32.0
		made.spot_angle = 50.0
		made.spot_angle_attenuation = 3.0
		made.shadow_enabled = false
		made.light_volumetric_fog_energy = 0.2
		var from := Vector3(0.0, 6.5, -8.0)
		made.transform = Transform3D(Basis.looking_at(Vector3(0.0, 2.0, Chamber.Z_FAR) - from, Vector3.UP), from)
		room.add_child(made)
		room.set_meta("ways_lamp", made)
		lamp = made
	var goal: float = float(room.biome.get("key_energy", 5.0)) * share
	(lamp as SpotLight3D).create_tween().tween_property(lamp, "light_energy", goal, 1.2)

func ways_live() -> bool:
	## Whether the ways on can be chosen from where the party stands, without walking up.
	return _mouths_live

func close_ways() -> void:
	_mouths_live = false
	_queued_mouth = -1
	_set_hover(-1)
	## Ways that stood shut go dark again (a station's page is up, a stone is under the loupe).
	if _ways_shut:
		_ways_shut = false
		for mouth in _mouths:
			if str(mouth.state) == "shut":
				mouth.set_state("dark")

func ride_lift(done: Callable) -> void:
	## The run's closing shot: into the cage, and up into the light.
	var lift: Node3D = hall()
	if _headless or lift == null or lift.cage == null:
		if done.is_valid():
			done.call()
		return
	_stop_travel()
	close_ways()
	clear_picks()
	hush_business_words()
	var cage: Node3D = lift.cage
	var inside: Vector3 = cage.global_position + Vector3(0.1, EYE + 0.16, 0.0)
	var front: Vector3 = cage.global_position + Vector3(2.6, EYE + 0.1, 0.4)
	var from: Vector3 = camera.home_position
	var path: Curve3D = _smooth([from, from.lerp(front, 0.5) + Vector3(0, 0.05, 0), front, inside])
	## A third quicker than it was, and a click, a tap or Space lands on its end (`skip_end`;
	## the owner approved it, November 21, 2026: "slightly faster and allow skipping").
	_travel = {"kind": "stroll", "path": path, "length": path.get_baked_length(), "seconds": 1.5, "t": 0.0, "look_from": camera.home_look,
		"look_end": inside + Vector3(4.0, -0.4, 1.5), "to": "home", "last": 0.0}
	_at = "moving"
	camera.settle(0.4)
	var tween := create_tween()
	_end_tween = tween
	tween.tween_interval(1.6)
	tween.tween_callback(func() -> void:
		DeepAudio.play("lift", {"volume": 0.9})
		camera.add_trauma(0.15))
	var rise: float = LiftHall.SHAFT_TOP - 1.0
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(cage):
			var lift_by: float = rise * t * t
			cage.position.y = lift_by
			camera.home_position = inside + Vector3(0, lift_by, 0)
			camera.home_look = inside + Vector3(4.0, -0.4 + lift_by * 0.6, 1.5).lerp(inside + Vector3(0.2, lift_by + 5.0, 0.0), t * t)
			camera.bob = 0.0, 0.0, 1.0, 2.15)
	tween.parallel().tween_property(screen_fx, "flash", 0.9, 2.0).set_delay(0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		screen_fx.flash_color = Color("fff0d0")
		_end_tween = null
		if done.is_valid():
			done.call())

func darken(done: Callable) -> void:
	## A fall: the lights of the room go out one by one and the color drains from it.
	if _headless or not has_room():
		if done.is_valid():
			done.call()
		return
	close_ways()
	clear_picks()
	hush_business_words()
	## A third quicker than it was (2.2 s), and skippable (`skip_end`; November 21, 2026).
	var tween := create_tween().set_parallel(true)
	_end_tween = tween
	tween.tween_property(screen_fx, "desaturate", 0.9, 1.35)
	tween.tween_property(screen_fx, "vignette", 0.95, 1.35)
	if env != null:
		tween.tween_property(env, "ambient_light_energy", 0.05, 1.5)
		tween.tween_property(env, "tonemap_exposure", 0.45, 1.5)
	tween.chain().tween_callback(func() -> void:
		_end_tween = null
		if done.is_valid():
			done.call())

## The run's closing shot while it plays (`ride_lift`, `darken`): `skip_end` lands on its end.
var _end_tween: Tween = null

func ending() -> bool:
	return _end_tween != null and _end_tween.is_valid()

func skip_end() -> void:
	## A click, a tap or Space over the closing shot: it lands on its last frame at once, the
	## cage at the top and the light up (or the room dark), and calls what it was to call at its
	## end, once (November 21, 2026).
	if not ending():
		return
	_stop_travel()
	var tween: Tween = _end_tween
	tween.custom_step(60.0)
	if tween.is_valid():
		tween.kill()

# --- the hoard -----------------------------------------------------------------------------------

func hoard(stones: Array, chosen: String) -> Node3D:
	if _headless or not has_room():
		return null
	var key: String = "hoard|%s" % str(place.get("key", ""))
	if business_key() != key:
		var made: Node3D = Hoard.new()
		made.position = Chamber.ARENA + Vector3(0, 0, 0.6)
		set_business(key, made, Hoard.SPREAD * float(stones.size()) * 0.5 + 0.2)
		made.build(room.biome, stones, room_seed(place) + 29)
		made.settle(chosen)
	return business()

func hoard_take(stone_id: String, bag_at: Vector2) -> void:
	var pile: Node3D = business()
	if _headless or pile == null or not pile.has_method("take"):
		return
	var stone: Node3D = pile.take(stone_id)
	if stone != null and _laid_out():
		fx.flash(stone.global_position, Color("ffe0a0"), 6.0, 5.0, 0.5, 1.0)
		_fly(stone, from_screen(bag_at, 1.5), 0.3, 0.7, "stone_found", Callable())

# --- the wishing well ---------------------------------------------------------------------------

func well() -> Node3D:
	## The room the wishing well has to itself: the well itself where a plinth would stand, so
	## the thing being thrown into is the thing on screen.
	if _headless or not has_room():
		return null
	var key: String = "well|%s" % str(place.get("key", ""))
	if business_key() == key:
		return business()
	var made := Node3D.new()
	## Where a plinth would stand, and as big as the room allows: the frame over it has to
	## read as a well from the mouth of the tunnel, not as a barrel with sticks in it.
	made.position = Chamber.ARENA + Vector3(0, 0, -1.2)
	set_business(key, made, 1.6)
	var built := WishingWell.new()
	built.build(room_seed(place) + 53, DeepUi.INFO, room.biome)
	built.rest_light(1.1)
	built.scale = Vector3.ONE * 1.7
	made.add_child(built)
	return made

func well_draw(tier: int) -> float:
	## The well room's bucket goes down and comes back up with the answer. See WishingWell.
	var here: Node3D = business()
	if here != null and here.get_child_count() > 0 and here.get_child(0).has_method("draw_up"):
		return here.get_child(0).draw_up(fx, tier)
	return 0.0

# --- the altar ---------------------------------------------------------------------------------

func altar() -> Node3D:
	## The altar, built once for the room where a plinth would stand, its face tipped toward
	## the party so the star on it can be read and worked from where they stand.
	if _headless or not has_room():
		return null
	var key: String = "altar|%s" % str(place.get("key", ""))
	if business_key() != key:
		var made: Node3D = Altar.new()
		made.position = Chamber.ARENA + Vector3(0, 0, 0.9)
		made.scale = Vector3.ONE * 1.15
		set_business(key, made, 1.8)
		made.build(room_seed(place) + 67, Color(room.biome.rock))
		_lead_eye(room_look("altar"))
	return business()

# --- an oddity's shrine ----------------------------------------------------------------------------

func shrine(glyph: String, color: Color, card: String = "") -> Node3D:
	## Something strange on a plinth: the oddity's mark burning in the air over it. A card with
	## furniture of its own (the Smithy's forge and anvil, the Carver's bench and the rest of
	## CardProps.FURNISHED) stands that instead, and its mark is only the medallion over its name.
	if _headless or not has_room():
		return null
	var key: String = "shrine|%s" % str(place.get("key", ""))
	if business_key() == key:
		return business()
	if CardProps.furnished(card):
		var props: Node3D = CardProps.new()
		props.position = Chamber.ARENA + Vector3(0, 0, -0.3)
		## Built where it will rest, before the room takes it: see `vein`.
		props.build(card, room_seed(place) + 31, color, func(x: float, z: float) -> float: return room.ground(x, z))
		set_business(key, props, CardProps.half_width(card))
		_lead_eye(room_look("oddity"))
		return props
	if OddityProps.has_piece(card):
		## An oddity's own piece (docs/ODDITIES_DEC14.md N1): the smoking vat, the bone die on its
		## slab, the strongbox with the gem in its lock. Its moments are played through `piece()`.
		var piece_made: Node3D = OddityProps.new()
		piece_made.position = Chamber.ARENA + OddityProps.stand_at(card)
		piece_made.fx = fx
		## The mine goes with it: a stray is the mine's own until the room says which.
		piece_made.build_piece(card, room_seed(place) + 31, color, func(x: float, z: float) -> float: return room.ground(x, z), {"mine": str(place.get("mine", ""))})
		set_business(key, piece_made, OddityProps.piece_width(card))
		_lead_eye(room_look("oddity"))
		return piece_made
	var made := Node3D.new()
	made.position = Chamber.ARENA + Vector3(0, 0, -1.2)
	set_business(key, made, 0.0)
	_lead_eye(room_look("oddity"))
	var rng := RandomNumberGenerator.new()
	rng.seed = room_seed(place) + 31
	var rock: Material = RoomLook.cel(room.biome, "rock")
	var plinth := MeshInstance3D.new()
	plinth.mesh = Lowpoly.column(rng, Color(room.biome.rock).lightened(0.25), 6, 0.7, 1.0)
	plinth.material_override = rock
	made.add_child(plinth)
	var top := MeshInstance3D.new()
	top.mesh = Lowpoly.slab(Vector3(1.7, 0.14, 1.7), Color(room.biome.rock).lightened(0.35), rng, 0.03)
	top.material_override = rock
	top.position = Vector3(0, 1.05, 0)
	made.add_child(top)
	var mark := Sprite3D.new()
	mark.texture = GemIcons.texture(glyph, 128)
	mark.pixel_size = 1.1 / float(mark.texture.get_width())
	mark.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	mark.shaded = false
	mark.modulate = color * 1.5
	mark.position = Vector3(0, 2.2, 0)
	made.add_child(mark)
	var float_tween := mark.create_tween().set_loops()
	float_tween.tween_property(mark, "position:y", 2.35, 1.6).set_trans(Tween.TRANS_SINE)
	float_tween.tween_property(mark, "position:y", 2.1, 1.6).set_trans(Tween.TRANS_SINE)
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = 2.6
	glow.omni_range = 6.0
	glow.light_volumetric_fog_energy = 2.0
	glow.position = Vector3(0, 2.2, 0.4)
	glow.shadow_enabled = false
	made.add_child(glow)
	made.set_meta("mark", mark)
	made.set_meta("glow", glow)
	var motes: GPUParticles3D = BattleFx.ambient("motes", {"key": color, "accent": color, "lights": [color]}, 0.5)
	motes.position = Vector3(0, 1.8, 0)
	(motes.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(1.2, 1.0, 1.2)
	made.add_child(motes)
	return made

func hush_shrine(hushed: bool) -> void:
	## While a page is up over the room (what came of a choice there), the mark over the plinth
	## fades out and its light sinks: left burning, the flat glyph showed through the page as a
	## grey shape behind its words.
	var here: Node3D = business()
	## A room of stations (CardProps: the Gemcutter) puts its signposts away instead.
	if here != null and here is CardProps:
		here.names_hushed = hushed
	if _headless or here == null or not here.has_meta("mark"):
		return
	if bool(here.get_meta("hushed", false)) == hushed:
		return
	here.set_meta("hushed", hushed)
	## A fade still running the other way stops where it is, so two never fight over the mark.
	if here.has_meta("hush_tween"):
		var running: Tween = here.get_meta("hush_tween")
		if running != null and running.is_valid():
			running.kill()
	var tween := here.create_tween().set_parallel(true)
	tween.tween_property(here.get_meta("mark"), "modulate:a", 0.0 if hushed else 1.0, 0.25)
	tween.tween_property(here.get_meta("glow"), "light_energy", 0.5 if hushed else 2.6, 0.25)
	here.set_meta("hush_tween", tween)

func piece() -> Node3D:
	## The oddity room's own piece (oddity_props.gd: its `set_state` and its moments), or null:
	## in a headless run, in any other room, or for a card that keeps the plinth.
	var here: Node3D = business()
	return here if here != null and here is OddityProps else null

func piece_moment(method: String, args: Array = [], done: Callable = Callable()) -> void:
	## Plays one of the piece's moments (`throw_to`, `crack`, `crown`, `collapse`, `release`, `open`,
	## `jam`, `crack_gem`), `done` as its last argument where it takes one. With no piece to play
	## it on (headless, or the room already gone), `done` is called at once, so nothing waits.
	var here: Node3D = piece()
	## The stray's moment is `release`: `free` is every Object's own, and would free the piece.
	if method == "free":
		method = "release"
	if here == null or not here.has_method(method):
		if done.is_valid():
			done.call()
		return
	var call_args: Array = args.duplicate()
	if method in ["throw_to", "collapse", "release", "open", "jam", "crack_gem"]:
		## FOOLS_BONES's throw is (face, black, done) and the roof's (face, done): `done` goes last.
		call_args.append(done)
	elif done.is_valid():
		here.callv(method, call_args)
		done.call()
		return
	here.callv(method, call_args)

func piece_state(info: Dictionary) -> void:
	## The room as it stands, drawn on its piece (see oddity_props.gd); nothing without one.
	var here: Node3D = piece()
	if here != null:
		here.set_state(info)

# --- salvage -------------------------------------------------------------------------------------

func _die_mesh(sides: int) -> ArrayMesh:
	## A plain die of the right shape, flat-shaded, for throwing. Made once per shape.
	if _die_meshes.has(sides):
		return _die_meshes[sides]
	var solid: Dictionary = DiceGeometry.solid(DiceGeometry.shape_for_sides(sides))
	var points: PackedVector3Array = solid.vertices
	var surface := Lowpoly.begin()
	for face in solid.faces:
		var centre := Vector3.ZERO
		for index in face:
			centre += points[index]
		centre /= float(face.size())
		for k in range(1, face.size() - 1):
			Lowpoly.tri(surface, points[face[0]], points[face[k]], points[face[k + 1]], Color("e8e2d4"), centre)
	var mesh: ArrayMesh = surface.commit()
	_die_meshes[sides] = mesh
	return mesh

func salvage(rolls: Array, bag_at: Vector2) -> void:
	## The fall's reckoning, thrown on the floor in front of the party: a die for every raw
	## stone. The top face keeps the stone and it goes to the bag; anything else shatters it.
	if _headless or not has_room() or not _laid_out():
		return
	## The room is being left: a stall's price tags and its goods' picks go with it (they stood
	## behind the salvage panel and on through "Climbing out", December 5, 2026).
	hush_business_words()
	clear_picks()
	## On the floor ahead, far enough out to be in the frame: from a landing's high camera,
	## pitched down, the floor 2.8 m out is under the bottom edge and only the numbers showed.
	var forward: Vector3 = (-camera.global_transform.basis.z * Vector3(1, 0, 1)).normalized()
	var frame_y: float = camera.get_viewport().get_visible_rect().size.y
	var reach: float = 2.8
	while reach < 6.0:
		var probe: Vector3 = camera.global_position + forward * reach
		probe.y = room.ground(probe.x - room.global_position.x, probe.z - room.global_position.z)
		var seen: Vector2 = _steady(func() -> Variant: return camera.unproject_position(probe))
		if not camera.is_position_behind(probe) and seen.y < frame_y * 0.72:
			break
		reach += 0.3
	var ahead: Vector3 = camera.global_position + forward * reach
	var count: int = rolls.size()
	var bag_goal: Vector3 = from_screen(bag_at, 1.5)
	for i in range(count):
		var roll: Dictionary = rolls[i]
		var kept: bool = bool(roll.get("kept", false))
		var node := MeshInstance3D.new()
		node.mesh = _die_mesh(int(roll.get("sides", 6)))
		var body := StandardMaterial3D.new()
		body.vertex_color_use_as_albedo = true
		body.roughness = 0.4
		node.material_override = body
		node.scale = Vector3.ONE * 0.16
		room.add_child(node)
		_salvage_nodes.append(node)
		var across: float = (float(i) - float(count - 1) * 0.5) * 0.7
		var side: Vector3 = camera.global_transform.basis.x * Vector3(1, 0, 1)
		var land: Vector3 = ahead + side.normalized() * across
		land.y = room.ground(land.x - room.global_position.x, land.z - room.global_position.z) + 0.16
		var start: Vector3 = land + Vector3(0, 1.8, 0) - (-camera.global_transform.basis.z * Vector3(1, 0, 1)).normalized() * 1.2
		node.global_position = start
		var spin := Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))
		var delay: float = 0.4 + 0.45 * float(i)
		var number := Label3D.new()
		number.text = str(int(roll.get("roll", 1)))
		number.font = DeepUi.display_font()
		number.font_size = 64
		number.pixel_size = 0.005
		number.outline_size = 12
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		number.modulate = Color(DeepUi.GOOD if kept else DeepUi.BAD, 0.0)
		number.position = land + Vector3(0, 0.55, 0)
		room.add_child(number)
		_salvage_nodes.append(number)
		var tween := node.create_tween()
		tween.tween_interval(delay)
		tween.tween_callback(func() -> void: DeepAudio.play("die_tumble", {"volume": 0.6, "gap": 0.02}))
		tween.tween_method(func(t: float) -> void:
			if is_instance_valid(node):
				var bounce: float = absf(sin(t * PI * 2.5)) * (1.0 - t) * 0.5
				node.global_position = start.lerp(land, t) + Vector3(0, bounce, 0)
				node.rotation = spin * (1.0 - t) * (1.0 - t), 0.0, 1.0, 0.9)
		tween.tween_callback(func() -> void:
			if not is_instance_valid(node):
				return
			number.modulate.a = 1.0
			if kept:
				DeepAudio.play("salvage_save", {"gap": 0.0})
				fx.flash(land + Vector3(0, 0.4, 0), DeepUi.GOOD, 4.0, 4.0, 0.4, 0.6)
				_lift_stone(land + Vector3(0, 0.3, 0), roll.get("stone", {}), bag_goal, 0.3, Callable())
			else:
				DeepAudio.play("salvage_lose", {"gap": 0.0})
				fx.flash(land + Vector3(0, 0.4, 0), DeepUi.BAD, 4.0, 4.0, 0.4, 0.6)
				var tint: Color = GemMesh.tint(roll.get("stone", {}))
				fx.shards(land + Vector3(0, 0.5, 0), tint, 14, 3.5, 0.12, 1.1)
				fx.sparks(land + Vector3(0, 0.5, 0), tint, 30, 4.0, 0.5, 0.05))

func clear_salvage(seconds: float = 0.45) -> void:
	## The reckoning is read: its dice and numbers fade off the floor rather than stand
	## behind the summary.
	for thrown in _salvage_nodes:
		if not is_instance_valid(thrown):
			continue
		var node: Node3D = thrown
		var tween := node.create_tween()
		if node is Label3D:
			tween.tween_property(node, "modulate:a", 0.0, seconds)
			tween.parallel().tween_property(node, "outline_modulate:a", 0.0, seconds)
		else:
			tween.tween_property(node, "scale", Vector3.ONE * 0.001, seconds)
		tween.tween_callback(node.queue_free)
	_salvage_nodes.clear()

# --- the stall -----------------------------------------------------------------------------------

func stall(stock: Array, appraise_cost: int, cap: int = 0, heaviest: int = 0) -> Node3D:
	## The merchant's counter, built once for the room. `cap` and `heaviest` are what its marks
	## are read against (Stall.set_context): this depth's heaviest stone and the buyer's rail.
	if _headless or not has_room():
		return null
	var key: String = "stall|%s" % str(place.get("key", ""))
	if business_key() != key:
		var made: Node3D = Stall.new()
		made.position = Chamber.ARENA + Vector3(0, 0, 1.9)
		set_business(key, made, Stall.WIDTH * 0.5 + 0.3)
		made.build(room.biome, stock, room_seed(place) + 23)
		_dim_room(STALL_KEY, STALL_LAMPS)
		## The rock behind the stall lit in the mine's colour (the far wall's lamp), so the stall
		## is never a dark hole in a mine with no lanterns of its own.
		_light_ways(WAYS_LAMP)
		## And nothing glowing stands among the goods: a crystal behind the counter outshone them.
		_hide_glow_for(room_eye("merchant"), room_look("merchant"), [STALL_GOODS_ZONE])
		_lead_eye(room_look("merchant"))
	var counter: Node3D = business()
	counter.set_context(cap, heaviest)
	counter.show_stock(stock)
	counter.set_lens_price(appraise_cost)
	return counter

func stall_sold(item_id: String, bag_at: Vector2, mine: bool) -> void:
	## Goods off the counter: into the party's bag, or away with whoever bought them.
	var counter: Node3D = business()
	if _headless or counter == null or not counter.has_method("take"):
		return
	var goods: Node3D = counter.take(item_id)
	if goods == null:
		return
	if mine and _laid_out():
		_fly(goods, from_screen(bag_at, 1.5), 0.05, 0.6, "", Callable())
	else:
		fx.puff(goods.global_position, Color("8a7a66"), 6, 0.5, 0.8, 0.2)
		var tween := goods.create_tween()
		tween.tween_property(goods, "scale", Vector3.ONE * 0.01, 0.4)
		tween.tween_callback(goods.queue_free)

# --- the vein ------------------------------------------------------------------------------------

func vein(spots: Array, hazard: bool, finders: Dictionary) -> Node3D:
	## The vein's outcrop, built once for the room and brought up to date: spots already
	## struck are holes lit in their finder's color (`finders`: spot index -> color).
	if _headless or not has_room():
		return null
	var key: String = "vein|%s" % str(place.get("key", ""))
	var fresh: bool = business_key() != key
	if fresh:
		var face: Node3D = VeinFace.new()
		face.position = Chamber.ARENA + Vector3(0, 0, -0.8)
		## Built where it will rest, before it is handed to the room: `set_business` starts it
		## 2.6 below the floor and lifts it into place, and blocks bedded against the floor
		## from down there came up hanging that far above it.
		face.build(room.biome, lit_spots(spots), room_seed(place) + 17, hazard, func(x: float, z: float) -> float: return room.ground(x, z))
		## The blocks lie either side of the way through, so nobody rounds them.
		set_business(key, face, 0.0)
		_lead_eye(room_look("vein"))
	var face: Node3D = business()
	for index in range(spots.size()):
		if finders.has(index):
			face.hollow(index, finders[index])
		elif str(spots[index].get("kind", "")) == "keystone" and bool(spots[index].get("cracked", false)):
			## The key rock, cracked: its keystone stands in the rock until it is freed, a little
			## more of it knocked free by every swing (none at the one that cracked it, all of it
			## at the last, which frees it).
			var held_by: String = str(spots[index].get("mine", ""))
			face.crack(index, KeystoneMarks.texture(held_by, "held", 128), KeystoneMarks.image(held_by, "held", 128))
			face.expose(index, key_shown(spots[index]), fresh)
		elif str(spots[index].get("kind", "")) == "shard" and bool(spots[index].get("cracked", false)):
			## The shard rock, cracked (docs/SHARDS.md): the piece of a sleeping delver's stone shows
			## through its crust, more of it every swing, and comes out whole on the last.
			var whose: String = str(spots[index].get("character", ""))
			face.crack(index, ShardMarks.piece_texture(whose, 128), ShardMarks.piece_image(whose, 128))
			face.expose(index, key_shown(spots[index]), fresh)
	return face

static func lit_spots(spots: Array) -> Array:
	## The spots as the rock is told them: a shard rock carries its stone's color, which it glows in.
	var out: Array = []
	for spot in spots:
		if str(spot.get("kind", "")) == "shard":
			var lit: Dictionary = spot.duplicate()
			lit.tone = ShardMarks.tone(str(spot.get("character", "")))
			out.append(lit)
		else:
			out.append(spot)
	return out

static func key_shown(spot: Dictionary) -> float:
	## How much of a cracked key rock's keystone its swings have knocked free: 0 at the swing
	## that cracked it, a step more each swing after, 1 once it is out.
	var hard: int = int(spot.get("hardness", 2))
	if hard <= 1:
		return 1.0
	return clampf(float(int(spot.get("struck", 1)) - 1) / float(hard - 1), 0.0, 1.0)

func vein_strike(index: int, finder: Color, mine: bool, hazard: bool, through: bool = true) -> Vector3:
	## A pick goes into the vein at a spot. The rock answers; if the blow went through, the
	## spot is left a hole. Returns where the find comes out, for it to be thrown from.
	var face: Node3D = business()
	if _headless or face == null or not face.has_method("strike"):
		return Vector3.ZERO
	var at: Vector3 = face.global_transform * face.spot_point(index)
	## The pick goes up and comes down, and the rock only answers when it lands. Playing both
	## at once read as the rock breaking itself while somebody waved a tool at it. What the
	## state says of the rock meanwhile (a crack, a keystone's chunks, a hole) waits for it too.
	if face.has_method("hold"):
		face.hold(index)
	var wait: float = 0.0
	if mine:
		wait = _swing(at)
	var land: Callable = func() -> void:
		if not is_instance_valid(face):
			return
		face.strike(index, fx, mine)
		if through:
			face.hollow(index, finder)
		DeepAudio.play("pick_strike", {"gap": 0.0})
		camera.add_trauma(0.28 if mine else 0.12)
		if mine:
			camera.punch(-3.0, 0.3)
			camera.focus(at, 0.12, 0.6)
		if hazard:
			## The vug: every blow shakes the room, and the room bites back.
			camera.add_trauma(0.35)
			fx.dust_fall(40)
			room.surge(Color("ff5a3a"), 0.6)
			if mine:
				screen_fx.wound(0.6)
				screen_fx.blink(Color(1.0, 0.25, 0.15), 0.18)
	if wait <= 0.0:
		land.call()
	else:
		var beat := create_tween()
		beat.tween_interval(wait)
		beat.tween_callback(land)
	return at

func _swing(target: Vector3) -> float:
	## The party's pick, seen at the edge of the view: up over the shoulder, and down into the
	## rock. A real pickaxe head, not a blade — a long tapered point on one side and a stubby
	## flat on the other, set across the haft. Returns how long until it lands.
	var pick := Node3D.new()
	camera.add_child(pick)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("6a4428")
	wood.roughness = 0.9
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("8a8f98")
	steel.metallic = 0.8
	steel.roughness = 0.35
	var handle := MeshInstance3D.new()
	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.055, 0.68, 0.055)
	handle.mesh = shaft
	handle.material_override = wood
	handle.position = Vector3(0, 0.34, 0)
	pick.add_child(handle)
	## The eye the head is hung in.
	var eye := MeshInstance3D.new()
	var collar := BoxMesh.new()
	collar.size = Vector3(0.11, 0.13, 0.11)
	eye.mesh = collar
	eye.material_override = steel
	eye.position = Vector3(0, 0.68, 0)
	pick.add_child(eye)
	## The point: long, tapered, and lying along the swing rather than across it, so the tip
	## is what meets the rock. Set across the haft it went in sideways, which is a hammer
	## blow with the cheek of the head and not a pick at all.
	var point := MeshInstance3D.new()
	var spike := PrismMesh.new()
	spike.size = Vector3(0.09, 0.48, 0.07)
	point.mesh = spike
	point.material_override = steel
	point.position = Vector3(0.0, 0.70, -0.26)
	point.rotation = Vector3(-PI * 0.5 - 0.22, 0.0, 0.0)
	pick.add_child(point)
	## The flat on the other side, short and blunt, counterweighting it.
	var flat := MeshInstance3D.new()
	var chisel := BoxMesh.new()
	chisel.size = Vector3(0.075, 0.09, 0.20)
	flat.mesh = chisel
	flat.material_override = steel
	flat.position = Vector3(0.0, 0.69, 0.15)
	flat.rotation = Vector3(0.1, 0.0, 0.0)
	pick.add_child(flat)
	## Swung from low on the right toward the spot, quick: up in a beat and down in less.
	var aim: Vector3 = camera.to_local(target).normalized()
	pick.position = Vector3(0.55, -0.55, -0.7)
	pick.rotation = Vector3(0.9, 0.0, -0.5)
	var strike_rot := Vector3(-0.6 + clampf(-aim.y, -0.4, 0.4), clampf(-aim.x * 0.8, -0.5, 0.5), -0.25)
	var tween := pick.create_tween()
	tween.tween_property(pick, "rotation", Vector3(1.45, 0.0, -0.45), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(pick, "rotation", strike_rot, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(0.1)
	tween.tween_property(pick, "position", Vector3(0.7, -0.9, -0.6), 0.22).set_ease(Tween.EASE_IN)
	tween.tween_callback(pick.queue_free)
	return 0.17

func throw_find(result: Dictionary, at: Vector3, ore_at: Vector2, bag_at: Vector2, arrived: Callable, mine: bool, after: float = 0.0, finder: String = "") -> float:
	## What came out of the rock, thrown up and away: to the strip if it is the party's own
	## (`arrived` is told when it lands), off into the dark toward whoever struck it if not.
	if _headless or not has_room() or not _laid_out():
		if arrived.is_valid():
			arrived.call()
		return 0.0
	var ore_goal: Vector3 = from_screen(ore_at, 1.5) if mine else at + Vector3(0, 3.0, 4.0)
	var bag_goal: Vector3 = from_screen(bag_at, 1.5) if mine else at + Vector3(0, 3.0, 4.0)
	var told: Array = [false]
	var tell: Callable = func() -> void:
		if not bool(told[0]):
			told[0] = true
			if arrived.is_valid():
				arrived.call()
	var spent: float = 0.3
	match str(result.get("kind", "")):
		"stone":
			spent = _lift_stone(at, result.get("stone", {}), bag_goal, after + 0.12, tell, mine, finder)
		"die":
			spent = _fly(_die_node(result.get("die", {}), at), bag_goal, after + 0.35, 0.6, "die_settle", tell)
		"ore":
			var count: int = clampi(int(result.get("ore", 0)) / 2, 3, 7)
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			for i in range(count):
				var nugget := MeshInstance3D.new()
				nugget.mesh = Lowpoly.rock(rng, DeepUi.ORE, 0.42)
				nugget.material_override = _metal(DeepUi.ORE, 0.35)
				nugget.scale = Vector3.ONE * rng.randf_range(0.07, 0.11)
				room.add_child(nugget)
				nugget.global_position = at + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.2, 0.2), 0.2)
				spent = maxf(spent, _fly(nugget, ore_goal, after + 0.15 + 0.06 * float(i), 0.55, "ore" if i == 0 else "", tell))
		_:
			fx.puff(at, Color("8a7a66"), 12, 1.0, 1.6, 0.3)
			tell.call()
	return spent

# --- sealing and opening -----------------------------------------------------------------------

func _cut_seal(made: Node3D, seed_value: int) -> Node3D:
	## The rock that closes the far end of a fight's room, cut and waiting out of sight. A room
	## walked into has it cut a slice at a time on the way, so the moment the fight begins
	## only has to drop it.
	var fall: Node3D = Rockfall.new()
	fall.position = Vector3(0.0, 0.0, Chamber.Z_FAR + 0.6)
	fall.fx = fx
	fall.jolt = func(amount: float) -> void: camera.add_trauma(amount)
	made.add_child(fall)
	fall.build(Color(made.biome.rock).lightened(0.05), seed_value, SEAL_HALF, SEAL_TALL)
	made.set_meta("seal", fall)
	return fall

func seal(animated: bool = true) -> void:
	## The whole far end of the room comes down, not a plug in each mouth: nobody leaves
	## until the fight is won, and the room says so with a wall.
	if _headless or not has_room() or not _falls.is_empty():
		return
	## Checked before it is typed: a freed node cannot even be assigned to a typed variable.
	## (has_meta first: a null default counts as none, and get_meta errors when it is missing.)
	var kept: Variant = room.get_meta("seal") if room.has_meta("seal") else null
	var fall: Node3D = kept if kept != null and is_instance_valid(kept) else _cut_seal(room, room_seed(place))
	room.remove_meta("seal")
	if animated:
		fall.fall()
		_seal_until = Time.get_ticks_msec() + int(SEAL_SECONDS * 1000.0)
	else:
		fall.rest()
	_falls.append(fall)
	if animated:
		## The light goes out as the rock comes down over it.
		var snuff := create_tween()
		snuff.tween_interval(0.75)
		snuff.tween_callback(func() -> void:
			for mouth in _mouths:
				if is_instance_valid(mouth):
					mouth.set_state("sealed"))
	else:
		for mouth in _mouths:
			mouth.set_state("sealed")
	if animated:
		DeepAudio.play("rockfall", {"volume": 0.95})
		camera.add_trauma(0.25)
		camera.focus(room.global_transform * Vector3(0.0, 2.2, Chamber.Z_FAR), 0.1, 1.8)
		fx.dust_fall(50)
		room.surge(Color(room.biome.accent), 0.4)

func sealed() -> bool:
	return not _falls.is_empty()

func seal_remaining() -> float:
	## How long the rock still has to fall. A fight holds its creatures back this long, so
	## the way out is seen to shut before anything comes up out of the floor.
	return maxf(0.0, float(_seal_until - Time.get_ticks_msec()) / 1000.0)

func _crumble() -> float:
	## The rockfall comes apart; returns how long before the way is clear.
	for fall in _falls:
		if is_instance_valid(fall):
			fall.crumble()
	_falls.clear()
	DeepAudio.play("crumble", {"volume": 0.9})
	camera.add_trauma(0.18)
	return 0.95

# --- travelling --------------------------------------------------------------------------------

static func _smooth(points: Array) -> Curve3D:
	var made := Curve3D.new()
	made.bake_interval = 0.1
	for i in range(points.size()):
		var handle := Vector3.ZERO
		if i > 0 and i < points.size() - 1:
			handle = (Vector3(points[i + 1]) - Vector3(points[i - 1])) / 6.0
		made.add_point(points[i], -handle, handle)
	return made

static func _ease(t: float) -> float:
	## Gathers pace, walks on, slows to a stop: a trapezoid of speed, never a lurch.
	var a: float = 0.18
	var b: float = 0.24
	var top: float = 1.0 / (1.0 - a * 0.5 - b * 0.5)
	if t < a:
		return top * t * t / (2.0 * a)
	if t > 1.0 - b:
		return 1.0 - top * (1.0 - t) * (1.0 - t) / (2.0 * b)
	return top * a * 0.5 + top * (t - a)

func _stroll(to: Vector3, look: Vector3, seconds: float, mode: String) -> void:
	## A few steps inside the room: up to the crossroads, or back to the mark.
	var from: Vector3 = camera.home_position
	camera.settle(0.6)
	var tween := camera.create_tween()
	tween.tween_property(camera, "home_fov", BASE_FOV, 0.6)
	var detour: Array = _round_business(from, to)
	var path: Curve3D = _smooth([from] + (detour if not detour.is_empty() else [from.lerp(to, 0.5) + Vector3(0, 0.05, 0)]) + [to])
	_travel = {"kind": "stroll", "path": path, "length": path.get_baked_length(), "seconds": seconds, "t": 0.0, "look_from": camera.home_look,
		"look_end": look, "to": mode, "last": 0.0}
	_at = "moving"

func _stop_travel() -> void:
	## Whatever the party was doing on its feet, it stops where it is.
	_queued_mouth = -1
	if _crumble_timer != null:
		_crumble_timer = null
	if not _falls.is_empty():
		_crumble()
	if str(_travel.get("kind", "")) == "walk":
		_travel.t = 1.0
		_advance(0.0)
	_travel = {}
	if camera != null:
		camera.bob = 0.0

func walk(p: Dictionary, exit_index: int, arrive: Callable = Callable(), halfway: Callable = Callable()) -> void:
	## Down the chosen mouth's tunnel and into the next room.
	if _headless or not has_room() or exit_index < 0 or exit_index >= room.exits.size():
		show_room(p)
		if arrive.is_valid():
			arrive.call()
		return
	_stop_travel()
	_clear_spoils()
	_set_hover(-1)
	var way: Dictionary = room.exits[exit_index]
	var origin: Vector3 = way.origin
	var made: Dictionary = _new_room(p, origin)
	var ahead: Node3D = made.room
	_pending = made.steps
	## The rest of the tunnel, from where its stub stops; the stub's dead end goes.
	var tunnel: Node3D = Tunnel.new()
	world.add_child(tunnel)
	tunnel.build(room.biome, ahead.biome, way.points, int(way.seed), Tunnel.STUB, INF, false)
	var stub: Node3D = way.get("stub", null)
	if stub != null and is_instance_valid(stub) and stub.cap != null:
		stub.cap.visible = false
	for mouth in _mouths:
		if int(mouth.index) != exit_index:
			mouth.set_state("dark")
	## The path: from where the party stands, up to the mouth, down the tunnel's middle at
	## eye height, out into the next room and onto its mark.
	var from: Vector3 = camera.home_position
	var mouth_at: Vector3 = room.mouth(exit_index)
	var points: Array = [from]
	points.append_array(_round_business(from, Vector3(mouth_at.x, EYE, Chamber.Z_FAR + 5.0)))
	if from.z > Chamber.Z_FAR + 8.0:
		points.append(Vector3(mouth_at.x, EYE + 0.05, Chamber.Z_FAR + 5.0))
	var s: float = 0.8
	while s < tunnel.length - 0.8:
		points.append(tunnel.point_at(s) + Vector3.UP * EYE)
		s += 2.4
	points.append(tunnel.point_at(tunnel.length) + Vector3.UP * EYE)
	points.append(origin + room_eye(str(p.get("kind", ""))))
	var path: Curve3D = _smooth(points)
	var ahead_env: Environment = ahead.environment()
	_travel = {"kind": "walk", "path": path, "length": path.get_baked_length(), "seconds": WALK_SECONDS, "t": 0.0,
		"look_from": camera.home_look, "look_end": origin + room_look(str(p.get("kind", ""))), "tunnel": tunnel, "ahead": ahead, "ahead_env": ahead_env,
		"place": p, "origin": origin, "arrive": arrive, "halfway": halfway, "told": false, "rested": false,
		"env_from": _env_values(env), "env_to": _env_values(ahead_env), "key_from": Color(room.biome.get("lit", room.biome.key)), "key_to": Color(ahead.biome.get("lit", ahead.biome.key)),
		"portal": path.get_closest_offset(mouth_at + Vector3.UP * EYE), "entrance": path.get_closest_offset(origin + Vector3(0, EYE, Chamber.Z_NEAR)), "last": 0.0}
	_at = "walking"
	camera.settle(0.4)
	var tween := camera.create_tween()
	tween.tween_property(camera, "home_fov", BASE_FOV, 0.4)
	_lantern_goal = 1.0
	DeepAudio.play("tunnel", {"volume": 0.75})

func hurry() -> void:
	## Straight to where the party is going.
	if _travel.is_empty():
		return
	_travel.t = 1.0
	_advance(0.0)

## The session whose `paused` holds a walk still (`_menu_holds`), found once up the tree.
var _paused_by: WeakRef = null

func _menu_holds() -> bool:
	## A dig played alone waits while the menu is open (the app sets its session's `paused` only
	## then: never in a party, whose clock does not stop for one menu). The walk to the next room
	## waits with it: it went on and arrived behind "The dig is paused" (December 5, 2026).
	var line: Object = _paused_by.get_ref() as Object if _paused_by != null else null
	if line == null:
		var node: Node = get_parent()
		while node != null and line == null:
			var held: Variant = node.get("session")
			if held is Node and "paused" in held:
				line = held
				_paused_by = weakref(held)
			node = node.get_parent()
	return line != null and bool(line.get("paused"))

func _advance(delta: float) -> void:
	var travel: Dictionary = _travel
	travel.t = minf(1.0, float(travel.t) + delta / maxf(0.01, float(travel.seconds)))
	var t: float = float(travel.t)
	var total: float = float(travel.length)
	var d: float = _ease(t) * total
	var path: Curve3D = travel.path
	camera.home_position = path.sample_baked(d)
	## Eyes on the way ahead, a little down; at the end, where the room wants them. The point
	## ahead is the average of three further along rather than one, so a tunnel's bend turns
	## the view instead of whipping it, and the whole aim is then chased rather than snapped
	## to, which takes the last of the jerk out of a hard corner.
	var ahead: Vector3 = Vector3.ZERO
	for reach in [3.0, 6.0, 9.0]:
		ahead += path.sample_baked(minf(total, d + float(reach)))
	ahead = ahead / 3.0 + Vector3(0, -0.12, 0)
	var look: Vector3 = Vector3(travel.look_from).lerp(ahead, smoothstep(0.0, 3.5, d))
	look = look.lerp(travel.look_end, smoothstep(total - 6.0, total, d))
	if str(travel.kind) == "stroll":
		look = Vector3(travel.look_from).lerp(travel.look_end, smoothstep(0.0, 1.0, t))
	var chased: Vector3 = Vector3(travel.get("look_now", travel.look_from))
	if delta > 0.0 and t < 1.0:
		chased = chased.lerp(look, 1.0 - exp(-delta * 4.5))
	else:
		chased = look
	travel.look_now = chased
	camera.home_look = chased
	## The stride follows the pace: full at a walk, dying away as the party stops.
	var pace: float = (d - float(travel.last)) / maxf(delta, 0.0001) if delta > 0.0 else 0.0
	travel.last = d
	var usual: float = total / maxf(0.01, float(travel.seconds))
	var gait: float = clampf(pace / maxf(0.01, usual), 0.0, 1.2)
	camera.bob = lerpf(camera.bob, minf(1.0, gait), clampf(delta * 6.0, 0.0, 1.0))
	camera.stride += delta * TAU * 1.2 * clampf(gait, 0.35, 1.2)
	## A footfall every time the head comes down.
	var fall: int = int(floor(camera.stride / PI))
	if fall != _footfall and delta > 0.0:
		_footfall = fall
		if camera.bob > 0.2:
			DeepAudio.play("footstep", {"volume": 0.25 + 0.3 * camera.bob, "vary": 0.18, "gap": 0.05})
	if str(travel.kind) == "walk":
		var began: int = Time.get_ticks_usec()
		while not _pending.is_empty():
			(_pending.pop_front() as Callable).call()
			if Time.get_ticks_usec() - began >= SLICE_USEC:
				break
		## The air turns from this room's to the next one's inside the tunnel.
		var through: float = clampf(inverse_lerp(float(travel.portal), float(travel.entrance), d), 0.0, 1.0)
		var turn: float = smoothstep(0.15, 0.85, through)
		_blend_env(env, travel.env_from, travel.env_to, turn)
		var key: Color = Color(travel.key_from).lerp(travel.key_to, turn)
		_lantern.light_color = key
		_lantern_fill.light_color = key
		if has_room():
			room.lamp = 1.0 - smoothstep(0.0, 0.3, through)
			if through > 0.55 and not bool(travel.rested):
				travel.rested = true
				room.rest_lights(false)
		if t > 0.55 and not bool(travel.told):
			travel.told = true
			if (travel.halfway as Callable).is_valid():
				(travel.halfway as Callable).call()
	if t >= 1.0:
		_finish_travel()

func _finish_travel() -> void:
	var travel: Dictionary = _travel
	_travel = {}
	var fade := camera.create_tween()
	fade.tween_property(camera, "bob", 0.0, 0.35)
	if str(travel.get("kind", "")) == "walk":
		_arrive(travel)
	else:
		_at = str(travel.get("to", "home"))
		if _at == "crossroads" and _queued_mouth >= 0:
			var queued: int = _queued_mouth
			_queued_mouth = -1
			mouth_pressed.emit.call_deferred(queued)

func _arrive(travel: Dictionary) -> void:
	## In the new room: finish it, drop the old one and the tunnel, and move the world back
	## so the new room stands at the origin. Nobody sees the move.
	while not _pending.is_empty():
		(_pending.pop_front() as Callable).call()
	var ahead: Node3D = travel.ahead
	var tunnel: Node3D = travel.tunnel
	_clear_room()
	if is_instance_valid(tunnel):
		tunnel.queue_free()
	ahead.position = Vector3.ZERO
	room = ahead
	place = travel.place
	_settle_in()
	camera.home_position = room_eye(str(place.get("kind", "")))
	## The look the walk ended on, in the room's own frame now the world has moved back: the
	## room's builder leads the eye to this same point, so nothing pans after the step in.
	camera.home_look = Vector3(travel.look_end) - Vector3(travel.origin)
	arrived_by_walk = true
	_at = "home"
	_lantern_goal = 0.0
	if (travel.arrive as Callable).is_valid():
		(travel.arrive as Callable).call()

static func _env_values(e: Environment) -> Dictionary:
	var out: Dictionary = {}
	if e == null:
		return out
	for field in ENV_FIELDS:
		out[field] = e.get(field)
	return out

static func _blend_env(e: Environment, a: Dictionary, b: Dictionary, weight: float) -> void:
	if e == null or a.is_empty() or b.is_empty():
		return
	for field in ENV_FIELDS:
		e.set(field, lerp(a[field], b[field], weight))

# --- spoils ------------------------------------------------------------------------------------

func _metal(color: Color, glow: float) -> StandardMaterial3D:
	## One material per color and glow, shared by every nugget and rough made in it: nothing
	## changes them after, so none needs its own.
	var key: Array = [color, glow]
	if _metals.has(key):
		return _metals[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color.WHITE
	m.metallic = 0.65
	m.roughness = 0.32
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = glow
	_metals[key] = m
	return m

func shed(at: Vector3, tint: Color) -> void:
	## What a creature leaves as it dies: nuggets of ore and one rough lump that might hold a
	## stone, thrown out and left lying in the lantern light until the fight is settled.
	if _headless or not has_room():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var count: int = rng.randi_range(3, 4)
	for i in range(count + 1):
		var rough: bool = i == count
		var node := MeshInstance3D.new()
		node.mesh = Lowpoly.rock(rng, Color("8d8479") if rough else DeepUi.ORE, 0.3 if rough else 0.42)
		node.material_override = _metal(tint.darkened(0.6), 0.25) if rough else _metal(DeepUi.ORE, 0.35)
		var size: float = rng.randf_range(0.2, 0.25) if rough else rng.randf_range(0.075, 0.12)
		node.scale = Vector3.ONE * size
		node.position = at
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		room.add_child(node)
		if rough:
			var glint := Sprite3D.new()
			glint.texture = DeepUi.glow_texture()
			glint.shaded = false
			glint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			glint.pixel_size = 0.9 / 64.0
			glint.modulate = Color(tint.lightened(0.5), 0.0)
			glint.position = Vector3(0.3, 0.6, 0.4)
			node.add_child(glint)
			var twinkle := glint.create_tween().set_loops()
			twinkle.tween_property(glint, "modulate:a", 0.9, 0.35).set_delay(rng.randf_range(0.3, 1.2))
			twinkle.tween_property(glint, "modulate:a", 0.0, 0.5)
		var land := Vector3(at.x + rng.randf_range(-1.2, 1.2), 0.0, at.z + rng.randf_range(-0.4, 1.2))
		land.y = room.ground(land.x, land.z) + size * 0.55
		var peak: float = rng.randf_range(0.9, 1.7)
		var spin := Vector3(rng.randf_range(-9, 9), rng.randf_range(-9, 9), rng.randf_range(-9, 9))
		var rest := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		var start: Vector3 = at
		var tween := node.create_tween()
		tween.tween_method(func(t: float) -> void:
			if is_instance_valid(node):
				node.position = start.lerp(land, t) + Vector3(0, 4.0 * peak * t * (1.0 - t), 0)
				node.rotation = rest + spin * (1.0 - t), 0.0, 1.0, rng.randf_range(0.45, 0.65))
		tween.tween_method(func(t: float) -> void:
			if is_instance_valid(node):
				node.position = land + Vector3(0, 4.0 * 0.12 * t * (1.0 - t), 0), 0.0, 1.0, 0.2)
		_spoils.append({"node": node, "rough": rough})

func _clear_spoils() -> void:
	for spoil in _spoils:
		if is_instance_valid(spoil.node):
			spoil.node.queue_free()
	_spoils.clear()

func claim(rewards: Dictionary, ore_at: Vector2, bag_at: Vector2, on_ore: Callable, on_bag: Callable, done: Callable) -> void:
	## The fight is settled: the pile resolves into what was really won. Nuggets fly up to
	## the ore count; a rough cracks open into the stone it held, turns in the light a moment,
	## and flies to the bag; a die the same. Roughs that held nothing crumble.
	if _headless or not has_room() or not _laid_out():
		_clear_spoils()
		for callback in [on_ore, on_bag, done]:
			if (callback as Callable).is_valid():
				(callback as Callable).call()
		return
	var ore: int = int(rewards.get("ore", 0))
	var stones: Array = rewards.get("stones", [])
	var dice: Array = rewards.get("dice", [])
	var nuggets: Array = _spoils.filter(func(s: Dictionary) -> bool: return not bool(s.rough) and is_instance_valid(s.node)).map(func(s: Dictionary) -> Node3D: return s.node)
	var roughs: Array = _spoils.filter(func(s: Dictionary) -> bool: return bool(s.rough) and is_instance_valid(s.node)).map(func(s: Dictionary) -> Node3D: return s.node)
	_spoils.clear()
	var pile: Vector3 = room.global_transform * (Chamber.ARENA + Vector3(0, 0.2, 0.8))
	if not nuggets.is_empty():
		pile = Vector3.ZERO
		for node in nuggets:
			pile += (node as Node3D).global_position
		pile /= float(nuggets.size())
	if ore > 0 and nuggets.is_empty():
		for i in range(4):
			var node := MeshInstance3D.new()
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			node.mesh = Lowpoly.rock(rng, DeepUi.ORE, 0.42)
			node.material_override = _metal(DeepUi.ORE, 0.35)
			node.scale = Vector3.ONE * 0.1
			room.add_child(node)
			node.global_position = pile + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.4, 0.4))
			nuggets.append(node)
	var ore_goal: Vector3 = from_screen(ore_at, 1.5)
	var bag_goal: Vector3 = from_screen(bag_at, 1.5)
	var last: float = 0.2
	var bagged: Array = [false]
	var tell_bag: Callable = func() -> void:
		if not bool(bagged[0]):
			bagged[0] = true
			if on_bag.is_valid():
				on_bag.call()
	## Stones first: each rough that held one cracks and gives it up.
	for i in range(maxi(roughs.size(), stones.size())):
		var rough: Node3D = roughs[i] if i < roughs.size() else null
		var at: Vector3 = rough.global_position if rough != null else pile + Vector3(0.4 * float(i), 0.1, 0.2)
		if rough != null:
			var spot: Vector3 = rough.global_position
			var crack := rough.create_tween()
			crack.tween_interval(0.12 + 0.55 * float(i))
			crack.tween_callback(func() -> void:
				fx.shards(spot, Color("8d8479"), 8, 2.6, 0.1, 0.8)
				fx.puff(spot, Color("8a7a66"), 6, 0.6, 1.0, 0.3)
				DeepAudio.play("rock_break", {"volume": 0.55, "gap": 0.02})
				rough.queue_free())
		if i < stones.size():
			last = maxf(last, _lift_stone(at, stones[i], bag_goal, 0.12 + 0.55 * float(i), tell_bag))
	for i in range(dice.size()):
		last = maxf(last, _fly(_die_node(dice[i], pile + Vector3(-0.5, 0.1, 0.3)), bag_goal, 0.5 + 0.35 * float(i) + 0.4 * float(stones.size()), 0.6, "die_settle", tell_bag))
	## Then the ore, nugget by nugget; the count ticks over as the first one lands.
	var counted: Array = [false]
	for i in range(nuggets.size()):
		var node: Node3D = nuggets[i]
		if ore <= 0:
			fx.puff(node.global_position, Color("8a7a66"), 5, 0.5, 0.8, 0.2)
			node.queue_free()
			continue
		last = maxf(last, _fly(node, ore_goal, 0.3 + 0.07 * float(i), 0.55, "ore", func() -> void:
			if not bool(counted[0]):
				counted[0] = true
				if on_ore.is_valid():
					on_ore.call()))
	if ore <= 0 and on_ore.is_valid():
		on_ore.call()
	if stones.is_empty() and dice.is_empty():
		tell_bag.call()
	var finish := create_tween()
	finish.tween_interval(last + 0.2)
	finish.tween_callback(func() -> void:
		if done.is_valid():
			done.call())

func _fly(node: Node3D, goal: Vector3, delay: float, seconds: float, sound: String, arrived: Callable) -> float:
	## Hop up off the floor and away to a place on the HUD, shrinking as it goes.
	var start: Vector3 = node.global_position
	var size: Vector3 = node.scale
	var lift: Vector3 = start + Vector3(randf_range(-0.3, 0.3), 0.9, 0.3)
	var tween := node.create_tween()
	tween.tween_interval(delay)
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(node):
			var a: Vector3 = start.lerp(lift, t)
			var b: Vector3 = lift.lerp(goal, t)
			node.global_position = a.lerp(b, t)
			node.rotation += Vector3(0.2, 0.3, 0.1)
			node.scale = size * lerpf(1.0, 0.35, t), 0.0, 1.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		if not sound.is_empty():
			DeepAudio.play(sound, {"volume": 0.35, "gap": 0.04, "vary": 0.15})
		if arrived.is_valid():
			arrived.call()
		node.queue_free())
	return delay + seconds

func _lift_stone(at: Vector3, stone: Dictionary, goal: Vector3, delay: float, arrived: Callable, own: bool = true, finder: String = "") -> float:
	## The stone itself, cut from its own numbers: up out of the rough, a turn in the light so
	## its color and size are read off it, then into the bag. Only the one who found it is
	## given the room for it; to the rest of the party it is a small find over the rock, named
	## for whoever made it.
	var holder := Node3D.new()
	room.add_child(holder)
	holder.global_position = at
	holder.scale = Vector3.ONE * 0.001
	var gem: Node3D = GemMesh.solid(stone)
	var extent: float = float(gem.get_meta("extent", 1.0))
	gem.scale = Vector3.ONE * (0.42 / extent) * clampf(0.8 + float(DeepStone.shown_carat(stone)) * 0.05, 0.8, 1.4)
	gem.rotation = Vector3(deg_to_rad(-70), 0, 0)
	holder.add_child(gem)
	## A raw stone comes out of the wall with its rock still on it, the way it will sit under
	## the loupe: its color and its size class show, and nothing else.
	if not bool(stone.get("appraised", false)):
		var chunks: Array = GemRock.chunks(stone)
		var rock := GemRock.world_material()
		var seams := GemRock.world_seams(GemMesh.tint(stone))
		for chunk in chunks:
			var piece := MeshInstance3D.new()
			piece.mesh = chunk.mesh
			GemRock.dress(piece, rock, seams)
			piece.position = chunk.position
			piece.rotation = chunk.rotation
			gem.add_child(piece)
		## As big as the stone alone would be, give or take, the way it sits on the bench.
		gem.scale *= GemView.ROCK_SPAN / GemRock.reach(chunks)
	var tint: Color = GemMesh.tint(stone)
	var shine := OmniLight3D.new()
	## Half the stone's own color, half lamplight, so the rock round a raw one still reads as
	## rock and not as more of the stone.
	shine.light_color = tint.lerp(Color("ffe2c4"), 0.5)
	shine.light_energy = 0.0
	shine.omni_range = 2.5
	shine.position = Vector3(0, 0.3, 0.4)
	holder.add_child(shine)
	## A stone coming out of the rock is the best thing that happens in a room, so it is
	## given the room: it comes up out of the rough into the middle of the view, twice the
	## size it was, turns there under its own light while the room reads it out, and only
	## then goes into the bag.
	## Two finds at once (a vein's last strike, a fight's spoils) each get a place of their own
	## across the middle: the first in the centre, then either side of it, until it flies off.
	var slot: int = _claim_held_slot(holder) if own and _laid_out() else -1
	var across: float = 0.5 + (float(HELD_SLOTS[slot % HELD_SLOTS.size()]) if slot >= 0 else 0.0)
	var held: Vector3 = from_screen(size * Vector2(across, 0.44), 3.4) if _laid_out() and own else at + Vector3(0, 1.4 if own else 1.0, 1.2 if own else 0.5)
	var loud: bool = not bool(stone.get("appraised", false)) or int(DeepStone.grade(stone).index) >= 2
	var tween := holder.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		DeepAudio.play("stone_found", {"volume": 0.9 if own else 0.3, "gap": 0.02})
		fx.flash(at + Vector3(0, 0.3, 0), tint, 7.0 if own else 3.0, 5.5, 0.55, 1.4)
		fx.glow_burst(at + Vector3(0, 0.3, 0), tint.lightened(0.25), 2.2 if own else 1.0, 0.45)
		fx.ring_wave(Vector3(at.x, 0.02, at.z), tint, 2.6, 0.7, 0.28)
		fx.sparks(at + Vector3(0, 0.2, 0), tint.lightened(0.3), 34, 3.4, 0.7, 0.055)
		fx.rise(at + Vector3(0, 0.1, 0), tint.lightened(0.4), 22, 0.9, 1.6)
		if own and camera.has_method("punch"):
			camera.punch(-2.4, 0.5))
	tween.tween_property(holder, "scale", Vector3.ONE * (2.6 if own else 1.2), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(holder, "global_position", held, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(shine, "light_energy", 3.2, 0.5)
	tween.parallel().tween_property(holder, "rotation:y", TAU, 1.6)
	tween.parallel().tween_callback(func() -> void:
		announce(stone, "" if own else (finder if not finder.is_empty() else "Someone"), across)
		fx.glow_burst(held, tint.lightened(0.3), 3.0 if own else 1.2, 0.6)
		if loud and own:
			fx.stars(held, tint.lightened(0.45), 1.3, 0.8)).set_delay(0.3)
	tween.tween_interval(1.0)
	tween.tween_callback(func() -> void:
		_release_held_slot(slot, holder)
		fx.sparks(holder.global_position, tint.lightened(0.5), 14, 2.0, 0.45, 0.04)
		_fly(holder, goal, 0.0, 0.5, "", arrived))
	## The 1.6 s turn runs alongside the rise, so it sets that step's length, not the 0.55 s rise.
	return delay + 1.6 + 1.0 + 0.5

## Where finds shown at the same moment stand across the middle of the view, as a share of its
## width either side of the centre, and which of those places are taken (by whose holder).
const HELD_SLOTS: Array = [0.0, 0.22, -0.22, 0.44, -0.44]
var _held_slots: Dictionary = {}

func _claim_held_slot(holder: Node3D) -> int:
	var slot: int = 0
	while _held_slots.has(slot):
		slot += 1
	var id: int = holder.get_instance_id()
	_held_slots[slot] = id
	## A room torn down mid-flight still gives its place back.
	holder.tree_exiting.connect(func() -> void: _release_held_slot(slot, null, id))
	return slot

func _release_held_slot(slot: int, holder: Node3D, id: int = 0) -> void:
	if slot < 0:
		return
	var owner: int = id if holder == null else holder.get_instance_id()
	if int(_held_slots.get(slot, -1)) == owner:
		_held_slots.erase(slot)

func announce(stone: Dictionary, finder: String = "", across: float = 0.5) -> void:
	## What came out of the rock, said plainly across the middle of the room: a size and a
	## color for a stone nobody has read, its whole name for one that has been. Another
	## player's find is said small and high up, with their name on it.
	if _headless or not _laid_out():
		return
	if not finder.is_empty():
		## The finder's line: who, the stone's skill, and its grade as marks after it.
		var other := HBoxContainer.new()
		other.alignment = BoxContainer.ALIGNMENT_CENTER
		other.add_theme_constant_override("separation", 8)
		other.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(other)
		## Drawn over the room's page buttons; clicks still pass through to them.
		other.z_index = 20
		var appraised: bool = bool(stone.get("appraised", false))
		DeepUi.label(other, "%s found %s" % [finder, DeepUi.skill_name(stone) if appraised else DeepStone.raw_name(stone)], 17, DeepUi.PAPER)
		StoneCard.grade_marks(other, stone, 13).mouse_filter = Control.MOUSE_FILTER_IGNORE
		for said in other.find_children("*", "Label", true, false):
			(said as Label).add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
			(said as Label).add_theme_constant_override("outline_size", 6)
		other.size = Vector2(size.x, 28)
		other.position = Vector2(0, size.y * 0.2)
		var drift := other.create_tween()
		drift.tween_property(other, "position:y", size.y * 0.2 - 18.0, 1.6)
		drift.parallel().tween_property(other, "modulate:a", 0.0, 0.5).set_delay(1.1)
		drift.tween_callback(other.queue_free)
		return
	var read: bool = bool(stone.get("appraised", false))
	var tint: Color = DeepUi.tier_color(str(DeepStone.grade(stone).tier)) if read else GemMesh.tint(stone)
	if DeepStone.is_geode(stone):
		tint = load("res://view/gems/geode.gd").theme_tone(stone.geode)
	var banner := PanelContainer.new()
	## Facet: an opaque ink plate, the find's tint in a bar along its top (the kit's `raised`).
	banner.add_theme_stylebox_override("panel", DeepUi.raised(DeepUi.INK, tint, 14, 12, 0.6))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)
	## Drawn over 'Put the pick down', which sits at the same height; clicks still pass
	## through to the button while the name shows.
	banner.z_index = 20
	var box := DeepUi.vbox(banner, 2)
	DeepUi.title(box, DeepUi.skill_name(stone) if read else DeepStone.raw_name(stone), 30, tint.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	if read:
		StoneCard.grade_marks(box, stone, 15).alignment = BoxContainer.ALIGNMENT_CENTER
	DeepUi.label(box, "found" if read else "found, still in its rock", 14, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	banner.reset_size()
	banner.position = Vector2(clampf(size.x * across - banner.size.x * 0.5, 8.0, maxf(8.0, size.x - banner.size.x - 8.0)), size.y * 0.44 + 92.0)
	DeepUi.pop_in(banner, 0.0, 0.88, 0.28)
	DeepUi.burst(self, banner.position + banner.size * 0.5, tint.lightened(0.3), 26, 220.0, 0.8, 5.0)
	var fade := banner.create_tween()
	fade.tween_interval(1.25)
	fade.tween_property(banner, "modulate:a", 0.0, 0.35)
	fade.tween_callback(banner.queue_free)

func _die_node(die: Dictionary, at: Vector3) -> Node3D:
	var node := MeshInstance3D.new()
	var shape: String = str(die.get("shape", "D6"))
	if shape == "D6":
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.2
		node.mesh = box
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		node.mesh = Lowpoly.rock(rng, Color.WHITE, 0.0)
		node.scale = Vector3.ONE * 0.13
	var m := StandardMaterial3D.new()
	m.albedo_color = DiceIcons.palette(str(die.get("key", "D6"))).body
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 0.3
	node.material_override = m
	room.add_child(node)
	node.global_position = at
	return node

# --- space -------------------------------------------------------------------------------------

func _laid_out() -> bool:
	## The viewport is only sized once the stage has been on screen; until then there is no
	## projection to speak of.
	return camera != null and viewport != null and size.x >= 1.0 and size.y >= 1.0 and frame.size.x >= 1.0 and frame.size.y >= 1.0 and viewport.size.x >= 1 and viewport.size.y >= 1

func to_screen(point: Vector3) -> Vector2:
	## Where a point in the room is, in the stage's own coordinates.
	if not _laid_out():
		return size * 0.5
	var at: Vector2 = _steady(func() -> Variant: return camera.unproject_position(point))
	return at * view_scale() + frame.position

func from_screen(local: Vector2, distance: float) -> Vector3:
	if not _laid_out():
		return Vector3(0.0, 1.3, 5.2 - distance) if camera == null or not camera.is_inside_tree() else camera.global_position + (-camera.global_transform.basis.z) * distance
	var at: Vector2 = (local - frame.position) / view_scale()
	var point: Vector3 = _steady(func() -> Variant: return camera.project_position(at, distance))
	return point if point.is_finite() else camera.global_position + (-camera.global_transform.basis.z) * distance

func _steady(work: Callable) -> Variant:
	## Runs a projection through the view as it would be standing still. The camera breathes
	## and sways the whole time nothing is happening; everything the HUD pins to a place in
	## the room (a mouth's box, a plate over a creature, a tooltip) would drift with it and
	## slide out from under the pointer, so those are read off the steady view instead.
	if not camera.has_method("steady_transform"):
		return work.call()
	var live: Transform3D = camera.global_transform
	camera.global_transform = camera.steady_transform()
	var answer: Variant = work.call()
	camera.global_transform = live
	return answer

# --- the frame ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _headless or camera == null:
		return
	if _refit_due > 0 and Time.get_ticks_msec() >= _refit_due:
		_fit_frame()
	if not _warmed_in_view and has_room():
		_warm_in_view()
	if not _travel.is_empty() and not frozen and not _menu_holds():
		_advance(delta)
	_lantern_level = move_toward(_lantern_level, _lantern_goal, delta * (1.6 if _lantern_goal > _lantern_level else 0.9))
	## Brighter than it was (2.4): the cel steps took a violet or blue lantern's tunnel to black.
	_lantern.light_energy = 3.2 * _lantern_level
	_lantern_fill.light_energy = 0.45 * _lantern_level
	_lantern.visible = _lantern_level > 0.01
	_lantern_fill.visible = _lantern_level > 0.01
	_lantern.rotation = Vector3(-0.08 + sin(camera.stride) * 0.015 * camera.bob, sin(camera.stride * 0.5) * 0.05 * camera.bob, 0.0)
	if not is_visible_in_tree():
		return
	_sync_names()
	_govern(delta)
	if _at in ["home", "crossroads"]:
		_ambience(delta)

## A spot in the room that wants a name over it: any Node3D in this group, with `text` and
## optionally `tone` (Color), `font_size` (canvas pixels) and `alpha` (0-1, for fading) as
## metas. The landing's names (lift_hall.gd) and a hoard's pedestals (hoard.gd) are. A spot
## may also carry a `plate` (StyleBox) its word sits on and a `font` of its own: a stall's
## grade rows and pills (stall.gd) do.
##
## A spot with a `mark` (a glyph) or `ware` set is a Facet name tag (`FacetTag`, the owner's
## boards X-Landing, X-Merchant and X-Tunnels): a leaning ink plate with a block of its `tone`
## at the left holding the mark, or for a stall's goods (`ware`) a bar of the tone along its
## top and its `price` under the name; its name in the display face. It may also say `shut`
## (nothing in it for this player: the block greys), `hot` (pointed at: it lifts and lights),
## `price` and `price_tone` (a fee after a station's name, a figure under a ware's), and `mouth`
## (the index of a way on it names: shown only while the ways can be chosen, and on the phone
## a tap on it falls through to the mouth under it).
const NAME_GROUP := "stage_name"
## How much a pointed-at tag lifts (F7: no more than a hover lift).
const TAG_LIFT: float = 1.06

func _sync_names() -> void:
	## Every named spot in this room, its word placed over where the spot is seen this frame
	## (the live camera, sway and all, so the word stays on the thing it names).
	if _names_layer == null or world == null:
		return
	var seen: Dictionary = {}
	if _laid_out():
		for node in get_tree().get_nodes_in_group(NAME_GROUP):
			var spot: Node3D = node as Node3D
			## A spot that is held still is not in the room to be read: the goods sunk under
			## the floor for `_warm_in_view` have names too.
			if spot == null or not world.is_ancestor_of(spot) or not spot.can_process():
				continue
			var key: int = spot.get_instance_id()
			seen[key] = true
			var label: Label = _names.get(key, null)
			if label == null or not is_instance_valid(label):
				label = Label.new()
				label.mouse_filter = Control.MOUSE_FILTER_IGNORE
				## (`get_meta` with a null default still complains when the meta is missing.)
				var face: Variant = spot.get_meta("font") if spot.has_meta("font") else null
				label.add_theme_font_override("font", face if face is Font else DeepUi.display_font())
				label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
				var plate: Variant = spot.get_meta("plate") if spot.has_meta("plate") else null
				if plate is StyleBox:
					label.add_theme_stylebox_override("normal", plate)
				elif spot.has_meta("mark") or bool(spot.get_meta("ware", false)):
					## A Facet name tag: the display face in capitals, leaning, on its own plate.
					var tag := FacetTag.new()
					tag.ware = bool(spot.get_meta("ware", false))
					tag.phone = DeepUi.phone
					label.add_theme_stylebox_override("normal", tag)
					label.add_theme_font_override("font", DeepUi.display_font())
					label.set_meta("tag", tag)
					## Written as given, not in capitals: the boards' signposts read "A hard fight".
					label.uppercase = false
					label.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
					if not _headless:
						label.material = DeepUi.lean_material()
						tag.leaned = true
				if spot.has_meta("mouth"):
					## A way on's tag: a tap or a hold on it is the mouth's own, under it.
					label.set_meta("mouth", true)
					label.set_meta("mouth_index", int(spot.get_meta("mouth")))
				if spot.has_meta("in_tag"):
					## A row laid inside a ware's card (its grade row): placed from the card's own
					## rect once both are laid out (`_lay_rows`).
					label.set_meta("in_tag", spot.get_meta("in_tag"))
				elif DeepUi.phone:
					_phone_name(label, spot)
				if spot.has_meta("stagger"):
					label.set_meta("stagger", spot.get_meta("stagger"))
				if spot.has_meta("under_tags"):
					label.set_meta("under_tags", true)
				if bool(spot.get_meta("yields", false)):
					## The cage's tag steps sideways out of the ways' row (`_clear_stations`).
					label.set_meta("yields", true)
				if spot.has_meta("pair"):
					label.set_meta("pair", str(spot.get_meta("pair")))
					label.set_meta("pair_index", int(spot.get_meta("pair_index", 0)))
				_names_layer.add_child(label)
				_names[key] = label
			## Only when they change: each override has the word laid out again.
			var font_size: int = int(spot.get_meta("font_size", 26))
			## The phone's names stand larger: its canvas is twice the desk's to a word.
			if DeepUi.phone:
				font_size = int(round(font_size * 1.6))
			var resized: bool = false
			if int(label.get_meta("font_size", -1)) != font_size:
				label.set_meta("font_size", font_size)
				label.add_theme_font_size_override("font_size", font_size)
				## A word on a plate of its own needs no outline to stand off the rock.
				label.add_theme_constant_override("outline_size", 0 if label.has_theme_stylebox_override("normal") else maxi(4, font_size / 4))
				resized = true
			var tag: Variant = label.get_meta("tag") if label.has_meta("tag") else null
			var tone: Color = spot.get_meta("tone", DeepUi.PAPER)
			if spot.has_meta("mouth"):
				## A way on's tag points at its plaque from beside it, or down at it from over it.
				spot.set_meta("point", "left" if bool(spot.get_meta("beside", false)) and not _mouth_tags_over else "down")
			if tag is FacetTag:
				## A tag's words are paper on its ink plate (grey while shut); a ware's name stands
				## on its band, in the band's own ink.
				var shut: bool = bool(spot.get_meta("shut", false))
				var ink: Color = DeepUi.MUTED if shut else DeepUi.PAPER
				if (tag as FacetTag).ware and not shut:
					ink = DeepUi.family(spot.get_meta("tone", DeepUi.PAPER)).ink
				if not label.has_meta("tone") or Color(label.get_meta("tone")) != ink:
					label.set_meta("tone", ink)
					label.add_theme_color_override("font_color", ink)
				if (tag as FacetTag).read_spot(spot, font_size, str(spot.get_meta("text", ""))):
					resized = true
			elif not label.has_meta("tone") or Color(label.get_meta("tone")) != tone:
				label.set_meta("tone", tone)
				label.add_theme_color_override("font_color", tone)
			if label.text != str(spot.get_meta("text", "")):
				label.text = str(spot.get_meta("text", ""))
				resized = true
			elif bool(spot.get_meta("relayout", false)):
				## Its plate changed width (a stall stone's grade row gained or lost its arrow).
				spot.set_meta("relayout", false)
				resized = true
			if resized:
				label.size = label.get_combined_minimum_size()
				label.pivot_offset = label.size * 0.5
			var point: Vector3 = spot.global_position
			var alpha: float = float(spot.get_meta("alpha", 1.0))
			if bool(label.get_meta("mouth", false)) and not _ways_shown():
				## A way on is named while it can be taken, or at a landing while it waits on the
				## respite (`_ways_shown`): not on the walk down it. The phone names a landing's
				## ways too now (review card N4, December 6, 2026; X-TunnelsPhone had them at the
				## crossroads only): they keep off the stations' tags (`_clear_stations`).
				alpha = 0.0
			if _at == "walking" or _at == "scene":
				## Nor is anything in the room being walked out of: the landing's "Ride the lift
				## up" stayed, cut by the screen's edge, all the way into a Warden's hall
				## (December 5, 2026). Nor while a scene has the room (the Rift's door).
				alpha = 0.0
			label.visible = spot.is_visible_in_tree() and alpha > 0.01 and not camera.is_position_behind(point)
			if label.has_meta("mouth_index"):
				## A way's tag carries its mark: the plaque over the arch steps out while the tag is
				## up, so the mark is not shown twice (the phone pass, W2; `Mouth._process`).
				spot.set_meta("tag_shown", label.visible)
			if label.visible:
				var at: Vector2 = camera.unproject_position(point) * view_scale() + frame.position
				label.position = (at - label.size * 0.5).round()
				if label.has_meta("mouth_index"):
					_place_mouth_tag(label, spot, point)
				elif tag is FacetTag and (tag as FacetTag).point == "down":
					## A signpost over its thing: its pointer's tip at the spot, the tag above. The
					## phone keeps its plate centred where the tag stood, the pointer and the edge
					## hanging under it (raised, a landing's cage tag went under the room's line).
					if DeepUi.phone:
						label.position.y = round(at.y - (label.size.y - (tag as FacetTag)._edge() - (tag as FacetTag)._tip()) * 0.5)
					else:
						label.position.y = round(at.y - label.size.y)
				## Another way pointed at or chosen dims this one (board tunnels_picked).
				var dim: bool = bool(spot.get_meta("dim", false))
				label.modulate = Color(0.55, 0.55, 0.62, alpha) if dim else Color(1, 1, 1, alpha)
				if tag is FacetTag:
					## Pointed at, a tag lifts by the kit's lift and comes to the front.
					var lift: float = (DeepUi.LIFT + 1.0) * (DeepUi.PT if DeepUi.phone else 1.0) if (tag as FacetTag).hot else 0.0
					label.position.y -= round(lift)
					label.z_index = 1 if (tag as FacetTag).hot or (tag as FacetTag).picked else 0
	## Every name was put where it stands just above: a step down is taken from there, once.
	if DeepUi.phone and _laid_out():
		_stagger_names()
	if _laid_out():
		_lay_pairs()
		_lay_mouth_tags()
		_clear_head()
		_clear_stations()
		_lay_rows()
		_note_tag_hits()
	for key in _names.keys():
		if not seen.has(key):
			var gone: Variant = _names[key]
			if gone is Node and is_instance_valid(gone):
				(gone as Node).queue_free()
			_names.erase(key)

## How far right of a way on's plaque middle its tag's pointer starts (the plaque is 1.35 wide).
const PLAQUE_SIDE: float = 0.78
## How far over a plaque's middle a tag over it stands (the plaque is 1.1 tall).
const PLAQUE_TOP: float = 0.62

func _place_mouth_tag(label: Label, spot: Node3D, point: Vector3) -> void:
	## A way on's tag beside its plaque, its pointer at it (board tunnels_chart), or, where the
	## ways stand too close for that (or at a landing, where it carries "A way down"), over the
	## plaque with its pointer down at it. Never over the plaque's own mark.
	var basis: Basis = spot.global_transform.basis
	if bool(spot.get_meta("beside", false)) and not _mouth_tags_over:
		var edge: Vector2 = camera.unproject_position(point + basis.x.normalized() * PLAQUE_SIDE) * view_scale() + frame.position
		label.position.x = round(edge.x)
	else:
		var top: Vector2 = camera.unproject_position(point + basis.y.normalized() * PLAQUE_TOP) * view_scale() + frame.position
		label.position.y = round(top.y - label.size.y)

func _lay_mouth_tags() -> void:
	## Beside their plaques, the ways' tags must not run into another way, another tag or off the
	## view: where one would, they all stand over their plaques instead, for as long as this room
	## stands (so they do not hop between the two as the camera breathes).
	if not has_room():
		return
	if room.get_instance_id() != _mouth_tags_room:
		_mouth_tags_room = room.get_instance_id()
		_mouth_tags_over = false
	if _mouth_tags_over:
		return
	var tags: Array = []
	for key in _names:
		var label: Variant = _names[key]
		if label is Label and is_instance_valid(label) and (label as Label).visible and (label as Label).has_meta("mouth_index"):
			var spot: Object = instance_from_id(key)
			if spot is Node3D and bool((spot as Node3D).get_meta("beside", false)):
				tags.append(label)
	for label in tags:
		var own: int = int((label as Label).get_meta("mouth_index"))
		var box := Rect2((label as Label).position, (label as Label).size)
		var crowded: bool = box.end.x > _names_layer.size.x - 8.0
		for index in range(_entries.size()):
			if index != own and mouth_rect(index).intersects(box):
				crowded = true
		for other in tags:
			if other != label and Rect2((other as Label).position, (other as Label).size).intersects(box):
				crowded = true
		if crowded:
			_mouth_tags_over = true
			return

## The room's head (its banner, line and the rows under them) in the stage's coordinates, set by
## the screen every frame: no tag stands under it (`_clear_head`). Empty for none.
var tags_clear: Array = []
## A boss's hall at the bottom of a mine has no camp: its head stands in the middle (round 12),
## over its ways' tags, and with no bench under them the ways may step down below it (set by the
## screen, `_clear_stations`).
var ways_may_drop: bool = false

func _clear_head() -> void:
	## A tag the room's head would cover (its banner, its line, a button under them) steps down
	## below it (the smallest window's larger line of help came down onto the ways' tags).
	if tags_clear.is_empty():
		return
	## A landing's ways down keep clear of the head as one row (`_clear_stations`).
	var landing_ways: bool = _at == "home" and _ways_shown()
	for key in _names:
		var label: Variant = _names[key]
		if label is Label and is_instance_valid(label) and (label as Label).visible and (label as Label).has_meta("tag"):
			if landing_ways and (label as Label).has_meta("mouth_index"):
				continue
			## A chosen tag wears its tick over its top edge: it keeps that much more room (UI
			## audit, December 9, 2026, lane P, P-at: the tick sat on the waiting line's words).
			var tag_box: Variant = (label as Label).get_meta("tag")
			var above: float = 10.0 * (DeepUi.PT if DeepUi.phone else 1.0) if tag_box is FacetTag and (tag_box as FacetTag).picked else 0.0
			for part in tags_clear:
				if Rect2((label as Label).position - Vector2(0.0, above), (label as Label).size + Vector2(0.0, above)).intersects(part as Rect2):
					(label as Label).position.y = round((part as Rect2).end.y + 4.0 + above)

func _clear_stations() -> void:
	## A landing's ways down are named over their plaques at the back of the hall (review card
	## N4, December 6, 2026), where the stations' tags stand too: the cage's at the left, the
	## bench's in front of the mouths. The ways' tags stand as one row: first each clear of the
	## one before it (the desk's may overlap a little, as they always have), centred where they
	## stood; then the row steps aside, as one, by the least that clears every other station's
	## tag and the room's head: up, or sideways (which costs twice as much, as a tag's pointer
	## then leaves its mouth), or two such steps, never down onto the bench; where nothing
	## clears it, it stays. Then the cage's tag, wide and at the left, steps sideways out of the
	## row's way, its pointer kept on the cage (the phone's hall had no room for both). The row
	## goes back to its place as soon as that is clear, and while it cannot it keeps where it
	## stood the frame before (the room's `ways_aside`), so the camera's breath does not make it
	## hop.
	for key in _names:
		var yielding: Variant = _names[key]
		if yielding is Label and is_instance_valid(yielding) and bool((yielding as Label).get_meta("yields", false)):
			_aim(yielding as Label, 0.0)
	if _at != "home" or not _ways_shown() or not has_room():
		return
	var ways: Array = []
	var stations: Array = []
	## Tags may touch: only a real overlap moves one (each rect is taken in by this much).
	var slack: float = DeepUi.pt(4) if DeepUi.phone else 8.0
	for key in _names:
		var label: Variant = _names[key]
		if not (label != null and is_instance_valid(label) and label is Label and (label as Label).visible and (label as Label).has_meta("tag")):
			continue
		if (label as Label).has_meta("mouth_index"):
			ways.append(label)
		else:
			stations.append(label)
	if ways.is_empty():
		return
	var gap: float = DeepUi.pt(3) if DeepUi.phone else 6.0
	ways.sort_custom(func(a: Label, b: Label) -> bool: return a.position.x < b.position.x)
	var was_x: float = 0.0
	for label in ways:
		was_x += (label as Label).position.x
	for index in range(1, ways.size()):
		var left: Label = ways[index - 1]
		var right: Label = ways[index]
		var allowed: float = minf(left.size.x, right.size.x) * 0.2 if not DeepUi.phone else -gap
		var into: float = left.position.x + left.size.x - right.position.x - allowed
		if into > 0.0:
			for later in range(index, ways.size()):
				(ways[later] as Label).position.x += into
	var now_x: float = 0.0
	for label in ways:
		now_x += (label as Label).position.x
	var back: float = round((now_x - was_x) / float(ways.size()))
	var block := Rect2()
	for index in range(ways.size()):
		var label: Label = ways[index]
		label.position.x -= back
		var rect := Rect2(label.position, label.size)
		block = rect if index == 0 else block.merge(rect)
	var screen := Rect2(Vector2.ZERO, _names_layer.size)
	var taken: Array = []
	for label in stations:
		if not bool((label as Label).get_meta("yields", false)):
			taken.append(Rect2((label as Label).position, (label as Label).size).grow(-slack))
	for part in tags_clear:
		taken.append(part as Rect2)
	var clear := func(shift: Vector2, margin: float) -> bool:
		var at := Rect2(block.position + shift, block.size)
		var inner: Rect2 = at.grow(margin - slack)
		return screen.encloses(at) and not taken.any(func(r: Rect2) -> bool: return r.intersects(inner))
	var was: Vector2 = room.get_meta("ways_aside", Vector2.ZERO)
	var chosen: Vector2 = Vector2.ZERO
	if clear.call(Vector2.ZERO, gap if was != Vector2.ZERO else 0.0):
		chosen = Vector2.ZERO
	elif was != Vector2.ZERO and clear.call(was, 0.0):
		chosen = was
	else:
		var best: float = INF
		for first in _asides(block, taken, gap, slack):
			var steps: Array = [first]
			for second in _asides(Rect2(block.position + first, block.size), taken, gap, slack):
				steps.append(first + second)
			for shift in steps:
				var cost: float = absf((shift as Vector2).x) * 2.0 - minf((shift as Vector2).y, 0.0) + maxf((shift as Vector2).y, 0.0) * 1.5
				if ((shift as Vector2).y <= 0.0 or ways_may_drop) and cost < best and clear.call(shift, 0.0):
					best = cost
					chosen = shift
	room.set_meta("ways_aside", chosen)
	block.position += chosen
	for label in ways:
		(label as Label).position += chosen
	var row_inner: Rect2 = block.grow(-slack)
	for label in stations:
		var box := Rect2((label as Label).position, (label as Label).size)
		if not bool((label as Label).get_meta("yields", false)) or not box.grow(-slack).intersects(row_inner):
			continue
		var dx: float = (row_inner.position.x - gap - (box.end.x - slack)) if box.get_center().x < block.get_center().x else (row_inner.end.x + gap - (box.position.x + slack))
		var moved := Rect2(box.position + Vector2(dx, 0.0), box.size)
		var others: Array = stations.filter(func(other: Label) -> bool: return other != label).map(func(other: Label) -> Rect2: return Rect2(other.position, other.size).grow(-slack))
		if absf(dx) < box.size.x * 0.4 and screen.encloses(moved) and not (others + tags_clear).any(func(r: Rect2) -> bool: return r.intersects(moved.grow(-slack))):
			(label as Label).position.x += dx
			_aim(label as Label, -dx)

static func _aim(label: Label, shift: float) -> void:
	## A stepped-aside tag's pointer kept on its thing (`FacetTag.point_shift`).
	var tag: Variant = label.get_meta("tag") if label.has_meta("tag") else null
	if tag is FacetTag and not is_equal_approx((tag as FacetTag).point_shift, shift):
		(tag as FacetTag).point_shift = shift
		(tag as FacetTag).emit_changed()

static func _asides(box: Rect2, taken: Array, gap: float, slack: float) -> Array:
	## The four ways a tag can step clear of each rect it lies on, by the least that clears it.
	var out: Array = []
	var inner: Rect2 = box.grow(-slack)
	for r in taken:
		var them: Rect2 = r
		if not them.intersects(inner):
			continue
		out.append(Vector2(0.0, them.position.y - gap - inner.end.y))
		out.append(Vector2(0.0, them.end.y + gap - inner.position.y))
		out.append(Vector2(them.position.x - gap - inner.end.x, 0.0))
		out.append(Vector2(them.end.x + gap - inner.position.x, 0.0))
	return out

func _lay_rows() -> void:
	## A ware's grade row stands inside its card's body, at the right (board merchant.png). The
	## phone keeps it under the card, where it stood: inside, the cards grew wider than the goods
	## stand apart and stepped down under the dock.
	if DeepUi.phone:
		return
	for key in _names:
		var row: Variant = _names[key]
		if not (row is Label and is_instance_valid(row) and (row as Label).has_meta("in_tag")):
			continue
		var owner_spot: Variant = (row as Label).get_meta("in_tag")
		if not is_instance_valid(owner_spot) or not (owner_spot is Node3D):
			continue
		var card: Variant = _names.get((owner_spot as Node3D).get_instance_id(), null)
		if not (card is Label and is_instance_valid(card) and (card as Label).has_meta("tag")):
			continue
		var tag: FacetTag = (card as Label).get_meta("tag")
		if tag.set_aside((row as Label).size):
			(card as Label).size = (card as Label).get_combined_minimum_size()
		(row as Label).visible = (row as Label).visible and (card as Label).visible
		(row as Label).position = ((card as Label).position + tag.aside_spot(Rect2(Vector2.ZERO, (card as Label).size))).round()
		(row as Label).modulate = (card as Label).modulate
		(row as Label).z_index = (card as Label).z_index

func _note_tag_hits() -> void:
	## Where each tag stands this frame, and what it names: pointing at or pressing a tag is
	## pointing at or pressing the thing (board tunnels_chart: "hovering or pressing a tag").
	_tag_hits.clear()
	for key in _names:
		var label: Variant = _names[key]
		if not (label != null and is_instance_valid(label) and label is Label and (label as Label).visible and (label as Label).modulate.a > 0.5 and (label as Label).has_meta("tag")):
			continue
		var box := Rect2((label as Label).position, (label as Label).size)
		if (label as Label).has_meta("mouth_index"):
			_tag_hits.append({"rect": box, "mouth": int((label as Label).get_meta("mouth_index")), "pick": ""})
			continue
		var spot: Object = instance_from_id(key)
		var id: String = _pick_of(spot as Node3D) if spot is Node3D else ""
		if not id.is_empty():
			_tag_hits.append({"rect": box, "mouth": -1, "pick": id})

func tag_rects() -> Array:
	## Every tag standing over the room now, in the stage's own coordinates: what a plate hung
	## over the room keeps clear of.
	return _tag_hits.map(func(hit: Dictionary) -> Rect2: return hit.rect)

func mouth_tag_rect(index: int) -> Rect2:
	## Where the tag of way on `index` stands now, in the stage's own coordinates, or nothing.
	for hit in _tag_hits:
		if int(hit.mouth) == index and index >= 0:
			return hit.rect
	return Rect2()

func _lay_pairs() -> void:
	## Words that stand at one spot side by side (a stall stone's two pills on the desktop):
	## laid out across it, centred on where the spot is seen, a little apart.
	var pairs: Dictionary = {}
	for key in _names:
		var label: Variant = _names[key]
		if label is Label and is_instance_valid(label) and (label as Label).visible and (label as Label).has_meta("pair"):
			var group: String = str((label as Label).get_meta("pair"))
			if not pairs.has(group):
				pairs[group] = []
			pairs[group].append(label)
	for group in pairs:
		var row: Array = pairs[group]
		if row.size() < 2:
			continue
		row.sort_custom(func(a: Label, b: Label) -> bool: return int(a.get_meta("pair_index", 0)) < int(b.get_meta("pair_index", 0)))
		var gap: float = 6.0
		var width: float = gap * float(row.size() - 1)
		var middle: float = 0.0
		for label in row:
			width += (label as Label).size.x
			middle += (label as Label).position.x + (label as Label).size.x * 0.5
		middle /= float(row.size())
		var x: float = middle - width * 0.5
		for label in row:
			(label as Label).position.x = round(x)
			x += (label as Label).size.x + gap

func _stagger_names() -> void:
	## On the phone the names under a stall's goods stand closer than they are long: where two
	## would overlap, every other one steps down a line (November 9, 2026: "Lucky Seven" ran
	## under "Tempo"). Each row staggers on its own: the stall's goods (`stagger` true) and the
	## tags over the ways on ("mouths").
	var rows: Dictionary = {}
	for key in _names:
		var label: Variant = _names[key]
		if label is Label and is_instance_valid(label) and (label as Label).visible and (label as Label).has_meta("stagger"):
			var group: String = str((label as Label).get_meta("stagger"))
			if not rows.has(group):
				rows[group] = []
			rows[group].append(label)
	for group in rows:
		var row: Array = rows[group]
		## A landing's ways down step clear of the stations' tags and of each other on their own
		## (`_clear_stations`): stepped down a line here, one stood on the bench's tag.
		if row.size() < 2 or (group == "mouths" and _at == "home"):
			continue
		row.sort_custom(func(a: Label, b: Label) -> bool: return a.position.x < b.position.x)
		var crowded: bool = false
		for index in range(1, row.size()):
			var before: Label = row[index - 1]
			if before.position.x + before.size.x + DeepUi.pt(3) > (row[index] as Label).position.x:
				crowded = true
		if not crowded:
			continue
		var step: float = 0.0
		for index in range(1, row.size(), 2):
			var label: Label = row[index]
			label.position.y += label.size.y + DeepUi.pt(2)
			step = maxf(step, label.size.y + DeepUi.pt(2))
		var marks: Array = []
		if group == "true":
			## A stall stone's grade row (CounterMarks) hangs under its tag: the rows step down past
			## the second line, so a row never sits beside a tag stepped down.
			for key in _names:
				var mark: Variant = _names[key]
				if mark is Label and is_instance_valid(mark) and (mark as Label).visible and bool((mark as Label).get_meta("under_tags", false)):
					(mark as Label).position.y += step
					marks.append(mark)
		## The stepped line never runs under the dock (the room's foot clips it): the whole row
		## lifts as far as it would (verify-b, November 30, 2026: a d8's "Trade one" tag lost its
		## price under the phone's dock).
		var foot: float = size.y - DeepUi.pt(2)
		var lowest: float = -INF
		for label in row + marks:
			lowest = maxf(lowest, (label as Label).position.y + (label as Label).size.y)
		if lowest > foot:
			for label in row + marks:
				(label as Label).position.y -= lowest - foot

func shrine_rect() -> Rect2:
	## Where the mark over an oddity's plinth floats on the screen, its bob included, in the
	## stage's own coordinates; empty when there is none.
	var here: Node3D = business()
	if _headless or here == null or not here.has_meta("mark") or not _laid_out():
		return Rect2()
	var base: Vector3 = here.global_transform * Vector3(0.0, 2.2, 0.0)
	var corners: Array = [base + Vector3(-0.6, -0.65, 0.0), base + Vector3(0.6, -0.65, 0.0), base + Vector3(-0.6, 0.75, 0.0), base + Vector3(0.6, 0.75, 0.0)]
	var project := func() -> Variant:
		var seen: Array = []
		for corner in corners:
			if not camera.is_position_behind(corner):
				seen.append(camera.unproject_position(corner))
		return seen
	var points: Array = _steady(project)
	if points.is_empty():
		return Rect2()
	var stretch: Vector2 = view_scale()
	var box := Rect2((points[0] as Vector2) * stretch + frame.position, Vector2.ZERO)
	for point in points:
		box = box.expand((point as Vector2) * stretch + frame.position)
	return box

func _phone_name(label: Label, spot: Node3D) -> void:
	## On the phone a name in the room is a button where it stands (board run-landing): a
	## capsule, and a tap on it does what a tap on the thing it names does.
	if not label.has_theme_stylebox_override("normal"):
		## Facet: a leaning ink strip, opaque, with no outline of its own. A spot with a mark has
		## its tag (`FacetTag`) already, sized to these same rules.
		var plate: StyleBoxFlat = DeepUi.lean(DeepUi.flat(DeepUi.INK, Color(0, 0, 0, 0), 0, 0), DeepUi.LEAN_STRIP)
		plate.content_margin_left = DeepUi.pt(12)
		plate.content_margin_right = DeepUi.pt(12)
		plate.content_margin_top = DeepUi.pt(2)
		plate.content_margin_bottom = DeepUi.pt(2)
		label.add_theme_stylebox_override("normal", plate)
	## A way on's tag passes the finger on to the stage under it, which takes a tap or a hold on
	## a tag as on its mouth (`_mouth_at` reads `_tag_hits`). Stopped here, a tap on it found no
	## pick near the mouth and did nothing, though the room's line says "Tap a tunnel or its tag
	## to take it" (verify-b's real taps, November 30, 2026).
	label.mouse_filter = Control.MOUSE_FILTER_PASS if label.has_meta("mouth") else Control.MOUSE_FILTER_STOP
	var held: WeakRef = weakref(spot)
	label.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _at in ["home", "crossroads"]:
			var at: Node3D = held.get_ref() as Node3D
			var id: String = _pick_of(at) if at != null else ""
			if not id.is_empty():
				label.accept_event()
				pick_pressed.emit(id))

func _pick_of(spot: Node3D) -> String:
	## The thing a named spot names: the pick whose node holds it or is held by it, or else the
	## nearest one, if one stands close by.
	var best: String = ""
	var near: float = INF
	for id in _picks.keys():
		var node: Variant = _picks[id].get("node", null)
		## Valid first: `is` on a freed node is a script error (a room's furniture swapped out).
		if node == null or not is_instance_valid(node) or not node is Node3D or not bool(_picks[id].get("enabled", true)):
			continue
		if node == spot or (node as Node3D).is_ancestor_of(spot) or spot.is_ancestor_of(node):
			return str(id)
		var gap: float = (node as Node3D).global_position.distance_to(spot.global_position)
		if gap < near:
			near = gap
			best = str(id)
	return best if near < 3.0 else ""

func _govern(delta: float) -> void:
	## Keeps the mine smooth: after a few seconds under 40 frames a second, the room gives
	## up its most expensive effects one step at a time, and after several comfortably over
	## 55 it takes them back a step at a time, so one cold shader is not the whole session
	## at the lowest level. A step back up that does not hold makes the next one wait longer.
	if quality_pref > 0:
		return
	var fps: float = Engine.get_frames_per_second()
	_since_climb += delta
	if fps < 40:
		_slow += delta
		_fast = 0.0
	else:
		_slow = maxf(0.0, _slow - delta * 2.0)
		_fast = _fast + delta if fps > 55 else maxf(0.0, _fast - delta * 2.0)
	if _slow > 3.0 and quality > 1:
		_slow = 0.0
		if _since_climb < 20.0:
			_climb_after = minf(_climb_after * 2.0, 96.0)
		_set_quality(quality - 1)
	elif _fast > _climb_after and quality < 3:
		_fast = 0.0
		_since_climb = 0.0
		_set_quality(quality + 1)

func apply_quality() -> void:
	## The settings menu changed the graphics setting: take it up now, even mid-fight.
	_slow = 0.0
	_fast = 0.0
	_climb_after = 6.0
	_since_climb = INF
	_set_quality(AUTO_START if quality_pref <= 0 else clampi(quality_pref, 1, 3))

func apply_look() -> void:
	## The outline setting was switched: the room in front of you changes with it, no reload.
	if look == null:
		return
	look.set_look(Looks.pref)
	_fit_look()
	if has_room():
		look.tint(room.biome)

func _set_quality(level: int) -> void:
	quality = level
	if fx != null:
		fx.quality = quality
	if look != null:
		## The Rift's Void stands still at the lowest quality.
		look.quality = quality
	if has_room() and env != null:
		room.set_quality(quality, env)
	if viewport != null:
		_apply_msaa()
		viewport.screen_space_aa = screen_aa(quality, soften_pref)

static func screen_aa(level: int, soften: bool) -> int:
	## Multisampling only smooths where two triangles meet. Everything else the room draws —
	## the ink pass's own creases, the lit edge of a crystal, the alpha of a sprite over the
	## rock — is a shader edge inside one triangle, and stays as ragged as it was written
	## until a screen-space pass has been over it too. FXAA used to go over every level for
	## that, and softened the whole room with them (November 6, 2026): now it is the
	## anti-aliasing of the low level, which has no multisampling, and on top of the
	## multisampling only when "Soften edges" is switched on in the settings.
	return Viewport.SCREEN_SPACE_AA_FXAA if level <= 1 or soften else Viewport.SCREEN_SPACE_AA_DISABLED

func _ambience(delta: float) -> void:
	## The room keeps moving on its own: a Warden's hall shakes and sheds dust, the magma
	## seam heaves, the Rift flickers.
	_ambient_clock += delta
	if not has_room() or _ambient_clock < _next_rumble:
		return
	var biome: Dictionary = room.biome
	_ambient_clock = 0.0
	_next_rumble = randf_range(6.0, 11.0)
	DeepAudio.play("cave_rumble", {"volume": 0.4 if bool(biome.get("warden", false)) else 0.22, "vary": 0.12})
	if bool(biome.get("warden", false)):
		camera.add_trauma(0.22)
		fx.dust_fall(50)
		room.surge(Color(biome.accent), 0.5)
	elif str(biome.get("family", biome.get("id", ""))) == "magma":
		camera.add_trauma(0.12)
		fx.sparks(Vector3(randf_range(-7, 7), 0.2, randf_range(-14, -6)), Color("ff7a2a"), 30, 4.0, 1.2, 0.08)
	elif str(biome.get("family", biome.get("id", ""))) == "rift":
		room.surge(Color(biome.accent), 0.8)
		screen_fx.blink(Color(biome.accent), 0.08)
	elif str(biome.get("family", biome.get("id", ""))) == "galleries" and randf() < 0.5:
		fx.dust_fall(24, 4.0)

# --- warming up --------------------------------------------------------------------------------

func warm_up() -> void:
	## The first fight used to stall for half a second while the GPU compiled everything a
	## room uses. This builds a throwaway room far below the real one, with one of each effect,
	## a tunnel, a mouth and a rockfall, and has a small hidden view of the same world draw it
	## a few times, so the cost is paid before anyone is looking.
	if _headless or _warmed or viewport == null:
		return
	_warmed = true
	_warming = true
	_apply_msaa()
	var below := Vector3(0, -400, 0)
	var spare := Node3D.new()
	spare.position = below
	world.add_child(spare)
	var sample: Node3D = Chamber.new()
	sample.quality = quality
	spare.add_child(sample)
	sample.build(Biomes.for_depth(DeepContent.starter_mine(), 1, "warden"), 7, 2, 2.5)
	var way: Dictionary = sample.exits[0]
	var tunnel: Node3D = Tunnel.new()
	spare.add_child(tunnel)
	tunnel.build(sample.biome, sample.biome, way.points, int(way.seed), Tunnel.STUB, INF, false)
	var mouth: Node3D = Mouth.new()
	mouth.position = sample.mouth(1)
	sample.add_child(mouth)
	mouth.configure({"kind": "fight", "color": DeepUi.ACCENT, "glyph": "sword", "voters": [DeepUi.ACCENT]})
	mouth.set_state("open")
	var fall: Node3D = Rockfall.new()
	fall.position = sample.mouth(0)
	sample.add_child(fall)
	fall.build(Color(sample.biome.rock), 3)
	fall.rest()
	var creature: CrystalCreature = CrystalCreature.make("CAVE_TICK", true)
	creature.position = below + Vector3(0, 0, -4.4)
	world.add_child(creature)
	var at := below + Vector3(0, 1.2, -4.4)
	fx.sparks(at, DeepUi.ACCENT, 8)
	fx.glow_burst(at, DeepUi.ACCENT)
	fx.puff(at, DeepUi.POISON, 4)
	fx.rise(at, DeepUi.GOOD, 4)
	fx.ring_wave(at, DeepUi.ACCENT)
	fx.flash(at, DeepUi.ACCENT)
	fx.shards(at, DeepUi.ACCENT, 3)
	fx.projectile(below + Vector3(0, 1.5, 2.0), at, DeepUi.ACCENT, 0.1)
	fx.shield(at, Vector3(0, 0, 1), DeepUi.BLOCK)
	fx.coins(at, below + Vector3(0, 1, 2), 2)
	fx.stars(at)
	fx.sigil(at, DeepUi.INFO)
	_sample_goods(sample, sample.biome)
	## Every kind of air a room can have, so the first room of each biome is not where its
	## particles are compiled. `BattleFx.keep` holds them compiled from here on.
	for kind in ["dust", "motes", "drips", "sparkles", "spores", "embers", "ash", "void"]:
		var air: GPUParticles3D = BattleFx.ambient(kind, sample.biome, 0.1)
		air.position = Vector3(0, 2.0, -4.0)
		spare.add_child(air)
	var view := SubViewport.new()
	view.size = Vector2i(320, 180)
	view.world_3d = viewport.world_3d
	view.msaa_3d = viewport.msaa_3d
	view.positional_shadow_atlas_size = viewport.positional_shadow_atlas_size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var eye := Camera3D.new()
	eye.environment = sample.environment()
	view.add_child(eye)
	eye.look_at_from_position(below + HOME, below + HOME_LOOK, Vector3.UP)
	for _i in range(4):
		await get_tree().process_frame
	## The real view once as well, aimed at the same room: its own buffers, at its own size,
	## and the passes laid over it (the look, the screen's effects) were otherwise all made
	## in the first frame of the first run, two frames of 60-odd ms under the lift.
	if is_instance_valid(camera) and not is_visible_in_tree():
		var was_home: Vector3 = camera.home_position
		var was_look: Vector3 = camera.home_look
		camera.home_position = below + HOME
		camera.home_look = below + HOME_LOOK
		camera.reset()
		var was_env: Environment = camera.environment
		camera.environment = sample.environment()
		## Hidden, the stage may not have been laid out, and a view a pixel or two across is
		## nothing a glow or blur can be made for: `_fit_frame` draws it at the window's own
		## pixels, the size it will be shown at.
		_fit_frame()
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		var before: int = room.get_instance_id() if has_room() else 0
		for _i in range(2):
			await get_tree().process_frame
		## A room shown in those frames has set its own air and pose, which are not to be undone.
		var after: int = room.get_instance_id() if has_room() else 0
		if is_instance_valid(camera) and (after == 0 or after == before):
			camera.environment = was_env
			camera.home_position = was_home
			camera.home_look = was_look
			camera.reset()
		if not is_visible_in_tree():
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.queue_free()
	spare.queue_free()
	creature.queue_free()
	_warming = false
	_apply_msaa()

func _sample_goods(parent: Node3D, biome: Dictionary) -> void:
	## A merchant's counter and a Warden's pile, stocked with one stone of each kind a
	## material is built differently for: rough in its rock, read and dull, read and clear
	## (clearcoat and refraction), and banded. The first stall and the first hoard used to
	## stop a frame for a tenth of a second while these compiled, just as they were revealed.
	var samples: Array = [DeepStone.make("GUARD", 4, 2, 0, [], {}, "warm_dull"), DeepStone.make("STRIKE", 8, 5, 5, [], {}, "warm_clear"),
		DeepStone.make("SEAM_RED", 6, 4, 4, [], {}, "warm_banded"), DeepStone.make("SEAM_BLUE", 3, 2, 1, [], {}, "warm_banded_dull")]
	for stone in samples:
		stone.appraised = true
	var rough: Array = [DeepStone.make("MEND", 5, 3, 2, [], {}, "warm_rough"), DeepStone.make("SEAM_GOLD", 5, 3, 4, [], {}, "warm_rough_banded")]
	var stock: Array = []
	for stone in samples + rough:
		stock.append({"id": "warm_" + str(stone.id), "kind": "stone", "stone": stone, "price": 1})
	stock.append({"id": "warm_die", "kind": "die", "die": DeepDice.make("D8", "warm_die"), "price": 1})
	var counter: Node3D = Stall.new()
	counter.position = Chamber.ARENA + Vector3(0, 0, 1.9)
	parent.add_child(counter)
	counter.build(biome, stock, 23)
	counter.show_stock(stock)
	var pile: Node3D = Hoard.new()
	pile.position = Chamber.ARENA + Vector3(-3.0, 0, -1.0)
	parent.add_child(pile)
	pile.build(biome, rough + samples.slice(0, 2), 29)
	## The other rooms' fittings: with a cold shader cache the first altar stopped the walk
	## to it for a third of a second, the first well for a quarter, a shrine's mark for 70 ms.
	var altar_piece: Node3D = Altar.new()
	altar_piece.position = Chamber.ARENA + Vector3(3.0, 0, -1.0)
	parent.add_child(altar_piece)
	altar_piece.build(31, Color(biome.rock))
	altar_piece.set_gem(0, samples[1])
	var well_piece: Node3D = WishingWell.new()
	well_piece.position = Chamber.ARENA + Vector3(0, 0, -3.0)
	well_piece.build(53, DeepUi.INFO)
	well_piece.rest_light(1.1)
	parent.add_child(well_piece)
	var mark := Sprite3D.new()
	mark.texture = GemIcons.texture("question", 128)
	mark.pixel_size = 1.1 / float(mark.texture.get_width())
	mark.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	mark.shaded = false
	mark.position = Chamber.ARENA + Vector3(0, 2.2, -1.2)
	parent.add_child(mark)
	## And a card room's furniture: the Smithy's has every kind of surface the others are made
	## of (its coals lit from inside, its die numbered, its fire), so it stands for them all.
	var props: Node3D = CardProps.new()
	props.position = Chamber.ARENA + Vector3(0, 0, -5.0)
	props.build("SMITHY", 37, DeepUi.ACCENT)
	parent.add_child(props)
	## And an oddity's own piece: the Cracked Roof's has what the other pieces add to the
	## furniture's surfaces (a die wearing marks from their sheet, the glow of a pile of stones).
	var piece_sample: Node3D = OddityProps.new()
	piece_sample.position = Chamber.ARENA + Vector3(4.0, 0, -5.0)
	piece_sample.build_piece("CRACKED_ROOF", 41, DeepUi.ACCENT, Callable(), {"pile": 2, "crown": 1, "cracked": [0]})
	parent.add_child(piece_sample)

func _warm_in_view() -> void:
	## The hidden view in `warm_up` is not quite the real one (its size, its effects, its lamps),
	## and the GPU builds a pipeline for each, so the goods are drawn once more in the real view:
	## full size, where they would stand, but sunk under the floor where the room hides them,
	## for a few frames, the first time the mine is seen.
	if _headless or _warmed_in_view or camera == null or not has_room():
		return
	_warmed_in_view = true
	var speck := Node3D.new()
	speck.position = Vector3(0, -3.2, 0)
	## Still, too: the goods' own animation would turn their lights back up.
	speck.process_mode = Node.PROCESS_MODE_DISABLED
	room.add_child(speck)
	_sample_goods(speck, room.biome)
	## Their lamps and beams would light the room for those frames: only the surfaces count.
	for light in speck.find_children("*", "Light3D", true, false):
		(light as Light3D).light_energy = 0.0
		(light as Light3D).light_volumetric_fog_energy = 0.0
	## The room can be swapped out under it in those frames (`_clear_room`: the run picked up
	## again, a room shown over this one), taking the speck with it; then there is nothing left
	## to put away.
	for _i in range(3):
		if not is_inside_tree() or not is_instance_valid(speck):
			break
		await get_tree().process_frame
	if is_instance_valid(speck):
		speck.queue_free()

# --- the name tags (Facet) -----------------------------------------------------------------------

class FacetTag extends StyleBox:
	## A name tag standing over something in the room: the poster's signpost (KIT.md `signpost`;
	## boards QF-Landing, QF-Merchant, QF-Tunnels), drawn as the plate of the Label the stage moves
	## with the room every frame (the kit's Signpost is a Container: these follow a point in the
	## room and pass the pointer through to it, so they stay a StyleBox drawn by the same rules).
	## The label leans its words with `DeepUi.lean_material`; the plates here are drawn against
	## that lean (`_up`), so they stand square under leaning words, as the boards have them.
	## - A station's tag (a landing's lift, fire, bench and well, a stall's Scales and Lens, a way
	##   on): a square block of its tone with dots and its mark in the tone's ink, an ink plate with
	##   an optional kicker over the name ("A WAY DOWN", "SCALES") and a line under it ("a raw
	##   stone"), any fee after the name in gold, a hard edge of its tone along its right and foot,
	##   and a pointer in the tone at what it names (`point`: "down", "up", "left", "right", "").
	##   `picked` puts the check badge on its corner (the way this player chose).
	## - A ware's tag (`ware`, a stall's goods): a headed card. The head is a band of the goods'
	##   own color with dots and the name on it in the band's ink; the ink body under it holds the
	##   price, a large figure with the pyrite mark (coral when the purse cannot meet it), and at
	##   its right the grade row (`aside`, the room kept for it) or a line (`sub`); the pointer
	##   points up at the goods.
	## Every size is read off the label's own font size, so the phone's larger names make larger
	## tags by the same rules.
	const Icons = preload("res://view/gems/gem_icons.gd")
	var tone: Color = DeepUi.PAPER
	var mark: String = ""
	var ware: bool = false
	var phone: bool = false
	## Whether the label wears the lean material: the plates are drawn against it only then.
	var leaned: bool = false
	var price: String = ""
	var price_tone: Color = DeepUi.ACCENT_HI
	var kicker: String = ""
	var sub: String = ""
	var point: String = ""
	## How far the pointer stands from the plate's middle: a tag stepped aside keeps it on its
	## thing (the cage's, out of the ways' row at a landing; `MineStage._clear_stations`).
	var point_shift: float = 0.0
	var picked: bool = false
	var hot: bool = false
	var shut: bool = false
	## Room kept at a ware's body's right for the row the stage lays there (CounterMarks).
	var aside: Vector2 = Vector2.ZERO
	var px: int = 20
	var _name_w: float = 0.0
	var _text: String = "\u0001"

	func read_spot(spot: Node3D, size: int, text: String) -> bool:
		## Takes what the spot says now. True when the tag's size changed and it must be laid out
		## again; a change of color or of state only redraws it.
		var new_tone: Color = spot.get_meta("tone", DeepUi.PAPER)
		var new_mark: String = str(spot.get_meta("mark", ""))
		var new_hot: bool = bool(spot.get_meta("hot", false))
		var new_shut: bool = bool(spot.get_meta("shut", false))
		var new_picked: bool = bool(spot.get_meta("picked", false))
		var new_price: String = str(spot.get_meta("price", ""))
		var new_price_tone: Color = spot.get_meta("price_tone", DeepUi.ACCENT_HI)
		var new_kicker: String = str(spot.get_meta("kicker", ""))
		var new_sub: String = str(spot.get_meta("sub", ""))
		var new_point: String = str(spot.get_meta("point", "up" if ware else ""))
		var changed: bool = new_tone != tone or new_mark != mark or new_hot != hot or new_shut != shut or new_price_tone != price_tone or new_picked != picked
		tone = new_tone
		mark = new_mark
		hot = new_hot
		shut = new_shut
		picked = new_picked
		price_tone = new_price_tone
		var refit: bool = new_price != price or size != px or text != _text or new_kicker != kicker or new_sub != sub or new_point != point
		if refit:
			price = new_price
			kicker = new_kicker
			sub = new_sub
			point = new_point
			px = size
			_text = text
			_name_w = DeepUi.display_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			_fit()
		if changed or refit:
			emit_changed()
		return refit

	func set_aside(room: Vector2) -> bool:
		## The grade row's size, once the stage has laid it out: the body keeps that much room.
		if room.is_equal_approx(aside):
			return false
		aside = room
		_fit()
		emit_changed()
		return true

	func _edge() -> float:
		## The tone's hard edge along the right and the foot (the kit's 6 px at a 26 px name).
		return maxf(3.0, round(float(px) * 0.24))

	func _tip() -> float:
		## How far the pointer stands out from the plate.
		return round(float(px) * 0.48)

	func _kicker_px() -> int:
		return maxi(DeepUi.min_text(), int(round(float(px) * 0.5)))

	func _sub_px() -> int:
		return maxi(DeepUi.min_text(), int(round(float(px) * 0.6)))

	func _price_px() -> int:
		return int(round(float(px) * (1.15 if phone else 1.25)))

	func _fee_px() -> int:
		## A station's fee: bold, a little under the name's size, never under the text floor.
		return maxi(DeepUi.min_text(), int(round(float(px) * 0.72)))

	func _price_w() -> float:
		var p: int = _price_px()
		return float(p) * 0.8 + DeepUi.display_font().get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, p).x

	func _fee_w() -> float:
		## The pyrite mark, then the sum and its word a little further apart than Barlow Bold's
		## narrow space sets them.
		var bold: Font = DeepUi.bold_font()
		var wide: float = float(px) * 0.95
		for word in price.split(" ", false):
			wide += bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, _fee_px()).x + float(px) * 0.22
		return wide

	func _kicker_w() -> float:
		return DeepUi._spaced_caps().get_string_size(kicker.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, _kicker_px()).x if not kicker.is_empty() else 0.0

	func _sub_lines() -> PackedStringArray:
		## A ware's line at its body's right is two short lines ("Trade one of" / "yours").
		if sub.is_empty():
			return PackedStringArray()
		if not ware:
			return PackedStringArray([sub])
		var words: PackedStringArray = sub.split(" ", false)
		if words.size() < 3:
			return PackedStringArray([sub])
		var half: int = int(ceil(words.size() * 0.5))
		return PackedStringArray([" ".join(words.slice(0, half)), " ".join(words.slice(half))])

	func _sub_w() -> float:
		var face: Font = DeepUi.semibold_font()
		var wide: float = 0.0
		for line in _sub_lines():
			wide = maxf(wide, face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, _sub_px()).x)
		return wide

	func _block_w(tall: float) -> float:
		return round(minf(tall * 0.88, float(px) * 3.0))

	func _body_h() -> float:
		## A ware's ink body under its band: the price's line and a little air.
		var face: Font = DeepUi.display_font()
		var tall: float = face.get_height(_price_px()) * 0.95 + float(px) * (0.3 if phone else 0.55)
		if not sub.is_empty():
			tall = maxf(tall, DeepUi.semibold_font().get_height(_sub_px()) * float(_sub_lines().size()) + float(px) * 0.5)
		return maxf(tall, aside.y + float(px) * 0.5)

	func _fit() -> void:
		var f: float = float(px)
		var face: Font = DeepUi.display_font()
		var line: float = face.get_height(px)
		## The words are capitals: the room the face keeps under them for descenders is given
		## back at the top, so they stand in the middle of their band.
		var low: float = face.get_descent(px) * 0.5
		var e: float = _edge()
		var tip: float = _tip()
		if ware:
			var band: float = line + f * (0.22 if phone else 0.36)
			content_margin_top = (tip if point == "up" else 0.0) + (band - line) * 0.5 + low
			content_margin_left = f * 0.6
			var body_w: float = (_price_w() if not price.is_empty() else 0.0) + (aside.x + f * 0.7 if aside.x > 0.0 else 0.0) + (_sub_w() + f * 0.7 if not sub.is_empty() else 0.0)
			var least: float = f * (4.6 if phone else 6.4)
			var widest: float = maxf(least, maxf(_name_w + f * 1.3, body_w + f * 1.3))
			content_margin_right = widest - content_margin_left - _name_w + e
			content_margin_bottom = (band - line) * 0.5 - low + _body_h() + e
			return
		var pad_top: float = f * (0.18 if phone else 0.3)
		var pad_bottom: float = f * (0.22 if phone else 0.34)
		var kicker_h: float = DeepUi._spaced_caps().get_height(_kicker_px()) if not kicker.is_empty() else 0.0
		var sub_h: float = DeepUi.semibold_font().get_height(_sub_px()) if not sub.is_empty() else 0.0
		if kicker.is_empty() and sub.is_empty():
			pad_top = f * (0.25 if phone else 0.55)
			pad_bottom = pad_top
		var tall: float = pad_top + kicker_h + line + sub_h + pad_bottom
		var block: float = _block_w(tall)
		content_margin_top = pad_top + kicker_h + low + (tip if point == "up" else 0.0)
		content_margin_bottom = pad_bottom + sub_h - low + e + (tip if point == "down" else 0.0)
		content_margin_left = block + f * 0.6 + (tip if point == "left" else 0.0)
		var inner: float = maxf(_name_w + (_fee_w() + f * 0.4 if not price.is_empty() else 0.0), maxf(_kicker_w(), _sub_w()))
		content_margin_right = inner - _name_w + f * 0.8 + e + (tip if point == "right" else 0.0)

	func _plate_rect(rect: Rect2) -> Rect2:
		## The plate itself: the rect less the pointer's room and the hard edge.
		var tip: float = _tip()
		var e: float = _edge()
		var r := Rect2(rect.position, rect.size - Vector2(e, e))
		match point:
			"left":
				r.position.x += tip
				r.size.x -= tip
			"right":
				r.size.x -= tip
			"up":
				r.position.y += tip
				r.size.y -= tip
			"down":
				r.size.y -= tip
		return r

	func _up(points: PackedVector2Array) -> PackedVector2Array:
		## Drawn against the label's lean (`DeepUi.lean_material`), so the plate stands square.
		if not leaned:
			return points
		var out := PackedVector2Array()
		for p in points:
			out.append(Vector2(p.x + (p.y - 14.0) * DeepUi.LEAN_NAME, p.y))
		return out

	func _box(ci: RID, r: Rect2, color: Color) -> void:
		RenderingServer.canvas_item_add_polygon(ci, _up(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])), PackedColorArray([color]))

	func _dots(ci: RID, r: Rect2) -> void:
		var corners := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var uvs := PackedVector2Array()
		for point_at in corners:
			uvs.append(point_at / DeepUi.DOT_CELL)
		RenderingServer.canvas_item_add_polygon(ci, _up(corners), PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, DeepUi.poster_dots().get_rid())

	func _icon(ci: RID, glyph: String, middle: Vector2, edge: float, color: Color) -> void:
		## A mark drawn upright under the lean.
		var art: Texture2D = Icons.texture(glyph, Icons.baked_size(edge * 1.5))
		var r := Rect2(middle - Vector2.ONE * edge * 0.5, Vector2.ONE * edge)
		var corners := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		RenderingServer.canvas_item_add_polygon(ci, _up(corners), PackedColorArray([color, color, color, color]),
			PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), art.get_rid())

	func _pointer(ci: RID, plate: Rect2, at_x: float, color: Color) -> void:
		var tip: float = _tip()
		var half: float = tip * 0.95
		var tri := PackedVector2Array()
		match point:
			"down":
				tri = PackedVector2Array([Vector2(at_x - half, plate.end.y), Vector2(at_x + half, plate.end.y), Vector2(at_x, plate.end.y + tip)])
			"up":
				tri = PackedVector2Array([Vector2(at_x - half, plate.position.y), Vector2(at_x, plate.position.y - tip), Vector2(at_x + half, plate.position.y)])
			"left":
				var mid: float = plate.get_center().y
				tri = PackedVector2Array([Vector2(plate.position.x, mid - half), Vector2(plate.position.x, mid + half), Vector2(plate.position.x - tip, mid)])
			"right":
				var mid: float = plate.get_center().y
				var x: float = plate.end.x + _edge()
				tri = PackedVector2Array([Vector2(x, mid - half), Vector2(x + tip, mid), Vector2(x, mid + half)])
		if not tri.is_empty():
			RenderingServer.canvas_item_add_polygon(ci, _up(tri), PackedColorArray([color]))

	func _family_now() -> Dictionary:
		var fam: Dictionary = DeepUi.family(tone)
		if shut:
			var grey: Color = tone.lerp(DeepUi.SLATE_HI, 0.72)
			return {"field": grey, "shadow": grey.darkened(0.3), "ink": DeepUi.MUTED, "hi": grey}
		if hot:
			return {"field": fam.hi, "shadow": fam.field, "ink": fam.ink, "hi": fam.hi}
		return fam

	func _draw(ci: RID, rect: Rect2) -> void:
		var fam: Dictionary = _family_now()
		var field: Color = fam.field
		var plate: Rect2 = _plate_rect(rect)
		var e: float = _edge()
		var f: float = float(px)
		## The tone's hard edge, set down and right under the whole plate.
		_box(ci, Rect2(plate.position + Vector2(e, e), plate.size), Color(field, 0.55 if shut else 1.0))
		if ware:
			_draw_ware(ci, rect, plate, fam)
			return
		var tall: float = plate.size.y
		var block_w: float = _block_w(tall)
		var block := Rect2(plate.position, Vector2(block_w, tall))
		_box(ci, block, field)
		_dots(ci, block)
		_box(ci, Rect2(plate.position.x + block_w, plate.position.y, plate.size.x - block_w, tall), DeepUi.INK)
		if not mark.is_empty():
			_icon(ci, mark, block.get_center(), minf(block_w, tall) * 0.5, Color(fam.ink, 0.6 if shut else 1.0))
		var left: float = plate.position.x + block_w + f * 0.6
		var face: Font = DeepUi.display_font()
		if not kicker.is_empty():
			var caps: Font = DeepUi._spaced_caps()
			var k: int = _kicker_px()
			var top: float = rect.position.y + content_margin_top - face.get_descent(px) * 0.5 - caps.get_height(k)
			caps.draw_string(ci, Vector2(left, top + caps.get_ascent(k)), kicker.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, k, Color(DeepUi.PAPER, 0.6 if shut else 0.9))
		if not sub.is_empty():
			var s: int = _sub_px()
			var semi: Font = DeepUi.semibold_font()
			var base: float = rect.end.y - content_margin_bottom + face.get_descent(px) * 0.5 + semi.get_ascent(s)
			semi.draw_string(ci, Vector2(left, base), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, s, DeepUi.MUTED)
		if not price.is_empty():
			## The fee after the name: the pyrite mark and the sum, bold, in gold.
			var size: int = _fee_px()
			var bold: Font = DeepUi.bold_font()
			var x: float = left + _name_w + f * 0.4
			var mid: float = rect.position.y + content_margin_top - face.get_descent(px) * 0.5 + face.get_height(px) * 0.5
			var edge: float = f * 0.62
			var dull: float = 0.55 if shut else 1.0
			## Every fee down the mine is pyrite: the purse's nugget, not the workshop's gold coin
			## (December 5, 2026).
			_icon(ci, "ore", Vector2(x + edge * 0.5, mid), edge, Color(DeepUi.ORE, dull))
			var at := Vector2(x + edge + f * 0.2, mid + (bold.get_ascent(size) - bold.get_descent(size)) * 0.5)
			for word in price.split(" ", false):
				bold.draw_string(ci, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(price_tone, price_tone.a * dull))
				at.x += bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + f * 0.22
		var plate_mid: float = plate.position.x + block_w + (plate.size.x - block_w) * 0.5
		if point_shift != 0.0:
			plate_mid = clampf(plate_mid + point_shift, plate.position.x + _tip(), plate.end.x - _tip())
		_pointer(ci, plate, plate_mid if point in ["down", "up"] else 0.0, field)
		if picked:
			_check(ci, plate)

	func _check(ci: RID, plate: Rect2) -> void:
		## The way this player chose: an ink disc in a paper ring on the plate's top right corner,
		## a check in it (board tunnels_picked).
		var r: float = round(float(px) * 0.55)
		var middle := Vector2(plate.end.x - r * 0.2, plate.position.y + r * 0.1)
		if leaned:
			middle.x += (middle.y - 14.0) * DeepUi.LEAN_NAME
		RenderingServer.canvas_item_add_circle(ci, middle, r + maxf(2.0, round(r * 0.16)), DeepUi.PAPER)
		RenderingServer.canvas_item_add_circle(ci, middle, r, DeepUi.INK)
		_icon(ci, "check", middle - (Vector2((middle.y - 14.0) * DeepUi.LEAN_NAME, 0.0) if leaned else Vector2.ZERO), r * 1.15, DeepUi.PAPER)

	func _draw_ware(ci: RID, rect: Rect2, plate: Rect2, fam: Dictionary) -> void:
		## The headed card: the band of the goods' color with dots, the ink body, the price.
		var f: float = float(px)
		var face: Font = DeepUi.display_font()
		var line: float = face.get_height(px)
		var band_h: float = line + f * (0.22 if phone else 0.36)
		var band := Rect2(plate.position, Vector2(plate.size.x, band_h))
		var body := Rect2(plate.position.x, plate.position.y + band_h, plate.size.x, plate.size.y - band_h)
		_box(ci, body, DeepUi.INK)
		_box(ci, band, fam.field)
		_dots(ci, band)
		_pointer(ci, plate, plate.get_center().x, fam.field)
		var x: float = plate.position.x + content_margin_left - f * 0.1
		if not price.is_empty():
			## The price: the pyrite mark and a large figure in the display face, gold within the
			## purse and coral beyond it.
			var p: int = _price_px()
			var mid: float = body.get_center().y
			var base: float = mid + (face.get_ascent(p) - face.get_descent(p)) * 0.5
			var edge: float = float(p) * 0.55
			var dear: bool = price_tone != DeepUi.ACCENT_HI
			_icon(ci, "ore", Vector2(x + edge * 0.5, mid), edge, Color(DeepUi.ORE, 0.55 if dear else 1.0))
			face.draw_string(ci, Vector2(x + edge + float(p) * 0.34, base), price, HORIZONTAL_ALIGNMENT_LEFT, -1, p, DeepUi.DANGER if dear else DeepUi.GOLD_HI)
		if not sub.is_empty():
			var s: int = _sub_px()
			var semi: Font = DeepUi.semibold_font()
			var lines: PackedStringArray = _sub_lines()
			var step: float = semi.get_height(s)
			var y: float = body.get_center().y - step * float(lines.size()) * 0.5 + semi.get_ascent(s)
			for said in lines:
				var w: float = semi.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
				semi.draw_string(ci, Vector2(body.end.x - f * 0.55 - w, y), said, HORIZONTAL_ALIGNMENT_LEFT, -1, s, DeepUi.MUTED)
				y += step

	func aside_spot(rect: Rect2) -> Vector2:
		## Where the row laid in a ware's body stands, from the label's own rect (its top left).
		var plate: Rect2 = _plate_rect(rect)
		var f: float = float(px)
		var band_h: float = DeepUi.display_font().get_height(px) + f * (0.22 if phone else 0.36)
		var body_mid: float = plate.position.y + band_h + (plate.size.y - band_h) * 0.5
		return Vector2(plate.end.x - f * 0.5 - aside.x, body_mid - aside.y * 0.5)
