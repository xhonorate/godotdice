extends RefCounted
## The keystones on screen (December 8, 2026; docs/RUN_SHAPE.md "Keystones and laws"): the three
## sockets of the Rift's door on the run's strip, the key rock's words and its bill at a vein, and
## the card a freed keystone is taken or left from. The rules are the sim's (sim/descent.gd, "the
## keystones"); the drawings are view/run/keystone_marks.gd. What needs the screen reaches it
## through `_screen`; what does not (the words, the strip's row, a law's pill) is static, so the
## fight and the conquest sheet can use it without one.

## The screen this part belongs to (view/run/descent_screen.gd), untyped as the other parts keep it.
var _screen

const KeystoneMarks = preload("res://view/run/keystone_marks.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")

## The one line under every law, wherever it is said (the owner, round 8).
const HELPER: String = "Applies to players as well as enemies."
## Under "Leave it in the rock" on the freed keystone's card. Still up for the owner's yes
## (round 9, KP3): empty takes the line away.
const LEAVE_NOTE: String = "The Rift stays shut"
## A keystone whose law the owner has not picked yet (the Prism's and the Crown's).
const UNWRITTEN: String = "Its law is not written yet."
const RIFT_TONE := Color("a9a0ff")
const DOOR_FILL := Color("161c33")
const LAW_FILL := Color("1a1d3c")
const PILL_FILL := Color("0a0d18")
const NUMBER_WORDS: Array = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]

## The freed keystone's card, while it is up, and what it was built for.
var _card: Control = null
## How long a freed keystone's card waits before it rises: the last swing's pick lands and the
## keystone comes out of the rock first.
const CARD_WAIT := 1.0
## The cracked key rock's bill, pinned over it on the phone.
var _tag: PanelContainer = null

func _init(screen) -> void:
	_screen = screen

# --- words ---------------------------------------------------------------------------------------

static func law_name(law: String) -> String:
	return str(DeepContent.law(law).get("name", ""))

static func law_text(law: String) -> String:
	## A law's one sentence, or that it is not written yet.
	var text: String = DeepContent.law_text(law)
	return text if not text.is_empty() else UNWRITTEN

static func mine_of_law(law: String) -> String:
	## The mine whose keystone carries this law ("" for none).
	if law.is_empty():
		return ""
	for key in DeepContent.section("mines"):
		if str(DeepContent.keystone(str(key)).get("law", "")) == law:
			return str(key)
	return ""

static func of_mine(mine_name: String) -> String:
	## "The Quarry's", "The Seeps'".
	return mine_name + ("'" if mine_name.ends_with("s") else "'s")

static func count_words(count: int) -> String:
	return str(NUMBER_WORDS[count]) if count >= 0 and count < NUMBER_WORDS.size() else str(count)

static func stuck_words(left: int) -> String:
	## The vein's line once the key rock has cracked.
	return "A keystone is stuck fast in the rock. %s more %s it." % [count_words(left).capitalize(), "swing frees" if left == 1 else "swings free"]

static func bill_words(bill: Dictionary) -> String:
	## "6, 7, 8, then 9 HP: 30 HP to free it".
	var costs: Array = bill.get("costs", [])
	if costs.is_empty():
		return ""
	if int(bill.get("total", 0)) <= 0:
		return "No health to free it"
	var said: Array = costs.map(func(c: Variant) -> String: return str(int(c)))
	var each: String = str(said[0]) if said.size() == 1 else ("%s, then %s" % [", ".join(said.slice(0, said.size() - 1)), str(said[said.size() - 1])] if said.size() > 2 else "%s, then %s" % [str(said[0]), str(said[1])])
	if said.size() == 1:
		return "%s HP to free it" % each
	return "%s HP: %d HP to free it" % [each, int(bill.get("total", 0))]

