extends RefCounted
## The rooms of a run (an oddity and the card rooms, the landing, the stall, the altar, the hoard),
## moved out of view/run/descent_screen.gd so they compile the first time a run reaches one instead
## of with the screen (card T4, owner, December 6, 2026). The code is the screen's own, word for
## word; it reaches the screen's state and helpers through `_screen`.

## The screen this part belongs to (view/run/descent_screen.gd), untyped: a typed
## reference would compile the screen again with the part. (Not `s`: the screen names
## hundreds of locals and lambda parameters `s`, and any of them would hide it.)
var _screen

const StoneCard = preload("res://view/gems/stone_card.gd")
const Rework = preload("res://view/gems/rework.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const Inspector = preload("res://view/inspect/inspector.gd")
const Roster = preload("res://view/home/roster.gd")
const Plates = preload("res://view/ui/plates.gd")
const Tips = preload("res://view/ui/tips.gd")
const Keystones = preload("res://view/run/parts/keystones.gd")

func _init(screen) -> void:
	_screen = screen


## How many things to work on stand on one line of a room's second page.
const WORK_PAGE: int = 8
## How long the well keeps its answer to itself, and how each rung of it looks and sounds.
const WELL_SUSPENSE: float = 2.2
const WELL_TONES: Array = [Color("7d8494"), Color("7fb2ff"), Color("73d98c"), Color("ffc857"), Color("ffe08a")]
const WELL_VOICES: Array = ["gem_fizzle", "stone_found", "grade_precious", "grade_exquisite", "grade_peerless"]
## How many raw stones the acid bath lays out, and how many patterns the shrine offers.
const RACK_SHELF: int = 12
const SHRINE_OFFERS: int = 3
## What the shrine calls each family of trigger, and what it says the family asks for. The
## shrine blesses a whole family, so it never quotes one gem's line on its Cut ladder.
const SHRINE_WORDS: Dictionary = {"pair": ["Pair", "Gems that need two dice alike."], "two_pair": ["Two pair", "Gems that need two pairs."],
	"triple": ["Three of a kind", "Gems that need three dice alike."], "quad": ["Four of a kind", "Gems that need four dice alike."],
	"quint": ["Five of a kind", "Gems that need all five alike."], "full_house": ["Full house", "Gems that need three alike and a pair."],
	"straight": ["Straight", "Gems that need a run of values."], "skip_straight": ["Skip straight", "Gems that need a run of all odd or all even values."],
	"odd": ["Odd dice", "Gems that count the dice showing odd values."], "even": ["Even dice", "Gems that count the dice showing even values."],
	"all_odd": ["All odd", "Gems that need every die odd."], "all_even": ["All even", "Gems that need every die even."],
	"balanced": ["Odd and even", "Gems that need about as many odd dice as even ones."],
	"distinct": ["Different values", "Gems that count dice with no two alike."], "distinct_dominant": ["One above the rest", "Gems that need the top die to outroll the rest."],
	"value": ["One number", "Gems that need a die showing one exact number."], "at_most": ["A low die", "Gems that need a die at or under their line."],
	"below": ["A low die", "Gems that need a die under their line."], "at_least": ["A high die", "Gems that need a die showing at least their line."],
	"total_pct_at_least": ["A high total", "Gems that need your dice to add up high."], "total_pct_at_most": ["A low total", "Gems that need your dice to add up low."],
	"high_pct_at_least": ["A near-top roll", "Gems that need a die near the top of its own die (a 6 on a d6, a 12 on a d12)."], "held": ["Held dice", "Gems that count the dice you kept."],
	"rerolled": ["Rerolled dice", "Gems that count the dice you rerolled."], "low_count": ["Low dice", "Gems that count dice in the low half of their die (1-3 on a d6)."],
	"crowns": ["Crowns", "Gems that count dice on their own top face."], "crowns_at_most": ["Few crowns", "Gems that want few dice on their top face."],
	"pyrite": ["Pyrite", "Gems that need pyrite in hand."], "fizzles": ["Fizzles", "Gems that pay off on gems that stayed dark."]}
## The mark for one piece of work, by the action it takes. See `choice_glyph`.
const CHOICE_GLYPHS: Dictionary = {"none": "next", "reroll_cut": "cut", "reroll_clarity": "clarity", "push_clarity": "flame", "remove_inclusion": "clean_drop",
	"fuse": "flame", "geode_buy": "geode", "etch": "spark", "pattern": "die", "material": "drop", "reset": "flame", "trade_up": "scales", "shrine": "star",
	"idol": "eye", "echo_stone": "copy", "collector_sell": "coins", "collector_buy": "purse", "heal": "heart", "max_hp": "heart_plus", "ore": "coins", "appraise": "loupe",
	"acid_appraise": "flask", "tumble": "reroll", "upsize": "rise", "downsize": "fall", "temper": "rise", "raise_face": "rise", "lower_face": "fall",
	"pry": "pick", "chips": "gem", "wishing_well": "gem", "hollow": "widening_spiral", "polish": "buff_wheel", "chisel": "chisel",
	"bones": "tumbling_dice", "dig": "pickaxe", "take_pile": "bag", "stray_free": "lock_open", "stray_treat": "heart_plus", "lock_turn": "chest", "lock_pry": "lock_open",
	"oath": "contract", "delver_swap": "flip", "delver_trade": "twin_stones", "map": "map", "kit_all": "pickaxe"}

const HEAD_LINE_RIGHT: float = 470.0

# --- the stall -----------------------------------------------------------------------------------

func _show_stall() -> void:
	var chamber: Dictionary = _screen.run.chamber
	var unit: Dictionary = _screen.me()
	var cost: int = DeepDescent.appraise_cost(_screen.run, _screen.local_id)
	var stock: Array = DeepDescent.stall_stock(_screen.run, _screen.local_id)
	_goods_after_restock()
	var counter: Node3D = _screen._stage.stall(stock, cost, _screen._stall_cap(), CounterMarks.heaviest_on_rail(unit))
	if counter != null:
		## Every price on the counter says whether this purse can meet it.
		if counter.has_method("set_purse"):
			counter.set_purse(int(unit.get("ore", 0)))
		## The others dim only while a ware is raised: a sale or a Restock that let it go
		## brings them back.
		if counter.has_method("set_raised"):
			counter.call("set_raised", _screen._pinned.trim_prefix("item:") if _screen._pinned.begins_with("item:") else "")
		## Goods a Restock cleared off the counter are no longer anything to point at.
		var listed: Array = stock.map(func(i: Dictionary) -> String: return "item:%s" % str(i.get("id", "")))
		for pick_id in _screen._stage.pick_ids():
			if str(pick_id).begins_with("item:") and not listed.has(str(pick_id)):
				if _screen._pinned == str(pick_id):
					_screen._pinned = ""
					_screen._chip_pick = ""
				_screen._stage.remove_pick(str(pick_id))
		for item in stock:
			var id: String = "item:%s" % str(item.id)
			if not str(item.get("sold", "")).is_empty():
				if counter.has_item(str(item.id)):
					_screen._stage.stall_sold(str(item.id), _screen._pill_centre("bag"), false)
				_screen._stage.remove_pick(id)
				continue
			if not _screen._stage.has_pick(id) and counter.has_item(str(item.id)):
				var goods: Dictionary = item
				var key: String = str(item.id)
				_screen._stage.add_pick(id, counter.item_node(key), Vector3(0.3, 0.32, 0.3), {
					"hover": func(on: bool) -> void:
						if is_instance_valid(counter):
							counter.set_hover(key, on)
						## A die on the counter trades only for one of yours of its size (review card
						## X16): pointing at it lights those on the dock and dims the rest.
						if str(goods.get("kind", "stone")) == "die":
							_light_trade_ins(goods if on else {}),
					"drag": func() -> Variant:
						## A stone is dragged where it is wanted. A die cannot be: it is traded
						## for one of your own, so it is clicked and the trade-in is chosen.
						if str(goods.get("kind", "stone")) == "die":
							return null
						if not DeepDescent.at_stall(_screen.run) or bool(_screen.me().get("downed", false)) or _screen._goods_shut():
							return null
						if int(_screen.me().get("ore", 0)) < int(goods.price):
							## A stone it cannot pay for stays on the counter, and says why: the drag
							## did nothing and said nothing, only the price was red (November 20, 2026).
							DeepAudio.play("ui_back", {"volume": 0.6})
							_screen.toast(_short_words(int(goods.price), int(_screen.me().get("ore", 0))), DeepUi.BAD, "ore", 3.6)
							return null
						return {"kind": "shop_item", "item_id": key, "item_kind": "stone", "price": int(goods.price), "stone": goods.stone},
					"preview": func() -> Control:
						return Thumbs.DieThumb.new(goods.die, 64) if str(goods.get("kind", "stone")) == "die" else Thumbs.GemThumb.new(goods.stone, 64)})
		if not _screen._stage.has_pick("scales"):
			_screen._stage.add_pick("scales", counter.scales, Vector3(0.55, 0.55, 0.35), {
				"hover": func(on: bool) -> void:
					if is_instance_valid(counter):
						counter.glow("scales", on)
						## The pans name their price the moment a stone is lifted towards them.
						var held: Dictionary = _screen._dragged_stone() if on else {}
						counter.set_scales_price(DeepStone.sell_value(held) if not held.is_empty() and not DeepStone.known_fragile(held) else -1),
				"accepts": func(data: Dictionary) -> bool:
					## Anything you carry, set or loose, read or still in its rock: the buyer
					## pays what a size class is worth for one nobody has read.
					return str(data.get("kind", "")) == "stone" and not bool(_screen.me().get("downed", false)) and not DeepStone.known_fragile(DeepOddities.find_stone(_screen.me(), str(data.get("stone_id", "")))),
				"drop": func(data: Dictionary) -> void: _screen._sell(str(data.stone_id))})
		if not _screen._stage.has_pick("lens"):
			_screen._stage.add_pick("lens", counter.lens, Vector3(0.35, 0.55, 0.35), {
				"hover": func(on: bool) -> void:
					if is_instance_valid(counter):
						counter.glow("lens", on),
				"accepts": func(data: Dictionary) -> bool:
					return str(data.get("kind", "")) == "stone" and int(data.get("from_socket", -1)) < 0 and not bool(data.get("appraised", false)) and not bool(_screen.me().get("downed", false)) and int(_screen.me().get("ore", 0)) >= DeepDescent.appraise_cost(_screen.run, _screen.local_id),
				"drop": func(data: Dictionary) -> void: _screen._appraise(str(data.stone_id))})
	## The bag stays shut as the party walks up: open, it stood over the goods' price tags. It
	## opens for the length of a drag off the counter (run_dock.gd), and from the strip.
	_screen._crossroads.visible = true
	## The purse stands on a strip at the end of the name's field (the board's), in the gold.
	_screen._set_cross_mark("purse", DeepUi.CHAMBER_colorS.get("merchant", DeepUi.GOOD), ("%d to spend" if DeepUi.phone else "%d pyrite to spend") % int(unit.get("ore", 0)), "ore", DeepUi.ACCENT_HI)
	_screen._cross_title.text = "A merchant"
	_screen._cross_sub.text = "Tap a ware to read it and buy it." if DeepUi.phone else "Drag a stone onto your rail or your bag to buy it. Click the die to trade one of yours for it."
	if bool(unit.get("downed", false)):
		_screen._cross_sub.text = "You are down, and the merchant will not deal with you until you are back on your feet at the next landing."
	DeepUi.clear(_screen._cross_hint)
	## Poster (board merchant.png): what the Scales and the Lens are for is said on their own
	## signposts by them ("SCALES / Sell / any stone, read or raw", "LENS / Appraise 25 / a raw
	## stone"), not on strips under the room's name. A tool with nothing in it for this player is
	## greyed on the counter, its signpost saying why (the owner, November 17, 2026).
	var lens_shut: String = _screen._stall_shut("lens")
	var scales_shut: String = _screen._stall_shut("scales")
	if counter != null and counter.has_method("set_shut"):
		counter.set_shut("lens", not lens_shut.is_empty())
		counter.set_shut("scales", not scales_shut.is_empty())
	if counter != null and counter.has_method("say_shut"):
		counter.say_shut("lens", lens_shut)
		counter.say_shut("scales", scales_shut)
	## The phone's services are one row of keys under the line (mobile pass M3, December 3, 2026):
	## Sell · Appraise 25 · Restock 15, the counter's signposts gone (stall.gd). A key with
	## nothing behind it is dimmed and says why when pressed, as the signpost did.
	if DeepUi.phone and not bool(unit.get("downed", false)) and not bool(unit.get("ready", false)):
		var sell := DeepUi.quiet_button(_screen._cross_hint, "scales", "Sell", _screen._press_pick.bind("scales"))
		sell.name = "Sell"
		sell.custom_minimum_size.y = DeepUi.pt(32)
		sell.modulate.a = 0.5 if not scales_shut.is_empty() else 1.0
		var read := DeepUi.price_button(_screen._cross_hint, "Appraise", cost, _screen._press_pick.bind("lens"), int(unit.get("ore", 0)) >= cost, "ore")
		read.name = "Appraise"
		read.icon = GemIcons.texture("loupe", GemIcons.baked_size(18.0))
		## Short of the fee it still opens, to say so (the lens's own list shuts its keys).
		read.disabled = false
		read.custom_minimum_size.y = DeepUi.pt(32)
		read.modulate.a = 0.5 if not lens_shut.is_empty() else 1.0
	## A Restock (review card S1): new goods for pyrite, dearer each time (15, 25, 45, 75, ...).
	## The kit's priced button under the line (the board's "Restock · 15"): the price on it, coral
	## and shut when the purse is short.
	var restock: int = DeepDescent.restock_cost(_screen.run, _screen.local_id)
	if not bool(unit.get("downed", false)) and not bool(unit.get("ready", false)):
		var again := DeepUi.price_button(_screen._cross_hint, "Restock", restock, _ask_restock, int(unit.get("ore", 0)) >= restock, "ore")
		again.name = "Restock"
		again.icon = GemIcons.texture("reroll", GemIcons.baked_size(18.0))
		again.disabled = int(unit.get("ore", 0)) < restock
		if DeepUi.phone:
			again.custom_minimum_size.y = DeepUi.pt(32)
		var used: int = int(_screen.run.get("chamber", {}).get("restocks", {}).get(_screen.local_id, 0))
		var said: String = "New goods on the counter, still chosen for what you carry; what you bought stays bought. Now and then one is a lucky find."
		said += " %d pyrite now, dearer each time after (next %d, then %d)." % [restock, DeepDescent.restock_price_at(used + 1), DeepDescent.restock_price_at(used + 2)]
		Tips.attach(again, func() -> Control: return Plates.words("Restock", said, "reroll", DeepUi.ORE))
	if DeepUi.phone:
		_stall_row(stock, unit)
	## Done here is the stall's way out, in the room's corner (November 9, 2026).
	if not bool(unit.get("ready", false)) and not bool(unit.get("downed", false)):
		_screen._main(_screen._way_out("Done here", func() -> void:
			_screen._pin("")
			_screen.command.emit({"kind": "leave"})))
	else:
		## Done early, and someone is still at the counter: back to it, to buy or sell more.
		_screen._unready_key("Keep shopping", "Back to the stall while the party is still at it.", "scales")
	_screen._fill_chip()

## A phone ware card's width, in points (four fit beside Done here inside the safe edges), and
## the width of a ware's sheet down the right side, the bag's (mobile pass M1, M2).
const WARE_CARD: float = 128.0
func _stall_row(stock: Array, unit: Dictionary) -> void:
	## The phone's wares as a row of cards across the room's lower half (mobile pass M1, December
	## 3, 2026: the stones on the counter were 20 point targets whose tags overlapped, and the
	## die's was cut by the dock). Each card is its gem, its name, its grade and its price (coral
	## past the purse); a tap raises its sheet down the right (`_stall_chip`) and lights its stone
	## on the counter, which stays behind them. The counter's own tags are not drawn on the phone.
	var ore: int = int(unit.get("ore", 0))
	var wares: Array = stock.filter(func(i: Dictionary) -> bool: return str(i.get("sold", "")).is_empty())
	if wares.is_empty():
		return
	var content: VBoxContainer = _bottom_page()
	var row := DeepUi.hbox(content, int(DeepUi.pt(6)))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.name = "WareRow"
	for index in range(wares.size()):
		var item: Dictionary = wares[index]
		var id: String = "item:%s" % str(item.get("id", ""))
		var die: bool = str(item.get("kind", "stone")) == "die"
		var stone: Dictionary = item.get("stone", {})
		var tone: Variant = DiceIcons.die_palette(item.get("die", {})).get("body", DeepUi.ACCENT) if die else DeepUi.color(DeepStone.color(stone))
		var title: String = DeepDice.describe(item.get("die", {})) if die else str(DeepStone.skill_of(stone).get("name", DeepStone.name(stone)))
		var card := DeepUi.headed_card(row, tone, "", title, _screen._press_pick.bind(id), DeepUi.pt(WARE_CARD))
		card.name = "Ware%d" % index
		card.set_meta("pick", id)
		card.kicker_label.visible = false
		## Its name at 16 points, stepped down to the floor before it is trimmed.
		card.name_most = 16
		card.name_least = 11
		DeepUi.set_text_size(card.name_label, 16)
		card.name_label.custom_minimum_size.y = 0.0
		var inside: Variant = card.get("_inside")
		if inside is MarginContainer:
			for side in ["margin_top", "margin_bottom"]:
				(inside as MarginContainer).add_theme_constant_override(side, int(DeepUi.pt(5)))
			for side in ["margin_left", "margin_right"]:
				(inside as MarginContainer).add_theme_constant_override(side, int(DeepUi.pt(8)))
		var show := DeepUi.hbox(card.body, int(DeepUi.pt(6)))
		show.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var picture: Control = Thumbs.DieThumb.new(item.get("die", {}), DeepUi.pt(30)) if die else Thumbs.GemThumb.new(stone, DeepUi.pt(30))
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		show.add_child(picture)
		var facts := DeepUi.vbox(show, 0)
		facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		facts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if die:
			DeepUi.label(facts, "Trade one", 11, DeepUi.MUTED)
		elif bool(stone.get("appraised", false)):
			var grade: Dictionary = DeepStone.grade(stone)
			DeepUi.label(facts, "%s · %d ct" % [str(grade.get("name", "")), int(stone.get("carat", 1))], 11, DeepUi.tier_color(str(grade.get("tier", ""))))
		else:
			DeepUi.label(facts, "Raw · %d ct" % int(stone.get("carat", 1)), 11, DeepUi.MUTED)
		var price := DeepUi.hbox(facts, int(DeepUi.pt(3)))
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var afford: bool = ore >= int(item.get("price", 0))
		DeepUi.icon(price, "ore", DeepUi.glyph_px(14), DeepUi.ORE if afford else Color(DeepUi.ORE, 0.55)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var figure := DeepUi.label(price, str(int(item.get("price", 0))), 16, DeepUi.GOLD_HI if afford else DeepUi.DANGER)
		figure.add_theme_font_override("font", DeepUi.display_font())
		if _screen._pinned == id:
			card.set_state("chosen")
		_screen._enter(card, 0.05 + 0.06 * index)
	_screen._stall_lit()

## The longest the goods wait on a Restock that never comes back (refused, or the line gone).
const RESTOCK_WAIT_MS: int = 30000
## How long new goods take to come up after their stock arrives (Stall.show_stock: 0.3 s, a
## step each, 0.45 s to rise).
const RESTOCK_RISE_MS: int = 1100

func _ask_restock() -> void:
	## A Restock asked: the goods shut at once, the ware put back, until the new ones are up.
	_screen._goods_shut_until = Time.get_ticks_msec() + RESTOCK_WAIT_MS
	_screen._restocks_seen = int(_screen.run.get("chamber", {}).get("restocks", {}).get(_screen.local_id, 0))
	_screen._pin("")
	DeepAudio.play("ui_confirm", {"volume": 0.6})
	_screen.command.emit({"kind": "restock"})

func _goods_after_restock() -> void:
	## Called as the stall is drawn: once the Restock asked for has come back, the new goods
	## open to presses when they have risen. A new stall starts counting afresh, open.
	var used: int = int(_screen.run.get("chamber", {}).get("restocks", {}).get(_screen.local_id, 0))
	var room: String = "%d|%d" % [int(_screen.run.get("depth", 0)), _screen.run.get("path", []).size()]
	if room != _screen._restock_room or _screen._restocks_seen < 0:
		_screen._restock_room = room
		_screen._restocks_seen = used
		_screen._goods_shut_until = 0
		return
	if used != _screen._restocks_seen:
		_screen._restocks_seen = used
		_screen._goods_shut_until = Time.get_ticks_msec() + RESTOCK_RISE_MS

static func _short_words(price: int, ore: int) -> String:
	## What a stall says to a purse that cannot meet its price.
	return "You need %d pyrite; you have %d." % [price, ore]

func _light_trade_ins(goods: Dictionary) -> void:
	## A die on the counter pointed at: the dice of yours it would be traded for light on the
	## dock, the rest step back (review card X16: the Gambler's d12 trades only for a d12).
	if _screen._run_dock == null or (_screen._ask != null and _screen._ask.is_open()):
		return
	if goods.is_empty():
		_screen._run_dock.unspotlight()
		_screen._light_dock_dice([])
		return
	var shape: String = str(goods.get("die", {}).get("shape", "D6"))
	var trade_ins: Array = _screen.me().get("dice", []).filter(func(d: Dictionary) -> bool: return str(d.get("shape", "")) == shape).map(func(d: Dictionary) -> String: return str(d.get("id", "")))
	_screen._run_dock.spotlight({"die": trade_ins})
	## And lit as the dice the trade would change, one of them (December 9, 2026).
	_screen._light_dock_dice(trade_ins)

# --- the altar ------------------------------------------------------------------------------------

func _altar_forget_missing() -> void:
	## A gem that left our hands since it was set down (a trade, a fall) leaves its socket too.
	for index in range(_screen._altar_slots.size()):
		var id: String = str(_screen._altar_slots[index])
		if not id.is_empty() and DeepAltar.refusal(DeepOddities.find_stone(_screen.me(), id), _screen.me()) != "":
			_screen._altar_slots[index] = ""

func _altar_takes(data: Dictionary) -> bool:
	if str(data.get("kind", "")) != "stone" or not _screen._altar_open():
		return false
	return DeepAltar.refusal(DeepOddities.find_stone(_screen.me(), str(data.get("stone_id", ""))), _screen.me()).is_empty()

func _altar_place(index: int, stone_id: String) -> void:
	if not _screen._altar_open() or index < 0 or index >= _screen._altar_slots.size():
		return
	var stone: Dictionary = DeepOddities.find_stone(_screen.me(), stone_id)
	if not DeepAltar.refusal(stone, _screen.me()).is_empty():
		return
	## One gem fills one socket: set down again, it moves.
	for other in range(_screen._altar_slots.size()):
		if str(_screen._altar_slots[other]) == stone_id:
			_screen._altar_slots[other] = ""
	_screen._altar_slots[index] = stone_id
	DeepAudio.play(str(DeepSoundBank.GEM_SOUNDS.get(DeepStone.color(stone), "gleam")), {"volume": 0.7})
	_show_altar()

func _altar_lent() -> bool:
	## Whether any of the five is a copy of a stone at home, which the vault then loses too.
	for id in _screen._altar_slots:
		var stone: Dictionary = DeepOddities.find_stone(_screen.me(), str(id))
		if not stone.is_empty() and DeepDescent.is_lent(_screen.run, stone):
			return true
	return false

func _show_altar() -> void:
	var unit: Dictionary = _screen.me()
	var done: String = str(unit.get("altar_done", ""))
	var tone: Color = DeepUi.CHAMBER_colorS.get("altar", DeepUi.ACCENT)
	if not _screen._altar_making:
		_altar_forget_missing()
	var state: String = _screen._altar_state()
	var altar: Node3D = _screen._stage.altar()
	if altar != null and not _screen._altar_making:
		for index in range(DeepAltar.SOCKETS):
			var id: String = "altar:%d" % index
			if not _screen._stage.has_pick(id):
				var at: int = index
				_screen._stage.add_pick(id, altar.sockets[at], Vector3(0.3, 0.3, 0.3), {
					"hover": func(on: bool) -> void:
						if is_instance_valid(altar):
							altar.set_hover(at, on),
					"accepts": func(data: Dictionary) -> bool: return _altar_takes(data),
					"drop": func(data: Dictionary) -> void: _altar_place(at, str(data.get("stone_id", "")))})
		if not _screen._stage.has_pick("altar:crystal"):
			_screen._stage.add_pick("altar:crystal", altar.crystal, Vector3(0.4, 0.55, 0.4), {
				"hover": func(on: bool) -> void:
					if is_instance_valid(altar):
						altar.set_hover(-1, on)})
		for index in range(DeepAltar.SOCKETS):
			var id: String = str(_screen._altar_slots[index])
			altar.set_gem(index, DeepOddities.find_stone(unit, id) if not id.is_empty() else {})
		## The crystal answers the moment the fifth gem goes in, and says it out loud.
		var was: String = altar.state()
		var showing: String = state if done.is_empty() else "dark"
		altar.set_state(showing, _screen._stage.fx)
		if was != showing:
			if showing == "lit":
				DeepAudio.play("altar_hum")
			elif showing == "cold":
				DeepAudio.play("altar_fizzle")
	## The bag opens as the party walks up: that is where the gems come from. (A stall's no
	## longer does: there it stood over the goods' price tags.)
	var room_key: String = str(_screen._stage.place.get("key", _screen.run.get("depth", "")))
	if _screen._stall_opened != room_key:
		_screen._stall_opened = room_key
		_screen._run_dock.set_drawer(true)
	_screen._crossroads.visible = true
	_screen._set_cross_mark("altar", tone)
	_screen._cross_title.text = "An altar"
	if bool(unit.get("downed", false)):
		_screen._cross_sub.text = "You are down, and the altar will not answer you until you are back on your feet at the next landing."
	elif done == "made":
		_screen._cross_sub.text = "The circle has given what it had."
	elif done == "left":
		_screen._cross_sub.text = "You walked on from the altar."
	else:
		match state:
			"lit": _screen._cross_sub.text = "The circle is lit. Click the crystal to give the five gems up."
			"cold": _screen._cross_sub.text = "The circle stays cold."
			## What the five are given up for, never which five (docs/ALTAR.md keeps the recipes
			## secret). How to give them is on each socket's own plate.
			_: _screen._cross_sub.text = "Give five gems to the circle and it may make one finer gem from them. Only some sets light it."
	DeepUi.clear(_screen._cross_hint)
	## Walk on is the altar's way out, in the room's corner (November 9, 2026): under the
	## name it stood over the circle's top socket.
	var walk_on: bool = false
	if done == "made" and not _screen._altar_making:
		walk_on = true
	elif done.is_empty() and not bool(unit.get("downed", false)):
		if _altar_lent():
			DeepUi.stat(_screen._cross_hint, "chest", "A gem your rail brought from home is on the altar: your Vault loses it too.", DeepUi.BAD, 13)
		if _screen._altar_slots.any(func(id: Variant) -> bool: return not str(id).is_empty()):
			var clear := DeepUi.icon_button(_screen._cross_hint, "reroll", "Clear the sockets", func() -> void:
				_screen._altar_slots = ["", "", "", "", ""]
				DeepAudio.play("ui_back", {"volume": 0.6})
				_show_altar(), 14, DeepUi.MUTED)
			clear.mouse_filter = Control.MOUSE_FILTER_STOP
		walk_on = true
	if walk_on:
		_screen._main(_screen._way_out("Walk on", func() -> void:
			_screen._pin("")
			_screen.command.emit({"kind": "altar_leave"})))
	else:
		_screen._unready_key("Back to the altar", "Not done after all: back to the altar while the party is still here.", "altar")
	_screen._fill_chip()

func _set_head_right() -> void:
	## The room's head to the top right on the desk, its line narrower (board landing.png).
	if DeepUi.phone or _screen._cross_sub == null:
		return
	_screen._head_right = true
	_screen._cross_sub.set_meta("most", HEAD_LINE_RIGHT)
	_screen._line_fitted = "\n"
	if _screen.is_inside_tree():
		_screen._fit_head.call_deferred()

# --- the landing ---------------------------------------------------------------------------------

func _show_landing() -> void:
	## A keystone a Rift boss gave up still waits on the party's word (K3): the hall asks first.
	if not DeepDescent.rift_key(_screen.run).is_empty() and not DeepDescent.rift_key(_screen.run).get("votes", {}).has(_screen.local_id):
		_screen._crossroads.visible = true
		_screen._cross_title.text = "A keystone in the hall"
		_screen._cross_sub.text = "The boss you felled was a mine's boss your run passed by. Its keystone cracked out of its hide."
		_screen._dec15().rift_key_card(_bottom_page())
		return
	var unit: Dictionary = _screen.me()
	var landing: Dictionary = _screen.run.get("landing", {})
	var taken: String = str(unit.get("respite", ""))
	var cleared: bool = bool(landing.get("cleared", false)) and int(landing.get("depth", -1)) == int(_screen.run.get("depth", 0))
	var boss_hall: bool = DeepDescent.in_boss_hall(_screen.run)
	if _screen._stage.business_key().begins_with("hoard|"):
		## Back to the landing's choices after the hoard: the pedestals are done with.
		_screen._stage.retire_business()
	var lift: Node3D = _screen._stage.hall()
	var can_rest: bool = lift != null and not cleared and lift.parts.has("rest")
	## The respite is still there to take: owed, or (on a No Bench day) on offer.
	var owed: bool = can_rest and taken.is_empty()
	var must_take_respite: bool = DeepDescent.needs_respite(_screen.run, unit)
	var crossroads: bool = DeepDescent.at_crossroads(_screen.run)
	var party: bool = _screen.run.get("players", []).size() > 1
	## The booth stands in a party's hall, put up the first time the party is seen here (the
	## stage builds the hall before it knows the party), and is offered while anyone across
	## the room can still trade with this player (`_landing_stations`).
	if party and lift != null and (not cleared or boss_hall) and DeepDescent.can_trade(_screen.run) and lift.has_method("add_trade"):
		lift.call("add_trade")
	var tradeable: Array = _screen._tradeable()
	var trading: bool = party and not tradeable.is_empty()
	## The trade page stays up for as long as the trade can still be made; a station's page only
	## while the respite is still to take.
	if _screen._landing_view == "trade":
		if not DeepDescent.can_trade_with(_screen.run, _screen.local_id, _screen._trade_with):
			_screen._landing_view = ""
			_screen._send_station("")
	elif lift == null or not lift.parts.has(_screen._landing_view) or not owed:
		_screen._landing_view = ""
	## The booth's question stands only while it still has an answer: the same teammates free,
	## no page up over the hall.
	if _screen._whom_plate != null and (not trading or not _screen._landing_view.is_empty() or str(_screen._whom_plate.get_meta("key", "")) != ",".join(tradeable)):
		_screen._close_whom()
	if _screen._landing_view.is_empty():
		## The page is down (the well answered, the trade was made): a twin plate it held back
		## comes up now rather than on the next state.
		_screen._sync_twin()
	## A page open over the hall says what its station is: the floating names step out meanwhile.
	if lift != null:
		lift.set("names_hushed", not _screen._landing_view.is_empty())
	var offered: Array = []
	## A camp station with nothing in it for this player stands dim, and a click on it says why
	## (the owner, November 17, 2026): a fire for someone whole, a bench with nothing raw to
	## read, a well with nothing to throw in.
	var shut: Array = []
	if lift != null and (not cleared or boss_hall):
		if not _screen._landing_view.is_empty():
			offered = [_screen._landing_view] if lift.parts.has(_screen._landing_view) else []
		else:
			offered = _landing_stations().filter(func(key: String) -> bool: return lift.parts.has(key))
			shut = offered.filter(func(key: String) -> bool: return not _screen._station_shut(key).is_empty())
			offered = offered.filter(func(key: String) -> bool: return not shut.has(key))
		lift.set_taken(taken)
		lift.set_offered(offered)
		if lift.has_method("set_shut"):
			lift.set_shut(shut)
		## The cage is named from arrival, greyed until the camp is done, and says when it opens
		## (review card N4, December 6, 2026: its tag came only after a station was used).
		if lift.has_method("set_waiting"):
			var waits: bool = lift.parts.has("up") and not crossroads and _screen._landing_view.is_empty()
			lift.set_waiting(["up"] if waits else [], _opens_when())
		_price_the_cage(lift)
		for key in ["rest", "appraise", "wish", "up", "trade"]:
			if not lift.parts.has(key):
				continue
			var id: String = "hall:" + key
			if not _screen._stage.has_pick(id):
				var part: Node3D = lift.parts[key]
				var which: String = key
				var options: Dictionary = {"hover": func(on: bool) -> void:
					if is_instance_valid(lift):
						lift.set_hover(which if on else "")}
				match key:
					"up":
						options.offset = Vector3(0, 1.5, 0)
						options.half = Vector3(1.3, 1.5, 1.3)
					"rest":
						options.offset = Vector3(0, 0.55, 0)
						options.half = Vector3(0.85, 0.65, 0.85)
					"appraise":
						options.offset = Vector3(0, 1.0, 0)
						options.half = Vector3(1.0, 1.0, 0.6)
						options.accepts = func(data: Dictionary) -> bool:
							return str(_screen.me().get("respite", "")).is_empty() and str(data.get("kind", "")) == "stone" and int(data.get("from_socket", -1)) < 0 and not bool(data.get("appraised", false))
						options.drop = func(data: Dictionary) -> void: _screen._respite("appraise", str(data.stone_id))
					"wish":
						options.offset = Vector3(0, 1.1, 0)
						options.half = Vector3(1.0, 1.2, 1.0)
						options.accepts = func(data: Dictionary) -> bool:
							return str(_screen.me().get("respite", "")).is_empty() and str(data.get("kind", "")) == "stone" and DeepDescent.can_wish(DeepOddities.find_stone(_screen.me(), str(data.get("stone_id", ""))), _screen.me())
						options.drop = func(data: Dictionary) -> void: _screen._respite("wish", str(data.stone_id))
					"trade":
						## The whole booth, awning and all, the way the cage is the whole cage. A stone
						## dropped on it, from the bag or straight off the rail, goes on the table as the
						## page opens.
						options.offset = Vector3(0, 1.5, 0)
						options.half = Vector3(1.2, 1.5, 0.9)
						options.accepts = func(data: Dictionary) -> bool:
							return str(data.get("kind", "")) == "stone" and not _screen._tradeable().is_empty() \
								and _offer_refusal(DeepOddities.find_stone(_screen.me(), str(data.get("stone_id", "")))).is_empty()
						options.drop = func(data: Dictionary) -> void: _screen._trade_station(str(data.get("stone_id", "")))
				_screen._stage.add_pick(id, part, options.get("half", Vector3.ONE), options)
			## The cage takes a click before it opens too, to say why it is shut (review card M2).
			_screen._stage.enable_pick(id, key in offered or key in shut or (key == "up" and (not cleared or boss_hall) and _screen._landing_view.is_empty()))
	var cage: bool = lift != null and lift.parts.has("up") and (not cleared or boss_hall)
	## The Rift's door (round 11, KD_A): pressed as the way into the Rift was, its tag up while the
	## hall is the player's to choose in, a click or a tap on it or its tag (the descent screen's
	## `_rift_door_pressed`).
	var door: Node3D = _screen._stage.rift_door()
	if door != null:
		if not _screen._stage.has_pick("door"):
			_screen._stage.add_pick("door", door, Vector3(3.6, 3.15, 0.9), {"offset": Vector3(0.0, 2.85, 0.3), "hover": func(on: bool) -> void:
				if is_instance_valid(door):
					door.set_hover(on)})
		var idle: bool = _screen._landing_view.is_empty() and not _screen._reading() and not _screen.rift_playing() and not _screen._stage.in_scene()
		_screen._stage.enable_pick("door", idle)
		door.show_tag(idle)
		## The hall's resting view comes up nearer the door (round 12, DOOR_HALL).
		if idle:
			_screen._stage.rest_by_door()
	if not crossroads and not _screen._reading() and _screen._landing_view.is_empty():
		## The camp: the ways on are shut until the whole party has taken its respite, but each is
		## named from arrival, greyed, saying when it opens, as the crossroads names its tunnels
		## (review card N4, December 6, 2026). A press on one says why (`_way_refused`).
		_screen._stage.shut_ways(_landing_ways(_opens_when()))
	elif not crossroads or _screen._reading() or not _screen._landing_view.is_empty():
		## Nothing moves while a sheet is up, either: walking the camera forward behind an
		## appraisal reads as the game having got on without the player.
		_screen._stage.close_ways()
	elif cage:
		## The crossroads, with a cage: the cage and the mouths are both chosen from where the
		## party stands, so both stay in view.
		_screen._stage.open_ways(_landing_ways(""))
	else:
		## A Warden's hall: no cage, nothing to stand beside. The party walks up to the mouths.
		_screen._stage.crossroads(_screen.crossroads_entries())
	_screen._crossroads.visible = true
	if not _screen._landing_view.is_empty():
		_landing_page(_screen._landing_view)
		_screen._fill_chip()
		return
	## Its depth stands on a strip at the end of the name's field (it was "The landing · depth 5").
	_screen._set_cross_mark("crown" if cleared else "lift", DeepUi.CHAMBER_colorS.get("warden" if cleared else "landing", DeepUi.GOOD), "Depth %d" % int(_screen.run.get("depth", 0)))
	## Poster (board landing.png): the head at the top right, the middle of the hall left to
	## the signposts over the cage, the fire, the bench, the well and the ways down. A boss's
	## hall at the bottom of a mine has no camp to keep clear of: its head stands in the middle
	## (the owner, round 12, DOOR_HALL: "off-centered").
	if not boss_hall:
		_set_head_right()
	_screen._stage.ways_may_drop = boss_hall
	var next_key: String = DeepDescent.next_mine(_screen.run)
	var fork: Array = DeepDescent.fork_offers(_screen.run)
	if boss_hall:
		_screen._cross_title.text = "The bottom of %s" % DeepContent.mine_name(str(_screen.run.get("mine", "")))
	else:
		_screen._cross_title.text = "The Warden's hall" if cleared else "The landing"
	if boss_hall and fork.size() > 1:
		## The run's fork (docs/RUN_SHAPE.md): a mouth into each mine on offer.
		_screen._cross_sub.text = "The mine is beaten. Ride the lift home with it all, or choose the next mine: %s. You carry everything, and nothing is banked until you ride up." % " or ".join(fork.map(func(k: Variant) -> String: return DeepContent.mine_name(str(k))))
	elif boss_hall and DeepDescent.run_won(_screen.run) and not next_key.is_empty() and door != null:
		_screen._cross_sub.text = "The run is won. Ride the lift home free, or open the Rift's door and go on carrying everything."
	elif boss_hall and DeepDescent.run_won(_screen.run) and not next_key.is_empty():
		_screen._cross_sub.text = "The run is won. Ride the lift home free, or go on into %s carrying everything." % DeepContent.mine_name(next_key)
	elif boss_hall and DeepDescent.run_won(_screen.run) and DeepDescent.keystones_on(_screen.run) and not DeepDescent.rift_open(_screen.run):
		## The Rift's door stands sealed in the far wall (round 11): said so, rather than that there
		## is nowhere further down.
		_screen._cross_sub.text = sealed_line(_screen.run)
	elif boss_hall and not next_key.is_empty():
		_screen._cross_sub.text = "The mine is beaten. Ride the lift home with it all, or push on into %s carrying everything: nothing is banked until you ride up." % DeepContent.mine_name(next_key)
	elif boss_hall:
		_screen._cross_sub.text = "The mine is beaten, and there is nowhere further down. Ride the lift home."
	elif cleared:
		_screen._cross_sub.text = "There's no lift out from this deep. Take a tunnel down and carry your haul to the next one."
	elif not crossroads and must_take_respite:
		_screen._cross_sub.text = ("First, the camp. Each of you takes one action: rest, appraise a stone, or use the well. Then the party chooses together: the lift up, or a way down." + (" A trade at the booth is free." if trading else "") if party
			else "First, one action: rest, appraise a stone, or use the well. Then ride the lift up, or choose a way down.")
		if DeepUi.phone:
			## The phone's one line (the phone pass, W1); the lift's price is on the cage's tag.
			_screen._cross_sub.text = "Each of you: rest, appraise, or use the well. Then go up or down together." if party else "Rest, appraise, or use the well. Then go up or down."
	elif not crossroads and taken.is_empty() and DeepDescent.respite_waived(_screen.run, unit):
		## Nothing a respite could do (review card M2): whole, with nothing to read. The well no
		## longer holds the cage shut for someone whole with nothing to read (the owner approved it,
		## November 21, 2026, P2): it stays theirs to use if they like.
		_screen._cross_sub.text = "You're at full health with nothing to appraise. The lift and the ways down open once everyone has taken their action." + _well_still_open()
	elif not crossroads:
		_screen._cross_sub.text = "You've taken your action. The lift and the ways down open once everyone has taken theirs." + (" Meanwhile, trade a stone at the booth, or click someone's tab." if trading else "")
	elif owed and DeepDescent.respite_waived(_screen.run, unit) and not DeepDescent.has_mod(_screen.run, "NO_BENCH"):
		_screen._cross_sub.text = ("You're at full health with nothing to appraise, so the lift is open. Ride it up, or choose a way down." if not party
			else "You're at full health with nothing to appraise. Ride the lift up together, or choose a way down: the party goes where most of it points.") + _well_still_open()
		if DeepUi.phone and not party:
			## The phone's one line (W1), as the camp's own.
			_screen._cross_sub.text = "Nothing here needs you. Go up or down" + (", or use the well." if not _well_still_open().is_empty() else ".")
	elif owed:
		_screen._cross_sub.text = "You cannot rest today. Appraise a stone or use the well if you like, then ride the lift up or choose a way down."
	elif party:
		_screen._cross_sub.text = "Everyone is ready. Ride the lift up together, or choose a way down: the party goes where most of it points." + (" The booth stays open until you leave." if trading else "")
	else:
		_screen._cross_sub.text = "Ride the lift up with what you're carrying, or choose a way down."
	DeepUi.clear(_screen._cross_hint)
	## The landing's pills stand one under another rather than run into each other (review card
	## X7: "its hall has no lift" ran into "You appraise the stone under the lift's lamp." on a
	## 1440 window, where a long pill's words draw a little wider than they measure).
	var pills := VBoxContainer.new()
	pills.name = "LandingPills"
	pills.alignment = BoxContainer.ALIGNMENT_CENTER
	pills.add_theme_constant_override("separation", int(DeepUi.pt(3)) if DeepUi.phone else 5)
	pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen._cross_hint.add_child(pills)
	if bool(landing.get("warden_next", false)) and not cleared:
		## At the bottom of a mine it is not a Warden but the mine's own final boss.
		var boss_below: bool = DeepDescent.run_is_boss(_screen.run, int(_screen.run.get("depth", 0)))
		## Named (review card W2): the Warden the mouth's plate shows, face and moves.
		var guard: String = str(DeepContent.creature(DeepDescent.warden_key(_screen.run, int(_screen.run.get("depth", 0)))).get("name", ""))
		if boss_below:
			DeepUi.pill(pills, "crown", ("%s, the final boss, guards the way down" % guard) if not guard.is_empty() else "The final boss guards the way down", DeepUi.BAD, 13)
		else:
			## The hall past a Warden has no cage: said here, where the lift still stands, so the
			## lift is not taken away after the fight without a word.
			DeepUi.pill(pills, "crown", ("%s guards the way down · its hall has no lift" % guard) if not guard.is_empty() else "A Warden guards the way down · its hall has no lift", DeepUi.BAD, 13, _screen.LAST_LIFT)
	if boss_hall:
		DeepUi.pill(pills, "crown", "%s is dead" % str(DeepContent.creature(DeepDescent.warden_key(_screen.run, int(_screen.run.get("depth", 0)))).get("name", "The boss")), DeepUi.ACCENT, 13)
	elif cleared:
		DeepUi.pill(pills, "check", "The Warden is dead", DeepUi.GOOD, 13)
	## A Warden's hall is the landing above it with the Warden dead: what was rested at up
	## there is not said again down here, where nothing can be rested at.
	var rested: Dictionary = landing.get("respites", {}).get(_screen.local_id, {})
	if not rested.is_empty() and not cleared:
		DeepUi.pill(pills, {"rest": "heart", "appraise": "loupe", "wish": "drop"}.get(str(rested.get("choice", "")), "check"), str(rested.get("message", "")), DeepUi.GOOD, 12)
	var traded: Array = landing.get("trades", {}).get(_screen.local_id, [])
	if not traded.is_empty():
		DeepUi.pill(pills, "scales", str(traded.back()), DeepUi.ORE, 12)
	for pill in pills.get_children():
		(pill as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	## Where everyone else is with their respite and the way on is on their tab.
	_screen._fill_chip()

static func sealed_line(run: Dictionary) -> String:
	## The hall's line at the bottom of a run won with the Rift's door sealed.
	var short: int = DeepDescent.keystones_missing(run).size()
	var count: String = Keystones.count_words(short)
	return "The run is won. The Rift's door is sealed, %s %s short: ride the lift home." % [count, "keystone" if short == 1 else "keystones"]

func _landing_stations() -> Array:
	## What the landing offers this player now, by station, read off the run alone: the camp's
	## three while the respite is still to take (no fire on a No Bench day), the cage once the
	## party stands at the crossroads, and the booth, through both beats, while anyone across
	## the room can still trade with this player. The hall shows the ones it has.
	var unit: Dictionary = _screen.me()
	var landing: Dictionary = _screen.run.get("landing", {})
	var cleared: bool = bool(landing.get("cleared", false)) and int(landing.get("depth", -1)) == int(_screen.run.get("depth", 0))
	if cleared and not DeepDescent.in_boss_hall(_screen.run):
		return []
	var out: Array = []
	if not cleared and str(unit.get("respite", "")).is_empty():
		out = ["rest", "appraise", "wish"]
		if DeepDescent.has_mod(_screen.run, "NO_BENCH"):
			out.erase("rest")
	if DeepDescent.at_crossroads(_screen.run):
		out.append("up")
	if _screen.run.get("players", []).size() > 1 and not _screen._tradeable().is_empty():
		out.append("trade")
	return out

func _trade_page() -> void:
	## A trade with one of the party up close: your stone on one side, theirs on the other, and
	## between them the scales and the one word that matters. Below, your loose stones, one
	## click to offer any of them instead. An offer stands when this page is put away: the
	## other player answers it in their own time.
	var unit: Dictionary = _screen.me()
	var tone: Color = DeepUi.ORE
	var table: Dictionary = DeepDescent.trade_table(_screen.run)
	var accepted: Array = table.get("accepted", [])
	var partner_id: String = _screen._trade_with
	var partner: Dictionary = DeepDescent.player(_screen.run, partner_id)
	var who: String = str(partner.get("name", "them"))
	var mine_offer: Dictionary = DeepDescent.trade_offer_of(_screen.run, _screen.local_id)
	var their_offer: Dictionary = DeepDescent.trade_offer_of(_screen.run, partner_id)
	var to_them: bool = str(mine_offer.get("to", "")) == partner_id
	var to_me: bool = str(their_offer.get("to", "")) == _screen.local_id
	var paired: bool = DeepDescent.trade_partner(_screen.run, _screen.local_id) == partner_id
	_screen._set_cross_mark("scales", tone)
	_screen._cross_title.text = "Trading with %s" % who
	_screen._cross_sub.text = "One stone each. When you have both accepted, they swap. One trade each per landing, and it does not use your action here."
	DeepUi.clear(_screen._cross_hint)
	var content := _bottom_page()
	var row := DeepUi.hbox(content, 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_screen._enter(_screen._way_out("Back", func() -> void: _screen._open_landing(""), true, "Back to the landing"))
	var mine_stone: Dictionary = DeepOddities.find_stone(unit, str(mine_offer.get("stone", ""))) if to_them else {}
	var their_stone: Dictionary = DeepOddities.find_stone(partner, str(their_offer.get("stone", ""))) if to_me else {}
	_screen._trade_slots = {}
	var elsewhere: String = str(mine_offer.get("to", "")) if not to_them else ""
	_screen._trade_slots["mine"] = _trade_slot(row, "Your stone", mine_stone, paired and accepted.has(_screen.local_id), tone,
		("Offering one here takes back your stone for %s." % str(DeepDescent.player(_screen.run, elsewhere).get("name", "them"))) if not elsewhere.is_empty() else DeepUi.touch_words("Drag a stone here, from your bag or your rail, or pick one below."))
	## A stone dropped on your side of the table goes on it, from the bag or straight off the
	## rail, with no "Offer a stone" first (November 16, 2026).
	(_screen._trade_slots.mine as Control).set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool:
			return data is Dictionary and str(data.get("kind", "")) == "stone" and _offer_refusal(DeepOddities.find_stone(_screen.me(), str(data.get("stone_id", "")))).is_empty(),
		func(_at: Vector2, data: Variant) -> void:
			DeepAudio.play("ui_confirm", {"volume": 0.7})
			_screen.command.emit({"kind": "trade_offer", "stone_id": str(data.get("stone_id", "")), "to": partner_id}))
	var middle_plate := PanelContainer.new()
	middle_plate.add_theme_stylebox_override("panel", _screen._pan(tone, 12.0, 0.05))
	row.add_child(middle_plate)
	var middle := DeepUi.vbox(middle_plate, 8)
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.custom_minimum_size.x = 190
	var scales := DeepUi.icon(middle, "scales", 40, tone)
	scales.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var face := Roster.Portrait.new(str(partner.get("character", "")), Vector2(28, 28), false, false, false, DeepStone.birthstone_for(partner))
	face.ring = _screen._seat_color(partner_id)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	middle.add_child(face)
	if paired and accepted.has(_screen.local_id):
		DeepUi.stat(middle, "check", "You have accepted", DeepUi.GOOD, 13).alignment = BoxContainer.ALIGNMENT_CENTER
		DeepUi.label(middle, "Waiting for %s." % who, 12, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var accept := DeepUi.primary(middle, "check", "Accept the trade", func() -> void:
			DeepAudio.play("ui_confirm", {"volume": 0.8})
			_screen.command.emit({"kind": "trade_accept"}), 16)
		accept.disabled = not paired
		accept.tooltip_text = "Swap your stone for theirs once they accept too." if paired else "You each need a stone on offer to the other first."
		## The line's room is kept before they accept, unseen: it arriving moved Accept up 22 px
		## under a click on its way (November 20, 2026).
		var theirs_said := DeepUi.label(middle, "%s has accepted." % who, 12, DeepUi.GOOD, HORIZONTAL_ALIGNMENT_CENTER)
		theirs_said.modulate.a = 1.0 if paired and accepted.has(partner_id) else 0.0
	if to_them:
		DeepUi.quiet_button(middle, "prev", "Take my stone back", func() -> void: _screen.command.emit({"kind": "trade_withdraw"}))
	## What they have put up, or why there is nothing: still choosing, or trading with someone else.
	var their_words: String = "%s has not offered you a stone yet." % who
	var their_to: String = str(their_offer.get("to", ""))
	if not their_to.is_empty() and their_to != _screen.local_id:
		their_words = "%s is trading with %s." % [who, str(DeepDescent.player(_screen.run, their_to).get("name", "someone"))]
	elif to_them:
		their_words = "Your stone is offered. %s answers with one of theirs." % who
	_screen._trade_slots["theirs"] = _trade_slot(row, "%s's stone" % who, their_stone, paired and accepted.has(partner_id), tone, their_words)
	if _screen._trade_pulse and not _screen._headless:
		## What they just put down swells as it lands.
		DeepUi.pulse(_screen._trade_slots.theirs, 1.15, 0.3)
	_screen._trade_pulse = false
	## The bag and the rail: any loose stone found down here can be offered, and any gem set
	## on the rail or riding it (it comes off the rail as it is offered), chosen on the ask with
	## the things that would do lit on the dock, or dragged onto the table. A copy of a vault
	## stone stays out of it: it goes home with nobody. So does a sealed Geode, which nobody can
	## trade until the workshop has cracked it, and a Knot set in a socket, which never leaves it.
	var candidates: Array = _offerable_stones(unit)
	var refusals: Dictionary = {}
	for candidate in candidates:
		var why: String = _offer_refusal(candidate)
		if not why.is_empty():
			refusals[str(candidate.id)] = why
	var bag_line := DeepUi.hbox(content, 8)
	bag_line.alignment = BoxContainer.ALIGNMENT_CENTER
	if candidates.size() == refusals.size():
		DeepUi.stat(bag_line, "cross_out", "You have no stone found down here to trade.", DeepUi.DIM, 13)
		return
	var offered: String = str(mine_offer.get("stone", "")) if to_them else ""
	var choose := DeepUi.quiet_button(bag_line, "gem", "Offer a different stone" if to_them else "Offer %s a stone" % who, func() -> void:
		_screen._ask.open({"key": "trade", "title": "Your stone for %s" % who, "text": "One stone each. When you have both accepted, they swap. A gem set on your rail comes off it.", "glyph": "scales", "tone": tone,
			"confirm": "Offer it", "slots": [{"key": "stone_id", "kind": "stone", "label": "Which stone?", "items": candidates, "refusals": refusals, "pick": offered}]})
		_screen._light_ask())
	_screen._enter(choose, 0.1)

func _offerable_stones(unit: Dictionary) -> Array:
	## Every stone of this player's that the table could be asked for: the loose stones in the
	## bag and the gems set on the rail or riding it (one comes off the rail as it is offered).
	## A sealed Geode is not among them; the ones that cannot go are told apart by
	## `_offer_refusal`, so the ask can list them dimmed with the reason.
	var out: Array = []
	for stone in unit.get("haul", []) + DeepStone.rail_stones(unit):
		if stone is Dictionary and not DeepStone.is_geode(stone):
			out.append(stone)
	return out

func _offer_refusal(stone: Dictionary) -> String:
	## Why this stone cannot go on the table, or "" (the rules of `DeepDescent._trade_offer`):
	## a copy of a vault stone goes home with neither of them, a Knot never leaves its socket.
	if stone.is_empty() or DeepStone.is_geode(stone):
		return "nothing to offer"
	if bool(_screen.run.get("marks_lent", false)) and DeepDescent.is_lent(_screen.run, stone):
		return "A copy of a stone in your vault: only stones found down here change hands."
	if DeepStone.knot_held(_screen.me(), stone):
		return "A Knot cannot leave its socket."
	return ""

func _trade_slot(parent: Node, heading: String, stone: Dictionary, agreed: bool, tone: Color, empty_words: String) -> Control:
	## One side of the table: the stone put down, its name, and whether its owner has accepted.
	## Returns the card itself (a drop lands anywhere on it).
	## A slate panel under a bar of the booth's color (the line's, while nothing is on it).
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _screen._pan(tone if not stone.is_empty() else DeepUi.LINE_HI, 14.0, 0.05))
	parent.add_child(panel)
	panel.custom_minimum_size = Vector2(220, 0)
	var card := DeepUi.vbox(panel, 6)
	DeepUi.facet_strip(card, heading, 12, DeepUi.PAPER).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var frame := DeepUi.center(card)
	frame.custom_minimum_size = Vector2(96, 96)
	if stone.is_empty():
		DeepUi.icon(frame, "question", 34, DeepUi.DIM)
		DeepUi.wrap(card, empty_words, 12, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER, 200)
		return panel
	StoneCard.marked_picture(frame, stone, 90)
	## A raw stone is named by its size and colour, as the bag names it.
	var named := DeepUi.fit_label(card, DeepUi.skill_name(stone) if bool(stone.get("appraised", false)) else DeepStone.raw_name(stone), 13, DeepUi.PAPER, 200)
	named.tooltip_text = DeepUi.stone_name(stone)
	named.mouse_filter = Control.MOUSE_FILTER_PASS
	if agreed:
		DeepUi.stat(card, "check", "Accepted", DeepUi.GOOD, 12).alignment = BoxContainer.ALIGNMENT_CENTER
	else:
		DeepUi.label(card, "Deciding", 12, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	return panel

func _landing_page(view: String) -> void:
	## The well or the bench up close, along the bottom of the hall. The well is the same card
	## the shaft's well rooms show; the bench lays your raw stones out to be read, one click
	## each. The way back is an arrow at the left end of the row, so another of the landing's
	## things can still be chosen instead.
	if view == "trade":
		_trade_page()
		return
	var unit: Dictionary = _screen.me()
	var tone: Color = DeepUi.INFO
	var appraise: bool = view == "appraise"
	var well: Dictionary = DeepContent.oddity(DeepDescent.room_card("well"))
	_screen._set_cross_mark("loupe" if appraise else "drop", tone)
	## Named as the room names it: the word floating over the bench is "Appraise" too.
	_screen._cross_title.text = "Appraise" if appraise else str(well.get("name", "The wishing well"))
	_screen._cross_sub.text = "Appraise one raw stone under the lamp, free. This is your action at the landing." if appraise else \
		str(well.get("text", "")) + " This is your action at the landing."
	DeepUi.clear(_screen._cross_hint)
	var content := _bottom_page()
	var back := func() -> void: _screen._open_landing("")
	if not appraise:
		## The second step of the well card: what goes down it, chosen in its own socket.
		for choice in well.get("choices", []):
			if str(choice.id) == _screen._oddity_step:
				_page_oddity_work(content, choice, unit, tone, "WISHING_WELL", func(payload: Dictionary) -> void:
					if payload.has("ore"):
						_screen._respite_ore(int(payload.ore))
					else:
						_screen._respite("wish", str(payload.get("stone_id", ""))))
				return
	var row := DeepUi.hbox(content, 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_screen._enter(_screen._way_out("Back", back, true, "Back to the landing"))
	var index: int = 0
	if appraise:
		var raw: Array = _screen._loose(unit).filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)))
		if raw.is_empty():
			var none := PanelContainer.new()
			none.add_theme_stylebox_override("panel", _screen._pan(tone, 18.0, 0.1))
			row.add_child(none)
			DeepUi.stat(none, "cross_out", "You have no raw stone to appraise.", DeepUi.MUTED, 15)
		## A heavy haul is turned like a book, a few stones at a time.
		for stone in _screen._paged(content, "landing_bench", raw, 4):
			var card: PanelContainer = StoneCard.build(row, stone, {"size": 96, "vertical": true, "text_width": 200, "lamp": true})
			var stone_id: String = str(stone.id)
			DeepUi.make_choice(card, tone, func() -> void: _screen._respite("appraise", stone_id))
			card.tooltip_text = "Appraise this one"
			_screen._enter(card, 0.08 + 0.06 * index)
			index += 1
	else:
		for choice in well.get("choices", []):
			if str(choice.get("action", {}).get("kind", "none")) == "none":
				continue
			var needs: String = str(choice.get("needs", ""))
			var id: String = str(choice.id)
			## A Facet card: its name on a head of the well's color, what it does under it.
			var card: PanelContainer = _screen._offer_card(row, tone, func() -> void:
				_screen._oddity_step = id
				_screen.show_state(_screen.run))
			card.custom_minimum_size = Vector2(300, 0)
			var box := DeepUi.vbox(card, 8)
			_screen._card_head(card, box, choice_glyph(choice, "WISHING_WELL"), str(choice.get("label", choice.id)), 14 if DeepUi.phone else 20, 260.0)
			if choice.has("text"):
				DeepUi.wrap(box, DeepOddities.choice_text(choice, int(_screen.run.get("depth", 0))), 13, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 260)
			DeepUi.spacer(box, false)
			if needs != "" and _picker_empty(needs, unit, choice.get("action", {})):
				DeepUi.disable_choice(card)
				## Pyrite under the well's least is not "nothing" (2 pyrite read "You have nothing to
				## throw in", November 20, 2026): it says what the well takes.
				var short: String = "You have nothing to throw in."
				if needs == "ore" and int(unit.get("ore", 0)) > 0:
					short = "You carry %d pyrite: the well wants %d at least." % [int(unit.get("ore", 0)), DeepDescent.WISH_LEAST]
				DeepUi.stat(box, "cross_out", short, DeepUi.DIM, 12)
			_screen._enter(card, 0.08 + 0.06 * index)
			index += 1

func _well_still_open() -> String:
	## Whole with nothing to read, the respite counts as taken, but the well is still there for
	## whoever has something to throw in (November 21, 2026, P2): said after the hall's line.
	return " The well is yours to use if you like." if _landing_stations().has("wish") and _screen._station_shut("wish").is_empty() else ""

func _well_preview(ore: int) -> String:
	## What throwing this much pyrite down the well most likely brings back up, from the well's
	## own odds (DeepOddities.well_likely, the weights `well_rung` draws from), reckoned as the
	## rules reckon it (a Bright Well day's half again; no heal for someone whole).
	var unit: Dictionary = _screen.me()
	var worth: float = float(ore) * (1.5 if DeepDescent.has_mod(_screen.run, "BRIGHT_WELL") else 1.0)
	var likely: Array = DeepOddities.well_likely(worth, int(unit.get("hp", 0)) < int(unit.get("max_hp", 0)), 3)
	var said: Array = likely.map(func(entry: Dictionary) -> String:
		var named: String = str(entry.name)
		return "%s (%d%%)" % [named.left(1).to_lower() + named.substr(1), int(round(float(entry.share) * 100.0))])
	if said.is_empty():
		return ""
	var last: String = str(said.pop_back())
	return "Most likely: %s." % DeepUi.series(said + [last], "or")

func _landing_ways(sub: String) -> Array:
	## The ways down named from beside a landing's cage, `sub` under each name while they wait on
	## the respite. The phone's hall is crowded with the camp's and the cage's tags: there its ways
	## stand smaller, by name alone, in a row over their mouths (the cage's tag beside them says
	## when they open, a tap on one says why, a hold reads where it leads; review card N4).
	var out: Array = _screen.crossroads_entries()
	for entry in out:
		entry.sub = "" if DeepUi.phone else sub
		if DeepUi.phone:
			entry.font = 15
	return out

func _opens_when() -> String:
	## The line under a landing's shut cage and ways down, saying when they open (review card N4).
	return "After your respite" if DeepDescent.needs_respite(_screen.run, _screen.me()) else "When the party is done"

# --- the hoard -----------------------------------------------------------------------------------

func _show_hoard() -> void:
	## The pedestals stand in the room; what is on each is a card along the bottom (review card
	## R2, November 2026), read, and one click takes it. The opal's card stays a mystery: it is
	## still in its rock. Pointing at a card lights its pedestal.
	var mine_hoard: Dictionary = _screen.run.get("hoard", {}).get(_screen.local_id, {})
	var offers: Array = mine_hoard.get("offers", [])
	var chosen: String = str(mine_hoard.get("chosen", ""))
	var pile: Node3D = _screen._stage.hoard(offers, chosen)
	_screen._crossroads.visible = true
	_screen._set_cross_mark("crown", DeepUi.CHAMBER_colorS.get("warden", DeepUi.BAD))
	_screen._cross_title.text = "The final boss's hoard" if DeepDescent.run_is_boss(_screen.run, int(_screen.run.get("depth", 0))) else "The Warden's hoard"
	if not _screen.run.get("hoard", {}).has(_screen.local_id):
		## Down when it opened: the pedestals are for those still standing.
		_screen._cross_sub.text = "You went down in the fight, so the hoard is for the others. You get back on your feet at the next landing."
	else:
		var has_opal: bool = offers.any(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)) and not DeepStone.is_geode(s))
		_screen._cross_sub.text = ("Take one. Each stone is appraised" +(", but the opal is still in its rock: a gamble." if has_opal else ".")) if chosen.is_empty() else "Yours is picked."
	DeepUi.clear(_screen._cross_hint)
	## Who has picked and who is still choosing is on their tabs.
	_screen._fill_chip()
	## A keystone a Rift boss gave up waits in the hall on the party's word (K3).
	var keyed: bool = not DeepDescent.rift_key(_screen.run).is_empty()
	if (offers.is_empty() or not chosen.is_empty()) and not keyed:
		return
	var content: VBoxContainer = _bottom_page()
	if keyed:
		_screen._dec15().rift_key_card(content)
	if offers.is_empty() or not chosen.is_empty():
		return
	var row := DeepUi.hbox(content, int(DeepUi.pt(8)) if DeepUi.phone else 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.name = "HoardRow"
	for index in range(offers.size()):
		var card: PanelContainer = _hoard_card(row, offers[index], pile)
		_screen._enter(card, 0.1 + 0.08 * index)

func _hoard_card(row: HBoxContainer, stone: Dictionary, pile: Node3D) -> PanelContainer:
	## One pedestal's stone as a card: read, the opal in its rock, or a sealed Geode.
	var phone: bool = DeepUi.phone
	var key: String = str(stone.get("id", ""))
	var read: bool = bool(stone.get("appraised", false))
	var geode: bool = DeepStone.is_geode(stone)
	var tone: Color = DeepUi.color(DeepStone.color(stone))
	if geode:
		tone = load("res://view/gems/geode.gd").theme_tone(stone.geode)
	var take := func() -> void:
		DeepAudio.play("ui_confirm", {"volume": 0.7})
		_screen.command.emit({"kind": "pick_hoard", "stone_id": key})
	var box: PanelContainer = _screen._offer_card(row, tone, take, int(DeepUi.pt(7)) if phone else 14)
	box.name = "Hoard_%s" % key
	box.custom_minimum_size.x = DeepUi.pt(184) if phone else 300.0
	_screen._numbered_card(box, take)
	if pile != null:
		box.mouse_entered.connect(func() -> void:
			if is_instance_valid(pile):
				pile.set_hover(key, true))
		box.mouse_exited.connect(func() -> void:
			if is_instance_valid(pile):
				pile.set_hover(key, false))
	var words_width: float = DeepUi.pt(166) if phone else 268.0
	var inner := DeepUi.vbox(box, int(DeepUi.pt(4)) if phone else 8)
	if read and not geode:
		_read_stone_body(box, inner, stone, DeepUi.tier_color(str(DeepStone.grade(stone).tier)), words_width)
	else:
		## Its name on the card's head field; the rock beside what is known of it under that.
		_screen._card_head(box, inner, "", DeepStone.raw_name(stone), 14 if phone else 22, words_width)
		var head := DeepUi.hbox(inner, int(DeepUi.pt(5)) if phone else 10)
		var picture: Control = StoneCard.mini(head, stone, DeepUi.pt(30) if phone else 52.0)
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var named := DeepUi.vbox(head, 2)
		named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if geode:
			var Geode: Script = load("res://view/gems/geode.gd")
			DeepUi.label(named, str(Geode.geode_line(stone.geode)), 11 if phone else 12, DeepUi.MUTED)
			var carats: Array = DeepEconomy.geode_odds(stone.geode).get("carat", [1, 1])
			DeepUi.stat(inner, "carat", "%d to %d ct inside" % [int(carats[0]), int(carats[1])], DeepUi.ACCENT, 11 if phone else 12)
			DeepUi.wrap(inner, "Sealed. A better stone than the rock gives, but only the workshop can crack it: it cannot be appraised or set down here.", 11 if phone else 13, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, words_width)
		else:
			StoneCard.size_stat(named, stone, 11 if phone else 12)
			DeepUi.wrap(inner, "An opal, still in its rock. Which one it is, and how good, shows only when it is appraised.", 11 if phone else 13, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, words_width)
			DeepUi.label(inner, "Opals fire off the gems around them", 11, DeepUi.DIM)
	## No "Click to take it" at its foot (review card R2, round 3): the cards stand lower and
	## leave the pedestals clear; the card is a button, and the 1-3 keys take it too.
	return box

# --- an oddity -----------------------------------------------------------------------------------

func _oddity_tone(kind: String) -> Color:
	## An oddity's violet, or the color of the room whose card it is.
	return DeepUi.CHAMBER_colorS.get(kind, DeepUi.CHAMBER_colorS.oddity)

func _show_oddity() -> void:
	## The room's mark, its name and what it is stand together at the top of the screen; the
	## choices sit along the bottom over the dock, and the room itself is left clear between
	## them so the thing the party has walked up to can be seen.
	var key: String = str(_screen.run.chamber.get("oddity", ""))
	var oddity: Dictionary = DeepContent.oddity(key)
	var tone: Color = _oddity_tone(str(_screen.run.chamber.get("kind", "oddity")))
	## Most cards stand on a plinth with their mark burning over it. The well is a well, and
	## the Smithy, the Carver, the Rest Stop and a few more have their own furniture (CardProps).
	if key == "WISHING_WELL":
		_screen._stage.well()
	else:
		var set: Node3D = _screen._stage.shrine(str(_screen.ODDITY_GLYPHS.get(key, "question")), tone, key)
		_screen._stage.hush_shrine((_screen._ask != null and _screen._ask.is_open()) or _screen._shrine_covered)
		_stations(set, key)
	_screen._crossroads.visible = true
	_screen._set_cross_mark(str(_screen.ODDITY_GLYPHS.get(key, "question")), tone)
	_screen._cross_title.text = str(oddity.get("name", "Something odd"))
	_screen._cross_sub.text = DeepOddities.live_text(key, _screen.run.get("chamber", {}))
	if key == "COLLECTOR":
		## Her two cards are one choice: sold a stone, her case is shut (December 5, 2026).
		_screen._cross_sub.text += " Take one: sell her a stone, or buy hers."
	if DeepUi.phone:
		## The phone (docs/ODDITIES_DEC14.md N1): the line is cut to its first sentence, so the
		## room's piece stands clear between it and the cards; a hold on it says the whole of it.
		## The hold goes with the line: once another room writes its own, it frees itself.
		var whole: String = _screen._cross_sub.text
		var stop: int = -1
		for mark in [". ", "! ", "? "]:
			var found: int = whole.find(mark)
			if found >= 0 and (stop < 0 or found < stop):
				stop = found
		var plate: Control = _screen._cross_sub_plate
		var hold: Control = plate.get_node_or_null("LineHold") if plate != null else null
		if stop >= 0 and plate != null:
			var cut: String = whole.substr(0, stop + 1)
			_screen._cross_sub.text = cut
			if hold == null:
				hold = Control.new()
				hold.name = "LineHold"
				hold.mouse_filter = Control.MOUSE_FILTER_STOP
				plate.add_child(hold)
				var watch := Timer.new()
				watch.wait_time = 0.25
				watch.autostart = true
				hold.add_child(watch)
				var said: Label = _screen._cross_sub
				watch.timeout.connect(func() -> void:
					var kept: String = str(hold.get_meta("cut", ""))
					if said.text != kept and said.text != DeepUi.phone_words(kept):
						hold.queue_free())
			hold.set_meta("cut", cut)
			hold.tooltip_text = DeepUi.phone_words(whole)
			Tips.hold(hold, Callable())
		elif hold != null:
			hold.queue_free()
	DeepUi.clear(_screen._cross_hint)
	## A Smith's Voucher spent on walking in (docs/DEEP_START.md §4): said under the room's
	## name, with how many are left for the rooms after this one.
	## A lucky room (one in twenty) is upgraded for the whole party, free.
	match bench_upgrade():
		"voucher":
			var left: int = int(_screen.me().get("vouchers", 0))
			var said: String = "Smith's Voucher: better work here · %s" % ("%d more after this" % left if left > 0 else "your last one")
			DeepUi.pill(_screen._cross_hint, "spark", said, _screen.DEEP_TONE, 13, "One is spent on every smithy, carver, or gemcutter you walk into, whether or not you take the work.").name = "BenchHint"
		"luck":
			DeepUi.pill(_screen._cross_hint, "spark", "A good day at the bench: better work here, free", _screen.DEEP_TONE, 13, "Now and then a bench is in fine form: everyone gets the better work, no voucher spent.").name = "BenchHint"
	_page_oddity(_bottom_page(), false)

func _stations(set: Node3D, key: String) -> void:
	## A room of stations (the Gemcutter's wheel, oven and loupe bench; owner, December 7,
	## 2026): each piece of work's place in the room is pointed at and clicked the way a
	## landing's fire and bench are, and does what a press on its card under the room does.
	## One with nothing for this player is grey, and says why when it is clicked. The phone
	## hangs no signposts (its cards are its keys), but a tap on the thing itself still counts.
	if set == null or not is_instance_valid(set) or not set.has_method("has_stations") or not set.has_stations():
		return
	var unit: Dictionary = _screen.me()
	var open: bool = str(unit.get("oddity_choice", "")).is_empty() and not bool(unit.get("downed", false))
	## The better work is named on a signpost once its cards have turned (`_reveal_bench`).
	var turned: bool = _screen._headless or str(_screen._bench_revealed.get(_bench_key(), "")) == "done"
	var shut: Array = []
	for choice in DeepDescent.room_choices(_screen.run, _screen.local_id):
		var id: String = str(choice.get("id", ""))
		if not set.parts.has(id):
			continue
		var better: bool = is_improved(choice) and turned
		set.name_station(id, _station_word(choice, key, better), choice_glyph(choice, key))
		if not open or not station_shut(choice, unit).is_empty():
			shut.append(id)
		var pick: String = "work:" + id
		if not _screen._stage.has_pick(pick):
			var held: Dictionary = set.reach[id]
			_screen._stage.add_pick(pick, set.parts[id], held.half, {"offset": held.offset,
				"hover": func(on: bool) -> void:
					if is_instance_valid(set):
						set.set_hover(id if on else "")})
		_screen._stage.enable_pick(pick, open)
	set.set_shut(shut)

func _station_word(choice: Dictionary, key: String, better: bool) -> String:
	## What a station's signpost says: the work in a word or two ("Recut", "Fire", "Appraise"),
	## or the better work's own name where it has one ("Push the heat").
	if better:
		var named: String = plain_words(str(choice.get("label", "")))
		if named.split(" ").size() <= 3:
			return named
	for plain in DeepContent.oddity(key).get("choices", []):
		if str(plain.get("id", "")) == str(choice.get("id", "")):
			return str(plain.get("label", "")).split(" ")[0]
	return str(choice.get("label", "")).split(" ")[0]

func station_shut(choice: Dictionary, unit: Dictionary) -> String:
	## Why a piece of work has nothing for this player, or "": what greys its card and its
	## station, in the card's own words.
	var needs: String = str(choice.get("needs", ""))
	if needs != "" and _picker_empty(needs, unit, choice.get("action", {})):
		return "You have nothing this could be done to."
	return ""

func press_station(id: String) -> void:
	## A click (or a tap) on a station: the same as a press on that work's card.
	var unit: Dictionary = _screen.me()
	if str(_screen.run.get("phase", "")) != "chamber" or not _screen._hold.is_empty() or not str(unit.get("oddity_choice", "")).is_empty() or bool(unit.get("downed", false)):
		return
	if _screen._ask != null and _screen._ask.is_open():
		return
	## An upgraded bench's cards have not turned yet: the work waits for them, as its cards do.
	if str(_screen._bench_revealed.get(_bench_key(), "")) == "pending":
		return
	var key: String = str(_screen.run.chamber.get("oddity", ""))
	for choice in DeepDescent.room_choices(_screen.run, _screen.local_id):
		if str(choice.get("id", "")) != id:
			continue
		var why: String = station_shut(choice, unit)
		if not why.is_empty():
			DeepAudio.play("ui_back", {"volume": 0.6})
			_screen.toast(why, DeepUi.MUTED, choice_glyph(choice, key), 3.6)
			return
		DeepAudio.play("ui_tap", {"volume": 0.7})
		if str(choice.get("needs", "")).is_empty() and not is_improved(choice):
			_screen.command.emit({"kind": "oddity", "choice": id, "payload": {}})
			return
		_screen._oddity_step = id
		_screen.show_state(_screen.run)
		return

func _bottom_page() -> VBoxContainer:
	## A page along the bottom of the room, above the dock, leaving the room above it clear.
	var holder := VBoxContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_constant_override("separation", 0)
	_screen._page_holder.add_child(holder)
	var content := DeepUi.vbox(holder, 12)
	content.alignment = BoxContainer.ALIGNMENT_END
	## A page along the bottom: a toast stands over it, not on it (`toast_parts`).
	content.set_meta("bottom_page", true)
	## A way-out key in the corner gives way to whatever the page lays out beside it.
	content.sort_children.connect(_screen._place_way_out, CONNECT_DEFERRED)
	DeepUi.gap(holder, _screen._page_foot())
	_screen._bottom_content = content
	return content

# --- the party's choices, where they point ------------------------------------------------------

class Shimmer extends Control:
	## A glint that sweeps across a Smith's Voucher's better work every few seconds, so the
	## card reads as special without a word. Drawn added to what is under it, and kept inside
	## its card.
	const EVERY: float = 2.8
	const SWEEP: float = 0.75
	var tone: Color
	var _clock: float = 0.0
	func _init(color: Color) -> void:
		tone = color
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add
		set_process(DisplayServer.get_name() != "headless")
	func _process(delta: float) -> void:
		_clock = fmod(_clock + delta, EVERY)
		queue_redraw()
	func _draw() -> void:
		var t: float = _clock / SWEEP
		if t > 1.0 or size.x <= 0.0:
			return
		var lean: float = size.y * 0.45
		var x: float = lerpf(-lean - 40.0, size.x + 40.0, t)
		var band: float = 34.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + lean, 0), Vector2(x + lean + band, 0), Vector2(x + band, size.y), Vector2(x, size.y)]),
			Color(tone, 0.16 * sin(t * PI)))

