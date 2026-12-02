extends Control
## Deep Cut's root. The app shell is built in `view/app.gd`; this only hands over to it.
##
## The game's scripts take seconds to compile, and nothing moved while they did (the owner's
## workshop review L1, December 2, 2026). So the title is shown at once, exactly where the boot
## splash drew it, with a gold line running under it; the app's scripts load on a worker
## thread meanwhile, and once they are in the app is made behind the title, which then fades.

const APP: String = "res://view/app.gd"
const TITLE: String = "res://view/art/title.png"
const INK := Color("0a0d18")
const GOLD := Color("ffd76a")
## How long the title takes to fade once the workshop stands behind it.
const FADE: float = 0.35

var _card: Control = null
var _line: Control = null
var _clock: float = 0.0
var _loading: bool = false

func _ready() -> void:
	## No window (the suites, the tools): straight to the app, as before.
	if DisplayServer.get_name() == "headless" or ResourceLoader.load_threaded_request(APP, "", false) != OK:
		_hand_over(load(APP))
		return
	_loading = true
	_build_card()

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

func _process(delta: float) -> void:
	if not _loading:
		set_process(false)
		return
	_clock += delta
	if _line != null:
		_line.queue_redraw()
	var status: int = ResourceLoader.load_threaded_get_status(APP)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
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
	## The title stays over the workshop for its first frames, then fades.
	move_child(_card, get_child_count() - 1)
	await get_tree().process_frame
	await get_tree().process_frame
	var fade := _card.create_tween()
	fade.tween_property(_card, "modulate:a", 0.0, FADE).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(_card.queue_free)
