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
var _body: MarginContainer
var _list: VBoxContainer

static func width() -> float:
	## The ledger's width: the phone's is 224 points (docs/PHONE_UI.md).
	return DeepUi.pt(224) if DeepUi.phone else WIDTH

static func _px(desk: float) -> float:
	return DeepUi.pt(desk * 0.5) if DeepUi.phone else desk

static func head_h() -> float:
	## The head's height: the desk's 104, the phone's 46 points.
	return DeepUi.pt(46) if DeepUi.phone else HEAD_H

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
	_head.resized.connect(_lay_head)
	## The body: the health, then the rows.
	_body = MarginContainer.new()
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_body.add_theme_constant_override("margin_left", int(_px(BODY_LEFT)))
	_body.add_theme_constant_override("margin_right", int(_px(BODY_RIGHT)))
	_body.add_theme_constant_override("margin_top", int(_px(BODY_Y)))
	_body.add_theme_constant_override("margin_bottom", int(_px(BODY_Y)))
	box.add_child(_body)
	var inner := DeepUi.vbox(_body, int(_px(HEAD_GAP)))
	inner.name = "Inner"
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	var health := DeepUi.hbox(inner, int(_px(12)))
	health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar = Tag.HealthBar.new()
	_bar.thick = true
	_bar.custom_minimum_size.y = _px(12)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health.add_child(_bar)
	_hp = DeepUi.label(health, "", 11 if DeepUi.phone else 16, DeepUi.PAPER)
	_hp.add_theme_font_override("font", DeepUi.bold_font())
	_hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	resized.connect(_place_block)
	_over.resized.connect(_place_block)
	_style()
	visible = false

func _place_block() -> void:
	## Over the panel's top right corner, half out over its edge, in the overlay's own frame.
	if _block == null or _over == null:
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
	var who_row: Control = _head.get_node("Who")
	who_row.reset_size()
	who_row.position = Vector2(left, _px(10 if _compact else 14))
	var cell: float = _cell()
	_dice_words.reset_size()
	if _compact and not DeepUi.phone:
		## Compact, the head is shorter than the die and its words together: the die takes what
		## the words leave, so it stands over them and not on them.
		cell = minf(cell, maxf(24.0, _head_tall() - _px(4) - _dice_words.get_combined_minimum_size().y - _px(6) - _px(2)))
	var die_w: float = maxf(cell, _dice_words.get_combined_minimum_size().x)
	_die_box.size = Vector2(die_w, _head_tall())
	_die_box.position = Vector2(w - right - die_w, 0.0)
	if _die_view != null and is_instance_valid(_die_view):
		_die_view.size = Vector2(cell, cell)
		_die_view.position = Vector2((die_w - cell) * 0.5, _px(4))
	_dice_words.size = Vector2(die_w, _dice_words.get_combined_minimum_size().y)
	_dice_words.position = Vector2(0.0, _head_tall() - _dice_words.size.y - _px(6 if _compact else 8))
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
	_rows.clear()
	visible = false

func show_enemy(unit: Dictionary, _turn: int = 0) -> void:
	## The ledger on one creature, as your target.
	show_foe(unit, {}, "target", "")