class SparkleSweep extends Control:
	## The light that turns a bench's plain work to its better work: a bright band sweeping the
	## row of cards left to right, strewn with glints. Halfway (`TURN`) the cards under it change.
	const LIFE: float = 0.9
	const TURN: float = 0.42
	var tone: Color
	var age: float = 0.0
	var stars: Array = []
	func _init(color: Color) -> void:
		tone = color
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 30
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for _i in range(44):
			stars.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(5.0, 14.0)))
	func _process(delta: float) -> void:
		## At most a frame's step at a time, so a hitch cannot skip the sweep.
		age += minf(delta, 1.0 / 30.0)
		if age > LIFE:
			queue_free()
			return
		queue_redraw()
	func _draw() -> void:
		var k: float = age / LIFE
		var lean: float = size.y * 0.35
		var x: float = lerpf(-lean - 160.0, size.x + 160.0, k)
		var band: float = 170.0
		var fade: float = sin(k * PI)
		## A wide gold band, a brighter core, and a thin white edge at its heart.
		draw_colored_polygon(PackedVector2Array([Vector2(x + lean, 0), Vector2(x + lean + band, 0), Vector2(x + band, size.y), Vector2(x, size.y)]), Color(tone, 0.34 * fade))
		draw_colored_polygon(PackedVector2Array([Vector2(x + lean + band * 0.3, 0), Vector2(x + lean + band * 0.7, 0), Vector2(x + band * 0.7, size.y), Vector2(x + band * 0.3, size.y)]), Color(tone.lightened(0.35), 0.3 * fade))
		draw_colored_polygon(PackedVector2Array([Vector2(x + lean + band * 0.47, 0), Vector2(x + lean + band * 0.53, 0), Vector2(x + band * 0.53, size.y), Vector2(x + band * 0.47, size.y)]), Color(Color.WHITE, 0.35 * fade))
		for star in stars:
			var at := Vector2(star.x * size.x, star.y * size.y)
			var lead: float = (at.x - x - lean * (1.0 - star.y)) / band
			if lead < -0.3 or lead > 1.3:
				continue
			var glow: float = (1.0 - absf(lead - 0.5) * 1.4) * fade
			if glow <= 0.0:
				continue
			var r: float = star.z * glow
			var shine: Color = Color(tone.lightened(0.55), glow)
			draw_line(at - Vector2(r, 0), at + Vector2(r, 0), shine, 2.0, true)
			draw_line(at - Vector2(0, r), at + Vector2(0, r), shine, 2.0, true)
			draw_circle(at, r * 0.18, Color(Color.WHITE, glow))

