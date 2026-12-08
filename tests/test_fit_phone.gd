extends SceneTree
## The phone's layout (docs/PHONE_UI.md): every screen, drawn on the phone's canvas (852 × 393
## points, 1704 × 786 canvas pixels, an iPhone's safe insets), fits inside it, and only what the
## phone may scroll scrolls (`may_scroll`); no word is set under the phone's text floor
## (PHONE_LEAST points); every button a finger presses is at least FINGER points across and
## stands inside the screen's safe edges.
##
## Each screen is filled as full as a player can make it, as tests/test_fit.gd fills the desk's.

const Homecoming = preload("res://view/home/homecoming.gd")

## The least a button stands, either way, in points: the strip's and the tabs' size; their
## touch areas reach further (DeepUi.reach), which counts.
const FINGER: float = DeepUi.FINGER_LEAST

var checks: int = 0
var failures: Array = []
var screen: SubViewport
var canvas: Vector2

func _init() -> void:
	OS.set_environment("DEEPCUT_FORM", "phone")
	DeepSaveStore.override_directory = "user://test_scratch_phone"
	var scratch := DeepSaveStore.new()
	for file in ["profile.json", "settings.json", "run.json"]:
		scratch.remove(file)
	canvas = Vector2(DeepUi.PHONE_CANVAS)
	screen = SubViewport.new()
	screen.size = DeepUi.PHONE_CANVAS
	root.add_child(screen)
	var app: Control = load("res://view/app.gd").new()
	screen.add_child(app)
	await process_frame
	## The insets as the phone's own canvas has them (the suite's window is not the phone's shape).
	DeepUi.desk_insets(canvas.y)
	check(DeepUi.phone, "the phone form is on with DEEPCUT_FORM=phone")
	check(DeepUi.safe_left > 0.0 and DeepUi.safe_bottom > 0.0, "a desk window in the phone form takes an iPhone's safe insets (%d, %d)" % [int(DeepUi.safe_left), int(DeepUi.safe_bottom)])
	## E1 (December 3, 2026): three insets. The island's side keeps 59 points in its band only,
	## 18 above and below it; the far side keeps 18; the foot 10 (E2).
	var island_side: float = DeepUi.safe_left if DeepUi.island_left else DeepUi.safe_right
	var far_side: float = DeepUi.safe_right if DeepUi.island_left else DeepUi.safe_left
	check(is_equal_approx(island_side, DeepUi.pt(59)) and is_equal_approx(far_side, DeepUi.pt(18)), "the island's side keeps 59 points, the far side 18 (%d, %d)" % [int(island_side), int(far_side)])
	check(is_equal_approx(DeepUi.safe_edge_left, DeepUi.pt(18)) and is_equal_approx(DeepUi.safe_edge_right, DeepUi.pt(18)), "above and below the island's band both sides keep 18 points")
	check(is_equal_approx(DeepUi.island_bottom - DeepUi.island_top, DeepUi.PHONE_ISLAND_BAND) and absf((DeepUi.island_top + DeepUi.island_bottom) * 0.5 - canvas.y * 0.5) < 1.0, "the island's band is centred on the side")
	var side_word: bool = DeepUi.island_left
	check(is_equal_approx(DeepUi.inset_at(0.0, DeepUi.pt(40), side_word), DeepUi.pt(18)) and is_equal_approx(DeepUi.inset_at(canvas.y * 0.5 - 10.0, canvas.y * 0.5 + 10.0, side_word), DeepUi.pt(59))
		and is_equal_approx(DeepUi.inset_at(canvas.y * 0.5 - 10.0, canvas.y * 0.5 + 10.0, not side_word), DeepUi.pt(18)), "the inset at a height: 18 at the top, 59 beside the island, 18 across from it")
	check(is_equal_approx(DeepUi.safe_bottom, DeepUi.pt(10)), "the foot keeps 10 points (the home bar's swipe is deferred)")
	check(bool(ProjectSettings.get_setting("display/window/ios/suppress_ui_gesture", false)), "the iOS build defers the home bar's swipe (display/window/ios/suppress_ui_gesture)")
	await _kit_keys(app)
	check(DeepUi.min_text() == int(DeepUi.PHONE_LEAST * DeepUi.PT), "the phone's text floor is %d points" % DeepUi.PHONE_LEAST)
	## Drawn marks keep the floor too (review card X18): a word floated over the room (a vein's
	## "The rock holds · 1 more", a socket's "6 ct") and a stone tile's carat badge ("4ct").
	var floated: Label = DeepUi.float_text(app, Vector2.ZERO, "The rock holds · 1 more", DeepUi.ORE, 20)
	check(floated.get_theme_font_size("font_size") >= DeepUi.min_text(), "a word floated over the room stands at the text floor (%d px)" % floated.get_theme_font_size("font_size"))
	floated.queue_free()
	check(load("res://view/gems/stone_card.gd").TileTags.badge_px() >= DeepUi.min_text(), "a stone tile's carat badge stands at the text floor")
	_fill(app.profile)
	app._profile_changed()
	await _workshop(app)
	await _swipes(app)
	await _conquest_fork(app)
	await _menu(app)
	await _inspector(app)
	await _popups(app)
	await _worn_home(app)
	await _run(app)
	await _worn_run(app)
	print("Fit (phone): %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

# --- the workshop ------------------------------------------------------------------------------

func _workshop(app: Control) -> void:
	var home: Control = app.home
	var lobby: Dictionary = app.session.lobby.duplicate(true)
	for i in range(1, 4):
		var id: String = "p%d" % i
		lobby.order.append(id)
		lobby.members[id] = {"name": "Guest With A Long Name %d" % i, "character": "VESPER", "ready": i % 2 == 0, "connected": true,
			"showcase": app.profile.vault.values().slice(0, 7)}
	home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "")
	app._rename_player("W".repeat(DeepProfile.NAME_LIMIT))
	## The places down the left: the rail, not a bar along the top.
	check(home.find_child("Tab_map", true, false) != null or home.find_child("Tab_descend", true, false) != null, "the workshop's places stand on the rail")
	home.open("map")
	await _fits(screen, "Descend (the expedition)")
	app.session.choose_daily(DeepEconomy.today())
	home.open("map")
	await _fits(screen, "Descend (the daily dig)")
	app.session.choose_mine(DeepContent.starter_mine())
	home._party_open = true
	home._render()
	await _fits(screen, "the party panel")
	home._party_open = false
	home.open("roster")
	await _fits(screen, "a delver's dossier")
	home._roster_view = "sockets"
	home.open("roster", true)
	await _fits(screen, "a delver's sockets")
	await _birthstones(app)
	home._vault_view = "collection"
	home.open("vault", true)
	await _fits(screen, "the vault")
	home._vault_view = "unappraised"
	home.open("vault", true)
	await _fits(screen, "the tray's bench")
	await _haul_phases(app, screen)
	for tab in ["case", "geodes", "commissions", "bench"]:
		home.set_meta("market_tab", tab)
		home.open("market")
		await _fits(screen, "the market's %s" % tab)
	## The Wheel's, the Oven's and the contract's own pages (November 9, 2026: they ran off the
	## phone's right edge), with a stone picked and without, and a contract with five on it.
	var kept: Array = home.profile.get("vault", {}).keys()
	for kind in ["wheel", "oven"]:
		for pick in ["", str(kept[0]) if not kept.is_empty() else ""]:
			home._market_view = kind
			home._rework_pick = pick
			home.open("market", true)
			await _fits(screen, "the market's %s%s" % [kind, " with a stone picked" if not pick.is_empty() else ""])
	home._rework_pick = ""
	home._market_view = "contract"
	home._contract = []
	home.open("market", true)
	await _fits(screen, "the contract bench, empty")
	for tier in DeepEconomy.CONTRACT_TIERS:
		var five: Array = DeepEconomy.cheapest_contract(home.profile, str(tier))
		if five.size() >= DeepEconomy.contract_size():
			home._contract = five
			home.open("market", true)
			await _fits(screen, "the contract bench with five on it")
			break
	home._contract = []
	home._market_view = "main"
	home.open("bestiary")
	await _fits(screen, "the bestiary")
	for key in ["THE_FOREMAN", "MAGPIE"]:
		load("res://view/home/bestiary_page.gd").call("pick", home, key)
		for leaf in range(4):
			home._bestiary_leaf = leaf
			home._render()
			await _fits(screen, "the bestiary on %s, page %d" % [key, leaf + 1])
	## A boss the player has watched get back up says its phases on its field notes (November
	## 18, 2026): the two with the most to say, the mark set for this page alone.
	for key in ["THE_HOLLOW_CROWN", "THE_UNMADE"]:
		home.profile.bestiary[key].risen = 1
		load("res://view/home/bestiary_page.gd").call("pick", home, key)
		home._bestiary_leaf = 0
		home._render()
		## Its phases are on its field notes, the card's Notes page (the Poster Bestiary, November 27, 2026).
		await process_frame
		var notes: Node = home.find_child("Leaf_Notes", true, false)
		check(notes is Button, "%s's card has a Notes page" % key)
		if notes is Button:
			(notes as Button).pressed.emit()
		await _fits(screen, "the bestiary on %s, its phases shown" % key)
		check(home.find_child("BestiaryPhases", true, false) != null, "%s seen to rise shows its phases" % key)
		home.profile.bestiary[key].erase("risen")
	for tab in ["showcase", "mines", "runs"]:
		home.set_meta("you_tab", tab)
		home.open("ledger")
		await _fits(screen, "You (%s)" % tab)
	home.open("map")

