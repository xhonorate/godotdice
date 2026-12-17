extends SceneTree
## Every screen fits on the smallest canvas the game draws on (1600 × 900; a window of
## any other shape only adds room). Only the vault, the bestiary's list and long gem rails
## may scroll.
## Each screen is filled as full as a player can make it (a vault of every skill, a bowl of
## every lapidary's dice, a long ledger, a heavy haul) and every control on it must lie
## inside the screen and inside anything that clips it.

const CANVAS := Vector2i(1600, 900)
const Homecoming = preload("res://view/home/homecoming.gd")
const DescentScreen = preload("res://view/run/descent_screen.gd")
const MarketPage = preload("res://view/home/market_page.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const BattleScreen = preload("res://view/battle/battle_screen.gd")
const FallRecap = preload("res://view/run/parts/fall_recap.gd")

var checks: int = 0
var failures: Array = []
## The screen everything is drawn into. Headless, the window has no real size, so the game
## gets a viewport of its own at exactly the smallest canvas.
var screen: SubViewport

func _init() -> void:
	## Drawn the way the smallest window draws it (1024 × 640, 0.64 of the canvas): the floor
	## on text is at its highest and small text is set in SemiBold, so pages are at their widest.
	DeepUi.text_scale = 0.64
	DeepSaveStore.override_directory = "user://test_scratch"
	var scratch := DeepSaveStore.new()
	for file in ["profile.json", "settings.json", "run.json"]:
		scratch.remove(file)
	screen = SubViewport.new()
	screen.size = CANVAS
	root.add_child(screen)
	var app: Control = load("res://view/app.gd").new()
	screen.add_child(app)
	await process_frame
	check(app.get_global_rect().size == Vector2(CANVAS), "the game is drawn on %s (got %s)" % [str(CANVAS), str(app.get_global_rect().size)])
	## Large text (Settings > Comfort) on the largest window sets no text bigger than this run
	## already draws every page at.
	var floor_here: int = DeepUi.min_text()
	DeepUi.text_scale = 2.0
	DeepUi.text_large = true
	check(DeepUi.min_text() <= floor_here, "large text stays at or under the floor every page is fitted at (%d, got %d)" % [floor_here, DeepUi.min_text()])
	DeepUi.text_large = false
	DeepUi.text_scale = 0.64
	_fill(app.profile)
	app._profile_changed()
	await _workshop(app)
	await _shards_home(app)
	await _menu(app)
	await _inspector()
	await _conquest_fork(app)
	await _worn_home(app)
	await _enemy_panels()
	await _appraisals(app)
	await _run(app)
	await _void_views(app)
	await _worn_run(app)
	await _die_plates()
	await _keystones(app)
	await _shards_run(app)
	await _very_wide(app)
	print("Fit: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

# --- the run's fork: the beaten mine's sheet (review page S1-S3) ----------------------------------

func _fork_cases(profile: Dictionary) -> Array:
	## The sheet as the rules leave it at each boss's hall of a run walked down by them: after the
	## Quarry (mine II to choose), after mine II (mine III), after mine III (the run won, the Rift
	## on offer), and a party whose second seat has named a mine. [what, view].
	var Sheet: Script = load("res://view/inspect/conquest_sheet.gd")
	var mine: Dictionary = profile.duplicate(true)
	var out: Array = []
	for party in [false, true]:
		var players: Array = [{"id": "p0", "character": "ARDOR", "name": "Player"}]
		if party:
			players.append({"id": "p1", "character": "VESPER", "name": "Guest With A Long Name"})
		var run: Dictionary = DeepDescent.new_run({"seed": 4242, "players": players})
		for stage in range(1 if party else DeepDescent.run_mines()):
			var bottom: int = int(DeepDescent.mine_of(run).get("depth", 16))
			run.phase = "landing"
			run.depth = bottom
			run.records.deepest = bottom
			run.records.boss = true
			run.landing = {"depth": bottom, "warden_next": true, "cleared": true, "respites": {}}
			## Its keystone taken on the way down (docs/RUN_SHAPE.md "Keystones and laws"), so the
			## Rift's door is open at the last fork; the door sealed is `_keystone_door`'s.
			if DeepDescent.keystones_on(run):
				run.keystones[str(run.mine)] = {"state": "taken", "by": "p0", "depth": 3}
			var unlocked: Array = DeepProfile.grant_conquest(mine, str(run.mine), 0, DeepDescent.run_slot(run))
			if party:
				run.players[1].choice = "descend"
				run.players[1].via = str(DeepDescent.fork_offers(run)[-1])
				run.players[1].seat = 1
			var view: Dictionary = Sheet.view_of(run, mine, {"unlocked": unlocked, "purse": DeepEconomy.conquest_purse(str(run.mine))}, "p0")
			out.append(["the fork after %s%s" % [DeepContent.mine_name(str(run.mine)), " in a party" if party else ""], view])
			if stage < DeepDescent.run_mines() - 1:
				## The longest of the mines on offer, to go on into.
				var into: String = str(DeepDescent.fork_offers(run)[0])
				DeepDescent._push_on(run, DeepDescent.streams_of(run), into)
	return out

func _conquest_fork(app: Control) -> void:
	## The route's map keeps to its 760 by 874 and the page beside it to its width and the room the
	## screen leaves it (December 3, 2026: ConquestSheet.map and below). Plates never overlap, their
	## words keep inside them, a boss's pill stands under its picture, a mine on offer pressed is
	## picked, one further down is read, and the dig button names the mine picked.
	var Sheet: Script = load("res://view/inspect/conquest_sheet.gd")
	var map_size := Vector2(Sheet.MAP_SIZE.x, 874.0)
	var page_w: float = Sheet.PAGE_WIDTH - 48.0
	for case in _fork_cases(app.profile):
		var what: String = str(case[0])
		var view: Dictionary = case[1]
		var holder := Control.new()
		holder.size = Vector2(CANVAS)
		screen.add_child(holder)
		var stage := Control.new()
		stage.position = Vector2(16, 12)
		stage.custom_minimum_size = map_size
		stage.size = map_size
		holder.add_child(stage)
		var page := DeepUi.vbox(holder, 0)
		page.position = Vector2(810, 140)
		page.custom_minimum_size.x = page_w
		var picked: Array = []
		var read: Array = []
		Sheet.map(stage, view, func(key: String) -> void: picked.append(key), func(key: String) -> void: read.append(key))
		Sheet.below(page, view)
		await _fits(holder, what)
		var plates: Array = stage.find_children("Mine_*", "Control", true, false)
		var keys: Array = []
		for row in view.get("tiers", []):
			keys.append_array(row)
		keys.append(DeepDescent.endless_mine())
		check(plates.size() == keys.size(), "%s: a plate for every mine of the route and the Rift (%d of %d)" % [what, plates.size(), keys.size()])
		var area := Rect2(stage.global_position, map_size)
		var crowded: Array = []
		for a in range(plates.size()):
			var ra: Rect2 = (plates[a] as Control).get_global_rect()
			if not area.grow(1.0).encloses(ra):
				crowded.append("%s outside the map" % plates[a].name)
			for b in range(a + 1, plates.size()):
				if ra.intersects((plates[b] as Control).get_global_rect()):
					crowded.append("%s on %s" % [plates[a].name, plates[b].name])
			for word in (plates[a] as Control).find_children("*", "Label", true, false):
				var l: Label = word
				if not l.is_visible_in_tree() or l.text.is_empty():
					continue
				var wide: float = l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				var room: float = ra.end.x - l.get_global_rect().position.x
				if l.autowrap_mode == TextServer.AUTOWRAP_OFF and wide > room + 2.0 and l.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
					crowded.append("'%s' runs out of %s" % [l.text, plates[a].name])
				elif l.clip_text and l.autowrap_mode == TextServer.AUTOWRAP_OFF and wide > l.size.x + 2.0:
					crowded.append("'%s' cut short on %s" % [l.text, plates[a].name])
		check(crowded.is_empty(), "%s: the plates keep apart and inside the map, their words inside them: %s" % [what, "; ".join(crowded.slice(0, 4))])
		var off_centre: Array = []
		for tag in stage.find_children("BossTag", "Control", true, false):
			var art: Control = null
			for sibling in tag.get_parent().get_children():
				if sibling is TextureRect and sibling.get_index() == tag.get_index() - 1:
					art = sibling
			if art == null or absf(art.get_global_rect().get_center().x - (tag as Control).get_global_rect().get_center().x) > 2.0:
				off_centre.append(str(tag.get_parent().name))
		check(off_centre.is_empty(), "%s: each boss's pill stands centred under its picture: %s" % [what, str(off_centre)])
		var said: Vector2 = page.get_combined_minimum_size()
		check(said.x <= page_w + 0.5 and said.y <= 600.0, "%s: the mine's page keeps to %dx600 (%dx%d)" % [what, int(page_w), int(said.x), int(said.y)])
		var offers: Array = view.get("offers", [])
		check(not offers.is_empty() and offers.all(func(k: Variant) -> bool: return stage.find_child("Mine_" + str(k), true, false) != null), "%s: a plate for each mine on offer (%s)" % [what, str(offers)])
		if bool(view.get("won", false)):
			check(offers == [DeepDescent.endless_mine()] and Sheet.dig_words(view) == "Descend into the Rift" and Sheet.state_of(view, DeepDescent.endless_mine()) == "next",
				"%s: the Rift alone and lit, the button says Descend into the Rift" % what)
			check(not view.get("unseen", []).is_empty() and page.find_child("Gems", true, false).get_child_count() == mini(Sheet.RIFT_GEMS, view.unseen.size()), "%s: the gems not found this run" % what)
			check(view.get("passed", []).size() == 3 and view.passed.all(func(k: Variant) -> bool: return Sheet.state_of(view, str(k)) == "passed"), "%s: the three mines not gone into are passed by" % what)
		else:
			check(offers.size() == int(DeepContent.constant("fork_offers", 2)) and Sheet.dig_words(view) == "Dig into %s" % Sheet.short_name(str(view.pick)), "%s: %d mines on offer, the button names the one picked" % [what, offers.size()])
			var other: Control = stage.find_child("Mine_" + str(offers[-1]), true, false)
			if other != null and str(view.pick) != str(offers[-1]):
				var release := InputEventMouseButton.new()
				release.button_index = MOUSE_BUTTON_LEFT
				release.pressed = false
				other.gui_input.emit(release)
				check(picked == [str(offers[-1])], "%s: a plate pressed picks its mine (%s)" % [what, str(picked)])
			## A mine one place further: kept open or given up by the pick, and read when pointed at.
			var tiers: Array = view.get("tiers", [])
			var next_row: int = view.get("been", []).size() + 1
			if next_row < tiers.size():
				var states: Array = tiers[next_row].map(func(k: Variant) -> String: return Sheet.state_of(view, str(k)))
				check(states.count("open") == 2 and states.count("shut") == 1, "%s: the pick keeps two of mine III open and gives one up: %s" % [what, str(states)])
				var further: Control = stage.find_child("Mine_" + str(tiers[next_row][0]), true, false)
				further.mouse_entered.emit()
				check(read == [str(tiers[next_row][0])], "%s: a mine further down, pointed at, is read (%s)" % [what, str(read)])
				view.read = str(tiers[next_row][0])
				Sheet.below(page, view)
				await process_frame
				check(Sheet.dig_words(view) == "Dig into %s" % Sheet.short_name(str(view.pick)) and page.find_child("Eyebrow", true, false).text.to_lower().begins_with("preview"), "%s: read, it is a preview and the dig button still names the pick" % what)
				view.read = ""
		if view.get("picks", {}).size() > 0:
			var seat: Variant = view.picks.values()[0][0]
			check(int(seat.get("seat", -1)) == 1 and not bool(seat.get("me", true)), "%s: the other seat's pick stands on its plate" % what)
		holder.free()
	await process_frame

# --- the workshop ------------------------------------------------------------------------------

func _workshop(app: Control) -> void:
	var home: Control = app.home
	## A full party, and a Steam lobby's code on show.
	var lobby: Dictionary = app.session.lobby.duplicate(true)
	for i in range(1, 4):
		var id: String = "p%d" % i
		lobby.order.append(id)
		lobby.members[id] = {"name": "Guest With A Long Name %d" % i, "character": "VESPER", "ready": i % 2 == 0, "connected": true,
			"showcase": app.profile.vault.values().slice(0, 7)}
	home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "109775241234567890")
	var player_name: String = str(app.profile.name)
	app._rename_player("W".repeat(DeepProfile.NAME_LIMIT))
	await _fits(screen, "the workshop with a long player name")
	## The player's chip opens their profile, where the name is changed.
	home._bar.get_node("PlayerName").pressed.emit()
	check(home.tab == "profile", "the player's chip opens the profile page")
	await _fits(screen, "the profile page with a long player name")
	var rename: Node = home.find_child("Rename", true, false)
	check(rename is Button, "the profile page offers to change the name")
	if rename is Button:
		## The name is changed in place on the page (November 27, 2026).
		(rename as Button).pressed.emit()
		await _fits(screen, "the profile page with its name editor open, a long name in it")
		check(home.find_child("NameField", true, false) is LineEdit, "Change name opens the editor in place")
		home.open("descend")
	app.menu.open(app.settings, {"in_run": false, "host": true, "solo": true, "player_name": "W".repeat(DeepProfile.NAME_LIMIT)})
	app.menu.edit_player_name()
	await _fits(app.menu, "the menu's player name sheet")
	app.menu.close()
	app._rename_player(player_name)
	home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "109775241234567890")
	for tab in ["descend", "delvers", "vault", "market", "bestiary", "profile"]:
		home.open(tab)
		await _fits(screen, "the %s tab" % tab)
	await _bestiary(app)
	## Every page of the profile's runs.
	for page in range(3):
		home._pages["ledger"] = page
		home.open("profile", true)
		await _fits(screen, "page %d of the profile's runs" % page)
	home._pages["ledger"] = 0
	## Descend as the host and as a guest, with the party open and a guest's showcase shown.
	for host in [true, false]:
		home.refresh(app.profile, lobby, "hosting" if host else "joined", host, app.session.local_id if host else "p1", false, app.settings, "109775241234567890")
		for party in ["", "open", "p2"]:
			home._party_open = not party.is_empty()
			home._showcase_of = party if party.begins_with("p") else ""
			home.open("descend")
			await _fits(screen, "Descend%s%s" % ["" if party.is_empty() else (" with the party open" if party == "open" else " with a guest's showcase"), "" if host else " for a guest"])
	home._party_open = false
	home._showcase_of = ""
	home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "109775241234567890")
	await _daily_map(app, lobby)
	await _market(app)
	## Every delver's dossier and sockets, with a socket picked.
	for key in DeepContent.characters_in_unlock_order():
		for view in ["dossier", "sockets"]:
			for picked in [-1, 0]:
				home._roster_pick = str(key)
				home._roster_view = view
				home._bench_socket = picked
				home.open("delvers", true)
				await _fits(screen, "the Delvers tab on %s's %s%s" % [str(key), view, " with one picked" if picked >= 0 else ""])
	## Every delver's Memory, the dossier's other tab, with every line heard (December 15, 2026).
	home._roster_view = "dossier"
	home._bench_socket = -1
	home._birth_tab = "memory"
	for key in DeepContent.characters_in_unlock_order():
		home._roster_pick = str(key)
		home.open("delvers", true)
		await _fits(screen, "the Delvers tab on %s's Memory, every line heard" % str(key))
		var rows: Node = home.find_child("MemoryRows", true, false)
		check(rows != null and rows.get_child_count() == DeepLore.slots(str(key)).size() and home.find_child("BirthLadder", true, false) == null, "%s's Memory has a row for each line, where the Birthstone stood" % str(key))
	home._birth_tab = "birthstone"
	await _birthstones(app)
	## Every page of the sockets' stone picker, as tiles and as a list.
	for layout in ["grid", "list"]:
		load("res://view/home/stone_browser.gd").settings(home, "sockets").layout = layout
		for page in range(3):
			home._pages["sockets_page"] = page
			home._roster_view = "sockets"
			home._bench_socket = 0
			home.open("delvers", true)
			await _fits(screen, "page %d of the sockets' stones as a %s" % [page, layout])
	load("res://view/home/stone_browser.gd").settings(home, "sockets").layout = "grid"
	home._pages["sockets_page"] = 0
	home._bench_socket = -1
	## A delver with every socket bought, and one with the next for sale.
	for open in [3, 6]:
		app.profile.characters.FLORIN.sockets = open
		home._roster_pick = "FLORIN"
		home._roster_view = "sockets"
		home.open("delvers", true)
		await _fits(screen, "Florin's sockets with %d open" % open)
	app.profile.characters.FLORIN.sockets = 3
	home._roster_pick = ""
	home._roster_view = "dossier"
	## The way down to a deeper mine, insured, with guests who cannot pay their fare.
	app.profile.mines.SEEPS.unlocked = true
	app.profile.outfit.insure = true
	lobby.mine = "SEEPS"
	for host in [true, false]:
		home.refresh(app.profile, lobby, "hosting" if host else "joined", host, app.session.local_id if host else "p1", false, app.settings, "109775241234567890")
		for party in [false, true]:
			home._party_open = party
			home.open("descend")
			await _fits(screen, "Descend into the Seeps, insured, with the party short%s%s" % [" and open" if party else "", "" if host else ", as a guest"])
	home._party_open = false
	app.profile.outfit.insure = false
	lobby.mine = DeepContent.starter_mine()
	home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "109775241234567890")
	## Commissions: one a stone waiting on the tray fills, one filled, one open.
	var wanted: Dictionary = {}
	for stone in app.profile.tray:
		if bool(stone.get("appraised", false)):
			wanted = stone
	var wanted_from: Variant = wanted.get("provenance", {})
	wanted.provenance = {"run": "fit_run", "source": "vein", "mine": "QUARRY", "depth": 6}
	var commissions: Array = app.profile.daily.commissions
	check(commissions.size() == 3, "the workshop opens on three commissions")
	commissions[0] = {"id": "fit_ready", "skill": str(wanted.skill), "need": {"kind": "pure", "value": 0}, "reward": 99999, "done": false}
	commissions[1] = commissions[1].duplicate()
	commissions[1].done = true
	commissions[1].paid = 12345
	home._market_view = "main"
	home.set_meta("market_box", "commissions")
	home.open("market", true)
	await _fits(screen, "the Market with commissions waiting in the haul and filled")
	check(home.find_child("CommissionHaul", true, false) != null and home.find_child("CommissionGold", true, false) != null, "the Wanted cards: one waiting in the haul, one open")
	## Nothing is handed over: a commission is paid when its stone comes home (December 7, 2026).
	check(not Homecoming.single_actions(home, wanted).any(func(a: Dictionary) -> bool: return str(a.fate) == "turnin"), "a stone a commission wants is kept or sold, never turned in")
	home.set_meta("market_box", "bench")
	home._vault_view = "unappraised"
	home._appraise_pick = str(wanted.id)
	home.open("vault", true)
	await _fits(screen, "the Unappraised view weighing a stone a commission wants")
	## And the first stone of its skill, wanted by a commission: keep it, or turn it in.
	var rival: Dictionary = app.profile.vault.get(str(wanted.skill), {})
	app.profile.vault.erase(str(wanted.skill))
	check(not Homecoming.single_actions(home, wanted).any(func(a: Dictionary) -> bool: return str(a.fate) == "sell"), "a first stone of its skill is never offered for sale")
	home.open("vault", true)
	await _fits(screen, "the Unappraised view on a new skill a commission wants")
	app.profile.vault[str(wanted.skill)] = rival
	wanted.provenance = wanted_from
	## The vault, each color, as tiles and as a list, with a stone under the lamp.
	home._vault_view = "collection"
	home._vault_pick = str(app.profile.vault.keys()[0])
	var vault_settings: Dictionary = load("res://view/home/stone_browser.gd").settings(home, "vault")
	for layout in ["grid", "list"]:
		vault_settings.layout = layout
		for color in [""] + home.color_ORDER:
			vault_settings.colors = [] if color.is_empty() else [color]
			home.open("vault", true)
			await _fits(screen, "the vault as a %s filtered to '%s'" % [layout, color])
	vault_settings.colors = []
	vault_settings.layout = "grid"
	## The tray, raw and appraised, and every page of it, coming home and in the vault. Two Geodes
	## are on it too: the bench shows each as a rock to crack, not a stone to read.
	var sealed_rng := RandomNumberGenerator.new()
	sealed_rng.seed = 31
	for i in range(2):
		app.profile.tray.append(DeepEconomy.roll_run_geode(sealed_rng, "QUARRY" if i == 0 else "GEODE", {"run": "fit"}, "fit_geode%d" % i))
	for coming_home in [true, false]:
		app.profile.homecoming = coming_home
		home._vault_view = "unappraised"
		for stone in app.profile.tray:
			home.open("descend" if coming_home else "vault", true)
			var on_table: Control = home.find_child("HaulTable", true, false)
			if on_table != null:
				on_table.focus_on(str(stone.id))
			await _fits(screen, "%s on %s" % ["coming home" if coming_home else "the Unappraised view", DeepUi.stone_name(stone)])
		## Every page of a big table.
		var table: Control = home.find_child("HaulTable", true, false)
		if table != null:
			for page in range(table.pages()):
				table.turn_page(page)
				await _fits(screen, "page %d of the haul%s" % [page, ", coming home" if coming_home else ""])
			table.turn_page(0)
		home.let_go_kept("haul_")
	await _haul_phases(app, screen)
	app.profile.tray = app.profile.tray.filter(func(s: Dictionary) -> bool: return not DeepStone.is_geode(s))
	app.profile.homecoming = false
	## A known stone whose skill is not kept yet: keep or sell, nothing to weigh it against.
	var known: Dictionary = {}
	for stone in app.profile.tray:
		if bool(stone.get("appraised", false)):
			known = stone
	var kept: Dictionary = app.profile.vault.get(str(known.skill), {})
	app.profile.vault.erase(str(known.skill))
	home._appraise_pick = str(known.id)
	home._vault_view = "unappraised"
	home.open("vault", true)
	await _fits(screen, "the Unappraised view on a stone of a skill not kept")
	app.profile.vault[str(known.skill)] = kept
	home._vault_view = "collection"
	## The haul's summary coming home (option HA, December 7, 2026): stones read in the mine, some
	## upgrades, the rest sold, one a commission wants.
	var waiting: Array = app.profile.tray
	var came: Array = []
	for stone in app.profile.vault.values().slice(0, 9):
		var copy: Dictionary = stone.duplicate(true)
		copy.id = "fit_home_%d" % came.size()
		copy.provenance = {"run": "fit_run", "source": "vein", "mine": "QUARRY", "depth": 6}
		if came.size() % 2 == 0:
			copy.carat = mini(DeepStone.carat_max(), int(copy.get("carat", 1)) + 9)
		came.append(copy)
	app.profile.tray = came
	var commissions_then: Array = app.profile.daily.commissions.duplicate(true)
	app.profile.daily.commissions[2] = {"id": "fit_home_c", "skill": str(came[1].skill), "need": {}, "reward": 99999, "done": false}
	app.profile.homecoming = true
	home.let_go_kept("haul_")
	home.open("descend", true)
	await _fits(screen, "the haul's summary coming home, upgrades, sales and a commission")
	check(home.find_child("SummaryTitle", true, false) != null and home.find_child("CommissionBand", true, false) != null, "the summary names the commission it pays")
	app.profile.daily.commissions = commissions_then
	home.let_go_kept("haul_")
	app.profile.homecoming = false
	app.profile.tray = waiting