# --- waiting on the party ------------------------------------------------------------------------

func _price_the_cage(lift: Node3D) -> void:
	## The phone's landing (the phone pass, W1): the fare on the cage's own tag, after "Ride the
	## lift up", red while the purse cannot meet it, in place of a line under the room's name.
	## The desk keeps its line (`_party_asks`).
	var spot: Node3D = lift.call("name_spot", "up") if lift != null and lift.has_method("name_spot") else null
	if spot == null:
		return
	var fare: int = DeepDescent.lift_cost(_screen.run)
	if not DeepUi.phone or fare <= 0:
		spot.set_meta("price", "")
		return
	var pooled: int = 0
	for other in DeepDescent.living(_screen.run):
		pooled += int(other.get("ore", 0))
	spot.set_meta("price", str(fare))
	spot.set_meta("price_tone", DeepUi.ACCENT_HI if pooled >= fare else DeepUi.DANGER)

# --- spoils ----------------------------------------------------------------------------------

func _read_stone_body(box: PanelContainer, inner: VBoxContainer, stone: Dictionary, tone: Color, words_width: float) -> void:
	## A read stone on a card to take (the spoils', the hoard's): its picture, name, rarity and
	## grade, carat, cut and clarity, when it fires at its own Cut, and what it does. Its plate
	## over the card, and its close look on a right-click or a held finger.
	var phone: bool = DeepUi.phone
	var skill: Dictionary = DeepStone.skill_of(stone)
	## On a Facet card its name stands on the card's head field, and its picture beside its
	## rarity, grade and weight in the body under it.
	var facet: PanelContainer = (box as PanelContainer) if is_instance_of(box, _screen.OfferCard) else null
	if facet != null:
		_screen._card_head(facet, inner, "", DeepUi.skill_name(stone), 14 if phone else 22, words_width)
	var head := DeepUi.hbox(inner, int(DeepUi.pt(5)) if phone else 10)
	var picture := Thumbs.GemThumb.new(stone, DeepUi.pt(30) if phone else (52.0 if facet != null else 60.0))
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(picture)
	var named := DeepUi.vbox(head, 2)
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if facet == null:
		DeepUi.fit_label(named, DeepUi.skill_name(stone), 14 if phone else 19, tone.lightened(0.3), DeepUi.pt(120) if phone else 190.0, HORIZONTAL_ALIGNMENT_LEFT)
	var facts := DeepUi.hbox(named, 6)
	StoneCard.rarity_tag(facts, str(skill.get("rarity", "COMMON")), 11, false)
	StoneCard.grade_marks(facts, stone, 11 if phone else 12)
	var weighed: String = "%d ct · %s · %s" % [int(stone.get("carat", 1)), DeepContent.cut_name(int(stone.get("cut", 0))), DeepContent.clarity_name(int(stone.get("clarity", DeepContent.clear_index())))]
	if facet != null:
		## Its weight, Cut and Clarity on an ink strip, as the board has them.
		DeepUi.facet_strip(named, weighed, 11 if phone else 13).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		DeepUi.label(named, weighed, 11 if phone else 12, DeepUi.MUTED)
	## When it fires, at its own Cut, the way a set gem's plate says it.
	var described: Dictionary = DeepPatterns.describe(skill.get("trigger", {"kind": "always"}), int(DeepStone.effective(stone, {}).cut_step))
	var fires := DeepUi.hbox(inner, 6)
	fires.name = "Trigger"
	DiceIcons.build(fires, described, 12 if phone else 15, DeepUi.ACCENT)
	var fires_said := DeepUi.vbox(fires, 0)
	fires_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.effect_text(fires_said, str(described.get("words", "")), 11 if phone else 12, DeepUi.MUTED, false, words_width - (DeepUi.pt(40) if phone else 70.0))
	DeepUi.effect_text(inner, DeepStone.text(stone), 11 if phone else 13, DeepUi.PAPER, false, words_width)
	Tips.attach(box, func() -> Control:
		var plate: Control = Plates.gem(stone, {}, [], {}, [], {})
		Plates.footer(plate)
		return plate, {"tone": tone, "keep": true})
	_screen._close_look_on_right(box, func() -> void: Inspector.stone(stone))