func _birthstones(app: Control) -> void:
	## A delver's three Birthstones on the phone (November 12, 2026): every delver's dossier
	## with each of the three read (the ladder scrolls inside its column; nothing else does),
	## one not bought with its Unlock and then the question and its two answers, one owned
	## with Wear and the crown's count; and the swap hung under the loadout's Birthstone tile.
	## Every stone, Unlock, Wear and answer is a finger wide and tall.
	var home: Control = app.home
	var purse: int = int(app.profile.gold)
	for bought in [false, true]:
		for key in DeepContent.characters_in_unlock_order():
			var who: String = str(key)
			var stones: Array = DeepContent.birthstone_keys(who)
			if bought:
				for stone in stones:
					DeepEconomy.unlock_birthstone(app.profile, who, str(stone))
					for mine in DeepContent.mines_in_order():
						DeepProfile.note_stone_conquest(app.profile, who, str(stone), str(mine))
				DeepProfile.wear_birthstone(app.profile, who, str(stones.back()))
			home._roster_pick = who
			home._roster_view = "dossier"
			home.open("roster", true)
			for stone in stones:
				var said: String = str(DeepContent.birthstone_def(who, str(stone)).get("name", stone))
				home.read_birthstone(who, str(stone))
				await _fits(screen, "%s's dossier reading %s%s" % [who, said, ", owned" if bought else ""])
				var row: Node = home.find_child("BirthStones", true, false)
				check(row != null and row.get_child_count() == 3, "%s's dossier shows three stones while reading %s" % [who, said])
				for cell in (row.get_children() if row != null else []):
					var tap: Control = cell.get_child(0)
					check(tap is Button and minf(tap.size.x, tap.size.y) >= DeepUi.pt(44) - 0.5, "%s's stones are 44 points to tap (%s)" % [who, str(tap.size)])
				var ladder: Node = home.find_child("BirthLadder", true, false)
				check(ladder != null and ladder.get_parent().get_parent() is ScrollContainer, "%s's ladder is the part of the column that scrolls" % said)
				var unlock: Node = home.find_child("Unlock", true, false)
				var wear: Node = home.find_child("Wear", true, false)
				if bought:
					check(unlock == null and (wear != null) != (str(stone) == str(stones.back())), "%s, owned, offers Wear unless it is the one worn" % said)
				elif str(stone).is_empty():
					check(unlock == null and wear == null, "%s, their first, is worn and has no button" % said)
				else:
					check(unlock is Button and not (unlock as Button).disabled and wear == null, "%s, not bought, offers Unlock" % said)
					if unlock is Button:
						(unlock as Button).pressed.emit()
						await _fits(screen, "%s's dossier asking whether to unlock %s" % [who, said])
						check(home.find_child("UnlockYes", true, false) is Button and home.find_child("UnlockNo", true, false) is Button and home.find_child("Unlock", true, false) == null,
							"%s's Unlock gives way to the question and its two answers" % said)
						check(int(app.profile.gold) == purse and not DeepProfile.owns_birthstone(app.profile, who, str(stone)), "asking about %s buys nothing" % said)
						home.ask_birthstone("")
			home._roster_view = "sockets"
			home.open("roster", true)
			home._birth_swap = true
			home._render()
			await _fits(screen, "%s's sockets with the Birthstone swap open%s" % [who, ", all owned" if bought else ""])
			var card: Node = home._overlay.find_child("SwapCard", true, false)
			check(card is Control and card.find_children("Swap_*", "PanelContainer", true, false).size() == 3, "the swap lists %s's three stones" % who)
			if card is Control:
				var safe := _safe_for((card as Control).get_global_rect())
				check(safe.grow(1.5).encloses((card as Control).get_global_rect()), "%s's swap stands inside the safe edges: %s" % [who, _rect((card as Control).get_global_rect())])
				for choice in card.find_children("Swap_*", "PanelContainer", true, false):
					check((choice as Control).size.y >= DeepUi.pt(44) - 0.5, "a stone in %s's swap is 44 points tall (%d)" % [who, int((choice as Control).size.y)])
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
	home._render()

# --- a sideways flick turns a page's tabs (view/ui/swipe.gd) ---------------------------------------

var _pointer: Vector2 = Vector2.ZERO