func _daily_map(app: Control, lobby: Dictionary) -> void:
	## The day's seam on Descend, chosen for the party, as the host and as a guest: before the
	## Quarry is beaten, not dug yet today, and dug.
	var home: Control = app.home
	var starter: Dictionary = app.profile.mines[DeepContent.starter_mine()]
	var beaten: bool = bool(starter.get("boss", false))
	lobby.daily = DeepEconomy.today()
	for state in ["locked", "fresh", "played"]:
		starter.boss = state != "locked"
		app.profile.dig = {"date": DeepEconomy.today(), "run_id": "fit", "best_score": 999999, "best_gold": 99999, "runs": 99} if state == "played" else {}
		for host in [true, false]:
			home.refresh(app.profile, lobby, "hosting" if host else "joined", host, app.session.local_id if host else "p1", false, app.settings, "109775241234567890")
			home.open("descend")
			await _fits(screen, "the daily dig, %s%s" % [state, "" if host else ", as a guest"])
	lobby.daily = ""
	app.profile.dig = {}
	starter.boss = beaten
	home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "109775241234567890")

func _market(app: Control) -> void:
	## The Market: the counter fresh, a Geode opened, the case sold
	## out and the day restocked; the Wheel, the Oven and the Flux with nothing and something
	## picked, just after a go, and every page of their stones. Then a Geode cracked, read to
	## the end with its choices.
	var home: Control = app.home
	home._market_view = "main"
	home.open("market", true)
	await _fits(screen, "the Market")
	## The case at its wordiest: heavy stones of the longest rules, three inclusions each, whose
	## lines take what room the cards have left and no more.
	var stocked: Array = app.profile.daily.get("case", [])
	var wordy: Array = []
	for spec in [["PROCESSION", ["FRACTURE", "FEATHER", "KNOT"]], ["SPECTRUM", ["VEIL", "BRUISE", "CAVITY"]], ["QUINTESSENCE", ["FLUORESCENCE", "HALO", "GLINT"]]]:
		var heavy: Dictionary = DeepStone.make(str(spec[0]), 24, 4, 0, spec[1], {"source": "vein"}, "fit_%s" % str(spec[0]).to_lower())
		heavy.appraised = true
		wordy.append({"id": "fit_case_%d" % wordy.size(), "stone": heavy, "price": DeepEconomy.case_price(heavy), "bought": false})
	app.profile.daily.case = wordy
	home.open("market", true)
	## The lines are handed out two frames after the case is laid out, and laid out again after.
	for _i in range(4):
		await process_frame
	await _fits(screen, "the Market with the wordiest case")
	app.profile.daily.case = stocked
	var shelf: Array = DeepEconomy.shelf(app.profile)
	check(shelf.size() == 2, "the Market opens on today's Geode and the week's")
	var opened: Dictionary = DeepEconomy.open_geode(app.profile, str(shelf[0].get("id", ""))) if not shelf.is_empty() else {}
	check(bool(opened.get("ok", false)), "a Geode can be bought from the full workshop")
	for entry in DeepEconomy.case_stones(app.profile):
		entry.bought = true
	check(bool(DeepEconomy.restock(app.profile).get("ok", false)) or DeepEconomy.restocked_today(app.profile), "the Market can be restocked")
	for entry in DeepEconomy.case_stones(app.profile):
		entry.bought = true
	home.open("market", true)
	await _fits(screen, "the Market with a Geode opened, the case sold out and the day restocked")
	for kind in ["wheel", "oven", "flux"]:
		for pick in ["", str(app.profile.vault.keys()[0])]:
			home._market_view = kind
			home._rework_pick = pick
			home.open("market", true)
			await _fits(screen, "the %s%s" % [kind, " with a stone picked" if not pick.is_empty() else ""])
		## Just reworked: the result kept under the ladder, the Oven naming three things inside.
		var worked: String = str(app.profile.vault.keys()[0])
		var field: String = {"wheel": "cut", "oven": "clarity", "flux": "carat"}[kind]
		var was_used: bool = DeepEconomy.rework_used(app.profile, field)
		var before: Dictionary = DeepProfile.owned(app.profile, worked).duplicate(true)
		var inside: Array = before.get("inclusions", []).duplicate()
		app.profile.vault[worked].inclusions = ["FLUORESCENCE", "ALEXANDRITE", "FRACTURE"]
		app.profile.daily["rework_" + field] = true
		home._market_view = kind
		home._rework_pick = worked
		## The Flux lands on a weight (a carat or two up), the Wheel and the Oven on a rung.
		var landed: int = mini(DeepStone.carat_max(), int(before.get("carat", 1)) + 2) if kind == "flux" else 0
		home._rework_done = {"kind": field, "skill": worked, "before": before, "now": landed, "broke": false}
		home.open("market", true)
		await _fits(screen, "the %s just after a rework, its result kept" % kind)
		check(home.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("Worth ")), "the %s keeps what the rework did to the stone's worth" % kind)
		app.profile.vault[worked].inclusions = inside
		app.profile.daily["rework_" + field] = was_used
		home._rework_done = {}
		for page in range(3):
			home._pages["bench_page"] = page
			home.open("market", true)
			await _fits(screen, "page %d of the %s's stones" % [page, kind])
		home._pages["bench_page"] = 0
	## A stone the Flux cannot take: as heavy as a stone can be.
	var heaviest: String = str(app.profile.vault.keys()[0])
	var weight: int = int(app.profile.vault[heaviest].get("carat", 1))
	app.profile.vault[heaviest].carat = DeepStone.carat_max()
	home._market_view = "flux"
	home._rework_pick = heaviest
	home.open("market", true)
	await _fits(screen, "the Flux with a 24-carat stone picked")
	check(not DeepEconomy.rework_refusal(app.profile, heaviest, "carat").is_empty(), "the Flux turns a 24-carat stone away")
	app.profile.vault[heaviest].carat = weight
	home._rework_pick = ""
	home._market_view = "main"
	## The overlays, finished: the wordiest stone the tray has, every choice there is.
	var made: Dictionary = {}
	for stone in app.profile.tray:
		if bool(stone.get("appraised", false)) and str(DeepContent.skill(str(stone.skill)).get("text", "")).length() > str(DeepContent.skill(str(made.get("skill", ""))).get("text", "")).length():
			made = stone
	var actions: Array = MarketPage.found_actions(home, made)
	for kind in ["geode"]:
		for fresh in [true, false]:
			var sheet: CanvasLayer = load("res://view/gems/geode.gd").new()
			screen.add_child(sheet)
			sheet.call("build", kind, shelf[1], [], made,
				{"owned": {} if fresh else app.profile.vault.get(str(made.skill), {}), "actions": actions, "new_skill": fresh})
			var what: String = "a Geode cracked read to the end%s" % (", a new skill" if fresh else ", weighed against a kept one")
			await _fits(sheet, what + " before it is played")
			sheet.call("finish")
			await _fits(sheet, what)
			check(sheet.get("_choices").visible and not sheet.get("_skip").visible, "%s ends on its choices" % what)
			sheet.free()

# --- the menu ----------------------------------------------------------------------------------

func _menu(app: Control) -> void:
	for in_run in [false, true]:
		app.menu.open(app.settings, {"in_run": in_run, "host": true, "solo": false, "phase": "tunnels", "depth": 12, "mine": "The Quarry"})
		for page in ["main", "settings", "soundtrack", "controls", "abandon", "leave", "quit", "invite"]:
			app.menu._show(page)
			await _fits(app.menu, "the menu's %s page" % page)
		app.menu.close()
	## The host of a party run: who is away, and the line they come back on, in each state.
	for party in [ {"status": "local", "away": ["Guest With A Long Name 1", "Guest With A Long Name 2", "Guest With A Long Name 3"]},
			{"status": "opening", "away": ["Bo"]}, {"status": "hosting", "invite_code": "109775241234567890", "away": ["Bo"]},
			{"status": "hosting", "lan": "192.168.100.200", "away": []}]:
		app.menu.open(app.settings, {"in_run": true, "host": true, "solo": party.status == "local", "phase": "tunnels", "depth": 12, "mine": "The Quarry", "party": party})
		await _fits(app.menu, "the menu with the party %s" % str(party.status))
		app.menu.close()

# --- the close look ----------------------------------------------------------------------------

func _inspector() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mine: Dictionary = DeepContent.mine(DeepContent.starter_mine())
	var inclusions: Array = DeepContent.section("inclusions").keys()
	## Every skill, riddled with the wordiest inclusions and Flawless, raw and appraised.
	inclusions.sort_custom(func(a: String, b: String) -> bool: return str(DeepContent.inclusion(a).get("text", "")).length() > str(DeepContent.inclusion(b).get("text", "")).length())
	for skill in DeepContent.section("skills"):
		var stone: Dictionary = DeepForge.roll_stone(rng, mine, 12, 4, {"run": "fit", "source": "vein", "mine": DeepContent.starter_mine(), "depth": 12, "date": "2026-09-22"}, "fit_%s" % skill)
		stone.skill = str(skill)
		stone.appraised = true
		stone.inclusions_revealed = true
		stone.clarity = 0
		stone.inclusions = inclusions.slice(0, DeepStone.inclusion_slots(0))
		await _look("stone", stone, "the close look at a riddled %s" % str(skill))
		stone.clarity = 5
		stone.inclusions = []
		await _look("stone", stone, "the close look at a Flawless %s" % str(skill))
		stone.appraised = false
		stone.clarity = 0
		stone.inclusions = inclusions.slice(0, DeepStone.inclusion_slots(0))
		await _look("stone", stone, "the close look at a raw %s" % str(skill))
	for key in DeepContent.section("characters"):
		await _look("stone", DeepStone.birthstone(str(key)), "the close look at %s's Birthstone" % str(key))
		## The sheet a new lapidary is presented on: plate, Birthstone and everything said
		## about them, all of it on one page.
		var welcome: CanvasLayer = load("res://view/inspect/inspector.gd").new()
		screen.add_child(welcome)
		welcome.call("_frame", DeepUi.ACCENT, {"title": "A new delver", "subtitle": DeepContent.character_title(str(key)), "button": "Take them on"})
		welcome.call("_fill_lapidary", str(key), DeepUi.ACCENT)
		await _fits(welcome, "%s joining the workshop" % str(key))
		welcome.free()
	for key in DeepContent.section("dice"):
		var die: Dictionary = DeepDice.make(str(key), "fit_%s" % key)
		await _look("die", die, "the close look at a %s" % str(key))
	for key in DeepContent.section("creatures"):
		var foe: Dictionary = DeepCreatures.make(str(key), "fit_%s" % key, 20, 4)
		foe.statuses = {"poison": 3, "stun": 1}
		foe.block = 9
		## Mid-fight: revealed dice, statuses and the complete moveset.
		foe.hand = [ {"value": 5, "key": "D6", "shape": "D6"}, {"value": 5, "key": "D6", "shape": "D6"}, {"value": 11, "key": "D12", "shape": "D12"}]
		foe.moves = DeepCreatures.moves_for(foe)
		await _look("creature", foe, "the close look at a %s" % str(key))

func _enemy_panels() -> void:
	var panel: Control = load("res://view/battle/enemy_panel.gd").new()
	screen.add_child(panel)
	for key in DeepContent.section("creatures"):
		for health in [100, 20]:
			var foe: Dictionary = DeepCreatures.make(str(key), "panel_" + str(key), 20, 4)
			foe.hp = maxi(1, int(foe.max_hp) * health / 100)
			DeepCreatures.prepare(foe)
			for acting in [false, true]:
				foe.acting = acting
				panel.show_enemy(foe, health)
				panel.position = Vector2(100, 82)
				await _fits(panel, "%s moveset at %d%% HP (%s)" % [str(key), health, "acting" if acting else "planning"])
				check(panel.size.y < 460 and panel.size.x < 550, "%s moveset leaves room for the battle and dock: %s" % [str(key), str(panel.size)])
	panel.free()

func _look(kind: String, item: Dictionary, what: String) -> void:
	## The inspector will not open without a display; the sheet is built by hand instead.
	for fanfare in [ {}, {"title": "Appraised", "subtitle": "A long line under the title, the way a won stone is announced", "button": "Into the bag"}]:
		if kind != "stone" and not fanfare.is_empty():
			continue
		var sheet: CanvasLayer = load("res://view/inspect/inspector.gd").new()
		screen.add_child(sheet)
		sheet.call("_frame", DeepUi.ACCENT, fanfare)
		match kind:
			"stone":
				if DeepStone.is_birthstone(item):
					sheet.call("_fill_birthstone", item)
				else:
					sheet.call("_fill_stone", item, {})
			"die": sheet.call("_fill_die", item, {"roll": {"value": 3, "face": 2, "kind": "plain", "rerolls": 2}})
			"creature": sheet.call("_fill_creature", item, {}, {})
		for page in sheet.call("page_names"):
			sheet.call("show_page", page)
			await _fits(sheet, "%s%s, page '%s'" % [what, " (won)" if not fanfare.is_empty() else "", str(page)])
		sheet.free()

# --- the worn Birthstone (November 12, 2026) -----------------------------------------------------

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
	return DeepEconomy.today()

func _wordiest_variant(character: String) -> String:
	## The delver's variant with the longest name.
	var keys: Array = DeepContent.birthstone_keys(character).filter(func(k: Variant) -> bool: return not str(k).is_empty())
	keys.sort_custom(func(a: Variant, b: Variant) -> bool:
		return str(DeepContent.birthstone_def(character, str(a)).get("name", "")).length() > str(DeepContent.birthstone_def(character, str(b)).get("name", "")).length())
	return str(keys[0]) if not keys.is_empty() else ""

func _head_starters() -> Array:
	## Every Birthstone a deep start gives a head start, as [delver, key].
	return DeepContent.all_birthstones().filter(func(pair: Array) -> bool: return DeepContent.birthstone_def(str(pair[0]), str(pair[1])).get("head_start", null) is Dictionary)

