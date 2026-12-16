extends Control
## A creature's inset tag over its head (the plates rethink, artifact NMAGkwooypHHUKxsB4tR71,
## the owner's final room of round eleven; over the head rather than at the feet since October
## 30): its action dice stand in at the left, real solids with their engraved marks, and beside
## them its name, its health with its block hatched over the end, and one row of grey pills,
## each a move's coloured mark and its number. A Warden's pills also say their names while the
## row stays narrow enough; nothing wraps or clips. What is on it hangs under the tag, each
## chip's turns over it (the party's are under theirs), in room kept for a row of them
## (`CHIP_ROOM`) so a status landing never moves the tag; what it pinned on itself for a turn
## (a Lantern, a Static, a Gravity) is a chip there while it lasts.
##
## Several dice stand nearly as big as one, overlapped in a fan (the owner, October 28): the
## front one at the right by the name, each behind it a step to the left and a little higher.
## When it throws, a die from behind swaps round to the front over the others first; the die
## grows 1.7 times about its right edge and middle, tumbles and lands, and what it landed on is
## a pill over the die, never over the creature's head. Left-click targets it, right-click
## opens its die; hovering it hands the ledger panel to it.

const DiceView = preload("res://view/dice/dice_view.gd")
const EffectChips = preload("res://view/battle/effect_chips.gd")
const Look = preload("res://view/battle/creature_look.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")
const CameraRig = preload("res://view/battle/camera_rig.gd")
const DockLook = preload("res://view/battle/dock_look.gd")
const DeadlyMarks = preload("res://view/battle/deadly_marks.gd")

signal pressed
signal inspect
signal hovered(on: bool)
## A blow took this share of its health in one go (IMPACT_SHARE or more): the screen kicks
## the frame with it.
signal struck(share: float)

## How much a die grows as it is thrown.
const GROW: float = 1.7
## Impact frames (the owner, November 5): a blow of this share of its health holds the clock
## an instant and blinks the tag white; HEAVY_SHARE or more holds longer, kicks the frame and
## punches the tag out and back.
const IMPACT_SHARE: float = 0.25
const HEAVY_SHARE: float = 0.5
## How big the solid is drawn against its place on the tag: the camera frames a die with room
## round it, so the picture is drawn larger than the place for the die to fill it.
const FRAME: float = 1.45
## How much of its place the die itself fills, at rest.
const DIE_FILL: float = 0.96
## How long a die thrown from behind the stack takes to swap round to the front.
const SWAP: float = 0.22
## The room the dice stand in at the tag's left, at the least.
const INSET: float = 64.0
const MIN_WIDTH: float = 180.0
## A Warden's tag is at least this wide, and its pills say their names while its row stays
## inside NAMED_MOST.
const WARDEN_WIDTH: float = 330.0
const NAMED_MOST: float = 640.0
## The Poster look (the owner's approved hotbar J1 board, November 27, 2026; build/poster_impl,
## targets fight_J1_*): an ink plate with leaning ends and a hard coral shadow; its rolled die
## standing over its left end (the owner: "show the dice on the enemies' panels"); its name in
## the display face as written, its health as a number beside it and a coral bar under them;
## then a chip a move its dice carry (a slate chip: the move's mark in its kind's ink, its name
## and number while the row stays narrow, else the number alone). The one you aim at wears a
## coral "Your target" head; every tag points down at its creature. Under the pointer or the
## keyboard's focus the plate takes a paper ring; the one acting casts a breathing shadow of
## the colour of a blow, the rest step back.
const FILL := DeepUi.INK
const HOVER_FILL := Color("1b2440")
const LINE := Color("2f3752")
const HOVER_LINE := Color("c5cde3")
## How far its ends lean, and its hard shadow's depth (desk pixels; half as many points on the phone).
const LEAN_PX: float = 8.0
const SHADOW_PX: float = 5.0
## The name's size in the display face (a crowd of three or more steps it down), the health
## number's, a move chip's words, the head's words; what a Warden's name stands on.
const NAME_SIZE: int = 26
const NAME_CROWD: int = 21
const NAME_PHONE: int = 13
const HP_SIZE: int = 15
const CHIP_SIZE: int = 16
const FLAG_SIZE: int = 13
const NAME_SHADE := Color("c8473a")
## The coral head the target wears, and the pointer down to the creature.
const FLAG_PX: float = 24.0
const POINTER := Vector2(22.0, 14.0)
## The panel's margins inside the plate, top and bottom, and the gap between its rows.
const PAD_Y: int = 10
const PAD_FOOT: int = 12
const ROW_GAP: int = 7
## The gap between the dice and the name.
const BLOCK_GAP: float = 2.0
const BLOCK_SHORT: float = 2.0
## A move's chip on the tag; a match's (violet along its top).
const PILL_FILL := DeepUi.SLATE_HI
const MATCH_FILL := Color("2c2350")
## How wide a row of chips may run with the moves' names in it (a Warden's, a crowd's).
const NAMED_ROW: float = 250.0
const NAMED_CROWD: float = 0.0

var fading: bool = false
## Where it stands, eased after its creature's feet; the screen places it.
var rest: Vector2 = Vector2.ZERO
var panel: PanelContainer
var _box: VBoxContainer
## The coral head the target wears ("Your target"), its words; the health as a number beside the
## name; the party's marks for who else aims at it.
var _flag: HBoxContainer
var _flag_label: Label
var _hp: Label
var _hp_box: MarginContainer
var _aim: HBoxContainer
var _aimers_key: String = ""
var _aim_words: String = ""
## Three or more creatures stand in the room: the name steps down and the chips say numbers only.
var _crowd: bool = false
## Where its creature stands across the tag (the pointer's x), and whether the tag is worn over
## its head (the pointer down) or at its feet (up). The screen sets both as it places the tag.
var aim_x: float = -1.0:
	set(value):
		if absf(value - aim_x) < 0.5:
			return
		aim_x = value
		if _plate != null:
			_plate.pointer_x = value
			_plate.queue_redraw()
var over_head: bool = true:
	set(value):
		if value == over_head:
			return
		over_head = value
		if _plate != null:
			_plate.pointer_up = not value
			_plate.queue_redraw()
var _name: Label
## Beside the name, for a boss that gets back up: the name of the bar it is on, and a pip a bar.
var _phase: Label
var _pips: Pips
var _bar: HealthBar
var _pills: HBoxContainer
var _dice: Control
## One a die, in the order of its dice: {holder, view, id, shape, edge, token, place}, its
## place in the stack 0 at the front.
var _holders: Array = []
## Where each place in the stack stands, front first (`dice_spots`).
var _spots: Array = []
var _swap: Tween = null
var _block: PanelContainer
var _block_label: Label
var _chips: EffectChips.Row
var _result: PanelContainer
var _result_row: HBoxContainer
var _result_label: Label
var _result_mark: TextureRect
var _pill_of: Dictionary = {}
var _dice_key: String = ""
var _pills_key: String = ""
var _style_key: String = ""
var _targeted: bool = false
var _acting: bool = false
var _dimmed: bool = false
var _hover: bool = false
var _warden: bool = false
var _inset: float = INSET
var _rolling: int = -1
var _breath: Tween = null
var _landing: Tween = null
var _foe: Dictionary = {}
var _party: int = 1
## The white blink over the panel as a heavy blow lands, and its fade.
var _flash: Plate = null
var _flash_tween: Tween = null
## The plate drawn under the panel: its ink, the move's block, the bars along its top.
var _plate: Plate
## The kind of move the front die shows (its block's colour).
var _front_kind: String = "attack"
## How tall the panel was last laid out (its lean is a share of it).
var _tall: float = 0.0
## The phone's tags (the phone pass, December 3, 2026; build/mobile_pass F1-F3): a Warden's or a
## boss's is a boss bar under the fight's title row, the whole width between the safe edges, worn
## by no creature (`boss_bar`, its width `boss_width`, placed by the screen); the target's shrinks
## to its bar with a lit edge while the ledger reads it (`_bar_only`). No move chips on the phone:
## the ledger lists the moves.
var boss_bar: bool = false
var boss_width: float = 0.0
var _bar_only: bool = false
var _head: HBoxContainer
## What `update` was last told, whole (December 5, 2026): a fight sends its state again with every
## step it plays, and every tag used to be read off the rules again for each one, changed or not
## (its moves, its numbers, its traits, its dice: a millisecond and more a tag). A tag told
## exactly what it already shows does nothing. `_told_foe` is a copy of the creature as it stood
## (the fight's own dictionary is changed in place, so the copy is what is compared), `_told` the
## rest of what `update` reads. `_stale` is set by whatever else touches something `update` sets
## (a throw, a landing, a die swapped round, the boss bar's room), so the next `update` goes
## through in full.
var _told_foe: Dictionary = {}
var _told: Array = []
var _stale: bool = true
## The Block its chip last showed, and how much the last drop of it took (`flash_chip`).
var _block_was: int = 0
var block_dropped: int = 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_plate = Plate.new()
	add_child(_plate)
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(panel)
	_box = DeepUi.vbox(panel, int(DeepUi.pt(1.5)) if DeepUi.phone else int(_bar_px(ROW_GAP)))
	_box.mouse_filter = Control.MOUSE_FILTER_PASS
	## The target's head: its words start past the die, as the name does (the plate draws the
	## coral band under them, the whole width of the tag).
	_flag = DeepUi.hbox(_box, int(_bar_px(6)))
	_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flag.custom_minimum_size.y = _bar_px(FLAG_PX)
	_flag.visible = false
	var flag_mark := DeepUi.icon(_flag, "target", DeepUi.glyph_px(11) if DeepUi.phone else 14.0, DeepUi.INK)
	flag_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The mark is the head's, not a gem's pictograph: it keeps no "Distinct living enemies" tip
	## (it never showed through the ignored pointer, and said the wrong thing).
	flag_mark.tooltip_text = ""
	flag_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_flag_label = DeepUi.small_label(_flag, "Your target", DeepUi.INK, Color(0, 0, 0, 0), 11 if DeepUi.phone else FLAG_SIZE)
	_flag_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := DeepUi.hbox(_box, int(_bar_px(10)))
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	_head = head
	## The panel is made as wide as the name needs (`_relayout`): it is never cut short. The name
	## is the display face as written, leaning.
	_name = DeepUi.label(head, "", _name_size(), DeepUi.PAPER)
	_name.add_theme_font_override("font", DeepUi.display_font())
	_name.size_flags_vertical = Control.SIZE_SHRINK_END
	if not DeepUi.headless():
		_name.material = DeepUi.lean_material()
	_phase = DeepUi.label(head, "", 11, Color("ffb066"))
	_phase.add_theme_font_override("font", DeepUi.bold_font())
	_phase.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_phase.visible = false
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	_pips = Pips.new()
	_pips.visible = false
	head.add_child(_pips)
	Tips.attach(_pips, func() -> Control:
		var said: Dictionary = EffectChips.bars_entry(_foe)
		return Plates.words(str(said.get("title", "Phases")), str(said.get("text", "")), "", Color("ff8f7a")), {"tone": Color("ff8f7a")})
	## Who else in the party aims at it: a mark of their seat's colour each.
	_aim = DeepUi.hbox(head, int(_bar_px(3)))
	_aim.mouse_filter = Control.MOUSE_FILTER_PASS
	_aim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_aim.visible = false
	Tips.attach(_aim, func() -> Control: return Plates.words("Aimed at", _aim_words, "", DeepUi.PAPER), {"tone": DeepUi.PAPER})
	## The health number stands on the name's baseline (its margin lifts it by the difference of
	## the two faces' descents, `_relayout`).
	_hp_box = MarginContainer.new()
	_hp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_box.size_flags_vertical = Control.SIZE_SHRINK_END
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		_hp_box.add_theme_constant_override(side, 0)
	head.add_child(_hp_box)
	_hp = DeepUi.label(_hp_box, "", 11 if DeepUi.phone else HP_SIZE, DeepUi.PAPER)
	_hp.add_theme_font_override("font", DeepUi.bold_font())
	_bar = HealthBar.new()
	_bar.custom_minimum_size.y = DeepUi.pt(4.0) if DeepUi.phone else _bar_px(10.0)
	_box.add_child(_bar)
	_pills = DeepUi.hbox(_box, int(_bar_px(6)))
	_pills.mouse_filter = Control.MOUSE_FILTER_PASS
	## The phone's tag has no move chips (F2): the ledger lists the moves.
	_pills.visible = not DeepUi.phone
	## The statuses hang under the tag from its left edge, their turns over them.
	_chips = EffectChips.Row.new(DeepUi.pt(10) if DeepUi.phone else 13.0, true)
	_chips.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_chips)
	## The dice over the panel's left end, and the block chip over its top right corner.
	_dice = Control.new()
	_dice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dice)
	_block = PanelContainer.new()
	_block.mouse_filter = Control.MOUSE_FILTER_PASS
	_block.add_theme_stylebox_override("panel", block_style())
	add_child(_block)
	var block_row := DeepUi.hbox(_block, int(_bar_px(4)))
	block_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shield := DeepUi.icon(block_row, "shield", DeepUi.glyph_px(11) if DeepUi.phone else 15.0, DeepUi.INK)
	shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_block_label = DeepUi.label(block_row, "", 11 if DeepUi.phone else 15, DeepUi.INK)
	_block_label.add_theme_font_override("font", DeepUi.bold_font())
	_block.visible = false
	Tips.attach(_block, func() -> Control: return Plates.words("Block", "Soaks %s damage before its health." % _block_label.text, "", DeepUi.BLOCK), {"tone": DeepUi.BLOCK})
	if DeepUi.phone:
		## The phone's block is a pill on the name's line, after the health (F2), not a chip over
		## the corner standing the tag taller.
		remove_child(_block)
		_block.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(_block)
	## What it landed on, over the die.
	_result = PanelContainer.new()
	_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result.visible = false
	_result.z_index = 2
	add_child(_result)
	_result_row = DeepUi.hbox(_result, int(_bar_px(6)))
	_result_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_mark = Look.mark(_result_row, "f_sword", DeepUi.glyph_px(12) if DeepUi.phone else 18.0, DeepUi.INK)
	_result_label = DeepUi.label(_result_row, "", 12 if DeepUi.phone else CHIP_SIZE, DeepUi.INK)
	_result_label.add_theme_font_override("font", DeepUi.bold_font())
	_style()
	gui_input.connect(_on_input)
	## A finger held on the tag opens the creature's close look, as a right-click does.
	Tips.hold(self, func() -> void: inspect.emit())
	mouse_entered.connect(func() -> void: hovered.emit(true))
	mouse_exited.connect(func() -> void: hovered.emit(false))
	## The keyboard and a pad reach it as they reach a button: focused, the ledger reads it and
	## the paper ring goes round it; Enter or the pad's accept makes it the target.
	focus_mode = Control.FOCUS_ALL
	focus_entered.connect(func() -> void:
		_style()
		hovered.emit(true))
	focus_exited.connect(func() -> void:
		_style()
		hovered.emit(false))
	panel.minimum_size_changed.connect(_relayout)

