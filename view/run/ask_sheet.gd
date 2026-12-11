extends Control
## The ask (docs/UI_REDO.md): one block in the middle of the screen whenever a room wants one
## of the party's own things. The question, a big slot for each thing it wants (a stone, a
## die; two for the Hollow), the chosen thing's name on a capsule under its slot, and Never
## mind beside the one button that does the deed. Behind it a scrim dims the room; the dock
## stays lit, and on it the things that would do stay bright while the rest step back (the
## dock's `spotlight`). A click on one of them drops it into the slot at once; dragging it
## onto the slot does the same; the bag opens itself when it holds something that would do.
##
## One form for every room that asks: the oddities, the Hollow, the well (a stone, or pyrite
## on a slider), the smithy and the carver (a die, then a face), the trading table, and a
## merchant's die trade-in. The spec it opens with says what it wants; see `open`.

const Thumbs = preload("res://view/gems/thumbs.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const Inspector = preload("res://view/inspect/inspector.gd")
const Plates = preload("res://view/ui/plates.gd")
const Tips = preload("res://view/ui/tips.gd")

signal confirmed(key: String, payload: Dictionary)
signal cancelled
## A slot filled or emptied: whoever lights the dock should light it again.
signal changed
## The health the one button would cost, while it is pointed at (0 when it is not).
signal hp_preview(cost: int)

const SLOT_EDGE: float = 110.0
const PICTURE: float = 82.0
## The carver's face picker (`_lay_faces`): the faces' edges, largest first (32 is the face
## the picker always had); the padding round a face in its chip and the gap between chips;
## the faces a row holds before another row is taken, while the sheet has the height for it,
## and the rows past which the rows are made wider instead; and the least room the sheet keeps
## from the screen's sides.
const FACE_EDGES: Array = [32.0, 28.0, 24.0, 20.0]
const FACE_PAD: float = 4.0
const FACE_GAP: float = 6.0
const FACES_PREFERRED: int = 12
const ROWS_PREFERRED: int = 3
const SIDE_ROOM: float = 24.0

## The scrim over the room, placed under the dock by whoever adds this sheet.
var scrim: ColorRect
var spec: Dictionary = {}
## What each slot holds, by the slot's key: an id, or for a `multi` slot an Array of ids.
var picks: Dictionary = {}
## What the extras read: a slider's value, a face's index, an inclusion's key.
var extras: Dictionary = {}
## How much of the bottom of the screen something else holds (the dock and its drawer), so
## the block stays clear of it.
var floor_height: float = 0.0:
	set(value):
		floor_height = value
		_place()
## How much of the right of the screen the open bag holds (the phone's bag is a panel that far
## across): the block stands in the room left of it.
var side_width: float = 0.0:
	set(value):
		side_width = value
		_place()
var _block: PanelContainer = null
var _slot_boxes: Dictionary = {}
var _confirm: Button = null
var _extras_box: VBoxContainer = null
## The face picker waiting to be laid once the rest of the sheet is built and its room known.
var _faces_job: Dictionary = {}
var _key: String = ""
## The scrim easing in or out.
var _fade: Tween = null
## The carver's chisel (review card M3): a cut sent and not yet answered (the faces wait on
## it), and the cut count whose face was last made to kick, so it kicks once.
var _cut_pending: bool = false
var _kicked_cuts: int = -1
## The phone's face chips while cutting: a finger wide with their padding (`DeepUi.FINGER_LEAST`).
const CHISEL_PHONE_EDGES: Array = [24.0, 22.0]
## The phone's face chips for every other pick, in points: their pad takes them past 28.
const PHONE_FACE_EDGES: Array = [28.0, 26.0]
## The chisel's way out (review card M3, round 3): "Never mind" before a cut, "Put the chisel
## down" after, as the room's corner key (`DeepUi.way_out`) where its "Leave it" stands, not a
## button in the sheet. It stands over the scrim, so it is a child of this sheet and not of the
## room's page; the room says where its corner is (`corner_inset`, the open bag's width on
## the right, and `corner_foot`, the gap over the dock) and the sheet keeps clear of it.
var corner_inset: float = 0.0:
	set(value):
		corner_inset = value
		_place()
var corner_foot: float = 6.0:
	set(value):
		corner_foot = value
		_place()
var _corner: Button = null

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	## Over the room's tags, a lit one (a stall's ware being traded, z 1) included: it drew on
	## top of the sheet's border (UI audit, December 9, 2026, lane P, P-a). Under the strip (5)
	## and the toasts (20).
	z_index = 3
	scrim = ColorRect.new()
	scrim.color = Color(0.01, 0.012, 0.02, 0.6)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.visible = false
	scrim.gui_input.connect(func(event: InputEvent) -> void:
		## A click on the dark closes nothing: the block has its own Never mind. Right-click does.
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			cancel())
	resized.connect(_place)

func is_open() -> bool:
	return visible and not spec.is_empty()

func key() -> String:
	## What this ask is for, so a page drawn again does not open it again.
	return _key

func open(new_spec: Dictionary) -> void:
	## `new_spec`: title, text, glyph, tone, key (what it is for), confirm (the button's words),
	## confirm_glyph, slots: [{key, kind ("stone"/"die"), label, items, refusals, pick, most}]
	## (a slot with `most` over 1 takes up to that many, as the acid bath's racks do), and
	## extras: slider {key, min, max, value, unit}, faces {key, of, blanks, lowering, most} (a face
	## of the die in slot `of`; with `most` over 1, up to that many faces of one die or several,
	## kept in `extras[key]` as [{die_id, face}] while the die in the slot changes), inclusions
	## {key, of} (an inclusion of the stone in slot `of`). `ready`: an ask with nothing to choose
	## (work done to every die) is answered by its button alone, as {"ready": true}.
	## `build` is a Callable(picks, extras) -> Dictionary that turns the picks into the payload
	## (empty when the ask is not answered yet); without it the picks are the payload. `warn` is
	## a Callable(picks) -> String: a warning line under the slots for the current pick ("" for none).
	var same: bool = str(new_spec.get("key", "")) == _key and is_open()
	spec = new_spec
	## Whatever answer a chisel's cut was waiting on, this is it.
	_cut_pending = false
	_key = str(new_spec.get("key", ""))
	if same:
		## Opened again with the room as it stands now: a pick of something no longer offered goes.
		for slot in spec.get("slots", []):
			var slot_key: String = str(slot.key)
			if not picks.has(slot_key):
				continue
			if picks[slot_key] is Array:
				picks[slot_key] = picks[slot_key].filter(func(id: Variant) -> bool: return _lists(slot, str(id)))
			elif not _lists(slot, str(picks[slot_key])):
				picks.erase(slot_key)
	else:
		picks = {}
		extras = {}
		for slot in spec.get("slots", []):
			var first: Variant = slot.get("pick", null)
			if first != null and str(first) != "":
				picks[str(slot.key)] = first
		var slider: Dictionary = spec.get("slider", {})
		if not slider.is_empty():
			extras[str(slider.key)] = int(slider.get("value", slider.get("min", 0)))
	visible = true
	scrim.visible = true
	_build()
	if _fade != null and _fade.is_valid():
		_fade.kill()
	if not same and not DeepUi.headless():
		DeepUi.pop_in(_block, 0.0, 0.96, 0.18)
		scrim.modulate.a = 0.0
		_fade = scrim.create_tween()
		_fade.tween_property(scrim, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
	else:
		scrim.modulate.a = 1.0
	changed.emit()

func close() -> void:
	hp_preview.emit(0)
	_drop_corner()
	spec = {}
	_key = ""
	picks = {}
	extras = {}
	_slot_boxes.clear()
	Tips.hide_now()
	if _fade != null and _fade.is_valid():
		_fade.kill()
	var leaving: Control = _block
	_block = null
	if DeepUi.headless() or not is_inside_tree():
		visible = false
		scrim.visible = false
		if leaving != null and is_instance_valid(leaving):
			leaving.queue_free()
		return
	## Out over a beat: the block shrinks a touch and fades, the scrim lifts with it. The block
	## goes on a tween of its own: one opened again inside the beat kills `_fade`, and a block
	## left on that tween stood half faded behind the next one for good (UI audit, December 9,
	## 2026: Never mind, then another card at once). Its buttons stop taking presses as it goes.
	_fade = create_tween()
	_fade.tween_property(scrim, "modulate:a", 0.0, 0.12)
	if leaving != null and is_instance_valid(leaving):
		leaving.pivot_offset = leaving.size * 0.5
		leaving.propagate_call("set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
		var out: Tween = leaving.create_tween().set_parallel(true)
		out.tween_property(leaving, "modulate:a", 0.0, 0.12)
		out.tween_property(leaving, "scale", Vector2.ONE * 0.97, 0.12)
		out.chain().tween_callback(leaving.queue_free)
	_fade.tween_callback(func() -> void:
		if spec.is_empty():
			visible = false
			scrim.visible = false)

func cancel() -> void:
	if not is_open():
		return
	DeepAudio.play("ui_back", {"volume": 0.6})
	close()
	cancelled.emit()

func eligible(kind: String) -> Array:
	## The ids of everything of this kind the ask would take now: what any of its slots of
	## that kind lists, less what is refused and what another slot already holds.
	var out: Array = []
	for slot in spec.get("slots", []):
		if str(slot.get("kind", "")) != kind:
			continue
		var refusals: Dictionary = slot.get("refusals", {})
		for item in slot.get("items", []):
			var id: String = str(item.get("id", ""))
			if refusals.has(id) or _held_elsewhere(str(slot.key), id):
				continue
			if not out.has(id):
				out.append(id)
	return out

func refusal(kind: String, id: String) -> String:
	## Why the ask will not take this thing, as a sentence for its plate, or "" when it would
	## (or when no slot of its kind lists it at all). Refused by every slot that lists it, it
	## says the first slot's reason.
	if not is_open():
		return ""
	var why: String = ""
	for slot in spec.get("slots", []):
		if str(slot.get("kind", "")) != kind or not _lists(slot, id):
			continue
		var refusals: Dictionary = slot.get("refusals", {})
		if not refusals.has(id):
			return ""
		if why.is_empty():
			why = str(refusals[id])
	return sentence(why)

static func sentence(words: String) -> String:
	## The rooms give their reasons as the end of a sentence ("nobody has read it yet"): on a
	## line of its own one starts with a capital and ends with a stop.
	var said: String = words.strip_edges()
	if said.is_empty():
		return ""
	said = said.left(1).to_upper() + said.substr(1)
	return said if said.right(1) in [".", "!", "?"] else said + "."

func _shared_refusal() -> String:
	## The one reason every refused thing has, when they all have the same one: said once
	## under the question, so the dimmed half of the dock is explained before it is pointed at.
	## Left as the rooms word it ("nobody has read it yet"), to follow "Dimmed: ".
	var said: String = ""
	for slot in spec.get("slots", []):
		var refusals: Dictionary = slot.get("refusals", {})
		for id in refusals:
			var why: String = str(refusals[id]).strip_edges()
			if why.is_empty():
				continue
			if not said.is_empty() and why != said:
				return ""
			said = why
	if said.is_empty() or said.right(1) in [".", "!", "?"]:
		return said
	return said + "."

func wants(kind: String) -> bool:
	return spec.get("slots", []).any(func(s: Dictionary) -> bool: return str(s.get("kind", "")) == kind)

func take(kind: String, id: String) -> bool:
	## Puts a thing into a slot: the first empty slot of its kind, else the first slot of its
	## kind (a new pick for a slot already filled). Refused things are not taken.
	var target: Dictionary = {}
	for slot in spec.get("slots", []):
		if str(slot.get("kind", "")) != kind or not _lists(slot, id) or slot.get("refusals", {}).has(id) or _held_elsewhere(str(slot.key), id):
			continue
		if _empty(slot):
			target = slot
			break
		if target.is_empty():
			target = slot
	if target.is_empty():
		return false
	var slot_key: String = str(target.key)
	if int(target.get("most", 1)) > 1:
		var held: Array = picks.get(slot_key, [])
		if held.has(id):
			return false
		if held.size() >= int(target.most):
			return false
		held = held.duplicate()
		held.append(id)
		picks[slot_key] = held
	else:
		if str(picks.get(slot_key, "")) == id:
			return false
		picks[slot_key] = id
		## A die chosen afresh: the face chosen for the old one means nothing now. Faces chosen
		## several at a time stay chosen: they name their own die, and the next die's are added.
		for extra_key in ["faces", "inclusions"]:
			var extra: Dictionary = spec.get(extra_key, {})
			if not extra.is_empty() and str(extra.get("of", "")) == slot_key and not (extra_key == "faces" and face_most() > 1):
				extras.erase(str(extra.key))
	DeepAudio.play("dice_lock", {"volume": 0.7})
	_build()
	var box: Control = _slot_boxes.get(slot_key, null)
	if box != null and is_instance_valid(box):
		DeepUi.pulse(box, 1.1, 0.3)
	changed.emit()
	return true

func let_go(slot_key: String, id: String = "") -> void:
	## Empties a slot (or takes one thing out of a multi slot).
	if not picks.has(slot_key):
		return
	if picks[slot_key] is Array:
		var held: Array = picks[slot_key].duplicate()
		held.erase(id)
		picks[slot_key] = held
	else:
		picks.erase(slot_key)
	DeepAudio.play("ui_toggle", {"volume": 0.6})
	_build()
	changed.emit()

func payload() -> Dictionary:
	## The answer, or {} while a slot is still empty.
	for slot in spec.get("slots", []):
		if _empty(slot):
			return {}
	var faces: Dictionary = spec.get("faces", {})
	if not faces.is_empty() and not extras.has(str(faces.key)):
		return {}
	if not faces.is_empty() and face_most() > 1 and chosen_faces().is_empty():
		return {}
	var inclusions: Dictionary = spec.get("inclusions", {})
	if not inclusions.is_empty() and not extras.has(str(inclusions.key)):
		return {}
	var build: Callable = spec.get("build", Callable())
	if build.is_valid():
		return build.call(picks, extras)
	var out: Dictionary = picks.duplicate()
	out.merge(extras, true)
	if out.is_empty() and bool(spec.get("ready", false)):
		## Nothing to choose (work done to every die): the button alone is the answer.
		return {"ready": true}
	return out

func face_most() -> int:
	## How many faces the face picker takes: 1, or a three-face service's `most`.
	return maxi(1, int(spec.get("faces", {}).get("most", 1)))

func chosen_faces() -> Array:
	## The faces chosen several at a time, as [{die_id, face}], in the order they were chosen.
	var faces: Dictionary = spec.get("faces", {})
	if faces.is_empty():
		return []
	var held: Variant = extras.get(str(faces.key), [])
	return (held as Array).duplicate() if held is Array else []

func _lists(slot: Dictionary, id: String) -> bool:
	return slot.get("items", []).any(func(item: Dictionary) -> bool: return str(item.get("id", "")) == id)

func _held_elsewhere(slot_key: String, id: String) -> bool:
	for other in picks:
		if str(other) == slot_key:
			continue
		var held: Variant = picks[other]
		if (held is Array and (held as Array).has(id)) or str(held) == id:
			return true
	return false

func _empty(slot: Dictionary) -> bool:
	var held: Variant = picks.get(str(slot.key), null)
	if held == null:
		return true
	if held is Array:
		return (held as Array).is_empty()
	return str(held).is_empty()

func _item(slot: Dictionary, id: String) -> Dictionary:
	for item in slot.get("items", []):
		if str(item.get("id", "")) == id:
			return item
	return {}

# --- drawing ------------------------------------------------------------------------------------

func _build() -> void:
	if _block != null and is_instance_valid(_block):
		_block.queue_free()
	_slot_boxes.clear()
	var tone: Color = Color(spec.get("tone", DeepUi.ACCENT))
	## The sheet in the Poster look (the kit's ink plate): opaque ink, its ends leaning, a hard
	## shadow in the room's own shade; its name stands on a dotted field of that color at its head.
	_block = PanelContainer.new()
	var pad: float = DeepUi.pt(6) if DeepUi.phone else 18.0
	var room := DeepUi.plate_style(tone, pad, DeepUi.pt(5) if DeepUi.phone else 10.0)
	room.content_margin_left = pad + (DeepUi.pt(4) if DeepUi.phone else 12.0)
	room.content_margin_right = room.content_margin_left
	room.content_margin_top = pad + (DeepUi.pt(1) if DeepUi.phone else -2.0)
	room.content_margin_bottom = pad
	_block.add_theme_stylebox_override("panel", room)
	_block.mouse_filter = Control.MOUSE_FILTER_STOP
	## On the phone it is as wide as the room left of the bag allows (up to 420 points), so its
	## words take fewer lines: at 318 it stood taller than the room and over the rail's rings it
	## asks you to tap (November 9, 2026).
	var wide: float = DeepUi.pt(318)
	if DeepUi.phone:
		if size.x > 0.0:
			wide = clampf(size.x - side_width - DeepUi.safe_left - DeepUi.pt(16), DeepUi.pt(318), DeepUi.pt(420))
		_block.custom_minimum_size.x = wide
	add_child(_block)
	var box := DeepUi.vbox(_block, int(DeepUi.pt(3)) if DeepUi.phone else 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	## Its name: a Facet name in ink (or paper, on a dark color) on a leaning field of the
	## room's color, its mark beside it.
	var band := PanelContainer.new()
	var family: Dictionary = DeepUi.family(tone)
	var band_pad := DeepUi.poster_box(tone, family.shadow, DeepUi.pt(3) if DeepUi.phone else 6.0, DeepUi.pt(5) if DeepUi.phone else 12.0, 0.0)
	band_pad.dots = true
	band_pad.content_margin_left = DeepUi.pt(12) if DeepUi.phone else 26.0
	band_pad.content_margin_right = band_pad.content_margin_left
	band_pad.content_margin_top = DeepUi.pt(2) if DeepUi.phone else 6.0
	band_pad.content_margin_bottom = band_pad.content_margin_top
	band.add_theme_stylebox_override("panel", band_pad)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(band)
	var ink: Color = DeepUi.on_field(tone)
	var head := DeepUi.hbox(band, 10)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	if not str(spec.get("glyph", "")).is_empty():
		DeepUi.icon(head, str(spec.glyph), DeepUi.glyph_px(15) if DeepUi.phone else 24.0, ink).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := DeepUi.facet_name(head, str(spec.get("title", "")), 19 if DeepUi.phone else 22, ink, Color(DeepUi.PAPER if ink == DeepUi.INK else DeepUi.INK, 0.55))
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not str(spec.get("text", "")).is_empty():
		var words := DeepUi.wrap(box, str(spec.text), 12 if DeepUi.phone else 13, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER, wide - DeepUi.pt(22) if DeepUi.phone else 440.0)
		words.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	## What is dimmed on the dock, and why, when one reason covers all of it. Each dimmed
	## thing also says its own reason on its plate (run_dock.gd).
	## Said while there is still a slot to fill, and quietly: in red over a valid pick it read as
	## the pick being refused (review card X13, the Tumbler's "Dimmed: nobody has read it yet").
	var shared: String = _shared_refusal()
	if not shared.is_empty():
		var dimmed := DeepUi.stat(box, "cross_out", "Dimmed on the dock: " + shared, DeepUi.MUTED, 12 if DeepUi.phone else 13)
		dimmed.alignment = BoxContainer.ALIGNMENT_CENTER
		## Every slot filled, it is not said but keeps its room: gone, the sheet (stood on its
		## foot) grew shorter and its head dropped 26 pixels under the pointer (UI audit,
		## December 9, 2026, lane P, P-a).
		if not spec.get("slots", []).any(func(slot: Dictionary) -> bool: return _empty(slot)):
			dimmed.modulate.a = 0.0
	## The chisel's wear and its words stand over the die it cuts (review card M3, round 3).
	if spec.has("chisel"):
		_chisel_wear(box, tone)
	var slots := DeepUi.hbox(box, 22)
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot in spec.get("slots", []):
		if int(slot.get("most", 1)) > 1:
			_multi_slot(slots, slot, tone)
		else:
			_slot(slots, slot, tone)
	_extras_box = DeepUi.vbox(box, 8)
	_extras_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_extras(tone)
	if not str(spec.get("blocked", "")).is_empty():
		DeepUi.stat(box, "cross_out", str(spec.blocked), DeepUi.BAD, 13).alignment = BoxContainer.ALIGNMENT_CENTER
	var hp_short: String = hp_short()
	if not hp_short.is_empty():
		DeepUi.stat(box, "cross_out", hp_short, DeepUi.BAD, 13).alignment = BoxContainer.ALIGNMENT_CENTER
	## A word on what the current pick costs beyond the room (a Vault stone given up for
	## good); drawn again with every pick, so it follows what is in the slot.
	var warn: Callable = spec.get("warn", Callable())
	if warn.is_valid():
		var said: String = str(warn.call(picks))
		if not said.is_empty():
			DeepUi.stat(box, "chest", said, DeepUi.BAD, 13).alignment = BoxContainer.ALIGNMENT_CENTER
	## A chisel in hand is cut with at the faces themselves, and its way out is the room's
	## corner key (`_chisel_key`): before its first cut it can still be put back (Never mind);
	## after it, the only way on is to put it down, keeping every cut.
	var chisel: Dictionary = spec.get("chisel", {})
	_drop_corner()
	if chisel.is_empty():
		var buttons := DeepUi.hbox(box, 12)
		buttons.alignment = BoxContainer.ALIGNMENT_CENTER
		## The way back a quiet slab, the deed the one green action (the Poster's rule).
		var never := DeepUi.quiet_button(buttons, "cross_out", "Never mind", cancel, false, 13 if DeepUi.phone else 15)
		never.name = "NeverMind"
		never.custom_minimum_size = Vector2(0, DeepUi.pt(DeepUi.FINGER_LEAST) if DeepUi.phone else 48.0)
		DeepUi.voice(never, "ui_back")
		_confirm = DeepUi.primary(buttons, str(spec.get("confirm_glyph", "check")), str(spec.get("confirm", "Do it")), _do, 14 if DeepUi.phone else 17)
		_confirm.name = "DoIt"
		_confirm.custom_minimum_size = Vector2(DeepUi.pt(130), DeepUi.pt(DeepUi.FINGER_LEAST)) if DeepUi.phone else Vector2(200, 48)
		_confirm.disabled = payload().is_empty() or not str(spec.get("blocked", "")).is_empty() or not hp_short.is_empty()
		## What the deed pays, on its key once something is picked ("Do it · +42" with the
		## pyrite mark): the Collector's sheet never said what a stone fetched before it was
		## gone (December 5, 2026). `spec.pays`: (picks) -> pyrite.
		var pays: Callable = spec.get("pays", Callable())
		if pays.is_valid():
			var sum: int = int(pays.call(picks))
			if sum > 0:
				DeepUi.priced(_confirm, "+%d" % sum, -1, "ore")
		_confirm.mouse_entered.connect(func() -> void: hp_preview.emit(_hp_cost()))
		_confirm.mouse_exited.connect(func() -> void: hp_preview.emit(0))
		_confirm.tree_exiting.connect(func() -> void: hp_preview.emit(0))
	else:
		_confirm = null
		_chisel_key(int(chisel.get("cuts", 0)) > 0)
	_lay_faces()
	_block.reset_size()
	_place()
	## A wrapped line knows how tall it stands only once it is laid out: placed again then, so
	## its foot keeps clear of the dock.
	_block.minimum_size_changed.connect(_place)

func hp_short() -> String:
	## Why the picks cannot be paid in health (owner, November 17, 2026): the asker's HP
	## (`spec.hp_have`) is at or below what they would cost. "" when they can.
	if not spec.has("hp_have"):
		return ""
	var cost: int = _hp_cost()
	var have: int = int(spec.hp_have)
	if cost <= 0 or have > cost:
		return ""
	return "You have %d HP: this costs %d." % [have, cost]

func _hp_cost() -> int:
	## What the current picks would take out of the asker: a slot's `hp` for every stone in it.
	var total: int = 0
	for slot in spec.get("slots", []):
		var each: int = int(slot.get("hp", 0))
		if each <= 0:
			continue
		var held: Variant = picks.get(str(slot.key), [])
		total += each * (held.size() if held is Array else (0 if str(held).is_empty() else 1))
	return total

func _do() -> void:
	var answer: Dictionary = payload()
	if answer.is_empty() or not hp_short().is_empty():
		return
	DeepAudio.play("ui_confirm", {"volume": 0.8})
	var was: String = _key
	hp_preview.emit(0)
	close()
	confirmed.emit(was, answer)

func _place() -> void:
	## In the middle of the screen, and clear of whatever holds its foot.
	if _block == null or not is_instance_valid(_block):
		return
	var want: Vector2 = _block.get_combined_minimum_size()
	_block.size = want
	## Just above whatever holds the foot of the screen (the dock, and the bag when it is open).
	var room: float = maxf(0.0, size.y - floor_height)
	## The phone keeps a thinner margin above and below: its sheet is a tall one in a short room.
	var y: float = maxf(DeepUi.pt(4) if DeepUi.phone else 12.0, room - want.y - (DeepUi.pt(4) if DeepUi.phone else 16.0))
	## Centred in the room the bag leaves, when it is open on the right.
	var across: float = maxf(want.x, size.x - side_width)
	var x: float = (across - want.x) * 0.5
	if DeepUi.phone:
		## Centred between the left safe edge and the bag (or the right safe edge), never left
		## of the safe edge: centred on the whole room left of the bag, a 420 point sheet started
		## at 37 points and its words inside the 59 point edge (November 20, 2026).
		var left: float = DeepUi.safe_left
		var right: float = size.x - maxf(side_width, DeepUi.safe_right)
		x = maxf(left, left + (right - left - want.x) * 0.5)
	var key: Rect2 = _place_corner()
	if key.size != Vector2.ZERO:
		## A sheet that would stand against the corner key (the phone's, as wide as its room)
		## steps left of it, as far as the room's left edge allows.
		var gap: float = DeepUi.pt(8) if DeepUi.phone else 12.0
		var least: float = DeepUi.safe_left if DeepUi.phone else 16.0
		if x + want.x + gap > key.position.x and y + want.y > key.position.y:
			x = maxf(least, minf(x, key.position.x - gap - want.x))
	_block.position = Vector2(x, y).round()

func _place_corner() -> Rect2:
	## The chisel's corner key where the room's way-out key stands: bottom right, its foot the
	## room's page foot over the dock, clear of the open bag. Returns where it stands.
	if _corner == null or not is_instance_valid(_corner):
		return Rect2()
	var want: Vector2 = _corner.get_combined_minimum_size()
	var inset: float = maxf(DeepUi.safe_right if DeepUi.phone else 16.0, corner_inset)
	var at := Vector2(size.x - inset - want.x, size.y - floor_height - corner_foot - want.y).round()
	_corner.size = want
	_corner.position = at
	return Rect2(at, want)

func _slot(parent: Control, slot: Dictionary, tone: Color) -> void:
	## One big slot: the ring, the thing in it, and its name on a capsule under it.
	var kind: String = str(slot.get("kind", "stone"))
	var column := DeepUi.vbox(parent, 6)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	if not str(slot.get("label", "")).is_empty():
		DeepUi.label(column, str(slot.label), 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var id: String = str(picks.get(str(slot.key), ""))
	var item: Dictionary = _item(slot, id) if not id.is_empty() else {}
	var holder := Control.new()
	var edge: float = DeepUi.pt(44) if DeepUi.phone else SLOT_EDGE
	## The picture in it, as much smaller than the ring on the phone as on the desk.
	var shown: float = edge * PICTURE / SLOT_EDGE
	holder.custom_minimum_size = Vector2(edge, edge)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	column.add_child(holder)
	_slot_boxes[str(slot.key)] = holder
	var ring := SlotRing.new(kind, not item.is_empty(), tone)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(ring)
	if not item.is_empty():
		var picture: Control
		if kind == "die":
			picture = Thumbs.DieThumb.new(item, shown)
		else:
			picture = Thumbs.GemThumb.new(item, shown)
			picture.live_on_hover = false
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, (edge - shown) * 0.5)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(picture)
		var slot_key: String = str(slot.key)
		Tips.attach(holder, func() -> Control:
			if kind == "die":
				return Plates.die(item, {}, {"footer": "Click · take it back out · Right-click · everything"})
			if bool(item.get("appraised", false)):
				return Plates.gem(item, {}, [], {}, [], {"note": "Click · take it back out"})
			return Plates.words(DeepStone.raw_name(item), "%s · %s. Click to take it back out." % [DeepStone.size_name(int(item.get("carat", 1))), str(DeepContent.color(DeepStone.color(item)).get("name", ""))], "raw"))
		var look_close := func() -> void:
			if kind == "die":
				Inspector.die(item)
			else:
				Inspector.stone(item)
		holder.gui_input.connect(func(event: InputEvent) -> void:
			if not event is InputEventMouseButton:
				return
			## Let go on the release, so a finger held for the close look does not also take
			## the thing back out.
			if event.button_index == MOUSE_BUTTON_LEFT:
				if not event.pressed and not Tips.held(holder):
					let_go(slot_key)
				holder.accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
				look_close.call()
				holder.accept_event())
		Tips.hold(holder, look_close)
	else:
		var empty := DeepUi.center(holder)
		empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.icon(empty, "die" if kind == "die" else "gem", 34, Color(tone, 0.45))
		Tips.attach(holder, func() -> Control: return Plates.words("Empty", "Click one of your %s on the dock, or drag it here." % ("dice" if kind == "die" else "stones"), "slot"))
	## Dropped onto the slot: the same as a click on it in the dock.
	var wanted: String = "die_id" if kind == "die" else "stone_id"
	holder.set_drag_forwarding(Callable(), func(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and str(data.get("kind", "")) == kind and eligible(kind).has(str(data.get(wanted, ""))),
		func(_at: Vector2, data: Variant) -> void: take(kind, str(data.get(wanted, ""))))
	var capsule := PanelContainer.new()
	var tag := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, 6.0, 0.0)
	tag.line = tone if not item.is_empty() else Color(0, 0, 0, 0)
	tag.line_width = 2.0
	tag.content_margin_left = 16
	tag.content_margin_right = 16
	tag.content_margin_top = 3
	tag.content_margin_bottom = 3
	capsule.add_theme_stylebox_override("panel", tag)
	capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.custom_minimum_size.x = SLOT_EDGE + 24.0
	capsule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(capsule)
	## Dice wait in the dock below; a stone may be on the rail below or in the bag's column at
	## the side, which "Click one below" sent the eye away from (November 20, 2026).
	var named: String = _name_of(item, kind) if not item.is_empty() else ("Click one below" if kind == "die" else "Click one of yours")
	var name_label := DeepUi.label(capsule, named, 12, DeepUi.PAPER if not item.is_empty() else DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	name_label.add_theme_font_override("font", DeepUi.bold_font())
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _name_of(item: Dictionary, kind: String) -> String:
	if kind == "die":
		return DeepDice.describe(item)
	if DeepStone.is_geode(item):
		return DeepStone.raw_name(item)
	if not bool(item.get("appraised", false)):
		return "%s · %s" % [DeepStone.raw_name(item), DeepStone.size_name(int(item.get("carat", 1)))]
	return "%s · %d ct" % [DeepUi.skill_name(item), int(item.get("carat", 1))]

func _multi_slot(parent: Control, slot: Dictionary, tone: Color) -> void:
	## Up to `most` things in a row of smaller slots (the acid bath's racks).
	var kind: String = str(slot.get("kind", "stone"))
	var most: int = int(slot.get("most", 3))
	var held: Array = picks.get(str(slot.key), [])
	var column := DeepUi.vbox(parent, 6)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	if not str(slot.get("label", "")).is_empty():
		DeepUi.label(column, str(slot.label), 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var row := DeepUi.hbox(column, 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var slot_key: String = str(slot.key)
	for at in range(most):
		var id: String = str(held[at]) if at < held.size() else ""
		var item: Dictionary = _item(slot, id) if not id.is_empty() else {}
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(84, 84)
		holder.mouse_filter = Control.MOUSE_FILTER_STOP
		holder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_child(holder)
		if at == 0:
			_slot_boxes[slot_key] = holder
		var ring := SlotRing.new(kind, not item.is_empty(), tone)
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.add_child(ring)
		if not item.is_empty():
			var picture := Thumbs.GemThumb.new(item, 60)
			picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
			picture.live_on_hover = false
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(picture)
			var taken: String = id
			Tips.attach(holder, func() -> Control: return Plates.words(DeepStone.raw_name(item), "Click to take it back out of the rack.", DeepStone.size_name(int(item.get("carat", 1)))))
			holder.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					let_go(slot_key, taken)
					holder.accept_event())
		else:
			var empty := DeepUi.center(holder)
			empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			DeepUi.icon(empty, "drop", 24, Color(tone, 0.45))
		var wanted: String = "die_id" if kind == "die" else "stone_id"
		holder.set_drag_forwarding(Callable(), func(_at: Vector2, data: Variant) -> bool:
			return data is Dictionary and str(data.get("kind", "")) == kind and eligible(kind).has(str(data.get(wanted, ""))),
			func(_at: Vector2, data: Variant) -> void: take(kind, str(data.get(wanted, ""))))
	var cost: int = int(slot.get("hp", 0))
	var words: String = "%d %s" % [held.size(), str(slot.get("counted", "in the racks"))] + (" · %d health" % (held.size() * cost) if cost > 0 else "")
	DeepUi.label(column, words, 12, DeepUi.BAD if held.size() > 0 and cost > 0 else DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)

func _extras(tone: Color) -> void:
	## A face of the chosen die, an inclusion of the chosen stone, or pyrite on a slider.
	DeepUi.clear(_extras_box)
	var faces: Dictionary = spec.get("faces", {})
	if not faces.is_empty():
		var die_id: String = str(picks.get(str(faces.of), ""))
		var die: Dictionary = {}
		for slot in spec.get("slots", []):
			if str(slot.key) == str(faces.of):
				die = _item(slot, die_id)
		if not die.is_empty():
			## The chisel's switch for which way a cut goes stands where the question would.
			if spec.has("chisel"):
				_chisel_switch(tone)
			else:
				DeepUi.label(_extras_box, str(faces.get("label", "Which face?")), 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			## Laid once the rest of the sheet is built (`_lay_faces`), when the room it has is known.
			var rows := DeepUi.vbox(_extras_box, int(FACE_GAP))
			rows.name = "Faces"
			rows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_faces_job = {"holder": rows, "die": die, "faces": faces, "tone": tone}
		if face_most() > 1:
			_face_count(tone)
	var inclusions: Dictionary = spec.get("inclusions", {})
	if not inclusions.is_empty():
		var stone_id: String = str(picks.get(str(inclusions.of), ""))
		var stone: Dictionary = {}
		for slot in spec.get("slots", []):
			if str(slot.key) == str(inclusions.of):
				stone = _item(slot, stone_id)
		var keys: Array = stone.get("inclusions", []) if not stone.is_empty() else []
		if not keys.is_empty():
			DeepUi.label(_extras_box, "Which inclusion?", 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			var row := DeepUi.hbox(_extras_box, 6)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			var chosen: String = str(extras.get(str(inclusions.key), ""))
			for key in keys:
				var inclusion: Dictionary = DeepContent.inclusion(str(key))
				var pick := PanelContainer.new()
				pick.add_theme_stylebox_override("panel", pick_box(str(key) == chosen, DeepUi.INFO, 6.0))
				pick.mouse_filter = Control.MOUSE_FILTER_STOP
				pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				pick.tooltip_text = str(inclusion.get("text", ""))
				row.add_child(pick)
				DeepUi.stat(pick, "spark", str(inclusion.get("name", key)), DeepUi.INFO, 12).mouse_filter = Control.MOUSE_FILTER_IGNORE
				var which: String = str(key)
				pick.gui_input.connect(func(event: InputEvent) -> void:
					if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
						DeepAudio.play("ui_toggle", {"volume": 0.7})
						extras[str(inclusions.key)] = which
						_build()
						pick.accept_event())
	var slider_spec: Dictionary = spec.get("slider", {})
	if not slider_spec.is_empty():
		var least: int = int(slider_spec.get("min", 0))
		var most: int = int(slider_spec.get("max", 0))
		var row := DeepUi.hbox(_extras_box, 8)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		DeepUi.label(row, str(least), 12, DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var slider := HSlider.new()
		slider.min_value = least
		slider.max_value = most
		slider.step = 1
		slider.value = int(extras.get(str(slider_spec.key), least))
		## On the phone a finger's height (it stood 22 points tall, under the 28 point floor;
		## December 5, 2026): the whole bar takes the press, wherever the grabber is drawn.
		slider.custom_minimum_size = Vector2(DeepUi.pt(200), DeepUi.pt(44)) if DeepUi.phone else Vector2(240, 26)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_child(slider)
		DeepUi.label(row, str(most), 12, DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var unit_word: String = str(slider_spec.get("unit", ""))
		var readout := DeepUi.label(row, "%d %s" % [int(slider.value), unit_word], 14, DeepUi.ORE)
		readout.custom_minimum_size.x = 90
		var extra_key: String = str(slider_spec.key)
		## A spec's `preview` ((value) -> words) says what this much most likely does, under the
		## slider, as it moves (the well's likeliest prizes: review card N8, December 6, 2026); it
		## stands in the general `hint`'s place, which it then carries as its tooltip.
		var preview: Callable = slider_spec.get("preview", Callable())
		## (Held in an array: a lambda keeps a copy of a plain local as it stood when it was made.)
		var hint_at: Array = [null]
		var hint_words: String = str(slider_spec.get("hint", ""))
		if preview.is_valid():
			hint_words = str(preview.call(int(slider.value)))
		slider.value_changed.connect(func(value: float) -> void:
			extras[extra_key] = int(value)
			readout.text = "%d %s" % [int(value), unit_word]
			if preview.is_valid() and hint_at[0] is Label and is_instance_valid(hint_at[0]):
				(hint_at[0] as Label).text = str(preview.call(int(value)))
			if _confirm != null and is_instance_valid(_confirm):
				_confirm.disabled = payload().is_empty())
		var top := DeepUi.icon_button(row, "rise", "Max", func() -> void: slider.value = most, 12, DeepUi.ORE)
		slab_keys(top, false, DeepUi.ORE)
		## What more does, from the rule (DeepOddities.well_rung: the more thrown, the higher up
		## the ladder the draw centres and the wider it reaches, climbing fastest for the first
		## coins); the slider said nothing (December 5, 2026). A slider spec may say it.
		if not hint_words.is_empty():
			var hint: Label = DeepUi.wrap(_extras_box, hint_words, 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER, DeepUi.pt(330) if DeepUi.phone else 440.0)
			hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			hint.name = "SliderHint"
			hint_at[0] = hint
			if preview.is_valid():
				## Two lines kept for it whatever it says, so nothing on the sheet moves as it changes.
				hint.custom_minimum_size.y = ceilf(hint.get_theme_font("font").get_height(hint.get_theme_font_size("font_size")) * 2.0 + 4.0)
				hint.tooltip_text = str(slider_spec.get("hint", ""))

func _face_count(tone: Color) -> void:
	## Faces chosen several at a time: how many of the most, and each one chosen as a chip naming
	## its die and its number (a click puts it back), so a face on another die is not forgotten.
	var faces: Dictionary = spec.get("faces", {})
	var chosen: Array = chosen_faces()
	var most: int = face_most()
	var row := DeepUi.hbox(_extras_box, 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.name = "FaceCount"
	var count := DeepUi.stat(row, "check", "%d of %d chosen" % [chosen.size(), most], tone if not chosen.is_empty() else DeepUi.MUTED, 13)
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dice: Array = []
	for slot in spec.get("slots", []):
		if str(slot.key) == str(faces.get("of", "")):
			dice = slot.get("items", [])
	for entry in chosen:
		var die: Dictionary = {}
		for item in dice:
			if str(item.get("id", "")) == str(entry.get("die_id", "")):
				die = item
		var list: Array = die.get("faces", [])
		var at: int = int(entry.get("face", -1))
		if at < 0 or at >= list.size():
			continue
		var face: Dictionary = list[at]
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", DeepUi.capsule(chip, DeepUi.SLATE_LOW.lerp(tone, 0.22), tone, 2, 8, 2))
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.tooltip_text = "Click to put it back"
		row.add_child(chip)
		var said := DeepUi.hbox(chip, 4)
		said.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var drawn: Control = DiceIcons.picker_face(20.0, int(face.get("value", 0)), DiceIcons.die_palette(die).body, str(die.get("shape", "D6")), true, DiceIcons.face_text(int(face.get("value", 0)), str(face.get("kind", "plain"))))
		drawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		said.add_child(drawn)
		DeepUi.label(said, DeepDice.describe(die), 11, DeepUi.PAPER).mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.icon(said, "cross_out", 11, DeepUi.MUTED).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var die_id: String = str(entry.get("die_id", ""))
		chip.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				pick_face(str(faces.key), [at], die_id)
				chip.accept_event())

func _lay_faces() -> void:
	## The chosen die's faces as chips in even rows, every face shown: 32 px faces (the picker's
	## own) in rows of up to `FACES_PREFERRED`, and past `ROWS_PREFERRED` rows wider rows, as
	## wide as the screen allows, before a smaller face; a smaller face (28, 24, 20) only when
	## even the widest rows would stand the sheet taller than the room above the dock. A d20 is
	## two rows of ten, a d30 three of ten, a d50 three of seventeen, a d100 four of twenty-five,
	## all at 32 px on the 1600 × 900 canvas. Only a die that fits at none of the sizes has its
	## like faces (the same number and etching) share a chip, "12 ×4", which picks one of them.
	if _faces_job.is_empty():
		return
	var job: Dictionary = _faces_job
	_faces_job = {}
	var holder: VBoxContainer = job.holder
	if not is_instance_valid(holder):
		return
	var faces: Dictionary = job.faces
	var die: Dictionary = job.die
	var tone: Color = job.tone
	var list: Array = die.get("faces", [])
	## Cutting with the chisel: every face stays on show, the ones this cut cannot take dimmed.
	var cutting: bool = spec.has("chisel")
	var way: int = int(extras.get("way", 1))
	var lowering: bool = bool(faces.get("lowering", false)) and not cutting
	var blanks: bool = bool(faces.get("blanks", true))
	var chips: Array = face_groups(list, lowering, blanks, false)
	var wide: float = face_room_width()
	var tall: float = face_room_height()
	var edges: Array = FACE_EDGES
	if cutting and DeepUi.phone:
		edges = CHISEL_PHONE_EDGES.map(func(e: float) -> float: return DeepUi.pt(e))
	elif DeepUi.phone:
		## A finger's chips (the carver's "Which face?" faces drew about 15 points, under the 28
		## point floor; December 5, 2026): in points, the chip with its pad at least 28.
		edges = PHONE_FACE_EDGES.map(func(e: float) -> float: return DeepUi.pt(e))
	var layout: Dictionary = face_layout(chips.size(), wide, tall, edges)
	if layout.is_empty():
		chips = face_groups(list, lowering, blanks, true)
		layout = face_layout(chips.size(), wide, tall, edges)
	if layout.is_empty():
		## Past anything the mine makes: the smallest face, as many rows as it takes.
		var least: float = float(edges[edges.size() - 1])
		var across: int = maxi(1, int(floor((wide + FACE_GAP) / (least + FACE_PAD * 2.0 + FACE_GAP))))
		layout = {"edge": least, "across": across, "rows": ceili(float(chips.size()) / float(across))}
	var edge: float = float(layout.edge)
	var per_row: int = int(layout.across)
	holder.set_meta("layout", layout)
	var multi: bool = face_most() > 1
	var chosen: int = -1 if multi else int(extras.get(str(faces.key), -1))
	var die_id: String = str(die.get("id", ""))
	## The face the chisel last cut, on this die: lit, and made to kick once as it comes back.
	var last: Dictionary = spec.get("chisel", {}).get("last", {})
	var cuts_now: int = int(spec.get("chisel", {}).get("cuts", 0))
	if cutting:
		chosen = int(last.get("face", -1)) if str(last.get("die_id", "")) == die_id else -1
	## Faces chosen several at a time: this die's, by index.
	var chosen_here: Array = []
	if multi:
		for entry in chosen_faces():
			if str(entry.get("die_id", "")) == die_id:
				chosen_here.append(int(entry.get("face", -1)))
	var body: Color = DiceIcons.die_palette(die).body
	var shape: String = str(die.get("shape", "D6"))
	var key: String = str(faces.key)
	var row: HBoxContainer = null
	for at in range(chips.size()):
		if at % per_row == 0:
			row = DeepUi.hbox(holder, int(FACE_GAP))
			row.alignment = BoxContainer.ALIGNMENT_CENTER
		var group: Dictionary = chips[at]
		var indices: Array = group.indices
		var face_kind: String = str(group.kind)
		var value: int = int(group.value)
		var lit: bool = indices.has(chosen) or indices.any(func(i: Variant) -> bool: return chosen_here.has(int(i)))
		var pick := PanelContainer.new()
		pick.add_theme_stylebox_override("panel", pick_box(lit, tone, float(int(FACE_PAD))))
		pick.mouse_filter = Control.MOUSE_FILTER_STOP
		pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pick.set_meta("faces", indices)
		row.add_child(pick)
		var chip := DeepUi.hbox(pick, 3)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		## The face the picker always drew at 32; a smaller face keeps its number readable.
		var text: String = DiceIcons.face_text(value, face_kind)
		var drawn: Control = DiceIcons.face(edge, value, body, shape, lit, text) if edge >= 32.0 else DiceIcons.picker_face(edge, value, body, shape, lit, text)
		drawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(drawn)
		if indices.size() > 1:
			var count := DeepUi.label(chip, "×%d" % indices.size(), 10, DeepUi.MUTED)
			count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		## What is etched into it, and how many faces the chip stands for.
		var said: Array = []
		if indices.size() > 1:
			said.append("%d faces of %s" % [indices.size(), text])
		if face_kind != "plain":
			said.append("%s: %s" % [DeepDice.etching_name(face_kind), str(DeepContent.etching(face_kind).get("text", ""))])
		if cutting:
			## A click is a cut, at once: up or down as the switch says (a right-click always
			## lowers). A face the cut cannot take (a blank or a 1, lowering) stays, dimmed.
			var lowerable: bool = face_kind != "blank" and value > 1
			var takes: bool = way > 0 or lowerable
			if not takes:
				pick.modulate = Color(1, 1, 1, 0.35)
				pick.mouse_default_cursor_shape = Control.CURSOR_ARROW
			said.push_front(("Raise it: %s → %d" % [text, value + 1]) if way > 0 else (("Lower it: %s → %d" % [text, value - 1]) if lowerable else "A %s cannot be lowered" % ("blank face" if face_kind == "blank" else "1")))
			if not DeepUi.phone and way > 0 and lowerable:
				said.append("Right-click: lower it to %d" % (value - 1))
			pick.tooltip_text = "\n".join(said)
			var first: int = int(indices[0])
			pick.gui_input.connect(func(event: InputEvent) -> void:
				if not (event is InputEventMouseButton and event.pressed):
					return
				if event.button_index == MOUSE_BUTTON_LEFT and takes:
					_cut(die_id, first, way)
					pick.accept_event()
				elif event.button_index == MOUSE_BUTTON_RIGHT and lowerable:
					_cut(die_id, first, -1)
					pick.accept_event())
			if lit and cuts_now != _kicked_cuts and not DeepUi.headless() and is_inside_tree():
				## Kicked once it is laid out, with the cut's +1 (or -1) rising off it.
				_kicked_cuts = cuts_now
				var step: int = int(last.get("way", 1))
				var held: WeakRef = weakref(pick)
				get_tree().create_timer(0.05).timeout.connect(func() -> void:
					var cut_face: Control = held.get_ref() as Control
					if cut_face == null or not cut_face.is_inside_tree():
						return
					DeepUi.pulse(cut_face, 1.25, 0.35)
					DeepUi.float_text(self, cut_face.get_global_rect().get_center() - get_global_rect().position - Vector2(0, cut_face.size.y * 0.6), "+1" if step > 0 else "-1", DeepUi.GOOD if step > 0 else DeepUi.ACCENT, 16, 22.0, 0.9))
			continue
		pick.tooltip_text = "\n".join(said)
		pick.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				pick_face(key, indices, die_id)
				pick.accept_event())

func face_room_width() -> float:
	## How wide a row of faces may run: the screen less `SIDE_ROOM` a side and the sheet's own
	## padding.
	var screen: float = size.x if size.x > 1.0 else 1600.0
	var pad: float = _block.get_theme_stylebox("panel").get_minimum_size().x if _block != null else 36.0
	return screen - SIDE_ROOM * 2.0 - pad

func face_room_height() -> float:
	## How tall the faces may stand: the room above whatever holds the foot of the screen (the
	## dock), less the margins `_place` keeps and the rest of the sheet as built without them.
	var screen: float = size.y if size.y > 1.0 else 900.0
	var room: float = maxf(0.0, screen - floor_height) - 12.0 - 16.0
	var rest: float = _block.get_combined_minimum_size().y if _block != null else 0.0
	return room - rest

func pick_face(key: String, indices: Array, die_id: String = "") -> void:
	## A chip of the face picker clicked: the face it stands for goes into `extras[key]` as a
	## real index of the die's faces. A chip standing for several like faces picks the first of
	## them that is not already chosen; one of them already chosen stays.
	## Several at a time (`face_most` over 1): the click toggles. A chip with a face of this die
	## already chosen puts it back; else the first of its faces not yet chosen is added, up to
	## the most (past it, nothing, and a soft refusal).
	if indices.is_empty():
		return
	if face_most() > 1:
		var held: Array = chosen_faces()
		for at in range(held.size()):
			if str(held[at].get("die_id", "")) == die_id and indices.has(int(held[at].get("face", -1))):
				held.remove_at(at)
				extras[key] = held
				DeepAudio.play("ui_toggle", {"volume": 0.6})
				_build()
				changed.emit()
				return
		if held.size() >= face_most():
			DeepAudio.play("ui_back", {"volume": 0.6})
			return
		held.append({"die_id": die_id, "face": int(indices[0])})
		extras[key] = held
		DeepAudio.play("ui_toggle", {"volume": 0.7})
		_build()
		changed.emit()
		return
	var chosen: int = int(extras.get(key, -1))
	if indices.has(chosen):
		return
	DeepAudio.play("ui_toggle", {"volume": 0.7})
	extras[key] = int(indices[0])
	_build()

static func face_layout(count: int, wide: float, tall: float, edges: Array = FACE_EDGES) -> Dictionary:
	## {edge, across, rows} for `count` chips in a room `wide` × `tall`, or {} when they fit at
	## no edge of `FACE_EDGES`. At each edge, largest first: rows of up to `FACES_PREFERRED`
	## while that is no more than `ROWS_PREFERRED` rows, else `ROWS_PREFERRED` wider rows (or
	## as few as the width allows); if the height does not hold those, the fewest rows the width
	## allows. The chips are then shared evenly between the rows.
	for size_now in edges:
		var edge: float = float(size_now)
		var step: float = edge + FACE_PAD * 2.0 + FACE_GAP
		var across_most: int = int(floor((wide + FACE_GAP) / step))
		var rows_most: int = int(floor((tall + FACE_GAP) / step))
		if across_most < 1 or rows_most < 1 or count < 1:
			continue
		var rows: int = ceili(float(count) / float(mini(across_most, FACES_PREFERRED)))
		if rows > ROWS_PREFERRED:
			rows = maxi(ROWS_PREFERRED, ceili(float(count) / float(across_most)))
		if rows > rows_most:
			rows = ceili(float(count) / float(across_most))
		if rows <= rows_most:
			return {"edge": edge, "across": ceili(float(count) / float(rows)), "rows": rows}
	return {}

static func face_groups(list: Array, lowering: bool, blanks: bool, grouped: bool = false) -> Array:
	## The chips a die's faces make, as {value, kind, indices}: one a face, or when `grouped`
	## one for every number-and-etching the die shows, in the order the die first shows them.
	## A face that cannot be lowered (a 1, a blank) is left out when `lowering`, and blanks when
	## `blanks` is off.
	var out: Array = []
	var by_key: Dictionary = {}
	for index in range(list.size()):
		var face: Dictionary = list[index]
		var kind: String = str(face.get("kind", "plain"))
		var value: int = int(face.get("value", 0))
		if lowering and (kind == "blank" or value <= 1):
			continue
		if not blanks and kind == "blank":
			continue
		var key: String = "%d|%s" % [value, kind]
		if grouped and by_key.has(key):
			out[int(by_key[key])].indices.append(index)
			continue
		by_key[key] = out.size()
		out.append({"value": value, "kind": kind, "indices": [index]})
	return out

# --- the chisel ------------------------------------------------------------------------------------
##
## The carver's chisel (review card M3): the die in the slot, a switch for which way a cut goes,
## and every face a button that cuts at once. Over them, the chisel's wear: a notch for each cut
## it can make, the next lit in the colour of how likely it is to be the last.

func _cut(die_id: String, face: int, way: int) -> void:
	## One cut sent: the faces wait on its answer (the sheet is opened again with the new die).
	if _cut_pending or die_id.is_empty():
		return
	_cut_pending = true
	DeepAudio.play("dice_lock", {"volume": 0.8})
	confirmed.emit(_key, {"die_id": die_id, "face": face, "way": way})

func _chisel_down() -> void:
	## Put down after a cut or more: the work is done with every cut it made.
	if not is_open():
		return
	DeepAudio.play("ui_confirm", {"volume": 0.8})
	var was: String = _key
	close()
	confirmed.emit(was, {"done": true})

func _chisel_key(cut_already: bool) -> void:
	## The chisel's way out, in the room's corner: "Never mind" puts it back before a cut,
	## "Put the chisel down" ends the work after one, every cut kept.
	_corner = DeepUi.way_out("Put the chisel down" if cut_already else "Never mind", _chisel_down if cut_already else cancel, false,
		"The work is done with every cut it made." if cut_already else "Put the chisel back: nothing is cut.", "chisel")
	_corner.name = "PutDown" if cut_already else "NeverMind"
	add_child(_corner)
	## Its words know how wide they stand only once laid out: placed again then, the sheet too.
	_corner.minimum_size_changed.connect(_place, CONNECT_DEFERRED)
	if not DeepUi.headless() and is_inside_tree():
		DeepUi.pop_in(_corner, 0.06, 0.9, 0.16)

func _drop_corner() -> void:
	if _corner != null and is_instance_valid(_corner):
		_corner.queue_free()
	_corner = null

func corner_key() -> Button:
	## The chisel's corner key while one stands, else null (for the room and the tests).
	return _corner if _corner != null and is_instance_valid(_corner) else null

func _chisel_switch(tone: Color) -> void:
	## Which way the next cut goes, as two keys over the faces; and what a click (a tap) does.
	var way: int = int(extras.get("way", 1))
	var row := DeepUi.hbox(_extras_box, 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.name = "ChiselWay"
	for entry in [[1, "rise", "Raise"], [-1, "fall", "Lower"]]:
		var on: bool = int(entry[0]) == way
		var to: int = int(entry[0])
		var button := DeepUi.icon_button(row, str(entry[1]), str(entry[2]), func() -> void:
			if int(extras.get("way", 1)) == to:
				return
			DeepAudio.play("ui_toggle", {"volume": 0.6})
			extras["way"] = to
			_build(), 13 if DeepUi.phone else 14, tone if on else DeepUi.MUTED)
		slab_keys(button, on, tone)
		button.custom_minimum_size = Vector2(DeepUi.pt(84), DeepUi.pt(30)) if DeepUi.phone else Vector2(120, 36)
	## The phone says what a tap does beside the keys, in a short room; the desk under them.
	if DeepUi.phone:
		DeepUi.label(row, "then tap a face", 12, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return
	var said: String = "Click a face to raise it by 1. Right-click lowers it." if way > 0 else "Click a face to lower it by 1."
	DeepUi.label(_extras_box, said, 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)

func _chisel_wear(parent: Control, tone: Color) -> void:
	## The chisel's wear over the faces: its notches and a line for the cut to come.
	var chisel: Dictionary = spec.get("chisel", {})
	var cuts: int = int(chisel.get("cuts", 0))
	var odds: Array = chisel.get("odds", [])
	var most: int = maxi(1, int(chisel.get("most", odds.size())))
	var row := DeepUi.hbox(parent, 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.name = "ChiselWear"
	DeepUi.icon(row, "chisel", DeepUi.glyph_px(13) if DeepUi.phone else 20.0, tone).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var meter := ChiselMeter.new(cuts, most, odds, tone)
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(meter)
	var risk: float = float(odds[cuts]) if cuts < odds.size() else 100.0
	var words: String
	if risk <= 0.0:
		words = "Cut %d of up to %d · it cannot break on this one" % [cuts + 1, most]
	elif risk >= 100.0:
		words = "Cut %d · its last: it breaks on this one" % (cuts + 1)
	else:
		words = "Cut %d of up to %d · %d%% it breaks on this one" % [cuts + 1, most, int(round(risk))]
	if DeepUi.phone:
		## Shorter in the phone's short room.
		words = ("Cut %d of %d · sure" % [cuts + 1, most]) if risk <= 0.0 else (("Cut %d · its last" % (cuts + 1)) if risk >= 100.0 else "Cut %d of %d · %d%% it breaks" % [cuts + 1, most, int(round(risk))])
	DeepUi.label(row, words, 12 if DeepUi.phone else 13, risk_tone(risk)).size_flags_vertical = Control.SIZE_SHRINK_CENTER

static func risk_tone(risk: float) -> Color:
	## Sure is green, a fair chance gold, likely red.
	if risk <= 0.0:
		return DeepUi.GOOD
	return DeepUi.ACCENT if risk < 50.0 else DeepUi.BAD

class ChiselMeter extends Control:
	## A notch for every cut the chisel can make, slanted like its edge: the cuts made worn grey,
	## the next lit in the colour of its risk, the rest waiting dim in theirs.
	var cuts: int = 0
	var most: int = 5
	var odds: Array = []
	var tone: Color = DeepUi.ACCENT
	var _notch: Vector2
	var _gap: float
	func _init(made: int, total: int, chances: Array, in_tone: Color) -> void:
		cuts = made
		most = total
		odds = chances
		tone = in_tone
		_notch = Vector2(DeepUi.pt(13), DeepUi.pt(9)) if DeepUi.phone else Vector2(20, 14)
		_gap = DeepUi.pt(3) if DeepUi.phone else 4.0
		custom_minimum_size = Vector2(float(most) * _notch.x + float(most - 1) * _gap, _notch.y)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var lean: float = _notch.y * 0.35
		for index in range(most):
			var x: float = float(index) * (_notch.x + _gap)
			var shape := PackedVector2Array([Vector2(x + lean, 0), Vector2(x + _notch.x, 0), Vector2(x + _notch.x - lean, _notch.y), Vector2(x, _notch.y)])
			var risk: float = float(odds[index]) if index < odds.size() else 100.0
			var hue: Color = DeepUi.GOOD if risk <= 0.0 else (DeepUi.ACCENT if risk < 50.0 else DeepUi.BAD)
			var rim := shape.duplicate()
			rim.append(shape[0])
			if index < cuts:
				draw_colored_polygon(shape, Color(0.42, 0.44, 0.48, 0.9))
				draw_polyline(rim, Color(0.62, 0.64, 0.68), 1.0, true)
			elif index == cuts:
				draw_colored_polygon(shape, Color(hue, 0.85))
				draw_polyline(rim, DeepUi.PAPER, 1.5, true)
			else:
				draw_colored_polygon(shape, DeepUi.INK.lerp(hue, 0.16))
				draw_polyline(rim, Color(hue, 0.55), 1.0, true)

class SlotRing extends Control:
	## The ring a slot is: dashed and dim while empty, whole and lit in the room's color once
	## something is in it. Round for a stone, a square with cut corners for a die.
	var kind: String = "stone"
	var filled: bool = false
	var tone: Color = DeepUi.ACCENT
	func _init(of_kind: String, is_filled: bool, in_tone: Color) -> void:
		kind = of_kind
		filled = is_filled
		tone = in_tone
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var centre := size * 0.5
		var radius: float = minf(size.x, size.y) * 0.47
		draw_circle(centre, radius, DeepUi.INK.lerp(tone, 0.12 if filled else 0.05))
		if filled:
			draw_arc(centre, radius, 0.0, TAU, 64, tone, 3.0, true)
			draw_arc(centre, radius * 0.86, 0.0, TAU, 64, Color(tone, 0.3), 1.0, true)
			return
		for arc in range(10):
			var angle: float = TAU * float(arc) / 10.0
			draw_arc(centre, radius, angle, angle + TAU / 16.0, 10, Color(tone, 0.6), 2.5, true)

static func pick_box(lit: bool, tone: Color, pad: float) -> StyleBox:
	## A face, an inclusion or a way to pick on the sheet: the Poster's slate slab, lifted on a hard
	## shadow and outlined in its tone when chosen (verify-b, November 30, 2026: the old ledger tile).
	var box: DeepUi.PosterBox = DeepUi.poster_box(DeepUi.SLATE_HI if lit else DeepUi.SLATE_LO, DeepUi.family(tone).shadow if lit else Color(0, 0, 0, 0), 4.0 if lit else 0.0, 4.0, pad)
	if lit:
		box.line = tone
		box.line_width = 2.0
	return box

static func slab_keys(button: Button, on: bool, tone: Color) -> void:
	## A small key on the sheet (Max, Raise, Lower) on the Poster's slabs: slate, lighter under the
	## pointer, outlined in its tone while it is the one set, the paper ring for the focus.
	for state in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, pick_box(on, tone, 8.0))
	for state in ["hover", "pressed", "hover_pressed"]:
		var hot: DeepUi.PosterBox = pick_box(on, tone, 8.0)
		hot.fill = DeepUi.LINE if not on else hot.fill
		button.add_theme_stylebox_override(state, hot)
	button.add_theme_stylebox_override("focus", DeepUi.focus_box(4.0))
	button.add_theme_color_override("font_color", DeepUi.PAPER if on else DeepUi.MUTED)
	button.add_theme_color_override("font_hover_color", DeepUi.PAPER)