func show_foe(unit: Dictionary, _battle: Dictionary, whose: String, lit_move: String) -> void:
	if enemy_id != str(unit.get("id", "")):
		page = 0
	foe = unit
	enemy_id = str(unit.get("id", ""))
	who = whose if WHO.has(whose) else "target"
	visible = true
	_who.text = str(WHO[who][0]).to_upper()
	_who.add_theme_color_override("font_color", WHO[who][1])
	_who_mark.texture = GemIcons.texture(str(WHO_GLYPH[who]), GemIcons.baked_size(_who_mark.custom_minimum_size.x))
	_who_mark.modulate = WHO[who][1]
	_name.text = str(foe.get("name", "")).to_upper()
	## On the coral head ink over a pale coral; on the slate head (the one looked at) paper over
	## the foe's coral. A Warden's name is the same: the head says what it is.
	var on_slate: bool = who == "looking"
	_name.add_theme_color_override("font_color", DeepUi.PAPER if on_slate else DeepUi.INK)
	_name.add_theme_color_override("font_shadow_color", FOE if on_slate else DeepUi.CORAL_TEXT)
	_dice_words.text = Look.dice_words(foe)
	_dice_words.add_theme_color_override("font_color", DeepUi.MUTED if on_slate else DeepUi.INK)
	_sync_die()
	_lay_head()
	var max_hp: int = maxi(1, int(foe.get("max_hp", 1)))
	var hp: int = maxi(0, int(foe.get("hp", 0)))
	var block: int = int(foe.get("block", 0))
	_bar.show_health(float(hp) / float(max_hp), "", clampf(float(block) / float(max_hp), 0.0, 0.4))
	_hp.text = "%s / %s" % [DeepUi.number(hp), DeepUi.number(max_hp)]
	_block.visible = block > 0
	_block_label.text = DeepUi.number(block)
	_place_block()
	var key: String = "%s|%s|%s|%s|%d" % [enemy_id, str(Look.groups(foe)), str(Look.moves(foe).map(func(m: Dictionary) -> String: return str(m.get("name", "")) + Look.text(foe, m))),
		str(Look.traits(foe).map(func(c: Dictionary) -> String: return str(c.get("key", "")))), roundi(max_height)]
	if key != _key:
		_key = key
		_build()
	set_lit(lit_move)
	set_shown(_landed_move())
	_style()
	reset_size()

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
	## before its first throw). Rebuilt only when the die changes.
	var dice: Array = Look.face_dice(foe)
	if dice.is_empty() or DeepUi.headless():
		if _die_view != null and is_instance_valid(_die_view):
			_die_view.queue_free()
		_die_view = null
		_die_key = ""
		return
	var die: Dictionary = dice[0].die
	var key: String = "%s|%s|%s" % [str(die.get("id", "")), str(die.get("shape", "")), ",".join(die.get("faces", []).map(func(f: Variant) -> String: return str(f.get("move", "")) if f is Dictionary else ""))]
	if key != _die_key or _die_view == null or not is_instance_valid(_die_view):
		_die_key = key
		_die_token = ""
		if _die_view != null and is_instance_valid(_die_view):
			_die_view.queue_free()
		var view: Control = load("res://view/dice/dice_view.gd").new()
		view.set("live", false)
		view.set("tilt", true)
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_die_box.add_child(view)
		_die_view = view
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

# --- the phone's pages ---------------------------------------------------------------------------

## The phone reads a move on two lines (H1: its name, then its words wrapped under it), so a
## Warden's die can stand the ledger taller than the room over the dock (the Drill's treads, five
## moves, stood it over the dice tray). The phone's pages, then (November 16, 2026): every die on
## one when it all fits; else a die at a time (its tabs); and a die whose rows still stand too
## tall is read in parts, the key at the strip's end ("1/2 ›") turning to its next. Every page is
## held to the room: the ledger never stands over the dock. Each part is {die (-1: every die),
## items, at (its place among its die's parts), of (how many parts its die has)}, an item as
## `_phone_items` gives it.
var _parts: Array = []
## The gap between the list's rows (its separation).
const LIST_GAP: float = 5.0