func _swipes(app: Control) -> void:
	var home: Control = app.home
	var Swipe: Script = load("res://view/ui/swipe.gd")
	## What a movement says, on its own: a tap, a list's scroll and a slow drag say nothing.
	var far: float = DeepUi.pt(120)
	check(Swipe.call("reads", Vector2(-far, 0), 0.0, 200) == 1 and Swipe.call("reads", Vector2(far, 10), 10.0, 200) == -1, "a flick left is the next tab, right the one before")
	check(Swipe.call("reads", Vector2(4, 3), 3.0, 120) == 0, "a tap is not a flick")
	check(Swipe.call("reads", Vector2(-far * 0.4, -far * 1.2), far * 1.2, 300) == 0, "a list scrolled up or down is not a flick")
	check(Swipe.call("reads", Vector2(-far, 0), far * 0.8, 300) == 0, "nor is a drag that wandered up and down on its way across")
	check(Swipe.call("reads", Vector2(-far, 0), 0.0, 1500) == 0, "nor a slow drag")
	## On the Descend page: Expedition, then the Daily dig, and back.
	app.session.choose_daily("")
	app.session.choose_mine(DeepContent.starter_mine())
	home.open("map")
	await _frames(3)
	check(str(app.session.lobby.get("daily", "")).is_empty(), "the Descend page starts on the expedition")
	check(home.find_child("Swipe", false, false) != null, "the phone's workshop watches for flicks")
	var mid: Vector2 = home._body.get_global_rect().get_center()
	await _flick(mid, mid + Vector2(-far, 6))
	check(not str(app.session.lobby.get("daily", "")).is_empty(), "a flick left over the Descend page opens the Daily dig")
	await _flick(mid, mid + Vector2(far, 0))
	check(str(app.session.lobby.get("daily", "")).is_empty(), "and a flick right goes back to the expedition")
	await _flick(mid, mid + Vector2(far, 0))
	check(str(app.session.lobby.get("daily", "")).is_empty(), "past the first tab a flick does nothing")
	var picked: String = str(app.session.lobby.get("mine", ""))
	await _flick(mid, mid + Vector2(DeepUi.pt(8), far))
	check(str(app.session.lobby.get("daily", "")).is_empty() and str(app.session.lobby.get("mine", "")) == picked, "a drag down the page turns nothing and picks nothing")
	## You's tabs, and the Market's.
	home.set_meta("you_tab", "showcase")
	home.open("ledger")
	await _frames(3)
	await _flick(mid, mid + Vector2(-far, 0))
	check(str(home.get_meta("you_tab", "")) == "mines", "a flick left over You opens Mines (got %s)" % str(home.get_meta("you_tab", "")))
	home.set_meta("market_tab", "case")
	home.open("market")
	await _frames(3)
	await _flick(mid, mid + Vector2(-far, 0))
	check(str(home.get_meta("market_tab", "")) == "geodes", "a flick left over the Market opens Geodes (got %s)" % str(home.get_meta("market_tab", "")))
	home.set_meta("market_tab", "case")
	home.set_meta("you_tab", "showcase")
	home.open("map")
	await _frames(2)

