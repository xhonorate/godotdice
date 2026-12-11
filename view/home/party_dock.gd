extends RefCounted
## The party, in the top bar: everyone in it as a small portrait marked with where they stand
## (ready, waiting, away, or short of the fare), and the way to bring friends in. A click
## opens the popover: who is in the party and how ready, a showcase for each of them, and how
## to host or join a party over the network.

const Roster = preload("res://view/home/roster.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")

## The marks a member's portrait carries: [glyph, tone, words].
static func standing(home: Control, id: String) -> Array:
	var member: Dictionary = home.lobby.get("members", {}).get(id, {})
	if not bool(member.get("connected", true)):
		return ["hourglass", DeepUi.BAD, "away"]
	if home.member_short(member):
		return ["coin", Color("ffb04a"), "can't pay the fare"]
	if id == str(home.lobby.get("host", "p0")):
		return ["crown", DeepUi.ACCENT, "host"]
	if bool(member.get("ready", false)):
		return ["check", DeepUi.GOOD, "ready"]
	return ["hourglass", DeepUi.MUTED, "not ready"]

static func dock(home: Control, bar: HBoxContainer) -> void:
	## The party in the old top bar, kept for a page that has not moved into the Poster shell yet
	## (SHELL.md part 2): everyone's face with their standing, and how many are ready.
	var holder := PanelContainer.new()
	var rest := DeepUi.slab(DeepUi.SLATE_HI, Color(0, 0, 0, 0) if not home._party_open else DeepUi.ACCENT, 4, 3)
	rest.content_margin_left = 12
	rest.content_margin_right = 14
	holder.add_theme_stylebox_override("panel", rest)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	holder.tooltip_text = "The party: who is in it, and how friends join"
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.name = "PartyDock"
	bar.add_child(holder)
	var row := DeepUi.hbox(holder, 6)
	var order: Array = home.lobby.get("order", [])
	for id in order.slice(0, 4):
		var member: Dictionary = home.lobby.members.get(id, {})
		var mark: Array = standing(home, str(id))
		var face := Control.new()
		face.custom_minimum_size = Vector2(32, 32)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(face)
		face.add_child(Roster.Portrait.new(str(member.get("character", DeepContent.starter_character())), Vector2(32, 32), false, false, false, _stone_of(home, str(id))))
		var dot := DeepUi.icon(face, str(mark[0]), 13, mark[1])
		dot.position = Vector2(20, 19)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if order.size() > 4:
		DeepUi.label(row, "+%d" % (order.size() - 4), 13, DeepUi.MUTED)
	var alone: bool = order.size() <= 1
	DeepUi.stat(row, "party", "Play together" if alone else "%d of %d ready" % [_ready_count(home), order.size()], DeepUi.MUTED if alone else DeepUi.PAPER, 13)
	holder.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			DeepAudio.play("ui_open" if not home._party_open else "ui_back", {"volume": 0.7})
			home._party_open = not home._party_open
			home._showcase_of = ""
			home._render())

## The party at the top right of every place (the owner's workshop review U1, December 2, 2026:
## Steam only, no party menu): your face first and each friend's after it, then an open seat with
## a plus for each place left (the owner's request, December 2, 2026: no Invite key). A press on
## an open seat opens a Steam lobby if there is none yet and the Steam overlay's invite list; in
## a party a way out follows. A friend's face shows their showcase; the host takes one out with a
## right-click. A build without Steam (the phone) shows your face alone.
const SEATS: int = 4
const SEAT: float = 48.0
## The way out's width.
const OUT_W: float = 48.0

static func steam_built() -> bool:
	## Whether this build carries Steam: without it there is no party to make.
	return Engine.has_singleton("Steam")

static func steam_up() -> bool:
	## Steam built in and its client running: an open seat invites through it.
	return steam_built() and load("res://net/steam_transport.gd").live() != null

static func lan_fallback() -> bool:
	## The desk without Steam running (the owner's P-AP B, December 10, 2026): an open seat makes
	## the party on this network instead (`_lan_panel`).
	return not DeepUi.phone and not steam_up()

static func in_party(home: Control) -> bool:
	return home.lobby.get("order", []).size() > 1