## A finger down on the phone's tag, not yet lifted (`_on_input`).
var _finger_down: bool = false

func _on_input(event: InputEvent) -> void:
	## A click (or Enter, or a pad's accept, while it has the focus) makes it the target; a
	## right-click opens its die.
	if event.is_action_pressed("ui_accept") and has_focus():
		pressed.emit()
		accept_event()
		return
	if not event is InputEventMouseButton:
		return
	if DeepUi.phone and event.button_index == MOUSE_BUTTON_LEFT:
		## The phone's finger targets on the lift of a tap, and a hold only opens the die (its
		## Tips.hold) (December 5, 2026). Targeting on the press shrank the new target to its bar
		## while the finger was still down: the head it had landed on went hidden, Godot dropped
		## the press with it, the lift never came, and the press ran on into a hold that opened the
		## die window, which then took the next tap to close (phone_run 1 and 3c).
		if event.pressed:
			_finger_down = true
		elif _finger_down:
			_finger_down = false
			var reach: Rect2 = Rect2(Vector2.ZERO, size).grow(DeepUi.pt(DeepUi.FINGER_LEAST) * 0.5)
			if not Tips.held(self) and reach.has_point(event.position):
				pressed.emit()
		accept_event()
		return
	if not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		inspect.emit()
		accept_event()

# --- the look ------------------------------------------------------------------------------------

func _style() -> void:
	## The plate: ink with a coral hard shadow; the target's coral head; under the pointer a
	## lighter ink and a pale ring; the keyboard's focus the paper ring; while it acts a breathing
	## shadow of the colour of a blow.
	var focused: bool = has_focus() if is_inside_tree() else false
	var key: String = "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [_targeted, _acting, _hover, _inset, _lean_px(), focused, _flag_h(), _bar_only, boss_bar]
	if key == _style_key:
		return
	_style_key = key
	_plate.fill = HOVER_FILL if _hover or focused else FILL
	_plate.flag_h = _flag_h()
	_plate.ring = DeepUi.PAPER if focused else (Color(HOVER_LINE, 0.7) if _hover else Color(0, 0, 0, 0))
	_plate.ring_px = _bar_px(3.0 if focused else 2.0)
	_plate.pointer_on = not boss_bar
	if DeepUi.phone and _targeted and not boss_bar:
		## The phone's target wears no coral head: a lit coral edge marks it (F2, F3).
		_plate.ring = DeepUi.CORAL_HI
		_plate.ring_px = DeepUi.pt(1.5)
	## The one acting: a breathing gold shadow, apart from every tag's coral one.
	_plate.glow = Color(DeepUi.GOLD_HI, 0.55) if _acting else Color(0, 0, 0, 0)
	_plate.queue_redraw()
	var style := StyleBoxEmpty.new()
	style.content_margin_left = _content_left()
	style.content_margin_right = _content_right()
	## The target's head stands at the plate's very top; the rest keep a margin over the name.
	style.content_margin_top = 0.0 if _flag.visible else _pad_y()
	style.content_margin_bottom = _pad_foot()
	if _breath != null and _breath.is_valid():
		_breath.kill()
	_breath = null
	if _acting and not DeepUi.headless() and not ScreenFx.calm and is_inside_tree():
		_breath = create_tween().set_loops()
		_breath.tween_property(_plate, "glow:a", 0.25, 0.6).set_trans(Tween.TRANS_SINE)
		_breath.tween_property(_plate, "glow:a", 0.85, 0.6).set_trans(Tween.TRANS_SINE)
	panel.add_theme_stylebox_override("panel", style)

func _pad_y() -> float:
	## The phone's slim tag (F2): a hair over the name; its bar alone a hair over the bar.
	if DeepUi.phone:
		return DeepUi.pt(2.0 if _bar_only else 3.0)
	return _bar_px(PAD_Y)

func _pad_foot() -> float:
	if DeepUi.phone:
		return DeepUi.pt(2.0 if _bar_only else 3.0)
	return _bar_px(PAD_FOOT)

static func _bar_px(desk: float) -> float:
	## A desk size in canvas pixels; on the phone, half as many points.
	return DeepUi.pt(desk * 0.5) if DeepUi.phone else desk

func _flag_h() -> float:
	## How tall the target's head stands, 0 for a tag without one (the row is at least FLAG_PX).
	if _flag == null or not _flag.visible:
		return 0.0
	return _flag.get_combined_minimum_size().y

func _name_size() -> int:
	## The name's size as asked: the phone's own, smaller in a crowd of three or more.
	if DeepUi.phone:
		return NAME_PHONE + (1 if boss_bar else 0)
	return NAME_CROWD if _crowd else NAME_SIZE

func _lean_px() -> float:
	## How far the plate's ends lean.
	return _bar_px(LEAN_PX)

func _content_left() -> float:
	## The names and bars start past the dice standing over the plate's left end.
	return _inset + BLOCK_GAP

func _content_right() -> float:
	## The plate's foot leans in at the right: the chips stay clear of it.
	return _lean_px() + _bar_px(14.0)

static func block_style() -> StyleBox:
	## The block chip over the plate's corner: the kit's chip in the colour of block, a hard
	## shadow under it.
	var box: StyleBox = DeepUi.chip_style(DeepUi.BLOCK, 7.0, 2.0)
	box.set("shadow", DeepUi.INK_DEEP)
	box.set("depth", _bar_px(3.0))
	return box

static func strip_style(fill: Color, pad_x: int = 7, pad_y: int = 2, shadow: int = 0, lean_by: float = DeepUi.LEAN_STRIP) -> StyleBoxFlat:
	## A leaning strip of one colour with no outline (the Facet's chip), a hard shadow under it.
	var box := DeepUi.lean(DeepUi.flat(fill, Color(0, 0, 0, 0), 0, pad_y), lean_by)
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	if shadow > 0:
		DeepUi.drop_shadow(box, shadow)
	return box

func set_spot(acting: bool, dimmed: bool) -> void:
	## Whether this creature is the one acting, or another one is.
	if fading:
		return
	if dimmed != _dimmed:
		_dimmed = dimmed
		var alpha: float = 0.6 if dimmed else 1.0
		if DeepUi.headless() or not is_inside_tree():
			modulate.a = alpha
		else:
			create_tween().tween_property(self, "modulate:a", alpha, 0.2).set_trans(Tween.TRANS_SINE)
	if acting == _acting:
		return
	_acting = acting
	_style()

func set_looked(on: bool) -> void:
	## The creature under the pointer (on its tag or in the room): a pale edge.
	if on != _hover:
		_hover = on
		_style()

func is_acting() -> bool:
	return _acting

func is_targeted() -> bool:
	return _targeted

# --- what it shows -------------------------------------------------------------------------------

