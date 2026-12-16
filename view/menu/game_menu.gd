extends CanvasLayer
## The game menu, opened with Esc or the gear: resume, settings, the controls, and the ways out
## (abandon the expedition, leave or close the party, quit to the desktop).
##
## The Poster look (November 27, 2026; build/poster_impl boards QF-Pause and QF-Settings): one
## sheet over the dimmed game, framed in paper. At its left a color field says where the game is
## (the mine's own color down a mine, gold in the workshop) or which page this is (slate for
## the settings and the controls); the choices stand on ink beside it. Resume is the one green
## action. Everything that ends something asks for a second press in place: its row turns into
## "Abandon?" and says what it does, and the sheet's foot says the rest.
##
## It edits the app's settings dictionary in place and says so with `settings_changed`; the
## app applies and saves them.

signal closed
signal settings_changed
signal player_name_changed(player_name: String)
signal abandon_requested
signal leave_requested
signal join_requested(lobby_id: String)
signal rejoin_requested(record: Dictionary)
signal rejoin_declined
signal quit_requested
## The host of a party run opens a line for the party to come back on: "lan" or "steam".
signal reopen_requested(kind: String)
signal invite_requested
## The host sends a player of the party home (the Lobby page's Send home).
signal kick_requested(player_id: String)

const QUALITY: Array = [["Auto", 0], ["High", 3], ["Medium", 2], ["Low", 1]]
const SPEEDS: Array = [["1×", 1.0], ["2×", 2.0], ["4×", 4.0]]
const COUNTS: Array = [["Full", 1.0], ["Quick", 0.5], ["Off", 0.0]]
const TEXT_SIZES: Array = [["Standard", 0.0], ["Large", 1.0]]
## How to play on the phone: what a finger does, in place of the keys (board sys-touch).
const TOUCHES: Array = [
	["Tap", "Picks a die to reroll, takes a way on, an offer, or a stone"],
	["Hold", "Anything's card: a stone, a die, a creature, a mark, where a tunnel leads. Details on the card opens the close look. While a turn plays out, it runs fast as long as you hold"],
	["Drag", "A stone into a socket, a die to a new place; turns a model in the close look"],
	["Swipe", "Sideways across a workshop page turns its tabs: Expedition and Daily dig, the Market's, You's"],
	["Tap outside", "Puts away a card, a panel, or a close look"],
	["Gear", "This menu: settings, how to play, and the way out"],
]
const CONTROLS: Array = [
	["Right-click", "Inspect a stone, a die, or a creature: its full details and a model to turn"],
	["Drag", "Turn the model in the inspector"],
	["1 – 5", "Pick a die to reroll (or click it); at the mouths, 1-3 picks a way on"],
	["1 – 5", "In the workshop, open its places, Descend to Bestiary"],
	["Q / E", "In the workshop, step through your delvers"],
	["Enter", "In the workshop, set out from Descend"],
	["R", "Reroll the picked dice"],
	["Space", "Lock in your hand; while a turn plays out, hold it to hurry (or hold a click)"],
	["F", "Fast fights on or off (the Harlequin shifts the picked die instead)"],
	["B", "Open the bag; the whole bench when the bag is not at hand"],
	["M", "Fold out the chart of the stretch"],
	["Wheel", "Scroll the map back up the trail"],
	["Esc", "This menu; closes the inspector; steps back out of a page"],
]

const Plates = preload("res://view/ui/plates.gd")

## The sheets on the game's 1600 x 900 frame (QF-Pause, QF-Settings), and how wide their fields
## are: the menu's, the settings' and the controls' (wide), and a question's.
const MENU_SHEET := Vector2(1000, 536)
const MENU_FIELD: float = 400.0
const WIDE_SHEET := Vector2(1360, 680)
const WIDE_FIELD: float = 430.0
const ASK_SHEET := Vector2(920, 380)
const ASK_FIELD: float = 300.0
## How far a field's right edge leans in over the sheet's height.
const FIELD_LEAN: float = 22.0
## The phone's: the menu's field, a page's head band, and the least a band's button is tall
## (points).
const PHONE_FIELD: float = 210.0
const PHONE_BAND: float = 40.0
const FINGER_BAND: float = 30.0
## A settings row's height on the desk (QF-Settings), and on the phone in points.
const ROW: float = 58.0
const PHONE_ROW: float = 30.0
## The ways out that ask for a second press in place: [glyph, armed words, what the note says].
const WAYS: Dictionary = {
	"abandon": ["flag", "Abandon?", "It ends the run. Press again to abandon."],
	"leave": ["door", "Leave?", "Press again to leave the party."],
	"close_party": ["door", "Close it?", "Everyone goes home. Press again to close."],
	"quit": ["door", "Quit?", "Press again to quit."],
}
## How long a way out ignores presses once it asks again (milliseconds): the row turns into
## "Abandon?" under the cursor, so a double-click's second click would otherwise answer it
## (December 5, 2026).
const ARM_GUARD_MS: int = 500

var settings: Dictionary = {}
## {in_run, host, solo, phase, depth, mine, daily, party, host_lost, host_retry}: what the ways
## out should offer and what the field says.
var context: Dictionary = {}
var _root: Control
var _dim: ColorRect
var _centre: CenterContainer
## The sheet: its paper-framed ink, and everything on it (`_body`: the field and the work, laid
## again for every page; everything that takes the keyboard is inside it).
var _panel: PanelContainer
var _body: MarginContainer
var _page: String = "main"
## The way out waiting on its second press ("" for none), its rows ({key: [calm, armed]}) and
## the sheet's foot that says what it does.
var _armed: String = ""
## When the way out began asking (ticks, milliseconds): presses before ARM_GUARD_MS has passed are
## not an answer.
var _armed_at: int = 0
var _ways: Dictionary = {}
var _foot: Label = null
var _invite: String = ""
## The party run a guest was in when their game closed: {kind, address, port | lobby, host, mine}.
var _rejoin: Dictionary = {}
var _name_field: LineEdit = null
## Settings opened straight from You on the phone: Done puts the menu away instead of turning
## back to its first page.
var _direct: bool = false
## The page the controls were opened from (the phone's settings have How to play), which their
## Back and Escape return to.
var _controls_from: String = "main"

func _init() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	## A page's own tooltips and its plates find the menu by this (the Player page's rename).
	add_to_group("game_menu")

func _ready() -> void:
	_root = Control.new()
	DeepUi.use_theme(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	## The game behind, dimmed to ink (the boards' scrim); a click on it puts the menu away.
	_dim = ColorRect.new()
	_dim.color = Color(DeepUi.INK, 0.72)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close())
	_root.add_child(_dim)
	_centre = CenterContainer.new()
	_centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_centre)
	_panel = PanelContainer.new()
	_panel.name = "Sheet"
	_panel.add_theme_stylebox_override("panel", DeepUi.sheet_style(0.0))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_centre.add_child(_panel)
	_body = MarginContainer.new()
	_body.name = "Body"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_body)

func is_open() -> bool:
	return visible

func open(app_settings: Dictionary, new_context: Dictionary) -> void:
	settings = app_settings
	context = new_context
	visible = true
	_direct = false
	DeepAudio.play("ui_open")
	_show("main")
	if DisplayServer.get_name() != "headless":
		_root.modulate.a = 0.0
		_root.create_tween().tween_property(_root, "modulate:a", 1.0, 0.16)

func open_settings(app_settings: Dictionary, new_context: Dictionary) -> void:
	## Straight to the settings (the phone's You page has the button for them).
	open(app_settings, new_context)
	_direct = true
	_show("settings")

func reshow(new_context: Dictionary) -> void:
	## The world behind the menu moved (the line opened, someone came back): the first page
	## says so; any other page is left as it is.
	context = new_context
	if visible and _page in ["main", "lobby"]:
		_show(_page)

func close() -> void:
	if not visible:
		return
	visible = false
	_direct = false
	_armed = ""
	DeepAudio.play("ui_close")
	closed.emit()

func _input(event: InputEvent) -> void:
	## While the menu is up, the keyboard belongs to it: no rerolls behind its back.
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_step_back()
		return
	if _page == "player_name":
		## Text and navigation keys must reach the editor's controls.
		return
	if event.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_HOME, KEY_END,
			KEY_PAGEUP, KEY_PAGEDOWN, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		## Let the focused menu control navigate, activate or change its value. Any key
		## it does not use is caught below, before it can reach the game behind the menu.
		return
	get_viewport().set_input_as_handled()

func _unhandled_key_input(_event: InputEvent) -> void:
	if visible:
		get_viewport().set_input_as_handled()

func _step_back() -> void:
	## Escape: a way out waiting on its second press is called off first; then a page steps back
	## to the one it came from; the first page (and the name editor, and the settings opened
	## straight from You) puts the menu away.
	if not _armed.is_empty():
		_disarm()
		return
	match _page:
		"main", "player_name":
			close()
		"settings":
			if _direct:
				close()
			else:
				_show("main")
		"soundtrack":
			_show("settings")
		"controls":
			_show(_controls_from)
		_:
			_show("main")

# --- pages -------------------------------------------------------------------------------------

