extends Control
## The delver's vitals on their slab (the owner's hotbar round 3, December 1, 2026; a ring stood
## here once, and the name stays for the callers): their face in a cut-corner window, the health
## numbers large beside it, and along the slab's foot one health bar with everything on it
## (`vitals_bar.gd`): health, block as a pale blue stretch after it, what Poison and Burn will
## take hatched at its end, a line every 10 (fewer as the numbers grow). Block, Poison, Burn and
## Regeneration each say their number in a pill above the bar's right end, never on the bar
## itself (the owner); a player alone has no chips for them as well (the owner's hotbar review
## C3, December 1, 2026: one home for what acts on health). Burn's pill says its stacks, the
## bar's hatching what gets past the block. The bar leans as the slab's edge does (`set_slant`).
## At a quarter health or less the slab carries the alarm: the number and the heart go coral,
## the heart beats, a coral frame stands round the bar (review J1). A blow lands on it with
## `take_hit` (review J2), and whose slab it is stands on a small ink plate at the foot of the
## face (`set_name_tag`, review P2).
## The delver's passive is named on a tag under the health number (`set_passive`, the owner's
## passive tag review, December 11, 2026), on the phone as on the desk: the phone's slab is as
## much wider as the name needs.
## It answers the calls the ring did (`set_values`, `set_poison`, `preview`); `set_vitals` gives
## it the whole numbers the bar's lines are drawn from.

const Roster = preload("res://view/home/roster.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")
const DockLook = preload("res://view/battle/dock_look.gd")
const VitalsBar = preload("res://view/battle/vitals_bar.gd")
const PassiveTag = preload("res://view/battle/passive_tag.gd")

## Poison's violet (kept for the callers that read it here).
const POISON_TONE := DockLook.POISON
## How far the window's corners are cut, a share of its edge.
const CUT: float = 0.11
## The health number at a quarter or less.
const LOW_TONE := Color("ff9d90")
## How tall the phone's vitals stand, in points: the numbers, two rows of pills, the bar.
const PHONE_STAND_PT: float = 66.0

var ratio: float = 1.0
var fill: Color = DeepUi.HP
var warn: bool = true
var text: String = ""
## Block as a share of full health (kept for the callers that read it).
var overlay: float = 0.0
var overlay_color: Color = DeepUi.BLOCK
## A share of full health shown pulsing at the end of the health: what is about to be lost.
var preview: float = 0.0:
	set(value):
		preview = value
		if bar != null:
			bar.preview = int(round(value * float(bar.most)))
## The preview as a price the player is choosing (paper) rather than a blow (red).
var preview_is_price: bool = false:
	set(value):
		preview_is_price = value
		if bar != null:
			bar.preview_tone = DockLook.PAPER if value else Color(1.0, 0.35, 0.3)
var portrait: Roster.Portrait
## The numbers (what a Birthstone's act sets its own words beside).
var plate: Control
## The pills over the bar: the block, what the next poison tick takes, Burn's stacks, and
## Regeneration's.
var shield_badge: PanelContainer
var poison_badge: PanelContainer
var burn_badge: PanelContainer
var regen_badge: PanelContainer
var poison: float = 0.0
var bar: VitalsBar
## The slab's color, for the window's and the bar's hard shadows.
var field_shadow: Color = Color(0.4, 0.1, 0.12, 1.0):
	set(value):
		field_shadow = value
		if bar != null:
			bar.shadow = value.darkened(0.35)
		queue_redraw()

var _hp_label: Label
var _max_label: Label
var _heart: TextureRect
var _shield_label: Label
var _poison_label: Label
var _burn_label: Label
var _regen_label: Label
var _window: Control
var _badges: HBoxContainer
## The pills that will not fit beside the face stand in a second row over the first.
var _badges_up: HBoxContainer
## Whose slab it is, on a small ink plate at the foot of the face.
var _name_tag: PanelContainer
var _name_label: Label
## The delver's passive, under the health number.
var passive_tag: PassiveTag
## The phone's dock has no room left for the slab the passive's name needs: the mark alone.
var passive_tight: bool = false:
	set(value):
		if passive_tight != value:
			passive_tight = value
			_fit_width()