func _flick(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	for step in range(1, 7):
		_mouse(from.lerp(to, float(step) / 6.0))
	_mouse(to, false)
	await _frames(4)

func _mouse(at: Vector2, pressed: Variant = null) -> void:
	if pressed == null:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.relative = at - _pointer
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		screen.push_input(motion)
	else:
		var button := InputEventMouseButton.new()
		button.position = at
		button.global_position = at
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = bool(pressed)
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if bool(pressed) else 0
		screen.push_input(button)
	_pointer = at

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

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
	## The phone's route (December 3, 2026): the map in the left 44% of the safe width and the
	## height the title and Return home leave it, the mine's page in the rest without scrolling;
	## every word at the floor, every mine a finger can press at least 44 points either way, the
	## plates apart and inside the map.
	var Sheet: Script = load("res://view/inspect/conquest_sheet.gd")
	var width: float = float(DeepUi.PHONE_CANVAS.x) - DeepUi.safe_left - DeepUi.safe_right
	var map_w: float = width * 0.44
	var map_h: float = float(DeepUi.PHONE_CANVAS.y) - DeepUi.safe_bottom - DeepUi.pt(7) - (DeepUi.display_font().get_height(int(DeepUi.pt(24))) + DeepUi.pt(6)) - DeepUi.pt(46) - DeepUi.pt(16)
	var page_w: float = width - map_w - DeepUi.pt(12) - DeepUi.pt(18)
	var page_h: float = DeepUi.pt(256)
	for case in _fork_cases(app.profile):
		var what: String = "the phone's %s" % str(case[0])
		var view: Dictionary = case[1]
		var holder := Control.new()
		holder.size = Vector2(DeepUi.PHONE_CANVAS)
		screen.add_child(holder)
		var stage := Control.new()
		stage.position = Vector2(DeepUi.safe_left, DeepUi.pt(44))
		stage.custom_minimum_size = Vector2(map_w, map_h)
		stage.size = stage.custom_minimum_size
		holder.add_child(stage)
		var page := DeepUi.vbox(holder, 0)
		page.position = Vector2(DeepUi.safe_left + map_w + DeepUi.pt(21), DeepUi.pt(52))
		page.custom_minimum_size.x = page_w
		var picked: Array = []
		Sheet.map(stage, view, func(key: String) -> void: picked.append(key), func(_key: String) -> void: pass)
		Sheet.below(page, view)
		await _fits(holder, what)
		var said: Vector2 = page.get_combined_minimum_size()
		check(said.x <= page_w + 0.5 and said.y <= page_h, "%s: the mine's page keeps to %dx%d px without scrolling (%dx%d px)" % [what, int(page_w), int(page_h), int(said.x), int(said.y)])
		var plates: Array = stage.find_children("Mine_*", "Control", true, false)
		var area := Rect2(stage.global_position, stage.size)
		var crowded: Array = []
		for a in range(plates.size()):
			var ra: Rect2 = (plates[a] as Control).get_global_rect()
			if not area.grow(1.0).encloses(ra):
				crowded.append("%s outside the map" % plates[a].name)
			for b in range(a + 1, plates.size()):
				if ra.intersects((plates[b] as Control).get_global_rect()):
					crowded.append("%s on %s" % [plates[a].name, plates[b].name])
		check(crowded.is_empty(), "%s: the plates keep apart and inside the map: %s" % [what, "; ".join(crowded.slice(0, 4))])
		var short: Array = []
		for key in view.get("offers", []):
			var plate: Control = stage.find_child("Mine_" + str(key), true, false)
			if plate == null or plate.size.y < DeepUi.pt(44) - 0.5 or plate.size.x < DeepUi.pt(44):
				short.append(str(key))
		check(short.is_empty(), "%s: every mine on offer is a plate a finger can take (%s)" % [what, str(short)])
		var offers: Array = view.get("offers", [])
		if offers.size() > 1 and str(view.pick) != str(offers[-1]):
			var release := InputEventMouseButton.new()
			release.button_index = MOUSE_BUTTON_LEFT
			release.pressed = false
			(stage.find_child("Mine_" + str(offers[-1]), true, false) as Control).gui_input.emit(release)
			check(picked == [str(offers[-1])], "%s: a tap on a plate picks its mine" % what)
		holder.free()
	await process_frame

func _menu(app: Control) -> void:
	app.open_menu()
	await _fits(app.menu, "the menu")
	for page in ["settings", "controls", "quit", "player_name"]:
		app.menu._show(page)
		await _fits(app.menu, "the menu's %s page" % page)
	app.menu.close()
	app.menu.open_settings(app.settings, app._menu_context())
	await _fits(app.menu, "the settings, opened from You")
	app.menu.close()

func _inspector(app: Control) -> void:
	var inspector: Script = load("res://view/inspect/inspector.gd")
	var keys: Array = app.profile.vault.keys()
	keys.sort()
	for key in keys.slice(0, 6):
		inspector.call("stone", app.profile.vault[key])
		await _fits(root, "the close look at %s" % str(key))
	inspector.call("die", app.profile.bowl[app.profile.bowl.size() - 1])
	await _fits(root, "the close look at a die")
	for key in ["MAGPIE", "THE_FOREMAN"]:
		inspector.call("creature", DeepCreatures.make(key, "phone_" + key, 1, 1))
		await _fits(root, "the close look at %s" % key)
	inspector.call("close")
	await process_frame
	await process_frame

# --- popups (November 10, 2026) -------------------------------------------------------------------

func _popups(app: Control) -> void:
	## The appraisal with the most it can say (the longest skill, up to four inclusions, a stone of
	## its skill on the rail to swap, a refusal said in full) keeps its choices on the screen; the
	## close look's pills wrap inside it; a long toast wraps inside it.
	var skill: String = ""
	var most: int = -1
	for key in DeepContent.section("skills"):
		var said: int = str(DeepContent.skill(str(key)).get("text", "")).length() + 8 * str(DeepContent.skill(str(key)).get("name", "")).length()
		if str(DeepContent.skill(str(key)).get("rarity", "")) != "BIRTHSTONE" and said > most:
			most = said
			skill = str(key)
	var inclusions: Array = DeepContent.section("inclusions").keys()
	inclusions.sort_custom(func(a: Variant, b: Variant) -> bool: return str(DeepContent.inclusion(str(a)).get("text", "")).length() > str(DeepContent.inclusion(str(b)).get("text", "")).length())
	var skill_name: String = str(DeepContent.skill(skill).get("name", ""))
	for count in [0, 2, 4]:
		var raw: Dictionary = DeepStone.make(skill, 22, 3, 1, inclusions.slice(0, count), {"run": "fit"}, "fit_appraisal_%d" % count)
		raw.appraised = false
		var kept: Dictionary = DeepStone.make(skill, 9, 2, 3, [], {"run": "fit"}, "fit_kept")
		kept.appraised = true
		var actions: Array = [
			{"label": "Swap for your %s (socket 3)" % skill_name, "glyph": "gem", "tone": DeepUi.GOOD, "caption": "Your 9 ct %s goes in the bag" % skill_name, "compare": {"found": raw, "kept": kept}},
			{"label": "Into the bag", "glyph": "bag", "tone": DeepUi.ACCENT, "caption": "It would be a second of a gem already on your rail, which nobody may carry", "dismiss": true},
			{"label": "Sell for 1234 pyrite", "glyph": "scales", "tone": DeepUi.ORE, "caption": "Half its worth, on the scales"}]
		var layer: CanvasLayer = load("res://view/gems/appraisal.gd").new()
		screen.add_child(layer)
		layer.call("build", raw, {"actions": actions})
		layer.call("finish")
		await _frames(4)
		await _fits(layer, "the appraisal of a %s with %d inclusions" % [skill_name, count])
		var buttons: Array = (layer.get("_choices") as Control).find_children("*", "Button", true, false)
		check(not buttons.is_empty() and buttons.all(func(b: Button) -> bool: return Rect2(Vector2.ZERO, canvas).encloses(b.get_global_rect())),
			"the appraisal's choices stand on the screen with %d inclusions" % count)
		layer.free()
	## The close look at a stone kept at home and priced in the case: five pills under its name.
	var Inspector: Script = load("res://view/inspect/inspector.gd")
	var stone: Dictionary = app.profile.vault.values()[0].duplicate(true)
	stone.id = "fit_other_copy"
	Inspector.set("vault", {str(stone.skill): app.profile.vault.values()[0]})
	var sheet: CanvasLayer = Inspector.new()
	screen.add_child(sheet)
	sheet.call("_frame", DeepUi.ACCENT, {})
	sheet.call("_fill_stone", stone, {"market": {"price": 123456, "call": func() -> void: pass}})
	await _frames(4)
	var panel: Control = sheet.get("_panel")
	check(Rect2(Vector2.ZERO, canvas).grow(1.5).encloses(panel.get_global_rect()), "the close look with five pills under its name stays on the screen (%s)" % _rect(panel.get_global_rect()))
	sheet.free()
	Inspector.set("vault", {})
	## A toast too long for one line wraps inside the screen.
	app.toast("A very long toast that says something about a stone and a die and how the market treats them both when nobody is looking at it.", DeepUi.ACCENT, "spark")
	await _frames(3)
	var toasts: Control = app.get("_toasts")
	check(toasts.get_child_count() > 0 and Rect2(Vector2.ZERO, canvas).encloses(toasts.get_global_rect()), "a long toast wraps inside the screen (%s)" % _rect(toasts.get_global_rect()))
	for toast in toasts.get_children():
		toast.free()

# --- down the mine -----------------------------------------------------------------------------

func _run(app: Control) -> void:
	app._depart(9001)
	await process_frame
	await process_frame
	var descent: Control = app.descent
	descent.show_state(app.session.run)
	await _fits(screen, "the grubstake")
	await _quarry_deep_cards(descent, app.session.run, app.session.local_id)
	## Every oddity, smithy and carver: its card along the bottom of its room, and the way out
	## in the room's corner, clear of the cards.
	var room: Dictionary = app.session.run.duplicate(true)
	room.phase = "chamber"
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
	## The Gemcutter's better work (December 7, 2026): a voucher holder's cards, a lucky room's,
	## and the better loupe with three raw stones on the ask sheet.
	for lucky in [false, true]:
		var cutter: Dictionary = app.session.run.duplicate(true)
		cutter.phase = "chamber"
		cutter.chamber = {"kind": "gemcutter", "oddity": "GEMCUTTER", "results": {}, "depth": 2, "settled": false, "vouchered": [] if lucky else [app.session.local_id], "lucky": lucky, "offer": {}}
		var holder: Dictionary = DeepDescent.player(cutter, app.session.local_id)
		holder.vouchers = 2
		holder.oddity_choice = ""
		holder.downed = false
		descent._oddity_step = ""
		descent.show_state(cutter)
		await _fits(screen, "a lucky gemcutter" if lucky else "a voucher holder's gemcutter")
		_way_out_clear(descent, "a gemcutter's better work")
		if not lucky:
			for index in range(3):
				holder.haul.append(DeepStone.make("STRIKE", 4 + index, 2, 3, [], {}, "fit_raw_%d" % index))
			descent._oddity_step = "appraise"
			descent.show_state(cutter)
			for index in range(3):
				descent._ask.take("stone", "fit_raw_%d" % index)
			await _fits(screen, "the gemcutter's better loupe with three stones")
			descent._ask.close()
		descent._oddity_step = ""
	await _stall_fits(app, descent)
	descent.show_state(app.session.run)
	var seen: Dictionary = {}
	for step in range(400):
		var run: Dictionary = app.session.run
		var phase: String = str(run.get("phase", ""))
		if phase == "tunnels" and not seen.has("tunnels") and int(run.get("depth", 0)) >= 1:
			seen.tunnels = true
			while descent.walking():
				await process_frame
			## A won fight's spoils come first (review card R1): three cards in a row, with no Skip
			## (review card E2, December 6, 2026: a card must be taken; the rules' own skip clears them
			## here).
			if not DeepDescent.spoils_of(run, app.session.local_id).is_empty():
				descent._hold = {}
				descent.show_state(run)
				await _fits(screen, "the spoils of a fight")
				check(descent._way_out_key == null or not is_instance_valid(descent._way_out_key), "the phone's spoils have no way past them in the corner")
				app.session.send({"kind": "spoils", "pick": -1})
			descent.show_state(run)
			await _fits(screen, "the crossroads")
			descent._run_dock.set_drawer(true)
			await _fits(screen, "the crossroads with the bag open")
			descent._run_dock.set_drawer(false)
			descent.toggle_chart()
			await _fits(screen, "the crossroads with the chart open")
			descent.toggle_chart()
			descent.open_bench("gems")
			await _fits(screen, "the bench's gems")
			descent.open_bench("dice")
			await _fits(screen, "the bench's dice")
			descent._bench.close()
			## Void riders out of a fight (November 17, 2026): moons round their socket as in a
			## fight, a tap on the socket opens the riders' popout (each rider held for its close
			## look, tapped to be moved on the bench), and the bench's riders are a finger wide.
			var ridden_run: Dictionary = run.duplicate(true)
			var rider_unit: Dictionary = DeepDescent.player(ridden_run, app.session.local_id)
			var skill_keys: Array = DeepContent.section("skills").keys()
			for index in range(5):
				var void_gem: Dictionary = DeepStone.make(str(skill_keys[index]), 6, 4, 2, ["VOID"], {}, "phone_void%d" % index)
				void_gem.appraised = true
				void_gem.inclusions_revealed = true
				rider_unit.riders[0].append(void_gem)
			DeepStone.normalize_rail(rider_unit)
			descent.show_state(ridden_run)
			await _fits(screen, "the dock with five riders on a socket")
			check(not descent._run_dock.find_children("Moon*", "Control", true, false).is_empty(), "the dock's riders orbit their socket as moons")
			descent._run_dock._toggle_riders(0)
			await process_frame
			check(descent._run_dock._pop != null and is_instance_valid(descent._run_dock._pop), "a tap on a ridden socket opens its riders' popout")
			await _fits(screen, "the riders' popout out of a fight")
			descent._run_dock._close_riders()
			descent._bench.open(ridden_run, "gems", "phone_void1")
			await _fits(screen, "the bench with five riders, one picked")
			descent._bench.close()
			descent.show_state(run)
			## A finger on a tunnel (November 10, 2026): held, it shows where the tunnel leads
			## and chooses nothing; a tap off the plate puts it away; a tap takes the tunnel at
			## once, no second tap. The fight the bot would take, so the run goes on as before.
			var offers: Array = descent._mouth_offers()
			var pick: int = 0
			for index in range(offers.size()):
				if str(offers[index].get("kind", "")) in ["fight", "elite"]:
					pick = index
			descent._stage.mouth_held.emit(pick)
			check(descent._chip_index == pick and descent._chip.visible, "a finger held on a tunnel shows where it leads")
			check(str(app.session.run.get("phase", "")) == "tunnels" and str(app.session.local_player().get("vote", "")).is_empty(), "and chooses nothing")
			descent._press_pick("")
			check(not descent._chip.visible, "a tap off the tunnel's plate puts it away")
			descent._choose_mouth(pick)
			await process_frame
			check(str(app.session.run.get("phase", "")) != "tunnels" or str(app.session.local_player().get("vote", "")) == str(offers[pick].id), "a tap on a tunnel takes it at once")
		if phase == "chamber" and DeepDescent.in_battle(run) and not seen.has("fight") and str(DeepDescent.battle(run).get("phase", "")) == "planning":
			seen.fight = true
			await _fits(screen, "a fight, planning")
		if phase == "landing" and not seen.has("landing"):
			seen.landing = true
			while descent.walking():
				await process_frame
			descent.show_state(run)
			await _fits(screen, "the landing")
		if seen.has("landing") and seen.has("fight") and seen.has("tunnels"):
			break
		_advance(app)
		await process_frame
	check(seen.size() == 3, "the run reached the crossroads, a fight and a landing (%s)" % str(seen.keys()))
	## The Warden's hoard (review card R2): a read card per pedestal, the opal in its rock.
	var hall: Dictionary = app.session.run.duplicate(true)
	hall.depth = 8
	DeepDescent._offer_hoard(hall)
	descent.show_state(hall)
	await _fits(screen, "the Warden's hoard, read")
	## An elite's spoils: a read stone of a rail color first.
	var won: Dictionary = app.session.run.duplicate(true)
	won.phase = "tunnels"
	DeepDescent._offer_spoils(won, DeepDescent.player(won, app.session.local_id), DeepDescent.streams_of(won), true, true, 44, 0, 0)
	descent.show_state(won)
	await _fits(screen, "the spoils of an elite")
	## The phone's spoils (December 5, 2026): each card's name stands whole ("Soften the low f..."
	## was cut), and the cards never stand over the head's line while the line shows.
	await process_frame
	var spoils_row: Node = descent._page_holder.find_child("SpoilsRow", true, false)
	for card in (spoils_row.get_children() if spoils_row != null else []):
		if card is DeepUi.HeadedCard:
			var named: Label = (card as DeepUi.HeadedCard).name_label
			var wide: float = named.get_theme_font("font").get_string_size(named.text, HORIZONTAL_ALIGNMENT_LEFT, -1, named.get_theme_font_size("font_size")).x
			check(wide <= named.size.x + 2.0, "a spoils card's name stands whole on the phone: '%s' %.0f in %.0f" % [named.text, wide, named.size.x])
	var spoils_content: Node = descent._page_holder.find_child("SpoilsContent", true, false)
	if spoils_content is Control and descent._cross_sub_plate != null and descent._cross_sub_plate.self_modulate.a > 0.5:
		check((spoils_content as Control).get_global_rect().position.y >= descent._cross_sub_plate.get_global_rect().end.y - 1.0,
			"the spoils cards stand under the head's line, not over it")
	## The Grubstake's result for a stone it made (December 5, 2026): its Set key stood in the card
	## and was cut off at the card's foot; it stands in Onward's row now, on the screen.
	var staked: Dictionary = app.session.run.duplicate(true)
	staked.phase = "grubstake"
	var made: Dictionary = DeepForge.roll_stone(DeepRng.streams(21).stones, DeepContent.mine(DeepContent.starter_mine()), 3, 2, {}, "fit_pick")
	made.appraised = true
	made.inclusions_revealed = true
	var staker: Dictionary = DeepDescent.player(staked, app.session.local_id)
	staker.haul.append(made)
	## A socket free for it, so the result offers to set it.
	if not staker.get("rail", []).is_empty():
		staker.rail[staker.rail.size() - 1] = null
	descent._hold_page("stake", {"result": {"boons": ["PICK_STONE"], "message": "You take the red pebble. Under the loupe it is a Good Clear 2-carat Ember.", "made": [made]}})
	descent.show_state(staked)
	await _fits(screen, "the grubstake's result")
	var setter: Button = null
	for b in descent._page_holder.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Set ") and (b as Button).is_visible_in_tree():
			setter = b
	var stake_dock: float = (descent._chip.get_parent() as Control).get_global_rect().end.y - descent._run_dock.height()
	check(setter != null and setter.get_global_rect().end.y <= stake_dock + 1.0 and setter.get_parent().get_parent() == (descent._main_button as Control).get_parent(),
		"the grubstake result's Set key stands in Onward's row, over the dock (%s; Onward %s; hold %s)" % [str(setter.get_global_rect()) if setter != null else "no Set key",
			str((descent._main_button as Control).get_parent()) if descent._main_button != null else "none", str(descent._hold.get("kind", ""))])
	descent._hold = {}
	## Max HP that lasts the run (December 7, 2026): the well's Deep water, with the health mark
	## on its banner and both gains under it, and a Rest Stop's meal.
	descent._hold_page("well", {"message": "100 pyrite goes down into the dark. Deep water wells up and every wound closes: 22 HP back, and 10 more max HP until the run ends.",
		"well": {"rung": 11, "worth": 100, "tier": 3, "name": "Deep water", "kind": "heal", "ore": 0, "healed": 22, "max_hp": 10, "spent": 100}, "made": [], "room": "oddity"})
	descent.show_state(won)
	await _fits(screen, "the well's Deep water")
	descent._hold_page("oddity", {"oddity": "FIELD_MEDIC", "room": "rest_stop", "result": {"choice": "meal", "message": "You eat well. 5 more max HP until the run ends.",
		"made": [], "lost": [], "changed": [], "dice": [], "max_hp": 5}})
	descent.show_state(won)
	await _fits(screen, "a rest stop's meal")
	descent._hold = {}
	## The in-run Oven (review card F5, round 4): the ladder alone with Continue, then what the
	## stone does now at its new grade, each inside the room. The heaviest reading: a firing that
	## froze a Grain and a Void into a gem.
	var fired: Dictionary = (DeepDescent.player(won, app.session.local_id).rail[0] as Dictionary).duplicate(true)
	var was_clarity: int = int(fired.clarity)
	fired.clarity = DeepContent.clear_index() - 2
	fired.inclusions = ["GRAIN", "VOID"]
	fired.inclusions_revealed = true
	descent._hold_page("oddity", {"oddity": "GEMCUTTER", "room": "gemcutter", "result": {"choice": "fire",
		"message": "The Clarity goes from Clear to Etched. Inside it now: Grain, Void.", "made": [], "lost": [], "changed": [fired], "dice": [],
		"verdict": {"field": "clarity", "was": was_clarity, "now": int(fired.clarity), "better": 1}}})
	descent.show_state(won)
	await _fits(screen, "the Oven's ladder")
	_in_room(descent, "the Oven's ladder")
	var more: Node = descent._page_holder.find_child("Continue", true, false)
	check(more is BaseButton and descent._page_holder.find_child("Reading", true, false) == null, "the phone's Oven shows the ladder first, with Continue (F5)")
	if more is BaseButton:
		(more as BaseButton).pressed.emit()
		await _frames(3)
		var reading: Node = descent._page_holder.find_child("Reading", true, false)
		check(reading is Control and descent._page_holder.find_child("Continue", true, false) == null, "Continue reads the stone at its new grade")
		await _fits(screen, "the Oven's stone, read")
		_in_room(descent, "the Oven's stone, read")
		var onward: Variant = descent._main_button
		if reading is Control and onward is Control and is_instance_valid(onward):
			var low: float = (reading as Control).get_global_rect().end.y
			check(low <= (onward as Control).get_global_rect().position.y + 1.0, "the read stone stands clear above Onward (%.0f over %.0f)" % [low, (onward as Control).get_global_rect().position.y])
	descent._hold = {}
	descent.show_state(app.session.run)
	## The way out: the run abandoned, its end read.
	app.session.send({"kind": "abandon"})
	for i in range(240):
		if str(app.session.run.get("phase", "")) == "salvage":
			app.session.send({"kind": "ready"})
		if str(app.session.run.get("phase", "")) == "over":
			break
		await process_frame
	descent._end_shown = true
	descent.show_state(app.session.run)
	await _fits(screen, "the end of a run")
	descent._show_over_tab("haul")
	await _fits(screen, "the end of a run, its haul")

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
	descent._stake_choosing = "stake0"
	descent.show_state(state)
	descent._bag_trade("bag", 0, "hand", 0)
	await _fits(screen, "the Quarry's Bag of Dice, one die traded")
	descent._stake_choosing = "stake2"
	descent.show_state(state)
	await _fits(screen, "the Quarry's One Material, behind a cost")
	check(descent._page_holder.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.visible and l.text.contains("Chipped")), "One Material's page says what the terms cost, on the phone")
	descent._stake_choosing = ""
	descent.show_state(run)

