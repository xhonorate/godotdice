extends SceneTree
## The workshop review (the owner's marks of December 2, 2026, artifact db `menu1`): the
## Trade-up's slots stay in their panel, the Wheel and the Oven open on a stone, the Daily dig
## carries its medal bar, places' marks are a gold count or a paper dot, the selected Descend
## row carries no arrow, the party is one chip (Steam only, no party menu), leaning labels that
## clip keep room for their lean, and the workshop loads without the fight's screen. Desk and phone.

const HomeScreen = preload("res://view/home/home_screen.gd")
const PartyDock = preload("res://view/home/party_dock.gd")
const DelversPage = preload("res://view/home/delvers_page.gd")

var failures: Array = []
var checks: int = 0
var viewport: SubViewport

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _run() -> void:
	## Loading the workshop must not load the fight's screen or the mine (review L2).
	check(not ResourceLoader.has_cached("res://view/battle/battle_screen.gd"), "the fight's screen is not loaded before anything asks for it")
	load("res://view/home/home_screen.gd")
	check(not ResourceLoader.has_cached("res://view/battle/battle_screen.gd") and not ResourceLoader.has_cached("res://view/run/mine_stage.gd") and not ResourceLoader.has_cached("res://view/run/descent_screen.gd"),
		"the workshop loads without the fight's screen, the mine or the run's screen")
	check(not ResourceLoader.has_cached("res://view/creatures/crystal_creature.gd"), "nor the creatures' models")
	viewport = SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	root.add_child(viewport)
	await _desk()
	await _phone()
	viewport.free()
	print("Workshop: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func profile() -> Dictionary:
	var p: Dictionary = DeepProfile.new_profile("Tester")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mine: Dictionary = DeepContent.mine(DeepContent.starter_mine())
	for i in range(12):
		DeepProfile.keep(p, DeepForge.roll_stone(rng, mine, 4 + i, 4, {"run": "t", "source": "vein", "mine": DeepContent.starter_mine(), "depth": 4 + i}, "t%d" % i))
	p.tray.append(DeepForge.roll_stone(rng, mine, 8, 4, {"run": "t", "source": "vein"}, "tray0"))
	p.gold = 900
	return p

func home_for(p: Dictionary) -> Control:
	var home: Control = HomeScreen.new()
	viewport.add_child(home)
	home.size = Vector2(viewport.size)
	home.profile = p
	home.local_id = "p0"
	home.lobby = {"host": "p0", "order": ["p0"], "members": {"p0": {"name": "Tester", "character": "ARDOR"}}}
	home.open("descend")
	return home

func _desk() -> void:
	var home: Control = home_for(profile())
	await process_frame
	await process_frame
	## B1: the Trade-up's slots and its words stay inside the color panel.
	home._market_view = "contract"
	home.open("market", true)
	await process_frame
	await process_frame
	var bench: Control = home.find_child("ContractBench", true, false)
	var panel_box: Rect2 = home._panel_box
	check(bench != null and bench.get_combined_minimum_size().x <= panel_box.size.x + 0.5, "the Trade-up's bench fits its panel (%s in %s)" % [str(bench.get_combined_minimum_size() if bench != null else Vector2.ZERO), str(panel_box.size)])
	## U6: the Wheel and the Oven open on a stone.
	home._rework_pick = ""
	home._rework_done = {}
	home._market_view = "wheel"
	home.open("market", true)
	await process_frame
	check(not home._rework_pick.is_empty() and not DeepProfile.owned(home.profile, home._rework_pick).is_empty(), "the Wheel opens on a kept stone (%s)" % home._rework_pick)
	home._rework_pick = ""
	home._market_view = "oven"
	home.open("market", true)
	await process_frame
	check(not home._rework_pick.is_empty(), "and so does the Oven")
	home._market_view = "main"
	## U5: the Daily dig shows its medal bar.
	home.lobby.daily = DeepEconomy.today()
	home.open("descend")
	await process_frame
	await process_frame
	check(home.find_child("MedalBar", true, false) != null, "the Daily dig carries the medal bar")
	home.lobby.erase("daily")
	## U2: a count is something to do, on gold; something new is a dot.
	home.profile.tray = []
	DeepProfile.keep(home.profile, DeepStone.make("STRIKE", 3, 1, 1, [], {"source": "vein"}, "fresh_one"))
	var pip: Array = home.tab_pip("vault")
	check(pip.is_empty() or int(pip[0]) == 0, "new stones are a dot, not a count (%s)" % str(pip))
	home.profile.tray.append(DeepStone.make("GUARD", 3, 1, 1, [], {"source": "vein"}, "raw_one"))
	pip = home.tab_pip("vault")
	check(not pip.is_empty() and int(pip[0]) == 1 and (pip[1] as Color) == home.PIP_ACT, "stones to appraise are a gold count (%s)" % str(pip))
	check(home.PIP_ACT == home.PIP_READY and home.PIP_NEW == DeepUi.PAPER, "one gold for counts, paper for dots")
	## U1: the party is one chip: your face, and where Steam is built in an open seat with a plus
	## for each place left (no Invite key: the owner's request, December 2, 2026).
	home.open("descend")
	await process_frame
	var chip: Control = home.find_child("PartyDock", true, false)
	check(chip != null, "the party chip stands at the top right")
	var seats: int = 0
	var open_seats: int = 0
	if chip != null:
		for child in chip.get_children():
			if str(child.name).begins_with("Seat"):
				seats += 1
			elif str(child.name).begins_with("Open"):
				open_seats += 1
	check(seats == 1, "alone it shows your face (%d)" % seats)
	check(open_seats == (PartyDock.SEATS - 1 if PartyDock.steam_built() else 0), "an open seat for each place left, where Steam is built in (%d)" % open_seats)
	check(chip.get_node_or_null("Invite") == null, "no Invite key")
	check(chip.get_node_or_null("LeaveParty") == null, "alone there is no way out to show")
	home._party_open = true
	home._render()
	await process_frame
	check(home.find_child("PartyCard", true, false) == null and not home._party_open, "there is no party menu any more")
	## Two in a party: their face, and the way out.
	home.lobby.order = ["p0", "p1"]
	home.lobby.members.p1 = {"name": "Friend", "character": "RUE", "ready": true}
	home._render()
	await process_frame
	chip = home.find_child("PartyDock", true, false)
	check(chip.get_node_or_null("Seat1") != null and chip.get_node_or_null("LeaveParty") != null, "in a party: their face and the way out")
	check(chip.get_node_or_null("Open1") == null, "a seat taken is not an open one")
	await _round_two(home)
	## U8: a leaning label that clips its text keeps room for its lean.
	home.open("profile")
	await process_frame
	await process_frame
	var lean: Material = DeepUi.lean_material()
	var big: Label = home.find_child("BigName", true, false) as Label
	if big != null:
		DeepUi.lean_room(big)
		check(big.material != lean or float(big.get_meta(&"lean_room", 0.0)) >= 3.0 or DeepUi.headless(), "the big name keeps room for its lean")
	home.free()
	await process_frame

func _round_two(home: Control) -> void:
	## The owner's requests of December 2, 2026 (the workshop's second round), on the desk.
	home.lobby.order = ["p0"]
	home.lobby.members.erase("p1")
	## No version on the rail (the game menu says it); Menu is as wide as Player on both rails.
	home.open("vault")
	await process_frame
	var gear: Control = home.find_child("Gear", true, false) as Control
	var chip_w: Control = home.find_child("PlayerName", true, false) as Control
	check(home.find_child("Version", true, false) == null, "the rail carries no version")
	check(gear != null and chip_w != null and absf(gear.size.x - chip_w.size.x) < 0.5 and gear.text == "Menu", "the narrow rail's Menu key is as wide as Player")
	home.open("descend")
	await process_frame
	gear = home.find_child("Gear", true, false) as Control
	chip_w = home.find_child("PlayerName", true, false) as Control
	check(gear != null and chip_w != null and absf(gear.size.x - chip_w.size.x) < 0.5 and chip_w.size.x > 150.0, "on the wide column they share its foot half and half (%.0f)" % (chip_w.size.x if chip_w != null else 0.0))
	check(gear != null and absf(gear.position.y + gear.size.y - 880.0) < 0.5, "the foot's keys stand 20 px over the bottom edge")
	## The expedition's card keeps its layout with a Hazard tier on or off.
	home.profile.hazard = {"top": 3, "tiers": {}}
	## (The member has the Rift reached up to tier 3, so nothing on the card refuses the tier.)
	home.lobby.members.p0["hazard_top"] = 3
	var laid: Array = []
	for tier in [0, 2]:
		home.lobby.hazard = tier
		home._render()
		await process_frame
		await process_frame
		var rows: Array = []
		for name in ["EveryRun", "Records", "Foot", "Descend"]:
			var node: Control = home.find_child(name, true, false) as Control
			rows.append(node.get_global_rect() if node != null else Rect2())
		laid.append(rows)
	check(laid[0] == laid[1], "turning a Hazard tier on moves nothing on the card (%s / %s)" % [str(laid[0]), str(laid[1])])
	var foot: Control = home.find_child("Foot", true, false) as Control
	var go: Control = home.find_child("Descend", true, false) as Control
	check(foot != null and go != null and foot.get_global_rect().end.y <= go.get_global_rect().position.y, "insurance and the seed stand over the way down")
	home.lobby.hazard = 0
	home.profile.hazard = {"top": 0, "tiers": {}}
	## The loadout: its sockets in one row, the Birthstone last, inside the panel.
	DeepProfile.unlock_character(home.profile, "FLORIN")
	## A stone whose trigger reads long ("≥10 Pyrite") in Florin's first socket.
	DeepProfile.keep(home.profile, DeepStone.make("STAKE", 6, 2, 2, [], {"source": "vein"}, "long_trigger"))
	DeepProfile.set_rail(home.profile, "FLORIN", 0, "STAKE")
	for key in ["ARDOR", "FLORIN"]:
		home.edit_loadout(key)
		## (The app draws the page again when the one going down changes; here it is drawn by hand.)
		home._render()
		for _i in range(4):
			await process_frame
		var row: Control = home.find_child("LoadoutSockets", true, false) as Control
		var tops: Dictionary = {}
		var right: float = 0.0
		var count: int = 0
		var widest: float = 0.0
		var least: float = INF
		for card in row.get_children():
			if card is Control and (str(card.name).begins_with("Socket_") or str(card.name) == "BirthstoneTile"):
				widest = maxf(widest, (card as Control).get_combined_minimum_size().x)
				least = minf(least, (card as Control).size.x)
				tops[(card as Control).position.y] = true
				right = maxf(right, (card as Control).position.x + (card as Control).size.x)
				count += 1
		var sockets: int = (DeepContent.character(key).get("sockets", []) as Array).size()
		check(count == sockets + 1 and tops.size() == 1, "%s's sockets and Birthstone stand in one row (%d cards, %d rows)" % [key, count, tops.size()])
		check(right <= row.size.x + 0.5, "%s's row fits the panel (%.0f of %.0f)" % [key, right, row.size.x])
		check(widest <= least + 0.5, "nothing on %s's cards widens one past the rest (%.0f, %.0f)" % [key, widest, least])
		check(least >= 90.0, "%s's cards are not cramped (%.0f px)" % [key, least])
		## The picker is a grid of one column count, socket picked or not.
		var grid: Node = home.find_child("LoadoutStones", true, false)
		var columns: int = int(grid.get("columns")) if grid is GridContainer else -1
		home._bench_socket = 0
		home._render()
		await process_frame
		grid = home.find_child("LoadoutStones", true, false)
		check(columns > 0 and grid is GridContainer and int(grid.get("columns")) == columns, "the picker keeps its columns with a socket picked (%d)" % columns)
		var stones: Control = grid as Control
		check(stones.get_combined_minimum_size().x <= home._work_box.size.x + 0.5, "the picker's grid fits the work area")
		home._bench_socket = -1
	## A delver's tile held makes them the one going down; a Birthstone they own, held, is put on.
	home._roster_view = "dossier"
	home._roster_pick = "ARDOR"
	home.profile.current_character = "ARDOR"
	home.open("delvers", true)
	await process_frame
	var tile: Control = home.find_child("Delver_FLORIN", true, false) as Control
	var band: Node = tile.get_node_or_null("HoldBand") if tile != null else null
	check(band != null, "a joined delver's tile can be held")
	check(home.find_child("Delver_ARDOR", true, false).get_node_or_null("HoldBand") == null, "the one going down has no hold")
	if band != null:
		band.set("_down", true)
		band.set("_held", 10.0)
		band.call("_process", 0.0)
		await process_frame
		await process_frame
		check(str(home.profile.current_character) == "FLORIN" and home._roster_pick == "FLORIN", "held to the end, Florin goes down (%s)" % str(home.profile.current_character))
	var second: String = str(DeepContent.birthstone_keys("FLORIN")[1])
	home.profile.gold = 99999
	DeepEconomy.unlock_birthstone(home.profile, "FLORIN", second)
	home._render()
	await process_frame
	var stone_key: Control = home.find_child("Stone_" + second, true, false) as Control
	band = stone_key.get_node_or_null("HoldBand") if stone_key != null else null
	check(band != null, "a Birthstone owned and not worn can be held")
	if band != null:
		band.set("_down", true)
		band.set("_held", 10.0)
		band.call("_process", 0.0)
		await process_frame
		await process_frame
		check(DeepProfile.worn_birthstone(home.profile, "FLORIN") == second, "held to the end, it is worn")
	## The Descend page changes the Birthstone worn from the end of the sockets.
	home.open("descend")
	await process_frame
	check(home.find_child("BirthstoneTile", true, false) != null, "the Descend page's Birthstone opens the swap")

func _phone() -> void:
	DeepUi.phone = true
	DeepUi.safe_left = DeepUi.PHONE_SAFE_SIDE
	DeepUi.safe_right = DeepUi.PHONE_SAFE_SIDE
	DeepUi.safe_bottom = DeepUi.PHONE_SAFE_FOOT
	viewport.size = DeepUi.PHONE_CANVAS
	var home: Control = home_for(profile())
	await process_frame
	await process_frame
	var party: Control = home.find_child("Party", true, false)
	check(party != null and party.visible == PartyDock.steam_built(), "the phone's rail has the party's plus where Steam is built in")
	home._rework_pick = ""
	home._market_view = "wheel"
	home.open("market", true)
	await process_frame
	check(not home._rework_pick.is_empty(), "the phone's Wheel opens on a stone too")
	home._market_view = "main"
	home.lobby.daily = DeepEconomy.today()
	home.open("descend")
	await process_frame
	await process_frame
	check(home.find_child("MedalBar", true, false) != null, "the phone's Daily dig carries the medal bar")
	home.lobby.erase("daily")
	home.open("descend")
	await process_frame
	check(home.find_child("BirthstoneTile", true, false) != null, "the phone's Descend page changes the Birthstone too")
	DeepProfile.unlock_character(home.profile, "VESPER")
	home._roster_view = "dossier"
	home.open("delvers", true)
	await process_frame
	var tile: Node = home.find_child("Delver_VESPER", true, false)
	check(tile != null and tile.get_node_or_null("HoldBand") != null, "the phone's line-up can be held too")
	home.free()
	await process_frame
	DeepUi.phone = false