func _build_phone(groups: Array, room: float) -> void:
	_parts = _phone_parts(groups, room)
	paged = _parts.size() > 1
	dense = true
	page = clampi(page, 0, _parts.size() - 1)
	DeepUi.clear(_list)
	_rows.clear()
	var part: Dictionary = _parts[page]
	if paged:
		_phone_strip(groups, part)
	var ruled: bool = false
	for item in part.items:
		match str(item.kind):
			"die":
				var sub := DeepUi.label(_list, _group_words(item.group).to_upper(), 10, DeepUi.MUTED)
				sub.add_theme_font_override("font", DeepUi.bold_font())
			"move":
				_rows[str(item.name)] = Look.line_row(_list, foe, item.move, int(item.pips), int(item.faces), str(item.note))
			"trait":
				if not ruled:
					ruled = true
					var rule := DeepUi.rule(_list, Look.PILL_LINE)
					rule.custom_minimum_size.y = 2
				Look.trait_line(_list, foe, item.chip)
	if not lit.is_empty():
		for name in _rows:
			Look.set_lit(_rows[name], str(name) == lit)

func _phone_parts(groups: Array, room: float) -> Array:
	## The pages the phone's ledger is read in, each held to `room`.
	var head: float = _phone_head_h()
	var whole: Array = _phone_items(groups, -1)
	if head + _items_h(whole) <= room:
		return [{"die": -1, "items": whole, "at": 0, "of": 1}]
	var left: float = room - head - _phone_strip_h() - LIST_GAP
	var parts: Array = []
	for die in range(maxi(1, groups.size())):
		var packed: Array = _pack(_phone_items(groups, die if groups.size() > 1 else -1), left)
		for at in range(packed.size()):
			parts.append({"die": die if groups.size() > 1 else -1, "items": packed[at], "at": at, "of": packed.size()})
	return parts

func _phone_items(groups: Array, die: int) -> Array:
	## What a page of the phone's ledger lists, in order, each with how tall it stands: one die's
	## moves (`die`), or every die's under its name (-1, more than one die); then the moves no
	## face carries (the matches, the called moves) and the traits, as every page lists them.
	var items: Array = []
	for at in range(groups.size()):
		if die >= 0 and at != die:
			continue
		var group: Dictionary = groups[at]
		if die < 0 and groups.size() > 1:
			items.append({"kind": "die", "group": group, "h": _label_h(DeepUi.bold_font(), DeepUi.readable(10))})
		for entry in group.moves:
			var move: Dictionary = Look.move_of(foe, str(entry.move))
			if move.is_empty():
				move = {"name": str(entry.move), "mark": str(entry.mark), "kind": str(entry.kind)}
			items.append({"kind": "move", "name": str(entry.move), "move": move, "pips": int(entry.count), "faces": int(group.faces), "note": "", "h": _phone_row_h(move, "")})
	for move in Look.matches(foe):
		items.append({"kind": "move", "name": str(move.get("name", "")), "move": move, "pips": 0, "faces": 0, "note": Look.match_note(move), "h": _phone_row_h(move, Look.match_note(move))})
	for extra in Look.extras(foe):
		var move: Dictionary = extra.move
		items.append({"kind": "move", "name": str(move.get("name", "")), "move": move, "pips": 0, "faces": 0, "note": str(extra.note), "h": _phone_row_h(move, str(extra.note))})
	for chip in Look.traits(foe):
		items.append({"kind": "trait", "chip": chip, "h": _phone_trait_h(chip)})
	return items

func _items_h(items: Array) -> float:
	## How tall these items stand in the list: each, the gaps between them, and the rule over
	## the traits.
	if items.is_empty():
		return 0.0
	var tall: float = LIST_GAP * float(items.size() - 1)
	var ruled: bool = false
	for item in items:
		tall += float(item.h)
		if str(item.kind) == "trait" and not ruled:
			ruled = true
			tall += 2.0 + LIST_GAP
	return tall

func _pack(items: Array, left: float) -> Array:
	## The items in as few parts as hold them, each standing no taller than `left`, as even as
	## the parts allow (three and two, not four and one).
	var greedy: Array = []
	var current: Array = []
	for item in items:
		if not current.is_empty() and _items_h(current + [item]) > left:
			greedy.append(current)
			current = []
		current.append(item)
	if not current.is_empty() or greedy.is_empty():
		greedy.append(current)
	if greedy.size() < 2:
		return greedy
	var each: int = ceili(float(items.size()) / float(greedy.size()))
	var even: Array = []
	for start in range(0, items.size(), each):
		var slice: Array = items.slice(start, mini(items.size(), start + each))
		if _items_h(slice) > left:
			return greedy
		even.append(slice)
	return even if even.size() == greedy.size() else greedy