## A quarter health or less: the alarm is up, and the heart beating.
var low: bool = false
var _beat: Tween = null
var _face: float = 92.0
var _gap: float = 12.0
var _bar_w: float = 176.0
var _bar_h: float = 38.0
var _number_px: int = 42
var _hp: int = 0
var _most: int = 1
var _block: int = 0
var _poison_hp: int = 0
var _burn_hp: int = 0
var _burn_stacks: int = 0
var _regen: int = 0
## How far past their own box the desk's numbers may run (the slab is wider at its head than at
## its foot, where the bar ends).
var number_reach: float = 16.0

func on_ground(tone: Color) -> void:
	## The slab's color: the small words on it in ink, or in paper on a dark ground.
	var ink: Color = DeepUi.on_field(tone)
	_max_label.add_theme_color_override("font_color", ink)

func set_name_tag(words: String) -> void:
	## Whose slab this is (review P2): their name on an ink plate at the foot of the face.
	_name_label.text = words
	_name_tag.visible = not words.is_empty()
	_place()

func set_passive(passive: Dictionary, tint: Color, spent: bool = false) -> void:
	## The passive this slab names, in its delver's color; grey once it is used for the turn.
	passive_tag.show_passive(passive, tint)
	passive_tag.spent = spent
	_fit_width()

func passive_extra() -> float:
	## How much wider the phone's slab stands for the passive's name (nothing on the desk, where
	## the slab has the room).
	if not DeepUi.phone or not passive_tag.visible:
		return 0.0
	return maxf(0.0, ceilf(passive_tag.full_width() - _bar_w - DeepUi.pt(2)))

func fit_passive(needs: float, room: float) -> void:
	## Whether the phone's dock has the room for the passive's name: `needs` is what the dock
	## takes with the slab as wide as it stands now, `room` what the screen has.
	if DeepUi.phone and passive_tag.visible:
		passive_tight = needs - (custom_minimum_size.x - _face - _gap - _bar_w) + passive_extra() > room + 0.5

func _fit_width() -> void:
	var want: float = _face + _gap + _bar_w + (0.0 if passive_tight else passive_extra())
	if not is_equal_approx(custom_minimum_size.x, want):
		custom_minimum_size.x = want
	_place()

func set_slant(share: float) -> void:
	## How far the slab's edge leans for each pixel of height: the bar leans the same.
	bar.slant = share