func update(foe: Dictionary, battle: Dictionary, targeted: bool, preview: int, aimers: Array = []) -> void:
	## `aimers`: the rest of the party who aim at it, [{name, color}], as the screen reads them.
	var standing: int = battle.get("enemies", []).filter(func(e: Variant) -> bool: return e is Dictionary and int(e.get("hp", 0)) > 0).size()
	## Told nothing new, it shows nothing new (`_told`): everything below reads only the creature,
	## these, and what the tag itself holds. The window's scale is among them because the dice are
	## fitted again to the screen's pixels as the tag is laid out.
	var told: Array = [targeted, preview, maxi(1, battle.get("players", []).size()), standing, aimers, canvas_scale()]
	if not _stale and told == _told and foe == _told_foe:
		_foe = foe
		return
	_stale = false
	_told = told
	_foe = foe
	_party = maxi(1, battle.get("players", []).size())
	_warden = bool(foe.get("warden", false))
	## The phone's Warden or boss: a boss bar under the title row (F1).
	var boss: bool = DeepUi.phone and _warden
	if boss != boss_bar:
		boss_bar = boss
		_bar.custom_minimum_size.y = DeepUi.pt(6.0 if boss else 4.0)
		DeepUi.set_text_size(_name, _name_size())
		_style()
	## Three or more creatures standing: a smaller name, and the chips say their numbers alone.
	var crowd: bool = standing >= 3 and not _warden
	if crowd != _crowd:
		_crowd = crowd
		DeepUi.set_text_size(_name, _name_size())
		_pills_key = ""
	if targeted != _targeted:
		_targeted = targeted
		## The phone's target wears a lit edge, not the coral head (F2).
		_flag.visible = targeted and not DeepUi.phone
		_style()
		if targeted:
			DeepUi.pulse(self, 1.05, 0.3)
	_name.text = str(foe.get("name", ""))
	## (Its ink only where it differs: an override set again shapes the name and lays the tag again.)
	DockLook.set_ink(_name, &"font_color", Color("ffb0a0") if _warden else DeepUi.PAPER)
	_show_aimers(aimers)
	## A boss that gets back up: a pip a bar once they are shown (hidden until someone has
	## watched it rise), and the name of the bar it is on in the colour of what that gave it.
	var bars: int = int(foe.get("bars", 1))
	var on_bar: int = int(foe.get("bar", 1))
	_pips.visible = bars > 1 and (bool(foe.get("bars_shown", false)) or on_bar > 1)
	_pips.show_bars(bars, on_bar, bool(foe.get("fallen", false)))
	var called: String = str(foe.get("bar_name", ""))
	_phase.text = called.to_upper()
	_phase.visible = not called.is_empty()
	## Its colour is read (eight trait lookups) only while there is a bar's name to wear it.
	if not called.is_empty():
		var named: Array = DeepCreatures.named_traits(foe)
		DockLook.set_ink(_phase, &"font_color", EffectChips.trait_tone(str(named.back())) if not named.is_empty() else Color("ffb066"))
	var max_hp: int = maxi(1, int(foe.get("max_hp", 1)))
	var hp: int = maxi(0, int(foe.get("hp", 0)))
	var block: int = int(foe.get("block", 0))
	var share: float = float(hp) / float(max_hp)
	## What this update takes off it in one go, against the share the bar was last told.
	var lost: float = _bar.ratio - share if _bar.has_shown() else 0.0
	## The number beside the name, the bar under them with no words on it.
	_hp.text = "%s / %s" % [DeepUi.number(hp), DeepUi.number(max_hp)]
	_bar.show_health(share, "", clampf(float(block) / float(max_hp), 0.0, 0.4))
	_bar.preview = clampf(float(maxi(0, preview - block)) / float(max_hp), 0.0, 1.0)
	if lost >= IMPACT_SHARE:
		_impact(lost)
	## Its Block dropping (a blow it soaked, Block broken or gone): the chip flashes as it drops,
	## before it shows the new number or goes (N3, the owner, December 6, 2026).
	if _block_was > 0 and block < _block_was:
		block_dropped = _block_was - block
		flash_chip(_block, self, block <= 0)
	_block_was = block
	_block.visible = block > 0
	_block_label.text = DeepUi.number(block)
	_sync_dice(foe)
	_sync_pills(foe)
	_sync_chips(foe, battle)
	_relayout()
	## Copied last: reading its moves leaves a note of them on the creature (`DeepCreatures._ridden`).
	_told_foe = foe.duplicate(true)

func _show_aimers(aimers: Array) -> void:
	## In a party, a mark of each other player's seat colour for each of them aiming at it, the
	## names on hover (and a hold on touch); your own aim is the coral head.
	var key: String = str(aimers.map(func(a: Dictionary) -> String: return "%s:%s" % [str(a.get("name", "")), (a.get("color", Color.WHITE) as Color).to_html()]))
	if key == _aimers_key:
		return
	_aimers_key = key
	DeepUi.clear(_aim)
	_aim.visible = not aimers.is_empty()
	for aimer in aimers:
		var mark := AimMark.new(aimer.get("color", DeepUi.INFO), _bar_px(17.0))
		_aim.add_child(mark)
	var names: String = ", ".join(aimers.map(func(a: Dictionary) -> String: return str(a.get("name", ""))))
	_aim_words = "%s %s at it." % [names, "aims" if aimers.size() == 1 else "aim"]

func _impact(lost: float) -> void:
	## Impact frames: the clock held an instant (longer for a blow of half its health), a white
	## blink over the tag, and for the heavy blow the tag punched out and back; the screen is
	## told (`struck`) so it can kick the frame. Fewer flashes (ScreenFx.calm) keeps the hold
	## at half and drops the blink.
	struck.emit(lost)
	if DeepUi.headless() or not is_inside_tree():
		return
	var heavy: bool = lost >= HEAVY_SHARE
	var hold: float = 0.2 if heavy else 0.06 + 0.10 * minf(lost, 1.0)
	ScreenFx.hold(hold * (0.5 if ScreenFx.calm else 1.0), 0.05)
	if not ScreenFx.calm:
		_blink(0.8 if heavy else 0.55)
	if heavy:
		DeepUi.pulse(self, 1.05 if ScreenFx.calm else 1.12, 0.3)

func _blink(strength: float) -> void:
	## A white flash of the plate's own shape over it, gone in a tenth of a second.
	if _flash == null or not is_instance_valid(_flash):
		_flash = Plate.new()
		_flash.white = true
		_flash.z_index = 3
		add_child(_flash)
	_flash.lean = _plate.lean
	_flash.position = panel.position
	_flash.size = panel.size
	_flash.queue_redraw()
	_flash.visible = true
	_flash.modulate.a = strength
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	## On real time: the hit-stop holding the clock must not hold the blink with it.
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, 0.12)
	_flash_tween.tween_callback(func() -> void:
		if is_instance_valid(_flash):
			_flash.visible = false)

## How long a Block chip's flash takes as its Block drops, and how far it swells.
const CHIP_FLASH: float = 0.32
const CHIP_SWELL: float = 1.22