func _show(page: String) -> void:
	## Lays the sheet out for `page`. The ways out ("abandon", "leave", "close_party", "quit") are
	## the first page with that row asking its second press, where the first page has the row;
	## otherwise they are asked on a sheet of their own.
	if WAYS.has(page) and _offers(page):
		_page = "main"
		_lay_main(page)
		return
	if page == "controls" and _page in ["main", "settings"]:
		_controls_from = _page
	_page = page
	_armed = ""
	_ways = {}
	_foot = null
	_name_field = null
	DeepUi.clear(_body)
	## On the phone a sheet centres between the safe edges, which are not the same at both sides
	## since the island keeps its inset alone (review E1); the menu's narrow card centres on the
	## screen (`_phone_card`).
	if DeepUi.phone:
		_centre.offset_left = DeepUi.safe_left
		_centre.offset_right = -DeepUi.safe_right
	match page:
		"main": _lay_main("")
		"settings": _page_settings()
		"player_name": _page_player_name()
		"soundtrack": _page_soundtrack()
		"controls": _page_controls()
		"abandon": _page_confirm("flag", "Abandon today's dig?" if bool(context.get("daily", false)) else "Abandon the expedition?", _abandon_text(), "Abandon", true, func() -> void:
			close()
			abandon_requested.emit())
		"leave": _page_confirm("door", "Leave the party?", _leave_text(), "Leave", true, func() -> void:
			close()
			leave_requested.emit())
		"close_party": _page_confirm("door", "Close the party?", "Everyone goes back to their own workshop.", "Close", true, func() -> void:
			close()
			leave_requested.emit())
		"quit": _page_confirm("door", "Quit to the desktop?", _quit_text(), "Quit", false, func() -> void: quit_requested.emit())
		"rejoin": _page_rejoin()
		"lobby": _page_lobby()
		"invite": _page_confirm("party", "Join a friend's party?", _invite_text(), "Join", false, func() -> void:
			close()
			join_requested.emit(_invite))
	if page in ["settings", "controls", "soundtrack", "lobby"]:
		_focus_first.call_deferred()
	_enter()

func _lay_main(armed: String) -> void:
	_page = "main"
	_ways = {}
	_foot = null
	_name_field = null
	DeepUi.clear(_body)
	_page_main()
	if not armed.is_empty():
		_arm(armed)
	_enter()

func _enter() -> void:
	## A page arriving: its rows deal in one after another (the boards' kdeal).
	if DeepUi.headless() or not is_inside_tree():
		return
	var rows: Array = _body.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Control).is_visible_in_tree())
	DeepUi.stagger(rows.slice(0, 8), 0.04, 0.03, 0.97)

func ask_to_join(lobby_id: String) -> void:
	## A Steam invitation accepted in the middle of an expedition: leaving it is asked first.
	_invite = lobby_id
	_show("invite")

func ask_to_rejoin(record: Dictionary) -> void:
	## The game closed under a guest in the middle of a party run: as it starts again, going
	## back is offered. Either answer is final, and the run is not offered again.
	_rejoin = record
	_show("rejoin")

func _area() -> Vector2:
	if is_inside_tree():
		return get_viewport().get_visible_rect().size
	return Vector2(DeepUi.PHONE_CANVAS) if DeepUi.phone else Vector2(1600, 900)

func _focus(control: Variant) -> void:
	## Deferred, and the page may have moved on by then (the control freed with it).
	if is_instance_valid(control) and control is Control and (control as Control).is_inside_tree() and (control as Control).is_visible_in_tree():
		(control as Control).grab_focus()

func _focus_first() -> void:
	## The first thing on the page's work that takes the keyboard (a settings page starts on its
	## first switch, not on the field's Back).
	if not visible:
		return
	var work: Node = _body.find_child("Work", true, false)
	for control in (work if work != null else _body).find_children("*", "Control", true, false):
		if (control is BaseButton or control is Range) and (control as Control).focus_mode != Control.FOCUS_NONE and (control as Control).is_visible_in_tree():
			if control is BaseButton and (control as BaseButton).disabled:
				continue
			_focus(control)
			return

# --- the sheet: a field and the work beside it ---------------------------------------------------

func _sheet(size: Vector2, field_width: float, tone: Color, work_pad: Vector4) -> Array:
	## The desk's sheet: `size` at least, a color field `field_width` wide down its left (its right
	## edge leaning in), and the work on ink beside it inside `work_pad` (left, top, right, foot).
	## Returns [the field's content box, the work's column, the field].
	_panel.custom_minimum_size = size
	var row := HBoxContainer.new()
	row.name = "Layout"
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(row)
	var field := _field_of(row, tone)
	field.custom_minimum_size.x = field_width
	var inside := MarginContainer.new()
	inside.name = "FieldContent"
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_child(inside)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var work_margin := MarginContainer.new()
	work_margin.name = "Work"
	work_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work_margin.add_theme_constant_override("margin_left", int(work_pad.x))
	work_margin.add_theme_constant_override("margin_top", int(work_pad.y))
	work_margin.add_theme_constant_override("margin_right", int(work_pad.z))
	work_margin.add_theme_constant_override("margin_bottom", int(work_pad.w))
	row.add_child(work_margin)
	var work := DeepUi.vbox(work_margin, int(DeepUi.pt(6)) if DeepUi.phone else 14)
	return [inside, work, field]

func _field_of(parent: Node, tone: Color) -> DeepUi.Field:
	## The sheet's color field (the kit's flat field with its dots), its right edge leaning in.
	var field := DeepUi.Field.new()
	field.name = "Field"
	field.tone = tone
	field.lean = DeepUi.pt(10) if DeepUi.phone else FIELD_LEAN
	field.lean_left = false
	field.lean_right = true
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.clip_contents = false
	parent.add_child(field)
	return field

func _band(tone: Color, glyph: String, title: String, button_words: String, button_glyph: String, act: Callable, size: Vector2) -> VBoxContainer:
	## The phone's page (its approved structure): a band of the page's color across the sheet's
	## head with the page's mark, its name and the way back at its right; the work under it.
	## Returns the work's column.
	_panel.custom_minimum_size = size
	var column := VBoxContainer.new()
	column.name = "Layout"
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(column)
	var field := _field_of(column, tone)
	field.size_flags_vertical = Control.SIZE_FILL
	field.custom_minimum_size.y = DeepUi.pt(PHONE_BAND)
	var head := DeepUi.hbox(field, int(DeepUi.pt(8)))
	head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.offset_left = DeepUi.pt(12)
	head.offset_right = -DeepUi.pt(16)
	var family: Dictionary = DeepUi.family(tone)
	DeepUi.icon(head, glyph, DeepUi.pt(18), family.ink).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var said := DeepUi.facet_name(head, title, 34, DeepUi.PAPER if family.ink == DeepUi.PAPER else DeepUi.INK, family.shadow if family.ink == DeepUi.PAPER else Color(DeepUi.PAPER, 0.5))
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.clip_text = true
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not button_words.is_empty():
		var done := DeepUi.quiet_button(head, button_glyph, button_words, act, true, 13)
		done.name = "BandBack"
		done.custom_minimum_size = Vector2(DeepUi.pt(96), DeepUi.pt(FINGER_BAND))
		done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		DeepUi.voice(done, "ui_back")
	var pad := MarginContainer.new()
	pad.name = "Work"
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, int(DeepUi.pt(14)))
	pad.add_theme_constant_override("margin_top", int(DeepUi.pt(8)))
	pad.add_theme_constant_override("margin_bottom", int(DeepUi.pt(8)))
	column.add_child(pad)
	return DeepUi.vbox(pad, int(DeepUi.pt(6)))

func _phone_full() -> Vector2:
	## The whole screen inside the phone's safe edges, less a little air.
	var area: Vector2 = _area()
	return Vector2(area.x - DeepUi.safe_left - DeepUi.safe_right - DeepUi.pt(8), area.y - DeepUi.safe_top - DeepUi.safe_bottom - DeepUi.pt(10))

func _page_field(field: Control, tone: Color, glyph: String, title: String, back: Callable, back_tip: String) -> void:
	## A page's field (the settings', the controls'): its mark large under a hard shadow, its
	## name on the field, and Back at the field's foot (the same corner every page keeps it).
	var family: Dictionary = DeepUi.family(tone)
	var art := Control.new()
	art.name = "Mark"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_child(art)
	art.position = Vector2(84, 52)
	art.size = Vector2(250, 250)
	var shade := DeepUi.icon(art, glyph, 250.0, family.shadow)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.position = Vector2(12, 12)
	shade.size = Vector2(250, 250)
	var mark := DeepUi.icon(art, glyph, 250.0, DeepUi.INK)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size = Vector2(250, 250)
	var column := DeepUi.vbox(field, 22)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 30
	column.offset_right = -FIELD_LEAN - 12
	column.offset_bottom = -36
	column.alignment = BoxContainer.ALIGNMENT_END
	var said := DeepUi.facet_name(column, title, 84, DeepUi.PAPER, DeepUi.INK)
	said.name = "PageName"
	_fit_name(said, field.custom_minimum_size.x - 30 - FIELD_LEAN - 20, 84, 48)
	DeepUi.gap(column, 18)
	var b := _back_button(column, tone, back)
	b.tooltip_text = back_tip
	_focus.call_deferred(b)

func _back_button(parent: Node, tone: Color, back: Callable) -> Button:
	## Back, on a field: the kit's sheet row on ink with a hard shadow of the field's shade.
	var b := DeepUi.menu_button(parent, "prev", "Back", back)
	b.name = "Back"
	DeepUi.voice(b, "ui_back")
	b.custom_minimum_size.x = 230.0 if not DeepUi.phone else DeepUi.pt(110)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var shade: Color = DeepUi.family(tone).shadow
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style: StyleBox = b.get_theme_stylebox(state)
		if style is DeepUi.PosterBox:
			var box: DeepUi.PosterBox = style.duplicate()
			box.fill = DeepUi.INK if state == "normal" else (DeepUi.SLATE_HI if state == "hover" else DeepUi.INK_DEEP)
			box.shadow = shade
			box.depth = DeepUi.DEPTH
			b.add_theme_stylebox_override(state, box)
	return b

