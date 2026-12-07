extends RefCounted
## The market on the phone (docs/PHONE_UI.md, board home-market, approved November 7, 2026), in the
## Poster look (November 27, 2026). The desk's parts become four tabs of one page: Cut and read
## (the case's three cards headed in their gems' colors), Geodes (today's and the week's, each a
## card with Crack it), Commissions and The bench (rows, as the desk's tabbed box). Each fills the
## page; one taller than the screen scrolls. No color panel: the page is one list at a time
## (SHELL.md, `panel_pt` 0), the field lit only on the rail. The Wheel's, the Oven's and the
## contract's own pages are the desk's, fitted to the phone where they are built (market_page.gd).

const MarketPage = preload("res://view/home/market_page.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")

const TABS: Array = [["case", "gem", "Cut and appraised"], ["geodes", "geode", "Geodes"], ["commissions", "flag", "Commissions"], ["bench", "hammer", "The bench"]]

static func build(home: Control, content: VBoxContainer) -> void:
	if not bool(home.profile.get("daily", {}).get("market_seen", false)) and home.profile.get("daily", null) is Dictionary:
		home.profile.daily.market_seen = true
		home.call_deferred("touch")
	match home._market_view:
		"wheel", "oven":
			MarketPage._rework_page(home, content, "cut" if home._market_view == "wheel" else "clarity")
			return
		"contract":
			MarketPage._contract_page(home, content)
			return
	home._rework_done = {}
	home._rework_hold = {}
	var areas: Dictionary = home.areas(null, {"panel_pt": 0})
	var work: Control = areas.work
	var box: Rect2 = areas.work_box
	var page := DeepUi.vbox(work, int(DeepUi.pt(6)))
	page.position = box.position
	page.size = box.size
	var head := DeepUi.hbox(page, int(DeepUi.pt(8)))
	## The place's name on its own field (the phone has no panel to carry it), the turn-over and Restock.
	var named := DeepUi.title_strip(head, "The market", 22, HomeParts.page_tone("market"), DeepUi.INK)
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.spacer(head)
	var left: int = DeepEconomy.seconds_to_tomorrow()
	var timer := DeepUi.stat(head, "hourglass", "New stock in %dh %02dm" % [left / 3600, (left % 3600) / 60], DeepUi.MUTED, 11)
	timer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var price: int = DeepEconomy.restock_price()
	var done: bool = DeepEconomy.restocked_today(home.profile)
	var gold: int = int(home.profile.get("gold", 0))
	var restock: Button
	if done:
		restock = DeepUi.quiet_button(head, "reroll", "Restocked", Callable(), false, 12)
		restock.disabled = true
	else:
		restock = DeepUi.price_button(head, "Restock", price, func() -> void:
			if bool(DeepEconomy.restock(home.profile).get("ok", false)):
				DeepAudio.play("buy")
				home.profile_changed.emit(), gold >= price)
		home.gold_gate(restock, price)
	restock.name = "Restock"
	restock.custom_minimum_size.y = DeepUi.pt(34)
	## Its plate (held) says what it brings, the Wheel and the Oven opened again among it (K8).
	var said: String = MarketPage.restock_words(done)
	Tips.attach(restock, func() -> Control: return Plates.words("Restock", said))
	var tab: String = str(home.get_meta("market_tab", "case"))
	var tabs := DeepUi.hbox(page, int(DeepUi.pt(3)))
	## A sideways flick over the page turns them too (view/ui/swipe.gd).
	tabs.set_meta("swipe_tabs", true)
	for entry in TABS:
		var key: String = str(entry[0])
		var count: int = 0
		match key:
			"case": count = DeepEconomy.case_stones(home.profile).filter(func(e: Dictionary) -> bool: return not bool(e.get("bought", false))).size()
			"geodes": count = DeepEconomy.shelf(home.profile).filter(func(g: Dictionary) -> bool: return not bool(g.get("bought", false))).size()
			"commissions": count = DeepEconomy.ready_count(home.profile)
		var b := DeepUi.tab_button(tabs, str(entry[1]), str(entry[2]), key == tab, func() -> void:
			home.set_meta("market_tab", key)
			home._render(), 12, count)
		b.name = "Tab_" + key
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = DeepUi.pt(34)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.set_meta("may_scroll", true)
	page.add_child(scroll)
	var body := DeepUi.vbox(scroll, int(DeepUi.pt(6)))
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	match tab:
		"geodes":
			var row := DeepUi.hbox(body, int(DeepUi.pt(12)))
			row.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var shelf: Array = DeepEconomy.shelf(home.profile)
			if shelf.is_empty():
				DeepUi.wrap(row, "Geodes come from the mines you have opened.", 13, DeepUi.DIM)
			for geode in shelf:
				var cell := DeepUi.vbox(row, 0)
				cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
				MarketPage._geode_card(home, cell, geode)
			home.let_go_kept("shelf|", shelf.map(func(g: Dictionary) -> String: return MarketPage._shelf_key(g)))
		"commissions":
			var holder := DeepUi.vbox(body, 0)
			holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
			home.region(holder, "market_commissions", func(h: Control) -> void: MarketPage._commissions(home, h))
		"bench":
			MarketPage._bench(home, body)
		_:
			var holder := DeepUi.vbox(body, 0)
			holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
			home.region(holder, "market_case", func(h: Control) -> void: MarketPage._case(home, h))
