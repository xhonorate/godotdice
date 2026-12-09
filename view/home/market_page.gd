extends RefCounted
## The Market: everything bought or paid for. The Poster layout (November 27, 2026,
## build/poster_impl/targets/market.png): the Geode on show large on the Market's green panel at
## the left, two tickets beside it turning between today's and the week's, and the green Crack it
## under both; the working area at the right holds the day's turn-over and Restock, the case of
## three cut and read stones as cards headed in their gem's color, and under it the bench (the
## Wheel, the Oven and the Flux, each once a day) and the commissions (three Wanted cards), in one
## tabbed box. The Wheel, the Oven and the Flux each open a page of their own; Escape or the way
## back returns to the counter.

const HomeParts = preload("res://view/home/home_parts.gd")
const StoneBrowser = preload("res://view/home/stone_browser.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const SocketRing = preload("res://view/battle/socket_ring.gd")
const Geode = preload("res://view/gems/geode.gd")
const GeodeMesh = preload("res://view/gems/geode_mesh.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const Rework = preload("res://view/gems/rework.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const VaultPage = preload("res://view/home/vault_page.gd")

## How many vault stones the Wheel's and the Oven's picker shows a page: three rows.
const PICK_PAGE: int = 33
## How tall the lamp over each stone in the case was (the phone's case still reads it).
const CASE_LAMP: float = 190.0
## How large the stone on the Wheel and in the Oven is drawn; a heavy one hangs well past it,
## so the room it stands in grows with the column.
const REWORK_EDGE: float = 150.0
## The violet an inclusion is written in, on the case and in the Oven.
const INCLUSION_TONE := Color("c58bff")
## The panel's parts on the desk (the mockup's `.qfm-pic`, `.qfm-tix`), in the panel's coordinates.
const GEODE_PIC := Rect2(26, 332, 322, 416)
const TICKETS := Rect2(368, 332, 302, 416)
## The working area's parts: the case's label and cards, the tabbed box under them.
const CASE_LABEL_Y: float = 98.0
const CASE_Y: float = 124.0
const CASE_SIZE := Vector2(236, 442)
const LOWER_Y: float = 600.0
const ROWS_Y: float = 662.0

static func build(home: Control, content: VBoxContainer) -> void:
	if DeepUi.phone:
		load("res://view/phone/market_phone.gd").build(home, content)
		return
	if not bool(home.profile.get("daily", {}).get("market_seen", false)) and home.profile.get("daily", null) is Dictionary:
		## Looking is enough: the Market's pip goes once it has been seen today.
		home.profile.daily.market_seen = true
		home.call_deferred("touch")
	match home._market_view:
		"wheel", "oven", "flux":
			_rework_page(home, content, machine_of(home._market_view))
		_:
			_counter(home, content)

static func machine_of(view: String) -> String:
	## What a machine's page works: the Wheel a stone's Cut, the Oven its Clarity, the Flux its carat.
	return {"wheel": "cut", "oven": "clarity", "flux": "carat"}.get(view, "cut")

static func machine(kind: String) -> Dictionary:
	## A machine's words: its name, where a stone is while it works, its mark, its key's verb, and
	## what the work does.
	match kind:
		"clarity":
			return {"title": "The Oven", "on": "In the oven", "in": "in the oven", "out": "out of the oven", "glyph": "flame", "verb": "Fire %s", "field": "Clarity",
				"work": "Its Clarity always moves, and what is frozen inside is drawn again."}
		"carat":
			return {"title": "The Flux", "on": "In the flux", "in": "in the flux", "out": "out of the flux", "glyph": "carat", "verb": "Grow %s", "field": "Carat",
				"work": "It gains a carat, now and then two or three, or it shatters: the heavier it is, the likelier. Never past 24."}
	return {"title": "The Wheel", "on": "On the wheel", "in": "on the wheel", "out": "off the wheel", "glyph": "cut", "verb": "Recut %s", "field": "Cut",
		"work": "Its Cut always moves, up or down. Nothing else changes."}

static func risk_short(stone: Dictionary, kind: String) -> String:
	## "1 in 25 shatter" on the Wheel and in the Oven; the Flux's, which grows with the stone's
	## weight, as a share: "26% shatter".
	if kind == "carat":
		return "%d%% shatter" % roundi(DeepEconomy.flux_break_pct(int(stone.get("carat", 1))))
	return "1 in %d shatter" % roundi(100.0 / maxf(0.01, DeepEconomy.rework_break_pct()))

static func risk_line(stone: Dictionary, kind: String) -> String:
	## The risk as a sentence: "1 in 25 stones shatter on the wheel."; the Flux's for this stone,
	## or (none picked) from its lightest to its heaviest.
	var words: Dictionary = machine(kind)
	if kind == "carat":
		if stone.is_empty():
			return "From %d%% at 1 carat to %d%% at 23 it shatters %s." % [roundi(DeepEconomy.flux_break_pct(1)), roundi(DeepEconomy.flux_break_pct(23)), words["in"]]
		return "At %d carats, %d%% shatter %s." % [int(stone.get("carat", 1)), roundi(DeepEconomy.flux_break_pct(int(stone.get("carat", 1)))), words["in"]]
	return "1 in %d stones shatter %s." % [roundi(100.0 / maxf(0.01, DeepEconomy.rework_break_pct())), words["in"]]

static func _rung_label(kind: String, rung: int) -> String:
	match kind:
		"carat":
			return "%d ct" % rung
		"clarity":
			return str(DeepContent.clarities()[rung].get("name", ""))
	return str(DeepContent.cuts()[rung].get("name", ""))

static func _rung_tone(kind: String, rung: int, from: int = 0) -> Color:
	match kind:
		"carat":
			return DeepUi.ACCENT.lerp(DeepUi.GOOD, clampf(float(rung - from) / 3.0, 0.0, 1.0))
		"clarity":
			return _clarity_tone(rung)
	return _cut_tone(rung)

static func place_status(home: Control) -> Dictionary:
	## The Market's line on the menu and the rail: a stone waiting in the haul that fills a
	## commission, else what it sells; its badge those stones, else a dot until it has been looked
	## at today. A stone in the vault never counts (card N7, December 6, 2026).
	var ready: int = DeepEconomy.ready_count(home.profile)
	if ready > 0:
		return {"line": "%s in your haul" % DeepUi.plural(ready, "commission stone"), "badge": ready}
	var unseen: bool = not bool(home.profile.get("daily", {}).get("market_seen", false))
	return {"line": "Geodes · Wheel · Oven · Flux", "badge": -1 if unseen else 0}

static func _head(home: Control, content: VBoxContainer, title: String, back: bool) -> HBoxContainer:
	var head := DeepUi.hbox(content, 12)
	if back:
		## The way back to the counter is the key a way back is everywhere (DeepUi.way_out,
		## November 9, 2026), the Market's own mark on it.
		## The same step back as Escape: a reveal still playing lands first, then the counter.
		var way := DeepUi.way_out("Market", func() -> void: home._step_back(), true, "Back to the counter (Esc)", "geode", false, false)
		way.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(way)
	## The page's name as a leaning name over its title strip, the Poster way.
	var named := DeepUi.title_strip(head, title, 30, HomeParts.page_tone("market"), DeepUi.INK)
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.spacer(head)
	home.enter(head)
	return head

# --- the counter -------------------------------------------------------------------------------------

static func shown_geode(home: Control) -> Dictionary:
	## The Geode on show: today's or the week's, as the tickets were last turned (today's first).
	var shelf: Array = DeepEconomy.shelf(home.profile)
	if shelf.is_empty():
		return {}
	var week: bool = str(home.get_meta("market_geode", "today")) == "week"
	for geode in shelf:
		if bool(geode.get("weekly", false)) == week:
			return geode
	return shelf[0]

static func _counter(home: Control, content: VBoxContainer) -> void:
	## Back at the counter, the Wheel's and the Oven's pages have been left: their last result
	## and the place held for the stone in their picker go.
	home._rework_done = {}
	home._rework_hold = {}
	var areas: Dictionary = home.areas()
	var panel: Control = areas.panel
	var work: Control = areas.work
	var wide: float = (areas.work_box as Rect2).size.x
	var foot: float = (areas.work_box as Rect2).end.y
	## The Geode on show, its tickets and Crack it: a part of its own (see home.region).
	var holder := Control.new()
	holder.name = "MarketGeode"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(holder)
	home.region(holder, "market_geode", func(h: Control) -> void: _geode_panel(home, h))
	## A Geode gone from the shelf (restocked, a new day) is let go with its view.
	var shelf: Array = DeepEconomy.shelf(home.profile)
	home.let_go_kept("shelf|", shelf.map(func(g: Dictionary) -> String: return _shelf_key(g)))
	## The day's turn-over and Restock, on the top row left of the gold.
	var stock := DeepUi.hbox(work, 16)
	stock.name = "MarketStock"
	stock.position = Vector2(0, 22)
	stock.size = Vector2(380, 48)
	_stock(home, stock)
	DeepUi.small_label(work, "Cut and appraised today", DeepUi.DIM).position = Vector2(0, CASE_LABEL_Y)
	if not DeepUi.phone:
		var shift := DeepUi.label(work, "Hold Shift over one to compare it with yours", 13, DeepUi.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		shift.position = Vector2(wide - 420.0, CASE_LABEL_Y - 3.0)
		shift.size = Vector2(420, 20)
	## The case: three cards in a row (region market_case).
	var case_box := DeepUi.hbox(work, 14)
	case_box.name = "MarketCase"
	case_box.position = Vector2(0, CASE_Y)
	case_box.size = Vector2(wide, CASE_SIZE.y)
	home.region(case_box, "market_case", func(h: Control) -> void: _case_cards(home, h, CASE_SIZE))
	## The bench and the commissions share a tabbed box.
	var lower := DeepUi.hbox(work, 20)
	lower.name = "MarketLower"
	lower.position = Vector2(0, LOWER_Y)
	lower.size = Vector2(wide, 46)
	var rows := DeepUi.vbox(work, 9)
	rows.name = "MarketRows"
	rows.position = Vector2(0, ROWS_Y)
	rows.size = Vector2(wide, foot - ROWS_Y)
	home.region(rows, "market_commissions", func(h: Control) -> void:
		_lower_tabs(home, lower)
		if str(home.get_meta("market_box", "bench")) == "commissions":
			_commission_rows(home, h)
		else:
			_bench_rows(home, h))

static func _stock(home: Control, row: HBoxContainer) -> void:
	## When the market turns over by itself, and Restock (once a day, for gold).
	var left: int = DeepEconomy.seconds_to_tomorrow()
	var timer := DeepUi.stat(row, "hourglass", "New stock in %dh %02dm" % [left / 3600, (left % 3600) / 60], DeepUi.MUTED, 15, "Today's Geode, the case, and the commissions turn over at midnight UTC.")
	timer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	timer.mouse_filter = Control.MOUSE_FILTER_PASS
	var price: int = DeepEconomy.restock_price()
	var done: bool = DeepEconomy.restocked_today(home.profile)
	var gold: int = int(home.profile.get("gold", 0))
	var restock: Button
	if done:
		restock = DeepUi.quiet_button(row, "reroll", "Restocked today", Callable(), false, 15)
		restock.disabled = true
	else:
		restock = DeepUi.price_button(row, "Restock now", price, func() -> void:
			if bool(DeepEconomy.restock(home.profile).get("ok", false)):
				DeepAudio.play("buy")
				home.profile_changed.emit(), gold >= price, "coin")
		restock.icon = GemIcons.texture("reroll", GemIcons.baked_size(24.0))
		restock.add_theme_constant_override("icon_max_width", 18)
		home.gold_gate(restock, price)
	restock.name = "Restock"
	restock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restock.tooltip_text = restock_words(done) + ("" if done or gold >= price else "\nYou have %d gold." % gold)

static func restock_words(done: bool) -> String:
	## What the restock does (K8, November 16, 2026: it is also the way to a second go at the
	## Wheel and the Oven, and to another Geode of the day). Desk and phone.
	if done:
		return "The market can be restocked once a day. It turns over by itself at midnight UTC."
	return "A new case, a new Geode, and three new commissions. The Wheel and the Oven open again.\nOnce a day. The market turns over by itself at midnight UTC."

static func _favorite_in(home: Control, skills: Array) -> bool:
	var favorites: Array = DeepProfile.favorites(home.profile)
	return skills.any(func(k: Variant) -> bool: return favorites.has(str(k)))

static func _shelf_key(geode: Dictionary) -> String:
	return "shelf|" + GeodeMesh.key_of(geode, Geode.theme_tone(geode))

static func _shelf_art(home: Control, geode: Dictionary) -> Control:
	## A shelf Geode's own 3D view, kept from one drawing of the counter to the next
	## (home.kept): each is a world of its own, with shadows, contact shade and glow, and the
	## shelf is drawn again on every visit and every purchase.
	var tone: Color = Geode.theme_tone(geode)
	return home.kept(_shelf_key(geode), func() -> Control: return Geode.Art.new(geode, tone))

static func prewarm(home: Control) -> void:
	## Readies what the Market shows before it is first opened, while the workshop is being
	## looked at: the case's photographs are taken, and the shelf's Geodes are cut and drawn
	## for a few frames off the edge of the screen, then put aside for the counter to take.
	## A first open on a cold start compiled everything a Geode is drawn with and stopped the
	## game for a second and more.
	for entry in DeepEconomy.case_stones(home.profile):
		var stone: Dictionary = entry.get("stone", {})
		if not stone.is_empty():
			Thumbs.request(Thumbs.gem_key(stone), "gem", {"stone": stone}, func(_texture: Texture2D) -> void: pass)
	var parked: Array = []
	for geode in DeepEconomy.shelf(home.profile):
		## One already on the counter (the Market opened first) stays there: home.kept would
		## lift it off the page.
		var placed: Variant = home._kept.get(_shelf_key(geode), null)
		if is_instance_valid(placed) and (placed as Node).get_parent() != null:
			continue
		var art: Control = _shelf_art(home, geode)
		art.position = Vector2(-6000.0 - 400.0 * parked.size(), -6000.0)
		art.size = Vector2(276, 130)
		home.add_child(art)
		parked.append(art)
	var tree: SceneTree = home.get_tree()
	## Until each is cut (on a worker) and has drawn a few frames, or the counter has taken it.
	var drawn: int = 0
	for _i in range(300):
		await tree.process_frame
		var waiting: bool = parked.any(func(art: Variant) -> bool:
			return is_instance_valid(art) and (art as Node).get_parent() == home and (art.get("_built") as Dictionary).is_empty())
		drawn = 0 if waiting else drawn + 1
		if drawn >= 6:
			break
	for art in parked:
		if is_instance_valid(art) and (art as Node).get_parent() == home:
			home.remove_child(art)

static func _geode_words(geode: Dictionary) -> Array:
	## What a Geode is said to hold, as [label, value, tooltip] facts: its carats, and the week's
	## Cut it promises.
	var odds: Dictionary = DeepEconomy.geode_odds(geode)
	var carats: Array = odds.get("carat", [1, 1])
	var out: Array = [["Carat", "%d to %d" % [int(carats[0]), int(carats[1])], "The stone inside weighs this much"]]
	if bool(geode.get("weekly", false)):
		var need: String = DeepEconomy.need_text({"kind": "cut", "value": int(DeepContent.constant("geode_week_min_cut", 3))})
		out.append(["Cut", need.left(1).to_upper() + need.substr(1).replace(" cut", ""), "The stone inside is cut this well at the least"])
	return out

static func _geode_panel(home: Control, holder: Control) -> void:
	## The Geode on show (the mockup's `.qfm-pic`), its two tickets and Crack it.
	var geode: Dictionary = shown_geode(home)
	if geode.is_empty():
		home.panel_name(holder, "Geodes", VaultPage.name_size("Geodes"))
		home.panel_strip(holder, "None on the shelf")
		var card := DeepUi.plate(holder, "green", 26.0)
		card.position = Vector2(26, 332)
		card.custom_minimum_size = Vector2(644, 160)
		DeepUi.wrap(card, "Geodes come from the mines you have opened: today's, from one mine's rock or of one color, and the week's.", 18, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, 580)
		return
	var named: String = Geode.geode_name(geode)
	home.panel_name(holder, named, VaultPage.name_size(named))
	home.panel_strip(holder, Geode.geode_line(geode))
	var bought: bool = bool(geode.get("bought", false))
	var fam: Dictionary = DeepUi.family(home.tone())
	var plate := VaultPage.Facets.new(fam.shadow, 0.2, 0.14, 16.0, DeepUi.SLATE_HI)
	plate.name = "GeodePlate"
	plate.position = GEODE_PIC.position
	plate.size = GEODE_PIC.size
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	plate.tooltip_text = DeepUi.phone_words("Right-click for what it can hold, and how likely each thing is")
	holder.add_child(plate)
	var look_close := func() -> void: load("res://view/inspect/inspector.gd").geode(geode, {"profile": home.profile})
	plate.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			look_close.call()
			plate.accept_event())
	Tips.hold(plate, look_close)
	var art: Control = _shelf_art(home, geode)
	art.custom_minimum_size = Vector2.ZERO
	art.position = Vector2(36, 50)
	art.size = Vector2(GEODE_PIC.size.x - 72.0, 230)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(art)
	art.set("open", bought)
	art.call("_redraw")
	_still(art)
	art.set("hover", 0.0)
	## Its facts at the plate's foot: the carats, and the week's Cut.
	var nums := DeepUi.hbox(plate, 18)
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	nums.position = Vector2(20, GEODE_PIC.size.y - 120.0)
	nums.size = Vector2(GEODE_PIC.size.x - 40.0, 80)
	var facts: Array = _geode_words(geode)
	for index in range(facts.size()):
		var fact: Array = facts[index]
		if index > 0:
			var rule := ColorRect.new()
			rule.color = DeepUi.LINE
			rule.custom_minimum_size = Vector2(2, 38)
			rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			nums.add_child(rule)
		var cell := DeepUi.vbox(nums, 6)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.tooltip_text = str(fact[2])
		DeepUi.small_label(cell, str(fact[0]), DeepUi.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var value := DeepUi.label(cell, str(fact[1]) + (" ct" if str(fact[0]) == "Carat" else ""), 24 if facts.size() == 1 else 22, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		value.add_theme_font_override("font", DeepUi.bold_font())
		if not DeepUi.headless():
			value.material = DeepUi.lean_material()
	if _favorite_in(home, DeepEconomy.geode_pool(geode)):
		var fav := DeepUi.pill(plate, "star", "Can hold a favorite", DeepUi.GOLD_HI, 14, "It can hold one of your favorites, starred in the vault.")
		fav.position = Vector2(GEODE_PIC.size.x * 0.5 - 90.0, 26)
	home.enter(plate, 0.12)
	_tickets(home, holder, geode)
	_crack_row(home, holder, geode, art)

static func _tickets(home: Control, holder: Control, shown: Dictionary) -> void:
	## Today's and the week's (the mockup's `.qfm-tk`): the one on show paper with a pointer at
	## the Geode and a green check, the other ink; a press turns the panel to it.
	var column := DeepUi.vbox(holder, 18)
	column.name = "Tickets"
	column.position = TICKETS.position
	column.size = TICKETS.size
	for geode in DeepEconomy.shelf(home.profile):
		var on: bool = str(geode.get("id", "")) == str(shown.get("id", ""))
		var weekly: bool = bool(geode.get("weekly", false))
		var ticket := Ticket.new(geode, on, home.tone())
		ticket.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ticket.name = "Ticket_" + ("week" if weekly else "today")
		column.add_child(ticket)
		ticket.chosen.connect(func() -> void:
			if on:
				return
			DeepAudio.play("ui_tab")
			home.set_meta("market_geode", "week" if weekly else "today")
			if not home.redraw(["market_geode"]):
				home._render())
	home.enter(column, 0.2)

class Ticket extends Control:
	## One Geode's ticket: "Today's" or "This week's" in the display face, a chip under it (one mine,
	## one color, days left, opened), its Geode's mark in a window at its foot, a check when shown.
	signal chosen
	var geode: Dictionary
	var on: bool
	var field: Color
	var _hover: bool = false
	var _focus: bool = false
	func _init(shelf_geode: Dictionary, shown: bool, tone: Color) -> void:
		geode = shelf_geode
		on = shown
		field = tone
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not on else Control.CURSOR_ARROW
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = Vector2(0, DeepUi.pt(96) if DeepUi.phone else 150.0)
		tooltip_text = "On show" if on else DeepUi.phone_words("Click to show %s" % ("this week's Geode" if bool(geode.get("weekly", false)) else "today's Geode"))
		mouse_entered.connect(func() -> void:
			_hover = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hover = false
			queue_redraw())
		focus_entered.connect(func() -> void:
			_focus = not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			queue_redraw())
		focus_exited.connect(func() -> void:
			_focus = false
			queue_redraw())
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (event as InputEventMouseButton).pressed:
			accept_event()
			chosen.emit()
		elif event.is_action_pressed("ui_accept"):
			accept_event()
			chosen.emit()
	func _k() -> float:
		return DeepUi.PT if DeepUi.phone else 1.0
	func _chip() -> String:
		if bool(geode.get("bought", false)):
			return "Opened"
		if bool(geode.get("weekly", false)):
			return DeepUi.plural(DeepEconomy.featured_days_left(DeepEconomy.today()), "day") + " left"
		return "one color" if str(geode.get("kind", "")) == "color" else "one mine"
	func _draw() -> void:
		var k: float = _k()
		var lean: float = 10.0 * k
		var r := Rect2(Vector2.ZERO, size)
		var shape := PackedVector2Array([Vector2(lean, 0), Vector2(r.end.x, 0), Vector2(r.end.x - lean, r.end.y), Vector2(0, r.end.y)])
		var shade: Color = DeepUi.family(field).shadow
		var depth: float = 10.0 * k
		var shadow := PackedVector2Array()
		for point in shape:
			shadow.append(point + Vector2(depth, depth))
		draw_colored_polygon(shadow, shade)
		var fill: Color = DeepUi.PAPER if on else (DeepUi.SLATE if _hover else DeepUi.INK)
		draw_colored_polygon(shape, fill)
		if on:
			## The pointer at the Geode on show.
			var mid: float = size.y * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(3 * k, mid - 16 * k), Vector2(3 * k, mid + 16 * k), Vector2(-12 * k, mid)]), DeepUi.PAPER)
		var ink: Color = DeepUi.INK if on else DeepUi.PAPER
		var face: Font = DeepUi.display_font()
		var px: int = int(round(40.0 * k)) if not DeepUi.phone else int(DeepUi.pt(24))
		var words: String = "This week's" if bool(geode.get("weekly", false)) else "Today's"
		var base := Vector2(26 * k, 30 * k + px * 0.82)
		draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.14, 1), base))
		draw_string(face, Vector2.ZERO, words, HORIZONTAL_ALIGNMENT_LEFT, size.x - 40 * k, px, ink)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var bold: Font = DeepUi.bold_font()
		var cpx: int = DeepUi.readable(15) if not DeepUi.phone else DeepUi.readable(11)
		var chip_text: String = _chip()
		var cw: float = bold.get_string_size(chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cpx).x + 20 * k
		var chip := Rect2(Vector2(26 * k, base.y + 12 * k), Vector2(cw, cpx + 12 * k))
		draw_colored_polygon(PackedVector2Array([chip.position + Vector2(5 * k, 0), Vector2(chip.end.x, chip.position.y), chip.end - Vector2(5 * k, 0), Vector2(chip.position.x, chip.end.y)]), DeepUi.INK if on else DeepUi.SLATE_HI)
		draw_string(bold, chip.position + Vector2(10 * k, cpx * 0.92 + 4 * k), chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cpx, DeepUi.PAPER if on else DeepUi.MUTED)
		## Its Geode's mark in a window at the foot, right.
		var win := Rect2(Vector2(size.x - 18 * k - 112 * k, size.y - 14 * k - 80 * k), Vector2(112 * k, 80 * k))
		if win.position.x > chip.end.x + 4 * k and win.position.y > base.y + 4 * k:
			var cut: float = 16 * k
			var oct := PackedVector2Array([win.position + Vector2(cut, 0), Vector2(win.end.x - cut, win.position.y), Vector2(win.end.x, win.position.y + cut), Vector2(win.end.x, win.end.y - cut),
				Vector2(win.end.x - cut, win.end.y), Vector2(win.position.x + cut, win.end.y), Vector2(win.position.x, win.end.y - cut), Vector2(win.position.x, win.position.y + cut)])
			draw_colored_polygon(oct, DeepUi.INK if on else DeepUi.LINE)
			var mark: Texture2D = GemIcons.texture("split_geode" if bool(geode.get("bought", false)) else "geode", GemIcons.baked_size(64.0))
			var edge: float = 58 * k
			draw_texture_rect(mark, Rect2(win.get_center() - Vector2(edge, edge) * 0.5, Vector2(edge, edge)), false, Geode.theme_tone(geode).lightened(0.15))
		## The cue: a check in a green disc on the one on show, an empty ring on the other.
		var cue := Vector2(26 * k + 17 * k, size.y - 22 * k - 17 * k)
		if cue.y > chip.end.y + 18 * k:
			if on:
				draw_circle(cue, 17 * k, DeepUi.GO, true, -1.0, true)
				var check: Texture2D = GemIcons.texture("check", GemIcons.baked_size(32.0))
				draw_texture_rect(check, Rect2(cue - Vector2(10, 10) * k, Vector2(20, 20) * k), false, DeepUi.INK)
			else:
				draw_arc(cue, 15.5 * k, 0, TAU, 32, DeepUi.LINE, 3.0 * k, true)
		if _focus and has_focus():
			var ring := shape.duplicate()
			ring.append(shape[0])
			for index in range(ring.size()):
				ring[index] = ring[index] + (ring[index] - size * 0.5).normalized() * 5.0
			draw_polyline(ring, DeepUi.PAPER, 3.0, true)

