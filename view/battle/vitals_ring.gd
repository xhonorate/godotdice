extends Control
## The delver's vitals on their slab (the owner's hotbar round 3, December 1, 2026; a ring stood
## here once, and the name stays for the callers): their face in a cut-corner window, the health
## numbers large beside it, and along the slab's foot one health bar with everything on it
## (`vitals_bar.gd`): health, block as a pale blue stretch after it, what Poison and Burn will
## take hatched at its end, a line every 10 (fewer as the numbers grow). Block, Poison and Burn
## each say their number in a pill above the bar's right end, never on the bar itself (the
## owner). The bar leans as the slab's edge does (`set_slant`).
## It answers the calls the ring did (`set_values`, `set_poison`, `preview`); `set_vitals` gives
## it the whole numbers the bar's lines are drawn from.

const Roster = preload("res://view/home/roster.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")
const DockLook = preload("res://view/battle/dock_look.gd")
const VitalsBar = preload("res://view/battle/vitals_bar.gd")

## Poison's violet (kept for the callers that read it here).
const POISON_TONE := DockLook.POISON
## How far the window's corners are cut, a share of its edge.
const CUT: float = 0.11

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
## The pills over the bar: the block, what the next poison tick takes, what the next burn takes.
var shield_badge: PanelContainer
var poison_badge: PanelContainer
var burn_badge: PanelContainer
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
var _window: Control
var _badges: HBoxContainer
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
var _regen: int = 0
## How far past their own box the desk's numbers may run (the slab is wider at its head than at
## its foot, where the bar ends).
var number_reach: float = 16.0

func on_ground(tone: Color) -> void:
	## The slab's color: the small words on it in ink, or in paper on a dark ground.
	var ink: Color = DeepUi.on_field(tone)
	_max_label.add_theme_color_override("font_color", ink)

func set_slant(share: float) -> void:
	## How far the slab's edge leans for each pixel of height: the bar leans the same.
	bar.slant = share

func _init(edge: float = 92.0, character: String = "") -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_face = edge
	_gap = DeepUi.pt(4) if DeepUi.phone else 12.0
	_bar_w = DeepUi.pt(50) if DeepUi.phone else 136.0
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
	burn_badge = _badge(_badges, "flame", DockLook.EMBER)
	_burn_label = burn_badge.get_node("Row/Said")
	poison_badge = _badge(_badges, "drop", DockLook.POISON)
	_poison_label = poison_badge.get_node("Row/Said")
	shield_badge = _badge(_badges, "shield", DockLook.BLOCK_HI)
	_shield_label = shield_badge.get_node("Row/Said")
	resized.connect(_place)
	numbers.resized.connect(_place)
	_badges.resized.connect(_place)

func _stand() -> float:
	## How tall the vitals stand at the least: the phone's bar goes under the face.
	return _face + DeepUi.pt(3) + _bar_h if DeepUi.phone else _face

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
	numbers.position = Vector2(left, -(DeepUi.pt(1) if DeepUi.phone else 2.0))
	if not DeepUi.phone:
		var most: Vector2 = _max_label.get_combined_minimum_size()
		_max_label.size = most
		if stacked:
			## Long numbers: the most under the health, in from the heart.
			_max_label.position = Vector2(left + _heart.custom_minimum_size.x + 6.0, numbers.position.y + numbers.size.y - 9.0).round()
		else:
			_max_label.position = Vector2(numbers.position.x + numbers.size.x + 6.0, numbers.position.y + numbers.size.y - most.y - 7.0).round()
	_badges.reset_size()
	var tall: float = maxf(size.y, _stand())
	bar.position = Vector2(0, tall - _bar_h)
	bar.size = Vector2(maxf(40.0, size.x), _bar_h)
	## The pills: right ends level with the bar's own right end. On the desk they stand in the
	## room between the face and the bar; on the phone beside the face, under the numbers.
	var pills_y: float = bar.position.y - _badges.size.y - (DeepUi.pt(2) if DeepUi.phone else 5.0)
	_badges.position = Vector2(bar.position.x + bar.size.x - _badges.size.x, pills_y).round()
	if not is_equal_approx(custom_minimum_size.y, _stand()):
		custom_minimum_size.y = _stand()
	queue_redraw()