func _stall_fits(app: Control, descent: Control) -> void:
	## The merchant (mobile pass M1-M3, December 3, 2026): its wares as a row of cards at the
	## room's foot, its services a row of keys under the line, and a ware's sheet a panel down the
	## right inside the safe edge, its foot over the dock, with Buy at a normal size.
	var stall: Dictionary = app.session.run.duplicate(true)
	stall.phase = "chamber"
	stall.chamber = {"kind": "merchant", "settled": false}
	DeepDescent._open_stall(stall, DeepDescent.streams_of(stall))
	descent.show_state(stall)
	await _fits(screen, "the merchant's wares")
	_way_out_clear(descent, "the merchant's wares")
	var row: Node = descent._page_holder.find_child("WareRow", true, false)
	var stock: Array = DeepDescent.stall_stock(stall, app.session.local_id)
	var cards: int = row.get_children().filter(func(c: Node) -> bool: return c is DeepUi.HeadedCard and not c.is_queued_for_deletion()).size() if row != null else -1
	check(cards == stock.size(), "the merchant's wares are a row of cards, one a ware: %d cards for %d wares" % [cards, stock.size()])
	for key in ["Sell", "Appraise", "Restock"]:
		check(descent._cross_hint.get_node_or_null(key) != null, "the merchant's %s is a key under the line" % key)
	## Short of every price: the sheet says what is missing under a Buy of a normal size.
	DeepDescent.player(stall, app.session.local_id).ore = 0
	descent._press_pick("item:%s" % str(stock[0].id))
	await _fits(screen, "a ware's sheet")
	var sheet: Rect2 = (descent._chip as Control).get_global_rect()
	var safe_right: float = canvas.x - DeepUi.safe_right
	check(descent._chip.visible and absf(sheet.end.x - safe_right) < 2.0 and sheet.size.x >= DeepUi.pt(290),
		"a ware's sheet is a panel down the right, at the safe edge: %s" % str(sheet))
	var dock_top: float = (descent._chip.get_parent() as Control).get_global_rect().end.y - descent._run_dock.height()
	check(sheet.end.y <= dock_top + 1.0, "a ware's sheet stands over the dock: %s, dock at %d" % [str(sheet), int(dock_top)])
	var buy: Node = descent._chip.find_child("Buy", true, false)
	check(buy is Button and (buy as Button).size.y <= DeepUi.pt(44) and (buy as Button).size.x < sheet.size.x * 0.7, "short of its price, Buy is a key of a normal size")
	descent._pin("")
	await process_frame