func _fit_name(said: Label, room: float, most: int, least: int) -> void:
	## A display name on a field, stepped down to its room (never under `least`), then cut with
	## its whole self on a tooltip.
	var face: Font = DeepUi.display_font()
	var px: int = most
	while px > least and face.get_string_size(said.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x > room:
		px -= 2
	if px != most:
		DeepUi.set_text_size(said, px)
		DeepUi.name_look(said, px, said.get_theme_color("font_shadow_color"))
	if face.get_string_size(said.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x > room:
		said.clip_text = true
		said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		said.custom_minimum_size.x = room
		said.tooltip_text = said.text

# --- the first page --------------------------------------------------------------------------------

func _tone() -> Color:
	## The color of the first page's field: the mine's own down a mine, gold in the workshop. The
	## app tells the menu the mine by its name, so the mine is found by it.
	if not bool(context.get("in_run", false)):
		return DeepUi.GOLD
	var said: String = str(context.get("mine", ""))
	for key in DeepContent.mines_in_order():
		if str(DeepContent.mine(str(key)).get("name", "")) == said:
			return Plates.mine_tone(str(key))
	return DeepUi.GOLD

func _where() -> Array:
	## Where the game is, as the strips on the field say it: the mine, the depth, and whether
	## the dig waits.
	if not bool(context.get("in_run", false)):
		return ["In the workshop"] + ([] if bool(context.get("solo", true)) else ["With your party"])
	var solo: bool = bool(context.get("solo", true))
	if bool(context.get("spar", false)):
		## A bout in the Sparring Pit (X2): where its creature stands, and that it waits.
		return [DeepSparring.TITLE, "%s, depth %d" % [str(context.get("mine", "The mine")), int(context.get("depth", 0))], "The bout is paused"]
	var out: Array = []
	if bool(context.get("daily", false)):
		out.append("The daily dig")
	out.append(str(context.get("mine", "The mine")))
	out.append("Depth %d" % int(context.get("depth", 0)))
	if DeepUi.phone:
		out.append("The dig is paused" if solo else "The dig goes on")
	else:
		out.append("The dig is paused" if solo else "The dig goes on while you are here")
	return out

func _page_main() -> void:
	## The first page (QF-Pause): the field says where the game is; Resume, the settings and the
	## controls, then the ways out, stand beside it. The phone says the same in a finger's words;
	## a game on iOS is not quit from inside it.
	var in_run: bool = bool(context.get("in_run", false))
	var host: bool = bool(context.get("host", true))
	var tone: Color = _tone()
	var family: Dictionary = DeepUi.family(tone)
	## The host of a party run has a Lobby row (the owner's L-1 B, December 10, 2026: the party's
	## card on this page ran the phone's menu off the screen, and its two columns looked bad);
	## a card stands here only for a guest whose host's game has gone.
	var lobby: bool = in_run and host and context.has("party")
	var cards: bool = bool(context.get("host_lost", false))
	var parts: Array = []
	var work: VBoxContainer
	if DeepUi.phone:
		## The phone's menu (review B2, December 3, 2026): the 260 point card docs/PHONE_UI.md
		## planned, centred, its rows 32 points (the Primary tier): a band with the pause mark and
		## its name, where the game is in a line, then Resume and the rest.
		work = _phone_card(tone, family, cards)
	else:
		parts = _sheet(MENU_SHEET, MENU_FIELD, tone, Vector4(48, 52, 52, 30))
		_menu_field(parts[0], family, cards)
		work = parts[1]
	## The work: the cards (desk), Resume, the settings and the controls, the ways out, the foot.
	if cards and not DeepUi.phone:
		_cards(work)
	var resume := _resume(work)
	_focus.call_deferred(resume)
	DeepUi.menu_button(work, "gear", "Settings", func() -> void: _show("settings"))
	DeepUi.menu_button(work, "book", "How to play" if DeepUi.phone else "Controls", func() -> void: _show("controls"))
	if lobby:
		var away: int = context.party.get("away", []).size()
		var row := DeepUi.menu_button(work, "party", "Lobby" + (" · %d away" % away if away > 0 else ""), func() -> void: _show("lobby"))
		row.name = "LobbyRow"
	DeepUi.gap(work, DeepUi.pt(2) if DeepUi.phone else 10)
	_main_ways(work, in_run, host)
	## The phone's card keeps to the screen with the Lobby row in it: the room kept under the rows
	## for the longest second press's words gives that row its height.
	if lobby and DeepUi.phone and _foot != null:
		_foot.custom_minimum_size.y = maxf(0.0, _foot.custom_minimum_size.y - DeepUi.pt(DeepUi.PHONE_PRIMARY_TALL + 6))
	## The field is laid by its box, which tells the sheet how tall it must be.
	if not parts.is_empty():
		(parts[2] as Control).custom_minimum_size.y = (parts[0] as Control).get_combined_minimum_size().y

const PHONE_MENU_CARD: float = 260.0

func _phone_card(tone: Color, family: Dictionary, cards: bool) -> VBoxContainer:
	## The phone's menu card: PHONE_MENU_CARD points wide, a 34 point band of the page's color with
	## the pause mark and "Menu", where the game is on one line under it, and the work's column.
	_panel.custom_minimum_size = Vector2(DeepUi.pt(PHONE_MENU_CARD), 0)
	_centre.offset_left = 0.0
	_centre.offset_right = 0.0
	var column := VBoxContainer.new()
	column.name = "Layout"
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(column)
	var field := _field_of(column, tone)
	field.size_flags_vertical = Control.SIZE_FILL
	field.custom_minimum_size.y = DeepUi.pt(34)
	var head := DeepUi.hbox(field, int(DeepUi.pt(8)))
	head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.offset_left = DeepUi.pt(12)
	head.offset_right = -DeepUi.pt(16)
	var bars := PauseMark.new()
	bars.custom_minimum_size = Vector2(DeepUi.pt(13), DeepUi.pt(15))
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(bars)
	var said := DeepUi.facet_name(head, "Menu", 30, family.ink, family.c2 if family.ink == DeepUi.INK else family.shadow)
	said.name = "MenuName"
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := MarginContainer.new()
	pad.name = "Work"
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, int(DeepUi.pt(14)))
	pad.add_theme_constant_override("margin_top", int(DeepUi.pt(8)))
	pad.add_theme_constant_override("margin_bottom", int(DeepUi.pt(10)))
	column.add_child(pad)
	var work := DeepUi.vbox(pad, int(DeepUi.pt(6)))
	var where := DeepUi.wrap(work, " · ".join(_where()), 11, family.hl)
	where.name = "Where"
	where.add_theme_font_override("font", DeepUi.bold_font())
	if cards:
		_cards(work)
	return work

func _menu_field(field: Control, family: Dictionary, cards: bool) -> void:
	## The desk's field: the pause mark, MENU, where the game is, the version at its foot.
	var lean: float = DeepUi.pt(10) if DeepUi.phone else FIELD_LEAN
	field.add_theme_constant_override("margin_left", int(DeepUi.pt(16)) if DeepUi.phone else 40)
	field.add_theme_constant_override("margin_top", int(DeepUi.pt(14)) if DeepUi.phone else 44)
	field.add_theme_constant_override("margin_right", int(lean + (DeepUi.pt(8) if DeepUi.phone else 18.0)))
	field.add_theme_constant_override("margin_bottom", int(DeepUi.pt(10)) if DeepUi.phone else 28)
	var column := DeepUi.vbox(field, int(DeepUi.pt(5)) if DeepUi.phone else 8)
	var bars := PauseMark.new()
	bars.custom_minimum_size = Vector2(DeepUi.pt(30), DeepUi.pt(34)) if DeepUi.phone else Vector2(66, 74)
	bars.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(bars)
	var said := DeepUi.facet_name(column, "Menu", 112, family.ink, family.c2 if family.ink == DeepUi.INK else family.shadow)
	said.name = "MenuName"
	DeepUi.gap(column, DeepUi.pt(4) if DeepUi.phone else 14)
	var first: bool = true
	for line in _where():
		_where_strip(column, str(line), family.hl if first else DeepUi.PAPER)
		first = false
	if DeepUi.phone and cards:
		DeepUi.gap(column, DeepUi.pt(6))
		_cards(column)
	DeepUi.spacer(column, false)
	if not DeepUi.phone:
		var version := DeepUi.label(column, "v%s" % str(ProjectSettings.get_setting("application/config/version", "")), 14, family.ink)
		version.add_theme_font_override("font", DeepUi.bold_font())

func _phone_row_holds(words: String) -> bool:
	## Whether a phone menu row (`DeepUi.menu_button`, the card's work column) holds `words` on one
	## line at its size: the column less the row's ends, its mark and the gap after it.
	var px: int = DeepUi.readable(DeepUi.PHONE_PRIMARY_TEXT)
	var room: float = DeepUi.pt(PHONE_MENU_CARD - 28) - DeepUi.pt(14 + 12 + 8) - DeepUi.glyph_px(20)
	return DeepUi.display_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room

func _main_ways(work: VBoxContainer, in_run: bool, host: bool) -> void:
	## The menu's ways out (each asking for a second press in place) and the foot that says what
	## the one asking does.
	var reserve: Array = []
	if in_run and bool(context.get("spar", false)):
		## A bout in the Sparring Pit (X2) risks nothing: left in one press, back to the Bestiary.
		var out := DeepUi.menu_button(work, "book", "Leave the pit", func() -> void:
			close()
			abandon_requested.emit())
		out.name = "LeavePit"
		reserve.append("The bout ends here. Nothing is won or lost.")
	elif in_run:
		if host:
			var daily: bool = bool(context.get("daily", false))
			## One set of words on both forms (the owner's I-P4 B, December 10, 2026): the phone says
			## the desk's where its row holds them at the text floor, its own shorter words only where not.
			var words: String = "Abandon the dig" if daily else "Abandon expedition"
			if DeepUi.phone and not _phone_row_holds(words):
				words = "Leave the dig" if daily else "Leave the run"
			var calm := _way(work, "abandon", words, _abandon_text())
			if str(context.get("phase", "")) in ["salvage", "over"]:
				calm.disabled = true
				calm.tooltip_text = "The run is already ending."
			reserve.append(_abandon_text())
		else:
			_way(work, "leave", "Leave the party", _leave_text())
			reserve.append(_leave_text())
	elif not bool(context.get("solo", true)):
		## In the workshop with a party: as its host close it (everyone goes home, so it asks),
		## or as a guest walk out of it.
		if host:
			_way(work, "close_party", "Close the party", "Everyone goes back to their own workshop.")
			reserve.append("Everyone goes back to their own workshop.")
		else:
			var walk := DeepUi.menu_button(work, "door", "Leave the party", func() -> void:
				close()
				leave_requested.emit(), true)
			walk.name = "Leave"
	if not DeepUi.phone:
		_way(work, "quit", "Quit to desktop", _quit_text())
		reserve.append(_quit_text())
	elif OS.get_name() != "iOS":
		_way(work, "quit", "Close the game", _quit_text())
		reserve.append(_quit_text())
	## The foot: what the way out asking its second press does, in full. Room is kept for the
	## longest, so nothing moves when one is pressed.
	_foot = DeepUi.wrap(work, "", 12 if DeepUi.phone else 14, DeepUi.CORAL_TEXT)
	_foot.name = "WayFoot"
	var room: float = MENU_SHEET.x - MENU_FIELD - 100.0
	if DeepUi.phone:
		room = DeepUi.pt(PHONE_MENU_CARD) - DeepUi.pt(28)
	var tall: float = 0.0
	for text in reserve:
		tall = maxf(tall, _text_height(_foot_words(str(text)), _foot, room))
	_foot.custom_minimum_size.y = tall

func _where_strip(parent: Node, text: String, ink: Color) -> PanelContainer:
	## One line of where the game is: bold words on a leaning ink strip (the boards' where2).
	var strip := PanelContainer.new()
	var style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 6.0, 0.0)
	style.content_margin_left = DeepUi.pt(7) if DeepUi.phone else 12.0
	style.content_margin_right = DeepUi.pt(8) if DeepUi.phone else 14.0
	style.content_margin_top = DeepUi.pt(2) if DeepUi.phone else 4.0
	style.content_margin_bottom = DeepUi.pt(2) if DeepUi.phone else 5.0
	strip.add_theme_stylebox_override("panel", style)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(strip)
	var word := DeepUi.label(strip, text, 12 if DeepUi.phone else 17, ink)
	word.add_theme_font_override("font", DeepUi.bold_font())
	return strip

