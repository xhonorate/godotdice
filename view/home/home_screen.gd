extends Control
## The workshop: five tabs in one frame, and a screen of its own for coming home.
##
## Descend (the mines under the workshop, who goes down and the way down, or the day's seam),
## Delvers (each delver's dossier and their sockets), Vault (the collection, and anything
## waiting on the tray), Market (Geodes, cut stones, the bench and the commissions) and
## Bestiary (every creature, mine by mine down one list, and the one picked live). The
## profile chip opens the profile page (records, runs and the showcase); the party sits in the
## top bar. Back from a run with stones on the tray, the tabs give way to the coming-home
## screen until every stone has been read and kept, sold or turned in.
##
## Every page is built by its own script (descend_page, delvers_page, vault_page, market_page,
## bestiary_page, profile_page, homecoming), which reads and writes the state kept here. Pages are rebuilt
## whenever the profile or the lobby changes; stones and dice are photographs, so that is
## cheap, and only the one stone a page is about is live 3D. A page only animates in when it
## is opened, never on a rebuild.
##
## Every page fits the screen whole: nothing scrolls but the vault and the bestiary's list.
## A tab opens at its start page; its sort, filters and view are kept.

const HomeParts = preload("res://view/home/home_parts.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const Backdrop = preload("res://view/run/backdrop.gd")
const SocketRing = preload("res://view/battle/socket_ring.gd")
const Roster = preload("res://view/home/roster.gd")
const PartyDock = preload("res://view/home/party_dock.gd")
const DescendPage = preload("res://view/home/descend_page.gd")
const DelversPage = preload("res://view/home/delvers_page.gd")
const VaultPage = preload("res://view/home/vault_page.gd")
const MarketPage = preload("res://view/home/market_page.gd")
const ProfilePage = preload("res://view/home/profile_page.gd")
const BestiaryPage = preload("res://view/home/bestiary_page.gd")
const Homecoming = preload("res://view/home/homecoming.gd")
const Inspector = preload("res://view/inspect/inspector.gd")
const Swipe = preload("res://view/ui/swipe.gd")
const ShellRail = preload("res://view/home/shell_rail.gd")
const CaveBackdrop = preload("res://view/home/cave_backdrop.gd")

signal depart_requested(seed: int)
signal member_changed(fields: Dictionary)
signal mine_chosen(mine: String)
signal host_requested(port: int)
signal join_requested(address: String, port: int)
signal steam_host_requested
signal steam_join_requested(lobby_id: String)
signal invite_requested
signal kick_requested(player_id: String)
signal leave_party_requested
signal profile_changed
## Something small changed (a stone looked at, the Market seen): save it, but do not rebuild.
signal profile_touched
signal menu_requested
## The phone's You page asks for the settings themselves (the desk opens the menu first).
signal settings_requested
signal player_name_requested
signal daily_chosen(date: String)
signal hazard_chosen(tier: int)
## A bout in the Sparring Pit with a creature from the Bestiary (X2, DeepSparring).
signal spar_requested(creature_key: String)

## The tabs, in order: key, word, mark. The number keys open them.
const TABS: Array = [["descend", "Descend", "descend"], ["delvers", "Delvers", "person"], ["vault", "Vault", "gem"], ["market", "Market", "geode"],
	["bestiary", "Bestiary", "book"]]
## The rhythm of a page's color panel on the desk, in the panel's own coordinates (SHELL.md): the
## content row and the ink card between the title strip and the actions.
const PANEL_BODY := Rect2(26, 332, 644, 300)
const PANEL_CARD := Rect2(26, 650, 644, 106)
## The desk's panel: from the rail's edge, this wide unless a page asks otherwise; its content box.
const PANEL_X0: float = 120.0
const PANEL_WIDTH: float = 692.0
const PANEL_NAME_AT := Vector2(26, 100)
const PANEL_STRIP_AT := Vector2(48, 262)
const PANEL_ACTS_AT := Vector2(26, 776)
const color_ORDER: Array = ["RED", "BLUE", "GREEN", "VIOLET", "GOLD", "WHITE", "OPAL"]
## The word on a socket the delver has not opened, so the loadout does not fill it.
## Broken into lines by hand: an engine tooltip never wraps, and one line ran across the screen.
const MINE_SOCKET: String = "Locked. Buy it with gold to fill it from the vault before every run.\nUntil then it is filled in the mine: below the Quarry with a temporary stone,\nand anywhere with a stone found on the way down."
## What the lock on a delver's dice says: they are never swapped.
const OWN_DICE: String = "Every delver goes down with their own set of dice. Dice can be worked in the mine to change their size, material, or face values for the duration of the run."
## Pip tones: something new to look at, something to act on, something ready to collect.
## One language for every mark (the owner's workshop review U2, December 2, 2026): a number on
## gold is something waiting for you to do, a small paper dot something new to look at.
const PIP_NEW := Color("e8edf9")
const PIP_ACT := Color("ffd76a")
const PIP_READY := Color("ffd76a")
## What the session's state means to a player, and the tone it is said in.
const STATUS_WORDS: Dictionary = {"local": ["Playing alone: host or join to play together", DeepUi.MUTED],
	"offline": ["Playing alone: host or join to play together", DeepUi.MUTED], "opening": ["Opening a Steam lobby…", DeepUi.ACCENT],
	"hosting": ["Hosting: friends can join", DeepUi.GOOD], "connecting": ["Connecting to the host…", DeepUi.ACCENT],
	"joined": ["In the party", DeepUi.GOOD], "lost": ["Disconnected", DeepUi.BAD]}

var profile: Dictionary = {}
var lobby: Dictionary = {}
var status: String = "local"
var is_host: bool = true
var local_id: String = "p0"
var can_start: bool = true
var settings: Dictionary = {}
## The Steam lobby's ID while hosting over Steam.
var invite_code: String = ""
var tab: String = "descend"
## The shell: on the desk `_bar` holds the menu (column or rail), the gold and the seats; on the
## phone it is an empty stand-in and the rail is `_rail_box`.
var _bar: Control
var _body: Control
var _overlay: Control
## The K1 cave under the field, and (desk) the ink and paper edges of the menu and the work area.
var _cave: Control = null
var _frame: ShellRail.Frame = null
## The two areas a page asked for this drawing (`areas`), their boxes, and the old one-box holder.
var _split: bool = false
var _panel: Control = null
var _work: Control = null
var _panel_box: Rect2 = Rect2()
var _work_box: Rect2 = Rect2()
var _content_holder: Control = null
## The field's color now, and the last one each place was drawn in (a change re-inks the cave
## behind the page: CaveBackdrop.carve); the same for its special look (the Vault's stones).
var _tone_now: Color = Color(0, 0, 0, 0)
var _tone_drawn: Dictionary = {}
var _look_now: String = ""
var _look_drawn: Dictionary = {}
## Whether the menu stood as Home's wide column at the last drawing (the narrowing plays on a change).
var _menu_wide: Variant = null
## The page scripts' own status lines (`place_status`), found once per script.
var _status_of: Dictionary = {}
var _fresh: bool = true
var _shown_tab: String = ""
var _headless: bool = false
var _gold_seen: int = -1
var _cheer: Dictionary = {}
## The pages pass state through here. Delvers: who is looked at, which view, which socket.
var _roster_pick: String = ""
var _roster_view: String = "dossier"
var _bench_socket: int = -1
## A stone the Vault's "Socket it" sent to the sockets: first in the picker, marked.
var _socket_ready: String = ""
## The tab the sockets page was opened from when it was not Delvers (a socket clicked on
## Descend, "Socket it" in the Vault or the Market): its Back key and Escape go back there, not
## to a Delvers dossier the player never saw (November 20, 2026).
var _sockets_from: String = ""
## Delvers: which of a delver's three Birthstones the dossier is reading, and whose they are
## (`birth_read`); the one whose unlock waits on its second press; and whether the swap at the
## rail's Birthstone tile is open.
var _birth_pick: String = ""
var _birth_of: String = ""
var _birth_sure: String = ""
var _birth_swap: bool = false
## Delvers: which of the two tabs over the dossier's Birthstone is open, "birthstone" or "memory"
## (what the delver has told the player: DeepLore). Kept while the delvers are stepped through.
var _birth_tab: String = "birthstone"
## When the unlock's question was put, and how long after it a press on its answer is taken
## for the tail of the press that asked (milliseconds).
var _birth_asked_msec: int = -100000
const BIRTH_ASK_WAIT: int = 350
## The delver whose next socket is asking its second press before it is bought for gold, and
## when it asked: the variants' Unlock / Not yet, for the price of a socket (December 5, 2026).
var _socket_sure: String = ""
var _socket_asked_msec: int = -100000
## Vault: the stone under the lamp and whether the collection or the tray is shown.
var _vault_pick: String = ""
var _vault_view: String = "collection"
var _vault_stage: Control = null
## The stone browser's settings, one set per place it is used (vault, sockets, bench).
var browse: Dictionary = {}
## The tray stone being looked at, at home or in the vault's Unappraised view.
var _appraise_pick: String = ""
## Market: the page shown (main, wheel, oven, flux), and what is on each bench.
var _market_view: String = "main"
var _rework_pick: String = ""
## The Wheel's or the Oven's last result, kept on its page until another stone is picked or
## the page is left: {kind, skill, before (the stone as it went in), now, broke}.
var _rework_done: Dictionary = {}
## Where the reworked stone's tile stood in the picker, so its new grade does not move it
## until the page is left: {kind, skill, at, sort}.
var _rework_hold: Dictionary = {}
## The case stone whose Buy is asking again: it would replace a finer, heavier or worn stone of
## its skill (December 5, 2026).
var _case_sure: String = ""
## Bestiary: how far down its list is scrolled (-1: to the creature picked), the creature
## picked, and which of its pages.
var _bestiary_scroll: float = -1.0
var _bestiary_pick: String = ""
var _bestiary_leaf: int = 0
## The party popover, and whose showcase is open in it.
var _party_open: bool = false
var _showcase_of: String = ""
var _address: LineEdit
var _lobby_field: LineEdit
var _seed: LineEdit
## The seed as last typed, for when its field is not on show (`typed_seed`, November 20, 2026).
var _seed_typed: String = ""
## The page each long list is turned to, by list.
var _pages: Dictionary = {}
## Every drop target on the loadout, so a drag can light the ones that would take it.
var _targets: Array = []
## Parts of the page that can be drawn again on their own, by key: {holder, draw}. A click
## that changes one stone, one commission or the stone under the lamp redraws that part and
## the purse, not the whole workshop. See `region`, `redraw` and `changed`.
var _regions: Dictionary = {}
## The parts a profile change touches, while the change is being told (see `changed`).
var _partial: Array = []
## Changes that came while the workshop was hidden under a run, drawn once when it is shown.
var _stale: bool = false
## Live 3D views a page keeps from one drawing of it to the next, by key (the Market's
## Geodes): each is a world of its own, and made again on every visit the Market's cost a
## tenth of a second, the first on a cold start a second and more. Put aside before the page
## is cleared and handed back when it is drawn again (`kept`); let go when the workshop is
## hidden under a run. See `kept`, `let_go_kept`.
var _kept: Dictionary = {}

func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	## The Poster shell (November 27, 2026): ink under everything, the K1 cave under a page's
	## color field, the menu's ink and paper edges over it (desk), the page, then the menu itself,
	## the gold and the seats, and the popovers over all of it.
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.color = DeepUi.INK
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ground)
	_cave = CaveBackdrop.new()
	_cave.name = "Cave"
	_cave.visible = false
	add_child(_cave)
	if DeepUi.phone:
		_ready_phone()
		return
	_frame = ShellRail.Frame.new()
	_frame.name = "Frame"
	add_child(_frame)
	_body = Control.new()
	_body.name = "Body"
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	_bar = Control.new()
	_bar.name = "Shell"
	_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_watch_swipes()
	## Popovers (the party, a showcase, a Geode's odds) sit over everything on this layer.
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.z_index = 30
	add_child(_overlay)
	## A window of another shape lays the shell out again (the gold and seats keep to the right).
	resized.connect(wide_changed)
	add_to_group(DeepUi.WIDE_GROUP)