func _advance(app: Control) -> void:
	## One step of a run toward its next fight, taking the first of whatever is offered.
	var run: Dictionary = app.session.run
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
				var battle: Dictionary = DeepDescent.battle(run)
				for foe in battle.enemies:
					foe.hp = mini(int(foe.hp), 1)
				if str(battle.phase) == "planning":
					app.session.send({"kind": "lock"})
				else:
					app.session.tick(0.5)
			elif str(run.chamber.kind) in DeepDescent.ROCK_ROOMS:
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
		"hoard":
			var mine_hoard: Dictionary = run.hoard[app.session.local_id]
			app.session.send({"kind": "pick_hoard", "stone_id": mine_hoard.offers[0].id})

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
	## The workshop with every delver in the variant with the longest name: the party's panel,
	## the way down to the deepest mine with a head start said, the day's seam lending a variant
	## and borrowing a stone, and You with the stone named on every run and every delver's
	## conquests kept by stone.
	var home: Control = app.home
	var kept: Dictionary = {"characters": app.profile.characters.duplicate(true), "history": app.profile.history.duplicate(true), "mines": app.profile.mines.duplicate(true),
		"current": str(app.profile.current_character), "conquests": app.profile.get("stone_conquests", {}).duplicate(true)}
	var delvers: Array = DeepContent.characters_in_unlock_order()
	for key in delvers:
		var record: Dictionary = app.profile.characters[str(key)]
		record.birthstones = DeepContent.birthstone_keys(str(key)).filter(func(k: Variant) -> bool: return not str(k).is_empty())
		record.birthstone = _wordiest_variant(str(key))
	var lobby: Dictionary = app.session.lobby.duplicate(true)
	lobby.daily = ""
	lobby.mine = DeepContent.starter_mine()
	for i in range(1, 4):
		var id: String = "p%d" % i
		var who: String = str(delvers[(delvers.size() - i) % delvers.size()])
		lobby.order.append(id)
		lobby.members[id] = {"name": "Guest With A Long Name %d" % i, "character": who, "birthstone": _wordiest_variant(who), "ready": i % 2 == 0, "connected": true, "showcase": []}
	## Going down alone, as each delver in their wordiest stone (the page with a party of four is
	## `_workshop`'s to hold: nothing here makes it taller).
	var alone: Dictionary = app.session.lobby.duplicate(true)
	alone.daily = ""
	alone.mine = DeepContent.starter_mine()
	home.refresh(app.profile, alone, "hosting", true, app.session.local_id, true, app.settings, "")
	for who in delvers:
		app.profile.current_character = str(who)
		home.open("map")
		await _fits(screen, "Descend as %s in %s" % [str(who), _wordiest_variant(str(who))])
	## A party of four over the Descend page (no party panel since the owner's workshop review U1).
	home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "")
	home.open("map")
	await _fits(screen, "Descend in a party with the wordiest Birthstones worn")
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
		home.open("map")
		await _fits(screen, "the way down with every mine beaten, in %s" % str(pair[1]))
		check(home.find_child("StartWith", true, false) == null and home.find_child("EveryRun", true, false) != null and home.find_child("Route", true, false) != null,
			"the way down in %s offers no deep start: every run's route and the record of mines beaten" % str(pair[1]))
	app.profile.current_character = str(kept.current)
	## The day's seam lending a variant, and borrowing another delver's stone.
	for borrowed in [false, true]:
		lobby.daily = _worn_day(borrowed)
		home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "")
		home.open("map")
		await _fits(screen, "the daily dig %s" % ("borrowing a Birthstone" if borrowed else "lending a variant"))
		check(home.find_child("LentStone", true, false) != null, "the daily dig says the stone it %s" % ("borrows" if borrowed else "lends"))
	lobby.daily = ""
	home.refresh(app.profile, lobby, "hosting", true, app.session.local_id, false, app.settings, "")
	## You: every run in a variant, and conquests kept for every delver's every stone.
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
	for tab in ["mines", "runs"]:
		home.set_meta("you_tab", tab)
		home.open("ledger")
		await _fits(screen, "You (%s) with every delver's stones on the record" % tab)
		if tab == "mines":
			var marks: Control = home.find_child("StoneMarks", true, false)
			var heads: Control = home.find_child("StoneHeads", true, false)
			check(marks != null and heads != null and absf(marks.get_global_rect().position.x - heads.get_global_rect().position.x) <= 1.0 and absf(marks.get_global_rect().end.x - heads.get_global_rect().end.x) <= 1.0,
				"the conquest marks stand under their delvers' faces")
		else:
			check(not home.find_children("DugAs", "Label", true, false).is_empty(), "every run names its delver and their stone")
	home.set_meta("you_tab", "showcase")
	app.profile.characters = kept.characters
	app.profile.history = kept.history
	app.profile.mines = kept.mines
	app.profile.stone_conquests = kept.conquests
	app.profile.current_character = str(kept.current)
	app._profile_changed()
	home.refresh(app.profile, app.session.lobby, "hosting", true, app.session.local_id, false, app.settings, "")
	home.open("map")
	await process_frame