func _page_oddity_result(content: VBoxContainer) -> void:
	if _screen._fresh:
		DeepAudio.play("oddity")
	var key: String = str(_screen._hold.get("oddity", ""))
	var oddity: Dictionary = DeepContent.oddity(key)
	var result: Dictionary = _screen._hold.get("result", {})
	var tone: Color = _oddity_tone(str(_screen._hold.get("room", "oddity")))
	## Its name on a field of the room's color, what came of it on the ink plate under it. The
	## phone's room is short and wide: the line runs the page's width, not two lines of it.
	var head: VBoxContainer = _screen._page_head(content, str(_screen.ODDITY_GLYPHS.get(key, "question")), tone, str(oddity.get("name", "Something odd")))
	var said: Label = _screen._line_plate(head, str(result.get("message", "")), 19, DeepUi.pt(680) if DeepUi.phone else 760.0, tone.lightened(0.4))
	_screen._enter(head)
	## A Cut or a Clarity worked on is read off its ladder, the same as at the Market's Wheel
	## and Oven; a stone that broke flies apart there.
	var reworked: Dictionary = _reworked(result)
	var tumbled: Dictionary = result.get("tumbled", {})
	var lost: Array = result.get("lost", [])
	## Every read stone the work made or changed says what it now does and when it fires, what
	## is frozen in it now, and what lasts only the run (review cards F4 and F5): a card each
	## (two at most). The rest (raw stones, dice) stand in the row of lights as before.
	var readings: Array = []
	for stone in result.get("made", []) + result.get("changed", []):
		if readings.size() < 2 and bool(stone.get("appraised", false)) and not DeepStone.is_geode(stone) and not lost.has(str(stone.get("id", ""))) \
				and not readings.any(func(r: Dictionary) -> bool: return str(r.get("id", "")) == str(stone.get("id", ""))):
			readings.append(stone)
	## On the phone a stone worked on a ladder, or tumbled, is two steps (review card F5, round
	## 4, November 16, 2026): the ladder or the tumble alone, then "Continue" to what the stone
	## does now at its new grade. The two on one page stood far too wide for the phone.
	var stepped: bool = DeepUi.phone and (not reworked.is_empty() or not tumbled.is_empty()) and not readings.is_empty()
	var reading_step: bool = stepped and str(_screen._hold.get("stage", "")) == "read"
	## The ladder plays on this page (on the phone's second step it has already landed).
	var laddered: bool = not reworked.is_empty() and not reading_step
	## Lines that would give the ladder's answer away before it lands, held back until it has.
	var held_back: Array = []
	if not reworked.is_empty():
		if laddered:
			var ladder: Control = _rework_reveal(content, reworked)
			if _screen._fresh and not _screen._headless:
				var told: String = said.text
				said.text = "The wheel bites into the stone…" if str(reworked.field) == "cut" else "The stone goes into the heat…"
				held_back.append(func() -> void:
					if is_instance_valid(said):
						said.text = told
						DeepUi.pop_in(said, 0.0, 0.97, 0.25))
				ladder.connect("finished", func() -> void:
					for tell in held_back:
						(tell as Callable).call(), CONNECT_ONE_SHOT)
	elif result.has("verdict"):
		_verdict_stamp(content, result.verdict)
	if not tumbled.is_empty() and not reading_step:
		_tumble_stamp(content, tumbled)
	if result.has("well"):
		_well_stamp(content, result.well, result.get("made", []))
	## A Rest Stop's meal: what it left behind, large, as the well's waters say theirs.
	if int(result.get("max_hp", 0)) > 0:
		DeepUi.stat(content, "heart_plus", "+%d max HP" % int(result.max_hp), DeepUi.GOOD, 22).alignment = BoxContainer.ALIGNMENT_CENTER
	if stepped and not reading_step:
		## The phone's first step: only the work, and the way on to what came of it.
		var more: Button = _screen._main(DeepUi.go_button(content, "next", "Continue", func() -> void:
			if _screen._hold.is_empty() or str(_screen._hold.get("kind", "")) != "oddity":
				return
			_screen._hold["stage"] = "read"
			_screen.show_state(_screen.run)))
		more.name = "Continue"
		more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		more.custom_minimum_size.x = 240
		_screen._enter(more, 0.4)
		return
	## The stone on the ladder is not shown a second time underneath it.
	var made: Array = result.get("made", []) + (result.get("changed", []) if not laddered else [])
	var dice: Array = result.get("dice", [])
	made = made.filter(func(stone: Dictionary) -> bool: return not readings.any(func(r: Dictionary) -> bool: return str(r.get("id", "")) == str(stone.get("id", ""))))
	## The Cut or Clarity the work moved, lit on the stone's grade line at its new value.
	var verdict: Dictionary = result.get("verdict", {}) if result.get("verdict", null) is Dictionary else {}
	var worked_id: String = str(reworked.get("stone", {}).get("id", "")) if not reworked.is_empty() and not bool(reworked.broke) else ""
	## Two readings stand side by side on the desk: stacked, with what you have now under them
	## (the Gemcutter's better loupe, three stones read), the page ran under the dock and took
	## Onward with it (UI audit, December 9, 2026). The phone reads them a step at a time.
	var reading_row: Node = content
	if readings.size() > 1 and not DeepUi.phone:
		var pair := DeepUi.hbox(content, 14)
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		pair.name = "Readings"
		reading_row = pair
	for stone in readings:
		var worked: Dictionary = verdict if not worked_id.is_empty() and str(stone.get("id", "")) == worked_id else {}
		var reading: PanelContainer = _result_reading(reading_row, stone, worked, PAIRED_READING if reading_row != content else 0.0)
		if laddered and _screen._fresh and not _screen._headless:
			## Read out once the ladder has landed, not before: it would give the answer away.
			reading.modulate.a = 0.0
			var shown: WeakRef = weakref(reading)
			held_back.append(func() -> void:
				var card_now: Control = shown.get_ref() as Control
				if card_now != null:
					card_now.create_tween().tween_property(card_now, "modulate:a", 1.0, 0.3).set_delay(0.2))
		else:
			_screen._enter(reading, 0.15)
	if not made.is_empty() or not dice.is_empty():
		var card: PanelContainer = _screen._slate(content, DeepUi.ACCENT, 16.0)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var box := DeepUi.vbox(card, 10)
		_screen._pan_head(box, "gem" if not made.is_empty() else "die", "What you have now", DeepUi.ACCENT, 15 if DeepUi.phone else 20)
		_screen._reward_row(box, {"stones": made, "dice": dice, "faces": result.get("faces", {})}, 0.3)
		_screen._enter(card, 0.15)
	if not lost.is_empty():
		var gone_words: String = "%s gone for good." % DeepUi.plural(lost.size(), "stone")
		var gone_tone: Color = DeepUi.BAD
		## An echo takes the old stone's place. Where that was a Vault copy, only the run's copy
		## went: "gone for good" under "the Vault's own stone is untouched" read as a loss from
		## the Vault (December 5, 2026).
		var echoed: Array = result.get("changed", [])
		if lost.size() == 1 and echoed.size() == 1 and _choice_kind(oddity, str(result.get("choice", ""))) == "echo_stone":
			var skill_name: String = str(DeepStone.skill_of(echoed[0]).get("name", "stone"))
			if DeepDescent.is_lent(_screen.run, echoed[0]):
				gone_words = "The run's old copy is gone; your Vault's %s is safe." % skill_name
				gone_tone = DeepUi.MUTED
			else:
				gone_words = "The old %s is gone; this one takes its place." % skill_name
		var gone := DeepUi.stat(content, "split_shield", gone_words, gone_tone, 15)
		gone.alignment = BoxContainer.ALIGNMENT_CENTER
		if laddered and _screen._fresh and not _screen._headless:
			gone.modulate.a = 0.0
			held_back.append(func() -> void:
				if is_instance_valid(gone):
					gone.create_tween().tween_property(gone, "modulate:a", 1.0, 0.3).set_delay(0.4))
	for die in result.get("dice_lost", []):
		DeepUi.stat(content, "die", "Gone until the run ends: %s." % DeepDice.describe(die), DeepUi.BAD, 15).alignment = BoxContainer.ALIGNMENT_CENTER
	## A read stone the room made yours (an idol's, the collector's, a crucible's fused gem left
	## loose) is offered to the rail beside Onward, as every read stone that becomes yours down
	## the mine is (`DescentScreen.set_keys`, `_offer_find`; December 9, 2026). One reworked or
	## tumbled where it stood is not new, and keeps its place.
	var offered: Array = result.get("made", []) + (result.get("changed", []) if _choice_kind(oddity, str(result.get("choice", ""))) == "fuse" else [])
	## Only what came loose into the bag: a fused gem that stayed in its socket has nothing to ask.
	## Kept with the page, so a key used keeps its place greyed when the page is drawn again.
	if not _screen._hold.has("offered"):
		var bag: Array = _screen.me().get("haul", [])
		_screen._hold["offered"] = offered.map(func(stone: Dictionary) -> String: return str(stone.get("id", ""))) 			.filter(func(id: String) -> bool: return bag.any(func(held: Variant) -> bool: return held is Dictionary and str(held.get("id", "")) == id))
	var loose: Array = _screen._hold.get("offered", [])
	offered = offered.filter(func(stone: Dictionary) -> bool: return loose.has(str(stone.get("id", ""))))
	var foot := DeepUi.hbox(content, int(DeepUi.pt(8)) if DeepUi.phone else 14)
	foot.name = "ResultFoot"
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	var setters: HBoxContainer = _screen.set_keys(foot, offered, true)
	var go: Button = _screen.way_on_key(foot, setters)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.custom_minimum_size.x = DeepUi.pt(150) if DeepUi.phone else 240.0
	_screen._enter(foot, 0.4)