static func flash_chip(chip: Control, host: Control, broke: bool) -> void:
	## A Block chip whose Block just dropped flashes white and back with a small swell, so a blow
	## that only went into Block is seen to do something (N3, the owner, December 6, 2026: a whole
	## rail into the Crabman's Block read as nothing happening). One broken to nothing is about to
	## go: a copy of it flashes where it stood, swells and fades, and the chip itself goes at once
	## (so nothing laid beside it waits on the flash). The ledger's chip flashes the same way.
	## On real time: the hit-stop holding the clock must not hold the flash with it.
	if DeepUi.headless() or chip == null or host == null or not chip.is_visible_in_tree() or not host.is_inside_tree():
		return
	## A flash still running on the chip is cut short, the chip as it stands at rest.
	var was: Variant = chip.get_meta("block_flash") if chip.has_meta("block_flash") else null
	if was is Tween and (was as Tween).is_valid():
		(was as Tween).kill()
	chip.modulate = Color.WHITE
	chip.scale = Vector2.ONE
	var lit: Control = chip
	if broke:
		## Top level, where the chip stands on the canvas: a container host (the ledger) would
		## otherwise lay the copy over its whole face.
		lit = chip.duplicate(0) as Control
		lit.name = "BlockBroke"
		for node in [lit] + lit.find_children("*", "Control", true, false):
			(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		lit.top_level = true
		## Drawn over whatever the chip stands on: a top-level copy is ordered on the canvas, so
		## its depth is the chip's own summed up its parents (the phone's ledger stands at 4).
		var depth: int = 0
		var at: Node = chip
		while at is CanvasItem:
			depth += (at as CanvasItem).z_index
			if not (at as CanvasItem).z_as_relative:
				break
			at = at.get_parent()
		lit.z_as_relative = false
		lit.z_index = clampi(depth + 2, RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)
		host.add_child(lit)
		lit.global_position = chip.global_position
		lit.size = chip.size
	lit.pivot_offset = lit.size * 0.5
	lit.modulate = Color(2.4, 2.4, 2.4, 1.0)
	lit.scale = Vector2.ONE * CHIP_SWELL
	var tween: Tween = lit.create_tween().set_ignore_time_scale(true).set_parallel(true)
	tween.tween_property(lit, "scale", Vector2.ONE * (1.5 if broke else 1.0), CHIP_FLASH).set_trans(Tween.TRANS_BACK if not broke else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if broke:
		tween.tween_property(lit, "modulate", Color(1.6, 1.8, 2.4, 0.0), CHIP_FLASH).set_trans(Tween.TRANS_SINE)
		tween.chain().tween_callback(lit.queue_free)
	else:
		tween.tween_property(lit, "modulate", Color.WHITE, CHIP_FLASH).set_trans(Tween.TRANS_SINE)
		chip.set_meta("block_flash", tween)

func _sync_chips(foe: Dictionary, battle: Dictionary) -> void:
	## Its statuses as the party's chips, without its block (the corner chip says it) or what
	## it always is (the ledger says that); and what it pinned on itself until its next action.
	var pinned: Dictionary = foe.get("pinned", {}) if foe.get("pinned", null) is Dictionary else {}
	var shown: Array = []
	for chip in EffectChips.for_enemy(foe, battle):
		var key: String = str(chip.get("key", ""))
		## A named trait (Molten, Jagged, ...) is on the tag as well as the ledger: it is what
		## the Rift rolled it, or what it took as it rose, and the body wears it.
		var named: bool = key.begins_with("trait_") and DeepContent.REMEMBERED_TRAITS.has(key.trim_prefix("trait_"))
		## The phone's boss bar says its traits too (F1): it has no ledger line of its own.
		if key == "block" or (str(chip.get("span", "")) == "trait" and not named and not boss_bar):
			continue
		shown.append(chip)
	for name in pinned:
		shown.append(pinned_chip(foe, str(name)))
	_chips.show_effects(shown)

## What a creature pins on itself for the party's turn, by the move that does it (Lantern,
## Static, Hush, Dampen, Roller, Gravity) and the Paradox Moth's whole-bowl rerolls.
const PINNED: Dictionary = {
	"gift_rerolls": ["reroll", "Lantern", "Its light gives every player an extra reroll on the next turn. It goes out as its next action opens."],
	"reroll_all": ["reroll", "Paradox", "Until its next action, a reroll throws your whole bowl again."],
	"backlash": ["bolt", "Static", "Until its next action, every gem that fires costs its owner 1 health."],
	"resonance_damp": ["cross_out", "Hush", "Until its next action, your gems ring for %d%% less Resonance."],
	"roll_for_you": ["die", "Roller", "It throws your dice for you on the next turn: no rerolls. It lets go as its next action opens."],
	"taunt": ["magnet", "Gravity", "Until its next action, gems aimed at one creature hit it instead. Gems that hit every creature are not bent."]}

static func pinned_chip(foe: Dictionary, name: String) -> Dictionary:
	## A pinned trait as a violet chip with one turn on its bar: it comes off as the creature's
	## next action opens.
	var said: Array = PINNED.get(name, ["spark", name.capitalize(), "Until its next action opens."])
	var title: String = str(said[1])
	var text: String = str(said[2])
	if text.contains("%d"):
		text = text % DeepCreatures.trait_value(foe, name, 50)
	## The move that pinned it names it (a Null Shade's Dampen is a Hush by another name).
	for move in Look.moves(foe):
		for effect in move.get("effects", []):
			if str(effect.get("kind", "")) == "pin_trait" and str(effect.get("trait", "")) == name and name != "reroll_all":
				title = str(move.get("name", title))
	return EffectChips.entry("pinned_" + name, str(said[0]), "", false, title, text, Color("c8a8ff"), 1, "trait")

func _sync_pills(foe: Dictionary) -> void:
	## One grey pill a move on its faces, in the order its dice show them, then a pill for each
	## match its faces make together (its marks side by side, edged violet).
	## Its moves are read off the rules once for the whole row (each `Look.move_of` and
	## `Look.matches` reads them again).
	var moves: Array = Look.moves(foe)
	var faces: Array = Look.distinct(foe)
	var matched: Array = moves.filter(func(m: Dictionary) -> bool: return str(m.get("trigger", {}).get("kind", "")) == "match")
	var entries: Array = []
	for entry in faces:
		var move: Dictionary = DeepCreatures.move_in(moves, str(entry.move))
		entries.append({"name": str(entry.move), "mark": str(entry.mark), "kind": str(entry.kind), "value": Look.number(foe, move), "count": int(entry.count), "move": move})
	var key: String = str(entries.map(func(e: Dictionary) -> String: return "%s:%s:%s:%s" % [e.name, e.mark, e.value, e.count])) + str(matched.map(func(m: Dictionary) -> String: return str(m.get("name", "")) + Look.number(foe, m)))
	key += str(_warden) + str(_crowd)
	if key == _pills_key:
		return
	_pills_key = key
	DeepUi.clear(_pills)
	_pill_of.clear()
	if DeepUi.phone:
		## No move chips on the phone's tag (F2): the ledger lists the moves.
		return
	## The chips say the moves' names while the row stays narrow enough to read at a glance (a
	## Warden's may run wider); a crowd of three or more, and the phone, read numbers alone.
	var named: bool = false
	if not DeepUi.phone and not _crowd:
		named = _row_width(entries, matched, true) <= (NAMED_MOST if _warden else NAMED_ROW)
	var faces_total: int = 0
	for die_entry in Look.face_dice(foe):
		faces_total += die_entry.die.get("faces", []).size()
	for entry in entries:
		var pill := _pill(entry.mark, entry.kind, (str(entry.name) + (" " if not str(entry.value).is_empty() else "")) if named else "", str(entry.value))
		var move: Dictionary = entry.move
		var share: String = "%d of %d faces" % [int(entry.count), faces_total]
		Tips.attach(pill, func() -> Control: return DeadlyMarks.on_plate(Plates.words(str(move.get("name", "")), Look.text(_foe, move), share, Look.ink(str(entry.kind))), pill.get_meta("deadly", {})), {"tone": Look.ink(str(entry.kind))})
		_pill_of[str(entry.name)] = pill
	for move in matched:
		## Its faces' marks side by side: the one face as many times as it must land, or each
		## face it needs once.
		var marks: Array = []
		for face in Look.match_faces(move):
			var on: Dictionary = Look.move_of(foe, str(face))
			marks.append(str(on.get("mark", move.get("mark", ""))))
		var need: int = int(move.get("trigger", {}).get("count", 0))
		if need > 1 and not marks.is_empty():
			marks = [marks[0]]
			for _again in range(mini(need, 3) - 1):
				marks.append(marks[0])
		if marks.is_empty():
			marks = [str(move.get("mark", ""))]
		var pill := _pill(str(marks[0]), Look.kind_of(move), str(move.get("name", "")) + " " if named else "", Look.number(foe, move), marks.slice(1, 3), true)
		var words: String = Look.text(foe, move)
		var note: String = Look.match_note(move)
		var tone: Color = Look.ink(Look.kind_of(move))
		Tips.attach(pill, func() -> Control: return Plates.words(str(move.get("name", "")), words, note, tone), {"tone": tone})
		_pill_of[str(move.get("name", ""))] = pill
	_dress_deadly()

# --- deadly-face marks (L, docs/ODDITIES_DEC14.md) -----------------------------------------------

## The marks on its faces that would put the reader down this turn ({move: mark}, `DeadlyMarks`),
## and what they were last told, so the same marks are not laid again.
var _deadly: Dictionary = {}
var _deadly_key: String = ""
## The phone's one strip after its health (it has no pills).
var _deadly_strip: Control = null

func set_deadly(marks: Dictionary) -> void:
	var key: String = str(marks)
	if key == _deadly_key:
		return
	_deadly_key = key
	_deadly = marks
	_dress_deadly()

func deadly() -> Dictionary:
	return _deadly

func _dress_deadly() -> void:
	## Each pill whose move is marked wears the mark (the desk); the phone's strip shows while any is.
	if not DeepUi.phone:
		for name in _pill_of:
			DeadlyMarks.dress_pill(_pill_of[name], _deadly.get(str(name), {}))
		return
	if _deadly.is_empty():
		if _deadly_strip != null and is_instance_valid(_deadly_strip):
			_deadly_strip.visible = false
		return
	if _deadly_strip == null or not is_instance_valid(_deadly_strip):
		_deadly_strip = DeadlyMarks.TagStrip.new()
		_deadly_strip.connect("tapped", func() -> void: pressed.emit())
		## The card a hold brings up keeps Details, the creature's close look, as the tag's hold opens.
		Tips.hold(_deadly_strip, func() -> void: inspect.emit())
		_head.add_child(_deadly_strip)
	_deadly_strip.visible = true
	_deadly_strip.call("set_marks", _deadly, str(_foe.get("name", "")))
	if not DeepUi.headless() and is_inside_tree():
		DeepUi.pulse(_deadly_strip, 1.12, 0.22)

func _row_width(entries: Array, matched: Array, named: bool) -> float:
	## How wide the row of chips stands, worked out from the words as the chips set them.
	var font: Font = DeepUi.bold_font()
	var size: int = DeepUi.readable(_chip_size())
	var mark: float = _chip_mark()
	var sides: float = float(DeepUi.gap_px(PILL_PAD) + DeepUi.gap_px(PILL_PAD + 2.0))
	var gap: float = _bar_px(6.0)
	var wide: float = 0.0
	for entry in entries:
		var words: String = (str(entry.name) + " " if named else "") + str(entry.value)
		wide += sides + mark + (gap + font.get_string_size(words.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if not words.strip_edges().is_empty() else 0.0) + gap
	for move in matched:
		var words: String = (str(move.get("name", "")) + " " if named else "") + Look.number(_foe, move)
		wide += sides + mark * 2.0 + gap * 2.0 + font.get_string_size(words.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + gap
	return wide

## A move chip's side padding (the kit's chip, desk pixels).
const PILL_PAD: float = 8.0

static func _chip_size() -> int:
	return 11 if DeepUi.phone else CHIP_SIZE

static func _chip_mark() -> float:
	## A move's mark on its chip, as tall as its words.
	return DeepUi.glyph_px(11, 1.0) if DeepUi.phone else 18.0

func _pill(mark_name: String, kind: String, name_words: String, value: String, more_marks: Array = [], matched: bool = false) -> PanelContainer:
	## A move's chip (the mockup's "Peck 3"): the kit's leaning chip in slate, the move's mark in
	## its kind's ink, its name (while the row stays narrow) and number in paper. A match's chip is
	## violet, with a bar of the violet along its top and its faces' marks side by side.
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	var style: StyleBox = DeepUi.chip_style(MATCH_FILL if matched else PILL_FILL, PILL_PAD, _bar_px(3.0))
	if matched:
		style.set("top", Look.MATCH_LINE)
		style.set("top_width", _bar_px(2.0))
	pill.add_theme_stylebox_override("panel", style)
	_pills.add_child(pill)
	var row := DeepUi.hbox(pill, int(_bar_px(6.0)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint: Color = Look.ink(kind)
	if kind == "attack":
		tint = DeepUi.DANGER
	var edge: float = _chip_mark()
	Look.mark(row, mark_name, edge, tint)
	for extra in more_marks:
		var also := Look.mark(row, str(extra), edge, tint)
		also.custom_minimum_size.x = edge * 0.8
	var words: String = name_words + value
	if not words.strip_edges().is_empty():
		var said := DeepUi.label(row, words.strip_edges(), _chip_size(), DeepUi.PAPER)
		said.add_theme_font_override("font", DeepUi.bold_font())
		said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pill

# --- the dice ------------------------------------------------------------------------------------

func _sync_dice(foe: Dictionary) -> void:
	## Its dice as solids: rebuilt only when a die is added, grows a size or has a face
	## re-etched; otherwise each is turned to the face it shows.
	var dice: Array = DeepCreatures.effective_dice(foe)
	var acting: bool = bool(foe.get("acting", false))
	var gone: int = int(foe.get("suppressed", 0)) if acting else int(foe.get("stolen_dice", 0))
	var key: String = str(dice.map(func(d: Dictionary) -> String: return "%s:%s" % [str(d.get("id", "")), str(d.get("shape", ""))]))
	if key != _dice_key:
		_dice_key = key
		_build_holders(dice)
	var hand: Array = foe.get("hand", []) if acting or str(foe.get("beat", "")) == "done" else []
	for index in range(mini(dice.size(), _holders.size())):
		var entry: Dictionary = _holders[index]
		var die: Dictionary = dice[index]
		var roll: Dictionary = {}
		for thrown in hand:
			if str(thrown.get("die_id", "")) == str(die.get("id", "")):
				roll = thrown
		if roll.is_empty():
			roll = rest_roll(die)
		_show_die(entry, die, roll, false)
		(entry.holder as Control).modulate.a = 0.3 if index >= dice.size() - gone else 1.0
		if int(entry.get("place", 0)) == 0:
			_set_front(roll_kind(foe, die, roll))

static func roll_kind(foe: Dictionary, die: Dictionary, roll: Dictionary) -> String:
	## The kind of move a die shows: the one it landed on, or the face it rests on.
	if roll.has("move_kind"):
		return Look.kind_of({"kind": str(roll.move_kind)})
	var name: String = str(roll.get("move", ""))
	var faces: Array = die.get("faces", [])
	var at: int = int(roll.get("face", -1))
	if name.is_empty() and at >= 0 and at < faces.size() and faces[at] is Dictionary:
		if faces[at].has("move_kind"):
			return Look.kind_of({"kind": str(faces[at].move_kind)})
		name = str(faces[at].get("move", ""))
	var move: Dictionary = Look.move_of(foe, name)
	return Look.kind_of(move) if not move.is_empty() else "attack"

func _set_front(kind: String) -> void:
	## The block at the tag's left takes the colour of the move the front die shows.
	if kind == _front_kind and _plate.block_tone == Look.EDGE.get(kind, DeepUi.BAD):
		return
	_front_kind = kind
	_plate.block_tone = Look.EDGE.get(kind, DeepUi.BAD)
	_plate.queue_redraw()

static func rest_roll(die: Dictionary) -> Dictionary:
	## The face a die shows between throws: the first face of the move most of its faces carry
	## (its plain attack, nearly always), so a die at rest says what it mostly does.
	var faces: Array = die.get("faces", [])
	var counts: Dictionary = {}
	for face in faces:
		if face is Dictionary:
			counts[str(face.get("move", ""))] = int(counts.get(str(face.get("move", "")), 0)) + 1
	var best: int = 0
	for at in range(faces.size()):
		if faces[at] is Dictionary and int(counts.get(str(faces[at].get("move", "")), 0)) > int(counts.get(str(faces[best].get("move", "")), 0) if faces[best] is Dictionary else 0):
			best = at
	var value: int = int(faces[best].get("value", best + 1)) if best < faces.size() and faces[best] is Dictionary else best + 1
	return {"die_id": str(die.get("id", "")), "face": best, "value": value, "turn_tag": "rest"}

static func _token(roll: Dictionary) -> String:
	## The roll as DiceView tells one throw from another.
	return "%s#%s#%s#%s" % [str(roll.get("die_id", "")), str(roll.get("rerolls", -1)), str(roll.get("face", -1)), str(roll.get("turn_tag", ""))]

func _show_die(entry: Dictionary, die: Dictionary, roll: Dictionary, thrown: bool) -> void:
	var view: DiceView = entry.view
	var token: String = _token(roll)
	if token == str(entry.token) and not thrown:
		## The same throw: only the solid's faces may have changed (a face re-etched).
		view.configure(die, roll, false, false, Look.ink("attack"))
		return
	if thrown and token == str(entry.token):
		## Already shown landed (the state got here before the throw did): it is thrown anyway.
		view.configure(die, rest_roll(die).merged({"turn_tag": "again"}, true), false, false, Look.ink("attack"))
	entry.token = token
	view.configure(die, roll, false, false, Look.ink("attack"))
	if not thrown:
		view.settle_immediately()

func _build_holders(dice: Array) -> void:
	## A solid a die. A die still here at the same size keeps its solid (and what it shows, and
	## whether it is grown) when another is added or one goes, and the stack keeps its order: a
	## die still here keeps its place in it, a new one goes in at the back.
	if _swap != null and _swap.is_valid():
		_swap.kill()
	_swap = null
	_spots = _dice_spots(dice.size())
	var kept: Dictionary = {}
	var was: Dictionary = {}
	for entry in _holders:
		kept[str(entry.id)] = entry
		was[str(entry.id)] = int(entry.get("place", 0))
	var ranked: Array = range(dice.size())
	ranked.sort_custom(func(a: int, b: int) -> bool:
		var at_a: int = int(was.get(str(dice[a].get("id", "")), 1000 + a))
		var at_b: int = int(was.get(str(dice[b].get("id", "")), 1000 + b))
		return at_a < at_b if at_a != at_b else a < b)
	var places: Array = []
	places.resize(dice.size())
	for place in range(ranked.size()):
		places[ranked[place]] = place
	var rolling_id: String = str(_holders[_rolling].id) if _rolling >= 0 and _rolling < _holders.size() else ""
	var built: Array = []
	for index in range(dice.size()):
		var place: int = int(places[index])
		var spot: Array = _spots[place]
		var edge: float = float(spot[1])
		var id: String = str(dice[index].get("id", ""))
		var old: Variant = kept.get(id, null)
		if old != null and is_equal_approx(float(old.edge), edge) and str(old.get("shape", "")) == str(dice[index].get("shape", "")) and is_instance_valid(old.holder):
			(old.holder as Control).position = spot[0]
			old.place = place
			built.append(old)
			kept.erase(id)
			continue
		var made: Dictionary = _holder(id, str(dice[index].get("shape", "")), edge, spot[0])
		made.place = place
		built.append(made)
	for id in kept:
		if is_instance_valid(kept[id].holder):
			(kept[id].holder as Control).queue_free()
	_holders = built
	_rolling = -1
	for index in range(_holders.size()):
		if str(_holders[index].id) == rolling_id:
			_rolling = index
			var thrown: Dictionary = _holders[index]
			if not bool(thrown.get("big", false)):
				_fit_view(thrown, true)
			(thrown.view as Control).scale = Vector2.ONE * float(thrown.grown_scale)
	_stack()
	_inset = dice_inset(_spots)
	_style()

func _stack() -> void:
	## Drawn back to front, the one being thrown over them all.
	var ranked: Array = range(_holders.size())
	ranked.sort_custom(func(a: int, b: int) -> bool: return int(_holders[a].place) > int(_holders[b].place))
	for index in ranked:
		_dice.move_child(_holders[index].holder, -1)
	if _rolling >= 0 and _rolling < _holders.size():
		_dice.move_child(_holders[_rolling].holder, -1)

func _place_dice() -> void:
	## Each die where its place in the stack stands.
	for entry in _holders:
		var place: int = int(entry.get("place", 0))
		if place < _spots.size() and is_instance_valid(entry.holder):
			(entry.holder as Control).position = _spots[place][0]

func _swapping() -> bool:
	return _swap != null and _swap.is_valid() and _swap.is_running()

func place_of(index: int) -> int:
	## Where a die stands in the stack, 0 at the front.
	return int(_holders[index].get("place", 0)) if index >= 0 and index < _holders.size() else -1

func _bring_forward(index: int) -> void:
	## A die thrown from behind the stack swaps round to the front, passing over the others,
	## while the one that stood there drops back under them to the place it left.
	_stale = true
	var place: int = int(_holders[index].place)
	if place == 0 or place >= _spots.size():
		_stack()
		return
	var other: int = -1
	for at in range(_holders.size()):
		if int(_holders[at].place) == 0:
			other = at
	_holders[index].place = 0
	if other >= 0:
		_holders[other].place = place
	_stack()
	if _swap != null and _swap.is_valid():
		_swap.kill()
	_swap = null
	if DeepUi.headless() or not is_inside_tree() or ScreenFx.calm:
		_place_dice()
		return
	var lift: float = float(_holders[index].edge) * 0.3
	_swap = create_tween().set_parallel(true)
	_hop(_swap, _holders[index].holder, _spots[0][0], -lift)
	if other >= 0:
		_hop(_swap, _holders[other].holder, _spots[place][0], lift * 0.5)
	_swap.chain().tween_callback(_place_dice)

static func _hop(tween: Tween, node: Control, to: Vector2, lift: float) -> void:
	## Across in one ease and up (or down) and back in another, so it goes round in an arc.
	var mid: float = (minf(node.position.y, to.y) if lift < 0.0 else maxf(node.position.y, to.y)) + lift
	tween.tween_property(node, "position:x", to.x, SWAP).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(node, "position:y", mid, SWAP * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "position:y", to.y, SWAP * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(SWAP * 0.5)

func _holder(id: String, shape: String, edge: float, at: Vector2) -> Dictionary:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(edge, edge)
	holder.position = at
	_dice.add_child(holder)
	var view := DiceView.new()
	view.live = true
	view.tilt = true
	view.hush = 0.8
	## Its edges smoothed as every die's are (DiceView.SUPERSAMPLE: drawn at twice the size and
	## scaled down; it asked for 8x MSAA before, the owner's call of November 5, until T1 of
	## December 6, 2026 traded multisampling for supersampling on every small view).
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(view)
	var made: Dictionary = {"holder": holder, "view": view, "id": id, "shape": shape, "edge": edge, "token": "", "px": 1.0, "big": false, "rest_scale": 1.0, "grown_scale": GROW}
	_fit_view(made, false)
	return made

func canvas_scale() -> float:
	## How many physical pixels one canvas pixel is drawn as (the 1600x900 canvas in a 1440x810
	## window: 0.9), read off the viewport's final transform; 1 with no screen.
	if DeepUi.headless() or not is_inside_tree():
		return 1.0
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return 1.0
	var scale: float = viewport.get_final_transform().get_scale().x
	return scale if scale > 0.05 else 1.0

func _fit_view(entry: Dictionary, grown: bool) -> void:
	## The solid rendered at the size it is shown, in physical pixels, and drawn 1:1 (the owner,
	## November 5: rendered 1.7 times larger and scaled down without mipmaps, it shimmered). At
	## rest the picture is FRAME of its place across (the camera frames the die with room round
	## it, so the die itself fills DIE_FILL of the place); for a throw it is rendered again GROW
	## times larger, so the grown die is as sharp as the resting one, and `scale` carries the
	## growth between the two renders (`rest_scale`, `grown_scale`). Whatever the render size,
	## the pivot is the place's right edge, half way down: that is what the die grows about.
	var view: DiceView = entry.view
	var edge: float = float(entry.edge)
	var shown: float = edge * FRAME
	var px: float = canvas_scale()
	var render: float = maxf(8.0, roundf(shown * (GROW if grown else 1.0) * px))
	entry.px = px
	entry.big = grown
	entry.rest_scale = shown / render
	entry.grown_scale = shown * GROW / render
	## Drawn as big as it was before the render changed, so a throw's tween carries on from there.
	var drawn: float = view.scale.x * view.size.x
	## The minimum first: a size under the old minimum would be held at it.
	view.custom_minimum_size = Vector2(render, render)
	view.size = Vector2(render, render)
	view.pivot_offset = Vector2(render * (edge + shown) / (2.0 * shown), render * 0.5)
	view.position = Vector2(edge, edge * 0.5) - view.pivot_offset
	view.scale = Vector2.ONE * (drawn / render if drawn > 0.5 else float(entry.rest_scale))

static func dice_spots(count: int, tall: float) -> Array:
	## Where each place in the stack stands over the tag's left end, [position, edge], the front
	## first: one die big and a little over the corner; more nearly as big, overlapped in a fan,
	## the front one at the right by the name and each behind it a step to the left and a little
	## higher, the last no further out past the tag's edge than the screen keeps clear
	## (`TAG_REACH`). The more dice, the smaller each and the closer the steps.
	## One die as the mockup stands it: 55 across, a little out past the plate's left end, its
	## middle a little over the body's (by the name and the bar rather than the chips).
	var out: Array = []
	if count <= 0:
		return out
	if count == 1:
		var one: float = ONE_DIE
		out.append([Vector2(-12.0, maxf(-4.0, tall * 0.44 - one * 0.5)), one])
		return out
	var edge: float = maxf(46.0, 60.0 - 2.0 * float(count))
	var step: float = edge * maxf(0.26, 0.53 - 0.04 * float(count))
	var rise: float = minf(5.0, 12.0 / float(count - 1))
	var front := Vector2(-12.0 + step * float(count - 1), (tall - edge) * 0.5 + rise * float(count - 1) * 0.5 - 1.0)
	for place in range(count):
		out.append([front - Vector2(step, rise) * float(place), edge])
	return out

static func dice_inset(spots: Array) -> float:
	var right: float = 0.0
	for spot in spots:
		right = maxf(right, (spot[0] as Vector2).x + float(spot[1]))
	return maxf(INSET, right + 10.0)

## A lone die's place on the tag (the mockup's 54 pixel die: the solid fills 0.98 of its place).
const ONE_DIE: float = 55.0

func panel_height() -> float:
	## The body's height, under the target's head: the dice stand by the body.
	return panel.get_combined_minimum_size().y - _flag_shift()

func _flag_shift() -> float:
	## How much lower the body stands for the target's head: the head and the gap under it, less
	## the margin a tag without one keeps over its name.
	var head: float = _flag_h()
	return maxf(0.0, head + _bar_px(ROW_GAP) - _pad_y()) if head > 0.0 else 0.0

func _dice_spots(count: int) -> Array:
	## Where the dice stand on this tag: `dice_spots` over its body, under the target's head.
	var spots: Array = dice_spots(count, panel_height())
	var down: float = _flag_shift()
	if down > 0.0:
		for spot in spots:
			spot[0] = (spot[0] as Vector2) + Vector2(0.0, down)
	return spots

func die_mark(index: int) -> Control:
	## A die on the tag, for a count to point at.
	return _holders[index].holder if index >= 0 and index < _holders.size() and is_instance_valid(_holders[index].holder) else null

func die_view(index: int) -> DiceView:
	return _holders[index].view if index >= 0 and index < _holders.size() and is_instance_valid(_holders[index].view) else null

func dice_count() -> int:
	return _holders.size()

# --- the throw -----------------------------------------------------------------------------------

func roll(event: Dictionary) -> void:
	## The die it throws grows on the tag, tumbles and lands; what it landed on comes up over it.
	var index: int = int(event.get("roll_index", 0))
	if index < 0 or index >= _holders.size():
		return
	## The throw shows a die its own way: the next `update` lays the tag out in full again.
	_stale = true
	if _rolling >= 0 and _rolling != index:
		_shrink(_rolling)
	_rolling = index
	var entry: Dictionary = _holders[index]
	var view: DiceView = entry.view
	_bring_forward(index)
	_result.visible = false
	var spin: float = maxf(0.3, float(event.get("duration", 1.1)) - 0.28)
	view.spin_seconds = spin
	view.suspense = bool(event.get("suspense", false))
	view.suspense_scale = CameraRig.comfort
	_show_die(entry, event.get("die", {}), event.get("roll", {}), true)
	if _landing != null and _landing.is_valid():
		_landing.kill()
	if entry.get("shrink", null) is Tween and (entry.shrink as Tween).is_valid():
		(entry.shrink as Tween).kill()
	## Rendered at its grown size for the throw, so it stays sharp as it grows.
	if not bool(entry.get("big", false)):
		_fit_view(entry, true)
	if DeepUi.headless() or not is_inside_tree():
		view.scale = Vector2.ONE * float(entry.grown_scale)
		_land(event)
		return
	var grow := create_tween()
	grow.tween_property(view, "scale", Vector2.ONE * float(entry.grown_scale), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_landing = create_tween()
	if view.suspense:
		## Rising clacks on scaled time, so the fight's speed cannot pull them apart. The die is
		## held by a weak reference: the tag's dice can be laid out again under a throw, and a
		## lambda holding a freed one printed "Lambda capture was freed" (November 20, 2026).
		var view_ref: WeakRef = weakref(view)
		for step in range(5):
			var pitch: float = 0.8 + float(step) * 0.14
			_landing.tween_callback(func() -> void:
				var clacking: Node = view_ref.get_ref() as Node
				if clacking != null:
					DeepAudio.from(clacking, "die_tumble", {"pitch": pitch, "volume": 0.3 + pitch * 0.15, "gap": 0.0}))
			_landing.tween_interval(spin / 5.0)
	else:
		_landing.tween_interval(spin)
	_landing.tween_callback(_land.bind(event))

func _land(event: Dictionary) -> void:
	_stale = true
	var roll: Dictionary = event.get("roll", {})
	var move: Dictionary = Look.move_of(_foe, str(roll.get("move", "")))
	if move.is_empty():
		move = {"name": str(roll.get("move", "")), "kind": str(roll.get("move_kind", "attack")), "mark": str(roll.get("mark", ""))}
	var kind: String = Look.kind_of(move)
	## The die it threw is at the front now: the block under it takes the colour of what it landed.
	_set_front(kind)
	show_result(str(move.get("mark", roll.get("mark", ""))), kind, Look.result_words(_foe, move, _party))
	var index: int = int(event.get("roll_index", 0))
	if index >= 0 and index < _holders.size() and not DeepUi.headless():
		## It jumps as it lands (not the tray's pop: its ring would be drawn round the whole
		## picture here, far wider than the solid).
		var view: DiceView = _holders[index].view
		var holder: Control = _holders[index].holder
		DeepUi.pulse(holder, 1.1, 0.25)
		if not ScreenFx.calm:
			DeepUi.burst(self, holder.position + Vector2(holder.size.x * (1.0 - DIE_FILL * GROW * 0.5), holder.size.y * 0.5), Look.EDGE.get(kind, DeepUi.BAD), 12, 95.0, 0.25)
		DeepAudio.from(view, "hit_crit", {"volume": 0.4, "pitch": 0.95})
	var pill: Control = _pill_of.get(str(move.get("name", "")), null)
	if pill != null and is_instance_valid(pill):
		DeepUi.pulse(pill, 1.2, 0.3)

func show_result(mark_name: String, kind: String, words: String) -> void:
	## The landed face over the die: its mark and what it does in ink on a leaning strip of the
	## colour of it, a hard shadow under it.
	_result_mark.texture = Look.mark_texture(mark_name)
	_result_mark.modulate = DeepUi.INK
	_result_label.text = words
	var strip: StyleBox = DeepUi.chip_style(Look.EDGE.get(kind, DeepUi.BAD), 10.0, _bar_px(4.0))
	strip.set("shadow", DeepUi.INK_DEEP)
	strip.set("depth", _bar_px(4.0))
	_result.add_theme_stylebox_override("panel", strip)
	_result.visible = true
	_result.modulate.a = 1.0
	_place_result()
	if not DeepUi.headless() and is_inside_tree():
		DeepUi.pop_in(_result, 0.0, 0.7, 0.22)

func say(words: String) -> void:
	## The result pill's words, told more once the move has landed (a per-reroll total).
	if _result.visible:
		_result_label.text = words
		_place_result()

func result_words() -> String:
	return _result_label.text if _result.visible else ""

func _place_result() -> void:
	_result.reset_size()
	var index: int = clampi(_rolling, 0, maxi(0, _holders.size() - 1))
	if _holders.is_empty():
		_result.position = Vector2(-_result.size.x * 0.5, -_result.size.y - 6.0)
		return
	## Where the die is going, not where it is: it may still be swapping round to the front.
	var place: int = place_of(index)
	var at: Vector2 = _spots[place][0] if place >= 0 and place < _spots.size() else (_holders[index].holder as Control).position
	var edge: float = float(_holders[index].edge)
	## The grown die: its right edge where it was, DIE_FILL of its place times GROW across.
	var grown: float = edge * DIE_FILL * GROW
	var centre_x: float = at.x + edge * (1.0 + DIE_FILL) * 0.5 - grown * 0.5
	var top: float = at.y + edge * 0.5 - grown * 0.5
	_result.position = Vector2(centre_x - _result.size.x * 0.5, top - _result.size.y - 2.0)

func settle() -> void:
	## Its action is over: the grown die goes back into the tag, still showing what it landed
	## on, and the pill over it goes.
	_stale = true
	if _rolling >= 0:
		_shrink(_rolling)
	_rolling = -1
	if _landing != null and _landing.is_valid():
		_landing.kill()
	if not _result.visible:
		return
	if DeepUi.headless() or not is_inside_tree():
		_result.visible = false
		return
	var out := create_tween()
	out.tween_property(_result, "modulate:a", 0.0, 0.25)
	out.tween_callback(func() -> void: _result.visible = false)

func _shrink(index: int) -> void:
	if index < 0 or index >= _holders.size():
		return
	var entry: Dictionary = _holders[index]
	var view: DiceView = entry.view
	if not is_instance_valid(view):
		return
	if DeepUi.headless() or not is_inside_tree():
		_fit_view(entry, false)
		view.scale = Vector2.ONE * float(entry.rest_scale)
		return
	var tween := create_tween()
	tween.tween_property(view, "scale", Vector2.ONE * float(entry.rest_scale), 0.25).set_trans(Tween.TRANS_SINE)
	## Back in, it is rendered at its resting size again (unless it was thrown again meanwhile).
	## Held by a weak reference, as the clacks are (November 20, 2026).
	var view_ref: WeakRef = weakref(view)
	tween.tween_callback(func() -> void:
		var back: DiceView = view_ref.get_ref() as DiceView
		if back != null and bool(entry.get("big", false)) and back.scale.x <= float(entry.rest_scale) + 0.01:
			_fit_view(entry, false))
	entry.shrink = tween

func rolling() -> int:
	return _rolling

func grown(index: int) -> bool:
	var view: DiceView = die_view(index)
	return view != null and view.scale.x > float(_holders[index].rest_scale) * 1.05

func power(move_name: String) -> void:
	## A move being acted out: its pill jumps.
	var pill: Control = _pill_of.get(move_name, null)
	if pill != null and is_instance_valid(pill):
		DeepUi.pulse(pill, 1.18, 0.3)

func impact(move_name: String) -> void:
	var pill: Control = _pill_of.get(move_name, null)
	if pill != null and is_instance_valid(pill):
		DeepUi.pulse(pill, 1.08, 0.25)
	else:
		DeepUi.pulse(self, 1.03, 0.3)

func etched(changes: Array) -> void:
	## A face re-etched, or a die grown: the solid it happened on hops in the new move's colour.
	_stale = true
	for change in changes:
		var at: int = int(change.get("die", -1))
		var view: DiceView = die_view(at)
		if view != null and not DeepUi.headless():
			var holder: Control = die_mark(at)
			DeepUi.pulse(holder, 1.2, 0.35)
			DeepUi.burst(self, holder.position + holder.size * 0.5, Look.EDGE.get(str(change.get("kind", "ready")), DeepUi.ACCENT), 14, 90.0, 0.4)
		var pill: Control = _pill_of.get(str(change.get("to", "")), null)
		if pill != null and is_instance_valid(pill):
			DeepUi.pulse(pill, 1.25, 0.4)

func pill_of(move_name: String) -> Control:
	return _pill_of.get(move_name, null)

func pill_count() -> int:
	return _pills.get_child_count()

func chips() -> EffectChips.Row:
	return _chips

# --- laying it out -------------------------------------------------------------------------------

var _laying: bool = false

func _relayout() -> void:
	## The panel as wide as its pills need (a Warden's at least WARDEN_WIDTH), the dice over its
	## left end, the block chip over its top right corner, the chips under it from its left edge
	## (the owner, November 5: under the dice too, not only under the bar).
	if _laying:
		return
	_laying = true
	_style()
	## The health number on the name's baseline.
	var name_px: int = _name.get_theme_font_size(&"font_size")
	var hp_px: int = _hp.get_theme_font_size(&"font_size")
	var lift: int = maxi(0, roundi(_name.get_theme_font(&"font").get_descent(name_px) - _hp.get_theme_font(&"font").get_descent(hp_px)))
	if _hp_box.get_theme_constant(&"margin_bottom") != lift:
		_hp_box.add_theme_constant_override("margin_bottom", lift)
	_tall = panel.get_combined_minimum_size().y
	## As wide as its chips or its head (the name, a boss's phase and pips, who else aims at it,
	## the health number), whichever is wider: a name is never cut short. The name is measured in
	## its own face, with its lean.
	var name_size: int = _name.get_theme_font_size(&"font_size")
	var named: float = _name.get_theme_font(&"font").get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x + roundf(float(name_size) * 0.18)
	var head_gap: float = _bar_px(10.0)
	if _phase.visible:
		named += head_gap + DeepUi.bold_font().get_string_size(_phase.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _phase.get_theme_font_size(&"font_size")).x + 2.0
	## The name and its phase, apart from what stands at the line's right (the boss bar's chips
	## ride between them).
	var name_part: float = named
	if _pips.visible:
		named += head_gap + _pips.custom_minimum_size.x
	if _aim.visible:
		named += head_gap + _aim.get_combined_minimum_size().x
	named += head_gap * 2.0 + _hp.get_combined_minimum_size().x
	if DeepUi.phone and _block.visible:
		named += head_gap + _block.get_combined_minimum_size().x
	if _flag.visible:
		named = maxf(named, _flag.get_combined_minimum_size().x)
	var sides: float = _content_left() + _content_right()
	var wide: float = maxf(WARDEN_WIDTH if _warden else MIN_WIDTH, sides + maxf(_pills.get_combined_minimum_size().x, named) + 2.0)
	## The width its chips run across: the whole tag's, even while it is shrunk to its bar (UI
	## audit, December 9, 2026: under the bar alone they stacked two a row, three rows down over
	## the creature, and jumped back into one row as the ledger turned to another).
	var chips_wide: float = wide
	full_width = wide
	if boss_bar and boss_width > 0.0:
		## The boss bar: the width the screen gives it, between the safe edges.
		wide = maxf(boss_width, sides + named + 2.0)
	elif _bar_only:
		## The target's tag while the ledger reads it: its bar alone (F3).
		wide = MIN_WIDTH
	_name.custom_minimum_size.x = 0.0
	_bar.custom_minimum_size.x = maxf(40.0, wide - sides)
	panel.custom_minimum_size.x = wide
	panel.reset_size()
	panel.position = Vector2.ZERO
	var tall: float = panel.size.y
	custom_minimum_size = panel.size
	size = panel.size
	_plate.position = Vector2.ZERO
	## Drawn again only when what it is drawn from here has changed (a new size redraws it by
	## itself): it was drawn again for every tag on every step.
	var lean_now: float = _lean_px()
	var flag_now: float = _flag_h()
	if not is_equal_approx(_plate.lean, lean_now) or not is_equal_approx(_plate.flag_h, flag_now):
		_plate.lean = lean_now
		_plate.flag_h = flag_now
		_plate.queue_redraw()
	_plate.size = panel.size
	_spots = _dice_spots(_holders.size())
	if not _swapping():
		_place_dice()
	## The window has been resized under the dice: each is rendered again for the pixels it
	## is now drawn with.
	var px: float = canvas_scale()
	for entry in _holders:
		if not is_equal_approx(float(entry.get("px", 1.0)), px) and is_instance_valid(entry.view):
			_fit_view(entry, bool(entry.get("big", false)))
	if not DeepUi.phone:
		_block.reset_size()
		## Over the plate's top right corner, a little out past it (the mockup's).
		_block.position = Vector2(size.x - _block.size.x + _bar_px(4.0), -_block.size.y * 0.5 - _bar_px(2.0))
	if boss_bar:
		## The boss bar's statuses and traits ride its line between the name and the health
		## (F1), one row of them, what does not fit a "+N": the bar keeps no room under it.
		var right_part: float = named - name_part
		var across: float = maxf(DeepUi.pt(40), size.x - sides - name_part - right_part - head_gap)
		## The chips were folded to the room they had before this was measured: with another
		## room, the next `update` folds them again.
		if _chips.max_rows != 1 or not is_equal_approx(_chips.room, across):
			_stale = true
		_chips.max_rows = 1
		_chips.room = across
		_chips.custom_minimum_size.x = across
		_chips.reset_size()
		var line_h: float = _name.get_combined_minimum_size().y
		_chips.position = Vector2(_content_left() + name_part + head_gap, _pad_y() + maxf(0.0, (line_h - _chips.size.y) * 0.5))
	else:
		## Under a stub at the ledger's edge, under its die too: the stub is shorter than the die.
		var chips_top: float = tall
		if _bar_covered:
			for spot in _spots:
				chips_top = maxf(chips_top, (spot[0] as Vector2).y + float(spot[1]) * 0.92)
		_chips.position = Vector2(_bar_px(8.0), chips_top + _bar_px(6.0))
		## (A stub at the ledger's edge keeps its chips to its own width: the whole tag's would
		## run them under the ledger.)
		_chips.custom_minimum_size.x = maxf(60.0, maxf(size.x, chips_wide) if _bar_only and not _bar_covered else size.x)
		_chips.reset_size()
	if _result.visible:
		_place_result()
	_laying = false

func set_boss_width(wide: float) -> void:
	## The boss bar's width, as the screen measures the room between the safe edges.
	if absf(wide - boss_width) < 1.0:
		return
	boss_width = wide
	_stale = true
	_relayout()

func set_bar_only(on: bool) -> void:
	## The phone's target while the ledger reads it (F3): the tag shrinks to its bar with a lit
	## edge; the ledger keeps the words. The boss bar never shrinks.
	_bar_target = on and DeepUi.phone and not boss_bar
	_apply_bar()

## Why it stands as its bar alone: the phone's target the ledger reads (F3), or a tag the ledger
## would stand over in a room of four or more creatures (F-P1 B, the owner, December 10, 2026),
## its stub at the ledger's edge, on both layouts.
var _bar_target: bool = false
var _bar_covered: bool = false
## The tag's width laid whole, whatever it stands as now: what the screen measures a tag against
## the ledger by, so a stub that would fit whole does not grow, cover and shrink again.
var full_width: float = MIN_WIDTH

func set_covered(on: bool) -> void:
	_bar_covered = on and not boss_bar
	_apply_bar()

func is_covered() -> bool:
	return _bar_covered

func _apply_bar() -> void:
	var on: bool = _bar_target or _bar_covered
	if on == _bar_only:
		return
	_bar_only = on
	## The desk's move chips go with the name: the stub is its die and its bar.
	if not DeepUi.phone:
		_pills.visible = not on
	if _finger_down and on:
		## A finger is on the head going hidden: Godot drops that press, and its lift will not
		## come here. The press is over, and no hold grows from it (December 5, 2026).
		_finger_down = false
		Tips.cancel_press(self)
	_head.visible = not on
	_stale = true
	_style()
	_relayout()

func is_bar_only() -> bool:
	return _bar_only

func _has_point(point: Vector2) -> bool:
	## A finger's least either way on the phone (F2): the slim tag, and the bar it shrinks to,
	## are shorter than that, so the press reaches a little over and under it.
	var rect := Rect2(Vector2.ZERO, size)
	if DeepUi.phone:
		var least: float = DeepUi.pt(DeepUi.FINGER_LEAST)
		if rect.size.y < least:
			rect = rect.grow_individual(0.0, (least - rect.size.y) * 0.5, 0.0, (least - rect.size.y) * 0.5)
		if rect.size.x < least:
			rect = rect.grow_individual((least - rect.size.x) * 0.5, 0.0, (least - rect.size.x) * 0.5, 0.0)
	return rect.has_point(point)

func chips_height() -> float:
	return _chips.get_combined_minimum_size().y if _chips.get_child_count() > 0 else 0.0

## The room kept under a tag for a row of its chips, whether or not any show: a status
## landing fills it rather than moving the tag (a second row hangs on past it).
const CHIP_ROOM: float = 30.0

func standing_height() -> float:
	## The tag and the room for a row of chips under it (and its pointer down to the creature).
	return size.y + (0.0 if boss_bar else chip_room())

static func chip_room() -> float:
	return DeepUi.pt(16.0) if DeepUi.phone else CHIP_ROOM

func reach_rect() -> Rect2:
	## All of the tag on the screen, in global coordinates: the panel and the room for its chips
	## (or a second row hanging past it), the dice over its left end, the block chip over its
	## corner and the pill over a die while one shows. What floats, counts and titles keep clear
	## of (P7, November 21, 2026).
	var out := Rect2(global_position, Vector2(size.x, maxf(standing_height(), size.y + 3.0 + chips_height())))
	for part in [_dice, _block, _result]:
		if part is Control and (part as Control).visible:
			for piece in ([part] if part != _dice else (part as Control).get_children()):
				if piece is Control and (piece as Control).visible and (piece as Control).size.x > 0.0:
					out = out.merge((piece as Control).get_global_rect())
	return out

## How long a fading tag holds at the least, and how long at the most it waits for its bar to
## run empty before it goes anyway (a bar that was never shown the blow would hold it for ever).
const FADE_HOLD: float = 0.35
const FADE_WAIT: float = 1.8
var _fade_for: float = -1.0
var _gone: Callable = Callable()

func fade(gone: Callable = Callable()) -> void:
	## Out, and then freed: `gone` is told first, so the screen can drop it from its book. The
	## owner wants to see the bar run empty, so it waits on that (`_process`), FADE_WAIT at
	## most, before the fade itself.
	fading = true
	_stale = true
	_result.visible = false
	_gone = gone
	_fade_for = 0.0
	set_process(true)

func _process(delta: float) -> void:
	## Only a fading tag runs: it watches its bar drain, then lets go.
	if _fade_for < 0.0:
		set_process(false)
		return
	_fade_for += delta
	if (_bar.drained() and _fade_for >= FADE_HOLD) or _fade_for >= FADE_WAIT:
		_fade_for = -1.0
		set_process(false)
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.3)
		tween.tween_callback(func() -> void:
			visible = false
			if _gone.is_valid():
				_gone.call()
			queue_free())

func _get_tooltip(_at: Vector2) -> String:
	return ""

# --- its plate -----------------------------------------------------------------------------------

class Plate extends Control:
	## The tag's plate, under the panel (the Poster tag, the mockup's `tagplate`): an ink
	## parallelogram leaning `lean` pixels at its ends (its top set right of its foot), a hard
	## shadow of the foe's coral `depth` down and right (of `glow`, breathing, while it acts);
	## the target's coral head `flag_h` tall across its top; a pointer to its creature under it
	## at `pointer_x` (over it, pointing up, for a tag worn at the feet); a `ring` round it under
	## the pointer or the keyboard's focus. `white` draws only the plate's shape, in white (the
	## blink).
	var fill: Color = DeepUi.INK
	var lean: float = 8.0
	var flag_h: float = 0.0
	var flag_tone: Color = DeepUi.CORAL
	var shadow_tone: Color = DeepUi.CORAL
	var ring: Color = Color(0, 0, 0, 0)
	var ring_px: float = 2.0
	var pointer_x: float = -1.0
	var pointer_up: bool = false
	## No pointer for the phone's boss bar: it is worn by no creature (F1).
	var pointer_on: bool = true
	## Kept for what still sets them (the old block of the front die's colour; a bar along the top).
	var block: float = 0.0
	var block_tone: Color = DeepUi.BAD
	var bar: Color = Color(0, 0, 0, 0)
	var bar_px: float = 4.0
	var glow: Color = Color(0, 0, 0, 0):
		set(value):
			glow = value
			queue_redraw()
	var white: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func outline() -> PackedVector2Array:
		return PackedVector2Array([Vector2(lean, 0), Vector2(size.x, 0), Vector2(size.x - lean, size.y), Vector2(0, size.y)])

	func pointer() -> PackedVector2Array:
		## The pointer to its creature: a triangle off the plate's foot (or top), clear of its
		## leaning ends.
		var w: float = DeepUi.pt(POINTER.x * 0.5) if DeepUi.phone else POINTER.x
		var h: float = DeepUi.pt(POINTER.y * 0.5) if DeepUi.phone else POINTER.y
		var x: float = pointer_x if pointer_x >= 0.0 else size.x * 0.5
		x = clampf(x, lean + w, size.x - lean - w)
		if pointer_up:
			return PackedVector2Array([Vector2(x - w * 0.5, 1.0), Vector2(x, -h), Vector2(x + w * 0.5, 1.0)])
		return PackedVector2Array([Vector2(x - w * 0.5, size.y - 1.0), Vector2(x + w * 0.5, size.y - 1.0), Vector2(x, size.y + h)])

	func _draw() -> void:
		if size.x < 2.0 or size.y < 2.0:
			return
		var shape := outline()
		if white:
			draw_colored_polygon(shape, Color.WHITE)
			return
		var depth: float = DeepUi.pt(SHADOW_PX * 0.5) if DeepUi.phone else SHADOW_PX
		var tip := pointer() if pointer_on else PackedVector2Array()
		## The hard shadow under the plate and its pointer: coral, or the blow's breathing colour.
		var cast: Color = glow if glow.a > 0.0 else shadow_tone
		var offset := Vector2(depth, depth) * (1.4 if glow.a > 0.0 else 1.0)
		var shadow := PackedVector2Array()
		for point in shape:
			shadow.append(point + offset)
		draw_colored_polygon(shadow, cast)
		var tip_shadow := PackedVector2Array()
		for point in tip:
			tip_shadow.append(point + offset)
		if not tip.is_empty():
			draw_colored_polygon(tip_shadow, cast)
		draw_colored_polygon(shape, fill)
		## The pointer in the plate's ink, or the head's coral when it points up out of the head.
		if not tip.is_empty():
			draw_colored_polygon(tip, flag_tone if pointer_up and flag_h > 0.0 else fill)
		if flag_h > 0.5:
			## The target's head: the plate's top `flag_h`, its left edge leaning with the plate's.
			var cut: float = lean * flag_h / size.y
			draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(size.x, 0), Vector2(size.x - cut, flag_h), Vector2(lean - cut, flag_h)]), flag_tone)
		if ring.a > 0.0:
			## Round the plate, a little out from it: the pointer's, or the keyboard's focus.
			var gap: float = ring_px * 0.5 + (DeepUi.pt(1.0) if DeepUi.phone else 2.0)
			var around := PackedVector2Array([Vector2(lean - gap, -gap), Vector2(size.x + gap, -gap), Vector2(size.x - lean + gap, size.y + gap), Vector2(-gap, size.y + gap), Vector2(lean - gap, -gap)])
			draw_polyline(around, ring, ring_px, true)

# --- its health ----------------------------------------------------------------------------------

class Pips extends Control:
	## A boss's bars as diamonds, left to right: dark for a bar it has lost, lit for the one it
	## is on and those to come. The one it is on is cracked open while it is down on its last
	## point, waiting to get back up.
	const LIT := Color("ff6f61")
	const EDGE := Color("ffe9c4")
	const SPENT := Color("2a2530")
	var bars: int = 1
	var bar: int = 1
	var fallen: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func edge() -> float:
		return DeepUi.glyph_px(11)

	func show_bars(count: int, on: int, down: bool) -> void:
		if count == bars and on == bar and down == fallen and custom_minimum_size.x > 0.0:
			return
		bars = count
		bar = on
		fallen = down
		var e: float = edge()
		custom_minimum_size = Vector2(float(maxi(1, bars)) * e + float(maxi(0, bars - 1)) * e * 0.3, e)
		queue_redraw()

	func _draw() -> void:
		## The Facet's pips: small leaning blocks, lit in the colour of a blow, spent in slate.
		var e: float = edge()
		for index in range(bars):
			var centre := Vector2(e * 0.5 + float(index) * e * 1.3, size.y * 0.5)
			var half: float = e * 0.5 - 1.0
			var tilt: float = half * 0.45
			var points := PackedVector2Array([centre + Vector2(-half + tilt * 2.0, -half), centre + Vector2(half, -half), centre + Vector2(half - tilt * 2.0, half), centre + Vector2(-half, half)])
			var spent: bool = index < bar - 1
			var cracked: bool = fallen and index == bar - 1
			draw_colored_polygon(points, SPENT if spent or cracked else LIT)
			if not spent and not cracked:
				## Lit along its top, as a field is.
				draw_colored_polygon(PackedVector2Array([points[0], points[1], points[1] + Vector2(-tilt * 0.6, half * 0.6), points[0] + Vector2(-tilt * 0.6, half * 0.6)]), Color(EDGE, 0.45))
			if cracked:
				draw_line(centre + Vector2(-half * 0.1, -half), centre + Vector2(half * 0.2, 0), LIT, 1.5, true)
				draw_line(centre + Vector2(half * 0.2, 0), centre + Vector2(-half * 0.2, half), LIT, 1.5, true)

class AimMark extends Control:
	## Another player aiming at it: a small leaning block of their seat's colour, an ink edge.
	var tone: Color = Color.WHITE
	func _init(color: Color, edge: float) -> void:
		tone = color
		custom_minimum_size = Vector2(edge * 0.95, edge)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var tilt: float = size.x * 0.3
		var points := PackedVector2Array([Vector2(tilt, 0), Vector2(size.x, 0), Vector2(size.x - tilt, size.y), Vector2(0, size.y)])
		draw_colored_polygon(points, tone)
		var edge := points.duplicate()
		edge.append(points[0])
		draw_polyline(edge, DeepUi.INK, 1.5, true)

class HealthBar extends Control:
	## Its health: on a blow the fill holds a beat, then eases out to its new share (longer for
	## a bigger blow) while a pale ghost holds what it lost and trails after it half a second
	## later, and a white flash crosses the bar as the blow lands (the owner, November 5: it
	## drained in an instant before). Its block is hatched in blue over the end of the bar; a
	## blow this hand would land is hatched red at the end of the fill; the numbers sit in the
	## middle. Healing eases up without the beat.
	## How long the fill holds before it drains, how long the drain takes at the least and how
	## much longer for every whole bar of health lost, how long the ghost takes to follow once
	## the fill has arrived, and how long the flash lasts.
	const HOLD: float = 0.12
	const EASE: float = 0.3
	const EASE_PER_SHARE: float = 0.3
	const GHOST_LAG: float = 0.5
	const FLASH: float = 0.1
	var thick: bool = false:
		set(value):
			thick = value
			update_minimum_size()
	var ratio: float = 1.0
	var block: float = 0.0
	var text: String = ""
	var preview: float = 0.0:
		set(value):
			if not is_equal_approx(value, preview):
				preview = value
				set_process(true)
				queue_redraw()
	var _shown: float = -1.0
	var _ghost: float = 1.0
	## The blow underway: where the fill was when it landed, how long its drain runs (0 for no
	## drain underway) and how far into hold and drain it is.
	var _from: float = 1.0
	var _ease_for: float = 0.0
	var _clock: float = 0.0
	## How fast the ghost follows once the fill has arrived, and the flash's life left.
	var _ghost_speed: float = 0.0
	var _flash: float = 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _get_minimum_size() -> Vector2:
		## With words on it (`text`), as tall as they need; bare (the Poster tag's), the height
		## its holder asks for in `custom_minimum_size`.
		if text.is_empty():
			return Vector2(40.0, 0.0)
		return Vector2(40.0, float(_font_size()) + (5.0 if thick else 3.0))
	func _font_size() -> int:
		return DeepUi.readable(10)
	func drained() -> bool:
		## Whether the fill has run all the way out (the tag waits on this before it fades).
		return _shown <= 0.001
	func has_shown() -> bool:
		## Whether the bar has been told its health at all yet.
		return _shown >= 0.0
	func shown() -> float:
		## Where the fill is drawn now, and where the ghost stands (tests, pictures).
		return _shown
	func ghost() -> float:
		return _ghost
	func show_health(share: float, words: String, guard: float) -> void:
		share = clampf(share, 0.0, 1.0)
		if _shown < 0.0 or DeepUi.headless() or not is_inside_tree():
			_shown = share
			_ghost = share
			_ease_for = 0.0
		elif share < ratio - 0.0005:
			_blow(share)
		elif share > _ghost:
			_ghost = share
		ratio = share
		block = guard
		text = words
		set_process(true)
		queue_redraw()
	func _blow(share: float) -> void:
		## A blow lands: the fill holds HOLD, then eases out to `share` over EASE and more for a
		## bigger blow; the ghost keeps the share before the blow. A blow landing while another
		## is still draining joins the drain without a second hold.
		var idle: bool = _ease_for <= 0.0
		_from = _shown
		_ghost = maxf(_ghost, _from)
		_ease_for = EASE + EASE_PER_SHARE * clampf(ratio - share, 0.0, 1.0)
		_clock = 0.0 if idle else HOLD
		_flash = FLASH
	func _process(delta: float) -> void:
		var settled: bool = true
		if _ease_for > 0.0:
			_clock += delta
			var t: float = clampf((_clock - HOLD) / _ease_for, 0.0, 1.0)
			## Fast out of the hold, slowing as it arrives.
			var eased: float = 1.0 - pow(1.0 - t, 3.0)
			_shown = lerpf(_from, ratio, eased)
			if t >= 1.0:
				_ease_for = 0.0
				_ghost_speed = maxf(0.2, (_ghost - _shown) / GHOST_LAG)
			settled = false
		elif not is_equal_approx(_shown, ratio):
			_shown = move_toward(_shown, ratio, maxf(0.4, absf(ratio - _shown) * 6.0) * delta)
			settled = false
		if _ghost > _shown + 0.0005:
			if _ease_for <= 0.0:
				_ghost = move_toward(_ghost, _shown, _ghost_speed * delta)
			settled = false
		else:
			_ghost = _shown
		if _flash > 0.0:
			## On real time, like the tag's blink: a hit-stop does not hold the flash.
			_flash = maxf(0.0, _flash - delta / maxf(Engine.time_scale, 0.001))
			settled = false
		if preview > 0.0:
			settled = false
		queue_redraw()
		if settled:
			_clock = 0.0
			set_process(false)
	## The Poster's foe bar (the kit's `health_bar(..., foe = true)` look, kept here for the fight's
	## own beat): a leaning band, its ends parallel, flat coral over the creature's dark well, block
	## hatched in blue over its far end. Words on it only where a holder still asks for them.
	const BAR_LEAN: float = 0.3
	const BAR_BACK := DeepUi.HP_WELL
	const BAR_FILL := DeepUi.CORAL
	const BAR_LIT := Color("ffa397")
	func _lean() -> float:
		return minf(size.y * BAR_LEAN, size.x * 0.25)
	func span(a: float, b: float, top: float = 0.0, foot: float = 1.0) -> PackedVector2Array:
		## The share of the bar from `a` to `b` (0 to 1) as a leaning band, between `top` and
		## `foot` (shares of its height): its ends parallel to the bar's own.
		var lean: float = _lean()
		var run: float = size.x - lean
		var x0: float = run * clampf(a, 0.0, 1.0)
		var x1: float = run * clampf(b, 0.0, 1.0)
		return PackedVector2Array([Vector2(x0 + lean * (1.0 - top), size.y * top), Vector2(x1 + lean * (1.0 - top), size.y * top),
			Vector2(x1 + lean * (1.0 - foot), size.y * foot), Vector2(x0 + lean * (1.0 - foot), size.y * foot)])
	func _draw() -> void:
		if size.x < 2.0 or size.y < 2.0:
			return
		draw_colored_polygon(span(0.0, 1.0), BAR_BACK)
		if _ghost > _shown:
			draw_colored_polygon(span(_shown, _ghost), Color(1, 0.92, 0.8, 0.5))
		if _shown > 0.001:
			draw_colored_polygon(span(0.0, _shown), BAR_FILL)
		if _flash > 0.0:
			## The blow's flash: white across the whole bar, gone in a tenth of a second (softer
			## under Fewer flashes).
			draw_colored_polygon(span(0.0, 1.0), Color(1, 1, 1, (0.3 if ScreenFx.calm else 0.85) * _flash / FLASH))
		if preview > 0.0 and _shown > 0.001:
			var cut: float = minf(preview, _shown)
			var pulse: float = 0.45 + 0.35 * sin(Time.get_ticks_msec() * 0.008)
			draw_colored_polygon(span(_shown - cut, _shown), Color(1.0, 0.35, 0.3, pulse * 0.5))
			_hatch(_shown - cut, _shown, Color(1.0, 0.85, 0.8, pulse), Color(0, 0, 0, 0))
		if block > 0.0:
			_hatch(1.0 - block, 1.0, DeepUi.BLOCK, Color(0, 0, 0, 0))
		if not text.is_empty():
			var font: Font = DeepUi.bold_font()
			var font_size: int = _font_size()
			var measured := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			var at := Vector2((size.x - measured.x) * 0.5, size.y * 0.5 + font.get_ascent(font_size) * 0.5 - font.get_descent(font_size) * 0.5)
			## Ink on the fill where the fill runs under all of the numbers; paper over an ink edge
			## where it does not (the block's hatching or the dark end under them).
			var run: float = size.x - _lean()
			var under: float = (at.x + measured.x + 2.0 - _lean() * 0.5) / maxf(1.0, run)
			var on_fill: bool = _shown >= under and (block <= 0.0 or 1.0 - block >= under)
			if on_fill:
				draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, DeepUi.INK)
			else:
				draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(DeepUi.INK, 0.9))
				draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, DeepUi.PAPER)
	func _hatch(a: float, b: float, light: Color, dark: Color) -> void:
		## Stripes at a slant across the share of the bar from `a` to `b`, clipped to its leaning
		## ends: light and dark in turn.
		var lean: float = _lean()
		var run: float = size.x - lean
		var x0: float = run * clampf(a, 0.0, 1.0)
		var x1: float = run * clampf(b, 0.0, 1.0)
		if x1 - x0 <= 0.5:
			return
		if dark.a > 0.0:
			draw_colored_polygon(span(a, b), dark)
		var h: float = size.y
		## A stripe from (x, h) up to (x + h, 0) is inside the band where it is right of its left
		## end and left of its right one, both leaning `lean` over the height.
		var slope: float = maxf(1.0, h - lean)
		var x: float = x0 - h
		while x < x1 + lean:
			var t0: float = clampf((x0 - x) / slope, 0.0, 1.0)
			var t1: float = clampf((x1 - x) / slope, 0.0, 1.0)
			if t1 > t0:
				draw_line(Vector2(x + h * t0, h - h * t0), Vector2(x + h * t1, h - h * t1), light, 3.0, true)
			x += 6.0