func _fit_numbers(room: float) -> bool:
	## The health steps down a size at a time until the numbers fit beside the face. On the desk
	## long numbers stand the most under the health instead (true), and only then step down.
	var font: Font = _hp_label.get_theme_font(&"font")
	var has_max: bool = not _max_label.text.is_empty()
	_heart.visible = true
	_max_label.visible = has_max
	if not DeepUi.phone:
		var reach_desk: float = room + number_reach
		var beside: float = _heart.custom_minimum_size.x + 6.0
		var most_w: float = (_max_label.get_combined_minimum_size().x + 6.0) if has_max else 0.0
		var px: int = _number_px
		var stack: bool = font.get_string_size(_hp_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x + beside + most_w + 4.0 > reach_desk
		if stack:
			px = _number_px - 6
			while px > 20 and font.get_string_size(_hp_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x + beside + 4.0 > reach_desk:
				px -= 2
		if int(_hp_label.get_meta(&"text_asked", -1)) != px:
			DeepUi.set_text_size(_hp_label, px)
		return stack
	var others: float = _heart.custom_minimum_size.x + (_max_label.get_combined_minimum_size().x if has_max else 0.0) + 12.0
	var asked: int = _number_px
	while asked > 16 and font.get_string_size(_hp_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x + others > room:
		asked -= 2
	if int(_hp_label.get_meta(&"text_asked", -1)) != asked:
		DeepUi.set_text_size(_hp_label, asked)
	## Still too wide at the floor: the heart steps out, then the "/ max"; the slab's plate (a
	## hover, or a hold on the phone) still says both.
	var reach: float = room + (DeepUi.pt(12) if DeepUi.phone else 6.0)
	var wide: float = font.get_string_size(_hp_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x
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

static func short(value: int) -> String:
	## A number for a pill or the slab: as it is below a hundred thousand, "124k" past that.
	if absi(value) < 100000 or absi(value) >= 1000000:
		return DeepUi.number(value)
	return "%dk" % int(float(value) / 1000.0)

func set_vitals(hp: int, most: int, block: int = 0, poison_takes: int = 0, burn_takes: int = 0, regen: int = 0) -> void:
	## Everything the bar shows, in whole health: what stands, its most, the block, what the next
	## Poison and Burn ticks take, and what Regeneration gives back.
	var gained: bool = block > _block
	var was_poison: int = _poison_hp
	var was_burn: int = _burn_hp
	_hp = maxi(0, hp)
	_most = maxi(1, most)
	_block = maxi(0, block)
	_poison_hp = maxi(0, poison_takes)
	_burn_hp = maxi(0, burn_takes)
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
	burn_badge.visible = _burn_hp > 0
	_burn_label.text = short(_burn_hp)
	var lively: bool = is_inside_tree() and not DeepUi.headless()
	if gained and lively:
		DeepUi.spring(shield_badge, 0.25, 4.0, 0.45)
	if _poison_hp > was_poison and was_poison > 0 and lively:
		DeepUi.spring(poison_badge, 0.25, 4.0, 0.45)
	if _burn_hp > was_burn and was_burn > 0 and lively:
		DeepUi.spring(burn_badge, 0.25, 4.0, 0.45)
	## The heart goes dark when health is low, as the bar goes coral.
	_heart.modulate = DockLook.INK if ratio <= 0.25 else DockLook.HP_FILL
	bar.set_state(_hp, _most, _block, _poison_hp, _burn_hp, _regen)
	bar.preview = int(round(preview * float(_most)))
	_place()

func set_poison(share: float, _words: String = "") -> void:
	## (The ring's call.) What the next poison tick takes, as a share of full health.
	set_vitals(_hp, _most, _block, int(round(share * float(_most))), _burn_hp, _regen)

func set_values(new_ratio: float, new_text: String = "", new_overlay: float = 0.0, _block_words: String = "") -> void:
	## (The ring's call.) Health and block as shares of full health; "52 / 80" gives the numbers.
	var parts: PackedStringArray = new_text.split("/")
	var most: int = maxi(1, int(parts[1].strip_edges())) if parts.size() > 1 and parts[1].strip_edges().is_valid_int() else maxi(1, _most)
	var hp: int = int(parts[0].strip_edges()) if parts.size() > 0 and parts[0].strip_edges().is_valid_int() else int(round(new_ratio * float(most)))
	set_vitals(hp, most, int(round(new_overlay * float(most))), _poison_hp, _burn_hp, _regen)

func brace_tone() -> Color:
	return DockLook.DANGER