func _worn_home(app: Control) -> void:
	## The workshop with every delver in the variant with the longest name: the party's lines,
	## the way down to the deepest mine with a head start said, the day's seam lending a variant
	## and borrowing a stone, and a ledger that names the stone on every run and keeps every
	## delver's conquests by stone.
	var home: Control = app.home
	var kept: Dictionary = {"characters": app.profile.characters.duplicate(true), "history": app.profile.history.duplicate(true), "mines": app.profile.mines.duplicate(true),
		"current": str(app.profile.current_character), "conquests": app.profile.get("stone_conquests", {}).duplicate(true)}
	var delvers: Array = DeepContent.characters_in_unlock_order()
	for key in delvers:
		var record: Dictionary = app.profile.characters[str(key)]
		record.birthstones = DeepContent.birthstone_keys(str(key)).filter(func(k: Variant) -> bool: return not str(k).is_empty())
		record.birthstone = _wordiest_variant(str(key))
	var lobby: Dictionary = app.session.lobby.duplicate(true)
	for i in range(1, 4):
		var id: String = "p%d" % i
		var who: String = str(delvers[(delvers.size() - i) % delvers.size()])
		lobby.order.append(id)
		lobby.members[id] = {"name": "Guest With A Long Name %d" % i, "character": who, "birthstone": _wordiest_variant(who), "ready": i % 2 == 0, "connected": true, "showcase": []}
	for host in [true, false]:
		home.refresh(app.profile, lobby, "hosting" if host else "joined", host, app.session.local_id if host else "p1", false, app.settings, "109775241234567890")
		home.open("descend")
		home._render()
		await _fits(screen, "the party with the wordiest Birthstones worn%s" % ("" if host else ", as a guest"))
		## The party is the chip's faces now (the owner's workshop review U1, December 2, 2026: no
		## party menu): each says who they go down as on its plate.
		var faces: Array = home.find_children("Seat*", "Button", true, false)
		check(faces.size() == lobby.order.size() and faces.all(func(f: Node) -> bool: return str((f as Control).tooltip_text).contains(" as ")), "every member's face says who they go down as")
	home._party_open = false
	## Every mine below the first, in each stone a deep start gives a head start, going down alone.
	var solo: Dictionary = app.session.lobby.duplicate(true)
	solo.daily = ""
	for key in DeepContent.mines_in_order():
		app.profile.mines[str(key)].merge({"unlocked": true, "boss": not DeepContent.is_endless(str(key)), "deepest": DeepContent.mine_bottom(str(key)), "runs": 99}, true)
	## Every run starts at the Quarry (December 2026): with every mine beaten and the lobby set
	## to a deeper one, the way down still offers no deep start, and the record of mines fits.
	for pair in _head_starters():
		app.profile.current_character = str(pair[0])
		app.profile.characters[str(pair[0])].birthstone = str(pair[1])
		solo.mine = "GEODE"
		home.refresh(app.profile, solo, "hosting", true, app.session.local_id, true, app.settings, "")
		home.open("descend")
		await _fits(screen, "the way down with every mine beaten, in %s" % str(pair[1]))
		check(home.find_child("StartWith", true, false) == null and home.find_child("Records", true, false) != null and home.find_child("Route", true, false) != null,
			"the way down in %s offers no deep start: every run's route and the record of mines beaten" % str(pair[1]))
	app.profile.current_character = str(kept.current)
	## The day's seam lending a variant, and borrowing another delver's stone.
	for borrowed in [false, true]:
		lobby.daily = _worn_day(borrowed)
		home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "109775241234567890")
		home.open("descend")
		await _fits(screen, "the daily dig %s" % ("borrowing a Birthstone" if borrowed else "lending a variant"))
		check(home.find_child("LentStone", true, false) != null, "the daily dig says the stone it %s" % ("borrows" if borrowed else "lends"))
	lobby.daily = ""
	home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "109775241234567890")
	## The ledger: every run in a variant, and conquests kept for every delver's every stone.
	for i in range(app.profile.history.size()):
		var who: String = str(delvers[i % delvers.size()])
		app.profile.history[i].character = who
		if not bool(app.profile.history[i].get("daily", false)):
			app.profile.history[i].birthstone = _wordiest_variant(who)
	var noted: int = 0
	for pair in DeepContent.all_birthstones():
		for key in DeepContent.mines_in_order():
			noted += 1
			if noted % 3 != 0:
				DeepProfile.note_stone_conquest(app.profile, str(pair[0]), str(pair[1]), str(key))
	for page in range(3):
		home._pages["ledger"] = page
		home.open("profile", true)
		await _fits(screen, "page %d of the profile's runs, every one in a variant" % page)
	home._pages["ledger"] = 0
	home.open("profile", true)
	await process_frame
	await process_frame
	var named: Array = home.find_children("DugAs", "Label", true, false)
	check(not named.is_empty(), "every run on the ledger's page names its delver and their stone")
	var marks: Control = home.find_child("StoneMarks", true, false)
	var heads: Control = home.find_child("StoneHeads", true, false)
	check(marks != null and heads != null and absf(marks.get_global_rect().position.x - heads.get_global_rect().position.x) <= 1.0 and absf(marks.get_global_rect().end.x - heads.get_global_rect().end.x) <= 1.0,
		"the ledger's conquest marks stand under their delvers' faces")
	app.profile.characters = kept.characters
	app.profile.history = kept.history
	app.profile.mines = kept.mines
	app.profile.stone_conquests = kept.conquests
	app.profile.current_character = str(kept.current)
	app._profile_changed()
	home.refresh(app.profile, app.session.lobby, "hosting", true, app.session.local_id, false, app.settings, "")
	home.open("descend")
	await process_frame

func _worn_run(app: Control) -> void:
	## Down the mine in a variant: the shaft head of the deepest start in each stone with a head
	## start, the bench's rail ending in it, its tip, and the close look at every one of the
	## eighteen as its wearer opens it (a count kept, a head start said), worn by its own delver
	## and lent to another, with a party member's sheet beside it.
	var descent: Control = app.descent
	var me_id: String = app.session.local_id
	var inspector: Script = load("res://view/inspect/inspector.gd")
	var plates: Script = load("res://view/ui/plates.gd")
	var deepest: String = str(DeepContent.mines_in_order().back())
	descent._end_shown = false
	descent._pages = {}
	descent._over_tab = "run"
	descent._over_seen = {}
	descent._hold = {}
	descent._stake_choosing = ""
	for pair in _head_starters():
		var who: String = str(pair[0])
		var dice: Array = []
		var keys: Array = DeepContent.character(who).dice
		for index in range(keys.size()):
			dice.append(DeepForge.die_from(keys[index], "fit_worn_d%d" % index))
		var rail: Array = []
		for skill in ["STRIKE", "GUARD", "MEND"]:
			var stone: Dictionary = DeepStone.make(str(skill), 4, 2, 3, [], {}, "fit_worn_%s" % str(skill).to_lower())
			stone.appraised = true
			rail.append(stone)
		var state: Dictionary = DeepDescent.new_run({"seed": 4242, "mine": deepest, "boons": true, "players": [{"id": me_id, "name": "W".repeat(DeepProfile.NAME_LIMIT), "character": who, "rail": rail, "dice": dice, "birthstone": str(pair[1])}]})
		var unit: Dictionary = DeepDescent.player(state, me_id)
		check(not unit.get("head_start", {}).is_empty(), "%s opens the deepest start with a head start" % str(pair[1]))
		descent.show_state(state)
		await _fits(screen, "the shaft head of a %s start in %s" % [deepest, str(pair[1])])
		await _above_dock(descent, "the shaft head of a %s start in %s" % [deepest, str(pair[1])])
		check(descent._page_holder.find_child("HeadStart", true, false) != null, "the shaft head says what %s opens with" % str(pair[1]))
		descent.open_bench("gems")
		await _fits(screen, "the bench's rail ending in %s" % str(pair[1]))
		descent._bench.close()
		var tip: Control = descent._run_dock._birth_plate(unit, DeepStone.birthstone_for(unit))
		screen.add_child(tip)
		await _fits(tip, "the tip of %s on the run dock" % str(pair[1]))
		check(tip.get_combined_minimum_size().x <= plates.WIDTH + 1.0, "%s's tip stays a plate wide (%d)" % [str(pair[1]), int(tip.get_combined_minimum_size().x)])
		tip.free()
	## Every Birthstone's sheet as its wearer opens it down the mine, with the most it can say.
	for pair in DeepContent.all_birthstones():
		for lent in [false, true]:
			var wearer: String = str(pair[0]) if not lent else ("ARDOR" if str(pair[0]) != "ARDOR" else "CADENCE")
			var unit: Dictionary = DeepBattle.make_player("fit_worn", "W".repeat(DeepProfile.NAME_LIMIT), wearer, [], [], -1, [], "")
			DeepBattle.wear(unit, str(pair[0]), str(pair[1]))
			unit.run_counts = {DeepBattle.TROPHIES: 999999, DeepBattle.GROWN: 99999}
			unit.head_start = {"trophies": 9999, "max_hp": 9999}
			var named: String = str(pair[1]) if not str(pair[1]).is_empty() else str(pair[0]) + "'s first stone"
			var sheet: CanvasLayer = inspector.new()
			screen.add_child(sheet)
			sheet.call("_frame", DeepUi.ACCENT, {})
			sheet.call("_fill_birthstone", DeepStone.birthstone_for(unit), {"unit": unit})
			for page in sheet.call("page_names"):
				sheet.call("show_page", page)
				await _fits(sheet, "the close look at %s as %s wears it down the mine, page '%s'" % [named, wearer, str(page)])
			sheet.free()
			if lent:
				continue
			var member: CanvasLayer = inspector.new()
			screen.add_child(member)
			member.call("_frame", DeepUi.ACCENT, {})
			member.call("_fill_member", unit, DeepUi.ACCENT)
			for page in member.call("page_names"):
				member.call("show_page", page)
				await _fits(member, "a party member in %s, page '%s'" % [named, str(page)])
			member.free()

# --- the appraisal -----------------------------------------------------------------------------

func _appraisals(app: Control) -> void:
	## The appraisal once it has all been read: the wordiest stone there can be, weighed
	## against the wordiest kept one, with every choice a player could be offered.
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var mine: Dictionary = DeepContent.mine(DeepContent.starter_mine())
	var inclusions: Array = DeepContent.section("inclusions").keys()
	inclusions.sort_custom(func(a: String, b: String) -> bool: return str(DeepContent.inclusion(a).get("text", "")).length() > str(DeepContent.inclusion(b).get("text", "")).length())
	var skills: Array = DeepContent.section("skills").keys()
	skills.sort_custom(func(a: String, b: String) -> bool: return str(DeepContent.skill(a).get("text", "")).length() > str(DeepContent.skill(b).get("text", "")).length())
	var raw: Dictionary = DeepForge.roll_stone(rng, mine, 20, 6, {"run": "fit", "source": "vein"}, "fit_appraise")
	raw.skill = str(skills[0])
	var riddled: Dictionary = raw.duplicate(true)
	riddled.clarity = 0
	riddled.carat = 20
	riddled.inclusions = inclusions.slice(0, DeepStone.inclusion_slots(0))
	var clear: Dictionary = raw.duplicate(true)
	clear.clarity = 5
	clear.inclusions = []
	var kept: Dictionary = riddled.duplicate(true)
	kept.appraised = true
	kept.id = "fit_kept"
	var home_actions: Array = Homecoming.single_actions(app.home, kept)
	var run_actions: Array = [ {"label": "Set in socket 6", "glyph": "gem", "caption": "Into the rail for the next fight"},
		{"label": "Into the bag", "glyph": "bag", "caption": "Set it from the bench any time", "dismiss": true},
		{"label": "Sell for 9999 pyrite", "glyph": "scales", "caption": "Half its worth, on the scales"}]
	## Every choice at home at once: both keeps and the sale.
	for found in [riddled, clear]:
		for owned in [ {}, kept]:
			for list in [home_actions, run_actions]:
				var sheet: CanvasLayer = load("res://view/gems/appraisal.gd").new()
				screen.add_child(sheet)
				sheet.call("build", found, {"owned": owned, "actions": list, "new_skill": owned.is_empty() and list == home_actions})
				sheet.call("finish")
				var what: String = "the appraisal of a %s stone%s, %s" % ["riddled" if found == riddled else "flawless", " weighed against a kept one" if not owned.is_empty() else "", "at home" if list == home_actions else "down the mine"]
				await _fits(sheet, what)
				check(sheet.get("_choices").visible and not sheet.get("_skip").visible, "%s ends on its choices" % what)
				sheet.free()

# --- the run ------------------------------------------------------------------------------------