func _resume(work: VBoxContainer) -> Button:
	## Resume: the green main action, its words at its left and the key that does the same at its
	## right (the board's ESC cap).
	var b := DeepUi.go_button(work, "play", "Resume", close, not DeepUi.phone)
	b.name = "Resume"
	b.text = "Resume"
	var row: Node = b.get_node_or_null("Words")
	if row is HBoxContainer:
		var words := row as HBoxContainer
		words.alignment = BoxContainer.ALIGNMENT_BEGIN
		var word: Node = words.get_node_or_null("Word")
		if word is Label:
			(word as Label).uppercase = true
		var lead := DeepUi.gap(words, DeepUi.pt(14) if DeepUi.phone else 22.0)
		words.move_child(lead, 0)
		if not DeepUi.phone:
			DeepUi.spacer(words)
			var cap := PanelContainer.new()
			var cap_style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 0.0, 0.0)
			cap_style.content_margin_left = 10
			cap_style.content_margin_right = 10
			cap_style.content_margin_top = 2
			cap_style.content_margin_bottom = 3
			cap.add_theme_stylebox_override("panel", cap_style)
			cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			words.add_child(cap)
			var key := DeepUi.label(cap, "ESC", 15, DeepUi.GO_HI)
			key.add_theme_font_override("font", DeepUi.bold_font())
			DeepUi.gap(words, 26.0)
	## No plate: the row says what it does and wears its key (the owner's I-P2 B, December 10, 2026).
	b.tooltip_text = ""
	return b

func _way(work: VBoxContainer, key: String, words: String, said: String) -> Button:
	## A way out: the kit's row (coral on a dark red slab for one that ends the run; the quit
	## row stays a plain one), and in its place, once pressed, the same row asking again.
	var harm: bool = key != "quit"
	var calm := DeepUi.menu_button(work, str(WAYS[key][0]), words, func() -> void: _arm(key), harm)
	calm.name = {"abandon": "Abandon", "leave": "Leave", "close_party": "CloseParty", "quit": "Quit"}.get(key, key)
	calm.tooltip_text = ""
	_ways[key] = [calm, null, said]
	return calm

func _arm(key: String) -> void:
	## The first press on a way out: in its place the same row asking again (made now, so the
	## keyboard never lands on a hidden one), and the foot says what it does. One asks at a time.
	if not _ways.has(key):
		return
	_disarm(false)
	_armed = key
	var pair: Array = _ways[key]
	var calm: Button = pair[0]
	var harm: bool = key != "quit"
	var armed := Armed.new()
	armed.name = calm.name + "Sure"
	armed.build(str(WAYS[key][0]), str(WAYS[key][1]) if not (DeepUi.phone and key == "quit") else "Close?", str(WAYS[key][2]), DeepUi.DANGER if harm else DeepUi.PAPER)
	_armed_at = Time.get_ticks_msec()
	armed.pressed.connect(func() -> void:
		## A press hard on the heels of the first (a double-click, a doubled tap) is not the
		## deliberate second press this asks for.
		if Time.get_ticks_msec() - _armed_at < ARM_GUARD_MS:
			return
		_act(key))
	calm.get_parent().add_child(armed)
	## The Lobby page's column is too narrow for the note beside the words: the foot says it.
	if _page == "lobby" and armed.get_node_or_null("Words/Note") != null:
		armed.get_node("Words/Note").visible = false
	calm.get_parent().move_child(armed, calm.get_index() + 1)
	calm.visible = false
	pair[1] = armed
	if _foot != null and is_instance_valid(_foot):
		_foot.text = _foot_words(str(pair[2]))
	DeepAudio.play("ui_deny", {"volume": 0.6})
	_focus.call_deferred(armed)
	if not DeepUi.headless() and is_inside_tree():
		DeepUi.shake(armed, 4.0, 0.25)

func _disarm(refocus: bool = true) -> void:
	## Called off: the row is its calm self again, with the keyboard back on it.
	if _armed.is_empty() or not _ways.has(_armed):
		_armed = ""
		return
	var pair: Array = _ways[_armed]
	_armed = ""
	if is_instance_valid(pair[1]):
		(pair[1] as Node).get_parent().remove_child(pair[1])
		(pair[1] as Node).queue_free()
	pair[1] = null
	if is_instance_valid(pair[0]):
		(pair[0] as Control).visible = true
		if refocus:
			_focus.call_deferred(pair[0])
	if _foot != null and is_instance_valid(_foot):
		_foot.text = ""

func _act(key: String) -> void:
	## The second press: done.
	_armed = ""
	match key:
		"abandon":
			close()
			abandon_requested.emit()
		"leave", "close_party":
			close()
			leave_requested.emit()
		"quit":
			quit_requested.emit()

func _offers(key: String) -> bool:
	## Whether the first page has this way out as a row.
	var in_run: bool = bool(context.get("in_run", false))
	var host: bool = bool(context.get("host", true))
	match key:
		"abandon":
			return in_run and host and not str(context.get("phase", "")) in ["salvage", "over"] and not bool(context.get("spar", false))
		"leave":
			return in_run and not host
		"close_party":
			return not in_run and host and not bool(context.get("solo", true))
		"quit":
			return not DeepUi.phone or OS.get_name() != "iOS"
	return false

func _foot_words(text: String) -> String:
	return text.replace("\n\n", " ")

func _text_height(text: String, said: Label, width: float) -> float:
	## How tall `text` stands wrapped in `width` at the label's size.
	if text.is_empty():
		return 0.0
	var font: Font = said.get_theme_font("font")
	var px: int = said.get_theme_font_size("font_size")
	var lines: int = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, px).y / maxf(1.0, font.get_height(px))
	return ceilf(float(maxi(1, lines)) * (font.get_height(px) + float(said.get_theme_constant("line_spacing")))) + 4.0

class PauseMark extends Control:
	## The pause mark on the first page's field: two leaning ink bars.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w: float = size.x * 0.34
		var lean: float = size.y * DeepUi.LEAN_NAME
		for i in range(2):
			var x: float = float(i) * size.x * 0.56
			draw_colored_polygon(PackedVector2Array([Vector2(x + lean, 0), Vector2(x + lean + w, 0), Vector2(x + w, size.y), Vector2(x, size.y)]), DeepUi.INK)

class Armed extends Button:
	## A way out asking its second press (QF-Pause's "Abandon?"): a slab of its tone with ink
	## words, and beside them what pressing it again does. Hover lightens it; the keyboard's ring
	## is the kit's.
	func build(glyph: String, words: String, note: String, tone: Color) -> void:
		text = words
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		DeepUi.set_text_size(self, 14)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(key, Color(0, 0, 0, 0))
		var lean: float = 10.0
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var box := DeepUi.poster_box(tone, Color(0, 0, 0, 0), 0.0, lean, 0.0)
			match state:
				"hover":
					box.fill = tone.lightened(0.16)
				"pressed", "hover_pressed":
					box.fill = tone.darkened(0.12)
			add_theme_stylebox_override(state, box)
		add_theme_stylebox_override("focus", DeepUi.focus_box(lean, 5.0))
		## On the phone the menu's own row height (32 points, review B2), reaching to 44.
		custom_minimum_size = Vector2(0, DeepUi.pt(DeepUi.PHONE_PRIMARY_TALL) if DeepUi.phone else 66.0)
		DeepUi.finger_reach(self)
		var row := HBoxContainer.new()
		row.name = "Words"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", int(DeepUi.pt(8)) if DeepUi.phone else 18)
		add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = DeepUi.pt(14) if DeepUi.phone else 30.0
		row.offset_right = -(DeepUi.pt(12) if DeepUi.phone else 26.0)
		DeepUi.icon(row, glyph, DeepUi.glyph_px(20) if DeepUi.phone else 26.0, DeepUi.INK).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var said := DeepUi.label(row, words, DeepUi.PHONE_PRIMARY_TEXT if DeepUi.phone else 30, DeepUi.INK)
		said.name = "Word"
		said.add_theme_font_override("font", DeepUi.display_font())
		said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not DeepUi.headless():
			said.material = DeepUi.lean_material()
		var line := DeepUi.label(row, note, 11 if DeepUi.phone else 14, DeepUi.INK, HORIZONTAL_ALIGNMENT_RIGHT)
		line.name = "Note"
		line.add_theme_font_override("font", DeepUi.bold_font())
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.custom_minimum_size.x = DeepUi.pt(80) if DeepUi.phone else 120.0
		## The phone's row is one line tall: the foot under the rows says it in full.
		line.visible = not DeepUi.phone
		mouse_entered.connect(func() -> void: DeepAudio.play("ui_hover", {"volume": 0.5, "gap": 0.07}))

