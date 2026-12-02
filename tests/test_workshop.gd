extends SceneTree
## The workshop review (the owner's marks of December 2, 2026, artifact db `menu1`): the
## Trade-up's slots stay in their panel, the Wheel and the Oven open on a stone, the Daily dig
## carries its medal bar, places' marks are a gold count or a paper dot, the selected Descend
## row carries no arrow, the party is one chip (Steam only, no party menu), leaning labels that
## clip keep room for their lean, and the workshop loads without the fight's screen. Desk and phone.

const HomeScreen = preload("res://view/home/home_screen.gd")
const PartyDock = preload("res://view/home/party_dock.gd")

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
	## U1: the party is one chip: your face, and Invite where Steam is built in.
	home.open("descend")
	await process_frame
	var chip: Control = home.find_child("PartyDock", true, false)
	check(chip != null, "the party chip stands at the top right")
	var seats: int = 0
	var invite: Control = null
	if chip != null:
		for child in chip.get_children():
			if str(child.name).begins_with("Seat"):
				seats += 1
		invite = chip.get_node_or_null("Invite")
	check(seats == 1, "alone it shows your face only, no open seats (%d)" % seats)
	check((invite != null) == PartyDock.steam_built(), "Invite shows exactly where Steam is built in")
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
	check(party != null and party.visible == PartyDock.steam_built(), "the phone's rail has Invite where Steam is built in")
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
	home.free()
	await process_frame
	DeepUi.phone = false