static func _crack_row(home: Control, holder: Control, geode: Dictionary, art: Control) -> void:
	## Crack it, the green one, with its price, the row's width (its odds are its close look, a
	## right-click or a hold on the Geode: the Market has no Odds button). An opened Geode says
	## what it held instead.
	var row: HBoxContainer = home.panel_actions(holder)
	var bought: bool = bool(geode.get("bought", false))
	if bought:
		var plate := PanelContainer.new()
		var style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 10.0, 0.0)
		style.content_margin_left = 22
		style.content_margin_right = 22
		plate.add_theme_stylebox_override("panel", style)
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(plate)
		var line := DeepUi.hbox(plate, 14)
		var held: Dictionary = geode.get("stone", {}).duplicate(true)
		held.appraised = true
		if not held.is_empty() and held.has("skill"):
			StoneCard.mini(line, held, 56.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var words := DeepUi.vbox(line, 2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		DeepUi.label(words, "Opened" + (": it held %s" % DeepStone.name(held) if held.has("skill") else ""), 18, DeepUi.PAPER).add_theme_font_override("font", DeepUi.bold_font())
		## Today's opened: a restock puts a new one on the shelf (K8, November 16, 2026).
		var reopens: bool = not bool(geode.get("weekly", false)) and not DeepEconomy.restocked_today(home.profile)
		DeepUi.label(words, "A restock brings another." if reopens else ("Another next week." if bool(geode.get("weekly", false)) else "Another tomorrow."), 15, DeepUi.MUTED)
		return
	var price: int = int(geode.get("price", 0))
	var gold: int = int(home.profile.get("gold", 0))
	var crack := DeepUi.go_button(row, "pickaxe", "Crack it", func() -> void: crack_geode(home, geode))
	crack.name = "CrackIt"
	crack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_price(crack, price, gold >= price)
	DeepUi.voice(crack, "geode_crack")
	crack.disabled = gold < price
	home.gold_gate(crack, price)
	crack.tooltip_text = "Buys it and cracks it open, three blows." if not crack.disabled else "You have %d gold. This Geode costs %d." % [gold, price]
	crack.mouse_entered.connect(func() -> void:
		if not crack.disabled and is_instance_valid(art):
			_still(art)
			var tween := art.create_tween()
			tween.tween_property(art, "hover", 1.0, 0.2)
			art.set_meta("lean", tween))
	crack.mouse_exited.connect(func() -> void:
		if is_instance_valid(art):
			_still(art)
			var tween := art.create_tween()
			tween.tween_property(art, "hover", 0.0, 0.3)
			art.set_meta("lean", tween))
	home.enter(row, 0.3)

static func go_price(b: Button, price: int, afford: bool) -> void:
	## The price on the green action, after its words (the mockup's "CRACK IT  ◎ 170"): a coin and
	## the sum in bold italic ink, coral when the purse cannot meet it.
	var words: Node = b.get_node_or_null("Words")
	if words == null:
		DeepUi.priced(b, str(price))
		return
	var tone: Color = DeepUi.INK if afford else DeepUi.CORAL_SHADOW
	DeepUi.gap(words, DeepUi.gap_px(6))
	## On the phone at the Primary tier's words (review B1), not the desk's 30.
	var asked: int = DeepUi.PHONE_PRIMARY_TEXT if DeepUi.phone else 30
	DeepUi.icon(words, "coin", DeepUi.glyph_px(asked - 2, 0), tone).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sum := DeepUi.label(words, str(price), asked, tone)
	sum.name = "Price"
	sum.add_theme_font_override("font", DeepUi.bold_font())
	if not DeepUi.headless():
		sum.material = DeepUi.lean_material()

static func _still(art: Control) -> void:
	## Stops a shelf Geode's lean toward its Crack it button where it is.
	var tween: Variant = art.get_meta("lean") if art.has_meta("lean") else null
	if tween is Tween and (tween as Tween).is_valid():
		(tween as Tween).kill()

static func crack_geode(home: Control, geode: Dictionary) -> void:
	## Pays for a Geode and cracks it: the stone is on the tray before the first blow, so the
	## ceremony is only the showing, and the choice at its end is made on the spot.
	var opened: Dictionary = DeepEconomy.open_geode(home.profile, str(geode.get("id", "")))
	if not bool(opened.get("ok", false)):
		return
	var made: Dictionary = opened.stone
	home.touch()
	Geode.open(opened.geode, made, {"spotlight": true, "actions": found_actions(home, made), "owned": DeepProfile.owned(home.profile, str(made.get("skill", ""))), "slot": slot_of(home, made)}, func() -> void: home.profile_changed.emit())
	if DeepUi.headless():
		home.profile_changed.emit()

static func found_actions(home: Control, made: Dictionary) -> Array:
	## What can be done the moment a Geode's or a contract's stone is read, as the spotlight's
	## buttons: the stone's fates (Homecoming.single_actions), and a way out that leaves it
	## waiting in the vault's Unappraised view.
	var Homecoming: Script = load("res://view/home/homecoming.gd")
	var out: Array = Homecoming.single_actions(home, made)
	out.append({"label": "Decide later", "glyph": "chest", "dismiss": true, "tone": DeepUi.MUTED, "caption": "It waits in the vault, unappraised", "call": func() -> void: pass})
	return out

static func case_find_actions(home: Control, stone: Dictionary) -> Array:
	## The way on from a first find bought from the case (K9 round 3, November 16, 2026): put it
	## in the delver going down's loadout (set at once in the first empty socket it fits, or the
	## sockets opened with it ready when none is empty), or not now. Nothing is set unasked.
	var who: String = str(home.profile.get("current_character", DeepContent.starter_character()))
	var skill: String = str(stone.get("skill", ""))
	var name: String = str(DeepContent.character(who).get("name", who))
	var out: Array = []
	var empty: int = load("res://view/home/delvers_page.gd")._empty_fit(home, who, skill)
	if empty >= 0:
		out.append({"label": "Set in socket %d" % (empty + 1), "glyph": "gem", "tone": DeepUi.GOOD, "main": true, "caption": "In %s's loadout" % name, "sound": "dice_lock",
			"call": func() -> void: home.set_socket(who, empty, skill, "")})
	else:
		var socket: int = VaultPage._first_fit(home, who, skill)
		out.append({"label": "Socket it", "glyph": "person", "tone": DeepUi.ACCENT, "main": true, "caption": "Opens %s's sockets" % name,
			"call": func() -> void: home.edit_loadout(who, socket, skill)})
	out.append({"label": "Not now", "glyph": "chest", "dismiss": true, "tone": DeepUi.MUTED, "caption": "It waits in the vault", "call": func() -> void: pass})
	return out

static func slot_of(home: Control, made: Dictionary) -> Dictionary:
	## The place a stone of a skill not kept yet takes in the vault, for the spotlight's side.
	if not DeepProfile.owned(home.profile, str(made.get("skill", ""))).is_empty():
		return {}
	return {"color": DeepProfile._owned_of_color(home.profile, DeepStone.color(made)), "vault": [home.profile.get("vault", {}).size(), DeepProfile.known_skills(home.profile).size()]}

# --- the case: three cards ----------------------------------------------------------------------------

static func _case_cards(home: Control, row: Control, card_size: Vector2) -> void:
	## The case's stones as cards headed in their own gem's color (the mockup's `.qfm-sc`).
	var stock: Array = DeepEconomy.case_stones(home.profile)
	if stock.is_empty():
		DeepUi.wrap(row, "The case is stocked from the mines you have opened.", 15, DeepUi.DIM)
		return
	var favorites: Array = DeepProfile.favorites(home.profile)
	var spread: Array = []
	var index: int = 0
	## One picture height for the row: the least any card's words leave, so the three stand level.
	## A row of wordy stones (long rules, heavy carat lines, three inclusions) sets its rules a size
	## smaller before the pictures go under the least they can stand at.
	var effect_size: int = 17 if not DeepUi.phone else 12
	var pic_h: float = 1000.0
	for entry in stock:
		pic_h = minf(pic_h, _case_room(home, entry, card_size, effect_size))
	if pic_h < (DeepUi.pt(44) if DeepUi.phone else 72.0):
		effect_size -= 2 if not DeepUi.phone else 1
		pic_h = 1000.0
		for entry in stock:
			pic_h = minf(pic_h, _case_room(home, entry, card_size, effect_size))
	pic_h = clampf(pic_h, DeepUi.pt(36) if DeepUi.phone else 52.0, DeepUi.pt(90) if DeepUi.phone else 160.0)
	for entry in stock:
		var card: Control = _case_card(home, row, entry, favorites, card_size, spread, pic_h, effect_size)
		home.enter(card, 0.1 + 0.05 * index)
		index += 1
	if not spread.is_empty():
		## Again whenever the case itself changes size (the window does).
		row.resized.connect(func() -> void: _spread_reads(row, spread))
		_spread_reads(row, spread)

static func _case_room(home: Control, entry: Dictionary, card_size: Vector2, effect_size: int) -> float:
	## How tall a card's picture can stand: as tall as the mockup's where the words leave room.
	var stone: Dictionary = entry.stone
	var phone: bool = DeepUi.phone
	var sold: bool = bool(entry.get("bought", false))
	var own: Dictionary = DeepProfile.owned(home.profile, str(stone.get("skill", "")))
	var inner_w: float = card_size.x - (DeepUi.gap_px(18) * 2.0 if not phone else DeepUi.pt(18))
	var words_h: float = _case_words(stone, inner_w, effect_size)
	var head_h: float = DeepUi.pt(40) if phone else 60.0
	var buy_h: float = DeepUi.pt(36) if phone else 52.0
	var yours_h: float = 0.0 if own.is_empty() or sold else (DeepUi.pt(30) if phone else 46.0)
	var parts: int = 4 + DeepStone.proc_lines(stone, {}).size() + stone.get("inclusions", []).size() + (0 if own.is_empty() or sold else 1)
	return card_size.y - head_h - DeepUi.gap_px(14) * 2.0 - buy_h - yours_h - words_h - 8.0 * float(parts) - 6.0

static func _case_words(stone: Dictionary, width: float, size_eff: int) -> float:
	## How tall the words under a case card's picture stand, worked out from the fonts.
	var bold: Font = DeepUi.bold_font()
	var body: Font = DeepUi.body_font()
	var line := func(px: int, font: Font) -> float: return ceilf(font.get_height(px)) + 1.0
	var total: float = line.call(DeepUi.readable(15), bold)
	total += 8.0 + float(VaultPage._lines(VaultPage._plain(DeepStone.text(stone, {})), DeepUi.readable(size_eff), width, bold)) * line.call(DeepUi.readable(size_eff), bold)
	for entry in DeepStone.proc_lines(stone, {}):
		total += 8.0 + float(VaultPage._lines(str(entry.text), DeepUi.readable(14), width - 26.0, bold)) * line.call(DeepUi.readable(14), bold)
	for _key in stone.get("inclusions", []):
		total += 8.0 + line.call(DeepUi.readable(14), body)
	return total

static func _case_card(home: Control, row: Control, entry: Dictionary, favorites: Array, card_size: Vector2, spread: Array, pic_h: float, effect_size: int) -> Control:
	var stone: Dictionary = entry.stone
	var skill: String = str(stone.get("skill", ""))
	var sold: bool = bool(entry.get("bought", false))
	var own: Dictionary = DeepProfile.owned(home.profile, skill)
	var grade: Dictionary = DeepStone.grade(stone)
	var phone: bool = DeepUi.phone
	var card := DeepUi.headed_card(row, DeepStone.color(stone), "", DeepUi.skill_name(stone), Callable(), card_size.x)
	card.name = "CaseCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = card_size.y
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	if own.is_empty():
		var fresh := PanelContainer.new()
		var fresh_style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 3.0, 0.0)
		fresh_style.content_margin_left = 7
		fresh_style.content_margin_right = 7
		fresh.add_theme_stylebox_override("panel", fresh_style)
		fresh.tooltip_text = "New to your vault: you keep no %s yet" % DeepUi.skill_name(stone)
		fresh.mouse_filter = Control.MOUSE_FILTER_PASS
		card.head_row.add_child(fresh)
		var word := DeepUi.label(fresh, "NEW", 13, DeepUi.GO_HI)
		word.add_theme_font_override("font", DeepUi.bold_font())
	if favorites.has(skill):
		DeepUi.icon(card.head_row, "star", 18, DeepUi.INK if DeepUi.family(DeepStone.color(stone)).ink == DeepUi.INK else DeepUi.GOLD_HI, "One of your favorites")
	var body: VBoxContainer = card.body
	## The picture stands only as tall as the row's wordiest card leaves room for (`_case_room`).
	var inner_w: float = card_size.x - (DeepUi.gap_px(18) * 2.0 if not phone else DeepUi.pt(18))
	var buy_h: float = DeepUi.pt(36) if phone else 52.0
	## Its picture on a hexagon of slate, live under the pointer, right-click for its close look.
	var stand := HexStand.new()
	stand.custom_minimum_size = Vector2(0, pic_h)
	body.add_child(stand)
	var edge: float = minf(pic_h * 0.86, inner_w * 0.6)
	var thumb := Thumbs.GemThumb.new(stone, edge)
	thumb.set_anchors_preset(Control.PRESET_CENTER)
	thumb.custom_minimum_size = Vector2(edge, edge)
	thumb.position = Vector2(-edge * 0.5, -edge * 0.5)
	thumb.size = Vector2(edge, edge)
	thumb.tooltip_text = DeepStone.name(stone) + "\n" + DeepUi.phone_words("Right-click for details")
	stand.add_child(thumb)
	stand.resized.connect(func() -> void:
		if is_instance_valid(thumb):
			thumb.position = (stand.size - Vector2(edge, edge)) * 0.5)
	if sold:
		thumb.modulate = Color(1, 1, 1, 0.35)
		var stamp := Stamp.new("Bought")
		stamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stand.add_child(stamp)
	var ranks: String = "%s · %d ct · %s · %s" % [str(DeepStone.TIER_NAMES.get(str(grade.tier), grade.tier)), int(stone.get("carat", 1)), DeepContent.cut_name(int(stone.get("cut", 0))), DeepContent.clarity_name(int(stone.get("clarity", 0)))]
	var ranked := DeepUi.label(body, ranks, 15 if not phone else 11, DeepUi.MUTED)
	ranked.add_theme_font_override("font", DeepUi.semibold_font() if not phone else DeepUi.bold_font())
	## One line, as wide as the card: a heavy stone of the longest Cut and Clarity gives way with
	## an ellipsis (its whole grade is on the hover and the close look) rather than widen the case.
	ranked.custom_minimum_size.x = 1.0
	ranked.clip_text = true
	ranked.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ranked.tooltip_text = DeepStone.name(stone) + " · " + str(grade.name) + " %d" % int(grade.score)
	ranked.mouse_filter = Control.MOUSE_FILTER_PASS
	var does := DeepUi.effect_text(body, DeepStone.text(stone, {}), effect_size, DeepUi.PAPER, true)
	does.custom_minimum_size.x = inner_w
	for line in DeepStone.proc_lines(stone, {}):
		var proc := DeepUi.stat(body, "spark", str(line.text), DeepUi.GO_HI if bool(line.sure) else DeepUi.GOLD_HI, 14 if not phone else 11,
			"Carat. An effect that cannot be a fraction happens more often instead of harder.")
		VaultPage._wrap_words(proc, inner_w - 26.0)
	var reads: Array = []
	for key in stone.get("inclusions", []):
		var inclusion: Dictionary = DeepContent.inclusion(str(key))
		var read := DeepUi.wrap(body, "%s: %s" % [str(inclusion.get("name", key)), str(inclusion.get("text", ""))], 14 if not phone else 11, INCLUSION_TONE)
		read.custom_minimum_size.x = inner_w
		## A line each to begin with; the room the card has left is handed out once it is laid out
		## (`_spread_reads`), and whatever is still cut short shows whole on hover and on a hold.
		read.max_lines_visible = 1
		read.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		read.mouse_filter = Control.MOUSE_FILTER_PASS
		var whole: String = str(key)
		Tips.attach(read, func() -> Variant:
			if not is_instance_valid(read) or read.get_line_count() <= read.max_lines_visible:
				return null
			return _inclusion_plate(whole))
		Tips.hold(read, Callable())
		reads.append(read)
	var room_left := DeepUi.spacer(body, false)
	if not reads.is_empty():
		spread.append({"reads": reads, "room": room_left})
	var id: String = str(entry.get("id", ""))
	if not own.is_empty() and not sold:
		_yours_line(body, stone, own, str(home._case_sure) == id)
	if sold:
		card.set_state("cannot")
		card.set_foot("Bought", "check")
		card.tooltip_text = "Bought: it is in your vault"
		return card
	var price: int = int(entry.price)
	var gold: int = int(home.profile.get("gold", 0))
	## A case stone goes into the vault in place of the one of its skill already kept (the rule,
	## sim/economy.gd buy_case): the key says so, and asks again when the one let go is heavier,
	## better cut or set in a loadout (December 5, 2026).
	var yours: String = "%d ct %s" % [int(own.get("carat", 1)), DeepContent.cut_name(int(own.get("cut", 0)))] if not own.is_empty() else ""
	var ask: bool = not own.is_empty() and (int(stone.get("carat", 1)) < int(own.get("carat", 1)) or int(stone.get("cut", 0)) < int(own.get("cut", 0)) or _worn(home, skill))
	var sure: bool = ask and home._case_sure == id
	var purchase := func() -> void:
		if ask and home._case_sure != id:
			home._case_sure = id
			DeepAudio.play("ui_deny", {"volume": 0.5})
			if not home.redraw(["market_case"]):
				home._render()
			return
		home._case_sure = ""
		## A first of its skill (marked New) gets the spotlight a Geode's find gets (K9), ending on
		## a choice: set it in the delver's loadout, or not now (K9 round 3).
		var slot: Dictionary = slot_of(home, stone)
		var bought: Dictionary = DeepEconomy.buy_case(home.profile, id)
		if bool(bought.get("ok", false)):
			DeepAudio.play("keep")
			var replaced: Dictionary = bought.get("replaced", {})
			if not replaced.is_empty():
				## Said whole in the toast: the one let go is gone for no gold.
				home.tell("%s in place of your %d ct %s" % [DeepUi.skill_name(stone), int(replaced.get("carat", 1)), DeepUi.skill_name(replaced)], DeepUi.GOOD, "chest")
			elif slot.is_empty() or load("res://view/gems/spotlight.gd").show_stone(stone, {"kind": "find", "owned": {}, "slot": slot, "actions": case_find_actions(home, stone)}) == null:
				home.cheer("%s into the vault" % DeepUi.skill_name(stone), DeepUi.GOOD)
			## The vault gained it: what the commissions can be filled with changes too.
			home.changed(["market_case", "market_commissions"])
	## Its close look says what the case asks as well as what it is worth, with a Buy.
	thumb.inspect_opts = {"market": {"price": price, "buy": purchase, "gold": func() -> int: return int(home.profile.get("gold", 0)), "replaces": not own.is_empty()}}
	## Short words: the key never widens its card (three wordy keys pushed the case off the page);
	## what it replaces is the "Yours" line right above it.
	var words: String = "Buy" if own.is_empty() else ("Replace it?" if sure else "Replace yours")
	var buy := DeepUi.price_button(body, words, price, purchase, gold >= price)
	buy.name = "Buy"
	buy.custom_minimum_size.y = buy_h
	buy.size_flags_horizontal = Control.SIZE_FILL
	buy.clip_text = true
	buy.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if sure:
		buy.add_theme_color_override("font_color", DeepUi.DANGER)
		buy.add_theme_color_override("font_hover_color", DeepUi.DANGER)
	home.gold_gate(buy, price)
	buy.tooltip_text = ("It goes into your vault%s." % (" in place of your %s, which is let go for no gold" % yours if not own.is_empty() else "")) if gold >= price else "You have %d gold. It costs %d." % [gold, price]
	DeepUi.voice(buy, "buy")
	card.mouse_entered.connect(func() -> void: home.hover_stone(card, stone))
	return card

class HexStand extends Control:
	## The slate hexagon a case stone stands on (the mockup's `.qfm-scplate`).
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _draw() -> void:
		var h: float = size.y * 0.86
		var w: float = minf(size.x * 0.82, h * 1.2)
		var c: Vector2 = size * 0.5
		var r := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
		draw_colored_polygon(PackedVector2Array([r.position + Vector2(w * 0.25, 0), Vector2(r.position.x + w * 0.75, r.position.y), Vector2(r.end.x, c.y),
			Vector2(r.position.x + w * 0.75, r.end.y), Vector2(r.position.x + w * 0.25, r.end.y), Vector2(r.position.x, c.y)]), DeepUi.SLATE_LO)

class Stamp extends Control:
	## A stamp across a picture ("Bought"): paper, ink words in the display face, a hard ink shadow,
	## turned a little.
	var words: String
	func _init(text: String) -> void:
		words = text
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var face: Font = DeepUi.display_font()
		var px: int = int(DeepUi.pt(24)) if DeepUi.phone else 40
		var w: float = face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 0.9
		var h: float = float(px) * 1.25
		draw_set_transform(size * 0.5, -0.14)
		draw_rect(Rect2(Vector2(-w * 0.5 + 5, -h * 0.5 + 5), Vector2(w, h)), DeepUi.INK)
		draw_rect(Rect2(Vector2(-w * 0.5, -h * 0.5), Vector2(w, h)), DeepUi.PAPER)
		draw_string(face, Vector2(-w * 0.5 + px * 0.45, px * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DeepUi.INK)
		draw_set_transform(Vector2.ZERO, 0.0)

static func _worn(home: Control, skill: String) -> bool:
	## Whether a delver's loadout sets this skill (a bought stone of it would take that socket).
	for key in home.profile.get("characters", {}):
		var record: Dictionary = home.profile.characters[key]
		if bool(record.get("unlocked", false)) and record.get("rail", []).has(skill):
			return true
	return false

static func _yours_line(body: VBoxContainer, stone: Dictionary, own: Dictionary, asking: bool = false) -> void:
	## The stone of the same skill already in the vault, set beside the one for sale: an arrow up
	## or down by how their grades compare, "Yours:" and its grade, carat, Cut and Clarity. While
	## the Buy under it asks again, it says in coral that this is the one let go (December 5, 2026).
	var grade: Dictionary = DeepStone.grade(own)
	var gap: int = int(DeepStone.grade(stone).score) - int(grade.score)
	var tone: Color = DeepUi.GO_HI if gap > 0 else (DeepUi.DANGER if gap < 0 else DeepUi.MUTED)
	var phone: bool = DeepUi.phone
	var row := DeepUi.hbox(body, 8)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.tooltip_text = "The one on offer grades %s yours (%+d)." % ["above" if gap > 0 else ("below" if gap < 0 else "level with"), gap]
	DeepUi.icon(row, "rise" if gap > 0 else ("fall" if gap < 0 else "even"), 16 if not phone else DeepUi.pt(11), tone).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var words := DeepUi.vbox(row, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := DeepUi.hbox(words, 6)
	DeepUi.label(top, "Replaces:" if asking else "Yours:", 14 if not phone else 11, DeepUi.CORAL if asking else DeepUi.MUTED)
	var named := DeepUi.label(top, "%s, %d ct" % [str(DeepStone.TIER_NAMES.get(str(grade.tier), grade.tier)), int(own.get("carat", 1))], 14 if not phone else 11, DeepUi.PAPER)
	named.add_theme_font_override("font", DeepUi.bold_font())
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	named.custom_minimum_size.x = 1.0
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	DeepUi.label(top, "%+d" % gap if gap != 0 else "even", 14 if not phone else 11, tone).add_theme_font_override("font", DeepUi.bold_font())
	var stats := DeepUi.label(words, "%s · %s" % [DeepContent.cut_name(int(own.get("cut", 0))), DeepContent.clarity_name(int(own.get("clarity", 0)))], 14 if not phone else 11, DeepUi.MUTED)
	stats.clip_text = true
	stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

static func _spread_reads(panel: Control, cards: Array) -> void:
	## Hands the room left at the foot of each case card to its inclusions, a line at a time and
	## the first one first, so a light stone's one rule is read out whole and a heavy stone's
	## three still fit. Every line is put back to one, the case is let settle for two frames,
	## and only then is each card's room read: measured on a settled page it is exact, so no
	## card grows past the row it stands in and the page never grows. `cards`: [{reads, room}].
	if bool(panel.get_meta("spreading", false)) or not panel.is_inside_tree():
		return
	panel.set_meta("spreading", true)
	for card in cards:
		for read in card.reads:
			_show_lines(read, 1)
	var tree: SceneTree = panel.get_tree()
	for _i in range(2):
		await tree.process_frame
	if not is_instance_valid(panel):
		return
	## Settled to the same size time after time, the case is only being resized by its own
	## lines: it is left with a line each rather than go round for ever.
	var settled: Vector2 = panel.size
	var again: bool = panel.has_meta("settled") and (panel.get_meta("settled") as Vector2).is_equal_approx(settled)
	panel.set_meta("settled", settled)
	panel.set_meta("repeats", int(panel.get_meta("repeats", 0)) + 1 if again else 0)
	if int(panel.get_meta("repeats")) >= 3:
		panel.set_meta.call_deferred("spreading", false)
		return
	for card in cards:
		var free: float = (card.room as Control).size.y if is_instance_valid(card.room) else 0.0
		for read in card.reads:
			if not is_instance_valid(read):
				continue
			var step: float = _line_step(read)
			var extra: int = clampi(floori(free / maxf(1.0, step)), 0, maxi(0, (read as Label).get_line_count() - 1))
			free -= float(extra) * step
			_show_lines(read, 1 + extra)
	## The case does not change size for what was handed out inside it; a resize from here on
	## is the window's.
	panel.set_meta.call_deferred("spreading", false)

static func _show_lines(read: Variant, lines: int) -> void:
	if not is_instance_valid(read) or (read as Label).max_lines_visible == lines:
		return
	(read as Label).max_lines_visible = lines
	## The engine does not tell the containers that a label's least height moved with its line
	## limit: told here, or the card keeps the label a line high.
	(read as Label).update_minimum_size()

static func _line_step(label: Label) -> float:
	## How much taller a label grows for one more line.
	return float(label.get_line_height()) + float(label.get_theme_constant("line_spacing"))

static func _inclusion_plate(key: String) -> Control:
	## An inclusion read out whole, on hover: its name and its rule.
	var inclusion: Dictionary = DeepContent.inclusion(key)
	return Plates.words(str(inclusion.get("name", key)), str(inclusion.get("text", "")), "Inclusion", INCLUSION_TONE)

# --- the bench and the commissions: one tabbed box ----------------------------------------------------

static func _lower_tabs(home: Control, lower: HBoxContainer) -> void:
	## The bench and the commissions, each a tab, the open one's line beside them.
	DeepUi.clear(lower)
	var open: String = str(home.get_meta("market_box", "bench"))
	var ready: int = DeepEconomy.ready_count(home.profile)
	for entry in [["bench", "The bench"], ["commissions", "Commissions"]]:
		var key: String = str(entry[0])
		var b := DeepUi.tab_button(lower, "", str(entry[1]), open == key, func() -> void:
			if str(home.get_meta("market_box", "bench")) == key:
				return
			home.set_meta("market_box", key)
			if not home.redraw(["market_commissions"]):
				home._render(), 15, ready if key == "commissions" else 0)
		b.icon = null
		b.name = "Box_" + key
		b.custom_minimum_size.y = 46
		b.tooltip_text = "The Wheel, the Oven, and the Flux" if key == "bench" else "Today's commissions: a stone wanted, and what bringing one home pays"
	var said: String = "Once a day each."
	if open == "commissions":
		said = commissions_line(home)
	var line := DeepUi.wrap(lower, said, 15, DeepUi.MUTED)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_theme_font_override("font", DeepUi.semibold_font())

static func _row_button(parent: Node, tip: String, callback: Callable) -> Button:
	## A row of the tabbed box (the mockup's `.qfm-lrow`): a leaning slate key the box's width,
	## lighter under the pointer; what it holds is laid in the row over it ("Row").
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL if callback.is_valid() else Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if callback.is_valid() else Control.CURSOR_ARROW
	b.tooltip_text = tip
	var rest := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, 7.0, 0.0)
	var lit: DeepUi.PosterBox = rest.duplicate()
	lit.fill = DeepUi.SLATE_HI if callback.is_valid() else DeepUi.SLATE
	for state in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, rest)
	for state in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, lit)
	b.add_theme_stylebox_override("focus", DeepUi.focus_box(7.0, 3.0))
	b.custom_minimum_size = Vector2(0, DeepUi.pt(44) if DeepUi.phone else 62.0)
	if callback.is_valid():
		b.pressed.connect(func() -> void:
			DeepAudio.play("ui_tap")
			callback.call())
	parent.add_child(b)
	var row := DeepUi.hbox(b, int(DeepUi.pt(10)) if DeepUi.phone else 18)
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = DeepUi.pt(8) if DeepUi.phone else 14.0
	row.offset_right = -(DeepUi.pt(8) if DeepUi.phone else 18.0)
	return b