## A desk reading's lines when two stand side by side (`_page_oddity_result`), so the pair keeps
## inside the room beside an open bag.
const PAIRED_READING: float = 460.0

func _result_reading(parent: Node, stone: Dictionary, worked: Dictionary = {}, lines_width: float = 0.0) -> PanelContainer:
	## A read stone a room's work made or changed, as it now is (review cards F4 and F5): its
	## picture and name, what it does and when it fires at its own Cut (the shared line every
	## reveal shows, StoneCard.skill_lines), what is frozen in it now and what each does, a Void
	## gem's way of riding a socket, and what lasts only this run. `worked` is the verdict of a
	## Wheel or an Oven on this stone ({field, better}), lit on its grade line.
	var phone: bool = DeepUi.phone
	var tone: Color = DeepUi.tier_color(str(DeepStone.grade(stone).tier))
	var card: PanelContainer = _screen._slate(parent, tone, DeepUi.pt(8) if phone else 14.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.name = "Reading"
	var row := DeepUi.hbox(card, int(DeepUi.pt(8)) if phone else 14)
	var picture := Thumbs.GemThumb.new(stone, DeepUi.pt(34) if phone else 72.0)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	## The phone's lines run wider than the desk's (its room has width to spare, not height),
	## but no wider than reads as one card (F5 round 4: at 560 points it spanned the room).
	var width: float = lines_width if lines_width > 0.0 else (DeepUi.pt(440) if phone else 540.0)
	var box := DeepUi.vbox(row, int(DeepUi.pt(2)) if phone else 5)
	box.custom_minimum_size.x = width
	_reading_lines(box, stone, width, worked)
	Tips.attach(card, func() -> Control:
		var plate: Control = Plates.gem(stone, {}, [], {}, [], {})
		Plates.footer(plate)
		return plate, {"tone": tone, "keep": true})
	_screen._close_look_on_right(card, func() -> void: Inspector.stone(stone))
	return card

func _reading_lines(box: VBoxContainer, stone: Dictionary, width: float, worked: Dictionary = {}) -> void:
	## A read stone's lines on a result page (review cards F4 and F5): its name and grade marks,
	## what it does and when it fires, what is frozen in it and what each does, a Void gem's way
	## of riding a socket, and what lasts only this run.
	var phone: bool = DeepUi.phone
	var tone: Color = DeepUi.tier_color(str(DeepStone.grade(stone).tier))
	var named := DeepUi.hbox(box, 8)
	DeepUi.label(named, DeepUi.skill_name(stone), 15 if phone else 18, tone.lightened(0.25)).add_theme_font_override("font", DeepUi.bold_font())
	StoneCard.grade_marks(named, stone, 11 if phone else 12)
	## The carat, Cut and Clarity in words, the one a Wheel or an Oven moved lit with its arrow
	## (F5 round 4: the phone's second step reads the stone at its new grade). The phone's room
	## is short: it keeps only the marks beside the name when nothing was worked on, and puts
	## the Cut and Clarity on the name's own line when something was (the marks carry the carat).
	var field: String = str(worked.get("field", ""))
	if not phone or not field.is_empty():
		var grade_row: HBoxContainer = named if phone else DeepUi.hbox(box, 0)
		var parts: Array = [["carat", "%d ct" % int(stone.get("carat", 1))], ["cut", DeepContent.cut_name(int(stone.get("cut", 0)))],
			["clarity", DeepContent.clarity_name(int(stone.get("clarity", DeepContent.clear_index())))]]
		if phone:
			parts.pop_front()
		for index in range(parts.size()):
			if index > 0 or phone:
				DeepUi.label(grade_row, "·" if phone else " · ", 11 if phone else 12, DeepUi.MUTED)
			var text: String = str(parts[index][1])
			if str(parts[index][0]) != field:
				DeepUi.label(grade_row, text, 11 if phone else 12, DeepUi.MUTED)
				continue
			var better: int = int(worked.get("better", 0))
			var lit: Color = DeepUi.GOOD if better > 0 else (DeepUi.BAD if better < 0 else DeepUi.MUTED)
			var moved := DeepUi.label(grade_row, "%s %s" % [text, "▲" if better > 0 else ("▼" if better < 0 else "◆")], 12 if phone else 13, lit)
			moved.add_theme_font_override("font", DeepUi.bold_font())
	StoneCard.skill_lines(box, stone, 12 if phone else 13, width)
	## What is frozen in it, each with what it does (the Oven said "Inside it now: Grain" and
	## no more). A Void says how the gem is used now instead.
	if bool(stone.get("appraised", false)) or bool(stone.get("inclusions_revealed", false)):
		var told: int = 0
		for key in stone.get("inclusions", []):
			if str(key) == "VOID" or told >= 3:
				continue
			told += 1
			var inclusion: Dictionary = DeepContent.inclusion(str(key))
			var line := DeepUi.hbox(box, 6)
			DeepUi.icon(line, "spark", DeepUi.glyph_px(11) if phone else 13.0, DeepUi.INFO).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			DeepUi.effect_text(line, "%s: %s" % [str(inclusion.get("name", key)), str(inclusion.get("text", ""))], 11 if phone else 12, DeepUi.MUTED, false, width - (DeepUi.pt(16) if phone else 22.0))
	if DeepStone.is_slotless(stone):
		var void_line := DeepUi.hbox(box, 6)
		DeepUi.icon(void_line, "widening_spiral", DeepUi.glyph_px(11) if phone else 14.0, DeepUi.INFO).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var void_words: String = "Void: it rides a socket now. Set another gem over it: both fire, this one first."
		void_words += " The Void lifts when the run ends." if DeepStone.is_voided(stone) and not stone.get("inclusions", []).has("VOID") else " It shatters when the run ends."
		DeepUi.effect_text(void_line, void_words, 11 if phone else 12, DeepUi.INFO, false, width - (DeepUi.pt(16) if phone else 22.0))
	var polished: int = DeepStone.polished(stone)
	if polished > 0:
		DeepUi.stat(box, "buff_wheel", "Polished: +%d carat until the run ends. It goes home at its own weight." % polished, Plates.POLISHED, 11 if phone else 12)
	if bool(_screen.run.get("marks_lent", false)) and DeepDescent.is_lent(_screen.run, stone):
		DeepUi.stat(box, "chest", ("A Vault copy: this lasts the run." if phone else "A copy of your Vault's %s: this lasts the run, and the Vault's own stone is untouched." % str(DeepStone.skill_of(stone).get("name", "stone"))), DeepUi.DIM, 11 if phone else 12)

# --- oddity ----------------------------------------------------------------------------------

func _page_oddity(content: VBoxContainer, headed: bool = true) -> void:
	if _screen._fresh:
		DeepAudio.play("oddity", {"volume": 0.8})
	var unit: Dictionary = _screen.me()
	var key: String = str(_screen.run.chamber.get("oddity", ""))
	var oddity: Dictionary = DeepContent.oddity(key)
	var tone: Color = _oddity_tone(str(_screen.run.chamber.get("kind", "oddity")))
	if headed:
		var head: VBoxContainer = _screen._page_head(content, str(_screen.ODDITY_GLYPHS.get(key, "question")), tone, str(oddity.get("name", "Something odd")), DeepOddities.live_text(key, _screen.run.get("chamber", {})), 36, 16, 760.0)
		_screen._enter(head)
	var chosen: String = str(unit.get("oddity_choice", ""))
	if not chosen.is_empty():
		## What came of the choice had its own page the moment it was made, and who the room
		## is still waiting on is on their tabs: there is nothing more to say here. Walked away
		## from it while the party is still here, it can be come back to.
		_screen._unready_key("Not yet", "Back to the card while the party is still here.", str(_screen.ODDITY_GLYPHS.get(key, "question")))
		return
	if bool(unit.get("downed", false)):
		## The fallen are carried past it: nothing here is theirs to choose.
		var down_card: PanelContainer = _screen._slate(content, DeepUi.BAD, 16.0)
		down_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		DeepUi.stat(down_card, "skull", "You are down. The party deals with this without you, and you get back on your feet at the next landing.", DeepUi.BAD.lightened(0.2), 14)
		_screen._enter(down_card, 0.1)
		return
	## This player's choices: the card's own, or a voucher holder's improved ones (the rules
	## look a choice up the same way, DeepDescent.room_choices).
	var choices: Array = DeepDescent.room_choices(_screen.run, _screen.local_id)
	if choices.is_empty():
		choices = oddity.get("choices", [])
	## An upgraded bench (a voucher spent on it, or a lucky room) opens on its plain work, and
	## after a beat a sparkle sweeps the cards and the better work takes their place: once a
	## visit, for whoever's bench it is. Headless, and once a piece of work is picked, at once.
	var reveal_key: String = _bench_key()
	var waiting_reveal: bool = false
	if choices.any(func(c: Dictionary) -> bool: return is_improved(c)) and not _screen._headless and _screen._oddity_step.is_empty() \
			and str(_screen._bench_revealed.get(reveal_key, "")) != "done":
		waiting_reveal = true
		choices = oddity.get("choices", []).map(func(c: Dictionary) -> Dictionary:
			var plain: Dictionary = c.duplicate(true)
			plain.erase("improved")
			return plain)
		if not _screen._bench_revealed.has(reveal_key):
			_screen._bench_revealed[reveal_key] = "pending"
			_screen._later(BENCH_BEAT, _reveal_bench.bind(reveal_key))
	## Walking on is not a third piece of work: it is a way out, and it is laid out apart
	## from the others rather than standing beside them as an empty column.
	var leaving: Dictionary = {}
	var work: Array = []
	for choice in choices:
		if str(choice.get("needs", "")).is_empty() and str(choice.get("action", {}).get("kind", "none")) == "none" and choices.size() > 1:
			leaving = choice
		else:
			work.append(choice)
	## The December 15 cards read the room as it stands (view/run/parts/dec15_rooms.gd): what
	## each choice says, which are offered at all, and a Cracked Roof's pick of three.
	var dec15 = _screen._dec15()
	var lives: Dictionary = {}
	if dec15.speaks_for(key):
		if dec15.pick_page(content, key):
			return
		for choice in work + ([leaving] if not leaving.is_empty() else []):
			lives[str(choice.id)] = dec15.live(key, choice, unit)
		work = work.filter(func(c: Dictionary) -> bool: return not bool(lives[str(c.id)].hidden))
		if not leaving.is_empty() and bool(lives[str(leaving.id)].hidden):
			leaving = {}
	## A chisel in hand (cut with at least once) is the only work there is until it is put down
	## or breaks: its sheet comes straight back up (review card M3).
	var holding: Dictionary = _screen.run.get("chamber", {}).get("tries", {}).get(_screen.local_id, {})
	if bool(holding.get("chisel", false)) and not holding.get("cuts", []).is_empty():
		_screen._oddity_step = str(holding.get("choice", _screen._oddity_step))
	## A choice already picked out: the second page, where the thing to work on is chosen.
	var step: Dictionary = {}
	for choice in work:
		if str(choice.id) == _screen._oddity_step:
			step = choice
	if not step.is_empty():
		_page_oddity_work(content, step, unit, tone, key)
		return
	## Some work is not done in one go. The Idol keeps count of its pulls, and its card is
	## reworded for each ("Pull harder") with what the next one costs, because a price that
	## ramps has to be readable (and on a phone there is no pointing at the card to see it on
	## the ring).
	var pulled: int = int(_screen.run.chamber.get("tries", {}).get(_screen.local_id, {}).get("done", 0))
	var row := DeepUi.hbox(content, 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.name = "BenchRow"
	var index: int = 0
	for choice in work:
		var needs: String = str(choice.get("needs", ""))
		var id: String = str(choice.id)
		## An upgraded bench's better work: gold-rimmed, a glint across it now and then, and an
		## "Upgraded" pill on its corner. Work done to every die asks first, as any work that
		## wants a pick does.
		var improved: bool = is_improved(choice)
		var direct: bool = (not dec15.needs_picker(key, choice)) if lives.has(id) else needs.is_empty()
		var press := func() -> void:
			if direct and not improved:
				_screen.command.emit({"kind": "oddity", "choice": id, "payload": dec15.payload(key, choice) if lives.has(id) else {}})
				return
			_screen._oddity_step = id
			_screen.show_state(_screen.run)
		## A Facet card, its head in the room's color; an upgraded bench's in the voucher's gold.
		var card: PanelContainer = _screen._offer_card(row, _screen.DEEP_TONE if improved else tone, press, int(DeepUi.pt(7)) if DeepUi.phone else 16)
		if improved:
			card.set_meta("improved", true)
		## Work on dice pointed at lights on the dock every die it could be done to (December 9,
		## 2026); its ask, once open, the one picked.
		var works_on: Array = dice_changed(choice, unit)
		if not works_on.is_empty():
			card.mouse_entered.connect(func() -> void: _screen._light_dock_dice(works_on))
			card.mouse_exited.connect(func() -> void: _screen._light_dock_dice([]))
			card.tree_exiting.connect(func() -> void: _screen._light_dock_dice([]))
		## A Geode's card on the phone is a wide one, its rock beside its words: stacked in the
		## narrow card it stood taller than the room (November 9, 2026).
		var wide_geode: bool = DeepUi.phone and str(choice.get("action", {}).get("kind", "")) == "geode_buy"
		card.custom_minimum_size = Vector2(DeepUi.pt(300) if wide_geode else (DeepUi.pt(172) if DeepUi.phone else 300.0), 0)
		if waiting_reveal:
			## The plain work, waiting to be replaced: shown as it is, but not taken meanwhile.
			card.set_meta("disabled", true)
		## A card that costs health (a pry, an idol's pull) shows its price on the ring while pointed at.
		var hp_action: Dictionary = choice.get("action", {})
		if str(hp_action.get("kind", "")) in ["pry", "idol"]:
			var hp_price: int = DeepOddities.hp_price(hp_action, {"done": pulled})
			card.mouse_entered.connect(func() -> void: _screen._aim_hp(hp_price))
			card.mouse_exited.connect(func() -> void: _screen._aim_hp(0))
			card.tree_exiting.connect(func() -> void: _screen._aim_hp(0))
		var box := DeepUi.vbox(card, int(DeepUi.pt(4)) if DeepUi.phone else 8)
		_screen._card_head(card, box, choice_glyph(choice, key), str(lives[id].label) if lives.has(id) else str(DeepOddities.at_pull(choice, pulled).get("label", choice.id)), 14 if DeepUi.phone else 20,
			DeepUi.pt(276) if wide_geode else (DeepUi.pt(150) if DeepUi.phone else 260.0))
		if lives.has(id):
			_marked_text(box, str(lives[id].text), 12 if DeepUi.phone else 13, DeepUi.MUTED, DeepUi.pt(150) if DeepUi.phone else 260.0)
		elif choice.has("text"):
			_marked_text(box, DeepOddities.choice_text(choice, int(_screen.run.get("depth", 0)), pulled), 12 if DeepUi.phone else 13, DeepUi.MUTED, DeepUi.pt(276) if wide_geode else (DeepUi.pt(150) if DeepUi.phone else 260.0))
		## What the room is set up for tonight, read before the card is picked rather than after.
		_tonight_chip(box, choice.get("action", {}))
		if improved:
			var shine := Shimmer.new(_screen.DEEP_TONE)
			shine.name = "VoucherShine"
			card.add_child(shine)
			_upgraded_pill(card)
			var refused: String = _every_die_refused(choice, unit)
			if not refused.is_empty():
				DeepUi.disable_choice(card)
				DeepUi.stat(box, "cross_out", refused, DeepUi.DIM, 12)
		if str(choice.get("action", {}).get("kind", "")) == "geode_buy":
			_geode_offer(box, unit, card)
		if needs == "offer" and not _picker_empty(needs, unit):
			## The case's price on the card itself: opening it was the only way to learn it.
			var price: int = int(_screen.run.get("chamber", {}).get("offer", {}).get("price", 0))
			var purse: int = int(unit.get("ore", 0))
			DeepUi.stat(box, "ore", "%d pyrite · you carry %d" % [price, purse], DeepUi.ORE if purse >= price else DeepUi.BAD, 12)
			if purse < price:
				## Too dear, and the card is shut, as a Geode's is (_geode_offer).
				DeepUi.disable_choice(card)
		DeepUi.spacer(box, false)
		if needs != "" and _picker_empty(needs, unit, choice.get("action", {})):
			DeepUi.disable_choice(card)
			var least: int = DeepOddities.hollow_least(choice.get("action", {}))
			var why: String = "You have nothing this could be done to."
			if needs == "gem_and_die" and unit.get("dice", []).size() <= least:
				why = "It will not leave you fewer than %d dice." % least
			elif needs == "ore":
				## Short of pyrite, not of things: say what the well wants, as its ask does.
				why = "You carry %d pyrite: the well wants %d at least." % [int(unit.get("ore", 0)), DeepDescent.WISH_LEAST]
			DeepUi.stat(box, "cross_out", why, DeepUi.DIM, 12)
		## Work paid in health is shut while the price would take all that is left (owner,
		## November 17, 2026): the Idol's pull, a pry, the acid's first stone. The reason is
		## written on the card, so a tap reads it as well as a pointer.
		var hp_why: String = DeepOddities.hp_refusal(choice.get("action", {}), unit, _screen.run.get("chamber", {}).get("tries", {}).get(_screen.local_id, {}))
		if not hp_why.is_empty():
			DeepUi.disable_choice(card)
			card.set_meta("hp_refused", hp_why)
			DeepUi.stat(box, "cross_out", "You have %d HP: this costs %d." % [int(unit.get("hp", 0)), DeepOddities.hp_price(choice.get("action", {}), _screen.run.get("chamber", {}).get("tries", {}).get(_screen.local_id, {}))], DeepUi.BAD, 12)
		## A rest at full health heals nothing and spends the room (a Rest Stop's Polish went with
		## it, November 20, 2026): shut, as the landing's campfire is.
		elif str(choice.get("action", {}).get("kind", "")) == "heal" and int(unit.get("hp", 0)) >= int(unit.get("max_hp", 0)):
			DeepUi.disable_choice(card)
			DeepUi.stat(box, "cross_out", "You are at full health: resting would gain nothing.", DeepUi.DIM, 12)
		if lives.has(id) and not str(lives[id].shut).is_empty():
			DeepUi.disable_choice(card)
			DeepUi.stat(box, "cross_out", str(lives[id].shut), DeepUi.DIM, 12)
		_screen._enter(card, 0.12 + 0.08 * index)
		index += 1
	if dec15.speaks_for(key):
		dec15.side_cards(row, key, unit)
	## Walking on is not another piece of work: it is the way out, a key in the room's
	## bottom-right corner, and the work stays centred on its own.
	if not leaving.is_empty():
		var out: Button = _screen._way_out(str(lives[str(leaving.id)].label) if lives.has(str(leaving.id)) else str(leaving.get("label", "Leave it")), func() -> void:
			_screen.command.emit({"kind": "oddity", "choice": str(leaving.id), "payload": {}}))
		_screen._enter(out, 0.12 + 0.08 * index)

static func choice_glyph(choice: Dictionary, room: String = "") -> String:
	## The mark for one piece of work, by what it does: a face raised is an arrow up, a stone
	## sold is coins. The room's own mark is the fallback.
	var kind: String = str(choice.get("action", {}).get("kind", ""))
	if kind == "material" and bool(choice.get("action", {}).get("random", false)):
		return "question"
	if kind == "wishing_well" and str(choice.get("needs", "")) == "ore":
		return "coins"
	return str(CHOICE_GLYPHS.get(kind, DeepUi.ODDITY_GLYPHS.get(room, "question")))

static func _choice_kind(oddity: Dictionary, choice_id: String) -> String:
	## The kind of work one of an oddity's choices does ("echo_stone"), by the choice's id; "".
	for choice in oddity.get("choices", []):
		if choice is Dictionary and str(choice.get("id", "")) == choice_id:
			return str(choice.get("action", {}).get("kind", ""))
	return ""

func _geode_offer(box: VBoxContainer, unit: Dictionary, card: Control) -> bool:
	## The Geode on offer, on the card that buys it: the rock turning in 3D, what it is and
	## what it costs against what you carry. Too dear, and the card is shut. False when the
	## room has none to show.
	var held: Dictionary = _screen.run.get("chamber", {}).get("offer", {}).get("stone", {})
	if not DeepStone.is_geode(held):
		return false
	var Geode: Script = load("res://view/gems/geode.gd")
	var geode: Dictionary = held.geode
	var tone: Color = Geode.theme_tone(geode)
	var art: Control = load("res://view/gems/geode_view.gd").new(geode, tone)
	## On the phone the rock stands beside what it is, not over it.
	var words: VBoxContainer = box
	if DeepUi.phone:
		var beside := DeepUi.hbox(box, int(DeepUi.pt(8)))
		art.custom_minimum_size = Vector2(DeepUi.pt(48), DeepUi.pt(48))
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		beside.add_child(art)
		words = DeepUi.vbox(beside, int(DeepUi.pt(2)))
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		art.custom_minimum_size = Vector2(0, 96)
		box.add_child(art)
	var align: int = HORIZONTAL_ALIGNMENT_LEFT if DeepUi.phone else HORIZONTAL_ALIGNMENT_CENTER
	DeepUi.title(words, Geode.geode_name(geode), 15 if DeepUi.phone else 17, tone.lightened(0.2), align)
	## The phone leaves out the line under the name ("Blue stones only, from the Quarry's
	## rock"): the name says the color, and a hold on the card shows the rest.
	if not DeepUi.phone:
		DeepUi.wrap(words, str(Geode.geode_line(geode)), 12, DeepUi.MUTED, align, 260.0)
	var odds: Dictionary = DeepEconomy.geode_odds(geode)
	var carats: Array = odds.get("carat", [1, 1])
	DeepUi.stat(words, "carat", "%d to %d ct inside" % [int(carats[0]), int(carats[1])], DeepUi.ACCENT, 11 if DeepUi.phone else 12, "Every stone in this kind of Geode weighs this much.")
	var price: int = int(_screen.run.get("chamber", {}).get("offer", {}).get("price", 0))
	var purse: int = int(unit.get("ore", 0))
	DeepUi.stat(words, "ore", "%d pyrite · you carry %d" % [price, purse], DeepUi.ORE if purse >= price else DeepUi.BAD, 11 if DeepUi.phone else 12)
	card.tooltip_text = "Right-click the rock for what it can hold, and how likely each thing is"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			Inspector.stone(held)
			card.accept_event())
	Tips.hold(card, func() -> void: Inspector.stone(held))
	if purse < price:
		DeepUi.disable_choice(card)
	return true

func _tonight_chip(parent: Node, action: Dictionary) -> void:
	## The one pattern, etching or material a room is set up with tonight, as a chip. A blind
	## dip has none of them until the die is already in.
	if bool(action.get("random", false)):
		return
	var tonight: Dictionary = _screen.run.get("chamber", {}).get("offer", {})
	match str(action.get("kind", "")):
		"pattern":
			if not str(tonight.get("pattern", "")).is_empty():
				_tool_chip(parent, "die", DeepDice.pattern_name(str(tonight.pattern)), str(DeepContent.pattern(str(tonight.pattern)).get("text", "")), DeepUi.ACCENT)
		"etch":
			if not str(tonight.get("etching", "")).is_empty():
				_tool_chip(parent, "spark", DeepDice.etching_name(str(tonight.etching)), str(DeepContent.etching(str(tonight.etching)).get("text", "")), DiceIcons.face_kind_tint(str(tonight.etching)))
		"material":
			if not str(tonight.get("material", "")).is_empty():
				_tool_chip(parent, "drop", DeepDice.material_name(str(tonight.material)), str(DeepContent.material(str(tonight.material)).get("text", "")), DiceIcons.material_palette(str(tonight.material)).get("body", DeepUi.ACCENT))
		"lock_pry":
			## The gem in the lock, named and shown: yours if you pry alone.
			var gem: Dictionary = tonight.get("stone", {})
			if not gem.is_empty():
				var gem_tone: Color = DeepUi.tier_color(str(DeepStone.grade(gem).tier))
				var plate := DeepUi.panel(parent, Color(gem_tone, 0.12), Color(gem_tone, 0.7), 8, 8)
				plate.mouse_filter = Control.MOUSE_FILTER_PASS
				var gem_line := DeepUi.hbox(plate, 8)
				StoneCard.mini(gem_line, gem, 36)
				var gem_words := DeepUi.vbox(gem_line, 1)
				var gem_named := DeepUi.hbox(gem_words, 8)
				DeepUi.label(gem_named, DeepUi.skill_name(gem), 13, gem_tone)
				StoneCard.grade_marks(gem_named, gem, 10)
				DeepUi.stat(gem_words, "lock_open", "Yours, if you pry alone", Color("ffd76a"), 11)
		"collector_buy":
			var held: Dictionary = tonight.get("stone", {})
			if not held.is_empty():
				var tone: Color = DeepUi.tier_color(str(DeepStone.grade(held).tier))
				var panel := DeepUi.panel(parent, Color(tone, 0.12), Color(tone, 0.7), 8, 8)
				## Let the press through to the card it sits on.
				panel.mouse_filter = Control.MOUSE_FILTER_PASS
				var line := DeepUi.hbox(panel, 8)
				StoneCard.mini(line, held, 36)
				var words := DeepUi.vbox(line, 1)
				var named := DeepUi.hbox(words, 8)
				DeepUi.label(named, DeepUi.skill_name(held), 13, tone)
				StoneCard.grade_marks(named, held, 10)
				DeepUi.stat(words, "ore", "%d pyrite" % int(tonight.get("price", 0)), DeepUi.ORE, 11)

func _page_oddity_work(content: VBoxContainer, choice: Dictionary, unit: Dictionary, tone: Color, key: String, submit: Callable = Callable()) -> void:
	## The second page of a room's card: one piece of work picked out, the thing it is to be
	## done to set in a socket beside it, and nothing else on the screen to read.
	## `submit` takes the payload instead of it going to the room as an oddity choice (the
	## landing's well is the well card, paid for as the landing's respite).
	## Work that wants one of the party's own things is asked on the ask sheet, in the middle
	## of the screen, with the things that would do lit on the dock (docs/UI_REDO.md). A card
	## that chooses among things the room holds (a pattern, a case) stays a card here.
	var wants: String = str(choice.get("needs", ""))
	## A voucher's work done to every die asks first too, saying what it will do.
	if not wants in ["", "pattern", "offer"] or (wants.is_empty() and is_improved(choice)):
		_screen._ask.open(_ask_spec(choice, unit, tone, key, submit.is_valid()))
		_screen._light_ask()
		return
	var card: PanelContainer = _screen._slate(content, tone, 18.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box := DeepUi.vbox(card, 12)
	var title_row := DeepUi.hbox(box, 10)
	DeepUi.icon(title_row, choice_glyph(choice, key), 24, tone)
	DeepUi.title(title_row, plain_words(str(choice.get("label", choice.id))), 24, DeepUi.PAPER)
	if choice.has("text"):
		DeepUi.wrap(box, plain_words(DeepOddities.choice_text(choice, int(_screen.run.get("depth", 0)))), 14, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 560)
	DeepUi.rule(box, Color(tone, 0.4))
	var needs: String = str(choice.get("needs", ""))
	var payload_of: Callable = _picker(box, needs, unit, str(choice.id), choice.get("action", {}))
	var buttons := DeepUi.hbox(box, 12)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var id: String = str(choice.id)
	DeepUi.icon_button(buttons, "prev", "Never mind", func() -> void:
		_screen._oddity_step = ""
		_screen.show_state(_screen.run), 15, DeepUi.MUTED)
	## "Do it" only exists once there is something to do it to.
	if not payload_of.call().is_empty():
		var go := DeepUi.primary(buttons, "check", "Do it", func() -> void:
			var payload: Dictionary = payload_of.call()
			if payload.is_empty():
				return
			_screen._oddity_step = ""
			if submit.is_valid():
				submit.call(payload)
			else:
				_screen.command.emit({"kind": "oddity", "choice": id, "payload": payload}), 17, tone)
		go.custom_minimum_size.x = 200
	_screen._enter(card, 0.05)

func _ask_spec(choice: Dictionary, unit: Dictionary, tone: Color, room_key: String, well: bool) -> Dictionary:
	## What a piece of work asks for, as the ask sheet opens it: a slot for each thing, the
	## things that would do and why the rest would not, and a face, an inclusion or a sum of
	## pyrite after the slot when the work wants one.
	var needs: String = str(choice.get("needs", ""))
	var action: Dictionary = choice.get("action", {})
	var id: String = str(choice.id)
	var spec: Dictionary = {"key": ("well:" if well else "oddity:") + id, "title": plain_words(str(choice.get("label", id))),
		"text": plain_words(DeepOddities.choice_text(choice, int(_screen.run.get("depth", 0)))) if choice.has("text") else "",
		"glyph": choice_glyph(choice, room_key), "tone": tone, "confirm": "Do it", "slots": []}
	var tonight: String = _tonight_words(action)
	if not tonight.is_empty():
		spec.text = (str(spec.text) + "\n" + tonight).strip_edges()
	var refuse := func(items: Array) -> Dictionary:
		var out: Dictionary = {}
		for item in items:
			var why: String = _work_refusal(action, item)
			if not why.is_empty():
				out[str(item.get("id", ""))] = why
		return out
	var stones: Array = _screen._carried(unit)
	var dice: Array = unit.get("dice", [])
	match needs:
		"stone":
			spec.slots = [{"key": "stone_id", "kind": "stone", "label": "Which stone?", "items": stones, "refusals": refuse.call(stones)}]
		"raw_stone":
			var raw: Array = _screen._loose(unit).filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)))
			spec.slots = [{"key": "stone_id", "kind": "stone", "label": "Which raw stone?", "items": raw, "refusals": refuse.call(raw)}]
		"two_stones":
			spec.slots = [{"key": "keep_id", "kind": "stone", "label": "First stone", "items": stones, "refusals": refuse.call(stones)},
				{"key": "feed_id", "kind": "stone", "label": "Second stone", "items": stones, "refusals": refuse.call(stones)}]
		"gem_and_die":
			var gems: Array = DeepStone.rail_stones(unit) + _screen._loose(unit).filter(func(s: Dictionary) -> bool: return bool(s.get("appraised", false)))
			spec.slots = [{"key": "stone_id", "kind": "stone", "label": "Which gem turns Void?", "items": gems, "refusals": refuse.call(gems)},
				{"key": "die_id", "kind": "die", "label": "Which die goes in?", "items": dice, "refusals": refuse.call(dice)}]
		"raw_stones":
			var raw: Array = _screen._loose(unit).filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)))
			var most: int = maxi(1, int(action.get("most", 3)))
			## The Acid Bath's racks cost health a stone; a Gemcutter's better loupe reads three free.
			var acid: bool = str(action.get("kind", "")) == "acid_appraise"
			spec.slots = [{"key": "stone_ids", "kind": "stone", "label": "Up to %s" % DeepUi.plural(most, "raw stone"), "items": raw, "refusals": refuse.call(raw), "most": most, "hp": int(action.get("hp", 6)) if acid else 0,
				"counted": "in the racks" if acid else "under the loupe"}]
			## The racks are shut at a price the asker's health cannot pay (`DeepOddities.hp_refusal`).
			if acid:
				spec.hp_have = int(unit.get("hp", 0))
		"inclusion":
			var carriers: Array = stones.filter(func(s: Dictionary) -> bool: return not s.get("inclusions", []).is_empty() and (bool(s.get("appraised", false)) or bool(s.get("inclusions_revealed", false))))
			spec.slots = [{"key": "stone_id", "kind": "stone", "label": "Which stone?", "items": carriers, "refusals": refuse.call(carriers)}]
			spec.inclusions = {"key": "inclusion", "of": "stone_id"}
		"die", "die_face":
			var kind: String = str(action.get("kind", ""))
			var refused: Dictionary = refuse.call(dice)
			var set_for: Dictionary = _screen.run.get("chamber", {}).get("offer", {})
			if kind == "pattern" and not str(set_for.get("pattern", "")).is_empty():
				## Only the dice the anvil could actually stamp tonight; the rest are refused
				## rather than left out, so a dimmed die says why on its plate.
				for d in dice:
					if not DeepDice.pattern_allows(str(set_for.pattern), str(d.get("shape", "D6"))):
						refused[str(d.get("id", ""))] = "it is the wrong size for this pattern"
			spec.slots = [{"key": "die_id", "kind": "die", "label": "Which die?", "items": dice, "refusals": refused}]
			if needs == "die_face":
				spec.faces = {"key": "face", "of": "die_id", "blanks": true, "lowering": kind == "lower_face", "label": "Which face?"}
		"rail_gem":
			## A rest stop's cloth (review card B1): one gem set in a socket, polished for the run.
			var set_gems: Array = unit.get("rail", []).filter(func(g: Variant) -> bool: return g is Dictionary)
			spec.slots = [{"key": "stone_id", "kind": "stone", "label": "Which gem?", "items": set_gems, "refusals": refuse.call(set_gems)}]
			spec.confirm = "Polish it"
			spec.confirm_glyph = "buff_wheel"
		"chisel":
			## The carver's chisel (review card M3): the die in the slot (the one last cut, else
			## the first), a switch for which way a cut goes, and each face clicked is cut at once.
			## The wear over the faces says how likely the next cut is to be the chisel's last.
			var holding: Dictionary = _screen.run.get("chamber", {}).get("tries", {}).get(_screen.local_id, {})
			var cuts: Array = holding.get("cuts", []) if bool(holding.get("chisel", false)) else []
			var last: Dictionary = cuts.back() if not cuts.is_empty() else {}
			var first: String = str(last.get("die_id", str(dice[0].get("id", "")) if not dice.is_empty() else ""))
			## The phone's room is short: the die's own capsule names it, and the wear says the rest.
			spec.slots = [{"key": "die_id", "kind": "die", "label": "" if DeepUi.phone else "Which die?", "items": dice, "refusals": refuse.call(dice), "pick": first}]
			spec.faces = {"key": "face", "of": "die_id", "blanks": true, "label": ""}
			var odds: Array = []
			for cut in range(DeepOddities.chisel_most(action)):
				odds.append(DeepOddities.chisel_odds(action, cut))
			spec.chisel = {"cuts": cuts.size(), "odds": odds, "most": DeepOddities.chisel_most(action), "last": last}
			spec.title = "The steel chisel" if is_improved(choice) else "The chisel"
			var sure: int = DeepOddities.chisel_sure(action)
			spec.text = "" if DeepUi.phone else "Each face you click is cut at once, and the chisel may break after any cut." + ((" Its first %d cuts are sure." % sure) if sure > 0 else "")
		"die_faces":
			## A Smith's Voucher's carver (docs/DEEP_START.md §4): up to `most` faces, of one die
			## or several, picked on the faces of whichever die is in the slot.
			var lowering: bool = str(action.get("kind", "")) == "lower_face"
			var most: int = maxi(1, int(choice.get("most", action.get("faces", 3))))
			spec.slots = [{"key": "die_id", "kind": "die", "label": "Which die?", "items": dice, "refusals": refuse.call(dice)}]
			spec.faces = {"key": "faces", "of": "die_id", "blanks": true, "lowering": lowering, "most": most,
				"label": "Which faces? Up to %d, on one die or several" % most}
			spec.build = func(_picks: Dictionary, extras: Dictionary) -> Dictionary:
				var chosen: Array = extras.get("faces", []) if extras.get("faces", []) is Array else []
				if chosen.is_empty():
					return {}
				return {"picks": chosen.map(func(entry: Dictionary) -> Dictionary: return {"die_id": str(entry.get("die_id", "")), "face": int(entry.get("face", 0))})}
		"":
			## A Smith's Voucher's work done to every die at once: nothing to choose, so the ask
			## only says what will happen, and its button does it.
			if is_improved(choice):
				spec.ready = true
				spec.text = (str(spec.text) + "\n" + _every_die_words(action, unit)).strip_edges()
				## The dice it goes on, lit on the dock while the ask is up (`_light_ask`).
				spec.dice_changed = dice_changed(choice, unit)
		"ore":
			## How much goes down the well: anything from the least it takes to the most it
			## takes, or to all you carry.
			var carried: int = int(unit.get("ore", 0))
			var most: int = mini(carried, DeepDescent.WISH_MOST)
			if most < DeepDescent.WISH_LEAST:
				spec.blocked = "You carry %d pyrite: the well wants %d at least." % [carried, DeepDescent.WISH_LEAST]
			else:
				spec.slider = {"key": "ore", "min": DeepDescent.WISH_LEAST, "max": most, "value": DeepDescent.WISH_LEAST, "unit": "pyrite",
					"hint": "The more you throw, the better what tends to come back, up to a perfect gem or a great opal. The first coins count the most.",
					## What this much most likely brings back up, as the slider moves (the owner's
					## note on review card N8, December 6, 2026: several prizes, not only a heal).
					"preview": _well_preview}
	if str(action.get("kind", "")) == "collector_sell":
		## What she pays for the stone picked, on the sheet's key (DeepOddities: its value times
		## her multiple), so the price is read before the stone is gone (December 5, 2026).
		spec.pays = func(picks: Dictionary) -> int:
			var picked: Dictionary = DeepOddities.find_stone(unit, str(picks.get("stone_id", "")))
			return DeepStone.value(picked) * int(action.get("mult", 3)) if not picked.is_empty() else 0
	if str(action.get("kind", "")) in ["wishing_well", "trade_up", "collector_sell"] and bool(_screen.run.get("marks_lent", false)):
		## A gem the rail brought from home, given up here, is gone from the Vault too (the
		## altar says the same): said under the slot as soon as one is picked, not after.
		spec.warn = func(picks: Dictionary) -> String:
			var picked: Dictionary = DeepOddities.find_stone(unit, str(picks.get("stone_id", "")))
			return "A gem your rail brought from home: your Vault loses it for good." if not picked.is_empty() and DeepDescent.is_lent(_screen.run, picked) else ""
	return spec

