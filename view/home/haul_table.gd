extends VBoxContainer
## Coming home: the whole haul on one table (review page A3kZBgNsSHBe45J16ukSkd, every card
## approved November 13, 2026; docs/GOLD.md "Coming home").
##
## Every stone the run brought up lies on the table at once, in its rock: the stones read down
## the mine first, the raw ones by size, the Geodes last. One press of Crack all pays every fee
## (the purse covering what it can, the biggest stones first) and the rocks split one after
## another, the worst first so the best land last, light of the grade's color leaking out a beat
## before each gem shows, its grade stamped on, the notes climbing as the cascade runs. The
## Geodes crack after the stones, one at a time and struck by hand (the finale). Then the few
## stones worth a moment get the spotlight, the best last; the table slides into groups and every
## stone wears a suggested fate (DeepProfile.suggest_fates): into the vault, in place of yours,
## or sold. A stone that fills a commission wears its gold flag, and is paid whatever its fate.
## The table is the last page (option HA, December 7, 2026: the Turn in fate, the Settle press
## and the report page are gone): the panel shows the haul's summary (the best find, what comes
## of the rest, the commissions, the vault filling, any record set) until a stone is pressed,
## whose fates (or 1 to 4 on the pane) change it; a fate that would give up the finer stone turns
## red, and the bar says so. Into the workshop settles the lot: gold arcs into the purse, kept
## stones fly to the vault, a seal goes on each stone a commission paid for, and the workshop
## opens.
##
## The same table, without the hold on the workshop, is the vault's Unappraised view.

const GemView = preload("res://view/gems/gem_view.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const Geode = preload("res://view/gems/geode.gd")
const Spotlight = preload("res://view/gems/spotlight.gd")
const Appraisal = preload("res://view/gems/appraisal.gd")
const Inspector = preload("res://view/inspect/inspector.gd")
const Tips = preload("res://view/ui/tips.gd")
const Swipe = preload("res://view/ui/swipe.gd")
const HomeParts = preload("res://view/home/home_parts.gd")

signal _finale_over

## Stones a page: the desk shows up to twelve at once in the working area (the Poster shell,
## November 27, 2026: the table's half of the page is 748 wide), the phone eighteen.
const PAGE_DESK: int = 12
const PAGE_PHONE: int = 18
## The pane beside the grid, in pixels on the desk and points on the phone.
const PANE_DESK: float = 420.0
const PANE_PHONE: float = 222.0
## Spotlights a haul gives at most (C4): the best always among them.
const SPOTLIGHTS: int = 4
## The fates in the order the pane lists them; their mark, words and tone.
const FATE_ORDER: Array = ["vault", "replace", "sell", "rough"]

var home: Control
## Coming home (the workshop waits on the table) or the vault's Unappraised view.
var holding: bool = true
## "laid", "cracking", "fates" or "settling".
var phase: String = "laid"
var stones: Array = []
var order: Array = []
## What each card shows: a sealed copy until the card has been cracked on screen.
var shown: Dictionary = {}
## Each Geode's recipe, kept from before it was read, for its finale.
var recipes: Dictionary = {}
var fates: Dictionary = {}
var rough: Array = []
var focus: String = ""
var page: int = 0
## What settling the table as it stands comes to (`_preview`), kept until a fate changes.
var _preview_cache: Dictionary = {}
## Into the workshop has been pressed and the table let go: it is not left twice.
var _finished: bool = false
var _cards: Dictionary = {}
var _grid: Grid = null
var _pane: VBoxContainer = null
var _bar: HBoxContainer = null
## The desk's actions row under the pane, on the color panel: the one green action (Crack all,
## Settle the haul) and its sum. On the phone the green action stays on the bar.
var _act: HBoxContainer = null
var _head: HBoxContainer = null
var _menu: Control = null
var _busy: bool = false
var _fast: bool = false
var _instant: bool = false
var _revealed: Dictionary = {}
## The press opened only Geodes, so the bar says Cracking rather than Appraising (card N2).
var _geodes_only: bool = false
## The keeps a player's choice pushed off, by the stone chosen: [[id, fate], ...].
var _pushed: Dictionary = {}

static func fate_look(fate: String) -> Array:
	## [glyph, words, short words, tone] for a fate.
	match fate:
		"vault": return ["chest", "Into the vault", "Vault", DeepUi.GOOD]
		"replace": return ["chest", "Replace yours", "Keep", DeepUi.GOOD]
		"sell": return ["scales", "Sell", "Sell", DeepUi.TRADE]
		"rough": return ["scales", "Sell rough", "Rough", DeepUi.TRADE]
	return ["check", fate.capitalize(), fate.capitalize(), DeepUi.MUTED]

func _init(owner: Control = null, coming_home: bool = true) -> void:
	home = owner
	holding = coming_home
	name = "HaulTable"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", int(DeepUi.pt(6)) if DeepUi.phone else 12)
	_instant = DeepUi.headless()

func profile() -> Dictionary:
	return home.profile

# --- the table's state ---------------------------------------------------------------------------

func sync() -> void:
	## Called on every draw of the page: the table is kept between draws (home.kept), and only
	## reloads when the tray has changed under it while nothing is playing.
	_seat()
	if _busy:
		return
	var tray: Array = profile().get("tray", [])
	if tray.is_empty():
		## Nothing left on the table coming home (an older save stopped on the report page that
		## is gone now): the workshop opens.
		if holding and phase != "settling":
			call_deferred("finish")
		elif get_child_count() == 0:
			_build()
		return
	var ids: Array = tray.map(func(s: Dictionary) -> String: return str(s.get("id", "")))
	ids.sort()
	var have: Array = stones.map(func(s: Dictionary) -> String: return str(s.get("id", "")))
	have.sort()
	if ids != have or get_child_count() == 0:
		reload()

func _seat() -> void:
	## On the desk the table stands in the shell's two areas (SHELL.md), coming home and in the
	## Vault's Unappraised view alike: wherever the page put it, it moves to a seat on the color
	## panel that runs on under the working area, the pane (the stone looked at) over the panel's
	## field and the cards over the working area. The panel takes the color of the stone looked at.
	if DeepUi.phone or home == null or not home.has_method("areas") or not is_inside_tree():
		return
	var parent: Node = get_parent()
	if parent != null and str(parent.name) == "HaulSeat" and is_instance_valid(parent) and (parent as Node).is_inside_tree() and home.get("_split"):
		return
	var areas: Dictionary = home.areas(pane_tone())
	var panel: Control = areas.panel
	var work: Control = areas.work
	var box: Rect2 = areas.panel_box
	var seat := Control.new()
	seat.name = "HaulSeat"
	seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(seat)
	seat.position = box.position
	seat.size = Vector2(work.position.x + (areas.work_box as Rect2).end.x - panel.position.x - box.position.x, box.size.y)
	if parent != null:
		parent.remove_child(self)
	seat.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func pane_tone() -> Color:
	## The panel's color: the stone looked at in its own color (a Geode in its rock's), else the
	## table's own (the accent coming home, the Vault's violet on its Unappraised view).
	var stone: Dictionary = _stone(focus)
	if stone.is_empty():
		return _tone()
	if DeepStone.is_geode(stone):
		return Geode.theme_tone(stone.geode)
	return DeepUi.family(DeepStone.color(stone)).field

func reload() -> void:
	## The table drawn from the tray as it is now: unread stones put it before the crack, a tray
	## of known stones straight at its fates.
	stones = profile().get("tray", []).duplicate()
	rough = rough.filter(func(id: String) -> bool: return stones.any(func(s: Dictionary) -> bool: return str(s.id) == id and not bool(s.get("appraised", false))))
	if not profile().has("haul"):
		profile().haul = {"fees": 0, "purse": int(profile().get("gold", 0)), "vault": profile().get("vault", {}).size()}
	shown = {}
	for stone in stones:
		shown[str(stone.id)] = stone.duplicate(true)
		_warm(stone)
	var waiting: bool = stones.any(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)) and not rough.has(str(s.id)))
	phase = "laid" if waiting else "fates"
	if phase == "fates":
		_suggest()
		order = _grouped()
	else:
		order = _laid()
	page = 0
	## At its fates the panel opens on the haul's summary (option HA); before the crack, on a stone.
	if phase == "fates":
		focus = focus if order.has(focus) else ""
	elif focus.is_empty() or not order.has(focus):
		focus = order[0] if not order.is_empty() else ""
	_preview_cache = {}
	_build()

func _warm(stone: Dictionary) -> void:
	## The read stone's picture taken now, so a card cracked a moment later shows it at once.
	if Thumbs.headless() or bool(stone.get("appraised", false)) or DeepStone.is_geode(stone):
		return
	var known: Dictionary = stone.duplicate(true)
	known.appraised = true
	known.inclusions_revealed = true
	Thumbs.request(Thumbs.gem_key(known), "gem", {"stone": known}, func(_texture: Texture2D) -> void: pass)

func _stone(id: String) -> Dictionary:
	for stone in stones:
		if str(stone.get("id", "")) == id:
			return stone
	return {}

func _known(id: String) -> bool:
	return bool(_stone(id).get("appraised", false))

func _laid() -> Array:
	## Before the crack: stones read down the mine first (the finest first), the raw ones by
	## size, the Geodes last.
	var read: Array = stones.filter(func(s: Dictionary) -> bool: return bool(s.get("appraised", false)))
	var raw: Array = stones.filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)) and not DeepStone.is_geode(s))
	var geodes: Array = stones.filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)) and DeepStone.is_geode(s))
	read.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return DeepProfile.better_stone(a, b))
	raw.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("carat", 1)) > int(b.get("carat", 1)))
	return (read + raw + geodes).map(func(s: Dictionary) -> String: return str(s.id))

func _best_id() -> String:
	var best: Dictionary = {}
	for stone in stones:
		if bool(stone.get("appraised", false)) and DeepProfile.better_stone(stone, best):
			best = stone
	return str(best.get("id", ""))

func _grouped() -> Array:
	## After the crack: the best of the haul first, then what goes into the vault, the upgrades,
	## the sales, and anything sold rough; the finest first in each.
	var best: String = _best_id()
	var rank := func(s: Dictionary) -> int:
		if str(s.id) == best:
			return 0
		return 1 + FATE_ORDER.find(str(fates.get(str(s.id), "sell")))
	var list: Array = stones.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = rank.call(a)
		var rb: int = rank.call(b)
		if ra != rb:
			return ra < rb
		return DeepProfile.better_stone(a, b) if bool(a.get("appraised", false)) and bool(b.get("appraised", false)) else DeepStone.rough_value(a) > DeepStone.rough_value(b))
	return list.map(func(s: Dictionary) -> String: return str(s.id))

func _suggest() -> void:
	var suggested: Dictionary = DeepProfile.suggest_fates(profile(), stones)
	for id in rough:
		suggested[id] = "rough"
	fates = DeepProfile.normalize_fates(profile(), stones, suggested)
	_preview_cache = {}

func _claims() -> Dictionary:
	## Which read stone of the haul fills which open commission ({id: commission}): each is paid
	## when the haul is settled, whatever becomes of the stone.
	return DeepEconomy.haul_commissions(profile(), stones.filter(func(s: Dictionary) -> bool: return bool(s.get("appraised", false))))

func _claim_paid(id: String) -> int:
	var claim: Dictionary = _claims().get(id, {})
	return DeepEconomy.payout(claim) if not claim.is_empty() else 0

func set_fate(id: String, fate: String) -> void:
	## The player's own fate for a stone; the rest are held to what can happen around it.
	var stone: Dictionary = _stone(id)
	if phase != "fates" or stone.is_empty() or not DeepProfile.fates_for(profile(), stone, stones).has(fate):
		return
	var before: Dictionary = fates.duplicate()
	fates[id] = fate
	## A stone that pushed another of its skill off the keep, let go again, gives it back.
	if not fate in ["vault", "replace"]:
		for entry in _pushed.get(id, []):
			if str(fates.get(str(entry[0]), "")) == "sell":
				fates[str(entry[0])] = str(entry[1])
		_pushed.erase(id)
	fates = DeepProfile.normalize_fates(profile(), stones, fates, id)
	_preview_cache = {}
	var pushed: Array = []
	for other in before:
		if str(other) != id and str(before[other]) in ["vault", "replace"] and not str(fates.get(other, "")) in ["vault", "replace"]:
			pushed.append([str(other), str(before[other])])
	if not pushed.is_empty():
		_pushed[id] = pushed
	DeepAudio.play("ui_toggle", {"volume": 0.7})
	_refresh_fates()
	_fill_pane()
	_fill_bar()

func _fate_again(fate: String) -> void:
	## The chosen fate clicked again: it stays, and the button says so with a nod.
	DeepAudio.play("ui_tap", {"volume": 0.5})
	var button: Node = _pane.find_child("Fate_" + fate, true, false) if _pane != null and is_instance_valid(_pane) else null
	if button is Control and (button as Control).is_inside_tree() and not DeepUi.headless():
		DeepUi.pulse(button, 1.08, 0.25)

func toggle_rough(id: String) -> void:
	## Before the crack: a raw stone set aside to be sold as it is, or taken back to be read.
	if phase != "laid" or _known(id):
		return
	if rough.has(id):
		rough.erase(id)
	else:
		rough.append(id)
	DeepAudio.play("ui_toggle", {"volume": 0.7})
	var card: Card = _cards.get(id, null)
	if card != null:
		card.set_rough(rough.has(id), DeepStone.rough_value(_stone(id)))
	_fill_pane()
	_fill_bar()

# --- drawing ----------------------------------------------------------------------------------------