static func _row_icon(row: Node, glyph: String, tone: Color) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 6.0, 0.0))
	box.custom_minimum_size = Vector2(DeepUi.pt(32), DeepUi.pt(32)) if DeepUi.phone else Vector2(48, 48)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var mark := DeepUi.icon(DeepUi.center(box), glyph, DeepUi.pt(18) if DeepUi.phone else 26.0, tone)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _row_name(row: Node, text: String, width: float, tone: Color = DeepUi.PAPER) -> Label:
	var named := DeepUi.label(row, text, 28 if not DeepUi.phone else 18, tone)
	named.add_theme_font_override("font", DeepUi.display_font())
	if not DeepUi.headless():
		named.material = DeepUi.lean_material()
	named.custom_minimum_size.x = width
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	named.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return named

static func _bench_rows(home: Control, box: VBoxContainer) -> void:
	## The Wheel, the Oven and the Flux, a row each: what each does, whether today's go is spent,
	## and Open. (The Flux took the trade-up contract's row, December 8, 2026.)
	var services: Array = [["wheel", "cut", "The Wheel", "New Cut · 1 in %d shatter", "Recut a vault stone's Cut. It always changes, up or down, and 1 in %d stones shatter on the wheel."],
		["oven", "flame", "The Oven", "New Clarity · 1 in %d shatter", "Refire a vault stone's Clarity. It, and what is frozen inside, always changes, and 1 in %d stones shatter in the oven."],
		["flux", "carat", "The Flux", "More carat · %d-%d%% shatter" % [roundi(DeepEconomy.flux_break_pct(1)), roundi(DeepEconomy.flux_break_pct(DeepStone.carat_max() - 1))], "Grow a vault stone's weight: it gains a carat, now and then two or three, or it shatters. The heavier it is, the likelier it shatters."]]
	var odds_in: int = roundi(100.0 / maxf(0.01, DeepEconomy.rework_break_pct()))
	for entry in services:
		var view: String = str(entry[0])
		var used: bool = DeepEconomy.rework_used(home.profile, machine_of(view))
		## Each opens again with a restock (K8, November 16, 2026).
		var reopens: bool = used and not DeepEconomy.restocked_today(home.profile)
		var tip: String = str(entry[4]) % odds_in if str(entry[4]).contains("%d") else str(entry[4])
		if reopens:
			tip += " Today's go is spent: restocking the market opens it again."
		var b := _row_button(box, tip, func() -> void:
			home._market_view = view
			home._render())
		b.name = "Bench_" + view
		var row: HBoxContainer = b.get_node("Row")
		_row_icon(row, str(entry[1]), DeepUi.GO_HI if not used else DeepUi.DIM)
		_row_name(row, str(entry[2]), DeepUi.pt(150) if DeepUi.phone else 220.0, DeepUi.PAPER if not used else DeepUi.MUTED)
		var said: String = str(entry[3]) % odds_in if str(entry[3]).contains("%d") else str(entry[3])
		if used:
			said = "Used today · a restock opens it" if reopens else "Used today"
		var line := DeepUi.label(row, said, 15 if not DeepUi.phone else 11, DeepUi.MUTED)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.clip_text = true
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var go := DeepUi.hbox(row, 6)
		go.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.label(go, "Open", 15 if not DeepUi.phone else 12, DeepUi.PAPER if not used else DeepUi.DIM).add_theme_font_override("font", DeepUi.bold_font())
		DeepUi.icon(go, "next", 16 if not DeepUi.phone else DeepUi.pt(11), DeepUi.PAPER if not used else DeepUi.DIM)
	home.enter(box, 0.14)