func _tonight_words(action: Dictionary) -> String:
	## The one pattern, etching or material a room is set up with tonight, in a line. A blind
	## dip has none of them until the die is already in.
	if bool(action.get("random", false)):
		return ""
	var tonight: Dictionary = _screen.run.get("chamber", {}).get("offer", {})
	match str(action.get("kind", "")):
		"pattern":
			if not str(tonight.get("pattern", "")).is_empty():
				return "The anvil is set for %s. %s" % [DeepDice.pattern_name(str(tonight.pattern)), str(DeepContent.pattern(str(tonight.pattern)).get("text", ""))]
		"etch":
			if not str(tonight.get("etching", "")).is_empty():
				return "The needles are set for %s. %s" % [DeepDice.etching_name(str(tonight.etching)), str(DeepContent.etching(str(tonight.etching)).get("text", ""))]
		"material":
			if not str(tonight.get("material", "")).is_empty():
				return "The vat holds %s. %s" % [DeepDice.material_name(str(tonight.material)), str(DeepContent.material(str(tonight.material)).get("text", ""))]
	return ""

## How long an upgraded bench shows its plain work before the better work replaces it.
const BENCH_BEAT: float = 1.1

static func is_improved(choice: Dictionary) -> bool:
	## A piece of work shown in its better version (DeepDescent.room_choices flags it `improved:
	## true`; on the card itself `improved` is the better version's own block).
	var flag: Variant = choice.get("improved", false)
	return flag is bool and bool(flag)

func _bench_key() -> String:
	## This visit to this bench: the run, the depth and the card.
	return "%s|%d|%s" % [str(_screen.run.get("run_id", "")), int(_screen.run.get("depth", 0)), str(_screen.run.get("chamber", {}).get("oddity", ""))]

func bench_upgrade() -> String:
	## Why this player's bench does the better work: "voucher" (one spent on walking in),
	## "luck" (a lucky room, for the whole party) or "" (DeepDescent.bench_upgrade).
	return DeepDescent.bench_upgrade(_screen.run, _screen.local_id)

static func plain_words(text: String) -> String:
	## Words as read anywhere but an upgraded card: the **marks** round the better words gone.
	return DeepContent.plain(text)

func _marked_text(parent: Node, text: String, size: int, color: Color, width: float) -> Control:
	## A piece of work's words, its **marked** words (what the upgrade makes better) bold in the
	## upgrade's gold, the marks themselves never shown. Words with no marks are a plain line.
	if not text.contains("**"):
		return DeepUi.wrap(parent, text, size, color, HORIZONTAL_ALIGNMENT_LEFT, width)
	var rtl := RichTextLabel.new()
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.mouse_filter = Control.MOUSE_FILTER_PASS
	rtl.custom_minimum_size.x = width
	rtl.name = "MarkedText"
	DeepUi.set_text_size(rtl, size)
	rtl.push_color(color)
	var parts: PackedStringArray = text.split("**")
	for at in range(parts.size()):
		if at % 2 == 1:
			rtl.push_font(DeepUi.bold_font())
			rtl.push_color(_screen.DEEP_TONE.lightened(0.15))
			rtl.add_text(parts[at])
			rtl.pop()
			rtl.pop()
		else:
			rtl.add_text(parts[at])
	rtl.pop_all()
	parent.add_child(rtl)
	return rtl

func _corner_badge(card: PanelContainer, make: Callable) -> Control:
	## A badge on a card's top right corner, over its border, the way a creature's Block pill sits
	## on its tag (creature_tag.gd `_relayout`): it takes no room on the card, so it moves nothing
	## there. Held by a bare Control the card lays over its content; `make` builds the badge
	## into it, and the badge is placed by hand.
	var corner := Control.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.name = "Corner"
	card.add_child(corner)
	var badge: Control = make.call(corner)
	corner.set_meta("badge", badge)
	## A method, not a lambda: a page drawn again in the same frame frees the card before a
	## deferred call lands, and a lambda's captures error when they are gone.
	corner.resized.connect(_place_corner.bind(corner))
	_place_corner.call_deferred(corner)
	return badge

func _place_corner(corner: Variant) -> void:
	## The badge `_corner_badge` hung on a card: on its top right corner, half over its border.
	if not is_instance_valid(corner) or not (corner as Control).is_inside_tree():
		return
	var holder: Control = corner
	var badge: Variant = holder.get_meta("badge", null)
	var card: Control = holder.get_parent() as Control
	if not is_instance_valid(badge) or card == null:
		return
	var style: StyleBox = card.get_theme_stylebox("panel")
	(badge as Control).reset_size()
	(badge as Control).position = Vector2(holder.size.x + style.get_margin(SIDE_RIGHT) - (badge as Control).size.x - 10.0, - style.get_margin(SIDE_TOP) - (badge as Control).size.y * 0.5 - 2.0)

func _upgraded_pill(card: PanelContainer) -> void:
	## "Upgraded" on the card's corner, padded as the round-4 Voucher pill was (DeepUi.pill: the
	## owner, November 6, 2026), its fill made solid so the border it sits on does not show
	## through the words.
	_corner_badge(card, func(holder: Control) -> Control:
		var pill := DeepUi.pill(holder, "spark", "Upgraded", _screen.DEEP_TONE, 12,
			"A good day at the bench: everyone gets the better work, free." if bench_upgrade() == "luck" else "Your Smith's Voucher: the better work, for this visit.")
		pill.name = "UpgradedBadge"
		var style: StyleBox = pill.get_theme_stylebox("panel")
		if style is StyleBoxFlat:
			(style as StyleBoxFlat).bg_color = DeepUi.LEDGER_FILL.lerp(_screen.DEEP_TONE, 0.14)
			## Outlined in the card's own gold, as wide as the card's border (round 7): the
			## pill's own outline was mixed down into the dark and read faint beside it.
			(style as StyleBoxFlat).border_color = _screen.DEEP_TONE
			(style as StyleBoxFlat).set_border_width_all(2)
		return pill)