func _run(app: Control) -> void:
	app._depart(9001)
	await process_frame
	var descent: Control = app.descent
	var run: Dictionary = app.session.run
	var me: Dictionary = app.session.local_player()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mine: Dictionary = DeepContent.mine(DeepContent.starter_mine())
	## The shaft head: the stakes, and a pick taken.
	descent.show_state(run)
	await _fits(screen, "the grubstake")
	## The day's seam at the shaft head, first dug, beaten before and not paid, with its
	## wordiest cards of every kind, and a full party along the strip.
	var wordiest := func(kind: String) -> String:
		var keys: Array = DeepEconomy.daily_modifiers(kind)
		keys.sort_custom(func(a: String, b: String) -> bool: return str(DeepContent.entry("daily_modifiers", a).get("name", "")).length() > str(DeepContent.entry("daily_modifiers", b).get("name", "")).length())
		return str(keys[0])
	var seam: Dictionary = {"date": DeepEconomy.today(), "rail": wordiest.call("rail"), "mods": [wordiest.call("hazard"), wordiest.call("blessing"), "BORROWED_BIRTHSTONE"],
		"birthstone": "FLORIN"}
	var standings: Array = [ {"eligible": true, "best_score": 0, "best_gold": 0}, {"eligible": true, "best_score": 999999, "best_gold": 99999}, {"eligible": false, "best_score": 0, "best_gold": 0}]
	var daily_state: Dictionary = run.duplicate(true)
	daily_state.daily = seam
	for i in range(1, 4):
		var other: Dictionary = DeepDescent.player(daily_state, app.session.local_id).duplicate(true)
		other.id = "fit_p%d" % i
		other.name = "Guest With A Long Name %d" % i
		daily_state.players.append(other)
	for standing in standings:
		descent.daily_best = standing
		descent.show_state(daily_state)
		await _fits(screen, "the grubstake of the day's seam for a party of four, standing %s" % JSON.stringify(standing))
	descent.daily_best = {}
	descent.show_state(run)
	var head_state: Dictionary = run.duplicate(true)
	var picks: Array = []
	for index in range(3):
		var candidate: Dictionary = DeepForge.roll_stone(rng, mine, 8, 6, {}, "fit_pick%d" % index)
		candidate.appraised = true
		candidate.clarity = 0
		candidate.inclusions = DeepContent.section("inclusions").keys().slice(0, 3)
		candidate.inclusions_revealed = true
		picks.append(candidate)
	head_state.grubstake.offers[app.session.local_id] = [ {"id": "fit_pick", "kind": "stone", "boons": ["PICK_STONE", "COST_WOUND"], "needs": ["pick"], "pick_kind": "stone", "picks": picks}]
	descent._stake_choosing = "fit_pick"
	descent.show_state(head_state)
	await _fits(screen, "a pick stake's three stones")
	descent._stake_choosing = ""
	await _deep_pages(app, descent, run)
	## Below the Quarry: a temporary stone for each of three locked sockets, one already set.
	var lent_state: Dictionary = run.duplicate(true)
	var lent_me: Dictionary = DeepDescent.player(lent_state, app.session.local_id)
	lent_me.temps = []
	for socket in range(3):
		var offered: Array = []
		for index in range(3):
			var candidate: Dictionary = picks[index].duplicate(true)
			candidate.id = "fit_lent%d_%d" % [socket, index]
			candidate.temporary = true
			candidate.fragile = true
			offered.append(candidate)
		lent_me.temps.append({"index": 2 + socket, "socket": "ANY", "picks": offered, "chosen": 1 if socket == 0 else -1})
	check(DeepDescent.temporary_left(lent_me) == 2, "two sockets still wait for their temporary stone")
	descent.show_state(lent_state)
	await _fits(screen, "the temporary stones for three locked sockets")
	await _above_dock(descent, "the temporary stones for three locked sockets")
	## A rail with nothing set at all: every one of six sockets waits, shown three at a time.
	for socket in range(3, 6):
		var offered: Array = []
		for index in range(3):
			var candidate: Dictionary = picks[index].duplicate(true)
			candidate.id = "fit_lent%d_%d" % [socket, index]
			candidate.temporary = true
			candidate.fragile = true
			offered.append(candidate)
		lent_me.temps.append({"index": socket - 3, "socket": "ANY", "picks": offered, "chosen": -1})
	check(DeepDescent.temporary_left(lent_me) == 5, "five sockets still wait for their temporary stone")
	descent.show_state(lent_state)
	await _fits(screen, "the temporary stones for six empty sockets")
	await _above_dock(descent, "the temporary stones for six empty sockets")
	## Then each die in the bowl is offered three to swap it for, one die at a time, at their
	## wordiest: a size off, a pattern, a material, an etching, and a face lost.
	for offer in lent_me.temps:
		offer.chosen = 0
	lent_me.dice_offers = []
	for index in range(lent_me.dice.size()):
		var original: Dictionary = lent_me.dice[index]
		DeepDice.etch(original, original.faces.size() - 1, "golden")
		var swaps: Array = []
		for step in [-1, 0, 3]:
			var offered: Dictionary = original.duplicate(true)
			if step != 0:
				DeepOddities.resize(offered, step)
			var stamped: Dictionary = DeepDice.make(str(offered.shape), str(offered.id), {"pattern": "split" if DeepDice.pattern_allows("split", str(offered.shape)) else "", "etches": DeepDice.etchings(offered)})
			offered.clear()
			offered.merge(stamped)
			offered.material = "cloud"
			DeepDice.etch(offered, 0, "exploding")
			swaps.append(offered)
		lent_me.dice_offers.append({"index": index, "die_id": str(original.id), "picks": swaps, "chosen": -1, "kept": index == 0})
	check(DeepDescent.dice_offers_left(lent_me) == lent_me.dice.size() - 1, "every die but the first still waits for its answer")
	descent.show_state(lent_state)
	await _fits(screen, "a die's three swaps at the shaft head")
	await _above_dock(descent, "a die's three swaps at the shaft head")
	## A heavy haul: raw and appraised stones in every color, and a few sealed Geodes. Each part
	## of the bag has to be heavy enough to wrap on its own.
	for i in range(80):
		var found: Dictionary = DeepForge.roll_stone(rng, mine, 6 + i % 12, 3, {"run": "fit", "source": "vein"}, "fit_haul%d" % i)
		if i % 2 == 0:
			found.appraised = true
			found.inclusions_revealed = true
		me.haul.append(found)
	for i in range(3):
		me.haul.append(DeepEconomy.roll_run_geode(rng, "QUARRY", {"run": "fit"}, "fit_haul_geode%d" % i))
	## The haul went into the run itself; the screen was last shown the shaft head's copy.
	descent.show_state(run)
	for which in ["gems", "dice"]:
		descent.open_bench(which)
		await _fits(screen, "the bench's %s tab" % which)
		for stone in me.haul.slice(0, 2):
			descent._bench._pick = str(stone.id) if which == "gems" else str(me.dice[0].id)
			descent._bench._render()
			await _fits(screen, "the bench's %s tab with something under the lamp" % which)
	descent._bench._pick = ""
	descent._bench._haul_page = 1
	descent.open_bench("gems")
	await _fits(screen, "the bench's second page of the haul")
	descent._bench._haul_page = 0
	descent._bench._render()
	for _wait in range(8):
		await process_frame
	_bench_page_full(descent._bench, "the bench's first page of a heavy haul")
	for part in ["raw", "geodes"]:
		descent._bench._haul_tab = part
		descent._bench._haul_page = 0
		descent._bench._render()
		await _fits(screen, "the bench's %s part of the haul" % part)
	for geode in me.haul.filter(func(s: Dictionary) -> bool: return DeepStone.is_geode(s)).slice(0, 1):
		descent._bench._pick = str(geode.id)
		descent._bench._render()
		await _fits(screen, "the bench with a Geode under the lamp")
	descent._bench._pick = ""
	descent._bench._haul_tab = "gems"
	descent._bench.close()
	descent._run_dock.set_drawer(true)
	await _fits(screen, "the open bag with a heavy haul")
	check(descent._run_dock._drawer.size.y >= 220.0, "the bag drawer grows to show every wrapped row")
	for part in ["raw", "geodes"]:
		descent._run_dock.show_appraised = part == "geodes"
		descent._run_dock.show_raw = part == "raw"
		descent._run_dock.show_geodes = part == "geodes"
		descent._run_dock._key = ""
		descent._run_dock.show_run(run)
		await _fits(screen, "the open bag showing its %s" % part)
	descent._run_dock.show_appraised = true
	descent._run_dock.show_raw = true
	descent._run_dock.show_geodes = false
	for by in ["carat", "grade", "color"]:
		descent._run_dock.sort_by = by
		descent._run_dock._reading = str(me.haul[0].id)
		descent._run_dock._key = ""
		descent._run_dock.show_run(run)
		await _fits(screen, "the open bag sorted by %s, reading a stone" % by)
	descent._run_dock._reading = ""
	descent._run_dock.set_drawer(false)
	## Every oddity, smithy and carver: its card along the bottom of its room.
	var room: Dictionary = run.duplicate(true)
	room.phase = "chamber"
	me.ore = 140
	for key in DeepContent.section("oddities"):
		room.chamber = {"kind": "oddity", "oddity": str(key), "results": {}, "depth": 1, "settled": false}
		for kind in DeepDescent.CARD_ROOMS:
			if DeepDescent.room_card(kind) == str(key):
				room.chamber.kind = kind
		descent.show_state(room)
		await _fits(screen, "the %s's card" % str(key))
		_way_out_clear(descent, "the %s's card" % str(key))
		_in_room(descent, "the %s's card" % str(key))
		await _asks_fit(descent, room, str(key))
		## And the second page of every piece of work on it: the thing to work on laid out
		## in full, with what it cannot be done to greyed out.
		for choice in DeepContent.oddity(str(key)).get("choices", []):
			if str(choice.get("needs", "")).is_empty():
				continue
			descent._oddity_step = str(choice.id)
			descent.show_state(room)
			await _fits(screen, "choosing what to %s at the %s" % [str(choice.get("label", choice.id)).to_lower(), str(key)])
		descent._oddity_step = ""
	## The ask in the middle of the screen while one of the party's own things is chosen: on
	## the dock the things that would do stay lit and the rest step back.
	for offered in [["die", me.dice], ["stone", me.haul.slice(0, 6)]]:
		descent._run_dock.offer(str(offered[0]), offered[1], "Which one?")
		descent.show_state(room)
		await _fits(screen, "the ask for one of the party's %s" % str(offered[0]))
		check(descent._ask.is_open(), "the ask is open for a %s" % str(offered[0]))
		descent._run_dock.cancel_offer()
	## A stall's die traded for one of the party's own: the whole bowl, the wrong sizes dimmed.
	var refusals: Dictionary = {str(me.dice[0].id): "Only a d8 can be traded for it."}
	descent._run_dock.offer("die", me.dice, "Trade one of your dice for the Cloud d8 · 140 pyrite", refusals)
	descent.show_state(room)
	await _fits(screen, "the ask for a die to trade, the wrong sizes dimmed")
	var lit: int = 0
	for die in me.dice:
		if descent._run_dock.spotlit("die", str(die.id)):
			lit += 1
	check(lit == me.dice.size() - 1, "every die but the one that will not do stays lit on the dock")
	check(descent._ask.take("die", str(me.dice[1].id)) and not descent._ask.take("die", str(me.dice[0].id)), "a lit die drops into the slot and a refused one does not")
	await _fits(screen, "the ask with a die in its slot")
	descent._run_dock.cancel_offer()
	check(not descent._ask.is_open(), "never mind closes the ask")
	descent.show_state(room)
	## What a motherlode gives up, what an oddity made, and what a stake did.
	var rewards: Dictionary = {"ore": 44, "stones": me.haul.slice(0, 4), "dice": me.dice.slice(0, 2)}
	descent._hold_page("spoils", {"title": "A motherlode", "glyph": "gem", "subtitle": "The rock gives up everything it had", "rewards": rewards})
	descent.show_state(run)
	await _fits(screen, "the spoils of a motherlode")
	descent._hold_page("oddity", {"oddity": str(DeepContent.section("oddities").keys()[0]), "room": "oddity",
		"result": {"message": "A long message about what the oddity did to you and your stones, and your dice as well.", "made": me.haul.slice(0, 3), "dice": me.dice.slice(0, 2), "lost": me.haul.slice(3, 5)}})
	descent.show_state(run)
	await _fits(screen, "what an oddity did")
	## A stone recut or refired on the ladder, and one that broke there.
	for broke in [false, true]:
		var worked: Dictionary = (me.haul[0] as Dictionary).duplicate(true)
		worked.appraised = true
		var worked_result: Dictionary = {"message": "A long message about the wheel, the stone on it and what came off it in the end.", "made": [], "lost": [], "changed": [], "dice": []}
		if broke:
			worked_result.lost = [str(worked.id)]
			worked_result.broke = {"field": "clarity", "stone": worked}
		else:
			worked_result.changed = [worked]
			worked_result.verdict = {"field": "cut", "was": 0, "now": 4, "better": 1}
		descent._hold_page("oddity", {"oddity": "GEMCUTTER", "room": "gemcutter", "result": worked_result})
		descent.show_state(run)
		await _fits(screen, "a stone %s at a gemcutter" % ("broken" if broke else "recut"))
	## Max HP that lasts the run (December 7, 2026): the well's Deep water, with the health mark
	## on its banner and both gains under it, and a Rest Stop's meal.
	descent._hold_page("well", {"message": "100 pyrite goes down into the dark. Deep water wells up and every wound closes: 22 HP back, and 10 more max HP until the run ends.",
		"well": {"rung": 11, "worth": 100, "tier": 3, "name": "Deep water", "kind": "heal", "ore": 0, "healed": 22, "max_hp": 10, "spent": 100}, "made": [], "room": "oddity"})
	descent.show_state(run)
	await _fits(screen, "the well's Deep water")
	descent._hold_page("oddity", {"oddity": "FIELD_MEDIC", "room": "rest_stop", "result": {"choice": "meal", "message": "You eat well. 5 more max HP until the run ends.",
		"made": [], "lost": [], "changed": [], "dice": [], "max_hp": 5}})
	descent.show_state(run)
	await _fits(screen, "a rest stop's meal")
	descent._hold_page("stake", {"result": {"boons": ["COST_CHIPPED", "REWARD_CARATS"], "message": "Strike is now judged Rough. Strike weighs 9 carats now.",
		"made": me.haul.slice(0, 2), "dice": me.dice.slice(0, 2), "changed": me.haul.slice(2, 3)}})
	descent.show_state(run)
	await _fits(screen, "what a stake did")
	descent._hold = {}
	## A won fight's spoils (review cards R1 and R4): three cards in one row along the bottom;
	## an elite's, a read stone first.
	for elite in [false, true]:
		var won: Dictionary = run.duplicate(true)
		won.phase = "tunnels"
		var winner: Dictionary = DeepDescent.player(won, app.session.local_id)
		DeepDescent._offer_spoils(won, winner, DeepDescent.streams_of(won), elite, true, 44, 0, 0)
		descent.show_state(won)
		await _fits(screen, "the spoils of %s" % ("an elite" if elite else "a fight"))
		var spoils_row: Node = descent._page_holder.find_child("SpoilsRow", true, false)
		check(spoils_row != null and spoils_row.get_children().filter(func(c: Node) -> bool: return c is DeepUi.HeadedCard).size() == 3, "the spoils lay out three cards in one row")
		## Review card E2 (December 6, 2026): no Skip in the corner and no "or skip" in the line; a
		## card must be taken, and one that anybody can take is always among them: more pyrite, or
		## at an elite's more health (December 7, 2026).
		var sure: String = "max_hp" if elite else "ore"
		check((descent._way_out_key == null or not is_instance_valid(descent._way_out_key)) and DeepDescent.spoils_of(won, app.session.local_id).get("cards", []).any(func(c: Dictionary) -> bool: return str(c.get("kind", "")) == sure),
			"no way past the spoils in the corner, and a %s card among them" % ("More health" if elite else "pyrite"))
		check(not descent._cross_sub.text.to_lower().contains("skip"), "the line says nothing of skipping: %s" % descent._cross_sub.text)
		descent._spoils_choose(0)
		await _fits(screen, "the spoils of %s, a card chosen" % ("an elite" if elite else "a fight"))
		var chosen: Array = spoils_row.get_children().filter(func(c: Node) -> bool: return c is DeepUi.HeadedCard).map(func(c: Node) -> String: return str(c.state))
		## Mobile pass R1/R2 (December 3, 2026): the chosen card's own foot is the commit (Take it,
		## the main action).
		var take: Variant = descent._main_button
		## Chosen, not taken, until its Take it is pressed (December 5, 2026).
		check(chosen == ["chosen", "passed", "passed"] and take is Button and is_instance_valid(take) and str((take as Button).name) == "FootTake",
			"a chosen card is chosen (not yet taken), the others passed, its foot's Take it is the main action: %s" % str(chosen))
		## A press on another card moves the choice; a second press on the chosen one takes it (E2).
		descent._spoils_choose(1)
		chosen = spoils_row.get_children().filter(func(c: Node) -> bool: return c is DeepUi.HeadedCard).map(func(c: Node) -> String: return str(c.state))
		check(chosen == ["passed", "chosen", "passed"], "a press on another card moves the choice there: %s" % str(chosen))
		var sent: Array = []
		var grab: Callable = func(c: Dictionary) -> void: sent.append(c)
		descent.command.disconnect(app._descent_command)
		descent.command.connect(grab)
		descent._spoils_choose(1)
		descent.command.disconnect(grab)
		descent.command.connect(app._descent_command)
		check(sent.size() == 1 and str(sent[0].get("kind", "")) == "spoils" and int(sent[0].get("pick", -1)) == 1, "a second press on the chosen card takes it: %s" % str(sent))
		descent._spoils_choose(2)
		descent._spoils_put_back()
		check(descent._main_button == null and descent._spoils_pick == -1, "put back, nothing is chosen and nothing is the main action")
		## The die a card works on lights on the dock while it is chosen (December 9, 2026), and goes
		## dark when it is put back; a card on no die lights none.
		var dealt: Array = DeepDescent.spoils_of(won, app.session.local_id).get("cards", [])
		for at in range(dealt.size()):
			descent._spoils_choose(at)
			var works_on: Array = [str(dealt[at].die_id)] if str(dealt[at].get("kind", "")) == "die" else []
			var marked: int = descent._run_dock.find_children("ChangeMark", "", true, false).size()
			check(descent._run_dock.changing() == works_on and marked == works_on.size(), "a chosen %s card lights the dice it works on, on the dock: %s (%d marked)" % [str(dealt[at].get("kind", "")), str(descent._run_dock.changing()), marked])
			descent._spoils_put_back()
		check(descent._run_dock.changing().is_empty(), "put back, no die is lit")
	## An open ask's work lights the die picked in it, or until one is every die it could take; work
	## done to every die at once, the dice it goes on.
	var die_ask: Dictionary = {"slots": [{"key": "die_id", "kind": "die"}]}
	check(descent.ask_dice(die_ask, {}, ["a", "b"]) == ["a", "b"] and descent.ask_dice(die_ask, {"die_id": "b"}, ["a", "b"]) == ["b"]
		and descent.ask_dice({"slots": [], "dice_changed": ["c"]}, {}, []) == ["c"] and descent.ask_dice({"slots": [{"key": "stone_id", "kind": "stone"}]}, {"stone_id": "s"}, []).is_empty(),
		"an ask lights the die picked, every candidate before, every die it goes on, and none for a stone")
	## The Warden's hoard (review card R2): read stones as cards along the bottom, the opal raw.
	var hall: Dictionary = run.duplicate(true)
	hall.depth = 8
	DeepDescent._offer_hoard(hall)
	descent.show_state(hall)
	await _fits(screen, "the Warden's hoard, read")
	var hoard_row: Node = descent._page_holder.find_child("HoardRow", true, false)
	check(hoard_row != null and hoard_row.get_child_count() >= 3, "the hoard lays out a card per pedestal")
	descent.show_state(run)
	## A fall with the haul still in hand: every stone rolls.
	var fallen: Dictionary = run.duplicate(true)
	fallen.phase = "salvage"
	var rolls: Array = []
	for stone in me.haul:
		var roll: Dictionary = {"stone": stone, "sides": 6, "roll": 6 if rolls.size() % 3 == 0 else 2, "kept": rolls.size() % 3 == 0, "tier": "FINE"}
		if rolls.size() % 2 == 0:
			## Insured: both throws are named on the card.
			roll.merge({"insured": true, "first": 2, "second": int(roll.roll)})
		rolls.append(roll)
	fallen.salvage = {}
	fallen.salvage[app.session.local_id] = {"rolls": rolls}
	descent._salvage_thrown = true
	for page in range(2):
		descent._pages["salvage"] = page
		descent.show_state(fallen)
		await _fits(screen, "page %d of the salvage of a heavy haul" % page)
	## The end of the run, with the whole haul coming home.
	var over: Dictionary = run.duplicate(true)
	over.phase = "over"
	over.outcome = "extracted"
	## With a full pocket.
	var pocket: Dictionary = DeepDescent.player(over, app.session.local_id)
	pocket.ore = 99999
	descent._end_shown = true
	descent._over_tab = "haul"
	for page in range(2):
		descent._pages["home"] = page
		descent.show_state(over)
		await _fits(screen, "page %d of the end of a run with a heavy haul" % page)
	## The run's stats, with the biggest numbers the count can show; and the party's, four
	## seats with one gone, every stat led by someone.
	var loud: Dictionary = DeepBattle.fresh_stats()
	for key in ["damage", "overkill", "block", "blocked", "healed", "overheal", "ore", "spent", "taken"]:
		loud[key] = 123456789
	loud.merge({"slain": 999, "slain_wardens": 99, "downs": 3, "revives": 12, "debuffs": {"poison": 99999, "scorched": 5}, "buffs": {"regeneration": 4444},
		"best_hit": {"amount": 98765432, "stone_id": "x", "skill": "STRIKE", "creature": "The Remembered Mirror Regent", "depth": 99}, "best_turn": {"amount": 99999999, "creature": "The Remembered Mirror Regent", "depth": 99, "turn": 12},
		"hands": {"quint": 3, "pair": 40}, "rerolls": 999, "rerolls_given": 1999, "birthstone": 99, "resonance": 999, "turns": 999, "fights": 99, "elites": 9, "wardens": 9, "stones": 99}, true)
	for stone in DeepStone.rail_stones(pocket):
		loud.gems[str(stone.id)] = {"damage": 123456789, "block": 1234567, "healed": 123456, "debuffs": 12345, "ore": 1234, "fires": 999, "best": 98765432}
	pocket.stats = loud
	descent._over_seen = {}
	descent._over_tab = "run"
	## With everything a run can move forward on its "This run" line.
	descent._progress = DescentScreen.progress_parts({"tier": 0, "deepest": {"GLASS_VEINS": 23}},
		{"purses": [{"mine": "GLASS_VEINS", "gold": 650, "warden": 1, "depth": 16}, {"mine": "GLASS_VEINS", "gold": 1300}], "first_met": DeepBestiary.in_mine("GLASS_VEINS")},
		{"mine": "GLASS_VEINS", "deepest": 24, "mines": [{"mine": "GLASS_VEINS", "deepest": 24}]}, app.profile, ["WARRENS"])
	check(descent._progress.size() >= 6, "a run that did everything says it all on its \"This run\" line (%d parts)" % descent._progress.size())
	descent.show_state(over)
	await _fits(screen, "the run's stats at the end of a run")
	descent._progress = []
	var crowd: Dictionary = over.duplicate(true)
	var names: Array = ["", "Marigold Underhill", "Tov", "Quill"]
	var callings: Array = ["", "VESPER", "RUE", "FLORIN"]
	for index in range(1, 4):
		var other: Dictionary = crowd.players[0].duplicate(true)
		other.id = "fit%d" % index
		other.seat = index
		other.name = names[index]
		other.character = callings[index]
		other.stats = loud.duplicate(true)
		other.stats.damage = 1000000 * index
		other.stats.healed = 50000 * (4 - index)
		other.connected = index != 3
		other.left_depth = 4
		crowd.players.append(other)
	descent._over_seen = {}
	descent._over_tab = "party"
	descent.show_state(crowd)
	await _fits(screen, "the party's stats at the end of a run")
	descent._over_tab = "haul"
	descent._over_seen = {}
	## The end of the day's seam, with a heavy haul scored, for every standing, and fallen.
	var dug: Dictionary = over.duplicate(true)
	dug.daily = seam
	dug.records.boss = true
	for standing in standings:
		descent.daily_best = standing
		descent._pages["home"] = 0
		descent.show_state(dug)
		await _fits(screen, "the end of the day's seam, standing %s" % JSON.stringify(standing))
	var fell: Dictionary = dug.duplicate(true)
	fell.outcome = "fallen"
	descent.show_state(fell)
	await _fits(screen, "the end of the day's seam, fallen")
	descent.daily_best = {}
	## The death recap (X1): a fall with a long turn kept and two pets lost, opened on its tab.
	var felled_run: Dictionary = over.duplicate(true)
	felled_run.outcome = "fallen"
	var felled: Dictionary = DeepDescent.player(felled_run, app.session.local_id)
	felled.fall = FallRecap.sample_fall()
	felled.pets_lost = [{"name": "Bartholomew the Third", "found_mine": "GLASS_VEINS", "fights": 12}, {"name": "Pip", "found_mine": "QUARRY", "fights": 3}, {"name": "Moss"}]
	descent._over_seen = {}
	descent._over_tab = "run"
	descent.show_state(felled_run)
	check(descent._over_tab == "fall", "a fallen run opens on the recap of its fall")
	await _fits(screen, "the death recap at the end of a fallen run")
	check(screen.find_child("FellTo", true, false) != null and screen.find_child("FallBlow", true, false) != null, "the recap names the blow and lists the turn")
	descent._over_seen = {}
	descent._end_shown = false
	descent._pages = {}
	descent._over_tab = "run"
	descent._over_seen = {}
	## A fight, planning, with every chip on show.
	var guard: int = 0
	while guard < 400 and not (DeepDescent.in_battle(app.session.run) and str(DeepDescent.battle(app.session.run).phase) == "planning"):
		guard += 1
		_advance(app)
	check(DeepDescent.in_battle(app.session.run), "the run reaches a fight")
	if DeepDescent.in_battle(app.session.run):
		var fight: Dictionary = DeepDescent.battle(app.session.run)
		var unit: Dictionary = DeepBattle.player(fight, app.session.local_id)
		unit.statuses = {"poison": 3, "curse": 10}
		unit.block = 6
		unit.buried = [1]
		unit.granted_rerolls = 1
		unit.sparkle = 100
		unit.run_mods = {"shrine": "pair"}
		for foe in fight.enemies:
			foe.statuses = {"poison": 2, "stun": 1}
			foe.block = 4
			foe.stolen_gold = 3
		descent.show_state(app.session.run)
		await _fits(screen, "a fight with every chip on show")