func _init(edge: float = 92.0, character: String = "") -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_face = edge
	_gap = DeepUi.pt(4) if DeepUi.phone else 12.0
	## (The phone's slab is a little wider since the phone pass D4/P1, December 3, 2026: its
	## bar runs the slab's width, and two pills stand beside the face.)
	_bar_w = DeepUi.pt(64) if DeepUi.phone else 136.0
	_bar_h = DeepUi.pt(13) if DeepUi.phone else 36.0
	_number_px = 20 if DeepUi.phone else 46
	custom_minimum_size = Vector2(_face + _gap + _bar_w, _stand())
	## The window: a cut-corner square of ink that crops whatever stands in it (a painting, a
	## face, the crest of the Birthstone standing in for one).
	_window = Control.new()
	_window.name = "Window"
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_window.size = Vector2(_face, _face)
	_window.draw.connect(func() -> void:
		_window.draw_colored_polygon(DockLook.cut_rect(Rect2(Vector2.ZERO, _window.size), _window.size.x * CUT), DockLook.INK))
	add_child(_window)
	## The plate is drawn larger than the window, so its leaning frame falls outside the cut and
	## only its face (or the stone standing in for one) shows.
	var over: float = _face * 0.16
	portrait = Roster.Portrait.new(character, Vector2(_face + over * 2.0, _face + over * 2.0))
	portrait.position = Vector2(-over, -over)
	portrait.size = Vector2(_face + over * 2.0, _face + over * 2.0)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.add_child(portrait)
	## The numbers: the heart, the health large, its most small.
	var numbers := HBoxContainer.new()
	numbers.name = "Numbers"
	numbers.add_theme_constant_override("separation", int(DeepUi.pt(3)) if DeepUi.phone else 6)
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(numbers)
	plate = numbers
	_heart = DeepUi.icon(numbers, "heart", DeepUi.pt(10) if DeepUi.phone else 22.0, DockLook.HP_FILL)
	_heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_label = Label.new()
	_hp_label.add_theme_font_override("font", DeepUi.bold_font())
	_hp_label.add_theme_color_override("font_color", DockLook.PAPER)
	_hp_label.add_theme_color_override("font_shadow_color", DockLook.INK)
	_hp_label.add_theme_constant_override("shadow_offset_x", 3 if not DeepUi.phone else 2)
	_hp_label.add_theme_constant_override("shadow_offset_y", 3 if not DeepUi.phone else 2)
	_hp_label.add_theme_constant_override("shadow_outline_size", 0)
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not DeepUi.headless():
		_hp_label.material = DeepUi.lean_material()
	DeepUi.set_text_size(_hp_label, _number_px)
	numbers.add_child(_hp_label)
	_max_label = Label.new()
	_max_label.add_theme_font_override("font", DeepUi.bold_font())
	_max_label.add_theme_color_override("font_color", DockLook.INK)
	_max_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_max_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_max_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.set_text_size(_max_label, 12 if DeepUi.phone else 19)
	## On the desk the most is laid by hand: after the health, or under it when both are long.
	if DeepUi.phone:
		numbers.add_child(_max_label)
	else:
		add_child(_max_label)
	bar = VitalsBar.new(_bar_h)
	bar.name = "Bar"
	add_child(bar)
	## The pills over the bar's right end, in the order the bar shows what they count: what Burn
	## and Poison will take (the end of the health), then the block (after it).
	_badges = HBoxContainer.new()
	_badges.name = "Pills"
	_badges.add_theme_constant_override("separation", int(DeepUi.pt(2)) if DeepUi.phone else 5)
	_badges.alignment = BoxContainer.ALIGNMENT_END
	_badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_badges)
	_badges_up = HBoxContainer.new()
	_badges_up.name = "PillsOver"
	_badges_up.add_theme_constant_override("separation", int(DeepUi.pt(2)) if DeepUi.phone else 5)
	_badges_up.alignment = BoxContainer.ALIGNMENT_END
	_badges_up.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_badges_up)
	regen_badge = _badge(_badges, "heart", VitalsBar.REGEN)
	_regen_label = regen_badge.get_node("Row/Said")
	burn_badge = _badge(_badges, "flame", DockLook.EMBER)
	_burn_label = burn_badge.get_node("Row/Said")
	poison_badge = _badge(_badges, "drop", DockLook.POISON)
	_poison_label = poison_badge.get_node("Row/Said")
	shield_badge = _badge(_badges, "shield", DockLook.BLOCK_HI)
	_shield_label = shield_badge.get_node("Row/Said")
	## The name plate: ink, leaning, paper words, at the foot of the face.
	_name_tag = PanelContainer.new()
	_name_tag.name = "NameTag"
	_name_tag.add_theme_stylebox_override("panel", DockLook.lean_box(DockLook.INK, DeepUi.pt(3) if DeepUi.phone else 5.0, DeepUi.pt(4) if DeepUi.phone else 9.0, DeepUi.pt(0.5) if DeepUi.phone else 1.0))
	_name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_tag.visible = false
	_name_tag.z_index = 1
	add_child(_name_tag)
	_name_label = DeepUi.label(_name_tag, "", 11 if DeepUi.phone else 13, DockLook.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_name_label.add_theme_font_override("font", DeepUi.bold_font())
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	passive_tag = PassiveTag.new()
	add_child(passive_tag)
	passive_tag.minimum_size_changed.connect(_fit_width)
	resized.connect(_place)
	numbers.resized.connect(_place)
	_badges.resized.connect(_place)

func _stand() -> float:
	## How tall the vitals stand at the least. The phone's (the phone pass D4/P1, December 3,
	## 2026): the face and the numbers along the top, two rows of pills over the bar's right end,
	## the bar along the foot.
	return DeepUi.pt(PHONE_STAND_PT) if DeepUi.phone else _face

func _badge(parent: Node, glyph: String, tone: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.name = "Badge"
	var small: bool = DeepUi.phone
	badge.add_theme_stylebox_override("panel", DockLook.lean_box(tone, 4.0, DeepUi.pt(3) if small else 7.0, 0.0, DockLook.INK, DeepUi.pt(1) if small else 2.0))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(badge)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override("separation", int(DeepUi.pt(1)) if small else 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(row)
	var mark := DeepUi.icon(row, glyph, DeepUi.pt(8) if small else 14.0, DockLook.INK)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var said := DeepUi.label(row, "", 11 if small else 16, DockLook.INK)
	said.name = "Said"
	said.add_theme_font_override("font", DeepUi.bold_font())
	return badge

func _place() -> void:
	## The window at the top left with the numbers beside it; the bar along the foot, the whole
	## width; the pills over the bar's right end. A number too long for the room steps down.
	_window.position = Vector2.ZERO
	_window.size = Vector2(_face, _face)
	var left: float = _face + _gap
	var room: float = maxf(40.0, size.x - left)
	var numbers: Control = plate
	var stacked: bool = _fit_numbers(room)
	numbers.reset_size()
	if DeepUi.phone:
		## The phone's numbers stand over the bar's right end (D4), or beside the face with the
		## passive's tag under them.
		numbers.position = Vector2(left if passive_tag.visible else maxf(left, size.x - numbers.size.x - DeepUi.pt(1)), -DeepUi.pt(1)).round()
	else:
		numbers.position = Vector2(left, -2.0)
		var most: Vector2 = _max_label.get_combined_minimum_size()
		_max_label.size = most
		if stacked:
			## Long numbers: the most under the health, in from the heart.
			_max_label.position = Vector2(left + _heart.custom_minimum_size.x + 6.0, numbers.position.y + numbers.size.y - 9.0).round()
		else:
			_max_label.position = Vector2(numbers.position.x + numbers.size.x + 6.0, numbers.position.y + numbers.size.y - most.y - 7.0).round()
	var tall: float = maxf(size.y, _stand())
	bar.position = Vector2(0, tall - _bar_h)
	bar.size = Vector2(maxf(40.0, size.x), _bar_h)
	## The name plate straddles the face's foot on the desk; on the phone, where the pills stand
	## level with it, it keeps inside the face (and a player alone has none there: P1).
	var name_end: float = 0.0
	if _name_tag.visible:
		## Its whole name, unless that is wider than the face and a little: then trimmed.
		## (A label that may trim measures as narrow as its ellipsis: measured untrimmed.)
		_name_label.clip_text = false
		_name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_name_label.custom_minimum_size.x = 0.0
		var most: float = _face if DeepUi.phone else _face + 30.0
		var said: Vector2 = _name_tag.get_combined_minimum_size()
		if said.x > most:
			var pad: float = said.x - _name_label.get_combined_minimum_size().x
			_name_label.clip_text = true
			_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_name_label.custom_minimum_size.x = maxf(0.0, most - pad)
			said = _name_tag.get_combined_minimum_size()
		var wide: float = said.x
		_name_tag.size = said
		var foot: float = _face - said.y + DeepUi.pt(1) if DeepUi.phone else _face - said.y * 0.45
		_name_tag.position = Vector2((_face - wide) * 0.5, foot).round()
		name_end = _name_tag.position.x + said.x
	## The pills never reach the name (the phone pass P1): the first row has the room right of
	## the face, or of the name where that runs past it; what will not fit stands in a row over
	## it. On the phone a player alone has no name plate and the first row the whole width.
	var clear: float = _face + _gap * 0.5
	if DeepUi.phone:
		clear = 0.0 if not _name_tag.visible else _face + _gap
	elif _name_tag.visible:
		clear = maxf(clear, name_end + _gap * 0.5)
	_sort_pills(maxf(40.0, bar.size.x - clear))
	_badges.reset_size()
	_badges_up.reset_size()
	## The pills: right ends level with the bar's own right end, in the room between the
	## numbers and the bar.
	var pills_y: float = bar.position.y - _badges.size.y - (DeepUi.pt(2) if DeepUi.phone else 5.0)
	_badges.position = Vector2(bar.position.x + bar.size.x - _badges.size.x, pills_y).round()
	_badges_up.position = Vector2(bar.position.x + bar.size.x - _badges_up.size.x, pills_y - _badges_up.size.y - (DeepUi.pt(1) if DeepUi.phone else 3.0)).round()
	_place_passive(left, stacked)
	if not is_equal_approx(custom_minimum_size.y, _stand()):
		custom_minimum_size.y = _stand()
	queue_redraw()

func _place_passive(left: float, stacked: bool) -> void:
	## The passive's tag under the numbers, its left end level with the heart's. Its name gives
	## way to the pills (a second row of them, or one grown with the text) and to the slab's edge;
	## the mark always stands.
	if not passive_tag.visible:
		return
	var small: bool = DeepUi.phone
	var foot: float = plate.position.y + plate.size.y + (DeepUi.pt(0.5) if small else 6.0)
	if stacked:
		foot = _max_label.position.y + _max_label.size.y + 1.0
	var at := Vector2(left - 2.0, foot).round()
	var tall: float = passive_tag.height()
	var whole := Rect2(at, Vector2(passive_tag.full_width(), tall))
	## How far right it may run: the slab leans out past the ring toward its head.
	var most: float = size.x + (DeepUi.pt(3) if small else number_reach * 0.5)
	var crowded: bool = passive_tight or whole.end.x > most + 0.5
	for row in [_badges, _badges_up]:
		var any: bool = row.get_children().any(func(pill: Node) -> bool: return (pill as Control).visible)
		if any and Rect2(row.position, row.size).grow_individual(3.0, 0.0, 3.0, 0.0).intersects(whole):
			crowded = true
	passive_tag.compact = crowded
	passive_tag.position = at
	if small:
		## A finger's target: the face and the tag together, 28 points tall at the least.
		var grow: float = maxf(0.0, (DeepUi.pt(DeepUi.FINGER_LEAST) - tall) * 0.5)
		passive_tag.reach = [Rect2(-at, Vector2(_face, _face)), Rect2(Vector2(0, -grow), Vector2(maxf(passive_tag.size.x, DeepUi.pt(DeepUi.FINGER_LEAST)), tall + grow * 2.0))]

func _sort_pills(room: float) -> void:
	## The pills showing, in the bar's order, the last ones (block, then poison) nearest the bar's
	## right end; what will not fit in `room` goes up a row, the first of them first.
	var order: Array = [regen_badge, burn_badge, poison_badge, shield_badge]
	var gap: float = float(_badges.get_theme_constant(&"separation"))
	var used: float = 0.0
	var below: Array = []
	for k in range(order.size() - 1, -1, -1):
		var pill: PanelContainer = order[k]
		if not pill.visible:
			continue
		var w: float = pill.get_combined_minimum_size().x + (gap if used > 0.0 else 0.0)
		if used + w <= room or below.is_empty():
			used += w
			below.push_front(pill)
	for pill in order:
		var home: Node = _badges if below.has(pill) else _badges_up
		if pill.get_parent() != home:
			pill.get_parent().remove_child(pill)
			home.add_child(pill)
	## Keep the bar's order inside each row.
	for row in [_badges, _badges_up]:
		var at: int = 0
		for pill in order:
			if pill.get_parent() == row:
				row.move_child(pill, at)
				at += 1

func _fit_numbers(room: float) -> bool:
	## The health steps down a size at a time until the numbers fit beside the face. On the desk
	## long numbers stand the most under the health instead (true), and only then step down.
	var font: Font = _hp_label.get_theme_font(&"font")
	var has_max: bool = not _max_label.text.is_empty()
	_heart.visible = true
	_max_label.visible = has_max
	## Measured as the widest the health can read at its most's length, not as it reads now: the
	## numbers keep one shape all fight (UI audit, December 9, 2026, P-k: "477 / 480" stood on one
	## line and "480 / 480" on two, the slab changing shape as the health moved).
	var measure: String = _widest(short(_most)) if _hp <= _most else _hp_label.text
	if not DeepUi.phone:
		var reach_desk: float = room + number_reach
		var beside: float = _heart.custom_minimum_size.x + 6.0
		var most_w: float = (_max_label.get_combined_minimum_size().x + 6.0) if has_max else 0.0
		var px: int = _number_px
		var stack: bool = font.get_string_size(measure, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x + beside + most_w + 4.0 > reach_desk
		if stack:
			px = _number_px - 6
			while px > 20 and font.get_string_size(measure, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x + beside + 4.0 > reach_desk:
				px -= 2
		if int(_hp_label.get_meta(&"text_asked", -1)) != px:
			DeepUi.set_text_size(_hp_label, px)
		return stack
	var others: float = _heart.custom_minimum_size.x + (_max_label.get_combined_minimum_size().x if has_max else 0.0) + 12.0
	var asked: int = _number_px
	while asked > 14 and font.get_string_size(measure, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x + others > room:
		asked -= 2
	if int(_hp_label.get_meta(&"text_asked", -1)) != asked:
		DeepUi.set_text_size(_hp_label, asked)
	## Still too wide at the floor: the heart steps out, then the "/ max"; the slab's plate (a
	## hover, or a hold on the phone) still says both. (The slab's leaning rule gives the top line
	## only a few points past the room: 12 let "480 / 480" run its last 0 under it, P-aj.)
	var reach: float = room + (DeepUi.pt(4) if DeepUi.phone else 6.0)
	var wide: float = font.get_string_size(measure, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x
	if wide + others > reach:
		_heart.visible = false
		others -= _heart.custom_minimum_size.x
	if wide + others > reach and has_max:
		_max_label.visible = false
	return false

func _draw() -> void:
	## The window's hard shadow, in the slab's own shade.
	var depth: float = DeepUi.pt(2.5) if DeepUi.phone else 5.0
	draw_colored_polygon(DockLook.cut_rect(Rect2(Vector2(depth, depth), Vector2(_face, _face)), _face * CUT), field_shadow)

static func _widest(said: String) -> String:
	## A number's text with every digit its widest, for measuring the room it may come to need.
	var out: String = ""
	for c in said:
		out += "8" if c >= "0" and c <= "9" else c
	return out

static func short(value: int) -> String:
	## A number for a pill or the slab: as it is below a hundred thousand, "124k" past that.
	if absi(value) < 100000 or absi(value) >= 1000000:
		return DeepUi.number(value)
	return "%dk" % int(float(value) / 1000.0)

func set_vitals(hp: int, most: int, block: int = 0, poison_takes: int = 0, burn_takes: int = 0, regen: int = 0, burn_stacks: int = -1) -> void:
	## Everything the bar shows, in whole health: what stands, its most, the block, what the next
	## Poison and Burn ticks take, and what Regeneration gives back. Burn's pill says its stacks
	## (`burn_stacks`; what gets past the block when none are given), the bar what gets past.
	var gained: bool = block > _block
	var was_poison: int = _poison_hp
	var was_burn: int = _burn_stacks
	_hp = maxi(0, hp)
	_most = maxi(1, most)
	_block = maxi(0, block)
	_poison_hp = maxi(0, poison_takes)
	_burn_hp = maxi(0, burn_takes)
	_burn_stacks = maxi(0, burn_stacks) if burn_stacks >= 0 else _burn_hp
	_regen = maxi(0, regen)
	ratio = clampf(float(_hp) / float(_most), 0.0, 1.0)
	overlay = clampf(float(_block) / float(_most), 0.0, 3.0)
	poison = clampf(float(_poison_hp) / float(_most), 0.0, 1.0)
	text = "%s / %s" % [DeepUi.number(_hp), DeepUi.number(_most)]
	_hp_label.text = short(_hp)
	_max_label.text = "/ " + short(_most)
	_max_label.visible = true
	shield_badge.visible = _block > 0
	_shield_label.text = short(_block)
	poison_badge.visible = _poison_hp > 0
	_poison_label.text = short(_poison_hp)
	burn_badge.visible = _burn_stacks > 0
	_burn_label.text = short(_burn_stacks)
	regen_badge.visible = _regen > 0
	_regen_label.text = short(_regen)
	var lively: bool = is_inside_tree() and not DeepUi.headless()
	if gained and lively:
		DeepUi.spring(shield_badge, 0.25, 4.0, 0.45)
	if _poison_hp > was_poison and was_poison > 0 and lively:
		DeepUi.spring(poison_badge, 0.25, 4.0, 0.45)
	if _burn_stacks > was_burn and was_burn > 0 and lively:
		DeepUi.spring(burn_badge, 0.25, 4.0, 0.45)
	bar.set_state(_hp, _most, _block, _poison_hp, _burn_hp, _regen)
	_set_low(_hp > 0 and _hp * 4 <= _most)
	bar.preview = int(round(preview * float(_most)))
	_place()

func _set_low(on: bool) -> void:
	## A quarter health or less (review J1): the number and the heart coral, the heart beating,
	## a coral frame round the bar. The slab's own ground darkens with it (`DelverBlock.wear`).
	low = on
	bar.alarm = on
	_hp_label.add_theme_color_override("font_color", LOW_TONE if on else DockLook.PAPER)
	_heart.modulate = DockLook.DANGER if on else DockLook.HP_FILL
	var beating: bool = on and is_inside_tree() and not DeepUi.headless() and not ScreenFx.calm
	if beating and (_beat == null or not _beat.is_valid()):
		_heart.pivot_offset = _heart.custom_minimum_size * 0.5
		_beat = _heart.create_tween().set_loops()
		## Lub-dub, then a rest: a beat a little over once a second.
		_beat.tween_property(_heart, "scale", Vector2.ONE * 1.32, 0.09).set_trans(Tween.TRANS_SINE)
		_beat.tween_property(_heart, "scale", Vector2.ONE, 0.11)
		_beat.tween_property(_heart, "scale", Vector2.ONE * 1.18, 0.08).set_trans(Tween.TRANS_SINE)
		_beat.tween_property(_heart, "scale", Vector2.ONE, 0.14)
		_beat.tween_interval(0.63)
	elif not beating and _beat != null:
		_beat.kill()
		_beat = null
		_heart.scale = Vector2.ONE

func take_hit(loss: int, after: int, share: float) -> void:
	## A blow lands on the slab (review J2): the health number punches up and settles, and what it
	## took stands on the slab over the stretch of bar it took, paper edged in red, and rises
	## away. `after` is the health left; `share` how much of the bar it was.
	if loss <= 0 or DeepUi.headless() or not is_inside_tree():
		return
	_hp_label.pivot_offset = _hp_label.size * 0.5
	var punch: float = 1.1 + 0.25 * clampf(share * 3.0, 0.0, 1.0)
	_hp_label.scale = Vector2.ONE * punch
	_hp_label.create_tween().tween_property(_hp_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var took := Label.new()
	took.text = "−%s" % short(loss)
	took.add_theme_font_override("font", DeepUi.display_font())
	DeepUi.set_text_size(took, (14 if DeepUi.phone else 30) + int(round(10.0 * clampf(share * 3.0, 0.0, 1.0))))
	took.add_theme_color_override("font_color", Color("fff1ee"))
	took.add_theme_color_override("font_outline_color", Color("b3261e"))
	took.add_theme_constant_override("outline_size", int(DeepUi.pt(4)) if DeepUi.phone else 10)
	took.mouse_filter = Control.MOUSE_FILTER_IGNORE
	took.z_index = 3
	took.rotation = -0.08
	add_child(took)
	took.reset_size()
	var whole: float = float(maxi(bar.total(), after + loss))
	var track: Rect2 = bar.track()
	var mid: float = clampf((float(after) + float(loss) * 0.5) / whole, 0.0, 1.0)
	var x: float = bar.position.x + track.position.x + (track.size.x - track.size.y * bar.slant) * mid
	x = clampf(x - took.size.x * 0.5, 0.0, maxf(0.0, size.x - took.size.x))
	took.position = Vector2(x, bar.position.y - took.size.y * 0.8)
	took.pivot_offset = took.size * 0.5
	took.scale = Vector2.ONE * 1.4
	var rise := took.create_tween()
	rise.tween_property(took, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_interval(0.45)
	rise.set_parallel(true)
	rise.tween_property(took, "position:y", took.position.y - (DeepUi.pt(10) if DeepUi.phone else 26.0), 0.5).set_ease(Tween.EASE_IN)
	rise.tween_property(took, "modulate:a", 0.0, 0.5).set_ease(Tween.EASE_IN)
	rise.chain().tween_callback(took.queue_free)

func set_poison(share: float, _words: String = "") -> void:
	## (The ring's call.) What the next poison tick takes, as a share of full health.
	set_vitals(_hp, _most, _block, int(round(share * float(_most))), _burn_hp, _regen, _burn_stacks)

func set_values(new_ratio: float, new_text: String = "", new_overlay: float = 0.0, _block_words: String = "") -> void:
	## (The ring's call.) Health and block as shares of full health; "52 / 80" gives the numbers.
	var parts: PackedStringArray = new_text.split("/")
	var most: int = maxi(1, int(parts[1].strip_edges())) if parts.size() > 1 and parts[1].strip_edges().is_valid_int() else maxi(1, _most)
	var hp: int = int(parts[0].strip_edges()) if parts.size() > 0 and parts[0].strip_edges().is_valid_int() else int(round(new_ratio * float(most)))
	set_vitals(hp, most, int(round(new_overlay * float(most))), _poison_hp, _burn_hp, _regen, _burn_stacks)

func brace_tone() -> Color:
	return DockLook.DANGER