# --- the party's cards -----------------------------------------------------------------------------

func _cards(parent: Node) -> void:
	if bool(context.get("in_run", false)) and bool(context.get("host", true)) and context.has("party"):
		_party_card(parent, context.party)
	if bool(context.get("host_lost", false)):
		_host_lost_card(parent)

func _card(parent: Node, tone: Variant) -> VBoxContainer:
	## A small plate on the sheet: slate, a hard shadow in its tone.
	var card := DeepUi.plate(parent, tone, DeepUi.pt(8) if DeepUi.phone else 14.0, 6.0, DeepUi.SLATE_HI)
	card.name = "PartyCard"
	card.size_flags_horizontal = Control.SIZE_FILL
	return DeepUi.vbox(card, int(DeepUi.pt(4)) if DeepUi.phone else 8)

func _host_lost_card(parent: Node) -> void:
	## A guest's host has gone (their game closed or the line dropped): nothing in the room
	## answers until they reopen the run, and Leave the party is the way home (November 20, 2026).
	var box := _card(parent, "coral")
	_wrap_stat(DeepUi.stat(box, "party", "The host's game has gone.", DeepUi.DANGER, 12 if DeepUi.phone else 15))
	## While the guest's game tries the host again (`host_retry`, every 5 seconds, November 21,
	## 2026), it says so: the seat is taken back by itself when the host reopens.
	var retrying: bool = bool(context.get("host_retry", false))
	var said: String = "Leave the party to go home; your stones and seat are kept."
	if DeepUi.phone and retrying:
		said = "Trying again every 5 seconds. Leave the party to go home."
	elif not DeepUi.phone:
		said = "Nothing here moves until they reopen the run. Their game is tried again every 5 seconds, and you go straight back into your seat when it opens. Leave the party to go home now: your stones and seat are kept for you." if retrying else "Nothing here moves until they reopen the run; then rejoin it from your workshop. Leave the party to go home now: your stones and seat are kept for you."
	DeepUi.wrap(box, said, 12 if DeepUi.phone else 14, DeepUi.PAPER)

func _party_card(parent: Node, party: Dictionary) -> void:
	## A run with a party in it, as its host sees it from here: who is away, and the line they
	## come back on. A run picked up again from its checkpoint starts with everyone away and no
	## line at all, and this is where the host opens one.
	var box := _card(parent, "blue")
	var size: int = 12 if DeepUi.phone else 15
	var away: Array = party.get("away", [])
	if away.is_empty():
		_wrap_stat(DeepUi.stat(box, "party", "Everyone is here.", DeepUi.GOOD, size))
	else:
		_wrap_stat(DeepUi.stat(box, "party", "Away: %s" % ", ".join(away), DeepUi.MUTED, size))
	_line_back(box, party)

func _line_back(box: Node, party: Dictionary) -> void:
	## The line a party run's players come back on, and its keys: open it on Steam (a run picked up
	## again from its checkpoint has none), the lobby's code to copy and the invite list, or the
	## address on this network.
	var size: int = 12 if DeepUi.phone else 15
	match str(party.get("status", "")):
		"local":
			DeepUi.wrap(box, "Open the party and they can come back to their seats, wherever the run has got to.", 12 if DeepUi.phone else 14, DeepUi.PAPER)
			var row := DeepUi.hbox(box, int(DeepUi.pt(6)) if DeepUi.phone else 10)
			## Steam only (the owner's workshop review U1, December 2, 2026).
			DeepUi.quiet_button(row, "party", "Open on Steam", func() -> void: reopen_requested.emit("steam"), false, 13 if DeepUi.phone else 15)
		"opening":
			DeepUi.stat(box, "hourglass", "Opening a Steam lobby…", DeepUi.GOLD_HI, size)
		_:
			var code: String = str(party.get("invite_code", ""))
			var lan: String = str(party.get("lan", ""))
			if not code.is_empty():
				_wrap_stat(DeepUi.stat(box, "party", "Steam lobby %s" % code, DeepUi.PAPER, size))
				var row := DeepUi.hbox(box, 10)
				DeepUi.quiet_button(row, "copy", "Copy", func() -> void: DisplayServer.clipboard_set(code), false, 15)
				DeepUi.quiet_button(row, "person", "Invite", func() -> void: invite_requested.emit(), false, 15)
			elif not lan.is_empty():
				_wrap_stat(DeepUi.stat(box, "crown", "Friends rejoin at %s" % lan, DeepUi.PAPER, size))
				var row := DeepUi.hbox(box, 10)
				DeepUi.quiet_button(row, "copy", "Copy", func() -> void: DisplayServer.clipboard_set(lan), false, 13 if DeepUi.phone else 15)
			else:
				DeepUi.stat(box, "check", "The party is open.", DeepUi.GOOD, size)