func _build() -> void:
	_close_menu()
	DeepUi.clear(self)
	_cards = {}
	_grid = null
	if stones.is_empty():
		return
	_act = null
	if not DeepUi.phone:
		_build_desk()
		_fill_grid()
		_fill_pane()
		_fill_bar()
		return
	var columns := DeepUi.hbox(self, int(DeepUi.pt(6)) if DeepUi.phone else 14)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	## The Facet look: the table's two panels are slate under a bar of its page's color (the
	## accent coming home, the Vault's violet on its Unappraised view).
	var left := DeepUi.plate(columns, _tone(), DeepUi.pt(5), DeepUi.pt(4))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var left_box := DeepUi.vbox(left, int(DeepUi.pt(3)) if DeepUi.phone else 8)
	_head = DeepUi.hbox(left_box, int(DeepUi.pt(5)) if DeepUi.phone else 10)
	_grid = Grid.new()
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.add_child(_grid)
	_floor_back(_grid)
	if DeepUi.phone:
		Swipe.attach(_grid, func(way: int) -> void: turn_page(page + way), self)
	var right := DeepUi.plate(columns, _tone(), DeepUi.pt(6), DeepUi.pt(4))
	right.custom_minimum_size.x = DeepUi.pt(PANE_PHONE) if DeepUi.phone else PANE_DESK
	_pane = DeepUi.vbox(right, int(DeepUi.pt(3)) if DeepUi.phone else 10)
	_pane.name = "HaulPane"
	## The settling bar: a plate of ink, no outline, no bar.
	var foot := HomeParts.pan(self, Color(0, 0, 0, 0), int(DeepUi.pt(4)) if DeepUi.phone else 10, DeepUi.INK)
	foot.name = "SettleBar"
	_bar = DeepUi.hbox(foot, int(DeepUi.pt(5)) if DeepUi.phone else 10)
	_bar.custom_minimum_size.y = DeepUi.pt(44) if DeepUi.phone else 48.0
	_fill_grid()
	_fill_pane()
	_fill_bar()

## The desk's seat (`_seat`): the pane is the panel's width, the cards stand right of it where the
## working area begins (the panel's box ends at canvas 790, the working area starts at 828).
const SEAT_PANE: float = 644.0
const SEAT_GAP: float = 38.0

func _build_desk() -> void:
	## The Poster table: on the color panel the stone looked at (its name large, the jeweller's
	## words, the stone on its faceted plate, an ink card of what it is, its fates) and under it the
	## one green action; in the working area the haul's head, its cards, and the bar of counts.
	var columns := DeepUi.hbox(self, int(SEAT_GAP))
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pane_column := DeepUi.vbox(columns, 14)
	pane_column.custom_minimum_size.x = SEAT_PANE
	pane_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pane = DeepUi.vbox(pane_column, 12)
	_pane.name = "HaulPane"
	_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_act = DeepUi.hbox(pane_column, 14)
	_act.name = "HaulActions"
	_act.custom_minimum_size.y = 84
	## The green action on an ink plate, as on every panel: the panel takes the stone's color.
	if home != null and home.has_method("ink_under_go"):
		home.ink_under_go(_act)
	var grid_column := DeepUi.vbox(columns, 10)
	grid_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head = DeepUi.hbox(grid_column, 10)
	_head.custom_minimum_size.y = 40
	_grid = Grid.new()
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_column.add_child(_grid)
	_floor_back(_grid)
	var foot := PanelContainer.new()
	foot.name = "SettleBar"
	var style := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, 8.0, 0.0)
	style.content_margin_left = 16
	style.content_margin_right = 16
	foot.add_theme_stylebox_override("panel", style)
	grid_column.add_child(foot)
	_bar = DeepUi.hbox(foot, 10)
	_bar.custom_minimum_size.y = 48

func _floor_back(grid: Control) -> void:
	## A press on the table's floor, between the cards, gives the panel back to the summary.
	grid.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and phase == "fates" and not focus.is_empty():
			focus_on(""))

func _per_page() -> int:
	return PAGE_PHONE if DeepUi.phone else PAGE_DESK

func _tone() -> Color:
	## The table's color: the accent coming home, the Vault's own on its Unappraised view.
	return DeepUi.ACCENT if holding else HomeParts.page_tone("vault")

func pages() -> int:
	return DeepUi.pages(order.size(), _per_page())

func turn_page(to: int) -> void:
	var at: int = clampi(to, 0, pages() - 1)
	if at == page:
		return
	page = at
	DeepAudio.play("ui_tap", {"volume": 0.6})
	_fill_grid()

func _fill_head() -> void:
	DeepUi.clear(_head)
	var size: int = 12 if DeepUi.phone else 15
	## The table's name in small capitals of the display face, no rule after it (the panel's bar is the rule).
	HomeParts.block_head(_head, "bag", ("The haul · %d" % stones.size()) if DeepUi.phone else "The haul · %s" % DeepUi.plural(stones.size(), "stone"), DeepUi.ACCENT, size).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if not DeepUi.phone:
		var chips := DeepUi.hbox(_head, 6)
		for entry in _head_counts():
			DeepUi.pill(chips, str(entry[0]), str(entry[1]), entry[2], 12)
	DeepUi.spacer(_head)
	if pages() > 1:
		DeepUi.pager(_head, page, pages(), turn_page, 12 if DeepUi.phone else 13)

func _fates_later() -> String:
	## Why a read stone's pane shows no keep or sell yet: what is still to crack (December 5, 2026:
	## the phone said nothing, and the desk only "once the rest are cracked").
	var raw: int = stones.filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)) and not DeepStone.is_geode(s) and not rough.has(str(s.get("id", "")))).size()
	var geodes: int = stones.filter(func(s: Dictionary) -> bool: return DeepStone.is_geode(s) and not rough.has(str(s.get("id", "")))).size()
	## A raw stone is appraised and a Geode cracked: one word for appraising everywhere (card N2,
	## owner, December 6, 2026), a Geode's own word kept for the rock it is.
	var parts: Array = []
	if raw > 0:
		parts.append("appraise the raw stone" if raw == 1 else "appraise the %d raw stones" % raw)
	if geodes > 0:
		parts.append("crack the Geode" if geodes == 1 else "crack the %d Geodes" % geodes)
	if parts.is_empty():
		return "Its fate is set once the rest are appraised."
	var said: String = " and ".join(parts)
	return "%s first: then you choose what becomes of it." % (said.substr(0, 1).to_upper() + said.substr(1))

func _head_counts() -> Array:
	## What the grid's head counts: before the crack what there is to read, after it what is
	## coming of it.
	var out: Array = []
	if phase in ["laid", "cracking"]:
		var raw: int = stones.filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)) and not DeepStone.is_geode(s)).size()
		var geodes: int = stones.filter(func(s: Dictionary) -> bool: return DeepStone.is_geode(s)).size()
		var read: int = stones.size() - raw - geodes
		if raw > 0:
			out.append(["loupe", "%d raw" % raw, DeepUi.MUTED])
		if geodes > 0:
			out.append(["geode", DeepUi.plural(geodes, "Geode"), DeepUi.ACCENT])
		if read > 0:
			out.append(["eye", "%d appraised in the mine" % read, DeepUi.INFO])
		return out
	var counts: Dictionary = {}
	for id in fates:
		counts[str(fates[id])] = int(counts.get(str(fates[id]), 0)) + 1
	if int(counts.get("vault", 0)) > 0:
		out.append(["star", "%d new" % int(counts.vault), StoneCard.PIP_NEW])
	if int(counts.get("replace", 0)) > 0:
		out.append(["rise", DeepUi.plural(int(counts.replace), "upgrade"), DeepUi.GOOD])
	return out

func _fill_grid() -> void:
	if _grid == null:
		return
	_fill_head()
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_cards = {}
	var on_page: Array = DeepUi.page_of(order, page, _per_page())
	_grid.shape(on_page.size())
	var list: Array = []
	for id in on_page:
		var card := Card.new(self, str(id), _grid.compact())
		_grid.add_child(card)
		_cards[str(id)] = card
		list.append(card)
		_dress(card)
	_grid.cards = list
	_grid.place(false)

func _dress(card: Card) -> void:
	## A card as the table stands: its stone (sealed until it has been cracked on screen), its
	## grade once read, its verdict and fate once the fates are out.
	var id: String = card.id
	var stone: Dictionary = _stone(id)
	var open: bool = bool(stone.get("appraised", false)) and (phase == "fates" or _revealed.has(id) or bool(shown.get(id, {}).get("appraised", false)))
	card.show_stone(stone if open else shown.get(id, stone), open)
	card.set_focus(id == focus)
	if open:
		card.set_grade(true)
		card.set_wanted(_claim_paid(id))
	if phase == "fates":
		_dress_fate(card)
	elif rough.has(id):
		card.set_rough(true, DeepStone.rough_value(stone))
	elif bool(shown.get(id, {}).get("appraised", false)):
		card.set_ribbon("eye", "Appraised in the mine", DeepUi.MUTED)

func _verdict(stone: Dictionary) -> Array:
	## [glyph, words, tone] a card's ribbon says of its stone.
	var id: String = str(stone.get("id", ""))
	if not bool(stone.get("appraised", false)):
		return ["scales", "Not appraised", DeepUi.MUTED]
	if id == _best_id() and stones.size() > 1:
		return ["crown", "Best of haul", DeepUi.ACCENT_HI]
	var kept: Dictionary = DeepProfile.owned(profile(), str(stone.get("skill", "")))
	var fate: String = str(fates.get(id, ""))
	if kept.is_empty():
		return ["star", "New skill", StoneCard.PIP_NEW] if fate == "vault" else ["copy", "Another in this haul", DeepUi.MUTED]
	var found: int = int(DeepStone.grade(stone).score)
	var theirs: int = int(DeepStone.grade(kept).score)
	if DeepProfile.better_stone(stone, kept):
		return ["rise", "Upgrade +%d" % (found - theirs) if found > theirs else "Upgrade", DeepUi.GOOD]
	if absi(found - theirs) <= 2:
		return ["scales", "Close call", Color("f0b35a")]
	return ["chest", "Yours: %d" % theirs, DeepUi.DIM]

func _dress_fate(card: Card) -> void:
	var stone: Dictionary = _stone(card.id)
	card.set_wanted(_claim_paid(card.id))
	var said: Array = _verdict(stone)
	card.set_ribbon(str(said[0]), str(said[1]), said[2])
	var fate: String = str(fates.get(card.id, ""))
	if fate.is_empty():
		card.clear_fate()
		return
	var look: Array = fate_look(fate)
	var price: int = _price(stone, fate)
	var risky: bool = bool(_costly().get(card.id, false))
	card.set_fate(str(look[0]), str(look[1]), str(look[2]), price, look[3], risky)

func _price(stone: Dictionary, fate: String) -> int:
	## What a fate pays: a sale its worth, a rough sale its size's price.
	match fate:
		"sell":
			return DeepStone.value(stone)
		"rough":
			return DeepStone.rough_value(stone)
	return -1

func _costly() -> Dictionary:
	return DeepProfile.costly_fates(profile(), stones, fates)

func _refresh_fates() -> void:
	for id in _cards:
		_dress_fate(_cards[id])
	if _head != null:
		_fill_head()

func focus_on(id: String) -> void:
	## A card pressed: the panel shows its stone. Once the haul is read, the card already shown
	## pressed again (or the table's floor, Escape, or The haul) gives the panel back to the
	## haul's summary.
	if phase == "fates" and (id == focus or id.is_empty()):
		if focus.is_empty():
			return
		id = ""
	elif id == focus or _stone(id).is_empty():
		return
	focus = id
	for key in _cards:
		(_cards[key] as Card).set_focus(key == id)
	DeepAudio.play("ui_tap", {"volume": 0.5, "gap": 0.04})
	_fill_pane()
	if phase == "fates":
		_fill_bar()

# --- the pane: the stone pointed at ------------------------------------------------------------------

func _fill_pane() -> void:
	if _pane == null or not is_instance_valid(_pane):
		return
	DeepUi.clear(_pane)
	var stone: Dictionary = _stone(focus)
	if not DeepUi.phone:
		if home != null and home.has_method("set_tone") and is_inside_tree():
			home.set_tone(pane_tone())
		if stone.is_empty() and phase in ["fates", "settling"]:
			_summary_desk()
			return
		_pane_desk(stone)
		return
	if stone.is_empty():
		if phase in ["fates", "settling"]:
			_summary_phone()
		return
	var open: bool = bool(stone.get("appraised", false)) and (phase == "fates" or _revealed.has(focus) or bool(shown.get(focus, {}).get("appraised", false)))
	if open:
		_pane_known(stone)
	else:
		_pane_raw(shown.get(focus, stone))

static func _fit_px(text: String, room: float, most: int) -> int:
	## A display name's size, stepped down until its leaning capitals fit `room`.
	var face: Font = DeepUi.display_font()
	var px: int = most
	while px > 40 and face.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(px)).x * 1.04 + float(px) * 0.3 > room:
		px -= 4
	return px