func _run_riders(dock: Control, unit: Dictionary, where: String) -> void:
	## Out of a fight the Void riders orbit their socket as moons, as the fight draws them (a
	## socket's first rider stands in front when it has no gem of its own); on the desk each
	## moon is dragged and looked at, and a ridden socket's popout lays every rider out.
	var moons: Array = dock.find_children("Moon*", "Control", true, false)
	var orbiting: int = 0
	var slots: int = (VoidMarks.MOON_ANGLES_TIGHT if BattleScreen.rail_tight(unit) else VoidMarks.MOON_ANGLES).size()
	for socket in range(DeepStone.socket_count(unit)):
		var line: int = DeepStone.riders_of(unit, socket).size()
		var round: int = line - (1 if not unit.rail[socket] is Dictionary and line > 0 else 0)
		orbiting += round if round <= slots else slots - 1
	check(moons.size() == orbiting and moons.all(func(m: Node) -> bool: return m is VoidMarks.VoidDisc), "%s draws its riders as moons round their sockets (%d, got %d)" % [where, orbiting, moons.size()])
	if not DeepUi.phone:
		check(moons.all(func(m: Control) -> bool: return m.mouse_filter == Control.MOUSE_FILTER_STOP and bool(m.has_meta("tip_hold"))), "%s: every moon answers the pointer and a held finger" % where)
	var ridden: int = -1
	for socket in range(DeepStone.socket_count(unit)):
		if DeepStone.riders_of(unit, socket).size() >= 2:
			ridden = socket
			break
	if ridden < 0:
		return
	dock._open_riders(ridden, 0)
	await process_frame
	var pop: Variant = dock._pop
	check(pop != null and is_instance_valid(pop) and pop.element_for(0) != null and pop.element_for(1) != null, "%s: a ridden socket's popout lays its riders out" % where)
	if pop != null and is_instance_valid(pop):
		var area: Rect2 = dock.get_global_rect()
		check(area.encloses(pop.get_global_rect()), "%s: the riders' popout stands inside the screen" % where)
	dock._close_riders()
	await process_frame

func _bench_page_full(bench: Control, where: String) -> void:
	## A page of the haul fills the tray before the next one begins: every tile on it fits, and
	## the tray has no room left for another row or another column.
	var room: Control = bench.find_child("HaulRoom", true, false)
	var tiles: Control = bench.find_child("HaulTiles", true, false)
	check(room != null and tiles != null and tiles.get_child_count() > 0, "%s: the haul's tray is drawn" % where)
	if room == null or tiles == null or tiles.get_child_count() == 0:
		return
	var first: Control = tiles.get_child(0)
	var last: Control = tiles.get_child(tiles.get_child_count() - 1)
	var gap: float = float(tiles.get_theme_constant("v_separation"))
	var across: int = 0
	for tile in tiles.get_children():
		if is_equal_approx((tile as Control).position.y, first.position.y):
			across += 1
	check(tiles.get_child_count() == bench._per_page, "%s: the page holds %d tiles (got %d)" % [where, bench._per_page, tiles.get_child_count()])
	check(last.position.y + last.size.y <= room.size.y + 0.5, "%s: the last row fits in the tray" % where)
	check(last.position.y + last.size.y + gap + first.size.y > room.size.y, "%s: no room for another row" % where)
	check(float(across + 1) * (first.size.x + gap) - gap > room.size.x, "%s: no room for another column" % where)

func _void_views(app: Control) -> void:
	## Fourteen Void gems riding five sockets, three or two to a socket: the dock, the bench
	## and the fight must still hold the whole rail on one page, with nothing scrolling.
	var run: Dictionary = app.session.run.duplicate(true)
	run.phase = "chamber"
	run.chamber = {"kind": "merchant", "stock": [], "settled": false, "appraisals": {}}
	var unit: Dictionary = DeepDescent.player(run, app.session.local_id)
	unit.downed = false
	unit.haul.clear()
	var keys: Array = DeepContent.section("skills").keys()
	var count: int = DeepStone.socket_count(unit)
	for index in range(14):
		var stone: Dictionary = DeepStone.make(str(keys[index]), 6, 4, 2, ["VOID"], {}, "fit_void%d" % index)
		stone.appraised = true
		stone.inclusions_revealed = true
		unit.riders[index % count].append(stone)
	DeepStone.normalize_rail(unit)
	check(unit.rail.size() == count and DeepStone.rider_count(unit) == 14, "fourteen riders leave the rail five sockets long")
	var rider: Dictionary = unit.riders[0][0]
	app.descent.show_state(run)
	await _fits(screen, "the run dock with fourteen riders")
	check(app.descent.find_children("*", "ScrollContainer", true, false).is_empty(), "the run dock has nothing that scrolls")
	await _run_riders(app.descent._run_dock, unit, "the run dock")
	app.descent._bench.open(run, "gems")
	app.descent._bench._pick = str(rider.id)
	app.descent._bench._render()
	await _fits(screen, "the bench with fourteen riders and one under the lamp")
	check(app.descent._bench.find_children("*", "ScrollContainer", true, false).is_empty(), "the bench has nothing that scrolls")
	app.descent._bench.close()
	var actions: Array = app.descent.appraisal_actions(rider)
	check(not actions.any(func(a: Dictionary) -> bool: return str(a.label).begins_with("Sell")), "the merchant's appraisal offers no sale for a fragile gem")
	var streams: Dictionary = DeepDescent.streams_of(run)
	DeepDescent._start_fight(run, streams, false, "")
	app.descent.show_state(run)
	await _fits(screen, "battle with fourteen riders")
	check(app.descent._battle.find_children("*", "ScrollContainer", true, false).is_empty(), "the battle dock has nothing that scrolls")
	check(app.descent._battle._socket_cards.size() == count + 14, "every gem and rider in the fight has a card or a chip to light")
	DeepDescent._finish(run, "extracted")
	app.descent._end_shown = true
	app.descent.show_state(run)
	await _fits(screen, "the end of a run with fourteen shattered gems")
	var sheet: CanvasLayer = load("res://view/gems/appraisal.gd").new()
	screen.add_child(sheet)
	sheet.call("build", rider, {"shatter": true, "actions": [ {"label": "Keep it"}]})
	sheet.call("finish")
	await _fits(sheet, "a fragile gem shattered under the workshop loupe")
	check(sheet._title.text == "Shattered" and not sheet._view.visible and sheet.actions.size() == 1 and sheet.actions[0].label == "Continue", "skipping a fragile appraisal ends with shards and no keep or sell action")
	sheet.free()

func _advance(app: Control) -> void:
	## One step of a run toward its next fight, taking the first of whatever is offered.
	var run: Dictionary = app.session.run
	## A twin in the bag (a stake's stone of a skill already on the rail) is settled first:
	## nothing else is allowed until it is.
	if not app.session.local_player().get("twin", {}).is_empty():
		app.session.send({"kind": "twin", "choice": "toss"})
		return
	match str(run.get("phase", "")):
		"grubstake":
			if str(app.session.local_player().get("stake", "")).is_empty():
				var offer: Dictionary = run.grubstake.offers[app.session.local_id][0]
				app.session.send({"kind": "stake", "offer": offer.id, "payload": {"pick": 0} if offer.needs.has("pick") else {}})
		"tunnels":
			var offer: Dictionary = run.offers[0]
			for candidate in run.offers:
				if str(candidate.kind) in ["fight", "elite"]:
					offer = candidate
			app.session.send({"kind": "vote_tunnel", "offer": offer.id})
		"chamber":
			if DeepDescent.in_battle(run):
				app.session.tick(0.5)
			elif str(run.chamber.kind) in DeepDescent.ROCK_ROOMS:
				var unit: Dictionary = app.session.local_player()
				## A keystone first: this walker's word on one that is out, else the key rock.
				var keyed: Dictionary = DeepDescent.keystone_move(run, str(unit.id))
				if not keyed.is_empty():
					app.session.send(keyed)
					return
				var open_spot: int = -1
				for spot in run.chamber.vein.spots:
					if str(spot.taken).is_empty() and str(spot.get("owner", unit.id)) == str(unit.id):
						open_spot = int(spot.index)
						break
				var can_swing: bool = int(unit.hp) > DeepDescent.swing_cost(run, unit)
				if open_spot >= 0 and can_swing and bool(unit.get("mining", false)):
					app.session.send({"kind": "strike", "spot": open_spot})
				else:
					app.session.send({"kind": "stop_mining"})
			elif str(run.chamber.kind) in ["oddity"] + DeepDescent.CARD_ROOMS:
				var oddity: Dictionary = DeepContent.oddity(str(run.chamber.oddity))
				app.session.send({"kind": "oddity", "choice": oddity.choices[oddity.choices.size() - 1].id})
			elif str(run.chamber.kind) == "merchant":
				app.session.send({"kind": "leave"})
		"landing":
			if str(app.session.local_player().get("respite", "")).is_empty():
				app.session.send({"kind": "respite", "choice": "rest"})
			else:
				app.session.send({"kind": "choose", "choice": "descend"})

# --- the keystones (docs/RUN_SHAPE.md "Keystones and laws", December 8, 2026) ----------------------

func _keystones(app: Control) -> void:
	## The keystones' screens, each on the page: the Rift's door on the strip, a vein with its key
	## rock (cracked, its bill said), the freed keystone's card alone and in a party, a fight under
	## the law, the law's plate, and the conquest sheet with the door open and sealed.
	var Keystones: Script = load("res://view/run/parts/keystones.gd")
	var Marks: Script = load("res://view/run/keystone_marks.gd")
	app._depart(9017)
	await process_frame
	await process_frame
	var descent: Control = app.descent
	var me_id: String = app.session.local_id
	check(DeepDescent.keystones_on(app.session.run), "a run sets out with keystones (the pack's switch is on)")
	var room: Dictionary = app.session.run.duplicate(true)
	room.phase = "chamber"
	room.chamber = {"kind": "vein", "depth": int(room.get("depth", 1)), "settled": false}
	DeepDescent._dig_vein(room, DeepDescent.streams_of(room), false)
	var rock: Dictionary = DeepDescent.key_rock(room)
	check(not rock.is_empty() and not bool(rock.cracked), "the first vein of a mine has its key rock")
	descent.show_state(room)
	await _fits(screen, "a vein with its key rock")
	## The strip: the Rift's mark, three sockets (this mine's cut to its keystone, two blanks), 0 of 3.
	var door: Control = descent.find_child("KeystonePlate", true, false)
	var sockets: Array = door.find_children("Socket*", "TextureRect", true, false) if door != null else []
	check(door != null and door.is_visible_in_tree() and sockets.size() == 3 and str(sockets[0].get_meta("mine", "")) == str(room.mine)
		and str(sockets[1].get_meta("mine", "x")).is_empty() and str(sockets[2].get_meta("mine", "x")).is_empty(), "the strip shows the Rift's door: this mine's socket and two blanks")
	var count: Label = door.find_child("Count", true, false) if door != null else null
	check(count != null and count.text == "0 of 3", "the door counts 0 of 3 (%s)" % (count.text if count != null else "none"))
	var tip: String = Keystones.tracker_tip(room)
	check(tip.contains(str(DeepContent.keystone(str(room.mine)).name)) and tip.contains(Keystones.HELPER) and tip.contains("chosen at the fork"), "the door's words name the keystone, its law with the helper line, and the places not chosen")
	check(not tip.to_lower().contains(" key ") and not tip.contains("Click"), "the door's words say keystone, never key")
	## Before its first swing the key rock gives nothing away.
	var plain := VBoxContainer.new()
	screen.add_child(plain)
	check(descent._pick_chip(plain, "spot:%d" % int(rock.spot)) and _said_in(plain).contains("Dark rock") and not _said_in(plain).to_lower().contains("keystone"), "the key rock's plate says nothing of a keystone before it is struck")
	plain.free()
	## Cracked: the line over the room, and the bill.
	room.players[0].strikes = 5
	check(DeepDescent.command(room, me_id, {"kind": "strike", "spot": int(rock.spot)}).ok, "a swing cracks the key rock")
	descent.show_state(room)
	await _fits(screen, "the key rock cracked")
	var left: int = int(DeepDescent.key_rock(room).left)
	check(descent._cross_sub.text == Keystones.stuck_words(left) and descent._cross_sub.text.begins_with("A keystone is stuck fast"), "the room says the keystone is stuck fast and how many swings free it (%s)" % descent._cross_sub.text)
	var bill: Dictionary = DeepDescent.keystone_bill(room, me_id)
	var said := VBoxContainer.new()
	screen.add_child(said)
	check(descent._pick_chip(said, "spot:%d" % int(rock.spot)), "the cracked rock has a plate")
	var words: String = _said_in(said)
	check(words.contains(str(DeepContent.keystone(str(room.mine)).name)) and words.contains("Stuck fast") and words.contains(Keystones.bill_words(bill)) and words.contains("1 HP"),
		"its plate says the keystone, the swings left, each price and the whole, and the 1 HP floor: %s" % words)
	await _fits(said, "the cracked key rock's plate")
	said.free()
	if DeepUi.phone:
		var tag: Control = descent.find_child("KeystoneTag", true, false)
		check(tag != null and tag.is_visible_in_tree() and _said_in(tag).contains("Stuck fast"), "the phone pins the bill over the rock")
	## Freed: the card.
	var sent: Array = []
	var heard := func(command: Dictionary) -> void: sent.append(command)
	descent.command.connect(heard)
	var guard: int = 0
	while DeepDescent.keystone_pending(room).is_empty() and guard < 8:
		guard += 1
		DeepDescent.command(room, me_id, {"kind": "strike", "spot": int(rock.spot)})
	check(not DeepDescent.keystone_pending(room).is_empty(), "the last swing frees the keystone and the room waits on the party")
	descent.show_state(room)
	await _fits(screen, "the freed keystone's card")
	var card: Control = descent.find_child("KeystoneCard", true, false)
	check(card != null and card.is_visible_in_tree(), "the freed keystone's card is up")
	if card != null:
		var law: String = str(DeepContent.keystone(str(room.mine)).law)
		var sentence: Label = card.find_child("Sentence", true, false)
		var helper: Label = card.find_child("Helper", true, false)
		var take: Button = card.find_child("Take", true, false)
		var leave: Button = card.find_child("Leave", true, false)
		var freed: Label = card.find_child("Freed", true, false)
		check(sentence != null and sentence.text == DeepContent.law_text(law) and helper != null and helper.text == Keystones.HELPER, "the card says the law from the pack, and the helper line under it")
		check(freed != null and freed.text.contains("1 OF 3") and _said_in(card).contains(str(DeepContent.law(law).name)), "the card says which of the three it is and the law's name")
		check(take != null and leave != null and take.text == "Take the keystone" and _said_in(leave).contains("Leave it in the rock") and _said_in(leave).contains(Keystones.LEAVE_NOTE), "its two answers: take it, or leave it in the rock (the Rift stays shut)")
		check(not _said_in(card).to_upper().contains("A LAW") and card.find_child("Votes", true, false) == null, "no other words on it: no law banner, and alone no votes")
		var plate: Control = card.find_child("Plate", true, false)
		check(plate != null and Rect2(Vector2.ZERO, Vector2(screen.size)).grow(1.0).encloses(plate.get_global_rect()), "the card stands on the screen")
		if leave != null:
			leave.pressed.emit()
			check(sent.size() == 1 and str(sent[0].get("kind", "")) == "keystone" and str(sent[0].get("choice", "")) == "leave", "Leave it in the rock sends the keystone command: %s" % str(sent))
		if take != null:
			take.pressed.emit()
			check(sent.size() == 2 and str(sent[1].get("choice", "")) == "take", "Take the keystone sends it too: %s" % str(sent))
	descent.command.disconnect(heard)
	## In a party the votes stand under the answers, as at a fork.
	var shared: Dictionary = room.duplicate(true)
	var mate: Dictionary = shared.players[0].duplicate(true)
	mate.id = "p_mate"
	mate.name = "Guest With A Long Name"
	mate.seat = 1
	shared.players.append(mate)
	shared.chamber.vein.keystone.votes["p_mate"] = "leave"
	descent.show_state(shared)
	await _fits(screen, "the freed keystone's card in a party")
	var voted: Control = descent.find_child("KeystoneCard", true, false)
	var votes: Control = voted.find_child("Votes", true, false) if voted != null else null
	## The room is dimmed down to the dock's own edge: on the phone, where a party's seat tabs
	## stand on the dock with the floor showing between them, behind the tabs as well.
	var shade: Control = voted.find_child("Shade", true, false) if voted != null else null
	var seat_tabs: Control = descent._run_dock._tab_bar
	if DeepUi.phone:
		check(shade != null and seat_tabs != null and seat_tabs.is_visible_in_tree() and shade.get_global_rect().end.y >= seat_tabs.get_global_rect().end.y - 1.0,
			"the card's dim reaches behind the party's seat tabs (%.0f, the tabs end at %.0f)" % [shade.get_global_rect().end.y if shade != null else -1.0, seat_tabs.get_global_rect().end.y if seat_tabs != null else -1.0])
	check(votes != null and _said_in(votes).contains("leave it") and _said_in(votes).contains("thinking") and _said_in(votes).contains("coin toss"), "a party's card shows who has said what, and how a tie goes")
	## Taken: the card goes, the door fills, the law binds.
	check(DeepDescent.command(room, me_id, {"kind": "keystone", "choice": "take"}).ok and DeepDescent.keystone_state(room, str(room.mine)) == "taken", "the word is taken by the rules")
	descent.show_state(room)
	await process_frame
	await process_frame
	check(descent.find_child("KeystoneCard", true, false) == null or not descent.find_child("KeystoneCard", true, false).is_visible_in_tree(), "the card goes once the party has spoken")
	door = descent.find_child("KeystonePlate", true, false)
	count = door.find_child("Count", true, false) if door != null else null
	sockets = door.find_children("Socket*", "TextureRect", true, false) if door != null else []
	check(count != null and count.text == "1 of 3" and sockets.size() == 3 and str(sockets[0].get_meta("state", "")) == "taken", "the door holds it: 1 of 3")
	## A fight under the law: a pill for it beside the turn, and its plate.
	var laws: Array = DeepDescent.party_laws(room)
	check(laws.size() == 1, "the taken keystone's law binds the party (%s)" % str(laws))
	var fight: Dictionary = room.duplicate(true)
	fight.chamber = {"kind": "fight", "depth": int(fight.get("depth", 1)), "settled": false}
	DeepDescent._start_fight(fight, DeepDescent.streams_of(fight), false, "")
	check(DeepDescent.battle(fight).get("laws", []) == laws, "the fight is handed the party's laws")
	descent.show_state(fight)
	await _fits(screen, "a fight under a law")
	for law in laws:
		var pill: Control = descent._battle.law_pill(str(law))
		check(pill != null and pill.is_visible_in_tree() and _said_in(pill) == str(DeepContent.law(str(law)).name), "the law has its pill beside the turn, by its name from the pack")
		var plate_said: Control = Keystones.law_plate(str(law))
		screen.add_child(plate_said)
		check(_said_in(plate_said).contains(str(DeepContent.law(str(law)).name)) and _said_in(plate_said).contains(DeepContent.law_text(str(law)).left(12)) and _said_in(plate_said).contains(Keystones.HELPER.left(20)), "the pill's plate says the law in full with the helper line")
		await _fits(plate_said, "a law's plate")
		plate_said.free()
	## Three laws at once (every keystone taken): the pills still fit beside the turn.
	var all_laws: Array = DeepContent.section("laws").keys()
	DeepDescent.battle(fight).laws = all_laws.slice(0, 3)
	descent.show_state(fight)
	await _fits(screen, "a fight under three laws")
	check(descent._battle.find_children("LawPill_*", "PanelContainer", true, false).filter(func(p: Node) -> bool: return not p.is_queued_for_deletion()).size() == mini(3, all_laws.size()), "a pill for each law in force")
	## The drawings: the six and the blank, every one its own shape.
	var shapes: Dictionary = {}
	for key in ["QUARRY", "SEEPS", "GLASS_VEINS", "WARRENS", "FURNACE", "GEODE", Marks.BLANK]:
		var image: Image = Marks.raster(str(key), "socket", 32)
		shapes[image.get_data().hex_encode().md5_text()] = key
		check(Marks.texture(str(key), "held", 32) != null and not image.is_invisible(), "the %s keystone is drawn" % ("blank" if str(key).is_empty() else str(key)))
	check(shapes.size() == 7, "the six keystones and the blank are seven different shapes (%d)" % shapes.size())
	for key in DeepContent.section("mines"):
		if not DeepContent.keystone(str(key)).is_empty():
			check(Marks.known(str(key)), "%s's keystone has a drawing" % str(key))
	await _keystone_door(app)
	await _rift_door(app)