static func can_invite(home: Control) -> bool:
	## Alone, or hosting with a seat free: a guest's friends are invited by the host. The desk
	## always has its seats (this network when Steam is not running); the phone needs Steam.
	var order: Array = home.lobby.get("order", [])
	return (steam_built() or not DeepUi.phone) and (order.size() <= 1 or (home.is_host and order.size() < SEATS))

static func seats(home: Control, bar: Control, right: float = 1576.0, top: float = 22.0) -> Control:
	## The chip as a row whose right end is at `right`. Named "PartyDock".
	var row := HBoxContainer.new()
	row.name = "PartyDock"
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(row)
	var order: Array = home.lobby.get("order", [])
	var ids: Array = order.duplicate()
	## Yours first, whoever hosts.
	if ids.has(home.local_id):
		ids.erase(home.local_id)
		ids.push_front(home.local_id)
	elif ids.is_empty():
		ids = [home.local_id]
	for index in range(mini(ids.size(), SEATS)):
		var extra: int = ids.size() - SEATS if index == SEATS - 1 and ids.size() > SEATS else 0
		row.add_child(_seat(home, str(ids[index]), index, extra))
	if can_invite(home):
		for index in range(maxi(0, SEATS - ids.size())):
			row.add_child(_open_seat(home, ids.size() + index))
	if in_party(home) or (home.is_host and (not home.invite_code.is_empty() or home.status == "hosting")):
		row.add_child(_way_out(home))
	row.reset_size()
	row.position = Vector2(right - row.get_combined_minimum_size().x, top)
	return row

static func _open_seat(home: Control, index: int) -> Button:
	## A seat no one sits in: an ink slab with a plus, green under the pointer. A press invites:
	## the lobby opens on Steam first if there is none.
	var seat := SeatButton.new()
	seat.name = "Open%d" % index
	seat.open_seat = true
	seat.custom_minimum_size = Vector2(SEAT, SEAT)
	seat.focus_mode = Control.FOCUS_ALL
	seat.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var opening: bool = home.status == "opening"
	seat.disabled = opening
	seat.tooltip_text = "Opening a Steam lobby…" if opening else ("An open seat. Press to invite a friend through Steam: your party opens on Steam as you do, and friends who accept come straight in." if home.invite_code.is_empty() else "An open seat. Press to invite a friend through Steam.")
	var nearby: bool = lan_fallback() and home.invite_code.is_empty()
	if nearby:
		seat.tooltip_text = "An open seat. Steam is not running: press to play on this network."
	seat.pressed.connect(func() -> void:
		DeepAudio.play("ui_open", {"volume": 0.7})
		if nearby:
			## Steam is not up: the seat opens this network's keys under the faces instead.
			home._showcase_of = ""
			home.set_meta("lan_open", not bool(home.get_meta("lan_open", false)))
			home._party_open = bool(home.get_meta("lan_open"))
			home._render()
			return
		home.invite_requested.emit())
	return seat

static func _way_out(home: Control) -> Button:
	## Out of the party: a door in warning red. A host with friends in it presses twice.
	var out := SeatButton.new()
	out.name = "LeaveParty"
	out.custom_minimum_size = Vector2(OUT_W, SEAT)
	out.focus_mode = Control.FOCUS_ALL
	out.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var door := DeepUi.icon(out, "door", 22.0, DeepUi.BAD)
	door.mouse_filter = Control.MOUSE_FILTER_IGNORE
	door.position = Vector2((OUT_W - 22.0) * 0.5, (SEAT - 22.0) * 0.5)
	var hosting: bool = home.is_host
	var ask_first: bool = hosting and in_party(home)
	out.tooltip_text = ("Close the party: everyone goes back to their own workshop." + (" Press twice." if ask_first else "")) if hosting else "Leave the party, back to a workshop of your own."
	out.pressed.connect(func() -> void:
		if ask_first and not bool(out.get_meta("armed", false)):
			out.set_meta("armed", true)
			DeepAudio.play("ui_deny", {"volume": 0.6})
			home.cheer_at(out, "Close it for everyone?", DeepUi.BAD)
			out.get_tree().create_timer(3.0).timeout.connect(func() -> void:
				if is_instance_valid(out):
					out.set_meta("armed", false))
			return
		home.leave_party_requested.emit())
	return out