static func commissions_line(home: Control) -> String:
	## The line beside the Commissions tab (and over the phone's cards): how one is paid, how many
	## have been, and when new ones come (owner, December 7, 2026: no swap of one's own; the
	## restock is the way to new ones).
	var filled: int = int(home.profile.get("records", {}).get("commissions", 0))
	return "Paid when the stone comes home · %d done · New ones with every restock." % filled

static func _commission_rows(home: Control, box: VBoxContainer) -> void:
	## The day's commissions as Wanted cards (the owner's pick, Q2, December 7, 2026): three
	## notices side by side, headed in the wanted gem's color like the case's cards, each saying
	## what to bring home, what it pays, and whether one already waits in the haul.
	var list: Array = home.profile.get("daily", {}).get("commissions", [])
	if list.is_empty():
		var b := _row_button(box, "", Callable())
		DeepUi.label(b.get_node("Row"), "No commissions yet: they ask for gems of the mines you have opened.", 15 if not DeepUi.phone else 11, DeepUi.DIM)
		home.enter(box, 0.14)
		return
	## The read stones waiting on the tray, and which commission each would fill.
	var waiting: Array = home.profile.get("tray", []).filter(func(s: Dictionary) -> bool: return bool(s.get("appraised", false)))
	var claims: Dictionary = DeepEconomy.haul_commissions(home.profile, waiting)
	var by_commission: Dictionary = {}
	for stone in waiting:
		var claim: Dictionary = claims.get(str(stone.get("id", "")), {})
		if not claim.is_empty():
			by_commission[str(claim.get("id", ""))] = stone
	var row := DeepUi.hbox(box, int(DeepUi.pt(8)) if DeepUi.phone else 14)
	row.name = "CommissionCards"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var index: int = 0
	for commission in list:
		var card: Control = _commission_card(home, row, commission, by_commission.get(str(commission.get("id", "")), {}))
		home.enter(card, 0.1 + 0.05 * index)
		index += 1