func _page_lobby() -> void:
	## The party's own page (the owner's L-1 B, December 10, 2026, from the round-2 prototype): each
	## player a plate with their picture, name, delver and whether they are on the line, and Send
	## home on every plate but yours; the line they come back on; and closing the party, which
	## asks again in its own row. Opened from the host's Lobby row on the first page.
	var phone: bool = DeepUi.phone
	var party: Dictionary = context.get("party", {})
	var members: Array = party.get("members", [])
	var work := _wide(DeepUi.tone_of("blue"), "party", "Lobby", func() -> void: _show("main"), "Back to the menu (Esc)")
	var columns := DeepUi.hbox(work, int(DeepUi.pt(16)) if phone else 40)
	columns.name = "Columns"
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := DeepUi.vbox(columns, int(DeepUi.pt(5)) if phone else 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.6
	var right := DeepUi.vbox(columns, int(DeepUi.pt(5)) if phone else 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var players := _group(left, "The party · %d of %d" % [members.size(), maxi(4, members.size())])
	players.add_theme_constant_override("separation", int(DeepUi.pt(5)) if phone else 10)
	for member in members:
		_member_plate(players, member, bool(party.get("can_kick", false)))
	var line := _group(right, "The line back")
	line.add_theme_constant_override("separation", int(DeepUi.pt(5)) if phone else 10)
	_line_back(line, party)
	DeepUi.spacer(right, false)
	_ways = {}
	_way(right, "close_party", "Close the party", _close_text())
	_foot = DeepUi.wrap(right, "", 12 if phone else 14, DeepUi.CORAL_TEXT)
	_foot.name = "WayFoot"
	_foot.custom_minimum_size.y = _text_height(_foot_words(_close_text()), _foot, DeepUi.pt(300) if phone else 340.0)

func _close_text() -> String:
	return "Everyone goes back to their own workshop."

func _member_plate(parent: Node, member: Dictionary, can_kick: bool) -> void:
	## One player of the party: their picture (the delver's, or the Birthstone they wear where the
	## delver has no face, as the seat tabs and party plates show them), name, delver and whether
	## they are on the line; Send home on everyone's but yours, while a run lets it.
	var phone: bool = DeepUi.phone
	var Roster: Script = load("res://view/home/roster.gd")
	var id: String = str(member.get("id", ""))
	var mine: bool = bool(member.get("me", false))
	var character: String = str(member.get("character", DeepContent.starter_character()))
	var stone: Dictionary = member.get("stone", {})
	var tone: Color = Roster.stone_tone(stone) if not stone.is_empty() else DeepUi.INFO
	var plate := PanelContainer.new()
	plate.name = "Member_" + id
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", Plates.pan(tone, int(DeepUi.pt(6)) if phone else 10, DeepUi.SLATE, int(DeepUi.pt(2)) if phone else 4))
	parent.add_child(plate)
	var row := DeepUi.hbox(plate, int(DeepUi.pt(8)) if phone else 14)
	var edge: float = DeepUi.pt(34) if phone else 56.0
	var face: Control = Roster.Portrait.new(character, Vector2(edge, edge), false, false, false, stone)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	var words := DeepUi.vbox(row, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := DeepUi.hbox(words, 6)
	if mine:
		DeepUi.you_badge(top)
	var named := DeepUi.label(top, str(member.get("name", "")), 14 if phone else 18, DeepUi.PAPER)
	named.name = "Name"
	named.add_theme_font_override("font", DeepUi.semibold_font())
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	named.custom_minimum_size.x = DeepUi.pt(60) if phone else 100.0
	named.tooltip_text = str(member.get("name", ""))
	var under := DeepUi.hbox(words, 8)
	DeepUi.label(under, Roster.named(character, stone), 11 if phone else 13, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var state: Array = ["skull", "Down", DeepUi.BAD] if bool(member.get("down", false)) else (["hourglass", "Away", DeepUi.MUTED] if bool(member.get("away", false)) else ["check", "Here", DeepUi.GOOD])
	DeepUi.pill(under, str(state[0]), str(state[1]), state[2], 11 if phone else 12).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if mine:
		var host := DeepUi.chip(row, "Host", DeepUi.ACCENT, 11 if phone else 12)
		host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return
	var send := DeepUi.quiet_button(row, "door", "Send home", func() -> void: kick_requested.emit(id), false, 13 if phone else 15)
	send.name = "SendHome_" + id
	send.add_theme_color_override("icon_normal_color", DeepUi.BAD)
	send.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	send.custom_minimum_size.y = DeepUi.pt(FINGER_BAND) if phone else 44.0
	send.disabled = not can_kick
	send.tooltip_text = "Send %s back to their own workshop." % str(member.get("name", "")) if can_kick else "A run keeps its party: players are sent home from the workshop."

static func _wrap_stat(row: HBoxContainer) -> void:
	## A stat's words wrapped on the phone's narrow card; the desk's stay on one line.
	if not DeepUi.phone:
		return
	for child in row.get_children():
		if child is Label:
			(child as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(child as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(child as Label).custom_minimum_size.x = DeepUi.pt(140)

func _abandon_text() -> String:
	var text: String = "It counts as a fall. Every stone in your bag rolls its salvage die, and only the top face brings it home. Stones you found and set on your rail are safe, and your vault is never touched."
	if bool(context.get("daily", false)):
		## A daily keeps nothing and only scores, and a fall scores no pyrite.
		text = "It counts as a fall: the pyrite you carry scores nothing, and only the stones whose salvage die shows its top face count toward today's score. Nothing from a daily dig is kept."
		if str(context.get("phase", "")) == "landing":
			text += "\n\nThe lift is right here: riding it up banks your whole score."
	if not bool(context.get("solo", true)):
		text += "\n\nThe whole party climbs out with you."
	return text

func _leave_text() -> String:
	return "You drop out of the expedition and go back to your own workshop. Whatever you carry stays down there with them."

func _quit_text() -> String:
	if bool(context.get("spar", false)):
		return "A bout in the pit is not saved: the game opens in the workshop next time."
	if bool(context.get("in_run", false)):
		if bool(context.get("host", true)):
			## Saved as it goes since November 21, 2026: a fight at the start of each turn.
			return "The expedition is saved as it goes (a fight at the start of each turn), and picks up from there next time."
		return "You will drop out of the party."
	return "Everything in the workshop is saved."

func _invite_text() -> String:
	var text: String = "You leave this expedition for theirs. " + _quit_text()
	if bool(context.get("host", true)) and not bool(context.get("solo", true)):
		text += "\n\nYour party waits where the run was last saved until you reopen it."
	return text

# --- a question: its own small sheet ---------------------------------------------------------------

func _question(glyph: String, title: String, tone: Color) -> VBoxContainer:
	## A sheet that asks one thing (rejoin, an invitation, a name, a way out the first page has no
	## row for): the desk's has a field with the question's mark and the question on ink beside
	## it; the phone's has its band. Returns the work's column, the question already on it.
	var work: VBoxContainer
	if DeepUi.phone:
		work = _band(tone, glyph, title, "", "", Callable(), Vector2(DeepUi.pt(440), 0))
		return work
	var parts: Array = _sheet(ASK_SHEET, ASK_FIELD, tone, Vector4(40, 40, 44, 34))
	var field: Control = parts[0]
	work = parts[1]
	var family: Dictionary = DeepUi.family(tone)
	var art := DeepUi.center(field)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_theme_constant_override("margin_right", int(FIELD_LEAN + 10))
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(150, 150)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(stack)
	var shade := DeepUi.icon(stack, glyph, 150.0, family.shadow)
	shade.position = Vector2(10, 10)
	shade.size = Vector2(150, 150)
	var mark := DeepUi.icon(stack, glyph, 150.0, DeepUi.INK)
	mark.size = Vector2(150, 150)
	var said := DeepUi.facet_name(work, title, 40, DeepUi.PAPER, family.shadow)
	said.name = "Question"
	_fit_name(said, ASK_SHEET.x - ASK_FIELD - 84.0, 40, 26)
	return work

func _answers(work: VBoxContainer, safe_words: String, safe: Callable, verb: String, glyph: String, harm: bool, act: Callable) -> Array:
	## The question's two answers: the safe one quiet, the other green (or coral when it ends
	## something). The safe one has the keyboard.
	DeepUi.spacer(work, false)
	var row := DeepUi.hbox(work, int(DeepUi.pt(8)) if DeepUi.phone else 14)
	row.alignment = BoxContainer.ALIGNMENT_END
	var back := DeepUi.quiet_button(row, "prev", safe_words, safe, false, 13 if DeepUi.phone else 16)
	back.name = "GoBack"
	DeepUi.voice(back, "ui_back")
	var go: Button
	if harm:
		go = DeepUi.menu_button(row, glyph, verb, act, true)
		go.custom_minimum_size.y = DeepUi.pt(44) if DeepUi.phone else 56.0
	else:
		go = DeepUi.go_button(row, glyph, verb, act)
	if DeepUi.phone:
		back.custom_minimum_size = Vector2(DeepUi.pt(120), DeepUi.pt(44))
	else:
		back.custom_minimum_size.y = 56.0
		go.custom_minimum_size.y = maxf(go.custom_minimum_size.y, 56.0)
	_focus.call_deferred(back)
	return [back, go]

func _page_confirm(glyph: String, title: String, text: String, verb: String, harm: bool, act: Callable) -> void:
	var work := _question(glyph, title, DeepUi.CORAL if harm else DeepUi.GOLD)
	DeepUi.wrap(work, text, 13 if DeepUi.phone else 16, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(400) if DeepUi.phone else 0.0)
	_answers(work, "Go back", func() -> void: _show("main"), verb, glyph, harm, act)

func _page_rejoin() -> void:
	var work := _question("party", "Rejoin your party?", Color(DeepUi.FAMILIES.blue.field))
	var host: String = str(_rejoin.get("host", ""))
	var mine: String = str(DeepContent.mine(str(_rejoin.get("mine", ""))).get("name", ""))
	var party: String = ("%s's party" % host) if not host.is_empty() else "a party"
	var text: String = "Your game closed while you were on a run with %s%s. If the run is still going, you take your seat again where you left it." % [party, (" in %s" % mine) if not mine.is_empty() else ""]
	DeepUi.wrap(work, text, 13 if DeepUi.phone else 16, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(400) if DeepUi.phone else 0.0)
	var record: Dictionary = _rejoin
	var pair: Array = _answers(work, "Not now", func() -> void:
		close()
		rejoin_declined.emit(), "Rejoin", "party", false, func() -> void:
		close()
		rejoin_requested.emit(record))
	_focus.call_deferred(pair[1])

func edit_player_name() -> void:
	_show("player_name")

func _page_player_name() -> void:
	## The name editor as a question (the Player page edits the name in place; this one is kept
	## for whatever asks the menu for it).
	var work := _question("person", "Player name", DeepUi.GOLD)
	DeepUi.label(work, "The name other players see in your party.", 13 if DeepUi.phone else 16, DeepUi.MUTED)
	_name_field = LineEdit.new()
	_name_field.name = "NameField"
	_name_field.max_length = DeepProfile.NAME_LIMIT
	_name_field.text = str(context.get("player_name", DeepProfile.DEFAULT_NAME))
	_name_field.placeholder_text = DeepProfile.DEFAULT_NAME
	_name_field.custom_minimum_size.y = DeepUi.pt(40) if DeepUi.phone else 52.0
	DeepUi.set_text_size(_name_field, 20)
	_paper_field(_name_field)
	work.add_child(_name_field)
	DeepUi.label(work, "Up to %d characters." % DeepProfile.NAME_LIMIT, 12 if DeepUi.phone else 14, DeepUi.DIM)
	var pair: Array = _answers(work, "Cancel", close, "Save", "check", false, _save_player_name)
	var save: Button = pair[1]
	save.name = "SavePlayerName"
	save.disabled = _name_field.text.strip_edges().is_empty()
	_name_field.text_changed.connect(func(value: String) -> void: save.disabled = value.strip_edges().is_empty())
	_name_field.text_submitted.connect(func(_value: String) -> void: _save_player_name())
	_focus_name.call_deferred(_name_field)

static func _paper_field(field: LineEdit) -> void:
	## A text field as the boards draw one: paper, leaning ends, ink words; a paper ring with the
	## keyboard in it.
	var box := DeepUi.poster_box(DeepUi.PAPER, Color(0, 0, 0, 0), 0.0, 7.0, 0.0)
	box.content_margin_left = 16
	box.content_margin_right = 14
	field.add_theme_stylebox_override("normal", box)
	var lit: DeepUi.PosterBox = box.duplicate()
	lit.line = DeepUi.GOLD
	lit.line_width = 3.0
	field.add_theme_stylebox_override("focus", lit)
	field.add_theme_color_override("font_color", DeepUi.INK)
	field.add_theme_color_override("caret_color", DeepUi.INK)
	field.add_theme_color_override("font_placeholder_color", Color(DeepUi.INK, 0.45))
	field.add_theme_color_override("selection_color", Color(DeepUi.GOLD, 0.55))
	field.add_theme_color_override("font_selected_color", DeepUi.INK)
	field.add_theme_font_override("font", DeepUi.bold_font())

func _focus_name(field: LineEdit) -> void:
	if visible and is_instance_valid(field) and field.is_inside_tree():
		field.grab_focus()
		field.select_all()

func rename(value: String) -> void:
	## A name saved somewhere else (the Player page's own editor): told to the app, which saves
	## it, tells the party and draws the workshop again.
	var player_name: String = value.strip_edges()
	if not player_name.is_empty():
		player_name_changed.emit(player_name)

func _save_player_name() -> void:
	var player_name: String = _name_field.text.strip_edges()
	if player_name.is_empty():
		return
	player_name_changed.emit(player_name)
	close()

# --- the settings ----------------------------------------------------------------------------------

func _wide(tone: Color, glyph: String, title: String, back: Callable, back_tip: String) -> VBoxContainer:
	## The settings' sheet and the controls' (QF-Settings): wide, the field slate with the page's
	## mark, its name and Back; the work on ink. The phone's: its band, full screen.
	if DeepUi.phone:
		return _band(tone, glyph, title, "Done" if title == "Settings" else "Back", "check" if title == "Settings" else "prev", back, _phone_full())
	var parts: Array = _sheet(WIDE_SHEET, WIDE_FIELD, tone, Vector4(44, 36, 46, 24))
	## The page's field is laid by hand (its mark large behind its name), not in the box.
	(parts[0] as Node).free()
	_page_field(parts[2], tone, glyph, title, back, back_tip)
	return parts[1]

func _settings_back() -> void:
	if _direct:
		close()
	else:
		_show("main")

func _page_settings() -> void:
	if DeepUi.phone:
		_page_settings_phone()
		return
	var work := _wide(DeepUi.tone_of("slate"), "gear", "Settings", _settings_back, "Back to the menu (Esc)")
	## Two columns, the boards' four groups.
	var columns := DeepUi.hbox(work, 52)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := DeepUi.vbox(columns, 26)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right := DeepUi.vbox(columns, 26)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var group := _group(left, "Display")
	_row(group, "Fullscreen", _toggle("fullscreen", false))
	_row(group, "Vertical sync", _toggle("vsync", true))
	_row(group, "Graphics", _choice("quality", QUALITY, 0), "Auto starts at Medium, rises to High when the game runs smoothly, and eases off if fights run slow.")
	_row(group, "Soften edges (FXAA)", _toggle("fxaa", false), "Runs a smoothing pass over the room on top of the multisampling: softer ink creases and crystal edges, a softer picture with them. Low graphics always has it.")
	_row(group, "Ink outlines", _toggle("outlines", true), "Draws the rock and the creatures in line. Off for a few more frames a second.")
	group = _group(left, "Sound")
	_row(group, "Master volume", _slider("master_volume", 0.8))
	_row(group, "Effects", _slider("sfx_volume", 0.85), "Every sound the game makes is written by the game itself.")
	_row(group, "Music", _slider("music_volume", 0.6), "The music is written by the game too, from a few lines of score for each piece.")
	## Soundtrack selection is intentionally not exposed in the player menu.
	group = _group(right, "Comfort")
	_row(group, "Screen shake", _slider("shake", 1.0))
	_row(group, "Fewer flashes", _toggle("reduced_motion", false), "Softens the flashes and color smears on heavy blows.")
	_row(group, "Rumble", _toggle("rumble", true), "Shakes a gamepad (or a phone) as dice count, gems fire, and blows land.")
	_row(group, "Text size", _choice("text_size", TEXT_SIZES, 0.0), "Large sets the smallest words on every screen at the biggest size the screens still fit. A small window already shows them that size.")
	_row(group, "Color marks", _marks(), "Marks each color with the shape its stones are cut in: Red a triangle, Blue a square, Green a heart, Violet a pear, Gold a hexagon, White a circle, Opal an oval. On stones, empty sockets, and color dots.")
	group = _group(right, "Fights")
	_row(group, "Fight speed", _choice("speed", SPEEDS, 1.0), "How fast a locked-in turn plays out, every animation with it. F toggles 4× mid-fight; a click or Space hurries one turn.")
	_row(group, "Deadly-face marks", _toggle("deadly_marks", true), "Marks every creature face that would put you down this turn if it lands, counted after your rail fires with the hand you hold: red when it does it alone, amber when only with another face. Hover a mark for what it means.")
	_row(group, "Gem count", _choice("count", COUNTS, 1.0), "How each gem counts its number out before it fires: every die and multiplier (Full), the same twice as fast (Quick), or only the total (Off). In a party, the host's choice.")

func _page_settings_phone() -> void:
	## The phone's settings (board home-you): the whole screen in two columns under the band.
	## No Fullscreen, Vertical sync or Text size (one size on a phone, already large); Rumble is
	## Vibration; How to play and the version live here.
	var work := _wide(DeepUi.tone_of("slate"), "gear", "Settings", _settings_back, "")
	var columns := DeepUi.hbox(work, int(DeepUi.pt(16)))
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := DeepUi.vbox(columns, int(DeepUi.pt(6)))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right := DeepUi.vbox(columns, int(DeepUi.pt(6)))
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var group := _group(left, "Sound")
	_row(group, "Master volume", _slider("master_volume", 0.8))
	_row(group, "Effects", _slider("sfx_volume", 0.85))
	_row(group, "Music", _slider("music_volume", 0.6))
	group = _group(left, "Fights")
	_row(group, "Fight speed", _choice("speed", SPEEDS, 1.0), "How fast a locked-in turn plays out. A tap or a hold hurries one turn.")
	_row(group, "Deadly-face marks", _toggle("deadly_marks", true), "Marks every creature face that would put you down this turn if it lands, after your rail fires: red alone, amber only with another face. Hold a mark for what it means.")
	_row(group, "Gem count", _choice("count", COUNTS, 1.0), "How each gem counts its number out before it fires: in full, twice as fast, or only the total. In a party, the host's choice.")
	group = _group(left, "Picture")
	_row(group, "Graphics", _choice("quality", QUALITY, 0), "Auto starts at Medium, rises to High when the game runs smoothly, and eases off if fights run slow.")
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", int(DeepUi.pt(6)))
	pair.add_child(_toggle("fxaa", false))
	DeepUi.label(pair, "Ink outlines", 13, DeepUi.PAPER).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pair.add_child(_toggle("outlines", true))
	_row(group, "Soften edges", pair, "Soften edges smooths the room's lines; Ink outlines draws the rock and creatures in line (off for a few more frames a second).")
	group = _group(right, "Comfort")
	_row(group, "Screen shake", _slider("shake", 1.0))
	_row(group, "Fewer flashes", _toggle("reduced_motion", false), "Softens the flashes and color smears on heavy blows.")
	_row(group, "Vibration", _toggle("rumble", true), "The phone buzzes as dice count, gems fire, and blows land.")
	_row(group, "Color marks", _marks(), "Marks each color with the shape its stones are cut in, on stones, empty sockets, and color dots.")
	group = _group(right, "The game")
	var made := Control.new()
	var how := DeepUi.quiet_button(made, "book", "Open", func() -> void: _show("controls"), false, 12)
	made.remove_child(how)
	made.free()
	how.name = "HowToPlay"
	how.custom_minimum_size = Vector2(DeepUi.pt(90), DeepUi.pt(FINGER_BAND))
	how.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row(group, "How to play", how)
	DeepUi.label(right, "Deep Cut v%s" % str(ProjectSettings.get_setting("application/config/version", "")), 11, DeepUi.MUTED)

func _group(parent: Node, title: String) -> VBoxContainer:
	## A group of rows under its name in the display face (QF-Settings' Display, Sound...).
	var group := DeepUi.vbox(parent, 0)
	group.name = "Group_" + title
	var said := DeepUi.label(group, title, 22 if DeepUi.phone else 36, DeepUi.PAPER)
	said.add_theme_font_override("font", DeepUi.display_font())
	if not DeepUi.headless():
		said.material = DeepUi.lean_material()
	said.custom_minimum_size.y = DeepUi.pt(22) if DeepUi.phone else 50.0
	said.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return group

func _row(group: VBoxContainer, text: String, control: Control, hint: String = "") -> void:
	## One setting: its name at the left, its control at the right, a rule under it (none under a
	## group's last). A switch's whole row presses it.
	var line := PanelContainer.new()
	line.name = "Row"
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = DeepUi.SLATE_HI
	style.content_margin_left = 2
	style.content_margin_right = 4
	line.add_theme_stylebox_override("panel", style)
	line.custom_minimum_size.y = DeepUi.pt(PHONE_ROW) if DeepUi.phone else ROW
	## The rule above every row but the group's first (the board's border under all but the last).
	if group.get_child_count() > 1:
		style.border_width_top = int(DeepUi.pt(1)) if DeepUi.phone else 2
	group.add_child(line)
	var row := DeepUi.hbox(line, int(DeepUi.pt(8)) if DeepUi.phone else 14)
	var name_label := DeepUi.label(row, text, 13 if DeepUi.phone else 16, DeepUi.PAPER)
	name_label.add_theme_font_override("font", DeepUi.semibold_font())
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.tooltip_text = hint
	name_label.mouse_filter = Control.MOUSE_FILTER_STOP if (not hint.is_empty() or control is CheckButton) else Control.MOUSE_FILTER_IGNORE
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.size_flags_horizontal = Control.SIZE_SHRINK_END
	control.tooltip_text = hint
	if control.get_parent() != null:
		control.get_parent().remove_child(control)
	row.add_child(control)
	if control is CheckButton:
		## The name answers the pointer as the switch does (the board's row turns gold under it).
		var switch := control as CheckButton
		name_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		name_label.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
				switch.button_pressed = not switch.button_pressed)
		var light := func(on: bool) -> void:
			name_label.add_theme_color_override("font_color", DeepUi.GOLD_HI if on else DeepUi.PAPER)
		name_label.mouse_entered.connect(func() -> void: light.call(true))
		name_label.mouse_exited.connect(func() -> void: light.call(switch.has_focus()))
		switch.mouse_entered.connect(func() -> void: light.call(true))
		switch.mouse_exited.connect(func() -> void: light.call(switch.has_focus()))
		switch.focus_entered.connect(func() -> void: light.call(true))
		switch.focus_exited.connect(func() -> void: light.call(false))

func _changed(key: String, value: Variant) -> void:
	settings[key] = value
	settings_changed.emit()
	## A level you cannot hear is a level you cannot set: every nudge gives you something.
	if key.ends_with("_volume"):
		DeepAudio.play("ui_tap", {"gap": 0.1})
	## Likewise a rumble switched on is felt at once.
	if key == "rumble" and bool(value):
		DeepAudio.tap()

func _toggle(key: String, fallback: bool) -> CheckButton:
	var box := CheckButton.new()
	box.name = "Switch_" + key
	box.button_pressed = bool(settings.get(key, fallback))
	box.custom_minimum_size = Vector2(DeepUi.pt(DeepUi.FINGER_LEAST) * 1.5, DeepUi.pt(DeepUi.FINGER_LEAST)) if DeepUi.phone else Vector2(64, 44)
	box.focus_mode = Control.FOCUS_ALL
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	## Just the switch: the button look the theme gives every Button would make it a bar.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		box.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	box.add_theme_stylebox_override("focus", DeepUi.focus_box(0.0, 1.0))
	box.toggled.connect(func(on: bool) -> void:
		DeepAudio.play("ui_toggle")
		_changed(key, on))
	return box

func _slider(key: String, fallback: float) -> HBoxContainer:
	## A level: the kit's slider, its share in gold, and the number beside it (QF-Settings).
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(DeepUi.pt(6)) if DeepUi.phone else 10)
	var slider := HSlider.new()
	slider.name = "Slider_" + key
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(settings.get(key, fallback))
	slider.custom_minimum_size = Vector2(DeepUi.pt(120), DeepUi.pt(DeepUi.FINGER_LEAST)) if DeepUi.phone else Vector2(176, 44)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(slider)
	## The engine gives a slider no focus look of its own: the kit's paper ring, while the
	## keyboard or a pad is on it (a click leaves it off, as it does on a button).
	var ring := Panel.new()
	ring.add_theme_stylebox_override("panel", DeepUi.focus_box(0.0, 0.0))
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.visible = false
	slider.add_child(ring)
	slider.focus_entered.connect(func() -> void: ring.visible = slider.has_focus(true))
	slider.focus_exited.connect(func() -> void: ring.visible = false)
	var readout := HBoxContainer.new()
	readout.add_theme_constant_override("separation", 1)
	readout.custom_minimum_size.x = DeepUi.pt(34) if DeepUi.phone else 58.0
	readout.alignment = BoxContainer.ALIGNMENT_END
	readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(readout)
	readout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number := DeepUi.label(readout, str(int(round(slider.value * 100.0))), 12 if DeepUi.phone else 19, DeepUi.PAPER)
	number.name = "Level"
	number.add_theme_font_override("font", DeepUi.bold_font())
	if not DeepUi.headless():
		number.material = DeepUi.lean_material()
	var sign := DeepUi.label(readout, "%", 11 if DeepUi.phone else 15, DeepUi.MUTED)
	## Both sit on one line at their feet: the sign small beside the number.
	for part in [number, sign]:
		(part as Label).vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		(part as Label).size_flags_vertical = Control.SIZE_FILL
	slider.value_changed.connect(func(value: float) -> void:
		number.text = str(int(round(value * 100.0)))
		_changed(key, value))
	return row

func _choice(key: String, options: Array, fallback: Variant) -> HBoxContainer:
	## A row of segments, the chosen one paper with ink words (QF-Settings): for settings with a
	## handful of values.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var current: float = float(settings.get(key, fallback))
	var buttons: Array = []
	for option in options:
		var b := Button.new()
		b.text = str(option[0])
		b.name = "Choice_%s_%s" % [key, str(option[0])]
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		DeepUi.set_text_size(b, 12 if DeepUi.phone else 15)
		b.add_theme_font_override("font", DeepUi.bold_font())
		b.custom_minimum_size = Vector2(DeepUi.pt(40), DeepUi.pt(DeepUi.FINGER_LEAST)) if DeepUi.phone else Vector2(50, 44)
		row.add_child(b)
		buttons.append(b)
		_segment(b, is_equal_approx(float(option[1]), current))
	for i in range(buttons.size()):
		var value: Variant = options[i][1]
		buttons[i].pressed.connect(func() -> void:
			DeepAudio.play("ui_tap")
			for j in range(buttons.size()):
				_segment(buttons[j], j == i)
			DeepUi.pulse(buttons[i], 1.06, 0.2)
			_changed(key, value))
	return row

static func _segment(b: Button, on: bool) -> void:
	## One segment's look: slate with muted words, lighter under the pointer; the chosen paper.
	var pad: float = DeepUi.pt(8) if DeepUi.phone else 12.0
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fill: Color = DeepUi.PAPER if on else (DeepUi.LINE if state in ["hover", "pressed", "hover_pressed"] else DeepUi.SLATE)
		var box := DeepUi.poster_box(fill, Color(0, 0, 0, 0), 0.0, 5.0, 0.0)
		box.content_margin_left = pad
		box.content_margin_right = pad
		b.add_theme_stylebox_override(state, box)
	b.add_theme_stylebox_override("focus", DeepUi.focus_box(5.0, 3.0))
	var words: Color = DeepUi.INK if on else DeepUi.MUTED
	for key in ["font_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(key, words)
	b.add_theme_color_override("font_hover_color", DeepUi.INK if on else DeepUi.PAPER)
	b.add_theme_color_override("font_hover_pressed_color", DeepUi.INK if on else DeepUi.PAPER)
	b.set_meta("chosen", on)

func _marks() -> HBoxContainer:
	## The color marks' switch, and the marks themselves beside it, so the setting shows what
	## it puts on the screen before it is switched on: bright while it is on.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var switch := _toggle("color_marks", false)
	row.add_child(switch)
	DeepUi.gap(row, 4)
	var marks: Array = []
	for key in ["RED", "BLUE", "GREEN", "VIOLET", "GOLD", "WHITE", "OPAL"]:
		var mark := DeepUi.ColorMark.new(str(key), DeepUi.pt(11) if DeepUi.phone else 16.0, true)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_PASS
		mark.tooltip_text = str(DeepContent.color(str(key)).get("name", key))
		mark.modulate.a = 1.0 if switch.button_pressed else 0.45
		row.add_child(mark)
		marks.append(mark)
	switch.toggled.connect(func(on: bool) -> void:
		for mark in marks:
			(mark as Control).modulate.a = 1.0 if on else 0.45)
	return row

# --- the soundtrack, the controls --------------------------------------------------------------------

func _page_soundtrack() -> void:
	## A piece for each place: click one to make it the one that plays there.
	var work := _wide(DeepUi.GOLD, "pulse", "Soundtrack", func() -> void: _show("settings"), "Back to the settings (Esc)")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", int(DeepUi.pt(4)) if DeepUi.phone else 10)
	work.add_child(grid)
	var picks: Dictionary = settings.get("music_picks", {}) if settings.get("music_picks", {}) is Dictionary else {}
	for place in DeepScore.PLACES:
		var tone: Color = DeepUi.GOLD if place == DeepScore.HOME else Plates.mine_tone(place)
		var strip := _where_strip(grid, DeepScore.place_name(place), DeepUi.family(tone).hl)
		strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var row := DeepUi.hbox(grid, 6)
		var chosen: String = DeepScore.pick(place, picks)
		for id in DeepScore.tracks_for(place):
			var piece_id: String = str(id)
			var b := Button.new()
			b.text = str(DeepScore.track(piece_id).get("name", piece_id))
			DeepUi.set_text_size(b, 13)
			b.add_theme_font_override("font", DeepUi.bold_font())
			b.custom_minimum_size = Vector2(DeepUi.pt(80) if DeepUi.phone else 150.0, DeepUi.pt(DeepUi.FINGER_LEAST) if DeepUi.phone else 40.0)
			b.tooltip_text = "Play this one here"
			b.pressed.connect(func() -> void: _choose_piece(place, piece_id))
			row.add_child(b)
			_segment(b, piece_id == chosen)

func _choose_piece(place: String, piece_id: String) -> void:
	var picks: Dictionary = settings.get("music_picks", {}) if settings.get("music_picks", {}) is Dictionary else {}
	picks = picks.duplicate()
	picks[place] = piece_id
	settings["music_picks"] = picks
	settings_changed.emit()
	_show("soundtrack")

func _page_controls() -> void:
	if DeepUi.phone:
		_page_touches()
		return
	var back_to: String = _controls_from
	var work := _wide(DeepUi.tone_of("slate"), "book", "Controls", func() -> void: _show(back_to), "Back (Esc)")
	var list := DeepUi.vbox(work, 2)
	for entry in CONTROLS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.custom_minimum_size.y = 42.0
		list.add_child(row)
		var cell := HBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_END
		cell.custom_minimum_size.x = 150.0
		row.add_child(cell)
		_key_cap(cell, str(entry[0]), 15)
		var words := DeepUi.label(row, str(entry[1]), 16, DeepUi.PAPER)
		words.add_theme_font_override("font", DeepUi.semibold_font())
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _key_cap(parent: Node, text: String, size: int) -> PanelContainer:
	## A key, or what a finger does, on a leaning slate cap in capitals.
	var cap := PanelContainer.new()
	var style := DeepUi.poster_box(DeepUi.SLATE_HI, Color(0, 0, 0, 0), 0.0, 6.0, 0.0)
	style.content_margin_left = DeepUi.pt(8) if DeepUi.phone else 12.0
	style.content_margin_right = DeepUi.pt(8) if DeepUi.phone else 12.0
	style.content_margin_top = DeepUi.pt(2) if DeepUi.phone else 4.0
	style.content_margin_bottom = DeepUi.pt(2) if DeepUi.phone else 5.0
	cap.add_theme_stylebox_override("panel", style)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cap)
	var word := DeepUi.label(cap, text, size, DeepUi.GOLD_HI)
	word.uppercase = true
	word.add_theme_font_override("font", DeepUi.bold_font())
	return cap

func _page_touches() -> void:
	## How to play on the phone: what a finger does (board sys-touch).
	var back_to: String = _controls_from if not _direct else "settings"
	var work := _wide(DeepUi.tone_of("slate"), "book", "How to play", func() -> void: _show(back_to), "")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", int(DeepUi.pt(10)))
	grid.add_theme_constant_override("v_separation", int(DeepUi.pt(5)))
	work.add_child(grid)
	for entry in TOUCHES:
		var cell := HBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_END
		cell.custom_minimum_size.x = DeepUi.pt(90)
		cell.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(cell)
		_key_cap(cell, str(entry[0]), 12)
		DeepUi.wrap(grid, str(entry[1]) + ".", 12, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, _phone_full().x - DeepUi.pt(140))
