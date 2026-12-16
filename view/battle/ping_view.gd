extends Node
## Party pings in a fight (X4, December 15, 2026; docs/ODDITIES_DEC14.md): in a party, a
## right-click on a creature (a finger held on it on the phone) opens three marks for the rest
## of the party, Mine, Focus and Stun it, beside the close look it always opened. A mark shows
## over the creature's tag in the marker's seat color until the turn ends (DeepBattle's
## `pings`), and a soft tick says it went up.
##
## A child of the battle screen, which it reaches untyped (`_screen`).

var _screen
var _menu: Control = null
## By player id: the mark's pill over a tag.
var _marks: Dictionary = {}
var _said: String = ""

const WORDS: Dictionary = {"mine": ["person", "Mine"], "focus": ["crosshair", "Focus"], "stun": ["stun", "Stun it"]}

func _init(screen) -> void:
	_screen = screen
	name = "Pings"

func _state() -> Dictionary:
	return _screen.state if _screen.state is Dictionary else {}

func party() -> bool:
	return _state().get("players", []).size() > 1

func offer(id: String) -> bool:
	## The marks, over the creature that was right-clicked or held. False where there are none
	## to offer (alone, or once the turn is resolving): the close look opens as it always did.
	if not party() or str(_state().get("phase", "")) != "planning":
		return false
	var foe: Dictionary = DeepBattle.enemy(_state(), id)
	if foe.is_empty() or int(foe.get("hp", 0)) <= 0:
		return false
	close_menu()
	var phone: bool = DeepUi.phone
	var catch := Control.new()
	catch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catch.mouse_filter = Control.MOUSE_FILTER_STOP
	catch.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close_menu())
	_screen._hud.add_child(catch)
	_menu = catch
	var plate: PanelContainer = DeepUi.panel(catch, Color("0a0d18"), _screen._seat_tone(str(_screen.local_id)), 0, int(DeepUi.pt(5)) if phone else 9)
	var box := DeepUi.vbox(plate, int(DeepUi.pt(3)) if phone else 5)
	DeepUi.label(box, ("Mark %s for the party" % str(foe.get("name", "it"))).to_upper(), 11 if phone else 12, DeepUi.MUTED)
	var row := DeepUi.hbox(box, int(DeepUi.pt(4)) if phone else 8)
	for word in ["mine", "focus", "stun"]:
		var mark: String = word
		var key: Button = DeepUi.icon_button(row, str(WORDS[word][0]), str(WORDS[word][1]), func() -> void:
			close_menu()
			_screen.command.emit({"kind": "ping", "enemy": id, "mark": mark}), 12 if phone else 15, DeepUi.PAPER)
		key.custom_minimum_size = Vector2(DeepUi.pt(64) if phone else 92.0, DeepUi.pt(44) if phone else 40.0)
	var look: Button = DeepUi.icon_button(box, "loupe", "Look closer", func() -> void:
		close_menu()
		_screen._inspect_creature(id, "", true), 12 if phone else 14, DeepUi.MUTED)
	look.custom_minimum_size.y = DeepUi.pt(44) if phone else 34.0
	plate.reset_size()
	var at: Vector2 = _screen.get_local_mouse_position() if not phone else _screen._hud.size * 0.5
	var creature: Variant = _screen._creature(id)
	if creature != null and is_instance_valid(creature):
		at = _screen._to_screen((creature as Node3D).global_position + Vector3(0, 0.5, 0))
	plate.position = Vector2(clampf(at.x - plate.size.x * 0.5, 8.0, _screen._hud.size.x - plate.size.x - 8.0), clampf(at.y, 60.0, _screen._hud.size.y - plate.size.y - 8.0))
	DeepAudio.play("ui_open", {"volume": 0.5})
	return true

func close_menu() -> void:
	if _menu != null and is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null

func sync() -> void:
	## The marks as the fight has them: one pill a player, over the tag of what they marked.
	var pings: Dictionary = _state().get("pings", {}) if _state().get("pings", {}) is Dictionary else {}
	var said: String = JSON.stringify(pings)
	if said == _said:
		return
	_said = said
	for id in _marks:
		if is_instance_valid(_marks[id]):
			(_marks[id] as Node).queue_free()
	_marks.clear()
	for who in pings:
		var ping: Dictionary = pings[who]
		var tone: Color = _screen._seat_tone(str(who))
		var name: String = "You" if str(who) == str(_screen.local_id) else str(DeepBattle.player(_state(), str(who)).get("name", ""))
		var pill: PanelContainer = DeepUi.panel(_screen._hud, Color("0a0d18"), tone, 0, 4)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.z_index = 6
		var line := DeepUi.hbox(pill, 4)
		DeepUi.icon(line, str(WORDS.get(str(ping.mark), ["star"])[0]), DeepUi.pt(12) if DeepUi.phone else 15.0, tone)
		DeepUi.label(line, "%s · %s" % [name, str(WORDS.get(str(ping.mark), ["", ""])[1])], 11 if DeepUi.phone else 13, tone)
		pill.set_meta("enemy", str(ping.enemy))
		_marks[str(who)] = pill

func perform(event: Dictionary) -> void:
	if str(event.get("kind", "")) == "ping" and not bool(event.get("off", false)):
		DeepAudio.play("ping_mark", {"volume": 0.8})
		if str(event.get("unit", "")) != str(_screen.local_id):
			_screen._float_at(_screen._hp_bar, "%s: %s" % [str(DeepBattle.player(_state(), str(event.get("unit", ""))).get("name", "")), str(WORDS.get(str(event.get("mark", "")), ["", ""])[1])], _screen._seat_tone(str(event.get("unit", ""))), 15)

func _process(_delta: float) -> void:
	if _marks.is_empty():
		return
	var stack: Dictionary = {}
	for who in _marks:
		var pill: Variant = _marks[who]
		if pill == null or not is_instance_valid(pill):
			continue
		var id: String = str((pill as Node).get_meta("enemy", ""))
		var plate: Variant = _screen._plates.get(id, null)
		var above: Vector2
		if plate != null and is_instance_valid(plate) and (plate as Control).visible:
			above = (plate as Control).global_position - _screen._hud.global_position
		else:
			var creature: Variant = _screen._creature(id)
			if creature == null or not is_instance_valid(creature):
				(pill as Control).visible = false
				continue
			above = _screen._to_screen((creature as Node3D).global_position + Vector3(0, 2.4, 0))
		var n: int = int(stack.get(id, 0))
		stack[id] = n + 1
		(pill as Control).visible = true
		(pill as Control).reset_size()
		(pill as Control).position = above + Vector2(0, -(pill as Control).size.y * float(n + 1) - 4.0)
