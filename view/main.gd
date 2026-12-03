extends Control
## Deep Cut's root. The app shell is built in `view/app.gd`; this only hands over to it.
##
## The game's scripts take seconds to compile, and nothing moved while they did (the owner's
## workshop review L1, December 2, 2026). So the title is shown at once, exactly where the boot
## splash drew it, with a gold line running under it; the app's scripts load on a worker
## thread meanwhile, and once they are in the app is made behind the title, which then fades.
##
## The studio's three-second mark (`view/art/studio.ogv`, from the owner's xhoGames_sfx.mp4,
## December 2, 2026) plays over the title first, while the scripts load. Any key, click or tap
## skips it; `--no-intro` (after `--`) or DEEPCUT_NO_INTRO=1 leaves it out. The boot splash
## shows no picture now, so the start reads ink, studio, title, workshop.

const APP: String = "res://view/app.gd"
const TITLE: String = "res://view/art/title.png"
const INK := Color("0a0d18")
const GOLD := Color("ffd76a")
## How long the title takes to fade once the workshop stands behind it.
const FADE: float = 0.35
const STUDIO: String = "res://view/art/studio.ogv"
## The studio video's own background, so the bars round it on a screen of another shape match.
const STUDIO_GROUND := Color("1f1f1f")
const STUDIO_IN: float = 0.2
const STUDIO_OUT: float = 0.4
## How long the title stands on its own after the studio's mark, even when the app is ready.
const TITLE_HOLD: float = 0.8

signal studio_done

var _card: Control = null
var _line: Control = null
var _picture: Control = null
var _clock: float = 0.0
var _loading: bool = false
## On a phone the first page's own script loads behind the title too: made in the app's first
## drawing, it held the title's line still for a third of a second on a desk, seconds on a phone.
const PHONE_FIRST: String = "res://view/phone/descend_phone.gd"
var _also: Array = []
var _studio: Control = null
var _studio_ending: bool = false
var _title_since: float = -1.0

func _ready() -> void:
	## No window (the suites, the tools): straight to the app, as before.
	if DisplayServer.get_name() == "headless" or ResourceLoader.load_threaded_request(APP, "", false) != OK:
		_hand_over(load(APP))
		return
	_loading = true
	if _phone_likely():
		_also.append(PHONE_FIRST)
	_build_card()

func _phone_likely() -> bool:
	## The phone form as DeepUi.detect_phone has it, without loading the kit to ask: a phone or a
	## window asked to stand in for one (a tablet loads the page for nothing, and no harm).
	var asked: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if asked.has("--desktop") or OS.get_environment("DEEPCUT_FORM") == "desktop":
		return false
	return asked.has("--phone") or OS.get_environment("DEEPCUT_FORM") == "phone" or OS.has_feature("ios") or OS.has_feature("android")
	if _intro_wanted():
		_play_studio()
	## While the studio's mark is up the title waits unseen, so it does not flash before the
	## video's first frame (owner, December 2, 2026); it shows as the mark fades.
	_show_title(_studio == null)

func _build_card() -> void:
	_card = Control.new()
	_card.name = "TitleCard"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_card)
	var ground := ColorRect.new()
	ground.color = INK
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(ground)
	var art: Texture2D = load(TITLE) if ResourceLoader.exists(TITLE) else null
	if art == null:
		return
	## Drawn at the splash's own size in screen pixels, so the change from the engine's splash
	## to this card does not move it.
	var scale: float = maxf(0.01, get_viewport().get_final_transform().x.x)
	var picture := TextureRect.new()
	picture.texture = art
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size_px: Vector2 = art.get_size() / scale
	picture.set_anchors_preset(Control.PRESET_CENTER)
	picture.offset_left = -size_px.x * 0.5
	picture.offset_right = size_px.x * 0.5
	picture.offset_top = -size_px.y * 0.5
	picture.offset_bottom = size_px.y * 0.5
	_card.add_child(picture)
	_picture = picture
	## The line under the title: a short gold stretch running back and forth along a dim rule.
	_line = Control.new()
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.set_anchors_preset(Control.PRESET_CENTER)
	var line_w: float = size_px.x * 0.42
	_line.offset_left = -line_w * 0.5
	_line.offset_right = line_w * 0.5
	_line.offset_top = size_px.y * 0.5 + 18.0 / scale
	_line.offset_bottom = _line.offset_top + 6.0 / scale
	_line.draw.connect(_draw_line)
	_card.add_child(_line)

func _draw_line() -> void:
	var w: float = _line.size.x
	var h: float = _line.size.y
	_line.draw_rect(Rect2(0, h * 0.35, w, h * 0.3), Color(GOLD, 0.18))
	var run: float = w * 0.28
	var t: float = 0.5 - 0.5 * cos(_clock * 2.2)
	var x: float = (w - run) * t
	_line.draw_rect(Rect2(x, 0, run, h), GOLD)