func _reveal_bench(key: String) -> void:
	## The beat is up: a sparkle sweeps the plain work, and halfway across it the better work
	## stands in its place.
	if str(_screen._bench_revealed.get(key, "")) != "pending":
		return
	if key != _bench_key() or str(_screen.run.get("phase", "")) != "chamber" or not _screen.is_inside_tree():
		_screen._bench_revealed[key] = "done"
		return
	var row: Node = _screen._page_holder.find_child("BenchRow", true, false) if is_instance_valid(_screen._page_holder) else null
	DeepAudio.play("gleam", {"volume": 0.9})
	if row is Control and (row as Control).is_visible_in_tree():
		var rect: Rect2 = (row as Control).get_global_rect().grow(16.0)
		var sweep := SparkleSweep.new(_screen.DEEP_TONE)
		sweep.name = "BenchSweep"
		sweep.position = rect.position - _screen.global_position
		sweep.size = rect.size
		_screen.add_child(sweep)
	_screen._later(SparkleSweep.TURN, func() -> void:
		_screen._bench_revealed[key] = "done"
		if key != _bench_key():
			return
		_screen.show_state(_screen.run)
		var fresh: Node = _screen._page_holder.find_child("BenchRow", true, false) if is_instance_valid(_screen._page_holder) else null
		if fresh != null and not _screen._headless:
			for card in fresh.get_children():
				if card is Control and bool(card.get_meta("improved", false)):
					DeepUi.pop_in(card as Control, 0.0, 0.9, 0.3))

func _every_die_words(action: Dictionary, unit: Dictionary) -> String:
	## What a voucher's work done to every die will do to this player's dice, in a line.
	var dice: Array = unit.get("dice", [])
	var tonight: Dictionary = _screen.run.get("chamber", {}).get("offer", {})
	match str(action.get("kind", "")):
		"pattern":
			var pattern: String = str(tonight.get("pattern", ""))
			var able: int = dice.filter(func(d: Dictionary) -> bool: return DeepDice.pattern_allows(pattern, str(d.get("shape", "D6")))).size()
			if able == 0:
				return "None of your dice is a size this pattern fits."
			if able == dice.size():
				return "It goes on all %s you carry." % DeepUi.plural(dice.size(), "die", "dice")
			return "It goes on %d of your %s; the rest are the wrong size for it." % [able, DeepUi.plural(dice.size(), "die", "dice")]
		"etch":
			return "It goes on the highest face of each of your %s." % DeepUi.plural(dice.size(), "die", "dice")
	return ""

func dice_changed(choice: Dictionary, unit: Dictionary) -> Array:
	## The ids of the dice a piece of work could change, lit on the dock while it is pointed at
	## (December 9, 2026): every die it could be done to when one is picked (the smith's hammer
	## and file, the anvil's stamp, the carver's chisel and needle, the vat, the Hollow's mouth),
	## every die it goes on when it is done to all of them at once (a voucher's stamp, its etch).
	## [] for work on no die.
	var action: Dictionary = choice.get("action", {})
	var needs: String = str(choice.get("needs", ""))
	var dice: Array = unit.get("dice", [])
	var pattern: String = str(_screen.run.get("chamber", {}).get("offer", {}).get("pattern", ""))
	var out: Array = []
	if needs in ["die", "die_face", "die_faces", "chisel", "gem_and_die"]:
		for die in dice:
			if not _work_refusal(action, die).is_empty():
				continue
			if str(action.get("kind", "")) == "pattern" and not pattern.is_empty() and not DeepDice.pattern_allows(pattern, str(die.get("shape", "D6"))):
				continue
			out.append(str(die.get("id", "")))
	elif needs.is_empty() and is_improved(choice):
		match str(action.get("kind", "")):
			"pattern":
				out = dice.filter(func(d: Dictionary) -> bool: return not pattern.is_empty() and DeepDice.pattern_allows(pattern, str(d.get("shape", "D6")))).map(func(d: Dictionary) -> String: return str(d.get("id", "")))
			"etch":
				out = dice.map(func(d: Dictionary) -> String: return str(d.get("id", "")))
	return out

func _every_die_refused(choice: Dictionary, unit: Dictionary) -> String:
	## Why a voucher's every-die stamp could not be done at all ("" when it could).
	var action: Dictionary = choice.get("action", {})
	if not is_improved(choice) or not str(choice.get("needs", "")).is_empty() or str(action.get("kind", "")) != "pattern":
		return ""
	var pattern: String = str(_screen.run.get("chamber", {}).get("offer", {}).get("pattern", ""))
	if pattern.is_empty():
		return ""
	var able: bool = unit.get("dice", []).any(func(d: Dictionary) -> bool: return DeepDice.pattern_allows(pattern, str(d.get("shape", "D6"))))
	return "" if able else "None of your dice is a size this pattern fits."

func _reworked(result: Dictionary) -> Dictionary:
	## A room's result as a stone on the ladder: the stone as it was, which ladder, the rung it
	## lands on and whether it broke. Empty when nothing's Cut or Clarity was worked on.
	if result.get("broke", null) is Dictionary and result.broke.get("stone", null) is Dictionary:
		var lost: Dictionary = result.broke.stone
		var broken_field: String = str(result.broke.get("field", "cut"))
		return {"stone": lost, "field": broken_field, "now": int(lost.get(broken_field, 0)), "broke": true}
	var verdict: Dictionary = result.get("verdict", {}) if result.get("verdict", null) is Dictionary else {}
	var changed: Array = result.get("changed", [])
	if verdict.is_empty() or changed.is_empty() or not str(verdict.get("field", "")) in ["cut", "clarity"]:
		return {}
	var field: String = str(verdict.field)
	var before: Dictionary = (changed[0] as Dictionary).duplicate(true)
	before[field] = int(verdict.get("was", before.get(field, 0)))
	return {"stone": before, "field": field, "now": int(verdict.get("now", 0)), "broke": false}