static func _seat(home: Control, id: String, index: int, extra: int) -> Button:
	## One face: a 48 px ink slab leaning 7 px, their delver lit by the Birthstone they wear, where
	## they stand marked on its corner; yours a bar of your Birthstone's color under it.
	var seat := SeatButton.new()
	seat.name = "Seat%d" % index
	seat.custom_minimum_size = Vector2(SEAT, SEAT)
	seat.focus_mode = Control.FOCUS_ALL
	seat.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	seat.mine = id == home.local_id
	seat.lit = home._showcase_of == id and not id.is_empty()
	var alone: bool = not in_party(home)
	var member: Dictionary = home.lobby.get("members", {}).get(id, {})
	var character: String = str(member.get("character", home.profile.get("current_character", DeepContent.starter_character())))
	if seat.mine:
		character = str(home.profile.get("current_character", character))
	var stone: Dictionary = _stone_of(home, id) if not member.is_empty() else Roster.worn_stone(home.profile, character)
	seat.bar_tone = Roster.stone_tone(stone) if not stone.is_empty() else DeepUi.ACCENT
	var face := Roster.Portrait.new(character, Vector2(38, 38), false, false, false, stone)
	face.position = Vector2(5, 4)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seat.add_child(face)
	var who: String = "You" if seat.mine else home.member_name(id)
	var as_who: String = Roster.named(character, stone)
	if alone and seat.mine:
		seat.tooltip_text = "You, as %s.\nYour profile." % as_who
	else:
		var mark: Array = standing(home, id)
		seat.tooltip_text = "%s as %s: %s.\n%s" % [who, as_who, str(mark[2]), "Your profile." if seat.mine else ("Their showcase." + ("\nRight-click to send them back to their own workshop." if home.is_host else ""))]
		var dot := DeepUi.icon(seat, str(mark[0]), 15, mark[1])
		dot.position = Vector2(30, 29)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if extra > 0:
		var more := DeepUi.label(seat, "+%d" % extra, 12, DeepUi.PAPER)
		more.position = Vector2(2, 28)
	seat.pressed.connect(func() -> void:
		if seat.mine:
			DeepAudio.play("ui_tab")
			home._showcase_of = ""
			home._party_open = false
			home.open("profile")
			return
		DeepAudio.play("ui_open" if home._showcase_of != id else "ui_back", {"volume": 0.7})
		home._showcase_of = "" if home._showcase_of == id else id
		home._party_open = not home._showcase_of.is_empty()
		home._render())
	if home.is_host and not seat.mine:
		var send_back := func() -> void:
			home._showcase_of = ""
			home._party_open = false
			home.kick_requested.emit(id)
		seat.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				send_back.call()
				seat.accept_event())
	return seat