func _pane_desk(stone: Dictionary) -> void:
	## The pane on the desk, on the color panel (the Vault's shape): the name large, the jeweller's
	## words on a strip, the stone on its faceted plate beside an ink card of what it is, then an
	## ink card of how it weighs against yours and what happens to it. With nothing looked at, the
	## haul's count and what is left to do.
	var fam: Dictionary = DeepUi.family(pane_tone())
	if stone.is_empty():
		DeepUi.facet_name(_pane, "The haul", _fit_px("The haul", SEAT_PANE, 120), DeepUi.PAPER, DeepUi.INK)
		DeepUi.title_strip(_pane, "%s on the table" % DeepUi.plural(stones.size(), "stone"), 32)
		var card := DeepUi.plate(_pane, fam.field, 22.0)
		var box := DeepUi.vbox(card, 8)
		for entry in _head_counts():
			DeepUi.stat(box, str(entry[0]), str(entry[1]), entry[2], 18)
		DeepUi.wrap(box, "Point at a stone to see it here.", 16, DeepUi.MUTED)
		return
	var open: bool = bool(stone.get("appraised", false)) and (phase == "fates" or _revealed.has(focus) or bool(shown.get(focus, {}).get("appraised", false)))
	var seen: Dictionary = stone if open else shown.get(focus, stone)
	var geode: bool = DeepStone.is_geode(seen)
	var title: String = DeepUi.skill_name(stone) if open else (DeepStone.raw_name(seen) if geode else DeepStone.raw_name(seen))
	var named := DeepUi.facet_name(_pane, title, _fit_px(title, SEAT_PANE, 88), DeepUi.PAPER, DeepUi.INK)
	named.name = "HaulName"
	named.clip_text = true
	var strip: String
	if open:
		strip = "%s %s %d-carat" % [DeepContent.cut_name(int(stone.get("cut", 0))), DeepContent.clarity_name(int(stone.get("clarity", 0))), int(stone.get("carat", 1))]
	elif geode:
		strip = "A Geode · it cracks last"
	else:
		var span: String = str(DeepStone.size_class(int(seen.get("carat", 1))).range)
		strip = "In its rock · %s" % span
	DeepUi.title_strip(_pane, strip, 30)
	var row := DeepUi.hbox(_pane, 22)
	var plate: Control = load("res://view/home/vault_page.gd").Facets.new(fam.shadow)
	plate.custom_minimum_size = Vector2(236, 236)
	row.add_child(plate)
	var thumb := Thumbs.GemThumb.new(seen, 170.0)
	thumb.position = Vector2((236.0 - 170.0) * 0.5, 28)
	thumb.size = Vector2(170, 170)
	plate.add_child(thumb)
	var card := DeepUi.plate(row, fam.field, 20.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := DeepUi.vbox(card, 8)
	if open:
		var tags := DeepUi.hbox(box, 8)
		StoneCard.rarity_tag(tags, str(DeepStone.skill_of(stone).get("rarity", "COMMON")), 14, false)
		var grade: Dictionary = DeepStone.grade(stone)
		DeepUi.pill(tags, "star", "%d %s" % [int(grade.score), str(DeepStone.TIER_NAMES.get(str(grade.tier), grade.tier))], DeepUi.tier_color(str(grade.tier)), 14, "Grade %d of 100" % int(grade.score))
		DeepUi.effect_text(box, DeepStone.text(stone), 16, DeepUi.PAPER, true, 330.0)
		var said: Array = _verdict_line(stone)
		var verdict := DeepUi.stat(box, str(said[1]), str(said[2]), said[0], 15)
		_wrap_stat(verdict, 300.0)
		if not str(said[3]).is_empty():
			DeepUi.wrap(box, str(said[3]), 14, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 330.0)
		_commission_line(box, stone, 15)
		var inside: Array = stone.get("inclusions", [])
		if not inside.is_empty():
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 6)
			flow.add_theme_constant_override("v_separation", 4)
			box.add_child(flow)
			for key in inside:
				var inclusion: Dictionary = DeepContent.inclusion(str(key))
				DeepUi.pill(flow, StoneCard.inclusion_glyph(str(key)), str(inclusion.get("name", key)), StoneCard.inclusion_tone(str(key)), 13, str(inclusion.get("text", "")))
	else:
		var line: String
		if geode:
			var odds: Dictionary = DeepEconomy.geode_odds(seen.geode)
			var carats: Array = odds.get("carat", [1, 1])
			line = "%s. %d to %d ct inside; it cracks last, after the stones." % [Geode.geode_line(seen.geode), int(carats[0]), int(carats[1])]
		else:
			line = "Its skill, Cut, and Clarity show once it is appraised."
		DeepUi.wrap(box, line, 16, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, 330.0)
		var facts := DeepUi.hbox(box, 8)
		DeepUi.pill(facts, "coin", "Fee %d" % DeepProfile.appraisal_fee(seen), DeepUi.GOLD_HI, 14, _fee_words(geode))
		DeepUi.pill(facts, "scales", "Rough +%d" % DeepStone.rough_value(seen), DeepUi.TRADE, 14, _rough_words(geode))
		DeepUi.spacer(box, false)
		if phase == "laid":
			var marked: bool = rough.has(str(seen.id))
			var words: String = (_after_all(geode) if marked else ("Sell it unopened" if geode else "Sell it rough instead"))
			var toggle := DeepUi.quiet_button(box, "loupe" if marked else "scales", words, toggle_rough.bind(str(seen.id)), false, 15)
			toggle.name = "SellRough"
			if not marked:
				toggle.tooltip_text = _left_out()
	## Under them: how it weighs against yours, and what happens to it.
	if open and (phase == "fates" or not _rival(stone).is_empty()):
		## What happens to it (its fates, two abreast), and under them the two stones' ranks a line
		## each: as a table beside the fates it pushed the pane past the panel.
		var lower := DeepUi.plate(_pane, fam.field, 18.0)
		var column := DeepUi.vbox(lower, 8)
		if phase == "fates":
			var keep: VBoxContainer = _pane
			_pane = column
			_pane_fates(stone)
			_pane = keep
		else:
			DeepUi.wrap(column, _fates_later(), 15, DeepUi.GOLD_HI).add_theme_font_override("font", DeepUi.bold_font())
		var rival: Dictionary = _rival(stone)
		if not rival.is_empty():
			var kept: bool = not DeepProfile.owned(profile(), str(stone.get("skill", ""))).is_empty()
			for entry in [["Found", stone, DeepUi.PAPER], ["Yours" if kept else "The other", rival, DeepUi.MUTED]]:
				var one: Dictionary = entry[1]
				var line := DeepUi.hbox(column, 10)
				DeepUi.small_label(line, str(entry[0]), DeepUi.DIM).custom_minimum_size.x = 96
				var said := DeepUi.label(line, "%d ct · %s · %s · grade %d · worth %d" % [int(one.get("carat", 1)), DeepContent.cut_name(int(one.get("cut", 0))), DeepContent.clarity_name(int(one.get("clarity", 3))), int(DeepStone.grade(one).score), DeepStone.value(one)], 15, entry[2])
				said.add_theme_font_override("font", DeepUi.bold_font())
				said.clip_text = true
				said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elif open:
		## Written straight on the stone's field: in the field's own ink, bold (MUTED on a red or a
		## blue field could barely be read; verify-a, November 30, 2026).
		var later := DeepUi.label(_pane, _fates_later(), 15, DeepUi.family(home.tone()).ink if home != null and home.has_method("tone") else DeepUi.MUTED)
		later.add_theme_font_override("font", DeepUi.bold_font())

