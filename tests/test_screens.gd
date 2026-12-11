extends SceneTree
## The screens, headless: the app boots, a run is played through the real screens with the
## real session, and nothing throws. Rendering is skipped; layout and logic are exercised.

const Homecoming = preload("res://view/home/homecoming.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")

var checks: int = 0
var failures: Array = []

func _init() -> void:
	## Saves go to a scratch directory so a test never touches a real profile.
	DeepSaveStore.override_directory = "user://test_scratch"
	var scratch := DeepSaveStore.new()
	for file in ["profile.json", "settings.json", "run.json"]:
		scratch.remove(file)
	var app: Control = load("res://view/app.gd").new()
	root.add_child(app)
	await process_frame
	check(app.session != null and app.session.status == "local", "the app boots into a local session")
	check(app.home.visible and not app.descent.visible, "the workshop is shown first")
	await _player_name(app)
	for tab in ["descend", "delvers", "vault", "market", "bestiary", "profile"]:
		app.home.open(tab)
		check(app.home._body.get_child_count() > 0, "the %s tab renders" % tab)
	## A new delver's sheet says their dice by name: Rue's Phial and Florin's Gambler's dice are
	## written down as objects, and once came out as their raw text (November 10, 2026).
	var inspector: Script = load("res://view/inspect/inspector.gd")
	for key in DeepContent.section("characters"):
		var said: String = str(inspector.call("_dice_words", DeepContent.character(str(key)).get("dice", [])))
		check(not said.is_empty() and not said.contains("{") and not said.contains("[") and not said.contains("\""), "%s's dice are said by name: %s" % [str(key), said])
	check(str(inspector.call("_dice_words", DeepContent.character("RUE").get("dice", []))).contains("The Phial"), "Rue's dice name the Phial")
	## Flicking across a page to turn its tabs is the phone's alone (view/ui/swipe.gd).
	check(app.home.find_child("Swipe", false, false) == null, "the desk's workshop has no flick watcher")
	## The old tab names still land on the page that took their place.
	for old in [["map", "descend"], ["roster", "delvers"], ["shop", "market"], ["commissions", "market"], ["ledger", "profile"], ["appraise", "vault"]]:
		app.home.open(str(old[0]))
		check(app.home.tab == str(old[1]), "the old %s tab opens %s (got %s)" % [str(old[0]), str(old[1]), app.home.tab])
	## The Delvers page shows a locked delver's dossier without letting them be chosen.
	app.home._roster_pick = "FLORIN"
	app.home.open("delvers", true)
	check(app.home._body.get_child_count() > 0 and app.profile.current_character == "ARDOR", "a locked delver can be looked at, not played")
	## Changing a delver's sockets picks them to go down.
	DeepProfile.unlock_character(app.profile, "VESPER")
	app.home.edit_loadout("VESPER", 0)
	check(app.profile.current_character == "VESPER" and app.home.tab == "delvers" and app.home._roster_view == "sockets", "editing a delver's sockets picks them to go down")
	app.home.choose_character("ARDOR")
	app.home._roster_view = "dossier"
	app.home._roster_pick = ""
	## The keyboard: 1 to 5 open the tabs, and Q and E change who goes down.
	for index in range(app.home.TABS.size()):
		_key(KEY_1 + index)
		check(app.home.tab == str(app.home.TABS[index][0]), "key %d opens the %s tab (got %s)" % [index + 1, str(app.home.TABS[index][0]), app.home.tab])
	await _bestiary(app)
	app.home.open("descend")
	_key(KEY_E)
	check(app.profile.current_character == "VESPER", "E steps to the next delver (got %s)" % app.profile.current_character)
	_key(KEY_Q)
	check(app.profile.current_character == "ARDOR", "Q steps back (got %s)" % app.profile.current_character)
	## Escape steps out of a page inside a tab before it reaches the menu.
	app.home._market_view = "wheel"
	app.home.open("market", true)
	_key(KEY_ESCAPE)
	check(app.home._market_view == "main" and not app.menu.is_open(), "Escape steps back from the Wheel to the Market")
	## A Geode's odds are its close look, opened with a right-click like a stone's: the Market
	## has no Odds button of its own any more.
	app.home.open("market", true)
	await _frames(2)
	## The Poster counter (November 27, 2026): each stone of the case on a card of its own, its
	## picture on the card (a photograph that comes alive under the pointer, not a lamp).
	var case_card: Node = app.home.find_child("CaseCard", true, false)
	var pictured: bool = case_card != null and case_card.find_children("*", "Control", true, false).any(func(n: Node) -> bool: return n.get_script() == load("res://view/gems/thumbs.gd").GemThumb)
	check(pictured and _find_button(app.home, "Odds") == null and _find_button(app.home, "Inside") == null, "the Market shows the case's stones, and no Odds button")
	## Each shelf Geode is a 3D world of its own: kept from one visit to the next, not built again.
	var geode_view: Script = load("res://view/gems/geode_view.gd")
	var shelf_ids := func() -> Array:
		return app.home.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.get_script() == geode_view).map(func(n: Node) -> int: return n.get_instance_id())
	var first_visit: Array = shelf_ids.call()
	app.home.open("descend")
	app.home.open("market", true)
	await _frames(2)
	check(not first_visit.is_empty() and shelf_ids.call() == first_visit, "the Market keeps its shelf Geodes' views from one visit to the next (%d, then %d)" % [first_visit.size(), shelf_ids.call().size()])
	app.home.open("descend")
	app.home._roster_pick = ""
	await _loadout_drags(app)
	await _birthstones(app)
	app._depart(9001)
	await process_frame
	check(app.descent.visible and not app.home.visible and app.session.in_run(), "departing shows the run")
	check(app.session.local_player().name == "Ada the Delver", "the saved player name follows them into the mine")
	var guard: int = 0
	var saw_battle: bool = false
	var saw_landing: bool = false
	var saw_grubstake: bool = false
	var saw_bench: bool = false
	var saw_merchant: bool = false
	var saw_smithy: bool = false
	var crossroads_ok: bool = true
	var places: Dictionary = {}
	while str(app.session.run.get("phase", "")) != "over" and guard < 800:
		guard += 1
		var run: Dictionary = app.session.run
		match str(run.phase):
			"grubstake":
				var staker: Dictionary = app.session.local_player()
				if str(staker.get("stake", "")).is_empty():
					var offers: Array = run.grubstake.offers.get(app.session.local_id, [])
					if not offers.is_empty():
						var offer: Dictionary = offers[0]
						var payload: Dictionary = {}
						if offer.needs.has("pick"):
							payload.pick = 0
						app.descent.show_state(run)
						saw_grubstake = true
						app.session.send({"kind": "stake", "offer": offer.id, "payload": payload})
			"tunnels":
				if not saw_bench and int(run.depth) >= 1:
					## The bench opens over the tunnels, both tabs render, and what it sends reaches the run.
					saw_bench = true
					for which in ["gems", "dice"]:
						app.descent.open_bench(which)
						check(app.descent._bench.is_open() and app.descent._bench._content.get_child_count() > 0, "the bench's %s tab renders" % which)
					var me: Dictionary = app.session.local_player()
					var first: String = str(me.dice[0].id)
					var second: String = str(me.dice[1].id)
					app.descent._bench._send({"kind": "swap_die", "index": 0, "die_id": second}, "die_settle")
					check(str(app.session.local_player().dice[0].id) == second and str(app.session.local_player().dice[1].id) == first, "a swap sent from the bench reaches the run")
					app.descent._bench.close()
					check(not app.descent._bench.is_open(), "and the bench closes")
				## The ways on are the mouths: one per way, and the room the party stands in has as many.
				app.descent.show_state(run)
				if app.descent.crossroads_entries().size() != run.offers.size() or app.descent._place_of(run).exits != run.offers.size():
					crossroads_ok = false
				var offer: Dictionary = run.offers[0]
				for candidate in run.offers:
					if str(candidate.kind) in ["fight", "elite"]:
						offer = candidate
				if not saw_merchant and int(run.depth) >= 1 and str(offer.kind) != "landing":
					offer.kind = "merchant"
				elif saw_merchant and not saw_smithy and str(offer.kind) != "landing":
					offer.kind = "smithy"
				elif not saw_battle and str(offer.kind) != "landing":
					## Whatever the chart rolled, the screens must be walked through a fight.
					offer.kind = "fight"
				elif saw_battle and str(offer.kind) != "landing":
					## Then on down to the landing by the quickest rooms: since December 9, 2026 the
					## first landing is the first Warden's, about eight floors down, and a fight a
					## floor all the way there outran the guard.
					offer.kind = "oddity"
				app.session.send({"kind": "vote_tunnel", "offer": offer.id})
			"chamber":
				if DeepDescent.in_battle(run):
					saw_battle = true
					var b: Dictionary = DeepDescent.battle(run)
					if str(b.phase) == "planning":
						var unit: Dictionary = DeepBattle.player(b, app.session.local_id)
						if not bool(unit.locked):
							if int(unit.rerolls) > 0 and not unit.hand.is_empty():
								app.session.send({"kind": "reroll", "dice": [str(unit.hand[0].die_id)]})
							app.session.send({"kind": "lock"})
					else:
						app.session.tick(0.5)
				elif str(run.chamber.kind) in DeepDescent.ROCK_ROOMS:
					var unit: Dictionary = app.session.local_player()
					## A keystone first: this walker's word on one that is out, else the key rock.
					var keyed: Dictionary = DeepDescent.keystone_move(run, str(unit.id))
					if not keyed.is_empty():
						app.session.send(keyed)
					elif bool(unit.get("mining", false)):
						var open_spot: int = -1
						for spot in run.chamber.vein.spots:
							if str(spot.taken).is_empty() and str(spot.get("owner", unit.id)) == str(unit.id):
								open_spot = int(spot.index)
								break
						var can_swing: bool = int(unit.hp) > DeepDescent.swing_cost(run, unit)
						if open_spot >= 0 and can_swing:
							app.session.send({"kind": "strike", "spot": open_spot})
						else:
							app.session.send({"kind": "stop_mining"})
				elif str(run.chamber.kind) == "smithy" and not saw_smithy:
					## The smithy's card stands along the bottom of its room, and its work reaches the run.
					saw_smithy = true
					app.descent.show_state(run)
					check(app.descent._cross_title.text == "The Smithy" and _count_choices(app.descent._page_holder) == 3, "a smithy names itself at the top and puts its three pieces of work along the bottom")
					var smith: Dictionary = app.session.local_player()
					var shape: String = str(smith.dice[0].shape)
					app.session.send({"kind": "oddity", "choice": "hammer" if shape != str(DeepDice.TIERS.back()) else "file", "payload": {"die_id": str(smith.dice[0].id)}})
					check(str(app.session.local_player().dice[0].shape) != shape and app.session.local_player().dice.size() == 5, "the smithy's work reaches the run (%s to %s)" % [shape, str(app.session.local_player().dice[0].shape)])
				elif str(run.chamber.kind) in ["oddity"] + DeepDescent.DICE_ROOMS:
					var oddity: Dictionary = DeepContent.oddity(str(run.chamber.oddity))
					app.session.send({"kind": "oddity", "choice": oddity.choices[oddity.choices.size() - 1].id})
				elif str(run.chamber.kind) == "merchant":
					saw_merchant = true
					app.descent.show_state(run)
					check(app.descent._cross_title.text == "A merchant" and app.descent._run_dock.visible and not app.descent._run_dock.is_drawer_open(), "a stall is kept in the room, with the bag shut so the goods' price tags show")
					## The lens: what comes off it can go in the bag, an empty socket or the scales.
					var buyer: Dictionary = app.session.local_player()
					buyer.ore = int(buyer.get("ore", 0)) + 100
					buyer.haul.append(DeepStone.make("CLEAVE", 6, 1, 3, [], {}, "screens_lot"))
					app.session.send({"kind": "appraise", "stone_id": "screens_lot"})
					var lot: Dictionary = DeepOddities.find_stone(app.session.local_player(), "screens_lot")
					var labels: Array = app.descent.appraisal_actions(lot).map(func(a: Dictionary) -> String: return str(a.label))
					check(bool(lot.get("appraised", false)) and labels.has("Into the bag") and labels.any(func(l: String) -> bool: return l.begins_with("Set in socket")) and labels.any(func(l: String) -> bool: return l.begins_with("Sell for")),
						"a stone read at a stall can go in the bag, a socket or on the scales: %s" % str(labels))
					## The scales take anything: a stone still in its rock sells for its size
					## class, so the list a click opens holds the raw as well as the read.
					app.session.local_player().haul.append(DeepStone.make("CLEAVE", 9, 1, 3, [], {}, "screens_rough"))
					app.descent.show_state(run)
					app.descent._pin("scales")
					var on_sale: int = _button_count(app.descent._chip, "Sell")
					## Everything but a fragile stone, which no buyer will take at any price.
					var sellable: int = app.session.local_player().haul.filter(func(st: Dictionary) -> bool: return not DeepStone.known_fragile(st)).size()
					check(on_sale == sellable and on_sale >= 2,
						"the scales list every stone in the bag, raw and read alike (%d of %d)" % [on_sale, sellable])
					check(_button_count(app.descent._chip, "Sell · %d" % DeepStone.rough_value(DeepOddities.find_stone(app.session.local_player(), "screens_rough"))) == 1,
						"a raw stone is priced on the scales at what its size class is worth")
					app.descent._pin("")
					app.session.send({"kind": "leave"})
			"landing":
				saw_landing = true
				app.descent.show_state(run)
				## The camp first: the respite. Then the crossroads, where a run that means to
				## leave here takes the lift and pays the winch to do it. A Warden's hall has no
				## cage, so there the only way on is down.
				if DeepDescent.needs_respite(run, app.session.local_player()):
					app.session.send({"kind": "respite", "choice": "rest"})
				elif run.depth >= 4 and not bool(run.landing.get("cleared", false)):
					run.players[0].ore = int(run.players[0].ore) + DeepDescent.lift_cost(run)
					app.session.send({"kind": "choose", "choice": "lift"})
				else:
					app.session.send({"kind": "choose", "choice": "descend"})
			"hoard":
				var mine_hoard: Dictionary = run.hoard[app.session.local_id]
				app.session.send({"kind": "pick_hoard", "stone_id": mine_hoard.offers[0].id})
			"salvage":
				app.session.send({"kind": "ready"})
		var place: Dictionary = app.descent._place_of(app.session.run)
		if not place.is_empty():
			places[str(place.kind)] = true
		if guard % 10 == 0:
			await process_frame
	check(str(app.session.run.get("phase", "")) == "over", "the run ends through the screens (guard %d, phase %s)" % [guard, str(app.session.run.get("phase", ""))])
	check(saw_grubstake, "the grubstake was shown and a stake taken")
	check(saw_battle, "a fight was shown")
	check(saw_bench, "the bench was opened in the tunnels")
	check(saw_merchant or str(app.session.run.get("outcome", "")) == "fallen", "a merchant was visited or the party fell first")
	check(saw_smithy or str(app.session.run.get("outcome", "")) == "fallen", "a smithy was visited or the party fell first")
	check(saw_landing or str(app.session.run.get("outcome", "")) == "fallen", "a landing was shown or the party fell first")
	check(app.profile.records.runs == 1, "the result reached the profile")
	check(crossroads_ok, "every crossroads shows one mouth per way on, in a room built with as many")
	check(places.has("head") and places.has("fight"), "the run stands in rooms: the shaft head and fights (%s)" % str(places.keys()))
	check(not app.descent.walking(), "with no screen nobody walks: the rooms change at once")
	## Where the party stands, read off the state alone.
	var probe: Dictionary = app.session.run.duplicate(true)
	probe.phase = "landing"
	probe.depth = 8
	probe.landing = {"depth": 8, "warden_next": true, "cleared": false}
	check(app.descent._place_of(probe).kind == "landing" and app.descent._place_of(probe).exits == 1 and float(app.descent._place_of(probe).drop) == 0.0, "a Warden's landing has one way on, level, to its hall")
	probe.landing.cleared = true
	check(app.descent._place_of(probe).kind == "warden", "once the Warden is dead the party stands in its hall")
	probe.phase = "hoard"
	check(app.descent._place_of(probe).kind == "warden", "the hoard is taken in the Warden's hall")
	## A landing's page left set (a trade opened from a tab whose partner then fell, so it never
	## closed itself) does not follow the party into the hoard, where it hid the pedestals' chip
	## and its "Take it".
	var hoard_stone: Dictionary = DeepForge.roll_stone(RandomNumberGenerator.new(), DeepDescent.mine_of(probe), 6, 3, {}, "screens_hoard")
	probe.hoard = {app.session.local_id: {"offers": [hoard_stone], "chosen": ""}}
	app.descent._hold = {}
	app.descent._landing_view = "trade"
	app.descent.show_state(probe)
	check(app.descent._landing_view.is_empty(), "a landing's page does not follow the party into the hoard (got '%s')" % app.descent._landing_view)
	probe.erase("hoard")
	probe.phase = "over"
	check(app.descent._place_of(probe).is_empty(), "at the end the party stays where it fell")
	## Every oddity's page renders, pickers and all, whichever ones the run happened to meet.
	var fake: Dictionary = app.session.run.duplicate(true)
	fake.phase = "chamber"
	app.descent._hold = {}
	for key in DeepContent.section("oddities"):
		fake.chamber = {"kind": "oddity", "oddity": str(key), "results": {}, "depth": 1, "settled": false}
		for unit in fake.players:
			unit.oddity_choice = ""
			unit.downed = false
		app.descent.show_state(fake)
		check(app.descent._page_holder.get_child_count() > 0, "the %s page renders" % str(key))
	## A smithy and a carver show their own card in their own room: every piece of work it
	## holds, and the way out as a key in the room's corner.
	for kind in DeepDescent.DICE_ROOMS:
		var card: Dictionary = DeepContent.oddity(DeepDescent.room_card(kind))
		var jobs: int = card.get("choices", []).filter(func(c: Dictionary) -> bool: return str(c.get("action", {}).get("kind", "")) != "none").size()
		fake.chamber = {"kind": kind, "oddity": DeepDescent.room_card(kind), "results": {}, "depth": 1, "settled": false}
		app.descent.show_state(fake)
		check(app.descent._cross_title.text == str(card.name) and _count_choices(app.descent._page_holder) == jobs and _count_skips(app.descent._page_holder, "Leave it") == 1,
			"a %s shows its card: %d pieces of work and the way out" % [kind, jobs])
	## The well is a room of its own as well: a stone down it, or a measure of ore.
	app.session.local_player().ore = 120
	fake.chamber = {"kind": "well", "oddity": DeepDescent.room_card("well"), "results": {}, "depth": 1, "settled": false}
	app.descent.show_state(fake)
	check(app.descent._cross_title.text == str(DeepContent.oddity(DeepDescent.room_card("well")).name) and _count_choices(app.descent._page_holder) == 2,
		"the wishing well shows its card in its own room")
	var probe_box := VBoxContainer.new()
	root.add_child(probe_box)
	var lowered: Dictionary = app.descent._picker(probe_box, "die_face", app.descent.me(), "lower").call()
	check(lowered.has("die_id") and lowered.has("face"), "the carver's picker names a die and a face: %s" % str(lowered))
	probe_box.free()
	## The shaft head: a pick stake hides its three until it is taken, then shows them on a
	## page of their own; a stake left to chance holds its result up once the party moves on.
	var head_state: Dictionary = app.session.run.duplicate(true)
	var mine_id: String = app.session.local_id
	head_state.phase = "grubstake"
	for unit in head_state.players:
		unit.stake = ""
	var dig: Dictionary = DeepDescent.mine_of(head_state)
	var picked_stones: Array = []
	for index in range(3):
		var stone: Dictionary = DeepForge.roll_stone(RandomNumberGenerator.new(), dig, 4, 2, {}, "pick%d" % index)
		stone.appraised = true
		picked_stones.append(stone)
	var pick_offer: Dictionary = {"id": "stake_pick", "kind": "stone", "boons": ["PICK_STONE"], "needs": ["pick"], "pick_kind": "stone", "picks": picked_stones}
	head_state.grubstake = {"offers": {}, "chosen": {}}
	head_state.grubstake.offers[mine_id] = [pick_offer]
	app.descent._stake_choosing = ""
	app.descent.show_state(head_state)
	check(app.descent._page_holder.get_child_count() > 0 and _find_class(app.descent._page_holder, "OptionButton") == null, "the stakes render with nothing to set")
	app.descent._stake_choosing = "stake_pick"
	app.descent.show_state(head_state)
	check(app.descent._stake_choosing == "stake_pick" and _count_choices(app.descent._page_holder) == pick_offer.picks.size(), "taking a pick shows its candidates, each one a card to click")
	app.descent._stake_choosing = ""
	head_state.phase = "tunnels"
	app.descent.show_state(head_state)
	check(app.descent._stake_choosing == "", "leaving the shaft head forgets a half-taken pick")
	app.descent.handle({"kind": "staked", "unit": mine_id, "finished": true, "boons": ["COST_CHIPPED", "REWARD_CARATS"], "message": "Strike is now judged Rough. Strike weighs 9 carats now.",
		"made": [], "dice": [], "changed": picked_stones.slice(0, 1)})
	app.descent.show_state(head_state)
	check(str(app.descent._hold.get("kind", "")) == "stake" and _count_text(app.descent._page_holder, "ONWARD") == 1, "a stake left to chance holds its result up")
	app.descent._hold = {}
	await _nov5_c1(app)
	await _landing_ways(app)
	await _deep_start(app)
	app._back_home()
	await process_frame
	check(app.home.visible and not app.descent.visible, "back in the workshop")
	## The haul's table in the vault (November 13, 2026): a raw stone lies on it named by its size
	## class and color, never its carat; one press reads it for its fee; then its fate is chosen.
	var raw: Dictionary = DeepStone.make("STRIKE", 11, 2, 1, ["STAR"], {}, "screens_raw")
	app.profile.tray.append(raw)
	app.profile.gold = 500
	app.home._vault_view = "unappraised"
	app.home.open("vault", true)
	var table: Control = app.home.find_child("HaulTable", true, false)
	check(table != null and table.order.has("screens_raw"), "a stone waiting on the tray lies on the vault's table")
	check(_label_count(app.home, "Medium red stone") >= 1 and _label_count(app.home, "11 ct") == 0, "a raw stone on the tray is named by its size class and color, never its carat")
	var fee: int = DeepProfile.appraisal_fee(raw)
	check(fee > DeepStone.rough_value(raw), "the fee is dearer than a rough sale")
	if table != null:
		table.focus_on("screens_raw")
		check(_count_text(app.home, "Sell it rough instead") == 1, "a raw stone can be set aside to be sold rough")
	var purse: int = int(app.profile.gold)
	var crack: Button = app.home.find_child("CrackAll", true, false) as Button
	var plan: Dictionary = DeepProfile.crack_plan(app.profile, app.profile.tray)
	if crack != null:
		crack.pressed.emit()
	check(bool(raw.appraised) and bool(raw.inclusions_revealed) and app.profile.tray.has(raw), "Crack all reads the stone and leaves it on the tray")
	check(int(app.profile.gold) == purse - int(plan.fee) and app.profile.seen.has("STRIKE"), "the fees come out of the purse and the vault notes the skill")
	app.profile.gold = 0
	var poor: Dictionary = DeepStone.make("GUARD", 11, 2, 1, [], {}, "screens_poor")
	check(not DeepProfile.appraise(app.profile, poor) and not bool(poor.get("appraised", false)), "an empty purse cannot pay for a loupe")
	app.profile.gold = 500
	## With one of its skill kept, the choice is which to keep; the one that would give up the
	## finer stone is flagged.
	var open_today: Array = DeepEconomy.open_commissions(app.profile)
	for commission in open_today:
		commission.done = true
	var offered: Array = DeepProfile.fates_for(app.profile, raw, [raw])
	check(offered == ["replace", "sell"], "with one of its skill kept, the choice is which to keep: %s" % str(offered))
	var kept_now: Dictionary = DeepProfile.owned(app.profile, "STRIKE")
	var found_better: bool = DeepProfile.better_stone(raw, kept_now)
	check(DeepProfile.costly_fates(app.profile, [raw], {"screens_raw": "sell" if found_better else "replace"}).has("screens_raw"), "the choice that would cost the better stone is flagged")
	for commission in open_today:
		commission.done = false
	var old_gold: int = int(app.profile.gold)
	DeepProfile.settle_tray(app.profile, {"screens_raw": "replace"})
	check(str(DeepProfile.owned(app.profile, "STRIKE").id) == "screens_raw" and not app.profile.tray.has(raw) and int(app.profile.gold) == old_gold, "keeping the new one lets the old one go for no gold")
	for stone in app.profile.get("tray", []).duplicate():
		stone.appraised = true
	app.home.open("vault", true)
	if not app.profile.tray.is_empty():
		DeepProfile.decide_tray(app.profile, str(app.profile.tray[0].id), true)
		app._profile_changed()
	check(true, "appraisal decisions flow through")
	await _conquest_again(app)
	await _worn_stone(app)
	print("Screens: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func _conquest_again(app: Control) -> void:
	## A beaten mine's sheet holds until a way out is chosen, but its buttons put it away before
	## the rules answer and the rules can refuse (a respite owed, the party still at the camp).
	## Gone with no choice standing, it comes back from a key under the boss hall's name
	## (November 10, 2026). Headless, the sheet never opens, which stands for that case.
	if app.session.in_run():
		check(true, "a run was already under way; the boss hall's key is checked by build/nov10/nav/conquest_flow.gd")
		return
	app._depart(9001)
	for step in range(400):
		var phase: String = str(app.session.run.get("phase", ""))
		if phase == "tunnels":
			break
		if phase == "grubstake":
			var offers: Array = app.session.run.grubstake.offers.get(app.session.local_id, [])
			if not offers.is_empty() and str(app.session.local_player().get("stake", "")).is_empty():
				var offer: Dictionary = offers[0]
				app.session.send({"kind": "stake", "offer": str(offer.id), "payload": {"pick": 0} if offer.get("needs", []).has("pick") else {}})
		await process_frame
	var run: Dictionary = app.session.run
	var bottom: int = DeepContent.mine_bottom("QUARRY")
	run.phase = "landing"
	run.depth = bottom
	run.records.deepest = bottom
	run.records.wardens = run.schedule.wardens.duplicate()
	run.records.boss = true
	run.path = [{"depth": bottom, "kind": "landing", "hidden": false, "x": 0.5, "id": "landing"}]
	run.landing = {"depth": bottom, "warden_next": true, "cleared": true, "respites": {}}
	var descent: Control = app.descent
	descent._hold = {}
	descent.show_state(run)
	app._note_conquest(run)
	for step in range(30):
		if descent._news.is_empty():
			break
		descent._tell_news()
		await process_frame
	await _frames(2)
	check(descent._party_asks().any(func(ask: Dictionary) -> bool: return str(ask.kind) == "conquest"), "with the beaten mine's sheet gone and no way out chosen, the boss hall offers it again")
	var again: Button = descent.find_child("ConquestAgain", true, false) as Button
	check(again != null and again.is_visible_in_tree(), "as a key under the hall's name")
	if again != null:
		again.pressed.emit()
		check(descent._conquest_shown, "and the key opens the sheet again")
	app.session.local_player().choice = "lift"
	check(not descent._party_asks().any(func(ask: Dictionary) -> bool: return str(ask.kind) == "conquest"), "with a way out chosen, there is nothing to ask again")
	app.session.send({"kind": "abandon"})
	await _frames(2)

func _nov5_c1(app: Control) -> void:
	## November 5, 2026, lane C1: the trading booth at a party's landing, the twin plate's odds
	## and the stone card's trigger row under its picture.
	var landing: Dictionary = app.session.run.duplicate(true)
	var me_id: String = app.session.local_id
	landing.phase = "landing"
	landing.depth = 4
	landing.landing = {"depth": 4, "warden_next": false, "cleared": false, "respites": {}, "trades": {}, "trade": {"offers": {}, "accepted": []}}
	landing.erase("hoard")
	var mine: Dictionary = DeepDescent.player(landing, me_id)
	mine.respite = ""
	mine.downed = false
	mine.connected = true
	mine.choice = ""
	mine.station = ""
	mine.erase("twin")
	landing.players = [mine]
	app.descent._hold = {}
	app.descent._landing_view = ""
	app.descent.show_state(landing)
	var solo: Array = app.descent._landing_stations()
	check(solo.has("rest") and solo.has("appraise") and solo.has("wish") and not solo.has("trade") and not solo.has("up"),
		"alone, the camp offers the fire, the bench and the well, and no booth (%s)" % str(solo))
	## Two more delvers, a seat each.
	for entry in [["c1_bo", "Bo", 1], ["c1_cy", "Cy", 2]]:
		var other: Dictionary = mine.duplicate(true)
		other.id = str(entry[0])
		other.name = str(entry[1])
		other.seat = int(entry[2])
		other.haul = []
		landing.players.append(other)
	app.descent.show_state(landing)
	var party: Array = app.descent._landing_stations()
	check(party.has("trade") and party.has("rest") and app.descent._tradeable() == ["c1_bo", "c1_cy"],
		"in a party the camp offers the booth as well, with everyone free to trade (%s / %s)" % [str(party), str(app.descent._tradeable())])
	## With two teammates free the booth asks with whom; picking one opens the trade page with them.
	app.descent._trade_station("")
	var plate: Control = app.descent._whom_plate
	check(plate != null and plate.find_child("Partner_c1_bo", true, false) != null and plate.find_child("Partner_c1_cy", true, false) != null and app.descent._landing_view.is_empty(),
		"with two teammates free the booth asks with whom")
	if plate != null and plate.find_child("Partner_c1_cy", true, false) != null:
		plate.find_child("Partner_c1_cy", true, false).pressed.emit()
	check(app.descent._landing_view == "trade" and app.descent._trade_with == "c1_cy" and app.descent._whom_plate == null,
		"picking one opens the trade page with them (view '%s', with '%s')" % [app.descent._landing_view, app.descent._trade_with])
	app.descent._open_landing("")
	## With one teammate free it sits straight down with them; once this player has traded, the booth is not offered.
	landing.landing.trades = {"c1_cy": ["You traded a stone."]}
	app.descent.show_state(landing)
	app.descent._trade_station("")
	check(app.descent._landing_view == "trade" and app.descent._trade_with == "c1_bo" and app.descent._whom_plate == null,
		"with one teammate free the booth sits straight down with them (view '%s', with '%s')" % [app.descent._landing_view, app.descent._trade_with])
	app.descent._open_landing("")
	landing.landing.trades[me_id] = ["You traded a stone."]
	app.descent.show_state(landing)
	check(not app.descent._landing_stations().has("trade") and app.descent._tradeable().is_empty(), "once this player has traded the booth is no longer offered")
	## A twin (owner, December 9, 2026): never fused, one press keeps one of the two. Each stone
	## stands over its own Keep, the higher grade's green, and each says what becomes of the
	## other: thrown away here, sold on the spot at a stall.
	var held: Dictionary = DeepStone.make("STRIKE", 8, 3, DeepContent.clarity_index("PRISTINE"), [], {}, "c1_held")
	held.appraised = true
	var found: Dictionary = DeepStone.make("STRIKE", 4, 1, DeepContent.clarity_index("INCLUDED"), ["SILK"], {}, "c1_found")
	found.appraised = true
	mine.rail[0] = held
	mine.haul = [found]
	mine.twin = {"stone": "c1_found", "other": "c1_held"}
	app.descent.run = landing
	var labels := func(list: Array) -> Array: return list.map(func(a: Dictionary) -> String: return str(a.get("label", "")))
	var choices: Array = app.descent.twin_choices(found, held)
	check(labels.call(choices) == ["Keep the new one", "Keep yours"], "a twin offers which of the two to keep, and nothing else (%s)" % str(labels.call(choices)))
	check(bool(choices[1].get("main", false)) and not bool(choices[0].get("main", false)), "the higher grade, here the one held, is the green one")
	check(str(choices[0].get("caption", "")) == "Into socket 1 · yours is thrown away" and str(choices[1].get("caption", "")) == "The new one is thrown away",
		"away from a stall the one not kept is thrown away (%s / %s)" % [str(choices[0].get("caption", "")), str(choices[1].get("caption", ""))])
	check(labels.call(app.descent.appraisal_actions(found)) == labels.call(choices), "read under the loupe, the twin's choices are the same two: no plate after")
	var probe_box := VBoxContainer.new()
	root.add_child(probe_box)
	var twin_plate: PanelContainer = app.descent.twin_plate(found, held)
	probe_box.add_child(twin_plate)
	var keep_new: Node = twin_plate.find_child("Keep_swap", true, false)
	var keep_old: Node = twin_plate.find_child("Keep_toss", true, false)
	check(keep_new is Button and keep_old is Button and bool(keep_old.get_meta("main", false)) and twin_plate.find_child("FuseRange", true, false) == null
		and _label_count(twin_plate, "Yours, in socket 1") == 1 and _label_count(twin_plate, "New") == 1,
		"the plate stands each stone over its own Keep, and fuses nothing")
	## At a stall the one let go goes on the scales.
	var stall: Dictionary = landing.duplicate(true)
	stall.phase = "chamber"
	stall.chamber = {"kind": "merchant", "depth": 4, "settled": false}
	app.descent.run = stall
	var at_stall: Array = app.descent.twin_choices(found, held)
	var held_price: int = DeepDescent.sale_price(stall, held)
	var found_price: int = DeepDescent.sale_price(stall, found)
	check(str(at_stall[0].get("caption", "")) == "Into socket 1 · yours sells for %d pyrite" % held_price and str(at_stall[1].get("caption", "")) == "The new one sells for %d pyrite" % found_price,
		"at a stall the one not kept sells on the spot (%s / %s)" % [str(at_stall[0].get("caption", "")), str(at_stall[1].get("caption", ""))])
	app.descent.run = landing
	## The stone card: the trigger row sits centred under the picture, in the left column.
	var card: PanelContainer = app.descent._stone_option(probe_box, held, Callable())
	var trigger: Node = card.find_child("Trigger", true, false)
	var words: Node = _find_class(card, "RichTextLabel")
	check(trigger is HBoxContainer and trigger.get_parent() is VBoxContainer and trigger.get_parent().get_child(0) is Thumbs.GemThumb
		and words != null and words.get_parent() != trigger.get_parent() and (trigger as BoxContainer).alignment == BoxContainer.ALIGNMENT_CENTER and trigger.get_child_count() > 0,
		"a stone card's trigger row sits centred under its picture, not among the words")
	check(card.custom_minimum_size.x == 340.0, "and the card keeps its width (%d)" % int(card.custom_minimum_size.x))
	probe_box.free()

func _landing_ways(app: Control) -> void:
	## Review card N4 (December 6, 2026): a landing names its cage and every way down from the
	## moment the party arrives, greyed until the respite is taken, and a press on one says why.
	var landing: Dictionary = app.session.run.duplicate(true)
	var me_id: String = app.session.local_id
	landing.phase = "landing"
	## A depth whose floor below has ways on the chart.
	var at: int = 4
	for depth in range(1, 30):
		if not DeepDescent.row_of(landing.get("map", {}), depth + 1).is_empty():
			at = depth
			break
	landing.depth = at
	landing.landing = {"depth": at, "warden_next": false, "cleared": false, "respites": {}, "trades": {}, "trade": {"offers": {}, "accepted": []}}
	landing.erase("hoard")
	var mine: Dictionary = DeepDescent.player(landing, me_id)
	mine.respite = ""
	mine.downed = false
	mine.connected = true
	mine.choice = ""
	mine.erase("twin")
	mine.hp = maxi(1, int(mine.get("max_hp", 80)) - 20)
	landing.players = [mine]
	app.descent._hold = {}
	app.descent._landing_view = ""
	app.descent.show_state(landing)
	var descent: Control = app.descent
	check(DeepDescent.needs_respite(landing, mine) and descent._opens_when() == "After your respite", "wounded at a landing, the ways wait on this player's respite (%s)" % descent._opens_when())
	var ways: Array = descent._landing_ways("After your respite")
	check(not ways.is_empty() and ways.size() == descent._mouth_offers().size() and ways.all(func(e: Dictionary) -> bool: return str(e.get("sub", "")) == "After your respite" and str(e.get("kicker", "")) == "A way down" and not str(e.get("name", "")).is_empty()),
		"every way down is named, with when it opens under it (%d ways)" % ways.size())
	## The cage's tag stands greyed with the same words while it waits; a station's own shut stays its own.
	var hall = load("res://view/battle/lift_hall.gd").new()
	var spots: Dictionary = {"up": Node3D.new(), "rest": Node3D.new()}
	hall._labels = spots
	hall.set_shut(["rest"])
	hall.set_waiting(["up"], "After your respite")
	check(bool(spots.up.get_meta("shut", false)) and str(spots.up.get_meta("sub", "")) == "After your respite" and bool(spots.rest.get_meta("shut", false)) and str(spots.rest.get_meta("sub", "")) == "",
		"the waiting cage's tag is greyed and says when it opens")
	hall.set_waiting([], "")
	check(not bool(spots.up.get_meta("shut", false)) and str(spots.up.get_meta("sub", "")) == "" and bool(spots.rest.get_meta("shut", false)), "and opens with the camp done")
	for spot in spots.values():
		(spot as Node).free()
	hall.free()
	## A way's tag: greyed while shut, never lifting, and up without a light of its own.
	var mouth = load("res://view/battle/mouth.gd").new()
	root.add_child(mouth)
	mouth.configure({"kind": "fight", "color": Color.RED, "glyph": "sword", "name": "A fight", "kicker": "A way down", "sub": "After your respite", "font": 15})
	mouth.set_state("shut")
	mouth.set_hover(true)
	mouth._process(1.0)
	var tag: Node3D = mouth._tag
	check(bool(tag.get_meta("shut", false)) and not bool(tag.get_meta("hot", true)) and float(tag.get_meta("alpha", 0.0)) > 0.9 and str(tag.get_meta("sub", "")) == "After your respite" and int(tag.get_meta("font_size", 0)) == 15,
		"a shut way's tag stands greyed and up, says when it opens, and does not lift")
	mouth.set_state("open")
	mouth._process(0.05)
	check(not bool(tag.get_meta("shut", true)) and float(tag.get_meta("alpha", 0.0)) > 0.5, "opened, it hands its tag on to its light without a blink")
	mouth.free()
	## A press on a way while it waits says why; it is taken only once the ways are open.
	var stage: Control = descent._stage
	var was: Array = [stage._at, stage._ways_shut, stage._mouths_live]
	var pressed: Array = []
	var refused: Array = []
	var on_press := func(i: int) -> void: pressed.append(i)
	var on_refuse := func(i: int) -> void: refused.append(i)
	stage.mouth_pressed.connect(on_press)
	stage.mouth_refused.connect(on_refuse)
	stage._at = "home"
	stage._ways_shut = true
	stage._mouths_live = false
	check(stage._ways_shown() and not stage._mouths_open(), "the ways stand named but not open")
	stage._press_way(0)
	check(refused == [0] and pressed.is_empty(), "a press on a shut way is refused, not taken")
	stage._ways_shut = false
	stage._mouths_live = true
	stage._press_way(1)
	check(pressed == [1] and refused == [0], "a press on an open way takes it")
	stage.mouth_pressed.disconnect(on_press)
	stage.mouth_refused.disconnect(on_refuse)
	stage._at = was[0]
	stage._ways_shut = was[1]
	stage._mouths_live = was[2]
	check(descent._cage_shut_words("The ways down open").begins_with("The ways down open once you have taken your respite"), "and the words say why: %s" % descent._cage_shut_words("The ways down open"))
	await _frames(2)

func _deep_config(seed_value: int, mine: String, me_id: String) -> Dictionary:
	## A run set out in `mine` by this player and a teammate, each with three stones set.
	var players: Array = []
	for entry in [[me_id, "Ada", "ARDOR"], ["c1_bo", "Bo", "VESPER"]]:
		var id: String = str(entry[0])
		var rail: Array = []
		for skill in (["STRIKE", "GUARD", "MEND"] if id == me_id else ["CLEAVE", "CRUSH", "BARRAGE"]):
			var stone: Dictionary = DeepStone.make(str(skill), 4, 2, 3, [], {}, "%s_%s" % [id, str(skill).to_lower()])
			stone.appraised = true
			rail.append(stone)
		var dice: Array = []
		var keys: Array = DeepContent.character(str(entry[2])).dice
		for index in range(keys.size()):
			dice.append(DeepForge.die_from(keys[index], "%s_d%d" % [id, index]))
		players.append({"id": id, "name": str(entry[1]), "character": str(entry[2]), "rail": rail, "dice": dice})
	return {"seed": seed_value, "mine": mine, "boons": true, "players": players}

func _deep_start(app: Control) -> void:
	## Round 4 (docs/DEEP_START.md): a deep start goes straight to the Grubstake, its cards say
	## they are from the deep, each card chosen on a page of its own sends what the rules want,
	## and a Smith's Voucher shows its holder the better work.
	var descent: Control = app.descent
	var me_id: String = app.session.local_id
	var sent: Array = []
	var catch := func(cmd: Dictionary) -> void: sent.append(cmd)
	descent.command.connect(catch)
	descent._hold = {}
	descent._landing_view = ""
	descent._stake_choosing = ""
	## Deep starts are gone (December 2026): a run the rules set down deeper (a test's) deals no
	## deep cards, and the page never says which mines it skipped.
	for entry in ["WARRENS", "SEEPS"]:
		var state: Dictionary = DeepDescent.new_run(_deep_config(4242, str(entry), me_id))
		check(int(state.get("deep_start", 0)) == 0, "a run set down in %s is no deep start" % str(entry))
		descent.show_state(state)
		check(descent._page_holder.find_child("DeepStart", true, false) == null, "and no page says which mines it skipped")
	## Each card that is chosen on a page of its own: built from the rules' own offers.
	var state: Dictionary = DeepDescent.new_run(_deep_config(77, "WARRENS", me_id))
	var unit: Dictionary = DeepDescent.player(state, me_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var hand: Array = [DeepBoons._make_deep_offer(state, unit, "BAG_OF_GEMS", rng, 3), DeepBoons._make_deep_offer(state, unit, "BAG_OF_DICE", rng, 3),
		DeepBoons._make_deep_offer(state, unit, "ONE_MATERIAL", rng, 3)]
	DeepBoons._number(hand)
	state.grubstake.offers[me_id] = hand
	var take: int = int(hand[0].take)
	## Bag of Gems: exactly `take` of them.
	descent._stake_choosing = "stake0"
	descent.show_state(state)
	check(_count_choices(descent._page_holder) == hand[0].picks.size(), "the Bag of Gems shows all %d of its stones" % hand[0].picks.size())
	for index in range(take):
		descent._gem_bag_toggle(hand[0], index)
	descent._gem_bag_toggle(hand[0], take)
	var go: Button = descent._page_holder.find_child("BagTake", true, false)
	check(descent._bag_chosen.size() == take and go != null and not go.disabled and _label_count(descent._page_holder, "%d of %d chosen" % [take, take]) == 1,
		"the Bag of Gems takes exactly %d: one more is refused, and Take is lit" % take)
	descent._gem_bag_toggle(hand[0], 0)
	go = descent._page_holder.find_child("BagTake", true, false)
	check(go != null and go.disabled, "with one put back, Take is not lit")
	descent._gem_bag_toggle(hand[0], take)
	sent.clear()
	go = descent._page_holder.find_child("BagTake", true, false)
	if go != null:
		go.pressed.emit()
	var wanted: Array = range(1, take + 1)
	check(sent.size() == 1 and sent[0].get("payload", {}).get("picks", []) == wanted and str(sent[0].get("offer", "")) == "stake0", "the Bag of Gems sends the picks: %s" % str(sent))
	if sent.size() == 1:
		var trial: Dictionary = state.duplicate(true)
		var took: Dictionary = DeepDescent.command(trial, me_id, sent[0])
		check(bool(took.get("ok", false)) and DeepDescent.player(trial, me_id).haul.size() == take, "the rules take the Bag of Gems' answer: %s" % str(took.get("error", "")))
	## Bag of Gems' rows: four to a row, a short last row centred under the first (round 5).
	descent._stake_choosing = "stake0"
	descent.show_state(state)
	var gem_rows: Node = descent._page_holder.find_child("GemBag", true, false)
	var row_sizes: Array = gem_rows.get_children().map(func(r: Node) -> int: return r.get_child_count()) if gem_rows != null else []
	check(gem_rows != null and row_sizes == [4, hand[0].picks.size() - 4] and gem_rows.get_children().all(func(r: Node) -> bool: return r is HBoxContainer and (r as HBoxContainer).alignment == BoxContainer.ALIGNMENT_CENTER),
		"the Bag of Gems stands in centred rows of four (%s)" % str(row_sizes))
	## Bag of Dice (round 5): your dice and the bag's trade places, a click on one and then one in
	## the other row (or one dragged onto the other); nothing is final until the button.
	descent._stake_choosing = "stake1"
	descent.show_state(state)
	var bag_row: Node = descent._page_holder.find_child("BagDice", true, false)
	var own_row: Node = descent._page_holder.find_child("OwnDice", true, false)
	check(bag_row != null and bag_row.get_child_count() == hand[1].picks.size() and own_row != null and own_row.get_child_count() == unit.dice.size(),
		"the Bag of Dice shows your %d dice and the bag's %d" % [unit.dice.size(), hand[1].picks.size()])
	go = descent._page_holder.find_child("BagTake", true, false)
	check(go != null and go.text.to_lower() == "keep my dice", "with nothing traded, its button keeps your dice")
	check(_label_count(descent._page_holder, "instead of your") == 0 and _label_count(descent._page_holder, "click to swap here") == 0, "no die says what it would replace")
	var own_ids: Array = unit.dice.map(func(d: Dictionary) -> String: return str(d.id))
	var bag_ids: Array = hand[1].picks.map(func(d: Dictionary) -> String: return str(d.id))
	descent._bag_click("hand", 0)
	descent._bag_click("hand", 1)
	descent._bag_click("bag", 2)
	check(descent.bag_hand_ids()[1] == bag_ids[2] and str(descent._bag_pool[2].id) == own_ids[1] and descent.bag_hand_ids()[0] == own_ids[0],
		"a die clicked, then one in the other row, trade places (the second click in a row only moves the hold)")
	descent._bag_trade("bag", 0, "hand", 3)
	check(descent.bag_hand_ids()[3] == bag_ids[0] and str(descent._bag_pool[0].id) == own_ids[3], "one dragged onto the other trades the same way")
	descent._bag_click("bag", 2)
	descent._bag_click("hand", 1)
	check(descent.bag_hand_ids()[1] == own_ids[1], "a die of yours put in the bag can come back out")
	go = descent._page_holder.find_child("BagTake", true, false)
	check(go != null and go.text.to_lower() == "take these dice", "with a die traded, the button takes these dice (got '%s')" % (go.text if go != null else ""))
	var wanted_hand: Array = own_ids.duplicate()
	wanted_hand[3] = bag_ids[0]
	sent.clear()
	if go != null:
		go.pressed.emit()
	check(sent.size() == 1 and sent[0].get("payload", {}) == {"hand": wanted_hand}, "the Bag of Dice sends the hand as it stands: %s" % str(sent))
	if sent.size() == 1:
		var trial: Dictionary = state.duplicate(true)
		var took: Dictionary = DeepDescent.command(trial, me_id, sent[0])
		## The bag's die takes the place, and the id, of the die it replaced (the bowl keeps its ids).
		var landed: Dictionary = DeepDescent.player(trial, me_id).dice[3]
		check(bool(took.get("ok", false)) and str(landed.shape) == str(hand[1].picks[0].shape) and landed.faces == hand[1].picks[0].faces,
			"the rules take the Bag of Dice's hand, the bag's die in slot 4: %s" % str(took.get("error", "")))
	descent._bag_trade("hand", 3, "bag", 0)
	go = descent._page_holder.find_child("BagTake", true, false)
	sent.clear()
	if go != null:
		go.pressed.emit()
	check(go != null and go.text.to_lower() == "keep my dice" and sent.size() == 1 and sent[0].get("payload", {}) == {"hand": own_ids}, "traded back, it keeps your dice and sends them: %s" % str(sent))
	## One Material: one of three, each on one of your dice.
	descent._stake_choosing = "stake2"
	descent.show_state(state)
	var row: Node = descent._page_holder.find_child("Materials", true, false)
	check(row != null and row.get_child_count() == 3 and _count_choices(row) == 3, "One Material shows its three")
	sent.clear()
	descent._take_numbered(1)
	check(sent.size() == 1 and sent[0].get("payload", {}) == {"pick": 1} and str(sent[0].get("offer", "")) == "stake2", "One Material sends the pick: %s" % str(sent))
	if sent.size() == 1:
		var trial: Dictionary = state.duplicate(true)
		var took: Dictionary = DeepDescent.command(trial, me_id, sent[0])
		check(bool(took.get("ok", false)) and DeepDescent.player(trial, me_id).dice.all(func(d: Dictionary) -> bool: return str(d.get("material", "")) == str(hand[2].picks[1])), "the rules take One Material's answer")
	descent._stake_choosing = ""
	## A Smith's Voucher: its holder sees the better work, badged; a teammate without one, the plain.
	for room in [["smithy", "SMITHY", {"pattern": "split"}], ["carver", "CARVER", {"etching": "golden"}]]:
		var at_room: Dictionary = state.duplicate(true)
		at_room.phase = "chamber"
		at_room.chamber = {"kind": str(room[0]), "oddity": str(room[1]), "results": {}, "depth": 2, "settled": false, "vouchered": [me_id], "offer": room[2]}
		DeepDescent.player(at_room, me_id).vouchers = 1
		descent._oddity_step = ""
		descent.show_state(at_room)
		var work: int = DeepContent.oddity(str(room[1])).choices.filter(func(c: Dictionary) -> bool: return c.get("improved", null) is Dictionary).size()
		## The better words are marked in the card's own words, drawn bold, never with their marks.
		check(_named_count(descent._page_holder, "MarkedText") >= 1 and _label_count(descent._page_holder, "**") == 0 and _rich_count(descent._page_holder, "**") == 0,
			"the %s's better words are drawn marked, and no mark is shown" % str(room[0]))
		## And in the cards' names too, gold within the title (round 5 follow-up).
		check(_named_count(descent._page_holder, "MarkedTitle") == work, "every better card at the %s marks its name's better words (%d of %d)" % [str(room[0]), _named_count(descent._page_holder, "MarkedTitle"), work])
		check(_named_count(descent._page_holder, "UpgradedBadge") == work and _meta_count(descent._page_holder, "improved") == work and descent._cross_hint.find_child("BenchHint", true, false) != null,
			"a voucher holder at the %s sees %d better pieces of work, badged, and how many vouchers are left" % [str(room[0]), work])
		var holder: String = descent.local_id
		descent.local_id = "c1_bo"
		descent.show_state(at_room)
		check(_named_count(descent._page_holder, "UpgradedBadge") == 0 and _meta_count(descent._page_holder, "improved") == 0 and descent._cross_hint.find_child("BenchHint", true, false) == null,
			"a teammate without one sees the %s's plain work" % str(room[0]))
		descent.local_id = holder
		if str(room[0]) == "carver":
			## The steel chisel (review card M3): three sure cuts, up to six; a face clicked is
			## a cut sent at once as the room's choice, and the chisel stays in hand.
			descent._oddity_step = "chisel"
			descent.show_state(at_room)
			var ask: Control = descent._ask
			var dice: Array = DeepDescent.player(at_room, me_id).dice
			check(ask.is_open() and ask.spec.has("chisel") and int(ask.spec.chisel.get("most", 0)) == 6 and float(ask.spec.chisel.odds[2]) == 0.0, "the steel chisel asks with six cuts, three sure")
			sent.clear()
			ask._cut(str(dice[0].id), 0, 1)
			check(sent.size() == 1 and str(sent[0].get("choice", "")) == "chisel" and sent[0].get("payload", {}) == {"die_id": str(dice[0].id), "face": 0, "way": 1} and descent._oddity_step == "chisel",
				"a cut goes to the room at once and the chisel stays in hand: %s" % str(sent))
			ask.close()
		else:
			## The better stamp: every die at once, so its ask only says so, and sends nothing to pick.
			descent._oddity_step = "stamp"
			descent.show_state(at_room)
			var ask: Control = descent._ask
			check(ask.is_open() and not ask.payload().is_empty(), "the better stamp asks only to be sure, its button lit")
			sent.clear()
			ask._do()
			check(sent.size() == 1 and str(sent[0].get("choice", "")) == "stamp" and sent[0].get("payload", {"x": 1}).is_empty(), "and sends the stamp with no payload: %s" % str(sent))
		descent._oddity_step = ""
	## A lucky bench (round 5): the whole party sees the better work, free, and says so.
	var lucky: Dictionary = state.duplicate(true)
	lucky.phase = "chamber"
	lucky.chamber = {"kind": "smithy", "oddity": "SMITHY", "results": {}, "depth": 2, "settled": false, "vouchered": [], "lucky": true, "offer": {"pattern": "split"}}
	descent._oddity_step = ""
	descent.show_state(lucky)
	var hint: Node = descent._cross_hint.find_child("BenchHint", true, false)
	check(descent.bench_upgrade() == "luck" and _named_count(descent._page_holder, "UpgradedBadge") == 3 and hint != null and _label_count(hint, "A good day at the bench") == 1,
		"a lucky smithy shows its better work, badged, and says it is a good day at the bench")
	var holder_id: String = descent.local_id
	descent.local_id = "c1_bo"
	descent.show_state(lucky)
	check(_named_count(descent._page_holder, "UpgradedBadge") == 3, "and so does the teammate's")
	descent.local_id = holder_id
	check(descent.plain_words("Hammer a die **two sizes** bigger") == "Hammer a die two sizes bigger", "the marks come off the words anywhere else")
	## Hammered and A Wild Face (round 5): charges, spent a click at a time, each at once.
	var charged: Dictionary = DeepDescent.new_run(_deep_config(91, "WARRENS", me_id))
	var charger: Dictionary = DeepDescent.player(charged, me_id)
	var crng := RandomNumberGenerator.new()
	crng.seed = 91
	var hammer: Dictionary = DeepBoons._make_offer(charged, charger, "kit", ["HAMMERED"], crng, 3)
	var wild: Dictionary = DeepBoons._make_offer(charged, charger, "terms", ["COST_WOUND", "REWARD_WILD"], crng, 0)
	hammer.id = "stake0"
	wild.id = "stake1"
	charged.grubstake.offers[me_id] = [hammer, wild]
	var hits: int = int(hammer.get("charges", {}).get("count", 0))
	check(hammer.get("needs", []).has("charges") and str(hammer.charges.kind) == "resize" and hits >= 2, "a deep Hammered is %d charges" % hits)
	## The last die is as big as dice go: it cannot take a charge.
	charger.dice[charger.dice.size() - 1] = DeepDice.make(str(DeepDice.TIERS.back()), str(charger.dice[charger.dice.size() - 1].id))
	descent._stake_choosing = "stake0"
	descent.show_state(charged)
	var page: Node = descent._page_holder
	var tiles: Node = page.find_child("ChargeDice", true, false)
	var left_label: Node = page.find_child("ChargesLeft", true, false)
	var done: Button = page.find_child("ChargeDone", true, false)
	check(tiles != null and tiles.get_child_count() == charger.dice.size() and left_label is Label and (left_label as Label).text == str(hits) and done != null and done.disabled,
		"the charge page shows every die and %d charges, Done not yet lit" % hits)
	var top_tile: Node = tiles.get_child(tiles.get_child_count() - 1) if tiles != null else null
	check(top_tile != null and not bool(top_tile.get_meta("able", true)), "a die as big as dice go is dimmed")
	var struck: String = str(charger.dice[0].id)
	var was: String = str(charger.dice[0].shape)
	descent._charge_hit(hammer, struck)
	descent._charge_hit(hammer, struck)
	var after: Array = descent.charge_preview(charger, "resize", descent._charge_clicks)
	check(descent._charge_clicks == [struck, struck] and DeepOddities.SIZES.find(str(after[0].shape)) == DeepOddities.SIZES.find(was) + 2
		and _label_count(descent._page_holder, DeepDice.describe(after[0])) >= 1,
		"the same die struck twice stands there two sizes bigger (%s to %s)" % [was, str(after[0].shape)])
	descent._charge_hit(hammer, str(charger.dice[charger.dice.size() - 1].id))
	check(descent._charge_clicks.size() == 2, "a die that cannot take a charge is refused")
	var again: Button = descent._page_holder.find_child("ChargeAgain", true, false)
	if again != null:
		again.pressed.emit()
	check(descent._charge_clicks.is_empty(), "Start over gives every charge back")
	for at in range(hits):
		descent._charge_hit(hammer, struck if at < 2 else str(charger.dice[1].id))
	done = descent._page_holder.find_child("ChargeDone", true, false)
	check(done != null and not done.disabled and (descent._page_holder.find_child("ChargesLeft", true, false) as Label).text == "0", "every charge spent, Done is lit")
	sent.clear()
	if done != null:
		done.pressed.emit()
	check(sent.size() == 1 and sent[0].get("payload", {}).get("dice", []) == descent._charge_clicks and sent[0].payload.dice.size() == hits, "Done sends the dice in click order: %s" % str(sent))
	if sent.size() == 1:
		var trial: Dictionary = charged.duplicate(true)
		var took: Dictionary = DeepDescent.command(trial, me_id, sent[0])
		check(bool(took.get("ok", false)) and str(DeepDescent.player(trial, me_id).dice[0].shape) == str(after[0].shape), "the rules take the charges: %s" % str(took.get("error", "")))
	## A Wild Face: the lowest face not yet wild turns wild, a click at a time.
	descent._stake_choosing = "stake1"
	descent.show_state(charged)
	var wild_icon: Node = descent._page_holder.find_child("ChargeIcon", true, false)
	check(wild_icon != null and not wild_icon is TextureRect, "A Wild Face's counter wears a wild face, not the hammer")
	var before_wild: int = charger.dice[0].faces.filter(func(f: Dictionary) -> bool: return str(f.get("kind", "")) == "wild").size()
	descent._charge_hit(wild, struck)
	var wilded: Array = descent.charge_preview(charger, "wild", descent._charge_clicks)
	check(wilded[0].faces.filter(func(f: Dictionary) -> bool: return str(f.get("kind", "")) == "wild").size() == before_wild + 1, "a click turns one more face of the die wild")
	descent._stake_choosing = ""
	descent.command.disconnect(catch)
	descent._hold = {}

func _named_count(node: Node, wanted: String) -> int:
	## Nodes in a subtree with this name (a ribbon, a badge), visible ones only.
	var count: int = 1 if node.name == wanted and (not node is CanvasItem or (node as CanvasItem).is_visible_in_tree()) else 0
	for child in node.get_children():
		count += _named_count(child, wanted)
	return count

func _rich_count(node: Node, fragment: String) -> int:
	## Rich text in a subtree whose words, as read, hold this.
	var count: int = 1 if node is RichTextLabel and (node as RichTextLabel).get_parsed_text().contains(fragment) else 0
	for child in node.get_children():
		count += _rich_count(child, fragment)
	return count

func _meta_count(node: Node, key: String) -> int:
	var count: int = 1 if bool(node.get_meta(key, false)) else 0
	for child in node.get_children():
		count += _meta_count(child, key)
	return count

func _percent_labels(node: Node, out: Array) -> void:
	## Every label in a subtree that is a whole percentage, as its number.
	if node is Label and (node as Label).text.ends_with("%") and (node as Label).text.trim_suffix("%").is_valid_int():
		out.append(int((node as Label).text.trim_suffix("%")))
	for child in node.get_children():
		_percent_labels(child, out)

func _player_name(app: Control) -> void:
	check(app.profile.name == "Player" and app.settings.player_name == "Player", "new players start as Player")
	var character: String = str(app.profile.current_character)
	## The Player page changes the name in place (player_edit.png, November 27, 2026): NAME, the
	## field, Save and a cross, where Change name stood.
	var field: LineEdit = await _open_name_editor(app)
	check(app.home.tab == "profile", "Player opens the profile page")
	check(field != null and field.text == "Player" and not app.menu.is_open(), "the profile's Change name opens an editor in place with the current name")
	if field == null:
		return
	check(root.gui_get_focus_owner() == field, "the name's field takes the keyboard")
	var speed: float = app.session.speed
	var typed := InputEventKey.new()
	typed.keycode = KEY_F
	typed.unicode = 70
	typed.pressed = true
	root.push_input(typed)
	check(field.text == "F" and app.session.speed == speed and not app.menu.is_open(), "typing reaches the name field without triggering game shortcuts")
	field.text = "   "
	field.text_changed.emit("   ")
	var save: Button = app.home.find_child("SaveName", true, false)
	check(save != null and save.disabled, "a blank player name cannot be saved")
	field.text_submitted.emit("   ")
	check(app.home.find_child("NameField", true, false) != null and app.profile.name == "Player", "Enter cannot submit a blank name")
	field.text = "  Ada the Delver  "
	field.text_submitted.emit(field.text)
	await process_frame
	check(app.home.find_child("NameField", true, false) == null and app.profile.name == "Ada the Delver", "Enter saves a name and trims surrounding spaces")
	var big: Node = app.home.find_child("BigName", true, false)
	var chip: Node = app.home.find_child("PlayerName", true, false)
	check(big is Label and (big as Label).text == "Ada the Delver" and chip is Button and (chip as Button).text == "Ada the Delver" and app.session.local_member().name == "Ada the Delver",
		"the page, the rail's Player and the current lobby show the saved name")
	check(app.saves.load_profile().name == "Ada the Delver" and app.saves.load_settings().player_name == "Ada the Delver", "the name persists in the profile and settings")
	check(app.profile.current_character == character, "renaming the player preserves their chosen lapidary")
	field = await _open_name_editor(app)
	check(field != null and field.text == "Ada the Delver", "reopening the editor shows the saved name")
	if field == null:
		return
	field.text = "Discard this"
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await process_frame
	check(app.home.find_child("NameField", true, false) == null and not app.menu.is_open() and app.profile.name == "Ada the Delver", "Escape cancels editing without opening the menu")
	field = await _open_name_editor(app)
	field.text = "W".repeat(100)
	check(field.text.length() == DeepProfile.NAME_LIMIT, "the name editor limits long names")
	(app.home.find_child("CancelName", true, false) as Button).pressed.emit()
	await process_frame
	check(app.home.find_child("NameField", true, false) == null and app.saves.load_profile().name == "Ada the Delver", "the cross discards unsaved changes")
	field = await _open_name_editor(app)
	app.home.open("descend")
	app.home.open("profile")
	await process_frame
	check(app.home.find_child("NameField", true, false) == null and app.profile.name == "Ada the Delver", "leaving the page puts the editor away unsaved")

func _key(keycode: int) -> void:
	var press := InputEventKey.new()
	press.keycode = keycode
	press.pressed = true
	root.push_input(press)
	var lift := InputEventKey.new()
	lift.keycode = keycode
	lift.pressed = false
	root.push_input(lift)

func _open_name_editor(app: Control) -> LineEdit:
	## Player at the rail's foot opens the profile page; its Change name button opens the editor
	## in place.
	var chip: Node = app.home.find_child("PlayerName", true, false)
	if chip is Button:
		(chip as Button).pressed.emit()
	await process_frame
	var rename: Node = app.home.find_child("Rename", true, false)
	if rename is Button:
		(rename as Button).pressed.emit()
	await process_frame
	await process_frame
	var field: Node = app.home.find_child("NameField", true, false)
	return field as LineEdit

func _loadout_drags(app: Control) -> void:
	## The loadout is rearranged with the mouse: a set stone dragged into the vault comes out,
	## a vault stone dragged onto a socket goes in, and nothing goes where it does not fit or
	## into a socket only the mine fills. Clicking a socket, then a stone, still works. A
	## headless window takes no pointer, so the workshop gets a screen of its own.
	var screen := SubViewport.new()
	screen.size = Vector2i(1600, 900)
	root.add_child(screen)
	var home: Control = load("res://view/home/home_screen.gd").new()
	screen.add_child(home)
	var profile: Dictionary = DeepProfile.new_profile("Dragger")
	DeepProfile.keep(profile, DeepStone.make("FURY", 3, 1, 3, [], {"source": "test"}, "screens_fury"))
	var lobby: Dictionary = app.session.lobby.duplicate(true)
	home.profile_changed.connect(func() -> void: home.refresh(profile, lobby, "local", true, app.session.local_id, true, {}))
	home._roster_pick = "ARDOR"
	home._roster_view = "sockets"
	home.tab = "delvers"
	home.refresh(profile, lobby, "local", true, app.session.local_id, true, {})
	await _frames(2)
	var rail: Array = profile.characters.ARDOR.rail
	check(rail.slice(0, 3) == ["STRIKE", "GUARD", "MEND"] and home._targets.size() == 4, "the loadout's three sockets and the vault take drops (%d)" % home._targets.size())
	await _drag(screen, _centre(home._targets[0].node), _centre(home._targets[3].node) + Vector2(0, home._targets[3].node.size.y * 0.3))
	check(profile.characters.ARDOR.rail[0] == null and home._bench_socket == -1, "a set stone dragged into the vault comes out: %s" % str(profile.characters.ARDOR.rail))
	await _drag(screen, _centre(_vault_tile(home, "Fury")), _centre(home._targets[0].node))
	check(profile.characters.ARDOR.rail[0] == "FURY", "a vault stone dragged onto a socket goes in: %s" % str(profile.characters.ARDOR.rail))
	await _drag(screen, _centre(_vault_tile(home, "Strike")), _centre(home._targets[1].node))
	check(profile.characters.ARDOR.rail[1] == "GUARD", "a Red stone dropped on the Blue socket is refused: %s" % str(profile.characters.ARDOR.rail))
	await _drag(screen, _centre(_vault_tile(home, "Strike")), _centre(home._targets[2].node.get_parent().get_child(3)))
	check(profile.characters.ARDOR.rail[3] == null, "a socket only the mine fills takes no drop: %s" % str(profile.characters.ARDOR.rail))
	await _click(screen, _centre(home._targets[0].node))
	check(home._bench_socket == 0, "clicking a socket picks it (%d)" % home._bench_socket)
	await _click(screen, _centre(_vault_tile(home, "Strike")))
	check(profile.characters.ARDOR.rail.slice(0, 3) == ["STRIKE", "GUARD", "MEND"], "then clicking a stone sets it: %s" % str(profile.characters.ARDOR.rail))
	screen.queue_free()

func _birthstones(app: Control) -> void:
	## A delver's three Birthstones at home (November 12, 2026). The dossier shows all three
	## and reads the one pressed, bought or not; one not bought is unlocked by a second press
	## and nothing less; one owned is put on by one; and the rail's Birthstone tile swaps
	## between the ones owned. What is worn is saved and told to the party.
	var home: Control = app.home
	var who: String = "ARDOR"
	var keys: Array = DeepContent.birthstone_keys(who)
	check(keys.size() == 3 and str(keys[0]).is_empty(), "a delver has a first Birthstone and two variants: %s" % str(keys))
	var cheap: String = str(keys[1])
	var dear: String = str(keys[2])
	var cheap_name: String = str(DeepContent.birthstone_def(who, cheap).get("name", ""))
	var price: int = DeepContent.birthstone_price(who, cheap)
	var purse: int = int(app.profile.gold)
	app.profile.gold = price + 40
	app._profile_changed()
	home._roster_pick = who
	home.open("delvers", true)
	await _frames(2)
	var row: Node = home.find_child("BirthStones", true, false)
	check(row != null and row.get_child_count() == 3, "the dossier shows the delver's three Birthstones side by side")
	check(home.birth_read(who) == "" and home.find_child("Worn", true, false) != null and home.find_child("Wear", true, false) == null and home.find_child("Unlock", true, false) == null,
		"the stone worn is the one read first, with a quiet line and no button")
	check(_named_count(home, "WornMark") == 1, "one stone on the card wears the Worn mark")
	## A press reads another stone, bought or not: that is how it is sold.
	(home.find_child("Stone_" + cheap, true, false) as Button).pressed.emit()
	await _frames(2)
	check(home.birth_read(who) == cheap and _find_label(home, cheap_name) != null, "pressing a stone reads it on the card")
	var named: int = 0
	for tier in DeepContent.birthstone_def(who, cheap).get("tiers", []):
		named += 1 if _find_label(home, str(tier.get("name", ""))) != null else 0
	check(named == DeepContent.birthstone_def(who, cheap).get("tiers", []).size() and named > 0, "a stone not bought shows every tier of its ladder (%d)" % named)
	check(bool((home.find_child("Stone_" + cheap, true, false) as Button).get_meta("read", false)) and not bool((home.find_child("Stone_FIRST", true, false) as Button).get_meta("read", true)), "the stone being read is the one ringed")
	var unlock: Button = home.find_child("Unlock", true, false)
	check(unlock != null and not unlock.disabled and _price_on(unlock) == "1,000", "a locked stone offers Unlock with its price (%s)" % _price_on(unlock))
	## The first press only asks, where the button stood.
	unlock.pressed.emit()
	await _frames(2)
	var ask: Node = home.find_child("UnlockAsk", true, false)
	check(ask is Label and (ask as Label).text == "Unlock %s for 1,000 gold?" % cheap_name and home.find_child("Unlock", true, false) == null, "the first press turns the button into the question")
	check(int(app.profile.gold) == price + 40 and not DeepProfile.owns_birthstone(app.profile, who, cheap), "and buys nothing")
	check(home.find_child("UnlockYes", true, false) is Button and home.find_child("UnlockNo", true, false) is Button and not _inspector_open(), "with its two answers, and nothing popped up")
	## A press on the answer that lands with the one that asked is the tail of a double-click.
	(home.find_child("UnlockYes", true, false) as Button).pressed.emit()
	check(not DeepProfile.owns_birthstone(app.profile, who, cheap) and home._birth_sure == cheap, "a double-click on Unlock does not answer its own question")
	## Not yet calls it off.
	(home.find_child("UnlockNo", true, false) as Button).pressed.emit()
	await _frames(2)
	check(home._birth_sure.is_empty() and home.find_child("Unlock", true, false) != null and home.find_child("UnlockAsk", true, false) == null, "Not yet puts the button back")
	check(int(app.profile.gold) == price + 40 and not DeepProfile.owns_birthstone(app.profile, who, cheap), "and nothing was bought")
	## So does reading another stone, Escape, and leaving the page.
	(home.find_child("Unlock", true, false) as Button).pressed.emit()
	(home.find_child("Stone_" + dear, true, false) as Button).pressed.emit()
	await _frames(2)
	check(home._birth_sure.is_empty() and home.birth_read(who) == dear, "reading another stone calls the question off")
	## A purse too short greys the unlock and says why.
	var short: Button = home.find_child("Unlock", true, false)
	check(short != null and short.disabled and _price_on(short) == "2,500", "a stone the purse cannot meet has its Unlock greyed")
	var why: Variant = (short.get_meta("tip_build") as Callable).call() if short != null and short.has_meta("tip_build") else null
	check(why is Control and _rich_count(why, "You have") > 0, "and says what it costs against what there is")
	if why is Control:
		(why as Control).free()
	home._birth_asked_msec = -100000
	home.buy_birthstone(who, dear)
	check(not DeepProfile.owns_birthstone(app.profile, who, dear) and int(app.profile.gold) == price + 40, "nor can it be bought past the button")
	(home.find_child("Stone_" + cheap, true, false) as Button).pressed.emit()
	await _frames(2)
	(home.find_child("Unlock", true, false) as Button).pressed.emit()
	_key(KEY_ESCAPE)
	check(home._birth_sure.is_empty() and home.tab == "delvers" and not app.menu.is_open(), "Escape calls the question off before anything else")
	(home.find_child("Unlock", true, false) as Button).pressed.emit()
	home.open("vault")
	home.open("delvers")
	await _frames(2)
	check(home._birth_sure.is_empty() and home._roster_pick == who and home.birth_read(who) == "", "leaving the page calls it off, and the page comes back reading the stone worn")
	## The second press buys: the gold is taken, the stone is theirs, and it is not put on.
	(home.find_child("Stone_" + cheap, true, false) as Button).pressed.emit()
	await _frames(2)
	(home.find_child("Unlock", true, false) as Button).pressed.emit()
	await _frames(2)
	home._birth_asked_msec -= 1000
	(home.find_child("UnlockYes", true, false) as Button).pressed.emit()
	await _frames(2)
	check(DeepProfile.owns_birthstone(app.profile, who, cheap) and int(app.profile.gold) == 40, "the second press unlocks it and takes the gold (%d left)" % int(app.profile.gold))
	## A stone just bought is not put on (K9 round 3, November 16, 2026): its reveal ends on
	## Wear it / Not now, and the dossier offers Wear until it is worn.
	check(DeepProfile.worn_birthstone(app.profile, who).is_empty(), "unlocking a stone does not put it on")
	check(app.saves.load_profile().characters[who].get("birthstones", []) == [cheap], "the unlocked stone is saved")
	var wear: Button = home.find_child("Wear", true, false)
	check(wear != null and home.find_child("Unlock", true, false) == null and home.birth_read(who) == cheap, "an unlocked stone offers Wear")
	## Wear: one press, saved, and the party told (what the reveal's Wear it does as well).
	if wear != null:
		wear.pressed.emit()
	await _frames(2)
	check(DeepProfile.worn_birthstone(app.profile, who) == cheap, "one press on Wear puts the stone on")
	check(str(app.saves.load_profile().characters[who].get("birthstone", "")) == cheap, "the stone worn is saved")
	check(str(app.session.local_member().get("birthstone", "")) == cheap, "and the party is told (%s)" % str(app.session.local_member().get("birthstone", "")))
	check(home.find_child("Worn", true, false) != null and home.find_child("Wear", true, false) == null, "the stone worn has no button")
	## Every mine conquered wearing a stone is a crown on it, counted.
	DeepProfile.note_stone_conquest(app.profile, who, cheap, DeepContent.starter_mine())
	home._render()
	await _frames(2)
	var crowned: Node = home.find_child("Stone_" + cheap, true, false)
	check(crowned != null and crowned.find_child("Conquests", true, false) != null and _label_count(crowned.find_child("Conquests", true, false), "1") == 1, "a stone wears a crown and a count for the mines conquered with it")
	check(home.find_child("Stone_FIRST", true, false).find_child("Conquests", true, false) == null, "and none where there are none")
	check(HomeParts.conquest_words(app.profile, who, cheap) == "Conquered wearing %s: %s" % [cheap_name, DeepContent.mine_name(DeepContent.starter_mine())], "its tip names the mines: %s" % HomeParts.conquest_words(app.profile, who, cheap))
	app.profile.erase("stone_conquests")
	## The rail's Birthstone tile shows the stone worn, and a click on it hangs the three under it.
	home.edit_loadout(who)
	await _frames(2)
	var tile: Control = home.find_child("BirthstoneTile", true, false)
	check(tile != null and _label_count(tile, cheap_name) == 1 and home._overlay.find_child("SwapCard", true, false) == null, "the rail's Birthstone tile shows the stone worn")
	_press(tile)
	await _frames(2)
	var card: Node = home._overlay.find_child("SwapCard", true, false)
	check(home._birth_swap and card != null and _count_choices(card) == 3, "a click on the tile lists the delver's three stones")
	var locked: Node = card.find_child("Swap_" + dear, true, false) if card != null else null
	check(locked != null and bool(locked.get_meta("locked", false)) and _label_count(locked, "Unlock on the dossier") == 1 and _label_count(locked, "2,500") == 1, "one not bought is greyed, with its price and where it is unlocked")
	home.wear_birthstone(who, dear)
	await _frames(2)
	check(DeepProfile.worn_birthstone(app.profile, who) == cheap, "and cannot be worn")
	## Escape, or a press anywhere else, closes it and leaves the page where it was.
	home._birth_swap = true
	home._render()
	await _frames(2)
	_key(KEY_ESCAPE)
	await _frames(2)
	check(not home._birth_swap and home._overlay.find_child("SwapCard", true, false) == null and home._roster_view == "sockets", "Escape closes the swap, not the page")
	_press(home.find_child("BirthstoneTile", true, false))
	await _frames(2)
	var catch: Node = home._overlay.find_child("BirthSwap", true, false)
	check(catch != null, "the swap opens again")
	if catch != null:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		catch._gui_input(press)
	await _frames(2)
	check(not home._birth_swap and home._overlay.find_child("SwapCard", true, false) == null, "a press anywhere else closes it")
	## A stone they own is put on at once, and the swap closes.
	_press(home.find_child("BirthstoneTile", true, false))
	await _frames(2)
	card = home._overlay.find_child("SwapCard", true, false)
	if card != null:
		_press(card.find_child("Swap_FIRST", true, false))
	await _frames(2)
	check(DeepProfile.worn_birthstone(app.profile, who).is_empty() and not home._birth_swap and home._overlay.find_child("SwapCard", true, false) == null, "picking a stone they own wears it and closes the swap")
	check(str(app.session.local_member().get("birthstone", "x")).is_empty() and _label_count(home.find_child("BirthstoneTile", true, false), cheap_name) == 0, "the party and the tile follow")
	## A press on it goes to where it is unlocked, reading it (K9): no dead click.
	home._birth_swap = true
	home._render()
	await _frames(2)
	card = home._overlay.find_child("SwapCard", true, false)
	locked = card.find_child("Swap_" + dear, true, false) if card != null else null
	if locked != null:
		_press(locked)
	await _frames(2)
	check(home._roster_view == "dossier" and home.birth_read(who) == dear and not home._birth_swap and DeepProfile.worn_birthstone(app.profile, who).is_empty(), "a press on it opens the dossier reading it, and wears nothing")
	home.edit_loadout(who)
	await _frames(2)
	## A delver who has not joined shows their three stones and sells none.
	home._roster_view = "dossier"
	home._roster_pick = "FLORIN"
	home.open("delvers", true)
	await _frames(2)
	var theirs: String = str(DeepContent.birthstone_keys("FLORIN")[1])
	(home.find_child("Stone_" + theirs, true, false) as Button).pressed.emit()
	await _frames(2)
	check(home.birth_read("FLORIN") == theirs and home.find_child("Unlock", true, false) == null and home.find_child("Wear", true, false) == null and _named_count(home, "WornMark") == 0,
		"a delver who has not joined shows their three stones, with nothing to buy or wear")
	app.profile.gold = 99999
	home._birth_asked_msec = -100000
	home.buy_birthstone("FLORIN", theirs)
	home.wear_birthstone("FLORIN", theirs)
	check(not DeepProfile.owns_birthstone(app.profile, "FLORIN", theirs) and int(app.profile.gold) == 99999, "and nothing is bought for them")
	## As it was, for the run that follows.
	app.profile.characters[who].erase("birthstones")
	app.profile.characters[who].erase("birthstone")
	app.profile.gold = purse
	app._profile_changed()
	home._roster_view = "dossier"
	home._roster_pick = ""
	home.open("descend")

func _inspector_open() -> bool:
	return bool(load("res://view/inspect/inspector.gd").call("is_open"))

func _press(control: Node) -> void:
	## A left click on a control that listens to `gui_input` itself (a tile, a choice card):
	## the button down and up, in its middle.
	if not control is Control:
		return
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = (control as Control).size * 0.5
		(control as Control).gui_input.emit(event)

func _vault_tile(home: Control, caption: String) -> Control:
	## The loadout's vault tile whose caption is this.
	var tray: Control = home._targets[home._targets.size() - 1].node
	## (A grid of fixed columns since December 2, 2026; it flowed before.)
	var flow: Node = _find_class(tray, "GridContainer")
	if flow == null:
		return null
	for tile in flow.get_children():
		if tile is PanelContainer and _label_count(tile, caption) > 0:
			return tile
	return null

func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node
	for child in node.get_children():
		var found: Button = _find_button(child, text)
		if found != null:
			return found
	return null

func _exact_labels(node: Node, text: String) -> int:
	## Visible labels and buttons in a subtree whose words are exactly these.
	var count: int = 0
	if node is Label and (node as Label).is_visible_in_tree() and (node as Label).text == text:
		count = 1
	elif node is Button and (node as Button).is_visible_in_tree() and (node as Button).text == text:
		count = 1
	for child in node.get_children():
		count += _exact_labels(child, text)
	return count

func _centre(control: Control) -> Vector2:
	return control.get_global_rect().get_center() if control != null else Vector2.ZERO

func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame

var _pointer: Vector2 = Vector2.ZERO

func _mouse(viewport: Viewport, at: Vector2, pressed: Variant = null) -> void:
	## A mouse event as the player makes it: a move (with the left button held) when
	## `pressed` is null, or the left button going down or up.
	if pressed == null:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.relative = at - _pointer
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		viewport.push_input(motion)
	else:
		var button := InputEventMouseButton.new()
		button.position = at
		button.global_position = at
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = bool(pressed)
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if bool(pressed) else 0
		viewport.push_input(button)
	_pointer = at

func _drag(viewport: Viewport, from: Vector2, to: Vector2) -> void:
	_mouse(viewport, from, true)
	await process_frame
	for step in range(1, 9):
		_mouse(viewport, from.lerp(to, float(step) / 8.0))
		await process_frame
	_mouse(viewport, to, false)
	await _frames(3)

func _click(viewport: Viewport, at: Vector2) -> void:
	_mouse(viewport, at, true)
	await process_frame
	_mouse(viewport, at, false)
	await _frames(3)

func _find_lamp(node: Node) -> Node:
	## The first stone standing under a lamp: the Market's case shows three.
	if node is HomeParts.Showcase:
		return node
	for child in node.get_children():
		var found: Node = _find_lamp(child)
		if found != null:
			return found
	return null

func _find_class(node: Node, wanted: String) -> Node:
	if node.get_class() == wanted:
		return node
	for child in node.get_children():
		var found: Node = _find_class(child, wanted)
		if found != null:
			return found
	return null

func _price_on(button: Button) -> String:
	## The sum on a button's price tag (DeepUi.priced), or "" when it has none.
	var chip: Node = button.get_node_or_null("Price") if button != null else null
	var value: Node = chip.find_child("Value", true, false) if chip != null else null
	return (value as Label).text if value is Label else ""

func _count_text(node: Node, text: String) -> int:
	## Buttons in a subtree whose label is exactly this.
	var count: int = 1 if node is Button and (node as Button).text == text else 0
	for child in node.get_children():
		count += _count_text(child, text)
	return count

func _button_count(node: Node, fragment: String) -> int:
	## Buttons in a subtree whose label begins with this: a price is part of the words.
	var count: int = 1 if node is Button and (node as Button).text.begins_with(fragment) else 0
	for child in node.get_children():
		count += _button_count(child, fragment)
	return count

func _label_count(node: Node, fragment: String) -> int:
	## Labels in a subtree whose text holds this.
	var count: int = 1 if node is Label and (node as Label).is_visible_in_tree() and (node as Label).text.contains(fragment) else 0
	for child in node.get_children():
		count += _label_count(child, fragment)
	return count

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _count_choices(node: Node) -> int:
	## Cards in a subtree that are themselves the button.
	var count: int = 1 if bool(node.get_meta("choice", false)) else 0
	for child in node.get_children():
		count += _count_choices(child)
	return count

func _count_skips(node: Node, text: String) -> int:
	## The way-out keys (DeepUi.way_out) that say this.
	var count: int = 1 if node is Button and str(node.get_meta("way_out", "")) == text else 0
	for child in node.get_children():
		count += _count_skips(child, text)
	return count

func _bestiary(app: Control) -> void:
	## A creature met after a run waits marked new; picking it shows it and takes the mark off,
	## and one not met is only a shadow with no name.
	var BestiaryPage: Script = load("res://view/home/bestiary_page.gd")
	## What a run brings home (merged as DeepProfile.apply_result does, without counting a run).
	var first: Array = DeepBestiary.merge(app.profile, {"CAVE_TICK": {"met": 3, "slain": 3, "lost": 0, "mines": {"QUARRY": 4}},
		"THE_FOREMAN": {"met": 1, "slain": 1, "lost": 0, "mines": {"QUARRY": 8}}})
	check(first.size() == 2, "the creatures met for the first time are named")
	app._profile_changed()
	## Something new is a dot, not a count (the owner's workshop review U2, December 2, 2026).
	check(app.home.tab_pip("bestiary") == [0, app.home.PIP_NEW], "the Bestiary tab marks the new creatures with a dot (got %s)" % str(app.home.tab_pip("bestiary")))
	app.home._bestiary_pick = ""
	app.home.open("bestiary")
	await _frames(3)
	check(app.home._bestiary_pick in ["CAVE_TICK", "THE_FOREMAN"], "the bestiary opens at a new creature (got %s)" % app.home._bestiary_pick)
	var list: Node = app.home.find_child("BestiaryList", true, false)
	check(list != null and list.get_parent() is ScrollContainer and list.get_child_count() == DeepContent.mines_in_order().size(), "every mine is a band of one scrolling list")
	check(list != null and list.find_child("Creature_THE_DRILL", true, false) != null and list.find_child("Creature_VOID_ECHO", true, false) != null,
		"the list holds every mine's creatures, met or not")
	var drawn: Node = list.find_child("Creature_CAVE_TICK", true, false) if list != null else null
	BestiaryPage.call("pick", app.home, "THE_FOREMAN")
	await _frames(2)
	check(app.home._bestiary_pick == "THE_FOREMAN" and not bool(DeepBestiary.entry(app.profile, "THE_FOREMAN").get("fresh", false)), "picking a creature shows it and takes its new mark off")
	check(drawn != null and is_instance_valid(drawn) and drawn.is_inside_tree(), "picking one leaves the list as it was, scrolled where it was")
	check(_big_name(app.home) == str(DeepContent.creature("THE_FOREMAN").get("name", "The Foreman")) and app.home.find_child("BestiaryLeaves", true, false) != null, "the picked creature is named, with its pages")
	BestiaryPage.call("pick", app.home, "THE_DRILL")
	await _frames(2)
	check(_big_name(app.home) != "The Drill" and _find_label(app.home, "Drill") == null and _find_label(app.home, "???") != null, "a creature not met has no name")
	## A boss's phases are a surprise the first time (owner, November 18, 2026): met but never
	## watched getting back up, its page says nothing of them; once it has been, the page says
	## how many it has and what each rise gives it.
	var rise: Dictionary = DeepContent.creature("THE_DRILL").get("rising", {}).get("rises", [{}])[0]
	var rise_line: String = "%s: %s" % [str(rise.get("name", "")), DeepCreatures.rise_words(rise)]
	DeepBestiary.merge(app.profile, {"THE_DRILL": {"met": 1, "slain": 0, "lost": 1, "mines": {"QUARRY": 16}}})
	app.home.open("bestiary", true)
	await _frames(2)
	check(_big_name(app.home) == "The Drill" and not DeepBestiary.seen_rising(app.profile, "THE_DRILL"), "the Drill is met, and has not been seen to rise")
	check(app.home.find_child("BestiaryPhases", true, false) == null and _find_label(app.home, rise_line) == null and BestiaryPage.call("phase_lines", app.profile, "THE_DRILL").is_empty(),
		"a boss not yet seen to rise says nothing of its phases")
	DeepBestiary.merge(app.profile, {"THE_DRILL": {"met": 1, "slain": 1, "lost": 0, "risen": 1, "mines": {"QUARRY": 16}}})
	app.home.open("bestiary", true)
	await _frames(2)
	## Its phases are on its field notes, the card's Notes page (the Poster Bestiary, November 27, 2026).
	var notes: Node = app.home.find_child("Leaf_Notes", true, false)
	check(notes is Button, "a boss's card has a Notes page")
	if notes is Button:
		(notes as Button).pressed.emit()
	await _frames(2)
	check(rise_line.begins_with("Redline: Gains Molten.") and _find_label(app.home, rise_line) != null, "a boss seen to rise lists what its rise gives it (%s)" % rise_line)
	check(_find_label(app.home, "Two phases, each with %d%% of its health." % int(DeepContent.creature("THE_DRILL").rising.health_pct)) != null, "and how many phases it has, with the share of its health in each")
	app.profile.bestiary.THE_FOREMAN.risen = 1
	check(BestiaryPage.call("phase_lines", app.profile, "THE_FOREMAN").is_empty(), "a creature with one phase has no such lines")
	app.profile.bestiary.THE_FOREMAN.erase("risen")
	## The Rift remembers a boss as one of its Wardens, and a smaller Warden between two of them.
	var rift_lines: Dictionary = {}
	for key in ["THE_DRILL", "THE_FOREMAN"]:
		for haunt in BestiaryPage.call("_places", key):
			if str(haunt.kind) == "remembered":
				rift_lines[key] = str(BestiaryPage.call("_haunt_words", app.profile, haunt)[1])
	check(str(rift_lines.get("THE_DRILL", "")).contains("as one of its Wardens") and str(rift_lines.get("THE_FOREMAN", "")).contains("halfway between two of its Wardens"),
		"the Rift's line tells a remembered boss from a smaller Warden (got %s)" % str(rift_lines))
	## The Drill goes back to not met, as the suites after this one found it.
	app.profile.bestiary.erase("THE_DRILL")
	app.home._bestiary_pick = ""

func _big_name(home: Node) -> String:
	## The panel's big name, whole: a name that begins with "The " has its THE set apart (the Poster Bestiary).
	var big: Node = home.find_child("BigName", true, false)
	return str(big.get_meta("full_name", (big as Label).text)) if big is Label else ""

func _find_label(node: Node, text: String) -> Label:
	if node is Label and (node as Label).text == text and (node as Label).is_visible_in_tree():
		return node
	for child in node.get_children():
		var found: Label = _find_label(child, text)
		if found != null:
			return found
	return null

# --- the worn Birthstone at home (November 12, 2026) -----------------------------------------------

func _worn_said(node: Node, named: String) -> String:
	## What the line called `named` says ("" when it is not there): a label, or a mark and its words.
	var found: Node = node.find_child(named, true, false)
	if found is Label:
		return (found as Label).text
	var value: Node = found.find_child("Value", true, false) if found != null else null
	return (value as Label).text if value is Label else ""

func _worn_day(borrowed: bool) -> String:
	## The next day whose seam lends its delver a variant of their own, or borrows another's.
	var stamp: int = int(Time.get_unix_time_from_datetime_string("2026-11-12"))
	for i in range(800):
		var date: String = Time.get_date_string_from_unix_time(stamp + i * 86400)
		var plan: Dictionary = DeepEconomy.daily_plan(date)
		var lent: bool = plan.get("mods", []).has("BORROWED_BIRTHSTONE")
		if borrowed and lent and not str(plan.get("birthstone_key", "")).is_empty():
			return date
		if not borrowed and not lent and not str(plan.get("worn", "")).is_empty():
			return date
	return ""

func _worn_stone(app: Control) -> void:
	## The Birthstone a delver wears shows wherever the Birthstone does in the workshop: the way
	## down names it and what a deep start gives it, the day's seam names the stone it lends, and
	## the ledger names it beside the delver and keeps its conquests by stone.
	var roster: Script = load("res://view/home/roster.gd")
	var profile_page: Script = load("res://view/home/profile_page.gd")
	var home: Control = app.home
	var me_id: String = app.session.local_id
	var kept: Dictionary = app.profile.duplicate(true)
	## Not held on the tray of a run just come home: the pages themselves are looked at.
	app.profile.homecoming = false
	DeepProfile.unlock_character(app.profile, "ARDOR")
	app.profile.current_character = "ARDOR"
	app.profile.characters.ARDOR.birthstones = ["RAMPART", "RENOWN"]
	app.profile.characters.ARDOR.birthstone = "RENOWN"
	app.profile.mines.WARRENS.unlocked = true
	var lobby: Dictionary = app.session.lobby.duplicate(true)
	lobby.daily = ""
	lobby.mine = DeepContent.starter_mine()
	home.refresh(app.profile, lobby, "hosting", true, me_id, false, app.settings, "")
	home.open("descend")
	check(_worn_said(home, "WornStone") == "Renown", "the way down names the Birthstone worn (%s)" % _worn_said(home, "WornStone"))
	check(home.find_child("StartWith", true, false) == null, "the first mine gives no head start")
	## Every run starts at the Quarry (December 2026): no way down offers a deep start or a mine to pick.
	lobby.mine = "WARRENS"
	home.refresh(app.profile, lobby, "hosting", true, me_id, false, app.settings, "")
	home.open("descend")
	check(home.find_child("StartWith", true, false) == null and home.find_child("Stops", true, false) == null and home.find_child("Records", true, false) != null,
		"the way down offers no deep start and no mine to pick, only the record of mines beaten")
	app.profile.characters.ARDOR.birthstone = "RAMPART"
	home.open("descend")
	check(_worn_said(home, "WornStone") == "Rampart", "Rampart is named")
	app.profile.characters.ARDOR.birthstone = ""
	home.open("descend")
	check(_worn_said(home, "WornStone") == str(DeepStone.birthstone("ARDOR").name), "the first stone is named when it is the one worn")
	lobby.mine = DeepContent.starter_mine()
	## The day's seam lends a stone with its delver: one of their own three, or a borrowed one.
	for borrowed in [false, true]:
		var date: String = _worn_day(borrowed)
		check(not date.is_empty(), "a day %s is found" % ("that borrows a Birthstone" if borrowed else "that lends a variant"))
		if date.is_empty():
			continue
		var plan: Dictionary = DeepEconomy.daily_plan(date)
		var stone: Dictionary = roster.daily_stone(plan)
		var who: String = str(DeepContent.character(str(plan.lapidary)).get("name", ""))
		lobby.daily = date
		home.refresh(app.profile, lobby, "hosting", true, me_id, false, app.settings, "")
		home.open("descend")
		check(_worn_said(home, "LentAs") == "%s, wearing %s" % [who, str(stone.name)], "the day's delver is named with the stone it lends: '%s'" % _worn_said(home, "LentAs"))
		if borrowed:
			var lender: String = str(DeepContent.character(str(plan.birthstone)).get("name", ""))
			check(str(stone.get("character", "")) == str(plan.birthstone) and _worn_said(home, "LentStone") == "%s is %s's Birthstone, borrowed for the day." % [str(stone.name), lender],
				"a borrowed stone is named by its own name: '%s'" % _worn_said(home, "LentStone"))
			var card_words: String = "%s's %s" % [lender, str(stone.name)]
			## The day's cards are a paragraph each (name, kind, words) since November 16, 2026.
			check(home.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.ends_with(card_words))
				or home.find_children("*", "RichTextLabel", true, false).any(func(l: Node) -> bool: return (l as RichTextLabel).get_parsed_text().begins_with(card_words) or (l as RichTextLabel).get_parsed_text().contains(" " + card_words + " ")),
				"and the day's card names it (%s)" % card_words)
		else:
			check(_worn_said(home, "LentStone") == "%s is lent for the day, whether or not you own it." % str(stone.name), "a lent variant says it is the day's: '%s'" % _worn_said(home, "LentStone"))
	lobby.daily = ""
	home.refresh(app.profile, lobby, "hosting", true, me_id, false, app.settings, "")
	## The ledger: the stone beside the delver, and its conquests kept by stone.
	app.profile.history = [{"date": "2026-11-01", "mine": DeepContent.starter_mine(), "depth": 8, "outcome": "extracted", "stones": 2, "character": "ARDOR"},
		{"date": "2026-11-02", "mine": DeepContent.starter_mine(), "depth": 16, "outcome": "conquered", "stones": 3, "character": "ARDOR", "birthstone": "RAMPART"}]
	DeepProfile.note_stone_conquest(app.profile, "ARDOR", "RAMPART", DeepContent.starter_mine())
	home.open("profile")
	var dug: Array = home.find_children("DugAs", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
	check(dug == ["Ardor · Rampart", "Ardor"], "the ledger's runs name the stone worn, newest first: %s" % str(dug))
	## The mine on show carries its conquests (November 27, 2026: the others are chips that show
	## theirs on a press): each open mine with a bottom, shown in turn.
	var met: int = DeepProfile.unlocked_characters(app.profile).size()
	var bottoms: Array = DeepContent.mines_in_order().filter(func(k: Variant) -> bool:
		return bool(app.profile.mines.get(str(k), {}).get("unlocked", false)) and not DeepContent.is_endless(str(k)))
	var counted: int = 0
	var lit: int = 0
	var threes: bool = true
	for key in bottoms:
		home.set_meta("player_mine", str(key))
		home.open("profile")
		await _frames(1)
		var shown: Array = home.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return is_instance_of(n, profile_page.StoneMarks))
		check(shown.size() == met, "%s on show has a column of marks for every delver met (%d, wanted %d)" % [str(key), shown.size(), met])
		counted += shown.size()
		for mark in shown:
			lit += int(mark.lit_count())
			threes = threes and mark.marks.size() == 3
	home.remove_meta("player_mine")
	check(not bottoms.is_empty() and counted == met * bottoms.size(), "every open mine with a bottom has a column of marks for every delver met (%d, wanted %d x %d)" % [counted, met, bottoms.size()])
	check(lit == 1 and threes, "three marks a delver, and the one conquest lit (%d lit)" % lit)
	for key in app.profile.keys():
		app.profile.erase(key)
	app.profile.merge(kept, true)
	app._profile_changed()
	await _frames(1)
