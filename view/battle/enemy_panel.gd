extends PanelContainer
## The ledger (the plates rethink, artifact NMAGkwooypHHUKxsB4tR71, the owner's final room):
## everything about one creature in a panel on the side of the room away from it. Whose it is
## (your target, the one under the pointer, the one acting), its name and how many faces its
## dice have, its health, its block as a chip over its top right corner the way its tag wears
## it; then its dice, each face's move as a row: a rule and a mark in the colour of its kind,
## its name, its words with their keywords explained on hover, and its share of the die as
## pips, one dot a face. Then what its faces make together, what the
## fight calls it to do, and what it always is. The face it has just landed is lit. Since the
## Poster build (November 27, 2026) its die stands still in its head, its faces are small faces
## of the die, and the one the die shows is ringed; the live die is on the tag, and a
## right-click turns it over in a window.
##
## A creature whose rows would stand the ledger taller than `max_height` reads them one line a
## move (`dense`), so it never needs a scroll bar.

const Look = preload("res://view/battle/creature_look.gd")
const Tag = preload("res://view/battle/creature_tag.gd")
const EffectChips = preload("res://view/battle/effect_chips.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")
const Sheet = preload("res://view/inspect/creature_ledger.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const DockLook = preload("res://view/battle/dock_look.gd")
const VitalsRing = preload("res://view/battle/vitals_ring.gd")
const DeadlyMarks = preload("res://view/battle/deadly_marks.gd")

const WIDTH: float = 374.0
## The Poster look (the owner's approved hotbar J1 board, November 27, 2026; the mockup's
## `ledger`): an ink plate with leaning ends and a hard shadow of the foe's coral in shade; its
## head a coral field with dots (slate for the one under the pointer), whose it is in small ink
## capitals, the name large in the display face, its die standing at the head's right with how
## many faces its dice have under it; then its health as a coral bar with the number beside it,
## and each move as a row (`Look.poster_row`): its mark, its name, its faces as small faces of
## its die (the one the die shows now ringed in gold), its words under them.
const FILL := DeepUi.INK
const FOE := Color("ff7a6b")
## How far its ends lean and its hard shadow's depth (desk pixels; half as many points on the phone).
const LEAN_PX: float = 10.0
const BAR_PX: float = 5.0
const SHADOW_PX: float = 7.0
## The head's height, the name's size in the display face, and the gap between the body's lines.
const HEAD_H: float = 104.0
const NAME_SIZE: int = 44
const HEAD_GAP: int = 10
## The room over a capital in the display face's ascent, as a share of its size: the name is
## raised by it, into its box.
const NAME_TRIM: float = 0.14
## The least a long name steps down to.
const NAME_LEAST: int = 24
## The die in the head: its cell.
const DIE_CELL: float = 80.0
## The body's margins (the mockup's 14 24 14 26).
const BODY_LEFT: float = 26.0
const BODY_RIGHT: float = 24.0
const BODY_Y: float = 14.0
## Whose it is: the reader's target, the one under the pointer, the one acting; and the head's field.
const WHO: Dictionary = {"target": ["Your target", DeepUi.INK], "looking": ["Looking at", DeepUi.PAPER], "acting": ["Acting", DeepUi.INK]}
const WHO_FIELD: Dictionary = {"target": DeepUi.CORAL, "looking": DeepUi.SLATE_HI, "acting": DeepUi.GOLD_HI}
const WHO_GLYPH: Dictionary = {"target": "target", "looking": "eye", "acting": "bolt"}

## The interface's mark for each kind of effect, kept for anything that still names a move by
## what it does rather than by its face.
const GLYPHS: Dictionary = {"damage": "sword", "block": "shield", "heal": "heart", "poison": "drop", "die_steal": "die", "remove_block": "split_shield", "stun": "stun",
	"curse": "eye", "clouded": "cloud", "marked": "eye", "regeneration": "heart", "spikes": "caltrop", "dulled": "cut", "summon": "copy", "burrow": "rampart",
	"festering": "drop", "burn": "flame", "strength": "bolt", "steal_gold": "coin_fall", "hold_gem": "gem", "bury_socket": "rampart", "charge": "bolt"}

static func move_glyph(move: Dictionary) -> String:
	var effects: Array = move.get("effects", [])
	for effect in effects:
		if str(effect.get("kind", "")) == "damage" and str(effect.get("target", "heroes")) != "self":
			return "sword"
	if effects.is_empty():
		return "spark"
	return str(GLYPHS.get(str(effects[0].get("kind", "")), "spark"))

var enemy_id: String = ""
var foe: Dictionary = {}
## How tall it may stand; the battle screen sets it to the room it has above the dock.
var max_height: float = 450.0
## Whose it is now, and the move whose row is lit.
var who: String = "target"
var lit: String = ""
## The move its die shows now (the face it last landed on), ringed in its row.
var shown_move: String = ""
## One line a move, for a creature with more to say than the room holds.
var dense: bool = false
var _key: String = ""
var _style_key: String = ""
var _rows: Dictionary = {}
var _who: Label
var _who_mark: TextureRect
var _head: Control
var _name_box: Control
var _name: Label
var _dice_words: Label
var _die_box: Control
var _die_view: Control = null
var _die_key: String = ""
var _die_token: String = ""
var _hp: Label
var _bar: Tag.HealthBar
## The block chip and the overlay it stands in, over the panel's top right corner.
var _over: Control
var _block: PanelContainer
var _block_label: Label
## The Block the chip last showed and whose it was, so a drop flashes it (`Tag.flash_chip`, N3,
## December 6, 2026), and how much the last drop took.
var _block_was: int = 0
var _block_of: String = ""
var block_dropped: int = 0
var _body: MarginContainer
var _list: VBoxContainer
## The phone's head (L3): the die as a small chip, the name, the bar while folded, the health,
## the block and the fold tab, on one line.
var _ph_row: HBoxContainer
var _die_chip: PanelContainer
var _die_chip_label: Label
var _ph_name: Label
var _ph_hp: Label
var _spine_bar: Tag.HealthBar
var _spine: PanelContainer
var _fold_key: Button
## A page kept for each creature it has read (December 5, 2026). The ledger turns to the creature
## acting and back to the target several times a turn, and every turn used to tear its rows down
## and build them again (seven milliseconds of script, and as much again laying the words out):
## now each creature keeps the list it was last given, and turning to it puts that list back. By
## creature id: {key, list, rows, dense, paged, page, parts, two_columns, phone_width, used}; a
## page whose key no longer holds (a move's words changed, the room it may stand in) is laid
## again in place. `_list` and `_rows` are the page being read, the only list in the tree: the
## others wait out of it, held by their books (so the panel's children are one creature's rows,
## as they always were), and are freed by `reset`, or with the panel.
var _books: Dictionary = {}
var _list_owner: String = ""
var _book_clock: int = 0
const BOOKS_MOST: int = 8
## The creature the key was last worked out for, as a copy (the fight's own dictionary is changed
## in place), and the room it was worked out with: told the same creature again, its words, its
## die and its rows are the same, and none of them is read off the rules again.
var _key_foe: Dictionary = {}
var _key_room: int = -1
## The rows were laid or turned to since they were last lit and ringed.
var _rows_fresh: bool = true
## The die in the head, one kept a creature as its page is: {key, view, token}.
var _die_kept: Dictionary = {}
## Folded to its spine (L4): the head alone, 28 points tall, the bar beside the name. The screen
## opens it again on a fight's first turn and when the target changes.
var folded: bool = false
## Which side of the room it stands on (the screen says): the fold tab points that way.
var on_right: bool = true
signal fold_changed(on: bool)

static func width() -> float:
	## The ledger's width: the phone's is 224 points (docs/PHONE_UI.md).
	return DeepUi.pt(224) if DeepUi.phone else WIDTH

static func _px(desk: float) -> float:
	return DeepUi.pt(desk * 0.5) if DeepUi.phone else desk

static func head_h() -> float:
	## The head's height: the desk's 104, the phone's 28 points (L3: one line, the name and the
	## health, the die a small chip; the fold tab a finger's least).
	return DeepUi.pt(28) if DeepUi.phone else HEAD_H

## The head while the rows are read one line a move (dense, or a die at a time): shorter, the
## name and the die smaller, so a Warden's rows keep the room.
const HEAD_COMPACT: float = 64.0
const NAME_COMPACT: int = 26
const CELL_COMPACT: float = 54.0
## The body's margins and the gap under the health while compact.
const BODY_Y_COMPACT: float = 10.0
const HEAD_GAP_COMPACT: int = 6
var _compact: bool = false

func _head_tall() -> float:
	if DeepUi.phone:
		return head_h()
	return HEAD_COMPACT if _compact else HEAD_H

func _cell() -> float:
	if DeepUi.phone:
		return die_cell()
	return CELL_COMPACT if _compact else DIE_CELL

func _set_compact(on: bool) -> void:
	## The head steps down (or back up) with the rows' mode.
	if on == _compact:
		return
	_compact = on
	_head.custom_minimum_size.y = _head_tall()
	_body.add_theme_constant_override("margin_top", int(_px(BODY_Y_COMPACT if on else BODY_Y)))
	_body.add_theme_constant_override("margin_bottom", int(_px(BODY_Y_COMPACT if on else BODY_Y)))
	(_body.get_node("Inner") as BoxContainer).add_theme_constant_override("separation", int(_px(HEAD_GAP_COMPACT if on else HEAD_GAP)))
	_name.add_theme_font_size_override(&"font_size", DeepUi.readable(NAME_COMPACT if on else NAME_SIZE))
	_name.set_meta(&"text_set", _name.get_theme_font_size(&"font_size"))
	_lay_head()
	queue_redraw()

static func die_cell() -> float:
	return DeepUi.pt(30) if DeepUi.phone else DIE_CELL

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = width()
	## The head's halftone is a tiled texture.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var box := DeepUi.vbox(self, 0)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	## The head: whose it is, the name, the die at its right; laid by hand (`_lay_head`).
	_head = Control.new()
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.custom_minimum_size.y = head_h()
	_head.clip_contents = false
	box.add_child(_head)
	var who_row := DeepUi.hbox(_head, int(_px(6)))
	who_row.name = "Who"
	who_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_who_mark = DeepUi.icon(who_row, "target", DeepUi.glyph_px(10) if DeepUi.phone else 14.0, DeepUi.INK)
	_who_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The head's mark, not a gem's pictograph: no "Distinct living enemies" tip (verify-b).
	_who_mark.tooltip_text = ""
	_who_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_who = DeepUi.small_label(who_row, "", DeepUi.INK, Color(0, 0, 0, 0), 10 if DeepUi.phone else 13)
	_who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## The name stands in a box as tall as its capitals: a name in capitals has nothing under its
	## baseline, and the face's descent would stand the head taller.
	_name_box = Control.new()
	_name_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.add_child(_name_box)
	_name = DeepUi.label(_name_box, "", 18 if DeepUi.phone else NAME_SIZE, DeepUi.INK)
	_name.add_theme_font_override("font", DeepUi.display_font())
	_name.uppercase = true
	DeepUi.name_look(_name, 18 if DeepUi.phone else NAME_SIZE, DeepUi.CORAL_TEXT)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	## Its die at the head's right, how many faces its dice have under it.
	_die_box = Control.new()
	_die_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.add_child(_die_box)
	_dice_words = DeepUi.label(_die_box, "", 10 if DeepUi.phone else 13, DeepUi.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_dice_words.add_theme_font_override("font", DeepUi.bold_font())
	if DeepUi.phone:
		_build_phone_head(who_row)
	_head.resized.connect(_lay_head)
	## The body: the health, then the rows.
	_body = MarginContainer.new()
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_body.add_theme_constant_override("margin_left", int(_px(BODY_LEFT)))
	_body.add_theme_constant_override("margin_right", int(_px(BODY_RIGHT)))
	_body.add_theme_constant_override("margin_top", int(DeepUi.pt(3)) if DeepUi.phone else int(_px(BODY_Y)))
	_body.add_theme_constant_override("margin_bottom", int(DeepUi.pt(4)) if DeepUi.phone else int(_px(BODY_Y)))
	box.add_child(_body)
	var inner := DeepUi.vbox(_body, int(DeepUi.pt(3)) if DeepUi.phone else int(_px(HEAD_GAP)))
	inner.name = "Inner"
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	var health := DeepUi.hbox(inner, int(_px(12)))
	health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar = Tag.HealthBar.new()
	_bar.thick = true
	_bar.custom_minimum_size.y = DeepUi.pt(4) if DeepUi.phone else _px(12)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health.add_child(_bar)
	_hp = DeepUi.label(health, "", 11 if DeepUi.phone else 16, DeepUi.PAPER)
	_hp.add_theme_font_override("font", DeepUi.bold_font())
	_hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## The phone's health number is on the head's line (L3).
	_hp.visible = not DeepUi.phone
	## The desk's rows sit flush, a hairline over each; the phone's keep its gap (LIST_GAP).
	_list = DeepUi.vbox(inner, int(LIST_GAP) if DeepUi.phone else 0)
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	## Its block straddles the panel's top edge at the right, as the chip on its tag does. A
	## PanelContainer stretches its direct children, so the chip stands in a plain overlay that
	## takes the content rect and lets the pointer through; the panel has no clip, so the
	## overhang draws.
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_over)
	_block = PanelContainer.new()
	_block.mouse_filter = Control.MOUSE_FILTER_PASS
	_block.add_theme_stylebox_override("panel", Tag.block_style())
	_over.add_child(_block)
	var chip_row := DeepUi.hbox(_block, int(_px(4)))
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shield := DeepUi.icon(chip_row, "shield", DeepUi.glyph_px(11) if DeepUi.phone else 15.0, DeepUi.INK)
	shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_block_label = DeepUi.label(chip_row, "", 11 if DeepUi.phone else 15, DeepUi.INK)
	_block_label.add_theme_font_override("font", DeepUi.bold_font())
	_block.visible = false
	Tips.attach(_block, func() -> Control: return Plates.words("Block", "Soaks %s damage before its health." % _block_label.text, "", DeepUi.BLOCK), {"tone": DeepUi.BLOCK})
	if DeepUi.phone and _ph_row != null:
		## The phone's block is a pill on the head's line, before the fold tab (L3).
		_over.remove_child(_block)
		_block.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_ph_row.add_child(_block)
		_ph_row.move_child(_block, _fold_key.get_index())
	resized.connect(_place_block)
	_over.resized.connect(_place_block)
	_style()
	visible = false

func _build_phone_head(who_row: Control) -> void:
	## The phone's head (L3): no "Your target" line (the field's colour says whose it is), the
	## die as a small chip, the name and the health on one line, and the fold tab (L4).
	who_row.visible = false
	_name_box.visible = false
	_die_box.visible = false
	_ph_row = DeepUi.hbox(_head, int(DeepUi.pt(4)))
	_ph_row.name = "PhoneHead"
	_ph_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_die_chip = PanelContainer.new()
	_die_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_die_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_die_chip.add_theme_stylebox_override("panel", DeepUi.chip_style(DeepUi.INK, 5.0, 0.0))
	_ph_row.add_child(_die_chip)
	_die_chip_label = DeepUi.label(_die_chip, "", 11, DeepUi.PAPER)
	_die_chip_label.add_theme_font_override("font", DeepUi.bold_font())
	_ph_name = DeepUi.label(_ph_row, "", 15, DeepUi.INK)
	_ph_name.name = "Name"
	_ph_name.add_theme_font_override("font", DeepUi.display_font())
	_ph_name.uppercase = true
	_ph_name.clip_text = true
	_ph_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_ph_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ph_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ph_name.custom_minimum_size.x = DeepUi.pt(40)
	## The spine's bar stands on an ink plate: its coral fill would vanish into the coral head.
	_spine = PanelContainer.new()
	_spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spine.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spine.add_theme_stylebox_override("panel", DeepUi.chip_style(DeepUi.INK, 3.0, DeepUi.pt(2)))
	_spine.visible = false
	_ph_row.add_child(_spine)
	_spine_bar = Tag.HealthBar.new()
	_spine_bar.custom_minimum_size = Vector2(DeepUi.pt(56), DeepUi.pt(5))
	_spine_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spine.add_child(_spine_bar)
	_ph_hp = DeepUi.label(_ph_row, "", 11, DeepUi.INK)
	_ph_hp.name = "Health"
	_ph_hp.add_theme_font_override("font", DeepUi.bold_font())
	_ph_hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## The tab that folds it (L4): a finger's least, the edge of the head.
	_fold_key = Button.new()
	_fold_key.name = "Fold"
	_fold_key.focus_mode = Control.FOCUS_NONE
	_fold_key.text = "›"
	DeepUi.set_text_size(_fold_key, 15)
	DeepUi.ledger_button(_fold_key, DeepUi.INK, Color(0, 0, 0, 0), 2)
	_fold_key.custom_minimum_size = Vector2(DeepUi.pt(DeepUi.FINGER_LEAST), DeepUi.pt(DeepUi.FINGER_LEAST))
	_fold_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fold_key.tooltip_text = ""
	_fold_key.pressed.connect(func() -> void: set_folded(not folded))
	_ph_row.add_child(_fold_key)

func set_folded(on: bool, quiet: bool = false) -> void:
	## Folds the phone's ledger to its spine (the head alone, its bar beside the name), or opens
	## it again. `quiet`: the screen opening it on its own (a new fight, a new target).
	if not DeepUi.phone or on == folded:
		return
	folded = on
	_body.visible = not on
	if _spine_bar != null:
		## The spine (L4): the name and the bar; the die chip, the health and the block wait
		## for it to open.
		_spine.visible = on
		_die_chip.visible = not on
		_ph_hp.visible = not on and not _bar_says_health()
		_block.visible = not on and int(foe.get("block", 0)) > 0 and not _bar_says_health()
	_sync_fold_key()
	custom_minimum_size.x = DeepUi.pt(200) if on else maxf(_phone_width, width())
	_fit_phone_name()
	reset_size()
	queue_redraw()
	if not quiet:
		fold_changed.emit(on)

func _bar_says_health() -> bool:
	## The phone's Warden or boss has its boss bar right over the ledger with its health and its
	## block on it (F1): the head leaves them out, as the list leaves out the traits the bar
	## carries, and the name has the line (UI audit, December 9, 2026: "THE MIRROR REG…" beside
	## the same "198 / 198" and block the bar showed just over it).
	return DeepUi.phone and bool(foe.get("warden", false))

func _fit_phone_name() -> void:
	## The phone head's name steps down from 15 points to the floor until the line holds it
	## whole beside the die chip, the health, the block and the tab; past that it is cut short.
	if _ph_row == null:
		return
	var gap: float = DeepUi.pt(4)
	var taken: float = _fold_key.custom_minimum_size.x + gap
	for part in [_die_chip, _spine, _block, _ph_hp]:
		if (part as Control).visible:
			taken += (part as Control).get_combined_minimum_size().x + gap
	var room: float = custom_minimum_size.x - _px(BODY_LEFT) + DeepUi.pt(2) - DeepUi.pt(4) - taken - _px(LEAN_PX)
	var face: Font = DeepUi.display_font()
	var asked: int = 15
	while asked > 12 and face.get_string_size(_ph_name.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x > room:
		asked -= 1
	DeepUi.set_text_size(_ph_name, asked)
	## Still too long at 12 points (THE HEARTROT beside "170 / 170" and its block): one column
	## widens for it, up to PHONE_NAMED, rather than cutting the name; past that it is cut.
	var need: float = face.get_string_size(_ph_name.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x + 4.0
	if need > room and not folded and not two_columns:
		_phone_width = maxf(custom_minimum_size.x, minf(custom_minimum_size.x + need - room, DeepUi.pt(PHONE_NAMED)))
		custom_minimum_size.x = _phone_width

func set_side(right: bool) -> void:
	## The screen placed it on this side: the fold tab points out toward that edge.
	if right == on_right:
		return
	on_right = right
	_sync_fold_key()

func _sync_fold_key() -> void:
	if _fold_key == null:
		return
	## Open, the tab points the way it folds (toward the screen's edge); folded, back out.
	var out: bool = on_right != folded
	_fold_key.text = "›" if out else "‹"

func _place_block() -> void:
	## Over the panel's top right corner, half out over its edge, in the overlay's own frame.
	if _block == null or _over == null or (DeepUi.phone and _ph_row != null):
		return
	_block.reset_size()
	_block.position = Vector2(size.x - _block.size.x - 10.0, -_block.size.y * 0.5 - 2.0) - _over.position

func _lay_head() -> void:
	## The head laid by hand: whose it is at its top left, the name under it (stepping down to
	## fit beside the die), the die at its right with its faces' count under it.
	if _head == null:
		return
	var w: float = _head.size.x
	var left: float = _px(BODY_LEFT)
	var right: float = _px(BODY_RIGHT)
	if _ph_row != null:
		## The phone's head is one line (L3), the fold tab at its right end.
		_ph_row.position = Vector2(left - DeepUi.pt(2), 0.0)
		_ph_row.size = Vector2(maxf(40.0, w - left + DeepUi.pt(2) - DeepUi.pt(4)), _head_tall())
		return
	var who_row: Control = _head.get_node("Who")
	who_row.reset_size()
	who_row.position = Vector2(left, _px(10 if _compact else 14))
	## The die alone at the head's right, as tall as the head lets it stand: no "d6 · 6 faces"
	## under it (the owner, December 10, 2026, F-P5: "we could actually remove the dice words
	## entirely, they are not really needed"). Compact (a Warden's dense rows), it had stood
	## about 22 pixels tall over its words; it takes the head's height now.
	_dice_words.visible = false
	## (A die view draws its solid at about two thirds of its cell: the cell runs a little past
	## the compact head so the solid stands as tall as the head's lines, and the room the name
	## gives up is the solid's, not the cell's empty edge.)
	var cell: float = _head_tall() - _px(4) if not _compact else _head_tall() + _px(14)
	var die_w: float = roundf(cell * 0.8)
	_die_box.size = Vector2(die_w, _head_tall())
	_die_box.position = Vector2(w - right - die_w, 0.0)
	if _die_view != null and is_instance_valid(_die_view):
		_die_view.size = Vector2(cell, cell)
		_die_view.position = Vector2(roundf((die_w - cell) * 0.5), roundf((_head_tall() - cell) * 0.5))
	var name_top: float = who_row.position.y + who_row.size.y + _px(6)
	_name_box.position = Vector2(left, name_top)
	_name_box.size = Vector2(maxf(40.0, w - left - right - die_w - _px(10)), _head_tall() - name_top - _px(6))
	_fit_name()

func _fit_name() -> void:
	## The name across its box. A long name steps down a size at a time until it fits (never
	## under NAME_LEAST, past which it is cut short), standing on the same baseline.
	if _name == null or _name_box == null:
		return
	var room: float = _name_box.size.x - float(_name.get_theme_constant(&"shadow_offset_x")) - 4.0
	var face: Font = DeepUi.display_font()
	var biggest: int = DeepUi.readable(18 if DeepUi.phone else (NAME_COMPACT if _compact else NAME_SIZE))
	var px: int = biggest
	var least: int = DeepUi.readable(12 if DeepUi.phone else NAME_LEAST)
	while px > least and room > 1.0 and face.get_string_size(_name.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	if px != _name.get_theme_font_size(&"font_size"):
		_name.add_theme_font_size_override(&"font_size", px)
		_name.set_meta(&"text_set", px)
	## On the head's lower part, its baseline where the biggest size would stand it.
	var baseline: float = minf(_name_box.size.y, face.get_ascent(biggest) - float(biggest) * NAME_TRIM)
	_name.position = Vector2(0.0, roundf(baseline - face.get_ascent(px) + float(px) * NAME_TRIM - float(biggest) * NAME_TRIM))
	_name.size = Vector2(maxf(0.0, _name_box.size.x), _name.get_combined_minimum_size().y)

func _process(_delta: float) -> void:
	## Rich text is measured at no width until its row is laid out, and stands the ledger tall
	## for that frame: once the words have their width, it shrinks back to what they need.
	if visible and size.y > get_combined_minimum_size().y + 0.5:
		reset_size()

func reset() -> void:
	enemy_id = ""
	foe = {}
	lit = ""
	shown_move = ""
	_key = ""
	_block_of = ""
	_block_was = 0
	_drop_books()
	## The next fight's first reading stands it afresh, away from the creature it reads (F-P4).
	if has_meta("placed"):
		remove_meta("placed")
	if has_meta("placing_since"):
		remove_meta("placing_since")
	visible = false

func _drop_books() -> void:
	## Every creature's kept page and die go (the fight is over, or another has begun: its
	## creatures' ids start again). The list being read stays, empty, for the next one.
	for id in _books:
		var list: Variant = _books[id].get("list", null)
		if list is Node and is_instance_valid(list) and list != _list:
			_free_list(list)
	_books.clear()
	_list_owner = ""
	_rows = {}
	_parts = []
	if _list != null and is_instance_valid(_list):
		DeepUi.clear(_list)
	_key_foe = {}
	_key_room = -1
	_rows_fresh = true
	for id in _die_kept:
		var view: Variant = _die_kept[id].get("view", null)
		if view is Node and is_instance_valid(view):
			(view as Node).queue_free()
	_die_kept.clear()
	_die_view = null
	_die_key = ""
	_die_token = ""

func show_enemy(unit: Dictionary, _turn: int = 0) -> void:
	## The ledger on one creature, as your target.
	show_foe(unit, {}, "target", "")

func show_foe(unit: Dictionary, _battle: Dictionary, whose: String, lit_move: String) -> void:
	if enemy_id != str(unit.get("id", "")):
		page = 0
	## The same creature as it was last told (`_key_foe`): what is read off the rules for it (how
	## many faces its dice have, the die in the head, the key its rows are laid by) is as it was.
	var same: bool = not _key_foe.is_empty() and unit == _key_foe
	foe = unit
	enemy_id = str(unit.get("id", ""))
	who = whose if WHO.has(whose) else "target"
	visible = true
	_who.text = str(WHO[who][0]).to_upper()
	DockLook.set_ink(_who, &"font_color", WHO[who][1])
	_who_mark.texture = GemIcons.texture(str(WHO_GLYPH[who]), GemIcons.baked_size(_who_mark.custom_minimum_size.x))
	_who_mark.modulate = WHO[who][1]
	_name.text = str(foe.get("name", "")).to_upper()
	## On the coral head ink over a pale coral; on the slate head (the one looked at) paper over
	## the foe's coral. A Warden's name is the same: the head says what it is.
	var on_slate: bool = who == "looking"
	DockLook.set_ink(_name, &"font_color", DeepUi.PAPER if on_slate else DeepUi.INK)
	DockLook.set_ink(_name, &"font_shadow_color", FOE if on_slate else DeepUi.CORAL_TEXT)
	if not same:
		_dice_words.text = Look.dice_words(foe)
	DockLook.set_ink(_dice_words, &"font_color", DeepUi.MUTED if on_slate else DeepUi.INK)
	if _ph_row != null:
		_ph_name.text = str(foe.get("name", ""))
		DockLook.set_ink(_ph_name, &"font_color", DeepUi.PAPER if on_slate else DeepUi.INK)
		DockLook.set_ink(_ph_hp, &"font_color", DeepUi.PAPER if on_slate else DeepUi.INK)
		if not same:
			_die_chip_label.text = die_chip_words(foe)
	if not same or (_die_view != null and not is_instance_valid(_die_view)):
		_sync_die()
	_lay_head()
	var max_hp: int = maxi(1, int(foe.get("max_hp", 1)))
	var hp: int = maxi(0, int(foe.get("hp", 0)))
	var block: int = int(foe.get("block", 0))
	_bar.show_health(float(hp) / float(max_hp), "", clampf(float(block) / float(max_hp), 0.0, 0.4))
	_hp.text = "%s / %s" % [DeepUi.number(hp), DeepUi.number(max_hp)]
	if _ph_row != null:
		## The phone's head is one line: a count past a hundred thousand is written short (877k),
		## as the slab's is (UI audit, December 9, 2026: "876543 / 987654" left "QUARTZ" of the name).
		_ph_hp.text = "%s / %s" % [VitalsRing.short(hp), VitalsRing.short(max_hp)]
		_ph_hp.visible = not folded and not _bar_says_health()
		_spine_bar.show_health(float(hp) / float(max_hp), "", clampf(float(block) / float(max_hp), 0.0, 0.4))
	## The same creature's Block dropping: its chip flashes as it drops, as the one on its tag does
	## (the phone's target shows its tag as a bar alone while the ledger reads it).
	if _block_of == enemy_id and _block_was > 0 and block < _block_was:
		block_dropped = _block_was - block
		Tag.flash_chip(_block, self, block <= 0)
	_block_of = enemy_id
	_block_was = block
	_block.visible = block > 0 and not folded and not _bar_says_health()
	_block_label.text = VitalsRing.short(block) if _ph_row != null else DeepUi.number(block)
	_place_block()
	var key: String = _key
	if not same or roundi(max_height) != _key_room:
		key = "%s|%s|%s|%s|%d" % [enemy_id, str(Look.groups(foe)), str(Look.moves(foe).map(func(m: Dictionary) -> String: return str(m.get("name", "")) + Look.text(foe, m))),
			str(Look.traits(foe).map(func(c: Dictionary) -> String: return str(c.get("key", "")))), roundi(max_height)]
		## Copied once its moves have been read: reading them leaves a note of them on the creature.
		_key_foe = unit.duplicate(true)
		_key_room = roundi(max_height)
	if key != _key:
		_key = key
		_open()
	## The rows already wear what they were last lit and ringed with, unless they were laid or
	## turned to since (a die at a time, a lit move on another die still turns the ledger to it).
	if _rows_fresh or lit_move != lit or (paged and not lit_move.is_empty() and not _rows.has(lit_move)):
		set_lit(lit_move)
	var landed: String = _landed_move()
	if _rows_fresh or landed != shown_move:
		set_shown(landed)
	_rows_fresh = false
	_dress_deadly()
	_fit_phone_name()
	_style()
	reset_size()

# --- deadly-face marks (L, docs/ODDITIES_DEC14.md) -----------------------------------------------

## The reader's marks on every creature ({creature id: {move: mark}}, `DeadlyMarks`): the rows of
## the one read wear theirs, laid again whenever its rows are.
var deadly: Dictionary = {}

func set_deadly(marks: Dictionary) -> void:
	deadly = marks
	_dress_deadly()

func _dress_deadly() -> void:
	var mine: Dictionary = deadly.get(enemy_id, {})
	for name in _rows:
		DeadlyMarks.dress_row(_rows[name], mine.get(str(name), {}))

func _open() -> void:
	## Turns the ledger to the creature it now reads: the page kept for it (`_books`) while that
	## still holds, shown as it was left; otherwise its rows are laid, in a list of its own.
	var book: Variant = _books.get(enemy_id, null)
	var kept: bool = book != null and book.get("list", null) is Node and is_instance_valid(book.list)
	if kept and str(book.key) == _key and (not bool(book.paged) or int(book.page) == page):
		_show_list(book.list)
		_list_owner = enemy_id
		_rows = book.rows
		dense = bool(book.dense)
		paged = bool(book.paged)
		page = int(book.page)
		_parts = book.parts
		two_columns = bool(book.two_columns)
		_rows_fresh = true
		if DeepUi.phone:
			_phone_width = float(book.phone_width)
			if not folded:
				custom_minimum_size.x = _phone_width
		else:
			_set_compact(dense)
		_book_clock += 1
		book.used = _book_clock
		return
	if kept:
		## Its own page, out of date: laid again in place.
		_show_list(book.list)
	elif not _list_owner.is_empty():
		## Another creature's page is up: this one gets a list of its own, where the first stands.
		var inner: Node = _body.get_node("Inner")
		var list := DeepUi.vbox(inner, int(LIST_GAP) if DeepUi.phone else 0)
		list.mouse_filter = Control.MOUSE_FILTER_PASS
		_show_list(list)
	_list_owner = enemy_id
	_rows = {}
	_build()

func _show_list(list: VBoxContainer) -> void:
	## The list being read stands in the body; the one it takes the place of waits out of the
	## tree, held by its book.
	var inner: Node = _body.get_node("Inner")
	if _list != list and _list != null and is_instance_valid(_list) and _list.get_parent() == inner:
		inner.remove_child(_list)
	_list = list
	if _list.get_parent() == null:
		inner.add_child(_list)

static func _free_list(list: Node) -> void:
	if list.get_parent() != null:
		list.get_parent().remove_child(list)
	list.queue_free()

func _notification(what: int) -> void:
	## The pages waiting out of the tree go with the panel.
	if what == NOTIFICATION_PREDELETE:
		for id in _books:
			var list: Variant = _books[id].get("list", null)
			if list is Node and is_instance_valid(list) and (list as Node).get_parent() == null:
				(list as Node).free()

func _keep_book() -> void:
	## The rows just laid are this creature's page from now (`_books`); past BOOKS_MOST creatures,
	## the page read longest ago goes. They wear their deadly-face marks from the start.
	_dress_deadly()
	if enemy_id.is_empty() or _list_owner != enemy_id:
		return
	_rows_fresh = true
	_book_clock += 1
	_books[enemy_id] = {"key": _key, "list": _list, "rows": _rows, "dense": dense, "paged": paged, "page": page, "parts": _parts,
		"two_columns": two_columns, "phone_width": _phone_width, "used": _book_clock}
	while _books.size() > BOOKS_MOST:
		var oldest: String = ""
		for id in _books:
			if str(id) != enemy_id and (oldest.is_empty() or int(_books[id].used) < int(_books[oldest].used)):
				oldest = str(id)
		if oldest.is_empty():
			break
		var gone: Variant = _books[oldest].get("list", null)
		if gone is Node and is_instance_valid(gone) and gone != _list:
			_free_list(gone)
		_books.erase(oldest)

func _landed_move() -> String:
	## The move its first die shows now: the face it last landed on, kept through the party's
	## turn after it acts; none before its first throw.
	var hand: Array = foe.get("hand", []) if bool(foe.get("acting", false)) or str(foe.get("beat", "")) == "done" else []
	for roll in hand:
		if roll is Dictionary and not str(roll.get("move", "")).is_empty():
			return str(roll.move)
	return ""

func _sync_die() -> void:
	## The die at the head's right, a still picture of the face it shows now (its rest face
	## before its first throw). Rebuilt only when the die changes; each creature keeps its own
	## (`_die_kept`), so turning the ledger from one to another shows a die already made.
	var dice: Array = Look.face_dice(foe)
	if dice.is_empty() or DeepUi.headless() or _ph_row != null:
		if _die_view != null and is_instance_valid(_die_view):
			_die_view.visible = false
		_die_view = null
		_die_key = ""
		return
	var die: Dictionary = dice[0].die
	var key: String = "%s|%s|%s" % [str(die.get("id", "")), str(die.get("shape", "")), ",".join(die.get("faces", []).map(func(f: Variant) -> String: return str(f.get("move", "")) if f is Dictionary else ""))]
	var kept: Variant = _die_kept.get(enemy_id, null)
	if kept == null or str(kept.key) != key or not (kept.view is Node and is_instance_valid(kept.view)):
		if kept != null and kept.view is Node and is_instance_valid(kept.view):
			if _die_view == kept.view:
				_die_view = null
			(kept.view as Node).queue_free()
		var view: Control = load("res://view/dice/dice_view.gd").new()
		view.set("live", false)
		view.set("tilt", true)
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_die_box.add_child(view)
		kept = {"key": key, "view": view, "token": ""}
		_die_kept[enemy_id] = kept
	if _die_view != kept.view:
		if _die_view != null and is_instance_valid(_die_view):
			_die_view.visible = false
		_die_view = kept.view
		_die_view.visible = true
	_die_key = key
	_die_token = str(kept.token)
	var roll: Dictionary = {}
	var hand: Array = foe.get("hand", []) if bool(foe.get("acting", false)) or str(foe.get("beat", "")) == "done" else []
	for thrown in hand:
		if str(thrown.get("die_id", "")) == str(die.get("id", "")):
			roll = thrown
	if roll.is_empty():
		roll = Tag.rest_roll(die)
	var token: String = "%s#%s#%s" % [str(roll.get("die_id", "")), str(roll.get("face", -1)), str(roll.get("turn_tag", ""))]
	if token != _die_token:
		_die_token = token
		kept.token = token
		_die_view.call("configure", die, roll, false, false, Look.ink("attack"))
		_die_view.call("settle_immediately")

func _style() -> void:
	## The panel is drawn (`_draw`); its box keeps no margins: the head runs to its top edge.
	var key: String = who
	if key == _style_key:
		return
	_style_key = key
	var style := StyleBoxEmpty.new()
	add_theme_stylebox_override("panel", style)
	queue_redraw()

func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var lean: float = _px(LEAN_PX)
	var shape := PackedVector2Array([Vector2(lean, 0), Vector2(size.x, 0), Vector2(size.x - lean, size.y), Vector2(0, size.y)])
	var depth: float = _px(SHADOW_PX)
	var shadow := PackedVector2Array()
	for point in shape:
		shadow.append(point + Vector2(depth, depth))
	## Its hard shadow: the foe's coral in shade; the colour of a blow while it acts.
	draw_colored_polygon(shadow, DeepUi.GOLD_SHADOW if who == "acting" else DeepUi.CORAL_SHADOW)
	draw_colored_polygon(shape, FILL)
	## The head's field, its left edge leaning with the plate's, halftone dots over it.
	var tall: float = minf(_head_tall(), size.y)
	var cut: float = lean * tall / size.y
	var field := PackedVector2Array([Vector2(lean, 0), Vector2(size.x, 0), Vector2(size.x - cut, tall), Vector2(lean - cut, tall)])
	draw_colored_polygon(field, WHO_FIELD.get(who, DeepUi.CORAL))
	var uvs := PackedVector2Array()
	for point in field:
		uvs.append(point / 16.0)
	draw_polygon(field, PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.5)]), uvs, DeepUi.halftone())

func set_lit(move_name: String) -> void:
	## The row of the face that has just landed is lit; the rest are not. Read a die at a time,
	## the ledger turns to the die that face is on.
	lit = move_name
	if paged and not move_name.is_empty() and not _rows.has(move_name) and DeepUi.phone:
		## The phone's pages are a die's parts: the one that holds the move.
		for at in range(_parts.size()):
			if _parts[at].items.any(func(item: Dictionary) -> bool: return str(item.get("name", "")) == move_name):
				page = at
				_build()
				break
	elif paged and not move_name.is_empty() and not _rows.has(move_name):
		var groups: Array = Look.groups(foe)
		for at in range(groups.size()):
			if groups[at].moves.any(func(m: Dictionary) -> bool: return str(m.move) == move_name):
				page = at
				_build()
				break
	for name in _rows:
		Look.set_lit(_rows[name], str(name) == move_name and not move_name.is_empty())
		(_rows[name] as Control).queue_redraw()

func set_shown(move_name: String) -> void:
	## The face its die shows now is ringed in its row (the mockup's rolled face), none before
	## its first throw.
	shown_move = move_name
	for name in _rows:
		Look.set_shown(_rows[name], str(name) == move_name and not move_name.is_empty())

func row_for(move_name: String) -> Control:
	return _rows.get(move_name, null)

func rows() -> Dictionary:
	return _rows

# --- the rows ------------------------------------------------------------------------------------

## The three ways the rows are laid, roomiest first: the name over the words; one line a move;
## one line a move, a die at a time (a Warden with three dice read at a small window's text).
const ROOMY: int = 0
const DENSE: int = 1
const PAGED: int = 2
## A die at a time: which (on the phone, which of `_parts`).
var page: int = 0
var paged: bool = false

func _build() -> void:
	var groups: Array = Look.groups(foe)
	var room: float = max_height - 6.0
	var mode: int = ROOMY
	if DeepUi.phone:
		_build_phone(groups, room)
		_keep_book()
		return
	if _estimate(ROOMY) > room:
		mode = DENSE if _estimate(DENSE) <= room or groups.size() < 2 else PAGED
	dense = mode != ROOMY
	paged = mode == PAGED
	_set_compact(dense)
	page = clampi(page, 0, maxi(0, groups.size() - 1))
	DeepUi.clear(_list)
	_rows.clear()
	if paged:
		_tabs(groups)
	for at in range(groups.size()):
		if paged and at != page:
			continue
		var group: Dictionary = groups[at]
		if groups.size() > 1 and not paged:
			var sub := DeepUi.small_label(_list, _group_words(group), DeepUi.DIM, Color(0, 0, 0, 0), 11)
			sub.custom_minimum_size.y = sub.get_combined_minimum_size().y + 6.0
			sub.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		for entry in group.moves:
			var move: Dictionary = Look.move_of(foe, str(entry.move))
			if move.is_empty():
				move = {"name": str(entry.move), "mark": str(entry.mark), "kind": str(entry.kind)}
			_rows[str(entry.move)] = Look.poster_row(_list, foe, move, int(entry.count), "", dense, false, INNER)
	for move in Look.matches(foe):
		_rows[str(move.get("name", ""))] = Look.poster_row(_list, foe, move, 0, Look.match_note(move), dense, false, INNER)
	for extra in Look.extras(foe):
		var move: Dictionary = extra.move
		_rows[str(move.get("name", ""))] = Look.poster_row(_list, foe, move, 0, str(extra.note), dense, false, INNER)
	var traits: Array = Look.traits(foe)
	if not traits.is_empty():
		var rule := DeepUi.rule(_list, DeepUi.SLATE_HI)
		rule.custom_minimum_size.y = 1
		var gap := Control.new()
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gap.custom_minimum_size.y = 6
		_list.add_child(gap)
		for chip in traits:
			Look.trait_row(_list, foe, chip, dense, INNER)
	if not lit.is_empty():
		for name in _rows:
			Look.set_lit(_rows[name], str(name) == lit)
	_keep_book()

# --- the phone's list ----------------------------------------------------------------------------

## The phone's ledger (the phone pass, December 3, 2026; build/mobile_pass L1, L2): one row a
## move, about 18 points: its mark, its name, its number ("Pound 6") or a short tag for what is
## not a number ("Drag Under · Stun"), its faces as small faces at the right; its whole words on
## a finger held on it, as a keyword's are. Every die at once, a thin header over each, in one
## list; the matches and the called moves after them; the traits as chips under the list. No
## pages and no die tabs: a creature whose list stands taller than the room is read in two
## columns, the ledger widened to `PHONE_WIDE` points.
var _parts: Array = []
## The gap between the list's rows (its separation), canvas pixels.
const LIST_GAP: float = 2.0
## The phone's ledger, one column and two.
const PHONE_ONE: float = 224.0
const PHONE_WIDE: float = 312.0
## The most one column widens to for a long name (past it the name is cut short).
const PHONE_NAMED: float = 256.0
## The gap between the two columns, points.
const COLUMN_GAP: float = 10.0
var _phone_width: float = 0.0
## Whether the phone's list is in two columns now (tests, pictures).
var two_columns: bool = false

## A move's short tag for an effect that is not a plain number: the word the rules use for it.
const TAG_WORDS: Dictionary = {"stun": "Stun", "poison": "Poison", "poison_tick": "Poison", "burn": "Burn", "curse": "Curse", "dulled": "Dulled",
	"festering": "Festering", "scorched": "Scorched", "marked": "Mark", "strength": "Strength", "steal_gold": "Steals gold", "gold": "Gold",
	"summon": "Summons", "retain": "Keeps block", "burrow": "Burrows", "reflect": "Reflects", "spikes": "Spikes", "die_steal": "Breaks a die",
	"etch": "Etches a face", "grow_die": "Grows a die", "grow_faces": "Grows faces", "max_hp": "Max health", "swell": "Swells", "flee": "Flees",
	"grip_die": "Grips a die", "die_lock": "Locks a die", "grind_die": "Grinds a die", "downgrade_die": "Shrinks a die", "break_die": "Breaks a die",
	"absorb_color": "Drinks a color", "remove_block": "Breaks block", "break_gem": "Breaks a gem", "empower_next": "Empowers", "hold_gem": "Holds a gem",
	"fog": "Clouded", "bury_socket": "Buries a socket", "dice_dread": "Dread", "charge": "Charges", "purge": "Purges", "cleanse": "Cleanses",
	"blank_face": "Blanks a face", "blank_next": "Blanks", "exhibit": "Exhibits", "end_action": "Ends its action", "morph": "Changes",
	"swap_gems": "Swaps gems", "cling": "Clings", "roll_again": "Throws again", "mirror": "Mirrors", "regeneration": "Regenerates"}
## What a trait a move pins on the creature for a turn does, as a short tag (its name is often
## the move's own: the Drill's Roller pins Roller).
const PIN_WORDS: Dictionary = {"roll_for_you": "Throws your dice", "gift_rerolls": "Extra reroll", "reroll_all": "Rerolls all",
	"backlash": "Gems cost health", "resonance_damp": "Less Resonance", "taunt": "Pulls your gems"}
## The effects whose amount the row says as its number: the mark says what the number is.
const PLAIN: Array = ["damage", "block", "heal"]

static func die_chip_words(unit: Dictionary) -> String:
	## The head's die chip (L3): "d8", "d6 ×2", "3 dice".
	var dice: Array = Look.face_dice(unit).map(func(e: Dictionary) -> Dictionary: return e.die)
	if dice.is_empty():
		return ""
	var shapes: Dictionary = {}
	for die in dice:
		shapes[str(die.get("shape", "D6"))] = true
	var shape: String = str(dice[0].get("shape", "D6")).to_lower()
	if dice.size() == 1:
		return shape
	if shapes.size() == 1:
		return "%s ×%d" % [shape, dice.size()]
	return "%d dice" % dice.size()

static func tag_parts(unit: Dictionary, move: Dictionary) -> Dictionary:
	## What a phone row says after the move's name (L1): {number: "6" or "3×3" (its first plain
	## blow, block or healing), words: ["Stun", "Poison 3"]} for the rest, at most two of them.
	var out: Dictionary = {"number": "", "words": []}
	if move.is_empty():
		return out
	var shown: Array = DeepCreatures.display_moves(unit, [move])
	var effects: Array = shown[0].get("effects", []) if not shown.is_empty() else []
	var name: String = str(move.get("name", "")).to_lower()
	for effect in effects:
		if not effect is Dictionary:
			continue
		var kind: String = str(effect.get("kind", ""))
		var amount: int = DeepRules.amount(effect.get("amount", 0), {"unit": unit}) if effect.has("amount") and kind in Look.NUMBERED else 0
		if kind == "pin_trait":
			var pinned: Array = Tag.PINNED.get(str(effect.get("trait", "")), [])
			var word: String = str(PIN_WORDS.get(str(effect.get("trait", "")), str(pinned[1]) if pinned.size() > 1 else str(effect.get("trait", "")).capitalize()))
			if word.to_lower() != name and not out.words.has(word):
				out.words.append(word)
		elif kind in PLAIN and amount > 0 and str(out.number).is_empty() and (kind != "damage" or str(effect.get("target", "heroes")) != "self"):
			var said: String = DeepUi.number(amount)
			var repeat: Variant = effect.get("repeat", 1)
			if repeat is int and int(repeat) > 1:
				said = "%s×%d" % [said, int(repeat)]
			out.number = said
		elif TAG_WORDS.has(kind):
			## A share reads as one (a reflection, an empowered blow, a thief's cut), as the tag's pill does.
			var share: bool = kind in ["reflect", "empower_next"] or (kind == "steal_gold" and bool(effect.get("pct", false)))
			var word: String = str(TAG_WORDS[kind]) + (" %s%s" % [DeepUi.number(amount), "%" if share else ""] if amount > 0 else "")
			if word.to_lower() != name and not out.words.has(word):
				out.words.append(word)
		if out.words.size() >= 2:
			break
	return out

func _build_phone(groups: Array, room: float) -> void:
	## Every die at once in one list (L1, L2); in two columns where one would stand taller than
	## the room.
	_parts = []
	paged = false
	dense = true
	page = 0
	DeepUi.clear(_list)
	_rows.clear()
	var items: Array = _phone_items(groups)
	## A Warden's or a boss's traits ride its boss bar on the phone (F1): not said twice.
	var traits: Array = [] if bool(foe.get("warden", false)) else Look.traits(foe)
	var head: float = _phone_head_h()
	var one_inner: float = DeepUi.pt(PHONE_ONE) - _px(BODY_LEFT) - _px(BODY_RIGHT)
	var wide_inner: float = DeepUi.pt(PHONE_WIDE) - _px(BODY_LEFT) - _px(BODY_RIGHT)
	two_columns = head + _items_h(items) + _traits_h(traits, one_inner) > room and items.size() > 1
	_phone_width = DeepUi.pt(PHONE_WIDE if two_columns else PHONE_ONE)
	if not folded:
		custom_minimum_size.x = _phone_width
	if two_columns:
		var split: int = _split_at(items)
		var columns := DeepUi.hbox(_list, int(DeepUi.pt(COLUMN_GAP)))
		columns.name = "Columns"
		columns.mouse_filter = Control.MOUSE_FILTER_PASS
		var across: float = (wide_inner - DeepUi.pt(COLUMN_GAP)) * 0.5
		for half in [items.slice(0, split), items.slice(split)]:
			var column := DeepUi.vbox(columns, int(LIST_GAP))
			column.mouse_filter = Control.MOUSE_FILTER_PASS
			column.custom_minimum_size.x = across
			column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			_phone_list(column, half, across)
	else:
		_phone_list(_list, items, one_inner)
	if not traits.is_empty():
		_trait_chips(_list, traits)
	if not lit.is_empty():
		for name in _rows:
			Look.set_lit(_rows[name], str(name) == lit)

func _phone_list(parent: Control, items: Array, across: float) -> void:
	for item in items:
		if str(item.kind) == "die":
			_die_header(parent, item.group)
		else:
			_rows[str(item.name)] = _phone_row(parent, item.move, int(item.pips), str(item.note), across)

func _split_at(items: Array) -> int:
	## Where the list breaks into its second column: as even as the heights allow, at a die's
	## header where one is nearly as even (a die's moves under their own header).
	var total: float = _items_h(items)
	var best: int = 1
	var best_tall: float = INF
	for at in range(1, items.size()):
		var tall: float = maxf(_items_h(items.slice(0, at)), _items_h(items.slice(at)))
		if tall < best_tall - 0.5:
			best_tall = tall
			best = at
	var slack: float = _phone_line_h()
	for at in range(1, items.size()):
		if str(items[at].kind) == "die" and maxf(_items_h(items.slice(0, at)), _items_h(items.slice(at))) <= best_tall + slack:
			return at
	## Never a header left at the foot of the first column.
	if best > 0 and str(items[best - 1].kind) == "die":
		best -= 1
	return clampi(best, 1, maxi(1, items.size() - 1)) if total > 0.0 else 1

func _phone_items(groups: Array) -> Array:
	## What the phone's list holds, in order, each with how tall it stands: a die's header (more
	## than one die) and its moves, every die; then the moves no face carries (the matches, the
	## called moves).
	var items: Array = []
	var line: float = _phone_line_h()
	for at in range(groups.size()):
		var group: Dictionary = groups[at]
		if groups.size() > 1:
			items.append({"kind": "die", "group": group, "h": _header_h()})
		for entry in group.moves:
			var move: Dictionary = Look.move_of(foe, str(entry.move))
			if move.is_empty():
				move = {"name": str(entry.move), "mark": str(entry.mark), "kind": str(entry.kind)}
			items.append({"kind": "move", "name": str(entry.move), "move": move, "pips": int(entry.count), "note": "", "h": line})
	for move in Look.matches(foe):
		items.append({"kind": "move", "name": str(move.get("name", "")), "move": move, "pips": 0, "note": Look.match_note(move), "h": line})
	for extra in Look.extras(foe):
		var move: Dictionary = extra.move
		items.append({"kind": "move", "name": str(move.get("name", "")), "move": move, "pips": 0, "note": str(extra.note), "h": line})
	return items

func _items_h(items: Array) -> float:
	## How tall these items stand in a column: each and the gaps between them.
	if items.is_empty():
		return 0.0
	var tall: float = LIST_GAP * float(items.size() - 1)
	for item in items:
		tall += float(item.h)
	return tall

func _phone_line_h() -> float:
	## A move's row (`_phone_row`): its line (the name at 12 points, the mark, the faces) and the
	## row's margins (`Look.poster_style`, 3 and 3).
	return maxf(DeepUi.pt(12), _label_h(DeepUi.bold_font(), DeepUi.readable(12))) + 6.0

func _header_h() -> float:
	return _label_h(DeepUi.bold_font(), DeepUi.readable(11)) + DeepUi.pt(2)

func _phone_head_h() -> float:
	## The head, the body's margins, the bar and the gap under it.
	return head_h() + DeepUi.pt(3) + DeepUi.pt(4) + _bar.get_combined_minimum_size().y + DeepUi.pt(3)

func _traits_h(traits: Array, across: float) -> float:
	## The traits' chips (`_trait_chips`) wrapped at `across`: their rows and the gap over them.
	if traits.is_empty():
		return 0.0
	var size: int = DeepUi.readable(11)
	var chip_h: float = _label_h(DeepUi.bold_font(), size) + 4.0
	var gap: float = DeepUi.pt(3)
	var rows: int = 1
	var run: float = 0.0
	for chip in traits:
		var wide: float = DeepUi.bold_font().get_string_size(str(chip.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + DeepUi.glyph_px(11) + DeepUi.pt(3) + float(DeepUi.gap_px(5.0) + DeepUi.gap_px(7.0))
		if run > 0.0 and run + gap + wide > across:
			rows += 1
			run = 0.0
		run += (gap if run > 0.0 else 0.0) + wide
	return LIST_GAP + DeepUi.pt(3) + float(rows) * chip_h + float(rows - 1) * gap

func _die_header(parent: Control, group: Dictionary) -> void:
	## A die's thin header in the one list (L2): its name and shape in small capitals over a
	## hairline.
	var sub := DeepUi.label(parent, _group_words(group).to_upper(), 11, DeepUi.MUTED)
	sub.name = "DieHeader"
	sub.set_meta("die_header", true)
	sub.add_theme_font_override("font", DeepUi.bold_font())
	sub.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sub.custom_minimum_size.y = _header_h()

func _phone_row(parent: Control, move: Dictionary, pips: int, note: String, across: float) -> PanelContainer:
	## One move on one line (L1): its mark in its kind's ink, its name, its number or short tag,
	## its faces at the right (or when it comes, for a move no face carries). A finger held on it
	## brings up its whole words over the finger, as a keyword's.
	var kind: String = Look.kind_of(move)
	var box := PanelContainer.new()
	box.name = "Move"
	box.set_meta("phone_row", true)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_stylebox_override("panel", Look.poster_style(kind, false, true))
	box.set_meta("move", str(move.get("name", "")))
	box.set_meta("kind", kind)
	box.set_meta("dense", true)
	box.set_meta("idle", Color(0, 0, 0, 0))
	box.set_meta("poster", true)
	box.draw.connect(func() -> void: Look.poster_paint(box))
	parent.add_child(box)
	var line := DeepUi.hbox(box, int(DeepUi.pt(3)))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint: Color = DeepUi.DANGER if kind == "attack" else Look.ink(kind)
	var marked := Look.mark(line, str(move.get("mark", "")), DeepUi.pt(11), tint)
	marked.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var named := DeepUi.label(line, str(move.get("name", "")), 12, DeepUi.PAPER if kind != "dud" else Look.INK.dud)
	named.name = "Name"
	named.add_theme_font_override("font", DeepUi.bold_font())
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var said: Dictionary = tag_parts(foe, move)
	## A move no face carries says when it comes instead of its tag.
	if not note.is_empty():
		said.words = []
	if not str(said.number).is_empty():
		var number := DeepUi.label(line, str(said.number), 12, tint)
		number.name = "Number"
		number.add_theme_font_override("font", DeepUi.bold_font())
		number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## What is not a number, as its short tag; cut short with an ellipsis if the row runs out.
	var tag := DeepUi.label(line, "· " + " · ".join(said.words) if not said.words.is_empty() else "", 11, DeepUi.MUTED)
	tag.name = "Tag"
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.clip_text = true
	tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tag.custom_minimum_size.x = DeepUi.pt(4)
	## Cut, it always ends in the ellipsis (December 5, 2026: Godot drops the ellipsis when fewer
	## than six letters would stand before it, and a boss's two columns read "Call the Rats ·
	## Summo"): at a word where its first word stands whole, else wherever it runs out.
	tag.resized.connect(func() -> void: _mark_cut(tag))
	if pips > 0:
		var faces := Look.small_faces(pips, str(move.get("mark", "")), kind, DeepUi.pt(8), false)
		faces.name = "Faces"
		## One line of them, however many: the row stays one line tall.
		faces.per_line = maxi(6, pips)
		faces.custom_minimum_size = Vector2(float(pips) * faces.edge + float(pips - 1) * faces.gap + 3.0, faces.edge + 3.0)
		faces.size = faces.custom_minimum_size
		faces.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		faces.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(faces)
	elif not note.is_empty():
		var aside := DeepUi.label(line, note, 11, DeepUi.DIM)
		aside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## The name keeps its whole width where the row has it; past that (a narrow column) it is cut
	## short with an ellipsis, so the row never runs past its column.
	var gap: float = DeepUi.pt(3)
	var fixed: float = DeepUi.pt(11) + gap
	for part in line.get_children():
		if part != named and part != marked and part != tag and part is Control:
			fixed += (part as Control).get_combined_minimum_size().x + gap
	fixed += DeepUi.pt(4) + gap
	var name_w: float = DeepUi.bold_font().get_string_size(named.text, HORIZONTAL_ALIGNMENT_LEFT, -1, named.get_theme_font_size(&"font_size")).x + 2.0
	if name_w > across - fixed - 2.0:
		named.clip_text = true
		## Always with its ellipsis, however little of the name stands (December 5, 2026).
		named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS_FORCE
		named.custom_minimum_size.x = maxf(DeepUi.pt(24), across - fixed - 2.0)
	var words: String = Look.text(foe, move)
	var title: String = str(move.get("name", ""))
	var share: String = ("  (%d of its faces)" % pips) if pips > 0 else ("  (%s)" % note if not note.is_empty() else "")
	Tips.hold(box, func() -> void:
		var at: Vector2 = box.get_global_rect().position + (box.get_meta("tip_press_at", box.size * 0.5) as Vector2)
		## A deadly face's row says so first ("Kills you. Bite: ..."), its mark having no words.
		var deadly_said: String = str(box.get_meta("deadly_words", ""))
		Tips.show_word(box, at, "%s%s: %s%s" % [deadly_said + ". " if not deadly_said.is_empty() else "", title, words if not words.is_empty() else "does nothing", share]))
	return box

static func _mark_cut(said: Label) -> void:
	## A phone row's short tag ("· Summons") where its room is too short for it: cut at a word, with
	## the ellipsis, where the first word stands whole; else cut where it runs out, still with the
	## ellipsis. Never a word cut off with no mark (`_phone_row`).
	if not is_instance_valid(said) or said.text.is_empty():
		return
	var font: Font = said.get_theme_font("font")
	var px: int = said.get_theme_font_size("font_size")
	var words: PackedStringArray = said.text.split(" ", false)
	var first: String = " ".join(words.slice(0, mini(2, words.size()))) if words.size() > 0 and words[0] == "·" else (words[0] if words.size() > 0 else "")
	var whole: bool = font.get_string_size(first + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= said.size.x
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS_FORCE if whole else TextServer.OVERRUN_TRIM_ELLIPSIS_FORCE

func _trait_chips(parent: Control, traits: Array) -> void:
	## What it always is, as chips under the list (L1): a trait's mark and name; a finger held
	## on one brings up what it means.
	var flow := HFlowContainer.new()
	flow.name = "Traits"
	flow.mouse_filter = Control.MOUSE_FILTER_PASS
	flow.add_theme_constant_override("h_separation", int(DeepUi.pt(3)))
	flow.add_theme_constant_override("v_separation", int(DeepUi.pt(3)))
	parent.add_child(flow)
	for chip in traits:
		var pill := PanelContainer.new()
		pill.name = "Trait"
		pill.mouse_filter = Control.MOUSE_FILTER_PASS
		pill.add_theme_stylebox_override("panel", DeepUi.chip_style(Color("2c2350"), 5.0, 2.0))
		flow.add_child(pill)
		var row := DeepUi.hbox(pill, int(DeepUi.pt(3)))
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glyph := DeepUi.icon(row, str(chip.get("glyph", "spark")), DeepUi.glyph_px(11), Look.TRAIT_INK)
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glyph.tooltip_text = ""
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var named := DeepUi.label(row, str(chip.get("title", "")), 11, Look.TRAIT_NAME)
		named.add_theme_font_override("font", DeepUi.bold_font())
		named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var said: String = str(chip.get("text", ""))
		if said.is_empty():
			said = Look.meaning(str(chip.get("title", "")), foe)
		var title: String = str(chip.get("title", ""))
		Tips.hold(pill, func() -> void:
			var at: Vector2 = pill.get_global_rect().position + (pill.get_meta("tip_press_at", pill.size * 0.5) as Vector2)
			Tips.show_word(pill, at, "%s: %s" % [title, said]))

func _tab(strip: HBoxContainer, words: String, lit_now: bool, to: int) -> Button:
	## One of the strip's buttons: lit for the page being read, else plain; a press turns to
	## page `to`. A finger's reach on the phone (28 points tall) without standing any taller.
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	DeepUi.set_text_size(button, 11)
	if lit_now:
		DeepUi.ledger_primary(button)
	else:
		DeepUi.ledger_button(button, DeepUi.SLATE_HI, DeepUi.LEDGER_LINE, 3)
	for side in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBox = button.get_theme_stylebox(side)
		if box is StyleBoxFlat:
			(box as StyleBoxFlat).content_margin_left = 8
			(box as StyleBoxFlat).content_margin_right = 8
			(box as StyleBoxFlat).content_margin_top = 2
			(box as StyleBoxFlat).content_margin_bottom = 2
	button.pressed.connect(func() -> void:
		page = to
		_build()
		reset_size())
	strip.add_child(button)
	if DeepUi.phone:
		## Drawn a finger's least tall, not only reaching that far: the parts key ("1/2 ›") stood
		## 15 points tall and read as a caption, not a key (playtest, November 20, 2026).
		var least: float = DeepUi.pt(DeepUi.FINGER_LEAST)
		button.custom_minimum_size.y = least
		var drawn: Vector2 = button.get_combined_minimum_size()
		DeepUi.reach(button, Vector2(maxf(2.0, (least - drawn.x) * 0.5 + 1.0), maxf(0.0, (least - drawn.y) * 0.5 + 1.0)))
	return button

static func _group_words(group: Dictionary) -> String:
	## "claws · d8", "d6 ×3".
	var label: String = str(group.get("label", ""))
	return (label + " · " if not label.is_empty() else "") + str(group.shape).to_lower() + (" ×%d" % int(group.count) if int(group.count) > 1 else "")

func _tabs(groups: Array) -> void:
	## A button a die, the one being read lit.
	var strip := DeepUi.hbox(_list, 4)
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	for at in range(groups.size()):
		_tab(strip, _group_words(groups[at]), at == page, at)

func _estimate(mode: int) -> float:
	## How tall the ledger stands with its rows laid one of the three ways, worked out from the
	## fonts and the words themselves, wrapped as the text server wraps them (`_lines`): rich
	## text is measured at no width until it has been laid out, so it is not asked.
	var bold: Font = DeepUi.bold_font()
	var small: int = DeepUi.readable(11)
	## The head, the body's margins, the health row and the gap under it (the block chip hangs
	## over the corner and takes no line).
	var tall: float = (HEAD_H + BODY_Y * 2.0) if mode == ROOMY else (HEAD_COMPACT + BODY_Y_COMPACT * 2.0)
	tall += maxf(12.0, _label_h(bold, DeepUi.readable(16))) + (HEAD_GAP if mode == ROOMY else HEAD_GAP_COMPACT)
	var rows: Array = []
	var groups: Array = Look.groups(foe)
	var tallest: Array = []
	var tallest_h: float = -1.0
	for group in groups:
		var these: Array = []
		for entry in group.moves:
			these.append([Look.move_of(foe, str(entry.move)), _faces_w(int(entry.count), mode != ROOMY), int(entry.count)])
		if mode == PAGED:
			var h: float = _rows_height(these, true)
			if h > tallest_h:
				tallest_h = h
				tallest = these
		else:
			if groups.size() > 1:
				tall += _label_h(DeepUi.caps_font(), small) + 6.0
			rows.append_array(these)
	if mode == PAGED:
		rows = tallest
		## The buttons a die.
		tall += _label_h(bold, DeepUi.readable(11)) + 8.0
	var note_font: Font = DeepUi.bold_font()
	var note_px: int = DeepUi.readable(Look.NOTE_SIZE + 2)
	for move in Look.matches(foe):
		rows.append([move, note_font.get_string_size(Look.match_note(move), HORIZONTAL_ALIGNMENT_LEFT, -1, note_px).x, 0])
	for extra in Look.extras(foe):
		rows.append([extra.move, note_font.get_string_size(str(extra.note), HORIZONTAL_ALIGNMENT_LEFT, -1, note_px).x, 0])
	tall += _rows_height(rows, mode != ROOMY)
	var traits: Array = Look.traits(foe)
	if not traits.is_empty():
		tall += 1.0 + 6.0
		var size: int = DeepUi.readable(12 if mode != ROOMY else 13)
		for chip in traits:
			tall += _label_h(bold, DeepUi.readable(14)) + 2.0 + 2.0
			var said: String = str(chip.get("text", ""))
			if not said.is_empty():
				tall += float(_lines([[said, DeepUi.text_face(size)]], size, INNER)) * _line_h(size)
	return tall

## How wide the rows' words may run: the body's inside (the mockup's 374 less 26 and 24).
const INNER: float = WIDTH - BODY_LEFT - BODY_RIGHT

func _rows_height(rows: Array, one_line: bool) -> float:
	## The Poster rows (`Look.poster_row`): a roomy row is its margins (9 and 10), the name's line
	## (the display name, or the faces with their pointer's room, whichever is taller), the gap
	## and its words wrapped; a dense row its margins (3 and 3) and its one rich line.
	var size: int = DeepUi.readable(Look.POSTER_WORDS)
	var face: Font = DeepUi.text_face(size)
	var tall: float = 0.0
	for entry in rows:
		var move: Dictionary = entry[0]
		var words: String = Look.text(foe, move)
		## What stands at the right of the name's line: the faces, or a note, and the gap before it.
		var across: float = INNER - (float(entry[1]) + 8.0 if float(entry[1]) > 0.0 else 0.0)
		if one_line:
			var dense_px: int = DeepUi.readable(Look.WORD_SIZE + 1)
			var parts: Array = [[str(move.get("name", "")), DeepUi.bold_font()]]
			if not words.is_empty():
				parts.append(["  " + words, DeepUi.text_face(dense_px)])
			var faces_h: float = _faces_h(int(entry[2]), true)
			tall += maxf(faces_h, float(_lines(parts, dense_px, across - 24.0)) * _line_h(dense_px)) + 6.0
		else:
			var name_line: float = maxf(_label_h(DeepUi.display_font(), DeepUi.readable(Look.POSTER_NAME)), _faces_h(int(entry[2]), false))
			tall += 19.0 + name_line
			if not words.is_empty():
				tall += 4.0 + float(_lines([[words, face]], size, INNER)) * _line_h(size)
	return tall

static func _faces_w(count: int, small: bool) -> float:
	## How wide a move's faces stand (`Look.FaceDice`).
	if count <= 0:
		return 0.0
	var big: float = Look.POSTER_FACE_DENSE if small else Look.POSTER_FACE
	var edge: float = big if count <= 3 else (big * 0.78 if count <= 5 else big * 0.6)
	var gap: float = maxf(2.0, roundf(edge * 0.22))
	var across: int = mini(count, 6)
	return float(across) * edge + float(maxi(0, across - 1)) * gap + 3.0

static func _faces_h(count: int, small: bool) -> float:
	if count <= 0:
		return 0.0
	var big: float = Look.POSTER_FACE_DENSE if small else Look.POSTER_FACE
	var edge: float = big if count <= 3 else (big * 0.78 if count <= 5 else big * 0.6)
	var gap: float = maxf(2.0, roundf(edge * 0.22))
	var lines: int = ceili(float(count) / 6.0)
	## A dense row's faces have no pointer over them.
	return float(lines) * edge + float(maxi(0, lines - 1)) * gap + (0.0 if small else roundf(edge * 0.42)) + 3.0

static func _pips_w(count: int) -> float:
	var across: int = mini(count, Look.Pips.PER_LINE)
	return float(across) * Look.Pips.DOT + float(maxi(0, across - 1)) * Look.Pips.GAP

static func _label_h(font: Font, size: int) -> float:
	return ceilf(font.get_height(size))

static func _line_h(size: int) -> float:
	return ceilf(maxf(DeepUi.bold_font().get_height(size), DeepUi.text_face(size).get_height(size)))

static func _lines(parts: Array, size: int, width: float) -> int:
	## How many lines these words take wrapped at this width, as the text server breaks them.
	var paragraph := TextParagraph.new()
	paragraph.width = maxf(40.0, width)
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	for part in parts:
		paragraph.add_string(str(part[0]), part[1], size)
	return maxi(1, paragraph.get_line_count())