func _rift_door(app: Control) -> void:
	## The Rift's door in the last boss hall (round 11, KD_A, December 9, 2026): the hall has it,
	## its places in route order; sealed, the hall's line says so, and a press on it sends nothing
	## and changes nothing in the run; open, a press is the party's word to go in; and the scene's
	## words, at their fullest, keep to the screen (the room's camera is the scene's own here).
	var Rooms: Script = load("res://view/run/parts/rooms.gd")
	var descent: Control = app.descent
	var me_id: String = app.session.local_id
	for sealed in [true, false]:
		var run: Dictionary = DeepDescent.new_run({"seed": 4242, "players": [{"id": me_id, "character": "ARDOR", "name": "Player"}], "keystones": true})
		for stage in range(DeepDescent.run_mines()):
			var bottom: int = int(DeepDescent.mine_of(run).get("depth", 16))
			run.keystones[str(run.mine)] = {"state": "left" if sealed and stage == DeepDescent.run_mines() - 1 else "taken", "by": me_id, "depth": 3}
			run.phase = "landing"
			run.depth = bottom
			run.records.deepest = bottom
			run.records.boss = true
			run.landing = {"depth": bottom, "warden_next": true, "cleared": true, "respites": {}}
			if stage < DeepDescent.run_mines() - 1:
				DeepDescent._push_on(run, DeepDescent.streams_of(run), str(DeepDescent.fork_offers(run)[0]))
		var what: String = "the Rift's door, %s" % ("sealed" if sealed else "open")
		var place: Dictionary = descent._place_of(run)
		var door_slots: Array = place.door.get("slots", []) if place.get("door", null) is Dictionary else []
		check(door_slots.map(func(s: Dictionary) -> String: return str(s.mine)) == DeepDescent.keystone_slots(run).map(func(s: Dictionary) -> String: return str(s.mine)) and door_slots.size() == 3,
			"%s: the last boss hall has the door, its places in route order (%s)" % [what, str(door_slots)])
		descent.show_state(run)
		await process_frame
		await process_frame
		## A boss's hall stands its head in the middle (round 12, DOOR_HALL).
		check(not descent._head_right, "%s: the hall's head stands in the middle" % what)
		if sealed:
			var line: String = descent._cross_sub.text
			check(line == Rooms.sealed_line(run) and line.contains("one keystone short") and not line.contains("nowhere further down"), "%s: the hall says the door is sealed: %s" % [what, line])
		var sent: Array = []
		var heard := func(command: Dictionary) -> void: sent.append(command)
		descent.command.connect(heard)
		var before: String = JSON.stringify(run)
		descent._rift_door_pressed()
		descent.command.disconnect(heard)
		if sealed:
			check(sent.is_empty() and JSON.stringify(run) == before, "%s: a press on it sends nothing and changes nothing in the run (%s)" % [what, str(sent)])
		else:
			check(sent.size() == 1 and str(sent[0].get("kind", "")) == "choose" and str(sent[0].get("choice", "")) == "descend" and str(sent[0].get("via", "")) == DeepDescent.endless_mine(),
				"%s: a press on it is the party's word to go into the Rift (%s)" % [what, str(sent)])
	descent.show_state(app.session.run)
	await process_frame
	## The scene's words over a door and a camera of their own, at their fullest.
	var Door: Script = load("res://view/battle/rift_door.gd")
	var Scene: Script = load("res://view/run/rift_scene.gd")
	var biome: Dictionary = load("res://view/battle/biomes.gd").for_depth("GLASS_VEINS", 22, "warden", -1)
	var cam := Camera3D.new()
	screen.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 2.4, 6.0), Vector3(0.0, 2.0, -19.0), Vector3.UP)
	var canvas := Vector2(screen.size)
	var strip: float = DeepUi.pt(34) if DeepUi.phone else 58.0
	for kind in ["open", "sealed"]:
		var door: Node3D = Door.new()
		screen.add_child(door)
		door.position = Vector3(0, 0, -19.0)
		door.build(biome, ["QUARRY", "SEEPS", "GLASS_VEINS"].map(func(m: String) -> Dictionary: return {"mine": m, "state": "left" if kind == "sealed" and m == "GLASS_VEINS" else "taken"}), 7)
		var scene: Control = Scene.new()
		screen.add_child(scene)
		scene.setup(kind, door, cam, func(p: Vector3) -> Vector2: return cam.unproject_position(p), [], ["The Prism Keystone"] if kind == "sealed" else [], Rect2(Vector2(0, strip), canvas - Vector2(0, strip)))
		scene.seek(scene._open_at + 1.4 if kind == "open" else scene._stamp_at + 0.8)
		await _fits(scene, "the Rift door's %s words" % kind)
		for part in ([scene._title_box] if kind == "open" else [scene._stamp, scene._line]):
			var box: Rect2 = (part as Control).get_global_rect()
			check((part as Control).modulate.a > 0.9 and Rect2(Vector2.ZERO, canvas).encloses(box), "the Rift door's %s words stand on the screen (%s)" % [kind, str(box)])
		scene.free()
		door.free()
	cam.free()

func _keystone_door(_app: Control) -> void:
	## The conquest sheet with the Rift's door open (all three taken: the Rift on offer, its plate
	## holding them) and sealed (one left in its rock: no way down, the page says what is short).
	var Sheet: Script = load("res://view/inspect/conquest_sheet.gd")
	for sealed in [false, true]:
		var run: Dictionary = DeepDescent.new_run({"seed": 4242, "players": [{"id": "p0", "character": "ARDOR", "name": "Player"}], "keystones": true})
		for stage in range(DeepDescent.run_mines()):
			var bottom: int = int(DeepDescent.mine_of(run).get("depth", 16))
			run.keystones[str(run.mine)] = {"state": "left" if sealed and stage == DeepDescent.run_mines() - 1 else "taken", "by": "p0", "depth": 3}
			run.phase = "landing"
			run.depth = bottom
			run.records.deepest = bottom
			run.records.boss = true
			run.landing = {"depth": bottom, "warden_next": true, "cleared": true, "respites": {}}
			if stage < DeepDescent.run_mines() - 1:
				DeepDescent._push_on(run, DeepDescent.streams_of(run), str(DeepDescent.fork_offers(run)[0]))
		var view: Dictionary = Sheet.view_of(run, {}, {}, "p0")
		var what: String = "the Rift's door, %s" % ("sealed" if sealed else "open")
		check(bool(view.sealed) == sealed and view.keystones.size() == 3 and view.offers.is_empty() == sealed, "%s: the sheet reads the door (%s)" % [what, Sheet.door_words(view)])
		var holder := Control.new()
		holder.size = Vector2(screen.size)
		screen.add_child(holder)
		var stage_box := Control.new()
		var map_size: Vector2 = Vector2(DeepUi.pt(270), DeepUi.pt(260)) if DeepUi.phone else Vector2(Sheet.MAP_SIZE.x, 874.0)
		stage_box.position = Vector2(DeepUi.safe_left + 4.0, 12.0) if DeepUi.phone else Vector2(16, 12)
		stage_box.custom_minimum_size = map_size
		stage_box.size = map_size
		holder.add_child(stage_box)
		var page := DeepUi.vbox(holder, 0)
		page.position = Vector2(stage_box.position.x + map_size.x + DeepUi.pt(10), DeepUi.pt(30)) if DeepUi.phone else Vector2(810, 140)
		page.custom_minimum_size.x = DeepUi.pt(380) if DeepUi.phone else Sheet.PAGE_WIDTH - 48.0
		Sheet.map(stage_box, view)
		Sheet.below(page, view)
		await _fits(holder, what)
		var rift: Control = stage_box.find_child("Mine_" + DeepDescent.endless_mine(), true, false)
		var sockets: Array = rift.find_children("Socket*", "TextureRect", true, false) if rift != null else []
		check(sockets.size() == 3 and sockets.filter(func(s: Node) -> bool: return str(s.get_meta("state", "")) == "taken").size() == (2 if sealed else 3), "%s: the Rift's plate holds the door's three sockets" % what)
		var cut: Array = []
		for word in (rift.find_children("*", "Label", true, false) if rift != null else []):
			var l: Label = word
			if l.clip_text and l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 2.0:
				cut.append(l.text)
		check(cut.is_empty(), "%s: no word on the Rift's plate is cut short: %s" % [what, str(cut)])
		if sealed:
			check(page.find_child("Sealed", true, false) != null and _said_in(page).contains(Sheet.missing_words(view)) and Sheet.door_words(view).begins_with("Sealed") and Sheet.missing_words(view).contains("Keystone"),
				"%s: the page says the Rift is sealed and which keystone the party is short of" % what)
			check(page.find_children("Socket*", "TextureRect", true, false).size() == 3, "%s: the page shows the door" % what)
		else:
			check(view.offers == [DeepDescent.endless_mine()] and Sheet.door_words(view) == "3 of 3 keystones" and page.find_child("Sealed", true, false) == null, "%s: the way down is offered as it always was" % what)
		holder.free()
		## What the kill opened, said quietly on the sheet: never "The Rift is open" beside a sealed
		## door, whatever the profile's own record of the Rift now holds; the Hazard it raised is said.
		var opened: String = Sheet.opened_line(view.merged({"unlocked": [{"mine": DeepDescent.endless_mine()}, {"tier": 1}], "purse": 0}, true))
		check(opened.contains("%s is open" % DeepContent.mine_name(DeepDescent.endless_mine())) != sealed and opened.contains("Hazard 1 is open"),
			"%s: the sheet %s the Rift is open (%s)" % [what, "does not say" if sealed else "says", opened])
		## The run's end page after that win: over a sealed Rift, the door's sockets as the run
		## left them and what it was short of stand on the strip of what the run was.
		var RunEnd: Script = load("res://view/run/parts/run_end.gd")
		var descent: Control = _app.descent
		var over: Dictionary = run.duplicate(true)
		over.phase = "over"
		over.outcome = "conquered"
		descent._end_shown = true
		descent._over_tab = "run"
		descent.show_state(over)
		await _fits(screen, "the end of a run won, %s" % what)
		var line: Control = descent.find_child("OverDoor", true, false)
		var words: Label = descent.find_child("OverDoorWords", true, false) as Label
		if sealed:
			check(line != null and line.is_visible_in_tree() and line.find_children("Socket*", "TextureRect", true, false).size() == 3
				and line.find_children("Socket*", "TextureRect", true, false).filter(func(s: Node) -> bool: return str(s.get_meta("state", "")) == "taken").size() == 2,
				"%s: the end page shows the door, two keystones in it and one socket empty" % what)
			check(words != null and words.is_visible_in_tree() and words.text == RunEnd.sealed_words(over) and (words.text.ends_with(" Keystones") or words.text == "1 Keystone"), "%s: and says what the run was short of (%s)" % [what, words.text if words != null else "nothing"])
			if words != null:
				check(words.get_theme_font("font").get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, words.get_theme_font_size("font_size")).x <= words.size.x + 2.0, "%s: its words are not cut short" % what)
		else:
			check((line == null or not line.is_visible_in_tree()) and RunEnd.sealed_words(over).is_empty(), "%s: the end page of a run that opened the door says nothing of a seal" % what)
		descent._end_shown = false
	_app.descent.show_state(_app.session.run)
	await process_frame
	await process_frame

func _said_in(node: Node) -> String:
	## Every word a control shows, joined: its own text and its labels'.
	var parts: PackedStringArray = []
	if node is Label or node is Button:
		parts.append(str(node.get("text")))
	elif node is RichTextLabel:
		parts.append((node as RichTextLabel).get_parsed_text())
	for child in node.get_children():
		var more: String = _said_in(child)
		if not more.is_empty():
			parts.append(more)
	return " ".join(parts)

# --- the check ----------------------------------------------------------------------------------

func _deep_pages(app: Control, descent: Control, run: Dictionary) -> void:
	## Nov 5 round 4 (docs/DEEP_START.md): a deep start's Grubstake, and each card chosen on a
	## page of its own at its biggest (the Rift: ten stones, turned a page at a time, and eight
	## dice), choices made; a Smith's Voucher's better work at the smithy and the carver, and the
	## carver's three-face ask on a d20.
	var me_id: String = app.session.local_id
	for entry in [["WARRENS", 3], ["RIFT", 6]]:
		var mine_key: String = str(entry[0])
		var k: int = int(entry[1])
		var state: Dictionary = run.duplicate(true)
		state.phase = "grubstake"
		state.mine = mine_key
		state.deep_start = k
		state.erase("daily")
		var unit: Dictionary = DeepDescent.player(state, me_id)
		unit.stake = ""
		unit.temps = []
		unit.erase("dice_offers")
		unit.erase("twin")
		var rng := RandomNumberGenerator.new()
		rng.seed = 60 + k
		var hand: Array = [DeepBoons._make_deep_offer(state, unit, "BAG_OF_GEMS", rng, k), DeepBoons._make_deep_offer(state, unit, "BAG_OF_DICE", rng, k),
			DeepBoons._make_deep_offer(state, unit, "ONE_MATERIAL", rng, k)]
		DeepBoons._number(hand)
		state.grubstake = {"offers": {me_id: hand}, "chosen": {}}
		descent._stake_choosing = ""
		descent.show_state(state)
		await _fits(screen, "a %s start's Grubstake" % mine_key)
		await _above_dock(descent, "a %s start's Grubstake" % mine_key)
		descent._stake_choosing = "stake0"
		descent.show_state(state)
		for index in range(int(hand[0].take)):
			descent._gem_bag_toggle(hand[0], index)
		await _fits(screen, "a %s start's Bag of Gems, %d of %d chosen" % [mine_key, int(hand[0].take), hand[0].picks.size()])
		await _above_dock(descent, "a %s start's Bag of Gems" % mine_key)
		descent._stake_choosing = "stake1"
		descent.show_state(state)
		descent._bag_trade("bag", 0, "hand", 0)
		descent._bag_trade("bag", hand[1].picks.size() - 1, "hand", unit.dice.size() - 1)
		descent._bag_click("bag", 1)
		await _fits(screen, "a %s start's Bag of Dice, two dice traded and one held" % mine_key)
		await _above_dock(descent, "a %s start's Bag of Dice" % mine_key)
		descent._stake_choosing = "stake2"
		descent.show_state(state)
		await _fits(screen, "a %s start's One Material" % mine_key)
		await _above_dock(descent, "a %s start's One Material" % mine_key)
		## Hammered and A Wild Face (round 5): every die and the charges, some spent.
		var charges: Array = [DeepBoons._make_offer(state, unit, "kit", ["HAMMERED"], rng, k), DeepBoons._make_offer(state, unit, "terms", ["COST_WOUND", "REWARD_WILD"], rng, k)]
		DeepBoons._number(charges)
		state.grubstake.offers[me_id] = charges
		for at in range(2):
			descent._stake_choosing = "stake%d" % at
			descent.show_state(state)
			descent._charge_hit(charges[at], str(unit.dice[0].id))
			descent._charge_hit(charges[at], str(unit.dice[0].id))
			var named: String = "Hammered" if at == 0 else "A Wild Face"
			await _fits(screen, "a %s start's %s, two charges spent" % [mine_key, named])
			await _above_dock(descent, "a %s start's %s" % [mine_key, named])
		state.grubstake.offers[me_id] = hand
		descent._stake_choosing = ""
	await _quarry_deep_cards(descent, run, me_id)
	for room in [["smithy", "SMITHY", {"pattern": "split"}, false], ["carver", "CARVER", {"etching": "golden"}, false], ["smithy", "SMITHY", {"pattern": "split"}, true],
			["gemcutter", "GEMCUTTER", {}, false], ["gemcutter", "GEMCUTTER", {}, true]]:
		var at_room: Dictionary = run.duplicate(true)
		at_room.phase = "chamber"
		## The last is a lucky smithy (round 5): better work for everyone, nobody's voucher.
		at_room.chamber = {"kind": str(room[0]), "oddity": str(room[1]), "results": {}, "depth": 2, "settled": false, "vouchered": [] if bool(room[3]) else [me_id], "lucky": bool(room[3]), "offer": room[2]}
		var holder: Dictionary = DeepDescent.player(at_room, me_id)
		holder.vouchers = 2
		holder.oddity_choice = ""
		holder.downed = false
		descent._oddity_step = ""
		descent.show_state(at_room)
		await _fits(screen, ("a lucky %s" if bool(room[3]) else "a voucher holder's %s") % str(room[0]))
		if str(room[0]) == "carver":
			## The steel chisel (review card M3) on a d20: its wear, its switch, twenty faces.
			holder.dice[0] = DeepDice.make("D20", "fit_d20")
			descent._oddity_step = "chisel"
			descent.show_state(at_room)
			descent._ask.take("die", "fit_d20")
			await _fits(screen, "the carver's steel chisel on a d20")
			descent._ask.close()
		if str(room[0]) == "gemcutter" and not bool(room[3]):
			## The better loupe (December 7, 2026): three raw stones on the ask sheet at once.
			for index in range(3):
				holder.haul.append(DeepStone.make("STRIKE", 4 + index, 2, 3, [], {}, "fit_raw_%d" % index))
			descent._oddity_step = "appraise"
			descent.show_state(at_room)
			for index in range(3):
				descent._ask.take("stone", "fit_raw_%d" % index)
			await _fits(screen, "the gemcutter's better loupe with three stones")
			descent._ask.close()
		descent._oddity_step = ""
	descent.show_state(run)