func _worn_run(app: Control) -> void:
	## Down the mine in a variant: the shaft head of the deepest start in each stone with a head
	## start, the bench's rail ending in it, its hold tip, and the close look at every one of the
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
		descent.show_state(state)
		await _fits(screen, "the shaft head of a %s start in %s" % [deepest, str(pair[1])])
		check(descent._page_holder.find_child("HeadStart", true, false) != null, "the shaft head says what %s opens with" % str(pair[1]))
		descent.open_bench("gems")
		await _fits(screen, "the bench's rail ending in %s" % str(pair[1]))
		descent._bench.close()
		var tip: Control = descent._run_dock._birth_plate(unit, DeepStone.birthstone_for(unit))
		screen.add_child(tip)
		await _frames(2)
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
				await _frames(2)
				await _fits(sheet, "the close look at %s as %s wears it down the mine, page '%s'" % [named, wearer, str(page)])
			sheet.free()
			if lent:
				continue
			unit.name = "Ada"
			var member: CanvasLayer = inspector.new()
			screen.add_child(member)
			member.call("_frame", DeepUi.ACCENT, {})
			member.call("_fill_member", unit, DeepUi.ACCENT)
			for page in member.call("page_names"):
				member.call("show_page", page)
				await _frames(2)
				await _fits(member, "a party member in %s, page '%s'" % [named, str(page)])
			member.free()

# --- the checks ---------------------------------------------------------------------------------

func _fits(node: Node, what: String) -> void:
	## Twice round the loop, so every container has sorted its children.
	await process_frame
	await process_frame
	var found: Array = []
	_scan(node, Rect2(Vector2.ZERO, canvas), found)
	check(found.is_empty(), "%s fits the phone's screen: %s" % [what, "; ".join(found.slice(0, 4))])
	var small: Array = []
	_words(node, small)
	check(small.is_empty(), "%s sets no word under the phone's floor: %s" % [what, "; ".join(small.slice(0, 4))])
	var fingers: Array = []
	_fingers(node, fingers)
	check(fingers.is_empty(), "%s has no button too small for a finger or under a safe edge: %s" % [what, "; ".join(fingers.slice(0, 4))])
	var shared: Array = []
	_reaches_apart(node, shared)
	check(shared.is_empty(), "%s has no place two keys' hit boxes both answer: %s" % [what, "; ".join(shared.slice(0, 4))])

func _reaches_apart(node: Node, found: Array) -> void:
	## Review B1 (December 3, 2026): a key drawn small reaches to 44 points, and where two keys'
	## reaches meet, a press there is the nearer key's alone (`DeepUi.ReachPad.claims`). Every pair
	## of reaches on show is sampled where they overlap: no point answers to both.
	var pads: Array = []
	for pad in node.find_children("Reach", "", true, false):
		if pad is DeepUi.ReachPad and (pad as Control).is_visible_in_tree() and (pad as Control).get_parent() is Control and _shown(pad.get_parent()):
			pads.append(pad)
	for i in range(pads.size()):
		var a: DeepUi.ReachPad = pads[i]
		var box_a: Rect2 = a.get_global_rect().merge((a.get_parent() as Control).get_global_rect())
		for j in range(i + 1, pads.size()):
			var b: DeepUi.ReachPad = pads[j]
			var box_b: Rect2 = b.get_global_rect().merge((b.get_parent() as Control).get_global_rect())
			var both: Rect2 = box_a.intersection(box_b)
			if both.size.x <= 0.5 or both.size.y <= 0.5:
				continue
			for sx in range(5):
				for sy in range(5):
					var at: Vector2 = both.position + both.size * Vector2((float(sx) + 0.5) / 5.0, (float(sy) + 0.5) / 5.0)
					## A key's own face is its own (one drawn over another is a sheet over the page,
					## which takes the press first): only the reaches past the faces are shared out.
					if (a.get_parent() as Control).get_global_rect().has_point(at) or (b.get_parent() as Control).get_global_rect().has_point(at):
						continue
					if a.claims(at) and b.claims(at):
						found.append("%s and %s at %s" % [_name(a.get_parent()), _name(b.get_parent()), str(at.round())])
						break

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

func _shown(node: Node) -> bool:
	## A hidden layer (the menu put away) hides everything on it, as a hidden control does.
	if node is CanvasItem:
		return (node as CanvasItem).visible
	if node is CanvasLayer:
		return (node as CanvasLayer).visible
	return true

func _scan(node: Node, bounds: Rect2, found: Array) -> void:
	if not _shown(node):
		return
	if node is ScrollContainer:
		if not bool(node.get_meta("may_scroll", false)):
			found.append("%s scrolls" % _name(node))
			return
		var box := node as Control
		var window: Rect2 = box.get_global_rect()
		if window.size.x > 0.5 and window.size.y > 0.5 and not bounds.grow(1.5).encloses(window):
			found.append("%s at %s runs past %s" % [_name(box), _rect(window), _rect(bounds)])
		return
	var inner: Rect2 = bounds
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

