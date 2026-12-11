extends Control
## The delver's passive, named on their slab (the owner's passive tag review, December 11, 2026):
## a small leaning plate in two parts under the health number, the passive's own mark in ink on a
## cell of the delver's color, then its name in paper on ink. What it does is on its plate (a
## hover, the focus, or a finger's tap or hold: `Plates.passive`), never on the slab.
## It goes gold and springs when the passive pays (`pay`), and grey once a passive used once a
## turn is used (`spent`). Where the pills over the bar or a crowded dock leave its name no room
## it stands as its mark alone (`compact`). The ring lays it out (`vitals_ring.gd`).

const DockLook = preload("res://view/battle/dock_look.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")
const Tips = preload("res://view/ui/tips.gd")

## How long it stays gold after it pays, in seconds.
const PAY_SECONDS: float = 0.55

var passive: Dictionary = {}
var tone: Color = DockLook.PAPER
var mark: TextureRect
var label: Label
## The mark alone, with no name.
var compact: bool = false:
	set(value):
		if compact != value:
			compact = value
			_lay()
## Used for this turn (Puck's Sleight): grey until it is ready again.
var spent: bool = false:
	set(value):
		if spent != value:
			spent = value
			_dress()
## It is paying out right now: gold.
var paying: bool = false
## Where a finger also counts as on it, in its own measures (the face beside it on the phone).
var reach: Array[Rect2] = []

var _lean: float = 5.0
var _pad: float = 8.0
var _icon: float = 19.0
var _tall: float = 25.0
var _pay_token: int = 0

func _init() -> void:
	name = "PassiveTag"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	visible = false
	if DeepUi.phone:
		_lean = DeepUi.pt(2.5)
		_pad = DeepUi.pt(2.5)
		_icon = DeepUi.pt(10)
		_tall = DeepUi.pt(13.5)
	mark = TextureRect.new()
	mark.name = "Mark"
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.modulate = DockLook.INK
	add_child(mark)
	label = Label.new()
	label.name = "Said"
	## The phone's is already at the text floor: a lighter weight keeps it quieter than the health.
	label.add_theme_font_override("font", DeepUi.semibold_font() if DeepUi.phone else DeepUi.bold_font())
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.set_text_size(label, 11 if DeepUi.phone else 14)
	add_child(label)
	label.minimum_size_changed.connect(_lay)
	_dress()

func show_passive(what: Dictionary, tint: Color) -> void:
	## Whose passive it names, in their color. One with no words of its own shows nothing.
	var named: bool = not str(what.get("text", "")).is_empty() and not str(what.get("name", "")).is_empty()
	var bright: Color = bright_of(tint)
	if visible == named and passive == what and tone == bright:
		return
	passive = what
	tone = bright
	visible = named
	if named:
		label.text = str(what.name)
		mark.texture = GemIcons.texture(emblem(what), GemIcons.baked_size(_icon * 2.0))
	_lay()
	_dress()

func explain(build: Callable, dock: Control) -> void:
	## Its plate (`build`), standing over the dock's top line so it never covers the face beside
	## it. On the phone a tap opens it as a hold does: there is nothing else a tap on it means.
	Tips.attach(self, build, {"over": dock})
	if not DeepUi.phone:
		return
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not Tips.held(self) \
				and event.position.distance_to(get_meta("tip_press_at", event.position)) <= Tips.HOLD_SLIP:
			Tips.open_sheet(self))

static func emblem(what: Dictionary) -> String:
	var key: String = str(what.get("emblem", ""))
	return key if GemIcons.known(key) else "spark"

static func bright_of(tint: Color) -> Color:
	## The delver's own hue, always light enough to carry an ink mark (Vesper's and Rue's tints
	## are nearly black).
	return Color.from_hsv(tint.h, clampf(tint.s * 0.62, 0.26, 0.46), 0.95)

func cell() -> float:
	## How wide the mark's cell stands: the whole tag, when it is compact.
	return _icon + _pad * 1.1 + _lean

func full_width() -> float:
	## How wide it stands with its name, whether or not the name shows now.
	return ceilf(cell() + label.get_combined_minimum_size().x + _pad * 1.7)

func height() -> float:
	return maxf(_tall, label.get_combined_minimum_size().y - (DeepUi.pt(1) if DeepUi.phone else 0.0))

func _lay() -> void:
	var tall: float = height()
	label.visible = not compact
	var want := Vector2(cell() if compact else full_width(), tall)
	custom_minimum_size = want
	size = want
	mark.size = Vector2(_icon, _icon)
	mark.position = Vector2((cell() - _icon) * 0.5 + 0.5, (tall - _icon) * 0.5)
	var said: Vector2 = label.get_combined_minimum_size()
	label.size = said
	label.position = Vector2(cell() + _pad * 0.55, (tall - said.y) * 0.5).round()
	queue_redraw()

func _dress() -> void:
	DockLook.set_ink(label, &"font_color", DockLook.INK if paying else (DockLook.DIM if spent else DockLook.PAPER))
	queue_redraw()

func pay(seconds: float = PAY_SECONDS) -> void:
	## The passive pays: gold for a moment, with a jolt (still, under the fewer-flashes setting).
	## One that pays again before it has settled stays gold.
	if not visible:
		return
	_pay_token += 1
	var token: int = _pay_token
	paying = true
	_dress()
	if DeepUi.headless() or not is_inside_tree():
		paying = false
		_dress()
		return
	if not ScreenFx.calm:
		pivot_offset = size * 0.5
		DeepUi.spring(self, 0.2, 5.0, 0.35)
	get_tree().create_timer(seconds).timeout.connect(_settle.bind(token))

func _settle(token: int) -> void:
	if token == _pay_token:
		paying = false
		_dress()

func settle() -> void:
	## A new fight: nothing is paying and nothing is used.
	_pay_token += 1
	paying = false
	spent = false
	_dress()

func _has_point(at: Vector2) -> bool:
	if Rect2(Vector2.ZERO, size).has_point(at):
		return true
	for rect in reach:
		if rect.has_point(at):
			return true
	return false

func _draw() -> void:
	var whole := Rect2(Vector2.ZERO, size)
	var drop: Vector2 = Vector2(DeepUi.pt(1), DeepUi.pt(1)) if DeepUi.phone else Vector2(2, 3)
	draw_colored_polygon(DockLook.lean_quad(Rect2(drop, size), _lean), DockLook.INK_DEEP if paying else Color(0, 0, 0, 0.35))
	draw_colored_polygon(DockLook.lean_quad(whole, _lean), DockLook.GOLD_HI if paying else DockLook.INK)
	draw_colored_polygon(DockLook.lean_quad(Rect2(Vector2(2, 2), Vector2(cell() - 2.0, size.y - 4.0)), _lean * 0.85),
		Color.WHITE if paying else (DockLook.RES_GREY if spent else tone))