func _quarry_deep_cards(descent: Control, run: Dictionary, me_id: String) -> void:
	## December 7, 2026: the deep cards the Quarry deals (a Bag of Dice and a Smith's Voucher as
	## kit stakes, One Material behind a cost), on the Grubstake and on their own pages.
	var state: Dictionary = run.duplicate(true)
	state.phase = "grubstake"
	state.erase("deep_start")
	state.erase("daily")
	var unit: Dictionary = DeepDescent.player(state, me_id)
	unit.stake = ""
	unit.temps = []
	unit.erase("dice_offers")
	unit.erase("twin")
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var hand: Array = [DeepBoons._make_offer(state, unit, "kit", ["BAG_OF_DICE"], rng), DeepBoons._make_offer(state, unit, "kit", ["SMITHS_VOUCHER"], rng),
		DeepBoons._make_offer(state, unit, "terms", ["COST_CHIPPED", "ONE_MATERIAL"], rng)]
	DeepBoons._number(hand)
	state.grubstake = {"offers": {me_id: hand}, "chosen": {}}
	descent._stake_choosing = ""
	descent.show_state(state)
	await _fits(screen, "the Quarry's Grubstake with its deep cards")
	await _above_dock(descent, "the Quarry's Grubstake with its deep cards")
	check(descent._page_holder.find_child("DeepRibbon", true, false) == null, "the Quarry's deep cards wear no Deep ribbon")
	descent._stake_choosing = "stake0"
	descent.show_state(state)
	descent._bag_trade("bag", 0, "hand", 0)
	await _fits(screen, "the Quarry's Bag of Dice, one die traded")
	await _above_dock(descent, "the Quarry's Bag of Dice")
	descent._stake_choosing = "stake2"
	descent.show_state(state)
	await _fits(screen, "the Quarry's One Material, behind a cost")
	await _above_dock(descent, "the Quarry's One Material")
	check(descent._page_holder.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.visible and l.text.contains("Chipped")), "One Material's page says what the terms cost")
	descent._stake_choosing = ""

func _in_room(descent: Node, what: String) -> void:
	## A room's cards stand inside the room (over the dock's top) and clear of the room's name
	## and its line (November 9, 2026: the phone's Geode card stood over both).
	var room: Rect2 = (descent._page_holder as Control).get_global_rect().grow(2.0)
	var heads: Array = []
	for label in [descent._cross_title, descent._cross_sub]:
		if label != null and (label as Control).is_visible_in_tree() and not str(label.text).is_empty():
			heads.append((label as Control).get_global_rect())
	var bad: Array = []
	for thing in descent._page_things():
		if not room.encloses(thing):
			bad.append("past the room at %s" % _rect(thing))
		for head in heads:
			if (thing as Rect2).intersects(head):
				bad.append("over the name at %s" % _rect(thing))
	check(bad.is_empty(), "%s stands in the room, clear of its name: %s" % [what, ", ".join(bad)])

func _asks_fit(descent: Node, room: Dictionary, key: String) -> void:
	## Every piece of work asked on the ask sheet: the sheet stands over the dock, not on it
	## (November 9, 2026: on the phone it covered the rail's rings it asks you to tap).
	for choice in DeepContent.oddity(key).get("choices", []):
		if str(choice.get("needs", "")) in ["", "pattern", "offer"]:
			continue
		descent._oddity_step = str(choice.id)
		descent.show_state(room)
		await process_frame
		await process_frame
		var ask: Variant = descent._ask
		if ask == null or not ask.is_open() or ask._block == null:
			continue
		var sheet: Rect2 = (ask._block as Control).get_global_rect()
		var floor_at: float = (descent._page_holder as Control).get_global_rect().end.y
		check(sheet.end.y <= floor_at + 1.0, "the %s's ask for %s stands over the dock (its foot at %d, the dock's top at %d)" % [key, str(choice.id), int(sheet.end.y), int(floor_at)])
		descent._ask.close()
	descent._oddity_step = ""

func _way_out_clear(descent: Node, what: String) -> void:
	## The way out of a page (a room's Leave it, a station's Back) is a key in a corner of the
	## room (November 9, 2026): it stands clear of the page's own cards and buttons.
	var key: Variant = descent._way_out_key
	if key == null or not is_instance_valid(key) or not (key as Control).is_visible_in_tree():
		return
	var rect: Rect2 = (key as Control).get_global_rect()
	var over: Array = []
	for thing in descent._page_things():
		if (thing as Rect2).intersects(rect):
			over.append(_rect(thing))
	check(over.is_empty(), "%s: the way out at %s stands clear of the page (%s)" % [what, _rect(rect), ", ".join(over)])

func _above_dock(descent: Node, what: String) -> void:
	## A page over the room stops short of the dock: nothing laid out on it may run under it.
	await process_frame
	await process_frame
	var found: Array = []
	_scan(descent._page_holder, (descent._area as Control).get_global_rect(), found)
	check(found.is_empty(), "%s stays above the dock: %s" % [what, "; ".join(found.slice(0, 4))])

func _fits(node: Node, what: String) -> void:
	## Twice round the loop, so every container has sorted its children.
	await process_frame
	await process_frame
	var found: Array = []
	_scan(node, Rect2(Vector2.ZERO, CANVAS), found)
	check(found.is_empty(), "%s fits on one page: %s" % [what, "; ".join(found.slice(0, 4))])
	var pointed: Array = []
	_points(node, pointed)
	check(pointed.is_empty(), "%s cuts no capsule's ends to a point: %s" % [what, "; ".join(pointed.slice(0, 4))])
	var small: Array = []
	_small_marks(node, small)
	check(small.is_empty(), "%s sets no die's mark under the text floor: %s" % [what, "; ".join(small.slice(0, 4))])

func _small_marks(node: Node, found: Array) -> void:
	## A die face kept to the text floor (`DiceIcons.readable_face`: a creature's dice, a die
	## plate, the hand on a gem's plate) is measured as a label is: its number is set at the
	## floor or larger, and it stays inside the face's own outline.
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is DiceIcons.Face and (node as DiceIcons.Face).readable and (node as Control).size.y > 0.5:
		var face: DiceIcons.Face = node
		var drawn: int = face.text_size(face.size.y)
		if drawn < DeepUi.min_text() or not face.holds(face.size.y):
			found.append("%s '%s' set at %d on a %d px face (floor %d)" % [face.shape, face.text, drawn, int(face.size.y), DeepUi.min_text()])
	for child in node.get_children():
		_small_marks(child, found)

func _die_plates() -> void:
	## The plate over a die: every face of a d4 to a d20 drawn at one size, each number at the
	## floor inside its outline (a d10's "10" the widest), and the head saying what it rolled.
	var plates: Script = load("res://view/ui/plates.gd")
	var holder := Control.new()
	screen.add_child(holder)
	for shape in ["D4", "D6", "D8", "D10", "D12", "D20"]:
		var die: Dictionary = DeepDice.make(shape, "fit_mark_" + shape)
		var plate: Control = plates.die(die, {"die_id": die.id, "face": 0, "value": DeepDice.face_value(die.faces[0])})
		holder.add_child(plate)
		await _fits(holder, "the plate of a %s" % shape.to_lower())
		var sizes: Dictionary = {}
		for face in plate.find_children("*", "Control", true, false):
			if face is DiceIcons.Face:
				sizes[int(face.size.x)] = true
		check(sizes.size() == 1, "every face on a %s's plate is one size: %s" % [shape.to_lower(), str(sizes.keys())])
		check(plate.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "ROLLED"), "a rolled %s's plate says what it rolled" % shape.to_lower())
		plate.free()
	holder.free()

func _very_wide(app: Control) -> void:
	## Card E3 (owner, December 6, 2026): a 32:9 window (a 3200 x 900 canvas) lays the workshop
	## and the run in the middle 21:9 of it (2100 across), the backdrop running on under the
	## sides, and the fight's rail stays beside its dice.
	var wide := Vector2i(3200, 900)
	var page := Rect2(Vector2(550, 0), Vector2(2100, 900))
	screen.size = wide
	await process_frame
	await process_frame
	check(is_equal_approx(DeepUi.wide_side, 550.0), "a 32:9 window leaves 550 at each side of a 21:9 page (got %s)" % str(DeepUi.wide_side))
	check(app.home.get_global_rect().is_equal_approx(page), "the workshop stands in the middle 21:9 of a 32:9 window (got %s)" % _rect(app.home.get_global_rect()))
	check(app.descent.get_global_rect().is_equal_approx(page), "the run's screen stands there too (got %s)" % _rect(app.descent.get_global_rect()))
	## The Descend page keeps to the page, its cave field on to the window's right edge.
	app.descent.visible = false
	app.home.visible = true
	app.home.open("descend")
	await process_frame
	await process_frame
	var found: Array = []
	_scan(app.home, page, found)
	check(found.is_empty(), "the Descend page in a 32:9 window keeps to the page: %s" % "; ".join(found.slice(0, 4)))
	var cave: Rect2 = (app.home._cave as Control).get_global_rect()
	check(cave.end.x >= float(wide.x) - 0.5, "the Descend page's field runs on to the window's right edge (got %s)" % _rect(cave))
	## A fight: what is laid out keeps to the page, the room fills the window, and the dock's spare
	## goes before the rail and after the dice, never between them.
	app._depart(9001)
	await process_frame
	## The run's screen shown again, as the game shows it for a run (hidden above to look at the
	## workshop; headless, the departure leaves it as it was): a hidden screen's containers do
	## not lay out what they hold, and the dock would keep its 16:9 width.
	app.home.visible = false
	app.descent.visible = true
	var guard: int = 0
	while guard < 400 and not (DeepDescent.in_battle(app.session.run) and str(DeepDescent.battle(app.session.run).phase) == "planning"):
		guard += 1
		_advance(app)
	check(DeepDescent.in_battle(app.session.run), "the run in a 32:9 window reaches a fight")
	if DeepDescent.in_battle(app.session.run):
		var descent: Control = app.descent
		descent.show_state(app.session.run)
		## The dock shares out its spare as it sorts (`_spare_after_dice`), a pass or two after
		## the page was laid: a few frames, as a window would have drawn by then.
		for i in range(8):
			await process_frame
		found = []
		_scan(descent, page, found)
		check(found.is_empty(), "a fight in a 32:9 window keeps to the page: %s" % "; ".join(found.slice(0, 4)))
		var room: Rect2 = (descent._stage as Control).get_global_rect()
		check(room.position.x <= 0.5 and room.end.x >= float(wide.x) - 0.5, "the room fills the 32:9 window (got %s)" % _rect(room))
		var battle: Control = descent._battle
		## The reader's own page (`_rail_box` reads whichever page was last laid, a party mate's too).
		var rail: Rect2 = (battle._local_page.rail_box as Control).get_global_rect()
		var tray: Rect2 = (battle._local_page.tray_box as Control).get_global_rect()
		var slab: Rect2 = (battle._local_page.block as Control).get_global_rect()
		var lock: Rect2 = (battle._lock_button as Control).get_global_rect()
		var between: float = tray.position.x - rail.end.x
		check(between < BattleScreen.ResonanceMeter.WIDTH + 120.0, "the fight's rail stays beside its dice in a 32:9 window (%d between them)" % int(between))
		var before: float = rail.position.x - slab.end.x
		var after: float = page.end.x - lock.end.x
		check(before > 100.0 and after > 100.0 and absf(before - after) < 120.0, "and what the dock has to spare goes before the rail and after the dice alike (%d and %d)" % [int(before), int(after)])
	screen.size = CANVAS
	await process_frame
	await process_frame
	check(is_zero_approx(DeepUi.wide_side) and app.home.get_global_rect().size == Vector2(CANVAS), "back at 16:9 the page takes the whole window again")

func _points(node: Node, found: Array) -> void:
	## A faceted box too short for its corners closes each end to a point, and the point cuts
	## across the mark and the digits inside it (`DeepUi.facet_ends`).
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is PanelContainer:
		var face: StyleBox = (node as Control).get_theme_stylebox("panel")
		var height: float = (node as Control).size.y
		if face is StyleBoxFlat and (face as StyleBoxFlat).corner_detail <= DeepUi.FACET_DETAIL and height > 0.5 and not _pointed_on_purpose(face as StyleBoxFlat):
			var flat_face: StyleBoxFlat = face
			var shown: bool = flat_face.bg_color.a > 0.0 or (flat_face.border_color.a > 0.0 and flat_face.border_width_left > 0)
			var end: float = height - flat_face.corner_radius_top_left - flat_face.corner_radius_bottom_left
			if shown and end < height * 0.2:
				found.append("%s (%dpx tall, corner %d)" % [_name(node), int(height), flat_face.corner_radius_top_left])
	for child in node.get_children():
		_points(child, found)

func _pointed_on_purpose(face: StyleBoxFlat) -> bool:
	## A Ledger capsule (`DeepUi.capsule`) comes to a point on purpose, and pads its sides
	## past the point so nothing inside is cut by it.
	return bool(face.get_meta("pointed", false)) and face.content_margin_left >= float(face.corner_radius_top_left) - 1.0