static func slot_words(run: Dictionary, slot: Dictionary, place: int) -> String:
	## One socket of the door, said: the keystone, where it stands, and its law.
	var numeral: String = ["I", "II", "III", "IV", "V"][clampi(place, 0, 4)]
	var mine_key: String = str(slot.get("mine", ""))
	if mine_key.is_empty():
		return "%s · A keystone of the mine chosen at the fork." % numeral
	var mine_name: String = DeepContent.mine_name(mine_key)
	var here: bool = mine_key == str(run.get("mine", ""))
	var where: String = ""
	match str(slot.get("state", "")):
		"taken": where = "taken"
		"left": where = "left in the rock. The Rift stays shut"
		"freed": where = "freed, and waiting on the party's word"
		"cracked": where = "cracked open in a vein, not freed yet"
		_: where = ("still in the rock: look for a vein in this mine" if here else "left behind in %s rock" % of_mine(("the " + mine_name.trim_prefix("The ")) if mine_name.begins_with("The ") else mine_name))
	var law: String = str(slot.get("law", ""))
	var said: String = "%s · %s: %s." % [numeral, str(slot.get("name", "")), where]
	if law_name(law).is_empty():
		return "%s\n%s" % [said, UNWRITTEN]
	return "%s\n%s: %s %s" % [said, law_name(law), law_text(law), HELPER]

static func tracker_tip(run: Dictionary) -> String:
	var slots: Array = DeepDescent.keystone_slots(run)
	var held: int = DeepDescent.party_keystones(run).size()
	var lines: PackedStringArray = ["The Rift's door: %d of %d keystones. With all of them the way down opens past the last boss." % [held, slots.size()]]
	for place in range(slots.size()):
		lines.append(slot_words(run, slots[place], place))
	return "\n".join(lines)

static func tracker_key(run: Dictionary) -> String:
	## What the strip's row shows, as a string: laid again only when it changes.
	if not DeepDescent.keystones_on(run):
		return ""
	var said: Array = []
	for slot in DeepDescent.keystone_slots(run):
		said.append("%s=%s" % [str(slot.get("mine", "")), str(slot.get("state", ""))])
	return ",".join(said)

# --- the strip's row ----------------------------------------------------------------------------

static func socket(parent: Node, slot: Dictionary, edge: float, place: int = 0) -> TextureRect:
	## One of the door's sockets: the keystone held, a socket cut to a known mine's keystone, or
	## the blank for a mine not chosen yet. One left in its rock is its socket, in coral.
	var mine_key: String = str(slot.get("mine", ""))
	var state: String = str(slot.get("state", ""))
	var mark := KeystoneMarks.mark(parent, mine_key if not mine_key.is_empty() else KeystoneMarks.BLANK, edge, "held" if state == "taken" else ("lost" if state == "left" else "socket"))
	mark.name = "Socket%d" % place
	mark.set_meta("mine", mine_key)
	mark.set_meta("state", state)
	return mark

static func tracker(parent: Node, run: Dictionary, edge: float = -1.0) -> HBoxContainer:
	## The door's three sockets in the order the run meets them, the Rift's mark before them and
	## "N of 3" after. Hover it (hold it on the phone) for each keystone and its law.
	var phone: bool = DeepUi.phone
	if edge <= 0.0:
		edge = DeepUi.pt(20) if phone else 30.0
	var row := DeepUi.hbox(parent, int(DeepUi.pt(3)) if phone else 6)
	row.name = "Keystones"
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rift := DeepUi.label(row, "∞", 15 if phone else 22, RIFT_TONE)
	rift.add_theme_font_override("font", DeepUi.bold_font())
	rift.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slots: Array = DeepDescent.keystone_slots(run)
	for place in range(slots.size()):
		Tips.says(socket(row, slots[place], edge, place), slot_words(run, slots[place], place))
	var held: int = DeepDescent.party_keystones(run).size()
	## In the Rift the door is behind the party, and what counts is the laws carried, the Rift's
	## remembered keystones among them (K3, December 15, 2026).
	var in_rift: bool = DeepContent.is_endless(str(run.get("mine", "")))
	if in_rift:
		for extra in DeepDescent.carried_keystones(run):
			if not slots.any(func(s: Dictionary) -> bool: return str(s.get("mine", "")) == str(extra)):
				Tips.says(socket(row, DeepDescent.keystone_of(run, str(extra)), edge, slots.size()), slot_words(run, DeepDescent.keystone_of(run, str(extra)), slots.size()))
	var laws: int = DeepDescent.party_laws(run).size()
	var count := DeepUi.label(row, ("%s" % DeepUi.plural(laws, "law")) if in_rift else ("%d of %d" % [held, slots.size()]), 11 if phone else 13, DeepUi.GOLD_HI if held >= slots.size() and not slots.is_empty() else Color("c9c4ff"))
	count.name = "Count"
	count.add_theme_font_override("font", DeepUi.bold_font())
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row