static func found_from(skill: String) -> String:
	## Where a wanted gem turns up: the mine whose batch it is in, and any mine a run goes on to
	## after it (docs/RUN_SHAPE.md: a mine's gems join the run when the party enters it).
	var home_mine: String = str(DeepForge.batch_owners().get(skill, ""))
	if home_mine.is_empty():
		return "any mine"
	var named: String = DeepContent.mine_name(home_mine)
	if named.begins_with("The "):
		named = "the " + named.substr(4)
	return "%s and after" % named

static func _commission_card(home: Control, row: Control, commission: Dictionary, waiting: Dictionary) -> Control:
	## One Wanted card: the gem's name on its color, a tag (WANTED, IN YOUR HAUL, DONE), its mark
	## and what it asks, and at its foot the gold, the way to the stone waiting in the haul, or
	## PAID stamped across it.
	var skill_key: String = str(commission.get("skill", ""))
	var skill: Dictionary = DeepContent.skill(skill_key)
	var color: String = str(skill.get("color", "WHITE"))
	var done: bool = bool(commission.get("done", false))
	var ready: bool = not done and not waiting.is_empty()
	var phone: bool = DeepUi.phone
	var reward: int = DeepEconomy.payout(commission)
	var card := DeepUi.headed_card(row, color, "", str(skill.get("name", skill_key)))
	card.name = "Commission"
	## A shorter head than the case's: three cards stand in the lower box's height.
	card.name_most = 24 if phone else 26
	card.name_least = 20
	card.name_label.custom_minimum_size.y = ceilf(DeepUi.display_font().get_height(DeepUi.readable(card.name_most)))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.x = 1.0
	card.tooltip_text = str(skill.get("name", skill_key)) + ": " + VaultPage._plain(str(skill.get("text", ""))) + "