func _intro_wanted() -> bool:
	if OS.get_environment("DEEPCUT_NO_INTRO") not in ["", "0"]:
		return false
	if "--no-intro" in OS.get_cmdline_user_args() or "--no-intro" in OS.get_cmdline_args():
		return false
	return ResourceLoader.exists(STUDIO)

func _show_title(shown: bool) -> void:
	for part in [_picture, _line]:
		if part != null and is_instance_valid(part):
			part.visible = shown

func _play_studio() -> void:
	var stream: VideoStream = load(STUDIO) as VideoStream
	if stream == null:
		return
	_studio = Control.new()
	_studio.name = "Studio"
	_studio.mouse_filter = Control.MOUSE_FILTER_STOP
	_studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_studio)
	var ground := ColorRect.new()
	ground.color = STUDIO_GROUND
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio.add_child(ground)
	## Fitted whole on any screen shape (the desk's 16:9 and the phone's wider frame alike).
	var frame := AspectRatioContainer.new()
	frame.ratio = 16.0 / 9.0
	frame.stretch_mode = AspectRatioContainer.STRETCH_FIT
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_studio.add_child(frame)
	var player := VideoStreamPlayer.new()
	player.stream = stream
	player.expand = true
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.volume_db = linear_to_db(maxf(_loudness(), 0.0001))
	frame.add_child(player)
	player.finished.connect(_end_studio)
	player.play()
	_studio.modulate.a = 0.0
	_studio.create_tween().tween_property(_studio, "modulate:a", 1.0, STUDIO_IN)

## The player's master and effects levels, read straight from the settings file: the audio
## service is part of the app, which is still loading.
func _loudness() -> float:
	var master: float = 0.8
	var effects: float = 0.85
	var text: String = FileAccess.get_file_as_string("user://deepcut/settings.json")
	var saved: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if saved is Dictionary:
		if saved.get("master_volume") is float or saved.get("master_volume") is int:
			master = clampf(float(saved.master_volume), 0.0, 1.0)
		if saved.get("sfx_volume") is float or saved.get("sfx_volume") is int:
			effects = clampf(float(saved.sfx_volume), 0.0, 1.0)
	return master * effects

func _input(event: InputEvent) -> void:
	if _studio == null or _studio_ending:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) 		or (event is InputEventMouseButton and event.pressed) 		or (event is InputEventScreenTouch and event.pressed) 		or (event is InputEventJoypadButton and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		_end_studio()

func _end_studio() -> void:
	if _studio == null or _studio_ending:
		return
	_studio_ending = true
	_show_title(true)
	var player: VideoStreamPlayer = _studio.find_children("*", "VideoStreamPlayer", true, false).front()
	## The mark fades to its own grey first, then the grey to the title, so the two never
	## show through each other.
	var fade := _studio.create_tween()
	if player != null:
		fade.tween_property(player, "modulate:a", 0.0, STUDIO_OUT * 0.5)
		fade.parallel().tween_property(player, "volume_db", -60.0, STUDIO_OUT)
	fade.tween_property(_studio, "modulate:a", 0.0, STUDIO_OUT * 0.75).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(func() -> void:
		_studio.queue_free()
		_studio = null
		_title_since = _clock
		studio_done.emit())

func _process(delta: float) -> void:
	if not is_instance_valid(_card) and _studio == null:
		set_process(false)
		return
	_clock += delta
	if _line != null and is_instance_valid(_line):
		_line.queue_redraw()
	if not _loading:
		return
	var status: int = ResourceLoader.load_threaded_get_status(APP)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	## The first page after the app, never beside it: two scripts that share classes, compiled on
	## two workers at once, raced and failed to find each other's classes (an export, December 2).
	if not _also.is_empty():
		var page: String = str(_also[0])
		if not bool(get_meta("asked", false)):
			set_meta("asked", true)
			if ResourceLoader.load_threaded_request(page, "", false) != OK:
				_also.clear()
			return
		var page_status: int = ResourceLoader.load_threaded_get_status(page)
		if page_status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if page_status == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(page)
		_also.clear()
	_loading = false
	var script: Script = ResourceLoader.load_threaded_get(APP) if status == ResourceLoader.THREAD_LOAD_LOADED else load(APP)
	_hand_over(script)

func _hand_over(script: Script) -> void:
	if script == null:
		return
	var shell: Node = script.new()
	add_child(shell)
	if _card == null:
		return
	## The title stays over the workshop for its first frames, then fades; the studio's mark,
	## if it is still playing, stays over both and has its say first.
	move_child(_card, get_child_count() - 1)
	if _studio != null:
		move_child(_studio, get_child_count() - 1)
		await studio_done
	await get_tree().process_frame
	await get_tree().process_frame
	var held: float = _clock - _title_since
	if _title_since >= 0.0 and held < TITLE_HOLD:
		await get_tree().create_timer(TITLE_HOLD - held).timeout
	var fade := _card.create_tween()
	fade.tween_property(_card, "modulate:a", 0.0, FADE).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(_card.queue_free)