func _phone_head_h() -> float:
	## How tall the ledger's head stands, from the nodes themselves (none of them wraps): the
	## panel's margins, whose it is, the name and its dice, the bar, and the gap under each.
	## The Poster ledger: the head's field, the body's margins, the health row and the gap under it.
	var tall: float = head_h() + _px(BODY_Y) * 2.0
	tall += maxf(_bar.get_combined_minimum_size().y, _hp.get_combined_minimum_size().y) + _px(HEAD_GAP)
	return tall

func _phone_strip_h() -> float:
	## The strip of tabs and the parts key: a button's text and its margins, and never under a
	## finger's least (`_tab`).
	return maxf(_label_h(DeepUi.text_face(DeepUi.readable(11)), DeepUi.readable(11)) + 4.0 + 4.0, DeepUi.pt(DeepUi.FINGER_LEAST))

func _phone_row_h(move: Dictionary, note: String) -> float:
	## A move's row (`Look.line_row`): its name line (the mark, the name, the pips or a note),
	## then its words wrapped at the row's width, two lines at the most, and the row's margins.
	var line: float = maxf(DeepUi.pt(12), _label_h(DeepUi.bold_font(), DeepUi.readable(12)))
	if not note.is_empty():
		line = maxf(line, _label_h(DeepUi.text_face(DeepUi.readable(11)), DeepUi.readable(11)))
	var inner: float = width() - _px(BODY_LEFT) - _px(BODY_RIGHT) - 4.0
	return 6.0 + line + _phone_words_h(Look.text(foe, move).trim_suffix("."), inner)

func _phone_trait_h(chip: Dictionary) -> float:
	## A trait (`Look.trait_line`): its mark and name on a line, the gap, its meaning under them.
	var said: String = str(chip.get("text", ""))
	if said.is_empty():
		said = Look.meaning(str(chip.get("title", "")), foe)
	var line: float = maxf(DeepUi.pt(12), _label_h(DeepUi.bold_font(), DeepUi.readable(12)))
	return line + LIST_GAP + _phone_words_h(said, width() - _px(BODY_LEFT) - _px(BODY_RIGHT))

func _phone_words_h(said: String, across: float) -> float:
	## Words set as `Look._two_lines` sets them: the phone's words, wrapped at `across`, two
	## lines at the most (an empty label still stands a line tall).
	var size: int = DeepUi.readable(11)
	var face: Font = DeepUi.text_face(size)
	var lines: int = mini(2, _lines([[DeepUi.phone_words(said), face]], size, across)) if not said.is_empty() else 1
	var spacing: float = float(get_theme_constant(&"line_spacing", &"Label"))
	return float(lines) * _label_h(face, size) + float(lines - 1) * spacing

func _phone_strip(groups: Array, part: Dictionary) -> void:
	## The phone's strip: a tab a die (more than one), the one being read lit; then, for a die
	## read in parts, the key that turns to its next part ("1/2 ›", round to the first).
	var strip := DeepUi.hbox(_list, 4)
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	strip.name = "Pages"
	var die: int = int(part.die)
	if groups.size() > 1:
		for at in range(groups.size()):
			var first: int = _parts.find_custom(func(p: Dictionary) -> bool: return int(p.die) == at)
			_tab(strip, _group_words(groups[at]), at == die, first)
	if int(part.of) > 1:
		var pad := Control.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		strip.add_child(pad)
		var next: int = page + 1 if int(part.at) + 1 < int(part.of) else page - int(part.at)
		var key := _tab(strip, "%d/%d ›" % [int(part.at) + 1, int(part.of)], false, next)
		key.name = "Parts"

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