func _rework_reveal(parent: Node, reworked: Dictionary) -> Control:
	## The stone worked on its ladder (Rework): heat or sparks, a beat, then the rung it lands
	## on. A tap or a click on it lands it at once.
	var card: PanelContainer = _screen._slate(parent, DeepUi.BAD if bool(reworked.broke) else DeepUi.ACCENT, 14.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	## On the phone the stone stands beside its ladder: the page has width to spare, not height.
	var ladder := Rework.new(reworked.stone, str(reworked.field), DeepUi.pt(56) if DeepUi.phone else 96.0, DeepUi.phone)
	card.add_child(ladder)
	_screen._enter(card, 0.08)
	if _screen._fresh and not _screen._headless:
		_screen.get_tree().create_timer(0.35).timeout.connect(func() -> void:
			if is_instance_valid(ladder):
				ladder.play(int(reworked.now), bool(reworked.broke)))
	else:
		ladder.settle(int(reworked.now), bool(reworked.broke))
	return ladder

func _verdict_stamp(parent: Node, verdict: Dictionary) -> void:
	## Better or worse, said out loud. A wheel or an oven never gives back what it took, so
	## there is always a verdict to read, and the room should make something of it.
	var better: int = int(verdict.get("better", 0))
	var field: String = str(verdict.get("field", "cut"))
	var was: String = DeepContent.cut_name(int(verdict.get("was", 0))) if field == "cut" else DeepContent.clarity_name(int(verdict.get("was", 0)))
	var now: String = DeepContent.cut_name(int(verdict.get("now", 0))) if field == "cut" else DeepContent.clarity_name(int(verdict.get("now", 0)))
	var tone: Color = DeepUi.GOOD if better > 0 else (DeepUi.BAD if better < 0 else DeepUi.MUTED)
	var word: String = "Better" if better > 0 else ("Worse" if better < 0 else "Changed")
	var card: PanelContainer = _screen._slate(parent, tone, 14.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var line := DeepUi.hbox(card, 14)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	DeepUi.stat(line, "cut" if field == "cut" else "clarity", was, DeepUi.DIM, 20)
	DeepUi.icon(line, "next", 22, tone)
	DeepUi.stat(line, "cut" if field == "cut" else "clarity", now, tone, 26)
	DeepUi.title(line, word, 24, tone)
	_screen._enter(card, 0.08)
	if _screen._fresh and not _screen._headless:
		DeepUi.pulse(card, 1.14, 0.5)
		DeepAudio.play("stone_found" if better > 0 else ("salvage_lose" if better < 0 else "ui_toggle"), {"volume": 0.8})
		var at := func() -> void:
			if is_instance_valid(card):
				DeepUi.burst(card, card.size * 0.5, tone, 16 + 26 * absi(better), 200.0 + 140.0 * float(absi(better)), 0.8, 5.0)
		_screen.get_tree().create_timer(0.25).timeout.connect(at)

func _tumble_stamp(parent: Node, tumbled: Dictionary) -> void:
	## The Tumbler's skill that went in, greyed, beside the one that came out, so the change
	## reads at a glance: the page used to show only the new card.
	var was: String = str(tumbled.get("from", ""))
	var now: String = str(tumbled.get("to", ""))
	var tone: Color = DeepUi.color(str(DeepContent.skill(now).get("color", "WHITE")))
	var card: PanelContainer = _screen._slate(parent, tone, 14.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var line := DeepUi.hbox(card, 12)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	DeepUi.icon(line, GemIcons.emblem(was), 30, DeepUi.DIM)
	DeepUi.label(line, str(DeepContent.skill(was).get("name", was)), 20, DeepUi.DIM)
	DeepUi.icon(line, "next", 22, tone)
	DeepUi.icon(line, GemIcons.emblem(now), 36, tone)
	DeepUi.title(line, str(DeepContent.skill(now).get("name", now)), 26, tone.lightened(0.2))
	_screen._enter(card, 0.08)
	if _screen._fresh and not _screen._headless:
		DeepUi.pulse(card, 1.12, 0.5)

func _page_well(content: VBoxContainer) -> void:
	## What the well sent back. First the room is left alone for a breath: the water takes
	## what went in, the light under it gathers, and only then does it answer and the page
	## rise over it, as loud as the rung deserves. Nothing moves on until the player says so.
	var well: Dictionary = _screen._hold.get("well", {})
	var made: Array = _screen._hold.get("made", [])
	var tier: int = _screen._well_loudness(well)
	var tone: Color = WELL_TONES[tier]
	var kind: String = str(well.get("kind", ""))
	var head := DeepUi.vbox(content, int(DeepUi.pt(2)) if DeepUi.phone else 6)
	## "The well answers" on a strip, then the answer as a banner: its headline on a field of
	## the rung's color, as loud as the rung, the well's mark in the diamond.
	var kicker := DeepUi.facet_strip(head, "The well answers", 13 if DeepUi.phone else 15, tone.lightened(0.3))
	kicker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	## Judged against what went down it, never the rung's own name: "A good stone" sat over a
	## tiny one, and "A hundred pyrite" after a throw of 157 read as a win.
	## The phone's headline and answer are held to its screen: a stone's full name at the loudest
	## rung ran wide, and the answer under it tall (November 10, 2026). Both wrap.
	## The two waters that leave more health behind wear the health mark (December 7, 2026).
	var more_hp: int = int(well.get("max_hp", 0))
	var banner: PanelContainer = _screen._head_plate(head, ("heart_plus" if more_hp > 0 else "heart") if kind == "heal" else ("ore" if kind == "ore" else "drop"), tone, DeepOddities.well_headline(well, made),
		(22 + 2 * tier) if DeepUi.phone else 34 + 6 * tier, 64.0 + 8.0 * tier)
	## Its diamond is where the sparks fly from as it answers.
	var medal: Control = banner.get_meta("mark", banner)
	var named: Label = banner.find_child("Title", true, false) as Label
	var headline_most: float = DeepUi.pt(520) if DeepUi.phone else 1000.0
	if named != null and named.get_combined_minimum_size().x > headline_most - 140.0:
		named.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		named.custom_minimum_size.x = headline_most - 140.0
	_screen._line_plate(head, str(_screen._hold.get("message", "")), 13 if DeepUi.phone else 17, DeepUi.pt(480) if DeepUi.phone else 720.0)
	var counted: String = _well_counted(well)
	if not counted.is_empty():
		DeepUi.label(head, counted, 12, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var suspense: float = WELL_SUSPENSE if _screen._fresh and not _screen._headless else 0.0
	var rewards: Dictionary = {"stones": made, "ore": int(well.get("ore", 0))}
	if not made.is_empty() or int(well.get("ore", 0)) > 0:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _screen._pan(tone, 16.0, 0.05))
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(card)
		_screen._reward_row(DeepUi.vbox(card, 10), rewards, suspense + 0.45)
	elif kind == "heal":
		## "+22 health · +5 max HP": the wounds closed, then what stays for the run. With no
		## wounds to close, the max HP alone.
		var gains: Array = []
		if int(well.get("healed", 0)) > 0 or more_hp <= 0:
			gains.append("+%d health" % int(well.get("healed", 0)))
		if more_hp > 0:
			gains.append("+%d max HP" % more_hp)
		DeepUi.stat(content, "heart_plus" if more_hp > 0 else "heart", " · ".join(gains), DeepUi.GOOD, 22).alignment = BoxContainer.ALIGNMENT_CENTER
	## A read stone the well sent back is offered to the rail beside Take it, as every read stone
	## that becomes yours down the mine is (`DescentScreen.set_keys`; December 9, 2026).
	var foot := DeepUi.hbox(content, int(DeepUi.pt(8)) if DeepUi.phone else 14)
	foot.name = "WellFoot"
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	var setters: HBoxContainer = _screen.set_keys(foot, made, true)
	var go: Button = _screen.way_on_key(foot, setters)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.custom_minimum_size.x = DeepUi.pt(150) if DeepUi.phone else 240.0
	if suspense <= 0.0:
		if _screen._fresh:
			_well_answer(tier)
		return
	## Its keys wait for the answer with Take it.
	var waiting: Array = setters.get_children().filter(func(key: Node) -> bool: return key is Button and not (key as Button).disabled)
	for key in waiting:
		(key as Button).disabled = true
	## The breath before: the page and the scrim wait, and a line over the room says only
	## that something is coming.
	_screen._scrim.visible = false
	content.modulate.a = 0.0
	go.disabled = true
	var stir := DeepUi.label(_screen._page_holder, "Something stirs in the water…", 22, tone.lightened(0.45), HORIZONTAL_ALIGNMENT_CENTER)
	stir.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 140)
	stir.grow_horizontal = Control.GROW_DIRECTION_BOTH
	stir.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	stir.add_theme_constant_override("outline_size", 8)
	stir.modulate.a = 0.0
	DeepAudio.play("oddity", {"volume": 0.7})
	var build := stir.create_tween()
	build.tween_property(stir, "modulate:a", 1.0, 0.4)
	for beat in range(3):
		build.tween_callback(func() -> void: DeepAudio.play("tally", {"volume": 0.5 + 0.12 * float(beat)}))
		build.tween_interval((WELL_SUSPENSE - 0.6) / 3.0)
	build.tween_property(stir, "modulate:a", 0.0, 0.2)
	var reveal := content.create_tween()
	reveal.tween_interval(suspense)
	reveal.tween_callback(func() -> void:
		_screen._scrim.visible = true
		_screen._scrim.modulate.a = 0.0
		_screen._scrim.create_tween().tween_property(_screen._scrim, "modulate:a", 1.0, 0.35)
		_well_answer(tier)
		DeepUi.pulse(banner, 1.12 + 0.05 * float(tier), 0.6)
		for wave in range(tier + 1):
			_screen.get_tree().create_timer(0.1 + 0.2 * float(wave)).timeout.connect(func() -> void:
				if is_instance_valid(medal):
					DeepUi.burst(medal, medal.size * 0.5, tone.lightened(0.1 * float(wave)), 16 + 22 * tier, 200.0 + 110.0 * float(tier), 0.8 + 0.15 * float(tier), 4.0 + float(tier)))
		if tier >= 3:
			DeepUi.shake(_screen, 4.0 + 3.0 * float(tier - 3), 0.35)
		if tier >= 4:
			for color in ["RED", "BLUE", "GREEN", "VIOLET", "GOLD", "WHITE"]:
				DeepUi.burst(medal, medal.size * 0.5, DeepUi.color(color), 20, 420.0, 1.3, 7.0))
	reveal.tween_property(content, "modulate:a", 1.0, 0.35)
	reveal.tween_interval(0.5)
	reveal.tween_callback(func() -> void:
		go.disabled = false
		for key in waiting:
			if is_instance_valid(key):
				(key as Button).disabled = false)

static func _well_counted(well: Dictionary) -> String:
	## What the well counted the throw at, when that is news: a stone's worth in pyrite, or
	## pyrite a Bright Well made more of. Pyrite counted at its face is already said in the
	## line above ("157 pyrite goes down into the dark"), so it is not said twice.
	var worth: int = int(well.get("worth", 0))
	var spent: int = int(well.get("spent", 0))
	if spent > 0 and worth == spent:
		return ""
	return "The well counted it as %d pyrite" % worth

func _well_answer(tier: int) -> void:
	## The well has said it in light already, its bucket breaking over the rim (see
	## WishingWell.draw_up, started when the wish was made); the screen says it in sound.
	if str(_screen._hold.get("well", {}).get("kind", "")) == "heal":
		DeepAudio.play("heal", {"volume": 0.9})
	DeepAudio.play(WELL_VOICES[tier], {"volume": 0.65 + 0.08 * float(tier)})
	if tier >= 3:
		DeepAudio.play("victory", {"volume": 0.5 + 0.1 * float(tier)})

func _well_stamp(parent: Node, well: Dictionary, made: Array = []) -> void:
	## The rung the well landed on, with as much noise as it is worth. The top of its ladder
	## should feel like a jackpot and the bottom like a wet plop, and this is where that is
	## said: the sparks, the sound and the size of the words all read off the same number.
	var tier: int = _screen._well_loudness(well)
	var tone: Color = [DeepUi.DIM, DeepUi.INFO, DeepUi.GOOD, DeepUi.ACCENT, DeepUi.ORE][tier]
	var card: PanelContainer = _screen._slate(parent, tone, 14.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box := DeepUi.vbox(card, 4)
	DeepUi.title(box, DeepOddities.well_headline(well, made), 22 + 6 * tier, tone.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER)
	var counted: String = _well_counted(well)
	if not counted.is_empty():
		DeepUi.label(box, counted, 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_screen._enter(card, 0.1)
	if not _screen._fresh or _screen._headless:
		return
	DeepUi.pulse(card, 1.1 + 0.05 * float(tier), 0.5)
	DeepAudio.play(["ui_toggle", "stone_found", "stone_found", "victory", "victory"][tier], {"volume": 0.6 + 0.09 * float(tier)})
	for wave in range(tier + 1):
		var at := func() -> void:
			if is_instance_valid(card):
				DeepUi.burst(card, card.size * Vector2(0.5, 0.6), tone, 12 + 24 * tier, 180.0 + 110.0 * float(tier), 0.7 + 0.15 * float(tier), 4.0 + float(tier))
		_screen.get_tree().create_timer(0.2 + 0.16 * float(wave)).timeout.connect(at)

func _racks(parent: Node, choice_id: String, raw: Array, most: int, hp: int) -> Array:
	## The acid bath's racks: three sockets, and every raw stone you carry laid out under
	## them. Clicking a stone drops it in the first empty rack; clicking a full rack takes
	## it back out. Nothing is spent until the whole set is sent down.
	var key: String = _slot_key(choice_id, "racks")
	var set_ids: Array = []
	for id in _screen._choice_picks.get(key, []):
		if set_ids.size() < most and raw.any(func(st: Dictionary) -> bool: return str(st.get("id", "")) == str(id)):
			set_ids.append(str(id))
	_screen._choice_picks[key] = set_ids
	var sockets := DeepUi.hbox(parent, 10)
	sockets.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot in range(most):
		var filled: bool = slot < set_ids.size()
		var socket := PanelContainer.new()
		socket.custom_minimum_size = Vector2(86, 86)
		sockets.add_child(socket)
		socket.add_theme_stylebox_override("panel", DeepUi.raised(Color(DeepUi.ACCENT, 0.2) if filled else Color(DeepUi.SLATE, 0.8),
			Color(DeepUi.ACCENT, 0.9) if filled else Color(DeepUi.LINE, 0.8), 12, 8, 0.3))
		if not filled:
			var empty := DeepUi.center(socket)
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			DeepUi.icon(empty, "drop", 26, DeepUi.DIM)
			continue
		var held: Dictionary = raw.filter(func(st: Dictionary) -> bool: return str(st.get("id", "")) == str(set_ids[slot]))[0]
		var holder := DeepUi.center(socket)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var picture: Control = Thumbs.GemThumb.new(held, 62)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(picture)
		socket.tooltip_text = "%s · click to take it back out" % DeepStone.raw_name(held)
		socket.mouse_filter = Control.MOUSE_FILTER_STOP
		socket.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var taken: String = str(set_ids[slot])
		socket.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				DeepAudio.play("ui_toggle", {"volume": 0.7})
				var kept: Array = _screen._choice_picks.get(key, []).duplicate()
				kept.erase(taken)
				_screen._choice_picks[key] = kept
				_screen.show_state(_screen.run)
				socket.accept_event())
	DeepUi.label(parent, "%d in the racks · %d health" % [set_ids.size(), set_ids.size() * hp],
		13, DeepUi.BAD if set_ids.size() > 0 else DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if raw.is_empty():
		DeepUi.stat(parent, "cross_out", "You carry nothing still in its rock.", DeepUi.DIM, 12)
		return set_ids
	DeepUi.label(parent, "Your raw stones", 12, DeepUi.MUTED)
	var shelf := HFlowContainer.new()
	shelf.add_theme_constant_override("h_separation", 6)
	shelf.add_theme_constant_override("v_separation", 6)
	shelf.alignment = FlowContainer.ALIGNMENT_CENTER
	parent.add_child(shelf)
	for stone in raw.slice(0, RACK_SHELF):
		var id: String = str(stone.get("id", ""))
		var chosen: bool = set_ids.has(id)
		var card := PanelContainer.new()
		shelf.add_child(card)
		_mark(card, chosen, DeepUi.ACCENT)
		card.tooltip_text = DeepStone.raw_name(stone)
		if chosen or set_ids.size() >= most:
			card.modulate = Color(0.55, 0.55, 0.6, 0.55)
		var frame := DeepUi.center(card)
		frame.custom_minimum_size = Vector2(52, 52)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var thumb: Control = Thumbs.GemThumb.new(stone, 46)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(thumb)
		if chosen or set_ids.size() >= most:
			continue
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				DeepAudio.play("ui_toggle", {"volume": 0.7})
				var kept: Array = _screen._choice_picks.get(key, []).duplicate()
				kept.append(id)
				_screen._choice_picks[key] = kept
				_screen.show_state(_screen.run)
				card.accept_event())
	if raw.size() > RACK_SHELF:
		DeepUi.label(parent, "and %d more in your haul." % (raw.size() - RACK_SHELF), 11, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	return set_ids

func _fire_on(unit: Dictionary, kind: String) -> Array:
	## Every gem this player has to hand that fires on this pattern. A stone nobody has read
	## is not counted: its skill is not known yet, and the shrine should not leak it.
	if kind.is_empty():
		return []
	return _screen._carried(unit).filter(func(st: Dictionary) -> bool:
		return bool(st.get("appraised", false)) and str(DeepStone.skill_of(st).get("trigger", {}).get("kind", "")) == kind)

func _shrine_patterns(unit: Dictionary) -> Array:
	## The three the shrine offers: the patterns your own gems fire on, the commonest first.
	## A pattern nothing of yours reads would be a carat thrown into a hole, so it is only
	## padded out with the plain ones when you carry fewer than three kinds.
	var counted: Dictionary = {}
	for stone in _screen._carried(unit):
		if not bool(stone.get("appraised", false)):
			continue
		var kind: String = str(DeepStone.skill_of(stone).get("trigger", {}).get("kind", ""))
		if kind.is_empty() or kind == "always" or kind == "resonance":
			continue
		counted[kind] = int(counted.get(kind, 0)) + 1
	var kinds: Array = counted.keys()
	kinds.sort()
	kinds.sort_custom(func(a: String, b: String) -> bool: return int(counted[a]) > int(counted[b]))
	for fallback in ["pair", "two_pair", "triple", "straight", "odd", "even"]:
		if kinds.size() >= SHRINE_OFFERS:
			break
		if not kinds.has(fallback):
			kinds.append(fallback)
	return kinds.slice(0, SHRINE_OFFERS)

func _picker_empty(needs: String, unit: Dictionary, action: Dictionary = {}) -> bool:
	## Whether there is nothing this piece of work could be done to at all. The rules' own
	## test (DeepOddities.nothing_to_work), so the draw that puts back a card nobody could use
	## and the card greyed out here never disagree.
	if needs == "gem_and_die":
		## The Hollow's least dice are on its card, whichever action was handed in.
		for choice in DeepContent.oddity(str(_screen.run.get("chamber", {}).get("oddity", ""))).get("choices", []):
			if str(choice.get("needs", "")) == needs:
				action = choice.get("action", {})
	return DeepOddities.nothing_to_work(needs, action, unit, _screen.run.get("chamber", {}).get("offer", {}))

# --- the Facet look: this screen's own pieces ---------------------------------------------------

func _slot_key(choice_id: String, slot: String) -> String:
	return "%s|%s|%s" % [str(_screen.run.get("chamber", {}).get("oddity", "")), choice_id, slot]

func _remembered(key: String, options: Array, prefer_last: bool = false) -> String:
	## What this slot holds: what was chosen if it is still on offer, else one end of the row.
	var ids: Array = options.map(func(o: Variant) -> String: return str(o.id) if o is Dictionary else str(o))
	var held: String = str(_screen._choice_picks.get(key, ""))
	if ids.has(held):
		return held
	if ids.is_empty():
		return ""
	return str(ids[ids.size() - 1]) if prefer_last else str(ids[0])

func _mark(control: Control, chosen: bool, tone: Color) -> void:
	## A thing in a row of things to click: lit when it is the one.
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if control is PanelContainer:
		(control as PanelContainer).add_theme_stylebox_override("panel", DeepUi.raised(Color(tone, 0.22) if chosen else Color(DeepUi.SLATE, 0.85),
			Color(tone, 0.95) if chosen else Color(DeepUi.LINE, 0.8), 10, 6, 0.3))
	DeepUi.juice(control, 1.06)

func _tool_chip(row: Node, icon: String, name: String, text: String, tone: Color) -> void:
	## What the room is set for tonight, said once above the dice: there is nothing to choose
	## here, so it is told rather than offered.
	var panel := DeepUi.panel(row, Color(tone, 0.12), Color(tone, 0.7), 8, 8)
	## It sits in the middle of the card it belongs to: a press on it is a press on the card.
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.tooltip_text = text
	var line := DeepUi.vbox(panel, 1)
	DeepUi.stat(line, icon, name, tone, 13)
	DeepUi.wrap(line, text, 11, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 210)

func _chip_row(parent: Node, key: String, entries: Array, tone: Color, builder: Callable, prefer_last: bool = false) -> String:
	## One row of things to click, one of them lit. `entries` are [id, payload] pairs; the
	## builder fills a panel for each. Returns the id that is chosen.
	var picked: String = _remembered(key, entries.map(func(e: Array) -> String: return str(e[0])), prefer_last)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(row)
	for entry in entries:
		var id: String = str(entry[0])
		var panel := PanelContainer.new()
		row.add_child(panel)
		_mark(panel, id == picked, tone)
		builder.call(panel, entry)
		panel.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				DeepAudio.play("ui_toggle", {"volume": 0.7})
				_screen._choice_picks[key] = id
				_screen.show_state(_screen.run)
				panel.accept_event())
	return picked

func _work_refusal(action: Dictionary, item: Dictionary) -> String:
	## Why this die or this stone cannot take this piece of work, or "": the rules' own answer
	## (DeepOddities.work_refusal), against this player and what the room laid out tonight.
	return DeepOddities.work_refusal(action, item, _screen.me(), _screen.run.get("chamber", {}).get("offer", {}))

func _thing_row(parent: Node, choice_id: String, slot: String, kind: String, items: Array, label: String, action: Dictionary) -> String:
	## Everything the work could be done to, laid out at once and left there: the one picked
	## is lit, the ones it cannot be done to are greyed and will not answer. Nothing pops
	## open and nothing closes, so the choice can be changed as often as it likes.
	var key: String = _slot_key(choice_id, slot)
	var open: Array = items.filter(func(item: Dictionary) -> bool: return _work_refusal(action, item).is_empty())
	## Work that takes the stone away (sold, traded, thrown in, fed to the fire) is never
	## pointed at a set gem on its own: with nothing loose to sell, "Do it" sold the first gem
	## on the rail. A socketed stone goes only once it is clicked.
	if kind == "stone" and str(action.get("kind", "")) in ["collector_sell", "trade_up", "wishing_well", "fuse"] and not _screen._choice_picks.has(key):
		var set_ids: Array = DeepStone.rail_stones(_screen.me()).map(func(s: Dictionary) -> String: return str(s.get("id", "")))
		open = open.filter(func(item: Dictionary) -> bool: return not set_ids.has(str(item.get("id", ""))))
	var picked: String = _remembered(key, open)
	if not label.is_empty():
		DeepUi.label(parent, label, 12, DeepUi.MUTED)
	if items.is_empty():
		DeepUi.stat(parent, "cross_out", "You carry nothing this could be done to.", DeepUi.DIM, 12)
		return ""
	## One line of them at a time. A heavy haul would otherwise run off the bottom of the
	## screen, and nothing in this game scrolls.
	var page_key: String = key + "#page"
	var pages: int = maxi(1, int(ceil(float(items.size()) / float(WORK_PAGE))))
	## The row opens on the page holding what is picked; after that the arrows own it, or
	## turning the page would only snap straight back to the pick.
	var page: int = clampi(int(_screen._choice_picks.get(page_key, 0)), 0, pages - 1)
	if not _screen._choice_picks.has(page_key):
		for at in range(items.size()):
			if str(items[at].get("id", "")) == picked:
				page = at / WORK_PAGE
	_screen._choice_picks[page_key] = page
	var line := DeepUi.hbox(parent, 6)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	if pages > 1:
		var back := DeepUi.icon_button(line, "prev", "", func() -> void:
			_screen._choice_picks[page_key] = posmod(page - 1, pages)
			_screen.show_state(_screen.run), 14, DeepUi.MUTED)
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := DeepUi.hbox(line, 8)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	for item in items.slice(page * WORK_PAGE, mini((page + 1) * WORK_PAGE, items.size())):
		var id: String = str(item.get("id", ""))
		var refusal: String = _work_refusal(action, item)
		var chosen: bool = id == picked and refusal.is_empty()
		var card := PanelContainer.new()
		row.add_child(card)
		_mark(card, chosen, DeepUi.ACCENT)
		var named: String = DeepDice.describe(item) if kind == "die" else DeepUi.stone_name(item)
		card.tooltip_text = named if refusal.is_empty() else "%s · %s" % [named, refusal]
		if not refusal.is_empty():
			card.modulate = Color(0.55, 0.55, 0.6, 0.55)
			card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		var box := DeepUi.vbox(card, 3)
		var frame := DeepUi.center(box)
		frame.custom_minimum_size = Vector2(62, 62)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if kind == "die":
			var picture := Thumbs.DieThumb.new(item, 56)
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.add_child(picture)
		else:
			StoneCard.marked_picture(frame, item, 56, "", false)
		DeepUi.fit_label(box, named if kind == "die" else DeepUi.skill_name(item), 11, DeepUi.PAPER if refusal.is_empty() else DeepUi.DIM, 104)
		if refusal.is_empty():
			var look_close := func() -> void:
				if kind == "die":
					Inspector.die(item)
				else:
					Inspector.stone(item)
			card.gui_input.connect(func(event: InputEvent) -> void:
				if not (event is InputEventMouseButton and event.pressed):
					return
				if event.button_index == MOUSE_BUTTON_RIGHT:
					look_close.call()
					card.accept_event()
				elif event.button_index == MOUSE_BUTTON_LEFT:
					DeepAudio.play("ui_toggle", {"volume": 0.7})
					_screen._choice_picks[key] = id
					_screen.show_state(_screen.run)
					card.accept_event())
			Tips.hold(card, look_close)
			## A die or a stone dragged off the dock lands here as well.
			var wanted: String = "die_id" if kind == "die" else "stone_id"
			card.set_drag_forwarding(Callable(), func(_at: Vector2, data: Variant) -> bool:
				return data is Dictionary and str(data.get("kind", "")) == kind and str(data.get(wanted, "")) == id,
				func(_at: Vector2, _data: Variant) -> void:
					DeepAudio.play("ui_confirm", {"volume": 0.7})
					_screen._choice_picks[key] = id
					_screen.show_state(_screen.run))
	if pages > 1:
		var on := DeepUi.icon_button(line, "next", "", func() -> void:
			_screen._choice_picks[page_key] = posmod(page + 1, pages)
			_screen.show_state(_screen.run), 14, DeepUi.MUTED)
		on.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		DeepUi.label(parent, "%d of %d" % [page + 1, pages], 11, DeepUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	return picked

func _face_slot(parent: Node, choice_id: String, slot: String, die: Dictionary, label: String, blanks: bool, lowering: bool = false) -> int:
	## One of a die's faces, chosen by clicking the face itself rather than reading its number
	## off a list — the same row of faces the close look draws. Lowering, a 1 (or a blank) is
	## left out: it cannot come down, and offering it (first, as the pick) only got it refused.
	var faces: Array = die.get("faces", [])
	var entries: Array = []
	for index in range(faces.size()):
		var kind: String = str(faces[index].get("kind", "plain"))
		if lowering and (kind == "blank" or int(faces[index].get("value", 0)) <= 1):
			continue
		if blanks or kind != "blank":
			entries.append([str(index), faces[index]])
	if entries.is_empty():
		return -1
	if not label.is_empty():
		DeepUi.label(parent, label, 12, DeepUi.MUTED)
	var tone: Color = DiceIcons.die_palette(die).body
	var picked: String = _chip_row(parent, _slot_key(choice_id, slot), entries, tone, func(panel: PanelContainer, entry: Array) -> void:
		var face: Dictionary = entry[1]
		var holder := DeepUi.center(panel)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var drawn: Control = DiceIcons.face(34.0, int(face.get("value", 0)), tone, str(die.get("shape", "D6")), false,
			DiceIcons.face_text(int(face.get("value", 0)), str(face.get("kind", "plain"))))
		drawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(drawn))
	return int(picked)

func _picker(box: VBoxContainer, needs: String, unit: Dictionary, choice_id: String, action: Dictionary = {}) -> Callable:
	## The controls a choice needs, and a callable that reads them into a payload.
	if needs.is_empty():
		return func() -> Dictionary: return {}
	var stones: Array = _screen._loose(unit)
	stones.append_array(DeepStone.rail_stones(unit))
	var dice: Array = unit.get("dice", [])
	var row := DeepUi.vbox(box, 6)
	match needs:
		"stone":
			var id: String = _thing_row(row, choice_id, "stone", "stone", stones, "Which stone?", action)
			return func() -> Dictionary: return {} if id.is_empty() else {"stone_id": id}
		"raw_stone":
			## Only what the work is for: a lens is shown rough stones and nothing else.
			var raw: Array = _screen._loose(unit).filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)))
			var id: String = _thing_row(row, choice_id, "stone", "stone", raw, "Which raw stone?", action)
			return func() -> Dictionary: return {} if id.is_empty() else {"stone_id": id}
		"two_stones":
			## Two stones and no say in which comes out: the fire decides that.
			var keep_id: String = _thing_row(row, choice_id, "keep", "stone", stones, "First stone", action)
			var feed_id: String = _thing_row(row, choice_id, "feed", "stone", stones.filter(func(s: Dictionary) -> bool: return str(s.get("id", "")) != keep_id), "Second stone", action)
			return func() -> Dictionary: return {} if keep_id.is_empty() or feed_id.is_empty() or keep_id == feed_id else {"keep_id": keep_id, "feed_id": feed_id}
		"gem_and_die":
			## The Hollow: a read gem to come away Void, the rail's first since freeing a socket
			## is the point, and one of the five dice to pay for it.
			var gems: Array = DeepStone.rail_stones(unit) + _screen._loose(unit).filter(func(s: Dictionary) -> bool: return bool(s.get("appraised", false)))
			var gem_id: String = _thing_row(row, choice_id, "gem", "stone", gems, "Which gem turns Void?", action)
			var die_id: String = _thing_row(row, choice_id, "die", "die", dice, "Which die goes in?", action)
			return func() -> Dictionary: return {} if gem_id.is_empty() or die_id.is_empty() else {"stone_id": gem_id, "die_id": die_id}
		"raw_stones":
			## The acid bath: up to three raw stones set in the racks, each clicked on and off.
			var raw: Array = _screen._loose(unit).filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)))
			var most: int = maxi(1, int(action.get("most", 3)))
			var set_ids: Array = _racks(row, choice_id, raw, most, int(action.get("hp", 6)))
			return func() -> Dictionary: return {} if set_ids.is_empty() else {"stone_ids": set_ids}
		"offer":
			## Nothing to choose: the case holds one stone and the card shows it and its price.
			var offer: Dictionary = _screen.run.get("chamber", {}).get("offer", {})
			var held: Dictionary = offer.get("stone", {})
			if held.is_empty():
				DeepUi.stat(row, "cross_out", "her case is empty", DeepUi.DIM, 12)
				return func() -> Dictionary: return {}
			var case_row := DeepUi.hbox(row, 14)
			case_row.alignment = BoxContainer.ALIGNMENT_CENTER
			StoneCard.marked_picture(case_row, held, 72)
			var words := DeepUi.vbox(case_row, 4)
			words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			DeepUi.title(words, DeepUi.skill_name(held), 18, DeepUi.tier_color(str(DeepStone.grade(held).tier)))
			DeepUi.wrap(words, DeepStone.text(held), 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 320)
			var purse: int = int(unit.get("ore", 0))
			var price: int = int(offer.get("price", 0))
			DeepUi.stat(words, "ore", "%d pyrite · you carry %d" % [price, purse], DeepUi.ORE if purse >= price else DeepUi.BAD, 13)
			case_row.mouse_filter = Control.MOUSE_FILTER_PASS
			case_row.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
					Inspector.stone(held)
					case_row.accept_event())
			Tips.hold(case_row, func() -> void: Inspector.stone(held))
			return func() -> Dictionary: return {} if purse < price else {"buy": true}
		"inclusion":
			var carriers: Array = stones.filter(func(s: Dictionary) -> bool: return not s.get("inclusions", []).is_empty() and (bool(s.get("appraised", false)) or bool(s.get("inclusions_revealed", false))))
			var from_id: String = _thing_row(row, choice_id, "from", "stone", carriers, "Which stone?", action)
			var carrier: Dictionary = DeepOddities.find_stone(unit, from_id)
			var keys: Array = carrier.get("inclusions", []).map(func(k: Variant) -> Array: return [str(k), str(k)])
			var which: String = ""
			if not keys.is_empty():
				which = _chip_row(row, _slot_key(choice_id, "inclusion"), keys, DeepUi.INFO, func(panel: PanelContainer, entry: Array) -> void:
					var inclusion: Dictionary = DeepContent.inclusion(str(entry[0]))
					panel.tooltip_text = str(inclusion.get("text", ""))
					DeepUi.stat(panel, "spark", str(inclusion.get("name", entry[0])), DeepUi.INFO, 12))
			return func() -> Dictionary: return {} if from_id.is_empty() or which.is_empty() else {"stone_id": from_id, "inclusion": which}
		"die", "die_face":
			## What the room is set for tonight is shown before the die is chosen: the anvil
			## has one pattern in it, the needles one etching, the vat one material, and a
			## blind dip has none of them until the die is already in.
			var tonight: Dictionary = _screen.run.get("chamber", {}).get("offer", {})
			var kind: String = str(action.get("kind", ""))
			_tonight_chip(row, action)
			var offered: Array = dice
			if kind == "pattern" and not str(tonight.get("pattern", "")).is_empty():
				## Only the dice the anvil could actually stamp tonight.
				offered = dice.filter(func(d: Dictionary) -> bool: return DeepDice.pattern_allows(str(tonight.pattern), str(d.get("shape", "D6"))))
			var die_id: String = _thing_row(row, choice_id, "die", "die", offered, "Which die?", action)
			var die: Dictionary = DeepOddities.find_die(unit, die_id)
			if needs == "die":
				return func() -> Dictionary: return {} if die_id.is_empty() else {"die_id": die_id}
			var face: int = _face_slot(row, choice_id, "face", die, "Which face?", true, kind == "lower_face")
			return func() -> Dictionary: return {} if die_id.is_empty() or face < 0 else {"die_id": die_id, "face": face}
		"pattern":
			## Three patterns, and they are your own: the shrine only offers what your gems
			## already fire on, so praying at it is a choice between things you hold rather
			## than a list of every pattern in the game. Each is a card saying what it asks
			## for; under the three, the gems the lit one would pay for. Pointing at another
			## card shows its gems there instead, and only that shelf is redrawn: rebuilding
			## the page under the pointer took the card away before a click could land on it.
			var kinds: Array = _shrine_patterns(unit)
			var key: String = _slot_key(choice_id, "pattern")
			var pattern: String = _remembered(key, kinds)
			DeepUi.label(row, "Which pattern?", 12, DeepUi.MUTED)
			var cards := DeepUi.hbox(row, 10)
			cards.alignment = BoxContainer.ALIGNMENT_CENTER
			var shelf := DeepUi.hbox(row, 8)
			shelf.alignment = BoxContainer.ALIGNMENT_CENTER
			shelf.custom_minimum_size.y = 48
			var fill_shelf := func(kind: String) -> void:
				if not is_instance_valid(shelf) or shelf.is_queued_for_deletion():
					return
				DeepUi.clear(shelf)
				var gems: Array = _fire_on(unit, kind)
				var named: String = str(SHRINE_WORDS.get(kind, [kind.replace("_", " ").capitalize()])[0])
				if gems.is_empty():
					DeepUi.stat(shelf, "cross_out", "Nothing you carry fires on %s." % named, DeepUi.DIM, 12)
					return
				DeepUi.label(shelf, "%s: these gain a carat" % named, 12, DeepUi.MUTED)
				for gem in gems.slice(0, 6):
					var tile := StoneCard.mini(shelf, gem, 44)
					if tile is Control:
						(tile as Control).tooltip_text = DeepUi.stone_name(gem)
				if gems.size() > 6:
					DeepUi.label(shelf, "+%d" % (gems.size() - 6), 12, DeepUi.MUTED)
			for kind in kinds:
				var option: String = str(kind)
				var said: Array = SHRINE_WORDS.get(option, [option.replace("_", " ").capitalize(), str(DeepPatterns.describe({"kind": option}, 0).get("words", ""))])
				var panel := PanelContainer.new()
				panel.custom_minimum_size = Vector2(200, 0)
				cards.add_child(panel)
				_mark(panel, option == pattern, DeepUi.INFO)
				var box_in := DeepUi.vbox(panel, 4)
				box_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var head := DeepUi.hbox(box_in, 8)
				head.mouse_filter = Control.MOUSE_FILTER_IGNORE
				DeepUi.icon(head, DiceIcons.glyph_for({"kind": option}), 26, DeepUi.INFO).mouse_filter = Control.MOUSE_FILTER_IGNORE
				var words := DeepUi.vbox(head, 0)
				words.mouse_filter = Control.MOUSE_FILTER_IGNORE
				DeepUi.label(words, str(said[0]), 15, DeepUi.PAPER)
				var count: int = _fire_on(unit, option).size()
				DeepUi.label(words, "%s of yours" % DeepUi.plural(count, "gem"), 11, DeepUi.GOOD if count > 0 else DeepUi.DIM)
				DeepUi.wrap(box_in, str(said[1]), 11, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 180)
				if option == pattern:
					DeepUi.stat(box_in, "check", "Chosen", DeepUi.INFO, 11)
				panel.mouse_entered.connect(func() -> void: fill_shelf.call(option))
				panel.mouse_exited.connect(func() -> void: fill_shelf.call(pattern))
				panel.gui_input.connect(func(event: InputEvent) -> void:
					if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
						panel.accept_event()
						if option == pattern:
							return
						DeepAudio.play("ui_toggle", {"volume": 0.7})
						_screen._choice_picks[key] = option
						_screen.show_state(_screen.run))
			fill_shelf.call(pattern)
			return func() -> Dictionary: return {} if pattern.is_empty() else {"pattern": pattern}
		"ore":
			## How much goes down the well: anything from the least it takes to the most it takes,
			## or to all you carry. The amount set is remembered by room and choice, so a page
			## rebuilt under the pointer keeps it; dragging never rebuilds the page.
			var carried: int = int(unit.get("ore", 0))
			var most: int = mini(carried, DeepDescent.WISH_MOST)
			if most < DeepDescent.WISH_LEAST:
				DeepUi.stat(row, "ore", "you carry %d pyrite: the well wants %d at least" % [carried, DeepDescent.WISH_LEAST], DeepUi.DIM, 12)
				return func() -> Dictionary: return {}
			var key: String = _slot_key(choice_id, "ore")
			var held: int = clampi(int(str(_screen._choice_picks.get(key, str(DeepDescent.WISH_LEAST)))), DeepDescent.WISH_LEAST, most)
			## The least and the most at either end, so it reads as a range to drag along.
			DeepUi.label(row, str(DeepDescent.WISH_LEAST), 12, DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var slider := HSlider.new()
			slider.min_value = DeepDescent.WISH_LEAST
			slider.max_value = most
			slider.step = 1
			slider.value = held
			slider.custom_minimum_size = Vector2(220, 26)
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			slider.tooltip_text = "Drag to choose how much goes down: anything from %d to %d pyrite." % [DeepDescent.WISH_LEAST, most]
			row.add_child(slider)
			DeepUi.label(row, str(most), 12, DeepUi.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var readout := DeepUi.label(row, "%d pyrite" % held, 14, DeepUi.ORE)
			readout.custom_minimum_size.x = 84
			slider.value_changed.connect(func(value: float) -> void:
				_screen._choice_picks[key] = str(int(value))
				readout.text = "%d pyrite" % int(value))
			var top := DeepUi.icon_button(row, "rise", "Max", func() -> void: slider.value = most, 12, DeepUi.ORE)
			top.tooltip_text = "All the well takes: %d pyrite." % most if most == DeepDescent.WISH_MOST else "All you carry: %d pyrite." % most
			return func() -> Dictionary: return {"ore": int(slider.value)} if is_instance_valid(slider) else {}
	return func() -> Dictionary: return {}