func _scan(node: Node, bounds: Rect2, found: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is ScrollContainer:
		## Only the vault opts into scrolling, so its stones stay readable. The scroller
		## itself must fit the page; its contents can exceed its window.
		if not bool(node.get_meta("may_scroll", false)):
			found.append("%s scrolls" % _name(node))
			return
		var box := node as Control
		var window: Rect2 = box.get_global_rect()
		if window.size.x > 0.5 and window.size.y > 0.5 and not bounds.grow(1.5).encloses(window):
			found.append("%s at %s runs past %s" % [_name(box), _rect(window), _rect(bounds)])
		return
	var inner: Rect2 = bounds
	## Only what containers lay out is content. Glows, halos and backdrops placed by hand may
	## spill past the edge on purpose; the containers they decorate may not.
	if node is Control and (node is Container or node.get_parent() is Container):
		var control := node as Control
		var rect: Rect2 = control.get_global_rect()
		if rect.size.x > 0.5 and rect.size.y > 0.5 and not bounds.grow(1.5).encloses(rect):
			found.append("%s at %s runs past %s" % [_name(control), _rect(rect), _rect(bounds)])
			return
	if node is Control and (node as Control).clip_contents:
		inner = bounds.intersection((node as Control).get_global_rect())
	for child in node.get_children():
		_scan(child, inner, found)

func _name(node: Node) -> String:
	var parts: Array = []
	var at: Node = node
	while at != null and at != screen and parts.size() < 4:
		var label: String = at.get_class()
		if at is Label:
			label += "'%s'" % (at as Label).text.left(24)
		elif at is Button:
			label += "'%s'" % (at as Button).text.left(24)
		parts.push_front(label)
		at = at.get_parent()
	return "/".join(parts)

func _rect(rect: Rect2) -> String:
	return "(%d,%d %dx%d)" % [int(rect.position.x), int(rect.position.y), int(rect.size.x), int(rect.size.y)]

# --- a full workshop ---------------------------------------------------------------------------

func _birthstones(app: Control) -> void:
	## A delver's three Birthstones (November 12, 2026). The dossier with each of the three
	## read, for every delver: locked, with its Unlock and then the question the first press
	## puts in its place; and owned, with Wear, a crown's count on every stone and a variant
	## worn. Then the swap hung under the rail's Birthstone tile.
	var home: Control = app.home
	var purse: int = int(app.profile.gold)
	for bought in [false, true]:
		for key in DeepContent.characters_in_unlock_order():
			var who: String = str(key)
			var stones: Array = DeepContent.birthstone_keys(who)
			check(stones.size() == 3, "%s has three Birthstones (%d)" % [who, stones.size()])
			if bought:
				for stone in stones:
					DeepEconomy.unlock_birthstone(app.profile, who, str(stone))
					for mine in DeepContent.mines_in_order():
						DeepProfile.note_stone_conquest(app.profile, who, str(stone), str(mine))
				DeepProfile.wear_birthstone(app.profile, who, str(stones.back()))
			home._roster_pick = who
			home._roster_view = "dossier"
			home.open("delvers", true)
			for stone in stones:
				var said: String = str(DeepContent.birthstone_def(who, str(stone)).get("name", stone))
				home.read_birthstone(who, str(stone))
				await _fits(screen, "%s's dossier reading %s%s" % [who, said, ", owned" if bought else ""])
				var row: Node = home.find_child("BirthStones", true, false)
				check(row != null and row.get_child_count() == 3, "%s's dossier shows three stones while reading %s" % [who, said])
				var read: Node = home.find_child("Stone_" + (str(stone) if not str(stone).is_empty() else "FIRST"), true, false)
				check(read != null and bool(read.get_meta("read", false)), "%s is the stone ringed while it is read" % said)
				var unlock: Node = home.find_child("Unlock", true, false)
				var wear: Node = home.find_child("Wear", true, false)
				if bought:
					var worn: bool = str(stone) == str(stones.back())
					check(unlock == null and (wear != null) != worn and (home.find_child("Worn", true, false) != null) == worn, "%s, owned, offers Wear unless it is the one worn" % said)
					check(read != null and read.find_child("Conquests", true, false) != null, "%s wears its crown count" % said)
				elif str(stone).is_empty():
					check(unlock == null and wear == null and home.find_child("Worn", true, false) != null, "%s, their first, is worn and has no button" % said)
				else:
					check(unlock is Button and not (unlock as Button).disabled and wear == null, "%s, not bought, offers Unlock" % said)
					if unlock is Button:
						(unlock as Button).pressed.emit()
						await _fits(screen, "%s's dossier asking whether to unlock %s" % [who, said])
						check(home.find_child("UnlockYes", true, false) is Button and home.find_child("UnlockNo", true, false) is Button and home.find_child("Unlock", true, false) == null,
							"%s's Unlock gives way to the question and its two answers" % said)
						check(int(app.profile.gold) == purse and not DeepProfile.owns_birthstone(app.profile, who, str(stone)), "asking about %s buys nothing" % said)
						home.ask_birthstone("")
			## The swap under the rail's tile: three stones, inside the screen wherever the tile stands.
			home._roster_view = "sockets"
			home.open("delvers", true)
			home._birth_swap = true
			home._render()
			await _fits(screen, "%s's sockets with the Birthstone swap open%s" % [who, ", all owned" if bought else ""])
			var card: Node = home._overlay.find_child("SwapCard", true, false)
			var tile: Node = home.find_child("BirthstoneTile", true, false)
			check(card is Control and tile is Control, "%s's Birthstone swap is drawn" % who)
			if card is Control and tile is Control:
				var hung: Rect2 = (card as Control).get_global_rect()
				var under: Rect2 = (tile as Control).get_global_rect()
				check(hung.position.y >= under.end.y and absf(hung.end.x - under.end.x) <= 1.5 and hung.size.y > 60.0, "the swap hangs under %s's tile, their right edges in line (%s under %s)" % [who, _rect(hung), _rect(under)])
				check(card.find_children("Swap_*", "PanelContainer", true, false).size() == 3, "the swap lists %s's three stones" % who)
			home._birth_swap = false
	## As it was, for everything after.
	for key in DeepContent.characters_in_unlock_order():
		app.profile.characters[str(key)].erase("birthstones")
		app.profile.characters[str(key)].erase("birthstone")
	app.profile.erase("stone_conquests")
	app.profile.gold = purse
	home._roster_pick = ""
	home._roster_view = "dossier"
	home._birth_of = ""

func _bestiary(app: Control) -> void:
	## Every creature picked on its mine's page, on every page of its sheet, and one not met.
	var home: Control = app.home
	for mine in DeepContent.mines_in_order():
		for key in DeepBestiary.in_mine(str(mine)):
			home._bestiary_pick = str(key)
			home._bestiary_leaf = 0
			home.open("bestiary", true)
			await process_frame
			var leaves: Node = home.find_child("BestiaryLeaves", true, false)
			var count: int = leaves.get_child_count() if leaves != null else 1
			for leaf in range(count):
				home._bestiary_leaf = leaf
				home.open("bestiary", true)
				await _fits(screen, "the bestiary on %s, page %d" % [str(key), leaf])
	## A boss the player has watched get back up says its phases on its field notes (November
	## 18, 2026): the mark is set for this page alone, so no fight after it shows its bars.
	for key in DeepContent.section("creatures"):
		if not DeepContent.creature(str(key)).has("rising") or not app.profile.bestiary.has(str(key)):
			continue
		app.profile.bestiary[str(key)].risen = 1
		home._bestiary_pick = str(key)
		home._bestiary_leaf = 0
		home.open("bestiary", true)
		## Its phases are on its field notes, the card's Notes page (the Poster Bestiary, November 27, 2026).
		await process_frame
		var notes: Node = home.find_child("Leaf_Notes", true, false)
		check(notes is Button, "%s's card has a Notes page" % str(key))
		if notes is Button:
			(notes as Button).pressed.emit()
		await _fits(screen, "the bestiary on %s, its phases shown" % str(key))
		check(home.find_child("BestiaryPhases", true, false) != null, "%s seen to rise shows its phases" % str(key))
		app.profile.bestiary[str(key)].erase("risen")
	var kept: Dictionary = app.profile.bestiary.get("THE_HOLLOW_CROWN", {})
	app.profile.bestiary.erase("THE_HOLLOW_CROWN")
	home._bestiary_pick = "THE_HOLLOW_CROWN"
	home.open("bestiary", true)
	await _fits(screen, "the bestiary on a creature not met")
	app.profile.bestiary.THE_HOLLOW_CROWN = kept

func _fill(profile: Dictionary) -> void:
	## As much as a player can have: every lapidary, a stone for every skill, a full tray, a
	## long ledger.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mine: Dictionary = DeepContent.mine(DeepContent.starter_mine())
	for key in DeepContent.characters_in_unlock_order():
		DeepProfile.unlock_character(profile, str(key))
	var guard: int = 0
	while profile.vault.size() < DeepContent.section("skills").size() and guard < 3000:
		guard += 1
		var stone: Dictionary = DeepForge.roll_stone(rng, mine, 4 + guard % 16, 4, {"run": "fit", "source": "vein", "mine": DeepContent.starter_mine(), "depth": 4 + guard % 16}, "fit_vault%d" % guard)
		stone.appraised = true
		stone.inclusions_revealed = true
		DeepProfile.keep(profile, stone)
	for i in range(14):
		var raw: Dictionary = DeepForge.roll_stone(rng, mine, 10 + i, 6, {"run": "fit", "source": "vein", "mine": DeepContent.starter_mine(), "depth": 10 + i}, "fit_tray%d" % i)
		if i % 3 == 0:
			raw.appraised = true
			raw.inclusions_revealed = true
		profile.tray.append(raw)
	for copy in range(4):
		for key in DeepContent.section("dice"):
			profile.bowl.append(DeepDice.make(str(key), "fit_bowl_%s_%d" % [key, copy]))
	profile.gold = 123456
	for i in range(40):
		profile.history.append({"date": "2026-08-%02d" % (1 + i % 28), "mine": DeepContent.starter_mine(), "depth": 4 + i % 20, "outcome": ["extracted", "fallen", "conquered"][i % 3], "stones": i % 9})
	profile.records.runs = 40
	## Daily digs among them, with the longest names and the biggest numbers the Ledger shows.
	for i in range(6):
		profile.history.append({"date": "2026-09-%02d" % (1 + i), "mine": "GLASS_VEINS", "deepest_mine": "GLASS_VEINS", "depth": 99, "outcome": "extracted", "stones": 0, "daily": true, "score": 9999999, "gold": 999999})
	profile.records.best_daily = 9999999
	## Every creature met, in every mine, half of them still new.
	var everywhere: Dictionary = {}
	for key in DeepContent.mines_in_order():
		everywhere[str(key)] = 99
	var index: int = 0
	for key in DeepContent.section("creatures"):
		profile.bestiary[str(key)] = {"met": 99999, "slain": 99999, "lost": 9999, "mines": everywhere.duplicate(), "first": "2026-10-15", "fresh": index % 2 == 0}
		index += 1
	profile.records.daily_bests = []
	for i in range(30):
		profile.records.daily_bests.append({"date": "2026-09-%02d" % (1 + i), "score": 9999999, "gold": 999999})
	## Every line a delver says heard, and every found line found (docs/LORE.md section 8).
	for key in DeepContent.characters_in_unlock_order():
		for slot in DeepLore.slots(str(key)):
			DeepLore.hear(profile, str(key), str(slot))
	for place in DeepLore.places():
		DeepLore.find(profile, str(place))

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _haul_phases(app: Control, view: Node) -> void:
	## The haul's table coming home, through every phase: laid out, cracked with every fate on and
	## its summary, a stone's pane, and settled on the way into the workshop. The profile is put
	## back as it was after.
	var home: Control = app.home
	var keep: Dictionary = {"tray": app.profile.tray.duplicate(true), "vault": app.profile.vault.duplicate(true), "gold": app.profile.gold, "records": app.profile.records.duplicate(true)}
	app.profile.gold = 999999
	app.profile.homecoming = true
	home.let_go_kept("haul_")
	home.open("descend", true)
	await _fits(view, "the haul's table coming home")
	var table: Control = home.find_child("HaulTable", true, false)
	if table != null:
		table.crack_all()
		await _fits(view, "the haul's table after the crack, every fate on, its summary")
		table.focus_on(str(table.order[table.order.size() - 1]))
		await _fits(view, "the haul's pane on its last stone")
	app.profile.erase("haul")
	app.profile.erase("haul_report")
	app.profile.erase("homecoming")
	app.profile.erase("brought")
	for key in keep:
		app.profile[key] = keep[key]
	home.let_go_kept("haul_")


# --- the shards at home and the stills (docs/SHARDS.md, December 17, 2026) ----------------------------

func _shards_home(app: Control) -> void:
	## Every sleeper's page with none to three pieces of their stone and with it whole, and every
	## still (each delver's waking, the gate's) over the workshop. The profile is put back after.
	var home: Control = app.home
	var Stills: Script = load("res://view/ui/stills.gd")
	var keep: Dictionary = {"characters": app.profile.characters.duplicate(true), "shards": app.profile.get("shards", {}).duplicate(true),
		"shards_whole": app.profile.get("shards_whole", []).duplicate(true)}
	home._roster_view = "dossier"
	home._birth_tab = "birthstone"
	for key in DeepContent.characters_in_unlock_order():
		var who: String = str(key)
		if DeepProfile.shard_hall(who).is_empty():
			continue
		app.profile.characters[who].unlocked = false
		app.profile.shards = {}
		app.profile.shards_whole = []
		for count in range(4):
			if count > 0:
				DeepProfile.grant_shard(app.profile, who, str(DeepProfile.SHARD_SOURCES[count - 1]))
			home._roster_pick = who
			home.open("delvers", true)
			await _fits(screen, "%s asleep with %d of 3 pieces of %s stone" % [who, count, "a whole" if count == 3 else "their"])
			var word: Node = home.find_child("AsleepTitle", true, false)
			check(word is Label and (word as Label).text == ("Whole" if count == 3 else "Asleep") and (home.find_child("WakeDelver", true, false) != null) == (count == 3),
				"%s's page with %d of 3 pieces says %s" % [who, count, "Whole, with Wake" if count == 3 else "Asleep"])
		app.profile.characters[who].unlocked = true
	for key in ["characters", "shards", "shards_whole"]:
		app.profile[key] = keep[key]
	home._roster_pick = ""
	## The stills: each waking with its writing up, and the gate's.
	var specs: Array = [Stills.gate()]
	for key in DeepContent.characters_in_unlock_order():
		specs.append(Stills.waking(str(key)))
	for spec in specs:
		var named: String = str(spec.get("character", spec.kind)).to_lower()
		var still = Stills.play([spec], Callable(), app)
		check(still != null, "the %s still plays" % named)
		if still == null:
			continue
		still.set_process(false)
		still.advance(Stills.FADE + Stills.WRITE_IN + 0.1)
		await _fits(still, "the %s still" % named)
		var writing: Node = still.find_child("Writing", true, false)
		check(writing is Control and Rect2(Vector2.ZERO, Vector2(CANVAS)).grow(1.5).encloses((writing as Control).get_global_rect()), "the %s still's writing stands on the screen" % named)
		still.skip()
		await process_frame


# --- the shards down the mine (docs/SHARDS.md, December 17, 2026: the run's screens) ------------------

func _shards_run(app: Control) -> void:
	## A piece of a sleeper's stone in a run, each screen on the page: the fork's map wearing this
	## player's sleepers' pips at every fork, a vein with its shard rock cracked and its plate, the
	## piece's card (two of three, and a stone made whole), and the run's end with pieces of two
	## stones found on a run given up. The profile is put back after.
	var Sheet: Script = load("res://view/inspect/conquest_sheet.gd")
	var keep: Dictionary = {"characters": app.profile.characters.duplicate(true), "shards": app.profile.get("shards", {}).duplicate(true),
		"shards_whole": app.profile.get("shards_whole", []).duplicate(true)}
	for key in DeepContent.characters_in_unlock_order():
		if not DeepProfile.shard_hall(str(key)).is_empty():
			app.profile.characters[str(key)].unlocked = false
	app.profile.shards = {"VESPER": ["vein", "elite"], "RUE": ["vein"]}
	app.profile.shards_whole = []
	## The fork's map: the pips keep to their plates and off their words.
	var map_size := Vector2(Sheet.MAP_SIZE.x, 874.0)
	for case in _fork_cases(app.profile):
		var what: String = "%s, with the sleepers' pips" % str(case[0])
		var view: Dictionary = case[1]
		var holder := Control.new()
		holder.size = Vector2(CANVAS)
		screen.add_child(holder)
		var stage := Control.new()
		stage.position = Vector2(16, 12)
		stage.custom_minimum_size = map_size
		stage.size = map_size
		holder.add_child(stage)
		Sheet.map(stage, view)
		await _fits(holder, what)
		var pills: Array = stage.find_children("ShardPips", "Control", true, false)
		var bad: Array = []
		for pill in pills:
			var plate: Control = pill.get_parent()
			var box: Rect2 = (pill as Control).get_global_rect()
			if not plate.get_global_rect().grow(1.0).encloses(box):
				bad.append("%s's pips past its plate" % plate.name)
			for word in plate.get_children():
				if not word is Label or not (word as Label).is_visible_in_tree() or (word as Label).text.is_empty():
					continue
				var l: Label = word
				var ink := Rect2(l.get_global_rect().position, Vector2(minf(l.size.x, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x), l.size.y))
				if ink.intersects(box.grow(-1.0)):
					bad.append("'%s' under %s's pips" % [l.text, plate.name])
		check(not pills.is_empty() and bad.is_empty(), "%s: %d halls wear pips, each on its plate and off its words: %s" % [what, pills.size(), "; ".join(bad.slice(0, 4))])
		holder.free()
	## A vein in Vesper's hall with the shard rock, cracked.
	app._depart(9023)
	await process_frame
	await process_frame
	var descent: Control = app.descent
	var me_id: String = app.session.local_id
	var room: Dictionary = app.session.run.duplicate(true)
	room.mines_done = [{"mine": "QUARRY"}]
	room.mine = "SEEPS"
	room.phase = "chamber"
	room.chamber = {"kind": "vein", "depth": int(room.get("depth", 1)), "settled": false}
	DeepDescent._dig_vein(room, DeepDescent.streams_of(room), false)
	var at: int = 0
	for spot in room.chamber.vein.spots:
		if str(spot.get("kind", "")) != "keystone":
			at = int(spot.index)
	room.chamber.vein.spots[at] = {"index": at, "kind": "shard", "glint": "shard", "taken": "", "result": {}, "hardness": 4, "struck": 0,
		"character": "VESPER", "mine": "SEEPS", "cracked": false}
	var me: Dictionary = DeepDescent.player(room, me_id)
	me.shards_wanted = {"SEEPS": {"character": "VESPER", "missing": ["boss"]}}
	me.strikes = 6
	descent.show_state(room)
	await _fits(screen, "a vein with a shard rock")
	check(DeepDescent.command(room, me_id, {"kind": "strike", "spot": at}).ok, "a swing cracks the shard rock")
	descent.show_state(room)
	await _fits(screen, "the shard rock cracked, its line and the vein's legend")
	var said := VBoxContainer.new()
	screen.add_child(said)
	check(descent._pick_chip(said, "spot:%d" % at), "the cracked shard rock has a plate")
	await _fits(said, "the cracked shard rock's plate")
	said.free()
	## The piece's card: two of three (Rue's, from the Warrens' boss), then Vesper's stone whole.
	for piece in [{"character": "RUE", "mine": "WARRENS"}, {"character": "VESPER", "mine": "SEEPS"}]:
		var boss: String = str(DeepContent.mine(str(piece.mine)).get("boss", ""))
		descent._last_battle = {"enemies": [{"key": boss, "name": str(DeepContent.creature(boss).get("name", "")), "warden": true, "max_hp": 900}]}
		descent.handle({"kind": "battle", "shards": [{"kind": "shard", "character": str(piece.character), "source": "boss", "mine": str(piece.mine), "to": [me_id], "depth": 22}]})
		for item in descent._news:
			item.after = 0
		await process_frame
		await process_frame
		var card: Node = descent.find_child("ShardCard", false, false)
		var count: int = DeepProfile.shard_count(app.profile, str(piece.character))
		check(card != null, "%s's piece has its card (%d of 3)" % [str(piece.character), count])
		await _fits(screen, "a piece's card, %d of 3 of %s's stone" % [count, str(piece.character)])
		if card != null:
			(card.find_child("GoOn", true, false) as Button).pressed.emit()
		await process_frame
	## The run's end: pieces of two stones, the run given up.
	var over: Dictionary = room.duplicate(true)
	over.phase = "over"
	over.outcome = "fallen"
	over.abandoned = true
	over.shards_found = [{"kind": "shard", "character": "VESPER", "source": "boss", "mine": "SEEPS", "to": [me_id]},
		{"kind": "shard", "character": "RUE", "source": "boss", "mine": "WARRENS", "to": [me_id]},
		{"kind": "shard", "character": "VESPER", "source": "vein", "mine": "SEEPS", "to": [me_id]}]
	descent._end_shown = true
	descent._over_seen = {}
	descent._over_tab = "run"
	descent.show_state(over)
	await _fits(screen, "the run's end with pieces of two stones found, given up")
	check(descent.find_child("ShardRows", true, false) != null, "the run's end has the pieces' rows")
	descent._end_shown = false
	descent._over_seen = {}
	descent._over_tab = "run"
	for key in ["characters", "shards", "shards_whole"]:
		app.profile[key] = keep[key]