class SeatButton extends Button:
	## A seat's slab, drawn: ink (slate for yours), leaning 7 px; green with an ink plus under the
	## pointer when open; a paper outline while the party is open.
	var mine: bool = false
	var open_seat: bool = false
	var lit: bool = false
	var bar_tone: Color = Color(0, 0, 0, 0)

	func _init() -> void:
		flat = true
		for look in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(look, StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", DeepUi.focus_ring(0, 3.0))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var hot: bool = is_hovered() or has_focus()
		var fill: Color = DeepUi.SLATE_HI if mine else DeepUi.INK
		if open_seat and hot:
			fill = Color("3fb56b")
		elif hot:
			fill = DeepUi.LINE
		var w: float = size.x
		var h: float = size.y
		var shape := PackedVector2Array([Vector2(7, 0), Vector2(w, 0), Vector2(w - 7.0, h), Vector2(0, h)])
		if lit:
			draw_colored_polygon(PackedVector2Array([Vector2(7, -2), Vector2(w + 2.0, -2), Vector2(w - 5.0, h + 2.0), Vector2(-2, h + 2.0)]), DeepUi.PAPER)
		draw_colored_polygon(shape, fill)
		if mine and bar_tone.a > 0.0:
			draw_colored_polygon(PackedVector2Array([Vector2(0.6, h - 4.0), Vector2(w - 6.4, h - 4.0), Vector2(w - 7.0, h), Vector2(0, h)]), bar_tone)
		if open_seat:
			var tint: Color = DeepUi.INK if hot else DeepUi.MUTED
			var c: Vector2 = size * 0.5
			draw_line(c + Vector2(0, -8), c + Vector2(0, 8), tint, 3.0, true)
			draw_line(c + Vector2(-8, 0), c + Vector2(8, 0), tint, 3.0, true)

class PlusMark extends Control:
	## An open seat's plus, for the phone rail's party key.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var arm: float = minf(size.x, size.y) * 0.42
		var thick: float = maxf(2.0, arm * 0.38)
		draw_line(c + Vector2(0, -arm), c + Vector2(0, arm), DeepUi.MUTED, thick, true)
		draw_line(c + Vector2(-arm, 0), c + Vector2(arm, 0), DeepUi.MUTED, thick, true)

static func _on_opener(home: Control, at: Vector2) -> bool:
	## Whether a point is on the party's own way in: the bar's dock, or the phone rail's Party.
	for key in ["PartyDock", "Party"]:
		var opener: Node = home.find_child(key, true, false)
		if opener is Control and (opener as Control).is_visible_in_tree() and (opener as Control).get_global_rect().has_point(at):
			return true
	return false

static func _stone_of(home: Control, id: String) -> Dictionary:
	## The Birthstone a member goes down in: their own word for it, and for this player what
	## the workshop has on the delver now (the lobby hears of a change a moment later).
	var member: Dictionary = home.lobby.get("members", {}).get(id, {})
	if id == home.local_id and str(member.get("character", "")) == str(home.profile.get("current_character", "")):
		return Roster.worn_stone(home.profile, str(member.get("character", "")))
	return Roster.member_stone(member)

static func _ready_count(home: Control) -> int:
	return home.lobby.get("order", []).filter(func(id: Variant) -> bool:
		return str(id) == str(home.lobby.get("host", "p0")) or bool(home.lobby.members.get(id, {}).get("ready", false))).size()

static func popover(home: Control, overlay: Control) -> void:
	## A friend's showcase, opened from their face (the party panel itself is gone, review U1):
	## over the page, closed by a click anywhere else. Or, opened from an open seat while Steam is
	## not running, this network's keys (`_lan_panel`).
	var lan: bool = bool(home.get_meta("lan_open", false)) and lan_fallback()
	if home._showcase_of.is_empty() and not lan:
		home._party_open = false
		home.set_meta("lan_open", false)
		return
	var catcher := Control.new()
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			## The click that closes it goes on to what it was on, unless it was on the faces.
			var through: bool = not _on_opener(home, event.global_position)
			home._party_open = false
			home._showcase_of = ""
			home.set_meta("lan_open", false)
			home._render()
			if through and home.is_inside_tree():
				var again: InputEventMouseButton = event.duplicate()
				again.position = event.global_position
				home.get_viewport().push_input.call_deferred(again, true))
	overlay.add_child(catcher)
	var column := HBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.alignment = BoxContainer.ALIGNMENT_END
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	column.position = Vector2(-24, 84)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if DeepUi.phone:
		column.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		column.offset_right = -DeepUi.safe_right
		column.offset_top = DeepUi.pt(8)
		column.offset_bottom = 0.0
	overlay.add_child(column)
	if lan and home._showcase_of.is_empty():
		_lan_panel(home, column)
	else:
		_showcase_panel(home, column)