# --- a law's pill, in a fight ---------------------------------------------------------------------

static func law_pill(parent: Node, law: String) -> PanelContainer:
	## A law in force, beside the fight's turn: its keystone and its name. Hover it (hold it on the
	## phone) and it says the law in full. It answers `pulse` when the law acts.
	var phone: bool = DeepUi.phone
	var mine_key: String = mine_of_law(law)
	var pill := PanelContainer.new()
	pill.name = "LawPill_%s" % law
	pill.set_meta("law", law)
	var style := DeepUi.poster_box(PILL_FILL, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3) if phone else 6.0, 0.0)
	style.content_margin_left = DeepUi.pt(5) if phone else 10.0
	style.content_margin_right = DeepUi.pt(7) if phone else 14.0
	style.content_margin_top = DeepUi.pt(3) if phone else 7.0
	style.content_margin_bottom = DeepUi.pt(3) if phone else 7.0
	pill.add_theme_stylebox_override("panel", style)
	## On the phone as tall as the least a finger wants: it is held for its law.
	if phone:
		pill.custom_minimum_size.y = DeepUi.pt(28)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(pill)
	var row := DeepUi.hbox(pill, int(DeepUi.pt(4)) if phone else 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	KeystoneMarks.mark(row, mine_key, DeepUi.pt(17) if phone else 22.0)
	var name_label := DeepUi.label(row, law_name(law), 12 if phone else 15, KeystoneMarks.light(mine_key))
	name_label.name = "Word"
	name_label.add_theme_font_override("font", DeepUi.bold_font())
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## Its plate hangs under it: the law's name, the keystone it came with, and the law in full.
	var tone: Color = KeystoneMarks.tone(mine_key)
	Tips.attach(pill, func() -> Control: return law_plate(law), {"tone": tone, "below": true})
	return pill

static func law_plate(law: String) -> Control:
	## What a law's pill says when it is hovered or held.
	var mine_key: String = mine_of_law(law)
	return Plates.words(law_name(law), "%s\n%s" % [law_text(law), HELPER], str(DeepContent.keystone(mine_key).get("name", "")), KeystoneMarks.tone(mine_key))

static func pulse(pill: Control) -> void:
	## The law just acted: its pill swells once in its keystone's color.
	if pill == null or not is_instance_valid(pill) or not pill.is_inside_tree():
		return
	var style: StyleBox = pill.get_theme_stylebox("panel")
	var tone: Color = KeystoneMarks.tone(mine_of_law(str(pill.get_meta("law", ""))))
	pill.pivot_offset = pill.size * 0.5
	var tween := pill.create_tween()
	if style is DeepUi.PosterBox:
		var box: DeepUi.PosterBox = style
		var rest: Color = PILL_FILL
		box.fill = tone.darkened(0.35)
		box.emit_changed()
		tween.tween_method(func(t: float) -> void:
			box.fill = tone.darkened(0.35).lerp(rest, t)
			box.emit_changed(), 0.0, 1.0, 0.7)
	tween.parallel().tween_property(pill, "scale", Vector2(1.12, 1.12), 0.09)
	tween.parallel().tween_property(pill, "scale", Vector2.ONE, 0.3).set_delay(0.09)

# --- the vein ------------------------------------------------------------------------------------

func rock() -> Dictionary:
	return DeepDescent.key_rock(_screen.run)

func sync_room() -> void:
	## Away from the rock (walked on, a fight, a held page) the tag and the card go.
	var run: Dictionary = _screen.run
	var at_rock: bool = str(run.get("phase", "")) == "chamber" and str(run.get("chamber", {}).get("kind", "")) in DeepDescent.ROCK_ROOMS 		and not DeepDescent.in_battle(run) and _screen._hold.is_empty() and not _screen._walking
	if not at_rock:
		close_card()
		close_tag()

func chip(box: VBoxContainer, spot: Dictionary) -> bool:
	## What the room's plate says of the key rock under the pointer. Before its first swing it
	## gives nothing away but that it is dark; cracked, it says the keystone and its bill.
	var run: Dictionary = _screen.run
	var unit: Dictionary = _screen.me()
	if not bool(spot.get("cracked", false)):
		var title_row := DeepUi.hbox(box, 8)
		DeepUi.icon(title_row, "ore", 20, Color("b9a8ff"))
		DeepUi.title(title_row, "Dark rock", 18, Color("d6ccff"))
		DeepUi.label(box, "The lamp's light does not get far into it.", 13, DeepUi.MUTED)
		var cost: int = DeepDescent.swing_cost(run, unit)
		DeepUi.stat(box, "heart", "this swing costs %s" % ("nothing" if cost <= 0 else "%d health" % cost), DeepUi.BAD if cost > 0 else DeepUi.GOOD, 12)
		DeepUi.label(box, "Click to strike.", 12, DeepUi.DIM)
		return true
	bill_lines(box, str(spot.get("mine", run.get("mine", ""))), DeepDescent.keystone_bill(run, str(unit.get("id", ""))), true)
	return true

func bill_lines(box: VBoxContainer, mine_key: String, bill: Dictionary, with_hint: bool) -> void:
	## The cracked key rock's tag: the keystone, how many swings it still wants, what each will
	## cost and the whole of it, and that a swing here is never refused.
	var phone: bool = DeepUi.phone
	var title_row := DeepUi.hbox(box, int(DeepUi.pt(4)) if phone else 8)
	KeystoneMarks.mark(title_row, mine_key, DeepUi.pt(17) if phone else 26.0)
	var named := DeepUi.title(title_row, str(DeepContent.keystone(mine_key).get("name", "The keystone")), 14 if phone else 20, Color("e9c98a"))
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if bill.is_empty():
		DeepUi.label(box, "Stuck fast in the rock.", 11 if phone else 14, DeepUi.PAPER).add_theme_font_override("font", DeepUi.bold_font())
		return
	var swings: int = int(bill.get("swings", 0))
	var stuck := DeepUi.label(box, "Stuck fast · %s" % DeepUi.plural(swings, "more swing", "more swings"), 11 if phone else 14, DeepUi.PAPER)
	stuck.add_theme_font_override("font", DeepUi.bold_font())
	DeepUi.stat(box, "heart", bill_words(bill), Color("ff9d8f") if int(bill.get("total", 0)) > 0 else DeepUi.GOOD, 11 if phone else 13)
	var floored: bool = bool(bill.get("floor", false))
	DeepUi.stat(box, "shield", "Freeing it would leave you at 1 HP" if floored else "Never refused: at worst it leaves you at 1 HP", DeepUi.BAD if floored else Color("c9b8ff"), 11 if phone else 13)
	if with_hint:
		DeepUi.label(box, "Click to strike.", 12, DeepUi.DIM)

func close_tag() -> void:
	if _tag != null and is_instance_valid(_tag):
		## Its name goes with it at once: the next tag is found by it.
		_tag.name = "KeystoneTagGone"
		_tag.visible = false
		_tag.queue_free()
	_tag = null

func sync_tag() -> void:
	## The phone has no hover: once the key rock has cracked its bill is pinned over it until the
	## keystone is out.
	var found: Dictionary = rock()
	var unit: Dictionary = _screen.me()
	if not DeepUi.phone or found.is_empty() or not bool(found.get("cracked", false)) or bool(found.get("freed", false)) or not _screen.is_inside_tree():
		close_tag()
		return
	close_tag()
	var tag := PanelContainer.new()
	tag.name = "KeystoneTag"
	var style := DeepUi.poster_box(Color("0a0d18"), Color("4b3f9a"), DeepUi.pt(3), DeepUi.pt(4), DeepUi.pt(6))
	tag.add_theme_stylebox_override("panel", style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen._body.add_child(tag)
	_tag = tag
	bill_lines(DeepUi.vbox(tag, int(DeepUi.pt(1))), str(found.get("mine", "")), DeepDescent.keystone_bill(_screen.run, str(unit.get("id", ""))), false)
	_place_tag.call_deferred(int(found.get("spot", 0)), true)

func _place_tag(spot: int, again: bool) -> void:
	if _tag == null or not is_instance_valid(_tag):
		return
	var want: Vector2 = _tag.get_combined_minimum_size()
	_tag.size = want
	var body: Control = _screen._body
	var at: Rect2 = _screen._stage.pick_rect("spot:%d" % spot)
	var origin: Vector2 = _screen._stage.global_position - body.global_position
	var centre: Vector2 = at.get_center() + origin
	var floor_height: float = _screen._run_dock.height() if _screen._run_dock.visible else 0.0
	## Beside the rock, on the side with more room, clear of the rock itself and of the way out.
	var left_room: float = centre.x - at.size.x * 0.5 - DeepUi.safe_edge_left
	var right_room: float = body.size.x - DeepUi.safe_edge_right - (centre.x + at.size.x * 0.5)
	## Over the key rock, in the band between the vein's line and the rocks' tops, where it
	## covers no rock's seam: under the legend when there is room there, else beside the rock on
	## the side with more of it.
	var under: float = _screen._cross_hint.get_global_rect().end.y - body.global_position.y + DeepUi.pt(3)
	var x: float = centre.x - want.x * 0.5
	var y: float = under
	if under + want.y > centre.y - at.size.y * 0.5:
		x = centre.x + at.size.x * 0.5 + DeepUi.pt(8) if right_room >= want.x + DeepUi.pt(12) and right_room >= left_room * 0.6 else centre.x - at.size.x * 0.5 - DeepUi.pt(8) - want.x
		y = centre.y - want.y - DeepUi.pt(6)
	x = clampf(x, DeepUi.safe_edge_left + DeepUi.pt(4), maxf(DeepUi.safe_edge_left + DeepUi.pt(4), body.size.x - DeepUi.safe_edge_right - want.x - DeepUi.pt(4)))
	y = clampf(y, under, maxf(under, body.size.y - floor_height - want.y - DeepUi.pt(40)))
	_tag.position = Vector2(x, y).round()
	if again and _tag.is_inside_tree():
		_place_tag.call_deferred(spot, false)

# --- the freed keystone's card ------------------------------------------------------------------

func card() -> Control:
	return _card if _card != null and is_instance_valid(_card) else null

func close_card() -> void:
	if _card != null and is_instance_valid(_card):
		## Its name goes with it at once: the next card is found by it.
		_card.name = "KeystoneCardGone"
		_card.visible = false
		_card.queue_free()
	_card = null

func sync_card() -> void:
	## A keystone freed at this vein waits on the party's word: its card stands over the room
	## until everyone still standing has said take or leave (`DeepDescent.keystone_pending`).
	var run: Dictionary = _screen.run
	var pending: Dictionary = DeepDescent.keystone_pending(run)
	var here: bool = str(run.get("phase", "")) == "chamber" and not DeepDescent.in_battle(run) and _screen._hold.is_empty()
	if pending.is_empty() or not here or not _screen.is_inside_tree():
		close_card()
		return
	var key: String = "%s|%s|%s|%s" % [str(pending.get("mine", "")), JSON.stringify(pending.get("votes", {})), str(DeepUi.phone), str(bool(_screen.me().get("downed", false)))]
	if card() != null and str(_card.get_meta("key", "")) == key:
		_place_card(false)
		return
	var fresh: bool = card() == null
	close_card()
	close_tag()
	Tips.hide_all()
	var veil := Control.new()
	veil.name = "KeystoneCard"
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.set_meta("key", key)
	_screen._body.add_child(veil)
	_card = veil
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.024, 0.02, 0.07, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(shade)
	var plate: PanelContainer = build_card(veil, run, pending, str(_screen.local_id), func(choice: String) -> void:
		DeepAudio.play("dice_lock", {"volume": 0.7})
		_screen.command.emit({"kind": "keystone", "choice": choice}))
	plate.name = "Plate"
	_place_card(true)
	if fresh and not DeepUi.headless():
		## It waits for the pick to land and the keystone to come out of the rock whole
		## (VeinFace._free_key; playtest, December 9, 2026), then rises over the room.
		DeepUi.pop_in(plate, CARD_WAIT, 0.94, 0.26)
		shade.modulate.a = 0.0
		var after := veil.create_tween()
		after.tween_interval(CARD_WAIT)
		after.tween_callback(func() -> void: DeepAudio.play("grade_exquisite", {"volume": 0.6}))
		after.tween_property(shade, "modulate:a", 1.0, 0.2)

func _place_card(again: bool) -> void:
	if card() == null:
		return
	var plate: Control = _card.get_node_or_null("Plate")
	var shade: Control = _card.get_node_or_null("Shade")
	if plate == null:
		return
	var body: Control = _screen._body
	var floor_height: float = _screen._run_dock.height() if _screen._run_dock.visible else 0.0
	var want: Vector2 = plate.get_combined_minimum_size()
	plate.size = want
	var room: float = body.size.y - floor_height
	plate.position = Vector2((body.size.x - want.x) * 0.5, maxf(DeepUi.pt(2) if DeepUi.phone else 8.0, (room - want.y) * 0.5)).round()
	if shade != null:
		shade.position = Vector2.ZERO
		## Down to the dock's own edge: the room's last strip of floor is dimmed with the rest,
		## and on the phone the strip behind a party's seat tabs, which stand on the dock
		## (`RunDock._tabs_lift`) with the floor showing between them.
		var tabs: float = _screen._run_dock._tabs_lift() if _screen._run_dock.visible else 0.0
		shade.size = Vector2(body.size.x, room + tabs + (DeepUi.pt(6) if DeepUi.phone else 12.0))
	if again and _card.is_inside_tree():
		_place_card.call_deferred(false)

static func build_card(parent: Node, run: Dictionary, pending: Dictionary, local_id: String, answer: Callable) -> PanelContainer:
	## The card itself (the owner's KP1 as edited in round 8): the keystone, where it was freed
	## and which of the three it is, its name, its law's name, the law in one sentence with the
	## helper line under it, and the two answers. No other words. In a party the votes stand
	## under the answers, as at a fork.
	var phone: bool = DeepUi.phone
	var mine_key: String = str(pending.get("mine", ""))
	var def: Dictionary = DeepContent.keystone(mine_key)
	var law: String = str(def.get("law", ""))
	var tone: Color = KeystoneMarks.tone(mine_key)
	var slots: Array = DeepDescent.keystone_slots(run)
	var place: int = 1
	for index in range(slots.size()):
		if str(slots[index].get("mine", "")) == mine_key:
			place = index + 1
	var me: Dictionary = DeepDescent.player(run, local_id)
	var can_say: bool = not me.is_empty() and not bool(me.get("downed", false))
	var said: String = str(pending.get("votes", {}).get(local_id, ""))
	var plate := PanelContainer.new()
	var style := DeepUi.poster_box(Color("141016"), Color(0, 0, 0, 0), 0.0, DeepUi.pt(8) if phone else 16.0, 0.0)
	style.line = tone
	style.line_width = DeepUi.pt(2) if phone else 4.0
	style.content_margin_left = DeepUi.pt(16) if phone else 40.0
	style.content_margin_right = DeepUi.pt(16) if phone else 40.0
	style.content_margin_top = DeepUi.pt(8) if phone else 14.0
	style.content_margin_bottom = DeepUi.pt(10) if phone else 30.0
	plate.add_theme_stylebox_override("panel", style)
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(plate)
	var stone_edge: float = DeepUi.pt(92) if phone else 146.0
	var freed: String = ("FREED · %d OF %d" % [place, slots.size()]) if phone else ("FREED FROM %s ROCK · %d OF %d" % [of_mine(DeepContent.mine_name(mine_key)).to_upper(), place, slots.size()])
	var across: BoxContainer = DeepUi.hbox(plate, int(DeepUi.pt(14))) if phone else DeepUi.vbox(plate, 6)
	## The keystone and what it is called.
	var head := DeepUi.vbox(across, int(DeepUi.pt(2)) if phone else 2)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	if phone:
		head.custom_minimum_size.x = DeepUi.pt(170)
	var stone_frame := Control.new()
	stone_frame.custom_minimum_size = Vector2(stone_edge, stone_edge)
	stone_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stone_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(stone_frame)
	var glow := TextureRect.new()
	glow.texture = DeepUi.glow_texture()
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.modulate = Color(tone, 0.42)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.position = Vector2(-stone_edge * 0.3, -stone_edge * 0.2)
	glow.size = Vector2(stone_edge * 1.6, stone_edge * 1.4)
	stone_frame.add_child(glow)
	var stone := KeystoneMarks.mark(stone_frame, mine_key, stone_edge)
	stone.name = "Stone"
	stone.position = Vector2.ZERO
	stone.size = Vector2(stone_edge, stone_edge)
	var where := DeepUi.label(head, freed, 11 if phone else 14, tone, HORIZONTAL_ALIGNMENT_CENTER)
	where.name = "Freed"
	where.add_theme_font_override("font", DeepUi.bold_font())
	var named := DeepUi.facet_name(head, str(def.get("name", "The keystone")), 17 if phone else 42, DeepUi.PAPER, KeystoneMarks.dark(mine_key), HORIZONTAL_ALIGNMENT_CENTER)
	named.name = "Name"
	named.uppercase = false
	if not law_name(law).is_empty():
		var law_label := DeepUi.label(head, law_name(law), 11 if phone else 16, KeystoneMarks.light(mine_key), HORIZONTAL_ALIGNMENT_CENTER)
		law_label.name = "LawName"
		law_label.add_theme_font_override("font", DeepUi.semibold_font())
	## Its law, said once, and the two answers.
	var body := DeepUi.vbox(across, int(DeepUi.pt(8)) if phone else 18)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	if not phone:
		DeepUi.gap(body, 2.0)
	var law_box := PanelContainer.new()
	law_box.name = "Law"
	var law_style := StyleBoxFlat.new()
	law_style.bg_color = LAW_FILL
	law_style.border_color = tone
	law_style.border_width_top = int(DeepUi.pt(2)) if phone else 3
	law_style.content_margin_left = DeepUi.pt(10) if phone else 18.0
	law_style.content_margin_right = DeepUi.pt(10) if phone else 18.0
	law_style.content_margin_top = DeepUi.pt(10) if phone else 16.0
	law_style.content_margin_bottom = DeepUi.pt(8) if phone else 12.0
	law_box.add_theme_stylebox_override("panel", law_style)
	law_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(law_box)
	var law_lines := DeepUi.vbox(law_box, int(DeepUi.pt(6)) if phone else 12)
	var wide: float = DeepUi.pt(430) if phone else 580.0
	var sentence := DeepUi.wrap(law_lines, law_text(law), 15 if phone else 21, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER, wide)
	sentence.name = "Sentence"
	sentence.add_theme_font_override("font", DeepUi.bold_font())
	if not law_name(law).is_empty():
		DeepUi.label(law_lines, HELPER, 12 if phone else 15, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER).name = "Helper"
	var buttons := DeepUi.hbox(body, int(DeepUi.pt(8)) if phone else 14)
	buttons.name = "Answers"
	var take := DeepUi.primary(buttons, "", "Take the keystone", func() -> void: answer.call("take"), 22, tone)
	take.name = "Take"
	take.icon = KeystoneMarks.texture(mine_key, "flat", 64, DeepUi.INK)
	take.expand_icon = true
	take.add_theme_constant_override("icon_max_width", int(DeepUi.pt(16)) if phone else 28)
	take.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	take.size_flags_stretch_ratio = 1.15
	take.custom_minimum_size.y = DeepUi.pt(44) if phone else 58.0
	take.disabled = not can_say
	var leave := DeepUi.quiet_button(buttons, "", "", func() -> void: answer.call("leave"))
	leave.name = "Leave"
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave.custom_minimum_size = Vector2(DeepUi.pt(150) if phone else 250.0, DeepUi.pt(44) if phone else 58.0)
	leave.disabled = not can_say
	var leave_words := DeepUi.vbox(leave, 0)
	leave_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	leave_words.alignment = BoxContainer.ALIGNMENT_CENTER
	leave_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var leave_row := DeepUi.hbox(leave_words, int(DeepUi.pt(4)) if phone else 8)
	leave_row.alignment = BoxContainer.ALIGNMENT_CENTER
	leave_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(leave_row, "pick", DeepUi.pt(12) if phone else 18.0, DeepUi.MUTED).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var leave_label := DeepUi.label(leave_row, "Leave it in the rock", 13 if phone else 17, DeepUi.PAPER)
	leave_label.add_theme_font_override("font", DeepUi.bold_font())
	leave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not LEAVE_NOTE.is_empty():
		var note := DeepUi.label(leave_words, LEAVE_NOTE, 11 if phone else 13, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		note.name = "LeaveNote"
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## A party: who has said what, as at a fork. A word can be changed until the last has spoken.
	var party: Array = DeepDescent.living(run)
	if party.size() > 1 or not can_say:
		var votes := DeepUi.hbox(body, int(DeepUi.pt(5)) if phone else 10)
		votes.name = "Votes"
		votes.alignment = BoxContainer.ALIGNMENT_CENTER
		for other in party:
			var word: String = str(pending.get("votes", {}).get(str(other.get("id", "")), ""))
			var who: String = "You" if str(other.get("id", "")) == local_id else str(other.get("name", ""))
			DeepUi.pill(votes, "check" if word == "take" else ("pick" if word == "leave" else "hourglass"),
				"%s: %s" % [who, {"take": "take it", "leave": "leave it"}.get(word, "thinking")], tone if word == "take" else (DeepUi.MUTED if word == "leave" else DeepUi.DIM), 11 if phone else 13)
		if party.size() > 1:
			DeepUi.label(votes, "A tied vote is a coin toss.", 11 if phone else 12, DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not said.is_empty():
		## The answer already given wears a paper ring; the other still takes a press.
		var chosen: Button = take if said == "take" else leave
		chosen.set_meta("chosen", true)
		chosen.modulate = Color(1.12, 1.12, 1.12)
	return plate

# --- what the sim said ----------------------------------------------------------------------------

func decided(result: Dictionary) -> void:
	## The party's word on a freed keystone, said once on a toast as the card goes.
	var mine_key: String = str(result.get("mine", ""))
	var named: String = str(result.get("name", "The keystone"))
	var law: String = str(result.get("law", ""))
	var party: bool = _screen.run.get("players", []).size() > 1
	if bool(result.get("taken", false)):
		var words: String = "%s is %s." % [named, "the party's" if party else "yours"]
		if not law_name(law).is_empty():
			words += " %s binds every fight from here." % law_name(law)
		_screen.toast(words, KeystoneMarks.tone(mine_key), "check", 4.2)
	else:
		_screen.toast("%s stays in the rock. The Rift stays shut this run." % named, DeepUi.MUTED, "pick", 4.2)