func _words(node: Node, found: Array) -> void:
	## Every word on show at the phone's floor or larger.
	if not _shown(node):
		return
	if node is Label and not (node as Label).text.strip_edges().is_empty() and (node as Label).size.y > 0.5:
		var drawn: int = (node as Label).get_theme_font_size(&"font_size")
		if drawn < DeepUi.min_text():
			found.append("%s set at %d (floor %d)" % [_name(node), drawn, DeepUi.min_text()])
	elif node is Button and not (node as Button).text.strip_edges().is_empty() and (node as Button).size.y > 0.5:
		var drawn: int = (node as Button).get_theme_font_size(&"font_size")
		if drawn < DeepUi.min_text():
			found.append("%s set at %d (floor %d)" % [_name(node), drawn, DeepUi.min_text()])
	for child in node.get_children():
		_words(child, found)

func _fingers(node: Node, found: Array, scrolled: bool = false) -> void:
	## Every button on show that takes a press: FINGER points across either way (its reach
	## counted), and inside the screen's safe edges; one in a list that scrolls is brought
	## inside them by the scroll, whose window `_scan` holds to the screen.
	if not _shown(node):
		return
	if node is BaseButton and not (node as BaseButton).disabled and (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		var button := node as Control
		var rect: Rect2 = button.get_global_rect()
		var reach: Node = button.get_node_or_null("Reach")
		if reach is Control:
			rect = rect.merge((reach as Control).get_global_rect())
		if rect.size.x > 0.5 and rect.size.y > 0.5:
			if minf(rect.size.x, rect.size.y) < DeepUi.pt(FINGER) - 0.5:
				found.append("%s is %dx%d" % [_name(button), int(rect.size.x), int(rect.size.y)])
			var safe := _safe_for(button.get_global_rect())
			## A way-out key may give way into a side's inset where the cards beside it come near
			## the edge (the owner allowed it, November 9, 2026), but most of it stays inside.
			var spare: float = button.size.x * 0.5 if button.has_meta("way_out") else 0.0
			if not scrolled and not safe.grow_individual(1.5 + spare, 1.5, 1.5 + spare, 1.5).encloses(button.get_global_rect()):
				found.append("%s at %s is under a safe edge" % [_name(button), _rect(button.get_global_rect())])
	for child in node.get_children():
		_fingers(child, found, scrolled or node is ScrollContainer)

func _kit_keys(app: Control) -> void:
	## The kit's keys on the phone (review B1, B3, H3, December 3, 2026): three tiers drawn small
	## and reaching to 44 points; one corner key size, the go key only a color; a press shows at once.
	var holder := VBoxContainer.new()
	app.add_child(holder)
	var go: Button = DeepUi.go_button(holder, "next", "Onward")
	var quiet: Button = DeepUi.quiet_button(holder, "cut", "Wheel")
	var gear: Button = DeepUi.gear_button(holder, Callable())
	var skip: Button = DeepUi.way_out("Skip", Callable())
	var onward: Button = DeepUi.way_out("Onward", Callable(), false, "", "", true)
	var long_key: Button = DeepUi.way_out("Put the chisel down", Callable())
	for key in [skip, onward, long_key]:
		holder.add_child(key)
	await process_frame
	await process_frame
	check(is_equal_approx(go.size.y, DeepUi.pt(32)) and is_equal_approx(quiet.size.y, DeepUi.pt(28)) and is_equal_approx(gear.size.y, DeepUi.pt(28)),
		"the tiers stand 32, 28 and 28 points tall (%d, %d, %d)" % [int(go.size.y), int(quiet.size.y), int(gear.size.y)])
	for key in [go, quiet, gear, skip]:
		var pad: Control = key.get_node_or_null("Reach")
		var whole: Rect2 = key.get_global_rect().merge(pad.get_global_rect()) if pad != null else key.get_global_rect()
		check(pad is DeepUi.ReachPad and whole.size.y >= DeepUi.pt(44) - 0.5 and whole.size.x >= DeepUi.pt(44) - 0.5, "%s reaches to 44 points (%s)" % [key.text if not key.text.is_empty() else key.name, str(whole.size)])
	check(skip.size == onward.size and onward.size == long_key.size and is_equal_approx(skip.size.x, DeepUi.pt(DeepUi.WAY_OUT_PHONE.x)), "every corner key is one size: Skip %s, Onward %s, Put the chisel down %s" % [str(skip.size), str(onward.size), str(long_key.size)])
	check(bool(onward.get_meta(&"go", false)) and not bool(skip.get_meta(&"go", false)), "the go key is the same key in the go color")
	quiet.button_down.emit()
	check(quiet.scale.is_equal_approx(Vector2.ONE * DeepUi.PRESS_SCALE) and quiet.self_modulate.r < 0.95, "a kit key dips and darkens the moment it is pressed (%s, %s)" % [str(quiet.scale), str(quiet.self_modulate)])
	quiet.button_up.emit()
	check(quiet.scale.is_equal_approx(Vector2.ONE) and quiet.self_modulate == Color.WHITE, "and springs back when let go")
	go.button_down.emit()
	check(go.scale.is_equal_approx(Vector2.ONE * DeepUi.PRESS_SCALE), "the go key too")
	go.button_up.emit()
	holder.queue_free()
	await process_frame

func _safe_for(rect: Rect2) -> Rect2:
	## The screen inside its safe edges for something standing where `rect` stands (E1, December 3,
	## 2026): the island's full inset only where it meets the island's band on the island's side,
	## 18 points elsewhere at the sides.
	var left: float = DeepUi.inset_at(rect.position.y, rect.end.y, true)
	var right: float = DeepUi.inset_at(rect.position.y, rect.end.y, false)
	return Rect2(Vector2(left, DeepUi.safe_top), canvas - Vector2(left + right, DeepUi.safe_top + DeepUi.safe_bottom))

func _name(node: Node) -> String:
	var parts: Array = []
	var at: Node = node
	while at != null and at != screen and at != root and parts.size() < 4:
		var label: String = at.get_class() if str(at.name).begins_with("@") else str(at.name)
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

func _fill(profile: Dictionary) -> void:
	## As much as a player can have: every delver, a stone for every skill, a full tray, a long
	## ledger, every creature met.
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
	profile.records.best_daily = 9999999
	var everywhere: Dictionary = {}
	for key in DeepContent.mines_in_order():
		everywhere[str(key)] = 99
	var index: int = 0
	for key in DeepContent.section("creatures"):
		profile.bestiary[str(key)] = {"met": 99999, "slain": 99999, "lost": 9999, "mines": everywhere.duplicate(), "first": "2026-10-15", "fresh": index % 2 == 0}
		index += 1

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _haul_phases(app: Control, view: Node) -> void:
	## The haul's table coming home, through every phase: laid out, cracked with every fate on,
	## settled, and its report. The profile is put back as it was after.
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
		await _fits(view, "the haul's table after the crack, every fate on")
		table.focus_on(str(table.order[table.order.size() - 1]))
		await _fits(view, "the haul's pane on its last stone")
		table.settle()
		await _fits(view, "the haul's report")
	app.profile.erase("haul")
	app.profile.erase("haul_report")
	app.profile.erase("homecoming")
	app.profile.erase("brought")
	for key in keep:
		app.profile[key] = keep[key]
	home.let_go_kept("haul_")