static func _lan_panel(home: Control, column: HBoxContainer) -> void:
	## Play on this network (the owner's P-AP B, December 10, 2026): the desk's way to a party when
	## Steam is not running. Host here (friends on the network join the address it shows), or join
	## a friend's at their address. The phone's Wi-Fi block's twin (`_play_together`).
	var card := HomeParts.pan(column, DeepUi.ACCENT, 16, DeepUi.INK)
	card.name = "LanPanel"
	card.custom_minimum_size.x = 380.0
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box := DeepUi.vbox(card, 10)
	HomeParts.block_head(box, "wifi", "Play on this network", DeepUi.ACCENT, 14)
	DeepUi.wrap(box, "Steam is not running. Friends on the same network can still join you here.", 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 348)
	var party: bool = in_party(home)
	var hosting: bool = home.is_host and home.status == "hosting" and home.invite_code.is_empty()
	var lan_ip: String = DeepSession.lan_address() if hosting else ""
	if not lan_ip.is_empty():
		var at := DeepUi.hbox(box, 8)
		DeepUi.stat(at, "crown", "Friends join %s" % lan_ip, DeepUi.PAPER, 13).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var copy_ip := DeepUi.icon_button(at, "copy", "Copy", Callable(), 13, DeepUi.MUTED)
		copy_ip.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(lan_ip)
			home.cheer_at(copy_ip, "Copied", DeepUi.GOOD))
	var host := DeepUi.icon_button(box, "crown", "Host a party here", func() -> void: home.host_requested.emit(DeepSession.DEFAULT_PORT), 14, DeepUi.ACCENT)
	host.name = "HostHere"
	host.disabled = party or hosting
	if hosting:
		host.tooltip_text = "You are hosting on this network."
	var lan := DeepUi.hbox(box, 8)
	home._address = LineEdit.new()
	home._address.name = "Address"
	home._address.text = str(home.settings.get("last_address", "127.0.0.1"))
	home._address.placeholder_text = "A friend's address"
	home._address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.set_text_size(home._address, 14)
	home._address.text_submitted.connect(func(text: String) -> void:
		if not in_party(home):
			home.join_requested.emit(text, DeepSession.DEFAULT_PORT))
	lan.add_child(home._address)
	var join := DeepUi.primary(lan, "play", "Join", func() -> void: home.join_requested.emit(home._address.text, DeepSession.DEFAULT_PORT), 14)
	join.name = "JoinHere"
	join.disabled = party
	DeepUi.pop_in(card, 0.0, 0.96, 0.2)