func wide_changed() -> void:
	## The window's shape changed (or the sides left past 21:9, `DeepUi.wide_side`, which carry
	## the Descend page's field): the page is laid out again.
	if not _headless and is_visible_in_tree() and not _relayout_queued:
		_relayout_queued = true
		_relayout.call_deferred()

var _relayout_queued: bool = false

func _relayout() -> void:
	_relayout_queued = false
	if is_visible_in_tree():
		_render()

func _ready_phone() -> void:
	## The phone's workshop (docs/PHONE_UI.md, board sys-nav): the places down a rail at the
	## left edge, where a sideways phone has width to spare, and the page beside it.
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	var rail := PanelContainer.new()
	rail.name = "Rail"
	## The Facet look: an ink rail, opaque, with a hard bar of the open place's color down its
	## page side (`_draw_rail`).
	## The Poster look: ink, with the desk rail's paper edge down its page side.
	var style := StyleBoxFlat.new()
	style.bg_color = DeepUi.INK
	style.border_color = DeepUi.PAPER
	style.border_width_right = int(DeepUi.pt(2.5))
	style.content_margin_left = rail_inset() + DeepUi.pt(4)
	style.content_margin_right = DeepUi.pt(4)
	style.content_margin_top = DeepUi.pt(5)
	style.content_margin_bottom = DeepUi.safe_bottom + DeepUi.pt(4)
	_head_style = style
	rail.add_theme_stylebox_override("panel", style)
	rail.custom_minimum_size.x = rail_inset() + DeepUi.pt(72)
	rail.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(rail)
	_rail_box = DeepUi.vbox(rail, int(DeepUi.pt(2)))
	## `_bar` is the desk's shell; on the phone an empty stand-in (the rail is `_rail_box`).
	_bar = Control.new()
	_bar.visible = false
	add_child(_bar)
	_body = Control.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_body)
	_watch_swipes()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.z_index = 30
	add_child(_overlay)

static func rail_inset() -> float:
	## The rail's clear at the left edge (review E3, December 3, 2026): the edge's 18 points, as
	## the strip and the dock keep; the island's full inset only when the island is on the left,
	## where the rail's places run down past it (`DeepUi.inset_at`).
	return DeepUi.inset_at(0.0, INF, true)

func _watch_swipes() -> void:
	## On the phone, a sideways flick over a page turns its tabs (view/ui/swipe.gd): Expedition
	## and Daily dig, the Vault's two views, the Market's and You's tabs, a creature's pages.
	## Each page marks its row (`swipe_tabs`); the coming-home screen has none. The desk has none.
	if not DeepUi.phone:
		return
	Swipe.attach(_body, func(way: int) -> void:
		if is_visible_in_tree() and not _party_open:
			Swipe.turn_tabs(_body, way), self)

## The phone's rail of places (`_ready_phone`), drawn by `_draw_rail`.
var _rail_box: VBoxContainer = null
## The bar's plate (the desk's top bar, the phone's rail): its hard edge takes the open page's color.
var _head_style: StyleBoxFlat = null

