extends RefCounted
## The Sparring Pit's own pieces over the fight (X2, December 15, 2026; DeepSparring): the card
## the bell rings it in on, the key out of the pit while the bout is on, and the plate the bout
## ends on. Each stands on one layer over the run's screen (`layer`), under the toasts and the
## menu, on the desk and the phone alike (sizes in points on the phone).

const LAYER_NAME: String = "SparPit"
## How long the fight's own title (won, or fallen) has the room before the bout's plate comes up.
const END_AFTER: float = 2.3
## The least time the bell's card stands, so it is read even when the room is quick to build.
const CARD_LEAST: float = 0.9

static func layer(host: Control) -> Control:
	var found: Node = host.get_node_or_null(LAYER_NAME)
	if found is Control:
		host.move_child(found, host.get_child_count() - 1)
		return found as Control
	var holder := Control.new()
	holder.name = LAYER_NAME
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.z_index = 40
	host.add_child(holder)
	return holder

static func clear(host: Control) -> void:
	## Every piece of the pit put away: the key, the plate (the card goes by itself).
	var found: Node = host.get_node_or_null(LAYER_NAME)
	if found == null:
		return
	for child in found.get_children():
		if child.name != "SparCard" and child.name != "SparWipe":
			found.remove_child(child)
			child.queue_free()

static func _px(desk: float, phone_pt: float) -> float:
	return DeepUi.pt(phone_pt) if DeepUi.phone else desk

# --- the bell's card ---------------------------------------------------------------------------