Paid when one comes home from a mine. The one in your vault does not count."
	## Held on the phone, the card's plate says what the gem does.
	Tips.hold(card, Callable())
	var tag := PanelContainer.new()
	var tag_style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 3.0, 0.0)
	tag_style.content_margin_left = 7
	tag_style.content_margin_right = 7
	tag.add_theme_stylebox_override("panel", tag_style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.head_row.add_child(tag)
	var tag_word := DeepUi.label(tag, "DONE" if done else ("IN YOUR HAUL" if ready else "WANTED"), 12 if not phone else 11, DeepUi.MUTED if done else (DeepUi.GO_HI if ready else DeepUi.GOLD_HI))
	tag_word.add_theme_font_override("font", DeepUi.bold_font())
	tag_word.name = "CommissionTag"
	if DeepProfile.favorites(home.profile).has(skill_key):
		DeepUi.icon(card.head_row, "star", 16 if not phone else DeepUi.pt(11), DeepUi.family(color).ink, "One of your favorites")
	var body: VBoxContainer = card.body
	var line := DeepUi.hbox(body, int(DeepUi.pt(8)) if phone else 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hue: Color = DeepUi.color(color) if color != "WHITE" else DeepUi.PAPER
	var mark := DeepUi.icon(line, GemIcons.emblem(skill_key), DeepUi.pt(28) if phone else 40.0, hue.lightened(0.1))
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := DeepUi.vbox(line, 2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var need: String = DeepEconomy.need_text(commission.get("need", {}))
	## Only the first letter goes up: capitalize() would title-case it into "Keen Cut Or Better".
	var asks := DeepUi.wrap(words, "Any %s" % str(skill.get("name", skill_key)) if need.is_empty() else need.left(1).to_upper() + need.substr(1), 16 if not phone else 12, DeepUi.PAPER)
	asks.add_theme_font_override("font", DeepUi.bold_font())
	asks.name = "CommissionAsks"
	var how: String = "Brought home today"
	if ready:
		how = "Your %s waiting in the haul fills it." % DeepUi.skill_name(waiting)
	elif not done:
		how = "A new find · %s" % found_from(skill_key)
	var said := DeepUi.wrap(words, how, 13 if not phone else 11, DeepUi.MUTED)
	said.name = "CommissionHow"
	said.max_lines_visible = 2
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	DeepUi.spacer(body, false)
	if done:
		## Paid: stamped, and dimmed until a restock or the day brings new ones.
		line.modulate = Color(1, 1, 1, 0.4)
		card.set_state("taken")
		card.set_stamp("Paid %d" % int(commission.get("paid", reward)))
		card.set_foot("New at restock", "reroll")
		## Its words never widen the card past its two neighbors.
		card._foot_word.clip_text = true
		card._foot_word.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card._foot_word.custom_minimum_size.x = 1.0
		card.tooltip_text = "Filled today. New ones come with the next restock, or at midnight UTC.
" + card.tooltip_text
		return card
	if ready:
		var go := DeepUi.primary(body, "next", "Open the haul", func() -> void:
			home._appraise_pick = str(waiting.get("id", ""))
			home._vault_view = "unappraised"
			home.open("vault", true), 12 if phone else 15)
		DeepUi.priced(go, "+%d" % reward)
		go.name = "CommissionHaul"
		go.size_flags_horizontal = Control.SIZE_FILL
		go.custom_minimum_size.y = DeepUi.pt(DeepUi.FINGER_LEAST) if phone else 38.0
		go.tooltip_text = "It is paid when the haul is settled, whether you keep the stone or sell it."
		return card
	## The gold, the whole width of the card's foot.
	var foot := PanelContainer.new()
	var foot_style := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, 5.0, 0.0)
	foot_style.content_margin_left = DeepUi.gap_px(12)
	foot_style.content_margin_right = DeepUi.gap_px(12)
	foot.add_theme_stylebox_override("panel", foot_style)
	foot.custom_minimum_size.y = DeepUi.pt(DeepUi.FINGER_LEAST) if phone else 36.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(foot)
	var pays := DeepUi.hbox(foot, 7)
	pays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(pays, "coin", DeepUi.pt(14) if phone else 20.0, DeepUi.GOLD_HI).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sum := DeepUi.label(pays, str(reward), 14 if phone else 20, DeepUi.GOLD_HI)
	sum.add_theme_font_override("font", DeepUi.bold_font())
	sum.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sum.name = "CommissionGold"
	var gold_word := DeepUi.label(pays, "gold", 11 if phone else 13, DeepUi.MUTED)
	gold_word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.tooltip_text = "Paid when one comes home in a haul, whether you keep the stone or sell it."
	foot.mouse_filter = Control.MOUSE_FILTER_PASS
	return card

static func _gold_button(parent: Node, glyph: String, words: String, gold: String, callback: Callable, tint: Color, stone: Dictionary = {}) -> Button:
	## A small ink key in a row whose sum is read as gold: its mark (or the stone it hands over),
	## its words, then the coin and the sum. No sum, no coin.
	var b := DeepUi.button(parent, "", callback, 13)
	var rest := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 6.0, 0.0)
	var lit: DeepUi.PosterBox = rest.duplicate()
	lit.fill = DeepUi.LINE
	for state in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, rest)
	for state in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, lit)
	b.add_theme_stylebox_override("focus", DeepUi.focus_box(6.0, 3.0))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := DeepUi.hbox(b, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not stone.is_empty():
		StoneCard.mini(row, stone, 30.0)
	elif not glyph.is_empty():
		DeepUi.icon(row, glyph, 17, tint).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not words.is_empty():
		var said := DeepUi.label(row, words, 15 if not DeepUi.phone else 11, DeepUi.PAPER)
		said.add_theme_font_override("font", DeepUi.bold_font())
		said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not gold.is_empty():
		var sum := DeepUi.label(row, gold, 15 if not DeepUi.phone else 11, DeepUi.GO_HI if gold.begins_with("+") else DeepUi.GOLD_HI)
		sum.add_theme_font_override("font", DeepUi.bold_font())
		sum.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The row is laid over the button rather than inside it (a Button lays nothing out), so
	## the button is told the row's size, and told again whenever it changes.
	## Never under a finger's least on the phone.
	var least: float = DeepUi.pt(DeepUi.FINGER_LEAST) if DeepUi.phone else 40.0
	var fit := func() -> void: b.custom_minimum_size = (row.get_combined_minimum_size() + Vector2(28, 8)).max(Vector2(least, least))
	row.minimum_size_changed.connect(fit)
	fit.call()
	return b

# --- the phone's counter: pieces its tabs are built from ----------------------------------------------

static func _geode_card(home: Control, parent: Node, geode: Dictionary) -> void:
	## One Geode for the phone's Geodes tab: its ticket's words, the live Geode, its facts, and
	## Crack it with its price (or what it held, once opened). Right-click or hold for its odds.
	var weekly: bool = bool(geode.get("weekly", false))
	var bought: bool = bool(geode.get("bought", false))
	var tone: Color = Geode.theme_tone(geode)
	var card := DeepUi.headed_card(parent, "green" if not weekly else "gold", "This week's" if weekly else "Today's", Geode.geode_name(geode))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.tooltip_text = DeepUi.phone_words("Right-click for what it can hold, and how likely each thing is")
	var look_close := func() -> void: load("res://view/inspect/inspector.gd").geode(geode, {"profile": home.profile})
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			look_close.call()
			card.accept_event())
	Tips.hold(card, look_close)
	var box: VBoxContainer = card.body
	var art: Control = _shelf_art(home, geode)
	art.position = Vector2.ZERO
	art.custom_minimum_size = Vector2(0, DeepUi.pt(70))
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(art)
	art.set("open", bought)
	art.call("_redraw")
	_still(art)
	art.set("hover", 0.0)
	var line := DeepUi.label(box, Geode.geode_line(geode), 11, DeepUi.MUTED)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var facts := DeepUi.hbox(box, int(DeepUi.pt(6)))
	for fact in _geode_words(geode):
		DeepUi.pill(facts, "carat" if str(fact[0]) == "Carat" else "cut", str(fact[1]) + (" ct" if str(fact[0]) == "Carat" else ""), DeepUi.GOLD_HI if str(fact[0]) == "Carat" else DeepUi.INFO, 11, str(fact[2]))
	if _favorite_in(home, DeepEconomy.geode_pool(geode)):
		DeepUi.pill(facts, "star", "favorite", DeepUi.GOLD_HI, 11, "It can hold one of your favorites, starred in the vault.")
	if bought:
		var held: Dictionary = geode.get("stone", {}).duplicate(true)
		held.appraised = true
		var foot := DeepUi.hbox(box, int(DeepUi.pt(6)))
		if held.has("skill"):
			StoneCard.mini(foot, held, DeepUi.pt(28))
		var reopens: bool = not weekly and not DeepEconomy.restocked_today(home.profile)
		DeepUi.wrap(foot, "Opened · a restock brings another" if reopens else "Opened", 11, DeepUi.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var price: int = int(geode.get("price", 0))
	var gold: int = int(home.profile.get("gold", 0))
	var crack := DeepUi.go_button(box, "pickaxe", "Crack it", func() -> void: crack_geode(home, geode))
	go_price(crack, price, gold >= price)
	DeepUi.voice(crack, "geode_crack")
	crack.disabled = gold < price
	home.gold_gate(crack, price)
	crack.tooltip_text = "Buys it and cracks it open, three blows." if not crack.disabled else "You have %d gold. This Geode costs %d." % [gold, price]

static func _case(home: Control, holder: Control) -> void:
	## The phone's Cut and read tab: the case's cards side by side.
	var row := DeepUi.hbox(holder, int(DeepUi.pt(8)))
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_case_cards(home, row, Vector2(DeepUi.pt(196), DeepUi.pt(300)))

static func _bench(home: Control, parent: Node) -> void:
	var box := DeepUi.vbox(parent, int(DeepUi.pt(6)))
	DeepUi.label(box, "Once a day each.", 11, DeepUi.MUTED)
	_bench_rows(home, box)

static func _commissions(home: Control, holder: Control) -> void:
	## The phone's Commissions tab: the line, and the three Wanted cards filling the page.
	var box := DeepUi.vbox(holder, int(DeepUi.pt(6)))
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DeepUi.wrap(box, commissions_line(home), 11, DeepUi.MUTED)
	_commission_rows(home, box)

# --- the Wheel, the Oven and the Flux -----------------------------------------------------------------

static func _rework_page(home: Control, content: VBoxContainer, kind: String) -> void:
	var words: Dictionary = machine(kind)
	_open_on_a_stone(home, kind)
	## On the desk the page moves into the shell's two areas (November 27, 2026): the stone on the
	## wheel and its ladder, odds and button on the panel, in the stone's own color, under a title
	## strip; the vault's picker in the working area; the way back to the counter on its top row.
	## On the phone the page is the desk's two columns in the phone's width (November 9, 2026: it
	## ran off the right edge) and the vault scrolls instead of paging. The wheel's column fits
	## without scrolling (K7 round 3, November 16, 2026).
	var head: HBoxContainer
	var picker_into: Node
	var side_into: Node
	if DeepUi.phone:
		## In the shell's two areas, as the Vault's phone page (verify-a, November 30, 2026; it was
		## two ink columns on the page): the stone's card on its own color's panel, the way back,
		## the name and the vault in the working area.
		var held_phone: Dictionary = DeepProfile.owned(home.profile, home._rework_pick)
		var phone_areas: Dictionary = home.areas(DeepStone.color(held_phone) if not held_phone.is_empty() else null, {"panel_pt": 322.0})
		var work_column := DeepUi.vbox(phone_areas.work, int(DeepUi.pt(4)))
		work_column.name = "ReworkPicker"
		work_column.position = (phone_areas.work_box as Rect2).position
		work_column.size = (phone_areas.work_box as Rect2).size
		head = _head(home, work_column, str(words.title), true)
		picker_into = work_column
		var panel_column := DeepUi.vbox(phone_areas.panel, 0)
		panel_column.name = "ReworkSide"
		panel_column.position = (phone_areas.panel_box as Rect2).position
		panel_column.size = (phone_areas.panel_box as Rect2).size
		side_into = panel_column
	else:
		var held_now: Dictionary = DeepProfile.owned(home.profile, home._rework_pick)
		var areas: Dictionary = home.areas(DeepStone.color(held_now) if not held_now.is_empty() else null)
		var top := DeepUi.hbox(areas.work, 12)
		top.name = "ReworkTop"
		top.position = Vector2(0, 22)
		top.size = Vector2(380, 48)
		var way := DeepUi.way_out("Market", func() -> void: home._step_back(), true, "Back to the counter (Esc)", "geode", false, false)
		way.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(way)
		var side_column := DeepUi.vbox(areas.panel, 12)
		side_column.name = "ReworkSide"
		side_column.position = (areas.panel_box as Rect2).position
		side_column.size = (areas.panel_box as Rect2).size
		head = DeepUi.hbox(side_column, 12)
		DeepUi.title_strip(head, str(words.title), 32).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		side_into = side_column
		var pick_column := DeepUi.vbox(areas.work, 0)
		pick_column.name = "ReworkPicker"
		pick_column.position = (areas.work_box as Rect2).position
		pick_column.size = (areas.work_box as Rect2).size
		picker_into = pick_column
		home.enter(head, 0.1)
	var used: bool = DeepEconomy.rework_used(home.profile, kind)
	if used:
		## The day's go is spent; a restock at the counter opens it again (K8, November 16, 2026).
		var reopens: bool = not DeepEconomy.restocked_today(home.profile)
		var spent := DeepUi.pill(head, "check", "Used today", DeepUi.MUTED, 12,
			("Today's go at the %s is spent. Restocking the market at the counter opens it again today." if reopens else "Today's go at the %s is spent. It opens again tomorrow.") % DeepEconomy.machine_name(kind))
		spent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var picker := HomeParts.pan(picker_into, HomeParts.page_tone("market"), int(DeepUi.pt(8)) if DeepUi.phone else 12)
	picker.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := DeepUi.vbox(picker, int(DeepUi.pt(5)) if DeepUi.phone else 8)
	var top := DeepUi.hbox(box, 8)
	HomeParts.block_head(top, "chest", "Your vault", DeepUi.ACCENT, 14).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if DeepUi.phone:
		## Under the name on the phone, not beside it.
		StoneBrowser.toolbar_phone(home, box, "bench")
	else:
		StoneBrowser.toolbar(home, top, "bench", {"compact": true, "rarity": false})
	var stones: Array = _held_in_place(home, kind, StoneBrowser.sorted(home, home.profile.get("vault", {}).values(), "bench"))
	var pager_row := DeepUi.hbox(box, 8)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", int(DeepUi.pt(5)) if DeepUi.phone else 10)
	flow.add_theme_constant_override("v_separation", int(DeepUi.pt(5)) if DeepUi.phone else 10)
	if DeepUi.phone:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.set_meta("may_scroll", true)
		box.add_child(scroll)
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(flow)
	else:
		box.add_child(flow)
	if stones.is_empty():
		DeepUi.label(flow, "No kept stone matches.", 13, DeepUi.DIM)
	for stone in home.paged(pager_row, "bench_page", stones, maxi(1, stones.size()) if DeepUi.phone else PICK_PAGE):
		var skill: String = str(stone.get("skill", ""))
		var tile := StoneCard.tile(flow, stone, DeepUi.pt(44) if DeepUi.phone else 70.0)
		## On the phone a long name at 11 points or on two lines, not cut (November 20, 2026).
		HomeParts.phone_caption(tile)
		if skill == home._rework_pick:
			var style: StyleBoxFlat = tile.get_theme_stylebox("panel").duplicate()
			style.border_color = DeepUi.ACCENT
			style.set_border_width_all(2)
			tile.add_theme_stylebox_override("panel", style)
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		DeepUi.juice(tile, 1.06)
		tile.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				DeepAudio.play("ui_tap")
				## Another stone picked: the last result has been read.
				if skill != home._rework_pick:
					home._rework_done = {}
				home._rework_pick = skill
				home._render())
	home.enter(picker, 0.05)
	if not DeepUi.phone:
		## The desk's panel in the Vault's shape (`_rework_panel`); the old column is the phone's.
		(side_into as Node).queue_free()
		_rework_panel(home, (side_into as Node).get_parent(), kind, stones)
		return
	var side := HomeParts.pan(side_into, HomeParts.page_tone("market"), int(DeepUi.pt(8)) if DeepUi.phone else 16)
	side.custom_minimum_size.x = DeepUi.pt(300) if DeepUi.phone else 0.0
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side_box: VBoxContainer
	## On the phone the button and its line stand at the column's foot. Nothing scrolls (K7
	## round 3): the column is laid out to fit.
	var side_foot: VBoxContainer = null
	if DeepUi.phone:
		var side_column := DeepUi.vbox(side, int(DeepUi.pt(4)))
		side_box = DeepUi.vbox(side_column, int(DeepUi.pt(4)))
		side_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side_foot = DeepUi.vbox(side_column, int(DeepUi.pt(2)))
	else:
		side_box = DeepUi.vbox(side, 10)
	var stone: Dictionary = DeepProfile.owned(home.profile, home._rework_pick)
	## The last result on this page, if it is still the one being looked at; a stone that broke
	## leaves nothing picked, and its result stays until another is.
	var done: Dictionary = home._rework_done
	var held: bool = used and str(done.get("kind", "")) == kind and (str(done.get("skill", "")) == home._rework_pick
		or (bool(done.get("broke", false)) and home._rework_pick.is_empty()))
	if stone.is_empty() and held and bool(done.broke):
		var lost_row: HBoxContainer = _rework_head(side_box, done.before, kind)
		var lost := Rework.new(done.before, kind, DeepUi.pt(44) if DeepUi.phone else REWORK_EDGE, false, lost_row != null)
		lost.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lost.size_flags_vertical = Control.SIZE_SHRINK_CENTER if DeepUi.phone else Control.SIZE_EXPAND_FILL
		if lost_row != null:
			lost_row.add_child(lost.holder())
			lost_row.move_child(lost.holder(), 0)
		side_box.add_child(lost)
		lost.settle(int(done.now), true)
		DeepUi.label(side_box, "Choose another stone from your vault.", 15, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		DeepUi.gap(side_box, 8)
		if DeepUi.phone:
			DeepUi.spacer(side_box, false)
		home.enter(side, 0.1)
		return
	if stone.is_empty():
		DeepUi.section(side_box, str(words.glyph), str(words.on))
		DeepUi.spacer(side_box, false)
		DeepUi.label(side_box, "Choose a stone from your vault.", 15, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		## What the work is, before anything is chosen: what changes, what it costs, the risk.
		var terms := DeepUi.vbox(side_box, 8)
		terms.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		DeepUi.gap(terms, 6)
		var share: float = float(DeepContent.constant("rework_price_mult", 0.5))
		for line in [[str(words.glyph), str(words.work), DeepUi.PAPER],
				["coin", "Costs %s the stone's worth, %d gold at the least." % ["half" if is_equal_approx(share, 0.5) else "%d%% of" % roundi(share * 100.0), int(DeepContent.constant("rework_gold_min", 25))], DeepUi.ACCENT],
				["split_shield", risk_line({}, kind), DeepUi.BAD],
				["calendar", "Once a day, and again after a restock.", DeepUi.MUTED]]:
			_wrap_stat(DeepUi.stat(terms, str(line[0]), str(line[1]), line[2], 12 if DeepUi.phone else 13), DeepUi.pt(250))
		DeepUi.spacer(side_box, false)
		home.enter(side, 0.1)
		return
	var top_row: HBoxContainer = _rework_head(side_box, stone, kind)
	## In the Oven, before the fire: what is frozen inside it now, by name, since the fire draws
	## it all again (K7). Over the ladder on the desk, under it on the phone.
	var stake: Control = null
	if kind == "clarity" and not held and not stone.get("inclusions", []).is_empty():
		stake = _at_stake(side_box, stone.get("inclusions", []), "At stake in the fire:")
	## After a rework the ladder stays where it landed, read from the rung it started on, with
	## the stone as it came out standing over it (on the phone, small beside its name), and under
	## it what that did to its worth (and in the Oven, what is frozen inside it now).
	var reveal := Rework.new(done.before if held else stone, kind, DeepUi.pt(44) if DeepUi.phone else REWORK_EDGE, false, top_row != null)
	reveal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reveal.size_flags_vertical = Control.SIZE_SHRINK_CENTER if DeepUi.phone else Control.SIZE_EXPAND_FILL
	if top_row != null:
		top_row.add_child(reveal.holder())
		top_row.move_child(reveal.holder(), 0)
	side_box.add_child(reveal)
	if stake != null and DeepUi.phone:
		side_box.move_child(stake, reveal.get_index())
	if held:
		reveal.settle(int(done.now), false)
		var picture: Variant = reveal.get("_picture")
		if picture is Control:
			(picture as Control).call("configure", stone)
		_rework_result(side_box, done.before, stone, kind)
	if DeepUi.phone:
		## The odds at the column's foot, the risk on their heading's line.
		DeepUi.spacer(side_box, false)
		var odds_head := DeepUi.hbox(side_box, int(DeepUi.pt(6)))
		DeepUi.section(odds_head, "scales", "Could come out as", DeepUi.MUTED, 12).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeepUi.stat(odds_head, "split_shield", risk_short(stone, kind), DeepUi.BAD, 11)
	else:
		DeepUi.section(side_box, "scales", "What it could come out as", DeepUi.MUTED, 12)
	HomeParts.odds_bar(side_box, _odds_parts(stone, kind))
	if not DeepUi.phone:
		var risk := DeepUi.stat(side_box, "split_shield", risk_line(stone, kind), DeepUi.BAD, 13)
		risk.alignment = BoxContainer.ALIGNMENT_CENTER
	var refusal: String = DeepEconomy.rework_refusal(home.profile, home._rework_pick, kind)
	var price: int = DeepEconomy.rework_price(stone)
	## The button, reached from inside its own press, so it can go dark while the wheel turns.
	var pressed: Array = []
	var go := DeepUi.go_button(side_foot if side_foot != null else side_box, str(words.glyph), str(words.verb) % DeepUi.skill_name(stone), func() -> void:
		var skill: String = home._rework_pick
		## The stone as it goes in, and where its tile stands: the rework changes it in place.
		var before: Dictionary = DeepProfile.owned(home.profile, skill).duplicate(true)
		var at: int = stones.map(func(s: Dictionary) -> String: return str(s.get("skill", ""))).find(skill)
		var result: Dictionary = DeepEconomy.rework(home.profile, skill, kind)
		if not bool(result.get("ok", false)):
			return
		if not pressed.is_empty() and is_instance_valid(pressed[0]):
			(pressed[0] as Button).disabled = true
		home.touch()
		home._rework_done = {"kind": kind, "skill": skill, "before": before, "now": int(result.now), "broke": bool(result.broke)}
		home._rework_hold = {"kind": kind, "skill": skill, "at": at, "sort": _sort_mark(home)} if at >= 0 and not bool(result.broke) else {}
		if bool(result.broke):
			home._rework_pick = ""
		else:
			## Its new photograph taken while the ladder spins, for the page drawn after it lands.
			Thumbs.request(Thumbs.gem_key(result.stone), "gem", {"stone": result.stone}, func(_texture: Texture2D) -> void: pass)
		## Told a moment after the reveal, or as soon as the page is left before it is over.
		var settle: Callable = home.when_done(reveal, func() -> void: home.profile_changed.emit())
		reveal.finished.connect(func() -> void:
			if not bool(result.broke) and is_instance_valid(side_box):
				## What the landing did to its worth (and what is inside it), under the ladder.
				var said: Control = _rework_result(side_box, before, result.stone, kind)
				side_box.move_child(said, reveal.get_index() + 1)
				DeepUi.pop_in(said, 0.05)
				## On the phone what was at stake gives its room to what the fire did with it.
				if DeepUi.phone and stake != null and is_instance_valid(stake):
					stake.queue_free()
			home.get_tree().create_timer(1.6).timeout.connect(settle), CONNECT_ONE_SHOT)
		_tell_if_cut_short(home, reveal, before, result, kind)
		reveal.play(int(result.now), bool(result.broke)))
	## The kit's green main action, its price on it, on an ink plate (the panel is the stone's color).
	DeepUi.priced(go, str(price))
	pressed.append(go)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if side_foot != null:
		home.ink_under_go(side_foot)
	go.disabled = not refusal.is_empty()
	var price_words: String = "The price follows the stone's worth."
	go.tooltip_text = refusal if not refusal.is_empty() else price_words
	## Wrapped on the phone: a long refusal widened the column and squeezed the vault beside it.
	var said := DeepUi.label(side_foot if side_foot != null else side_box, refusal if not refusal.is_empty() else price_words, 11 if DeepUi.phone else 12, DeepUi.BAD if not refusal.is_empty() else DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if DeepUi.phone:
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home.enter(side, 0.1)

static func _tell_if_cut_short(home: Control, reveal: Control, before: Dictionary, result: Dictionary, kind: String) -> void:
	## The Wheel's or the Oven's ceremony let go before it landed (another page opened mid-spin, a
	## number key): the stone is already changed, so the result is said in a toast rather than
	## lost with the page (December 5, 2026). Escape lands it first and says nothing here.
	var landed: Array = [false]
	reveal.connect("finished", func() -> void: landed[0] = true, CONNECT_ONE_SHOT)
	reveal.tree_exiting.connect(func() -> void:
		if landed[0] or not is_instance_valid(home):
			return
		var named: String = DeepUi.skill_name(before)
		var words: Dictionary = machine(kind)
		if bool(result.get("broke", false)):
			home.tell("%s shattered %s" % [named, words["in"]], DeepUi.BAD, "split_shield")
			return
		var was: int = int(before.get(kind, 0))
		var now: int = int(result.get("now", was))
		var gain: float = float(now - was) if kind == "carat" else float(reveal.call("quality", now)) - float(reveal.call("quality", was))
		home.tell("%s came %s %s (was %s)" % [named, words.out, _rung_label(kind, now), _rung_label(kind, was)],
			DeepUi.GOOD if gain > 0.001 else (DeepUi.BAD if gain < -0.001 else DeepUi.MUTED), str(words.glyph)), CONNECT_ONE_SHOT)

static func _open_on_a_stone(home: Control, kind: String) -> void:
	## The machines open on a stone (the owner's workshop review U6, December 2, 2026):
	## the one the vault's button sent, otherwise the best kept stone that can go in, so the page
	## shows its ladder and odds at once instead of a box of rules. A stone that just shattered
	## leaves its loss on show instead.
	if not home._rework_pick.is_empty() and not DeepProfile.owned(home.profile, home._rework_pick).is_empty():
		return
	var done: Dictionary = home._rework_done
	if bool(done.get("broke", false)) and str(done.get("kind", "")) == kind:
		return
	var best: String = ""
	var best_grade: float = -1.0
	for stone in home.profile.get("vault", {}).values():
		if not stone is Dictionary:
			continue
		var skill: String = str(stone.get("skill", ""))
		if DeepStone.is_birthstone(stone) or DeepContent.is_transcendent(skill):
			continue
		## The Flux never opens on a stone already as heavy as a stone can be.
		if kind == "carat" and int(stone.get("carat", 1)) >= DeepStone.carat_max():
			continue
		var grade: float = float(DeepStone.grade(stone).get("score", 0))
		## One the purse can pay for first.
		if int(home.profile.get("gold", 0)) >= DeepEconomy.rework_price(stone):
			grade += 1000.0
		if grade > best_grade:
			best_grade = grade
			best = skill
	home._rework_pick = best

static func _rework_panel(home: Control, panel: Control, kind: String, stones: Array) -> void:
	## A machine's panel on the desk (the Wheel, the Oven, the Flux), in the Vault's shape: the
	## stone's name large on its own color, the jeweller's words on the strip, an ink card holding
	## the stone and the ladder it lands on (what the fire puts at stake over it), an ink card of
	## the odds (or, once it has landed, what the work did), and the green Recut / Fire / Grow with
	## its price in the actions row. Nothing picked: the work's terms; a stone that broke: what was
	## lost.
	var words: Dictionary = machine(kind)
	var holder := Control.new()
	holder.name = "ReworkPanel"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(holder)
	var used: bool = DeepEconomy.rework_used(home.profile, kind)
	var stone: Dictionary = DeepProfile.owned(home.profile, home._rework_pick)
	var done: Dictionary = home._rework_done
	var held: bool = used and str(done.get("kind", "")) == kind and (str(done.get("skill", "")) == home._rework_pick
		or (bool(done.get("broke", false)) and home._rework_pick.is_empty()))
	var fam: Dictionary = DeepUi.family(home.tone())
	var body_card := func(at: Rect2) -> VBoxContainer:
		var card := PanelContainer.new()
		var style := DeepUi.plate_style(home.tone(), 0.0, 12.0)
		style.content_margin_left = 24
		style.content_margin_right = 22
		style.content_margin_top = 16
		style.content_margin_bottom = 16
		card.add_theme_stylebox_override("panel", style)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.position = at.position
		card.size = at.size
		card.custom_minimum_size = at.size
		holder.add_child(card)
		var box := DeepUi.vbox(card, 8)
		return box
	if stone.is_empty() and held and bool(done.broke):
		var lost_name: String = DeepUi.skill_name(done.before)
		home.panel_name(holder, lost_name, VaultPage.name_size(lost_name))
		home.panel_strip(holder, "Shattered %s" % words["in"])
		var box: VBoxContainer = body_card.call(Rect2(26, 332, 644, 300))
		var lost := Rework.new(done.before, kind, REWORK_EDGE, false, false)
		lost.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lost.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(lost)
		lost.settle(int(done.now), true)
		var foot: VBoxContainer = body_card.call(Rect2(26, 650, 644, 106))
		DeepUi.label(foot, "Choose another stone from your vault.", 18, DeepUi.PAPER).add_theme_font_override("font", DeepUi.bold_font())
		DeepUi.label(foot, risk_line(done.before, kind), 15, DeepUi.DANGER)
		return
	if stone.is_empty():
		home.panel_name(holder, str(words.title), VaultPage.name_size(str(words.title)))
		home.panel_strip(holder, "Choose a stone from your vault")
		var box: VBoxContainer = body_card.call(Rect2(26, 332, 644, 300))
		DeepUi.small_label(box, "The work", DeepUi.DIM)
		var share: float = float(DeepContent.constant("rework_price_mult", 0.5))
		for line in [[str(words.glyph), str(words.work), DeepUi.PAPER],
				["coin", "Costs %s the stone's worth, %d gold at the least." % ["half" if is_equal_approx(share, 0.5) else "%d%% of" % roundi(share * 100.0), int(DeepContent.constant("rework_gold_min", 25))], DeepUi.GOLD_HI],
				["split_shield", risk_line({}, kind), DeepUi.DANGER],
				["calendar", "Once a day, and again after a restock." if not used else "Today's go is spent%s." % (": a restock at the counter opens it again" if not DeepEconomy.restocked_today(home.profile) else ""), DeepUi.MUTED]]:
			VaultPage._wrap_words(DeepUi.stat(box, str(line[0]), str(line[1]), line[2], 17), 560.0)
		return
	home.panel_name(holder, DeepUi.skill_name(stone), VaultPage.name_size(DeepUi.skill_name(stone)))
	home.panel_strip(holder, "%s · %s" % [str(words.on), VaultPage._jeweller(done.before if held else stone)])
	var box: VBoxContainer = body_card.call(Rect2(26, 332, 644, 300))
	var stake: Control = null
	if kind == "clarity" and not held and not stone.get("inclusions", []).is_empty():
		stake = _at_stake(box, stone.get("inclusions", []), "At stake in the fire:")
	var reveal := Rework.new(done.before if held else stone, kind, REWORK_EDGE * 0.8, false, false)
	reveal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reveal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(reveal)
	var lower: VBoxContainer = body_card.call(Rect2(26, 650, 644, 106))
	if held:
		reveal.settle(int(done.now), false)
		var picture: Variant = reveal.get("_picture")
		if picture is Control:
			(picture as Control).call("configure", stone)
		_rework_result(lower, done.before, stone, kind)
	else:
		_odds_into(lower, stone, kind)
	var refusal: String = DeepEconomy.rework_refusal(home.profile, home._rework_pick, kind)
	var price: int = DeepEconomy.rework_price(stone)
	var row: HBoxContainer = home.panel_actions(holder)
	var pressed: Array = []
	var go := DeepUi.go_button(row, str(words.glyph), str(words.verb) % DeepUi.skill_name(stone), func() -> void:
		var skill: String = home._rework_pick
		## The stone as it goes in, and where its tile stands: the rework changes it in place.
		var before: Dictionary = DeepProfile.owned(home.profile, skill).duplicate(true)
		var at: int = stones.map(func(s: Dictionary) -> String: return str(s.get("skill", ""))).find(skill)
		var result: Dictionary = DeepEconomy.rework(home.profile, skill, kind)
		if not bool(result.get("ok", false)):
			return
		if not pressed.is_empty() and is_instance_valid(pressed[0]):
			(pressed[0] as Button).disabled = true
		home.touch()
		home._rework_done = {"kind": kind, "skill": skill, "before": before, "now": int(result.now), "broke": bool(result.broke)}
		home._rework_hold = {"kind": kind, "skill": skill, "at": at, "sort": _sort_mark(home)} if at >= 0 and not bool(result.broke) else {}
		if bool(result.broke):
			home._rework_pick = ""
		else:
			Thumbs.request(Thumbs.gem_key(result.stone), "gem", {"stone": result.stone}, func(_texture: Texture2D) -> void: pass)
		var settle: Callable = home.when_done(reveal, func() -> void: home.profile_changed.emit())
		reveal.finished.connect(func() -> void:
			if not bool(result.broke) and is_instance_valid(lower):
				## What the landing did to its worth (and what is inside it), where the odds were.
				DeepUi.clear(lower)
				var said: Control = _rework_result(lower, before, result.stone, kind)
				DeepUi.pop_in(said, 0.05)
			home.get_tree().create_timer(1.6).timeout.connect(settle), CONNECT_ONE_SHOT)
		_tell_if_cut_short(home, reveal, before, result, kind)
		reveal.play(int(result.now), bool(result.broke)))
	go.name = "ReworkGo"
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pressed.append(go)
	_go_price_text(go, str(price), refusal.is_empty())
	go.disabled = not refusal.is_empty()
	go.tooltip_text = refusal if not refusal.is_empty() else "The price follows the stone's worth."
	if not refusal.is_empty():
		## Why it cannot be pressed, said in place beside it.
		var why := PanelContainer.new()
		var why_style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 8.0, 0.0)
		why_style.content_margin_left = 16
		why_style.content_margin_right = 16
		why.add_theme_stylebox_override("panel", why_style)
		why.custom_minimum_size.x = 220
		row.add_child(why)
		DeepUi.wrap(why, refusal, 15, DeepUi.DANGER, HORIZONTAL_ALIGNMENT_LEFT, 190.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.enter(row, 0.2)

static func _odds_into(box: VBoxContainer, stone: Dictionary, kind: String) -> void:
	## What a stone could come out as, an odds bar in each rung's color, and the risk.
	var head := DeepUi.hbox(box, 12)
	DeepUi.small_label(head, "What it could come out as", DeepUi.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.stat(head, "split_shield", risk_short(stone, kind), DeepUi.DANGER, 15)
	HomeParts.odds_bar(box, _odds_parts(stone, kind, DeepUi.DANGER))

static func _odds_parts(stone: Dictionary, kind: String, shatter: Color = DeepUi.BAD) -> Array:
	## The odds bar's parts: each rung (or each weight) it could land on, in its color, and the
	## share that shatters.
	var parts: Array = []
	for entry in DeepEconomy.rework_odds(stone, kind):
		if str(entry[0]) == "break":
			parts.append({"label": "Shatters", "share": float(entry[1]), "color": shatter})
		else:
			var rung: int = int(entry[0])
			parts.append({"label": _rung_label(kind, rung), "share": float(entry[1]), "color": _rung_tone(kind, rung, int(stone.get("carat", 1)))})
	return parts

static func _go_price_text(b: Button, sum: String, afford: bool) -> void:
	## A sum after a green button's words (`go_price` takes a number).
	go_price(b, int(sum), afford)

static func _rework_head(side_box: VBoxContainer, stone: Dictionary, kind: String) -> HBoxContainer:
	## The stone's name and what it is. On the phone (K7 round 3, November 16, 2026) a row with
	## no heading over it (the page's title says where it is): the stone small at its start
	## (the page stands the Rework's own picture there, `Rework.holder`), its name and its carat,
	## Cut and Clarity to the right. The row is returned for the stone; on the desk, null.
	var words: Dictionary = machine(kind)
	if DeepUi.phone:
		var row := DeepUi.hbox(side_box, int(DeepUi.pt(8)))
		var said := DeepUi.vbox(row, int(DeepUi.pt(1)))
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		said.alignment = BoxContainer.ALIGNMENT_CENTER
		var named := DeepUi.name_look(DeepUi.title(said, DeepUi.skill_name(stone), 24, DeepUi.color(DeepStone.color(stone)).lightened(0.25)), 24, DeepUi.color(DeepStone.color(stone)).darkened(0.55))
		named.clip_text = true
		named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var marks := DeepUi.hbox(said, int(DeepUi.pt(8)))
		DeepUi.stat(marks, "carat", "%d ct" % int(stone.get("carat", 1)), DeepUi.ACCENT, 12, GemIcons.hint("carat"))
		var cut_now: int = int(stone.get("cut", 0))
		DeepUi.stat(marks, "cut", DeepContent.cut_name(cut_now), _cut_tone(cut_now), 12, GemIcons.hint("cut"))
		var clarity_now: int = int(stone.get("clarity", DeepContent.clear_index()))
		DeepUi.stat(marks, "clarity", DeepContent.clarity_name(clarity_now), _clarity_tone(clarity_now), 12, GemIcons.hint("clarity"))
		return row
	DeepUi.section(side_box, str(words.glyph), str(words.on))
	## The stone's name over it, and the stone standing in all the room the column has left, so
	## a heavy one hangs clear of the name above and the ladder below. The name in the display
	## face over a hard shadow of its own color.
	DeepUi.name_look(DeepUi.title(side_box, DeepUi.skill_name(stone), 24, DeepUi.color(DeepStone.color(stone)).lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER), 24, DeepUi.color(DeepStone.color(stone)).darkened(0.55))
	## Under the name, what the work leaves alone: its carat, and the Clarity on the Wheel or
	## the Cut in the Oven, each in the color its odds are drawn in; in the Flux, both.
	var kept_marks := DeepUi.hbox(side_box, 16)
	kept_marks.alignment = BoxContainer.ALIGNMENT_CENTER
	if kind != "carat":
		DeepUi.stat(kept_marks, "carat", "%d ct" % int(stone.get("carat", 1)), DeepUi.ACCENT, 14, GemIcons.hint("carat"))
	if kind == "carat":
		var cut_kept: int = int(stone.get("cut", 0))
		DeepUi.stat(kept_marks, "cut", DeepContent.cut_name(cut_kept), _cut_tone(cut_kept), 14, GemIcons.hint("cut"))
		var clarity_kept: int = int(stone.get("clarity", DeepContent.clear_index()))
		DeepUi.stat(kept_marks, "clarity", DeepContent.clarity_name(clarity_kept), _clarity_tone(clarity_kept), 14, GemIcons.hint("clarity"))
	elif kind == "cut":
		var clarity: int = int(stone.get("clarity", DeepContent.clear_index()))
		DeepUi.stat(kept_marks, "clarity", DeepContent.clarity_name(clarity), _clarity_tone(clarity), 14, GemIcons.hint("clarity"))
	else:
		var cut: int = int(stone.get("cut", 0))
		DeepUi.stat(kept_marks, "cut", DeepContent.cut_name(cut), _cut_tone(cut), 14, GemIcons.hint("cut"))
	return null

static func _rework_result(parent: Node, before: Dictionary, after: Dictionary, kind: String) -> Control:
	## Under the ladder's "Cut: Poor → Keen", what else the work changed: what the stone is worth
	## now, and in the Oven each thing frozen inside it now, by name.
	var box := DeepUi.vbox(parent, int(DeepUi.pt(3)) if DeepUi.phone else 6)
	var was: int = DeepStone.value(before)
	var now: int = DeepStone.value(after)
	var tone: Color = DeepUi.GOOD if now > was else (DeepUi.BAD if now < was else DeepUi.MUTED)
	## On the phone the worth and the grade share a line (K7 round 3).
	var sums: BoxContainer = box
	if DeepUi.phone:
		sums = DeepUi.hbox(box, int(DeepUi.pt(12)))
		sums.alignment = BoxContainer.ALIGNMENT_CENTER
	var worth := DeepUi.stat(sums, "coin", "Worth %d → %d" % [was, now], tone, 15, "What it sells for, before and after")
	worth.alignment = BoxContainer.ALIGNMENT_CENTER
	var graded_was: int = int(DeepStone.grade(before).score)
	var graded_now: int = int(DeepStone.grade(after).score)
	if DeepUi.phone:
		_grade_said(sums, graded_was, graded_now)
	if kind == "clarity":
		var found: Array = after.get("inclusions", [])
		## What the heat took, by name, and on a stone fired Flawless what it gave instead (K7).
		var lost: Array = before.get("inclusions", []).filter(func(key: Variant) -> bool: return not found.has(key))
		if not lost.is_empty():
			_at_stake(box, lost, "Lost to the heat:")
		var inside := DeepUi.hbox(box, 6)
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
		if found.is_empty() and not DeepStone.is_flawless(after):
			DeepUi.pill(inside, "prism", "Nothing frozen inside", DeepUi.MUTED, 12)
		for key in found:
			var capsule := DeepUi.pill(inside, "prism", str(DeepContent.inclusion(str(key)).get("name", key)), INCLUSION_TONE, 12)
			var named: String = str(key)
			Tips.attach(capsule, func() -> Control: return _inclusion_plate(named))
		if DeepStone.is_flawless(after):
			var rings: float = float(DeepContent.clarity_entry(int(after.get("clarity", 0))).get("resonance_mult", 3.0))
			var lit := DeepUi.stat(box, "star", "Rings for %s× Resonance · its Flawless line is lit" % ("%.1f" % rings).trim_suffix(".0"), DeepUi.tier_color("PEERLESS"), 12 if DeepUi.phone else 13,
				"Flawless: %s" % DeepStone.flawless_text(after) if DeepStone.skill_of(after).get("flawless", null) is Dictionary else "")
			lit.alignment = BoxContainer.ALIGNMENT_CENTER
	if not DeepUi.phone:
		_grade_said(box, graded_was, graded_now)
	return box

static func _grade_said(parent: Node, was: int, now: int) -> void:
	var grade := DeepUi.stat(parent, "star", "Grade %d → %d" % [was, now], DeepUi.GOOD if now > was else (DeepUi.BAD if now < was else DeepUi.MUTED), 13, "Its grade, before and after")
	grade.alignment = BoxContainer.ALIGNMENT_CENTER

static func _at_stake(parent: Node, keys: Array, words: String) -> HFlowContainer:
	## A line of inclusions by name: those the Oven's fire will draw again, or those it took.
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(row)
	DeepUi.label(row, words, 12, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for key in keys:
		var capsule := DeepUi.pill(row, "prism", str(DeepContent.inclusion(str(key)).get("name", key)), INCLUSION_TONE, 12)
		var named: String = str(key)
		Tips.attach(capsule, func() -> Control: return _inclusion_plate(named))
	return row

static func _sort_mark(home: Control) -> String:
	## The picker's sort and filters as they stand, so a held place lasts only while they do.
	var s: Dictionary = StoneBrowser.settings(home, "bench")
	return var_to_str([s.get("sort", ""), s.get("desc", true), s.get("colors", []), s.get("rarity", ""), s.get("query", "")])

static func _held_in_place(home: Control, kind: String, stones: Array) -> Array:
	## The picker's stones, with the one just reworked kept where its tile stood before: its new
	## grade would otherwise move it across the page under the player's eye. Only on the page
	## it was reworked on, and only while the sort and the filters are as they were.
	var hold: Dictionary = home._rework_hold
	if str(hold.get("kind", "")) != kind or str(hold.get("sort", "")) != _sort_mark(home):
		return stones
	var skill: String = str(hold.get("skill", ""))
	var from: int = stones.map(func(s: Dictionary) -> String: return str(s.get("skill", ""))).find(skill)
	if from < 0:
		return stones
	var out: Array = stones.duplicate()
	var stone: Dictionary = out.pop_at(from)
	out.insert(clampi(int(hold.get("at", from)), 0, out.size()), stone)
	return out

static func _cut_tone(rung: int) -> Color:
	## Each Cut its own color on the Wheel's odds: from the accent's gold at the worst to green
	## at the best.
	return DeepUi.ACCENT.lerp(DeepUi.GOOD, float(rung) / float(maxi(1, DeepContent.cuts().size() - 1)))

static func _clarity_tone(rung: int) -> Color:
	## Each Clarity its own color on the Oven's odds: Clear a plain grey, the rungs below it a
	## deeper violet the more is frozen inside, the rungs above it a paler ice the purer.
	var clear: int = DeepContent.clear_index()
	if rung == clear:
		return Color("a7adb9")
	if rung < clear:
		return Color("d6c0ff").lerp(Color("7b42e6"), float(clear - 1 - rung) / float(maxi(1, clear - 1)))
	var top: int = DeepContent.clarities().size() - 1
	return Color("5fbdf5").lerp(Color("e4faff"), float(rung - clear - 1) / float(maxi(1, top - clear - 1)))

# --- shared ------------------------------------------------------------------------------------------

static func _wrap_stat(stat: Control, width: float) -> void:
	## On the phone a stat's words wrap at `width` rather than run the page off the screen's
	## edge (the Wheel's terms, the contract's list of vault stones). The desk's stay one line.
	if not DeepUi.phone:
		return
	for child in stat.get_children():
		if child is Label:
			(child as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(child as Label).custom_minimum_size.x = width