static func _wrap_stat(stat: Control, width: float) -> void:
	for child in stat.get_children():
		if child is Label:
			(child as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(child as Label).custom_minimum_size.x = width

## A raw stone's words say appraise, a Geode's crack (card N2, December 6, 2026).
static func _fee_words(geode: bool) -> String:
	return "What cracking it costs" if geode else "What appraising it costs"

static func _rough_words(geode: bool) -> String:
	return "What a buyer gives for it unopened" if geode else "What a buyer gives for it unappraised"

static func _after_all(geode: bool) -> String:
	return "Crack it after all" if geode else "Appraise it after all"

static func _verb(plan: Dictionary, stones_now: Array) -> String:
	## The green key's word: "Appraise", or "Crack" when only Geodes wait to be opened.
	var ids: Array = plan.get("crack", []) + plan.get("short", [])
	for stone in stones_now:
		if ids.has(str(stone.get("id", ""))) and not DeepStone.is_geode(stone):
			return "Appraise"
	return "Crack" if not ids.is_empty() else "Appraise"

func _waiting_words(plan: Dictionary, phone: bool) -> String:
	## The bar's count of what the green key opens: stones to appraise, Geodes to crack.
	var ids: Array = plan.get("crack", []) + plan.get("short", [])
	var geodes: int = stones.filter(func(s: Dictionary) -> bool: return ids.has(str(s.get("id", ""))) and DeepStone.is_geode(s)).size()
	var raw: int = ids.size() - geodes
	if phone:
		if raw == 0 or geodes == 0:
			return ("%d to crack" % geodes) if raw == 0 else "%d to appraise" % raw
		return "%d to appraise, %d to crack" % [raw, geodes]
	if raw == 0:
		return "%s to crack, the fees paid together" % DeepUi.plural(geodes, "Geode")
	if geodes == 0:
		return "%s to appraise, the fees paid together" % DeepUi.plural(raw, "stone")
	## Both: no room left on the bar for the fees' clause beside a short purse's line.
	return "%s to appraise, %s to crack" % [DeepUi.plural(raw, "stone"), DeepUi.plural(geodes, "Geode")]

func _left_out() -> String:
	## A rough toggle's tooltip, naming the green key it leaves the stone out of.
	return "Leaves it out of %s all: a buyer pays for its size and color, and you never learn what it was." % _verb(DeepProfile.crack_plan(profile(), stones, rough), stones)

func _pane_raw(stone: Dictionary) -> void:
	## A stone still in its rock: what can be seen of it, what reading it costs, and the way to
	## sell it as it is instead.
	var phone: bool = DeepUi.phone
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(DeepUi.pt(120), DeepUi.pt(96)) if phone else Vector2(300, 240)
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.add_child(stage)
	DeepUi.glow(stage, DeepUi.color(DeepStone.color(stone)), 0.18, 1.1)
	var thumb := Thumbs.GemThumb.new(stone, DeepUi.pt(92) if phone else 210.0)
	thumb.position = (stage.custom_minimum_size - thumb.custom_minimum_size) * 0.5
	stage.add_child(thumb)
	var geode: bool = DeepStone.is_geode(stone)
	var said: String = DeepStone.raw_name(stone)
	DeepUi.title(_pane, said if geode else "A " + said.to_lower(), 18 if phone else 28, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	var line: String
	if geode:
		var odds: Dictionary = DeepEconomy.geode_odds(stone.geode)
		var carats: Array = odds.get("carat", [1, 1])
		line = "%s. %d to %d ct inside; it cracks last, after the stones." % [Geode.geode_line(stone.geode), int(carats[0]), int(carats[1])]
	else:
		## Only its first letter raised: capitalize() made every word a capital ("1 To 2 Carats", X13).
		var span: String = str(DeepStone.size_class(int(stone.get("carat", 1))).range)
		line = "%s. Its skill, Cut, and Clarity show once it is appraised." % (span.substr(0, 1).to_upper() + span.substr(1))
	DeepUi.wrap(_pane, line, 11 if phone else 14, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER, DeepUi.pt(200) if phone else 380.0)
	var facts := DeepUi.hbox(_pane, int(DeepUi.pt(4)) if phone else 8)
	facts.alignment = BoxContainer.ALIGNMENT_CENTER
	var fee: int = DeepProfile.appraisal_fee(stone)
	DeepUi.pill(facts, "coin", "Fee %d" % fee, DeepUi.ACCENT, 11 if phone else 13, _fee_words(geode))
	DeepUi.pill(facts, "scales", "Rough +%d" % DeepStone.rough_value(stone), DeepUi.TRADE, 11 if phone else 13, _rough_words(geode))
	DeepUi.spacer(_pane, false)
	if phase == "laid":
		var marked: bool = rough.has(str(stone.id))
		var words: String = (_after_all(geode) if marked else ("Sell it unopened" if geode else "Sell it rough instead"))
		var toggle := DeepUi.icon_button(_pane, "loupe" if marked else "scales", words, toggle_rough.bind(str(stone.id)), 12 if phone else 14, DeepUi.INFO if marked else DeepUi.TRADE)
		toggle.custom_minimum_size.y = DeepUi.pt(36) if phone else 44.0
		toggle.size_flags_horizontal = Control.SIZE_FILL
		if not marked:
			toggle.tooltip_text = _left_out()
	elif phase == "fates":
		_pane_fates(stone)

func _pane_known(stone: Dictionary) -> void:
	## A read stone: what it is, how it weighs against the one kept, and its fates.
	var phone: bool = DeepUi.phone
	var top := DeepUi.hbox(_pane, int(DeepUi.pt(6)) if phone else 14)
	var art := Control.new()
	art.custom_minimum_size = Vector2.ONE * (DeepUi.pt(54) if phone else 112.0)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(art)
	var tier: String = str(DeepStone.grade(stone).tier)
	DeepUi.glow(art, DeepUi.tier_color(tier), 0.35, 1.5)
	var thumb := Thumbs.GemThumb.new(stone, art.custom_minimum_size.x)
	art.add_child(thumb)
	var words := DeepUi.vbox(top, int(DeepUi.pt(1)) if phone else 4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := DeepUi.title(words, DeepUi.skill_name(stone), 20 if phone else 32, GemMesh.tint(stone).lightened(0.35))
	title.clip_text = true
	var tags := DeepUi.hbox(words, int(DeepUi.pt(3)) if phone else 6)
	if not phone:
		StoneCard.rarity_tag(tags, str(DeepStone.skill_of(stone).get("rarity", "COMMON")), 12, false)
	var grade: Dictionary = DeepStone.grade(stone)
	DeepUi.pill(tags, "star", "%d %s" % [int(grade.score), str(DeepStone.TIER_NAMES.get(str(grade.tier), grade.tier))], DeepUi.tier_color(str(grade.tier)), 11 if phone else 12, "Grade %d of 100" % int(grade.score))
	if not phone:
		DeepUi.label(words, "%d ct · %s · %s" % [int(stone.get("carat", 1)), DeepContent.cut_name(int(stone.get("cut", 0))), DeepContent.clarity_name(int(stone.get("clarity", 3)))], 13, DeepUi.MUTED)
		DeepUi.effect_text(_pane, DeepStone.text(stone), 13, DeepUi.MUTED, false, 384.0)
	var said: Array = _verdict_line(stone)
	var band := DeepUi.panel(_pane, Color(said[0], 0.1), Color(said[0], 0.45), 6, int(DeepUi.pt(4)) if phone else 10)
	var band_box := DeepUi.vbox(band, 1)
	var head := DeepUi.stat(band_box, str(said[1]), str(said[2]), said[0], 11 if phone else 15)
	head.add_theme_constant_override("separation", int(DeepUi.pt(3)) if phone else 6)
	if not phone and not str(said[3]).is_empty():
		DeepUi.wrap(band_box, str(said[3]), 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 360.0)
	_commission_line(band_box, stone, 11 if phone else 13)
	var rival: Dictionary = _rival(stone)
	if not rival.is_empty():
		_compare(_pane, stone, rival)
	if not phone:
		var inside: Array = stone.get("inclusions", [])
		if not inside.is_empty():
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 6)
			flow.add_theme_constant_override("v_separation", 4)
			_pane.add_child(flow)
			for key in inside:
				var inclusion: Dictionary = DeepContent.inclusion(str(key))
				DeepUi.pill(flow, StoneCard.inclusion_glyph(str(key)), str(inclusion.get("name", key)), StoneCard.inclusion_tone(str(key)), 12, str(inclusion.get("text", "")))
	DeepUi.spacer(_pane, false)
	if phase == "fates":
		_pane_fates(stone)
	else:
		## Said on both: the phone's pane showed no choices and no reason (December 5, 2026).
		DeepUi.wrap(_pane, _fates_later(), 11 if phone else 13, DeepUi.GOLD_HI if phone else DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER, DeepUi.pt(220) if phone else 0.0)

func _rival(stone: Dictionary) -> Dictionary:
	## What a stone is weighed against: the one of its skill kept, or else the finer of its skill
	## in this haul.
	var kept: Dictionary = DeepProfile.owned(profile(), str(stone.get("skill", "")))
	if not kept.is_empty():
		return kept
	var best: Dictionary = {}
	for other in stones:
		if str(other.get("id", "")) != str(stone.get("id", "")) and str(other.get("skill", "")) == str(stone.get("skill", "")) and bool(other.get("appraised", false)) and DeepProfile.better_stone(other, best):
			best = other
	return best

func _verdict_line(stone: Dictionary) -> Array:
	## [tone, glyph, the line, the line under it] the pane says of a read stone.
	var name: String = DeepUi.skill_name(stone)
	var kept: Dictionary = DeepProfile.owned(profile(), str(stone.get("skill", "")))
	if kept.is_empty():
		var rival: Dictionary = _rival(stone)
		if not rival.is_empty() and DeepProfile.better_stone(rival, stone):
			return [DeepUi.MUTED, "copy", "A finer %s is in this haul" % name, "Only one of each skill is kept."]
		return [StoneCard.PIP_NEW, "star", "A new skill", "The first %s for the vault. A first stone is never sold." % name]
	var found: int = int(DeepStone.grade(stone).score)
	var theirs: int = int(DeepStone.grade(kept).score)
	if DeepProfile.better_stone(stone, kept):
		return [DeepUi.GOOD, "rise", "Upgrade: grade %d against yours %d" % [found, theirs], "Keeping it lets yours go for no gold."]
	if absi(found - theirs) <= 2:
		return [Color("f0b35a"), "scales", "Close call: grade %d against yours %d" % [found, theirs], "Yours is worth %d, this one %d." % [DeepStone.value(kept), DeepStone.value(stone)]]
	return [DeepUi.MUTED, "chest", "Yours is finer: %d against %d" % [theirs, found], "Sell it for %d." % DeepStone.value(stone)]

func _commission_line(parent: Control, stone: Dictionary, size: int) -> void:
	## The commission a stone fills, named on its pane: paid whatever its fate.
	var claim: Dictionary = _claims().get(str(stone.get("id", "")), {})
	if claim.is_empty():
		return
	var need: String = DeepEconomy.need_text(claim.get("need", {}))
	var line := DeepUi.stat(parent, "flag", "Fills a commission: +%d gold, kept or sold" % DeepEconomy.payout(claim), DeepUi.GOLD_HI, size,
		"Today's commission for %s%s. It is paid when the haul is settled, whatever becomes of the stone." % [DeepUi.skill_name(stone), (" (" + need + ")") if not need.is_empty() else ""])
	line.name = "CommissionLine"
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	_wrap_stat(line, 300.0 if not DeepUi.phone else DeepUi.pt(190))

func _compare(parent: Control, stone: Dictionary, rival: Dictionary) -> void:
	## The two stones side by side, the better value of each line in green.
	var phone: bool = DeepUi.phone
	var size: int = 11 if phone else 13
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", int(DeepUi.pt(8)) if phone else 16)
	grid.add_theme_constant_override("v_separation", 0 if phone else 2)
	parent.add_child(grid)
	var kept: bool = not DeepProfile.owned(profile(), str(stone.get("skill", ""))).is_empty()
	var found: Dictionary = DeepStone.grade(stone)
	var theirs: Dictionary = DeepStone.grade(rival)
	var rows: Array = [["", "Found", "Yours" if kept else "The other", 0]]
	if not phone:
		rows.append(["Carat", "%d ct" % int(stone.get("carat", 1)), "%d ct" % int(rival.get("carat", 1)), int(stone.get("carat", 1)) - int(rival.get("carat", 1))])
		rows.append(["Cut", DeepContent.cut_name(int(stone.get("cut", 0))), DeepContent.cut_name(int(rival.get("cut", 0))), int(stone.get("cut", 0)) - int(rival.get("cut", 0))])
		rows.append(["Clarity", DeepContent.clarity_name(int(stone.get("clarity", 3))), DeepContent.clarity_name(int(rival.get("clarity", 3))), 0])
	rows.append(["Grade", "%d" % int(found.score), "%d" % int(theirs.score), int(found.score) - int(theirs.score)])
	rows.append(["Worth", str(DeepStone.value(stone)), str(DeepStone.value(rival)), DeepStone.value(stone) - DeepStone.value(rival)])
	for row in rows:
		var head: bool = str(row[0]).is_empty()
		DeepUi.label(grid, str(row[0]), size, DeepUi.MUTED)
		var a := DeepUi.label(grid, str(row[1]), size, DeepUi.DIM if head else (DeepUi.GOOD if int(row[3]) > 0 else DeepUi.PAPER))
		var b := DeepUi.label(grid, str(row[2]), size, DeepUi.DIM if head else (DeepUi.GOOD if int(row[3]) < 0 else DeepUi.MUTED))
		if not head:
			a.add_theme_font_override("font", DeepUi.bold_font())
			b.add_theme_font_override("font", DeepUi.bold_font())

func _pane_fates(stone: Dictionary) -> void:
	## The stone's fates as buttons, two to a row, the chosen one filled; 1 to 4 on the desk.
	var phone: bool = DeepUi.phone
	if not phone:
		DeepUi.heading(_pane, "What happens to it", 13, DeepUi.ACCENT)
	var offered: Array = DeepProfile.fates_for(profile(), stone, stones)
	if offered.is_empty():
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", int(DeepUi.pt(4)) if phone else 8)
	grid.add_theme_constant_override("v_separation", int(DeepUi.pt(4)) if phone else 8)
	_pane.add_child(grid)
	var costly: Dictionary = _costly()
	for index in range(offered.size()):
		var fate: String = str(offered[index])
		var look: Array = fate_look(fate)
		var on: bool = str(fates.get(str(stone.id), "")) == fate
		var risky: bool = on and bool(costly.get(str(stone.id), false))
		var tone: Color = DeepUi.BAD if risky else look[3]
		var words: String = str(look[1]) if not phone or str(look[1]).length() <= 12 else str(look[2])
		var button: Button
		if on:
			## The fate it already has, marked as chosen (a check, the selected edge), not as a
			## call to action: filled like one, "Replace yours" read as still to be pressed, and
			## pressing it seemed to do nothing (November 16, 2026). A click on it still answers.
			button = DeepUi.icon_button(grid, "check", words, _fate_again.bind(fate), 12 if phone else 14, DeepUi.coin_safe(tone))
			DeepUi.selected_style(button, DeepUi.coin_safe(tone))
		else:
			button = DeepUi.icon_button(grid, str(look[0]), words, set_fate.bind(str(stone.id), fate), 12 if phone else 14, tone)
		button.name = "Fate_" + fate
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, DeepUi.pt(DeepUi.PHONE_SECONDARY_TALL) if phone else 48.0)
		DeepUi.finger_reach(button)
		var price: int = _price(stone, fate)
		if price > 0:
			DeepUi.priced(button, "+%d" % price)
		if not phone:
			button.tooltip_text = ("Chosen: %s · press %d" if on else "%s · press %d") % [str(look[1]), index + 1]
	if bool(costly.get(str(stone.id), false)):
		DeepUi.stat(_pane, "cross", "This gives up the finer stone", DeepUi.BAD, 11 if phone else 13)

# --- the settle bar ---------------------------------------------------------------------------------

func _fill_bar() -> void:
	if _bar == null or not is_instance_valid(_bar):
		return
	DeepUi.clear(_bar)
	var desk_act: bool = _act != null and is_instance_valid(_act)
	if desk_act:
		DeepUi.clear(_act)
	var phone: bool = DeepUi.phone
	var size: int = 11 if phone else 14
	match phase:
		"laid":
			var plan: Dictionary = DeepProfile.crack_plan(profile(), stones, rough)
			var gold: int = int(profile().get("gold", 0))
			var reading: int = plan.crack.size() + plan.short.size()
			var verb: String = _verb(plan, stones)
			if reading > 0:
				DeepUi.stat(_bar, "loupe", _waiting_words(plan, phone), DeepUi.MUTED, size)
			if not rough.is_empty():
				DeepUi.pill(_bar, "scales", "%d to sell rough" % rough.size(), DeepUi.TRADE, size)
			if not plan.short.is_empty():
				DeepUi.stat(_bar, "coin", ("Short %d: the rest sell rough" if phone else "The purse covers %d of %d: the rest sell rough") % ([plan.short.size()] if phone else [plan.crack.size(), plan.crack.size() + plan.short.size()]), DeepUi.BAD, size)
			DeepUi.spacer(_bar)
			DeepUi.stat(_bar, "coin", ("%s" if phone else "Purse %s") % DeepUi.number(gold), DeepUi.MUTED, size, "Your purse")
			var words: String = ("%s all" % verb) if plan.short.is_empty() else "%s %d" % [verb, plan.crack.size()]
			if plan.crack.is_empty():
				words = "Sell them rough" if not plan.short.is_empty() or not rough.is_empty() else "Go on"
			var go: Button
			if desk_act:
				## The one green action on the panel, its fee after its words.
				go = DeepUi.go_button(_act, "hammer" if not plan.crack.is_empty() else "scales", words, crack_all)
				go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if int(plan.fee) > 0:
					_go_sum(go, str(int(plan.fee)), gold >= int(plan.fee))
			else:
				go = DeepUi.primary(_bar, "hammer" if not plan.crack.is_empty() else "scales", words, crack_all, 14 if phone else 18)
				if int(plan.fee) > 0:
					DeepUi.priced(go, str(int(plan.fee)))
				go.custom_minimum_size = Vector2(DeepUi.pt(120), DeepUi.pt(DeepUi.PHONE_PRIMARY_TALL)) if phone else Vector2(250, 48)
			go.name = "CrackAll"
			if not phone:
				go.tooltip_text = ("Cracks every Geode at once, the fees paid together (Space)" if verb == "Crack" else "Appraises every stone at once, the fees paid together (Space)")
			if not _instant:
				DeepUi.breathe(go, 0.85, 1.6)
		"cracking":
			## Only what this press opens: a stone appraised down the mine was never in it.
			var waiting: Array = stones.filter(func(st: Dictionary) -> bool: return not _revealed.has(str(st.id)) and not rough.has(str(st.id)) and not bool(shown.get(str(st.id), {}).get("appraised", false)))
			var left: int = waiting.size()
			## Raw stones are appraised, Geodes cracked (they open last, after the stones; card N2).
			var opening: String = "Cracking" if (left > 0 and waiting.all(func(st: Dictionary) -> bool: return recipes.has(str(st.id)))) or (left == 0 and _geodes_only) else "Appraising"
			DeepUi.stat(_bar, "hammer", ("%s · %d to go" % [opening, left]) if left > 0 else opening + "…", DeepUi.PAPER, size)
			DeepUi.spacer(_bar)
			DeepUi.label(_bar, "Hold anywhere to run it fast" if phone else "Hold the mouse or Space to run it three times as fast", size, DeepUi.MUTED)
		"fates":
			var counts: Dictionary = {}
			var gold_in: int = 0
			for id in fates:
				var fate: String = str(fates[id])
				counts[fate] = int(counts.get(fate, 0)) + 1
				gold_in += maxi(0, _price(_stone(str(id)), fate))
			for entry in [["vault", "star", "%d new", StoneCard.PIP_NEW], ["replace", "rise", "%d upgraded", DeepUi.GOOD], ["sell", "scales", "%d sold", DeepUi.TRADE], ["rough", "scales", "%d sold rough", DeepUi.TRADE]]:
				var n: int = int(counts.get(str(entry[0]), 0))
				if n > 0:
					DeepUi.pill(_bar, str(entry[1]), (str(n) if phone else str(entry[2]) % n), entry[3], size)
			## The commissions the haul fills, paid whatever the stones' fates (QH, December 7, 2026).
			var claims: Dictionary = _claims()
			if not claims.is_empty():
				var paid: int = 0
				for id in claims:
					paid += DeepEconomy.payout(claims[id])
				gold_in += paid
				var chip := DeepUi.pill(_bar, "flag", ("%d · +%d" % [claims.size(), paid]) if phone else "%s +%d" % [DeepUi.plural(claims.size(), "commission"), paid], DeepUi.GOLD_HI, size,
					"Paid when the haul is settled, whether the stones are kept or sold")
				chip.name = "CommissionChip"
			var costly: Dictionary = _costly()
			if not costly.is_empty():
				var warn := DeepUi.icon_button(_bar, "cross", (str(costly.size()) if phone else "%s up a finer stone · Show" % ("1 choice gives" if costly.size() == 1 else "%d choices give" % costly.size())), _show_costly, size, DeepUi.BAD)
				warn.name = "CostlyWarning"
				warn.custom_minimum_size.y = DeepUi.pt(30) if phone else 34.0
			DeepUi.spacer(_bar)
			## With a stone on the panel, the way back to the haul's summary.
			if not focus.is_empty():
				var back: Button
				if desk_act:
					## A square key on the panel, so the green key keeps its room.
					back = DeepUi.quiet_button(_act, "prev", "", func() -> void: focus_on(""), false, 16)
					back.custom_minimum_size = Vector2(64, 64)
					back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					back.tooltip_text = "Back to the haul's summary (Esc)"
				else:
					back = DeepUi.icon_button(_bar, "prev", "Haul", func() -> void: focus_on(""), 12, DeepUi.PAPER)
					back.custom_minimum_size = Vector2(0, DeepUi.pt(DeepUi.PHONE_SECONDARY_TALL))
					DeepUi.finger_reach(back)
				back.name = "BackToHaul"
			var words: String = "Into the workshop" if holding else "Back to the vault"
			var going: Button
			if desk_act:
				going = DeepUi.go_button(_act, "anvil" if holding else "chest", words, settle)
				going.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if gold_in > 0:
					_go_sum(going, "+%d" % gold_in, true)
			else:
				going = DeepUi.primary(_bar, "anvil" if holding else "chest", words, settle, 14 if phone else 18)
				if gold_in > 0:
					DeepUi.priced(going, "+%d" % gold_in)
				going.custom_minimum_size = Vector2(DeepUi.pt(150), DeepUi.pt(DeepUi.PHONE_PRIMARY_TALL)) if phone else Vector2(250, 48)
			going.name = "IntoWorkshop"
			if not phone:
				going.tooltip_text = ("Every stone goes as its card says, the commissions are paid, and the workshop opens (Enter)" if holding
					else "Every stone goes as its card says, and the vault opens again (Enter)")
			if not _instant:
				DeepUi.breathe(going, 0.85, 1.8)
		"settling":
			DeepUi.stat(_bar, "check", "Settling…", DeepUi.PAPER, size)
	for child in _bar.get_children():
		if child is Control:
			(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER

static func _go_sum(b: Button, sum: String, afford: bool) -> void:
	## A sum after a green button's words (a fee, the gold coming in): a coin and the sum in bold
	## leaning ink, coral-dark when the purse cannot meet it. (`DeepUi.priced` on a go button draws
	## nothing that shows.)
	var words: Node = b.get_node_or_null("Words")
	if words == null:
		DeepUi.priced(b, sum)
		return
	var tone: Color = DeepUi.INK if afford else DeepUi.CORAL_SHADOW
	DeepUi.gap(words, DeepUi.gap_px(6))
	DeepUi.icon(words, "coin", DeepUi.glyph_px(28, 0), tone).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said := DeepUi.label(words, sum, 30, tone)
	said.name = "Sum"
	said.add_theme_font_override("font", DeepUi.bold_font())
	if not DeepUi.headless():
		said.material = DeepUi.lean_material()

func _show_costly() -> void:
	## The bar's warning: the first card whose fate gives up a finer stone, put under the pane.
	var costly: Dictionary = _costly()
	for id in order:
		if costly.has(str(id)):
			var at: int = order.find(str(id))
			var to: int = at / _per_page()
			if to != page:
				page = to
				_fill_grid()
			focus_on(str(id))
			var card: Card = _cards.get(str(id), null)
			if card != null:
				DeepUi.pulse(card, 1.06, 0.3)
			return

# --- the crack ----------------------------------------------------------------------------------

func crack_all() -> void:
	## Pays every fee the purse covers (the biggest stones first) and reads those stones; what
	## the purse cannot cover, and anything set aside, is sold rough. Then the cascade.
	if _busy or phase != "laid":
		return
	var plan: Dictionary = DeepProfile.crack_plan(profile(), stones, rough)
	_geodes_only = _verb(plan, stones) == "Crack"
	for id in plan.short:
		if not rough.has(str(id)):
			rough.append(str(id))
	var paid: int = 0
	var cracked: Array = []
	for id in plan.crack:
		var stone: Dictionary = _stone(str(id))
		if DeepStone.is_geode(stone):
			recipes[str(id)] = stone.geode.duplicate(true)
		var fee: int = DeepProfile.appraisal_fee(stone)
		if DeepProfile.appraise(profile(), stone):
			paid += fee
			cracked.append(str(id))
	profile().haul = profile().get("haul", {})
	profile().haul.fees = int(profile().haul.get("fees", 0)) + paid
	home.touch()
	if paid > 0 and not _instant:
		DeepAudio.play("buy", {"volume": 0.7})
	if home.has_method("_draw_bar"):
		home.call("_draw_bar")
	phase = "cracking"
	if _instant:
		_after_crack()
		return
	_busy = true
	_fill_bar()
	_cascade(cracked)

func _wait(seconds: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.create_timer(seconds / (3.0 if _fast else 1.0)).timeout

func _process(_delta: float) -> void:
	_fast = _busy and (Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))

func _cascade(cracked: Array) -> void:
	## The rocks split one after another, a page at a time, the worst first; then the Geodes,
	## one by one; then the spotlights.
	var raw: Array = cracked.filter(func(id: String) -> bool: return not recipes.has(id))
	var geodes: Array = cracked.filter(func(id: String) -> bool: return recipes.has(id))
	var by_grade := func(a: String, b: String) -> bool: return not DeepProfile.better_stone(_stone(a), _stone(b))
	raw.sort_custom(by_grade)
	geodes.sort_custom(by_grade)
	var step: int = 0
	for at in range(pages()):
		var on_page: Array = DeepUi.page_of(order, at, _per_page())
		var here: Array = raw.filter(func(id: String) -> bool: return on_page.has(id))
		if here.is_empty():
			continue
		if at != page:
			page = at
			_fill_grid()
			await _wait(0.35)
		for id in here:
			if not is_inside_tree():
				await _wait(0.1)
			await _crack_card(str(id), step)
			step += 1
	await _wait(0.35)
	for id in geodes:
		await _finale(str(id))
	await _spotlights(cracked)
	_after_crack()

func _crack_card(id: String, step: int) -> void:
	## One rock: it shakes, light of its grade's color leaks through the cracks, it splits in a
	## spray, the gem shows, and its grade is stamped on with the next note up.
	var stone: Dictionary = _stone(id)
	var card: Card = _cards.get(id, null)
	var tier: String = str(DeepStone.grade(stone).tier)
	var rank: int = DeepStone.TIERS.find(tier)
	var tone: Color = DeepUi.tier_color(tier)
	if card == null or not card.is_inside_tree():
		_revealed[id] = true
		return
	card.crack(tone, [0.3, 0.5, 0.72, 0.92, 1.0][clampi(rank, 0, 4)])
	DeepAudio.play("chisel", {"volume": 0.55, "gap": 0.02})
	await _wait(0.14 + 0.06 * float(rank))
	_revealed[id] = true
	var known: Dictionary = stone.duplicate(true)
	shown[id] = known
	card.open_up(known, tone, rank)
	card.set_wanted(_claim_paid(id))
	_fill_bar()
	DeepAudio.play(DeepSoundBank.tick_sound(DeepStone.color(known)), {"pitch": minf(2.3, 0.85 + 0.06 * float(step)), "volume": 0.8, "gap": 0.0})
	if focus == id or focus.is_empty() or phase == "cracking":
		focus = id
		for key in _cards:
			(_cards[key] as Card).set_focus(key == id)
		_fill_pane()
	await _wait(0.07)
	card.stamp()
	if rank >= 1:
		DeepAudio.play(DeepSoundBank.grade_sound(tier), {"volume": 0.35 + 0.12 * float(rank), "gap": 0.0})
	await _wait(0.13)

func _finale(id: String) -> void:
	## A Geode cracked big, by hand: three blows (or a held press), its light telling how good
	## it is; the stone it held lands on its card.
	var stone: Dictionary = _stone(id)
	var card: Card = _cards.get(id, null)
	if card == null:
		var at: int = order.find(id) / _per_page()
		if at != page:
			page = at
			_fill_grid()
			card = _cards.get(id, null)
	## The bar turns from Appraising to Cracking for the Geodes (card N2).
	_fill_bar()
	var layer: CanvasLayer = Geode.open(recipes.get(id, {}), stone, {"finale": true}, func() -> void: _finale_over.emit())
	if layer != null:
		await _finale_over
	_revealed[id] = true
	var known: Dictionary = stone.duplicate(true)
	shown[id] = known
	if card != null and is_instance_valid(card):
		var tier: String = str(DeepStone.grade(stone).tier)
		card.open_up(known, DeepUi.tier_color(tier), DeepStone.TIERS.find(tier))
		card.stamp()
	focus = id
	for key in _cards:
		(_cards[key] as Card).set_focus(key == id)
	_fill_pane()
	await _wait(0.3)

func _spotlights(cracked: Array) -> void:
	## The few worth a moment (C4): every new skill, the best of the haul, anything Exquisite or
	## better, opals; four at most, the best always among them and always last. A fall's haul
	## gives its best find alone.
	var low: bool = _fallen()
	var suggested: Dictionary = DeepProfile.suggest_fates(profile(), stones)
	## The finest of the stones just cracked closes the row; it is called the best of the haul
	## only when it is: a stone read down the mine may beat every one of them (X5), and then the
	## last one cracked is shown as the find, the new skill or the upgrade it is.
	var best: String = ""
	var haul_best: String = _best_id()
	var found: Array = cracked.map(func(id: String) -> Dictionary: return _stone(id)).filter(func(s: Dictionary) -> bool: return not s.is_empty() and bool(s.get("appraised", false)))
	for stone in found:
		if best.is_empty() or DeepProfile.better_stone(stone, _stone(best)):
			best = str(stone.id)
	if best.is_empty():
		return
	var picked: Array = []
	if not low:
		for stone in found:
			var tier: int = DeepStone.TIERS.find(str(DeepStone.grade(stone).tier))
			if str(suggested.get(str(stone.id), "")) == "vault" or tier >= DeepStone.TIERS.find("EXQUISITE") or DeepStone.is_opal(stone):
				if str(stone.id) != best:
					picked.append(stone)
	picked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return DeepProfile.better_stone(a, b))
	picked = picked.slice(0, SPOTLIGHTS - 1)
	picked.reverse()
	picked.append(_stone(best))
	var colors_seen: Dictionary = {}
	var fresh_seen: int = 0
	var record: int = int(profile().get("records", {}).get("best", {}).get("score", -1))
	for index in range(picked.size()):
		var stone: Dictionary = picked[index]
		var kept: Dictionary = DeepProfile.owned(profile(), str(stone.get("skill", "")))
		var fresh: bool = kept.is_empty() and str(suggested.get(str(stone.id), "")) == "vault"
		var color: String = DeepStone.color(stone)
		var have: Array = DeepProfile._owned_of_color(profile(), color)
		var crowned: bool = str(stone.id) == best and best == haul_best
		var opts: Dictionary = {"index": index, "count": picked.size(), "low": low, "owned": kept,
			"kind": "best" if crowned else ("new" if fresh else ("upgrade" if DeepProfile.better_stone(stone, kept) else "find")), "fresh": fresh}
		if fresh:
			opts.slot = {"color": [int(have[0]) + int(colors_seen.get(color, 0)), int(have[1])], "vault": [profile().get("vault", {}).size() + fresh_seen, DeepProfile.known_skills(profile()).size()]}
			colors_seen[color] = int(colors_seen.get(color, 0)) + 1
			fresh_seen += 1
		var score: int = int(DeepStone.grade(stone).score)
		if crowned and record >= 0 and score > record:
			opts.records = [["crown", "Your best grade yet (was %d)" % record]]
		var layer: CanvasLayer = Spotlight.show_stone(stone, opts)
		if layer == null:
			continue
		var how: String = await layer.done
		if how == "skip":
			break

func _fallen() -> bool:
	var history: Array = profile().get("history", [])
	return holding and not history.is_empty() and str(history.back().get("outcome", "")) == "fallen"

func _after_crack() -> void:
	## Every rock is open: the fates are suggested, the cards slide into their groups and put
	## their verdicts and fates on, the best first under the pane.
	_busy = false
	for stone in stones:
		_revealed[str(stone.id)] = true
	phase = "fates"
	_suggest()
	var before: Array = order.duplicate()
	order = _grouped()
	## The panel turns to the haul's summary (option HA).
	focus = ""
	page = 0
	if _instant or _grid == null:
		_build()
		return
	## The slide: cards keep their place for a frame, then move to their group's.
	var on_page: Array = DeepUi.page_of(order, 0, _per_page())
	var same_page: bool = on_page.all(func(id: String) -> bool: return _cards.has(id)) and on_page.size() == _cards.size() and before.size() == order.size()
	if not same_page:
		_fill_grid()
	else:
		var list: Array = []
		for id in on_page:
			list.append(_cards[id])
		_grid.cards = list
		_grid.place(true)
	_fill_head()
	_fill_pane()
	_fill_bar()
	var step: float = 0.0
	for id in on_page:
		var card: Card = _cards.get(id, null)
		if card == null:
			continue
		card.set_focus(id == focus)
		var at := card.create_tween()
		at.tween_interval(0.45 + step)
		at.tween_callback(func() -> void:
			if is_instance_valid(card):
				_dress_fate(card)
				card.flourish())
		step += 0.03
	DeepAudio.play("ui_open", {"volume": 0.6, "delay": 0.45})

# --- settling ------------------------------------------------------------------------------------

func settle() -> void:
	## Into the workshop (option HA, December 7, 2026): every stone goes as its card says, every
	## commission a stone fills is paid, gold arcs into the purse, kept stones fly to the vault and
	## a seal goes on each stone a commission paid for; then the workshop (or the vault) opens.
	if _busy or phase != "fates":
		return
	_close_menu()
	var claims: Dictionary = _claims()
	var flights: Array = []
	if not _instant:
		for id in _cards:
			var card: Card = _cards[id]
			if card.is_inside_tree():
				flights.append([card, str(fates.get(id, "")), _stone(id).duplicate(true), claims.has(str(id))])
	DeepProfile.settle_tray(profile(), fates)
	home.touch()
	if not holding:
		load("res://view/home/vault_page.gd").recount(home)
	phase = "settling"
	if _instant:
		finish()
		return
	_busy = true
	_fill_bar()
	await _fly(flights)
	if home.has_method("_draw_bar"):
		home.call("_draw_bar")
	await _wait(0.4)
	_busy = false
	finish()

func _crown_came_home(done: Dictionary) -> bool:
	## Whether the run's Crown Jewel (its most useful gem, by the run end's own points) was one
	## of the stones kept.
	var history: Array = profile().get("history", [])
	if history.is_empty() or not holding:
		return false
	var gems: Dictionary = history.back().get("stats", {}).get("gems", {})
	var best: String = ""
	var most: int = -1
	var points := func(tally: Dictionary) -> int: return int(load("res://view/run/descent_screen.gd").points_of(tally, false))
	for id in gems:
		if gems[id] is Dictionary and int(gems[id].get("fires", 0)) > 0:
			var p: int = points.call(gems[id])
			if p > most:
				most = p
				best = str(id)
	return not best.is_empty() and done.get("kept", []).any(func(e: Dictionary) -> bool: return str(e.stone.get("id", "")) == best)

func _target(name: String) -> Vector2:
	## Where a flight lands, in the home screen's own space: the purse, or the vault's mark (the
	## Vault tab, away from coming home).
	var node: Node = home.find_child(name, true, false)
	if node == null and name == "VaultMark":
		node = home.find_child("Tab_vault", true, false)
	if node is Control and (node as Control).is_inside_tree():
		var c: Control = node
		return c.global_position + c.size * 0.5 - home.global_position
	return Vector2(home.size.x * 0.5, 0)

func _fly(flights: Array) -> void:
	var purse: Vector2 = _target("Purse")
	var vault: Vector2 = _target("VaultMark")
	var delay: float = 0.0
	var sold: int = 0
	var kept: int = 0
	for flight in flights:
		var card: Card = flight[0]
		if not is_instance_valid(card):
			continue
		var from: Vector2 = card.global_position + card.size * 0.5 - home.global_position
		var fate: String = str(flight[1])
		var stone: Dictionary = flight[2]
		match fate:
			"vault", "replace":
				_flyer_gem(stone, from, vault, delay)
				kept += 1
			_:
				for coin in range(2):
					_flyer_coin(from, purse, delay + 0.08 * coin)
				sold += 1
		## A commission's seal, and its gold, whatever the stone's fate.
		if bool(flight[3]):
			card.seal()
			for coin in range(3):
				_flyer_coin(from, purse, delay + 0.25 + 0.08 * coin)
			sold += 1
		var fade := card.create_tween()
		fade.tween_interval(delay + 0.15)
		fade.tween_property(card, "modulate:a", 0.35, 0.3)
		delay += 0.045
	if sold > 0:
		DeepAudio.play("sell", {"volume": 0.8})
		DeepAudio.play("ore", {"delay": 0.55, "volume": 0.7})
	if kept > 0:
		DeepAudio.play("keep", {"delay": 0.3, "volume": 0.85})
	await _wait(0.9 + delay)

func _flyer_coin(from: Vector2, to: Vector2, delay: float) -> void:
	var coin := TextureRect.new()
	coin.texture = load("res://view/gems/gem_icons.gd").texture("coin", 64)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var edge: float = DeepUi.pt(12) if DeepUi.phone else 22.0
	coin.size = Vector2(edge, edge)
	coin.modulate = Color(DeepUi.ACCENT_HI, 0.0)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.z_index = 45
	_arc(coin, from, to, delay, 0.75, edge)

func _flyer_gem(stone: Dictionary, from: Vector2, to: Vector2, delay: float) -> void:
	var edge: float = DeepUi.pt(30) if DeepUi.phone else 64.0
	var thumb := Thumbs.GemThumb.new(stone, edge)
	thumb.live_on_hover = false
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.size = Vector2(edge, edge)
	thumb.modulate.a = 0.0
	thumb.z_index = 45
	_arc(thumb, from, to, delay, 0.85, edge, true)

func _arc(node: Control, from: Vector2, to: Vector2, delay: float, seconds: float, edge: float, shrink: bool = false) -> void:
	## Up and over in a curve, landing with a little burst where it lands.
	home.add_child(node)
	node.position = from - Vector2(edge, edge) * 0.5
	var lift: float = DeepUi.pt(90) if DeepUi.phone else 220.0
	var mid: Vector2 = Vector2((from.x + to.x) * 0.5, minf(from.y, to.y) - lift)
	var tween := node.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(node, "modulate:a", 1.0, 0.08)
	tween.tween_method(func(t: float) -> void:
		var p: Vector2 = from.lerp(mid, t).lerp(mid.lerp(to, t), t)
		node.position = p - node.size * 0.5
		if shrink:
			node.scale = Vector2.ONE * lerpf(1.0, 0.45, t), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		DeepUi.burst(home, to, DeepUi.ACCENT_HI if not shrink else StoneCard.PIP_NEW, 10, 140.0, 0.45, 4.0)
		node.queue_free())

# --- the summary: the haul as it will be settled ----------------------------------------------------

func _preview() -> Dictionary:
	## What settling the table as it stands comes to, worked out on a copy of the profile so that
	## nothing happens until Into the workshop: {kept, sold, commissions, gold, worth, best,
	## records, vault_from, vault_to, known, crown}.
	if not _preview_cache.is_empty():
		return _preview_cache
	var copy: Dictionary = profile().duplicate(true)
	var done: Dictionary = DeepProfile.settle_tray(copy, fates)
	done.vault_from = profile().get("vault", {}).size()
	done.vault_to = copy.get("vault", {}).size()
	done.known = maxi(1, DeepProfile.known_skills(copy).size())
	done.crown = _crown_came_home(done)
	_preview_cache = done
	return done

func _where() -> String:
	var history: Array = profile().get("history", [])
	var last: Dictionary = history.back() if not history.is_empty() else {}
	return DeepContent.mine_name(str(last.get("mine", DeepContent.starter_mine()))) if holding else "The vault"

func _summary_lines(done: Dictionary, phone: bool) -> Array:
	## The summary's lines, each [glyph, words, sum, tone, a commission's]: what goes into the
	## vault, the upgrades, what is sold, and each commission paid.
	var out: Array = []
	var kept: Array = done.get("kept", [])
	var fresh: int = kept.filter(func(e: Dictionary) -> bool: return bool(e.get("fresh", false))).size()
	if fresh > 0:
		out.append(["star", ("%d new" % fresh) if phone else "%s into the vault" % DeepUi.plural(fresh, "new skill"), "", StoneCard.PIP_NEW, false])
	if kept.size() > fresh:
		out.append(["rise", DeepUi.plural(kept.size() - fresh, "upgrade") + ("" if phone else " in place of yours"), "", DeepUi.GOOD, false])
	var sold: Array = done.get("sold", [])
	if not sold.is_empty():
		var paid: int = 0
		for entry in sold:
			paid += int(entry.get("paid", 0))
		out.append(["scales", "%d sold" % sold.size(), "+%s" % DeepUi.number(paid), DeepUi.TRADE, false])
	for entry in done.get("commissions", []):
		out.append(["flag", "Commission" if phone else "Commission · %s" % DeepUi.skill_name(entry.stone), "+%s" % DeepUi.number(int(entry.paid)), DeepUi.GOLD_HI, true])
	return out

func _summary_line(parent: Control, line: Array, size: int) -> void:
	## One line of the summary; a commission's on a band of gold.
	var holder: Control = parent
	if bool(line[4]):
		var band := DeepUi.panel(parent, Color(DeepUi.GOLD_HI, 0.12), Color(DeepUi.GOLD_HI, 0.0), 0, int(DeepUi.pt(3)) if DeepUi.phone else 6)
		band.name = "CommissionBand"
		holder = band
	var row := DeepUi.hbox(holder, int(DeepUi.pt(4)) if DeepUi.phone else 10)
	var said := DeepUi.stat(row, str(line[0]), str(line[1]), line[3], size)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for part in said.get_children():
		if part is Label:
			(part as Label).add_theme_font_override("font", DeepUi.bold_font())
			(part as Label).clip_text = true
			(part as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			(part as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not str(line[2]).is_empty():
		var sum := DeepUi.label(row, str(line[2]), size, DeepUi.GOLD_HI if bool(line[4]) else DeepUi.PAPER)
		sum.add_theme_font_override("font", DeepUi.bold_font())

func _ribbons(done: Dictionary) -> Array:
	## The records this haul sets, and the Crown Jewel coming home, as [glyph, words, kind].
	var ribbons: Array = done.get("records", []).duplicate()
	if bool(done.get("crown", false)):
		ribbons.append(["crowned_gem", "The Crown Jewel came home", "crown"])
	return ribbons

func _summary_desk() -> void:
	## The panel with no stone looked at, once the haul is read (option HA, December 7, 2026): the
	## report folded into the table. Its name and what it is worth; the best find beside what comes
	## of the rest; the vault filling, with any record set; and a word on changing a stone.
	var done: Dictionary = _preview()
	var fam: Dictionary = DeepUi.family(pane_tone())
	var title: String = "Salvaged" if _fallen() else "The haul is in"
	var named := DeepUi.facet_name(_pane, title, _fit_px(title, SEAT_PANE, 96), DeepUi.PAPER, DeepUi.INK)
	named.name = "SummaryTitle"
	named.clip_text = true
	DeepUi.title_strip(_pane, "%s · %s · worth %s gold" % [_where(), DeepUi.plural(stones.size(), "stone"), DeepUi.number(int(done.get("worth", 0)))], 28)
	var row := DeepUi.hbox(_pane, 18)
	var best: Dictionary = done.get("best", {})
	if not best.is_empty():
		var plinth := DeepUi.plate(row, fam.field, 16.0)
		plinth.custom_minimum_size.x = 236
		var column := DeepUi.vbox(plinth, 4)
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		var badge := DeepUi.pill(column, "crown", "Best of the haul", DeepUi.ACCENT_HI, 13)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var tier: String = str(DeepStone.grade(best).tier)
		var stage := Control.new()
		stage.custom_minimum_size = Vector2(116, 116)
		stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(stage)
		DeepUi.glow(stage, DeepUi.tier_color(tier), 0.4, 1.4)
		var thumb := Thumbs.GemThumb.new(best, 116.0)
		thumb.size = Vector2(116, 116)
		stage.add_child(thumb)
		var best_name := DeepUi.title(column, DeepUi.skill_name(best), 26, GemMesh.tint(best).lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER)
		best_name.clip_text = true
		var grade := DeepUi.pill(column, "star", "%d · %s" % [int(DeepStone.grade(best).score), str(DeepStone.TIER_NAMES.get(tier, tier))], DeepUi.tier_color(tier), 14)
		grade.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_star_key(column, best, done, false)
	var lines_card := DeepUi.plate(row, fam.field, 18.0)
	lines_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := DeepUi.vbox(lines_card, 10)
	var lines: Array = _summary_lines(done, false)
	if lines.is_empty():
		DeepUi.wrap(box, "Nothing comes of it: every stone was sold rough.", 16, DeepUi.MUTED)
	for line in lines:
		_summary_line(box, line, 18)
	## The purse as it will stand, at the foot of the card.
	DeepUi.spacer(box, false)
	var purse := DeepUi.hbox(box, 8)
	DeepUi.label(purse, "Purse", 15, DeepUi.MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gold_now: int = int(profile().get("gold", 0))
	var sum := DeepUi.label(purse, "%s › %s" % [DeepUi.number(gold_now), DeepUi.number(gold_now + int(done.get("gold", 0)))] if int(done.get("gold", 0)) > 0 else DeepUi.number(gold_now), 16, DeepUi.PAPER)
	sum.add_theme_font_override("font", DeepUi.bold_font())
	sum.name = "SummaryPurse"
	## The vault filling, and any record set.
	var vault_card := DeepUi.plate(_pane, fam.field, 16.0)
	var vault_row := DeepUi.hbox(vault_card, 18)
	var meter_box := DeepUi.vbox(vault_row, 4)
	meter_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var from: int = int(done.get("vault_from", 0))
	var to: int = int(done.get("vault_to", from))
	var total: int = int(done.get("known", 1))
	var words := DeepUi.hbox(meter_box, 8)
	DeepUi.icon(words, "chest", 22, StoneCard.PIP_NEW)
	var count := DeepUi.label(words, ("Vault %d › %d of %d" % [from, to, total]) if to != from else "Vault %d of %d" % [to, total], 19, DeepUi.PAPER)
	count.add_theme_font_override("font", DeepUi.bold_font())
	count.name = "SummaryVault"
	var meter := HomeParts.lean_bar(meter_box, 12.0, DeepUi.ACCENT, DeepUi.SLATE)
	meter.call("set_values", float(to) / float(maxi(1, total)))
	var next: int = 0
	for mark in DeepProfile.VAULT_MILESTONES:
		if to < int(mark):
			next = int(mark)
			break
	if next > 0:
		DeepUi.label(meter_box, "%d to go to %d" % [next - to, next], 13, DeepUi.DIM)
	var ribbons: Array = _ribbons(done)
	if not ribbons.is_empty():
		var flow := VBoxContainer.new()
		flow.add_theme_constant_override("separation", 6)
		flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vault_row.add_child(flow)
		for entry in ribbons.slice(0, 3):
			DeepUi.pill(flow, str(entry[0]), _ribbon_words(entry, best, done), _ribbon_tone(str(entry[2])), 14)
	## On the panel's field, in the field's own ink.
	var hint := DeepUi.label(_pane, "Click a stone to keep it or sell it instead.", 15, fam.ink)
	hint.add_theme_font_override("font", DeepUi.bold_font())
	hint.name = "SummaryHint"

func _summary_phone() -> void:
	## The phone's pane with no stone looked at, once the haul is read: the summary, short.
	var done: Dictionary = _preview()
	var title := DeepUi.title(_pane, "Salvaged" if _fallen() else "The haul is in", 20, DeepUi.PAPER)
	title.name = "SummaryTitle"
	var where := DeepUi.wrap(_pane, "%s · %s · worth %s" % [_where(), DeepUi.plural(stones.size(), "stone"), DeepUi.number(int(done.get("worth", 0)))], 11, DeepUi.MUTED)
	where.custom_minimum_size.x = DeepUi.pt(PANE_PHONE - 16.0)
	for line in _summary_lines(done, true):
		_summary_line(_pane, line, 12)
	var from: int = int(done.get("vault_from", 0))
	var to: int = int(done.get("vault_to", from))
	var total: int = int(done.get("known", 1))
	var count := DeepUi.stat(_pane, "chest", ("Vault %d › %d of %d" % [from, to, total]) if to != from else "Vault %d of %d" % [to, total], DeepUi.PAPER, 12)
	count.name = "SummaryVault"
	var meter := HomeParts.lean_bar(_pane, DeepUi.pt(6), DeepUi.ACCENT, DeepUi.INK)
	meter.call("set_values", float(to) / float(maxi(1, total)))
	var best: Dictionary = done.get("best", {})
	for entry in _ribbons(done).slice(0, 2):
		DeepUi.pill(_pane, str(entry[0]), _ribbon_words(entry, best, done), _ribbon_tone(str(entry[2])), 11).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	DeepUi.spacer(_pane, false)
	if not best.is_empty():
		_star_key(_pane, best, done, true)
	DeepUi.wrap(_pane, "Tap a stone to keep it or sell it instead.", 11, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER, DeepUi.pt(PANE_PHONE - 16.0)).name = "SummaryHint"

func _star_key(parent: Control, best: Dictionary, done: Dictionary, phone: bool) -> void:
	## The best find starred for the showcase, when it is to be kept.
	var skill: String = str(best.get("skill", ""))
	if skill.is_empty() or not done.get("kept", []).any(func(e: Dictionary) -> bool: return str(e.stone.get("skill", "")) == skill):
		return
	var starred: bool = DeepProfile.favorites(profile()).has(skill)
	var star_words := func(on: bool) -> String:
		if phone:
			return "Starred" if on else "Star %s" % DeepUi.skill_name(best)
		return "Starred" if on else "Star it"
	var star := DeepUi.icon_button(parent, "star", star_words.call(starred), Callable(), 12 if phone else 14, DeepUi.ACCENT_HI)
	star.pressed.connect(func() -> void:
		var on: bool = DeepProfile.toggle_favorite(profile(), skill)
		home.touch()
		DeepAudio.play("star", {"volume": 0.8})
		star.text = star_words.call(on)
		DeepUi.pulse(star, 1.12, 0.3)
		if on and star.is_inside_tree():
			DeepUi.burst(star, star.size * 0.5, DeepUi.ACCENT_HI, 24, 160.0, 0.6, 5.0))
	star.name = "StarBest"
	star.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	star.custom_minimum_size = Vector2(0, DeepUi.pt(DeepUi.PHONE_SECONDARY_TALL)) if phone else Vector2(0, 36)
	DeepUi.finger_reach(star)
	if not phone:
		star.tooltip_text = "Starred stones lead your showcase, which the party sees"

func _ribbon_words(entry: Array, best: Dictionary, done: Dictionary) -> String:
	## A record about a stone other than the best find names it (X5: "First opal" sat under
	## Spall while the opal was Green Seam): "First opal · Green Seam".
	var kind: String = str(entry[2])
	var words: String = str(entry[1])
	var kept: Array = done.get("kept", []).map(func(e: Dictionary) -> Dictionary: return e.stone)
	var about: Dictionary = {}
	if kind == "OPAL":
		if DeepStone.is_opal(best):
			return words
		for stone in kept:
			if DeepStone.is_opal(stone) and (about.is_empty() or DeepProfile.better_stone(stone, about)):
				about = stone
	elif kind in ["best", "EXQUISITE", "PEERLESS"]:
		for stone in kept:
			if about.is_empty() or DeepProfile.better_stone(stone, about):
				about = stone
	if about.is_empty() or (str(about.get("id", "")) == str(best.get("id", "x")) and str(about.get("skill", "")) == str(best.get("skill", ""))):
		return words
	return "%s · %s" % [words, DeepUi.skill_name(about)]

func _ribbon_tone(kind: String) -> Color:
	match kind:
		"best", "haul", "crown":
			return DeepUi.ACCENT_HI
		"EXQUISITE", "PEERLESS":
			return DeepUi.tier_color(kind)
		"OPAL":
			return DeepUi.OPAL_TONE
		"milestone":
			return StoneCard.PIP_NEW
	if DeepStone.colorS.has(kind):
		return DeepUi.color(kind).lightened(0.2)
	return DeepUi.ACCENT

func finish() -> void:
	## Out of the haul: the workshop opens (or the vault's collection), the table is let go.
	if _finished:
		return
	_finished = true
	profile().erase("haul")
	profile().erase("haul_report")
	if holding:
		profile().erase("homecoming")
		home._appraise_pick = ""
		home.open("descend", false, false)
	else:
		home._vault_view = "collection"
	home.let_go_kept("haul_")
	home.profile_changed.emit()

# --- the fate menu, and keys ------------------------------------------------------------------------

func open_menu(id: String, chip: Control) -> void:
	## A card's fate clicked on the desk: its fates in a little list under it, 1 to 4 to pick.
	_close_menu()
	focus_on(id)
	var stone: Dictionary = _stone(id)
	var offered: Array = DeepProfile.fates_for(profile(), stone, stones)
	if offered.size() < 2 or DeepUi.phone:
		return
	var catcher := Control.new()
	catcher.top_level = true
	catcher.z_index = 50
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.position = Vector2.ZERO
	catcher.size = get_viewport_rect().size
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_close_menu())
	add_child(catcher)
	## A plate of ink under a bar of the table's color, no outline.
	var menu := HomeParts.pan(catcher, _tone(), 8, DeepUi.INK)
	var box := DeepUi.vbox(menu, 4)
	for index in range(offered.size()):
		var fate: String = str(offered[index])
		var look: Array = fate_look(fate)
		var price: int = _price(stone, fate)
		var on: bool = str(fates.get(id, "")) == fate
		var choice := DeepUi.icon_button(box, str(look[0]), "%s%s" % [str(look[1]), ("  +%d" % price) if price > 0 else ""], func() -> void:
			_close_menu()
			set_fate(id, fate), 14, look[3])
		choice.custom_minimum_size = Vector2(230, 38)
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if on:
			DeepUi.selected_style(choice, look[3])
		choice.tooltip_text = "Press %d" % (index + 1)
	var at: Vector2 = chip.global_position + Vector2(0, chip.size.y + 4)
	menu.position = Vector2(clampf(at.x - 60, 8, catcher.size.x - 250), clampf(at.y, 8, catcher.size.y - 60 - 44 * offered.size()))
	_menu = catcher
	DeepUi.pop_in(menu, 0.0, 0.92, 0.16)

func _close_menu() -> void:
	if _menu != null and is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null

func _unhandled_key_input(event: InputEvent) -> void:
	## Space cracks, Enter goes into the workshop (settling the haul), Escape gives the panel back
	## to the summary, the arrows move along the cards, 1 to 4 choose the pointed-at stone's fate,
	## Page Up and Down turn the grid's pages.
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if Inspector.is_open() or Spotlight.is_open() or Geode.is_open():
		return
	var key: int = (event as InputEventKey).keycode
	if key == KEY_ESCAPE and _menu != null:
		_close_menu()
	elif key == KEY_ESCAPE and phase == "fates" and not focus.is_empty():
		focus_on("")
	elif key == KEY_SPACE and phase == "laid":
		crack_all()
	elif key in [KEY_ENTER, KEY_KP_ENTER]:
		if phase == "fates":
			settle()
		elif phase == "laid":
			crack_all()
	elif key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN] and _grid != null:
		var on_page: Array = DeepUi.page_of(order, page, _per_page())
		var at: int = maxi(0, on_page.find(focus))
		var step: int = {KEY_LEFT: -1, KEY_RIGHT: 1, KEY_UP: -_grid.cols, KEY_DOWN: _grid.cols}[key]
		var to: int = at + step
		if to >= 0 and to < on_page.size():
			focus_on(str(on_page[to]))
	elif key >= KEY_1 and key <= KEY_5 and phase == "fates":
		var offered: Array = DeepProfile.fates_for(profile(), _stone(focus), stones)
		var index: int = key - KEY_1
		if index < offered.size():
			_close_menu()
			set_fate(focus, str(offered[index]))
	elif key in [KEY_PAGEUP, KEY_PAGEDOWN]:
		turn_page(page + (1 if key == KEY_PAGEDOWN else -1))
	else:
		return
	get_viewport().set_input_as_handled()

# --- the grid and its cards ------------------------------------------------------------------------

class Grid extends Control:
	## The cards laid in rows that fill the room: as many across as a haul of this size wants,
	## each no bigger than a card should be, the block centred. Cards slide when they move.
	var cards: Array = []
	var cols: int = 6
	var rows: int = 3
	var gap: float = 10.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		clip_contents = false
		gap = DeepUi.pt(4) if DeepUi.phone else 10.0

	func shape(count: int) -> void:
		## Columns from the count: three for a few, six for eighteen, eight for thirty-two, ten
		## for fifty. The phone stops at six.
		## The desk's seat gives the cards the working area's 748 pixels: four across at the most,
		## so no card is narrower than its fate and its price (PAGE_DESK holds a page to three rows).
		cols = clampi(ceili(sqrt(float(maxi(1, count)) * 1.7)), 3, 6 if DeepUi.phone else 4)
		rows = maxi(1, ceili(float(count) / float(cols)))
		if DeepUi.phone:
			rows = maxi(rows, 1)

	func compact() -> bool:
		## Small cards keep to the gem, its name, its grade and its fate.
		if DeepUi.phone:
			return true
		## In the Poster seat the cards share the working area's 748 pixels: a card narrower than a
		## full card's words keeps to the small one too.
		var room: float = minf(size.x, 748.0) if size.x > 1.0 else 748.0
		return cols >= 8 or rows >= 4 or (room - gap * float(cols - 1)) / float(cols) < 170.0

	func cell(index: int) -> Rect2:
		var cap: Vector2 = Vector2(DeepUi.pt(92), DeepUi.pt(112)) if DeepUi.phone else Vector2(250.0, 310.0)
		var cw: float = minf((size.x - gap * float(cols - 1)) / float(cols), cap.x)
		var ch: float = minf((size.y - gap * float(rows - 1)) / float(rows), cap.y)
		var block := Vector2(cw * float(cols) + gap * float(cols - 1), ch * float(rows) + gap * float(rows - 1))
		## From the top of the working area on the desk, under the haul's head (they floated mid
		## height under an empty band; verify-a, November 30, 2026); the phone keeps a short haul
		## centred in its smaller room.
		var origin := Vector2(maxf(0.0, (size.x - block.x) * 0.5), maxf(0.0, (size.y - block.y) * 0.5) if rows <= 2 and DeepUi.phone else 0.0)
		return Rect2(origin + Vector2(float(index % cols) * (cw + gap), float(index / cols) * (ch + gap)), Vector2(cw, ch))

	func place(animated: bool) -> void:
		for index in range(cards.size()):
			var card: Control = cards[index]
			if not is_instance_valid(card):
				continue
			var rect: Rect2 = cell(index)
			if animated and not DeepUi.headless():
				var tween := card.create_tween()
				tween.set_parallel(true)
				tween.tween_property(card, "position", rect.position, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
				tween.tween_property(card, "size", rect.size, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			else:
				card.position = rect.position
				card.size = rect.size

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			place(false)

class Card extends PanelContainer:
	## One stone on the table: its verdict along the top, the stone (in its rock until it is
	## cracked), its name, its carat and Cut, its grade, and the fate it is set for.
	var table: Control
	var id: String = ""
	var compact: bool = false
	var _style: StyleBoxFlat
	var _ribbon: HBoxContainer
	var _ribbon_mark: TextureRect
	var _ribbon_words: Label
	var _art: Control
	var _glow: TextureRect
	var _thumb: Control
	var _cracks: Cracks
	var _name: Label
	var _sub: Label
	var _grade_row: HBoxContainer
	var _fate_row: HBoxContainer
	var _focused: bool = false
	var _stone: Dictionary = {}
	## A commission's gold flag (`set_wanted`), on the ribbon or, on a small card, the picture.
	var _flag: PanelContainer = null

	func _init(owner: Control, stone_id: String, small: bool) -> void:
		table = owner
		id = stone_id
		compact = small
		name = "Card_" + stone_id
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clip_contents = false
		var pad: int = int(DeepUi.pt(3)) if DeepUi.phone else (6 if compact else 8)
		## The Facet look: an opaque plate of slate, leaning a little, a hard shadow under it and
		## no outline (`set_focus` bars the one picked).
		_style = DeepUi.lean(DeepUi.drop_shadow(DeepUi.flat(DeepUi.SLATE, Color(0, 0, 0, 0), 0, pad, 0), DeepUi.pt(1.5) if DeepUi.phone else 3.0))
		add_theme_stylebox_override("panel", _style)
		var box := DeepUi.vbox(self, 1 if DeepUi.phone else 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ribbon = DeepUi.hbox(box, 4)
		_ribbon.custom_minimum_size.y = 0.0 if compact else 18.0
		_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ribbon_mark = DeepUi.icon(_ribbon, "star", DeepUi.glyph_px(11) if DeepUi.phone else 14.0, DeepUi.MUTED)
		_ribbon_words = DeepUi.label(_ribbon, "", 12, DeepUi.MUTED)
		_ribbon_words.clip_text = true
		_ribbon_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_ribbon.modulate.a = 0.0
		_art = Control.new()
		_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_art.custom_minimum_size.y = DeepUi.pt(24) if DeepUi.phone else 30.0
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.resized.connect(_fit_art)
		box.add_child(_art)
		_glow = DeepUi.glow(_art, Color.WHITE, 0.0, 1.0)
		_glow.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_thumb = Thumbs.GemThumb.new({}, 32.0)
		_art.add_child(_thumb)
		_cracks = Cracks.new()
		_art.add_child(_cracks)
		if compact:
			## A small card wears its verdict as a mark in the corner of the picture.
			box.remove_child(_ribbon)
			_art.add_child(_ribbon)
			_ribbon.position = Vector2.ZERO
			_ribbon_words.visible = false
		_name = DeepUi.label(box, "", 11 if DeepUi.phone else (13 if compact else 15), DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name.custom_minimum_size.x = 0.0
		_name.add_theme_font_override("font", DeepUi.bold_font())
		_sub = DeepUi.label(box, "", 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		_sub.clip_text = true
		_sub.visible = not compact
		_grade_row = DeepUi.hbox(box, int(DeepUi.pt(2)) if DeepUi.phone else 4)
		_grade_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_grade_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grade_row.custom_minimum_size.y = DeepUi.pt(16) if DeepUi.phone else (22.0 if compact else 24.0)
		if compact:
			_fate_row = _grade_row
		else:
			_fate_row = DeepUi.hbox(box, 4)
			_fate_row.alignment = BoxContainer.ALIGNMENT_CENTER
			_fate_row.custom_minimum_size.y = 26.0
		_fate_row.mouse_filter = Control.MOUSE_FILTER_PASS
		gui_input.connect(_input_on)
		Tips.hold(self, func() -> Variant:
			if _stone.is_empty():
				return false
			Inspector.stone(_stone)
			return true)

	func _input_on(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				table.focus_on(id)
			elif event.button_index == MOUSE_BUTTON_RIGHT and not _stone.is_empty():
				Inspector.stone(_stone)
				accept_event()

	func _fit_art() -> void:
		if compact:
			_ribbon.position = Vector2.ZERO
			_ribbon.size = _ribbon.get_combined_minimum_size()
		var edge: float = minf(_art.size.x, _art.size.y)
		if not bool(_stone.get("appraised", true)) and not DeepStone.is_geode(_stone):
			edge *= 1.3
		_thumb.size = Vector2(edge, edge)
		_thumb.position = (_art.size - _thumb.size) * 0.5
		var light: float = edge * 1.7
		_glow.size = Vector2(light, light)
		_glow.position = (_art.size - _glow.size) * 0.5
		_cracks.size = _thumb.size
		_cracks.position = _thumb.position
		if compact and _flag != null:
			_flag.size = _flag.get_combined_minimum_size()
			_flag.position = Vector2(maxf(0.0, _art.size.x - _flag.size.x), 0.0)

	func show_stone(stone: Dictionary, open: bool) -> void:
		## The stone as the card shows it: its name and its carat and Cut once read; its size
		## class (or the Geode's carats) before.
		_stone = stone
		_thumb.call("configure", stone)
		if _art.size.x > 0.0:
			_fit_art()
		if open:
			_name.text = DeepUi.skill_name(stone)
			_name.add_theme_color_override("font_color", GemMesh.tint(stone).lightened(0.35))
			_sub.text = "%d ct · %s" % [int(stone.get("carat", 1)), DeepContent.cut_name(int(stone.get("cut", 0)))]
		else:
			_name.text = (str(DeepStone.size_class(int(stone.get("carat", 1))).name) if not DeepStone.is_geode(stone) else "Geode") if DeepUi.phone else DeepStone.raw_name(stone)
			_name.add_theme_color_override("font_color", DeepUi.MUTED)
			if DeepStone.is_geode(stone):
				var carats: Array = DeepEconomy.geode_odds(stone.geode).get("carat", [1, 1])
				_sub.text = "%d–%d ct inside" % [int(carats[0]), int(carats[1])]
			else:
				_sub.text = str(DeepStone.size_class(int(stone.get("carat", 1))).range)
		_name.tooltip_text = _name.text

	func set_focus(on: bool) -> void:
		_focused = on
		var style: StyleBoxFlat = _style.duplicate()
		if on:
			## The one picked: lit slate between two bars of the accent, as a picked tile is
			## everywhere in the workshop. The bars lie inside its padding.
			style.bg_color = DeepUi.SLATE_HI
			style.border_color = DeepUi.ACCENT
			style.border_width_top = int(DeepUi.pt(2)) if DeepUi.phone else 4
			style.border_width_bottom = int(DeepUi.pt(1.5)) if DeepUi.phone else 3
		add_theme_stylebox_override("panel", style)

	func set_ribbon(glyph: String, words: String, tone: Color) -> void:
		_ribbon_mark.texture = load("res://view/gems/gem_icons.gd").texture(glyph, 64)
		_ribbon_mark.modulate = tone
		_ribbon_words.text = words
		_ribbon_words.add_theme_color_override("font_color", tone)
		_ribbon.tooltip_text = words
		_ribbon.modulate.a = 1.0

	func set_wanted(paid: int) -> void:
		## The gold flag and its sum on a stone that fills a commission (QH, December 7, 2026): it
		## is paid when the haul is settled, whatever becomes of the stone. 0 takes it off.
		if paid <= 0:
			if _flag != null:
				_flag.queue_free()
				_flag = null
			return
		if _flag == null:
			var phone: bool = DeepUi.phone
			_flag = PanelContainer.new()
			_flag.name = "CommissionFlag"
			_flag.mouse_filter = Control.MOUSE_FILTER_PASS
			var style := DeepUi.poster_box(DeepUi.GOLD_HI, Color(0, 0, 0, 0), 0.0, 4.0, 0.0)
			style.content_margin_left = DeepUi.pt(3) if phone else 6.0
			style.content_margin_right = DeepUi.pt(4) if phone else 8.0
			style.content_margin_top = 0.0
			style.content_margin_bottom = 0.0
			_flag.add_theme_stylebox_override("panel", style)
			var row := DeepUi.hbox(_flag, int(DeepUi.pt(2)) if phone else 4)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			DeepUi.icon(row, "flag", DeepUi.glyph_px(11) if phone else 12.0, DeepUi.INK).mouse_filter = Control.MOUSE_FILTER_IGNORE
			var said := DeepUi.label(row, "", 11 if phone else 12, DeepUi.INK)
			said.name = "Sum"
			said.add_theme_font_override("font", DeepUi.bold_font())
			said.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if compact:
				_art.add_child(_flag)
			else:
				_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				_ribbon.add_child(_flag)
		(_flag.find_child("Sum", true, false) as Label).text = "+%d" % paid
		_flag.tooltip_text = "Fills a commission: +%d gold, kept or sold" % paid
		if compact and _art.size.x > 0.0:
			_fit_art()

	func set_rough(on: bool, paid: int) -> void:
		## Set aside to be sold rough: said on the card, its fate shown early.
		if on:
			set_ribbon("scales", "Sell rough", DeepUi.TRADE)
			set_fate("scales", "Sell rough", "Rough", paid, DeepUi.TRADE, false)
		else:
			_ribbon.modulate.a = 0.0
			clear_fate()

	func set_grade(on: bool) -> void:
		for child in _grade_row.get_children():
			if child.has_meta("grade"):
				child.queue_free()
		if not on or _stone.is_empty():
			return
		var grade: Dictionary = DeepStone.grade(_stone)
		var tone: Color = DeepUi.tier_color(str(grade.tier))
		var said: String = "Grade %d of 100, %s" % [int(grade.score), str(DeepStone.TIER_NAMES.get(str(grade.tier), grade.tier))]
		var pill: Control
		if DeepUi.phone:
			## The phone's card has room for the number in its tier's color and the fate's mark.
			pill = DeepUi.stat(_grade_row, "star", str(int(grade.score)), tone, 11, said)
		else:
			var words: String = str(int(grade.score)) if compact else "%d %s" % [int(grade.score), str(DeepStone.TIER_NAMES.get(str(grade.tier), grade.tier))]
			pill = DeepUi.pill(_grade_row, "star", words, tone, 12, said)
		pill.set_meta("grade", true)
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_grade_row.move_child(pill, 0)

	func set_fate(glyph: String, words: String, short: String, price: int, tone: Color, risky: bool) -> void:
		clear_fate()
		var shown: String = words
		if DeepUi.phone:
			shown = ""
		elif compact:
			shown = ("+%d" % price) if price > 0 else short
		elif price > 0:
			shown = "%s +%d" % [words, price]
		var chip := DeepUi.pill(_fate_row, glyph, shown, DeepUi.BAD if risky else tone, 11 if DeepUi.phone else 12, ("%s · gives up the finer stone" % words) if risky else words)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.set_meta("fate", true)
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				table.open_menu(id, chip)
				chip.accept_event())

	func clear_fate() -> void:
		for child in _fate_row.get_children():
			if child.has_meta("fate"):
				child.queue_free()

	func crack(tone: Color, strength: float) -> void:
		## The rock shakes and light of its grade leaks out through the cracks.
		_cracks.tone = tone
		_cracks.strength = strength
		_cracks.visible = true
		_glow.modulate = Color(tone, 0.0)
		var tween := create_tween()
		tween.tween_property(_glow, "modulate:a", 0.25 + 0.6 * strength, 0.14)
		tween.parallel().tween_property(_cracks, "reveal", 1.0, 0.14)
		DeepUi.shake(_thumb, 3.0 + 3.0 * strength, 0.16)

	func open_up(known: Dictionary, tone: Color, rank: int) -> void:
		## The rock splits away in a spray and the gem shows.
		show_stone(known, true)
		_cracks.visible = false
		_cracks.reveal = 0.0
		var tween := create_tween()
		tween.tween_property(_glow, "modulate:a", 0.12 + 0.07 * float(rank), 0.6)
		_thumb.pivot_offset = _thumb.size * 0.5
		_thumb.scale = Vector2.ONE * 0.5
		var pop := _thumb.create_tween()
		pop.tween_property(_thumb, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if is_inside_tree():
			var heart: Vector2 = _art.position + _thumb.position + _thumb.size * 0.5
			DeepUi.burst(self, heart, tone.lightened(0.3), 14 + 10 * rank, 120.0 + 50.0 * float(rank), 0.6, 4.0 + float(rank))
			if rank >= 3:
				DeepUi.burst(self, heart, Color.WHITE, 16, 160.0, 0.6, 4.0)

	func stamp() -> void:
		## The grade drops onto the card large and lands.
		set_grade(true)
		for child in _grade_row.get_children():
			if child.has_meta("grade") and not child.is_queued_for_deletion():
				var pill: Control = child
				pill.modulate.a = 0.0
				var land := pill.create_tween()
				land.tween_interval(0.0)
				land.tween_callback(func() -> void:
					pill.pivot_offset = pill.size * 0.5
					pill.scale = Vector2.ONE * 2.1
					pill.rotation = -0.14)
				land.tween_property(pill, "modulate:a", 1.0, 0.06)
				land.parallel().tween_property(pill, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				land.parallel().tween_property(pill, "rotation", 0.0, 0.2)

	func flourish() -> void:
		## The verdict and fate coming on after the slide.
		_ribbon.modulate.a = 0.0
		_ribbon.create_tween().tween_property(_ribbon, "modulate:a", 1.0, 0.25)
		for child in _fate_row.get_children():
			if child.has_meta("fate"):
				DeepUi.pop_in(child, 0.0, 0.7, 0.25)

	func seal() -> void:
		## A commission's wax seal, pressed onto the card.
		var mark := Seal.new()
		var edge: float = minf(size.x, size.y) * 0.5
		mark.size = Vector2(edge, edge)
		mark.position = (size - mark.size) * 0.5
		mark.pivot_offset = mark.size * 0.5
		mark.scale = Vector2.ONE * 2.4
		mark.modulate.a = 0.0
		mark.z_index = 5
		add_child(mark)
		var tween := mark.create_tween()
		tween.tween_property(mark, "modulate:a", 1.0, 0.08)
		tween.parallel().tween_property(mark, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		DeepAudio.play("contract_seal", {"volume": 0.8, "gap": 0.05})

class Cracks extends Control:
	## Lines of light across a rock about to split, in its grade's color.
	var tone: Color = Color.WHITE
	var strength: float = 0.5
	var reveal: float = 0.0:
		set(value):
			reveal = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if reveal <= 0.0:
			return
		var w: float = size.x
		var h: float = size.y
		var main := PackedVector2Array([Vector2(w * 0.5, h * 0.12), Vector2(w * 0.44, h * 0.38), Vector2(w * 0.56, h * 0.56), Vector2(w * 0.46, h * 0.86)])
		var branch := PackedVector2Array([Vector2(w * 0.56, h * 0.56), Vector2(w * 0.74, h * 0.5)])
		var shown := PackedVector2Array()
		var count: int = maxi(2, int(ceil(float(main.size()) * reveal)))
		for index in range(mini(count, main.size())):
			shown.append(main[index])
		var width: float = maxf(1.5, w * (0.018 + 0.02 * strength))
		draw_polyline(shown, Color(tone, 0.35), width * 3.0, true)
		draw_polyline(shown, Color(tone.lightened(0.5), 0.95), width, true)
		if reveal > 0.6 and strength > 0.6:
			draw_polyline(branch, Color(tone.lightened(0.4), 0.8), width * 0.8, true)

class Seal extends Control:
	## A red wax seal with a flag pressed into it.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var centre: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.5
		draw_circle(centre, radius, Color("7a1f16"))
		draw_circle(centre, radius * 0.86, Color("c0392b"))
		draw_arc(centre, radius * 0.86, 0.0, TAU, 40, Color("e7604f"), maxf(1.0, radius * 0.08), true)
		var flag: Texture2D = load("res://view/gems/gem_icons.gd").texture("flag", 64)
		if flag != null:
			var edge: float = radius * 1.0
			draw_texture_rect(flag, Rect2(centre - Vector2(edge, edge) * 0.5, Vector2(edge, edge)), false, Color("ffd9cf"))