func _draw_rail() -> void:
	## Gold at the top; the five places, each a mark over its word, the open one lit; the party
	## and you at the foot. Coming home, the places wait: the rail says where the run came back from.
	DeepUi.clear(_rail_box)
	var gold: int = int(profile.get("gold", 0))
	var purse := DeepUi.stat(_rail_box, "coin", DeepUi.number(gold), DeepUi.ACCENT_HI, 13,
		"Gold: from selling stones, commissions, the daily dig, and first conquests. It pays for the loupe, the way down to a deeper mine, insurance, sockets, and the market.")
	purse.name = "Purse"
	purse.alignment = BoxContainer.ALIGNMENT_CENTER
	purse.custom_minimum_size.y = DeepUi.pt(28)
	## The purse's number in the display face, as the desk's strip sets it.
	var purse_value: Node = purse.get_node_or_null("Value")
	if purse_value is Label:
		(purse_value as Label).add_theme_font_override("font", DeepUi.display_font())
		DeepUi.set_text_size(purse_value as Label, 15)
	_gold_purse(purse)
	if homecoming():
		var history: Array = profile.get("history", [])
		var last: Dictionary = history.back() if not history.is_empty() else {}
		DeepUi.gap(_rail_box, DeepUi.pt(8))
		var mark := DeepUi.icon(_rail_box, "lift", DeepUi.pt(22), DeepUi.GOOD)
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		DeepUi.wrap(_rail_box, ("Salvaged from %s" if str(last.get("outcome", "")) == "fallen" else "Back from %s") % DeepContent.mine_name(str(last.get("mine", DeepContent.starter_mine()))), 11, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		DeepUi.spacer(_rail_box, false)
		## The vault's count, where kept stones fly on the haul's table.
		var holder := DeepUi.vbox(_rail_box, 0)
		holder.alignment = BoxContainer.ALIGNMENT_CENTER
		Homecoming.vault_mark(self, holder, 12).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		return
	for index in range(TABS.size()):
		var entry: Array = TABS[index]
		var key: String = str(entry[0])
		var place := _rail_button(str(entry[2]), str(entry[1]), key == tab, func() -> void: open(key), 42.0 * DeepUi.PT, HomeParts.page_tone(key))
		place.name = "Tab_" + key
		var pip: Array = tab_pip(key)
		if not pip.is_empty():
			HomeParts.pin(place, int(pip[0]), pip[1], true)
		if key == "vault" and not _cheer.is_empty():
			call_deferred("_cheer_tab", key, str(_cheer.text), _cheer.color, str(_cheer.get("glyph", "chest")))
			_cheer = {}
	DeepUi.spacer(_rail_box, false)
	## The party on the phone's rail (review U1, Steam only): alone, an open seat's plus that
	## invites (opening the lobby as it does, the owner's request of December 2, 2026: no Invite
	## key); in a party, the way out. A build without Steam has no party and no key for it.
	var in_party: bool = PartyDock.in_party(self)
	var party := _rail_button("" if not in_party else "door", "Party" if not in_party else ("Close" if is_host else "Leave"), false, func() -> void:
		if PartyDock.in_party(self):
			leave_party_requested.emit()
		else:
			invite_requested.emit(), DeepUi.pt(40))
	party.name = "Party"
	if not in_party:
		var plus := PartyDock.PlusMark.new()
		plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		(party.get_meta("room") as Control).add_child(plus)
	party.visible = PartyDock.steam_built()
	if in_party:
		HomeParts.pin(party, lobby.get("order", []).size(), PIP_READY, true)
	var you := _rail_button("", "You", tab == "profile", func() -> void:
		open("profile"), DeepUi.pt(40))
	you.name = "PlayerName"
	var face := HomeParts.Avatar.new(str(profile.get("name", DeepProfile.DEFAULT_NAME)), DeepUi.pt(19))
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(you.get_meta("room") as Control).add_child(face)
	if int(profile.get("records", {}).get("best", {}).get("score", -1)) > int(profile.get("best_seen", -1)) and not profile.get("records", {}).get("best", {}).is_empty():
		HomeParts.pin(you, 0, PIP_NEW, true)

func _rail_button(glyph: String, words: String, on: bool, callback: Callable, tall: float = 42.0 * DeepUi.PT, page: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	## A place on the phone's rail: its mark over its word, 42 points tall (40 at the foot). The
	## open one is a leaning slab of its page's color (`page`; the accent for the party and you)
	## with ink on it; the rest wear their page's color on their mark alone. A tap opens it.
	var paged: bool = page.a > 0.0
	var field: Color = page if paged else DeepUi.ACCENT
	var place := PanelContainer.new()
	place.mouse_filter = Control.MOUSE_FILTER_STOP
	place.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	place.custom_minimum_size = Vector2(DeepUi.pt(64), tall)
	var rest := StyleBoxFlat.new()
	rest.bg_color = field if on else Color(0, 0, 0, 0)
	rest.set_corner_radius_all(0)
	rest.anti_aliasing = true
	if on:
		rest.skew = Vector2(0.07, 0.0)
		rest.shadow_color = Color(DeepUi.LEDGER_SHADOW, 0.8)
		rest.shadow_size = 1
		rest.shadow_offset = Vector2(DeepUi.pt(1.5), DeepUi.pt(1.5))
	rest.content_margin_top = DeepUi.pt(3)
	rest.content_margin_bottom = DeepUi.pt(3)
	place.add_theme_stylebox_override("panel", rest)
	var column := DeepUi.vbox(place, 0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tone: Color = DeepUi.on_field(field) if on else DeepUi.MUTED
	if not glyph.is_empty():
		var mark := DeepUi.icon(column, glyph, DeepUi.pt(19), tone if on or not paged else HomeParts.tone_words(field))
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		## Room for whatever the caller lays over the place (the player's face): its "room" meta.
		var room := Control.new()
		room.custom_minimum_size = Vector2(DeepUi.pt(19), DeepUi.pt(19))
		room.mouse_filter = Control.MOUSE_FILTER_IGNORE
		room.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(room)
		place.set_meta("room", room)
	var said := DeepUi.label(column, words, 11, tone, HORIZONTAL_ALIGNMENT_CENTER)
	said.add_theme_font_override("font", DeepUi.bold_font())
	if paged and not on:
		## The desk rail's key bar: a short bar of the place's color at its left edge.
		place.draw.connect(func() -> void:
			place.draw_rect(Rect2(Vector2(0, place.size.y * 0.24), Vector2(DeepUi.pt(2.5), place.size.y * 0.52)), field))
	place.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			DeepAudio.play("ui_tab")
			callback.call())
	_rail_box.add_child(place)
	return place

func _gold_purse(purse: Control) -> void:
	## Gold coming in counts up on the rail's purse, as it does on the desktop's bar.
	var gold: int = int(profile.get("gold", 0))
	if _gold_seen >= 0 and gold != _gold_seen and not _headless:
		var value: Label = purse.get_node("Value")
		var from: int = _gold_seen
		value.text = DeepUi.number(from)
		DeepAudio.play("ore" if gold > from else "buy", {"delay": 0.15, "volume": 0.7})
		var tween := purse.create_tween()
		tween.tween_interval(0.15)
		tween.tween_method(func(v: float) -> void: value.text = DeepUi.number(int(round(v))), float(from), float(gold), 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		call_deferred("_cheer_purse", "%+d gold" % (gold - from))
	_gold_seen = gold

func _notification(what: int) -> void:
	## While a stone is being dragged, the places it could go are lit and the rest dim.
	if what == NOTIFICATION_DRAG_BEGIN:
		var data: Variant = get_viewport().gui_get_drag_data()
		for target in _targets:
			if not is_instance_valid(target.node):
				continue
			var takes: bool = data is Dictionary and bool(target.accepts.call(data))
			target.node.modulate = Color.WHITE if takes else Color(1, 1, 1, 0.4)
			if target.get("ring") != null and is_instance_valid(target.ring):
				target.ring.set_ready(takes)
	elif what == NOTIFICATION_DRAG_END:
		for target in _targets:
			if is_instance_valid(target.node):
				target.node.modulate = Color.WHITE
			if target.get("ring") != null and is_instance_valid(target.ring):
				target.ring.set_ready(false)
	elif what == NOTIFICATION_VISIBILITY_CHANGED:
		if not visible:
			## Under a run nobody looks at the workshop, and every live stone on it is a viewport
			## drawing every frame: the page is let go, and drawn again when it is shown.
			_hide_compare()
			_hover = {}
			_regions = {}
			_targets = []
			_birth_sure = ""
			_socket_sure = ""
			_birth_swap = false
			let_go_kept()
			DeepUi.clear(_body)
			DeepUi.clear(_overlay)
			_stale = true
		elif _stale:
			## Whoever shows it usually refreshes it straight after; this is for anyone who does not.
			_catch_up.call_deferred()
	elif what == NOTIFICATION_PREDELETE:
		## A view put aside is held by nobody else: it goes with the workshop.
		let_go_kept()

func _catch_up() -> void:
	if _stale and visible:
		_stale = false
		_render()

func refresh(new_profile: Dictionary, new_lobby: Dictionary, new_status: String, host: bool, id: String, startable: bool, new_settings: Dictionary, code: String = "", party_only: bool = false) -> void:
	invite_code = code
	profile = new_profile
	lobby = new_lobby
	status = new_status
	is_host = host
	local_id = id
	can_start = startable
	settings = new_settings
	## Hidden under a run: kept, and drawn once the workshop is shown again.
	if not visible:
		_stale = true
		return
	## A change that said which parts of the page it touches redraws only those, when they
	## are all on the page; anything else (a new day, another tab) redraws the lot.
	if not _partial.is_empty() and redraw(_partial):
		_draw_bar()
		_gate_gold()
		return
	## A change to the party alone (`party_only`) is shown by the bar, the party popover and
	## the Descend page; any other page (a vault scrolled down, a search being typed) is left be.
	if party_only and not shows_party():
		_draw_bar()
		if _party_open:
			DeepUi.clear(_overlay)
			PartyDock.popover(self, _overlay)
		return
	_render()

func shows_party() -> bool:
	## Whether the page open draws anything from the lobby.
	return tab == "descend" and not homecoming()

# --- what a page gets from the shell (docs/POSTER_SHELL.md) ------------------------

func areas(tone: Variant = null, opts: Dictionary = {}) -> Dictionary:
	## The page's two areas: the color panel for the thing on show (its field and K1 cave drawn
	## under it in `tone`) and the working area on ink. {panel, work, panel_box, work_box}; the
	## boxes are in each area's own coordinates. Called again in one drawing, the same two.
	## `opts.look` names a special field (CaveBackdrop.LOOKS: the Vault's white, opal and
	## Transcendent stones).
	var color: Color = tone_color(tone)
	var look: String = str(opts.get("look", ""))
	if _split and is_instance_valid(_panel) and is_instance_valid(_work):
		set_tone(color, look)
		return {"panel": _panel, "work": _work, "panel_box": _panel_box, "work_box": _work_box}
	_split = true
	if is_instance_valid(_content_holder):
		_content_holder.visible = false
	_panel = Control.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_work = Control.new()
	_work.name = "Work"
	_work.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_panel)
	_body.add_child(_work)
	var view: Vector2 = Vector2(maxf(size.x, 1600.0), maxf(size.y, 900.0)) if not DeepUi.phone else size
	var cave_box: Rect2
	var field: Rect2
	if DeepUi.phone:
		## Beside the rail, full height; the work area to the right safe edge.
		var rail_w: float = rail_inset() + DeepUi.pt(72)
		var panel_w: float = DeepUi.pt(float(opts.get("panel_pt", 280.0)))
		var gap: float = DeepUi.pt(8) if panel_w > 0.0 else 0.0
		## With offsets too: anchors alone keep the 0x0 rect it was made with, and a panel with no
		## height draws no paper edge and takes no wipe.
		_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		_panel.offset_left = 0.0
		_panel.offset_right = panel_w
		_work.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_work.offset_left = panel_w + gap
		_work.offset_right = - DeepUi.safe_right
		var foot: float = maxf(DeepUi.safe_bottom, DeepUi.pt(8))
		_panel_box = Rect2(DeepUi.pt(10), DeepUi.pt(10), maxf(0.0, panel_w - DeepUi.pt(20)), view.y - DeepUi.pt(10) - foot)
		_work_box = Rect2(0.0, DeepUi.pt(8), maxf(0.0, view.x - rail_w - panel_w - gap - DeepUi.safe_right), view.y - DeepUi.pt(8) - foot)
		cave_box = Rect2(rail_w, 0.0, panel_w, view.y)
		field = Rect2(Vector2.ZERO, cave_box.size)
		if panel_w > 0.0:
			## The panel's paper edge down its right side, leaning as the desk's does.
			var edge_panel: Control = _panel
			_panel.draw.connect(func() -> void:
				var w: float = edge_panel.size.x
				var h: float = edge_panel.size.y
				edge_panel.draw_colored_polygon(PackedVector2Array([Vector2(w - DeepUi.pt(3), 0), Vector2(w, 0), Vector2(w - DeepUi.pt(6), h), Vector2(w - DeepUi.pt(9), h)]), DeepUi.PAPER))
	else:
		var panel_w: float = float(opts.get("panel_width", PANEL_WIDTH))
		## The panel widening or narrowing from the last page's (the Delvers dossier and the sockets,
		## the owner, December 2, 2026): its edge and the working area slide, as the menu does.
		if _slide != null and _slide.is_valid():
			_slide.kill()
		var from_w: float = _panel_w_last if _panel_w_last > 0.0 else panel_w
		_panel_w_last = panel_w
		## The cave may be laid wider than the panel (the frame's ink covers the rest): two views of
		## one page that differ in width lay it the same, so it does not jump between them.
		var field_w: float = maxf(panel_w, float(opts.get("field_width", panel_w)))
		var work_x: float = PANEL_X0 + panel_w + 16.0
		_panel.position = Vector2(PANEL_X0, 0)
		_panel.size = Vector2(panel_w, view.y)
		_work.position = Vector2(work_x, 0)
		_work.size = Vector2(view.x - 24.0 - work_x, view.y)
		_panel_box = Rect2(26, 100, panel_w - 48.0, view.y - 132.0)
		_work_box = Rect2(0, 86, _work.size.x, view.y - 106.0)
		## The cave runs under the logo head and past the panel's leaning edge; the frame's ink
		## covers what lies outside the panel.
		cave_box = Rect2(100, 0, field_w + 38.0, view.y)
		field = Rect2(Vector2(PANEL_X0 - 100.0, 0), Vector2(field_w, view.y))
		_frame.panel_x1 = PANEL_X0 + panel_w
		if not is_equal_approx(from_w, panel_w) and not _headless:
			_slide_panel(from_w, panel_w)
	_lay_field(cave_box, field, color, look)
	return {"panel": _panel, "work": _work, "panel_box": _panel_box, "work_box": _work_box}

## The desk panel's width as last drawn (0 after a page with no panel), and its slide.
var _panel_w_last: float = 0.0
var _slide: Tween = null

func _slide_panel(from_w: float, to_w: float) -> void:
	## The panel's paper edge goes from `from_w` to `to_w` on the menu's own curve and time, the
	## working area riding beside it; the panel is clipped to the edge while it moves, so what
	## stands in the wider panel is uncovered as the edge passes. Held weakly: a page drawn again
	## mid-slide frees them.
	var panel_ref: WeakRef = weakref(_panel)
	var work_ref: WeakRef = weakref(_work)
	var work_to: float = _work.position.x
	var work_from: float = work_to + (from_w - to_w)
	_panel.clip_contents = true
	var step := func(p: float) -> void:
		var e: float = 1.0 - pow(1.0 - clampf(p, 0.0, 1.0), 3.0)
		var w: float = lerpf(from_w, to_w, e)
		if is_instance_valid(_frame):
			_frame.panel_x1 = PANEL_X0 + w
		var panel: Control = panel_ref.get_ref() as Control
		if panel != null:
			panel.size.x = w
		var work: Control = work_ref.get_ref() as Control
		if work != null:
			work.position.x = lerpf(work_from, work_to, e)
	step.call(0.0)
	_slide = create_tween()
	_slide.tween_method(step, 0.0, 1.0, ShellRail.NARROW)
	_slide.tween_callback(func() -> void:
		var panel: Control = panel_ref.get_ref() as Control
		if panel != null:
			panel.clip_contents = false)

func home_area(tone: Variant = null) -> Control:
	## Home's own page (Descend, the desk): the whole screen right of the menu column, on a field
	## of `tone` with the wide K1 cave. Content keeps right of x 500 (the column's edge leans
	## from 482 to 458). The old one-box holder is put away.
	_home_field = true
	if DeepUi.phone:
		## The phone keeps its page in `content`, standing on the field right of the rail.
		var rail_w: float = rail_inset() + DeepUi.pt(72)
		_lay_field(Rect2(rail_w, 0, size.x - rail_w, size.y), Rect2(Vector2.ZERO, Vector2(size.x - rail_w, size.y)), tone_color(tone))
		return _body
	if is_instance_valid(_content_holder):
		_content_holder.visible = false
	var page := Control.new()
	page.name = "HomePage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.add_child(page)
	var view: Vector2 = Vector2(maxf(size.x, 1600.0), maxf(size.y, 900.0))
	_frame.panel_x1 = 0.0
	## In a window wider than 21:9 the page stands in the middle and its field runs on to the
	## window's right edge (card E3, December 6, 2026).
	var bleed: float = DeepUi.wide_side
	_lay_field(Rect2(110, 0, view.x - 110.0 + bleed, view.y), Rect2(Vector2(350, 0), Vector2(view.x - 460.0 + bleed, view.y)), tone_color(tone))
	return page

func _lay_field(cave_box: Rect2, field: Rect2, color: Color, look: String = "") -> void:
	## The cave over `cave_box` (screen), its sheets laid on `field` (the cave's own coordinates).
	## The same place drawn again in another color (or look) re-inks the cave: a band carries the
	## old one off behind the page, whose words and cards stay put (owner, December 2, 2026: the
	## wipe used to sweep the whole panel, the stone's details with it).
	var last: Variant = _tone_drawn.get(tab, null)
	var changed: bool = last is Color and (not (last as Color).is_equal_approx(color) or str(_look_drawn.get(tab, "")) != look)
	var reink: bool = changed and not _fresh and not _headless
	_tone_drawn[tab] = color
	_look_drawn[tab] = look
	_tone_now = color
	_look_now = look
	_cave.visible = true
	_cave.position = cave_box.position
	_cave.size = cave_box.size
	_cave.call("carve", field, color, reink, look)

func set_tone(tone: Variant, look: String = "") -> void:
	## The panel's field re-inked to `tone` (and `look`, a special field: CaveBackdrop.LOOKS)
	## without drawing the page again, the cave alone carried off behind the page.
	var color: Color = tone_color(tone)
	if not _cave.visible or (color.is_equal_approx(_tone_now) and look == _look_now):
		return
	_tone_drawn[tab] = color
	_look_drawn[tab] = look
	_tone_now = color
	_look_now = look
	_cave.call("carve", _cave.get("vis"), color, not _headless, look)

func tone() -> Color:
	## The field color now on show.
	return _tone_now if _tone_now.a > 0.0 else HomeParts.tone_of(self)

func tone_color(tone: Variant) -> Color:
	## A tone as SHELL.md takes it: null (the place's own), a kit family name, a gem color key, a Color.
	if tone == null:
		return HomeParts.tone_of(self)
	if tone is Color:
		return tone
	var key: String = str(tone)
	if CaveBackdrop.TABLE.has(key.to_lower()):
		return CaveBackdrop.TABLE[key.to_lower()].field
	match key.to_lower():
		"coral": return Color("ff7a6b")
		"teal": return Color("7fd6cf")
		"mint": return Color("6fe3b0")
		"white": return DeepUi.PAPER
	return DeepUi.color(key)

func panel_name(panel: Control, text: String, size_px: int = 178) -> Label:
	## THE big name of the thing on show (SHELL.md): paper, leaning, a hard ink shadow. Desk at
	## (26, 100), shrunk to fit the panel's box down to 120 px, then cut with an ellipsis and the
	## whole name as its tooltip. Phone at the panel box's top, at the kit's phone size.
	var room: float = _panel_box.size.x if _panel_box.size.x > 0.0 else panel.size.x - 48.0
	var px: int = size_px
	var font: Font = DeepUi.display_font()
	if not DeepUi.phone:
		while px > 120 and font.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 0.2 > room:
			px -= 2
	var said := DeepUi.facet_name(panel, text, px, DeepUi.PAPER, DeepUi.INK)
	said.name = "BigName"
	## Trimmed before it is sized: a label sized first has already grown to its whole text, and
	## the ellipsis never comes (verify-a, November 30, 2026).
	said.clip_text = true
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	said.position = _panel_box.position + (Vector2(0, -px * 0.16) if not DeepUi.phone else Vector2.ZERO)
	said.size = Vector2(room, 0)
	if font.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, said.get_theme_font_size("font_size")).x > room:
		said.tooltip_text = text
		said.mouse_filter = Control.MOUSE_FILTER_PASS
	if _fresh and not _headless:
		_slam(said, 0.16)
	return said

func panel_strip(panel: Control, text: String, size: int = 32) -> Control:
	## The ink title strip under the big name: desk at (48, 262); phone under the name. `size` is
	## its words' size, for a page whose strip has to step down to fit (the Descend page's).
	var strip: Control
	var kit: Script = load("res://view/ui_kit.gd")
	if kit.get_script_method_list().any(func(m: Dictionary) -> bool: return str(m.get("name", "")) == "title_strip"):
		strip = kit.call("title_strip", panel, text, size)
	else:
		strip = DeepUi.facet_strip(panel, text, 28, DeepUi.PAPER, DeepUi.INK)
		var word: Node = strip.find_child("Word", true, false)
		if word is Label:
			(word as Label).add_theme_font_override("font", DeepUi.display_font())
			(word as Label).material = DeepUi.lean_material() if not _headless else null
	strip.name = "TitleStrip"
	if DeepUi.phone:
		var name_label: Node = panel.get_node_or_null("BigName")
		var below: float = (name_label as Control).position.y + (name_label as Control).get_combined_minimum_size().y if name_label is Control else _panel_box.position.y
		strip.position = Vector2(_panel_box.position.x + DeepUi.pt(6), below + DeepUi.pt(2))
	else:
		strip.position = PANEL_STRIP_AT
	if _fresh and not _headless:
		_slam(strip, 0.22)
	return strip

func panel_actions(panel: Control) -> HBoxContainer:
	## The row for the main action and its neighbours: desk at (26, 776), 644 x 84; phone at the
	## panel box's foot, 44 points tall. The green main action first.
	var row := HBoxContainer.new()
	row.name = "Actions"
	row.add_theme_constant_override("separation", int(DeepUi.pt(8)) if DeepUi.phone else 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	if DeepUi.phone:
		row.position = Vector2(_panel_box.position.x, _panel_box.end.y - DeepUi.pt(44))
		row.size = Vector2(_panel_box.size.x, DeepUi.pt(44))
	else:
		row.position = Vector2(PANEL_ACTS_AT.x, _panel_box.end.y - 92.0)
		row.size = Vector2(_panel_box.size.x, 84)
	ink_under_go(row)
	return row

func ink_under_go(row: Container) -> void:
	## The green action in `row` stands on an ink plate with the field's hard shadow (the Market
	## mockup's `.qfm-acts`): straight on the field it blends into a green one (the Market, a green
	## stone in the Vault or the Oven). Drawn by the row, under each go_button in it only (the quiet
	## keys beside it are ink themselves and keep their own shape on the field); nothing moves. It
	## keeps clear of the panel's paper edge and of the key beside it (verify-a, November 30, 2026).
	var shell: Control = self
	row.draw.connect(func() -> void:
		## Left, top, right, bottom. Nothing to the right, and a short shadow: the row ends at the
		## panel's leaning paper edge, which the plate must not cross.
		var grow: Vector4 = Vector4(DeepUi.pt(5), DeepUi.pt(5), 0.0, DeepUi.pt(5)) if DeepUi.phone else Vector4(14, 10, 0, 10)
		for child in row.get_children():
			if not (child is Control and (child as Control).visible and bool(child.get_meta(&"go", false))):
				continue
			var at: Rect2 = (child as Control).get_rect()
			var plate: StyleBox = DeepUi.plate_style(shell.call("tone"), 0.0, DeepUi.pt(3) if DeepUi.phone else 6.0)
			plate.draw(row.get_canvas_item(), Rect2(at.position.x - grow.x, at.position.y - grow.y, at.size.x + grow.x + grow.z, at.size.y + grow.y + grow.w)))
	row.sort_children.connect(row.queue_redraw)

func _slam(control: Control, delay: float) -> void:
	## The kit's slam (in from the left as it fades in), once the kit has it; else a short slide.
	var kit: Script = load("res://view/ui_kit.gd")
	if kit.get_script_method_list().any(func(m: Dictionary) -> bool: return str(m.get("name", "")) == "slam"):
		kit.call("slam", control, delay)
		return
	control.modulate.a = 0.0
	var tween := control.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		var rest_at: Vector2 = control.position
		control.position = rest_at - Vector2(70, 0)
		var slide := control.create_tween().set_parallel(true)
		slide.tween_property(control, "position", rest_at, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		slide.tween_property(control, "modulate:a", 1.0, 0.24))

func region(holder: Control, key: String, draw: Callable) -> Control:
	## `draw(holder)` fills the holder now, and empties and fills it again on `redraw`.
	_regions[key] = {"holder": holder, "draw": draw}
	draw.call(holder)
	return holder

func region_holder(key: String) -> Control:
	var entry: Dictionary = _regions.get(key, {})
	if entry.is_empty() or not is_instance_valid(entry.holder) or not (entry.holder as Control).is_inside_tree():
		return null
	return entry.holder

func redraw(keys: Array) -> bool:
	## Draws just these parts of the page again. False, with nothing redrawn, unless every one
	## of them is on the page now.
	for key in keys:
		if region_holder(str(key)) == null:
			return false
	## Nothing redrawn in place is new to the eye: no entrance.
	_fresh = false
	for key in keys:
		var holder: Control = region_holder(str(key))
		_put_kept_aside(holder)
		DeepUi.clear(holder)
		_regions[str(key)].draw.call(holder)
	return true

func kept(key: String, make: Callable) -> Control:
	## The view kept under `key`, taken off whatever held it, ready to be placed on the page
	## again; or, the first time, a new one from `make()`, kept from now on.
	var view: Variant = _kept.get(key, null)
	if is_instance_valid(view) and not (view as Node).is_queued_for_deletion():
		if (view as Node).get_parent() != null:
			(view as Node).get_parent().remove_child(view)
		return view
	var made: Control = make.call()
	_kept[key] = made
	return made

func prewarm() -> void:
	## Readies what the Market shows before it is first opened, while the workshop is being
	## looked at (see MarketPage.prewarm). Called once the game has started.
	if visible and not _headless:
		MarketPage.prewarm(self)
		## And the day's lent Birthstone, so the Daily page never shows it as a stand-in (X9).
		DescendPage.warm_daily(DeepEconomy.today())

func let_go_kept(prefix: String = "", keep: Array = []) -> void:
	## Frees the kept views whose keys start with `prefix`, all but those in `keep` (a Geode
	## gone from the shelf). With no prefix, every one.
	for key in _kept.keys():
		if not str(key).begins_with(prefix) or keep.has(key):
			continue
		var view: Variant = _kept[key]
		_kept.erase(key)
		if is_instance_valid(view):
			if (view as Node).is_inside_tree():
				(view as Node).queue_free()
			else:
				(view as Node).free()

func _put_kept_aside(under: Node) -> void:
	## Takes every kept view inside `under` off the page about to be cleared, so the clearing
	## does not free it with the rest.
	for key in _kept.keys():
		var view: Variant = _kept[key]
		if not is_instance_valid(view):
			_kept.erase(key)
		elif under.is_ancestor_of(view as Node):
			(view as Node).get_parent().remove_child(view)

func changed(parts: Array) -> void:
	## A change to the profile that only these parts of the page show: saved and told to the
	## party like any other (`profile_changed`), but only they and the bar drawn again.
	_partial = parts
	profile_changed.emit()
	_partial = []

func gold_gate(button: BaseButton, price: int) -> void:
	## A button that waits on nothing but gold: when only part of the page is redrawn, it is
	## told again whether the purse can meet it.
	button.set_meta("gold_price", price)
	button.add_to_group("home_gold_gate")

func _gate_gold() -> void:
	var gold: int = int(profile.get("gold", 0))
	for node in get_tree().get_nodes_in_group("home_gold_gate"):
		if node is BaseButton and is_instance_valid(node) and is_ancestor_of(node):
			(node as BaseButton).disabled = gold < int(node.get_meta("gold_price", 0))

func open(tab_name: String, keep_view: bool = false, draw: bool = true) -> void:
	## Opens a tab at its start page, unless the caller has just set the page it wants.
	## Older names are still understood (the map, the roster, the shop, the ledger). With
	## `draw` false the tab is only chosen, for a `refresh` about to draw it anyway.
	tab_name = {"map": "descend", "roster": "delvers", "lapidaries": "delvers", "shop": "market", "commissions": "market", "ledger": "profile", "appraise": "vault"}.get(tab_name, tab_name)
	## A stone made whole down the mine: the workshop opens on its delver's page (docs/SHARDS.md).
	var waking: String = _whole_to_show(tab_name, keep_view)
	if not waking.is_empty():
		tab_name = "delvers"
	if tab_name != tab and not keep_view:
		_reset_views(tab_name)
	if not waking.is_empty():
		_roster_pick = waking
		_roster_view = "dossier"
		_bench_socket = -1
	if tab_name != tab:
		## A rework's result is read where it was done: leaving the tab lets it go.
		_rework_done = {}
		_rework_hold = {}
	if tab_name == "vault" and not keep_view and not profile.get("tray", []).is_empty() and not homecoming():
		_vault_view = "unappraised"
	tab = tab_name
	_party_open = false
	_showcase_of = ""
	## An unlock half asked and the rail's swap do not outlast the page they were on.
	_birth_sure = ""
	_socket_sure = ""
	_birth_swap = false
	if draw:
		_render()

## The whole stones the workshop has opened on already this session (`_whole_to_show`).
var _whole_shown: Array = []

func _whole_to_show(tab_name: String, keep_view: bool) -> String:
	## Coming home (the workshop opened at Descend, the haul settled) with a stone made whole that
	## the workshop has not opened on yet: the delver whose stone was finished first, whose page it
	## opens on instead. Once a session, so Descend is a press away after.
	if tab_name != "descend" or keep_view or homecoming():
		return ""
	var whole: Array = DeepProfile.whole_stones(profile)
	var fresh: Array = whole.filter(func(key: Variant) -> bool: return not _whole_shown.has(str(key)))
	if fresh.is_empty():
		return ""
	for key in whole:
		if not _whole_shown.has(str(key)):
			_whole_shown.append(str(key))
	return str(whole[0])

func _reset_views(tab_name: String) -> void:
	match tab_name:
		"delvers":
			_roster_view = "dossier"
			_roster_pick = ""
			_bench_socket = -1
			_birth_of = ""
			_birth_tab = "birthstone"
			_sockets_from = ""
		"vault":
			_vault_view = "collection"
		"market":
			_market_view = "main"
			_rework_pick = ""
			_case_sure = ""
		"bestiary":
			_bestiary_leaf = 0

func homecoming() -> bool:
	## Back from a run with stones on the tray: the coming-home screen holds the workshop
	## until every one of them is decided.
	return bool(profile.get("homecoming", false))

# --- the frame ---------------------------------------------------------------------------------

func _render() -> void:
	_stale = false
	_fresh = tab != _shown_tab
	_shown_tab = tab
	_regions = {}
	DeepUi.clear(_overlay)
	var coming_home: bool = homecoming()
	_put_kept_aside(_body)
	DeepUi.clear(_body)
	_targets = []
	_split = false
	_panel = null
	_work = null
	var margin := MarginContainer.new()
	margin.name = "Content"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	if DeepUi.phone:
		margin.add_theme_constant_override("margin_left", int(DeepUi.pt(8)))
		margin.add_theme_constant_override("margin_right", int(DeepUi.safe_right))
		margin.add_theme_constant_override("margin_top", int(DeepUi.pt(8)))
		margin.add_theme_constant_override("margin_bottom", int(maxf(DeepUi.safe_bottom, DeepUi.pt(8))))
	else:
		## A page that has not moved into the two areas keeps the old top bar and the whole width
		## it was built for (`legacy_shell`): under the bar, as the workshop was laid out before.
		margin.add_theme_constant_override("margin_top", LEGACY_BAR + 20)
		if coming_home:
			## The haul's table stands right of the rail (its places waiting), under the logo
			## head's edge (y 99) and the gold and seats.
			margin.add_theme_constant_override("margin_left", int(ShellRail.RAIL + 20.0))
			margin.add_theme_constant_override("margin_top", 106)
	_body.add_child(margin)
	_content_holder = margin
	var content := DeepUi.vbox(margin, int(DeepUi.pt(6)) if DeepUi.phone else 14)
	if coming_home:
		Homecoming.build(self, content)
	else:
		match tab:
			"descend": DescendPage.build(self, content)
			"delvers": DelversPage.build(self, content)
			"vault": VaultPage.build(self, content)
			"market": MarketPage.build(self, content)
			"bestiary": BestiaryPage.build(self, content)
			"profile": ProfilePage.build(self, content)
	## A page that asked for no field (and not Home, which lays its own) stands on bare ink.
	if not _split:
		_panel_w_last = 0.0
	if not _split and not _home_field:
		_cave.visible = false
		if _frame != null:
			_frame.panel_x1 = 0.0
	_home_field = false
	## The menu after the page: whether the page moved into the two areas decides its shape.
	_draw_bar()
	if _party_open:
		PartyDock.popover(self, _overlay)

## Set by `home_area` while Home draws its field this drawing.
var _home_field: bool = false
## The old top bar's height (its 46 px row, 10 px above and below, a 3 px edge).
const LEGACY_BAR: int = 69

func legacy_shell() -> bool:
	## A page that has not moved into the two areas yet (SHELL.md part 2), and the coming-home
	## table, keep the workshop's old top bar: they were laid out for the whole width, which a
	## rail beside them takes 120 px of. Home and every page that calls `areas` stand in the rail.
	return not DeepUi.phone and not _split and not menu_wide() and not homecoming()

func _legacy_bar() -> void:
	## The old top bar (the Facet base's): the name, the purse, the five tabs (or where the run came
	## back from), the party, Player and the gear. Player and the gear stand on `_bar` itself.
	var head := PanelContainer.new()
	head.name = "TopBar"
	var style := StyleBoxFlat.new()
	style.bg_color = DeepUi.INK
	style.set_content_margin_all(10)
	style.border_width_bottom = 3
	style.border_color = HomeParts.tone_of(self)
	style.content_margin_left = 22
	style.content_margin_right = 22
	head.add_theme_stylebox_override("panel", style)
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.add_child(head)
	var row := DeepUi.hbox(head, 10)
	row.custom_minimum_size.y = 46
	var brand := DeepUi.hbox(row, 8)
	DeepUi.icon(brand, "gem", 24, DeepUi.ACCENT)
	DeepUi.cut_title(brand, "DEEP CUT", 24)
	DeepUi.gap(row, 10)
	var gold: int = int(profile.get("gold", 0))
	var purse := DeepUi.pill(row, "coin", "%d" % gold, DeepUi.ACCENT_HI, 14,
		"Gold: from selling stones, commissions, the daily dig, and first conquests. It pays for the loupe, the way down to a deeper mine, insurance, sockets, and the market.")
	purse.name = "Purse"
	purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var count: Label = purse.get_child(0).get_node("Value")
	count.add_theme_font_override("font", DeepUi.display_font())
	DeepUi.set_text_size(count, 20)
	_count_gold(purse, count)
	DeepUi.spacer(row)
	if homecoming():
		Homecoming.bar(self, row)
	else:
		var tabs := DeepUi.hbox(row, 6)
		for index in range(TABS.size()):
			var entry: Array = TABS[index]
			var key: String = str(entry[0])
			var button := DeepUi.tab_button(tabs, str(entry[2]), str(entry[1]), key == tab, func() -> void: open(key), 15)
			button.name = "Tab_" + key
			button.tooltip_text = "%s (%d)" % [str(entry[1]), index + 1]
			HomeParts.tab_tone(button, HomeParts.page_tone(key))
			var pip: Array = tab_pip(key)
			if not pip.is_empty():
				HomeParts.pin(button, int(pip[0]), pip[1], true)
	DeepUi.spacer(row)
	PartyDock.dock(self, row)
	## Room for Player and the gear, which stand on `_bar` itself over this gap.
	var room := Control.new()
	room.custom_minimum_size = Vector2(150 + 10 + 46, 40)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(room)
	var right: float = maxf(size.x, 1600.0) - 22.0
	var gear := DeepUi.gear_button(_bar, func() -> void: menu_requested.emit())
	gear.name = "Gear"
	gear.add_theme_stylebox_override("normal", DeepUi.slab(DeepUi.SLATE_HI, Color(0, 0, 0, 0), 8, 3))
	gear.add_theme_stylebox_override("hover", DeepUi.slab(DeepUi.SLATE_HI.lightened(0.12), Color(0, 0, 0, 0), 8, 3))
	gear.custom_minimum_size = Vector2(46, 46)
	gear.size = Vector2(46, 46)
	gear.position = Vector2(right - 46.0, 10)
	var player_name: String = str(profile.get("name", DeepProfile.DEFAULT_NAME))
	var chip := Button.new()
	chip.name = "PlayerName"
	chip.text = player_name
	chip.tooltip_text = "%s · Your profile, records, and showcase" % player_name
	chip.clip_text = true
	chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.add_theme_font_override("font", DeepUi.bold_font())
	var lit: bool = tab == "profile" and not homecoming()
	for look in ["normal", "hover", "pressed"]:
		var slab := DeepUi.slab(DeepUi.ACCENT if lit else (DeepUi.SLATE_HI.lightened(0.12) if look != "normal" else DeepUi.SLATE_HI), Color(0, 0, 0, 0), 6, 3)
		slab.content_margin_left = 46
		slab.content_margin_right = 14
		chip.add_theme_stylebox_override(look, slab)
	for look in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		chip.add_theme_color_override(look, DeepUi.INK if lit else DeepUi.PAPER)
	chip.size = Vector2(150, 40)
	chip.position = Vector2(right - 46.0 - 10.0 - 150.0, 13)
	chip.pressed.connect(func() -> void:
		DeepAudio.play("ui_tab")
		open("profile"))
	_bar.add_child(chip)
	var face := HomeParts.Avatar.new(player_name, 30)
	face.position = Vector2(10, 5)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(face)
	if not _cheer.is_empty():
		call_deferred("_cheer_tab", "vault", str(_cheer.text), _cheer.color, str(_cheer.get("glyph", "chest")))
		_cheer = {}

func _count_gold(purse: Control, value: Label) -> void:
	## Gold coming in counts up on the purse, and it jingles.
	var gold: int = int(profile.get("gold", 0))
	if _gold_seen >= 0 and gold != _gold_seen and not _headless:
		var from: int = _gold_seen
		value.text = DeepUi.number(from)
		DeepAudio.play("ore" if gold > from else "buy", {"delay": 0.15, "volume": 0.7})
		var tween := purse.create_tween()
		tween.tween_interval(0.15)
		tween.tween_method(func(v: float) -> void: value.text = DeepUi.number(int(round(v))), float(from), float(gold), 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		call_deferred("_cheer_purse", "%+d gold" % (gold - from))
	_gold_seen = gold

func _draw_bar() -> void:
	## The menu on the left (Home's column, or the rail anywhere else), the gold and the four seats
	## at the top right. On the phone, the rail down the left edge.
	if DeepUi.phone:
		_draw_rail()
		return
	_put_kept_aside(_bar)
	DeepUi.clear(_bar)
	if legacy_shell():
		_frame.visible = false
		_menu_wide = null
		_legacy_bar()
		return
	_frame.visible = true
	var wide: bool = menu_wide()
	ShellRail.build(self, _bar, wide, homecoming())
	## The party first: the purse stands left of it, however wide it is (review U1).
	_seats_left = PartyDock.seats(self, _bar, maxf(size.x, 1600.0) - 24.0, 22.0).position.x
	_purse()
	if not _cheer.is_empty():
		call_deferred("_cheer_tab", "vault", str(_cheer.text), _cheer.color, str(_cheer.get("glyph", "chest")))
		_cheer = {}
	## The column narrows to the rail (or widens back) when the place changes between Home and the rest.
	var from: Variant = _menu_wide
	_menu_wide = wide
	var target: float = 0.0 if wide else 1.0
	if from == null or _headless or bool(from) == wide:
		_frame.t = target
		return
	## The logo shrinks into the rail's head (or grows out of it) on the ink's own curve, step for
	## step with it: on a curve of its own it outgrew the column and stood over the page beside it
	## (the owner, December 2, 2026). The places, then the foot's keys, slide out of the ink after:
	## the keys stood at once over a column still narrow.
	## (Held weakly: the bar may be drawn again mid-change, and a freed capture is an error.)
	var logo_ref: WeakRef = weakref(_bar.get_node_or_null("Logo"))
	var ratio: float = float(ShellRail.LOGO_RAIL) / float(ShellRail.LOGO_WIDE)
	var lay_logo := func() -> void:
		var logo: Control = logo_ref.get_ref() as Control
		if logo == null or not is_instance_valid(_frame):
			return
		var e: float = _frame.eased()
		logo.pivot_offset = Vector2.ZERO
		logo.scale = Vector2.ONE * (lerpf(1.0, ratio, e) if wide else lerpf(1.0 / ratio, 1.0, e))
		logo.position = ShellRail.LOGO_WIDE_AT.lerp(ShellRail.LOGO_RAIL_AT, e)
	_frame.t = 1.0 - target
	lay_logo.call()
	var tween := _frame.create_tween()
	tween.tween_method(func(v: float) -> void:
		_frame.t = v
		lay_logo.call(), 1.0 - target, target, ShellRail.NARROW)
	var index: int = 0
	for child in _bar.get_children():
		if (str(child.name).begins_with("Tab_") or str(child.name) in ["PlayerName", "Gear", "StatusSpot"]) and child is Control:
			var item: Control = child
			var rest_at: Vector2 = item.position
			item.position = rest_at - Vector2(24 if not wide else 40, 0)
			item.modulate.a = 0.0
			## Widening, the rows wait until the column is nearly wide enough to hold them.
			var after: float = (0.3 if not wide else 0.42) + index * 0.04
			var slide := item.create_tween().set_parallel(true)
			slide.tween_property(item, "position", rest_at, 0.36).set_delay(after).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			slide.tween_property(item, "modulate:a", 1.0, 0.3).set_delay(after)
			index += 1

func menu_wide() -> bool:
	## Whether the menu stands as Home's wide column (Descend, not coming home) or the rail.
	return tab == "descend" and not homecoming()

## Where the party's chip starts on the desk's bar, for the purse beside it.
var _seats_left: float = 0.0

func _purse() -> void:
	## The gold at the top right, left of the seats: an ink slab leaning 8 px, the coin and the sum
	## in gold. Gold coming in counts up and jingles.
	var gold: int = int(profile.get("gold", 0))
	var purse := PanelContainer.new()
	purse.name = "Purse"
	purse.tooltip_text = "Gold: from selling stones, commissions, the daily dig, and first conquests. It pays for the loupe, the way down to a deeper mine, insurance, sockets, and the market."
	purse.mouse_filter = Control.MOUSE_FILTER_STOP
	var slab := StyleBoxFlat.new()
	slab.bg_color = DeepUi.INK
	slab.skew = Vector2(8.0 / 48.0, 0.0)
	slab.content_margin_left = 16
	slab.content_margin_right = 20
	slab.anti_aliasing = true
	purse.add_theme_stylebox_override("panel", slab)
	_bar.add_child(purse)
	var row := DeepUi.hbox(purse, 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(row, "coin", 24, DeepUi.ACCENT_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var count := DeepUi.label(row, DeepUi.number(gold), 22, DeepUi.ACCENT_HI)
	count.name = "Value"
	count.add_theme_font_override("font", DeepUi.bold_font())
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	purse.custom_minimum_size = Vector2(0, 48)
	## A sum counting up to more digits grows the slab leftward, away from the seats.
	purse.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	purse.reset_size()
	var seats_left: float = _seats_left if _seats_left > 0.0 else maxf(size.x, 1600.0) - 24.0 - PartyDock.SEAT
	purse.position = Vector2(seats_left - 14.0 - purse.get_combined_minimum_size().x, 22)
	_count_gold(purse, count)

func place_status(key: String) -> Dictionary:
	## A place's line and badge for the menu and the rail's status spot (SHELL.md): the place's own
	## page script's `place_status(home)` when it has one, else the shell's own reading of the profile.
	## {line: "A · B", badge: n > 0 a count, 0 nothing, -1 a dot}.
	var script: Script = {"descend": DescendPage, "delvers": DelversPage, "vault": VaultPage, "market": MarketPage, "bestiary": BestiaryPage}.get(key, null)
	if script != null:
		if not _status_of.has(key):
			_status_of[key] = script.get_script_method_list().any(func(m: Dictionary) -> bool: return str(m.get("name", "")) == "place_status")
		if bool(_status_of[key]):
			var said: Variant = script.call("place_status", self)
			if said is Dictionary:
				return said
	var pip: Array = tab_pip(key)
	var badge: int = 0
	if not pip.is_empty():
		badge = int(pip[0]) if int(pip[0]) > 0 else -1
	var line: String = ""
	match key:
		"descend":
			var who: String = str(DeepContent.character(str(profile.get("current_character", DeepContent.starter_character()))).get("name", ""))
			if not str(lobby.get("daily", "")).is_empty():
				line = "The daily dig · lent a delver"
			else:
				line = "%s · as %s" % [DeepContent.mine_name(chosen_mine()), who]
		"delvers":
			var owned: Array = DeepProfile.unlocked_characters(profile)
			var current: String = str(profile.get("current_character", DeepContent.starter_character()))
			line = "%s · %d of %d" % [str(DeepContent.character(current).get("name", current)), owned.size(), DeepContent.characters_in_unlock_order().size()]
		"vault":
			var kept: int = profile.get("vault", {}).size()
			var known: int = DeepProfile.known_skills(profile).size()
			var waiting: int = profile.get("tray", []).size()
			line = "%d of %d gems" % [kept, known] + (" · %d to appraise" % waiting if waiting > 0 else "")
		"market":
			var ready: int = DeepEconomy.ready_count(profile)
			line = "%s in your haul" % DeepUi.plural(ready, "commission stone") if ready > 0 else "Geodes · Wheel · Oven · Flux"
		"bestiary":
			var met: int = DeepBestiary.known_count(profile)
			var fresh: int = DeepBestiary.fresh_count(profile)
			line = "%d of %d met" % [met, DeepBestiary.order().size()] + (" · %d new" % fresh if fresh > 0 else "")
	return {"line": line, "badge": badge}

func tab_pip(key: String) -> Array:
	## What a tab's pip says, as [count, tone], or [] for none. A count is something to act
	## on (gold); a count of nought is a dot for something new since the player looked (paper).
	match key:
		"descend":
			if DeepEconomy.daily_state(profile) == "fresh" and str(lobby.get("daily", "")).is_empty():
				return [0, PIP_NEW]
		"delvers":
			for record in profile.get("characters", {}).values():
				if bool(record.get("fresh", false)):
					return [0, PIP_NEW]
		"vault":
			var waiting: int = profile.get("tray", []).size()
			if waiting > 0:
				return [waiting, PIP_ACT]
			if DeepProfile.fresh_count(profile) > 0:
				return [0, PIP_NEW]
		"market":
			var ready: int = DeepEconomy.ready_count(profile)
			if ready > 0:
				return [ready, PIP_READY]
			if not bool(profile.get("daily", {}).get("market_seen", false)):
				return [0, PIP_NEW]
		"bestiary":
			if DeepBestiary.fresh_count(profile) > 0:
				return [0, PIP_NEW]
	return []

func _unhandled_key_input(event: InputEvent) -> void:
	## 1 to 5 open the tabs, Q and E change who goes down, Enter sets out, and Escape steps
	## back out of a page inside a tab (the menu takes it when there is nowhere to step back).
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo or Inspector.is_open():
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var key: int = (event as InputEventKey).keycode
	if key == KEY_ESCAPE:
		if _step_back():
			get_viewport().set_input_as_handled()
		return
	if homecoming():
		return
	if key >= KEY_1 and key < KEY_1 + TABS.size():
		open(str(TABS[key - KEY_1][0]))
		get_viewport().set_input_as_handled()
	elif key in [KEY_Q, KEY_E] and tab in ["descend", "delvers"]:
		step_character(-1 if key == KEY_Q else 1)
		get_viewport().set_input_as_handled()
	elif key in [KEY_ENTER, KEY_KP_ENTER] and tab == "descend" and is_host and can_start and not bool(lobby.get("started", false)):
		DeepAudio.play("ui_confirm")
		depart_requested.emit(seed_value())
		get_viewport().set_input_as_handled()

func _step_back() -> bool:
	## One page back inside the tab that is open. False when there is nothing to step back to.
	if _party_open:
		_party_open = false
		_showcase_of = ""
		_render()
		return true
	if tab == "market" and _market_view != "main":
		## The Wheel turning or the Oven firing lands first: Escape mid-fire left the counter
		## with the result never seen, a shatter among them (November 20, 2026).
		var playing: Array = get_tree().get_nodes_in_group(&"rework_playing")
		if not playing.is_empty():
			for reveal in playing:
				reveal.call("skip_now")
			return true
		_market_view = "main"
		_render()
		return true
	## The rail's Birthstone swap, or an unlock waiting on its second press, is put away first.
	if (tab == "delvers" and (_birth_swap or not _birth_sure.is_empty() or not _socket_sure.is_empty())) or (tab == "descend" and _birth_swap):
		_birth_swap = false
		_birth_sure = ""
		_socket_sure = ""
		_render()
		return true
	## A preset's Save waiting for its slot is put away first (X3).
	if tab == "delvers" and not DelversPage.PresetsRow.saving.is_empty():
		DelversPage.PresetsRow.saving = ""
		_render()
		return true
	if tab == "delvers" and _roster_view != "dossier":
		sockets_back()
		return true
	if tab == "profile":
		open("descend")
		return true
	return false

func typed_seed() -> String:
	## What is typed in the seed field, or what was typed in it last when the field is not on show
	## (the Daily dig's page has none, the phone's seed panel is shut): Expedition, Daily and back
	## wiped it (November 20, 2026).
	if _seed != null and is_instance_valid(_seed):
		return _seed.text
	return _seed_typed

func keep_seed(field: LineEdit) -> void:
	## A seed field just made: what it says is remembered as it is typed (`typed_seed`).
	_seed_typed = field.text
	field.text_changed.connect(func(text: String) -> void: _seed_typed = text)

func seed_value() -> int:
	## The seed typed in Descend, or one sent from a past run while the phone's seed panel is shut.
	var typed: String = typed_seed()
	if typed.is_valid_int():
		return int(typed)
	## Words are a seed too: "HARDEN7" dug the same mine every time it was typed, where it had
	## counted as blank and dealt a new run each time (November 20, 2026). Never 0, which is
	## "a new one".
	if not typed.strip_edges().is_empty():
		return maxi(1, absi(typed.strip_edges().to_upper().hash()) % 2147483647)
	var sent: String = str(get_meta("seed_next", ""))
	if has_meta("seed_next"):
		remove_meta("seed_next")
	return int(sent) if sent.is_valid_int() else 0

func dig_seed(run: Dictionary) -> void:
	## A past run's seed, dug again (K5): Descend opens on its mine and its delver, the seed in.
	var seed: int = int(run.get("seed", 0))
	if seed == 0:
		return
	set_meta("seed_next", str(seed))
	_seed_typed = str(seed)
	if _seed != null and is_instance_valid(_seed):
		_seed.text = str(seed)
	var daily: bool = bool(run.get("daily", false))
	var character: String = str(run.get("character", ""))
	if not daily and DeepProfile.unlocked_characters(profile).has(character):
		choose_character(character)
	## Every run starts at the Quarry (December 2026): a seed dug again starts there too, where
	## it once picked the mine the run was dug in.
	if not daily and is_host and chosen_mine() != DeepContent.starter_mine():
		mine_chosen.emit(DeepContent.starter_mine())
	DeepAudio.play("ui_confirm", {"volume": 0.7})
	open("descend")
	## The phone keeps its seed on a panel of its own: it is opened, showing the seed.
	if DeepUi.phone and not _headless:
		(func() -> void: load("res://view/phone/descend_phone.gd")._seed_panel(self)).call_deferred()

# --- hold Shift to compare -----------------------------------------------------------------------

## The stone under the pointer that Shift would compare, what it is weighed against, and its tile.
var _hover: Dictionary = {}
var _compare: Control = null

func hover_stone(node: Control, stone: Dictionary, against: Dictionary = {}) -> void:
	## A stone tile tells the shell the pointer is on it. Holding Shift then shows it line by
	## line against `against` (by default the stone of its skill already in the vault).
	if against.is_empty():
		against = DeepProfile.owned(profile, str(stone.get("skill", "")))
	if against.get("id", "") == stone.get("id", "x") and str(against.get("skill", "")) == str(stone.get("skill", "")):
		against = {}
	_hover = {"node": node, "stone": stone, "against": against}
	if Input.is_key_pressed(KEY_SHIFT):
		_show_compare()
	node.mouse_exited.connect(func() -> void:
		if not _hover.is_empty() and _hover.node == node:
			_hover = {}
			_hide_compare(), CONNECT_ONE_SHOT)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_SHIFT and not event.echo:
		if event.pressed and not _hover.is_empty():
			_show_compare()
		elif not event.pressed:
			_hide_compare()

func _show_compare() -> void:
	_hide_compare()
	if _hover.is_empty() or not is_instance_valid(_hover.node) or not bool(_hover.stone.get("appraised", false)):
		return
	var Appraisal: Script = load("res://view/gems/appraisal.gd")
	## A plate of ink under a bar of the page's color, no outline.
	var card := HomeParts.pan(_overlay, HomeParts.tone_of(self), 14, DeepUi.INK)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := DeepUi.vbox(card, 8)
	HomeParts.block_head(box, "scales", "This one" + (", and yours" if not _hover.against.is_empty() else ": you keep none of its skill"), DeepUi.ACCENT, 14)
	var sheet: Control = Appraisal.Sheet.new(_hover.stone, _hover.against, {"skill_text": false, "owned_picture": false})
	box.add_child(sheet)
	sheet.call("show_all")
	_compare = card
	## Beside the tile, on whichever side has room.
	var node: Control = _hover.node
	var at: Vector2 = node.global_position - global_position
	card.reset_size()
	var width: float = card.get_combined_minimum_size().x
	var x: float = at.x + node.size.x + 12.0 if at.x + node.size.x + 12.0 + width < size.x else at.x - width - 12.0
	card.position = Vector2(clampf(x, 8.0, maxf(8.0, size.x - width - 8.0)), clampf(at.y - 20.0, 56.0, maxf(56.0, size.y - card.get_combined_minimum_size().y - 8.0)))

func _hide_compare() -> void:
	if _compare != null and is_instance_valid(_compare):
		_compare.queue_free()
	_compare = null

# --- what the pages share ------------------------------------------------------------------------

func choose_character(key: String) -> void:
	## This delver goes down next. Picking one is never more than this.
	if str(profile.get("current_character", "")) == key or not DeepProfile.unlocked_characters(profile).has(key):
		return
	DeepAudio.play("ui_confirm", {"volume": 0.8})
	profile.current_character = key
	if profile.get("characters", {}).has(key):
		profile.characters[key].erase("fresh")
	profile_changed.emit()

func step_character(direction: int) -> void:
	var owned: Array = DeepProfile.unlocked_characters(profile)
	var current: String = str(profile.get("current_character", DeepContent.starter_character()))
	if tab == "delvers" and owned.has(_roster_pick):
		current = _roster_pick
	if owned.size() < 2:
		return
	var next: String = str(owned[posmod(owned.find(current) + direction, owned.size())])
	_birth_swap = false
	_socket_sure = ""
	if tab == "delvers":
		_roster_pick = next
		if _roster_view == "sockets":
			choose_character(next)
			return
		DeepAudio.play("ui_tap")
		_render()
		return
	choose_character(next)

func edit_loadout(character_key: String, socket: int = -1, ready_skill: String = "") -> void:
	## Opens a delver's sockets. Editing a delver's loadout makes them the one going down.
	## `ready_skill`: a stone sent from the Vault, shown first in the picker on its first page.
	if _roster_view != "sockets" or tab != "delvers":
		_sockets_from = "" if tab == "delvers" else tab
	_roster_pick = character_key
	_roster_view = "sockets"
	_bench_socket = socket
	_socket_ready = ready_skill
	_birth_sure = ""
	_birth_swap = false
	if not ready_skill.is_empty():
		_pages.erase("sockets_page")
	if str(profile.get("current_character", "")) != character_key and DeepProfile.unlocked_characters(profile).has(character_key):
		profile.current_character = character_key
		if profile.get("characters", {}).has(character_key):
			profile.characters[character_key].erase("fresh")
		tab = "delvers"
		_shown_tab = ""
		profile_changed.emit()
		return
	open("delvers", true)

func sockets_way() -> Array:
	## The sockets page's way back, as [label, tip, glyph]: the tab it was opened from, or the
	## Delvers dossier (November 20, 2026).
	for entry in TABS:
		if str(entry[0]) == _sockets_from and _sockets_from != "delvers":
			return [str(entry[1]), "Back to %s (Esc)" % str(entry[1]), str(entry[2])]
	return ["Delvers", "Back to the delvers (Esc)", "person"]

func sockets_back() -> void:
	## Out of a delver's sockets, by the Back key or Escape: to the tab they were opened from
	## (Descend, the Vault, the Market), or to the Delvers dossier (November 20, 2026).
	_roster_view = "dossier"
	_bench_socket = -1
	_socket_sure = ""
	DelversPage.PresetsRow.saving = ""
	var from: String = _sockets_from
	_sockets_from = ""
	if from.is_empty() or from == tab:
		_render()
	else:
		## The page it was opened from as it was left (the Vault's collection, not its tray).
		open(from, true)

func touch() -> void:
	## A small change the player made by looking (a new stone seen, the Market opened): saved,
	## and the tab pips redrawn, without rebuilding the page.
	profile_touched.emit()
	_refresh_pips()

func when_done(reveal: Node, then: Callable) -> Callable:
	## `then`, called exactly once: by the Callable handed back (a reveal played out), or just
	## after `reveal` leaves the page, if it is let go first (Escape, another page).
	var done: Array = [false]
	var once := func() -> void:
		if done[0]:
			return
		done[0] = true
		then.call()
	reveal.tree_exiting.connect(func() -> void:
		if not done[0] and is_inside_tree():
			get_tree().create_timer(0.0).timeout.connect(once), CONNECT_ONE_SHOT)
	return once

func _refresh_pips() -> void:
	if not is_instance_valid(_bar):
		return
	if not DeepUi.phone and not legacy_shell():
		## The desk's menu draws its own badges, and the rail's status spot its line.
		for entry in TABS:
			var item: Node = _bar.get_node_or_null("Tab_" + str(entry[0]))
			if item != null and item.has_method("set_badge"):
				item.call("set_badge", int(place_status(str(entry[0])).get("badge", 0)))
		return
	var holder: Node = _rail_box if DeepUi.phone else _bar
	for entry in TABS:
		var button: Node = (holder.find_child("Tab_" + str(entry[0]), true, false) if is_instance_valid(holder) else null)
		if button == null:
			continue
		for child in button.get_children():
			if child is HomeParts.Pip:
				child.queue_free()
		var pip: Array = tab_pip(str(entry[0]))
		if not pip.is_empty():
			HomeParts.pin(button, int(pip[0]), pip[1], true)

func page(list: String) -> int:
	return int(_pages.get(list, 0))

func turn(list: String, to: int) -> void:
	_pages[list] = to
	DeepAudio.play("ui_tap", {"volume": 0.6})
	_render()

func paged(parent: Node, list: String, items: Array, per_page: int) -> Array:
	## The items of a long list that go on its current page, and the pager under them when
	## there is more than one.
	var count: int = DeepUi.pages(items.size(), per_page)
	var at: int = clampi(page(list), 0, count - 1)
	_pages[list] = at
	if count > 1:
		DeepUi.pager(parent, at, count, func(to: int) -> void: turn(list, to))
	return DeepUi.page_of(items, at, per_page)

func _cheer_purse(text: String) -> void:
	## The gold that just came in or went out, shouted over the purse as it stands now.
	var purse: Node = (_rail_box.get_node_or_null("Purse") if DeepUi.phone and is_instance_valid(_rail_box) else (_bar.find_child("Purse", true, false) if is_instance_valid(_bar) else null))
	if purse is Control:
		## Gold spent reads red, so "-170 gold" is not mistaken for a gain.
		var tone: Color = DeepUi.BAD if text.begins_with("-") else DeepUi.ACCENT
		_purse_float(purse as Control, text, tone)

func _purse_float(purse: Control, text: String, tone: Color) -> void:
	## The change floats off the purse itself (X11): beside the chip in the desk's bar, over it
	## on the phone's rail, and never down onto the page, where it landed on titles and keys.
	if _headless or not is_instance_valid(purse) or not purse.is_inside_tree():
		return
	DeepUi.pulse(purse, 1.15, 0.35)
	var rect: Rect2 = purse.get_global_rect()
	var size_px: int = 16 if DeepUi.phone else 18
	var at: Vector2
	var rise: float = 12.0
	if DeepUi.phone:
		## Just under the purse on the rail, sinking a little: laid over it, it hid the purse's own
		## number as it counted (December 5, 2026, phone_run 23).
		size_px = DeepUi.min_text()
		at = Vector2(rect.get_center().x, rect.end.y + 2.0)
		rise = -6.0
	else:
		## Under the gold, where nothing of a page stands (the seats are to its right).
		at = Vector2(rect.get_center().x, rect.end.y + 6.0)
	DeepUi.burst(self, rect.get_center() - global_position, tone, 14, 120.0, 0.5, 4.0)
	DeepUi.float_text(self, at - global_position, text, tone, size_px, rise, 1.4)

func _cheer_tab(key: String, text: String, color: Color, glyph: String) -> void:
	## Looked up by name when it lands, a frame on: the bar may have been drawn again since the
	## cheer was queued (and the button it was queued with freed), and the new bar has to be
	## laid out first.
	if not _headless and is_inside_tree():
		await get_tree().process_frame
	var button: Node = (_rail_box.find_child("Tab_" + key, true, false) if DeepUi.phone and is_instance_valid(_rail_box) else (_bar.find_child("Tab_" + key, true, false) if is_instance_valid(_bar) else null))
	if button is Control:
		if DeepUi.phone:
			## The rail is narrower than the words: floated under its tab they lay across the next
			## tab's name and the page (December 5, 2026, phone_run 23). The tab swells and bursts;
			## the words are the toast's.
			cheer_at(button as Control, "", color, glyph)
			tell(text, color, glyph)
		else:
			cheer_at(button as Control, text, color, glyph)

func cheer_at(control: Control, text: String, color: Color, _glyph: String = "") -> void:
	## A little celebration where something landed: a burst, a swell and a word (none for "").
	if _headless or not is_instance_valid(control) or not control.is_inside_tree():
		return
	DeepUi.pulse(control, 1.3, 0.45)
	var at: Vector2 = control.global_position + Vector2(control.size.x * 0.5, control.size.y + 6.0) - global_position
	DeepUi.burst(self, at, color, 26, 220.0, 0.7, 6.0)
	if text.is_empty():
		return
	var label := DeepUi.float_text(self, at, text, color, 20, -40.0, 1.5)
	label.z_index = 40

func refuse_at(control: Control, why: String) -> void:
	## A press the workshop will not take, told why: the control shakes and the reason is said in
	## the game's toast, where a silent refusal left the player guessing (November 20, 2026). `why`
	## may be a rule's lowercase fragment ("that socket shows gold, not this stone's color").
	if not _headless and control != null and is_instance_valid(control) and control.is_inside_tree():
		DeepUi.shake(control, 4.0, 0.2)
	if why.is_empty() or not tell(why, DeepUi.BAD, "cross_out"):
		DeepAudio.play("ui_deny", {"volume": 0.7})

func tell(text: String, color: Color, glyph: String = "") -> bool:
	## Says something in the game's toast (the shell's), where a float would be missed or is too
	## long to stand by a tab: what a buy replaced, a ceremony's result cut short (December 5,
	## 2026). The toast brings its own sound. False when there is no shell to say it.
	var shell: Node = get_parent()
	while shell != null and not shell.has_method("toast"):
		shell = shell.get_parent()
	if shell == null or text.is_empty():
		return false
	shell.call("toast", text, color, glyph)
	return true

func cheer(text: String, color: Color, glyph: String = "chest") -> void:
	## Said over the Vault tab once the page has been rebuilt.
	_cheer = {"text": text, "color": color, "glyph": glyph}

func enter(node: Control, delay: float = 0.0) -> void:
	if _fresh:
		DeepUi.pop_in(node, delay)

func empty(content: Control, glyph: String, heading: String, text: String, height: float = 420.0) -> void:
	var holder := DeepUi.center(content)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size.y = height
	## A slate panel under a bar of the page's color.
	var card := HomeParts.pan(holder, HomeParts.tone_of(self), 30)
	var box := DeepUi.vbox(card, 10)
	var mark := DeepUi.icon(box, glyph, 64, DeepUi.DIM)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	DeepUi.title(box, heading, 24, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	DeepUi.wrap(box, text, 14, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER, 440)
	enter(card)

func chosen_mine() -> String:
	## The mine the party is set to go down, which decides how many sockets come down filled.
	## Every run starts at the Quarry (December 2026); the lobby's mine stays it.
	var key: String = str(lobby.get("mine", ""))
	return key if not DeepContent.mine(key).is_empty() else DeepContent.starter_mine()

func member_name(id: String) -> String:
	## A member as the party sees them: their name, with their seat number when two share it.
	return str(DeepSession.shown_names(lobby).get(id, lobby.get("members", {}).get(id, {}).get("name", id)))

func member_short(member: Dictionary) -> bool:
	## Whether a member of the party cannot pay their own way down to the chosen mine.
	if not str(lobby.get("daily", "")).is_empty():
		return false
	return bool(member.get("connected", true)) and int(member.get("gold", 0)) < DeepEconomy.departure(chosen_mine(), bool(member.get("insured", false)))

func set_insured(on: bool) -> void:
	if not profile.has("outfit"):
		profile.outfit = {}
	profile.outfit.insure = on
	DeepAudio.play("ui_toggle", {"volume": 0.7})
	profile_changed.emit()

func rail_skill(record: Dictionary, index: int) -> String:
	## The skill of the stone a loadout sets in one socket, or "".
	var rail: Array = record.get("rail", [])
	return str(rail[index]) if index >= 0 and index < rail.size() and rail[index] is String else ""

func set_socket(character_key: String, index: int, skill: Variant, sound: String) -> void:
	## Sets a stone (by skill) in one socket of a loadout, or takes it out with null.
	if not DeepProfile.set_rail(profile, character_key, index, skill).is_empty():
		return
	_bench_socket = -1
	_socket_sure = ""
	if not sound.is_empty():
		DeepAudio.play(sound, {"volume": 0.7})
	profile_changed.emit()

func ask_socket(character_key: String) -> void:
	## The first press on a locked socket's price (the loadout asks Unlock / Not yet, as a variant
	## Birthstone does), or, with "", Not yet.
	_socket_sure = character_key
	_socket_asked_msec = Time.get_ticks_msec()
	_render()

func buy_socket(character_key: String) -> void:
	## Opens the delver's next socket for gold, once asked twice. The question stands where the
	## first press landed, so a double-click's second press is not the answer.
	if _socket_sure != character_key:
		ask_socket(character_key)
		return
	if Time.get_ticks_msec() - _socket_asked_msec < BIRTH_ASK_WAIT:
		return
	_socket_sure = ""
	var bought: Dictionary = DeepEconomy.unlock_socket(profile, character_key)
	if not bool(bought.get("ok", false)):
		_render()
		return
	## The purse counts the price out on its own; the socket opening is the sound.
	DeepAudio.play("unlock", {"volume": 0.8})
	profile_changed.emit()

func birth_read(character_key: String) -> String:
	## The key of the Birthstone the dossier is reading for this delver ("" is their first): the
	## one last pressed, or the one they wear. Another delver starts at the one they wear, and
	## an unlock half asked of the last is dropped.
	if _birth_of != character_key or not DeepContent.birthstone_keys(character_key).has(_birth_pick):
		_birth_of = character_key
		_birth_pick = DeepProfile.worn_birthstone(profile, character_key)
		_birth_sure = ""
	return _birth_pick

func read_birthstone(character_key: String, key: String) -> void:
	## Another of the delver's stones is read on the dossier. Nothing is bought or worn by it,
	## and an unlock waiting on its second press is called off.
	_birth_of = character_key
	_birth_pick = DeepContent.birthstone_key(character_key, key)
	_birth_sure = ""
	_draw_birthstone()

func ask_birthstone(key: String) -> void:
	## The first press on a locked stone's Unlock (the question takes the button's place), or,
	## with "", Not yet.
	_birth_sure = key
	_birth_asked_msec = Time.get_ticks_msec()
	_draw_birthstone()

func _draw_birthstone() -> void:
	## Only the dossier's Birthstone card changes with the stone being read.
	if not redraw(["birthstone"]):
		_render()

func show_birth_tab(key: String) -> void:
	## The dossier's Birthstone tab or its Memory tab ("birthstone", "memory"). An unlock waiting
	## on its second press is called off, and only that part of the page is drawn again.
	if _birth_tab == key:
		return
	_birth_tab = key
	_birth_sure = ""
	_draw_birthstone()

func buy_birthstone(character_key: String, key: String) -> void:
	## Buys one of a delver's variant Birthstones, for good. It is theirs to wear from then on;
	## buying it does not put it on. The question is drawn where the first press landed, so
	## the second press of a double-click (a double-tap) lands on its answer: that one is not
	## the second press the unlock waits for.
	if Time.get_ticks_msec() - _birth_asked_msec < BIRTH_ASK_WAIT:
		return
	_birth_sure = ""
	var bought: Dictionary = DeepEconomy.unlock_birthstone(profile, character_key, key)
	if not bool(bought.get("ok", false)):
		_draw_birthstone()
		return
	## The purse counts the price out on its own; the stone coming free is the sound. It is not
	## put on: its moment ends on the choice (K9 round 3, November 16, 2026).
	DeepAudio.play("unlock", {"volume": 0.8})
	_birth_of = character_key
	_birth_pick = key
	_birth_swap = false
	profile_changed.emit()
	## Then its moment: the stone turns on a lit sheet and its tiers light one by one, and two
	## buttons end it: Wear it (put on, as Wear on the dossier does) or Not now (kept, unworn).
	var stone: Dictionary = DeepStone.birthstone(character_key, key)
	if not _headless and not stone.is_empty():
		var who: String = str(DeepContent.character(character_key).get("name", character_key))
		var worn: String = DeepProfile.worn_birthstone(profile, character_key)
		var worn_name: String = str(DeepStone.birthstone(character_key, worn).get("name", "")) if worn != key else ""
		load("res://view/inspect/inspector.gd").stone(stone, {"reveal": true, "fanfare": {"title": "%s is unlocked" % str(stone.get("name", "Birthstone")),
			"subtitle": "%s's to wear from now on. Put it on now, or keep %s and change it on the dossier any time." % [who, worn_name if not worn_name.is_empty() else "what they wear"],
			"actions": [ {"label": "Wear it", "glyph": "check", "call": func() -> void: wear_birthstone(character_key, key)},
				## "escape": the answer Escape gives (December 5, 2026); the inspector's sheet has to
				## honour it, as it does not yet (view/inspect/inspector.gd `_holds_choice`).
				{"label": "Not now", "glyph": "cross_out", "primary": false, "tone": DeepUi.MUTED, "escape": true, "call": func() -> void: pass }]}})

func wear_birthstone(character_key: String, key: String) -> void:
	## Puts on a Birthstone the delver owns, for every run from now: saved, and the party told.
	_birth_swap = false
	if DeepProfile.worn_birthstone(profile, character_key) == key or not DeepProfile.wear_birthstone(profile, character_key, key).is_empty():
		_render()
		return
	## The stone just put on is the one the dossier reads.
	_birth_of = character_key
	_birth_pick = key
	_birth_sure = ""
	DeepAudio.play("dice_lock", {"volume": 0.7})
	profile_changed.emit()

func socket_strip(parent: Node, character_key: String, loadout: Dictionary, edge: float, labelled: bool = false, on_click: Callable = Callable(), barred: Array = [], barred_tip: String = "", swap: bool = false) -> void:
	## A delver's sockets at a glance: the stones their loadout sets, a lock on each socket
	## not yet bought, and the Birthstone at the end. With `on_click`, each socket is a button
	## that is handed its index. A socket in `barred` keeps its stone home (Narrow Shaft): the
	## stone is dimmed under a red cross, and `barred_tip` says why. With `swap`, a press on the
	## Birthstone hangs the delver's three under it to put on another (HomeParts.swap_tile).
	var sockets: Array = DeepContent.character(character_key).get("sockets", [])
	for index in range(sockets.size()):
		var socket_color: String = str(sockets[index])
		var set_stone: Variant = loadout.rail[index] if index < loadout.rail.size() else null
		var locked: bool = not DeepProfile.fillable_socket(profile, character_key, index)
		var holder: Control = parent
		if labelled:
			holder = DeepUi.vbox(parent, 3)
			(holder as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		var slot: Control = kit_socket(holder, socket_color, set_stone if set_stone is Dictionary else {}, edge, locked)
		if barred.has(index) and set_stone is Dictionary:
			bar_socket(slot, edge, barred_tip)
		if on_click.is_valid():
			var at: int = index
			slot.mouse_filter = Control.MOUSE_FILTER_STOP
			slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			slot.tooltip_text = (slot.tooltip_text + "\n" if not slot.tooltip_text.is_empty() else "") + "Click to change it"
			DeepUi.juice(slot, 1.08)
			slot.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					DeepAudio.play("ui_tap")
					on_click.call(at))
		if labelled:
			DeepUi.label(holder, "Locked" if locked else DeepContent.socket_name(socket_color), 11, DeepUi.DIM if locked else DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var birthstone: Dictionary = DeepStone.birthstone(character_key, DeepProfile.worn_birthstone(profile, character_key))
	if birthstone.is_empty():
		return
	var birth_holder: Control = parent
	if labelled:
		birth_holder = DeepUi.vbox(parent, 3)
		(birth_holder as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	var birth_slot: Control = kit_socket(birth_holder, "BIRTHSTONE", birthstone, edge)
	if swap:
		HomeParts.swap_tile(self, birth_slot, character_key)
		DeepUi.juice(birth_slot, 1.08)
	if labelled:
		DeepUi.label(birth_holder, "Birthstone", 11, HomeParts.birth_name_tone(birthstone), HORIZONTAL_ALIGNMENT_CENTER)

func bar_socket(slot: Control, edge: float, tip: String) -> void:
	## A stone that stays home this run: dimmed, under a red cross that says why.
	for child in slot.get_children():
		(child as CanvasItem).modulate = Color(1, 1, 1, 0.4)
	var cross := DeepUi.icon(slot, "cross_out", edge * 0.7, DeepUi.BAD)
	cross.name = "Barred"
	cross.position = Vector2.ONE * edge * 0.15
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not tip.is_empty():
		slot.tooltip_text = tip + ("\n" + slot.tooltip_text if not slot.tooltip_text.is_empty() else "")

func kit_socket(parent: Node, socket_color: String, stone: Dictionary, edge: float = 40.0, locked: bool = false) -> Control:
	## One socket of the loadout at a glance: its ring, and the stone in it if there is one,
	## or a lock if only the mine fills it.
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(edge, edge)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(slot)
	var ring := SocketRing.new(socket_color, stone.is_empty())
	if socket_color == "BIRTHSTONE":
		ring.birth_tint = HomeParts.birth_tone(stone)
	elif not stone.is_empty():
		ring.shown = 1
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(ring)
	if locked:
		ring.modulate = Color(1, 1, 1, 0.45)
		slot.tooltip_text = MINE_SOCKET
		var lock := DeepUi.icon(slot, "lock", edge * 0.42, DeepUi.MUTED, MINE_SOCKET)
		lock.position = Vector2.ONE * edge * 0.29
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return slot
	if stone.is_empty():
		slot.tooltip_text = "Empty %s socket" % DeepContent.socket_name(socket_color)
		return slot
	var thumb := StoneCard.mini(slot, stone, edge * 0.75, DeepStone.name(stone) if socket_color != "BIRTHSTONE" else "%s, the Birthstone" % str(stone.get("name", "")))
	thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(edge * 0.125))
	thumb.mouse_filter = Control.MOUSE_FILTER_PASS
	return slot

func wire(control: Control, data: Dictionary, preview: Callable, accepts: Callable, drop: Callable, ring: Control = null, why: Callable = Callable()) -> void:
	## Make a control something that can be dragged (when `data` is given) and something that
	## can be dropped on (when `accepts` is given), the way the run's bench does. `why`, handed
	## what is dragged, says why it is not taken ("" for nothing to say): such a drop lands and
	## is refused out loud (`refuse_at`), where it was silently let fall (November 20, 2026).
	## What lights as a drag starts is still only what `accepts`.
	var drag_func: Callable = Callable()
	if not data.is_empty():
		drag_func = func(_at: Vector2) -> Variant:
			var shown: Control = preview.call()
			shown.modulate = Color(1, 1, 1, 0.85)
			control.set_drag_preview(DeepUi.held(shown))
			DeepAudio.play("die_pick", {"gap": 0.0, "volume": 0.7})
			return data
	var can_func: Callable = Callable()
	var drop_func: Callable = Callable()
	if accepts.is_valid():
		var refusal := func(incoming: Variant) -> String: return str(why.call(incoming)) if why.is_valid() and incoming is Dictionary else ""
		can_func = func(_at: Vector2, incoming: Variant) -> bool: return incoming is Dictionary and (bool(accepts.call(incoming)) or not refusal.call(incoming).is_empty())
		drop_func = func(_at: Vector2, incoming: Variant) -> void:
			if bool(accepts.call(incoming)):
				drop.call(incoming)
			else:
				refuse_at(control, refusal.call(incoming))
		_targets.append({"node": control, "accepts": accepts, "ring": ring})
	control.set_drag_forwarding(drag_func, can_func, drop_func)

func faces_row(parent: Node, die: Dictionary, edge: float) -> HBoxContainer:
	var row := DeepUi.hbox(parent, 2)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var tone: Color = DiceIcons.die_palette(die).body
	for f in die.get("faces", []):
		row.add_child(DiceIcons.face(edge, int(f.value), tone if str(f.kind) == "plain" else DiceIcons.face_kind_tint(str(f.kind)), str(die.get("shape", "D6")), false, DiceIcons.face_text(int(f.value), str(f.kind))))
	return row

func tile_mark(tile: PanelContainer, glyph: String, tone: Color, tip: String) -> void:
	## A small mark in a corner of a stone's tile. The tile's content is lifted into a layer
	## the first time, so marks can sit over it without the container laying them out.
	var layer: Control = tile.get_meta("mark_layer") if tile.has_meta("mark_layer") else null
	if layer == null:
		var tile_content := tile.get_child(0) as Control
		tile.remove_child(tile_content)
		layer = Control.new()
		layer.custom_minimum_size = tile_content.get_combined_minimum_size()
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(layer)
		## Back where the content was, under the carat, Cut and Clarity laid over the picture:
		## added last, it would draw the picture on top of them.
		tile.move_child(layer, 0)
		tile_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.add_child(tile_content)
		tile.set_meta("mark_layer", layer)
	## Marks line up from the top-right corner leftwards: the top-left one holds the carat.
	var slot: int = int(layer.get_meta("marks", 0))
	layer.set_meta("marks", slot + 1)
	var mark := DeepUi.icon(layer, glyph, 16, tone, tip)
	mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mark.offset_left = -22 - slot * 18
	mark.offset_right = -6 - slot * 18
	mark.offset_top = 4
	mark.offset_bottom = 20
	mark.mouse_filter = Control.MOUSE_FILTER_PASS