static func card(host: Control, state: Dictionary) -> Control:
	## Ink over everything while the room is built behind it: THE SPARRING PIT, slammed in on the
	## bell, and who stands in it. `reveal` takes it away.
	var spar: Dictionary = state.get("spar", {})
	var old: Node = layer(host).get_node_or_null("SparCard")
	if old != null:
		old.name = "SparCardOld"
		old.queue_free()
	var cover := SparCard.new()
	cover.name = "SparCard"
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	layer(host).add_child(cover)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(_px(18, 8)))
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(column)
	var big := DeepUi.facet_name(column, DeepSparring.TITLE, 84 if not DeepUi.phone else 60, DeepUi.PAPER, DeepUi.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	big.name = "PitTitle"
	var who: String = str(DeepContent.creature(str(spar.get("creature", ""))).get("name", "a creature"))
	var strip_row := HBoxContainer.new()
	strip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	strip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(strip_row)
	var strip := DeepUi.title_strip(strip_row, who, 34 if not DeepUi.phone else 22, DeepUi.GOLD, DeepUi.INK)
	strip.name = "PitFoe"
	var line := DeepUi.label(column, "%s · %s" % [place_words(spar), "nothing won, nothing lost"], 18 if not DeepUi.phone else 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	line.add_theme_font_override("font", DeepUi.semibold_font())
	if not DeepUi.headless():
		DeepUi.slam(big, 0.0)
		DeepUi.slam(strip, 0.12)
		DeepUi.pop_in(line, 0.2)
	return cover

static func place_words(spar: Dictionary) -> String:
	## Where the creature stands for the bout: "The Quarry, depth 6", "The Seeps, its Warden's hall".
	var mine: String = DeepContent.mine_name(str(spar.get("mine", "")))
	if bool(spar.get("boss", false)):
		return "%s, its final hall" % mine
	if str(spar.get("kind", "")) == "warden":
		return "%s, its Warden's hall" % mine
	return "%s, depth %d" % [mine, int(spar.get("depth", 1))]

class SparCard extends Control:
	## The bell's card: ink, a gold band across it, and the words over it. It holds until it
	## is told the room is ready and it has stood CARD_LEAST, then it lifts away.
	var _born: int = Time.get_ticks_msec()
	var _going: bool = false

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), DeepUi.INK)
		## Two leaning gold bars, the pit's rope, over and under the words.
		var lean: float = size.y * 0.06
		var mid: float = size.y * 0.5
		var gap: float = DeepUi.pt(78) if DeepUi.phone else 150.0
		var thick: float = DeepUi.pt(4) if DeepUi.phone else 7.0
		for y in [mid - gap, mid + gap]:
			draw_colored_polygon(PackedVector2Array([Vector2(0, y - thick + lean * 0.2), Vector2(size.x, y - thick - lean * 0.2),
				Vector2(size.x, y - lean * 0.2), Vector2(0, y + lean * 0.2)]), Color(DeepUi.GOLD, 0.85))

	func _ready() -> void:
		resized.connect(queue_redraw)

	func reveal() -> void:
		if _going or not is_inside_tree():
			return
		_going = true
		var wait: float = maxf(0.0, (load("res://view/run/spar_pit.gd").CARD_LEAST as float) - float(Time.get_ticks_msec() - _born) / 1000.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if DeepUi.headless():
			queue_free()
			return
		var tween := create_tween().set_ignore_time_scale(true)
		tween.tween_interval(wait)
		tween.tween_property(self, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(queue_free)

static func wipe(host: Control) -> void:
	## Out of the pit: the screen goes from ink to the Bestiary in a breath, over the change.
	if DeepUi.headless():
		return
	var ink := ColorRect.new()
	ink.name = "SparWipe"
	ink.color = DeepUi.INK
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer(host).add_child(ink)
	var tween := ink.create_tween().set_ignore_time_scale(true)
	tween.tween_property(ink, "color:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(ink.queue_free)

# --- the way out of the pit, during the bout -----------------------------------------------------

static func leave_key(host: Control, callback: Callable) -> Button:
	## "Leave the pit" in the room's bottom-left corner over the fight, where a room's way out
	## stands (`DeepUi.way_out`), over the dock. Escape opens the menu, which says it too.
	var holder: Control = layer(host)
	var old: Node = holder.get_node_or_null("SparLeave")
	if old != null:
		holder.remove_child(old)
		old.queue_free()
	var key: Button = DeepUi.way_out("Leave the pit", callback, true, "Back to the Bestiary. The bout ends here: nothing is won or lost.", "book")
	key.name = "SparLeave"
	holder.add_child(key)
	## Under the bell's card while it still stands.
	holder.move_child(key, 0)
	return key

static func place_leave(host: Control, room: Rect2) -> void:
	## Stands the key in the bottom-left corner of `room` (the room's own box over the fight's
	## dock, in the host's coordinates), where a room's way out stands, inside the safe edge.
	var holder: Control = layer(host)
	var key: Node = holder.get_node_or_null("SparLeave")
	if not key is Control:
		return
	var b := key as Control
	b.size = b.get_combined_minimum_size()
	b.position = Vector2(room.position.x, room.end.y - b.size.y)

static func hide_leave(host: Control) -> void:
	var holder: Control = layer(host)
	var key: Node = holder.get_node_or_null("SparLeave")
	if key is Control:
		(key as Control).visible = false

# --- how the bout ended -------------------------------------------------------------------------

static func end_plate(host: Control, summary: Dictionary, again: Callable, back: Callable, room: Rect2) -> Control:
	## The bout's end over the room: won or beaten, against whom, in how many turns, and what
	## each side dealt; then Spar again (green) and Back to the Bestiary. Nothing else: no pay,
	## no spoils. Centred in `room` (the part of the screen over the dock).
	var holder: Control = layer(host)
	var old: Node = holder.get_node_or_null("SparEnd")
	if old != null:
		holder.remove_child(old)
		old.queue_free()
	var phone: bool = DeepUi.phone
	var won: bool = str(summary.get("outcome", "")) == "victory"
	var tone: Color = DeepUi.GO_HI if won else DeepUi.CORAL
	var plate := DeepUi.plate(holder, "gold" if won else "coral", 0.0)
	plate.name = "SparEnd"
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	var style: StyleBox = plate.get_theme_stylebox("panel")
	style.content_margin_left = _px(30, 14)
	style.content_margin_right = _px(30, 14)
	style.content_margin_top = _px(22, 10)
	style.content_margin_bottom = _px(16, 6)
	var width: float = _px(600, 330)
	var column := DeepUi.vbox(plate, int(_px(12, 6)))
	column.custom_minimum_size.x = width - _px(60, 28)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := DeepUi.hbox(column, int(_px(14, 8)))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := DeepUi.facet_name(head, "Won" if won else "Beaten", 54 if not phone else 26, tone, DeepUi.INK)
	title.name = "SparOutcome"
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var strip := DeepUi.title_strip(head, DeepSparring.TITLE, 20 if not phone else 12, DeepUi.GOLD, DeepUi.INK)
	strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name: String = str(summary.get("name", ""))
	var turns: int = maxi(1, int(summary.get("turns", 1)))
	var said: String = ("%s fell in %s." % [name, DeepUi.plural(turns, "turn")]) if won else ("%s beat you on turn %d." % [name, turns])
	var line := DeepUi.wrap(column, said, 20 if not phone else 13, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, column.custom_minimum_size.x)
	line.name = "SparSaid"
	line.add_theme_font_override("font", DeepUi.semibold_font())
	var numbers := DeepUi.hbox(column, int(_px(22, 12)))
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.stat(numbers, "sword", "%d dealt" % int(summary.get("dealt", 0)), DeepUi.PAPER, 16 if not phone else 12)
	DeepUi.stat(numbers, "heart", "%d taken" % int(summary.get("taken", 0)), DeepUi.PAPER, 16 if not phone else 12)
	var calm := DeepUi.label(column, "A bout in the pit: nothing was won or lost.", 14 if not phone else 11, DeepUi.MUTED)
	calm.name = "SparCalm"
	var row := DeepUi.hbox(column, int(_px(14, 8)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var go := DeepUi.go_button(row, "reroll", "Spar again", again)
	go.name = "SparAgain"
	go.tooltip_text = "Another bout with %s, as it stands." % name
	var out := DeepUi.quiet_button(row, "book", "Back to the Bestiary", back, false, 17)
	out.name = "SparBack"
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not phone:
		out.custom_minimum_size.y = 56.0
	plate.size = plate.get_combined_minimum_size()
	plate.position = Vector2(roundf(room.position.x + (room.size.x - plate.size.x) * 0.5), roundf(room.position.y + (room.size.y - plate.size.y) * 0.5))
	if not DeepUi.headless():
		DeepUi.pop_in(plate, 0.0, 0.9)
		DeepAudio.play("ui_open", {"volume": 0.8})
	go.grab_focus.call_deferred()
	return plate