static func _member_row(home: Control, box: VBoxContainer, id: String) -> void:
	var member: Dictionary = home.lobby.members.get(id, {})
	var row := DeepUi.hbox(box, 10)
	var character: String = str(member.get("character", DeepContent.starter_character()))
	## The Birthstone they go down in lights their plate and, when it is not their first, is
	## named after them ("Ardor · Rampart"): two Ardors in a party read as two delvers.
	var stone: Dictionary = _stone_of(home, id)
	row.add_child(Roster.Portrait.new(character, Vector2(DeepUi.pt(28), DeepUi.pt(28)) if DeepUi.phone else Vector2(40, 40), false, false, false, stone))
	var words := DeepUi.vbox(row, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## Named as the party sees them ("Player 2" when two share a name), your own marked YOU
	## before it, as on the seat tabs in a run.
	var line := DeepUi.hbox(words, 6)
	if id == home.local_id:
		DeepUi.you_badge(line)
	var named := DeepUi.label(line, home.member_name(id), 15, DeepUi.PAPER)
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.custom_minimum_size.x = 110
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wears: bool = not Roster.is_first(character, stone)
	var going := DeepUi.label(words, Roster.named(character, stone), 12, Roster.stone_tone(stone) if wears else DeepUi.MUTED)
	going.name = "GoingAs"
	if wears:
		going.mouse_filter = Control.MOUSE_FILTER_PASS
		going.tooltip_text = "%s, wearing %s\n%s" % [DeepContent.character_title(character), str(stone.get("name", "")), str(stone.get("text", ""))]
	var mark: Array = standing(home, id)
	DeepUi.pill(row, str(mark[0]), str(mark[2]), mark[1], 11)
	var shown: Array = DeepProfile.showcase(home.profile) if id == home.local_id else member.get("showcase", [])
	var look := DeepUi.icon_button(row, "star", "", func() -> void:
		home._showcase_of = "" if home._showcase_of == id else id
		home._party_open = true
		home._render(), 13, DeepUi.ACCENT if home._showcase_of == id else DeepUi.MUTED)
	look.tooltip_text = "Their showcase"
	look.disabled = shown.is_empty()
	if home.is_host and id != home.local_id:
		var kick := DeepUi.icon_button(row, "cross_out", "", func() -> void: home.kick_requested.emit(id), 12, DeepUi.BAD)
		kick.tooltip_text = "Send %s back to their own workshop" % home.member_name(id)

static func _showcase_panel(home: Control, column: HBoxContainer) -> void:
	## Another member's best stones, as they showed them to the party.
	var id: String = home._showcase_of
	var member: Dictionary = home.lobby.members.get(id, {})
	var stones: Array = DeepProfile.showcase(home.profile) if id == home.local_id else member.get("showcase", [])
	## A plate of ink under a bar of the accent, as the party's own panel beside it.
	var card := HomeParts.pan(column, DeepUi.ACCENT, 16, DeepUi.INK)
	card.custom_minimum_size.x = DeepUi.pt(240) if DeepUi.phone else 360.0
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box := DeepUi.vbox(card, 10)
	HomeParts.block_head(box, "star", "%s's showcase" % home.member_name(id), DeepUi.ACCENT, 14)
	if stones.is_empty():
		DeepUi.label(box, "Nothing kept yet.", 13, DeepUi.DIM)
	for stone in stones:
		if not stone is Dictionary:
			continue
		var row := DeepUi.hbox(box, 10)
		StoneCard.mini(row, stone, 44)
		var words := DeepUi.vbox(row, 0)
		DeepUi.label(words, DeepUi.skill_name(stone), 14, DeepUi.PAPER)
		var grade: Dictionary = DeepStone.grade(stone)
		DeepUi.label(words, "%s · %d ct · %s · %s" % [str(DeepStone.TIER_NAMES.get(str(grade.tier), grade.tier)), int(stone.get("carat", 1)), DeepContent.cut_name(int(stone.get("cut", 0))), DeepContent.clarity_name(int(stone.get("clarity", 0)))], 12, DeepUi.tier_color(str(grade.tier)))
	DeepUi.pop_in(card, 0.0, 0.96, 0.2)

static func _play_together(home: Control, box: VBoxContainer) -> void:
	## Co-op over the network: host or join on a LAN or over Steam, invite, and leave.
	var in_party: bool = home.lobby.get("order", []).size() > 1
	var first: String = ("Close the party first." if home.is_host else "Leave the party first.") if in_party else ""
	if not home.invite_code.is_empty():
		var code := DeepUi.hbox(box, 8)
		DeepUi.stat(code, "party", "Lobby %s" % home.invite_code, DeepUi.PAPER, 12).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeepUi.icon_button(code, "person", "Invite friends", func() -> void: home.invite_requested.emit(), 13, DeepUi.GOOD)
		var copy := DeepUi.icon_button(code, "copy", "Copy ID", Callable(), 13, DeepUi.MUTED)
		copy.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(home.invite_code)
			home.cheer_at(copy, "Copied", DeepUi.GOOD))
	var lan_ip: String = DeepSession.lan_address() if home.is_host and home.status == "hosting" and home.invite_code.is_empty() else ""
	if not lan_ip.is_empty():
		var at := DeepUi.hbox(box, 8)
		DeepUi.stat(at, "crown", "Friends on your network join %s" % lan_ip, DeepUi.PAPER, 12).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var copy_ip := DeepUi.icon_button(at, "copy", "Copy", Callable(), 13, DeepUi.MUTED)
		copy_ip.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(lan_ip)
			home.cheer_at(copy_ip, "Copied", DeepUi.GOOD))
	if (home.status in ["local", "offline", "lost"] or not in_party) and DeepUi.phone:
		## No Steam on a phone: the party is found on the same Wi-Fi.
		DeepUi.section(box, "wifi", "Play on this Wi-Fi", DeepUi.ACCENT, 11)
		var host := DeepUi.icon_button(box, "crown", "Host a party here", func() -> void: home.host_requested.emit(DeepSession.DEFAULT_PORT), 13, DeepUi.ACCENT)
		DeepUi.quiet_look(host)
		host.custom_minimum_size.y = DeepUi.pt(40)
		var lan := DeepUi.hbox(box, int(DeepUi.pt(6)))
		home._address = LineEdit.new()
		home._address.text = str(home.settings.get("last_address", "127.0.0.1"))
		home._address.custom_minimum_size.y = DeepUi.pt(36)
		home._address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		home._address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
		DeepUi.set_text_size(home._address, 13)
		lan.add_child(home._address)
		var join := DeepUi.primary(lan, "play", "Join", func() -> void: home.join_requested.emit(home._address.text, DeepSession.DEFAULT_PORT), 13)
		join.custom_minimum_size.y = DeepUi.pt(36)
		for button in [host, join]:
			button.disabled = in_party
		if home.is_host and home.status == "hosting":
			host.disabled = true
		DeepUi.wrap(box, "Friends on the same Wi-Fi see your party and join it. Steam lobbies are on the desktop game only.", 11, DeepUi.DIM)
	elif home.status in ["local", "offline", "lost"] or not in_party:
		var steam := DeepUi.hbox(box, 8)
		var host_steam := DeepUi.icon_button(steam, "party", "Host on Steam", func() -> void: home.steam_host_requested.emit(), 13, DeepUi.ACCENT)
		home._lobby_field = LineEdit.new()
		home._lobby_field.placeholder_text = "Steam lobby ID"
		home._lobby_field.custom_minimum_size = Vector2(140, 0)
		home._lobby_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		home._lobby_field.text_submitted.connect(func(text: String) -> void:
			if not in_party:
				home.steam_join_requested.emit(text))
		steam.add_child(home._lobby_field)
		var join_steam := DeepUi.icon_button(steam, "play", "Join", func() -> void: home.steam_join_requested.emit(home._lobby_field.text), 13, DeepUi.INFO)
		var lan := DeepUi.hbox(box, 8)
		var host_lan := DeepUi.icon_button(lan, "crown", "Host on LAN", func() -> void: home.host_requested.emit(DeepSession.DEFAULT_PORT), 13, DeepUi.ACCENT)
		home._address = LineEdit.new()
		home._address.text = str(home.settings.get("last_address", "127.0.0.1"))
		home._address.custom_minimum_size = Vector2(140, 0)
		home._address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		home._address.text_submitted.connect(func(text: String) -> void:
			if not in_party:
				home.join_requested.emit(text, DeepSession.DEFAULT_PORT))
		lan.add_child(home._address)
		var join_lan := DeepUi.icon_button(lan, "play", "Join", func() -> void: home.join_requested.emit(home._address.text, DeepSession.DEFAULT_PORT), 13, DeepUi.INFO)
		for button in [host_lan, join_lan, host_steam, join_steam]:
			button.disabled = in_party
			if in_party:
				button.tooltip_text = first
		## Hosting alone already: hosting the same way again would only reopen the same lobby.
		## Join stays, to go to a friend's party instead.
		if home.is_host and home.status == "hosting" and home.invite_code.is_empty():
			host_lan.disabled = true
			host_lan.tooltip_text = "You are already hosting on your network."
		if home.is_host and (home.status == "opening" or not home.invite_code.is_empty()):
			host_steam.disabled = true
			host_steam.tooltip_text = "You are already hosting a Steam lobby."
		DeepUi.wrap(box, "Friends join a Steam lobby from the overlay's invite list, from Join Game in the friends list, or by pasting its ID above.", 12, DeepUi.DIM, HORIZONTAL_ALIGNMENT_LEFT, 430)
	if home.status not in ["local", "offline"]:
		var hosting: bool = home.is_host
		## A door in warning red, like the menu's, so it does not read as closing this popup.
		var out := DeepUi.icon_button(box, "door", "Close the party" if hosting else "Leave the party", Callable(), 13, DeepUi.BAD)
		out.size_flags_horizontal = Control.SIZE_SHRINK_END
		out.tooltip_text = "Everyone goes back to their own workshop." if hosting else "Back to a workshop of your own."
		## A host with friends in the party clicks twice: the first click only asks.
		var ask_first: bool = hosting and in_party
		if ask_first:
			out.tooltip_text = "Everyone goes back to their own workshop. Click twice to close."
		out.pressed.connect(func() -> void:
			if ask_first and not bool(out.get_meta("armed", false)):
				out.set_meta("armed", true)
				out.text = "Close it for everyone?"
				out.get_tree().create_timer(3.0).timeout.connect(func() -> void:
					if is_instance_valid(out):
						out.set_meta("armed", false)
						out.text = "Close the party")
				return
			home.leave_party_requested.emit())
